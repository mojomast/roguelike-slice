"""Procedural Blender biomechanical enemy sprites for Level 5 batch E (ART-L5E5).

Imports shared PNG I/O, downsampling, dark outline, camera framing, geometry,
and contact-sheet helpers from assets/level3/build_enemies.py (read-only).

Renders three Level 5 biomechanical enemy sprites (side view facing +X so
SkinnedSprite flip_h faces them left in-game; transparent RGBA 8-bit PNGs):
  - enemy_marrow_pump.png  (48x44) -> assets/level5/ and assets/level1/extras/
  - enemy_slag_spitter.png (48x44) -> assets/level5/ and assets/level1/extras/
  - enemy_synapse_node.png (48x44) -> assets/level5/ and assets/level1/extras/
  - enemies_e_contact.png  (all three at 1x and 3x) -> assets/level5/

Style: Biomechanical world — ribbed ivory bone and wet sinew fused with
chrome pistons, steam vents, oxidised copper patina, and vivid green-amber
glow. Clean silhouettes and strong figure/ground contrast so each sprite reads
clearly against busy biomech backgrounds while sitting beside the neon
protagonist.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level5/build_enemies_e.py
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

SEED = 5305

ASSETS = {
    "enemy_marrow_pump": {"kind": "sprite", "size": (48, 44)},
    "enemy_slag_spitter": {"kind": "sprite", "size": (48, 44)},
    "enemy_synapse_node": {"kind": "sprite", "size": (48, 44)},
}

CONTACT_SHEET_NAME = "enemies_e_contact"

STYLE = copy.deepcopy(l3.STYLE)
STYLE["seed"] = SEED
STYLE["palette"] = {
    # Ribbed bone
    "bone_ivory": (0.86, 0.80, 0.64, 1.0),
    "bone_shadow": (0.36, 0.30, 0.22, 1.0),
    # Wet sinew (deep uncluttered dark flesh for contrast cavities)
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
    # Green-amber bio-furnace & neural glow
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
        "coat": 0.20,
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
# Data-driven geometry parameters — enemy_marrow_pump (48x44)
# Biomech hydraulic marrow pump that parks and fires a 5-bullet pulse ring.
# Vertical twin-piston frame, ribbed bone chamber, glowing green-amber core,
# 5 radial pulse nozzles (forward +X primary emitter), rear -X steam intake.
# ---------------------------------------------------------------------------
PUMP_CHAMBER_RADII = (0.78, 0.68, 0.74)
PUMP_PULSE_PORT_ANGLES_DEG = (0, 72, 144, 216, 288)
PUMP_PORT_INNER_R = 0.74
PUMP_PORT_LENGTH = 0.44
PUMP_PISTON_Z_OFFSETS = (0.98, -0.98)

# ---------------------------------------------------------------------------
# Data-driven geometry parameters — enemy_slag_spitter (48x44)
# Low-slung biomech crawler that spits a slow arcing 3-way slag burst (+X).
# Ribbed bone & oxidised-copper carapace, dorsal glowing slag sac, 3 thick
# chrome piston-legs, upturned triple mortar snout at +X, rear steam stacks.
# ---------------------------------------------------------------------------
SPITTER_CARAPACE_PLATES = [
    # (x, z, rx, ry, rz, mat_key, seed)
    (-0.78, -0.06, 0.48, 0.46, 0.44, "patina", 1.5),
    (-0.14, 0.10, 0.64, 0.56, 0.54, "bone", 2.7),
    (0.56, 0.04, 0.50, 0.48, 0.46, "copper", 3.9),
]
SPITTER_LEGS = [
    # (hip_xz, knee_xz, foot_xz) — 3 chunky piston crawler legs
    ((-0.78, -0.34), (-0.98, -0.78), (-0.64, -1.04)),
    ((-0.10, -0.36), (-0.18, -0.82), (0.14, -1.06)),
    ((0.52, -0.30), (0.64, -0.74), (0.96, -1.02)),
]
SPITTER_SNOUT_BARRELS = [
    # 3-way arcing mortar barrels facing +X (upper, center, lower)
    ((1.12, -0.06, 0.34), (0.84, 0.0, 0.54), 0.13, 0.46),
    ((1.18, -0.06, 0.08), (0.97, 0.0, 0.24), 0.15, 0.52),
    ((1.08, -0.06, -0.18), (0.96, 0.0, -0.26), 0.13, 0.44),
]

# ---------------------------------------------------------------------------
# Data-driven geometry parameters — enemy_synapse_node (48x44)
# Floating biomech neural relay that drifts in a circle and fires a fast
# single shot (+X). Open oxidised-copper & bone gyro-ring framing a glowing
# green-hot brain core, 4 dipole antennae, and a sleek +X chrome sniper lance.
# ---------------------------------------------------------------------------
SYNAPSE_HALO_MAJOR_R = 0.88
SYNAPSE_HALO_MINOR_R = 0.16
SYNAPSE_CORE_RADIUS = 0.42
SYNAPSE_ANTENNA_ANGLES_DEG = (55, 130, 230, 305)
SYNAPSE_ANTENNA_LEN = 0.54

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
    m = bpy.data.materials.new("l5e_" + key)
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
        f"level5 e rendered {name} ({arr.shape[1]}x{arr.shape[0]}) -> {out_path} & {extras_path}",
        flush=True,
    )
    return arr


# ---------------------------------------------------------------------------
# Enemy Builders (side view facing +X; SkinnedSprite flip_h faces left in-game)
# ---------------------------------------------------------------------------

def build_enemy_marrow_pump():
    """48x44 hydraulic biomech marrow pump with twin pistons & 5 pulse ports (+X)."""
    reset_scene()

    # Central bulbous sinew-and-patina pressure chamber
    blob("pump_chamber", (0.0, 0.0, 0.0), PUMP_CHAMBER_RADII, "patina", seed=11.0, wobble=0.03, subdivisions=4)
    blob("pump_sinew_belly", (-0.12, -0.06, 0.0), (0.64, 0.62, 0.62), "sinew", seed=14.0, wobble=0.03, subdivisions=3)

    # Heavy ivory-bone ribcage cradle hugging the pressure chamber
    torus_ring("pump_bone_cradle", (0.04, -0.08, 0.0), 0.80, 0.14, (0.0, -1.0, 0.0), "bone", major_seg=32, minor_seg=12)
    tube(
        "pump_bone_rib_upper",
        [(-0.68, -0.24, 0.42), (-0.10, -0.34, 0.72), (0.58, -0.24, 0.50)],
        0.10,
        "bone",
        bevel_res=3,
    )
    tube(
        "pump_bone_rib_lower",
        [(-0.68, -0.24, -0.42), (-0.10, -0.34, -0.72), (0.58, -0.24, -0.50)],
        0.10,
        "bone",
        bevel_res=3,
    )

    # Twin vertical chrome hydraulic pump pistons (top & bottom) with copper collars
    for idx, pz in enumerate(PUMP_PISTON_Z_OFFSETS):
        sign = 1.0 if pz > 0 else -1.0
        cylinder(f"pump_piston_rod_{idx}", (-0.14, -0.04, sign * 0.86), 0.16, 0.64, (0.0, 0.0, sign), "chrome", vertices=14)
        torus_ring(f"pump_piston_collar_{idx}", (-0.14, -0.04, sign * 0.68), 0.24, 0.08, (0.0, 0.0, sign), "copper", major_seg=22, minor_seg=10)
        box(f"pump_piston_cap_{idx}", (-0.14, -0.04, sign * 1.18), (0.56, 0.36, 0.20), (0.0, 0.0, sign), "gunmetal")
        blob(f"pump_cap_vent_{idx}", (-0.14, -0.18, sign * 1.24), (0.14, 0.10, 0.10), "glow_amber", wobble=0.01, subdivisions=2)

    # 5 radial pulse-ring emitter ports (echoing the 5-bullet pulse ring)
    for idx, deg in enumerate(PUMP_PULSE_PORT_ANGLES_DEG):
        ang = math.radians(deg)
        dx, dz = math.cos(ang), math.sin(ang)
        direction = (dx, 0.0, dz)
        if deg == 0:
            # Primary forward (+X) heavy pulse cannon barrel
            mid = (dx * (PUMP_PORT_INNER_R + 0.34), -0.04, 0.0)
            cylinder("pump_front_barrel", mid, 0.19, 0.62, direction, "chrome", vertices=16)
            lip = (dx * (PUMP_PORT_INNER_R + 0.62), -0.04, 0.0)
            torus_ring("pump_front_lip", lip, 0.21, 0.075, direction, "copper", major_seg=22, minor_seg=10)
            blob("pump_front_glow", (lip[0] + 0.06, -0.04, 0.0), (0.14, 0.14, 0.14), "glow_hot", wobble=0.0, subdivisions=2)
        else:
            mid = (dx * (PUMP_PORT_INNER_R + PUMP_PORT_LENGTH * 0.48), -0.02, dz * (PUMP_PORT_INNER_R + PUMP_PORT_LENGTH * 0.48))
            cylinder(f"pump_port_{idx}", mid, 0.13, PUMP_PORT_LENGTH, direction, "copper", vertices=14)
            tip = (dx * (PUMP_PORT_INNER_R + PUMP_PORT_LENGTH * 0.92), -0.02, dz * (PUMP_PORT_INNER_R + PUMP_PORT_LENGTH * 0.92))
            torus_ring(f"pump_port_lip_{idx}", tip, 0.14, 0.055, direction, "gunmetal", major_seg=18, minor_seg=8)
            glow_mat = "glow_green" if dx >= 0 else "glow_amber"
            blob(f"pump_port_glow_{idx}", tip, (0.095, 0.095, 0.095), glow_mat, wobble=0.0, subdivisions=2)

    # Rear (-X) oxidised copper steam manifold & intake flange
    cylinder("pump_rear_intake", (-1.02, -0.02, 0.0), 0.22, 0.44, (-1.0, 0.0, 0.0), "gunmetal", vertices=14)
    torus_ring("pump_rear_flange", (-1.22, -0.02, 0.0), 0.24, 0.075, (-1.0, 0.0, 0.0), "patina", major_seg=20, minor_seg=8)

    # High-contrast central recessed marrow-heart viewport on front (-Y) face
    torus_ring("pump_core_bezel", (0.06, -0.62, 0.0), 0.46, 0.10, (0.0, -1.0, 0.0), "gunmetal", major_seg=28, minor_seg=10)
    blob("pump_core_cavity", (0.06, -0.58, 0.0), (0.42, 0.16, 0.42), "cavity", wobble=0.0, subdivisions=3)
    blob("pump_core_glow", (0.06, -0.66, 0.0), (0.34, 0.18, 0.34), "glow_green", seed=19.0, wobble=0.02, subdivisions=3)
    blob("pump_core_hot", (0.12, -0.74, 0.04), (0.18, 0.12, 0.18), "glow_hot", seed=23.0, wobble=0.01, subdivisions=2)

    return render_sprite("enemy_marrow_pump")


def build_enemy_slag_spitter():
    """48x44 biomech crawler that spits a slow arcing 3-way slag burst (+X)."""
    reset_scene()

    # Segmented hunched crawler carapace (patina rear, ribbed bone mid, copper prow)
    for idx, (x, z, rx, ry, rz, mk, sd) in enumerate(SPITTER_CARAPACE_PLATES):
        blob(f"spitter_plate_{idx}", (x, 0.0, z), (rx, ry, rz), mk, seed=sd, wobble=0.035, subdivisions=3)

    # Dark wet-sinew underbelly linking the legs cleanly
    blob("spitter_belly", (-0.10, 0.02, -0.26), (0.98, 0.42, 0.30), "sinew", seed=31.0, wobble=0.03, subdivisions=3)

    # Bulging glowing amber/green dorsal slag furnace sac cradled by bone ribs
    blob("spitter_slag_sac", (-0.28, -0.10, 0.64), (0.56, 0.42, 0.42), "glow_amber", seed=34.0, wobble=0.03, subdivisions=3)
    blob("spitter_slag_hot", (-0.18, -0.24, 0.72), (0.30, 0.24, 0.24), "glow_hot", seed=37.0, wobble=0.02, subdivisions=2)
    for idx, x_off in enumerate((-0.62, -0.26, 0.10)):
        tube(
            f"spitter_sac_rib_{idx}",
            [(x_off - 0.08, -0.28, 0.26), (x_off, -0.36, 0.66), (x_off + 0.08, -0.22, 0.98)],
            0.085,
            "bone",
            bevel_res=3,
        )

    # 3 articulated chrome piston crawler legs with copper knee joints and bone claws
    for idx, (hip, knee, foot) in enumerate(SPITTER_LEGS):
        hx, hz = hip
        kx, kz = knee
        fx, fz = foot
        tube(
            f"spitter_leg_upper_{idx}",
            [(hx, -0.18, hz), (kx, -0.22, kz)],
            0.10,
            "chrome",
            bevel_res=3,
        )
        tube(
            f"spitter_leg_lower_{idx}",
            [(kx, -0.22, kz), (fx, -0.18, fz)],
            0.085,
            "gunmetal",
            bevel_res=3,
        )
        blob(f"spitter_knee_{idx}", (kx, -0.24, kz), (0.14, 0.14, 0.14), "copper", wobble=0.0, subdivisions=2)
        spike(
            f"spitter_foot_{idx}",
            (fx + 0.06, -0.18, fz - 0.04),
            0.11,
            0.03,
            0.24,
            (0.45, 0.0, -0.89),
            "bone",
            vertices=10,
        )

    # Forward (+X) gaping 3-way arcing mortar snout
    blob("spitter_maw_cavity", (0.86, -0.06, 0.08), (0.34, 0.34, 0.42), "cavity", wobble=0.0, subdivisions=2)
    blob("spitter_maw_glow", (0.94, -0.16, 0.10), (0.20, 0.18, 0.24), "glow_green", wobble=0.02, subdivisions=2)
    for idx, (pos, direction, rad, length) in enumerate(SPITTER_SNOUT_BARRELS):
        cylinder(f"spitter_barrel_{idx}", pos, rad, length, direction, "chrome", vertices=14)
        tip = Vector(pos) + Vector(direction).normalized() * (length * 0.52)
        torus_ring(f"spitter_barrel_lip_{idx}", tip, rad * 0.96, 0.05, direction, "copper", major_seg=18, minor_seg=8)
        glow_mat = "glow_hot" if idx == 1 else "glow_amber"
        blob(f"spitter_barrel_glow_{idx}", tip, (0.085, 0.085, 0.085), glow_mat, wobble=0.0, subdivisions=2)

    # Bold glowing eye on the forward copper-and-bone brow
    blob("spitter_eye", (0.64, -0.44, 0.28), (0.13, 0.09, 0.12), "glow_green", wobble=0.0, subdivisions=2)

    # Rear (-X) angled oxidised-copper steam exhaust stack
    cylinder("spitter_exhaust", (-1.18, -0.04, 0.30), 0.14, 0.54, (-0.82, 0.0, 0.58), "gunmetal", vertices=14)
    torus_ring("spitter_exhaust_lip", (-1.38, -0.04, 0.44), 0.16, 0.055, (-0.82, 0.0, 0.58), "copper", major_seg=18, minor_seg=8)
    blob("spitter_exhaust_glow", (-1.42, -0.04, 0.47), (0.10, 0.10, 0.10), "glow_amber", wobble=0.01, subdivisions=2)

    return render_sprite("enemy_slag_spitter")


def build_enemy_synapse_node():
    """48x44 floating biomech neural relay with gyro halo & +X sniper lance."""
    reset_scene()

    # Open oxidised-copper gyroscopic outer halo ring (clean negative space inside!)
    torus_ring(
        "synapse_halo_ring",
        (-0.10, 0.0, 0.0),
        SYNAPSE_HALO_MAJOR_R,
        SYNAPSE_HALO_MINOR_R,
        (0.0, -1.0, 0.0),
        "patina",
        major_seg=36,
        minor_seg=14,
    )

    # Ivory-bone upper & lower crescent armor guards clamped onto the halo
    tube(
        "synapse_bone_top",
        [(-0.74, -0.14, 0.68), (-0.10, -0.18, 0.94), (0.54, -0.14, 0.68)],
        0.13,
        "bone",
        bevel_res=4,
    )
    tube(
        "synapse_bone_bot",
        [(-0.74, -0.14, -0.68), (-0.10, -0.18, -0.94), (0.54, -0.14, -0.68)],
        0.13,
        "bone",
        bevel_res=4,
    )

    # 3 slender wet-sinew nerve struts suspending the floating neural core
    for idx, deg in enumerate((90, 210, 330)):
        ang = math.radians(deg)
        dx, dz = math.cos(ang), math.sin(ang)
        mid = (-0.10 + dx * 0.60, 0.02, dz * 0.60)
        cylinder(f"synapse_strut_{idx}", mid, 0.075, 0.52, (dx, 0.0, dz), "sinew", vertices=10)

    # Central floating neural core: dark bezel + vivid green-hot glowing brain orb
    cr = SYNAPSE_CORE_RADIUS
    torus_ring("synapse_core_collar", (-0.10, -0.12, 0.0), cr * 1.12, 0.085, (0.0, -1.0, 0.0), "copper", major_seg=26, minor_seg=10)
    blob("synapse_core_base", (-0.10, 0.02, 0.0), (cr, cr * 0.86, cr), "sinew", seed=51.0, wobble=0.04, subdivisions=3)
    blob("synapse_core_glow", (-0.10, -0.18, 0.0), (cr * 0.86, 0.22, cr * 0.86), "glow_green", seed=55.0, wobble=0.03, subdivisions=3)
    blob("synapse_core_hot", (-0.02, -0.28, 0.04), (cr * 0.44, 0.14, cr * 0.44), "glow_hot", seed=59.0, wobble=0.01, subdivisions=2)

    # 4 radial chrome/copper dipole synapse antennae with glowing tips
    for idx, deg in enumerate(SYNAPSE_ANTENNA_ANGLES_DEG):
        ang = math.radians(deg)
        dx, dz = math.cos(ang), math.sin(ang)
        direction = (dx, 0.0, dz)
        base_r = SYNAPSE_HALO_MAJOR_R + 0.04
        mid = (
            -0.10 + dx * (base_r + SYNAPSE_ANTENNA_LEN * 0.48),
            -0.02,
            dz * (base_r + SYNAPSE_ANTENNA_LEN * 0.48),
        )
        spike(f"synapse_antenna_{idx}", mid, 0.12, 0.05, SYNAPSE_ANTENNA_LEN, direction, "chrome", vertices=10)
        tip = (
            -0.10 + dx * (base_r + SYNAPSE_ANTENNA_LEN * 0.96),
            -0.02,
            dz * (base_r + SYNAPSE_ANTENNA_LEN * 0.96),
        )
        tip_mat = "glow_green" if dx > 0 else "glow_amber"
        blob(f"synapse_tip_{idx}", tip, (0.11, 0.11, 0.11), tip_mat, wobble=0.0, subdivisions=2)

    # Forward (+X) sleek focused chrome rail-lance for fast single-shot attack
    cylinder("synapse_lance_mount", (0.74, -0.04, 0.0), 0.19, 0.34, (1.0, 0.0, 0.0), "gunmetal", vertices=14)
    cylinder("synapse_lance_barrel", (1.16, -0.04, 0.0), 0.11, 0.82, (1.0, 0.0, 0.0), "chrome", vertices=14)
    torus_ring("synapse_coil_1", (0.96, -0.04, 0.0), 0.16, 0.055, (1.0, 0.0, 0.0), "copper", major_seg=20, minor_seg=8)
    torus_ring("synapse_coil_2", (1.26, -0.04, 0.0), 0.14, 0.05, (1.0, 0.0, 0.0), "copper", major_seg=20, minor_seg=8)
    blob("synapse_muzzle_glow", (1.58, -0.04, 0.0), (0.13, 0.13, 0.13), "glow_hot", wobble=0.0, subdivisions=2)

    # Rear (-X) trailing nerve-stabilizer fin & steam vent
    cylinder("synapse_rear_vent", (-1.12, -0.02, 0.0), 0.16, 0.36, (-1.0, 0.0, 0.0), "copper", vertices=14)
    tube(
        "synapse_tail_tendril",
        [(-1.24, -0.02, 0.0), (-1.48, -0.02, 0.18), (-1.62, -0.02, -0.08)],
        0.075,
        "sinew",
        bevel_res=3,
    )

    return render_sprite("enemy_synapse_node")


# ---------------------------------------------------------------------------
# Contact sheet (all three at 1x and 3x over biomech and dark swatches)
# ---------------------------------------------------------------------------

def build_contact_sheet():
    cs = STYLE["contact_sheet"]
    w, h = cs["width"], cs["height"]
    canvas = np.zeros((h, w, 4), dtype=np.uint8)
    canvas[:, :] = cs["bg_dark"]

    l3.draw_text(canvas, 28, 20, "LEVEL 5 BIOMECH ENEMIES E - 1X AND 3X", cs["label_color"], scale=2)

    order = ("enemy_marrow_pump", "enemy_slag_spitter", "enemy_synapse_node")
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
    print(f"level5 e rendered {CONTACT_SHEET_NAME} ({w}x{h}) -> {out_path}", flush=True)
    return canvas


BUILDERS = {
    "enemy_marrow_pump": build_enemy_marrow_pump,
    "enemy_slag_spitter": build_enemy_slag_spitter,
    "enemy_synapse_node": build_enemy_synapse_node,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    os.makedirs(EXTRAS_DIR, exist_ok=True)
    for name, fn in BUILDERS.items():
        fn()
    build_contact_sheet()


if __name__ == "__main__":
    main()
