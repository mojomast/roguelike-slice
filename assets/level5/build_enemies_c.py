"""Procedural Blender biomechanical enemy sprites for Level 5 batch C (ART-L5E3).

Imports shared PNG I/O, downsampling, dark outline, camera framing, geometry,
and contact-sheet helpers from assets/level3/build_enemies.py (read-only).

Renders three Level 5 biomechanical enemy sprites (side view facing +X so
SkinnedSprite flip_h faces them left in-game; transparent RGBA 8-bit PNGs):
  - enemy_coolant_leech.png (48x44) -> assets/level5/ and assets/level1/extras/
  - enemy_rivet_mine.png    (48x44) -> assets/level5/ and assets/level1/extras/
  - enemy_gear_grinder.png  (48x44) -> assets/level5/ and assets/level1/extras/
  - enemies_c_contact.png   (all three at 1x and 3x) -> assets/level5/

Style: Biomechanical world — ribbed ivory bone and deep wet sinew fused with
chrome pistons, steam vents, oxidised copper patina, and vivid green-amber glow.
Clean readability: fewer and thicker forms, negative space inside each sprite,
and bold silhouettes that pop at 1x against busy biomech backgrounds while
sitting cleanly beside the neon protagonist.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level5/build_enemies_c.py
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
LEVEL3_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "level3"))
if LEVEL3_DIR not in sys.path:
    sys.path.insert(0, LEVEL3_DIR)

import build_enemies as l3  # noqa: E402

if os.environ.get("LEVEL5_OUT"):
    OUT_DIR = os.environ["LEVEL5_OUT"]
    EXTRAS_DIR = os.environ.get("LEVEL1_EXTRAS_OUT") or os.path.join(OUT_DIR, "extras")
else:
    OUT_DIR = SCRIPT_DIR
    EXTRAS_DIR = os.environ.get("LEVEL1_EXTRAS_OUT") or os.path.abspath(
        os.path.join(SCRIPT_DIR, "..", "level1", "extras")
    )

SEED = 5303

ASSETS = {
    "enemy_coolant_leech": {"kind": "sprite", "size": (48, 44)},
    "enemy_rivet_mine": {"kind": "sprite", "size": (48, 44)},
    "enemy_gear_grinder": {"kind": "sprite", "size": (48, 44)},
}

CONTACT_SHEET_NAME = "enemies_c_contact"

STYLE = copy.deepcopy(l3.STYLE)
STYLE["seed"] = SEED
STYLE["palette"] = {
    # Ribbed bone
    "bone_ivory": (0.86, 0.80, 0.64, 1.0),
    "bone_shadow": (0.36, 0.30, 0.22, 1.0),
    # Wet sinew (deep, uncluttered dark flesh for negative-space cavities)
    "sinew_deep": (0.14, 0.025, 0.040, 1.0),
    "sinew_mid": (0.42, 0.075, 0.11, 1.0),
    # Chrome pistons & dark gunmetal
    "chrome_bright": (0.82, 0.90, 0.94, 1.0),
    "chrome_mid": (0.44, 0.50, 0.56, 1.0),
    "gunmetal": (0.14, 0.17, 0.20, 1.0),
    "gunmetal_dark": (0.06, 0.08, 0.09, 1.0),
    # Oxidised copper & weathered bronze
    "patina_teal": (0.20, 0.58, 0.50, 1.0),
    "patina_deep": (0.08, 0.26, 0.24, 1.0),
    "copper_warm": (0.64, 0.32, 0.16, 1.0),
    "copper_dark": (0.26, 0.12, 0.07, 1.0),
    # Green-amber bio-coolant & furnace glow
    "glow_green": (0.28, 0.98, 0.26, 1.0),
    "glow_green_dark": (0.06, 0.34, 0.08, 1.0),
    "glow_amber": (1.00, 0.72, 0.10, 1.0),
    "glow_hot": (0.90, 1.00, 0.34, 1.0),
}
STYLE["materials"] = {
    "bone": {
        "color": "bone_ivory",
        "accent": "bone_shadow",
        "roughness": 0.30,
        "metallic": 0.06,
        "coat": 0.45,
        "coat_roughness": 0.14,
        "subsurface": 0.04,
        "noise_scale": 4.5,
        "emission": 0.08,
        "emission_color": "bone_ivory",
    },
    "sinew": {
        "color": "sinew_mid",
        "accent": "sinew_deep",
        "roughness": 0.16,
        "metallic": 0.0,
        "coat": 0.95,
        "coat_roughness": 0.06,
        "subsurface": 0.14,
        "noise_scale": 5.0,
        "emission": 0.0,
        "emission_color": "sinew_deep",
    },
    "cavity": {
        "color": "gunmetal_dark",
        "accent": "sinew_deep",
        "roughness": 0.42,
        "metallic": 0.15,
        "coat": 0.2,
        "coat_roughness": 0.20,
        "subsurface": 0.0,
        "noise_scale": 4.0,
        "emission": 0.0,
        "emission_color": "gunmetal_dark",
    },
    "chrome": {
        "color": "chrome_bright",
        "accent": "chrome_mid",
        "roughness": 0.14,
        "metallic": 0.88,
        "coat": 0.75,
        "coat_roughness": 0.05,
        "subsurface": 0.0,
        "noise_scale": 6.0,
        "emission": 0.14,
        "emission_color": "chrome_bright",
    },
    "gunmetal": {
        "color": "gunmetal",
        "accent": "gunmetal_dark",
        "roughness": 0.28,
        "metallic": 0.72,
        "coat": 0.35,
        "coat_roughness": 0.12,
        "subsurface": 0.0,
        "noise_scale": 5.0,
        "emission": 0.0,
        "emission_color": "gunmetal",
    },
    "patina": {
        "color": "patina_teal",
        "accent": "patina_deep",
        "roughness": 0.36,
        "metallic": 0.42,
        "coat": 0.35,
        "coat_roughness": 0.16,
        "subsurface": 0.0,
        "noise_scale": 4.5,
        "emission": 0.06,
        "emission_color": "patina_teal",
    },
    "copper": {
        "color": "copper_warm",
        "accent": "copper_dark",
        "roughness": 0.26,
        "metallic": 0.76,
        "coat": 0.45,
        "coat_roughness": 0.10,
        "subsurface": 0.0,
        "noise_scale": 5.0,
        "emission": 0.04,
        "emission_color": "copper_warm",
    },
    "glow_green": {
        "color": "glow_green",
        "accent": "glow_green_dark",
        "roughness": 0.08,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.03,
        "subsurface": 0.16,
        "noise_scale": 4.5,
        "emission": 2.6,
        "emission_color": "glow_green",
    },
    "glow_amber": {
        "color": "glow_amber",
        "accent": "copper_warm",
        "roughness": 0.08,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.03,
        "subsurface": 0.12,
        "noise_scale": 4.5,
        "emission": 2.8,
        "emission_color": "glow_amber",
    },
    "glow_hot": {
        "color": "glow_hot",
        "accent": "glow_green",
        "roughness": 0.06,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.02,
        "subsurface": 0.10,
        "noise_scale": 4.0,
        "emission": 4.0,
        "emission_color": "glow_hot",
    },
}
STYLE["shading"] = {
    "world_color": (0.03, 0.045, 0.042, 1.0),
    "world_strength": 0.55,
    "key_energy": 4.4,
    "key_color": (0.96, 0.98, 1.00),
    "fill_energy": 1.6,
    "fill_color": (0.58, 0.84, 0.72),
    "rim_energy": 2.9,
    "rim_color": (0.95, 0.96, 0.62),
    "glint_energy": 150.0,
    "glint_color": (0.92, 1.00, 0.90),
}
STYLE["render"] = {
    "engine": "BLENDER_EEVEE_NEXT",
    "samples": 8,
    "supersample": 2,
}
STYLE["camera"] = {
    "distance": 18.0,
    "margin": 1.14,
}
STYLE["outline"] = {
    "enabled": True,
    "rgba": (10, 14, 13, 255),
    "alpha_threshold": 48,
    "interior_alpha_floor": 220,
}
STYLE["contact_sheet"] = {
    "width": 920,
    "height": 420,
    "bg_biomech": (48, 36, 30, 255),
    "bg_dark": (14, 18, 17, 255),
    "frame_border": (78, 132, 114, 255),
    "label_color": (232, 245, 162, 255),
    "sub_label_color": (162, 212, 194, 255),
    "scale_large": 3,
}

# ---------------------------------------------------------------------------
# Data-driven geometry parameters — enemy_coolant_leech (48x44)
# S-curved biomech coolant leech with ribbed bone, chrome piston, glowing
# green-amber coolant bladders, and twin aimed-pair nozzles facing +X.
# ---------------------------------------------------------------------------
LEECH_SEGMENTS = [
    # (x, z, rx, ry, rz, mat_key, seed)
    (-1.32, -0.18, 0.30, 0.28, 0.28, "patina", 1.1),
    (-0.84, -0.34, 0.42, 0.38, 0.40, "sinew", 2.2),
    (-0.24, -0.04, 0.48, 0.44, 0.46, "patina", 3.3),
    (0.36, 0.28, 0.48, 0.44, 0.46, "sinew", 4.4),
    (0.92, 0.14, 0.46, 0.44, 0.48, "bone", 5.5),
]
LEECH_RIB_ARCHES = [
    # Thick, sparse ivory-bone rib arches (clean readability, no thin noise)
    [(-0.92, -0.34, -0.02), (-0.82, -0.44, -0.34), (-0.70, -0.30, -0.66)],
    [(-0.34, -0.38, 0.34), (-0.22, -0.50, -0.04), (-0.12, -0.36, -0.42)],
    [(0.26, -0.38, 0.66), (0.38, -0.50, 0.28), (0.48, -0.36, -0.10)],
]
LEECH_COOLANT_BLADDERS = [
    # (x, y, z, radius, mat_key) — bold glowing coolant reservoirs
    (-0.84, -0.34, -0.34, 0.17, "glow_green"),
    (-0.24, -0.42, -0.02, 0.21, "glow_hot"),
    (0.36, -0.42, 0.28, 0.20, "glow_green"),
]
LEECH_NOZZLES = [
    # Twin forward aimed-pair nozzles at +X (upper & lower)
    ((1.38, -0.06, 0.32), (1.0, 0.0, 0.20), 0.14, 0.46),
    ((1.38, -0.06, -0.06), (1.0, 0.0, -0.18), 0.14, 0.46),
]

# ---------------------------------------------------------------------------
# Data-driven geometry parameters — enemy_rivet_mine (48x44)
# Chunky oxidised-copper & bone naval biomech mine with 6 thick radial
# rivet-spikes, clean negative-space shell, and glowing green-amber burst core.
# ---------------------------------------------------------------------------
MINE_SPIKE_ANGLES_DEG = (0, 60, 120, 180, 240, 300)
MINE_SHELL_RADIUS = 0.88
MINE_SPIKE_INNER_R = 0.86
MINE_SPIKE_LENGTH = 0.56
MINE_VIEWPORT_RADIUS = 0.44

# ---------------------------------------------------------------------------
# Data-driven geometry parameters — enemy_gear_grinder (48x44)
# Bold 8-tooth chrome & bone buzzsaw cogwheel with clean dark recessed hub
# (negative space inside the wheel), glowing green-amber furnace axle,
# and forward +X armored ram-hood + rear -X steam exhaust vent.
# ---------------------------------------------------------------------------
GRINDER_TOOTH_COUNT = 8
GRINDER_RIM_MAJOR_R = 0.90
GRINDER_RIM_MINOR_R = 0.21
GRINDER_TOOTH_OFFSET_R = 1.18
GRINDER_AXLE_RADIUS = 0.34

MATS = {}
RENDER_CACHE = {}


def reset_scene():
    MATS.clear()
    scene = l3.reset_scene()
    if scene.world:
        bg = scene.world.node_tree.nodes.get("Background")
        if bg:
            bg.inputs["Color"].default_value = STYLE["shading"]["world_color"]
            bg.inputs["Strength"].default_value = STYLE["shading"]["world_strength"]
    scene.render.engine = STYLE["render"]["engine"]
    if hasattr(scene, "eevee"):
        scene.eevee.taa_render_samples = STYLE["render"]["samples"]
    return scene


def mat(key):
    if key in MATS:
        return MATS[key]
    spec = STYLE["materials"][key]
    pal = STYLE["palette"]
    m = bpy.data.materials.new("l5c_" + key)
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
    noise.inputs["Detail"].default_value = 2.5
    noise.inputs["Roughness"].default_value = 0.55

    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.30
    ramp.color_ramp.elements[0].color = pal[spec["accent"]]
    ramp.color_ramp.elements[1].position = 0.72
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


def blob(name, loc, scale, material, seed=0.0, wobble=0.04, subdivisions=3, rot=(0.0, 0.0, 0.0)):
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


def torus_ring(name, loc, major_r, minor_r, direction, material, major_seg=28, minor_seg=12):
    obj = l3.torus_ring(
        name, loc, major_r, minor_r, direction, "wet_crimson", major_seg=major_seg, minor_seg=minor_seg
    )
    return _set_mat(obj, material)


def tube(name, points, radius, material, cyclic=False, bevel_res=3):
    obj = l3.tube(name, points, radius, "wet_crimson", cyclic=cyclic, bevel_res=bevel_res)
    return _set_mat(obj, material)


def cylinder(name, loc, radius, length, direction, material, vertices=16):
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=vertices, radius=radius, depth=length, location=loc
    )
    obj = bpy.context.object
    obj.name = name
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = Vector(direction).normalized().to_track_quat("Z", "Y")
    l3.smooth(obj)
    return _set_mat(obj, material)


def box(name, loc, scale, direction, material):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc)
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = Vector(direction).normalized().to_track_quat("Z", "Y")
    return _set_mat(obj, material)


def add_lights():
    sh = STYLE["shading"]

    def sun(name, energy, color, rot):
        data = bpy.data.lights.new(name, "SUN")
        data.energy = energy
        data.color = color
        obj = bpy.data.objects.new(name, data)
        obj.rotation_euler = rot
        bpy.context.collection.objects.link(obj)

    sun("KeySun", sh["key_energy"], sh["key_color"], (math.radians(46), math.radians(-24), math.radians(-26)))
    sun("FillSun", sh["fill_energy"], sh["fill_color"], (math.radians(-32), math.radians(30), math.radians(24)))
    sun("RimSun", sh["rim_energy"], sh["rim_color"], (math.radians(68), math.radians(42), math.radians(150)))

    pt = bpy.data.lights.new("ChromeGlint", "POINT")
    pt.energy = sh["glint_energy"]
    pt.color = sh["glint_color"]
    pt.shadow_soft_size = 0.25
    pt_obj = bpy.data.objects.new("ChromeGlint", pt)
    pt_obj.location = (-0.5, -4.4, 2.5)
    bpy.context.collection.objects.link(pt_obj)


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

    arr = l3.downsample_premultiplied(hi, ss)
    prev_outline = l3.STYLE["outline"]
    try:
        l3.STYLE["outline"] = STYLE["outline"]
        arr = l3.apply_dark_outline(arr)
    finally:
        l3.STYLE["outline"] = prev_outline

    out_path = os.path.join(OUT_DIR, name + ".png")
    l3.write_png(out_path, arr)
    extras_path = os.path.join(EXTRAS_DIR, name + ".png")
    l3.write_png(extras_path, arr)
    RENDER_CACHE[name] = arr
    print(
        f"level5 c rendered {name} ({arr.shape[1]}x{arr.shape[0]}) -> {out_path} & {extras_path}",
        flush=True,
    )
    return arr


# ---------------------------------------------------------------------------
# Enemy Builders (side view facing +X; SkinnedSprite flip_h faces left in-game)
# ---------------------------------------------------------------------------

def build_enemy_coolant_leech():
    """48x44 S-curved biomech coolant leech with twin aimed-pair nozzles (+X)."""
    reset_scene()

    # Chunky S-curved body segments with clean surface contrast
    for idx, (x, z, rx, ry, rz, mk, sd) in enumerate(LEECH_SEGMENTS):
        blob(f"leech_seg_{idx}", (x, 0.0, z), (rx, ry, rz), mk, seed=sd, wobble=0.035, subdivisions=3)
        if idx > 0:
            px, pz = LEECH_SEGMENTS[idx - 1][0], LEECH_SEGMENTS[idx - 1][1]
            mx, mz = (x + px) * 0.5, (z + pz) * 0.5
            r_ring = min(rz, LEECH_SEGMENTS[idx - 1][4]) * 0.86
            torus_ring(
                f"leech_collar_{idx}",
                (mx, 0.0, mz),
                r_ring,
                0.08,
                (x - px, 0.0, z - pz),
                "copper",
                major_seg=24,
                minor_seg=10,
            )

    # Thick chrome dorsal piston spine linking the S-curve cleanly
    tube(
        "leech_chrome_spine",
        [(-1.02, -0.10, 0.06), (-0.28, -0.12, 0.42), (0.40, -0.12, 0.72), (0.96, -0.08, 0.56)],
        0.10,
        "chrome",
        bevel_res=4,
    )

    # Fewer, thicker ivory-bone rib arches wrapping over the middle segments
    for idx, pts in enumerate(LEECH_RIB_ARCHES):
        tube(f"leech_rib_{idx}", pts, 0.085, "bone", bevel_res=3)

    # Bold glowing green-amber coolant bladders along the flank
    for idx, (bx, by, bz, br, mk) in enumerate(LEECH_COOLANT_BLADDERS):
        torus_ring(
            f"leech_tank_rim_{idx}",
            (bx, by + 0.03, bz),
            br * 1.10,
            0.055,
            (0.0, -1.0, 0.0),
            "gunmetal",
            major_seg=20,
            minor_seg=8,
        )
        blob(f"leech_tank_{idx}", (bx, by, bz), (br, br * 0.72, br), mk, seed=10.0 + idx, wobble=0.02, subdivisions=3)

    # Trailing oxidised copper exhaust sucker at -X
    torus_ring("leech_tail_vent", (-1.58, 0.0, -0.12), 0.22, 0.09, (-1.0, 0.0, 0.22), "copper")
    blob("leech_tail_core", (-1.54, 0.0, -0.12), (0.14, 0.14, 0.14), "cavity", wobble=0.0, subdivisions=2)

    # Twin aimed-pair chrome/copper fire nozzles at +X with glowing inner gullet
    blob("leech_mouth_cavity", (1.18, -0.06, 0.13), (0.28, 0.28, 0.34), "cavity", wobble=0.0, subdivisions=2)
    blob("leech_mouth_glow", (1.26, -0.14, 0.13), (0.17, 0.16, 0.20), "glow_amber", wobble=0.02, subdivisions=2)
    for idx, (pos, direction, rad, length) in enumerate(LEECH_NOZZLES):
        cylinder(f"leech_nozzle_{idx}", pos, rad, length, direction, "chrome", vertices=14)
        tip = Vector(pos) + Vector(direction).normalized() * (length * 0.52)
        torus_ring(f"leech_nozzle_lip_{idx}", tip, rad * 0.95, 0.05, direction, "copper", major_seg=20, minor_seg=8)
        blob(f"leech_nozzle_tip_{idx}", tip, (0.08, 0.08, 0.08), "glow_hot", wobble=0.0, subdivisions=2)

    # Single bold glowing sensor eye on the bone head cowl
    blob("leech_eye", (0.98, -0.44, 0.34), (0.13, 0.08, 0.12), "glow_hot", wobble=0.0, subdivisions=2)

    return render_sprite("enemy_coolant_leech")


def build_enemy_rivet_mine():
    """48x44 drifting biomech rivet mine with bold radial spikes and burst core (+X)."""
    reset_scene()

    r = MINE_SHELL_RADIUS
    # Clean, uncluttered oxidised-copper spherical pressure hull (negative space!)
    blob("mine_hull", (0.0, 0.0, 0.0), (r, r * 0.84, r), "patina", seed=12.0, wobble=0.02, subdivisions=4)

    # Heavy riveted bronze-copper equatorial band framing the hull cleanly
    torus_ring("mine_band_outer", (0.0, -0.04, 0.0), r * 0.96, 0.13, (0.0, -1.0, 0.0), "copper", major_seg=32, minor_seg=12)

    # Two chunky ivory-bone armor brow plates (top & bottom) for biomech fusion
    blob("mine_bone_top", (0.04, -0.12, 0.62), (0.64, 0.44, 0.30), "bone", seed=16.0, wobble=0.03, subdivisions=3)
    blob("mine_bone_bot", (0.04, -0.12, -0.62), (0.64, 0.44, 0.30), "bone", seed=19.0, wobble=0.03, subdivisions=3)

    # 6 thick radial rivet-spikes with generous negative space between them
    for idx, deg in enumerate(MINE_SPIKE_ANGLES_DEG):
        ang = math.radians(deg)
        dx, dz = math.cos(ang), math.sin(ang)
        direction = (dx, 0.0, dz)
        base_pos = (dx * MINE_SPIKE_INNER_R, 0.0, dz * MINE_SPIKE_INNER_R)
        tip_pos = (
            dx * (MINE_SPIKE_INNER_R + MINE_SPIKE_LENGTH * 0.52),
            0.0,
            dz * (MINE_SPIKE_INNER_R + MINE_SPIKE_LENGTH * 0.52),
        )
        # Wide chrome rivet collar at base
        torus_ring(f"mine_rivet_collar_{idx}", base_pos, 0.19, 0.075, direction, "gunmetal", major_seg=20, minor_seg=8)
        # Forward (+X) spike is an extra-bold pressure plunger; rear (-X) is a copper steam vent
        if deg == 0:
            cylinder("mine_front_plunger", tip_pos, 0.15, MINE_SPIKE_LENGTH * 1.12, direction, "chrome", vertices=14)
            cap = (dx * (MINE_SPIKE_INNER_R + MINE_SPIKE_LENGTH * 1.06), 0.0, 0.0)
            blob("mine_front_cap", cap, (0.17, 0.17, 0.17), "glow_amber", wobble=0.0, subdivisions=2)
        elif deg == 180:
            cylinder("mine_rear_vent", tip_pos, 0.19, MINE_SPIKE_LENGTH * 0.78, direction, "copper", vertices=14)
            vent_lip = (dx * (MINE_SPIKE_INNER_R + MINE_SPIKE_LENGTH * 0.90), 0.0, 0.0)
            torus_ring("mine_rear_lip", vent_lip, 0.18, 0.065, direction, "gunmetal", major_seg=20, minor_seg=8)
        else:
            spike(f"mine_spike_{idx}", tip_pos, 0.17, 0.06, MINE_SPIKE_LENGTH, direction, "chrome", vertices=12)
            cap_pos = (
                dx * (MINE_SPIKE_INNER_R + MINE_SPIKE_LENGTH * 0.96),
                0.0,
                dz * (MINE_SPIKE_INNER_R + MINE_SPIKE_LENGTH * 0.96),
            )
            cap_mat = "glow_green" if dx > 0 else "bone"
            blob(f"mine_cap_{idx}", cap_pos, (0.12, 0.12, 0.12), cap_mat, wobble=0.0, subdivisions=2)

    # Large high-contrast central burst core viewport on front (-Y) face
    vr = MINE_VIEWPORT_RADIUS
    torus_ring("mine_core_bezel", (0.06, -0.74, 0.0), vr * 1.12, 0.11, (0.0, -1.0, 0.0), "gunmetal", major_seg=28, minor_seg=10)
    blob("mine_core_cavity", (0.06, -0.70, 0.0), (vr * 1.02, 0.18, vr * 1.02), "cavity", wobble=0.0, subdivisions=3)
    blob("mine_core_glow", (0.06, -0.78, 0.0), (vr * 0.84, 0.20, vr * 0.84), "glow_green", seed=25.0, wobble=0.02, subdivisions=3)
    blob("mine_core_hot", (0.12, -0.88, 0.04), (vr * 0.44, 0.14, vr * 0.44), "glow_hot", seed=29.0, wobble=0.01, subdivisions=2)

    # 4 chunky chrome rivets around the core bezel
    for idx, deg in enumerate((45, 135, 225, 315)):
        ang = math.radians(deg)
        rx = 0.06 + math.cos(ang) * (vr * 1.14)
        rz = math.sin(ang) * (vr * 1.14)
        blob(f"mine_rivet_{idx}", (rx, -0.84, rz), (0.095, 0.08, 0.095), "chrome", wobble=0.0, subdivisions=2)

    return render_sprite("enemy_rivet_mine")


def build_enemy_gear_grinder():
    """48x44 rolling biomech gear grinder with 8 chunky teeth and furnace axle (+X)."""
    reset_scene()

    # Main oxidised-copper & gunmetal outer gear ring
    torus_ring(
        "grinder_rim",
        (0.0, 0.0, 0.0),
        GRINDER_RIM_MAJOR_R,
        GRINDER_RIM_MINOR_R,
        (0.0, -1.0, 0.0),
        "patina",
        major_seg=36,
        minor_seg=14,
    )
    # Recessed dark inner disc creating clean negative space inside the wheel
    cylinder("grinder_inner_disc", (0.0, 0.14, 0.0), GRINDER_RIM_MAJOR_R * 0.82, 0.28, (0.0, 1.0, 0.0), "cavity", vertices=28)

    # 8 thick, bold chrome & bone gear teeth with crisp gaps between them
    for i in range(GRINDER_TOOTH_COUNT):
        ang = i * math.tau / GRINDER_TOOTH_COUNT + math.pi / GRINDER_TOOTH_COUNT
        dx, dz = math.cos(ang), math.sin(ang)
        tx = dx * GRINDER_TOOTH_OFFSET_R
        tz = dz * GRINDER_TOOTH_OFFSET_R
        t_mat = "chrome" if (i % 2 == 0) else "bone"
        # Chunky trapezoidal cog tooth
        box(
            f"grinder_tooth_{i}",
            (tx, 0.0, tz),
            (0.32, 0.34, 0.44),
            (dx, 0.0, dz),
            t_mat,
        )
        # Rivet bolt on the rim beneath every other tooth
        if i % 2 == 0:
            rx = dx * GRINDER_RIM_MAJOR_R
            rz = dz * GRINDER_RIM_MAJOR_R
            blob(f"grinder_rim_rivet_{i}", (rx, -0.22, rz), (0.10, 0.08, 0.10), "copper", wobble=0.0, subdivisions=2)

    # 3 thick structural spokes (fewer, thicker lines leaving wide negative space)
    for i in range(3):
        ang = i * math.tau / 3.0 + math.radians(15.0)
        dx, dz = math.cos(ang), math.sin(ang)
        mid = (dx * 0.56, -0.02, dz * 0.56)
        cylinder(f"grinder_spoke_{i}", mid, 0.11, 0.58, (dx, 0.0, dz), "sinew", vertices=12)

    # Forward (+X) armored bone-and-copper ram hood so the grinder clearly faces +X
    tube(
        "grinder_front_hood",
        [(0.34, -0.18, 0.94), (0.94, -0.20, 0.52), (1.16, -0.18, 0.00), (0.94, -0.20, -0.52)],
        0.14,
        "copper",
        bevel_res=4,
    )
    # Forward chrome cutting fang at +X nose
    spike("grinder_ram_fang", (1.36, -0.10, 0.02), 0.19, 0.04, 0.46, (1.0, 0.0, 0.0), "chrome", vertices=10)

    # Rear (-X) angled steam exhaust pipe (signals forward speed-up thrust)
    cylinder("grinder_exhaust", (-1.18, -0.08, 0.34), 0.14, 0.52, (-0.94, 0.0, 0.34), "gunmetal", vertices=14)
    blob("grinder_exhaust_glow", (-1.40, -0.08, 0.42), (0.12, 0.11, 0.12), "glow_amber", wobble=0.02, subdivisions=2)

    # Central biomechanical furnace axle: bone/chrome collar + vivid green-amber core
    ar = GRINDER_AXLE_RADIUS
    torus_ring("grinder_axle_ring", (0.0, -0.18, 0.0), ar * 1.15, 0.11, (0.0, -1.0, 0.0), "bone", major_seg=28, minor_seg=10)
    blob("grinder_axle_glow", (0.0, -0.22, 0.0), (ar * 0.88, 0.20, ar * 0.88), "glow_green", seed=41.0, wobble=0.02, subdivisions=3)
    blob("grinder_axle_hot", (0.04, -0.32, 0.03), (ar * 0.48, 0.14, ar * 0.48), "glow_hot", seed=45.0, wobble=0.01, subdivisions=2)

    return render_sprite("enemy_gear_grinder")


# ---------------------------------------------------------------------------
# Contact sheet (all three at 1x and 3x over biomech and dark swatches)
# ---------------------------------------------------------------------------

def build_contact_sheet():
    cs = STYLE["contact_sheet"]
    w, h = cs["width"], cs["height"]
    canvas = np.zeros((h, w, 4), dtype=np.uint8)
    canvas[:, :] = cs["bg_dark"]

    l3.draw_text(canvas, 28, 20, "LEVEL 5 BIOMECH ENEMIES C - 1X AND 3X", cs["label_color"], scale=2)

    order = ("enemy_coolant_leech", "enemy_rivet_mine", "enemy_gear_grinder")
    col_w = (w - 56) // 3
    scale_big = cs["scale_large"]

    for idx, key in enumerate(order):
        sprite = RENDER_CACHE[key]
        sh, sw = sprite.shape[:2]
        x0 = 28 + idx * col_w
        panel_w = col_w - 16
        panel_y0, panel_y1 = 56, h - 24
        canvas[panel_y0:panel_y1, x0:x0 + panel_w] = cs["bg_biomech"]
        canvas[panel_y0:panel_y0 + 2, x0:x0 + panel_w] = cs["frame_border"]
        canvas[panel_y1 - 2:panel_y1, x0:x0 + panel_w] = cs["frame_border"]
        canvas[panel_y0:panel_y1, x0:x0 + 2] = cs["frame_border"]
        canvas[panel_y0:panel_y1, x0 + panel_w - 2:x0 + panel_w] = cs["frame_border"]

        short_name = key.replace("enemy_", "").replace("_", " ").upper()
        l3.draw_text(canvas, x0 + 12, panel_y0 + 12, f"{short_name} {sw}X{sh}", cs["label_color"], scale=1)

        bw, bh = sw * scale_big, sh * scale_big
        bx = x0 + (panel_w - bw) // 2
        by = panel_y0 + 36 + (220 - bh) // 2
        l3.alpha_blit(canvas, sprite, bx, by, scale=scale_big)
        l3.draw_text(canvas, x0 + 12, panel_y0 + 258, "3X", cs["sub_label_color"], scale=1)

        sx0 = x0 + 12
        sx1 = x0 + panel_w - 12
        sy0 = panel_y0 + 274
        sy1 = panel_y1 - 12
        mid_x = (sx0 + sx1) // 2
        canvas[sy0:sy1, sx0:mid_x] = cs["bg_dark"]
        canvas[sy0:sy1, mid_x:sx1] = cs["bg_biomech"]
        ox = x0 + (panel_w - sw) // 2
        oy = sy0 + ((sy1 - sy0) - sh) // 2
        l3.alpha_blit(canvas, sprite, ox, oy, scale=1)
        l3.draw_text(canvas, sx0 + 4, sy0 + 4, "1X", cs["sub_label_color"], scale=1)

    out_path = os.path.join(OUT_DIR, CONTACT_SHEET_NAME + ".png")
    l3.write_png(out_path, canvas)
    print(f"level5 c rendered {CONTACT_SHEET_NAME} ({w}x{h}) -> {out_path}", flush=True)
    return canvas


BUILDERS = {
    "enemy_coolant_leech": build_enemy_coolant_leech,
    "enemy_rivet_mine": build_enemy_rivet_mine,
    "enemy_gear_grinder": build_enemy_gear_grinder,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    os.makedirs(EXTRAS_DIR, exist_ok=True)
    for name, fn in BUILDERS.items():
        fn()
    build_contact_sheet()


if __name__ == "__main__":
    main()
