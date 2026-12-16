"""Iron Lattice: die-cut armour, lattice joists and recessed signal lamps."""
import os
from math import cos, sin, pi, tan
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector

OUT = Path(os.getenv('REARVIEW_OUT', Path(__file__).parent))
OUT.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = 'CYCLES'
scene.cycles.samples = 1
scene.cycles.use_denoising = False
scene.cycles.max_bounces = 0
scene.render.filter_size = 0.01
scene.view_settings.view_transform = 'Standard'
scene.render.resolution_percentage = 100
scene.render.film_transparent = True
scene.render.image_settings.color_mode = 'RGBA'
scene.world = bpy.data.worlds.new('Void')
scene.world.color = (.002, .004, .012)

# sRGB swatches from hardsurface_pixel and their cold-steel / red oxide ramps.
colors = dict(ink='080d19', well='111d30', iron='25364f', blue='455f80',
              steel='8ca6c7', snow='e0ebfa', rust='661e2d', oxide='a72930',
              red='f24038', flame='ff8c2e', amber='ffa633', lamp='fff1ae')
materials = {}
for name, code in colors.items():
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.cycles.emission_sampling = 'NONE'
    node = mat.node_tree.nodes.get('Principled BSDF')
    rgb = np.array(list(bytes.fromhex(code))) / 255
    linear = np.where(rgb < .04045, rgb/12.92, ((rgb+.055)/1.055)**2.4)
    node.inputs['Base Color'].default_value = (0, 0, 0, 1)
    node.inputs['Specular IOR Level'].default_value = 0
    node.inputs['Emission Color'].default_value = (*linear, 1)
    node.inputs['Emission Strength'].default_value = 1
    materials[name] = mat


class Press:
    """Stamp plates in a local tangent/radial frame, then batch into one mesh."""
    def __init__(self):
        self.angle = 0
        self.vertices, self.faces, self.ids = [], [], []

    def point(self, x, y, z):
        c, s = cos(self.angle), sin(self.angle)
        return x*c-z*s, y, z*c+x*s

    def face(self, points, color):
        first = len(self.vertices)
        self.vertices.extend(self.point(*p) for p in points)
        self.faces.append(tuple(range(first, len(self.vertices))))
        self.ids.append(list(colors).index(color))

    def cut(self, points, y, color, depth=0):
        front = [(x, y, z) for x, z in points]
        self.face(front, color)
        if depth:
            back = [(x, y+depth, z) for x, z in points]
            self.face(back[::-1], 'iron')
            for i in range(len(points)):
                self.face([front[i], front[i-1], back[i-1], back[i]],
                          'blue' if i % 2 else 'iron')

    def panel(self, x, z, w, h, y, color, bevel=0, depth=0):
        a, b, c, d = x-w/2, x+w/2, z-h/2, z+h/2
        k = bevel
        points = [(a,c),(b,c),(b,d),(a,d)] if not k else [
            (a+k,c),(b-k,c),(b,c+k),(b,d-k),(b-k,d),(a+k,d),(a,d-k),(a,c+k)]
        self.cut(points, y, color, depth)

    def mesh(self, name):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.vertices, [], self.faces)
        for mat in materials.values():
            mesh.materials.append(mat)
        mesh.polygons.foreach_set('material_index', np.array(self.ids, dtype=np.int32))
        mesh.update()
        obj = bpy.data.objects.new(name, mesh)
        scene.collection.objects.link(obj)
        return obj


def shoe(p, z, w, h, y, hot):
    """Raised locking shoe with a slit lamp, paired fasteners and a bevel."""
    shade, mid, light = ('rust','oxide','red') if hot else ('iron','blue','steel')
    for i, col in enumerate(('ink', light, shade, mid)):
        p.panel(0, z + (0,0,-.025,.013)[i], w-i*.052, h-i*.055,
                y-i*.01, col, .09)
    p.panel(0,z,w*.57,h*.46,y-.05,'ink',.055)
    p.panel(0,z,w*.45,.096,y-.06,'flame')
    p.panel(0,z+.015,w*.36,.052,y-.07,'lamp')
    for side in (-1,1):
        p.panel(side*w*.37,z,.075,.085,y-.06,'ink')
        p.panel(side*w*.37,z+.023,.052,.035,y-.07,'steel')


def rib(p, sides, second=False, compact=False):
    t = tan(pi/sides)
    for i in range(sides):
        p.angle = i*2*pi/sides
        def band(a,b,y,col,gap=0,depth=0):
            p.cut([(-a*t+gap,a),(a*t-gap,a),(b*t-gap,b),(-b*t+gap,b)],y,col,depth)
        band(3,3.34,.26,'iron',depth=.22)
        band(3.01,3.08,.25,'steel')
        band(3.10,3.29,.24,'well',.025)
        band(3.25,3.32,.23,'blue',.045)
        if compact:
            p.panel(0,3.17,1.1,.25,.14,'oxide',.06,.12)
            p.panel(0,3.17,.66,.1,.13,'amber')
            continue
        if second:
            # Open Warren truss with twin red stringers.
            band(3.36,3.48,.26,'rust')
            band(3.40,3.45,.22,'red',.04)
            for j in range(-4,4):
                x, u = j*.301, (j+1)*.301
                a,b = (3.09,3.41) if j%2 else (3.41,3.09)
                p.cut([(x-.055,a),(x+.055,a),(u+.055,b),(u-.055,b)],.19,'steel')
            if i%2 == 0:
                shoe(p,3.30,1.58,.70,.12,True)
            else:
                p.panel(0,3.22,.58,.42,.15,'ink',.07)
                for j in range(-1,2):
                    p.panel(j*.15,3.22,.09,.24,.1,'amber')
        elif i%2 == 0:
            shoe(p,3.24,1.13,.57,.11,i%4==0)
        else:
            band(3.12,3.46,.16,'blue',.03)
            band(3.41,3.46,.15,'steel',.05)
            for j in range(-2,3):
                x = .218*j
                p.cut([(x-.11,3.15),(x,3.15),(x+.11,3.37),(x,3.37)],.12,'ink')
            band(3.02,3.075,.10,'amber',.14)


def rails(p):
    for i in range(16):
        p.angle = pi*i/8
        def strip(x, end, y, length, z, width, col):
            p.face([(x-width,y,z),(x+width,y,z),(end+width,y+length,z),
                    (end-width,y+length,z)],col)
        strip(0,0,0,4,3.35,.664,'blue' if i%2 else 'iron')
        strip(-.62,.62,.3,3.4,3.33,.055,'well')
        strip(.62,-.62,.3,3.4,3.32,.055,'ink')
        p.panel(0,3.21,.33,.18,0,'steel',.04,4)
        strip(0,0,0,4,3.11,.125,'ink')
        strip(0,0,.45,3.25,3.10,.036,'oxide' if i%2 else 'steel')
        for y in (.72,1.12,1.52):
            strip(0,0,y,.21,3.09,.084,'amber' if i%2 else 'lamp')


def obstacle(gate):
    p = Press()
    if not gate:
        p.panel(0,0,1.55,4.45,0,'ink',.37)
        p.panel(0,0,1.34,4.28,-.01,'blue',.31)
        p.panel(0,0,.8,3.95,-.02,'well')
        for j in range(-6,7):
            p.panel(0,.27*j,.54,.135,-.03,'flame')
    for i in range(4 if gate else 2):
        p.angle = i*pi/(2 if gate else 1)
        if gate:
            p.cut([(-1.45,1.45),(1.45,1.45),(2.16,2.16),(-2.16,2.16)],0,'ink')
            p.cut([(-1.52,1.52),(1.52,1.52),(2.05,2.05),(-2.05,2.05)],-.01,'blue')
            p.panel(0,1.55,3.04,.1,-.03,'lamp')
            p.panel(1.79,1.79,.76,.76,-.04,'steel',.13)
            p.panel(1.79,1.79,.6,.6,-.05,'ink',.09)
            for j in range(3):
                p.panel(1.79,1.62+.17*j,.41,.085,-.06,'amber')
        shoe(p,1.97,2.39 if gate else 1.86,.79,-.1,True)
        if not gate:
            shoe(p,.92,1.85,.5,-.15,False)
    if not gate:
        for j, col in enumerate(['ink','steel','blue','rust','red','ink','flame','lamp']):
            d = 2.17-j*.254
            p.panel(0,0,d,d,-.3-.01*j,col,d*.285)
    return p


def sign(direction):
    p = Press()
    for j, col in enumerate(['ink','steel','blue','iron','ink']):
        p.panel(0,0,5.28-j*.17,2.37-j*.16,-j*.01,col,.32-j*.044)
    for side in (-1,1):
        p.panel(0,side,2.54,.12,-.1,'oxide')
        for i in range(-2,3):
            p.panel(i*.43,side,.21,.07,-.11,'amber')
    arrow = [(-.78,-.24),(.82,-.24),(.82,-.74),(2.09,0),(.82,.74),(.82,.24),(-.78,.24)]
    p.cut([(direction*x,z) for x,z in arrow],-.12,'lamp')
    for offset in (-2.1,-1.49):
        p.cut([(direction*(x+offset),z) for x,z in
               [(0,-.61),(.37,-.61),(.81,0),(.37,.61),(0,.61),(.42,0)]],-.13,'flame')
    return p


cam = bpy.data.objects.new('Rear', bpy.data.cameras.new('Rear'))
scene.collection.objects.link(cam)
scene.camera = cam
sprites = {}


def save(name, pixels):
    h,w = pixels.shape[:2]
    image = bpy.data.images.new(name,width=w,height=h,alpha=True)
    image.pixels.foreach_set(np.ascontiguousarray(pixels,dtype=np.float32).ravel())
    image.filepath_raw = str(OUT/(name+'.png'))
    image.file_format = 'PNG'
    image.save()
    bpy.data.images.remove(image)


def render(name,w,h,width=None,location=(0,-18,0),target=(0,0,0)):
    cam.location = location
    cam.rotation_euler = (Vector(target)-cam.location).to_track_quat('-Z','Y').to_euler()
    cam.data.type = 'ORTHO' if width else 'PERSP'
    cam.data.ortho_scale = width or 1
    cam.data.lens = 52
    scene.render.film_transparent = name != 'tunnel_far'
    # Nearest 2x pixels, including an unfiltered alpha silhouette.
    scene.render.resolution_x, scene.render.resolution_y = w//2,h//2
    tmp = OUT/'_press.png'
    scene.render.filepath = str(tmp)
    bpy.ops.render.render(write_still=True)
    image = bpy.data.images.load(str(tmp))
    arr = np.array(image.pixels[:],dtype='f').reshape(h//2,w//2,4)
    bpy.data.images.remove(image)
    tmp.unlink()
    sprites[name] = arr.repeat(2,0).repeat(2,1)
    if name != 'preview':
        save(name,sprites[name])
    for obj in list(scene.objects):
        if obj.type == 'MESH':
            bpy.data.objects.remove(obj,do_unlink=True)


def build():
    p = Press()
    rib(p,16,compact=True)
    rails(p)
    p.mesh('Foundry bay')
    bpy.ops.export_scene.gltf(filepath=str(OUT/'tunnel_segment.glb'),export_format='GLB',
                              export_cameras=False,export_animations=False)
    render('preview',640,640,None,(7,-10,5),(0,2,0))
    for i, letter in enumerate('ab'):
        p = Press()
        rib(p,8 if i else 16,bool(i))
        p.mesh(letter)
        render('tunnel_ring_'+letter,1024,1024,8.35)
    for gate,name in enumerate(('pylon','gate')):
        obstacle(gate).mesh(name)
        render('obstacle_'+name,512,512,5.3)
    for d,name in [(-1,'left'),(1,'right')]:
        sign(d).mesh(name)
        render('route_sign_'+name,512,256,5.7)
    for i in range(24):
        p = Press()
        rails(p)
        rib(p,8 if i%2 else 16,bool(i%2))
        p.mesh('Bay').location.y = 4*i
    p = Press()
    p.panel(0,0,3,3,96,'flame',.85)
    p.panel(0,0,2,2,95,'lamp',.55)
    p.mesh('Furnace')
    render('tunnel_far',1920,1080,None,(0,-9.5,0))


def sheet():
    canvas = np.ones((900,1600,4),dtype='f')
    def fill(x,y,w,h,col):
        canvas[y:y+h,x:x+w,:3] = np.array(list(bytes.fromhex(colors[col])))/255
    def place(name,x,y,w,h):
        img = sprites[name]
        src = img[np.arange(h)*len(img)//h][:,np.arange(w)*img.shape[1]//w]
        dst = canvas[y:y+h,x:x+w,:3]
        dst += (src[:,:,:3]-dst)*src[:,:,3:]
    fill(0,0,1600,900,'ink')
    for x,y,w,h in [(20,432,800,450),(836,432,744,450),(20,20,391,396),
                    (429,20,391,396),(836,20,368,396),(1220,20,360,396)]:
        fill(x,y,w,h,'well')
        fill(x,y+h-3,w,3,'blue')
        fill(x,y+h-3,72,3,'red')
    place('tunnel_far',20,432,800,450)
    for i in reversed(range(6)):
        size = 480//(i+1)
        place('tunnel_ring_'+'ab'[i%2],1208-size//2,656-size//2,size,size)
    for x,letter in [(20,'a'),(429,'b')]:
        place('tunnel_ring_'+letter,x,21,390,390)
    place('preview',836,32,368,368)
    place('obstacle_gate',1222,230,180,180)
    place('obstacle_pylon',1400,230,180,180)
    for y,d in [(123,'left'),(24,'right')]:
        place('route_sign_'+d,1296,y,208,104)
    save('contact_sheet',canvas)


build()
sheet()
