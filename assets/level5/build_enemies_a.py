"""Procedural biomechanical enemy sprites for Level 5 (ART-L5E1).

Renders three 48x44 side-view enemies with bold silhouettes, thick readable
shapes, and deliberate negative space:
  - enemy_piston_crawler.png
  - enemy_sinew_whip.png
  - enemy_chrome_wasp.png
  - enemies_a_contact.png (all three at 1x and 3x)

The source art faces +X as required by the asset contract; gameplay mirrors
enemies toward the player. Identical sprite bytes are copied to
assets/level1/extras/ so the keys resolve in the neon set as well.

Imports the PNG, geometry, render, outline, and contact-sheet drawing helpers
from assets/level3/build_enemies.py without editing that script, and imports
the level 1 neon palette for small compatibility accents.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level5/build_enemies_a.py
"""
import copy
import importlib.util
import math
import os
import shutil

import bpy
import numpy as np
from mathutils import Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, "..", ".."))
LEVEL3_SCRIPT = os.path.join(REPO_ROOT, "assets", "level3", "build_enemies.py")
NEON_STYLE_SCRIPT = os.path.join(REPO_ROOT, "assets", "level1", "_shared", "neon_style.py")
LEVEL5_OUT = os.environ.get("LEVEL5_OUT") or SCRIPT_DIR
LEVEL1_EXTRAS_OUT = os.environ.get("LEVEL1_EXTRAS_OUT") or os.path.join(
    REPO_ROOT, "assets", "level1", "extras"
)


def _load_module(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


l3 = _load_module("level3_enemy_helpers", LEVEL3_SCRIPT)
neon_style = _load_module("level1_neon_style", NEON_STYLE_SCRIPT)

SEED = 5101
CONTACT_SHEET_NAME = "enemies_a_contact"
CONTACT_SIZE = (760, 420)
CONTACT_SCALE = 3

ASSETS = {
    "enemy_piston_crawler": {"kind": "sprite", "size": (48, 44)},
    "enemy_sinew_whip": {"kind": "sprite", "size": (48, 44)},
    "enemy_chrome_wasp": {"kind": "sprite", "size": (48, 44)},
}
ENEMY_ORDER = ("enemy_piston_crawler", "enemy_sinew_whip", "enemy_chrome_wasp")

NEON_PALETTE = copy.deepcopy(neon_style.STYLE["palette"])

STYLE = {
    "seed": SEED,
    "palette": {
        "bone_light": (0.82, 0.75, 0.57, 1.0),
        "bone_mid": (0.55, 0.46, 0.32, 1.0),
        "bone_dark": (0.20, 0.15, 0.10, 1.0),
        "sinew_wet": (0.62, 0.055, 0.075, 1.0),
        "sinew_bright": (0.88, 0.16, 0.17, 1.0),
        "sinew_dark": (0.12, 0.010, 0.020, 1.0),
        "chrome_light": (0.68, 0.75, 0.76, 1.0),
        "chrome_mid": (0.30, 0.36, 0.38, 1.0),
        "chrome_dark": (0.055, 0.070, 0.080, 1.0),
        "copper": (0.56, 0.22, 0.075, 1.0),
        "copper_dark": (0.20, 0.070, 0.030, 1.0),
        "patina": (0.12, 0.43, 0.34, 1.0),
        "patina_dark": (0.025, 0.12, 0.095, 1.0),
        "amber": (1.00, 0.60, 0.055, 1.0),
        "amber_hot": (1.00, 0.90, 0.28, 1.0),
        "green_glow": (0.48, 1.00, 0.18, 1.0),
        "green_dark": (0.045, 0.20, 0.040, 1.0),
        "cyan_neon": NEON_PALETTE["cyan"],
        "socket": (0.012, 0.016, 0.018, 1.0),
    },
    "materials": {
        "bone": {
            "color": "bone_light", "accent": "bone_dark", "roughness": 0.30,
            "metallic": 0.03, "coat": 0.35, "coat_roughness": 0.12,
            "subsurface": 0.03, "noise_scale": 4.5, "emission": 0.02,
            "emission_color": "bone_light",
        },
        "ribbed_bone": {
            "color": "bone_mid", "accent": "bone_light", "roughness": 0.34,
            "metallic": 0.02, "coat": 0.24, "coat_roughness": 0.16,
            "subsurface": 0.02, "noise_scale": 5.0, "emission": 0.0,
            "emission_color": "bone_mid",
        },
        "sinew": {
            "color": "sinew_wet", "accent": "sinew_dark", "roughness": 0.16,
            "metallic": 0.0, "coat": 0.90, "coat_roughness": 0.06,
            "subsurface": 0.18, "noise_scale": 5.5, "emission": 0.05,
            "emission_color": "sinew_wet",
        },
        "sinew_hot": {
            "color": "sinew_bright", "accent": "sinew_wet", "roughness": 0.12,
            "metallic": 0.0, "coat": 1.0, "coat_roughness": 0.04,
            "subsurface": 0.22, "noise_scale": 5.0, "emission": 0.16,
            "emission_color": "sinew_bright",
        },
        "chrome": {
            "color": "chrome_light", "accent": "chrome_mid", "roughness": 0.15,
            "metallic": 0.90, "coat": 0.75, "coat_roughness": 0.05,
            "subsurface": 0.0, "noise_scale": 7.0, "emission": 0.03,
            "emission_color": "chrome_light",
        },
        "dark_chrome": {
            "color": "chrome_mid", "accent": "chrome_dark", "roughness": 0.20,
            "metallic": 0.86, "coat": 0.55, "coat_roughness": 0.08,
            "subsurface": 0.0, "noise_scale": 6.0, "emission": 0.0,
            "emission_color": "chrome_mid",
        },
        "copper": {
            "color": "copper", "accent": "copper_dark", "roughness": 0.28,
            "metallic": 0.68, "coat": 0.38, "coat_roughness": 0.12,
            "subsurface": 0.0, "noise_scale": 5.0, "emission": 0.0,
            "emission_color": "copper",
        },
        "patina": {
            "color": "patina", "accent": "patina_dark", "roughness": 0.38,
            "metallic": 0.38, "coat": 0.20, "coat_roughness": 0.18,
            "subsurface": 0.0, "noise_scale": 4.0, "emission": 0.02,
            "emission_color": "patina",
        },
        "amber_glow": {
            "color": "amber", "accent": "amber_hot", "roughness": 0.10,
            "metallic": 0.0, "coat": 0.80, "coat_roughness": 0.04,
            "subsurface": 0.08, "noise_scale": 4.0, "emission": 3.0,
            "emission_color": "amber",
        },
        "green_glow": {
            "color": "green_glow", "accent": "green_dark", "roughness": 0.10,
            "metallic": 0.0, "coat": 0.80, "coat_roughness": 0.04,
            "subsurface": 0.05, "noise_scale": 4.0, "emission": 3.5,
            "emission_color": "green_glow",
        },
        "cyan_glow": {
            "color": "cyan_neon", "accent": "chrome_dark", "roughness": 0.12,
            "metallic": 0.10, "coat": 0.80, "coat_roughness": 0.04,
            "subsurface": 0.0, "noise_scale": 4.0, "emission": 2.2,
            "emission_color": "cyan_neon",
        },
        "socket": {
            "color": "socket", "accent": "chrome_dark", "roughness": 0.42,
            "metallic": 0.20, "coat": 0.12, "coat_roughness": 0.20,
            "subsurface": 0.0, "noise_scale": 4.0, "emission": 0.0,
            "emission_color": "socket",
        },
    },
    "shading": {
        "world_color": (0.012, 0.018, 0.014, 1.0),
        "world_strength": 0.38,
        "key_energy": 4.8,
        "key_color": (1.0, 0.90, 0.76),
        "fill_energy": 1.7,
        "fill_color": (0.42, 0.82, 0.68),
        "rim_energy": 3.1,
        "rim_color": (0.72, 1.0, 0.55),
        "glint_energy": 150.0,
        "glint_color": (0.90, 1.0, 0.88),
    },
    "render": {
        "engine": "BLENDER_EEVEE_NEXT",
        "samples": 8,
        "supersample": 3,
    },
    "camera": {
        "distance": 18.0,
        # Wider than the blood-level framing: at 48x44 this preserves roughly
        # four transparent pixels around even the longest cannon/stinger.
        "margin": 1.28,
    },
    "outline": {
        "enabled": True,
        "rgba": (5, 11, 10, 255),
        "alpha_threshold": 42,
        "interior_alpha_floor": 220,
    },
    "contact_sheet": {
        "background": (9, 18, 17, 255),
        "panel": (32, 20, 18, 255),
        "panel_alt": (13, 38, 31, 255),
        "border": (116, 72, 28, 255),
        "label": (224, 238, 174, 255),
        "sub_label": (107, 222, 142, 255),
        "pipe_copper": (87, 42, 19, 255),
        "pipe_patina": (25, 92, 70, 255),
    },
}

CRAWLER = {
    "shell_points": (
        (-1.50, -0.02), (-1.30, 0.43), (-0.72, 0.74), (0.10, 0.82),
        (0.88, 0.62), (1.28, 0.30), (0.92, 0.02), (-0.72, -0.12),
    ),
    "rib_x": (-0.82, -0.28, 0.28, 0.78),
    "legs": (
        # hip x, knee x, foot x, foreground
        (-0.92, -1.22, -1.48, True),
        (-0.10, 0.06, -0.18, True),
        (0.70, 1.02, 1.22, True),
        (-0.48, -0.66, -0.88, False),
        (0.38, 0.56, 0.72, False),
    ),
    "leg_layers": {
        "hip_z": -0.06, "knee_z": -0.66, "foot_z": -1.20,
        "upper_radius": 0.13, "lower_radius": 0.105, "rod_radius": 0.052,
    },
}

WHIP = {
    "spine": (
        (-1.80, -0.82), (-1.42, -1.12), (-0.92, -0.88), (-0.40, -0.30),
        (0.10, 0.12), (0.58, 0.52), (1.02, 0.34),
    ),
    "body_radius": 0.255,
    "ring_indices": (1, 2, 3, 4, 5),
    "head_points": (
        (0.72, 0.02), (0.90, 0.54), (1.30, 0.66), (1.72, 0.34),
        (1.82, 0.08), (1.44, -0.10), (0.98, -0.10),
    ),
}

WASP = {
    "abdomen_points": (
        (-1.46, -0.12), (-1.20, 0.30), (-0.62, 0.48), (0.04, 0.30),
        (0.20, -0.02), (-0.18, -0.48), (-0.94, -0.48),
    ),
    "upper_wing": (
        (0.02, 0.38), (-0.30, 1.18), (-0.92, 1.42), (-1.43, 1.06),
        (-1.20, 0.54), (-0.52, 0.28),
    ),
    "lower_wing": (
        (-0.02, 0.12), (-0.34, -0.62), (-0.88, -0.96), (-1.20, -0.64),
        (-0.92, -0.18), (-0.38, 0.02),
    ),
    "abdomen_ring_x": (-0.92, -0.48, -0.08),
}

# Re-point the imported helper module at this ticket's data. Its functions read
# these module globals, so no copying or editing of the level 3 script is needed.
l3.STYLE = STYLE
l3.ASSETS = ASSETS
l3.OUT_DIR = LEVEL5_OUT
l3.RENDER_CACHE.clear()


def cylinder(name, loc, radius, length, direction, material, vertices=16):
    """Add a cylinder whose local Z axis points along direction."""
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=length, location=loc)
    obj = bpy.context.object
    obj.name = name
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = Vector(direction).normalized().to_track_quat("Z", "Y")
    l3.use_mat(obj, material)
    l3.smooth(obj)
    return obj


def cylinder_between(name, start, end, radius, material, vertices=16):
    a = Vector(start)
    b = Vector(end)
    vec = b - a
    return cylinder(name, (a + b) * 0.5, radius, vec.length, vec, material, vertices)


def extruded_polygon(name, points_xz, depth, material, y=0.0, bevel=0.04):
    """Create a flat side-view polygon extruded through Y, for bold readable armor."""
    count = len(points_xz)
    verts = [(x, y - depth * 0.5, z) for x, z in points_xz]
    verts += [(x, y + depth * 0.5, z) for x, z in points_xz]
    faces = []
    faces.append(tuple(range(count - 1, -1, -1)))
    faces.append(tuple(range(count, count * 2)))
    for i in range(count):
        j = (i + 1) % count
        faces.append((i, j, count + j, count + i))
    mesh = bpy.data.meshes.new(name + "_mesh")
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    l3.use_mat(obj, material)
    if bevel > 0.0:
        mod = obj.modifiers.new("small_edge_bevel", "BEVEL")
        mod.width = bevel
        mod.segments = 2
    return obj


def add_glow_orb(name, loc, radius, material="green_glow"):
    return l3.blob(name, loc, (radius, radius * 0.72, radius), material, seed=SEED * 0.01, wobble=0.015, subdivisions=2)


def copy_to_extras(name):
    src = os.path.join(LEVEL5_OUT, name + ".png")
    dst = os.path.join(LEVEL1_EXTRAS_OUT, name + ".png")
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    shutil.copyfile(src, dst)
    print("level5 copied %s -> %s" % (name + ".png", dst), flush=True)


def build_enemy_piston_crawler():
    """Squat ribbed walker with three bold chrome piston legs and a short burst cannon."""
    l3.reset_scene()
    ll = CRAWLER["leg_layers"]

    # Wet sinew underbody peeking through the larger bone-and-metal shell.
    l3.blob("crawler_underbody", (-0.18, 0.03, 0.02), (1.10, 0.48, 0.40), "sinew", seed=1.0, wobble=0.035, subdivisions=3)
    extruded_polygon("crawler_shell", CRAWLER["shell_points"], 0.76, "ribbed_bone", y=0.0, bevel=0.07)

    # Four thick rib hoops, deliberately sparse so they read at 1x.
    for idx, x in enumerate(CRAWLER["rib_x"]):
        l3.torus_ring(
            "crawler_rib_%d" % idx,
            (x, -0.02, 0.28),
            0.43 - idx * 0.012,
            0.070,
            (1.0, 0.0, 0.0),
            "bone" if idx % 2 == 0 else "copper",
            major_seg=20,
            minor_seg=8,
        )

    # Chrome spine and two oxidised copper steam vents leave open space between shapes.
    cylinder_between("crawler_spine", (-1.12, -0.02, 0.66), (0.72, -0.02, 0.68), 0.085, "chrome", vertices=14)
    for idx, x in enumerate((-0.92, -0.55)):
        cylinder("crawler_vent_%d" % idx, (x, 0.02, 0.91), 0.115, 0.40, (0.05 * idx, 0.0, 1.0), "copper", vertices=14)
        cylinder("crawler_vent_cap_%d" % idx, (x + 0.02 * idx, 0.02, 1.12), 0.135, 0.08, (0.0, 0.0, 1.0), "patina", vertices=14)
        add_glow_orb("crawler_vent_heat_%d" % idx, (x + 0.02 * idx, -0.08, 1.15), 0.060, "amber_glow")

    # Head, short burst cannon, and a single large green targeting eye.
    extruded_polygon(
        "crawler_head",
        ((0.72, 0.02), (0.86, 0.48), (1.24, 0.54), (1.54, 0.28), (1.48, 0.02), (1.08, -0.10)),
        0.66,
        "dark_chrome",
        y=-0.04,
        bevel=0.055,
    )
    cylinder_between("crawler_cannon", (1.28, -0.10, 0.18), (1.78, -0.10, 0.18), 0.125, "copper", vertices=16)
    cylinder_between("crawler_muzzle", (1.62, -0.11, 0.18), (1.88, -0.11, 0.18), 0.092, "socket", vertices=16)
    add_glow_orb("crawler_eye", (1.19, -0.39, 0.34), 0.115, "green_glow")
    add_glow_orb("crawler_muzzle_heat", (1.86, -0.16, 0.18), 0.050, "amber_glow")

    # Five piston legs, three foreground and two dimmer rear legs. Wide gaps are intentional.
    for idx, (hx, kx, fx, foreground) in enumerate(CRAWLER["legs"]):
        y = -0.34 if foreground else 0.28
        mat = "copper" if foreground else "patina"
        hip = (hx, y, ll["hip_z"])
        knee = (kx, y, ll["knee_z"])
        foot = (fx, y, ll["foot_z"])
        cylinder_between("crawler_upper_%d" % idx, hip, knee, ll["upper_radius"], mat, vertices=14)
        cylinder_between("crawler_lower_%d" % idx, knee, foot, ll["lower_radius"], "chrome" if foreground else "dark_chrome", vertices=14)
        # Bright piston rod offset toward the camera; this is the machine half of the leg.
        rod_offset = Vector((0.08, -0.06 if foreground else 0.03, 0.04))
        cylinder_between(
            "crawler_piston_%d" % idx,
            Vector(hip) + rod_offset,
            Vector(foot) + rod_offset * 0.4,
            ll["rod_radius"],
            "chrome",
            vertices=10,
        )
        l3.blob("crawler_knee_joint_%d" % idx, knee, (0.15, 0.13, 0.15), "amber_glow" if foreground else "patina", seed=idx + 4, wobble=0.02, subdivisions=2)
        # Broad claw foot makes the floor/ceiling-walking silhouette unmistakable.
        extruded_polygon(
            "crawler_foot_%d" % idx,
            ((fx - 0.20, ll["foot_z"] + 0.04), (fx + 0.22, ll["foot_z"] + 0.04), (fx + 0.30, ll["foot_z"] - 0.10), (fx - 0.28, ll["foot_z"] - 0.10)),
            0.24,
            "socket",
            y=y,
            bevel=0.025,
        )

    arr = l3.render_sprite("enemy_piston_crawler")
    copy_to_extras("enemy_piston_crawler")
    return arr


def build_enemy_sinew_whip():
    """A thick sine-sweeping sinew with sparse bone hoops and an armored single-shot head."""
    l3.reset_scene()

    pts = [Vector((x, 0.0, z)) for x, z in WHIP["spine"]]
    l3.tube("whip_main_sinew", pts, WHIP["body_radius"], "sinew_hot", cyclic=False, bevel_res=3)
    # A slightly darker underside strip gives the body volume without adding line noise.
    underside = [Vector((x, 0.08, z - 0.09)) for x, z in WHIP["spine"]]
    l3.tube("whip_dark_underneath", underside, WHIP["body_radius"] * 0.58, "sinew", cyclic=False, bevel_res=2)

    # Sharp trailing barb at -X.
    tail_dir = Vector((-0.85, 0.0, -0.25)).normalized()
    l3.spike("whip_tail_barb", (-1.92, 0.0, -0.91), 0.16, 0.015, 0.58, tail_dir, "bone", vertices=12)

    # Sparse hoops follow local tangents; these are the ribbed-bone/copper machine binding.
    for ring_no, idx in enumerate(WHIP["ring_indices"]):
        p = pts[idx]
        tangent = (pts[min(idx + 1, len(pts) - 1)] - pts[max(idx - 1, 0)]).normalized()
        l3.torus_ring(
            "whip_binding_%d" % ring_no,
            p,
            WHIP["body_radius"] * 0.93,
            0.060,
            tangent,
            "copper" if ring_no % 2 else "bone",
            major_seg=18,
            minor_seg=8,
        )

    # Three chrome vertebra caps on the upper arc, kept large and sparse.
    for idx, (x, z) in enumerate(((-0.50, -0.20), (0.05, 0.19), (0.52, 0.58))):
        l3.blob("whip_vertebra_%d" % idx, (x, -0.10, z), (0.20, 0.16, 0.14), "chrome", seed=20 + idx, wobble=0.02, subdivisions=2)

    # Armored head points +X in source art; the game mirrors it toward the player.
    extruded_polygon("whip_head_armor", WHIP["head_points"], 0.64, "dark_chrome", y=-0.02, bevel=0.06)
    extruded_polygon(
        "whip_head_bone_plate",
        ((0.86, 0.18), (1.02, 0.50), (1.38, 0.48), (1.58, 0.28), (1.28, 0.18)),
        0.70,
        "bone",
        y=-0.10,
        bevel=0.035,
    )
    add_glow_orb("whip_eye", (1.26, -0.40, 0.32), 0.12, "green_glow")

    # Single fast-shot barrel under the jaw, with a hot amber charge in the bore.
    cylinder_between("whip_shot_barrel", (1.20, -0.12, -0.02), (1.80, -0.12, -0.06), 0.105, "copper", vertices=16)
    cylinder_between("whip_shot_muzzle", (1.62, -0.13, -0.05), (1.90, -0.13, -0.07), 0.078, "socket", vertices=14)
    add_glow_orb("whip_muzzle_charge", (1.87, -0.18, -0.07), 0.052, "amber_glow")

    # One cyan compatibility glint on the chrome vertebra, small enough not to recolor the enemy.
    add_glow_orb("whip_cyan_glint", (0.05, -0.28, 0.23), 0.045, "cyan_glow")

    arr = l3.render_sprite("enemy_sinew_whip")
    copy_to_extras("enemy_sinew_whip")
    return arr


def build_enemy_chrome_wasp():
    """Chrome wasp with open framed wings, narrow waist, striped abdomen, eye, and stinger."""
    l3.reset_scene()

    # Open tube-framed wings: no filled membrane, preserving strong negative space.
    front_y = -0.24
    rear_y = 0.24
    for suffix, y, mat in (("front", front_y, "chrome"), ("rear", rear_y, "patina")):
        upper = [(x, y, z) for x, z in WASP["upper_wing"]]
        lower = [(x, y, z) for x, z in WASP["lower_wing"]]
        radius = 0.080 if suffix == "front" else 0.065
        l3.tube("wasp_upper_wing_" + suffix, upper, radius, mat, cyclic=True, bevel_res=2)
        l3.tube("wasp_lower_wing_" + suffix, lower, radius, mat, cyclic=True, bevel_res=2)
        # One thick vein per wing, not a dense feathering of lines.
        l3.tube(
            "wasp_upper_vein_" + suffix,
            [(0.00, y - 0.01, 0.36), (-0.70, y - 0.01, 0.88), (-1.18, y - 0.01, 0.92)],
            radius * 0.58,
            "copper" if suffix == "front" else "patina",
            cyclic=False,
            bevel_res=2,
        )

    # abdomen and narrow waist create the classic wasp silhouette.
    extruded_polygon("wasp_abdomen", WASP["abdomen_points"], 0.72, "chrome", y=0.02, bevel=0.07)
    cylinder_between("wasp_waist", (-0.02, 0.0, -0.02), (0.34, 0.0, 0.04), 0.15, "socket", vertices=14)
    l3.blob("wasp_thorax", (0.40, 0.0, 0.06), (0.50, 0.43, 0.48), "dark_chrome", seed=44.0, wobble=0.025, subdivisions=3)
    l3.blob("wasp_chest_copper", (0.30, -0.24, 0.02), (0.31, 0.20, 0.28), "copper", seed=45.0, wobble=0.02, subdivisions=2)

    # Three broad oxidised-copper abdominal bands.
    for idx, x in enumerate(WASP["abdomen_ring_x"]):
        l3.torus_ring(
            "wasp_abdomen_band_%d" % idx,
            (x, -0.02, -0.06),
            0.40 - idx * 0.025,
            0.070,
            (1.0, 0.0, -0.06),
            "copper" if idx != 1 else "patina",
            major_seg=20,
            minor_seg=8,
        )

    # Head and mandible-like spray nozzle face +X in the source sprite.
    l3.blob("wasp_head", (0.98, -0.02, 0.13), (0.44, 0.38, 0.39), "chrome", seed=50.0, wobble=0.02, subdivisions=3)
    extruded_polygon(
        "wasp_snout",
        ((1.10, 0.26), (1.48, 0.20), (1.66, 0.04), (1.42, -0.08), (1.08, -0.02)),
        0.44,
        "dark_chrome",
        y=-0.06,
        bevel=0.04,
    )
    add_glow_orb("wasp_eye", (1.08, -0.38, 0.28), 0.14, "green_glow")
    cylinder_between("wasp_spray_nozzle", (1.34, -0.10, 0.02), (1.76, -0.10, -0.02), 0.070, "copper", vertices=14)
    add_glow_orb("wasp_nozzle_drop", (1.75, -0.15, -0.02), 0.045, "amber_glow")

    # Long rear stinger and a small cyan dash glint, tying the enemy back to the neon protagonist.
    l3.spike("wasp_stinger", (-1.55, 0.0, -0.13), 0.14, 0.010, 0.70, (-1.0, 0.0, -0.10), "bone", vertices=12)
    extruded_polygon(
        "wasp_dash_glint",
        ((-1.12, 0.34), (-0.82, 0.42), (-1.02, 0.22)),
        0.10,
        "cyan_glow",
        y=-0.38,
        bevel=0.01,
    )

    arr = l3.render_sprite("enemy_chrome_wasp")
    copy_to_extras("enemy_chrome_wasp")
    return arr


def draw_biomech_panel(canvas, x0, y0, x1, y1, seed):
    """Draw a restrained busy-biomech swatch with broad pipes, not thin noise."""
    cs = STYLE["contact_sheet"]
    canvas[y0:y1, x0:x1] = cs["panel"]
    rng = np.random.default_rng(seed)
    # A few broad horizontal/diagonal conduits, clipped to the panel.
    for i in range(4):
        z = y0 + 18 + i * max(18, (y1 - y0) // 5) + int(rng.integers(-4, 5))
        color = cs["pipe_patina"] if i % 2 else cs["pipe_copper"]
        thickness = 5 + (i % 2) * 2
        for x in range(x0, x1):
            yy = z + int((x - x0) * (0.10 if i % 2 else -0.07))
            if y0 + 2 <= yy < y1 - thickness - 2:
                canvas[yy:yy + thickness, x] = color
    # Broad circular port holes, large enough not to become visual noise.
    for i in range(2):
        cx = x0 + 38 + i * (x1 - x0 - 76)
        cy = y0 + 42 + (i * 37) % max(50, y1 - y0 - 70)
        rr = 13 + i * 2
        yy, xx = np.ogrid[:canvas.shape[0], :canvas.shape[1]]
        ring = ((xx - cx) ** 2 + (yy - cy) ** 2 <= rr * rr) & ((xx - cx) ** 2 + (yy - cy) ** 2 >= (rr - 4) ** 2)
        ring[:y0, :] = False
        ring[y1:, :] = False
        ring[:, :x0] = False
        ring[:, x1:] = False
        canvas[ring] = cs["border"]


def build_contact_sheet():
    cs = STYLE["contact_sheet"]
    width, height = CONTACT_SIZE
    canvas = np.zeros((height, width, 4), dtype=np.uint8)

    l3.draw_text(canvas, 24, 18, "LEVEL 5 BIOMECH ENEMIES A - 1X AND 3X", cs["label"], scale=2)

    margin = 24
    gap = 18
    col_w = (width - margin * 2 - gap * 2) // 3
    panel_top = 56
    panel_bottom = height - 20
    for idx, key in enumerate(ENEMY_ORDER):
        x0 = margin + idx * (col_w + gap)
        x1 = x0 + col_w
        draw_biomech_panel(canvas, x0, panel_top, x1, panel_bottom, SEED + idx * 17)
        # Border after the pipes so the panel reads as one swatch.
        canvas[panel_top:panel_top + 2, x0:x1] = cs["border"]
        canvas[panel_bottom - 2:panel_bottom, x0:x1] = cs["border"]
        canvas[panel_top:panel_bottom, x0:x0 + 2] = cs["border"]
        canvas[panel_top:panel_bottom, x1 - 2:x1] = cs["border"]

        sprite = l3.RENDER_CACHE[key]
        sh, sw = sprite.shape[:2]
        label = key.replace("enemy_", "").replace("_", " ").upper()
        l3.draw_text(canvas, x0 + 10, panel_top + 10, "%s %dX%d" % (label, sw, sh), cs["label"], scale=1)

        big_scale = CONTACT_SCALE
        bw, bh = sw * big_scale, sh * big_scale
        big_x = x0 + (col_w - bw) // 2
        big_y = panel_top + 34 + (190 - bh) // 2
        l3.alpha_blit(canvas, sprite, big_x, big_y, scale=big_scale)
        l3.draw_text(canvas, x0 + 10, panel_top + 224, "3X", cs["sub_label"], scale=1)

        # Split lower swatch to audition against dark metal and red-brown biomech panels.
        low_top = panel_top + 252
        low_bottom = panel_bottom - 12
        mid = x0 + col_w // 2
        canvas[low_top:low_bottom, x0 + 5:mid - 2] = cs["panel_alt"]
        canvas[low_top:low_bottom, mid + 2:x1 - 5] = cs["panel"]
        one_x = x0 + (col_w - sw) // 2
        one_y = low_top + (low_bottom - low_top - sh) // 2
        l3.alpha_blit(canvas, sprite, one_x, one_y, scale=1)
        l3.draw_text(canvas, x0 + 10, low_top + 6, "1X", cs["sub_label"], scale=1)

    out_path = os.path.join(LEVEL5_OUT, CONTACT_SHEET_NAME + ".png")
    l3.write_png(out_path, canvas)
    print("level5 rendered %s (%dx%d) -> %s" % (CONTACT_SHEET_NAME, width, height, out_path), flush=True)
    return canvas


BUILDERS = {
    "enemy_piston_crawler": build_enemy_piston_crawler,
    "enemy_sinew_whip": build_enemy_sinew_whip,
    "enemy_chrome_wasp": build_enemy_chrome_wasp,
}


def main():
    os.makedirs(LEVEL5_OUT, exist_ok=True)
    os.makedirs(LEVEL1_EXTRAS_OUT, exist_ok=True)
    for key in ENEMY_ORDER:
        BUILDERS[key]()
    build_contact_sheet()


if __name__ == "__main__":
    main()
