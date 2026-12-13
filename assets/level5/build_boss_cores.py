"""Procedural Level 5 'Hive Forge' boss weak-point CORE sprites (ART-BOS-L5CORE).

Builds:
  - assets/level5/boss_hive_guardian_core.png (318x53, RGBA 8-bit, 6 frames of 53x53):
      Glowing weak-point core drawn over Hive Guardian's eye: ribbed ivory bone
      and gleaming chrome socket with oxidised copper retaining claws framing a
      blazing green-amber plasma eye that pulses smoothly across 6 frames.
  - assets/level5/boss_forge_core_core.png (318x53, RGBA 8-bit, 6 frames of 53x53):
      Glowing weak-point core drawn over Forge Core's furnace eye: heavy chrome
      piston-clamps, aged bone pressure arcs, and oxidised copper housing around
      an incandescent green-amber molten plasma core pulsing across 6 frames.
  - assets/level1/extras/boss_hive_guardian_core.png (318x53, identical copy)
  - assets/level1/extras/boss_forge_core_core.png (318x53, identical copy)
  - assets/level5/boss_cores_contact.png (1248x720, RGBA 8-bit):
      Contact sheet showing all 6 frames of each core at 1x and 3x composited
      over a crop of the matching Level 5 boss sprite.

Imports shared helpers from `assets/level1/_shared/neon_style.py`,
`assets/level1/extras/build.py`, and `assets/level3/build_boss_b29.py`
without modifying them.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level5/build_boss_cores.py
"""
import copy
import math
import os
import shutil
import sys
import tempfile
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

SEED = 5601
AREA = "level5_boss_cores"

LEVEL5_OUT = os.environ.get("LEVEL5_OUT") or SCRIPT_DIR
LEVEL1_EXTRAS_OUT = os.environ.get("LEVEL1_EXTRAS_OUT") or L1_EXTRAS_DIR

FRAME_SIZE = 53
FRAME_COUNT = 6
STRIP_SIZE = (FRAME_SIZE * FRAME_COUNT, FRAME_SIZE)

ASSETS = {
    "boss_hive_guardian_core": {
        "kind": "strip",
        "frames": FRAME_COUNT,
        "frame_size": (FRAME_SIZE, FRAME_SIZE),
        "size": STRIP_SIZE,
        "boss_png": "boss_hive_guardian.png",
        "boss_eye_offset": (0.0, 0.0),
    },
    "boss_forge_core_core": {
        "kind": "strip",
        "frames": FRAME_COUNT,
        "frame_size": (FRAME_SIZE, FRAME_SIZE),
        "size": STRIP_SIZE,
        "boss_png": "boss_forge_core.png",
        "boss_eye_offset": (0.0, 0.0),
    },
}

# Data-driven style, palette, lighting, camera, pulse, and contact-sheet config.
STYLE = {
    "palette": {
        "void": (0.010, 0.014, 0.012, 1.0),
        "outline": (0.016, 0.020, 0.018, 1.0),
        "bone_light": (0.88, 0.82, 0.66, 1.0),
        "bone_mid": (0.64, 0.56, 0.42, 1.0),
        "bone_dark": (0.28, 0.24, 0.18, 1.0),
        "chrome_bright": (0.90, 0.94, 0.98, 1.0),
        "chrome_dark": (0.36, 0.40, 0.46, 1.0),
        "iron_dark": (0.10, 0.12, 0.13, 1.0),
        "copper_oxidised": (0.18, 0.54, 0.45, 1.0),
        "copper_bronze": (0.54, 0.28, 0.13, 1.0),
        "plasma_green": (0.36, 1.00, 0.18, 1.0),
        "plasma_chartreuse": (0.78, 1.00, 0.16, 1.0),
        "plasma_amber": (1.00, 0.72, 0.08, 1.0),
        "plasma_hot": (1.00, 0.99, 0.76, 1.0),
    },
    "neon_ref": copy.deepcopy(neon_style.STYLE),
    "render": {
        "engine": "BLENDER_EEVEE_NEXT",
        "samples": 8,
        "resolution_percentage": 100,
    },
    "shading": {
        "world_color": (0.014, 0.020, 0.016, 1.0),
        "world_strength": 0.40,
        "key_energy": 4.6,
        "key_color": (1.00, 0.95, 0.86),
        "fill_energy": 1.9,
        "fill_color": (0.42, 0.88, 0.62),
        "rim_energy": 2.8,
        "rim_color": (0.94, 1.00, 0.48),
        "chrome_point_energy": 140.0,
        "chrome_point_color": (0.94, 1.00, 0.90),
        "chrome_point_loc": (0.40, -4.0, 2.0),
    },
    "camera": {
        "distance": 18.0,
        "ortho_scale": 2.75,
        "xcenter": 0.0,
        "zcenter": 0.0,
    },
    "outline": {
        "radius_px": 1,
    },
    "pulse": {
        # Base and peak emission strengths so the core is the brightest thing on screen.
        "green_strength_min": 5.5,
        "green_strength_max": 12.0,
        "amber_strength_min": 8.0,
        "amber_strength_max": 18.0,
        "hot_strength_min": 14.0,
        "hot_strength_max": 30.0,
        # Controlled additive plasma glow halo kept strictly inside the 53x53 frame.
        "halo_max_radius_px": 22.5,
        "halo_inner_sigma_px": 9.5,
        "halo_outer_sigma_px": 14.5,
        "halo_min_gain": 0.22,
        "halo_max_gain": 0.56,
    },
    "contact_sheet": {
        "size": (1248, 720),
        "margin_x": 36,
        "margin_y": 24,
        "section_gap": 24,
        "tile_gap": 14,
        "crop_1x_size": 75,
        "crop_3x_src_size": 60,
        "crop_3x_scale": 3,
    },
}


def level5_path(name):
    return os.path.join(LEVEL5_OUT, f"{name}.png")


def extras_path(name):
    return os.path.join(LEVEL1_EXTRAS_OUT, f"{name}.png")


def contact_path():
    return os.path.join(LEVEL5_OUT, "boss_cores_contact.png")


def pulse_factor(frame_idx):
    """Smooth periodic cosine pulse in [0.0, 1.0] across the 6-frame loop."""
    angle = 2.0 * math.pi * float(frame_idx) / float(FRAME_COUNT)
    return 0.5 - 0.5 * math.cos(angle)


def reset_scene():
    scene = bpy.context.scene
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for blocks in (
        bpy.data.meshes,
        bpy.data.curves,
        bpy.data.cameras,
        bpy.data.lights,
        bpy.data.materials,
    ):
        for block in list(blocks):
            blocks.remove(block)
    scene.camera = None

    if scene.world is None:
        scene.world = bpy.data.worlds.new("CoreWorld")
    scene.world.use_nodes = True
    nodes = scene.world.node_tree.nodes
    nodes.clear()
    out = nodes.new("ShaderNodeOutputWorld")
    bg = nodes.new("ShaderNodeBackground")
    bg.inputs["Color"].default_value = STYLE["shading"]["world_color"]
    bg.inputs["Strength"].default_value = STYLE["shading"]["world_strength"]
    scene.world.node_tree.links.new(bg.outputs["Background"], out.inputs["Surface"])
    return scene


def build_materials(pulse_t):
    """Create chrome, bone, copper, iron, and pulsing green-amber plasma materials."""
    pal = STYLE["palette"]
    pcfg = STYLE["pulse"]

    green_s = pcfg["green_strength_min"] + (
        pcfg["green_strength_max"] - pcfg["green_strength_min"]
    ) * pulse_t
    amber_s = pcfg["amber_strength_min"] + (
        pcfg["amber_strength_max"] - pcfg["amber_strength_min"]
    ) * pulse_t
    hot_s = pcfg["hot_strength_min"] + (
        pcfg["hot_strength_max"] - pcfg["hot_strength_min"]
    ) * pulse_t

    return {
        "bone": boss_b29._make_noisy_bsdf(
            "CoreBone",
            pal["bone_light"],
            pal["bone_mid"],
            roughness=0.46,
            metallic=0.05,
            noise_scale=9.0,
            bump_strength=0.18,
        ),
        "bone_dark": boss_b29._make_noisy_bsdf(
            "CoreBoneDark",
            pal["bone_mid"],
            pal["bone_dark"],
            roughness=0.55,
            metallic=0.08,
            noise_scale=8.0,
            bump_strength=0.22,
        ),
        "chrome": boss_b29._make_noisy_bsdf(
            "CoreChrome",
            pal["chrome_bright"],
            pal["chrome_dark"],
            roughness=0.14,
            metallic=0.96,
            noise_scale=12.0,
            bump_strength=0.05,
            coat_weight=0.65,
        ),
        "iron": boss_b29._make_noisy_bsdf(
            "CoreIron",
            pal["iron_dark"],
            pal["outline"],
            roughness=0.42,
            metallic=0.82,
            noise_scale=10.0,
            bump_strength=0.14,
        ),
        "copper": boss_b29._make_noisy_bsdf(
            "CoreCopper",
            pal["copper_oxidised"],
            pal["copper_bronze"],
            roughness=0.36,
            metallic=0.72,
            noise_scale=9.5,
            bump_strength=0.16,
        ),
        "plasma_green": boss_b29._make_emission(
            "CorePlasmaGreen", pal["plasma_green"], green_s
        ),
        "plasma_chartreuse": boss_b29._make_emission(
            "CorePlasmaChartreuse", pal["plasma_chartreuse"], green_s * 1.15
        ),
        "plasma_amber": boss_b29._make_emission(
            "CorePlasmaAmber", pal["plasma_amber"], amber_s
        ),
        "plasma_hot": boss_b29._make_emission(
            "CorePlasmaHot", pal["plasma_hot"], hot_s
        ),
    }


def _add_ring_tube(name, rx, rz, y_pos, tube_r, mat, segs=36, rot_offset=0.0):
    pts = []
    for i in range(segs):
        a = rot_offset + 2.0 * math.pi * float(i) / float(segs)
        pts.append((math.cos(a) * rx, y_pos, math.sin(a) * rz))
    return boss_b29._tube(name, pts, tube_r, mat, cyclic=True, bevel_res=3)


def _add_arc_tube(name, rx, rz, y_pos, a0, a1, tube_r, mat, segs=12):
    pts = []
    for i in range(segs + 1):
        a = a0 + (a1 - a0) * float(i) / float(segs)
        pts.append((math.cos(a) * rx, y_pos, math.sin(a) * rz))
    return boss_b29._tube(name, pts, tube_r, mat, cyclic=False, bevel_res=3)


def _add_cylinder_between(name, p0, p1, radius, mat, vertices=12):
    v0 = Vector(p0)
    v1 = Vector(p1)
    delta = v1 - v0
    length = delta.length
    if length < 1e-5:
        return None
    mid = (v0 + v1) * 0.5
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=vertices, radius=radius, depth=length, location=mid
    )
    obj = bpy.context.object
    obj.name = name
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = Vector((0.0, 0.0, 1.0)).rotation_difference(
        delta.normalized()
    )
    obj.data.materials.append(mat)
    boss_b29._smooth(obj)
    return obj


def build_hive_guardian_core_geometry(mats, frame_idx, pulse_t):
    """Build Hive Guardian's chrome-and-bone eye socket + pulsing green-amber plasma."""
    spin = 2.0 * math.pi * float(frame_idx) / float(FRAME_COUNT)
    ex = 1.05
    ez = 0.96

    # 1. Dark recessed iron socket housing
    boss_b29._blob(
        "HiveSocketBack",
        (0.0, 0.16, 0.0),
        (0.92 * ex, 0.22, 0.90 * ez),
        mats["iron"],
        1.0,
        wobble=0.04,
        subdivisions=3,
    )

    # 2. Ribbed ivory-bone outer orbital collar (6 curved bone segments)
    for i in range(6):
        a_mid = math.radians(i * 60.0 + 30.0)
        a0 = a_mid - math.radians(21.0)
        a1 = a_mid + math.radians(21.0)
        _add_arc_tube(
            f"HiveBoneCollar_{i}",
            0.88 * ex,
            0.88 * ez,
            -0.02,
            a0,
            a1,
            0.13,
            mats["bone"],
            segs=8,
        )

    # 3. Gleaming chrome inner eye bezel ring
    _add_ring_tube(
        "HiveChromeBezel",
        0.71 * ex,
        0.71 * ez,
        -0.09,
        0.095,
        mats["chrome"],
        segs=36,
    )

    # 4. Forward-facing (+X) chrome brow crest & rear (+-X) bone anchors
    _add_arc_tube(
        "HiveChromeBrow",
        0.96 * ex,
        0.94 * ez,
        -0.10,
        math.radians(-42.0),
        math.radians(42.0),
        0.075,
        mats["chrome"],
        segs=10,
    )

    # 5. Four diagonal oxidised-copper & chrome retaining claws gripping the plasma orb
    claw_angles = (38.0, 142.0, -38.0, -142.0)
    retract = 0.04 * pulse_t
    for idx, deg in enumerate(claw_angles):
        rad = math.radians(deg)
        ca, sa = math.cos(rad), math.sin(rad)
        outer_p = (ca * (0.98 + retract) * ex, -0.08, sa * (0.98 + retract) * ez)
        mid_p = (ca * (0.76 + retract) * ex, -0.16, sa * (0.76 + retract) * ez)
        tip_p = (ca * (0.58 + retract) * ex, -0.22, sa * (0.58 + retract) * ez)
        _add_cylinder_between(
            f"HiveClawBase_{idx}", outer_p, mid_p, 0.085, mats["copper"], vertices=10
        )
        _add_cylinder_between(
            f"HiveClawTip_{idx}", mid_p, tip_p, 0.055, mats["chrome"], vertices=10
        )

    # 6. Layered pulsing green-amber plasma eye (brightest element on screen)
    r_green = 0.56 + 0.065 * pulse_t
    r_amber = 0.40 + 0.065 * pulse_t
    r_hot = 0.21 + 0.085 * pulse_t

    boss_b29._blob(
        "HivePlasmaGreen",
        (0.01, -0.18, 0.0),
        (r_green * ex, 0.16, r_green * ez),
        mats["plasma_green"],
        10.0,
        wobble=0.03,
        subdivisions=3,
    )
    boss_b29._blob(
        "HivePlasmaAmber",
        (0.02, -0.26, 0.0),
        (r_amber * ex, 0.14, r_amber * ez),
        mats["plasma_amber"],
        14.0,
        wobble=0.02,
        subdivisions=3,
    )

    # Rotating chartreuse plasma iris arcs (continuous 6-frame shimmer)
    for k in range(3):
        a0 = spin + k * (2.0 * math.pi / 3.0)
        a1 = a0 + math.radians(68.0)
        _add_arc_tube(
            f"HivePlasmaArc_{k}",
            (0.47 + 0.05 * pulse_t) * ex,
            (0.47 + 0.05 * pulse_t) * ez,
            -0.29,
            a0,
            a1,
            0.042 + 0.015 * pulse_t,
            mats["plasma_chartreuse"],
            segs=8,
        )

    # Incandescent yellow-white hot pupil (shifted slightly +X to look forward)
    boss_b29._blob(
        "HivePlasmaHot",
        (0.04, -0.34, 0.0),
        (r_hot * 1.08, 0.12, r_hot * 0.94),
        mats["plasma_hot"],
        18.0,
        wobble=0.0,
        subdivisions=3,
    )


def build_forge_core_core_geometry(mats, frame_idx, pulse_t):
    """Build Forge Core's heavy chrome-and-bone furnace aperture + pulsing plasma core."""
    spin = 2.0 * math.pi * float(frame_idx) / float(FRAME_COUNT)

    # 1. Heavy dark-iron hexagonal furnace collar
    _add_ring_tube(
        "ForgeIronHousing",
        0.92,
        0.92,
        0.10,
        0.16,
        mats["iron"],
        segs=12,
        rot_offset=math.radians(15.0),
    )

    # 2. Oxidised copper inner furnace flange
    _add_ring_tube(
        "ForgeCopperFlange",
        0.79,
        0.79,
        -0.02,
        0.11,
        mats["copper"],
        segs=24,
    )

    # 3. Aged ivory-bone pressure ribs cradling top & bottom arcs
    for side in (1.0, -1.0):
        a0 = math.radians(48.0 * side)
        a1 = math.radians(132.0 * side)
        _add_arc_tube(
            f"ForgeBoneArch_{'top' if side > 0 else 'bot'}",
            0.94,
            0.94,
            -0.06,
            min(a0, a1),
            max(a0, a1),
            0.125,
            mats["bone"],
            segs=10,
        )

    # 4. Gleaming chrome inner aperture ring
    _add_ring_tube(
        "ForgeChromeRing",
        0.69,
        0.69,
        -0.11,
        0.085,
        mats["chrome"],
        segs=32,
    )

    # 5. Six radial chrome hydraulic piston-clamps that retract slightly on pulse peak
    retract = 0.055 * pulse_t
    for i in range(6):
        rad = math.radians(i * 60.0)
        ca, sa = math.cos(rad), math.sin(rad)
        p_out = (ca * (1.02 + retract), -0.06, sa * (1.02 + retract))
        p_mid = (ca * (0.78 + retract), -0.14, sa * (0.78 + retract))
        p_in = (ca * (0.61 + retract), -0.20, sa * (0.61 + retract))
        _add_cylinder_between(
            f"ForgePistonSleeve_{i}", p_out, p_mid, 0.095, mats["bone_dark"], vertices=10
        )
        _add_cylinder_between(
            f"ForgePistonRod_{i}", p_mid, p_in, 0.065, mats["chrome"], vertices=10
        )

    # 6. Layered pulsing molten green-amber furnace core (brightest element on screen)
    r_green = 0.58 + 0.065 * pulse_t
    r_amber = 0.43 + 0.070 * pulse_t
    r_hot = 0.23 + 0.090 * pulse_t

    boss_b29._blob(
        "ForgePlasmaGreen",
        (0.0, -0.18, 0.0),
        (r_green, 0.16, r_green),
        mats["plasma_green"],
        22.0,
        wobble=0.02,
        subdivisions=3,
    )
    boss_b29._blob(
        "ForgePlasmaAmber",
        (0.0, -0.26, 0.0),
        (r_amber, 0.14, r_amber),
        mats["plasma_amber"],
        26.0,
        wobble=0.02,
        subdivisions=3,
    )

    # Rotating 6-lobe chartreuse energy spokes around the furnace iris
    for k in range(6):
        rad = spin + k * (math.pi / 3.0)
        ca, sa = math.cos(rad), math.sin(rad)
        p0 = (ca * (0.28 + 0.04 * pulse_t), -0.30, sa * (0.28 + 0.04 * pulse_t))
        p1 = (ca * (0.50 + 0.06 * pulse_t), -0.29, sa * (0.50 + 0.06 * pulse_t))
        _add_cylinder_between(
            f"ForgeEnergySpoke_{k}",
            p0,
            p1,
            0.036 + 0.014 * pulse_t,
            mats["plasma_chartreuse"],
            vertices=8,
        )

    # Blazing white-gold incandescent center
    boss_b29._blob(
        "ForgePlasmaHot",
        (0.02, -0.35, 0.0),
        (r_hot, 0.12, r_hot),
        mats["plasma_hot"],
        30.0,
        wobble=0.0,
        subdivisions=3,
    )


BUILDERS = {
    "boss_hive_guardian_core": build_hive_guardian_core_geometry,
    "boss_forge_core_core": build_forge_core_core_geometry,
}


def add_lights():
    sc = STYLE["shading"]

    def _sun(name, rot_deg, energy, color):
        data = bpy.data.lights.new(name, type="SUN")
        data.energy = energy
        data.color = color
        obj = bpy.data.objects.new(name, data)
        bpy.context.collection.objects.link(obj)
        obj.rotation_euler = tuple(math.radians(v) for v in rot_deg)

    _sun("KeySun", (52.0, 14.0, -28.0), sc["key_energy"], sc["key_color"])
    _sun("FillSun", (74.0, -24.0, 145.0), sc["fill_energy"], sc["fill_color"])
    _sun("RimSun", (125.0, 10.0, 32.0), sc["rim_energy"], sc["rim_color"])

    pt_data = bpy.data.lights.new("ChromeSpecPoint", type="POINT")
    pt_data.energy = sc["chrome_point_energy"]
    pt_data.color = sc["chrome_point_color"]
    pt_data.shadow_soft_size = 0.65
    pt_obj = bpy.data.objects.new("ChromeSpecPoint", pt_data)
    bpy.context.collection.objects.link(pt_obj)
    pt_obj.location = sc["chrome_point_loc"]


def add_ortho_camera():
    cam_cfg = STYLE["camera"]
    cam_data = bpy.data.cameras.new("CoreCam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = cam_cfg["ortho_scale"]
    cam_data.clip_start = 0.1
    cam_data.clip_end = 100.0

    cam_obj = bpy.data.objects.new("CoreCam", cam_data)
    bpy.context.collection.objects.link(cam_obj)
    cam_obj.location = (cam_cfg["xcenter"], -cam_cfg["distance"], cam_cfg["zcenter"])
    cam_obj.rotation_euler = (math.pi * 0.5, 0.0, 0.0)
    bpy.context.scene.camera = cam_obj
    return cam_obj


def configure_render(out_path):
    scene = bpy.context.scene
    rcfg = STYLE["render"]
    scene.render.engine = rcfg["engine"]
    if hasattr(scene, "eevee") and hasattr(scene.eevee, "taa_render_samples"):
        scene.eevee.taa_render_samples = rcfg["samples"]
    scene.render.resolution_x = FRAME_SIZE
    scene.render.resolution_y = FRAME_SIZE
    scene.render.resolution_percentage = rcfg["resolution_percentage"]
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    scene.render.film_transparent = True
    scene.render.filepath = out_path
    scene.use_nodes = False
    try:
        scene.view_settings.view_transform = "Standard"
        scene.view_settings.look = "Medium High Contrast"
        scene.view_settings.exposure = 0.35
    except (TypeError, ValueError):
        pass


def polish_core_frame(arr, pulse_t):
    """Apply crisp 1-px dark socket outline and bounded green-amber plasma glow."""
    h, w, _ = arr.shape
    radius = STYLE["outline"]["radius_px"]

    # 1. 1-px dark outline around the chrome-and-bone socket silhouette
    alpha = arr[..., 3]
    solid = np.clip((alpha - 0.15) / 0.45, 0.0, 1.0)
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

    # 2. Bounded radial green-amber plasma bloom halo (strictly zero at corners/edges)
    pcfg = STYLE["pulse"]
    cy = (h - 1) * 0.5
    cx = (w - 1) * 0.5
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    dist = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2)

    max_r = pcfg["halo_max_radius_px"]
    # Smooth window that hits exact 0.0 at dist >= max_r so corners stay alpha == 0
    window = np.clip(1.0 - (dist / max_r) ** 2, 0.0, 1.0) ** 2
    inner_glow = np.exp(-0.5 * (dist / pcfg["halo_inner_sigma_px"]) ** 2) * window
    outer_glow = np.exp(-0.5 * (dist / pcfg["halo_outer_sigma_px"]) ** 2) * window

    gain = pcfg["halo_min_gain"] + (pcfg["halo_max_gain"] - pcfg["halo_min_gain"]) * pulse_t
    amber_rgb = np.array((1.00, 0.86, 0.28), dtype=np.float32)
    green_rgb = np.array((0.46, 1.00, 0.22), dtype=np.float32)

    glow_rgb = (
        inner_glow[..., None] * amber_rgb * (0.95 * gain)
        + outer_glow[..., None] * green_rgb * (0.75 * gain)
    )
    glow_a = np.clip((inner_glow * 0.55 + outer_glow * 0.45) * gain, 0.0, 0.85)

    # Screen/additive blend on RGB inside existing subject, soft halo alpha outside
    new_a = np.clip(out[..., 3] + glow_a * (1.0 - out[..., 3]), 0.0, 1.0)
    # Keep pixels strictly zero where both subject and halo are zero
    out[..., :3] = np.clip(out[..., :3] + glow_rgb, 0.0, 1.0)
    out[..., 3] = new_a
    out[out[..., 3] < 1e-4, :] = 0.0
    return out


def render_core_strip(name):
    """Render all 6 pulse frames and assemble the horizontal 318x53 RGBA strip."""
    builder = BUILDERS[name]
    frames = []
    with tempfile.TemporaryDirectory(prefix=f"{name}_") as tmp_dir:
        for frame_idx in range(FRAME_COUNT):
            pt = pulse_factor(frame_idx)
            frame_path = os.path.join(tmp_dir, f"frame_{frame_idx:02d}.png")
            reset_scene()
            mats = build_materials(pt)
            builder(mats, frame_idx, pt)
            add_lights()
            add_ortho_camera()
            configure_render(frame_path)
            bpy.ops.render.render(write_still=True)
            arr = extras_build.image_array(frame_path)
            arr = polish_core_frame(arr, pt)
            frames.append(arr)
            print(
                f"[level5-cores] {name} frame {frame_idx + 1}/{FRAME_COUNT} (pulse={pt:.2f})",
                flush=True,
            )

    strip = np.concatenate(frames, axis=1)
    out_l5 = level5_path(name)
    out_l1 = extras_path(name)
    extras_build.write_image(out_l5, strip)
    shutil.copy2(out_l5, out_l1)
    print(f"[level5-cores] wrote {out_l5} and copied -> {out_l1}", flush=True)
    return strip


def _crop_boss_eye(boss_arr, crop_size, eye_offset=(0.0, 0.0)):
    """Extract a square crop centered on the boss's eye (in bottom-up image coords)."""
    bh, bw, _ = boss_arr.shape
    cx = int(round(bw * 0.5 + eye_offset[0]))
    cy = int(round(bh * 0.5 + eye_offset[1]))
    half = crop_size // 2
    x0 = max(0, min(bw - crop_size, cx - half))
    y0 = max(0, min(bh - crop_size, cy - half))
    return boss_arr[y0 : y0 + crop_size, x0 : x0 + crop_size].copy()


def build_contact_sheet(strips):
    """Assemble contact sheet showing all 6 frames at 1x and 3x over each boss eye crop."""
    cfg = STYLE["contact_sheet"]
    width, height = cfg["size"]
    margin_x = cfg["margin_x"]
    margin_y = cfg["margin_y"]
    tile_gap = cfg["tile_gap"]
    crop_1x_sz = cfg["crop_1x_size"]
    crop_3x_src = cfg["crop_3x_src_size"]
    scale_3x = cfg["crop_3x_scale"]
    tile_3x_sz = crop_3x_src * scale_3x  # 180x180

    canvas = np.zeros((height, width, 4), dtype=np.float32)

    # Dark oxidised-foundry vertical gradient backdrop
    t = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    bg_bot = np.array((0.016, 0.022, 0.020), dtype=np.float32)
    bg_top = np.array((0.036, 0.056, 0.048), dtype=np.float32)
    canvas[..., :3] = bg_bot * (1.0 - t) + bg_top * t
    canvas[..., 3] = 1.0

    # Subtle foundry grid lines
    for y in range(24, height - 24, 48):
        canvas[y : y + 1, :, :3] += np.array((0.016, 0.034, 0.026), dtype=np.float32)

    # Two sections: top = boss_hive_guardian_core, bottom = boss_forge_core_core
    # (Remember Blender/numpy arrays are bottom-up: y=0 is bottom, y=height is top.)
    section_h = (height - 2 * margin_y - cfg["section_gap"]) // 2
    sections = (
        ("boss_forge_core_core", margin_y),
        ("boss_hive_guardian_core", margin_y + section_h + cfg["section_gap"]),
    )

    copper_bar = np.array(STYLE["palette"]["copper_oxidised"][:3], dtype=np.float32)
    glow_bar = np.array(STYLE["palette"]["plasma_chartreuse"][:3], dtype=np.float32)

    for name, sec_y0 in sections:
        sec_y1 = sec_y0 + section_h
        panel_x0 = margin_x
        panel_x1 = width - margin_x
        extras_build.draw_rect(
            canvas, panel_x0, sec_y0, panel_x1, sec_y1, (0.0, 0.0, 0.0, 0.34)
        )
        canvas[sec_y1 - 2 : sec_y1, panel_x0:panel_x1, :3] = copper_bar
        canvas[sec_y0 : sec_y0 + 2, panel_x0:panel_x1, :3] = glow_bar

        meta = ASSETS[name]
        boss_path = os.path.join(SCRIPT_DIR, meta["boss_png"])
        boss_arr = extras_build.image_array(boss_path)
        crop_1x = _crop_boss_eye(boss_arr, crop_1x_sz, meta["boss_eye_offset"])
        crop_3x_base = _crop_boss_eye(boss_arr, crop_3x_src, meta["boss_eye_offset"])
        crop_3x = extras_build.resize_nearest(crop_3x_base, tile_3x_sz, tile_3x_sz)

        strip = strips[name]
        row_3x_w = FRAME_COUNT * tile_3x_sz + (FRAME_COUNT - 1) * tile_gap
        start_x_3x = panel_x0 + ((panel_x1 - panel_x0) - row_3x_w) // 2

        row_1x_w = FRAME_COUNT * crop_1x_sz + (FRAME_COUNT - 1) * tile_gap
        start_x_1x = panel_x0 + ((panel_x1 - panel_x0) - row_1x_w) // 2

        # Upper row inside section: 1x frames over boss eye crop
        y_1x = sec_y1 - 18 - crop_1x_sz
        # Lower row inside section: 3x frames over 3x boss eye crop
        y_3x = sec_y0 + 20

        for f_idx in range(FRAME_COUNT):
            fx0 = f_idx * FRAME_SIZE
            frame_1x = strip[:, fx0 : fx0 + FRAME_SIZE, :]
            frame_3x = extras_build.resize_nearest(
                frame_1x, FRAME_SIZE * scale_3x, FRAME_SIZE * scale_3x
            )

            # 1x tile: dark backing + boss crop + centered 53x53 core frame
            tx1 = start_x_1x + f_idx * (crop_1x_sz + tile_gap)
            extras_build.draw_rect(
                canvas, tx1, y_1x, tx1 + crop_1x_sz, y_1x + crop_1x_sz, (0.01, 0.015, 0.014, 0.85)
            )
            extras_build.composite(canvas, crop_1x, tx1, y_1x)
            off_1x = (crop_1x_sz - FRAME_SIZE) // 2
            extras_build.composite(canvas, frame_1x, tx1 + off_1x, y_1x + off_1x)

            # 3x tile: dark backing + 3x boss crop + centered 159x159 core frame
            tx3 = start_x_3x + f_idx * (tile_3x_sz + tile_gap)
            extras_build.draw_rect(
                canvas, tx3, y_3x, tx3 + tile_3x_sz, y_3x + tile_3x_sz, (0.01, 0.015, 0.014, 0.85)
            )
            extras_build.composite(canvas, crop_3x, tx3, y_3x)
            off_3x = (tile_3x_sz - FRAME_SIZE * scale_3x) // 2
            extras_build.composite(canvas, frame_3x, tx3 + off_3x, y_3x + off_3x)

    extras_build.write_image(contact_path(), canvas)
    print(f"[level5-cores] wrote contact sheet -> {contact_path()}", flush=True)


def main():
    t0 = time.monotonic()
    os.makedirs(LEVEL5_OUT, exist_ok=True)
    os.makedirs(LEVEL1_EXTRAS_OUT, exist_ok=True)
    strips = {}
    for name in ("boss_hive_guardian_core", "boss_forge_core_core"):
        strips[name] = render_core_strip(name)
    build_contact_sheet(strips)
    elapsed = time.monotonic() - t0
    print(f"[level5-cores] complete in {elapsed:.2f}s", flush=True)


if __name__ == "__main__":
    main()
