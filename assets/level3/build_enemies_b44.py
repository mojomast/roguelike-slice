"""Procedural Blender blood-level enemy sprites for Level 3 batch b44 (ART-L3E9).

Imports shared palette, geometry, lighting, PNG I/O, downsampling, outline,
and contact-sheet helpers from assets/level3/build_enemies.py (read-only).

Renders two organic/biomech blood-level enemies (side view facing +X, matching
enemy_sniper and existing Level 3 enemies so SkinnedSprite flip_h faces them
left in-game; transparent RGBA 8-bit PNGs with wet crimson/bile-amber look
and dark outlines for readability over red backgrounds):
  - enemy_eosinophil.png     (46x40) -> assets/level3/ and assets/level1/extras/
  - enemy_basophil.png       (52x46) -> assets/level3/ and assets/level1/extras/
  - enemies_b44_contact.png  (both at 1x and 3x) -> assets/level3/

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level3/build_enemies_b44.py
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

SEED = 4444

ASSETS = {
    "enemy_eosinophil": {"kind": "sprite", "size": (46, 40)},
    "enemy_basophil": {"kind": "sprite", "size": (52, 46)},
}

CONTACT_SHEET_NAME = "enemies_b44_contact"

STYLE = copy.deepcopy(l3.STYLE)
STYLE["seed"] = SEED
STYLE["palette"].update({
    # Bright orange-pink eosinophil cell studded with glowing granules
    "eos_deep": (0.64, 0.10, 0.22, 1.0),
    "eos_coral": (0.98, 0.34, 0.34, 1.0),
    "eos_peach": (1.00, 0.56, 0.38, 1.0),
    "eos_nucleus_dark": (0.24, 0.018, 0.10, 1.0),
    "eos_nucleus_mid": (0.48, 0.05, 0.22, 1.0),
    "eos_granule_orange": (1.00, 0.62, 0.10, 1.0),
    "eos_granule_gold": (1.00, 0.84, 0.28, 1.0),
    "eos_granule_hot": (1.00, 0.96, 0.66, 1.0),
    # Bloated dark blue-violet basophil cell with big dark speckles
    "baso_deep": (0.07, 0.04, 0.24, 1.0),
    "baso_indigo": (0.18, 0.11, 0.48, 1.0),
    "baso_violet": (0.34, 0.20, 0.74, 1.0),
    "baso_rim_light": (0.58, 0.40, 0.96, 1.0),
    "baso_speckle_core": (0.012, 0.006, 0.036, 1.0),
    "baso_speckle_edge": (0.042, 0.024, 0.11, 1.0),
})
STYLE["materials"].update({
    "eos_body": {
        "color": "eos_coral",
        "accent": "eos_deep",
        "roughness": 0.09,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.03,
        "subsurface": 0.28,
        "noise_scale": 6.5,
        "emission": 0.22,
        "emission_color": "eos_coral",
    },
    "eos_lobe": {
        "color": "eos_peach",
        "accent": "eos_coral",
        "roughness": 0.08,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.025,
        "subsurface": 0.30,
        "noise_scale": 7.5,
        "emission": 0.32,
        "emission_color": "eos_peach",
    },
    "eos_nucleus": {
        "color": "eos_nucleus_mid",
        "accent": "eos_nucleus_dark",
        "roughness": 0.14,
        "metallic": 0.02,
        "coat": 0.95,
        "coat_roughness": 0.04,
        "subsurface": 0.12,
        "noise_scale": 7.0,
        "emission": 0.08,
        "emission_color": "eos_nucleus_mid",
    },
    "eos_granule": {
        "color": "eos_granule_gold",
        "accent": "eos_granule_orange",
        "roughness": 0.06,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.02,
        "subsurface": 0.18,
        "noise_scale": 5.5,
        "emission": 2.6,
        "emission_color": "eos_granule_orange",
    },
    "eos_granule_hot": {
        "color": "eos_granule_hot",
        "accent": "eos_granule_gold",
        "roughness": 0.05,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.02,
        "subsurface": 0.12,
        "noise_scale": 4.5,
        "emission": 4.2,
        "emission_color": "eos_granule_hot",
    },
    "baso_body": {
        "color": "baso_indigo",
        "accent": "baso_deep",
        "roughness": 0.09,
        "metallic": 0.04,
        "coat": 1.0,
        "coat_roughness": 0.03,
        "subsurface": 0.22,
        "noise_scale": 6.0,
        "emission": 0.26,
        "emission_color": "baso_indigo",
    },
    "baso_bulge": {
        "color": "baso_violet",
        "accent": "baso_indigo",
        "roughness": 0.08,
        "metallic": 0.04,
        "coat": 1.0,
        "coat_roughness": 0.025,
        "subsurface": 0.24,
        "noise_scale": 7.0,
        "emission": 0.36,
        "emission_color": "baso_violet",
    },
    "baso_rim": {
        "color": "baso_rim_light",
        "accent": "baso_violet",
        "roughness": 0.07,
        "metallic": 0.05,
        "coat": 1.0,
        "coat_roughness": 0.02,
        "subsurface": 0.18,
        "noise_scale": 8.0,
        "emission": 0.80,
        "emission_color": "baso_rim_light",
    },
    "baso_speckle": {
        "color": "baso_speckle_edge",
        "accent": "baso_speckle_core",
        "roughness": 0.06,
        "metallic": 0.08,
        "coat": 1.0,
        "coat_roughness": 0.02,
        "subsurface": 0.02,
        "noise_scale": 5.0,
        "emission": 0.0,
        "emission_color": "baso_speckle_core",
    },
})
STYLE["camera"]["margin"] = 1.16
STYLE["contact_sheet"].update({
    "width": 720,
    "height": 380,
    "scale_large": 3,
})

# Data-driven geometry parameters — enemy_eosinophil (46x40)
# Round bright orange-pink cell studded with glowing granules (faces +X; flip_h faces left)
EOS_LOBES = [
    # (x, y, z, rx, ry, rz, mat_key, seed, wobble)
    (-0.04, 0.02, 0.00, 1.02, 0.88, 0.92, "eos_body", 1.3, 0.055),
    (0.42, -0.06, 0.04, 0.72, 0.68, 0.66, "eos_lobe", 2.7, 0.050),
    (-0.26, -0.04, 0.44, 0.56, 0.54, 0.52, "eos_lobe", 4.1, 0.050),
    (-0.28, -0.04, -0.44, 0.56, 0.54, 0.50, "eos_body", 5.5, 0.050),
]

EOS_BILOBED_NUCLEUS = [
    # Signature bilobed eosinophil nucleus visible on the front (-Y) face
    (-0.18, -0.78, 0.30, 0.30, 0.20, 0.28),
    (-0.14, -0.78, -0.30, 0.29, 0.20, 0.27),
]

EOS_GRANULES = [
    # (x, y, z, radius, mat_key) — glowing granules studding the perimeter & front face
    # Leading (+X) bright front cluster
    (0.96, -0.30, 0.16, 0.17, "eos_granule_hot"),
    (0.94, -0.30, -0.22, 0.16, "eos_granule"),
    (0.68, -0.68, 0.42, 0.16, "eos_granule"),
    (0.66, -0.68, -0.42, 0.17, "eos_granule_hot"),
    (0.54, -0.82, 0.02, 0.18, "eos_granule_hot"),
    # Upper & lower crest studs breaking the round silhouette
    (0.18, -0.42, 0.84, 0.17, "eos_granule_hot"),
    (-0.34, -0.36, 0.82, 0.16, "eos_granule"),
    (0.16, -0.42, -0.82, 0.16, "eos_granule"),
    (-0.36, -0.36, -0.80, 0.17, "eos_granule_hot"),
    # Mid-body & rear studs
    (0.14, -0.86, 0.44, 0.15, "eos_granule"),
    (0.12, -0.86, -0.46, 0.15, "eos_granule"),
    (-0.74, -0.56, 0.46, 0.15, "eos_granule_hot"),
    (-0.76, -0.56, -0.44, 0.15, "eos_granule"),
    (-0.96, -0.26, 0.02, 0.16, "eos_granule"),
]

EOS_VEIN_ARCS = [
    # Subtle wet crimson surface veins tying into the Level 3 blood aesthetic
    [(-0.88, -0.44, 0.22), (-0.42, -0.80, 0.56), (0.18, -0.78, 0.62), (0.76, -0.50, 0.32)],
    [(-0.88, -0.44, -0.20), (-0.40, -0.80, -0.54), (0.20, -0.78, -0.60), (0.78, -0.50, -0.28)],
]

EOS_TRAILING_CILIA = [
    # Short trailing plasma cilia at -X reinforcing +X facing
    [(-0.92, 0.02, 0.30), (-1.18, 0.00, 0.38)],
    [(-0.96, 0.02, -0.04), (-1.24, 0.00, -0.08)],
    [(-0.90, 0.02, -0.34), (-1.14, 0.00, -0.44)],
]

# Data-driven geometry parameters — enemy_basophil (52x46)
# Bloated dark blue-violet cell with big dark speckles (faces +X; flip_h faces left)
BASO_LOBES = [
    # (x, y, z, rx, ry, rz, mat_key, seed, wobble)
    (-0.02, 0.02, 0.00, 1.08, 0.94, 0.98, "baso_body", 8.2, 0.075),
    (0.44, -0.06, 0.12, 0.78, 0.72, 0.74, "baso_bulge", 9.6, 0.070),
    (0.36, -0.06, -0.46, 0.64, 0.58, 0.58, "baso_body", 11.0, 0.065),
    (-0.34, -0.04, 0.56, 0.66, 0.60, 0.56, "baso_bulge", 12.4, 0.070),
    (-0.36, -0.04, -0.54, 0.66, 0.60, 0.56, "baso_body", 13.8, 0.070),
    (-0.62, 0.00, 0.04, 0.56, 0.54, 0.64, "baso_body", 15.2, 0.065),
]

BASO_SPECKLES = [
    # (x, y, z, rx, ry, rz, with_rim) — oversized glossy dark blue-black speckles
    (0.10, -0.88, 0.06, 0.30, 0.22, 0.28, True),
    (0.64, -0.66, 0.34, 0.26, 0.20, 0.25, True),
    (0.58, -0.66, -0.36, 0.27, 0.20, 0.26, True),
    (-0.46, -0.76, 0.44, 0.26, 0.20, 0.25, True),
    (-0.48, -0.76, -0.42, 0.28, 0.20, 0.26, True),
    (-0.68, -0.64, 0.02, 0.24, 0.19, 0.24, False),
    (0.06, -0.64, 0.68, 0.24, 0.19, 0.22, True),
    (0.04, -0.64, -0.66, 0.24, 0.19, 0.22, False),
    (0.92, -0.36, -0.04, 0.22, 0.18, 0.22, True),
    (-0.88, -0.36, 0.42, 0.20, 0.17, 0.20, False),
    (-0.86, -0.36, -0.40, 0.20, 0.17, 0.20, False),
]

BASO_TENSION_RIDGES = [
    # Luminous violet stretched-membrane ridges separating the bloated lobes
    [(-0.98, -0.38, 0.20), (-0.42, -0.86, 0.18), (0.20, -0.88, 0.38), (0.86, -0.52, 0.26)],
    [(-0.96, -0.40, -0.22), (-0.36, -0.88, -0.18), (0.24, -0.86, -0.38), (0.88, -0.50, -0.24)],
    [(-0.24, -0.80, 0.78), (0.18, -0.82, 0.72), (0.60, -0.60, 0.58)],
    [(-0.26, -0.78, -0.76), (0.16, -0.80, -0.72), (0.58, -0.58, -0.56)],
]

BASO_TRAILING_TAGS = [
    # Short dark venous anchoring filaments on the -X trailing side
    ([(-0.96, 0.04, 0.24), (-1.24, 0.02, 0.32)], 0.095, "vein"),
    ([(-1.00, 0.02, -0.18), (-1.28, 0.00, -0.26)], 0.090, "deep_flesh"),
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
    m = bpy.data.materials.new("l3b44_" + key)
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


def torus_ring(name, loc, major_r, minor_r, direction, material, major_seg=24, minor_seg=10):
    obj = l3.torus_ring(
        name, loc, major_r, minor_r, direction, "wet_crimson", major_seg=major_seg, minor_seg=minor_seg
    )
    return _set_mat(obj, material)


def tube(name, points, radius, material, cyclic=False, bevel_res=3):
    obj = l3.tube(name, points, radius, "wet_crimson", cyclic=cyclic, bevel_res=bevel_res)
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
        f"level3 b44 rendered {name} ({arr.shape[1]}x{arr.shape[0]}) -> {out_path} & {extras_path}",
        flush=True,
    )
    return arr


# ---------------------------------------------------------------------------
# Enemy Builders (side view facing +X, matching enemy_sniper & Level 3 enemies)
# ---------------------------------------------------------------------------

def build_enemy_eosinophil():
    """46x40 bright orange-pink round cell studded with glowing granules (faces +X; flip_h faces left)."""
    reset_scene()

    # Main round bright orange-pink cell body
    for idx, (x, y, z, rx, ry, rz, mk, sd, wb) in enumerate(EOS_LOBES):
        blob(
            f"eos_lobe_{idx}",
            (x, y, z),
            (rx, ry, rz),
            mk,
            seed=sd,
            wobble=wb,
            subdivisions=4 if idx == 0 else 3,
        )

    # Bilobed deep-magenta inner nucleus bridged by a narrow isthmus on the front (-Y) face
    for idx, (nx, ny, nz, rx, ry, rz) in enumerate(EOS_BILOBED_NUCLEUS):
        blob(
            f"eos_nucleus_{idx}",
            (nx, ny, nz),
            (rx, ry, rz),
            "eos_nucleus",
            seed=19.0 + idx,
            wobble=0.04,
            subdivisions=3,
        )
    tube(
        "eos_nucleus_bridge",
        [(-0.18, -0.82, 0.24), (-0.28, -0.84, 0.00), (-0.14, -0.82, -0.24)],
        0.09,
        "eos_nucleus",
        bevel_res=3,
    )

    # Forward (+X) ruffled discharge rim marking the facing direction
    torus_ring(
        "eos_front_collar",
        (0.86, -0.18, 0.00),
        0.34,
        0.075,
        (0.96, -0.24, 0.00),
        "eos_lobe",
        major_seg=24,
        minor_seg=8,
    )

    # Subtle wet crimson-vein arcs tying into the blood-flesh family
    for idx, pts in enumerate(EOS_VEIN_ARCS):
        tube(f"eos_vein_{idx}", pts, 0.048, "vein", bevel_res=3)

    # Short trailing membrane cilia on -X
    for idx, pts in enumerate(EOS_TRAILING_CILIA):
        tube(f"eos_cilia_{idx}", pts, 0.062, "eos_body", bevel_res=3)

    # Glowing orange-gold acidophilic granules studding the cell
    for idx, (gx, gy, gz, gr, mk) in enumerate(EOS_GRANULES):
        # Dark recessed socket rim behind each granule for crisp contrast at 46x40
        blob(
            f"eos_granule_socket_{idx}",
            (gx * 0.96, gy + 0.07, gz * 0.96),
            (gr * 1.24, gr * 0.70, gr * 1.24),
            "eos_nucleus",
            seed=30.0 + idx,
            wobble=0.03,
            subdivisions=2,
        )
        blob(
            f"eos_granule_{idx}",
            (gx, gy, gz),
            (gr, gr * 0.86, gr),
            mk,
            seed=45.0 + idx,
            wobble=0.03,
            subdivisions=2,
        )

    return render_sprite("enemy_eosinophil")


def build_enemy_basophil():
    """52x46 bloated dark blue-violet cell with big dark speckles (faces +X; flip_h faces left)."""
    reset_scene()

    # Bloated multi-lobed dark blue-violet cell mass
    for idx, (x, y, z, rx, ry, rz, mk, sd, wb) in enumerate(BASO_LOBES):
        blob(
            f"baso_lobe_{idx}",
            (x, y, z),
            (rx, ry, rz),
            mk,
            seed=sd,
            wobble=wb,
            subdivisions=4 if idx == 0 else 3,
        )

    # Stretched luminous violet tension ridges across the bloated front (-Y) membrane
    for idx, pts in enumerate(BASO_TENSION_RIDGES):
        tube(f"baso_ridge_{idx}", pts, 0.058 if idx < 2 else 0.046, "baso_rim", bevel_res=3)

    # Short dark venous anchoring filaments on the trailing -X side
    for idx, (pts, rad, mk) in enumerate(BASO_TRAILING_TAGS):
        tube(f"baso_tag_{idx}", pts, rad, mk, bevel_res=3)
        p0, p1 = Vector(pts[0]), Vector(pts[1])
        torus_ring(
            f"baso_tag_collar_{idx}",
            p0,
            rad * 1.45,
            rad * 0.48,
            (p1 - p0).normalized(),
            "baso_rim",
            major_seg=20,
            minor_seg=8,
        )

    # Big glossy dark basophilic speckles embedded across the bloated body and rim
    for idx, (sx, sy, sz, rx, ry, rz, with_rim) in enumerate(BASO_SPECKLES):
        if with_rim:
            # Thin lighter violet stretched-membrane collar so big dark speckles pop cleanly
            blob(
                f"baso_speckle_collar_{idx}",
                (sx * 0.98, sy + 0.07, sz * 0.98),
                (rx * 1.18, ry * 0.72, rz * 1.18),
                "baso_rim",
                seed=60.0 + idx,
                wobble=0.04,
                subdivisions=3,
            )
        blob(
            f"baso_speckle_{idx}",
            (sx, sy, sz),
            (rx, ry, rz),
            "baso_speckle",
            seed=75.0 + idx,
            wobble=0.05,
            subdivisions=3,
        )

    return render_sprite("enemy_basophil")


# ---------------------------------------------------------------------------
# Contact sheet (both enemies at 1x and 3x over blood-red and dark swatches)
# ---------------------------------------------------------------------------

def build_contact_sheet():
    cs = STYLE["contact_sheet"]
    w, h = cs["width"], cs["height"]
    canvas = np.zeros((h, w, 4), dtype=np.uint8)
    canvas[:, :] = cs["bg_dark"]

    l3.draw_text(canvas, 28, 18, "LEVEL 3 BLOOD ENEMIES B44 - 1X AND 3X", cs["label_color"], scale=2)

    order = ("enemy_eosinophil", "enemy_basophil")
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
    print(f"level3 b44 rendered {CONTACT_SHEET_NAME} ({w}x{h}) -> {out_path}", flush=True)
    return canvas


BUILDERS = {
    "enemy_eosinophil": build_enemy_eosinophil,
    "enemy_basophil": build_enemy_basophil,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    os.makedirs(EXTRAS_DIR, exist_ok=True)
    for name, fn in BUILDERS.items():
        fn()
    build_contact_sheet()


if __name__ == "__main__":
    main()
