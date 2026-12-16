"""Cel Shock: through the sticker press. Run with Blender 4.3 in background."""
from math import cos, sin, tau, pi
import os
from pathlib import Path
import random
import tempfile

import bpy
from mathutils import Vector
import numpy as np

OUT = Path(os.getenv('REARVIEW_OUT') or Path(__file__).resolve().parent)
OUT.mkdir(parents=True, exist_ok=True)
RING_WIDTH, PROP_WIDTH, SIGN_WIDTH = 8.35, 5.30, 5.70
RADIUS, HOLE, STEP = 3.48, 3.04, 4
# sRGB swatches from toon_cel.tres plus hard shadow cuts for each ink.
PALETTE = dict(ink='0d051a', cyan='33f2ff', gold='ffd926', pink='ff3399',
               purple='a659ff', paper='faf7e6', orange='ff802c', berry='ad176d',
               blue='2674ce', plum='472277', mint='afffff', night='271643',
               grape='633398', dusk='934dac', rose='e571ac', denim='33518b')


def linear(code):
    return tuple(((v / 255 + .055) / 1.055) ** 2.4 for v in bytes.fromhex(code))


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = 'CYCLES'
    scene.cycles.device = 'CPU'
    scene.cycles.samples = 4
    scene.cycles.max_bounces = 0
    scene.cycles.use_denoising = False
    scene.render.threads_mode = 'FIXED'
    scene.render.threads = 4
    scene.view_settings.view_transform = 'Standard'
    scene.render.dither_intensity = 0
    scene.render.image_settings.color_mode = 'RGBA'


def render(path, w, h, width=None, eye=(0, -18, 0), target=(0, 0, 0), alpha=True):
    scene = bpy.context.scene
    data = bpy.data.cameras.new('Rear')
    data.clip_start, data.clip_end = (.01, 120) if width else (.05, 160)
    data.lens = 52
    if width:
        data.type, data.ortho_scale = 'ORTHO', width
    cam = bpy.data.objects.new('Rear', data)
    scene.collection.objects.link(cam)
    cam.location = eye
    cam.rotation_euler = (Vector(target) - cam.location).to_track_quat('-Z', 'Y').to_euler()
    scene.camera = cam
    scene.render.film_transparent = alpha
    scene.render.resolution_x, scene.render.resolution_y = w, h
    scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)


def polar(r, a):
    return r*cos(a), r*sin(a)


class Press:
    """One mesh per scene. Advance the ink plane per stroke, not per vertex."""
    def __init__(self):
        self.vertices, self.faces, self.colors = [], [], []
        self.y, self.flip = 0, 1

    def face(self, color, points):
        start = len(self.vertices)
        self.vertices.extend(points)
        self.faces.append(tuple(range(start, len(self.vertices))))
        self.colors.append(color)

    def bake(self, name='cel'):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.vertices, [], self.faces)
        slots = {}
        for key in dict.fromkeys(self.colors):
            mat = bpy.data.materials.new(f'{name}_{key}_emissive')
            mat.use_nodes = True
            tree = mat.node_tree
            tree.nodes.clear()
            shader = tree.nodes.new('ShaderNodeEmission')
            shader.inputs[0].default_value = (*linear(PALETTE[key]), 1)
            tree.links.new(shader.outputs[0], tree.nodes.new('ShaderNodeOutputMaterial').inputs[0])
            slots[key] = len(mesh.materials)
            mesh.materials.append(mat)
        mesh.polygons.foreach_set('material_index', np.array([slots[k] for k in self.colors], 'i'))
        mesh.update()
        bpy.context.collection.objects.link(bpy.data.objects.new(name, mesh))

    def fill(self, color, pts):
        self.y -= .00035
        self.face(color, ((x*self.flip, self.y, z) for x, z in pts))

    def oval(self, c, x, z, r, h=None, n=32):
        self.fill(c, [(x+r*cos(i*tau/n), z+(h or r)*sin(i*tau/n)) for i in range(n)])

    def star(self, c, x, z, r, n=5, phase=pi/2):
        self.fill(c, [(x+dx, z+dz) for i in range(2*n)
                      for dx, dz in [polar(r*(1 if i%2 == 0 else .47), phase+i*pi/n)]])

    def band(self, c, outer, inner, n=128, phase=0, span=tau):
        self.y -= .00035
        for i in range(n):
            a, b = phase+span*i/n, phase+span*(i+1)/n
            self.face(c, [(r*cos(t), self.y, r*sin(t)) for r,t in
                          ((outer,a), (outer,b), (inner,b), (inner,a))])


def ring(p, impact):
    if impact:
        for i in range(24):
            a = i*tau/24
            for col, tip, width in [('ink', 4.06, .154), ('orange', 3.91, .112), ('gold', 3.8, .088)]:
                p.fill(col, [polar(3.33,a-width), polar(tip-.24*(i%2),a+.053), polar(3.33,a+width)])
        n, light, shade = 12, 'pink', 'berry'
    else:
        for col, cut, lift in [('ink',0,0), ('blue',.067,0), ('mint',.098,.03), ('paper',.14,.07)]:
            for i in range(40):
                x,z = polar(3.48,i*tau/40)
                p.oval(col,x,z+lift,[.47,.33,.38,.33][i%4]-cut)
        n, light, shade = 128, 'cyan', 'blue'
    for color, outer, inner in [('ink',RADIUS+.08,HOLE-.07), (shade,RADIUS,HOLE),
                                (light,RADIUS,3.17), ('paper',3.46,3.415)]:
        p.band(color,outer,inner,n)
    for i in range(12 if impact else 10):
        a = tau*i/(12 if impact else 10)
        x,z = polar(3.28,a)
        if impact:
            for col,r in [('ink',.32),('gold',.226),('paper',.125)]:
                p.star(col,x,z,r,4,a)
            for j in range(-3,4):
                p.oval('paper', *polar(3.22,a+pi/12+j*.041), .039-.006*abs(j), n=12)
        else:
            for col,r,lift in [('ink',.445,0),('orange',.327,0),('gold',.295,.034),('paper',.131,.063)]:
                p.star(col,x,z+lift,r,5,a+.12)
            p.band('paper',3.36,3.3,12,a+.14,.19)
            for j in range(3):
                p.oval('ink',*polar(3.26,a+.37+j*.043),.055-j*.012)


def sign(p, direction):
    p.flip = direction
    for col,w,h in [('ink',2.7,1.27),('pink',2.59,1.16),('ink',2.45,1.02),('night',2.37,.94)]:
        p.fill(col,[(-w,-h),(-w+.3,0),(-w,h),(w-.92,h),(w,0),(w-.92,-h)])
    for i in range(2):
        x = -2.25+.57*i
        p.fill(['cyan','paper'][i],[(x,-.78),(x+.38,0),(x,.78),(x+.39,.78),(x+.8,0),(x+.39,-.78)])
    for c,z in [('orange',-.09),('gold',.04)]:
        p.fill(c,[(-.95,z-.36),(.61,z-.36),(.48,z-.88),(2.11,z),(.48,z+.88),(.61,z+.36),(-.95,z+.36)])
    p.fill('paper',[(-.84,.2),(-.84,.32),(.74,.32),(.66,.72),(1.55,.22),(.82,.49),(.85,.2)])
    for s in [-1,1]:
        for j in range(7):
            p.oval('purple',-.73+j*.16,s*.67,.07-.006*j)


def eyes(p, x, z, size):
    for s in [-1,1]:
        for col,r in [('ink',1),('paper',.82),('cyan',.56),('ink',.41)]:
            p.oval(col,s*x,z,size*r)
        p.oval('paper',s*x-size*.15,z+size*.16,size*.15)
        p.fill('ink',[(s*x+s*size*dx,z+size*dz) for dx,dz in
                      [(-1.16,.17),(-1,-.36),(1.28,.55),(1.48,1.2)]])


def pylon(p):
    # Exploding paint marker with a knurled lid and a dripping label.
    for c,r in [('ink',2.48),('orange',2.27),('gold',2.05)]:
        p.star(c,0,0,r,12,.11)
    for col,w,h in [('ink',1.05,2.33),('berry',.94,2.22),('pink',.8,2.15)]:
        p.fill(col,[(-w,-h+.33),(-w,h-.38),(-w*.65,h),(w*.65,h),(w,h-.38),
                    (w,-h+.33),(w*.7,-h),(-w*.7,-h)])
    for i in range(8):
        for j in range(4):
            p.oval('berry',.78-i*.19,-.78-j*.17,.073-i*.006,n=12)
    for s in [-1,1]:
        for col,w,h in [('ink',1.23,.41),('blue',1.12,.31),('cyan',.98,.23)]:
            z = s*1.87
            p.fill(col,[(-w,z-h),(-w,z+h),(w,z+h),(w,z-h)])
        for i in range(-4,5):
            x = i*.22
            p.fill('blue',[(x,z-.22),(x+.08,z-.22),(x+.08,z+.09),(x,z+.09)])
    for x,h in [(-.74,.99),(-.37,.67),(0,1.08),(.36,.88),(.72,.59)]:
        p.fill('ink',[(x-.19,h),(x-.19,1.6),(x+.19,1.6),(x+.19,h)])
        p.oval('ink',x,h,.19)
    eyes(p,.515,.25,.535)
    for z in [-.78,-1.22]:
        p.fill('ink',[(-.76,z-.24),(0,z+.14),(.76,z-.24),(.76,z+.16),(0,z+.51),(-.76,z+.16)])
        p.fill('gold',[(-.69,z-.11),(0,z+.22),(.69,z-.11),(.69,z+.1),(0,z+.42),(-.69,z+.1)])
    for s in [-1,1]:
        for z in [-1.31,1.31]:
            p.star('ink',s*1.72,z,.43,4)
            p.star('paper',s*1.72,z,.29,4)


def gate(p):
    for c,r,h in [('ink',2.53,1.4),('plum',2.41,1.54),('purple',2.39,1.72),
                  ('ink',1.98,1.49),('pink',1.88,1.58)]:
        p.band(c,r,h,8,pi/8)
    for s in [-1,1]:
        for x in [-.78,-.26,.26,.78]:
            for c,w,k in [('ink',.34,.65),('paper',.224,.48)]:
                p.fill(c,[(x-w,s*1.66),(x+w,s*1.66),(x*.9,s*(1.66-k))])
        for c,r in [('ink',.57),('berry',.47),('pink',.405),('ink',.285)]:
            p.oval(c,s*1.94,0,r)
        p.star('gold',s*1.94,0,.24,5)
        for j in range(3):
            p.oval('paper',s*(1.27+.17*j),-1.65+.17*j,.075)
    eyes(p,.64,1.84,.606)


def vista(p):
    rng = random.Random(404)
    p.y = 54
    for col, top in [('night',20), ('plum',8), ('grape',4), ('dusk',2), ('rose',.6)]:
        p.fill(col,[(-25,top),(25,top),(25,-20),(-25,-20)])
    p.oval('gold',0,0,1.48,n=64)
    for i in range(2):
        for j in range(-34,35):
            x = j*.68
            z = rng.uniform(-1.8,1.45)-i*.8-min(2, 4/(abs(x)+1))
            c = ['grape','night'][i]
            p.oval(c,x,z,.44)
            p.fill(c,[(x-.44,z),(x+.44,z),(x+.44,-16),(x-.44,-16)])
            for k in range(3):
                p.oval('dusk',x,z-.46*k,.083,.13,8)
    for i in range(128):
        a = rng.random()*tau
        d = rng.uniform(.002,.024)
        p.fill(rng.choice(['night','plum','grape']),
               [polar(28,a-d),polar(rng.uniform(4,21),a),polar(28,a+d)])
        if i%3 == 0:
            p.star('paper',*polar(rng.uniform(4,23),a),rng.uniform(.07,.36),4)
    for i in range(14):
        p.y = STEP*i
        n = 12 if i%2 else 96
        rim = 'berry' if i%2 else 'denim'
        lip = 'rose' if i%2 else 'purple'
        p.band('ink',3.57,2.98,n)
        p.band(rim,RADIUS,HOLE,n)
        p.band(lip,3.16,3.09,n)
        for j in range(12):
            a = j*tau/12
            x,z = polar(3.32,a)
            p.star('ink',x,z,.32,5,a)
            p.star('gold' if i<4 else 'rose',x,z,.215,5,a)
            p.band('ink',3.38,3.28,5,a+.09,.27)
            p.band(lip,3.36,3.3,5,a+.1,.15)
    for i in range(12):
        a = (i+.5)*tau/12
        for col,r,w in [('ink',3.52,.036),('grape',3.51,.023),('pink' if i%2 else 'cyan',3.50,.006)]:
            p.face(col,[(r*cos(t),y,r*sin(t)) for t,y in
                       [(a-w,-4),(a+w,-4),(a+w,54),(a-w,54)]])


def segment(preview):
    reset()
    p = Press()
    phase = pi/8
    # The printed face sits in front of a thick rim; rails have open ends.
    for y,c,r,h in [(.024,'ink',3.5,2.82),(.018,'purple',3.425,2.89),
                    (.012,'ink',3.31,2.96),(.006,'pink',3.25,3.02)]:
        p.y = y
        p.band(c,r,h,8,phase)
    p.y = .004
    for i in range(8):
        a, b = phase+i*pi/4, phase+(i+1)*pi/4
        for r,c in [(3.5,'plum'),(2.82,'blue')]:
            p.face(c,[(r*cos(t),y,r*sin(t)) for t,y in [(a,.02365),(b,.02365),(b,.27),(a,.27)]])
        x,z = polar(3.17,a)
        p.y = .0007
        p.star('ink',x,z,.32,5,a)
        p.star('gold',x,z,.224,5,a)
        for j in range(8):
            u,v = j*pi/4,(j+1)*pi/4
            for y0,y1,c in [(.27,.46,'ink'),(.46,.62,'gold'),(.62,.72,'ink'),
                            (.72,3.66,('cyan' if i%2 else 'pink') if j%4==0 else ('ink' if j%2 else 'purple')),
                            (3.66,3.77,'paper'),(3.77,STEP,'ink')]:
                p.face(c,[(x+.148*cos(t),y,z+.148*sin(t)) for t,y in [(u,y0),(v,y0),(v,y1),(u,y1)]])
    p.y = .27035
    p.band('plum',3.5,2.82,8,phase)
    p.bake('segment')
    path = str(OUT/'tunnel_segment.glb')
    bpy.ops.export_scene.gltf(filepath=path,export_format='GLB',export_animations=False,
                              export_cameras=False,export_lights=False,export_yup=True)
    reset()
    bpy.ops.import_scene.gltf(filepath=path)
    render(preview,512,512,eye=(6.8,-7.2,4.7),target=(0,STEP*.48,0))


def pixels(path):
    img = bpy.data.images.load(str(path))
    w,h = img.size
    arr = np.empty((h,w,4),np.float32)
    img.pixels.foreach_get(arr.ravel())
    bpy.data.images.remove(img)
    # Byte PNG buffers expose sRGB values, while save_render expects linear RGB.
    rgb = arr[:,:,:3]
    rgb[:] = np.where(rgb <= .04045, rgb/12.92, ((rgb+.055)/1.055)**2.4)
    return arr


def place(dst, img, x, y, w, h):
    # Four subpixel taps; filter in premultiplied alpha to avoid ink halos.
    src = img.copy()
    src[:,:,:3] *= src[:,:,3:]
    sample = sum(src[((np.arange(h)+v)*len(src)/h).astype(int)[:,None],
                     ((np.arange(w)+u)*src.shape[1]/w).astype(int)]
                 for u in (.25,.75) for v in (.25,.75))*.25
    x0,y0 = max(x,0), max(y,0)
    crop = dst[y0:y+h,x0:x+w]
    sample = sample[y0-y:y0-y+len(crop),x0-x:x0-x+crop.shape[1]]
    crop[:] = sample + crop*(1-sample[:,:,3:])


def sheet(preview):
    canvas = np.ones((900,1600,4),np.float32)
    canvas[:,:,:3] = linear(PALETTE['ink'])
    def panel(x,y,w,h,color='pink'):
        canvas[y-4:y+h+4,x-4:x+w+4,:3] = linear(PALETTE[color])
        box = canvas[y:y+h,x:x+w]
        box[:,:,:3] = linear(PALETTE['night'])
        box[::10,::10,:3] = linear(PALETTE['plum'])
        return box

    images = {name:pixels(OUT/(name+'.png')) for name in SPRITES}
    place(panel(24,461,736,414),pixels(OUT/'tunnel_far.png'),0,0,736,414)
    mock = panel(24,25,736,414,'cyan')
    for i in range(6,0,-1):
        depth = STEP*i
        size = round(303*RING_WIDTH/depth)
        place(mock,images['tunnel_ring_a' if i%2 else 'tunnel_ring_b'],
              (736-size)//2,(414-size)//2,size,size)
    for i,name in enumerate(SPRITES):
        x = 784+404*(i%2)
        y = 499 if i<2 else 25
        if i<4:
            side = 376 if i<2 else 270
            if i>=2:
                x = 784+290*(i%2)
                y = 205
            place(panel(x,y,side,side,'cyan' if i%2==0 else 'pink'),images[name],0,0,side,side)
        else:
            place(panel(784+290*(i%2),25,270,135,'gold'),images[name],0,0,270,135)
    place(panel(1364,25,212,450,'purple'),pixels(preview),0,119,212,212)
    img = bpy.data.images.new('Proof',width=1600,height=900,alpha=True,float_buffer=True)
    img.pixels.foreach_set(canvas.ravel())
    img.save_render(str(OUT/'contact_sheet.png'))


SPRITES = {
    'tunnel_ring_a': (ring,(False,),1024,1024,RING_WIDTH),
    'tunnel_ring_b': (ring,(True,),1024,1024,RING_WIDTH),
    'obstacle_pylon': (pylon,(),512,512,PROP_WIDTH),
    'obstacle_gate': (gate,(),512,512,PROP_WIDTH),
    'route_sign_left': (sign,(-1,),512,256,SIGN_WIDTH),
    'route_sign_right': (sign,(1,),512,256,SIGN_WIDTH),
}


def main():
    for name,(draw,args,w,h,width) in SPRITES.items():
        reset()
        p = Press()
        draw(p,*args)
        p.bake()
        render(OUT/(name+'.png'),w,h,width)
    reset()
    p = Press()
    vista(p)
    p.bake()
    render(OUT/'tunnel_far.png',1920,1080,eye=(0,-9.5,0),target=(0,28,0),alpha=False)
    with tempfile.TemporaryDirectory() as tmp:
        preview = Path(tmp)/'preview.png'
        segment(preview)
        sheet(preview)


if __name__ == '__main__':
    main()
