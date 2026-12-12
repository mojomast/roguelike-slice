"""Procedural Blender Level 4 toon/cel enemy sprites (ART-L4E5).

Imports shared PNG I/O, downsampling, bounds, and contact-sheet text/blitting
helpers from assets/level3/build_enemies.py (read-only).

Renders three flat-shaded TOON enemies (side view facing +X, matching
enemy_sniper and existing enemy pipelines so SkinnedSprite flip_h faces them
left in-game; transparent RGBA 8-bit PNGs with heavy black ink outlines,
3-tone cel shading, saturated fills, and Ben-Day halftone dot shading):
  - enemy_glue_gunner.png    (48x44) -> assets/level4/ and assets/level1/extras/
  - enemy_scribble_wisp.png  (48x44) -> assets/level4/ and assets/level1/extras/
  - enemy_origami_crane.png  (48x44) -> assets/level4/ and assets/level1/extras/
  - enemies_e_contact.png    (all three at 1x and 3x) -> assets/level4/

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level4/build_enemies_e.py
"""
import math
import os
import sys
import tempfile

import bpy
import numpy as np
from mathutils import Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
LEVEL3_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "level3"))
if LEVEL3_DIR not in sys.path:
    sys.path.insert(0, LEVEL3_DIR)

import build_enemies as l3  # noqa: E402

if os.environ.get("LEVEL4_OUT"):
    OUT_DIR = os.environ["LEVEL4_OUT"]
    EXTRAS_DIR = os.environ.get("LEVEL1_EXTRAS_OUT") or os.path.join(OUT_DIR, "extras")
else:
    OUT_DIR = SCRIPT_DIR
    EXTRAS_DIR = os.environ.get("LEVEL1_EXTRAS_OUT") or os.path.abspath(
        os.path.join(SCRIPT_DIR, "..", "level1", "extras")
    )

SEED = 4045

ASSETS = {
    "enemy_glue_gunner": {"kind": "sprite", "size": (48, 44)},
    "enemy_scribble_wisp": {"kind": "sprite", "size": (48, 44)},
    "enemy_origami_crane": {"kind": "sprite", "size": (48, 44)},
}

CONTACT_SHEET_NAME = "enemies_e_contact"

STYLE = {
    "seed": SEED,
    "palette": {
        "ink": "#120e1f",
        "hot_pink": "#ff3b9a",
        "hot_pink_bright": "#ff85c8",
        "sunny_yellow": "#ffd83b",
        "sunny_yellow_bright": "#fff394",
        "cyan": "#25e0ff",
        "cyan_bright": "#9ef4ff",
        "violet": "#7f4dff",
        "violet_deep": "#4c25b8",
        "orange_pop": "#ff7a2b",
        "paper_cream": "#fffbf0",
        "paper_tint": "#e6f7ff",
        "glue_white": "#f4fbff",
        "eye_white": "#ffffff",
        "eye_pupil": "#120e1f",
    },
    "tones": {
        "shadow": 0.48,
        "midtone": 1.00,
        "highlight": 1.28,
        "shadow_stop": 0.28,
        "mid_stop": 0.50,
        "high_stop": 0.74,
    },
    "materials": {
        "roughness": 0.80,
        "metallic": 0.0,
        "specular": 0.16,
    },
    "outline": {
        "mesh_thickness": 0.048,
        "post_enabled": True,
        "post_alpha_threshold": 96,
        "post_rgba": (18, 14, 31, 255),
    },
    "halftone": {
        "enabled": True,
        "pitch": 6,
        "dot_radius": 1.75,
        "luma_min": 0.14,
        "luma_max": 0.58,
        "darken": 0.72,
    },
    "lighting": {
        "key_energy": 820.0,
        "key_loc": (4.5, -9.5, 6.2),
        "fill_energy": 280.0,
        "fill_loc": (-5.5, -8.5, -3.5),
        "world_strength": 0.26,
        "world_color": "#b4e8ff",
    },
    "render": {
        "engine": "BLENDER_EEVEE_NEXT",
        "samples": 8,
        "supersample": 4,
        "view_transform": "Standard",
        "look": "None",
    },
    "camera": {
        "distance": 16.0,
        "margin": 1.16,
    },
    "contact_sheet": {
        "width": 780,
        "height": 340,
        "scale_large": 3,
        "bg_outer": (22, 18, 38, 255),
        "panel_sky": (118, 212, 255, 255),
        "panel_dot": (86, 184, 240, 255),
        "swatch_dark": (14, 10, 28, 255),
        "swatch_busy": (255, 114, 186, 255),
        "frame_border": (18, 14, 31, 255),
        "label_color": (255, 244, 168, 255),
        "panel_label_color": (18, 14, 31, 255),
        "sub_label_color": (255, 255, 255, 255),
    },
}

RENDER_CACHE = {}


# ---------------------------------------------------------------------------
# Color & Toon Shader Helpers
# ---------------------------------------------------------------------------

def srgb_channel(value):
    value /= 255.0
    return value / 12.92 if value <= 0.04045 else ((value + 0.055) / 1.055) ** 2.4


def color_hex(key_or_hex):
    value = STYLE["palette"].get(key_or_hex, key_or_hex).lstrip("#")
    return tuple(srgb_channel(int(value[i:i + 2], 16)) for i in (0, 2, 4)) + (1.0,)


def shade_rgba(color, factor):
    if factor <= 1.0:
        return tuple(c * factor for c in color[:3]) + (1.0,)
    return tuple(c + (1.0 - c) * min(1.0, (factor - 1.0) / 0.35) for c in color[:3]) + (1.0,)


def reset_scene():
    if bpy.context.object and bpy.context.object.mode != "OBJECT":
        bpy.ops.object.mode_set(mode="OBJECT")
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for datablocks in (bpy.data.meshes, bpy.data.curves, bpy.data.materials, bpy.data.cameras, bpy.data.lights):
        for block in list(datablocks):
            if block.users == 0:
                datablocks.remove(block)

    scene = bpy.context.scene
    scene.render.engine = STYLE["render"]["engine"]
    if hasattr(scene, "eevee"):
        scene.eevee.taa_render_samples = STYLE["render"]["samples"]
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    scene.render.film_transparent = True
    scene.view_settings.view_transform = STYLE["render"]["view_transform"]
    scene.view_settings.look = STYLE["render"]["look"]
    scene.view_settings.exposure = 0.0
    scene.view_settings.gamma = 1.0

    world = scene.world
    if world is None:
        world = bpy.data.worlds.new("Level4ToonWorldE")
        scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg is not None:
        bg.inputs["Color"].default_value = color_hex(STYLE["lighting"]["world_color"])
        bg.inputs["Strength"].default_value = STYLE["lighting"]["world_strength"]


def make_toon_material(name, color_key):
    base = color_hex(color_key)
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    shader_rgb = nodes.new("ShaderNodeShaderToRGB")
    ramp = nodes.new("ShaderNodeValToRGB")
    bsdf.inputs["Base Color"].default_value = base
    bsdf.inputs["Roughness"].default_value = STYLE["materials"]["roughness"]
    bsdf.inputs["Metallic"].default_value = STYLE["materials"]["metallic"]
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = STYLE["materials"]["specular"]

    tones = STYLE["tones"]
    cr = ramp.color_ramp
    cr.interpolation = "CONSTANT"
    cr.elements.remove(cr.elements[1])
    first = cr.elements[0]
    first.position = tones["shadow_stop"]
    first.color = shade_rgba(base, tones["shadow"])
    mid = cr.elements.new(tones["mid_stop"])
    mid.color = shade_rgba(base, tones["midtone"])
    high = cr.elements.new(tones["high_stop"])
    high.color = shade_rgba(base, tones["highlight"])

    links.new(bsdf.outputs["BSDF"], shader_rgb.inputs["Shader"])
    links.new(shader_rgb.outputs["Color"], ramp.inputs["Fac"])
    links.new(ramp.outputs["Color"], out.inputs["Surface"])
    return mat


def make_emission_material(name, color_key, strength=1.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    emission = nodes.new("ShaderNodeEmission")
    emission.inputs["Color"].default_value = color_hex(color_key)
    emission.inputs["Strength"].default_value = strength
    links.new(emission.outputs["Emission"], out.inputs["Surface"])
    return mat


def outline_material():
    existing = bpy.data.materials.get("ToonInkOutline")
    if existing:
        return existing
    mat = make_emission_material("ToonInkOutline", "ink", strength=1.0)
    if hasattr(mat, "use_backface_culling"):
        mat.use_backface_culling = True
    return mat


def get_mat(color_key, emission=False, strength=1.0):
    mat_name = f"{'emit' if emission else 'toon'}_{color_key}_{strength:.2f}"
    existing = bpy.data.materials.get(mat_name)
    if existing:
        return existing
    if emission:
        return make_emission_material(mat_name, color_key, strength=strength)
    return make_toon_material(mat_name, color_key)


def apply_scale(obj):
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.select_set(False)


def finish_mesh(obj, color_key, outline=True, thickness=None, emission=False, strength=1.0, smooth=False):
    mat = get_mat(color_key, emission=emission, strength=strength)
    for poly in obj.data.polygons:
        poly.use_smooth = smooth
    if obj.data.materials:
        obj.data.materials[0] = mat
    else:
        obj.data.materials.append(mat)
    if outline:
        obj.data.materials.append(outline_material())
        mod = obj.modifiers.new("InkOutline", "SOLIDIFY")
        mod.thickness = -abs(thickness if thickness is not None else STYLE["outline"]["mesh_thickness"])
        mod.offset = 0.0
        mod.use_flip_normals = True
        mod.material_offset = 1
        mod.use_even_offset = True
    return obj


# ---------------------------------------------------------------------------
# Procedural Geometry Primitives
# ---------------------------------------------------------------------------

def add_box(name, loc, dims, color_key, rot=(0.0, 0.0, 0.0), bevel=0.0, outline=True, thickness=None, emission=False):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc)
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = dims
    apply_scale(obj)
    obj.rotation_euler = rot
    if bevel > 0.0:
        bmod = obj.modifiers.new("Bevel", "BEVEL")
        bmod.width = bevel
        bmod.segments = 2
        bmod.limit_method = "NONE"
    return finish_mesh(obj, color_key, outline=outline, thickness=thickness, emission=emission)


def add_sphere(name, loc, scale, color_key, segs=20, rings=12, rot=(0.0, 0.0, 0.0),
               outline=True, thickness=None, emission=False, smooth=True):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, radius=1.0, location=loc)
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    apply_scale(obj)
    obj.rotation_euler = rot
    return finish_mesh(obj, color_key, outline=outline, thickness=thickness, emission=emission, smooth=smooth)


def add_cylinder(name, loc, radius, depth, color_key, axis="X", verts=16, rot=(0.0, 0.0, 0.0),
                 outline=True, thickness=None, emission=False, smooth=False):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=depth, location=loc)
    obj = bpy.context.object
    obj.name = name
    if axis == "X":
        obj.rotation_euler = (rot[0], rot[1] + math.pi * 0.5, rot[2])
    elif axis == "Y":
        obj.rotation_euler = (rot[0] + math.pi * 0.5, rot[1], rot[2])
    else:
        obj.rotation_euler = rot
    return finish_mesh(obj, color_key, outline=outline, thickness=thickness, emission=emission, smooth=smooth)


def add_cone(name, loc, r1, r2, depth, color_key, axis="X", verts=16, rot=(0.0, 0.0, 0.0),
             outline=True, thickness=None, emission=False, smooth=False):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r1, radius2=r2, depth=depth, location=loc)
    obj = bpy.context.object
    obj.name = name
    if axis == "X":
        obj.rotation_euler = (rot[0], rot[1] + math.pi * 0.5, rot[2])
    elif axis == "Y":
        obj.rotation_euler = (rot[0] + math.pi * 0.5, rot[1], rot[2])
    else:
        obj.rotation_euler = rot
    return finish_mesh(obj, color_key, outline=outline, thickness=thickness, emission=emission, smooth=smooth)


def add_prism_xz(name, points_xz, depth, color_key, y_center=0.0, rot=(0.0, 0.0, 0.0),
                 outline=True, thickness=None, emission=False):
    n = len(points_xz)
    half = depth * 0.5
    verts = [(x, -half, z) for x, z in points_xz] + [(x, half, z) for x, z in points_xz]
    faces = [
        list(range(n)),
        list(range(2 * n - 1, n - 1, -1)),
    ]
    for i in range(n):
        j = (i + 1) % n
        faces.append([i, j, n + j, n + i])
    mesh = bpy.data.meshes.new(name + "_mesh")
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = (0.0, y_center, 0.0)
    obj.rotation_euler = rot
    return finish_mesh(obj, color_key, outline=outline, thickness=thickness, emission=emission)


def add_tube_path(name, points, radius, color_key, bevel_res=3, outline=True, thickness=None,
                  emission=False, smooth=True):
    """Create a 3D cartoon stroke tube along a polyline, converted to mesh for solidify ink outline."""
    curve_data = bpy.data.curves.new(name + "_curve", type="CURVE")
    curve_data.dimensions = "3D"
    curve_data.bevel_depth = radius
    curve_data.bevel_resolution = bevel_res
    curve_data.use_fill_caps = True
    spline = curve_data.splines.new("POLY")
    spline.points.add(len(points) - 1)
    for idx, pt in enumerate(points):
        spline.points[idx].co = (pt[0], pt[1], pt[2], 1.0)
    curve_obj = bpy.data.objects.new(name, curve_data)
    bpy.context.collection.objects.link(curve_obj)
    bpy.context.view_layer.objects.active = curve_obj
    curve_obj.select_set(True)
    bpy.ops.object.convert(target="MESH")
    mesh_obj = bpy.context.object
    mesh_obj.select_set(False)
    return finish_mesh(mesh_obj, color_key, outline=outline, thickness=thickness, emission=emission, smooth=smooth)


def add_lights():
    lt = STYLE["lighting"]
    key_data = bpy.data.lights.new("ToonKey", type="AREA")
    key_data.energy = lt["key_energy"]
    key_data.size = 4.0
    key_obj = bpy.data.objects.new("ToonKey", key_data)
    key_obj.location = lt["key_loc"]
    direction = Vector((0.0, 0.0, 0.0)) - key_obj.location
    key_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    bpy.context.collection.objects.link(key_obj)

    fill_data = bpy.data.lights.new("ToonFill", type="AREA")
    fill_data.energy = lt["fill_energy"]
    fill_data.size = 6.0
    fill_obj = bpy.data.objects.new("ToonFill", fill_data)
    fill_obj.location = lt["fill_loc"]
    fdir = Vector((0.0, 0.0, 0.0)) - fill_obj.location
    fill_obj.rotation_euler = fdir.to_track_quat("-Z", "Y").to_euler()
    bpy.context.collection.objects.link(fill_obj)


# ---------------------------------------------------------------------------
# Post-Processing: Halftone Dots + Downsample + Heavy Black Ink Outline
# ---------------------------------------------------------------------------

def apply_halftone_dots(arr):
    """Apply subtle comic Ben-Day halftone dots to shaded regions at supersampled resolution."""
    ht = STYLE["halftone"]
    if not ht["enabled"]:
        return arr
    h, w, _ = arr.shape
    f = arr.astype(np.float32) / 255.0
    alpha = f[:, :, 3]
    luma = 0.299 * f[:, :, 0] + 0.587 * f[:, :, 1] + 0.114 * f[:, :, 2]

    pitch = float(ht["pitch"])
    rad = float(ht["dot_radius"])
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    u = (xx + yy) * 0.70710678
    v = (xx - yy) * 0.70710678
    du = np.mod(u, pitch) - pitch * 0.5
    dv = np.mod(v, pitch) - pitch * 0.5
    dist = np.sqrt(du * du + dv * dv)

    in_dot = dist <= rad
    in_band = (alpha > 0.75) & (luma >= ht["luma_min"]) & (luma <= ht["luma_max"])
    mask = in_dot & in_band

    out = f.copy()
    out[mask, :3] *= ht["darken"]
    return np.round(np.clip(out, 0.0, 1.0) * 255.0).astype(np.uint8)


def apply_ink_outline(arr):
    """Add a crisp 1px heavy black ink silhouette contour around the sprite."""
    ol = STYLE["outline"]
    if not ol["post_enabled"]:
        return arr
    h, w, _ = arr.shape
    thresh = ol["post_alpha_threshold"]
    outline_rgba = np.array(ol["post_rgba"], dtype=np.uint8)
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
    out[border] = outline_rgba
    out[~dilated] = 0
    return out


def render_sprite(name):
    width, height = ASSETS[name]["size"]
    ss = STYLE["render"]["supersample"]
    scene = bpy.context.scene
    scene.render.resolution_x = width * ss
    scene.render.resolution_y = height * ss
    scene.render.resolution_percentage = 100

    objs = l3.geometry_objects()
    minx, maxx, minz, maxz = l3.xz_bounds(objs)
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
        hi = l3.read_png_rgba(tmp_path)
    finally:
        if os.path.exists(tmp_path):
            os.remove(tmp_path)

    hi = apply_halftone_dots(hi)
    arr = l3.downsample_premultiplied(hi, ss)
    arr = apply_ink_outline(arr)

    l4_path = os.path.join(OUT_DIR, name + ".png")
    ex_path = os.path.join(EXTRAS_DIR, name + ".png")
    l3.write_png(l4_path, arr)
    l3.write_png(ex_path, arr)
    RENDER_CACHE[name] = arr
    print(f"level4_e rendered {name} ({arr.shape[1]}x{arr.shape[0]}) -> {l4_path} & {ex_path}", flush=True)
    return arr


# ---------------------------------------------------------------------------
# Enemy Builders (all side view facing +X)
# ---------------------------------------------------------------------------

def build_enemy_glue_gunner():
    """Chunky cartoon squeeze-glue bottle turret with twist nozzle and 2-way sticky arc blobs."""
    reset_scene()

    # Plump white/cream school glue bottle body oriented horizontally facing +X
    add_box("glue_body", (-0.28, 0.0, 0.02), (1.38, 0.86, 1.24), "glue_white", bevel=0.22)

    # Rear flat bottle base cap (-X)
    add_box("glue_rear_base", (-0.98, 0.0, 0.02), (0.24, 0.78, 1.12), "violet", bevel=0.08)

    # Bright comic wraparound label band (hot pink + sunny yellow stripe)
    add_box("glue_label_pink", (-0.30, 0.0, 0.02), (0.76, 0.92, 1.06), "hot_pink", bevel=0.06)
    add_box("glue_label_yellow", (-0.30, -0.45, -0.26), (0.68, 0.08, 0.24), "sunny_yellow", outline=False)
    add_box("glue_label_badge", (-0.30, -0.46, -0.26), (0.28, 0.06, 0.14), "violet_deep", outline=False)

    # Stabilizer turret feet underneath so it reads as a parked glue lobber
    add_box("glue_foot_back", (-0.68, 0.0, -0.68), (0.34, 0.72, 0.24), "violet_deep", bevel=0.06)
    add_box("glue_foot_front", (0.14, 0.0, -0.68), (0.34, 0.72, 0.24), "violet_deep", bevel=0.06)

    # Threaded bottle neck collar + sunny-yellow twist cap (+X)
    add_cylinder("glue_neck", (0.48, 0.0, 0.02), 0.34, 0.24, "cyan", axis="X", verts=16)
    add_cylinder("glue_cap", (0.68, 0.0, 0.02), 0.30, 0.24, "sunny_yellow", axis="X", verts=14)

    # Tapered orange-pop applicator nozzle pointing +X
    add_cone("glue_nozzle", (1.06, 0.0, 0.02), 0.23, 0.07, 0.56, "orange_pop", axis="X", verts=16)
    add_sphere("glue_nozzle_tip", (1.34, 0.0, 0.02), (0.09, 0.09, 0.09), "sunny_yellow_bright",
               outline=False, emission=True)

    # Two sticky cyan glue blobs telegraphing the 2-way arc lob (upper & lower arcs)
    add_sphere("glue_blob_up", (1.16, -0.06, 0.52), (0.20, 0.18, 0.17), "cyan", thickness=0.036)
    add_sphere("glue_blob_up_hi", (1.20, -0.18, 0.56), (0.07, 0.05, 0.06), "cyan_bright",
               outline=False, emission=True)
    add_sphere("glue_blob_up_drip", (0.98, -0.04, 0.32), (0.10, 0.09, 0.09), "cyan", thickness=0.028)

    add_sphere("glue_blob_dn", (1.14, -0.06, -0.46), (0.19, 0.17, 0.16), "cyan", thickness=0.036)
    add_sphere("glue_blob_dn_hi", (1.18, -0.18, -0.42), (0.07, 0.05, 0.05), "cyan_bright",
               outline=False, emission=True)
    add_sphere("glue_blob_dn_drip", (0.96, -0.04, -0.26), (0.10, 0.09, 0.09), "cyan", thickness=0.028)

    # Expressive cartoon eyes + cheeky brow on the side facing +X
    add_sphere("glue_eye_l", (-0.42, -0.46, 0.22), (0.17, 0.08, 0.19), "eye_white", thickness=0.028)
    add_sphere("glue_eye_r", (-0.06, -0.46, 0.22), (0.17, 0.08, 0.19), "eye_white", thickness=0.028)
    add_sphere("glue_pupil_l", (-0.36, -0.52, 0.22), (0.08, 0.06, 0.09), "eye_pupil", outline=False, emission=True)
    add_sphere("glue_pupil_r", (0.00, -0.52, 0.22), (0.08, 0.06, 0.09), "eye_pupil", outline=False, emission=True)
    add_box("glue_brow", (-0.22, -0.52, 0.42), (0.64, 0.10, 0.10), "ink",
            rot=(0.0, math.radians(-10.0), 0.0), outline=False, emission=True)

    # Gloss highlight along top shoulder of bottle
    add_box("glue_top_hi", (-0.34, -0.36, 0.56), (0.58, 0.06, 0.09), "cyan_bright", outline=False, emission=True)

    return render_sprite("enemy_glue_gunner")


def build_enemy_scribble_wisp():
    """Wild cartoon scribble creature with tangled neon-ink loops, zigzag tail, and aimed front eye."""
    reset_scene()

    # Primary outer hot-pink scribble loop (figure-8 / coiled chaos)
    loop_pink = []
    steps = 28
    for i in range(steps + 1):
        t = (i / float(steps)) * 2.0 * math.pi
        x = 0.08 + 0.72 * math.cos(t) + 0.22 * math.sin(2.0 * t)
        z = 0.64 * math.sin(t) + 0.18 * math.cos(3.0 * t)
        y = 0.10 * math.sin(2.0 * t)
        loop_pink.append((x, y, z))
    add_tube_path("scribble_loop_pink", loop_pink, 0.125, "hot_pink", thickness=0.036)

    # Secondary inner violet scribble coil rotated for lively depth
    loop_violet = []
    for i in range(steps + 1):
        t = (i / float(steps)) * 2.0 * math.pi
        x = -0.02 + 0.54 * math.cos(t + 0.7) - 0.16 * math.cos(2.0 * t)
        z = 0.48 * math.sin(t + 0.7) + 0.20 * math.sin(3.0 * t)
        y = -0.08 + 0.08 * math.cos(2.0 * t)
        loop_violet.append((x, y, z))
    add_tube_path("scribble_loop_violet", loop_violet, 0.115, "violet", thickness=0.034)

    # Solid comic core behind the tangle so silhouette reads strongly at 48x44
    add_sphere("scribble_core", (0.04, 0.06, 0.0), (0.62, 0.42, 0.56), "violet_deep", thickness=0.042)

    # Trailing zigzag lightning-scribble tail toward -X (telegraphs fast zigzag motion)
    zigzag_tail = [
        (-0.46, -0.04, 0.08),
        (-0.84, -0.04, 0.36),
        (-0.96, -0.04, -0.04),
        (-1.32, -0.04, 0.22),
        (-1.46, -0.04, -0.26),
    ]
    add_tube_path("scribble_tail_cyan", zigzag_tail, 0.095, "cyan", thickness=0.032)

    zigzag_spark = [
        (-0.56, 0.02, -0.22),
        (-0.94, 0.02, -0.44),
        (-1.24, 0.02, -0.18),
    ]
    add_tube_path("scribble_tail_yellow", zigzag_spark, 0.08, "sunny_yellow", thickness=0.028)

    # Forward-pointing scribble dart / aimed-shot focus beak (+X)
    beak_pts = [
        (0.56, 0.26),
        (1.24, 0.04),
        (0.56, -0.22),
        (0.72, 0.02),
    ]
    add_prism_xz("scribble_aim_dart", beak_pts, 0.28, "sunny_yellow", y_center=-0.04, thickness=0.036)
    add_sphere("scribble_aim_tip", (1.22, -0.06, 0.04), (0.12, 0.10, 0.12), "cyan_bright",
               outline=False, emission=True)

    # Manic asymmetrical cartoon eyes looking +X
    add_sphere("scribble_eye_big", (0.14, -0.34, 0.16), (0.24, 0.10, 0.26), "eye_white", thickness=0.030)
    add_sphere("scribble_eye_small", (0.50, -0.32, 0.02), (0.17, 0.09, 0.19), "eye_white", thickness=0.028)
    add_sphere("scribble_pupil_big", (0.22, -0.43, 0.15), (0.10, 0.06, 0.11), "eye_pupil", outline=False, emission=True)
    add_sphere("scribble_pupil_small", (0.56, -0.41, 0.02), (0.07, 0.06, 0.08), "eye_pupil", outline=False, emission=True)

    # Bouncy sparkle dots around the wisp
    add_sphere("scribble_spark_top", (0.26, -0.12, 0.78), (0.11, 0.10, 0.11), "sunny_yellow_bright", thickness=0.026)
    add_sphere("scribble_spark_bot", (-0.18, -0.12, -0.74), (0.10, 0.09, 0.10), "cyan_bright", thickness=0.026)

    return render_sprite("enemy_scribble_wisp")


def build_enemy_origami_crane():
    """Crisp faceted cartoon folded-paper crane gliding in a wave, facing +X."""
    reset_scene()

    # Main folded diamond body (lower keel + upper fold facet for crisp origami creases)
    body_lower = [
        (-0.76, -0.06),
        (0.08, -0.48),
        (0.76, -0.02),
        (0.04, 0.18),
    ]
    add_prism_xz("crane_body_lower", body_lower, 0.44, "cyan", y_center=0.0, thickness=0.040)

    body_upper = [
        (-0.70, -0.02),
        (0.04, 0.16),
        (0.72, 0.02),
        (-0.04, 0.34),
    ]
    add_prism_xz("crane_body_upper", body_upper, 0.38, "paper_cream", y_center=-0.04, thickness=0.036)

    # Prominent swept-up outer dorsal wing (hot pink) + inner folded wing facet (sunny yellow)
    wing_outer = [
        (-0.34, 0.10),
        (0.36, 0.10),
        (-0.14, 1.12),
        (-0.56, 0.78),
    ]
    add_prism_xz("crane_wing_outer", wing_outer, 0.16, "hot_pink", y_center=-0.20,
                 rot=(math.radians(-10.0), 0.0, 0.0), thickness=0.038)

    wing_inner = [
        (-0.18, 0.14),
        (0.42, 0.14),
        (0.14, 0.96),
        (-0.22, 0.68),
    ]
    add_prism_xz("crane_wing_inner", wing_inner, 0.14, "sunny_yellow", y_center=0.18,
                 rot=(math.radians(12.0), 0.0, 0.0), thickness=0.036)

    # Crisp crease rib stripe on outer wing
    wing_crease = [
        (-0.22, 0.22),
        (0.06, 0.22),
        (-0.18, 0.88),
        (-0.32, 0.74),
    ]
    add_prism_xz("crane_wing_crease", wing_crease, 0.05, "hot_pink_bright", y_center=-0.29,
                 rot=(math.radians(-10.0), 0.0, 0.0), outline=False)

    # Long angled origami neck extending forward-upward (+X, +Z)
    neck_pts = [
        (0.46, -0.04),
        (0.80, -0.08),
        (1.06, 0.54),
        (0.78, 0.60),
    ]
    add_prism_xz("crane_neck", neck_pts, 0.24, "paper_cream", y_center=0.0, thickness=0.036)

    # Sharp folded crane head & beak pointing +X
    head_pts = [
        (0.76, 0.56),
        (1.04, 0.66),
        (1.42, 0.44),
        (0.98, 0.40),
    ]
    add_prism_xz("crane_head", head_pts, 0.22, "sunny_yellow", y_center=-0.02, thickness=0.034)

    beak_tip = [
        (1.16, 0.54),
        (1.48, 0.42),
        (1.14, 0.40),
    ]
    add_prism_xz("crane_beak", beak_tip, 0.14, "hot_pink", y_center=-0.03, outline=False)

    # Swept-up pointed origami tail extending backward-upward (-X, +Z)
    tail_pts = [
        (-0.46, 0.00),
        (-0.82, -0.10),
        (-1.34, 0.62),
        (-0.92, 0.44),
    ]
    add_prism_xz("crane_tail", tail_pts, 0.22, "violet", y_center=0.0, thickness=0.036)

    # Lower origami belly accent triangle
    belly_pts = [
        (-0.36, -0.22),
        (0.08, -0.52),
        (0.44, -0.20),
    ]
    add_prism_xz("crane_belly_accent", belly_pts, 0.26, "cyan_bright", y_center=-0.16, outline=False)

    # Expressive cartoon eye on folded crane head looking +X
    add_sphere("crane_eye", (0.98, -0.15, 0.54), (0.12, 0.06, 0.13), "eye_white", thickness=0.022)
    add_sphere("crane_pupil", (1.02, -0.20, 0.54), (0.06, 0.05, 0.06), "eye_pupil", outline=False, emission=True)

    return render_sprite("enemy_origami_crane")


# ---------------------------------------------------------------------------
# Contact Sheet (all three enemies at 1x and 3x)
# ---------------------------------------------------------------------------

def _fill_halftone_panel(canvas, y0, y1, x0, x1, base_rgba, dot_rgba, step=10, radius=2.4):
    canvas[y0:y1, x0:x1] = base_rgba
    yy, xx = np.mgrid[y0:y1, x0:x1]
    dy = (yy - y0) % step - step * 0.5
    dx = (xx - x0) % step - step * 0.5
    mask = (dx * dx + dy * dy) <= (radius * radius)
    sub = canvas[y0:y1, x0:x1]
    sub[mask] = dot_rgba


def build_contact_sheet():
    cs = STYLE["contact_sheet"]
    w, h = cs["width"], cs["height"]
    canvas = np.zeros((h, w, 4), dtype=np.uint8)
    canvas[:, :] = cs["bg_outer"]

    l3.draw_text(canvas, 24, 16, "LEVEL 4 TOON ENEMIES E - 1X AND 3X", cs["label_color"], scale=2)

    order = ("enemy_glue_gunner", "enemy_scribble_wisp", "enemy_origami_crane")
    col_w = (w - 48) // 3
    scale_big = cs["scale_large"]

    for idx, key in enumerate(order):
        sprite = RENDER_CACHE[key]
        sh, sw = sprite.shape[:2]
        x0 = 24 + idx * col_w
        panel_w = col_w - 12
        panel_y0, panel_y1 = 50, h - 20

        _fill_halftone_panel(canvas, panel_y0, panel_y1, x0, x0 + panel_w, cs["panel_sky"], cs["panel_dot"])
        canvas[panel_y0:panel_y0 + 3, x0:x0 + panel_w] = cs["frame_border"]
        canvas[panel_y1 - 3:panel_y1, x0:x0 + panel_w] = cs["frame_border"]
        canvas[panel_y0:panel_y1, x0:x0 + 3] = cs["frame_border"]
        canvas[panel_y0:panel_y1, x0 + panel_w - 3:x0 + panel_w] = cs["frame_border"]

        short_name = key.replace("enemy_", "").replace("_", " ").upper()
        l3.draw_text(canvas, x0 + 10, panel_y0 + 10, f"{short_name} {sw}X{sh}", cs["panel_label_color"], scale=1)

        bw, bh = sw * scale_big, sh * scale_big
        bx = x0 + (panel_w - bw) // 2
        by = panel_y0 + 30 + (164 - bh) // 2
        l3.alpha_blit(canvas, sprite, bx, by, scale=scale_big)
        l3.draw_text(canvas, x0 + 10, panel_y0 + 184, "3X", cs["panel_label_color"], scale=1)

        sx0 = x0 + 10
        sx1 = x0 + panel_w - 10
        sy0 = panel_y0 + 200
        sy1 = panel_y1 - 10
        mid_x = (sx0 + sx1) // 2
        canvas[sy0:sy1, sx0:mid_x] = cs["swatch_dark"]
        canvas[sy0:sy1, mid_x:sx1] = cs["swatch_busy"]
        ox = x0 + (panel_w - sw) // 2
        oy = sy0 + ((sy1 - sy0) - sh) // 2
        l3.alpha_blit(canvas, sprite, ox, oy, scale=1)
        l3.draw_text(canvas, sx0 + 4, sy0 + 4, "1X", cs["sub_label_color"], scale=1)

    out_path = os.path.join(OUT_DIR, CONTACT_SHEET_NAME + ".png")
    l3.write_png(out_path, canvas)
    print(f"level4_e rendered {CONTACT_SHEET_NAME} ({w}x{h}) -> {out_path}", flush=True)
    return canvas


BUILDERS = {
    "enemy_glue_gunner": build_enemy_glue_gunner,
    "enemy_scribble_wisp": build_enemy_scribble_wisp,
    "enemy_origami_crane": build_enemy_origami_crane,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    os.makedirs(EXTRAS_DIR, exist_ok=True)
    for _, fn in BUILDERS.items():
        fn()
    build_contact_sheet()


if __name__ == "__main__":
    main()
