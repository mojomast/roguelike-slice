"""Analytic relief maps on ortho emission cards. Coordinates span -1..1, Z up."""
import os
from pathlib import Path

import bpy
import numpy as np
from numpy import abs, sin, cos, exp, sqrt, maximum, minimum, pi


def rgb(hexcode):
    return np.array(list(bytes.fromhex(hexcode)), dtype=np.float32)


def sat(x):
    return np.clip(x, 0, 1)


def mix(a, b, t):
    return a + (b-a)*sat(np.asarray(t))[..., None]


def glow(d, w):
    return exp(-((d/w)**2))


def relief(h, strength):
    dz, dx = np.gradient(h)
    return sat(.47 + (dx-dz)*strength)


def grid(n):
    q = (np.arange(n, dtype=np.float32)+.5)*2/n-1
    return np.meshgrid(q, q)


def setup():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = 1
    scene.cycles.use_denoising = False
    scene.cycles.filter_width = .01
    scene.view_settings.view_transform = 'Standard'
    scene.render.dither_intensity = 0
    scene.render.film_transparent = True
    scene.render.image_settings.color_mode = 'RGBA'
    scene.render.image_settings.color_depth = '8'
    scene.render.resolution_percentage = 100
    bpy.ops.object.camera_add(location=(0, -10, 0), rotation=(pi/2, 0, 0))
    scene.camera = bpy.context.object
    scene.camera.data.type = 'ORTHO'
    scene.camera.data.ortho_scale = 8.35
    bpy.ops.mesh.primitive_plane_add(size=8.35, rotation=(pi/2, 0, 0))
    card = bpy.context.object
    mat = bpy.data.materials.new('Etched relief')
    card.data.materials.append(mat)
    mat.use_nodes = True
    tree = mat.node_tree
    tree.nodes.clear()
    texture = tree.nodes.new('ShaderNodeTexImage')
    texture.interpolation = 'Closest'
    texture.extension = 'EXTEND'
    emit = tree.nodes.new('ShaderNodeEmission')
    cut = tree.nodes.new('ShaderNodeMixShader')
    clear = tree.nodes.new('ShaderNodeBsdfTransparent')
    out = tree.nodes.new('ShaderNodeOutputMaterial')
    for src, port, dst, slot in [(texture,0,emit,0), (texture,1,cut,0),
                                 (clear,0,cut,1), (emit,0,cut,2), (cut,0,out,0)]:
        tree.links.new(src.outputs[port], dst.inputs[slot])
    return scene, texture, card


def build(script, profile, casing, landscape, palette, pixel=False):
    folder = Path(os.getenv('REARVIEW_OUT') or Path(script).parent)
    folder.mkdir(exist_ok=True, parents=True)
    scene, texture, card = setup()
    dark, mid, light, lamp = map(rgb, palette.split())
    sheet = np.full((900,1600,3), [9,12,24], np.float32)
    x, z = grid(512 if pixel else 1024)

    def render(name, color, mask=True, panel=None):
        if pixel and panel is not None:
            color = color.repeat(2, 0).repeat(2, 1)
            mask = np.broadcast_to(mask, x.shape).repeat(2, 0).repeat(2, 1)
        h, w = color.shape[:2]
        card.scale.y = h/w
        data = np.empty((h,w,4), np.float32)
        data[:,:,:3] = sat(color/255)
        data[:,:,3] = mask
        image = bpy.data.images.new(name, w, h, alpha=True)
        image.pixels.foreach_set(data.ravel())
        image.update()
        texture.image = image
        scene.render.resolution_x, scene.render.resolution_y = w,h
        scene.render.filepath = str(folder/(name+'.png'))
        bpy.ops.render.render(write_still=True)
        bpy.data.images.remove(image)
        if panel is not None:
            # Review on contrasting slate, ordered by route.
            left, bottom = 64+panel%3*500, 468-panel//3*434
            idx = (np.arange(414)*w//414)
            stamp = data[idx[:,None],idx]
            sheet[bottom:bottom+414,left:left+414] = mix(rgb('252b3c'),stamp[:,:,:3]*255,stamp[:,:,3])
            sheet[bottom-6:bottom-3,left:left+414] = lamp if panel<3 else light

    for i in range(2):
        r, t = profile(x,z,i)
        paint, mask = casing(r,t,i)
        render('enclosed_ring_'+('b' if i else 'a'),paint,mask,i)

    # Log spacing projects the ribs toward a distant bend; retain dark bays between them.
    r, t = profile(x-.06,z+.025,0)
    depth = -np.log(maximum(.001,r))/.42
    rib, mask = casing(.59+.44*(1-depth%1), t, 0)
    lines = abs((t*32+.5)%1-.5)
    wall = mix(dark, mid, .24+.17*cos(t*32*2*pi)+.39*(depth%1))
    wall += glow(lines,.032)[...,None]*lamp*.48
    far = mix(wall, rib, mask)
    far = mix(dark, far, minimum(.76,maximum(0,r)**.77))
    far += glow(r,.13)[...,None]*light*.29
    render('enclosed_far', far, panel=2)

    sky, drift, alpha = landscape(x,z,np.random.default_rng(798))
    render('open_far',sky,panel=3)
    # Clip the outside corners so these plates can float over the route vista.
    bevel = abs(x)+abs(z) < 1.83
    render('open_parallax',drift,alpha*bevel,4)

    # Fold two elongated hatches around a shared, solid spine.
    u = (abs(x)-.5)*2
    r, t = profile(u,z*1.21,0)
    paint, mask = casing(r,t,0)
    back, _ = casing(.68+.23*((abs(x)*1.7+abs(z)*1.4)%1), x*.19,1)
    gate = mix(back*.32+dark,paint,mask)
    gate = mix(gate,mid,abs(x)<.045)
    gate = mix(gate,light,abs(abs(x)-.041)<.005)
    gate = mix(gate,lamp,(abs(x)<.019)&(abs(z*8)%1<.32))
    render('fork_gate',gate,(mask|(r>.81)) & bevel,5)
    render('contact_sheet',sheet)


def flecks(canvas,x,z,rng,count,color):
    """Small distant particles; work in local windows only."""
    n = len(x)
    for j,i in rng.integers(8,n-8,(count,2)):
        s = np.s_[j-7:j+8,i-7:i+8]
        d = ((x[s]-x[j,i])**2+(z[s]-z[j,i])**2)**.5
        canvas[s] += glow(d,rng.uniform(.001,.006))[...,None]*color*rng.uniform(.16,.73)
