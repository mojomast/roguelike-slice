"""Shared stamping press for alternate routes. Coordinates are Blender X/Z."""
import os
from math import cos, sin, tau
from pathlib import Path

import bpy
import numpy as np


class Press:
    def __init__(self, profile=None):
        self.vertices, self.faces, self.colors = [], [], []
        self.profile = profile

    def face(self, color, points):
        start = len(self.vertices)
        self.vertices.extend(points)
        self.faces.append(tuple(range(start, len(self.vertices))))
        self.colors.append(color)

    def stamp(self, color, layer, points):
        self.face(color, [(x, -.006*layer, z) for x, z in points])

    def oval(self, color, layer, x, z, w, h, n=40, angle=0):
        self.stamp(color, layer, [(x+w*cos(a)*cos(angle)-h*sin(a)*sin(angle),
                                   z+w*cos(a)*sin(angle)+h*sin(a)*cos(angle))
                                  for a in np.arange(n)*tau/n])

    def box(self, color, layer, x, z, w, h):
        self.stamp(color, layer, [(x+i*w/2,z+j*h/2) for i,j in
                                  [(-1,-1),(1,-1),(1,1),(-1,1)]])

    def at(self, t, offset=0):
        a = t*tau
        r = self.profile(a)+offset
        return r*cos(a), r*sin(a)

    def trim(self, color, layer, lo, hi, start=0, end=1):
        """Emboss a band between radial offsets along any section of the profile."""
        steps = max(2, round((end-start)*256))
        prev = None
        for t in np.linspace(start, end, steps+1):
            edge = self.at(t,lo), self.at(t,hi)
            if prev:
                self.stamp(color, layer, [*prev,*reversed(edge)])
            prev = edge

    def bore(self):
        # Behind the front plate, expose its throat and the long cable returns.
        for i in range(192):
            for y0,y1,d0,d1,color in [(0,.34,.01,.11,2 if i%12 else 3),
                                      (.34,.58,.11,.28,1),
                                      (.58,3.8,.28,.55,(0,1,1,1,1,1,1,1,1,1,1,3)[i%12])]:
                face = []
                for j,y,d in [(i,y0,d0),(i+1,y0,d0),(i+1,y1,d1),(i,y1,d1)]:
                    x,z = self.at(j/192,d)
                    face.append((x,y,z))
                self.face(color,face)

    def bake(self, name, materials):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.vertices, [], self.faces)
        for mat in materials:
            mesh.materials.append(mat)
        mesh.polygons.foreach_set('material_index',np.asarray(self.colors,dtype='i'))
        mesh.update()
        obj = bpy.data.objects.new(name,mesh)
        bpy.context.collection.objects.link(obj)
        return obj


def material(hexcode):
    rgb = np.array(list(bytes.fromhex(hexcode)))/255
    rgb = np.where(rgb < .04045,rgb/12.92,((rgb+.055)/1.055)**2.4)
    mat = bpy.data.materials.new(hexcode)
    mat.use_nodes = True
    tree = mat.node_tree
    emission = tree.nodes.new('ShaderNodeEmission')
    emission.inputs[0].default_value = (*rgb,1)
    tree.links.new(emission.outputs[0],tree.nodes.get('Material Output').inputs[0])
    return mat


def read(path):
    image = bpy.data.images.load(str(path))
    w,h = image.size
    data = np.empty(w*h*4,dtype='f')
    image.pixels.foreach_get(data)
    bpy.data.images.remove(image)
    return data.reshape(h,w,4)


def save(path, pixels):
    h,w = pixels.shape[:2]
    image = bpy.data.images.new(path.stem,width=w,height=h,alpha=True)
    image.pixels.foreach_set(np.ascontiguousarray(pixels,dtype='f').ravel())
    image.filepath_raw = str(path)
    image.file_format = 'PNG'
    image.save()
    bpy.data.images.remove(image)


def sheet(out, art, main, accent):
    page = np.ones((900,1600,4),dtype='f')
    page[:,:,:3] = [.024,.029,.052]

    def tile(src,x,y,w,h):
        page[y:y+h,x:x+w,:3] = [.063,.071,.102]
        page[y+h:y+h+3,x:x+w,:3] = accent*.28
        page[y+h:y+h+3,x:x+46,:3] = accent
        sh,sw = src.shape[:2]
        scale = min(w/sw,h/sh)
        a,b = round(sw*scale),round(sh*scale)
        x,y = x+(w-a)//2,y+(h-b)//2
        img = src[np.arange(b)*sh//b][:,np.arange(a)*sw//a]
        dst = page[y:y+b,x:x+a,:3]
        dst += (img[:,:,:3]-dst)*img[:,:,3:]

    tile(art['route_far'],20,284,590,590)
    for i,key in enumerate(['route_ring_a','route_ring_b']):
        tile(art[key],626+484*i,402,468,472)
    for i in range(2):
        tile(art['hazard_'+'ab'[i]],20+i*302,18,288,246)
    if (main/'tunnel_far.png').exists():
        for i,key in enumerate(['ring_a','ring_b']):
            tile(read(main/f'tunnel_{key}.png'),626+234*i,18,224,364)
        tile(read(main/'tunnel_far.png'),1094,18,484,364)
    else:
        # Show a layered depth study while the other ticket is absent.
        stack = art['route_far'].copy()
        for i in (1,0):
            img = art['route_ring_'+'ab'[i]]
            stack[:,:,:3] += (img[:,:,:3]-stack[:,:,:3])*img[:,:,3:]
            tile(stack,626+i*484,18,468,364)
    save(out/'contact_sheet.png',page)


def build(script, palette, ring, hazard):
    source = Path(script).resolve().parent
    out = Path(os.environ.get('REARVIEW_OUT',source))
    out.mkdir(exist_ok=True,parents=True)
    main = Path(os.environ.get('REARVIEW_MAIN_ROOT',source.parent))/source.name[:-6]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = 1
    scene.cycles.use_denoising = False
    scene.render.filter_size = .01
    scene.view_settings.view_transform = 'Standard'
    scene.render.image_settings.color_mode = 'RGBA'
    scene.world = bpy.data.worlds.new('Blackout')
    scene.world.color = (.001,.001,.002)
    camera = bpy.data.objects.new('Rear',bpy.data.cameras.new('Rear'))
    scene.collection.objects.link(camera)
    scene.camera = camera
    camera.rotation_euler.x = tau/4
    mats = [material(code) for code in palette.split()]
    art = {}

    def render(name,size,width=None):
        camera.location = (0,-18 if width else -9.5,0)
        camera.data.type = 'ORTHO' if width else 'PERSP'
        camera.data.ortho_scale = width or 1
        camera.data.lens = 52
        scene.render.film_transparent = bool(width)
        step = 2 if source.name.startswith('iron') else 1
        scene.render.resolution_x = scene.render.resolution_y = size//step
        scene.render.resolution_percentage = 100
        path = out/(name+'.png')
        scene.render.filepath = str(path)
        bpy.ops.render.render(write_still=True)
        img = read(path)
        if not width:
            z,x = np.ogrid[-1:1:complex(len(img)),-1:1:complex(len(img))]
            # Vignette the walls and dampen repeated signal lights at distance.
            img[:,:,:3] *= (.33+.34*np.exp(-3*(np.hypot(x,z)-.45)**2))[:,:,None]
        if step>1:
            img = img.repeat(step,0).repeat(step,1)
        save(path,img)
        art[name] = img

    ribs = []
    for i,letter in enumerate('ab'):
        press = ring(i)
        obj = press.bake('Rib',mats)
        render('route_ring_'+letter,1024,8.35)
        bpy.data.objects.remove(obj,do_unlink=True)
        obj = hazard(i).bake('Hazard',mats)
        render('hazard_'+letter,512,5.3)
        bpy.data.objects.remove(obj,do_unlink=True)
        press.bore()
        ribs.append(press.bake('Sleeve',mats))
        ribs[-1].hide_render = True
    for i in range(28):
        copy = ribs[i%2].copy()
        copy.hide_render = False
        copy.location.y = 3.45*i-2.4
        scene.collection.objects.link(copy)
    render('route_far',1024)
    sheet(out,art,main,np.array(list(bytes.fromhex(palette.split()[-2])))/255)
