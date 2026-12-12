"""Procedural Level 5 biomechanical mid-boss 'Hive Guardian' (ART-BOS-L5M).

Builds:
  - assets/level5/boss_hive_guardian.png (280x250, RGBA 8-bit, facing +X):
      Piston-limbed biomechanical hive guardian: ribbed ivory bone and dark wet
      sinew fused with gleaming chrome hydraulic pistons, oxidised copper steam
      vents and housings, and glowing green-amber hive cores/nodes, with a bold
      silhouette, clear negative space, and crisp dark outline.
  - assets/level1/extras/boss_hive_guardian.png (280x250, RGBA 8-bit, facing +X):
      Identical copy so `boss_hive_guardian` resolves cleanly in neon_synthwave.
  - assets/level5/boss_l5m_contact.png (1152x620, RGBA 8-bit):
      Contact sheet showing the sprite at 1x (280x250) and 2x (560x500).

Imports shared helpers from `assets/level1/_shared/neon_style.py`,
`assets/level1/extras/build.py`, and `assets/level3/build_boss_b29.py`
without modifying them.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level5/build_boss_l5m.py
"""
import copy
import math
import os
import shutil
import sys
import time

import bpy
import numpy as np
from mathutils import Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, "..", ".."))
L1_SHARED_DIR = os.path.join(REPO_ROOT, "assets", "level1", "_shared")
L1_EXTRAS_DIR = os.path.join(REPO_ROOT, "assets", "level1", "extras")
L3_DIR = os.path.join(REPO_ROOT, "assets", "level3")
for path in (L1_SHARED_DIR, L1_EXTRAS_DIR, L3_DIR):
    if path not in sys.path:
        sys.path.insert(0, path)

import build as extras_build  # noqa: E402
import build_boss_b29 as boss_b29  # noqa: E402
import neon_style  # noqa: E402

SEED = 5101
AREA = "level5_boss_l5m"

LEVEL5_OUT = os.environ.get("LEVEL5_OUT") or SCRIPT_DIR
LEVEL1_EXTRAS_OUT = os.environ.get("LEVEL1_EXTRAS_OUT") or L1_EXTRAS_DIR

ASSETS = {
    "boss_hive_guardian": {"kind": "sprite", "size": (280, 250)},
}

# Data-driven style, palette, lighting, camera, and geometry parameters.
STYLE = {
    "palette": {
        "void": (0.010, 0.014, 0.012, 1.0),
        "outline": (0.016, 0.022, 0.018, 1.0),
        "bone_light": (0.86, 0.80, 0.64, 1.0),
        "bone_mid": (0.64, 0.56, 0.42, 1.0),
        "bone_dark": (0.26, 0.22, 0.16, 1.0),
        "sinew_dark": (0.14, 0.025, 0.032, 1.0),
        "sinew_wet": (0.42, 0.075, 0.088, 1.0),
        "chrome_bright": (0.86, 0.90, 0.94, 1.0),
        "chrome_dark": (0.34, 0.38, 0.42, 1.0),
        "iron_dark": (0.12, 0.14, 0.15, 1.0),
        "copper_oxidised": (0.18, 0.52, 0.44, 1.0),
        "copper_bronze": (0.48, 0.28, 0.14, 1.0),
        "glow_green": (0.44, 0.96, 0.16, 1.0),
        "glow_amber": (0.98, 0.78, 0.12, 1.0),
        "glow_hot": (0.98, 0.98, 0.58, 1.0),
    },
    "neon_ref": copy.deepcopy(neon_style.STYLE),
    "render": {
        "engine": "BLENDER_EEVEE_NEXT",
        "samples": 8,
        "resolution_percentage": 100,
    },
    "shading": {
        "world_color": (0.014, 0.022, 0.018, 1.0),
        "world_strength": 0.45,
        "key_energy": 4.4,
        "key_color": (1.00, 0.95, 0.84),
        "fill_energy": 1.7,
        "fill_color": (0.38, 0.78, 0.62),
        "rim_energy": 2.6,
        "rim_color": (0.88, 0.98, 0.45),
        "chrome_point_energy": 135.0,
        "chrome_point_color": (0.92, 1.00, 0.86),
        "chrome_point_loc": (0.45, -4.0, 2.2),
    },
    "camera": {
        "distance": 18.0,
        "frame_width": 4.72,
        "margin": 1.06,
        "xcenter": 0.02,
        "zcenter": 0.0,
    },
    "outline": {
        "radius_px": 2,
    },
    "geometry": {
        # Rib x-positions along the central thoracic carapace
        "rib_xs": (-0.72, -0.34, 0.06, 0.44),
        # Dorsal and ventral steam vent stacks: (base_loc, dir_vec, radius, length)
        "steam_vents": (
            ((-1.10, 0.02, 0.86), (-0.78, 0.0, 0.62), 0.16, 0.74),
            ((-1.42, 0.04, 0.52), (-0.90, 0.0, 0.42), 0.14, 0.66),
            ((-1.10, 0.02, -0.86), (-0.78, 0.0, -0.62), 0.16, 0.74),
            ((-1.42, 0.04, -0.52), (-0.90, 0.0, -0.42), 0.14, 0.66),
        ),
        # Piston limb kinematics (symmetric +Z / -Z, reaching forward +X with clear negative space)
        "limb": {
            "shoulder": (-0.28, -0.04, 0.92),
            "elbow": (0.48, -0.08, 1.48),
            "wrist": (1.42, -0.06, 1.18),
            "claw_tip": (2.06, -0.04, 0.96),
            "sleeve_radius": 0.17,
            "rod_radius": 0.095,
            "forearm_radius": 0.14,
        },
    },
    "contact_sheet": {
        "size": (1152, 620),
        "margin": 44,
        "panel_gap": 32,
        "left_panel_width": 392,
    },
}


def level5_path():
    return os.path.join(LEVEL5_OUT, "boss_hive_guardian.png")


def extras_path():
    return os.path.join(LEVEL1_EXTRAS_OUT, "boss_hive_guardian.png")


def contact_path():
    return os.path.join(LEVEL5_OUT, "boss_l5m_contact.png")


def reset_biomech_scene():
    scene = boss_b29.reset_scene("blood")
    if scene.world:
        scene.world.use_nodes = True
        bg = scene.world.node_tree.nodes.get("Background")
        if bg:
            bg.inputs["Color"].default_value = STYLE["shading"]["world_color"]
            bg.inputs["Strength"].default_value = STYLE["shading"]["world_strength"]
    return scene


def build_materials():
    pal = STYLE["palette"]
    return {
        "bone": boss_b29._make_noisy_bsdf(
            "l5m_bone",
            pal["bone_mid"],
            pal["bone_light"],
            roughness=0.36,
            metallic=0.04,
            subsurface=0.05,
            noise_scale=5.5,
            bump_strength=0.22,
            coat_weight=0.20,
        ),
        "bone_dark": boss_b29._make_noisy_bsdf(
            "l5m_bone_dark",
            pal["bone_dark"],
            pal["bone_mid"],
            roughness=0.44,
            metallic=0.04,
            noise_scale=6.0,
            bump_strength=0.28,
            coat_weight=0.12,
        ),
        "sinew": boss_b29._make_noisy_bsdf(
            "l5m_sinew",
            pal["sinew_dark"],
            pal["sinew_wet"],
            roughness=0.14,
            metallic=0.0,
            subsurface=0.16,
            emission_color=pal["sinew_wet"],
            emission_strength=0.18,
            noise_scale=7.0,
            bump_strength=0.26,
            coat_weight=0.90,
        ),
        "chrome": boss_b29._make_noisy_bsdf(
            "l5m_chrome",
            pal["chrome_dark"],
            pal["chrome_bright"],
            roughness=0.14,
            metallic=0.92,
            noise_scale=9.0,
            bump_strength=0.06,
            coat_weight=0.75,
        ),
        "iron": boss_b29._make_noisy_bsdf(
            "l5m_iron",
            pal["iron_dark"],
            pal["chrome_dark"],
            roughness=0.34,
            metallic=0.78,
            noise_scale=8.0,
            bump_strength=0.18,
            coat_weight=0.25,
        ),
        "copper": boss_b29._make_noisy_bsdf(
            "l5m_copper",
            pal["copper_bronze"],
            pal["copper_oxidised"],
            roughness=0.38,
            metallic=0.62,
            noise_scale=5.0,
            bump_strength=0.28,
            coat_weight=0.20,
        ),
        "glow_green": boss_b29._make_emission("l5m_glow_green", pal["glow_green"], 3.6),
        "glow_amber": boss_b29._make_emission("l5m_glow_amber", pal["glow_amber"], 4.4),
        "glow_hot": boss_b29._make_emission("l5m_glow_hot", pal["glow_hot"], 6.2),
    }


def _cylinder(name, p0, p1, radius, material, vertices=18):
    v0 = Vector(p0)
    v1 = Vector(p1)
    delta = v1 - v0
    length = delta.length
    mid = (v0 + v1) * 0.5
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=vertices, radius=radius, depth=length, location=mid
    )
    obj = bpy.context.object
    obj.name = name
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = delta.normalized().to_track_quat("Z", "Y")
    obj.data.materials.append(material)
    boss_b29._smooth(obj)
    return obj


def _ring_collar(name, loc, direction, radius, thickness, material, vertices=18):
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=vertices, radius=radius, depth=thickness, location=loc
    )
    obj = bpy.context.object
    obj.name = name
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = Vector(direction).normalized().to_track_quat("Z", "Y")
    obj.data.materials.append(material)
    boss_b29._smooth(obj)
    return obj


def _build_piston_limb(side, tag, mats):
    """Build one articulated chrome-and-bone piston arm on upper (+Z) or lower (-Z)."""
    cfg = STYLE["geometry"]["limb"]
    sh = (cfg["shoulder"][0], cfg["shoulder"][1], side * cfg["shoulder"][2])
    el = (cfg["elbow"][0], cfg["elbow"][1], side * cfg["elbow"][2])
    wr = (cfg["wrist"][0], cfg["wrist"][1], side * cfg["wrist"][2])
    tip = (cfg["claw_tip"][0], cfg["claw_tip"][1], side * cfg["claw_tip"][2])

    # Oxidised copper shoulder socket anchored to the carapace
    boss_b29._blob(
        f"ShoulderSocket_{tag}",
        sh,
        (0.36, 0.30, 0.30),
        mats["copper"],
        10.0 + side * 2.0,
        0.05,
        3,
    )
    # Dark iron mounting collar ring
    upper_dir = (el[0] - sh[0], el[1] - sh[1], el[2] - sh[2])
    _ring_collar(
        f"ShoulderRing_{tag}",
        (sh[0] + upper_dir[0] * 0.20, sh[1], sh[2] + upper_dir[2] * 0.20),
        upper_dir,
        0.24,
        0.14,
        mats["iron"],
    )

    # Upper hydraulic cylinder (dark iron sleeve + gleaming chrome piston rod)
    mid_upper = (
        sh[0] + upper_dir[0] * 0.56,
        sh[1] + upper_dir[1] * 0.56,
        sh[2] + upper_dir[2] * 0.56,
    )
    _cylinder(f"UpperSleeve_{tag}", sh, mid_upper, cfg["sleeve_radius"], mats["iron"])
    _cylinder(f"UpperPistonRod_{tag}", mid_upper, el, cfg["rod_radius"], mats["chrome"])

    # Secondary parallel chrome actuator rod for strong mechanical piston read
    off_z = -side * 0.18
    p_a = (sh[0] + 0.16, sh[1] - 0.14, sh[2] + off_z)
    p_b = (el[0] - 0.04, el[1] - 0.14, el[2] + off_z)
    _cylinder(f"AuxPistonRod_{tag}", p_a, p_b, 0.055, mats["chrome"])

    # Heavy elbow hinge joint: oxidised copper drum + glowing green-amber pressure node
    boss_b29._blob(
        f"ElbowDrum_{tag}",
        el,
        (0.26, 0.28, 0.26),
        mats["copper"],
        20.0 + side * 2.0,
        0.03,
        3,
    )
    boss_b29._blob(
        f"ElbowGlow_{tag}",
        (el[0], el[1] - 0.24, el[2]),
        (0.11, 0.08, 0.11),
        mats["glow_amber"],
        22.0 + side,
        0.02,
        2,
    )
    boss_b29._blob(
        f"ElbowHot_{tag}",
        (el[0], el[1] - 0.29, el[2]),
        (0.055, 0.05, 0.055),
        mats["glow_hot"],
        23.0 + side,
        0.01,
        2,
    )

    # Forearm: ribbed bone armor sheath over chrome piston actuator
    fore_dir = (wr[0] - el[0], wr[1] - el[1], wr[2] - el[2])
    mid_fore = (
        el[0] + fore_dir[0] * 0.58,
        el[1] + fore_dir[1] * 0.58,
        el[2] + fore_dir[2] * 0.58,
    )
    _cylinder(f"ForearmChrome_{tag}", el, wr, cfg["rod_radius"], mats["chrome"])
    _cylinder(f"ForearmBoneSleeve_{tag}", el, mid_fore, cfg["forearm_radius"] * 1.15, mats["bone"])
    _ring_collar(
        f"WristCollar_{tag}",
        wr,
        fore_dir,
        0.20,
        0.16,
        mats["copper"],
    )

    # Forward bone-and-chrome guardian pincer/blade claw pointing +X
    claw_dir = (tip[0] - wr[0], tip[1] - wr[1], tip[2] - wr[2])
    boss_b29._spur(
        f"ClawMainBlade_{tag}",
        ((wr[0] + tip[0]) * 0.52, wr[1], (wr[2] + tip[2]) * 0.52),
        0.17,
        0.78,
        claw_dir,
        mats["bone"],
        vertices=14,
    )
    # Inner chrome striker spike on the claw
    boss_b29._spur(
        f"ClawInnerSpike_{tag}",
        (wr[0] + 0.30, wr[1] - 0.08, wr[2] - side * 0.22),
        0.095,
        0.52,
        (0.95, 0.0, -side * 0.42),
        mats["chrome"],
        vertices=12,
    )


def build_hive_guardian_geometry(mats):
    """Build the deterministic 3D silhouette for Hive Guardian (facing +X)."""
    geo = STYLE["geometry"]

    # 1. Central dark wet-sinew thoracic core mass
    boss_b29._blob(
        "ThoraxSinewMain",
        (-0.18, 0.12, 0.00),
        (1.18, 0.62, 0.92),
        mats["sinew"],
        1.0,
        0.10,
        3,
    )
    boss_b29._blob(
        "ThoraxSinewRear",
        (-1.02, 0.14, 0.00),
        (0.76, 0.52, 0.72),
        mats["sinew"],
        2.5,
        0.12,
        3,
    )
    boss_b29._blob(
        "ThoraxSinewFront",
        (0.68, 0.06, 0.00),
        (0.68, 0.50, 0.62),
        mats["sinew"],
        3.8,
        0.09,
        3,
    )

    # 2. Glowing green-amber central hive core visible inside the ribcage
    boss_b29._blob(
        "HiveCoreOuter",
        (0.04, -0.34, 0.00),
        (0.62, 0.24, 0.52),
        mats["glow_green"],
        5.0,
        0.06,
        3,
    )
    boss_b29._blob(
        "HiveCoreAmber",
        (0.10, -0.46, 0.00),
        (0.38, 0.16, 0.32),
        mats["glow_amber"],
        5.5,
        0.04,
        3,
    )
    boss_b29._blob(
        "HiveCoreHot",
        (0.14, -0.54, 0.00),
        (0.18, 0.10, 0.15),
        mats["glow_hot"],
        6.0,
        0.02,
        2,
    )

    # 3. Heavy ivory bone dorsal spine crest and ventral keel plate
    for side, tag in ((1.0, "Top"), (-1.0, "Bot")):
        boss_b29._blob(
            f"CarapacePlate_{tag}",
            (-0.24, -0.10, side * 0.76),
            (0.96, 0.44, 0.34),
            mats["bone"],
            12.0 + side * 3.0,
            0.07,
            3,
        )
        boss_b29._blob(
            f"CarapaceRearCap_{tag}",
            (-1.06, -0.06, side * 0.52),
            (0.56, 0.38, 0.34),
            mats["bone_dark"],
            15.0 + side * 2.0,
            0.08,
            3,
        )

    # 4. Four bold, widely spaced bone ribs arching across the glowing hive core
    for idx, rx in enumerate(geo["rib_xs"]):
        arch_z = 0.86 - abs(rx) * 0.22
        boss_b29._tube(
            f"ThoraxRib_{idx}",
            [
                (rx - 0.14, -0.36, arch_z),
                (rx + 0.12, -0.62, 0.00),
                (rx - 0.14, -0.36, -arch_z),
            ],
            0.082,
            mats["bone"],
            bevel_res=3,
        )

    # 5. Forward-facing (+X) armored bone skull/prow, cyclopean hive eye, and jaws
    boss_b29._blob(
        "SkullHelm",
        (1.06, -0.16, 0.00),
        (0.54, 0.44, 0.46),
        mats["bone"],
        30.0,
        0.06,
        3,
    )
    # Oxidised copper visor collar framing the forward eye
    _ring_collar(
        "VisorCollar",
        (1.26, -0.44, 0.02),
        (0.25, -1.0, 0.0),
        0.22,
        0.12,
        mats["copper"],
    )
    # Bright green-amber guardian optic eye
    boss_b29._blob(
        "GuardianEyeGreen",
        (1.28, -0.50, 0.02),
        (0.17, 0.09, 0.15),
        mats["glow_green"],
        31.0,
        0.02,
        2,
    )
    boss_b29._blob(
        "GuardianEyeHot",
        (1.32, -0.56, 0.02),
        (0.085, 0.06, 0.075),
        mats["glow_hot"],
        32.0,
        0.01,
        2,
    )
    # Forward armored mandible horns (+X)
    for side, tag in ((1.0, "Top"), (-1.0, "Bot")):
        boss_b29._spur(
            f"MandibleHorn_{tag}",
            (1.66, -0.10, side * 0.24),
            0.16,
            0.66,
            (1.0, 0.0, -side * 0.16),
            mats["bone"],
            vertices=14,
        )
        # Chrome cheek piston connecting thorax to skull jaw
        _cylinder(
            f"JawPiston_{tag}",
            (0.56, -0.44, side * 0.44),
            (1.14, -0.40, side * 0.28),
            0.055,
            mats["chrome"],
        )

    # 6. Articulated upper (+Z) and lower (-Z) chrome piston limbs
    for side, tag in ((1.0, "Top"), (-1.0, "Bot")):
        _build_piston_limb(side, tag, mats)

    # 7. Oxidised copper steam vents angled aft (-X, +/-Z) + rear manifold
    for idx, (loc, direction, rad, length) in enumerate(geo["steam_vents"]):
        v0 = Vector(loc)
        d = Vector(direction).normalized()
        v1 = v0 + d * length
        _cylinder(f"SteamVentPipe_{idx}", v0, v1, rad, mats["copper"])
        _ring_collar(
            f"SteamVentRim_{idx}",
            v1,
            d,
            rad * 1.24,
            0.11,
            mats["iron"],
        )
        # Glowing green-amber pressure slit at vent base
        boss_b29._blob(
            f"VentGlow_{idx}",
            (v0.x + 0.05, v0.y - rad * 0.95, v0.z),
            (0.09, 0.06, 0.09),
            mats["glow_green"],
            40.0 + idx,
            0.02,
            2,
        )

    # Rear (-X) oxidised copper reactor drum + bone tail spur for balanced silhouette
    boss_b29._blob(
        "RearCopperDrum",
        (-1.58, -0.02, 0.00),
        (0.42, 0.42, 0.48),
        mats["copper"],
        50.0,
        0.04,
        3,
    )
    boss_b29._blob(
        "RearAmberCore",
        (-1.62, -0.36, 0.00),
        (0.18, 0.12, 0.22),
        mats["glow_amber"],
        51.0,
        0.02,
        2,
    )
    boss_b29._spur(
        "RearBoneSpur",
        (-2.02, 0.00, 0.00),
        0.19,
        0.64,
        (-1.0, 0.0, 0.0),
        mats["bone_dark"],
        vertices=14,
    )
    # Two thick wet-sinew hoses linking the rear drum into the shoulder sockets
    for side, tag in ((1.0, "Top"), (-1.0, "Bot")):
        boss_b29._tube(
            f"RearSinewHose_{tag}",
            [
                (-1.54, -0.22, side * 0.26),
                (-1.02, -0.42, side * 0.68),
                (-0.42, -0.26, side * 0.88),
            ],
            0.072,
            mats["sinew"],
            bevel_res=3,
        )


def add_lights():
    sh = STYLE["shading"]

    def _sun(name, energy, col, rot):
        data = bpy.data.lights.new(name, "SUN")
        data.energy = energy
        data.color = col
        obj = bpy.data.objects.new(name, data)
        obj.rotation_euler = rot
        bpy.context.collection.objects.link(obj)

    # Upper-left key light per ASSET_CONTRACT.md, oxidised-teal fill, green-amber rim
    _sun("KeySun", sh["key_energy"], sh["key_color"], (math.radians(34), math.radians(-26), math.radians(-18)))
    _sun("FillSun", sh["fill_energy"], sh["fill_color"], (math.radians(-24), math.radians(34), math.radians(22)))
    _sun("RimSun", sh["rim_energy"], sh["rim_color"], (math.radians(64), math.radians(20), math.radians(142)))

    pdata = bpy.data.lights.new("ChromeGlint", "POINT")
    pdata.energy = sh["chrome_point_energy"]
    pdata.color = sh["chrome_point_color"]
    pobj = bpy.data.objects.new("ChromeGlint", pdata)
    pobj.location = sh["chrome_point_loc"]
    bpy.context.collection.objects.link(pobj)


def add_ortho_camera():
    cam_cfg = STYLE["camera"]
    scene = bpy.context.scene
    cam_data = bpy.data.cameras.new("side_camera")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = cam_cfg["frame_width"] * cam_cfg["margin"]
    cam_data.clip_start = 0.05
    cam_data.clip_end = 100.0
    cam = bpy.data.objects.new("side_camera", cam_data)
    bpy.context.collection.objects.link(cam)
    cam.location = (cam_cfg["xcenter"], -cam_cfg["distance"], cam_cfg["zcenter"])
    direction = Vector((cam_cfg["xcenter"], 0.0, cam_cfg["zcenter"])) - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam
    return cam


def configure_render(out_path):
    scene = bpy.context.scene
    w, h = ASSETS["boss_hive_guardian"]["size"]
    rcfg = STYLE["render"]
    scene.render.engine = rcfg["engine"]
    if hasattr(scene, "eevee") and hasattr(scene.eevee, "taa_render_samples"):
        scene.eevee.taa_render_samples = rcfg["samples"]
    scene.render.resolution_x = w
    scene.render.resolution_y = h
    scene.render.resolution_percentage = rcfg["resolution_percentage"]
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    scene.render.film_transparent = True
    scene.render.filepath = out_path
    scene.use_nodes = False
    try:
        scene.view_settings.view_transform = "AgX"
        scene.view_settings.look = "AgX - Medium High Contrast"
        scene.view_settings.exposure = 0.18
    except (TypeError, ValueError):
        pass


def apply_biomech_outline(path):
    """Composite a crisp 2-px dark outline around the rendered silhouette."""
    arr = extras_build.image_array(path)
    radius = STYLE["outline"]["radius_px"]
    alpha = arr[..., 3]
    solid = np.clip((alpha - 0.10) / 0.45, 0.0, 1.0)
    dilated = boss_b29._dilate_mask(solid, radius)

    out_col = np.array(STYLE["palette"]["outline"][:3], dtype=np.float32)
    fg_a = arr[..., 3:4]
    bg_a = dilated[..., None]
    combined_a = np.clip(fg_a + bg_a * (1.0 - fg_a), 0.0, 1.0)
    safe_a = np.where(combined_a > 1e-5, combined_a, 1.0)

    out = arr.copy()
    out[..., :3] = (
        arr[..., :3] * fg_a + out_col[None, None, :] * bg_a * (1.0 - fg_a)
    ) / safe_a
    out[..., 3:4] = combined_a
    extras_build.write_image(path, out)


def render_biomech_sprite(out_path):
    reset_biomech_scene()
    mats = build_materials()
    build_hive_guardian_geometry(mats)
    add_lights()
    add_ortho_camera()
    configure_render(out_path)
    print(f"[level5-l5m] rendering biomech -> {out_path}", flush=True)
    bpy.ops.render.render(write_still=True)
    apply_biomech_outline(out_path)


def build_contact_sheet():
    """Assemble contact sheet showing boss_hive_guardian at 1x (280x250) and 2x (560x500)."""
    cfg = STYLE["contact_sheet"]
    width, height = cfg["size"]
    margin = cfg["margin"]
    gap = cfg["panel_gap"]
    left_w = cfg["left_panel_width"]

    canvas = np.zeros((height, width, 4), dtype=np.float32)

    # Deep biomechanical oxidised-slate vertical gradient backdrop
    t = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    bg_bot = np.array((0.014, 0.024, 0.022), dtype=np.float32)
    bg_top = np.array((0.036, 0.068, 0.056), dtype=np.float32)
    canvas[..., :3] = bg_bot * (1.0 - t) + bg_top * t
    canvas[..., 3] = 1.0

    # Subtle grid lines
    for y in range(44, height - 32, 64):
        canvas[y : y + 1, :, :3] += np.array((0.020, 0.048, 0.038), dtype=np.float32)

    left_x0 = margin
    left_x1 = margin + left_w
    right_x0 = left_x1 + gap
    right_x1 = width - margin
    panel_y0 = 44
    panel_y1 = height - 44

    extras_build.draw_rect(canvas, left_x0, panel_y0, left_x1, panel_y1, (0.0, 0.0, 0.0, 0.32))
    extras_build.draw_rect(canvas, right_x0, panel_y0, right_x1, panel_y1, (0.0, 0.0, 0.0, 0.32))

    sprite_1x = extras_build.image_array(level5_path())
    h1, w1, _ = sprite_1x.shape
    sprite_2x = extras_build.resize_nearest(sprite_1x, w1 * 2, h1 * 2)
    h2, w2, _ = sprite_2x.shape

    x1 = left_x0 + (left_w - w1) // 2
    y1 = panel_y0 + ((panel_y1 - panel_y0) - h1) // 2
    x2 = right_x0 + ((right_x1 - right_x0) - w2) // 2
    y2 = panel_y0 + ((panel_y1 - panel_y0) - h2) // 2

    extras_build.composite(canvas, sprite_1x, x1, y1)
    extras_build.composite(canvas, sprite_2x, x2, y2)

    # Oxidised copper top trim and green-amber bottom trim on both panels
    copper_bar = np.array((0.24, 0.66, 0.56), dtype=np.float32)
    glow_bar = np.array((0.78, 0.90, 0.16), dtype=np.float32)
    canvas[panel_y0 - 2 : panel_y0, left_x0:left_x1, :3] = copper_bar
    canvas[panel_y1 : panel_y1 + 2, left_x0:left_x1, :3] = glow_bar
    canvas[panel_y0 - 2 : panel_y0, right_x0:right_x1, :3] = copper_bar
    canvas[panel_y1 : panel_y1 + 2, right_x0:right_x1, :3] = glow_bar

    extras_build.write_image(contact_path(), canvas)
    print(f"[level5-l5m] wrote contact sheet -> {contact_path()}", flush=True)


def main():
    t0 = time.monotonic()
    os.makedirs(LEVEL5_OUT, exist_ok=True)
    os.makedirs(LEVEL1_EXTRAS_OUT, exist_ok=True)
    out_l5 = level5_path()
    out_l1 = extras_path()
    render_biomech_sprite(out_l5)
    shutil.copy2(out_l5, out_l1)
    print(f"[level5-l5m] copied identical sprite -> {out_l1}", flush=True)
    build_contact_sheet()
    elapsed = time.monotonic() - t0
    print(f"[level5-l5m] complete in {elapsed:.2f}s", flush=True)


if __name__ == "__main__":
    main()
