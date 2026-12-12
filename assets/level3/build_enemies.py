"""Procedural Blender blood-level enemy sprites for Level 3 (ART-L3E).

Renders three organic/biomech blood-level enemies (side view facing +X,
transparent RGBA 8-bit PNGs with wet highlights, crimson and bile-amber
accents, and dark outlines for readability over red backgrounds):
  - enemy_leech.png        (56x40)
  - enemy_clotter.png      (80x80)
  - enemy_vein_crawler.png (72x56)
  - enemies_contact.png    (all three at 1x and 3x)

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level3/build_enemies.py
"""
import math
import os
import struct
import sys
import tempfile
import zlib

import bpy
import numpy as np
from mathutils import Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
OUT_DIR = os.environ.get("LEVEL3_OUT") or SCRIPT_DIR

SEED = 3042

ASSETS = {
    "enemy_leech": {"kind": "sprite", "size": (56, 40)},
    "enemy_clotter": {"kind": "sprite", "size": (80, 80)},
    "enemy_vein_crawler": {"kind": "sprite", "size": (72, 56)},
}

CONTACT_SHEET_NAME = "enemies_contact"

STYLE = {
    "seed": SEED,
    "palette": {
        "crimson_deep": (0.28, 0.018, 0.036, 1.0),
        "crimson_mid": (0.64, 0.055, 0.088, 1.0),
        "crimson_bright": (0.94, 0.16, 0.21, 1.0),
        "crimson_joint": (0.88, 0.10, 0.14, 1.0),
        "vein_dark": (0.11, 0.012, 0.038, 1.0),
        "vein_purple": (0.24, 0.025, 0.11, 1.0),
        "chitin_dark": (0.09, 0.036, 0.048, 1.0),
        "chitin_mid": (0.22, 0.082, 0.095, 1.0),
        "chitin_edge": (0.40, 0.16, 0.15, 1.0),
        "bile_amber": (0.98, 0.66, 0.05, 1.0),
        "bile_hot": (1.00, 0.90, 0.28, 1.0),
        "bile_dark": (0.48, 0.24, 0.015, 1.0),
        "tooth_ivory": (0.92, 0.85, 0.66, 1.0),
        "tooth_root": (0.58, 0.44, 0.30, 1.0),
        "gullet_dark": (0.04, 0.005, 0.012, 1.0),
    },
    "materials": {
        "wet_crimson": {
            "color": "crimson_mid",
            "accent": "crimson_deep",
            "roughness": 0.12,
            "metallic": 0.0,
            "coat": 1.0,
            "coat_roughness": 0.05,
            "subsurface": 0.18,
            "noise_scale": 6.5,
            "emission": 0.04,
            "emission_color": "crimson_mid",
        },
        "glossy_crimson": {
            "color": "crimson_bright",
            "accent": "crimson_mid",
            "roughness": 0.09,
            "metallic": 0.0,
            "coat": 1.0,
            "coat_roughness": 0.04,
            "subsurface": 0.24,
            "noise_scale": 8.0,
            "emission": 0.10,
            "emission_color": "crimson_bright",
        },
        "deep_flesh": {
            "color": "crimson_deep",
            "accent": "vein_dark",
            "roughness": 0.18,
            "metallic": 0.0,
            "coat": 0.85,
            "coat_roughness": 0.08,
            "subsurface": 0.08,
            "noise_scale": 5.5,
            "emission": 0.0,
            "emission_color": "crimson_deep",
        },
        "vein": {
            "color": "vein_dark",
            "accent": "vein_purple",
            "roughness": 0.14,
            "metallic": 0.05,
            "coat": 0.95,
            "coat_roughness": 0.06,
            "subsurface": 0.05,
            "noise_scale": 9.0,
            "emission": 0.0,
            "emission_color": "vein_purple",
        },
        "vein_joint": {
            "color": "crimson_joint",
            "accent": "crimson_bright",
            "roughness": 0.10,
            "metallic": 0.0,
            "coat": 1.0,
            "coat_roughness": 0.04,
            "subsurface": 0.20,
            "noise_scale": 7.0,
            "emission": 0.45,
            "emission_color": "crimson_bright",
        },
        "chitin": {
            "color": "chitin_mid",
            "accent": "chitin_dark",
            "roughness": 0.20,
            "metallic": 0.22,
            "coat": 0.90,
            "coat_roughness": 0.08,
            "subsurface": 0.02,
            "noise_scale": 7.5,
            "emission": 0.0,
            "emission_color": "chitin_dark",
        },
        "chitin_dark": {
            "color": "chitin_dark",
            "accent": "vein_dark",
            "roughness": 0.24,
            "metallic": 0.28,
            "coat": 0.80,
            "coat_roughness": 0.10,
            "subsurface": 0.0,
            "noise_scale": 6.0,
            "emission": 0.0,
            "emission_color": "chitin_dark",
        },
        "bile_glow": {
            "color": "bile_amber",
            "accent": "bile_dark",
            "roughness": 0.10,
            "metallic": 0.0,
            "coat": 1.0,
            "coat_roughness": 0.04,
            "subsurface": 0.15,
            "noise_scale": 6.0,
            "emission": 2.4,
            "emission_color": "bile_amber",
        },
        "bile_hot": {
            "color": "bile_hot",
            "accent": "bile_amber",
            "roughness": 0.08,
            "metallic": 0.0,
            "coat": 1.0,
            "coat_roughness": 0.03,
            "subsurface": 0.10,
            "noise_scale": 5.0,
            "emission": 4.2,
            "emission_color": "bile_hot",
        },
        "tooth": {
            "color": "tooth_ivory",
            "accent": "tooth_root",
            "roughness": 0.22,
            "metallic": 0.04,
            "coat": 0.75,
            "coat_roughness": 0.10,
            "subsurface": 0.04,
            "noise_scale": 10.0,
            "emission": 0.45,
            "emission_color": "tooth_ivory",
        },
        "gullet": {
            "color": "gullet_dark",
            "accent": "vein_dark",
            "roughness": 0.35,
            "metallic": 0.0,
            "coat": 0.4,
            "coat_roughness": 0.15,
            "subsurface": 0.0,
            "noise_scale": 5.0,
            "emission": 0.0,
            "emission_color": "gullet_dark",
        },
    },
    "shading": {
        "world_color": (0.04, 0.008, 0.012, 1.0),
        "world_strength": 0.45,
        "key_energy": 4.2,
        "key_color": (1.0, 0.88, 0.84),
        "fill_energy": 1.5,
        "fill_color": (0.85, 0.48, 0.38),
        "rim_energy": 2.8,
        "rim_color": (1.0, 0.82, 0.55),
        "glint_energy": 140.0,
        "glint_color": (1.0, 0.96, 0.90),
    },
    "render": {
        "engine": "BLENDER_EEVEE_NEXT",
        "samples": 8,
        "supersample": 2,
    },
    "camera": {
        "distance": 18.0,
        "margin": 1.18,
    },
    "outline": {
        "enabled": True,
        "rgba": (16, 3, 7, 255),
        "alpha_threshold": 48,
        "interior_alpha_floor": 220,
    },
    "contact_sheet": {
        "width": 920,
        "height": 420,
        "bg_red": (76, 12, 18, 255),
        "bg_dark": (18, 6, 10, 255),
        "frame_border": (140, 36, 44, 255),
        "label_color": (250, 224, 150, 255),
        "sub_label_color": (235, 165, 160, 255),
        "scale_large": 3,
    },
}

MATS = {}
RENDER_CACHE = {}


# ---------------------------------------------------------------------------
# Minimal PNG read/write (pure stdlib + numpy, 8-bit RGBA)
# ---------------------------------------------------------------------------

def _png_chunk(tag, body):
    return struct.pack(">I", len(body)) + tag + body + struct.pack(">I", zlib.crc32(tag + body) & 0xFFFFFFFF)


def write_png(path, arr):
    """Write an (H, W, 4) uint8 numpy array to an 8-bit RGBA PNG."""
    h, w, c = arr.shape
    assert c == 4 and arr.dtype == np.uint8
    raw = bytearray()
    for y in range(h):
        raw.append(0)
        raw.extend(arr[y].tobytes())
    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    data = b"\x89PNG\r\n\x1a\n"
    data += _png_chunk(b"IHDR", ihdr)
    data += _png_chunk(b"IDAT", zlib.compress(bytes(raw), level=6))
    data += _png_chunk(b"IEND", b"")
    os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
    with open(path, "wb") as f:
        f.write(data)


def read_png_rgba(path):
    """Read an 8-bit RGBA non-interlaced PNG into an (H, W, 4) uint8 numpy array."""
    with open(path, "rb") as f:
        data = f.read()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError("not a PNG: " + path)
    pos, idat = 8, []
    w = h = depth = ctype = None
    while pos < len(data):
        (n,) = struct.unpack(">I", data[pos:pos + 4])
        typ = data[pos + 4:pos + 8]
        body = data[pos + 8:pos + 8 + n]
        pos += 12 + n
        if typ == b"IHDR":
            w, h, depth, ctype, _, _, _ = struct.unpack(">IIBBBBB", body)
        elif typ == b"IDAT":
            idat.append(body)
        elif typ == b"IEND":
            break
    assert ctype == 6 and depth == 8
    raw = zlib.decompress(b"".join(idat))
    stride = w * 4
    out = np.zeros((h, stride), dtype=np.uint8)
    prev = bytearray(stride)
    idx = 0
    for y in range(h):
        ft = raw[idx]
        line = bytearray(raw[idx + 1:idx + 1 + stride])
        idx += 1 + stride
        if ft == 1:
            for x in range(4, stride):
                line[x] = (line[x] + line[x - 4]) & 255
        elif ft == 2:
            for x in range(stride):
                line[x] = (line[x] + prev[x]) & 255
        elif ft == 3:
            for x in range(stride):
                left = line[x - 4] if x >= 4 else 0
                line[x] = (line[x] + ((left + prev[x]) >> 1)) & 255
        elif ft == 4:
            for x in range(stride):
                a = line[x - 4] if x >= 4 else 0
                b = prev[x]
                c = prev[x - 4] if x >= 4 else 0
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                pr = a if (pa <= pb and pa <= pc) else (b if pb <= pc else c)
                line[x] = (line[x] + pr) & 255
        out[y] = np.frombuffer(line, dtype=np.uint8)
        prev = line
    return out.reshape((h, w, 4))


# ---------------------------------------------------------------------------
# Blender scene, materials, geometry primitives
# ---------------------------------------------------------------------------

def reset_scene():
    MATS.clear()
    scene = bpy.context.scene
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for datablocks in (bpy.data.meshes, bpy.data.curves, bpy.data.cameras, bpy.data.lights, bpy.data.materials):
        for block in list(datablocks):
            datablocks.remove(block)
    scene.camera = None
    scene.render.engine = STYLE["render"]["engine"]
    if hasattr(scene, "eevee"):
        scene.eevee.taa_render_samples = STYLE["render"]["samples"]
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    scene.render.film_transparent = True
    if scene.world:
        scene.world.use_nodes = True
        bg = scene.world.node_tree.nodes.get("Background")
        if bg:
            bg.inputs["Color"].default_value = STYLE["shading"]["world_color"]
            bg.inputs["Strength"].default_value = STYLE["shading"]["world_strength"]
    try:
        scene.view_settings.view_transform = "Standard"
        scene.view_settings.look = "Medium High Contrast"
        scene.view_settings.exposure = 0.15
    except TypeError:
        pass
    return scene


def mat(key):
    if key in MATS:
        return MATS[key]
    spec = STYLE["materials"][key]
    pal = STYLE["palette"]
    m = bpy.data.materials.new("l3_" + key)
    m.use_nodes = True
    nodes = m.node_tree.nodes
    links = m.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    bsdf.inputs["Metallic"].default_value = spec["metallic"]
    bsdf.inputs["Roughness"].default_value = spec["roughness"]
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = spec["coat"]
    if "Coat Roughness" in bsdf.inputs:
        bsdf.inputs["Coat Roughness"].default_value = spec["coat_roughness"]
    if "Subsurface Weight" in bsdf.inputs:
        bsdf.inputs["Subsurface Weight"].default_value = spec["subsurface"]
    if "Emission Color" in bsdf.inputs:
        bsdf.inputs["Emission Color"].default_value = pal[spec["emission_color"]]
    if "Emission Strength" in bsdf.inputs:
        bsdf.inputs["Emission Strength"].default_value = spec["emission"]

    coord = nodes.new("ShaderNodeTexCoord")
    noise = nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = spec["noise_scale"]
    noise.inputs["Detail"].default_value = 3.5
    noise.inputs["Roughness"].default_value = 0.65

    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.28
    ramp.color_ramp.elements[0].color = pal[spec["accent"]]
    ramp.color_ramp.elements[1].position = 0.74
    ramp.color_ramp.elements[1].color = pal[spec["color"]]

    links.new(coord.outputs["Object"], noise.inputs["Vector"])
    links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
    links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])

    MATS[key] = m
    return m


def use_mat(obj, key):
    obj.data.materials.append(mat(key))


def smooth(obj):
    if obj.type == "MESH":
        for poly in obj.data.polygons:
            poly.use_smooth = True


def organicize(obj, seed, amount):
    if amount <= 0.0:
        return
    for v in obj.data.vertices:
        p = v.co
        n = (
            math.sin(p.x * 3.3 + seed)
            + math.sin(p.y * 4.1 + seed * 1.7)
            + math.sin(p.z * 4.9 + seed * 0.6)
            + math.sin((p.x + p.y - p.z) * 3.7 + seed * 2.1)
        ) * 0.25
        v.co = p * (1.0 + amount * n)
    obj.data.update()


def blob(name, loc, scale, material, seed=0.0, wobble=0.08, subdivisions=3, rot=(0.0, 0.0, 0.0)):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=subdivisions, radius=1.0, location=loc)
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    obj.rotation_euler = rot
    if wobble:
        organicize(obj, seed + SEED * 0.01, wobble)
    use_mat(obj, material)
    smooth(obj)
    return obj


def spike(name, loc, r1, r2, length, direction, material, vertices=12):
    bpy.ops.mesh.primitive_cone_add(
        vertices=vertices, radius1=r1, radius2=r2, depth=length, location=loc
    )
    obj = bpy.context.object
    obj.name = name
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = Vector(direction).normalized().to_track_quat("Z", "Y")
    use_mat(obj, material)
    smooth(obj)
    return obj


def torus_ring(name, loc, major_r, minor_r, direction, material, major_seg=24, minor_seg=10):
    bpy.ops.mesh.primitive_torus_add(
        major_segments=major_seg,
        minor_segments=minor_seg,
        major_radius=major_r,
        minor_radius=minor_r,
        location=loc,
    )
    obj = bpy.context.object
    obj.name = name
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = Vector(direction).normalized().to_track_quat("Z", "Y")
    use_mat(obj, material)
    smooth(obj)
    return obj


def tube(name, points, radius, material, cyclic=False, bevel_res=3):
    curve = bpy.data.curves.new(name, "CURVE")
    curve.dimensions = "3D"
    curve.resolution_u = 4
    curve.bevel_depth = radius
    curve.bevel_resolution = bevel_res
    spline = curve.splines.new("BEZIER")
    spline.bezier_points.add(len(points) - 1)
    for bp, co in zip(spline.bezier_points, points):
        bp.co = co
        bp.handle_left_type = "AUTO"
        bp.handle_right_type = "AUTO"
    spline.use_cyclic_u = cyclic
    obj = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(obj)
    use_mat(obj, material)
    return obj


def add_lights():
    sh = STYLE["shading"]

    def sun(name, energy, color, rot):
        data = bpy.data.lights.new(name, "SUN")
        data.energy = energy
        data.color = color
        obj = bpy.data.objects.new(name, data)
        obj.rotation_euler = rot
        bpy.context.collection.objects.link(obj)

    # Strong upper-front-left key for bold wet highlights facing the camera (-Y)
    sun("KeySun", sh["key_energy"], sh["key_color"], (math.radians(48), math.radians(-22), math.radians(-28)))
    # Warm lower fill so silhouettes stay rich and readable
    sun("FillSun", sh["fill_energy"], sh["fill_color"], (math.radians(-35), math.radians(32), math.radians(24)))
    # Crisp amber-warm rim from above/right to separate forms
    sun("RimSun", sh["rim_energy"], sh["rim_color"], (math.radians(70), math.radians(45), math.radians(150)))

    # Tight wet-glint point light in front-upper-left of subject
    pt = bpy.data.lights.new("WetGlint", "POINT")
    pt.energy = sh["glint_energy"]
    pt.color = sh["glint_color"]
    pt.shadow_soft_size = 0.25
    pt_obj = bpy.data.objects.new("WetGlint", pt)
    pt_obj.location = (-0.6, -4.2, 2.6)
    bpy.context.collection.objects.link(pt_obj)


def geometry_objects():
    return [o for o in bpy.context.scene.objects if o.type in {"MESH", "CURVE"}]


def xz_bounds(objects):
    bpy.context.view_layer.update()
    minx = minz = 1e9
    maxx = maxz = -1e9
    for obj in objects:
        for corner in obj.bound_box:
            p = obj.matrix_world @ Vector(corner)
            minx = min(minx, p.x)
            maxx = max(maxx, p.x)
            minz = min(minz, p.z)
            maxz = max(maxz, p.z)
    return minx, maxx, minz, maxz


# ---------------------------------------------------------------------------
# Post-processing: supersample downsample + dark outline
# ---------------------------------------------------------------------------

def downsample_premultiplied(arr, factor):
    """Area-average (H*f, W*f, 4) uint8 RGBA to (H, W, 4) using premultiplied alpha."""
    if factor == 1:
        return arr
    h, w, _ = arr.shape
    nh, nw = h // factor, w // factor
    f = arr.astype(np.float32) / 255.0
    rgb = f[:, :, :3] * f[:, :, 3:4]
    a = f[:, :, 3:4]
    rgb_ds = rgb.reshape(nh, factor, nw, factor, 3).mean(axis=(1, 3))
    a_ds = a.reshape(nh, factor, nw, factor, 1).mean(axis=(1, 3))
    out_rgb = np.where(a_ds > 1e-5, rgb_ds / np.maximum(a_ds, 1e-5), 0.0)
    out = np.concatenate([np.clip(out_rgb, 0.0, 1.0), np.clip(a_ds, 0.0, 1.0)], axis=2)
    return np.round(out * 255.0).astype(np.uint8)


def apply_dark_outline(arr):
    """Add a 1px dark silhouette outline so sprites read over red backgrounds."""
    if not STYLE["outline"]["enabled"]:
        return arr
    h, w, _ = arr.shape
    thresh = STYLE["outline"]["alpha_threshold"]
    outline_rgba = np.array(STYLE["outline"]["rgba"], dtype=np.uint8)
    mask = arr[:, :, 3] >= thresh

    dilated = mask.copy()
    for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
        shifted = np.zeros_like(mask)
        sy0 = max(0, dy)
        sy1 = h + min(0, dy)
        sx0 = max(0, dx)
        sx1 = w + min(0, dx)
        shifted[sy0:sy1, sx0:sx1] = mask[sy0 - dy:sy1 - dy, sx0 - dx:sx1 - dx]
        dilated |= shifted

    border = dilated & (~mask)
    out = arr.copy()
    # Solidify near-opaque edge pixels slightly against outline, then paint 1px dark outline
    out[border] = outline_rgba
    # Clean stray sub-threshold alpha outside the outline
    outside = ~dilated
    out[outside] = 0
    return out


def render_sprite(name):
    width, height = ASSETS[name]["size"]
    ss = STYLE["render"]["supersample"]
    scene = bpy.context.scene
    scene.render.resolution_x = width * ss
    scene.render.resolution_y = height * ss
    scene.render.resolution_percentage = 100

    minx, maxx, minz, maxz = xz_bounds(geometry_objects())
    cx = (minx + maxx) * 0.5
    cz = (minz + maxz) * 0.5
    aspect = width / float(height)
    margin = STYLE["camera"]["margin"]
    ortho = max((maxx - minx) * margin, (maxz - minz) * margin * aspect)

    cam_data = bpy.data.cameras.new(name + "_cam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = ortho
    cam_data.clip_start = 0.1
    cam_data.clip_end = 100.0
    cam_obj = bpy.data.objects.new(name + "_cam", cam_data)
    cam_obj.location = (cx, -STYLE["camera"]["distance"], cz)
    cam_obj.rotation_euler = (math.radians(90.0), 0.0, 0.0)
    bpy.context.collection.objects.link(cam_obj)
    scene.camera = cam_obj

    add_lights()

    with tempfile.NamedTemporaryFile(suffix=".png", delete=False) as tf:
        tmp_path = tf.name
    try:
        scene.render.filepath = tmp_path
        bpy.ops.render.render(write_still=True)
        hi = read_png_rgba(tmp_path)
    finally:
        if os.path.exists(tmp_path):
            os.remove(tmp_path)

    arr = downsample_premultiplied(hi, ss)
    arr = apply_dark_outline(arr)

    out_path = os.path.join(OUT_DIR, name + ".png")
    write_png(out_path, arr)
    RENDER_CACHE[name] = arr
    print(f"level3 rendered {name} ({arr.shape[1]}x{arr.shape[0]}) -> {out_path}", flush=True)
    return arr


# ---------------------------------------------------------------------------
# Enemy Builders (all side view facing +X)
# ---------------------------------------------------------------------------

def build_enemy_leech():
    """56x40 segmented glistening leech with a ring-toothed mouth facing +X."""
    reset_scene()

    # S-curved body spine from tail (-X) to head (+X)
    seg_specs = [
        # (x, z, rx, ry, rz, mat_key, seed)
        (-1.68, -0.06, 0.26, 0.24, 0.24, "deep_flesh", 1.1),
        (-1.32, -0.18, 0.34, 0.32, 0.34, "wet_crimson", 2.2),
        (-0.88, -0.20, 0.42, 0.40, 0.44, "glossy_crimson", 3.3),
        (-0.38, -0.04, 0.48, 0.46, 0.52, "wet_crimson", 4.4),
        (0.14, 0.14, 0.50, 0.48, 0.54, "glossy_crimson", 5.5),
        (0.64, 0.18, 0.46, 0.45, 0.50, "wet_crimson", 6.6),
        (1.08, 0.08, 0.42, 0.42, 0.46, "glossy_crimson", 7.7),
    ]
    for idx, (x, z, rx, ry, rz, mk, sd) in enumerate(seg_specs):
        blob(f"leech_seg_{idx}", (x, 0.0, z), (rx, ry, rz), mk, seed=sd, wobble=0.05, subdivisions=3)
        # Dark intersegmental vein crease ring between segments
        if idx > 0:
            px, pz = seg_specs[idx - 1][0], seg_specs[idx - 1][1]
            mx, mz = (x + px) * 0.5, (z + pz) * 0.5
            r_ring = min(rz, seg_specs[idx - 1][4]) * 0.88
            torus_ring(
                f"leech_crease_{idx}",
                (mx, 0.0, mz),
                r_ring,
                0.055,
                (x - px, 0.0, z - pz),
                "vein",
            )

    # Dorsal bile-amber bioluminescent pores / sensory spots along upper flank
    pore_coords = [
        (-0.88, -0.34, 0.12, 0.09),
        (-0.36, -0.40, 0.28, 0.11),
        (0.16, -0.42, 0.46, 0.12),
        (0.66, -0.39, 0.46, 0.11),
    ]
    for idx, (px, py, pz, pr) in enumerate(pore_coords):
        blob(f"leech_pore_rim_{idx}", (px, py + 0.04, pz), (pr * 1.35, pr * 0.6, pr * 1.25), "vein", seed=idx, wobble=0.04, subdivisions=2)
        blob(f"leech_pore_{idx}", (px, py, pz), (pr, pr * 0.65, pr * 0.9), "bile_glow", seed=idx + 10, wobble=0.03, subdivisions=2)

    # Subtle trailing tail sucker disc at -X
    torus_ring("leech_tail_sucker", (-1.86, 0.0, -0.02), 0.16, 0.06, (-1.0, 0.0, 0.15), "deep_flesh")

    # Flared ring-toothed oral sucker at +X (angled slightly toward -Y so ring of teeth reads clearly)
    mouth_dir = Vector((0.72, -0.69, -0.05)).normalized()
    mouth_center = Vector((1.44, -0.10, 0.02))
    torus_ring("leech_mouth_lip", mouth_center, 0.44, 0.14, mouth_dir, "deep_flesh", major_seg=28, minor_seg=12)
    torus_ring("leech_mouth_inner", mouth_center + mouth_dir * 0.04, 0.34, 0.08, mouth_dir, "vein", major_seg=24, minor_seg=10)
    # Dark recessed gullet behind the ring
    blob("leech_gullet", mouth_center - mouth_dir * 0.05, (0.30, 0.32, 0.36), "gullet", wobble=0.0, subdivisions=2)
    # Bile-amber venom glint deep in the gullet
    blob("leech_saliva", mouth_center + mouth_dir * 0.03, (0.11, 0.11, 0.11), "bile_hot", wobble=0.03, subdivisions=2)

    # Ring of 10 sharp ivory teeth around the oral sucker
    up_ref = Vector((0.0, 0.0, 1.0))
    u_axis = mouth_dir.cross(up_ref).normalized()
    v_axis = u_axis.cross(mouth_dir).normalized()
    num_teeth = 10
    for i in range(num_teeth):
        ang = i * math.tau / num_teeth
        radial = u_axis * math.cos(ang) + v_axis * math.sin(ang)
        t_pos = mouth_center + radial * 0.31 + mouth_dir * 0.20
        t_dir = (mouth_dir * 0.85 - radial * 0.45).normalized()
        spike(f"leech_tooth_{i}", t_pos, 0.09, 0.012, 0.28, t_dir, "tooth", vertices=10)

    return render_sprite("enemy_leech")


def build_enemy_clotter():
    """80x80 swollen pulsing blood sac with dark veins, about to burst, facing +X."""
    reset_scene()

    # Main swollen bulbous blood sac (slightly pear/rupture-bulged toward +X)
    blob("clotter_core", (-0.06, 0.0, 0.0), (1.28, 1.06, 1.24), "wet_crimson", seed=11.0, wobble=0.09, subdivisions=4)
    # Forward-right tense swelling lobe (gives clear +X pressure direction)
    blob("clotter_bulge", (0.58, -0.14, 0.04), (0.86, 0.78, 0.88), "glossy_crimson", seed=14.2, wobble=0.07, subdivisions=4)
    # Upper and lower pressurized sacs
    blob("clotter_lobe_top", (-0.18, -0.06, 0.74), (0.72, 0.66, 0.62), "glossy_crimson", seed=17.5, wobble=0.08, subdivisions=3)
    blob("clotter_lobe_bot", (-0.22, -0.06, -0.72), (0.70, 0.64, 0.60), "deep_flesh", seed=21.3, wobble=0.08, subdivisions=3)

    # Trailing clot tendrils on the -X side (reinforces +X facing)
    tendril_paths = [
        [(-0.95, 0.05, 0.36), (-1.38, 0.02, 0.48), (-1.66, 0.0, 0.34)],
        [(-1.02, -0.04, 0.02), (-1.45, -0.06, -0.04), (-1.72, -0.04, -0.16)],
        [(-0.92, 0.04, -0.38), (-1.32, 0.02, -0.54), (-1.58, 0.0, -0.44)],
    ]
    for idx, pts in enumerate(tendril_paths):
        tube(f"clotter_tendril_{idx}", pts, 0.095 - idx * 0.01, "deep_flesh", cyclic=False)

    # Thick branching dark veins hugging the front (-Y) surface of the sac
    vein_paths = [
        [(-1.05, -0.62, 0.20), (-0.42, -1.04, 0.42), (0.28, -1.02, 0.52), (0.88, -0.78, 0.38)],
        [(-0.98, -0.68, -0.18), (-0.30, -1.10, -0.04), (0.36, -1.06, 0.06), (1.02, -0.74, 0.02)],
        [(-0.85, -0.74, -0.58), (-0.18, -1.02, -0.54), (0.48, -0.92, -0.46), (0.94, -0.64, -0.32)],
        [(-0.34, -1.08, 0.02), (-0.08, -1.04, 0.66), (0.16, -0.82, 1.06)],
        [(-0.26, -1.08, -0.12), (0.04, -1.02, -0.68), (0.26, -0.76, -1.04)],
        [(0.34, -1.04, 0.10), (0.64, -0.94, 0.56), (0.86, -0.66, 0.78)],
    ]
    for idx, pts in enumerate(vein_paths):
        tube(f"clotter_vein_{idx}", pts, 0.072 if idx < 3 else 0.052, "vein", cyclic=False)

    # Pressurized bile-amber blisters about to burst (concentrated toward +X front)
    blisters = [
        # (x, y, z, r, is_hot)
        (0.96, -0.58, 0.14, 0.30, True),
        (0.56, -0.86, 0.58, 0.24, True),
        (0.62, -0.84, -0.44, 0.23, False),
        (-0.08, -0.98, 0.18, 0.22, True),
        (-0.46, -0.84, -0.52, 0.19, False),
        (1.24, -0.26, -0.18, 0.20, False),
    ]
    for idx, (bx, by, bz, br, hot) in enumerate(blisters):
        # Dark stretched collar around each blister
        blob(f"clotter_blister_rim_{idx}", (bx * 0.95, by + 0.08, bz * 0.95), (br * 1.28, br * 0.75, br * 1.28), "vein", seed=idx + 30, wobble=0.05, subdivisions=2)
        blob(f"clotter_blister_{idx}", (bx, by, bz), (br, br * 0.85, br), "bile_glow", seed=idx + 40, wobble=0.04, subdivisions=3)
        if hot:
            blob(f"clotter_blister_core_{idx}", (bx + 0.04, by - br * 0.42, bz + 0.03), (br * 0.52, br * 0.45, br * 0.52), "bile_hot", seed=idx + 50, wobble=0.03, subdivisions=2)

    return render_sprite("enemy_clotter")


def build_enemy_vein_crawler():
    """72x56 chitinous crawler with vein-red joints and a spitting maw facing +X."""
    reset_scene()

    # Rear swollen crimson-veined abdomen tucked under back carapace
    blob("crawler_abdomen", (-1.18, 0.0, 0.04), (0.64, 0.52, 0.54), "wet_crimson", seed=61.0, wobble=0.06, subdivisions=3)
    tube(
        "crawler_abd_vein",
        [(-1.68, -0.28, 0.18), (-1.22, -0.52, 0.10), (-0.78, -0.46, -0.02)],
        0.048,
        "vein",
    )

    # Overlapping segmented dark chitin carapace plates along torso (-X to +X)
    plates = [
        # (x, z, rx, ry, rz, tilt_y, mat_key)
        (-0.98, 0.34, 0.56, 0.54, 0.34, 0.24, "chitin_dark"),
        (-0.34, 0.44, 0.62, 0.58, 0.38, 0.12, "chitin"),
        (0.32, 0.40, 0.58, 0.56, 0.36, -0.10, "chitin"),
        (0.86, 0.24, 0.46, 0.48, 0.32, -0.22, "chitin_dark"),
    ]
    for idx, (px, pz, rx, ry, rz, tilt, mk) in enumerate(plates):
        blob(
            f"crawler_plate_{idx}",
            (px, 0.0, pz),
            (rx, ry, rz),
            mk,
            seed=70.0 + idx * 3.1,
            wobble=0.04,
            subdivisions=3,
            rot=(0.0, tilt, 0.0),
        )
        # Dorsal chitin crest ridge
        spike(
            f"crawler_spine_{idx}",
            (px - 0.10, 0.0, pz + rz * 0.92),
            0.10,
            0.015,
            0.28,
            (-0.45, 0.0, 0.90),
            "chitin_dark",
            vertices=10,
        )

    # Glowing vein-red fleshy joints visible between carapace plates & along underbelly
    belly_joints = [
        (-0.66, -0.18, 0.20, 0.26, 0.36, 0.24),
        (-0.02, -0.20, 0.24, 0.28, 0.38, 0.26),
        (0.58, -0.18, 0.18, 0.24, 0.34, 0.22),
        (-0.20, -0.08, -0.06, 0.72, 0.44, 0.30),
    ]
    for idx, (jx, jy, jz, rx, ry, rz) in enumerate(belly_joints):
        blob(f"crawler_joint_core_{idx}", (jx, jy, jz), (rx, ry, rz), "vein_joint", seed=80 + idx, wobble=0.05, subdivisions=3)

    # 4 articulated legs (2 foreground at -Y, 2 background at +Y for depth) with vein-red joints
    leg_configs = [
        # (hip_x, hip_y, hip_z, knee_x, knee_y, knee_z, foot_x, foot_y, foot_z, is_front)
        (-0.78, -0.34, -0.08, -1.16, -0.50, -0.46, -1.42, -0.46, -1.10, True),
        (0.18, -0.36, -0.10, 0.42, -0.52, -0.48, 0.68, -0.46, -1.12, True),
        (-0.42, 0.32, -0.06, -0.62, 0.44, -0.42, -0.84, 0.40, -1.04, False),
        (0.54, 0.30, -0.08, 0.84, 0.42, -0.44, 1.08, 0.38, -1.02, False),
    ]
    for idx, (hx, hy, hz, kx, ky, kz, fx, fy, fz, is_front) in enumerate(leg_configs):
        leg_mat = "chitin" if is_front else "chitin_dark"
        # Upper femur & lower tibia chitin segments
        tube(f"crawler_femur_{idx}", [(hx, hy, hz), (kx, ky, kz)], 0.10, leg_mat)
        tube(f"crawler_tibia_{idx}", [(kx, ky, kz), (fx, fy, fz)], 0.08, leg_mat)
        # Sharp claw tip
        claw_dir = Vector((fx - kx, fy - ky, fz - kz)).normalized()
        spike(f"crawler_claw_{idx}", (fx, fy, fz), 0.075, 0.01, 0.26, claw_dir, "tooth", vertices=8)
        # Bright vein-red fleshy joint bulbs at hip and knee
        blob(f"crawler_hip_{idx}", (hx, hy, hz), (0.16, 0.15, 0.16), "vein_joint", wobble=0.04, subdivisions=2)
        blob(f"crawler_knee_{idx}", (kx, ky, kz), (0.15, 0.14, 0.15), "vein_joint", wobble=0.04, subdivisions=2)

    # Spitting maw at +X: open upper & lower hinged mandibles, fangs, glowing bile throat
    # Upper jaw
    tube("crawler_jaw_upper", [(0.88, -0.08, 0.24), (1.36, -0.10, 0.34), (1.70, -0.08, 0.18)], 0.12, "chitin")
    # Lower jaw
    tube("crawler_jaw_lower", [(0.84, -0.08, -0.12), (1.32, -0.10, -0.34), (1.66, -0.08, -0.22)], 0.11, "chitin_dark")
    # Vein-red jaw hinge bulb
    blob("crawler_jaw_hinge", (0.88, -0.24, 0.04), (0.18, 0.14, 0.20), "vein_joint", wobble=0.04, subdivisions=2)

    # Ivory fangs lining upper and lower jaws
    fangs = [
        ((1.34, -0.12, 0.22), (0.25, 0.0, -0.95)),
        ((1.58, -0.10, 0.12), (0.35, 0.0, -0.92)),
        ((1.30, -0.12, -0.22), (0.28, 0.0, 0.95)),
        ((1.54, -0.10, -0.14), (0.35, 0.0, 0.92)),
    ]
    for idx, (fpos, fdir) in enumerate(fangs):
        spike(f"crawler_fang_{idx}", fpos, 0.055, 0.008, 0.22, fdir, "tooth", vertices=8)

    # Glowing bile-amber spitting throat + poised acid globule
    blob("crawler_maw_throat", (1.16, -0.06, 0.02), (0.24, 0.22, 0.22), "bile_glow", wobble=0.04, subdivisions=2)
    blob("crawler_spit_orb", (1.58, -0.08, -0.01), (0.16, 0.15, 0.15), "bile_hot", wobble=0.05, subdivisions=3)

    # Cluster of glowing bile-amber eyes on upper head
    blob("crawler_eye_main", (1.02, -0.36, 0.30), (0.11, 0.09, 0.10), "bile_hot", wobble=0.02, subdivisions=2)
    blob("crawler_eye_sub", (0.82, -0.38, 0.34), (0.075, 0.06, 0.07), "bile_glow", wobble=0.02, subdivisions=2)

    return render_sprite("enemy_vein_crawler")


# ---------------------------------------------------------------------------
# Contact sheet (1x and 3x over blood-red and dark swatches)
# ---------------------------------------------------------------------------

FONT_5X7 = {
    "A": ("01110", "10001", "10001", "11111", "10001", "10001", "10001"),
    "B": ("11110", "10001", "10001", "11110", "10001", "10001", "11110"),
    "C": ("01111", "10000", "10000", "10000", "10000", "10000", "01111"),
    "D": ("11110", "10001", "10001", "10001", "10001", "10001", "11110"),
    "E": ("11111", "10000", "10000", "11110", "10000", "10000", "11111"),
    "F": ("11111", "10000", "10000", "11110", "10000", "10000", "10000"),
    "G": ("01111", "10000", "10000", "10111", "10001", "10001", "01110"),
    "H": ("10001", "10001", "10001", "11111", "10001", "10001", "10001"),
    "I": ("01110", "00100", "00100", "00100", "00100", "00100", "01110"),
    "K": ("10001", "10010", "10100", "11000", "10100", "10010", "10001"),
    "L": ("10000", "10000", "10000", "10000", "10000", "10000", "11111"),
    "M": ("10001", "11011", "10101", "10001", "10001", "10001", "10001"),
    "N": ("10001", "11001", "10101", "10011", "10001", "10001", "10001"),
    "O": ("01110", "10001", "10001", "10001", "10001", "10001", "01110"),
    "P": ("11110", "10001", "10001", "11110", "10000", "10000", "10000"),
    "R": ("11110", "10001", "10001", "11110", "10100", "10010", "10001"),
    "S": ("01111", "10000", "10000", "01110", "00001", "00001", "11110"),
    "T": ("11111", "00100", "00100", "00100", "00100", "00100", "00100"),
    "U": ("10001", "10001", "10001", "10001", "10001", "10001", "01110"),
    "V": ("10001", "10001", "10001", "10001", "10001", "01010", "00100"),
    "W": ("10001", "10001", "10001", "10001", "10101", "11011", "10001"),
    "X": ("10001", "01010", "00100", "00100", "00100", "01010", "10001"),
    "Y": ("10001", "01010", "00100", "00100", "00100", "00100", "00100"),
    "0": ("01110", "10001", "10011", "10101", "11001", "10001", "01110"),
    "1": ("00100", "01100", "00100", "00100", "00100", "00100", "01110"),
    "2": ("01110", "10001", "00001", "00110", "01000", "10000", "11111"),
    "3": ("11110", "00001", "00001", "01110", "00001", "00001", "11110"),
    "4": ("00010", "00110", "01010", "10010", "11111", "00010", "00010"),
    "5": ("11111", "10000", "11110", "00001", "00001", "10001", "01110"),
    "6": ("01110", "10000", "11110", "10001", "10001", "10001", "01110"),
    "7": ("11111", "00001", "00010", "00100", "01000", "01000", "01000"),
    "8": ("01110", "10001", "10001", "01110", "10001", "10001", "01110"),
    "9": ("01110", "10001", "10001", "01111", "00001", "00001", "01110"),
    "_": ("00000", "00000", "00000", "00000", "00000", "00000", "11111"),
    "-": ("00000", "00000", "00000", "11111", "00000", "00000", "00000"),
    " ": ("00000", "00000", "00000", "00000", "00000", "00000", "00000"),
}


def draw_text(canvas, x, y, text, color, scale=2):
    ch_h, ch_w = canvas.shape[:2]
    cx = x
    for ch in text.upper():
        glyph = FONT_5X7.get(ch, FONT_5X7[" "])
        for row_i, row in enumerate(glyph):
            for col_i, bit in enumerate(row):
                if bit == "1":
                    y0 = y + row_i * scale
                    x0 = cx + col_i * scale
                    if 0 <= y0 and y0 + scale <= ch_h and 0 <= x0 and x0 + scale <= ch_w:
                        canvas[y0:y0 + scale, x0:x0 + scale] = color
        cx += 6 * scale


def alpha_blit(canvas, sprite, x, y, scale=1):
    if scale > 1:
        sprite = np.repeat(np.repeat(sprite, scale, axis=0), scale, axis=1)
    sh, sw, _ = sprite.shape
    ch, cw, _ = canvas.shape
    if x < 0 or y < 0 or x + sw > cw or y + sh > ch:
        return
    dst = canvas[y:y + sh, x:x + sw].astype(np.float32) / 255.0
    src = sprite.astype(np.float32) / 255.0
    sa = src[:, :, 3:4]
    out_rgb = src[:, :, :3] * sa + dst[:, :, :3] * (1.0 - sa)
    out_a = sa + dst[:, :, 3:4] * (1.0 - sa)
    out = np.concatenate([np.clip(out_rgb, 0.0, 1.0), np.clip(out_a, 0.0, 1.0)], axis=2)
    canvas[y:y + sh, x:x + sw] = np.round(out * 255.0).astype(np.uint8)


def build_contact_sheet():
    cs = STYLE["contact_sheet"]
    w, h = cs["width"], cs["height"]
    canvas = np.zeros((h, w, 4), dtype=np.uint8)
    canvas[:, :] = cs["bg_dark"]

    # Header
    draw_text(canvas, 28, 20, "LEVEL 3 BLOOD ENEMIES - 1X AND 3X", cs["label_color"], scale=2)

    order = ("enemy_leech", "enemy_clotter", "enemy_vein_crawler")
    col_w = (w - 56) // 3
    scale_big = cs["scale_large"]

    for idx, key in enumerate(order):
        sprite = RENDER_CACHE[key]
        sh, sw = sprite.shape[:2]
        x0 = 28 + idx * col_w
        panel_w = col_w - 16
        # Blood-red preview panel to verify silhouette readability over red backgrounds
        panel_y0, panel_y1 = 56, h - 24
        canvas[panel_y0:panel_y1, x0:x0 + panel_w] = cs["bg_red"]
        # Panel border
        canvas[panel_y0:panel_y0 + 2, x0:x0 + panel_w] = cs["frame_border"]
        canvas[panel_y1 - 2:panel_y1, x0:x0 + panel_w] = cs["frame_border"]
        canvas[panel_y0:panel_y1, x0:x0 + 2] = cs["frame_border"]
        canvas[panel_y0:panel_y1, x0 + panel_w - 2:x0 + panel_w] = cs["frame_border"]

        # Title & size
        short_name = key.replace("enemy_", "").replace("_", " ").upper()
        draw_text(canvas, x0 + 12, panel_y0 + 12, f"{short_name} {sw}X{sh}", cs["label_color"], scale=1)

        # 3x centered in upper area
        bw, bh = sw * scale_big, sh * scale_big
        bx = x0 + (panel_w - bw) // 2
        by = panel_y0 + 36 + (240 - bh) // 2
        alpha_blit(canvas, sprite, bx, by, scale=scale_big)
        draw_text(canvas, x0 + 12, panel_y0 + 266, "3X", cs["sub_label_color"], scale=1)

        # 1x centered in lower swatch (half dark, half red)
        sx0 = x0 + 12
        sx1 = x0 + panel_w - 12
        sy0 = panel_y0 + 282
        sy1 = panel_y1 - 12
        mid_x = (sx0 + sx1) // 2
        canvas[sy0:sy1, sx0:mid_x] = cs["bg_dark"]
        canvas[sy0:sy1, mid_x:sx1] = cs["bg_red"]
        ox = x0 + (panel_w - sw) // 2
        oy = sy0 + ((sy1 - sy0) - sh) // 2
        alpha_blit(canvas, sprite, ox, oy, scale=1)
        draw_text(canvas, sx0 + 4, sy0 + 4, "1X", cs["sub_label_color"], scale=1)

    out_path = os.path.join(OUT_DIR, CONTACT_SHEET_NAME + ".png")
    write_png(out_path, canvas)
    print(f"level3 rendered {CONTACT_SHEET_NAME} ({w}x{h}) -> {out_path}", flush=True)
    return canvas


BUILDERS = {
    "enemy_leech": build_enemy_leech,
    "enemy_clotter": build_enemy_clotter,
    "enemy_vein_crawler": build_enemy_vein_crawler,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    for name, fn in BUILDERS.items():
        fn()
    build_contact_sheet()


if __name__ == "__main__":
    main()
