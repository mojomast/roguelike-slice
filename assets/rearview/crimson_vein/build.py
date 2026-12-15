"""Crimson Vein | procedural rear-camera assets, Blender 4.3 CPU."""
import os
from pathlib import Path
from math import tau

import bpy
import numpy as np
from numpy import sin, cos, linspace
from mathutils import Vector

OUT = Path(os.getenv('REARVIEW_OUT') or Path(__file__).resolve().parent)
OUT.mkdir(parents=True, exist_ok=True)
RADIUS, WIDTH, STEP = 3.48, 8.35, 4
# Display-space swatches from blood_flesh.tres, plus vein shadows and hot edges.
SWATCH = dict(ink=(.04,.006,.012), bruise=(.28,.023,.11), clot=(.5,.02,.06),
              blood=(.78,.03,.06), rose=(.9,.45,.5), coral=(1,.3,.25),
              bone=(.9,.85,.72), gold=(.95,.8,.3), bile=(1,.55,.2), hot=(1,.95,.76))
SCENE = bpy.context.scene
SCENE.render.engine = 'CYCLES'
SCENE.cycles.device = 'CPU'
SCENE.cycles.samples = 4
SCENE.cycles.use_denoising = False
SCENE.cycles.max_bounces = 0
SCENE.render.resolution_percentage = 100
SCENE.render.image_settings.color_mode = 'RGBA'
SCENE.view_settings.view_transform = 'Standard'
SCENE.render.film_transparent = True
SCENE.render.dither_intensity = 0


def clear():
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.delete()
    bpy.data.orphans_purge(do_recursive=True)


def xyz(x,y,z):
    return np.stack(np.broadcast_arrays(x,y,z), axis=-1)


def polar(t,r,y=0):
    return xyz(r*cos(t), y, r*sin(t))


def unit(v):
    return v / np.maximum(1.e-8, np.linalg.norm(v, axis=-1, keepdims=True))


class Tissue:
    """One indexed surface batch. Bake wet highlights into point colours."""
    def __init__(self):
        self.points, self.faces, self.colors, self.parts = [], [], [], []
        self.offset = 0

    def add(self, points, normals, key):
        n,m = points.shape[:2]
        a = np.arange((n-1)*m).reshape(n-1,m) + self.offset
        b = np.roll(a,-1,axis=1)
        self.faces.append(np.stack((a,b,b+m,a+m),axis=-1).reshape(-1,4))
        self.offset += n*m
        p = points.reshape(-1,3)
        self.points.append(p)
        self.parts.append((key,a.size))
        v = normals.reshape(-1,3)
        base = np.array(SWATCH[key])**2.2
        diffuse = np.clip(.61 + v @ np.array([-.28,-.26,.51]),.13,1.15)
        spec = np.maximum(0, v @ np.array([-.34,-.844,.416]))**36
        rim = np.maximum(0, v @ np.array([.72,-.31,-.62]))**8
        if key in ('hot','gold','bile','ink'):
            rgb = np.broadcast_to(base,p.shape)
        else:
            rgb = base*diffuse[:,None]**2.65 + spec[:,None]*[.95,.65,.56] + rim[:,None]*[.54,.04,.04]
        self.colors.append(rgb)

    def tube(self,p,r,key,sides=14,axis=(0,1,0),rail=False):
        tangent = unit(np.gradient(p,axis=0))
        if rail:
            tangent[[0,-1]] = (0,1,0)  # identical cross sections on both tile planes
        u = unit(np.cross(tangent,axis))
        v = np.cross(tangent,u)
        angle = np.arange(sides)[:,None]*tau/sides
        norm = u[:,None]*cos(angle) + v[:,None]*sin(angle)
        self.add(p[:,None]+np.asarray(r)[...,None,None]*norm,norm,key)

    def bud(self,c,r,key,n=16):
        lat = linspace(-tau/4,tau/4,n//2+1)[:,None]
        lng = np.arange(n)*tau/n
        v = xyz(cos(lat)*cos(lng),cos(lat)*sin(lng),sin(lat))
        self.add(c+v*r,unit(v/r),key)

    def mesh(self,segment=False):
        data = bpy.data.meshes.new('Vessel')
        data.from_pydata(np.concatenate(self.points).tolist(),[],np.concatenate(self.faces).tolist())
        obj = bpy.data.objects.new('Vessel',data)
        SCENE.collection.objects.link(obj)
        keys = list(dict.fromkeys(k for k,_ in self.parts)) if segment else ['wet']
        for key in keys:
            mat = bpy.data.materials.new('segment_'+key+'_emissive' if segment else 'Systole')
            mat.use_nodes = True
            nodes = mat.node_tree.nodes
            nodes.clear()
            emit = nodes.new('ShaderNodeEmission')
            link = mat.node_tree.links.new
            if segment:
                emit.inputs[0].default_value = (*np.array(SWATCH[key])**2.2,1)
            else:
                attr = data.color_attributes.new(name='Lustre',type='FLOAT_COLOR',domain='POINT')
                colors = np.column_stack((np.concatenate(self.colors),np.ones(self.offset)))
                attr.data.foreach_set('color',colors.astype('f').ravel())
                vertex = nodes.new('ShaderNodeVertexColor')
                vertex.layer_name = attr.name
                link(vertex.outputs[0],emit.inputs[0])
            link(emit.outputs[0],nodes.new('ShaderNodeOutputMaterial').inputs[0])
            data.materials.append(mat)
        if segment:
            idx = np.concatenate([np.full(n,keys.index(k),'i') for k,n in self.parts])
            data.polygons.foreach_set('material_index',idx)
            data.polygons.foreach_set('use_smooth',np.ones(len(idx),bool))
        data.update()


def render(name,w,h,width=None,eye=None,target=(0,0,0)):
    camera = bpy.data.cameras.new('Rear')
    camera.clip_start, camera.clip_end = (.01,120) if width else (.05,160)
    camera.lens = 52
    if width:
        camera.type, camera.ortho_scale = 'ORTHO',width
    cam = bpy.data.objects.new('Rear',camera)
    SCENE.collection.objects.link(cam)
    cam.location = eye or (0,-18,0)
    cam.rotation_euler = (Vector(target)-cam.location).to_track_quat('-Z','Y').to_euler()
    SCENE.camera = cam
    SCENE.render.resolution_x, SCENE.render.resolution_y = w,h
    path = OUT/(name+'.png')
    SCENE.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)
    img = bpy.data.images.load(str(path),check_existing=False)
    arr = np.empty((h,w,4),'f')
    img.pixels.foreach_get(arr.ravel())
    bpy.data.images.remove(img)
    return arr


def save(name,arr):
    h,w = arr.shape[:2]
    img = bpy.data.images.new(name,width=w,height=h,alpha=True)
    img.pixels.foreach_set(np.clip(arr,0,1).astype('f').ravel())
    img.filepath_raw = str(OUT/(name+'.png'))
    img.file_format = 'PNG'
    img.save()
    bpy.data.images.remove(img)


def rib(b,valve):
    t = linspace(0,tau,401)
    count = 8 if valve else 5
    q = count*t
    r = RADIUS + (.14*cos(q) if valve else .086*sin(q)+.044*sin(9*t))
    b.tube(polar(t,r),.32+.045*cos(2*q),'bruise',24)
    for i,key in enumerate(('clot','blood','rose')):
        a = q + i*tau/3
        b.tube(polar(t,r+.24*cos(a),-.17+.19*sin(a)),.155-.032*i+.024*sin(19*t),key,20)
    b.tube(polar(t,r-.32,-.21),.051,'coral')
    b.tube(polar(t,r-.365,-.21),.015,'bone')
    for i in range(count):
        a = tau*i/count
        s = linspace(0,1,39)
        if valve:
            for sign in (-1,1):
                b.tube(polar(a+sign*(.28-.22*s**2),3.48-.57*s,-.43+.12*s),
                       .15*(1-s**1.5)+.004,'bone')
            b.bud(polar(a,3.58,-.46),.265,'clot')
            b.bud(polar(a,3.58,-.68),.115,'gold')
        else:
            for j in range(6):
                u = a+.11*j
                b.bud(polar(u,3.34+.21*sin(5*u),-.39),.065+.155*sin(j*tau/10),'blood')
            for j in range(3):
                u = a+.52+.46*s+.058*j
                b.tube(polar(u,3.63-.55*s+.08*sin(8*s+j),-.43),.032*(1-s)+.009,'coral')
            b.bud(polar(a+.17,3.4,-.61),.058,'hot')


def obstacles(b,gate):
    t = linspace(0,tau,241)
    s = linspace(0,1,36)
    if gate:
        r = 1.9-.16*cos(4*t)
        b.tube(polar(t,r),.39,'bruise',24)
        for j,key in enumerate(('blood','rose','bone','bile')):
            b.tube(polar(t,r+.23-.21*j,-.24-.1*sin(8*t+j)),(.18,.14,.085,.035)[j],key)
        for a in np.arange(4)*tau/4+tau/8:
            for d in (-1,1):
                b.tube(polar(a+d*(.4*s+.08),2.06-.68*s,-.45),.185*(1-s)+.006,'bone')
            b.bud(polar(a,2,-.48),.34,'clot')
            b.bud(polar(a,2,-.74),.185,'gold')
            b.bud(polar(a,2,-.85),.1,'hot')
    else:
        b.bud((0,0,0),(.64,.52,2.42),'bruise',40)
        for d in (-1,1):
            for e in (-1,1):
                b.tube(xyz(d*(.41+.81*sin(2.7*s)),0,e*(.14+2.27*s)),.245*(1-s)+.003,'bone')
                for i in range(3):
                    b.tube(xyz(d*(1.12-.17*i)*s,-.55,e*(.96+.41*i+.56*s)),
                           .18*(1-.84*s),'blood',20)
                    b.tube(xyz(d*.44*s,-.75,e*(1.03+.41*i+.24*s)),.045,'bile')
        for i,key in enumerate(('clot','rose','ink','bile','hot')):
            r = [1.02,.87,.75,.57,.37][i]
            b.bud((0,-.62-.2*i,0),(r,r*.55,r*.92),key,36)
        b.bud((0,-1.64,0),(.082,.08,.32),'ink')


def sign(b,d):
    t = linspace(0,tau,241)
    x = 2.32*np.sign(cos(t))*abs(cos(t))**.61
    z = 1.01*np.sign(sin(t))*abs(sin(t))**.7
    b.tube(xyz(x,0,z),.19+.045*cos(12*t),'blood',24)
    b.tube(xyz(.96*x,-.16,.89*z),.038,'bile')
    for i in range(9):
        a = tau*i/9
        b.bud((2.32*cos(a),-.08,1.05*sin(a)),.115,'rose')
    shapes = [[(x,z) for x,z in zip(x,z)],
              [(-.21,-.205),(.58,-.205),(.58,-.7),(1.65,0),(.58,.7),(.58,.205),(-.21,.205)]]
    for a in (-1.72,-1.12):
        shapes.append([(a,-.53),(a+.36,-.53),(a+.79,0),(a+.36,.53),(a,.53),(a+.42,0)])
    for i,shape in enumerate(shapes):
        data = bpy.data.meshes.new('Pulse')
        data.from_pydata([(d*u,-.36 if i else .02,v) for u,v in shape],[],[list(range(len(shape)))])
        obj = bpy.data.objects.new('Pulse',data)
        SCENE.collection.objects.link(obj)
        mat = bpy.data.materials.new('Glow')
        mat.use_nodes = True
        emit = mat.node_tree.nodes.new('ShaderNodeEmission')
        emit.inputs[0].default_value = (*np.array(SWATCH[['ink','hot','bile','gold'][i]])**2.2,1)
        mat.node_tree.links.new(emit.outputs[0],mat.node_tree.nodes.get('Material Output').inputs[0])
        data.materials.append(mat)


def segment():
    clear()
    b = Tissue()
    t = linspace(0,tau,97)
    r = 3.12+.06*cos(8*t)
    for offset,y,radius,key in [(0,.19,.17,'clot'),(-.12,.12,.075,'coral'),
                                 (-.22,.13,.027,'bone'),(.11,.11,.04,'blood')]:
        b.tube(polar(t,r+offset,y),radius,key,8)
    s = linspace(0,1,25)
    for a in np.arange(8)*tau/8:
        b.bud(polar(a,3.11,.23),.22,'blood',10)
        b.bud(polar(a,3.11,.105),.1,'gold',10)
        # Rails return to the same angular positions after one pitch.
        for sign in (-1,1):
            u = a+sign*(.03+.13*sin(tau*s)**2)
            b.tube(polar(u,3.17,s*STEP),.072,'blood',6,(1,0,0),rail=True)
            b.tube(polar(u,3.102,s*STEP),.023,'rose',6,(1,0,0),rail=True)
    b.mesh(segment=True)
    path = str(OUT/'tunnel_segment.glb')
    bpy.ops.export_scene.gltf(filepath=path,export_format='GLB',export_animations=False,
                              export_cameras=False,export_lights=False,export_yup=True)
    clear()
    bpy.ops.import_scene.gltf(filepath=path)
    preview = render('segment_preview_tmp',512,512,eye=(6.8,-7.2,4.7),target=(0,1.92,0))
    (OUT/'segment_preview_tmp.png').unlink()
    return preview


def vista():
    clear()
    b = Tissue()
    rng = np.random.default_rng(303)
    depth = linspace(-4,54,156)
    for i,a in enumerate(np.arange(52)*tau/52):
        angle = a+.036*depth+.035*sin(depth*.77+i*.31)
        r = 3.89+.08*cos(depth*1.4+i*.71)
        b.tube(polar(angle,r,depth),.31+.046*cos(depth*2+i),
               ('bruise','clot','blood','clot')[i%4],10,(1,0,0))
        if i%3 == 0:
            b.tube(polar(angle,3.52,depth),.024,'coral',6,(1,0,0))
    t = linspace(0,tau,193)
    for i in range(14):
        y = i*STEP
        u = 7*t+i*1.91
        r = RADIUS+.135*sin(u)+.065*cos(11*t-i)
        b.tube(polar(t,r,y),.41,'bruise',14)
        b.tube(polar(t,r-.1,y-.23),.24+.06*cos(u),'blood')
        b.tube(polar(t,r-.31,y-.28),.074,'coral')
        b.tube(polar(t,r-.38,y-.29),.018,'bone',6)
        for a in np.arange(14)*tau/14+i*.17:
            b.bud(polar(a,3.35,y-.44),rng.uniform(.09,.29),'clot',12)
    for i in range(275):
        p = polar(rng.uniform(0,tau),rng.uniform(2.28,3.4),rng.uniform(-3,25))
        b.bud(p,rng.uniform(.006,.041),'rose' if i%4 else 'gold',8)
    b.mesh()
    arr = render('tunnel_far',1920,1080,eye=(0,-9.5,0),target=(0,28,0))
    z,x = np.ogrid[-540:540,-960:960]
    radius = np.hypot(x,z)[...,None]/940
    fog = np.exp(-radius*6)
    arr[...,:3] *= arr[...,3:] * (.68-.39*radius).clip(.16) * (1-fog)
    arr[...,:3] += [.007,.0005,.002]+fog*[.48,.036,.015]
    arr[...,3] = 1
    save('tunnel_far',arr)
    return arr


def paste(dst,src,x,y,w,h):
    # Four subpixel taps keep small ivory details visible on dark panels.
    region = dst[y:y+h,x:x+w,:3]
    blend = np.zeros_like(region)
    for u in (.25,.75):
        for v in (.25,.75):
            iy = ((np.arange(h)+v)*src.shape[0]/h).astype(int)
            ix = ((np.arange(w)+u)*src.shape[1]/w).astype(int)
            pixel = src[iy[:,None],ix]
            blend += (pixel[...,:3]-region)*pixel[...,3:]*.25
    region += blend


def sheet(rings,obstacles,signs,far,preview):
    page = np.full((900,1600,4),(.007,.001,.004,1),'f')
    mock = np.full((414,736,4),(.016,.001,.007,1),'f')
    for depth in range(24,0,-STEP):
        size = round(412*STEP/depth)
        paste(mock,rings[(depth//STEP-1)%2],(736-size)//2,(414-size)//2,size,size)
    for img,x,y,w,h in [(far,24,462,736,414),(mock,24,24,736,414),
                        (rings[0],784,628,248,248),(rings[1],1056,628,248,248),
                        (preview,1328,628,248,248),(obstacles[0],784,24,384,384),
                        (obstacles[1],1192,24,384,384),(signs[0],784,426,384,192),
                        (signs[1],1192,426,384,192)]:
        page[y-2:y+h+2,x-2:x+w+2,:3] = (.17,.023,.035)
        page[y:y+h,x:x+w,:3] = (.025,.003,.009)
        paste(page,img,x,y,w,h)
    save('contact_sheet',page)


def sprite(builder,arg,name,w,h,width):
    clear()
    batch = Tissue()
    builder(batch,arg)
    batch.mesh()
    return render(name,w,h,width)


def main():
    rings = [sprite(rib,i,'tunnel_ring_'+suffix,1024,1024,WIDTH) for i,suffix in enumerate('ab')]
    hazards = [sprite(obstacles,i,'obstacle_'+suffix,512,512,5.3)
               for i,suffix in enumerate(('pylon','gate'))]
    signs = [sprite(sign,d,'route_sign_'+suffix,512,256,5.7)
             for d,suffix in [(-1,'left'),(1,'right')]]
    sheet(rings,hazards,signs,vista(),segment())


if __name__ == '__main__':
    main()
