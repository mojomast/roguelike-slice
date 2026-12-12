"""Procedural Blender blood-level enemy sprites for Level 3 batch b40 (ART-L3E7).

Imports shared palette, geometry, lighting, PNG I/O, downsampling, outline,
and contact-sheet helpers from assets/level3/build_enemies.py (read-only).

Renders two organic/biomech blood-level enemies (side view facing +X, matching
enemy_sniper and existing Level 3 enemies so SkinnedSprite flip_h faces them
left in-game; transparent RGBA 8-bit PNGs with wet crimson/bile-amber look
and dark outlines for readability over red backgrounds):
  - enemy_lymph_node.png     (56x52) -> assets/level3/ and assets/level1/extras/
  - enemy_prion.png          (26x22) -> assets/level3/ and assets/level1/extras/
  - enemies_b40_contact.png  (both at 1x and 3x) -> assets/level3/

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level3/build_enemies_b40.py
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

SEED = 4040

ASSETS = {
    "enemy_lymph_node": {"kind": "sprite", "size": (56, 52)},
    "enemy_prion": {"kind": "sprite", "size": (26, 22)},
}

CONTACT_SHEET_NAME = "enemies_b40_contact"

STYLE = copy.deepcopy(l3.STYLE)
STYLE["seed"] = SEED
STYLE["palette"].update({
    # Swollen glossy bile-green-amber lymph node palette
    "lymph_olive_deep": (0.14, 0.24, 0.035, 1.0),
    "lymph_bile_green": (0.44, 0.62, 0.06, 1.0),
    "lymph_amber_mid": (0.86, 0.68, 0.07, 1.0),
    "lymph_amber_bright": (1.00, 0.88, 0.22, 1.0),
    "lymph_core_glow": (0.82, 1.00, 0.24, 1.0),
    "lymph_core_hot": (1.00, 0.98, 0.62, 1.0),
    # Twisted crimson-violet folded protein shard palette
    "prion_deep": (0.18, 0.015, 0.16, 1.0),
    "prion_violet": (0.48, 0.05, 0.42, 1.0),
    "prion_crimson": (0.86, 0.09, 0.34, 1.0),
    "prion_edge_hot": (1.00, 0.32, 0.68, 1.0),
    "prion_spark": (1.00, 0.78, 0.92, 1.0),
})
STYLE["materials"].update({
    "lymph_body": {
        "color": "lymph_bile_green",
        "accent": "lymph_olive_deep",
        "roughness": 0.09,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.03,
        "subsurface": 0.26,
        "noise_scale": 6.5,
        "emission": 0.12,
        "emission_color": "lymph_bile_green",
    },
    "lymph_lobe": {
        "color": "lymph_amber_mid",
        "accent": "lymph_bile_green",
        "roughness": 0.08,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.025,
        "subsurface": 0.28,
        "noise_scale": 7.5,
        "emission": 0.18,
        "emission_color": "lymph_amber_mid",
    },
    "lymph_core_outer": {
        "color": "lymph_core_glow",
        "accent": "lymph_amber_bright",
        "roughness": 0.06,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.02,
        "subsurface": 0.18,
        "noise_scale": 5.0,
        "emission": 2.8,
        "emission_color": "lymph_core_glow",
    },
    "lymph_core_hot": {
        "color": "lymph_core_hot",
        "accent": "lymph_core_glow",
        "roughness": 0.05,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.02,
        "subsurface": 0.10,
        "noise_scale": 4.5,
        "emission": 4.8,
        "emission_color": "lymph_core_hot",
    },
    "prion_body": {
        "color": "prion_crimson",
        "accent": "prion_deep",
        "roughness": 0.10,
        "metallic": 0.14,
        "coat": 1.0,
        "coat_roughness": 0.03,
        "subsurface": 0.14,
        "noise_scale": 8.0,
        "emission": 0.18,
        "emission_color": "prion_crimson",
    },
    "prion_fold": {
        "color": "prion_violet",
        "accent": "prion_deep",
        "roughness": 0.12,
        "metallic": 0.18,
        "coat": 1.0,
        "coat_roughness": 0.04,
        "subsurface": 0.12,
        "noise_scale": 7.0,
        "emission": 0.22,
        "emission_color": "prion_violet",
    },
    "prion_ridge": {
        "color": "prion_edge_hot",
        "accent": "prion_crimson",
        "roughness": 0.06,
        "metallic": 0.12,
        "coat": 1.0,
        "coat_roughness": 0.02,
        "subsurface": 0.16,
        "noise_scale": 6.0,
        "emission": 0.95,
        "emission_color": "prion_edge_hot",
    },
    "prion_spark": {
        "color": "prion_spark",
        "accent": "prion_edge_hot",
        "roughness": 0.05,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.02,
        "subsurface": 0.10,
        "noise_scale": 5.0,
        "emission": 3.4,
        "emission_color": "prion_spark",
    },
})
STYLE["camera"]["margin"] = 1.16
STYLE["contact_sheet"].update({
    "width": 720,
    "height": 380,
    "scale_large": 3,
})

# Data-driven geometry parameters — enemy_lymph_node (56x52)
LYMPH_LOBES = [
    # (x, y, z, rx, ry, rz, mat_key, seed, wobble)
    (-0.08, 0.02, 0.00, 1.04, 0.88, 0.96, "lymph_body", 1.1, 0.07),
    (0.46, -0.06, 0.10, 0.72, 0.68, 0.74, "lymph_lobe", 2.3, 0.06),
    (-0.22, -0.04, 0.64, 0.62, 0.56, 0.50, "lymph_lobe", 3.7, 0.07),
    (-0.26, -0.04, -0.62, 0.60, 0.55, 0.50, "lymph_body", 4.9, 0.07),
    (0.30, -0.04, -0.52, 0.52, 0.48, 0.46, "lymph_body", 6.1, 0.06),
    (0.28, -0.04, 0.56, 0.50, 0.48, 0.44, "lymph_lobe", 7.3, 0.06),
]

LYMPH_VESSEL_STUBS = [
    # Short lymphatic vessel stubs at -X hilum and upper/lower flanks
    ([(-0.92, 0.04, 0.24), (-1.22, 0.02, 0.34)], 0.11, "deep_flesh"),
    ([(-0.96, 0.02, -0.18), (-1.26, 0.00, -0.26)], 0.10, "deep_flesh"),
    ([(0.72, 0.04, 0.46), (1.02, 0.02, 0.62)], 0.085, "wet_crimson"),
]

LYMPH_VEIN_PATHS = [
    # Thick branching dark veins hugging the front (-Y) face of the swollen node
    [(-1.02, -0.46, 0.16), (-0.54, -0.84, 0.36), (-0.02, -0.86, 0.44), (0.58, -0.74, 0.36), (0.98, -0.44, 0.22)],
    [(-0.98, -0.50, -0.18), (-0.48, -0.88, -0.14), (0.04, -0.88, -0.24), (0.62, -0.72, -0.26), (1.02, -0.40, -0.12)],
    [(-0.56, -0.82, 0.36), (-0.34, -0.74, 0.78), (-0.06, -0.54, 1.00)],
    [(-0.48, -0.84, -0.18), (-0.32, -0.76, -0.72), (-0.08, -0.52, -0.98)],
    [(0.34, -0.80, 0.40), (0.52, -0.66, 0.76)],
    [(0.40, -0.78, -0.28), (0.56, -0.62, -0.68)],
]

LYMPH_FOLLICLES = [
    # Satellite germinal pustules around the pulsing core
    (-0.52, -0.76, 0.52, 0.14),
    (-0.56, -0.74, -0.48, 0.13),
    (0.68, -0.64, 0.44, 0.13),
    (0.64, -0.64, -0.42, 0.12),
]

# Data-driven geometry parameters — enemy_prion (26x22)
# Twisted folded protein ribbon sweeping from trailing fold (-X) to sharp shard tip (+X)
PRION_RIBBON_PRIMARY = [
    # (x, y, z, radius)
    (-1.02, 0.08, -0.48, 0.08),
    (-0.62, -0.06, -0.56, 0.20),
    (-0.28, -0.16, 0.06, 0.26),
    (0.06, 0.08, 0.56, 0.24),
    (0.46, -0.16, 0.18, 0.28),
    (0.84, -0.06, -0.08, 0.20),
    (1.16, 0.00, 0.04, 0.06),
]

PRION_RIBBON_SECONDARY = [
    # Counter-twisted interlocking violet beta-strand crossing behind/around the primary fold
    (-0.92, -0.06, 0.42, 0.07),
    (-0.48, 0.10, 0.48, 0.18),
    (-0.08, 0.12, -0.18, 0.22),
    (0.32, -0.12, -0.54, 0.22),
    (0.74, -0.14, -0.24, 0.18),
    (1.04, -0.04, 0.00, 0.07),
]

PRION_SHARD_SPIKES = [
    # (loc, r1, r2, length, direction, mat_key, vertices)
    # Sharp leading folded crystal-protein tip pointing +X
    ((1.06, -0.04, 0.03), 0.22, 0.015, 0.62, (0.98, 0.0, 0.14), "prion_ridge", 5),
    # Upper folded shard crest
    ((0.08, -0.10, 0.66), 0.18, 0.015, 0.48, (0.34, -0.08, 0.94), "prion_fold", 5),
    # Lower counter-folded shard fin
    ((0.36, -0.10, -0.64), 0.18, 0.015, 0.46, (0.44, -0.08, -0.90), "prion_body", 5),
    # Rear twisted tail shard at -X
    ((-1.02, 0.04, -0.46), 0.14, 0.015, 0.44, (-0.90, 0.0, -0.42), "prion_fold", 5),
    # Rear upper barb
    ((-0.94, -0.02, 0.44), 0.12, 0.015, 0.36, (-0.88, 0.0, 0.46), "prion_body", 5),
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
    m = bpy.data.materials.new("l3b40_" + key)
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


def spike(name, loc, r1, r2, length, direction, material, vertices=12, flat=False):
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


def tapered_tube(name, points_with_radius, material, bevel_res=5, resolution_u=8):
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
        f"level3 b40 rendered {name} ({arr.shape[1]}x{arr.shape[0]}) -> {out_path} & {extras_path}",
        flush=True,
    )
    return arr


# ---------------------------------------------------------------------------
# Enemy Builders (side view facing +X, matching enemy_sniper & Level 3 enemies)
# ---------------------------------------------------------------------------

def build_enemy_lymph_node():
    """56x52 swollen glossy bile-green-amber node with dark veins and a pulsing core."""
    reset_scene()

    # Main swollen multi-lobed bile-green-amber lymph node mass
    for idx, (x, y, z, rx, ry, rz, mk, sd, wb) in enumerate(LYMPH_LOBES):
        blob(
            f"lymph_lobe_{idx}",
            (x, y, z),
            (rx, ry, rz),
            mk,
            seed=sd,
            wobble=wb,
            subdivisions=4 if idx == 0 else 3,
        )

    # Short crimson-flesh afferent/efferent vessel stubs anchoring the blood-level theme
    for idx, (pts, rad, mk) in enumerate(LYMPH_VESSEL_STUBS):
        tube(f"lymph_vessel_{idx}", pts, rad, mk, bevel_res=4)
        # Flared vessel collar at the node attachment
        p0, p1 = Vector(pts[0]), Vector(pts[1])
        torus_ring(
            f"lymph_vessel_collar_{idx}",
            p0,
            rad * 1.45,
            rad * 0.48,
            (p1 - p0).normalized(),
            "vein",
            major_seg=20,
            minor_seg=8,
        )

    # Branching dark veins hugging the glossy front (-Y) surface
    for idx, pts in enumerate(LYMPH_VEIN_PATHS):
        tube(f"lymph_vein_{idx}", pts, 0.068 if idx < 2 else 0.048, "vein", bevel_res=3)

    # Recessed dark venous socket framing the pulsing central germinal core
    torus_ring(
        "lymph_core_collar_outer",
        (0.08, -0.78, 0.04),
        0.42,
        0.095,
        (0.08, -0.99, 0.04),
        "vein",
        major_seg=28,
        minor_seg=10,
    )
    torus_ring(
        "lymph_core_collar_inner",
        (0.08, -0.84, 0.04),
        0.34,
        0.065,
        (0.08, -0.99, 0.04),
        "deep_flesh",
        major_seg=24,
        minor_seg=8,
    )

    # Pulsing glowing bile-green-amber core (outer halo + hot white-yellow center)
    blob(
        "lymph_core_outer",
        (0.08, -0.86, 0.04),
        (0.32, 0.24, 0.32),
        "lymph_core_outer",
        seed=15.0,
        wobble=0.05,
        subdivisions=3,
    )
    blob(
        "lymph_core_hot",
        (0.11, -1.04, 0.06),
        (0.16, 0.12, 0.16),
        "lymph_core_hot",
        seed=18.5,
        wobble=0.03,
        subdivisions=3,
    )

    # Satellite glowing germinal follicles nestled between the dark veins
    for idx, (fx, fy, fz, fr) in enumerate(LYMPH_FOLLICLES):
        blob(
            f"lymph_follicle_rim_{idx}",
            (fx, fy + 0.05, fz),
            (fr * 1.32, fr * 0.65, fr * 1.32),
            "vein",
            seed=22.0 + idx,
            wobble=0.04,
            subdivisions=2,
        )
        blob(
            f"lymph_follicle_{idx}",
            (fx, fy, fz),
            (fr, fr * 0.72, fr),
            "bile_glow",
            seed=26.0 + idx,
            wobble=0.03,
            subdivisions=2,
        )

    return render_sprite("enemy_lymph_node")


def build_enemy_prion():
    """26x22 small twisted crimson-violet folded protein shard (faces +X; flip_h faces left)."""
    reset_scene()

    # Primary twisted crimson folded protein ribbon
    tapered_tube(
        "prion_ribbon_primary",
        PRION_RIBBON_PRIMARY,
        "prion_body",
        bevel_res=2,
        resolution_u=8,
    )

    # Secondary counter-twisted violet beta-strand interlocking around the primary fold
    tapered_tube(
        "prion_ribbon_secondary",
        PRION_RIBBON_SECONDARY,
        "prion_fold",
        bevel_res=2,
        resolution_u=8,
    )

    # Sharp faceted folded shard spikes giving crisp angular protein-crystal silhouette
    for idx, (loc, r1, r2, length, direction, mk, verts) in enumerate(PRION_SHARD_SPIKES):
        spike(
            f"prion_shard_{idx}",
            loc,
            r1,
            r2,
            length,
            direction,
            mk,
            vertices=verts,
            flat=True,
        )

    # Bright glossy crimson-violet crease ridge running along the front-most fold
    tapered_tube(
        "prion_front_ridge",
        [
            (-0.44, -0.26, -0.34, 0.05),
            (-0.14, -0.34, 0.08, 0.085),
            (0.28, -0.34, 0.24, 0.095),
            (0.74, -0.26, -0.02, 0.08),
            (1.06, -0.14, 0.03, 0.04),
        ],
        "prion_ridge",
        bevel_res=2,
        resolution_u=8,
    )

    # Dark venous shadow crease weaving through the twisted center for depth
    tube(
        "prion_dark_seam",
        [(-0.62, -0.24, 0.24), (-0.18, -0.30, -0.18), (0.34, -0.28, -0.34)],
        0.055,
        "vein",
        bevel_res=2,
    )

    # Hot catalytic misfold glint near the leading fold so it pops at 26x22
    blob(
        "prion_spark_core",
        (0.42, -0.38, 0.14),
        (0.11, 0.08, 0.11),
        "prion_spark",
        seed=33.0,
        wobble=0.02,
        subdivisions=2,
    )

    return render_sprite("enemy_prion")


# ---------------------------------------------------------------------------
# Contact sheet (both enemies at 1x and 3x over blood-red and dark swatches)
# ---------------------------------------------------------------------------

def build_contact_sheet():
    cs = STYLE["contact_sheet"]
    w, h = cs["width"], cs["height"]
    canvas = np.zeros((h, w, 4), dtype=np.uint8)
    canvas[:, :] = cs["bg_dark"]

    l3.draw_text(canvas, 28, 18, "LEVEL 3 BLOOD ENEMIES B40 - 1X AND 3X", cs["label_color"], scale=2)

    order = ("enemy_lymph_node", "enemy_prion")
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
    print(f"level3 b40 rendered {CONTACT_SHEET_NAME} ({w}x{h}) -> {out_path}", flush=True)
    return canvas


BUILDERS = {
    "enemy_lymph_node": build_enemy_lymph_node,
    "enemy_prion": build_enemy_prion,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    os.makedirs(EXTRAS_DIR, exist_ok=True)
    for name, fn in BUILDERS.items():
        fn()
    build_contact_sheet()


if __name__ == "__main__":
    main()
