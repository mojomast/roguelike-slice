"""Blender 4.3 CPU turntable, in camera-local units (10 across)."""
import sys
sys.dont_write_bytecode = True
import os
from math import pi, tau, cos, sin
import bpy
import numpy as np
from mathutils import Vector

folder = Path(__file__).resolve().parent
out = Path(os.getenv('REARVIEW_OUT') or folder)
out.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = 'CYCLES'
scene.cycles.samples = 5
scene.cycles.max_bounces = 2
scene.cycles.use_denoising = True
scene.render.film_transparent = True
scene.render.resolution_x = scene.render.resolution_y = 1024
scene.render.image_settings.color_mode = 'RGBA'
scene.view_settings.view_transform = 'Standard'
scene.world = bpy.data.worlds.new('Fill')
scene.world.color = (.26, .28, .38)
cam = bpy.data.cameras.new('Ship axis')
cam.type = 'ORTHO'
cam.ortho_scale = 10
camera = bpy.data.objects.new('Camera', cam)
scene.collection.objects.link(camera)
scene.camera = camera
axis = Vector((-7.5, 0, 1.73)).normalized()
camera.location = axis * 18
camera.rotation_euler = (-axis).to_track_quat('-Z', 'Y').to_euler()
root = bpy.data.objects.new('Front', None)
scene.collection.objects.link(root)
root.rotation_euler = camera.rotation_euler
for pos, watts, tint in [((-4,6,6), 750, (1,.86,.76)), ((5,2,-2), 1100, (.52,.74,1)),
                         ((-3,-4,-2), 700, (1,.28,.16))]:
    lamp = bpy.data.lights.new('Softbox', 'AREA')
    lamp.energy, lamp.size, lamp.color = watts, 4, tint
    light = bpy.data.objects.new('Softbox', lamp)
    scene.collection.objects.link(light)
    light.parent = root
    light.location = pos
    light.rotation_euler = (-Vector(pos)).to_track_quat('-Z','Y').to_euler()


def rgb(code):
    return np.array(list(bytes.fromhex(code)), dtype=float)/255


def paint(code, metal=.3, rough=.32, glow=0):
    mat = bpy.data.materials.new(code)
    mat.use_nodes = True
    p = mat.node_tree.nodes.get('Principled BSDF').inputs
    color = (*rgb(code)**2.2, 1)
    p['Base Color'].default_value = color
    p['Metallic'].default_value = metal
    p['Roughness'].default_value = rough
    p['Emission Color'].default_value = color
    p['Emission Strength'].default_value = glow
    return mat


def shape(data, pos, mat, angle=0, bevel=0):
    obj = bpy.data.objects.new(mat.name, data)
    scene.collection.objects.link(obj)
    obj.parent = root
    obj.location = pos
    obj.rotation_euler.z = angle
    data.materials.append(mat)
    if bevel:
        mod = obj.modifiers.new('Edge light', 'BEVEL')
        mod.width, mod.segments = bevel, 3
        obj.modifiers.new('Plate normals', 'WEIGHTED_NORMAL')
    return obj


def plate(pos, verts, depth, mat, angle=0, bevel=.045):
    if sum(x*v-y*u for (x,y),(u,v) in zip(verts, verts[1:]+verts[:1])) < 0:
        verts = verts[::-1]
    n = len(verts)
    faces = [list(reversed(range(n))), list(range(n,n*2))]
    for i in range(n):
        j = (i+1)%n
        faces.append((i,j,j+n,i+n))
    mesh = bpy.data.meshes.new('Plate')
    mesh.from_pydata([(x,y,z) for z in (-depth/2,depth/2) for x,y in verts], [], faces)
    return shape(mesh,pos,mat,angle,bevel)


def box(pos,w,h,d,m,a=0,b=.045):
    return plate(pos, [(i*w/2,j*h/2) for i,j in [(-1,-1),(1,-1),(1,1),(-1,1)]],d,m,a,b)


def polar(r,a,z=0):
    return r*cos(a), r*sin(a), z


def disc(pos,r,d,m,n=48,a=0,b=.035):
    return plate(pos,[polar(r,i*tau/n)[:2] for i in range(n)],d,m,a,b)


def orb(pos,w,h,d,m,a=0):
    import bmesh
    mesh = bpy.data.meshes.new('Pod')
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=40, v_segments=24, radius=1)
    bm.to_mesh(mesh)
    bm.free()
    for face in mesh.polygons:
        face.use_smooth = True
    obj = shape(mesh,pos,m,a)
    obj.scale = w,h,d
    return obj


def tube(points,r,m,smooth=True):
    data = bpy.data.curves.new('Filament','CURVE')
    data.dimensions = '3D'
    data.bevel_depth, data.bevel_resolution = r, 4
    data.use_fill_caps = True
    spline = data.splines.new('BEZIER' if smooth else 'POLY')
    control = spline.bezier_points if smooth else spline.points
    control.add(len(points)-1)
    for p,vec in zip(control,points):
        p.co = vec[:3] if smooth else (*vec[:3],1)
        if len(vec)>3:
            p.radius = vec[3]
        if smooth:
            p.handle_left_type = p.handle_right_type = 'AUTO'
    shape(data,(0,0,0),m)


def ring(pos,r,width,m):
    x,y,z = pos
    tube([(x+r*cos(i*tau/48), y+r*sin(i*tau/48), z) for i in range(49)],width,m)


def save(name, pixels):
    h,w = pixels.shape[:2]
    img = bpy.data.images.new(name,w,h,alpha=True)
    img.colorspace_settings.name = 'Non-Color'
    img.pixels.foreach_set(np.clip(pixels,0,1).astype('f').ravel())
    img.filepath_raw = str(out/name)
    img.file_format = 'PNG'
    img.save()
    bpy.data.images.remove(img)


def paste(board,path,x,y,size):
    img = bpy.data.images.load(str(path))
    img.colorspace_settings.name = 'Non-Color'
    img.scale(size,size)
    layer = np.empty((size,size,4),dtype='f')
    img.pixels.foreach_get(layer.ravel())
    bpy.data.images.remove(img)
    region = board[y:y+size,x:x+size,:3]
    region += (layer[:,:,:3]-region)*layer[:,:,3:]


def render(model, accent, count):
    # Concentric charge arc and pointed corona, straight alpha for additive use.
    y,x = np.mgrid[-127.5:128,-127.5:128]/128
    r = np.hypot(x,y)
    wave = np.maximum(0,np.cos(count*np.arctan2(y,x)))**12
    arc = np.exp(-((r-.62)/.023)**2)
    alpha = (.68*np.exp(-5*r*r)+.84*arc+wave*np.exp(-((r-.62)/.17)**2))*np.clip((.96-r)*9,0,1)
    color = rgb(accent)
    overlay = np.empty((256,256,4))
    overlay[:,:,:3] = color + (1-color)*np.maximum(arc,np.exp(-20*r*r))[:,:,None]
    overlay[:,:,3] = np.minimum(alpha,.96)
    save('miniboss_weakpoint.png',overlay)
    board = np.ones((900,1600,4),dtype='f')
    y,x = np.mgrid[:900,:1600]
    grid = ((x%50==0)|(y%50==0))*.024
    board[:,:,:3] = [.032,.047,.09] + grid[:,:,None]
    for i,state in enumerate(('idle','windup','damaged')):
        for obj in list(root.children):
            if obj.type != 'LIGHT':
                bpy.data.objects.remove(obj,do_unlink=True)
        model(state=='windup',state=='damaged')
        path = out/f'miniboss_{state}.png'
        scene.render.filepath = str(path)
        bpy.ops.render.render(write_still=True)
        left = 8+i*530
        paste(board,path,left,314,524)
        board[307:310,left+35:left+489,:3] = color*.45
        for j in range(i+1):
            board[284:296,left+253+j*19-i*10:left+265+j*19-i*10,:3] = color
    paste(board,folder.parent/'ship/ship_rear.png',717,55,166)
    paste(board,out/'miniboss_weakpoint.png',1243,68,140)
    paste(board,out/'miniboss_idle.png',157,25,225)
    save('contact_sheet.png',board)
