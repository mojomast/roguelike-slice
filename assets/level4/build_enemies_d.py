"""Procedural Blender Level 4 toon/cel enemy sprites (ART-L4E4).

Imports shared PNG I/O, downsampling, bounds, and contact-sheet text/blitting
helpers from assets/level3/build_enemies.py (read-only).

Renders three flat-shaded TOON enemies (side view facing +X, matching
enemy_sniper and existing enemy pipelines so SkinnedSprite flip_h faces them
left in-game; transparent RGBA 8-bit PNGs with heavy black ink outlines,
3-tone cel shading, saturated fills, and Ben-Day halftone dot shading):
  - enemy_pencil_dart.png    (48x44) -> assets/level4/ and assets/level1/extras/
  - enemy_sticker_swarm.png  (48x44) -> assets/level4/ and assets/level1/extras/
  - enemy_eraser_block.png   (48x44) -> assets/level4/ and assets/level1/extras/
  - enemies_d_contact.png    (all three at 1x and 3x) -> assets/level4/

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level4/build_enemies_d.py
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

SEED = 4044

ASSETS = {
    "enemy_pencil_dart": {"kind": "sprite", "size": (48, 44)},
    "enemy_sticker_swarm": {"kind": "sprite", "size": (48, 44)},
    "enemy_eraser_block": {"kind": "sprite", "size": (48, 44)},
}

CONTACT_SHEET_NAME = "enemies_d_contact"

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
        "wood_tan": "#f5c787",
        "graphite": "#2b2740",
        "metal_silver": "#cceeff",
        "sticker_white": "#fffdf5",
        "eye_white": "#ffffff",
        "eye_pupil": "#120e1f",
    },
    "tones": {
        "shadow": 0.46,
        "midtone": 1.00,
        "highlight": 1.30,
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
        world = bpy.data.worlds.new("Level4ToonWorld")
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


def add_sphere(name, loc, scale, color_key, segs=20, rings=12, outline=True, thickness=None, emission=False, smooth=True):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, radius=1.0, location=loc)
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    apply_scale(obj)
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
    # 45-degree staggered Ben-Day dot lattice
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
    print(f"level4_d rendered {name} ({arr.shape[1]}x{arr.shape[0]}) -> {l4_path} & {ex_path}", flush=True)
    return arr


# ---------------------------------------------------------------------------
# Enemy Builders (all side view facing +X)
# ---------------------------------------------------------------------------

def build_enemy_pencil_dart():
    """Chunky cartoon #2 pencil with swept dart fins, pink eraser tail, and fierce eye."""
    reset_scene()

    # Main hexagonal sunny-yellow barrel
    add_cylinder("pencil_barrel", (-0.08, 0.0, 0.0), 0.34, 1.32, "sunny_yellow", axis="X", verts=6)

    # Decorative hot-pink racing stripe band along barrel
    add_box("pencil_stripe_mid", (-0.12, -0.28, -0.02), (1.16, 0.12, 0.14), "hot_pink", outline=False)

    # Wood-tan sharpened collar cone
    add_cone("pencil_wood", (0.82, 0.0, 0.0), 0.34, 0.14, 0.50, "wood_tan", axis="X", verts=12)

    # Sharp dark graphite point facing +X
    add_cone("pencil_tip", (1.22, 0.0, 0.0), 0.14, 0.015, 0.34, "graphite", axis="X", verts=12)
    add_sphere("pencil_tip_glint", (1.16, -0.10, 0.05), (0.08, 0.05, 0.05), "cyan_bright", outline=False, emission=True)

    # Metal ferrule + two raised cyan/violet crimp rings
    add_cylinder("pencil_ferrule", (-0.90, 0.0, 0.0), 0.35, 0.34, "metal_silver", axis="X", verts=16)
    add_cylinder("pencil_crimp_a", (-0.82, 0.0, 0.0), 0.37, 0.07, "cyan", axis="X", verts=16, thickness=0.03)
    add_cylinder("pencil_crimp_b", (-0.98, 0.0, 0.0), 0.37, 0.07, "violet", axis="X", verts=16, thickness=0.03)

    # Bouncy hot-pink eraser nub at -X tail
    add_cylinder("pencil_eraser", (-1.20, 0.0, 0.0), 0.32, 0.28, "hot_pink", axis="X", verts=16)
    add_sphere("pencil_eraser_cap", (-1.33, 0.0, 0.0), (0.14, 0.31, 0.31), "hot_pink", outline=True)
    add_sphere("pencil_eraser_hi", (-1.24, -0.25, 0.14), (0.11, 0.06, 0.07), "hot_pink_bright", outline=False, emission=True)

    # Swept-back dart fins (upper + lower) so silhouette screams "diving dart"
    top_fin = [(-0.70, 0.28), (-0.12, 0.30), (-0.54, 0.94), (-0.84, 0.90)]
    bot_fin = [(-0.70, -0.28), (-0.12, -0.30), (-0.54, -0.94), (-0.84, -0.90)]
    add_prism_xz("pencil_fin_top", top_fin, 0.14, "cyan", y_center=0.04)
    add_prism_xz("pencil_fin_bot", bot_fin, 0.14, "violet", y_center=0.04)

    # Small inner wing accent stripe
    top_fin_acc = [(-0.62, 0.42), (-0.34, 0.42), (-0.56, 0.78), (-0.72, 0.76)]
    add_prism_xz("pencil_fin_top_acc", top_fin_acc, 0.17, "sunny_yellow_bright", y_center=0.02, outline=False)

    # Angry cartoon eye on front side of barrel
    add_sphere("pencil_eye_white", (0.30, -0.33, 0.06), (0.17, 0.08, 0.16), "eye_white", outline=True, thickness=0.028)
    add_sphere("pencil_eye_pupil", (0.36, -0.39, 0.05), (0.08, 0.06, 0.09), "eye_pupil", outline=False, emission=True)
    add_box("pencil_brow", (0.30, -0.40, 0.21), (0.34, 0.09, 0.08), "ink", rot=(0.0, math.radians(-18.0), 0.0), outline=False, emission=True)

    return render_sprite("enemy_pencil_dart")


def _star_points(num_points, r_outer, r_inner, phase_deg=12.0):
    pts = []
    for i in range(num_points * 2):
        angle = math.radians(phase_deg + i * (180.0 / num_points))
        r = r_outer if i % 2 == 0 else r_inner
        pts.append((math.cos(angle) * r, math.sin(angle) * r))
    return pts


def build_enemy_sticker_swarm():
    """Bouncy die-cut 5-point vinyl star sticker with peeled corner and mischievous face."""
    reset_scene()

    # Thick white vinyl die-cut backing
    outer_pts = _star_points(5, 1.18, 0.66, phase_deg=6.0)
    add_prism_xz("sticker_backing", outer_pts, 0.22, "sticker_white", y_center=0.06, thickness=0.055)

    # Saturated hot-pink inner star face
    inner_pts = _star_points(5, 0.94, 0.50, phase_deg=6.0)
    add_prism_xz("sticker_face", inner_pts, 0.14, "hot_pink", y_center=-0.06, thickness=0.032)

    # Lower violet comic badge accent
    badge_pts = [(-0.56, -0.10), (0.52, -0.14), (0.34, -0.62), (-0.42, -0.58)]
    add_prism_xz("sticker_violet_band", badge_pts, 0.10, "violet", y_center=-0.11, outline=False)

    # Curled/peeling sticker corner at top-left (-X, +Z) showing sunny-yellow adhesive underside
    peel_flap = [(-0.88, 0.56), (-0.34, 0.78), (-0.54, 0.22)]
    add_prism_xz("sticker_peel_flap", peel_flap, 0.10, "sunny_yellow", y_center=-0.22,
                 rot=(math.radians(-14.0), math.radians(10.0), math.radians(18.0)), thickness=0.036)
    peel_crease = [(-0.82, 0.54), (-0.38, 0.72), (-0.52, 0.30)]
    add_prism_xz("sticker_peel_hi", peel_crease, 0.06, "cyan", y_center=-0.27,
                 rot=(math.radians(-14.0), math.radians(10.0), math.radians(18.0)), outline=False)

    # Cheeky oversized cartoon eyes looking +X
    add_sphere("sticker_eye_l", (0.04, -0.20, 0.14), (0.21, 0.09, 0.23), "eye_white", outline=True, thickness=0.03)
    add_sphere("sticker_eye_r", (0.44, -0.20, 0.11), (0.18, 0.09, 0.20), "eye_white", outline=True, thickness=0.03)
    add_sphere("sticker_pupil_l", (0.11, -0.28, 0.13), (0.09, 0.06, 0.11), "eye_pupil", outline=False, emission=True)
    add_sphere("sticker_pupil_r", (0.50, -0.28, 0.10), (0.08, 0.06, 0.10), "eye_pupil", outline=False, emission=True)
    add_sphere("sticker_glint_l", (0.06, -0.32, 0.21), (0.045, 0.04, 0.045), "cyan_bright", outline=False, emission=True)
    add_sphere("sticker_glint_r", (0.46, -0.32, 0.17), (0.04, 0.04, 0.04), "cyan_bright", outline=False, emission=True)

    # Mischievous slanted brows + wide cartoon grin
    add_box("sticker_brow_l", (0.02, -0.28, 0.37), (0.34, 0.08, 0.08), "ink", rot=(0.0, math.radians(-16.0), 0.0), outline=False, emission=True)
    add_box("sticker_brow_r", (0.46, -0.28, 0.33), (0.28, 0.08, 0.08), "ink", rot=(0.0, math.radians(14.0), 0.0), outline=False, emission=True)
    grin_pts = [(-0.04, -0.18), (0.56, -0.16), (0.44, -0.40), (0.08, -0.42)]
    add_prism_xz("sticker_grin", grin_pts, 0.08, "ink", y_center=-0.24, outline=False, emission=True)
    tooth_pts = [(0.10, -0.20), (0.44, -0.19), (0.38, -0.31), (0.14, -0.32)]
    add_prism_xz("sticker_teeth", tooth_pts, 0.06, "sunny_yellow_bright", y_center=-0.27, outline=False, emission=True)

    # Glossy sticker sparkle star on lower-left
    add_sphere("sticker_sparkle", (-0.54, -0.20, -0.30), (0.11, 0.05, 0.11), "sunny_yellow_bright", outline=False, emission=True)

    return render_sprite("enemy_sticker_swarm")


def build_enemy_eraser_block():
    """Two-tone cartoon school eraser block with paper sleeve and 3-way front blaster ports."""
    reset_scene()

    # Rear cyan abrasive rubber block (-X)
    add_box("eraser_rear_cyan", (-0.78, 0.0, 0.0), (0.66, 0.72, 1.18), "cyan", bevel=0.10)

    # Front hot-pink rubber block (+X)
    add_box("eraser_front_pink", (0.64, 0.0, 0.0), (0.72, 0.72, 1.18), "hot_pink", bevel=0.10)

    # Center sunny-yellow cardboard sleeve wrapping around the eraser
    add_box("eraser_sleeve", (-0.06, 0.0, 0.0), (0.86, 0.80, 1.28), "sunny_yellow", bevel=0.06)
    add_box("eraser_sleeve_stripe_l", (-0.34, -0.41, 0.0), (0.14, 0.06, 1.22), "violet", outline=False)
    add_box("eraser_sleeve_stripe_r", (0.22, -0.41, 0.0), (0.14, 0.06, 1.22), "violet", outline=False)
    add_box("eraser_sleeve_badge", (-0.06, -0.41, -0.34), (0.42, 0.06, 0.24), "violet_deep", outline=False)

    # Three front muzzle ports on +X face telegraphing the 3-way spread shot
    ports = (
        ("top", 0.38, math.radians(-24.0)),
        ("mid", 0.00, 0.0),
        ("bot", -0.38, math.radians(24.0)),
    )
    for tag, pz, pitch in ports:
        add_cylinder(
            f"eraser_port_rim_{tag}",
            (1.04, 0.0, pz),
            0.16,
            0.24,
            "violet_deep",
            axis="X",
            verts=14,
            rot=(0.0, pitch, 0.0),
            thickness=0.036,
        )
        add_cylinder(
            f"eraser_port_core_{tag}",
            (1.13, 0.0, pz),
            0.10,
            0.10,
            "sunny_yellow_bright" if tag == "mid" else "cyan_bright",
            axis="X",
            verts=12,
            rot=(0.0, pitch, 0.0),
            outline=False,
            emission=True,
        )

    # Angry cartoon eyes + heavy furrowed brow looking +X
    add_sphere("eraser_eye_l", (0.10, -0.42, 0.16), (0.17, 0.08, 0.19), "eye_white", outline=True, thickness=0.028)
    add_sphere("eraser_eye_r", (0.48, -0.40, 0.16), (0.17, 0.08, 0.19), "eye_white", outline=True, thickness=0.028)
    add_sphere("eraser_pupil_l", (0.16, -0.48, 0.15), (0.08, 0.06, 0.09), "eye_pupil", outline=False, emission=True)
    add_sphere("eraser_pupil_r", (0.54, -0.46, 0.15), (0.08, 0.06, 0.09), "eye_pupil", outline=False, emission=True)
    add_box("eraser_brow", (0.30, -0.49, 0.36), (0.72, 0.10, 0.11), "ink", rot=(0.0, math.radians(-10.0), 0.0), outline=False, emission=True)

    # Top highlight streak on hot-pink rubber
    add_box("eraser_pink_hi", (0.64, -0.34, 0.48), (0.42, 0.06, 0.10), "hot_pink_bright", outline=False, emission=True)

    return render_sprite("enemy_eraser_block")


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

    l3.draw_text(canvas, 24, 16, "LEVEL 4 TOON ENEMIES D - 1X AND 3X", cs["label_color"], scale=2)

    order = ("enemy_pencil_dart", "enemy_sticker_swarm", "enemy_eraser_block")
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
    print(f"level4_d rendered {CONTACT_SHEET_NAME} ({w}x{h}) -> {out_path}", flush=True)
    return canvas


BUILDERS = {
    "enemy_pencil_dart": build_enemy_pencil_dart,
    "enemy_sticker_swarm": build_enemy_sticker_swarm,
    "enemy_eraser_block": build_enemy_eraser_block,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    os.makedirs(EXTRAS_DIR, exist_ok=True)
    for _, fn in BUILDERS.items():
        fn()
    build_contact_sheet()


if __name__ == "__main__":
    main()
