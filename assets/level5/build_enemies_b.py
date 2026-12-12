"""Procedural Blender biomechanical enemy sprites for Level 5 batch b (ART-L5E2).

Imports shared PNG I/O, geometry, lighting, premultiplied supersample
downsampling, outline, and contact-sheet helpers from
assets/level3/build_enemies.py (read-only; no existing scripts modified).

Style: Biomechanical world — ribbed ivory bone and glistening wet sinew fused
with chrome pistons, iron steam vents, oxidised verdigris copper, and vivid
green-amber bioluminescent glow, framed with a 1px dark silhouette outline so
every enemy reads clearly against busy biomechanical backgrounds and sits
cleanly alongside the neon protagonist.

Orientation: Side view facing +X (matching enemy_sniper and Level 3 enemies so
SkinnedSprite flip_h faces them left in gameplay).

Outputs (RGBA 8-bit PNGs, transparent background):
  - enemy_nerve_spitter.png (48x44) -> assets/level5/ and assets/level1/extras/
  - enemy_bone_turret.png   (48x44) -> assets/level5/ and assets/level1/extras/
  - enemy_forge_drone.png   (48x44) -> assets/level5/ and assets/level1/extras/
  - enemies_b_contact.png   (all three at 1x and 3x) -> assets/level5/

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level5/build_enemies_b.py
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

SEED = 5022

ASSETS = {
    "enemy_nerve_spitter": {"kind": "sprite", "size": (48, 44)},
    "enemy_bone_turret": {"kind": "sprite", "size": (48, 44)},
    "enemy_forge_drone": {"kind": "sprite", "size": (48, 44)},
}

CONTACT_SHEET_NAME = "enemies_b_contact"

STYLE = copy.deepcopy(l3.STYLE)
STYLE["seed"] = SEED
STYLE["palette"].update({
    # Ribbed bone
    "bone_ivory": (0.90, 0.84, 0.68, 1.0),
    "bone_mid": (0.68, 0.59, 0.44, 1.0),
    "bone_dark": (0.30, 0.24, 0.17, 1.0),
    # Wet sinew
    "sinew_wet": (0.62, 0.10, 0.14, 1.0),
    "sinew_bright": (0.86, 0.20, 0.22, 1.0),
    "sinew_deep": (0.20, 0.025, 0.045, 1.0),
    # Chrome pistons
    "chrome_bright": (0.88, 0.93, 0.96, 1.0),
    "chrome_dark": (0.32, 0.38, 0.44, 1.0),
    # Oxidised copper & steam vents
    "copper_oxidised": (0.16, 0.58, 0.48, 1.0),
    "copper_patina_dark": (0.06, 0.24, 0.20, 1.0),
    "copper_warm": (0.76, 0.36, 0.16, 1.0),
    "vent_iron": (0.14, 0.16, 0.17, 1.0),
    "vent_iron_edge": (0.34, 0.38, 0.40, 1.0),
    # Green-amber bioluminescent glow (pops against busy biomech & sits with neon)
    "glow_green_amber": (0.68, 0.98, 0.12, 1.0),
    "glow_amber": (0.98, 0.78, 0.10, 1.0),
    "glow_hot": (0.94, 1.00, 0.58, 1.0),
    "steam_pale": (0.76, 0.90, 0.78, 1.0),
})
STYLE["materials"].update({
    "bone": {
        "color": "bone_ivory",
        "accent": "bone_mid",
        "roughness": 0.26,
        "metallic": 0.04,
        "coat": 0.55,
        "coat_roughness": 0.14,
        "subsurface": 0.06,
        "noise_scale": 7.5,
        "emission": 0.08,
        "emission_color": "bone_ivory",
    },
    "bone_dark": {
        "color": "bone_mid",
        "accent": "bone_dark",
        "roughness": 0.34,
        "metallic": 0.04,
        "coat": 0.35,
        "coat_roughness": 0.18,
        "subsurface": 0.03,
        "noise_scale": 6.5,
        "emission": 0.0,
        "emission_color": "bone_dark",
    },
    "sinew_wet": {
        "color": "sinew_bright",
        "accent": "sinew_wet",
        "roughness": 0.10,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.03,
        "subsurface": 0.24,
        "noise_scale": 7.0,
        "emission": 0.08,
        "emission_color": "sinew_wet",
    },
    "sinew_deep": {
        "color": "sinew_wet",
        "accent": "sinew_deep",
        "roughness": 0.15,
        "metallic": 0.0,
        "coat": 0.90,
        "coat_roughness": 0.06,
        "subsurface": 0.12,
        "noise_scale": 6.0,
        "emission": 0.0,
        "emission_color": "sinew_deep",
    },
    "chrome": {
        "color": "chrome_bright",
        "accent": "chrome_dark",
        "roughness": 0.14,
        "metallic": 0.92,
        "coat": 0.85,
        "coat_roughness": 0.04,
        "subsurface": 0.0,
        "noise_scale": 10.0,
        "emission": 0.12,
        "emission_color": "chrome_bright",
    },
    "copper_oxidised": {
        "color": "copper_oxidised",
        "accent": "copper_patina_dark",
        "roughness": 0.30,
        "metallic": 0.68,
        "coat": 0.40,
        "coat_roughness": 0.14,
        "subsurface": 0.0,
        "noise_scale": 8.0,
        "emission": 0.10,
        "emission_color": "copper_oxidised",
    },
    "copper_warm": {
        "color": "copper_warm",
        "accent": "copper_oxidised",
        "roughness": 0.24,
        "metallic": 0.78,
        "coat": 0.55,
        "coat_roughness": 0.10,
        "subsurface": 0.0,
        "noise_scale": 8.5,
        "emission": 0.08,
        "emission_color": "copper_warm",
    },
    "vent_iron": {
        "color": "vent_iron_edge",
        "accent": "vent_iron",
        "roughness": 0.36,
        "metallic": 0.75,
        "coat": 0.25,
        "coat_roughness": 0.18,
        "subsurface": 0.0,
        "noise_scale": 9.0,
        "emission": 0.0,
        "emission_color": "vent_iron",
    },
    "glow_core": {
        "color": "glow_green_amber",
        "accent": "glow_amber",
        "roughness": 0.08,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.02,
        "subsurface": 0.15,
        "noise_scale": 5.5,
        "emission": 2.9,
        "emission_color": "glow_green_amber",
    },
    "glow_hot": {
        "color": "glow_hot",
        "accent": "glow_green_amber",
        "roughness": 0.06,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.02,
        "subsurface": 0.10,
        "noise_scale": 5.0,
        "emission": 4.8,
        "emission_color": "glow_hot",
    },
    "steam_glow": {
        "color": "steam_pale",
        "accent": "copper_oxidised",
        "roughness": 0.20,
        "metallic": 0.0,
        "coat": 0.4,
        "coat_roughness": 0.12,
        "subsurface": 0.20,
        "noise_scale": 6.0,
        "emission": 1.6,
        "emission_color": "steam_pale",
    },
})
STYLE["shading"].update({
    "world_color": (0.025, 0.032, 0.028, 1.0),
    "world_strength": 0.55,
    "key_energy": 4.4,
    "key_color": (1.0, 0.96, 0.88),
    "fill_energy": 1.8,
    "fill_color": (0.45, 0.86, 0.72),
    "rim_energy": 3.0,
    "rim_color": (0.85, 1.0, 0.45),
    "glint_energy": 160.0,
    "glint_color": (0.96, 1.0, 0.90),
})
STYLE["camera"]["margin"] = 1.16
STYLE["outline"].update({
    "enabled": True,
    "rgba": (10, 14, 11, 255),
    "alpha_threshold": 48,
})
STYLE["contact_sheet"].update({
    "width": 860,
    "height": 400,
    "bg_dark": (14, 18, 15, 255),
    "bg_biomech": (44, 52, 42, 255),
    "bg_rust": (64, 34, 24, 255),
    "frame_border": (78, 138, 112, 255),
    "label_color": (218, 252, 118, 255),
    "sub_label_color": (172, 218, 196, 255),
    "scale_large": 3,
})

# ---------------------------------------------------------------------------
# Data-driven geometry specs for each Level 5 enemy
# ---------------------------------------------------------------------------

# 1. enemy_nerve_spitter: weak-homing bio-pod with twin chrome/copper spit barrels
SPITTER_RIBS_X = (-0.54, -0.10, 0.34)
SPITTER_TENDRILS = (
    [(-0.78, -0.04, 0.28), (-1.22, -0.06, 0.52), (-1.52, -0.02, 0.36)],
    [(-0.84, -0.06, 0.00), (-1.28, -0.08, -0.08), (-1.58, -0.04, 0.04)],
    [(-0.74, -0.04, -0.32), (-1.18, -0.06, -0.58), (-1.46, -0.02, -0.44)],
)
SPITTER_BARRELS = (
    # Twin parallel barrels telegraphing 2-bullet bursts
    (0.86, -0.18, 0.20, 0.11, 0.82),
    (0.86, -0.14, -0.22, 0.11, 0.82),
)

# 2. enemy_bone_turret: parked armored emplacement with fanned 3-way barrels
TURRET_BARREL_ANGLES_DEG = (24.0, 0.0, -24.0)
TURRET_ANCHOR_LEGS = (
    # (top_pt, mid_pt, foot_pt, mat_key)
    ((-0.62, -0.22, -0.44), (-1.04, -0.28, -0.78), (-1.22, -0.24, -1.04), "bone"),
    ((0.52, -0.22, -0.44), (0.88, -0.28, -0.78), (1.02, -0.24, -1.04), "bone"),
    ((-0.20, 0.24, -0.46), (-0.42, 0.30, -0.82), (-0.52, 0.26, -1.02), "bone_dark"),
)

# 3. enemy_forge_drone: streamlined swarm flyer with swept copper blades & furnace core
DRONE_RIB_X = (-0.34, 0.06, 0.44)
DRONE_UPPER_WING = [(-0.78, 0.24), (-0.18, 1.06), (0.58, 0.42), (0.14, 0.20)]
DRONE_LOWER_WING = [(-0.74, -0.24), (-0.14, -1.04), (0.56, -0.40), (0.12, -0.20)]
DRONE_THRUSTERS_Z = (0.28, -0.28)

MATS = {}
RENDER_CACHE = {}


# ---------------------------------------------------------------------------
# Scene, materials, and geometry helpers (wrapping l3 where applicable)
# ---------------------------------------------------------------------------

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
    m = bpy.data.materials.new("l5b_" + key)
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


def blob(name, loc, scale, material, seed=0.0, wobble=0.07, subdivisions=3, rot=(0.0, 0.0, 0.0)):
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


def cylinder(name, loc, radius, length, direction, material, vertices=16):
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=length, location=loc)
    obj = bpy.context.object
    obj.name = name
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = Vector(direction).normalized().to_track_quat("Z", "Y")
    l3.smooth(obj)
    return _set_mat(obj, material)


def box(name, loc, scale, material, rot=(0.0, 0.0, 0.0)):
    bpy.ops.mesh.primitive_cube_add(size=2.0, location=loc)
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    obj.rotation_euler = rot
    return _set_mat(obj, material)


def fin(name, xz_points, thickness, y, material):
    verts = (
        [(x, y - thickness * 0.5, z) for x, z in xz_points]
        + [(x, y + thickness * 0.5, z) for x, z in xz_points]
    )
    n = len(xz_points)
    faces = [tuple(range(n)), tuple(range(n, n * 2))]
    faces += [(i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)]
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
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

    sun("KeySun", sh["key_energy"], sh["key_color"], (math.radians(46), math.radians(-22), math.radians(-26)))
    sun("FillSun", sh["fill_energy"], sh["fill_color"], (math.radians(-32), math.radians(34), math.radians(24)))
    sun("RimSun", sh["rim_energy"], sh["rim_color"], (math.radians(68), math.radians(44), math.radians(148)))

    pt = bpy.data.lights.new("ChromeGlint", "POINT")
    pt.energy = sh["glint_energy"]
    pt.color = sh["glint_color"]
    pt.shadow_soft_size = 0.22
    pt_obj = bpy.data.objects.new("ChromeGlint", pt)
    pt_obj.location = (-0.5, -4.4, 2.5)
    bpy.context.collection.objects.link(pt_obj)


def apply_biomech_outline(arr):
    """Apply a crisp 1px dark silhouette outline using STYLE['outline']."""
    if not STYLE["outline"]["enabled"]:
        return arr
    saved = l3.STYLE["outline"]
    l3.STYLE["outline"] = STYLE["outline"]
    try:
        return l3.apply_dark_outline(arr)
    finally:
        l3.STYLE["outline"] = saved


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
        f"level5 b rendered {name} ({arr.shape[1]}x{arr.shape[0]}) -> {out_path} & {extras_path}",
        flush=True,
    )
    return arr


# ---------------------------------------------------------------------------
# Enemy Builders (side view facing +X; SkinnedSprite flip_h faces left in-game)
# ---------------------------------------------------------------------------

def build_enemy_nerve_spitter():
    """48x44 Nerve Spitter: weak-homing bio-pod with twin chrome/copper spit barrels."""
    reset_scene()

    # Main glistening wet-sinew nerve sac core
    blob("spitter_sinew_core", (-0.12, 0.0, -0.02), (0.96, 0.66, 0.78), "sinew_wet", seed=1.3, wobble=0.08, subdivisions=4)
    blob("spitter_belly", (-0.18, -0.10, -0.34), (0.72, 0.52, 0.44), "sinew_deep", seed=2.7, wobble=0.07, subdivisions=3)

    # Ribbed ivory bone cranial cowl arching over the nerve sac
    blob("spitter_bone_hood", (0.06, -0.04, 0.42), (0.86, 0.64, 0.42), "bone", seed=4.1, wobble=0.05, subdivisions=3, rot=(0.0, 0.12, 0.0))
    for idx, rx in enumerate(SPITTER_RIBS_X):
        tube(
            f"spitter_rib_{idx}",
            [
                (rx - 0.10, -0.58, 0.64),
                (rx + 0.14, -0.72, 0.04),
                (rx - 0.06, -0.56, -0.62),
            ],
            0.095,
            "bone",
            bevel_res=4,
        )

    # Oxidised copper collar ring anchoring the jaw assembly to the skull
    torus_ring("spitter_jaw_collar", (0.52, -0.04, 0.00), 0.56, 0.12, (1.0, 0.0, 0.0), "copper_oxidised")

    # Twin parallel chrome & copper spit barrels facing +X (2-bullet burst read)
    for idx, (bx, by, bz, brad, blen) in enumerate(SPITTER_BARRELS):
        cylinder(f"spitter_barrel_{idx}", (bx, by, bz), brad, blen, (1.0, 0.0, 0.0), "chrome", vertices=14)
        torus_ring(f"spitter_barrel_band_{idx}", (bx + 0.22, by, bz), brad * 1.25, 0.05, (1.0, 0.0, 0.0), "copper_warm")
        # Poised green-amber spit bead glowing at each muzzle
        blob(f"spitter_muzzle_glow_{idx}", (bx + blen * 0.52, by, bz), (0.14, 0.13, 0.14), "glow_hot", seed=10 + idx, wobble=0.03, subdivisions=2)

    # Chrome hydraulic jaw actuator piston along lower flank
    cylinder("spitter_piston_housing", (-0.08, -0.54, -0.46), 0.10, 0.64, (0.96, 0.0, 0.22), "vent_iron", vertices=12)
    cylinder("spitter_piston_rod", (0.42, -0.54, -0.34), 0.055, 0.56, (0.96, 0.0, 0.22), "chrome", vertices=12)

    # Dorsal iron/copper steam vent chimney
    cylinder("spitter_vent_pipe", (-0.36, -0.06, 0.90), 0.14, 0.44, (-0.32, 0.0, 0.94), "vent_iron", vertices=12)
    torus_ring("spitter_vent_rim", (-0.43, -0.06, 1.09), 0.16, 0.05, (-0.32, 0.0, 0.94), "copper_oxidised")
    blob("spitter_vent_steam", (-0.48, -0.08, 1.18), (0.14, 0.12, 0.14), "steam_glow", seed=14.0, wobble=0.08, subdivisions=2)

    # Homing nerve-ganglion optic cluster (bright green-amber on upper brow)
    blob("spitter_eye_socket", (0.34, -0.58, 0.36), (0.24, 0.12, 0.22), "copper_oxidised", seed=16.0, wobble=0.03, subdivisions=2)
    blob("spitter_eye_outer", (0.38, -0.66, 0.36), (0.18, 0.10, 0.16), "glow_core", seed=17.0, wobble=0.02, subdivisions=2)
    blob("spitter_eye_pupil", (0.42, -0.73, 0.37), (0.09, 0.07, 0.09), "glow_hot", seed=18.0, wobble=0.01, subdivisions=2)

    # Trailing wet-sinew nerve cords at -X with glowing nerve nodes
    for idx, pts in enumerate(SPITTER_TENDRILS):
        tube(f"spitter_tendril_{idx}", pts, 0.09 - idx * 0.008, "sinew_wet", bevel_res=3)
        blob(f"spitter_node_{idx}", pts[1], (0.11, 0.10, 0.11), "glow_core", seed=20 + idx, wobble=0.03, subdivisions=2)

    return render_sprite("enemy_nerve_spitter")


def build_enemy_bone_turret():
    """48x44 Bone Turret: parked ribbed-bone emplacement with fanned 3-way barrels."""
    reset_scene()

    # Heavy parked oxidised-copper & iron pedestal base
    box("turret_base_plate", (-0.06, 0.0, -0.58), (0.86, 0.58, 0.22), "copper_oxidised")
    box("turret_base_core", (-0.06, -0.06, -0.36), (0.68, 0.52, 0.24), "vent_iron")

    # Splayed bone anchor legs with chrome hydraulic shock pistons
    for idx, (p0, p1, p2, mk) in enumerate(TURRET_ANCHOR_LEGS):
        tube(f"turret_leg_{idx}", [p0, p1, p2], 0.11, mk, bevel_res=3)
        blob(f"turret_foot_{idx}", p2, (0.18, 0.14, 0.11), "vent_iron", seed=30 + idx, wobble=0.03, subdivisions=2)
    # Foreground chrome hydraulic shock struts bracing the base
    cylinder("turret_shock_left", (-0.66, -0.44, -0.62), 0.065, 0.58, (-0.52, 0.0, -0.85), "chrome", vertices=12)
    cylinder("turret_shock_right", (0.58, -0.44, -0.62), 0.065, 0.58, (0.48, 0.0, -0.88), "chrome", vertices=12)

    # Central wet-sinew heart & ribbed-bone armored turret cupola
    blob("turret_sinew_heart", (-0.06, 0.0, 0.16), (0.76, 0.64, 0.72), "sinew_wet", seed=34.0, wobble=0.06, subdivisions=4)
    blob("turret_bone_dome", (-0.14, -0.02, 0.44), (0.78, 0.66, 0.54), "bone", seed=36.0, wobble=0.05, subdivisions=3)
    for idx, rx in enumerate((-0.56, -0.12, 0.28)):
        tube(
            f"turret_rib_{idx}",
            [(rx - 0.08, -0.62, 0.78), (rx + 0.10, -0.74, 0.18), (rx - 0.04, -0.60, -0.28)],
            0.095,
            "bone",
            bevel_res=4,
        )

    # Oxidised copper turret ring & warm copper recoil collar
    torus_ring("turret_swivel_ring", (-0.06, 0.0, -0.22), 0.72, 0.11, (0.0, 0.0, 1.0), "copper_warm")

    # Fanned 3-way chrome/bone emitter barrels facing +X (clear 3-way spread read)
    pivot = Vector((0.36, -0.10, 0.18))
    for idx, deg in enumerate(TURRET_BARREL_ANGLES_DEG):
        rad = math.radians(deg)
        direction = Vector((math.cos(rad), 0.0, math.sin(rad)))
        barrel_len = 0.96 if idx == 1 else 0.84
        b_mid = pivot + direction * (barrel_len * 0.52)
        b_tip = pivot + direction * (barrel_len * 0.98)
        cylinder(f"turret_barrel_{idx}", b_mid, 0.105 if idx == 1 else 0.09, barrel_len, direction, "chrome", vertices=14)
        torus_ring(
            f"turret_barrel_ring_{idx}",
            pivot + direction * (barrel_len * 0.68),
            0.135 if idx == 1 else 0.12,
            0.048,
            direction,
            "copper_oxidised",
        )
        blob(f"turret_muzzle_glow_{idx}", b_tip, (0.13, 0.12, 0.13), "glow_hot" if idx == 1 else "glow_core", seed=40 + idx, wobble=0.02, subdivisions=2)

    # Rear iron & copper steam exhaust stack
    cylinder("turret_exhaust", (-0.86, -0.04, 0.52), 0.16, 0.66, (-0.36, 0.0, 0.93), "vent_iron", vertices=14)
    torus_ring("turret_exhaust_collar", (-0.98, -0.04, 0.80), 0.19, 0.055, (-0.36, 0.0, 0.93), "copper_warm")
    blob("turret_exhaust_steam", (-1.04, -0.06, 0.92), (0.15, 0.12, 0.15), "steam_glow", seed=45.0, wobble=0.07, subdivisions=2)

    # Bright green-amber targeting optic on the side of the dome
    blob("turret_optic_rim", (0.16, -0.66, 0.24), (0.26, 0.12, 0.24), "vent_iron", seed=48.0, wobble=0.02, subdivisions=2)
    blob("turret_optic_core", (0.18, -0.74, 0.24), (0.19, 0.10, 0.18), "glow_core", seed=49.0, wobble=0.02, subdivisions=2)
    blob("turret_optic_hot", (0.21, -0.81, 0.25), (0.10, 0.07, 0.10), "glow_hot", seed=50.0, wobble=0.01, subdivisions=2)

    return render_sprite("enemy_bone_turret")


def build_enemy_forge_drone():
    """48x44 Forge Drone: streamlined biomechanical swarm flyer with swept copper blades."""
    reset_scene()

    # Central wet-sinew fuselage & glowing green-amber furnace heart
    blob("drone_sinew_body", (-0.06, 0.0, 0.0), (0.98, 0.48, 0.48), "sinew_deep", seed=61.0, wobble=0.06, subdivisions=3)
    blob("drone_furnace_core", (0.04, -0.24, 0.0), (0.58, 0.34, 0.34), "glow_core", seed=62.0, wobble=0.05, subdivisions=3)
    blob("drone_furnace_hot", (0.12, -0.44, 0.0), (0.28, 0.20, 0.18), "glow_hot", seed=63.0, wobble=0.03, subdivisions=2)

    # Sharp ribbed-bone armored prow / skull-cone pointing +X
    spike("drone_bone_prow", (1.06, 0.0, 0.0), 0.40, 0.04, 0.96, (1.0, 0.0, 0.0), "bone", vertices=10, flat=False)
    blob("drone_skull_crest", (0.46, -0.04, 0.16), (0.50, 0.44, 0.30), "bone", seed=65.0, wobble=0.04, subdivisions=3)
    # Ribcage bars wrapping over the glowing furnace core
    for idx, rx in enumerate(DRONE_RIB_X):
        tube(
            f"drone_rib_{idx}",
            [(rx - 0.06, -0.48, 0.44), (rx + 0.10, -0.58, 0.0), (rx - 0.06, -0.48, -0.44)],
            0.078,
            "bone",
            bevel_res=4,
        )

    # Swept oxidised-copper & burnished-copper wing-blades (distinct swarm-dart silhouette)
    fin("drone_wing_upper", DRONE_UPPER_WING, 0.16, 0.02, "copper_oxidised")
    fin("drone_wing_lower", DRONE_LOWER_WING, 0.16, 0.02, "copper_oxidised")
    # Warm copper leading-edge bevel ribs on wings
    tube("drone_wing_edge_top", [(0.54, -0.10, 0.42), (-0.18, -0.10, 1.06), (-0.76, -0.08, 0.28)], 0.075, "copper_warm", bevel_res=3)
    tube("drone_wing_edge_bot", [(0.52, -0.10, -0.40), (-0.14, -0.10, -1.04), (-0.72, -0.08, -0.28)], 0.075, "copper_warm", bevel_res=3)

    # Exposed chrome actuator pistons linking chassis to upper and lower wings
    cylinder("drone_piston_top", (-0.16, -0.34, 0.56), 0.065, 0.62, (-0.20, 0.0, 0.98), "chrome", vertices=12)
    cylinder("drone_piston_bot", (-0.16, -0.34, -0.56), 0.065, 0.62, (-0.20, 0.0, -0.98), "chrome", vertices=12)
    blob("drone_joint_top", (-0.20, -0.36, 0.80), (0.11, 0.10, 0.11), "vent_iron", seed=70.0, wobble=0.02, subdivisions=2)
    blob("drone_joint_bot", (-0.20, -0.36, -0.80), (0.11, 0.10, 0.11), "vent_iron", seed=71.0, wobble=0.02, subdivisions=2)

    # Twin rear iron/chrome steam-thruster vents at -X with green-amber exhaust glow
    for idx, tz in enumerate(DRONE_THRUSTERS_Z):
        cylinder(f"drone_thruster_{idx}", (-0.98, 0.0, tz), 0.16, 0.52, (-1.0, 0.0, 0.0), "vent_iron", vertices=14)
        torus_ring(f"drone_thruster_rim_{idx}", (-1.20, 0.0, tz), 0.18, 0.05, (-1.0, 0.0, 0.0), "chrome")
        spike(
            f"drone_exhaust_{idx}",
            (-1.38, 0.0, tz),
            0.13,
            0.015,
            0.34,
            (-1.0, 0.0, 0.0),
            "glow_hot",
            vertices=10,
        )

    # Bright green-amber furnace slit eye near the bone prow
    blob("drone_eye_slit", (0.72, -0.38, 0.12), (0.18, 0.10, 0.09), "glow_hot", seed=75.0, wobble=0.01, subdivisions=2)

    return render_sprite("enemy_forge_drone")


# ---------------------------------------------------------------------------
# Contact sheet (all three enemies at 1x and 3x)
# ---------------------------------------------------------------------------

def build_contact_sheet():
    cs = STYLE["contact_sheet"]
    w, h = cs["width"], cs["height"]
    canvas = np.zeros((h, w, 4), dtype=np.uint8)
    canvas[:, :] = cs["bg_dark"]

    l3.draw_text(canvas, 26, 18, "LEVEL 5 BIOMECH ENEMIES B - 1X AND 3X", cs["label_color"], scale=2)

    order = ("enemy_nerve_spitter", "enemy_bone_turret", "enemy_forge_drone")
    col_w = (w - 52) // 3
    scale_big = cs["scale_large"]

    for idx, key in enumerate(order):
        sprite = RENDER_CACHE[key]
        sh, sw = sprite.shape[:2]
        x0 = 26 + idx * col_w
        panel_w = col_w - 14
        panel_y0, panel_y1 = 54, h - 22
        # Busy biomechanical swatch background (oxidised green-grey with rust diagonal stripes)
        canvas[panel_y0:panel_y1, x0:x0 + panel_w] = cs["bg_biomech"]
        yy, xx = np.mgrid[panel_y0:panel_y1, x0:x0 + panel_w]
        stripe = ((xx + yy) // 14) % 2 == 0
        canvas[panel_y0:panel_y1, x0:x0 + panel_w][stripe] = cs["bg_rust"]

        # Panel border
        canvas[panel_y0:panel_y0 + 2, x0:x0 + panel_w] = cs["frame_border"]
        canvas[panel_y1 - 2:panel_y1, x0:x0 + panel_w] = cs["frame_border"]
        canvas[panel_y0:panel_y1, x0:x0 + 2] = cs["frame_border"]
        canvas[panel_y0:panel_y1, x0 + panel_w - 2:x0 + panel_w] = cs["frame_border"]

        # Header band inside panel for legibility
        canvas[panel_y0 + 2:panel_y0 + 28, x0 + 2:x0 + panel_w - 2] = cs["bg_dark"]
        short_name = key.replace("enemy_", "").replace("_", " ").upper()
        l3.draw_text(canvas, x0 + 10, panel_y0 + 10, f"{short_name} {sw}X{sh}", cs["label_color"], scale=1)

        # 3x centered in upper area
        bw, bh = sw * scale_big, sh * scale_big
        bx = x0 + (panel_w - bw) // 2
        by = panel_y0 + 36 + (196 - bh) // 2
        l3.alpha_blit(canvas, sprite, bx, by, scale=scale_big)
        l3.draw_text(canvas, x0 + 10, panel_y0 + 224, "3X", cs["sub_label_color"], scale=1)

        # 1x centered in lower split swatch (dark vs oxidised biomech)
        sx0 = x0 + 10
        sx1 = x0 + panel_w - 10
        sy0 = panel_y0 + 240
        sy1 = panel_y1 - 10
        mid_x = (sx0 + sx1) // 2
        canvas[sy0:sy1, sx0:mid_x] = cs["bg_dark"]
        canvas[sy0:sy1, mid_x:sx1] = cs["bg_biomech"]
        ox = x0 + (panel_w - sw) // 2
        oy = sy0 + ((sy1 - sy0) - sh) // 2
        l3.alpha_blit(canvas, sprite, ox, oy, scale=1)
        l3.draw_text(canvas, sx0 + 4, sy0 + 4, "1X", cs["sub_label_color"], scale=1)

    out_path = os.path.join(OUT_DIR, CONTACT_SHEET_NAME + ".png")
    l3.write_png(out_path, canvas)
    print(f"level5 b rendered {CONTACT_SHEET_NAME} ({w}x{h}) -> {out_path}", flush=True)
    return canvas


BUILDERS = {
    "enemy_nerve_spitter": build_enemy_nerve_spitter,
    "enemy_bone_turret": build_enemy_bone_turret,
    "enemy_forge_drone": build_enemy_forge_drone,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    os.makedirs(EXTRAS_DIR, exist_ok=True)
    for name, fn in BUILDERS.items():
        fn()
    build_contact_sheet()


if __name__ == "__main__":
    main()
