"""Procedural Blender biomechanical enemy sprites for Level 5 batch d (ART-L5E4).

Imports shared scene, geometry, PNG I/O, downsampling, outline, and
contact-sheet helpers from assets/level3/build_enemies.py (read-only).

Style: BIOMECHANICAL world — ribbed bone and wet sinew fused with chrome
pistons, steam vents, oxidised copper, and green-amber bioluminescent glow,
with a crisp 1px dark silhouette outline so each sprite reads clearly against
busy backgrounds and sits cleanly beside the NEON protagonist.

Renders three Level 5 enemies (side view facing +X, matching enemy_sniper and
existing enemy sprites so SkinnedSprite flip_h faces them left in-game;
transparent RGBA 8-bit PNGs):
  - enemy_steam_vent.png  (48x44) -> assets/level5/ and assets/level1/extras/
  - enemy_cable_snake.png (48x44) -> assets/level5/ and assets/level1/extras/
  - enemy_hive_cell.png   (48x44) -> assets/level5/ and assets/level1/extras/
  - enemies_d_contact.png (all three at 1x and 3x) -> assets/level5/

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level5/build_enemies_d.py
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

SEED = 5404

ASSETS = {
    "enemy_steam_vent": {"kind": "sprite", "size": (48, 44)},
    "enemy_cable_snake": {"kind": "sprite", "size": (48, 44)},
    "enemy_hive_cell": {"kind": "sprite", "size": (48, 44)},
}

CONTACT_SHEET_NAME = "enemies_d_contact"

STYLE = copy.deepcopy(l3.STYLE)
STYLE["seed"] = SEED
STYLE["palette"].update({
    # Ribbed bone
    "bone_ivory": (0.86, 0.79, 0.62, 1.0),
    "bone_shadow": (0.40, 0.33, 0.23, 1.0),
    "bone_dark": (0.20, 0.16, 0.11, 1.0),
    # Wet sinew / biomech flesh
    "sinew_bright": (0.76, 0.15, 0.19, 1.0),
    "sinew_mid": (0.50, 0.08, 0.12, 1.0),
    "sinew_deep": (0.20, 0.025, 0.045, 1.0),
    # Chrome pistons & dark steel
    "chrome_bright": (0.82, 0.87, 0.90, 1.0),
    "chrome_mid": (0.46, 0.51, 0.56, 1.0),
    "gunmetal": (0.14, 0.16, 0.18, 1.0),
    "gunmetal_dark": (0.06, 0.07, 0.09, 1.0),
    # Oxidised copper (verdigris patina + aged bronze)
    "copper_verdigris": (0.20, 0.66, 0.56, 1.0),
    "copper_patina_dark": (0.08, 0.30, 0.28, 1.0),
    "copper_aged": (0.66, 0.36, 0.16, 1.0),
    "copper_dark": (0.28, 0.14, 0.07, 1.0),
    # Green-amber bioluminescent glow (pops against busy bg & matches neon vibe)
    "glow_green": (0.44, 0.98, 0.22, 1.0),
    "glow_green_dark": (0.08, 0.34, 0.06, 1.0),
    "glow_amber": (1.00, 0.74, 0.12, 1.0),
    "glow_amber_dark": (0.46, 0.24, 0.02, 1.0),
    "glow_hot": (0.94, 1.00, 0.58, 1.0),
    "steam_pale": (0.78, 0.98, 0.64, 1.0),
})
STYLE["materials"].update({
    "bone": {
        "color": "bone_ivory",
        "accent": "bone_shadow",
        "roughness": 0.30,
        "metallic": 0.05,
        "coat": 0.55,
        "coat_roughness": 0.12,
        "subsurface": 0.06,
        "noise_scale": 7.5,
        "emission": 0.10,
        "emission_color": "bone_ivory",
    },
    "bone_dark": {
        "color": "bone_shadow",
        "accent": "bone_dark",
        "roughness": 0.36,
        "metallic": 0.05,
        "coat": 0.45,
        "coat_roughness": 0.16,
        "subsurface": 0.03,
        "noise_scale": 6.5,
        "emission": 0.02,
        "emission_color": "bone_shadow",
    },
    "wet_sinew": {
        "color": "sinew_bright",
        "accent": "sinew_mid",
        "roughness": 0.11,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.035,
        "subsurface": 0.22,
        "noise_scale": 7.0,
        "emission": 0.08,
        "emission_color": "sinew_mid",
    },
    "deep_sinew": {
        "color": "sinew_mid",
        "accent": "sinew_deep",
        "roughness": 0.15,
        "metallic": 0.0,
        "coat": 0.90,
        "coat_roughness": 0.06,
        "subsurface": 0.12,
        "noise_scale": 6.0,
        "emission": 0.02,
        "emission_color": "sinew_deep",
    },
    "chrome": {
        "color": "chrome_bright",
        "accent": "chrome_mid",
        "roughness": 0.14,
        "metallic": 0.92,
        "coat": 0.85,
        "coat_roughness": 0.04,
        "subsurface": 0.0,
        "noise_scale": 10.0,
        "emission": 0.14,
        "emission_color": "chrome_bright",
    },
    "gunmetal": {
        "color": "gunmetal",
        "accent": "gunmetal_dark",
        "roughness": 0.28,
        "metallic": 0.78,
        "coat": 0.50,
        "coat_roughness": 0.10,
        "subsurface": 0.0,
        "noise_scale": 9.0,
        "emission": 0.0,
        "emission_color": "gunmetal",
    },
    "copper_verdigris": {
        "color": "copper_verdigris",
        "accent": "copper_patina_dark",
        "roughness": 0.34,
        "metallic": 0.45,
        "coat": 0.55,
        "coat_roughness": 0.12,
        "subsurface": 0.0,
        "noise_scale": 7.5,
        "emission": 0.12,
        "emission_color": "copper_verdigris",
    },
    "copper_aged": {
        "color": "copper_aged",
        "accent": "copper_dark",
        "roughness": 0.24,
        "metallic": 0.78,
        "coat": 0.70,
        "coat_roughness": 0.08,
        "subsurface": 0.0,
        "noise_scale": 8.0,
        "emission": 0.08,
        "emission_color": "copper_aged",
    },
    "glow_green": {
        "color": "glow_green",
        "accent": "glow_green_dark",
        "roughness": 0.10,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.03,
        "subsurface": 0.14,
        "noise_scale": 5.5,
        "emission": 2.8,
        "emission_color": "glow_green",
    },
    "glow_amber": {
        "color": "glow_amber",
        "accent": "glow_amber_dark",
        "roughness": 0.10,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.03,
        "subsurface": 0.14,
        "noise_scale": 5.5,
        "emission": 2.9,
        "emission_color": "glow_amber",
    },
    "glow_hot": {
        "color": "glow_hot",
        "accent": "glow_green",
        "roughness": 0.08,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.02,
        "subsurface": 0.10,
        "noise_scale": 4.5,
        "emission": 4.6,
        "emission_color": "glow_hot",
    },
    "steam_puff": {
        "color": "steam_pale",
        "accent": "glow_green",
        "roughness": 0.18,
        "metallic": 0.0,
        "coat": 0.60,
        "coat_roughness": 0.08,
        "subsurface": 0.25,
        "noise_scale": 5.0,
        "emission": 2.2,
        "emission_color": "steam_pale",
    },
})
STYLE["shading"].update({
    "world_color": (0.024, 0.032, 0.028, 1.0),
    "world_strength": 0.55,
    "key_energy": 4.4,
    "key_color": (1.0, 0.95, 0.86),
    "fill_energy": 1.8,
    "fill_color": (0.55, 0.88, 0.72),
    "rim_energy": 3.0,
    "rim_color": (0.98, 0.84, 0.45),
    "glint_energy": 160.0,
    "glint_color": (0.92, 1.00, 0.88),
})
STYLE["camera"]["margin"] = 1.15
STYLE["outline"].update({
    "enabled": True,
    "rgba": (10, 14, 12, 255),
    "alpha_threshold": 48,
})
STYLE["contact_sheet"].update({
    "width": 920,
    "height": 420,
    "bg_biomech": (34, 48, 42, 255),
    "bg_dark": (12, 16, 15, 255),
    "frame_border": (78, 146, 122, 255),
    "label_color": (218, 248, 138, 255),
    "sub_label_color": (165, 215, 192, 255),
    "scale_large": 3,
})

# ---------------------------------------------------------------------------
# Data-driven geometry parameters — enemy_steam_vent (48x44)
# Floor-riding biomech vent firing a vertical green-amber steam puff (+X front)
# ---------------------------------------------------------------------------
VENT_PISTON_LEGS = [
    # (x, z_top, z_bot, y_off, rod_r, collar_r)
    (-0.92, -0.34, -0.92, -0.26, 0.075, 0.125),
    (-0.22, -0.38, -0.94, -0.30, 0.080, 0.130),
    (0.52, -0.36, -0.92, -0.28, 0.080, 0.130),
    (0.98, -0.40, -0.90, -0.22, 0.068, 0.115),
]

VENT_RIB_CURVES = [
    [(-0.74, -0.36, 0.12), (-0.54, -0.58, -0.18), (-0.70, -0.38, -0.56)],
    [(-0.28, -0.42, 0.24), (-0.08, -0.66, -0.14), (-0.24, -0.42, -0.58)],
    [(0.24, -0.42, 0.24), (0.44, -0.64, -0.14), (0.28, -0.40, -0.58)],
    [(0.68, -0.34, 0.08), (0.86, -0.54, -0.22), (0.70, -0.34, -0.56)],
]

VENT_SINEW_HOSES = [
    ([(-1.12, -0.18, -0.54), (-0.98, -0.34, -0.12), (-0.52, -0.30, 0.28)], 0.085, "wet_sinew"),
    ([(-1.18, 0.08, -0.34), (-0.86, -0.10, 0.18), (-0.42, -0.12, 0.44)], 0.075, "deep_sinew"),
    ([(0.52, -0.24, 0.26), (0.86, -0.30, -0.06), (1.06, -0.22, -0.44)], 0.078, "wet_sinew"),
]

VENT_STEAM_PUFFS = [
    # (x, y, z, rx, ry, rz, mat_key, seed)
    (0.06, -0.06, 0.96, 0.22, 0.18, 0.18, "glow_hot", 11.0),
    (0.02, -0.04, 1.18, 0.30, 0.24, 0.22, "steam_puff", 14.2),
    (-0.14, -0.02, 1.38, 0.24, 0.20, 0.18, "glow_green", 17.5),
    (0.20, -0.03, 1.32, 0.20, 0.18, 0.16, "steam_puff", 20.8),
]

# ---------------------------------------------------------------------------
# Data-driven geometry parameters — enemy_cable_snake (48x44)
# Wide sine-wave biomech cable serpent with chrome clamps & aimed shot maw (+X)
# ---------------------------------------------------------------------------
SNAKE_SPINE_POINTS = [
    # (x, y, z, radius) from tail (-X) through wide sine wave to neck (+X)
    (-1.42, 0.02, -0.28, 0.15),
    (-1.08, 0.00, -0.68, 0.21),
    (-0.62, -0.04, -0.54, 0.25),
    (-0.22, -0.06, 0.18, 0.28),
    (0.14, -0.05, 0.72, 0.27),
    (0.54, -0.04, 0.36, 0.26),
    (0.84, -0.05, -0.22, 0.25),
    (1.10, -0.04, 0.04, 0.26),
]

SNAKE_RINGS = [
    # (index_a, index_b, t, major_r, minor_r, mat_key)
    (0, 1, 0.55, 0.21, 0.062, "chrome"),
    (1, 2, 0.50, 0.26, 0.072, "bone"),
    (2, 3, 0.45, 0.29, 0.070, "copper_verdigris"),
    (3, 4, 0.50, 0.30, 0.075, "chrome"),
    (4, 5, 0.52, 0.29, 0.072, "bone"),
    (5, 6, 0.50, 0.28, 0.070, "copper_aged"),
    (6, 7, 0.55, 0.28, 0.072, "chrome"),
]

SNAKE_DORSAL_SPINES = [
    # (loc, direction, r1, length, mat_key)
    ((-0.86, -0.06, -0.92), (-0.25, 0.0, -0.96), 0.075, 0.28, "bone"),
    ((-0.18, -0.08, 0.50), (-0.30, 0.0, 0.95), 0.082, 0.32, "bone"),
    ((0.18, -0.06, 1.02), (0.10, 0.0, 0.99), 0.088, 0.34, "bone"),
    ((0.56, -0.06, 0.64), (0.45, 0.0, 0.89), 0.080, 0.28, "bone"),
]

# ---------------------------------------------------------------------------
# Data-driven geometry parameters — enemy_hive_cell (48x44)
# Drifting biomechanical hive pod with radial burst valves & honeycomb core (+X)
# ---------------------------------------------------------------------------
HIVE_HEX_RADIUS = 1.02
HIVE_VALVE_COUNT = 6

HIVE_HONEYCOMB_CELLS = [
    # (x, y, z, r, mat_key)
    (0.06, -0.68, 0.02, 0.22, "glow_hot"),
    (-0.26, -0.64, 0.28, 0.17, "glow_amber"),
    (-0.26, -0.64, -0.26, 0.17, "glow_green"),
    (0.34, -0.64, 0.28, 0.16, "glow_green"),
    (0.34, -0.64, -0.26, 0.16, "glow_amber"),
    (0.02, -0.60, 0.54, 0.15, "glow_green"),
    (0.02, -0.60, -0.52, 0.15, "glow_amber"),
    (-0.54, -0.52, 0.02, 0.15, "glow_amber"),
]

HIVE_TRAILING_TENDRILS = [
    ([(-0.88, 0.04, 0.26), (-1.24, 0.02, 0.42), (-1.48, 0.04, 0.28)], 0.075, "wet_sinew"),
    ([(-0.92, -0.02, 0.00), (-1.28, -0.04, -0.04), (-1.54, 0.00, 0.06)], 0.082, "copper_verdigris"),
    ([(-0.88, 0.04, -0.26), (-1.22, 0.02, -0.44), (-1.46, 0.04, -0.30)], 0.072, "deep_sinew"),
]

MATS = {}
RENDER_CACHE = {}


def reset_scene():
    MATS.clear()
    scene = l3.reset_scene()
    if scene.world and scene.world.use_nodes:
        bg = scene.world.node_tree.nodes.get("Background")
        if bg:
            bg.inputs["Color"].default_value = STYLE["shading"]["world_color"]
            bg.inputs["Strength"].default_value = STYLE["shading"]["world_strength"]
    return scene


def mat(key):
    if key in MATS:
        return MATS[key]
    spec = STYLE["materials"][key]
    pal = STYLE["palette"]
    m = bpy.data.materials.new("l5d_" + key)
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


def blob(name, loc, scale, material, seed=0.0, wobble=0.06, subdivisions=3, rot=(0.0, 0.0, 0.0)):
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


def spike(name, loc, r1, r2, length, direction, material, vertices=10):
    obj = l3.spike(name, loc, r1, r2, length, direction, "wet_crimson", vertices=vertices)
    return _set_mat(obj, material)


def torus_ring(name, loc, major_r, minor_r, direction, material, major_seg=24, minor_seg=10):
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


def box(name, loc, scale, material, rot=(0.0, 0.0, 0.0)):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc)
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    obj.rotation_euler = rot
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
    sun("FillSun", sh["fill_energy"], sh["fill_color"], (math.radians(-32), math.radians(34), math.radians(22)))
    sun("RimSun", sh["rim_energy"], sh["rim_color"], (math.radians(68), math.radians(44), math.radians(148)))

    pt = bpy.data.lights.new("ChromeGlint", "POINT")
    pt.energy = sh["glint_energy"]
    pt.color = sh["glint_color"]
    pt.shadow_soft_size = 0.25
    pt_obj = bpy.data.objects.new("ChromeGlint", pt)
    pt_obj.location = (-0.5, -4.4, 2.5)
    bpy.context.collection.objects.link(pt_obj)


def apply_biomech_outline(arr):
    prev = copy.deepcopy(l3.STYLE["outline"])
    try:
        l3.STYLE["outline"].update(STYLE["outline"])
        return l3.apply_dark_outline(arr)
    finally:
        l3.STYLE["outline"].update(prev)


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
    arr = apply_biomech_outline(arr)

    out_path = os.path.join(OUT_DIR, name + ".png")
    l3.write_png(out_path, arr)
    extras_path = os.path.join(EXTRAS_DIR, name + ".png")
    l3.write_png(extras_path, arr)
    RENDER_CACHE[name] = arr
    print(
        f"level5 d rendered {name} ({arr.shape[1]}x{arr.shape[0]}) -> {out_path} & {extras_path}",
        flush=True,
    )
    return arr


# ---------------------------------------------------------------------------
# Enemy Builders (side view facing +X; SkinnedSprite flip_h faces left in-game)
# ---------------------------------------------------------------------------

def build_enemy_steam_vent():
    """48x44 floor-riding biomech steam vent with vertical puff (+X facing)."""
    reset_scene()

    # Heavy floor-riding oxidised-copper sled & gunmetal tread chassis
    box("vent_skid_base", (0.04, 0.0, -0.84), (2.48, 0.84, 0.24), "gunmetal")
    box("vent_skid_copper", (0.06, -0.04, -0.66), (2.26, 0.78, 0.24), "copper_verdigris")
    # Sloped forward prow (+X) giving clear directional read
    spike("vent_prow_bone", (1.34, -0.02, -0.64), 0.30, 0.04, 0.56, (1.0, 0.0, -0.18), "bone", vertices=8)
    blob("vent_prow_eye", (1.12, -0.34, -0.58), (0.14, 0.10, 0.12), "glow_amber", seed=2.1, wobble=0.02, subdivisions=2)

    # Rear copper exhaust ballast (-X)
    cylinder("vent_rear_tank", (-1.08, 0.0, -0.44), 0.26, 0.52, (0.0, 1.0, 0.0), "copper_aged", vertices=14)
    torus_ring("vent_rear_ring", (-1.08, -0.24, -0.44), 0.22, 0.06, (0.0, -1.0, 0.0), "chrome")

    # Articulated chrome piston legs riding the floor rail
    for idx, (px, z_top, z_bot, y_off, rod_r, col_r) in enumerate(VENT_PISTON_LEGS):
        z_mid = (z_top + z_bot) * 0.5
        length = abs(z_top - z_bot)
        cylinder(f"vent_piston_rod_{idx}", (px, y_off, z_mid), rod_r, length, (0.0, 0.0, 1.0), "chrome", vertices=12)
        cylinder(f"vent_piston_sleeve_{idx}", (px, y_off, z_top - 0.14), col_r, 0.24, (0.0, 0.0, 1.0), "copper_aged", vertices=12)
        blob(f"vent_piston_foot_{idx}", (px, y_off, z_bot - 0.02), (0.16, 0.12, 0.09), "gunmetal", wobble=0.02, subdivisions=2)

    # Central swollen wet-sinew boiler lung clamped in ribbed bone
    blob("vent_lung_main", (0.00, 0.02, -0.18), (0.94, 0.64, 0.54), "wet_sinew", seed=4.5, wobble=0.07, subdivisions=4)
    blob("vent_lung_core", (0.04, -0.56, -0.18), (0.34, 0.18, 0.26), "glow_amber", seed=6.2, wobble=0.03, subdivisions=3)
    torus_ring("vent_core_frame", (0.04, -0.56, -0.18), 0.34, 0.075, (0.0, -1.0, 0.0), "chrome")

    # Curved ivory-bone ribs clamping the pressurized lung
    for idx, pts in enumerate(VENT_RIB_CURVES):
        tube(f"vent_rib_{idx}", pts, 0.085, "bone", bevel_res=3)

    # Wet sinew pressure hoses feeding from base to chimney
    for idx, (pts, rad, mk) in enumerate(VENT_SINEW_HOSES):
        tube(f"vent_hose_{idx}", pts, rad, mk, bevel_res=3)

    # Vertical chrome + oxidised-copper steam chimney stack rising toward +Z
    cylinder("vent_chimney_core", (0.06, 0.0, 0.42), 0.34, 0.82, (0.0, 0.0, 1.0), "gunmetal", vertices=18)
    cylinder("vent_chimney_chrome", (0.06, -0.02, 0.48), 0.30, 0.72, (0.0, 0.0, 1.0), "chrome", vertices=16)
    torus_ring("vent_collar_low", (0.06, 0.0, 0.24), 0.40, 0.11, (0.0, 0.0, 1.0), "copper_verdigris")
    torus_ring("vent_collar_mid", (0.06, 0.0, 0.52), 0.38, 0.10, (0.0, 0.0, 1.0), "bone")
    torus_ring("vent_nozzle_lip", (0.06, 0.0, 0.80), 0.42, 0.12, (0.0, 0.0, 1.0), "copper_aged")

    # Flanking vertical chrome piston struts on the chimney
    for side, sx in (("l", -0.38), ("r", 0.50)):
        cylinder(f"vent_stack_piston_{side}", (sx, -0.18, 0.42), 0.065, 0.66, (0.0, 0.0, 1.0), "chrome", vertices=10)
        blob(f"vent_stack_joint_{side}", (sx, -0.18, 0.74), (0.10, 0.09, 0.10), "copper_verdigris", wobble=0.02, subdivisions=2)

    # Vertical bioluminescent green-amber steam puff erupting from the nozzle
    for idx, (sx, sy, sz, rx, ry, rz, mk, sd) in enumerate(VENT_STEAM_PUFFS):
        blob(f"vent_steam_{idx}", (sx, sy, sz), (rx, ry, rz), mk, seed=sd, wobble=0.10, subdivisions=3)

    return render_sprite("enemy_steam_vent")


def build_enemy_cable_snake():
    """48x44 sine-wave biomech cable snake with aimed shot maw (+X facing)."""
    reset_scene()

    # Main S-curved braided sinew-and-copper cable body
    tapered_tube("snake_body_core", SNAKE_SPINE_POINTS, "deep_sinew", bevel_res=4, resolution_u=10)

    # Secondary coiled oxidised-copper conduit hugging the foreground (-Y)
    copper_pts = [(x, y - 0.14, z + 0.06 * math.sin(i * 1.4), r * 0.46) for i, (x, y, z, r) in enumerate(SNAKE_SPINE_POINTS)]
    tapered_tube("snake_copper_cable", copper_pts, "copper_verdigris", bevel_res=3, resolution_u=8)

    # Bright glowing green-amber power vein tracing the S-curve for high readability
    glow_pts = [(x, y - 0.24, z - 0.04, max(0.048, r * 0.24)) for (x, y, z, r) in SNAKE_SPINE_POINTS[1:]]
    tapered_tube("snake_glow_vein", glow_pts, "glow_green", bevel_res=3, resolution_u=8)

    # Alternating bone vertebrae, copper sleeves & chrome piston-clamp rings
    for idx, (ia, ib, t, maj_r, min_r, mk) in enumerate(SNAKE_RINGS):
        ax, ay, az, _ = SNAKE_SPINE_POINTS[ia]
        bx, by, bz, _ = SNAKE_SPINE_POINTS[ib]
        mx = ax + (bx - ax) * t
        my = ay + (by - ay) * t
        mz = az + (bz - az) * t
        direction = (bx - ax, by - ay, bz - az)
        torus_ring(f"snake_ring_{idx}", (mx, my, mz), maj_r, min_r, direction, mk, major_seg=22, minor_seg=10)

    # Dorsal bone vertebrae barbs along the sine crests
    for idx, (loc, direction, r1, length, mk) in enumerate(SNAKE_DORSAL_SPINES):
        spike(f"snake_spine_{idx}", loc, r1, 0.015, length, direction, mk, vertices=8)

    # Tail connector plug at -X with forked copper-sinew prongs
    cylinder("snake_tail_plug", (-1.52, 0.02, -0.22), 0.14, 0.28, (-0.9, 0.0, 0.4), "chrome", vertices=12)
    spike("snake_tail_prong_a", (-1.72, 0.00, -0.06), 0.065, 0.012, 0.34, (-0.85, 0.0, 0.52), "copper_aged", vertices=8)
    spike("snake_tail_prong_b", (-1.72, 0.00, -0.36), 0.065, 0.012, 0.34, (-0.92, 0.0, -0.38), "copper_aged", vertices=8)

    # Biomechanical viper head at +X: ivory bone upper hood, copper lower jaw, chrome piston hinge
    blob("snake_head_skull", (1.24, -0.04, 0.14), (0.36, 0.28, 0.28), "bone", seed=31.0, wobble=0.04, subdivisions=3)
    tube("snake_jaw_upper", [(1.12, -0.06, 0.30), (1.44, -0.06, 0.36), (1.68, -0.04, 0.22)], 0.11, "bone", bevel_res=3)
    tube("snake_jaw_lower", [(1.10, -0.06, -0.06), (1.42, -0.06, -0.18), (1.64, -0.04, -0.06)], 0.095, "copper_aged", bevel_res=3)
    cylinder("snake_jaw_piston", (1.16, -0.24, 0.08), 0.065, 0.34, (0.2, 0.0, 0.98), "chrome", vertices=10)

    # Chrome hydraulic fangs
    spike("snake_fang_top", (1.56, -0.08, 0.20), 0.048, 0.008, 0.20, (0.25, 0.0, -0.96), "chrome", vertices=8)
    spike("snake_fang_bot", (1.52, -0.08, -0.08), 0.044, 0.008, 0.18, (0.28, 0.0, 0.96), "chrome", vertices=8)

    # Glowing targeting optic eye + poised fast aimed energy shot at +X muzzle
    blob("snake_eye_rim", (1.28, -0.28, 0.24), (0.14, 0.08, 0.12), "gunmetal", wobble=0.02, subdivisions=2)
    blob("snake_eye_core", (1.30, -0.33, 0.24), (0.10, 0.07, 0.09), "glow_amber", wobble=0.02, subdivisions=2)
    blob("snake_muzzle_charge", (1.64, -0.06, 0.08), (0.16, 0.14, 0.15), "glow_hot", seed=39.0, wobble=0.04, subdivisions=3)

    return render_sprite("enemy_cable_snake")


def build_enemy_hive_cell():
    """48x44 drifting biomech hive cell with radial burst valves (+X facing)."""
    reset_scene()

    # Central swollen wet-sinew brood sac
    blob("hive_core_sac", (0.00, 0.02, 0.00), (0.98, 0.66, 0.92), "wet_sinew", seed=51.0, wobble=0.06, subdivisions=4)
    blob("hive_core_back", (-0.10, 0.18, 0.00), (0.86, 0.56, 0.84), "deep_sinew", seed=55.0, wobble=0.05, subdivisions=3)

    # Hexagonal oxidised-copper outer rim frame (telegraphs hive geometry)
    hex_pts = []
    for i in range(HIVE_VALVE_COUNT):
        ang = i * math.tau / HIVE_VALVE_COUNT
        hex_pts.append((math.cos(ang) * HIVE_HEX_RADIUS, -0.08, math.sin(ang) * HIVE_HEX_RADIUS * 0.94))
    tube("hive_hex_frame", hex_pts, 0.115, "copper_verdigris", cyclic=True, bevel_res=3)

    # 6 radial ivory-bone ribs + chrome micro-piston burst valves (telegraphs death ring)
    for i in range(HIVE_VALVE_COUNT):
        ang = i * math.tau / HIVE_VALVE_COUNT
        ca, sa = math.cos(ang), math.sin(ang)
        # Rib arching over the foreground face from center rim to hex vertex
        tube(
            f"hive_bone_rib_{i}",
            [
                (ca * 0.30, -0.60, sa * 0.28),
                (ca * 0.68, -0.44, sa * 0.64),
                (ca * 1.00, -0.10, sa * 0.94),
            ],
            0.072,
            "bone",
            bevel_res=3,
        )
        # Radial chrome burst piston protruding from each hex corner
        p_dir = (ca, 0.0, sa * 0.94)
        p_loc = (ca * 1.14, -0.04, sa * 1.07)
        cylinder(f"hive_valve_piston_{i}", p_loc, 0.082, 0.34, p_dir, "chrome", vertices=12)
        torus_ring(
            f"hive_valve_collar_{i}",
            (ca * 1.04, -0.04, sa * 0.98),
            0.11,
            0.045,
            p_dir,
            "copper_aged",
            major_seg=16,
            minor_seg=8,
        )
        # Glowing green/amber spore-ring emitter bead at each radial tip
        tip_mat = "glow_green" if i % 2 == 0 else "glow_amber"
        blob(
            f"hive_valve_glow_{i}",
            (ca * 1.32, -0.06, sa * 1.24),
            (0.115, 0.10, 0.115),
            tip_mat,
            seed=60.0 + i,
            wobble=0.02,
            subdivisions=2,
        )

    # Forward (+X) armored bone-and-copper queen prow aperture for unmistakable facing
    torus_ring("hive_front_prow", (0.98, -0.12, 0.00), 0.28, 0.095, (1.0, -0.15, 0.0), "bone")
    blob("hive_front_eye", (1.10, -0.16, 0.00), (0.18, 0.15, 0.18), "glow_hot", seed=72.0, wobble=0.02, subdivisions=2)
    spike("hive_front_horn_top", (0.92, -0.10, 0.42), 0.08, 0.014, 0.36, (0.88, 0.0, 0.46), "bone", vertices=8)
    spike("hive_front_horn_bot", (0.92, -0.10, -0.42), 0.08, 0.014, 0.36, (0.88, 0.0, -0.46), "bone", vertices=8)

    # Trailing wet-sinew & copper umbilical tendrils at -X
    for idx, (pts, rad, mk) in enumerate(HIVE_TRAILING_TENDRILS):
        tube(f"hive_tendril_{idx}", pts, rad, mk, bevel_res=3)

    # Glowing green-amber honeycomb brood pockets across the front (-Y) face
    for idx, (hx, hy, hz, hr, mk) in enumerate(HIVE_HONEYCOMB_CELLS):
        torus_ring(
            f"hive_cell_rim_{idx}",
            (hx, hy + 0.04, hz),
            hr * 1.12,
            0.048,
            (0.0, -1.0, 0.0),
            "copper_aged",
            major_seg=18,
            minor_seg=8,
        )
        blob(
            f"hive_cell_pod_{idx}",
            (hx, hy, hz),
            (hr, hr * 0.72, hr),
            mk,
            seed=80.0 + idx,
            wobble=0.03,
            subdivisions=3,
        )

    return render_sprite("enemy_hive_cell")


# ---------------------------------------------------------------------------
# Contact sheet (all three at 1x and 3x over biomech and dark swatches)
# ---------------------------------------------------------------------------

def build_contact_sheet():
    cs = STYLE["contact_sheet"]
    w, h = cs["width"], cs["height"]
    canvas = np.zeros((h, w, 4), dtype=np.uint8)
    canvas[:, :] = cs["bg_dark"]

    l3.draw_text(canvas, 28, 20, "LEVEL 5 BIOMECH ENEMIES D - 1X AND 3X", cs["label_color"], scale=2)

    order = ("enemy_steam_vent", "enemy_cable_snake", "enemy_hive_cell")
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
    print(f"level5 d rendered {CONTACT_SHEET_NAME} ({w}x{h}) -> {out_path}", flush=True)
    return canvas


BUILDERS = {
    "enemy_steam_vent": build_enemy_steam_vent,
    "enemy_cable_snake": build_enemy_cable_snake,
    "enemy_hive_cell": build_enemy_hive_cell,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    os.makedirs(EXTRAS_DIR, exist_ok=True)
    for name, fn in BUILDERS.items():
        fn()
    build_contact_sheet()


if __name__ == "__main__":
    main()
