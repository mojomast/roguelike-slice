"""Procedural Blender blood-level enemy sprites for Level 3 batch b44b (ART-L3E10).

Imports shared palette, geometry, lighting, PNG I/O, downsampling, outline,
and contact-sheet helpers from assets/level3/build_enemies.py (read-only).

Renders two organic/biomech blood-level enemies (side view facing +X, matching
enemy_sniper and existing Level 3 enemies so SkinnedSprite flip_h faces them
left in-game; transparent RGBA 8-bit PNGs with wet crimson/bile-amber look
and dark outlines for readability over red backgrounds):
  - enemy_mast_cell.png       (48x48) -> assets/level3/ and assets/level1/extras/
  - enemy_dendritic_cell.png  (50x44) -> assets/level3/ and assets/level1/extras/
  - enemies_b44b_contact.png  (both at 1x and 3x) -> assets/level3/

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level3/build_enemies_b44b.py
"""
import copy
import math
import os
import sys
import tempfile

import bpy
import numpy as np
from mathutils import Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

import build_enemies as l3  # noqa: E402

if os.environ.get("LEVEL3_OUT"):
    OUT_DIR = os.environ["LEVEL3_OUT"]
    EXTRAS_DIR = os.environ.get("LEVEL1_EXTRAS_OUT") or os.path.join(OUT_DIR, "extras")
else:
    OUT_DIR = SCRIPT_DIR
    EXTRAS_DIR = os.environ.get("LEVEL1_EXTRAS_OUT") or os.path.abspath(
        os.path.join(SCRIPT_DIR, "..", "level1", "extras")
    )

SEED = 4442

ASSETS = {
    "enemy_mast_cell": {"kind": "sprite", "size": (48, 48)},
    "enemy_dendritic_cell": {"kind": "sprite", "size": (50, 44)},
}

CONTACT_SHEET_NAME = "enemies_b44b_contact"

STYLE = copy.deepcopy(l3.STYLE)
STYLE["seed"] = SEED
STYLE["palette"].update({
    # Round purple mast cell packed with bright histamine granules
    "mast_purple_deep": (0.16, 0.025, 0.24, 1.0),
    "mast_purple_mid": (0.44, 0.09, 0.56, 1.0),
    "mast_purple_bright": (0.72, 0.22, 0.84, 1.0),
    "mast_granule_orchid": (1.00, 0.36, 0.88, 1.0),
    "mast_granule_gold": (1.00, 0.84, 0.24, 1.0),
    "mast_granule_hot": (1.00, 0.96, 0.72, 1.0),
    # Spiny star-shaped pale dendritic cell with long arms
    "dend_pale_shadow": (0.52, 0.42, 0.46, 1.0),
    "dend_pale_mid": (0.86, 0.80, 0.78, 1.0),
    "dend_pale_bright": (0.99, 0.96, 0.92, 1.0),
    "dend_tip_amber": (1.00, 0.72, 0.16, 1.0),
    "dend_nucleus_deep": (0.28, 0.05, 0.18, 1.0),
    "dend_nucleus_glow": (0.94, 0.28, 0.44, 1.0),
})
STYLE["materials"].update({
    "mast_body": {
        "color": "mast_purple_mid",
        "accent": "mast_purple_deep",
        "roughness": 0.09,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.03,
        "subsurface": 0.28,
        "noise_scale": 7.0,
        "emission": 0.14,
        "emission_color": "mast_purple_mid",
    },
    "mast_lobe": {
        "color": "mast_purple_bright",
        "accent": "mast_purple_mid",
        "roughness": 0.08,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.025,
        "subsurface": 0.30,
        "noise_scale": 8.0,
        "emission": 0.22,
        "emission_color": "mast_purple_bright",
    },
    "mast_granule_orchid": {
        "color": "mast_granule_orchid",
        "accent": "mast_purple_bright",
        "roughness": 0.06,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.02,
        "subsurface": 0.18,
        "noise_scale": 5.5,
        "emission": 2.4,
        "emission_color": "mast_granule_orchid",
    },
    "mast_granule_gold": {
        "color": "mast_granule_gold",
        "accent": "bile_amber",
        "roughness": 0.06,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.02,
        "subsurface": 0.15,
        "noise_scale": 5.0,
        "emission": 3.0,
        "emission_color": "mast_granule_gold",
    },
    "mast_granule_hot": {
        "color": "mast_granule_hot",
        "accent": "mast_granule_gold",
        "roughness": 0.05,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.02,
        "subsurface": 0.10,
        "noise_scale": 4.5,
        "emission": 4.4,
        "emission_color": "mast_granule_hot",
    },
    "dend_body": {
        "color": "dend_pale_mid",
        "accent": "dend_pale_shadow",
        "roughness": 0.11,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.03,
        "subsurface": 0.32,
        "noise_scale": 6.5,
        "emission": 0.16,
        "emission_color": "dend_pale_mid",
    },
    "dend_arm": {
        "color": "dend_pale_bright",
        "accent": "dend_pale_mid",
        "roughness": 0.09,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.025,
        "subsurface": 0.28,
        "noise_scale": 7.5,
        "emission": 0.24,
        "emission_color": "dend_pale_bright",
    },
    "dend_tip": {
        "color": "dend_tip_amber",
        "accent": "bile_amber",
        "roughness": 0.07,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.02,
        "subsurface": 0.16,
        "noise_scale": 5.0,
        "emission": 2.6,
        "emission_color": "dend_tip_amber",
    },
    "dend_nucleus": {
        "color": "dend_nucleus_glow",
        "accent": "dend_nucleus_deep",
        "roughness": 0.08,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.025,
        "subsurface": 0.22,
        "noise_scale": 6.0,
        "emission": 0.95,
        "emission_color": "dend_nucleus_glow",
    },
})
STYLE["camera"]["margin"] = 1.15
STYLE["contact_sheet"].update({
    "width": 720,
    "height": 380,
    "scale_large": 3,
})

# ---------------------------------------------------------------------------
# Data-driven geometry parameters — enemy_mast_cell (48x48)
# Round purple cell packed with bright granules (faces +X; flip_h faces left)
# ---------------------------------------------------------------------------
MAST_BODY_LOBES = [
    # (x, y, z, rx, ry, rz, mat_key, seed, wobble)
    (0.00, 0.02, 0.00, 1.04, 0.96, 1.02, "mast_body", 1.1, 0.055),
    (0.32, -0.04, 0.06, 0.78, 0.74, 0.78, "mast_lobe", 2.4, 0.05),
    (-0.34, 0.00, 0.36, 0.56, 0.54, 0.54, "mast_body", 3.8, 0.06),
    (-0.36, 0.00, -0.34, 0.56, 0.54, 0.54, "mast_body", 5.2, 0.06),
    (0.06, -0.02, 0.58, 0.50, 0.48, 0.44, "mast_lobe", 6.5, 0.05),
    (0.06, -0.02, -0.58, 0.50, 0.48, 0.44, "mast_body", 7.9, 0.05),
]

# Packed bright granules bulging across the front (-Y) face and silhouette rim
MAST_GRANULES = [
    # (x, y, z, radius, mat_key)
    (0.04, -0.92, 0.06, 0.20, "mast_granule_hot"),
    (-0.38, -0.82, 0.24, 0.18, "mast_granule_gold"),
    (-0.42, -0.80, -0.26, 0.19, "mast_granule_orchid"),
    (0.42, -0.82, 0.30, 0.17, "mast_granule_orchid"),
    (0.40, -0.82, -0.28, 0.18, "mast_granule_gold"),
    (0.02, -0.80, 0.54, 0.17, "mast_granule_gold"),
    (-0.02, -0.80, -0.52, 0.17, "mast_granule_orchid"),
    (-0.70, -0.58, 0.02, 0.16, "mast_granule_gold"),
    (0.68, -0.60, 0.04, 0.15, "mast_granule_hot"),
    (-0.46, -0.56, 0.64, 0.15, "mast_granule_orchid"),
    (-0.48, -0.56, -0.62, 0.15, "mast_granule_gold"),
    (0.44, -0.54, 0.64, 0.14, "mast_granule_gold"),
    (0.46, -0.54, -0.62, 0.14, "mast_granule_orchid"),
    (-0.14, -0.90, -0.18, 0.14, "mast_granule_hot"),
    (0.24, -0.90, 0.14, 0.13, "mast_granule_orchid"),
    # Rim-bulging granules giving a bumpy granule-packed silhouette
    (-0.96, -0.14, 0.34, 0.15, "mast_granule_orchid"),
    (-0.96, -0.14, -0.34, 0.15, "mast_granule_gold"),
    (0.02, -0.16, 0.98, 0.15, "mast_granule_gold"),
    (0.00, -0.16, -0.98, 0.15, "mast_granule_orchid"),
    (0.76, -0.18, 0.66, 0.14, "mast_granule_orchid"),
    (0.76, -0.18, -0.66, 0.14, "mast_granule_gold"),
]

# Short trailing membrane ruffles at -X (reinforces +X facing -> left in-game)
MAST_TRAILING_FRILLS = [
    ([(-0.92, 0.04, 0.14), (-1.18, 0.02, 0.20)], 0.095, "wet_crimson"),
    ([(-0.94, 0.04, -0.14), (-1.20, 0.02, -0.22)], 0.090, "deep_flesh"),
    ([(-0.82, 0.04, 0.56), (-1.06, 0.02, 0.70)], 0.075, "mast_body"),
    ([(-0.82, 0.04, -0.56), (-1.06, 0.02, -0.70)], 0.075, "mast_body"),
]

MAST_VEIN_PATHS = [
    [(-0.86, -0.44, 0.16), (-0.42, -0.84, 0.44), (0.14, -0.86, 0.42), (0.70, -0.66, 0.24)],
    [(-0.86, -0.44, -0.16), (-0.40, -0.84, -0.42), (0.16, -0.86, -0.40), (0.70, -0.66, -0.22)],
    [(-0.34, -0.86, 0.42), (-0.18, -0.88, -0.04), (-0.30, -0.84, -0.42)],
]

# Released histamine droplets emerging from the +X secretory pore
MAST_DEGRANULATION_DROPS = [
    (1.16, -0.14, 0.10, 0.095, "mast_granule_hot"),
    (1.14, -0.14, -0.12, 0.085, "mast_granule_gold"),
]

# ---------------------------------------------------------------------------
# Data-driven geometry parameters — enemy_dendritic_cell (50x44)
# Spiny star-shaped pale cell with long arms (faces +X; flip_h faces left)
# ---------------------------------------------------------------------------
DEND_ARMS = [
    # Main long arms: list of (x, y, z, radius), tip_mat
    # Forward spear arm (+X)
    ([(0.24, -0.02, 0.04, 0.24), (0.78, -0.04, 0.08, 0.14), (1.36, -0.02, 0.04, 0.07), (1.76, 0.00, 0.02, 0.03)], "dend_tip"),
    # Forward-upper arm
    ([(0.16, -0.02, 0.24, 0.21), (0.62, -0.05, 0.62, 0.12), (1.06, -0.02, 0.96, 0.065), (1.42, 0.00, 1.18, 0.028)], "dend_tip"),
    # Forward-lower arm
    ([(0.16, -0.02, -0.24, 0.21), (0.62, -0.05, -0.60, 0.12), (1.08, -0.02, -0.94, 0.065), (1.42, 0.00, -1.16, 0.028)], "dend_tip"),
    # Dorsal upright arm (+Z)
    ([(-0.08, -0.02, 0.26, 0.20), (-0.18, -0.04, 0.78, 0.12), (-0.14, -0.02, 1.24, 0.06), (-0.04, 0.00, 1.54, 0.026)], "bile_glow"),
    # Ventral downward arm (-Z)
    ([(-0.08, -0.02, -0.26, 0.20), (-0.20, -0.04, -0.78, 0.12), (-0.16, -0.02, -1.24, 0.06), (-0.04, 0.00, -1.52, 0.026)], "bile_glow"),
    # Rear-upper swept arm (-X, +Z)
    ([(-0.24, 0.00, 0.20, 0.20), (-0.76, -0.03, 0.56, 0.12), (-1.24, 0.00, 0.84, 0.065), (-1.58, 0.02, 1.04, 0.028)], "dend_tip"),
    # Rear-lower swept arm (-X, -Z)
    ([(-0.24, 0.00, -0.20, 0.20), (-0.76, -0.03, -0.54, 0.12), (-1.26, 0.00, -0.82, 0.065), (-1.58, 0.02, -1.02, 0.028)], "dend_tip"),
    # Trailing tail dendrite (-X)
    ([(-0.28, 0.02, 0.00, 0.22), (-0.86, 0.00, -0.04, 0.13), (-1.40, 0.02, 0.02, 0.065), (-1.78, 0.02, 0.00, 0.028)], "bile_glow"),
]

# Secondary forked twigs branching off the long arms for a true dendritic silhouette
DEND_FORKS = [
    [(0.74, -0.04, 0.08, 0.09), (1.10, -0.02, 0.36, 0.05), (1.36, 0.00, 0.52, 0.022)],
    [(0.76, -0.04, 0.06, 0.09), (1.12, -0.02, -0.28, 0.05), (1.38, 0.00, -0.44, 0.022)],
    [(0.62, -0.05, 0.62, 0.08), (0.64, -0.02, 1.06, 0.045), (0.72, 0.00, 1.34, 0.02)],
    [(0.62, -0.05, -0.60, 0.08), (0.64, -0.02, -1.04, 0.045), (0.72, 0.00, -1.32, 0.02)],
    [(-0.74, -0.03, 0.56, 0.08), (-0.78, -0.01, 1.00, 0.045), (-0.84, 0.00, 1.28, 0.02)],
    [(-0.74, -0.03, -0.54, 0.08), (-0.78, -0.01, -0.98, 0.045), (-0.84, 0.00, -1.26, 0.02)],
    [(-0.84, 0.00, -0.04, 0.085), (-1.22, 0.01, 0.28, 0.045), (-1.48, 0.02, 0.42, 0.02)],
    [(-0.84, 0.00, -0.04, 0.085), (-1.22, 0.01, -0.32, 0.045), (-1.48, 0.02, -0.46, 0.02)],
]

# Short spiny receptor barbs protruding from the central star body
DEND_SPINES = [
    # (loc, r1, r2, length, direction, mat_key)
    ((0.46, -0.24, 0.32), 0.085, 0.015, 0.34, (0.76, -0.22, 0.60), "dend_arm"),
    ((0.46, -0.24, -0.32), 0.085, 0.015, 0.34, (0.76, -0.22, -0.60), "dend_arm"),
    ((-0.44, -0.24, 0.32), 0.085, 0.015, 0.34, (-0.76, -0.22, 0.60), "dend_arm"),
    ((-0.44, -0.24, -0.32), 0.085, 0.015, 0.34, (-0.76, -0.22, -0.60), "dend_arm"),
    ((0.02, -0.34, 0.48), 0.075, 0.015, 0.28, (0.10, -0.28, 0.94), "wet_crimson"),
    ((0.02, -0.34, -0.48), 0.075, 0.015, 0.28, (0.10, -0.28, -0.94), "wet_crimson"),
]

DEND_VEIN_PATHS = [
    [(-0.54, -0.30, 0.04), (-0.18, -0.48, 0.22), (0.34, -0.42, 0.14), (0.86, -0.14, 0.08)],
    [(-0.52, -0.30, -0.08), (-0.16, -0.48, -0.22), (0.32, -0.42, -0.16), (0.72, -0.14, -0.56)],
    [(-0.14, -0.48, 0.20), (-0.16, -0.22, 0.72)],
    [(-0.14, -0.48, -0.20), (-0.18, -0.22, -0.72)],
]

MATS = {}
RENDER_CACHE = {}


def reset_scene():
    MATS.clear()
    return l3.reset_scene()


def mat(key):
    if key in MATS:
        return MATS[key]
    spec = STYLE["materials"][key]
    pal = STYLE["palette"]
    m = bpy.data.materials.new("l3b44b_" + key)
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


def _set_mat(obj, key):
    obj.data.materials.clear()
    obj.data.materials.append(mat(key))
    return obj


def blob(name, loc, scale, material, seed=0.0, wobble=0.08, subdivisions=3, rot=(0.0, 0.0, 0.0)):
    obj = l3.blob(
        name,
        loc,
        scale,
        "wet_crimson",
        seed=seed + SEED * 0.01,
        wobble=wobble,
        subdivisions=subdivisions,
        rot=rot,
    )
    return _set_mat(obj, material)


def spike(name, loc, r1, r2, length, direction, material, vertices=10, flat=False):
    obj = l3.spike(name, loc, r1, r2, length, direction, "wet_crimson", vertices=vertices)
    if flat and obj.type == "MESH":
        for poly in obj.data.polygons:
            poly.use_smooth = False
    return _set_mat(obj, material)


def torus_ring(name, loc, major_r, minor_r, direction, material, major_seg=24, minor_seg=10):
    obj = l3.torus_ring(
        name, loc, major_r, minor_r, direction, "wet_crimson", major_seg=major_seg, minor_seg=minor_seg
    )
    return _set_mat(obj, material)


def tube(name, points, radius, material, cyclic=False, bevel_res=3):
    obj = l3.tube(name, points, radius, "wet_crimson", cyclic=cyclic, bevel_res=bevel_res)
    return _set_mat(obj, material)


def tapered_tube(name, points_with_radius, material, bevel_res=4, resolution_u=8):
    """Build a smooth Bezier curve with per-control-point radius and rounded caps."""
    curve = bpy.data.curves.new(name, "CURVE")
    curve.dimensions = "3D"
    curve.resolution_u = resolution_u
    curve.bevel_depth = 1.0
    curve.bevel_resolution = bevel_res
    curve.use_fill_caps = True
    spline = curve.splines.new("BEZIER")
    spline.bezier_points.add(len(points_with_radius) - 1)
    for bp, (x, y, z, r) in zip(spline.bezier_points, points_with_radius):
        bp.co = (x, y, z)
        bp.radius = r
        bp.handle_left_type = "AUTO"
        bp.handle_right_type = "AUTO"
    obj = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(obj)
    return _set_mat(obj, material)


def render_sprite(name):
    width, height = ASSETS[name]["size"]
    ss = STYLE["render"]["supersample"]
    scene = bpy.context.scene
    scene.render.resolution_x = width * ss
    scene.render.resolution_y = height * ss
    scene.render.resolution_percentage = 100

    minx, maxx, minz, maxz = l3.xz_bounds(l3.geometry_objects())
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

    l3.add_lights()

    with tempfile.NamedTemporaryFile(suffix=".png", delete=False) as tf:
        tmp_path = tf.name
    try:
        scene.render.filepath = tmp_path
        bpy.ops.render.render(write_still=True)
        hi = l3.read_png_rgba(tmp_path)
    finally:
        if os.path.exists(tmp_path):
            os.remove(tmp_path)

    arr = l3.downsample_premultiplied(hi, ss)
    arr = l3.apply_dark_outline(arr)

    out_path = os.path.join(OUT_DIR, name + ".png")
    l3.write_png(out_path, arr)
    extras_path = os.path.join(EXTRAS_DIR, name + ".png")
    l3.write_png(extras_path, arr)
    RENDER_CACHE[name] = arr
    print(
        f"level3 b44b rendered {name} ({arr.shape[1]}x{arr.shape[0]}) -> {out_path} & {extras_path}",
        flush=True,
    )
    return arr


# ---------------------------------------------------------------------------
# Enemy Builders (side view facing +X, matching enemy_sniper & Level 3 enemies)
# ---------------------------------------------------------------------------

def build_enemy_mast_cell():
    """48x48 round purple cell packed with bright granules (faces +X; flip_h faces left)."""
    reset_scene()

    # Main plump round purple cell body
    for idx, (x, y, z, rx, ry, rz, mk, sd, wb) in enumerate(MAST_BODY_LOBES):
        blob(
            f"mast_lobe_{idx}",
            (x, y, z),
            (rx, ry, rz),
            mk,
            seed=sd,
            wobble=wb,
            subdivisions=4 if idx == 0 else 3,
        )

    # Short trailing crimson-purple membrane frills at -X (reinforces +X facing)
    for idx, (pts, rad, mk) in enumerate(MAST_TRAILING_FRILLS):
        tube(f"mast_frill_{idx}", pts, rad, mk, bevel_res=3)

    # Forward secretory pore collar at +X
    torus_ring(
        "mast_pore_collar",
        (0.92, -0.18, 0.00),
        0.24,
        0.075,
        (0.96, -0.24, 0.00),
        "vein",
        major_seg=22,
        minor_seg=8,
    )
    blob(
        "mast_pore_gullet",
        (0.96, -0.16, 0.00),
        (0.14, 0.16, 0.16),
        "gullet",
        seed=12.0,
        wobble=0.03,
        subdivisions=2,
    )

    # Dark venous web across the purple membrane for blood-level cohesion
    for idx, pts in enumerate(MAST_VEIN_PATHS):
        tube(f"mast_vein_{idx}", pts, 0.048, "vein", bevel_res=3)

    # Dense packing of bright glowing histamine granules (with dark pocket rims)
    for idx, (gx, gy, gz, gr, mk) in enumerate(MAST_GRANULES):
        blob(
            f"mast_granule_pocket_{idx}",
            (gx, gy + 0.055, gz),
            (gr * 1.24, gr * 0.65, gr * 1.24),
            "vein",
            seed=20.0 + idx * 0.7,
            wobble=0.03,
            subdivisions=2,
        )
        blob(
            f"mast_granule_{idx}",
            (gx, gy, gz),
            (gr, gr * 0.84, gr),
            mk,
            seed=40.0 + idx * 0.9,
            wobble=0.025,
            subdivisions=3,
        )

    # Tiny degranulation droplets releasing from the forward +X pore
    for idx, (dx, dy, dz, dr, mk) in enumerate(MAST_DEGRANULATION_DROPS):
        blob(
            f"mast_drop_{idx}",
            (dx, dy, dz),
            (dr, dr * 0.85, dr),
            mk,
            seed=70.0 + idx,
            wobble=0.02,
            subdivisions=2,
        )

    return render_sprite("enemy_mast_cell")


def build_enemy_dendritic_cell():
    """50x44 spiny star-shaped pale cell with long arms (faces +X; flip_h faces left)."""
    reset_scene()

    # Central pale organic star soma
    blob("dend_soma_main", (0.00, 0.02, 0.00), (0.64, 0.52, 0.56), "dend_body", seed=1.7, wobble=0.06, subdivisions=4)
    blob("dend_soma_crest", (0.24, -0.06, 0.02), (0.44, 0.42, 0.40), "dend_arm", seed=3.2, wobble=0.05, subdivisions=3)
    blob("dend_soma_rear", (-0.22, 0.00, 0.00), (0.42, 0.40, 0.42), "dend_body", seed=4.8, wobble=0.05, subdivisions=3)

    # Long tapered dendritic arms radiating in a bold star silhouette
    for idx, (pts, tip_mk) in enumerate(DEND_ARMS):
        tapered_tube(f"dend_arm_{idx}", pts, "dend_arm", bevel_res=3, resolution_u=8)
        # Glowing amber-crimson antigen-presenting tip bud at the end of each arm
        tx, ty, tz, _ = pts[-1]
        blob(
            f"dend_arm_tip_{idx}",
            (tx, ty - 0.02, tz),
            (0.095, 0.085, 0.095),
            tip_mk,
            seed=10.0 + idx,
            wobble=0.02,
            subdivisions=2,
        )

    # Secondary forked dendritic twigs off the main arms
    for idx, pts in enumerate(DEND_FORKS):
        tapered_tube(f"dend_fork_{idx}", pts, "dend_body", bevel_res=2, resolution_u=6)
        tx, ty, tz, _ = pts[-1]
        blob(
            f"dend_fork_tip_{idx}",
            (tx, ty - 0.01, tz),
            (0.065, 0.06, 0.065),
            "wet_crimson",
            seed=30.0 + idx,
            wobble=0.02,
            subdivisions=2,
        )

    # Spiny receptor barbs protruding around the soma
    for idx, (loc, r1, r2, length, direction, mk) in enumerate(DEND_SPINES):
        spike(f"dend_spine_{idx}", loc, r1, r2, length, direction, mk, vertices=8, flat=False)

    # Fine dark crimson veins radiating from the soma into the arm roots
    for idx, pts in enumerate(DEND_VEIN_PATHS):
        tube(f"dend_vein_{idx}", pts, 0.042, "vein", bevel_res=2)

    # Recessed crimson-violet lobed nucleus at the center of the pale soma
    torus_ring(
        "dend_nucleus_rim",
        (0.02, -0.44, 0.00),
        0.28,
        0.065,
        (0.06, -0.99, 0.00),
        "vein",
        major_seg=24,
        minor_seg=8,
    )
    blob(
        "dend_nucleus_core",
        (0.02, -0.48, 0.00),
        (0.24, 0.18, 0.22),
        "dend_nucleus",
        seed=55.0,
        wobble=0.05,
        subdivisions=3,
    )
    blob(
        "dend_nucleus_glint",
        (0.08, -0.60, 0.04),
        (0.10, 0.08, 0.10),
        "bile_hot",
        seed=61.0,
        wobble=0.02,
        subdivisions=2,
    )

    return render_sprite("enemy_dendritic_cell")


# ---------------------------------------------------------------------------
# Contact sheet (both enemies at 1x and 3x over blood-red and dark swatches)
# ---------------------------------------------------------------------------

def build_contact_sheet():
    cs = STYLE["contact_sheet"]
    w, h = cs["width"], cs["height"]
    canvas = np.zeros((h, w, 4), dtype=np.uint8)
    canvas[:, :] = cs["bg_dark"]

    l3.draw_text(canvas, 28, 18, "LEVEL 3 BLOOD ENEMIES B44B - 1X AND 3X", cs["label_color"], scale=2)

    order = ("enemy_mast_cell", "enemy_dendritic_cell")
    col_w = (w - 56) // 2
    scale_big = cs["scale_large"]

    for idx, key in enumerate(order):
        sprite = RENDER_CACHE[key]
        sh, sw = sprite.shape[:2]
        x0 = 28 + idx * col_w
        panel_w = col_w - 16
        panel_y0, panel_y1 = 52, h - 22
        canvas[panel_y0:panel_y1, x0:x0 + panel_w] = cs["bg_red"]
        canvas[panel_y0:panel_y0 + 2, x0:x0 + panel_w] = cs["frame_border"]
        canvas[panel_y1 - 2:panel_y1, x0:x0 + panel_w] = cs["frame_border"]
        canvas[panel_y0:panel_y1, x0:x0 + 2] = cs["frame_border"]
        canvas[panel_y0:panel_y1, x0 + panel_w - 2:x0 + panel_w] = cs["frame_border"]

        short_name = key.replace("enemy_", "").replace("_", " ").upper()
        l3.draw_text(canvas, x0 + 12, panel_y0 + 12, f"{short_name} {sw}X{sh}", cs["label_color"], scale=1)

        bw, bh = sw * scale_big, sh * scale_big
        bx = x0 + (panel_w - bw) // 2
        by = panel_y0 + 34 + (186 - bh) // 2
        l3.alpha_blit(canvas, sprite, bx, by, scale=scale_big)
        l3.draw_text(canvas, x0 + 12, panel_y0 + 210, "3X", cs["sub_label_color"], scale=1)

        sx0 = x0 + 12
        sx1 = x0 + panel_w - 12
        sy0 = panel_y0 + 226
        sy1 = panel_y1 - 12
        mid_x = (sx0 + sx1) // 2
        canvas[sy0:sy1, sx0:mid_x] = cs["bg_dark"]
        canvas[sy0:sy1, mid_x:sx1] = cs["bg_red"]
        ox = x0 + (panel_w - sw) // 2
        oy = sy0 + ((sy1 - sy0) - sh) // 2
        l3.alpha_blit(canvas, sprite, ox, oy, scale=1)
        l3.draw_text(canvas, sx0 + 4, sy0 + 4, "1X", cs["sub_label_color"], scale=1)

    out_path = os.path.join(OUT_DIR, CONTACT_SHEET_NAME + ".png")
    l3.write_png(out_path, canvas)
    print(f"level3 b44b rendered {CONTACT_SHEET_NAME} ({w}x{h}) -> {out_path}", flush=True)
    return canvas


BUILDERS = {
    "enemy_mast_cell": build_enemy_mast_cell,
    "enemy_dendritic_cell": build_enemy_dendritic_cell,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    os.makedirs(EXTRAS_DIR, exist_ok=True)
    for name, fn in BUILDERS.items():
        fn()
    build_contact_sheet()


if __name__ == "__main__":
    main()
