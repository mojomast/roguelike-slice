"""Common stage. Model coordinates are (screen right, up, toward player)."""
from math import cos, sin, tau
import os
from pathlib import Path
import bpy
from mathutils import Vector
import numpy as np

out = Path(os.environ.get('REARVIEW_OUT') or Path(__file__).parent).resolve()
out.mkdir(parents=True, exist_ok=True)
scene = bpy.context.scene
bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete()
scene.render.engine = 'CYCLES'
scene.cycles.samples = 8
scene.cycles.max_bounces = 2
scene.cycles.use_denoising = True
scene.render.film_transparent = True
scene.render.resolution_percentage = 100
scene.view_settings.view_transform = 'Standard'
scene.world.node_tree.nodes['Background'].inputs[0].default_value = (.32,.36,.48,1)
bpy.ops.object.camera_add(location=(-7.5,0,1.75))
cam = scene.camera = bpy.context.object
cam.rotation_euler = (Vector((0,0,.02))-cam.location).to_track_quat('-Z','Y').to_euler()
cam.data.type = 'ORTHO'
cam.data.ortho_scale = 3.15
for pos, energy, size, tint in [((-3,3,5),410,3,(1,.92,.84)),
                                 ((2,-2,3),550,2,(.65,.87,1)),
                                 ((-2,-4,-2),210,2,(.67,.72,1))]:
    bpy.ops.object.light_add(type='AREA',location=pos)
    lamp = bpy.context.object
    lamp.rotation_euler = (-lamp.location).to_track_quat('-Z','Y').to_euler()
    lamp.data.energy, lamp.data.size, lamp.data.color = energy,size,tint


def paint(hexcode, metal=0, rough=.27, glow=.09):
    mat = bpy.data.materials.new(hexcode)
    mat.use_nodes = True
    p = mat.node_tree.nodes['Principled BSDF'].inputs
    rgba = tuple((v/255)**2.2 for v in bytes.fromhex(hexcode))+(1,)
    p['Base Color'].default_value = p['Emission Color'].default_value = rgba
    p['Metallic'].default_value = metal
    p['Roughness'].default_value = rough
    p['Emission Strength'].default_value = glow
    return mat


def xyz(u,v,d):
    return Vector((-d,-u,v))


def finish(mat, bevel=0, smooth=False):
    obj = bpy.context.object
    obj.data.materials.append(mat)
    if smooth:
        for face in obj.data.polygons:
            face.use_smooth = True
    if bevel:
        mod = obj.modifiers.new('Chamfer','BEVEL')
        mod.width, mod.segments = bevel,3
        obj.modifiers.new('Facets','WEIGHTED_NORMAL')
    return obj


def orb(u,v,d,r,mat,h=None,depth=None,tilt=0):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=48, ring_count=24,location=xyz(u,v,d))
    obj = finish(mat,smooth=True)
    obj.scale = (depth or r,r,h or r)
    obj.rotation_euler.x = -tilt


def rod(a,b,r,mat,end=None,n=20,bevel=.012):
    a,b = xyz(*a),xyz(*b)
    bpy.ops.mesh.primitive_cone_add(vertices=n,radius1=r,radius2=r if end is None else end,
                                    depth=(b-a).length,location=(a+b)/2)
    obj = finish(mat,bevel)
    obj.rotation_euler = (b-a).to_track_quat('Z','Y').to_euler()


def plate(points,d,t,mat,bevel=.035):
    # Extrude a front contour; normalize winding after mirroring.
    if sum(x*v-y*u for (x,y),(u,v) in zip(points,points[1:]+points[:1])) < 0:
        points = points[::-1]
    n = len(points)
    faces = [tuple(reversed(range(n))),tuple(range(n,n*2))]
    faces += [(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
    mesh = bpy.data.meshes.new('Profile')
    mesh.from_pydata([xyz(u,v,z) for z in (d-t,d) for u,v in points],[],faces)
    obj = bpy.data.objects.new('Shell',mesh)
    scene.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    finish(mat,bevel)


def box(u,v,d,w,h,t,mat,bevel=.035):
    plate([(u+i*w/2,v+j*h/2) for i,j in [(-1,-1),(1,-1),(1,1),(-1,1)]],d,t,mat,bevel)


def radial(n,offset=0):
    for i in range(n):
        a = tau*i/n+offset
        yield cos(a),sin(a)


white = paint('fff6dd',glow=1.3)
sides = (-1,1)


def shot(color,spiky):
    shell = paint(color,rough=.18,glow=.6)
    if spiky:
        for scale,d,mat in [(1,.05,shell),(.63,.15,white)]:
            plate([(x*r*scale,y*r*scale) for i,(x,y) in enumerate(radial(16))
                   for r in [.61 if i%2 else 1.49]],d,.14,mat,.009)
        orb(0,.06,.21,.32,shell,depth=.13)
    else:
        orb(0,.02,0,1.32,shell)
        orb(0,.25,.99,.92,white,depth=.36)
        orb(0,.3,1.2,.68,shell,depth=.35)
        orb(-.23,.61,1.51,.22,white,depth=.08)


def save(name,arr):
    h,w,_ = arr.shape
    image = bpy.data.images.new(name,w,h,alpha=True)
    image.pixels.foreach_set(np.ascontiguousarray(arr,dtype=np.float32).ravel())
    image.filepath_raw = str(out/(name+'.png'))
    image.file_format = 'PNG'
    image.save()
    bpy.data.images.remove(image)


def build(models,colors,accent,style=''):
    y,x = np.mgrid[:720,:1280]
    sheet = np.ones((720,1280,4),dtype=np.float32)
    grid = ((x%40==0)|(y%40==0))*.035
    sheet[:,:,:3] = np.array([.045,.055,.105])+grid[:,:,None]+y[:,:,None]*.00007
    stripe = np.array(list(bytes.fromhex(accent)))/255
    sheet[73:76,:,:3] = sheet[-76:-73,:,:3] = stripe
    names = ['drone_a','drone_b','interceptor','turret_pod','shot_reflectable','shot_unreflectable']
    for i,name in enumerate(names):
        if i<4:
            models[i]()
        else:
            shot(colors[i-4],i==5)
        size = 512 if i<4 else 128
        scene.render.resolution_x = scene.render.resolution_y = size
        path = str(out/(name+'.png'))
        scene.render.filepath = path
        bpy.ops.render.render(write_still=True)
        image = bpy.data.images.load(path)
        arr = np.array(image.pixels[:]).reshape(size,size,4)
        bpy.data.images.remove(image)
        if i<4 and style=='pixel':
            arr = (arr[1::2,1::2]*27).round().repeat(2,0).repeat(2,1)/27
        if i<4 and style=='cel':
            alpha = arr[:,:,3]
            rim = np.maximum.reduce([np.roll(alpha,(round(a*6),round(b*6)),(0,1)) for a,b in radial(24)])
            arr[:,:,:3] = np.round(arr[:,:,:3]*11)/11
            arr[rim>alpha+.2] = [.06,.025,.14,1]
        rows,cols = np.where(arr[:,:,3]>.1)
        assert min(rows.min(),cols.min(),size-1-rows.max(),size-1-cols.max())>0,name
        arr = np.roll(arr,((size-rows.min()-rows.max())//2,(size-cols.min()-cols.max())//2),(0,1))
        save(name,arr)
        if i<4:
            arr = arr.reshape(256,2,256,2,4).mean((1,3))
            u,v = 255+460*(i%2),490-260*(i//2)
        else:
            u,v = 1090,490-260*(i%2)
        r = len(arr)//2
        panel = sheet[v-r:v+r,u-r:u+r,:3]
        panel += (arr[:,:,:3]-panel)*arr[:,:,3:]
        for j in range(i+1):
            sheet[v-9:v+9,u-r-34+j*5:u-r-31+j*5,:3] = stripe
        for obj in list(scene.objects):
            if obj.type=='MESH':
                bpy.data.objects.remove(obj,do_unlink=True)
    save('contact_sheet',sheet)
