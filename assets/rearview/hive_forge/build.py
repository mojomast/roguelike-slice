"""Hive Forge / rear camera. Blender 4.3, CPU only, no source assets."""
import os
from pathlib import Path
from math import cos, sin, tau, pi
import tempfile
import struct
import zlib

import bpy
import numpy as np
from mathutils import Vector

OUT = Path(os.environ.get('REARVIEW_OUT', Path(__file__).parent)).resolve()
OUT.mkdir(parents=True, exist_ok=True)
RADIUS, STEP = 3.48, 4
RING_WIDTH, HAZARD_WIDTH, SIGN_WIDTH = 8.35, 5.3, 5.7
DEPTHS = range(4, 25, 4)
# Display-space swatches: biomech.tres core, danger, capsule and text, with
# dark and specular stops for the guardian's enamel, muscle and piston metal.
SWATCH = {
    'bone': '332422 837052 e6e6c7 fffade',
    'iron': '030908 253535 9ebbb1 304348 ecfff3',
    'shell': '020404 0c1b19 27433b 669378',
    'muscle': '1c0611 661322 bd3532 ff9873',
    'brass': '270f0a 98401f e68c3d ffe1a0',
    'panel': '06150f', 'core': '8cff73', 'danger': 'f26624',
    'gold': 'ffc740', 'hot': 'fffed6', 'moss': '315234',
}
POWER = {'core': 2.5, 'danger': 2.8, 'gold': 1.7, 'hot': 3}


def material(key, export=False):
    name = f'segment_{key}_emissive' if export else key
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    tree = mat.node_tree
    tree.nodes.clear()
    node, link = tree.nodes.new, tree.links.new
    emit = node('ShaderNodeEmission')
    link(emit.outputs[0], node('ShaderNodeOutputMaterial').inputs[0])
    colors = [tuple((v/255)**2.2 for v in bytes.fromhex(h)) + (1,) for h in SWATCH[key].split()]
    emit.inputs[1].default_value = POWER.get(key, 1)
    if export or len(colors) == 1:
        emit.inputs[0].default_value = colors[len(colors)//2]
    else:
        # A painted studio reflection stays stable on very small details at 4 spp.
        dot = node('ShaderNodeVectorMath')
        dot.operation = 'DOT_PRODUCT'
        dot.inputs[1].default_value = (-.35, -.74, .57)
        link(node('ShaderNodeNewGeometry').outputs['Normal'], dot.inputs[0])
        ramp = node('ShaderNodeValToRGB')
        stops = ramp.color_ramp.elements
        stops[0].color, stops[1].color = colors[0], colors[-1]
        for i, color in enumerate(colors[1:-1], 1):
            stops.new(i/(len(colors)-1)).color = color
        link(dot.outputs['Value'], ramp.inputs[0])
        link(ramp.outputs[0], emit.inputs[0])
    return mat


class Batch:
    """Sweep variable-radius spines in XZ, +Y down the bore."""
    def __init__(self):
        self.vertices, self.faces, self.keys = [], [], []

    def face(self, key, ids):
        self.faces.append(ids)
        self.keys.append(key)

    def tube(self, key, points, radii, sides=12, caps=True):
        path = list(map(Vector, points))
        if isinstance(radii, (float, int)):
            radii = [radii]*len(path)
        normal = Vector((0, 1, 0))
        for i, p in enumerate(path):
            axis = (path[min(i+1, len(path)-1)] - path[max(i-1, 0)]).normalized()
            if abs(axis.dot(normal)) > .999:
                normal = axis.orthogonal().normalized()
            cross = axis.cross(normal).normalized()
            normal = cross.cross(axis)
            start = len(self.vertices)
            for j in range(sides):
                a = tau*j/sides
                self.vertices.append(p + radii[i]*(normal*cos(a)+cross*sin(a)))
                if i:
                    u, v = start+j, start+(j+1)%sides
                    self.face(key, (u-sides, v-sides, v, u))
            if not i and caps:
                self.face(key, tuple(reversed(range(start, start+sides))))
        if caps:
            self.face(key, tuple(range(start, start+sides)))

    def panel(self, key, points):
        start = len(self.vertices)
        self.vertices.extend(points)
        self.face(key, tuple(range(start, len(self.vertices))))

    def mesh(self, name, export=False):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.vertices, [], self.faces)
        slots = dict.fromkeys(self.keys)
        for i, key in enumerate(slots):
            mesh.materials.append(material(key, export))
            slots[key] = i
        mesh.polygons.foreach_set('material_index', np.array([slots[k] for k in self.keys], np.int32))
        mesh.polygons.foreach_set('use_smooth', np.array([len(f)==4 for f in self.faces]))
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.collection.objects.link(obj)
        return obj


def polar(a, r, y=0, offset=0):
    return (r*cos(a)-offset*sin(a), y, r*sin(a)+offset*cos(a))


def hoop(b, key, r, width, y=0, count=128, phase=0):
    b.tube(key, [polar(phase+i*tau/count, r, y) for i in range(count+1)], width)


def lens(b, x, z, y, r, color='core'):
    for key, depth, size in [('iron', 0, 1), ('panel', .29, .81), ('brass', .4, .71),
                             (color, .51, .60), ('hot', .59, .34)]:
        b.tube(key, [(x, y-r*d, z) for d in (depth, depth+.05, depth+.12)],
               [r*size, r*size, r*size*.92], 24)


def rings(angular):
    b = Batch()
    n = 8 if angular else 12
    count = n if angular else 144
    hoop(b, 'shell', RADIUS-.11, .26, 0, count)
    hoop(b, 'muscle', RADIUS-.09, .18, -.19, count)
    hoop(b, 'iron', RADIUS+.13, .085, 0, count)
    hoop(b, 'danger' if angular else 'core', RADIUS-.37, .038, -.12, count)
    for i in range(n):
        a = tau*i/n
        if angular:
            # Overlapping cranked pistons bridge the eight marrow sockets.
            for s in (-1, 1):
                p = lambda t, r, y: polar(a+s*t*tau/n, r, y)
                b.tube('iron', [p(0, 3.55, -.31), p(.5, 3.39, -.34)], .155)
                b.tube('brass', [p(t, 3.54-.36*t, -.32) for t in (.1, .14, .3, .31)], [.22,.22,.18,.21])
                b.tube('gold', [p(.14, 3.49, -.32), p(.16, 3.48, -.32)], .228)
                b.tube('bone', [p(.03, 3.52, -.45), p(.09, 3.24, -.47), p(.18, 3.01, -.4)], [.13,.11,.012])
            lens(b, *polar(a, 3.49)[::2], -.47, .39, 'danger')
        else:
            # Swept, graduated teeth loop over a continuous red artery.
            for j in range(4):
                t = a+j*tau/48
                b.tube('bone', [polar(t+v, r, d) for v,r,d in
                                [(-.05,3.62,0),(-.04,3.58,-.28),(0,3.4,-.4),(.036,3.19,-.33),(.04,3.01+.055*j,-.14)]],
                       [.115,.15,.125,.084,.012])
            b.tube('muscle', [polar(a+u*.52, 3.69+.09*sin(u*pi), -.13) for u in np.linspace(0,1,13)], .061)
            lens(b, *polar(a, 3.62)[::2], -.38, .236)
    return b.mesh('clutch' if angular else 'vertebra')


def pylon():
    b = Batch()
    b.tube('muscle', [(0,0,z) for z in (-2,-1,0,1,2)], [.24,.56,.72,.56,.24], 32)
    for s in (-1,1):
        b.tube('iron', [(0,0,s*z) for z in (1.6,1.89,2,2.33,2.42)], [.46,.58,.41,.41,.28], 24)
        for z in (1.85,2.13,2.27):
            b.tube('danger', [(0,0,s*t) for t in (z,z+.058)], .56 if z<2 else .42)
        for h in (-1,1):
            p = lambda x,z,d: (s*x,d,h*z)
            b.tube('muscle', [p(.52,1.8,0),p(1.19,1.3,.1),p(1.39,.6,0),p(.8,.08,0)], .123)
            b.tube('iron', [p(.68,1.52,0), p(1.25,.12,0)], .167)
            b.tube('bone', [p(1.18,.2,0),p(1.49,.47,0),p(1.67,.97,0),p(1.59,1.49,0)], [.23,.22,.13,.009])
            lens(b, s*1.24, h*.33,-.19,.24,'danger')
            for j in range(3):
                z = .72+j*.34
                x = 1.12-j*.18
                b.tube('bone', [p(x,z,0),p(x*.81,z+.29,-.26),p(x*.5,z+.35,-.58),p(.07,z+.16,-.67)], [.13,.16,.13,.018])
    lens(b,0,0,-.72,.95)
    b.tube('panel', [(0,-1.45,z) for z in (-.48,0,.48)], [.005,.134,.005])
    return b.mesh('marrow pump')


def gate():
    b = Batch()
    for r,d,k,w in [(2.31,0,'shell',.213),(2.2,-.13,'muscle',.174),(2.04,0,'core',.046),
                    (1.78,.48,'iron',.124),(1.65,.48,'danger',.036)]:
        hoop(b,k,r,w,d,6)
    for i in range(6):
        a = tau*i/6
        p = lambda x,r,d: polar(a,r,d,x)
        b.tube('iron',[p(0,2.16,0),p(0,1.74,.48)],.19)
        for s in (-1,1):
            b.tube('bone',[p(s*x,r,d) for x,r,d in [(0,2.25,-.18),(.38,2.18,-.33),(.67,1.94,-.41),(.73,1.53,-.29),(.6,1.26,-.22)]], [.145,.178,.16,.105,.01])
            b.tube('gold',[p(s*.41,2.13,-.51),p(s*.57,1.97,-.55)],.038)
        lens(b,*polar(a,2.19)[::2],-.35,.33)
    return b.mesh('mandible lock')


def sign():
    b = Batch()
    outline = [(-2.45,-.57),(-2.11,-1),(1.68,-1),(2.56,0),(1.68,1),(-2.11,1),(-2.45,.57)]
    b.panel('panel',[(x,0,z) for x,z in outline])
    for k,w,d in [('iron',.145,0),('core',.032,-.14)]:
        b.tube(k,[(x,d,z) for x,z in outline+[outline[0]]],w)
    for s in (-1,1):
        b.tube('bone',[(-2.56,0,s*.24),(-2.33,-.13,s*.97),(-1.75,-.15,s*1.16),(-.47,-.16,s*1.07)], [.078,.19,.116,.009])
        lens(b,-2.38,s*.55,-.26,.18,'danger')
    arrow = [(-.65,-.254),(.66,-.254),(.66,-.78),(2.1,0),(.66,.78),(.66,.254),(-.65,.254)]
    b.panel('hot',[(x,-.12,z) for x,z in arrow])
    for x,k in [(-2.07,'danger'),(-1.48,'gold')]:
        b.panel(k,[(x+u,-.12,z) for u,z in [(0,-.62),(.36,-.62),(.78,0),(.36,.62),(0,.62),(.42,0)]])
    return b.mesh('fork')


def vista():
    ribs = [rings(False), rings(True)]
    for i in range(2,14):
        obj = ribs[i%2].copy()
        bpy.context.collection.objects.link(obj)
        obj.location.y = i*STEP
    ribs[1].location.y = STEP
    b = Batch()
    for i in range(32):
        a = tau*i/32
        for r,k,w in [(3.85,'shell',.39),(3.58,'muscle' if i%2 else 'iron',.159),
                      (3.43,'danger' if i%4 else 'core',.026)]:
            b.tube(k,[polar(a,r,y) for y in (-3,54)],w)
        for y in range(-2,54,4):
            b.tube('brass',[polar(a,3.58,y+t) for t in (0,.08,.28,.34)], [.18,.24,.24,.18])
    rng = np.random.default_rng(52)
    for i in range(530):
        a,r,y = rng.uniform([0,1.18,-2],[tau,3.33,22])
        b.tube('gold' if i%3 else 'danger',[polar(a,r,y),polar(a,r+.036,y-.29)], [.009,.002],5)
    lens(b,0,0,54,1.76,'danger')
    b.mesh('foundry')


def segment():
    b = Batch()
    for r,w,y,k in [(3.18,.152,.33,'shell'),(3.24,.086,.18,'muscle'),(2.98,.036,.2,'core')]:
        hoop(b,k,r,w,y,8)
    for i in range(8):
        a = i*tau/8
        for k,r,w in [('iron',3.2,.088),('danger',3.085,.027)]:
            b.tube(k,[polar(a,r,y) for y in (0,STEP)],w,8,caps=False)
        for y in (.25,2.3,2.7):
            b.tube('brass',[polar(a,3.19,y+t) for t in (0,.11)],.157,8)
        for s in (-1,1):
            b.tube('bone',[polar(a+s*t,r,y) for t,r,y in [(0,3.19,.17),(.16,3.08,.16),(.29,2.86,.33),(.34,2.81,.97)]], [.111,.126,.085,.013],8)
        # Axial end tangents keep the open cross-sections on both seam planes.
        cable = [polar(a+.16*sin(t*tau),3.28,t*STEP) for t in np.linspace(.08,.92,13)]
        cable = [polar(a,3.28,0),polar(a,3.28,.1)] + cable
        cable.extend([polar(a,3.28,STEP-.1),polar(a,3.28,STEP)])
        b.tube('muscle',cable,.042,6,caps=False)
    b.mesh('marrow rail',True)
    path = str(OUT/'tunnel_segment.glb')
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', export_animations=False,
                              export_cameras=False, export_lights=False, export_yup=True)
    clear()
    bpy.ops.import_scene.gltf(filepath=path)


def clear():
    for obj in list(bpy.context.scene.objects):
        bpy.data.objects.remove(obj, do_unlink=True)


def blur(image, radius):
    for axis in (0,1,0,1):
        pads = [(0,0)]*3
        pads[axis] = (radius+1,radius)
        sums = np.pad(image,pads).cumsum(axis=axis,dtype=np.float64)
        width = radius*2+1
        values = sums.swapaxes(0,axis)
        image = ((values[width:]-values[:-width])/width).astype(np.float32).swapaxes(0,axis)
    return image


def render(builder,width,height,ortho=None,preview=False):
    clear()
    builder()
    scene = bpy.context.scene
    data = bpy.data.cameras.new('rear camera')
    cam = bpy.data.objects.new('rear camera', data)
    bpy.context.collection.objects.link(cam)
    scene.camera = cam
    data.lens = 52
    data.clip_start, data.clip_end = (.01,120) if ortho else (.05,100 if preview else 160)
    if ortho:
        data.type = 'ORTHO'
        data.ortho_scale = ortho
    cam.location = (6.8,-7.2,4.7) if preview else (0,-18 if ortho else -9.5,0)
    target = Vector((0,STEP*.48 if preview else 28,0))
    cam.rotation_euler = (target-cam.location).to_track_quat('-Z','Y').to_euler()
    scene.render.engine = 'CYCLES'
    scene.cycles.device = 'CPU'
    scene.cycles.samples = 4
    scene.cycles.use_denoising = False
    scene.cycles.max_bounces = 0
    scene.render.resolution_x, scene.render.resolution_y = width,height
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = 'OPEN_EXR'
    scene.render.image_settings.color_mode = 'RGBA'
    with tempfile.TemporaryDirectory() as tmp:
        scene.render.filepath = str(Path(tmp)/'plate.exr')
        bpy.ops.render.render(write_still=True)
        image = bpy.data.images.load(scene.render.filepath)
        pixels = np.empty(width*height*4,np.float32)
        image.pixels.foreach_get(pixels)
        bpy.data.images.remove(image)
    rgba = pixels.reshape(height,width,4)[::-1].copy()
    rgb,alpha = rgba[:,:,:3],rgba[:,:,3:]
    bright = rgb*np.clip(rgb.max(axis=2,keepdims=True)-.98,0,1)
    glow = .42*blur(bright,4)+.28*blur(bright,15)
    if not ortho and not preview:
        y,x = np.ogrid[-height//2:height//2,-width//2:width//2]
        dist = np.hypot(x,y)[:,:,None]/height
        fog = np.exp(-dist*7)
        rgb[:] = (rgb+glow)*(.58-.49*fog) + fog*[.085,.225,.089] + [.001,.005,.002]
        alpha[:] = 1
    else:
        alpha += (1-alpha)*np.minimum(1,glow.max(axis=2,keepdims=True)*1.65)
        rgb[:] = (rgb+glow)/np.maximum(alpha,1e-5)
    rgb[:] = np.clip(rgb,0,1)**(1/2.2)
    return rgba


def save(name,image):
    def chunk(label,data):
        return struct.pack('>I',len(data))+label+data+struct.pack('>I',zlib.crc32(label+data))
    h,w = image.shape[:2]
    rows = (image.clip(0,1)*255+.5).astype('uint8')
    raw = b''.join(b'\0'+row.tobytes() for row in rows)
    (OUT/(name+'.png')).write_bytes(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',w,h,8,6,0,0,0))+
                                  chunk(b'IDAT',zlib.compress(raw,7))+chunk(b'IEND',b''))


def place(dst,src,cx,cy,w,h):
    # Area-average premultiplied subpixels to preserve the fine rim lights.
    n = min(6, int(np.ceil(src.shape[1]/w)))
    ys = ((np.arange(h*n)+.5)*src.shape[0]/(h*n)).astype(int)
    xs = ((np.arange(w*n)+.5)*src.shape[1]/(w*n)).astype(int)
    sample = src[ys[:,None],xs]
    sample[:,:,:3] *= sample[:,:,3:]
    tile = sample.reshape(h,n,w,n,4).mean(axis=(1,3))
    x,y = cx-w//2,cy-h//2
    area = dst[y:y+h,x:x+w,:3]
    area[:] = tile[:,:,:3]+area*(1-tile[:,:,3:])


def sheet(art,preview):
    canvas = np.full((900,1600,4),(.019,.045,.036,1),np.float32)
    def frame(x,y,w,h):
        canvas[y-2:y+h+2,x-2:x+w+2] = (.23,.38,.28,1)
        canvas[y-2:y+1,x:x+51] = (1,.64,.18,1)
        panel = canvas[y:y+h,x:x+w]
        v,u = np.ogrid[-1:1:complex(h),-1:1:complex(w)]
        panel[:,:,:3] = (.032,.063,.055)+np.exp(-2*(v*v+u*u))[:,:,None]*[.055,.111,.079]
        return panel
    place(frame(24,24,736,414),art['tunnel_far'],368,207,736,414)
    mock = frame(24,462,736,414)
    for depth in reversed(DEPTHS):
        size = round(412*4/depth)
        place(mock,art['tunnel_ring_a' if depth%8 else 'tunnel_ring_b'],368,207,size,size)
    for i,key in enumerate(('tunnel_ring_a','tunnel_ring_b')):
        place(frame(784+i*406,24,386,386),art[key],193,193,386,386)
    for i,key in enumerate(('obstacle_pylon','obstacle_gate')):
        place(frame(784+i*226,430,210,210),art[key],105,105,210,210)
    for i,key in enumerate(('route_sign_left','route_sign_right')):
        place(frame(784,656+i*115,436,105),art[key],218,52,210,105)
    place(frame(1240,430,336,446),preview,168,223,336,336)
    save('contact_sheet',canvas)


def main():
    art = {
        'tunnel_ring_a':render(lambda:rings(False),1024,1024,RING_WIDTH),
        'tunnel_ring_b':render(lambda:rings(True),1024,1024,RING_WIDTH),
        'obstacle_pylon':render(pylon,512,512,HAZARD_WIDTH),
        'obstacle_gate':render(gate,512,512,HAZARD_WIDTH),
        'route_sign_right':render(sign,512,256,SIGN_WIDTH),
        'tunnel_far':render(vista,1920,1080),
    }
    art['route_sign_left'] = art['route_sign_right'][:,::-1]
    for name,image in art.items():
        save(name,image)
    sheet(art,render(segment,512,512,preview=True))


if __name__ == '__main__':
    main()
