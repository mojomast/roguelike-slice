"""Procedural Level 3 blood mid-boss 'Leech Queen' (ART-BOS10).

Builds:
  - assets/level3/boss_leech_queen.png (288x224, RGBA 8-bit, facing +X):
      Bloated segmented leech matriarch with a ring-toothed maw, two glowing
      egg sacs on its flanks, and dripping bile-amber slime. Wet crimson /
      bile-amber palette with dark blood-ink outlines.
  - assets/level1/extras/boss_leech_queen.png (288x224, RGBA 8-bit, facing +X):
      Exact copy of the Leech Queen sprite so the `boss_leech_queen` key
      resolves in both `blood_flesh` and `neon_synthwave`.
  - assets/level3/boss_b35_contact.png (1152x576, RGBA 8-bit):
      Contact sheet showing `boss_leech_queen.png` at 1x (288x224) and
      2x (576x448) scale.

Imports shared palette and helper utilities from
`assets/level3/build_boss_b29.py`, `assets/level1/_shared/neon_style.py`,
and `assets/level1/extras/build.py` without modifying them.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level3/build_boss_b35.py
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
for path in (SCRIPT_DIR, L1_SHARED_DIR, L1_EXTRAS_DIR):
    if path not in sys.path:
        sys.path.insert(0, path)

import build as extras_build  # noqa: E402
import build_boss_b29 as boss_b29  # noqa: E402
import neon_style  # noqa: E402

SEED = 3501
AREA = "level3_boss_b35"

LEVEL3_OUT = os.environ.get("LEVEL3_OUT") or SCRIPT_DIR
LEVEL1_EXTRAS_OUT = os.environ.get("LEVEL1_EXTRAS_OUT") or L1_EXTRAS_DIR

ASSETS = {
    "boss_leech_queen": {"kind": "sprite", "size": (288, 224)},
}

# Data-driven style and geometry parameters (no scattered magic numbers).
STYLE = {
    "blood_palette": {
        **copy.deepcopy(boss_b29.STYLE["blood_palette"]),
        "slime_dark": (0.48, 0.36, 0.04, 1.0),
        "slime_bright": (0.96, 0.84, 0.16, 1.0),
        "slime_hot": (1.00, 0.96, 0.58, 1.0),
        "tooth_ivory": (0.86, 0.78, 0.60, 1.0),
        "maw_deep": (0.04, 0.004, 0.008, 1.0),
    },
    "neon": copy.deepcopy(neon_style.STYLE),
    "render": {
        "engine": "BLENDER_EEVEE_NEXT",
        "samples": 8,
        "resolution_percentage": 100,
    },
    "shading": {
        **copy.deepcopy(boss_b29.STYLE["shading"]),
        "wet_point_energy": 125.0,
        "wet_point_loc": (0.55, -3.8, 1.95),
    },
    "camera": {
        "distance": 18.0,
        "frame_width": 5.50,
        "margin": 1.04,
        "xcenter": -0.16,
        "zcenter": -0.09,
    },
    "outline": {
        "blood_radius_px": 2,
    },
    "geometry": {
        # Bloated segmented leech torso: (name, loc, scale, seed_off, wobble, subdiv)
        "segments": (
            ("SegTailTip", (-2.05, 0.12, 0.10), (0.48, 0.34, 0.40), 1.1, 0.11, 3),
            ("SegTail", (-1.52, 0.08, 0.06), (0.64, 0.46, 0.62), 2.3, 0.12, 3),
            ("SegAbdomenRear", (-0.88, 0.04, 0.02), (0.80, 0.60, 0.84), 3.7, 0.11, 3),
            ("SegAbdomenMid", (-0.18, 0.02, 0.00), (0.86, 0.66, 0.92), 5.1, 0.11, 3),
            ("SegThorax", (0.52, 0.00, 0.02), (0.76, 0.58, 0.80), 6.5, 0.10, 3),
            ("SegNeck", (1.14, -0.02, 0.04), (0.58, 0.46, 0.64), 7.9, 0.09, 3),
        ),
        # Dark crust/dermal constriction bands between segments: (x, z, rx, rz, tube_r)
        "segment_rings": (
            (-1.76, 0.08, 0.38, 0.46, 0.075),
            (-1.20, 0.04, 0.52, 0.68, 0.085),
            (-0.52, 0.01, 0.62, 0.84, 0.090),
            (0.18, 0.01, 0.60, 0.82, 0.090),
            (0.84, 0.03, 0.50, 0.68, 0.082),
            (1.42, 0.04, 0.44, 0.58, 0.080),
        ),
        # Dorsal scab-crust armor ridges along the segmented back
        "dorsal_plates": (
            ("PlateRear", (-1.38, -0.26, 0.54), (0.42, 0.22, 0.22), 11.2, 0.13, 3),
            ("PlateMid", (-0.54, -0.34, 0.72), (0.52, 0.24, 0.24), 12.6, 0.13, 3),
            ("PlateFore", (0.36, -0.32, 0.66), (0.48, 0.24, 0.22), 14.0, 0.12, 3),
            ("PlateBrow", (1.12, -0.26, 0.52), (0.40, 0.22, 0.20), 15.4, 0.11, 3),
        ),
        # Ventral crust pads under the bloated segments
        "ventral_plates": (
            ("VentralRear", (-1.28, -0.24, -0.46), (0.40, 0.22, 0.20), 17.1, 0.13, 3),
            ("VentralMid", (-0.36, -0.34, -0.72), (0.54, 0.24, 0.24), 18.5, 0.13, 3),
            ("VentralFore", (0.54, -0.30, -0.60), (0.46, 0.22, 0.22), 19.9, 0.12, 3),
        ),
        # Two swollen glowing egg sacs on the upper (+Z) and lower (-Z) flanks
        "egg_sac_cx": -0.34,
        "egg_sac_cz": 1.24,
        "egg_sac_scale": (0.88, 0.52, 0.48),
        "egg_collar_scale": (0.94, 0.44, 0.28),
        # Ring-toothed maw centered at front (+X)
        "maw_center": (1.76, -0.10, 0.04),
        "maw_ring_rx": 0.44,
        "maw_ring_rz": 0.58,
        "maw_tooth_count": 12,
        # Dripping slime strands: list of (control_points, strand_radius, drop_radius)
        "slime_drips": (
            # Dripping from the ring-toothed maw chin
            ([(1.78, -0.38, -0.42), (1.82, -0.40, -0.74), (1.80, -0.42, -1.04)], 0.046, 0.095),
            ([(1.48, -0.42, -0.46), (1.46, -0.44, -0.78), (1.44, -0.45, -1.00)], 0.038, 0.080),
            # Dripping from the bloated belly segments
            ([(0.72, -0.44, -0.68), (0.70, -0.45, -1.04), (0.68, -0.46, -1.32)], 0.042, 0.088),
            ([(0.16, -0.46, -0.82), (0.14, -0.48, -1.16), (0.12, -0.48, -1.42)], 0.040, 0.084),
            # Dripping from the lower egg sac
            ([(-0.18, -0.48, -1.56), (-0.20, -0.50, -1.78)], 0.036, 0.078),
            ([(-0.62, -0.44, -1.50), (-0.64, -0.46, -1.74)], 0.034, 0.072),
            # Dorsal viscous slime sheen droplets clinging to the upper crest
            ([(0.66, -0.44, 0.72), (0.72, -0.46, 0.52)], 0.030, 0.062),
            ([(-0.88, -0.46, 0.68), (-0.82, -0.48, 0.46)], 0.030, 0.062),
        ),
        # Bile-amber sensory nodes / pustules along the flanks and brow
        "bile_nodes": (
            (-1.42, -0.48, 0.16, 0.085),
            (-0.86, -0.60, 0.24, 0.105),
            (-0.86, -0.60, -0.22, 0.095),
            (-0.14, -0.64, 0.28, 0.115),
            (-0.16, -0.64, -0.26, 0.105),
            (0.56, -0.58, 0.24, 0.105),
            (0.56, -0.58, -0.22, 0.095),
            (1.18, -0.48, 0.30, 0.095),
            (1.18, -0.48, -0.24, 0.090),
        ),
    },
    "contact_sheet": {
        "size": (1152, 576),
        "margin": 44,
        "panel_gap": 28,
        "left_panel_width": 384,
    },
}


def blood_path():
    return os.path.join(LEVEL3_OUT, "boss_leech_queen.png")


def extras_path():
    return os.path.join(LEVEL1_EXTRAS_OUT, "boss_leech_queen.png")


def contact_path():
    return os.path.join(LEVEL3_OUT, "boss_b35_contact.png")


def _blob(name, loc, scale, material, seed_offset, wobble=0.12, subdivisions=3):
    bpy.ops.mesh.primitive_ico_sphere_add(
        subdivisions=subdivisions, radius=1.0, location=loc
    )
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    if wobble > 0.0:
        boss_b29._organicize(obj, SEED * 0.01 + seed_offset, wobble)
    obj.data.materials.append(material)
    boss_b29._smooth(obj)
    return obj


def build_materials():
    """Build wet crimson / bile-amber blood-boss materials via b29 shader helpers."""
    pal = STYLE["blood_palette"]
    mats = boss_b29.build_blood_materials()
    mats["slime"] = boss_b29._make_noisy_bsdf(
        "leech_slime",
        pal["slime_dark"],
        pal["slime_bright"],
        roughness=0.06,
        subsurface=0.35,
        emission_color=pal["slime_bright"],
        emission_strength=1.35,
        noise_scale=6.0,
        bump_strength=0.12,
        coat_weight=1.0,
    )
    mats["slime_hot"] = boss_b29._make_emission("leech_slime_hot", pal["slime_hot"], 3.6)
    mats["tooth"] = boss_b29._make_noisy_bsdf(
        "leech_tooth",
        pal["bone_spur"],
        pal["tooth_ivory"],
        roughness=0.22,
        noise_scale=7.0,
        bump_strength=0.14,
        coat_weight=0.55,
    )
    mats["maw_deep"] = boss_b29._make_noisy_bsdf(
        "leech_maw_deep",
        pal["maw_deep"],
        pal["crust_dark"],
        roughness=0.30,
        noise_scale=8.0,
        bump_strength=0.20,
        coat_weight=0.60,
    )
    return mats


def _ring_points(cx, cz, ry, rz, count=18, y_front=-0.52, y_back=0.34):
    """Build a closed 3D ring around the X axis to wrap a segmented leech torso."""
    pts = []
    for i in range(count):
        ang = (2.0 * math.pi * i) / float(count)
        y_val = y_front if math.cos(ang) < 0 else y_back
        # Elliptical ring in Y-Z plane at X = cx
        py = (y_front + y_back) * 0.5 + math.cos(ang) * ry
        pz = cz + math.sin(ang) * rz
        px = cx + 0.04 * math.sin(ang * 2.0)
        _ = y_val
        pts.append((px, py, pz))
    return pts


def build_leech_queen_geometry(mats):
    """Build the deterministic 3D silhouette for Leech Queen (facing +X)."""
    geo = STYLE["geometry"]

    # 1. Bloated segmented leech body
    for name, loc, scale, seed_off, wobble, subdiv in geo["segments"]:
        _blob(name, loc, scale, mats["wet_core"], seed_off, wobble, subdiv)

    # 2. Deep dark-crust constriction rings separating each swollen segment
    for idx, (rx_x, rz_c, r_y, r_z, tube_r) in enumerate(geo["segment_rings"]):
        pts = _ring_points(rx_x, rz_c, r_y, r_z, count=18)
        boss_b29._tube(f"SegRing_{idx}", pts, tube_r, mats["crust"], cyclic=True, bevel_res=3)

    # 3. Dorsal and ventral dark scab-crust armor ridges
    for name, loc, scale, seed_off, wobble, subdiv in geo["dorsal_plates"]:
        _blob(name, loc, scale, mats["crust"], seed_off, wobble, subdiv)
    for name, loc, scale, seed_off, wobble, subdiv in geo["ventral_plates"]:
        _blob(name, loc, scale, mats["crust"], seed_off, wobble, subdiv)

    # 4. Pulsing arterial veins running along the bloated flanks
    flank_veins = (
        [(-1.72, -0.44, 0.24), (-0.98, -0.62, 0.34), (-0.18, -0.68, 0.36), (0.64, -0.60, 0.32), (1.36, -0.46, 0.26)],
        [(-1.68, -0.44, -0.18), (-0.94, -0.62, -0.32), (-0.16, -0.68, -0.36), (0.66, -0.60, -0.30), (1.36, -0.46, -0.22)],
    )
    for idx, pts in enumerate(flank_veins):
        boss_b29._tube(f"ArterialVein_{idx}", pts, 0.044, mats["fissure_vein"])

    # 5. Two swollen glowing egg sacs on the upper (+Z) and lower (-Z) flanks
    sac_cx = geo["egg_sac_cx"]
    sac_cz = geo["egg_sac_cz"]
    sac_scale = geo["egg_sac_scale"]
    collar_scale = geo["egg_collar_scale"]
    for side, tag in ((1.0, "Top"), (-1.0, "Bot")):
        # Muscular dermal cradle anchoring the egg sac to the flank
        _blob(
            f"EggCollar_{tag}",
            (sac_cx, -0.06, side * (sac_cz - 0.36)),
            collar_scale,
            mats["collar"],
            30.0 + side * 3.0,
            0.12,
            3,
        )
        # Translucent-feeling swollen crimson/amber egg sac membrane
        _blob(
            f"EggSac_{tag}",
            (sac_cx, -0.14, side * sac_cz),
            sac_scale,
            mats["sac_membrane"],
            40.0 + side * 4.0,
            0.08,
            3,
        )
        # Clustered glowing bile-amber ova visible inside each egg sac
        ova_specs = (
            (sac_cx - 0.44, -0.52, side * (sac_cz - 0.02), (0.18, 0.13, 0.16)),
            (sac_cx - 0.12, -0.58, side * (sac_cz + 0.12), (0.22, 0.15, 0.19)),
            (sac_cx + 0.22, -0.58, side * (sac_cz + 0.08), (0.21, 0.14, 0.18)),
            (sac_cx + 0.50, -0.50, side * (sac_cz - 0.04), (0.16, 0.12, 0.14)),
            (sac_cx + 0.06, -0.56, side * (sac_cz - 0.16), (0.18, 0.13, 0.15)),
        )
        for o_idx, (ox, oy, oz, oscale) in enumerate(ova_specs):
            _blob(
                f"Ovum_{tag}_{o_idx}",
                (ox, oy, oz),
                oscale,
                mats["sac_node"],
                50.0 + o_idx * 2.3 + side,
                0.04,
                2,
            )
            _blob(
                f"OvumHot_{tag}_{o_idx}",
                (ox + 0.02, oy - 0.07, oz + side * 0.02),
                (oscale[0] * 0.44, oscale[1] * 0.44, oscale[2] * 0.44),
                mats["sac_hot"],
                60.0 + o_idx * 1.7,
                0.03,
                2,
            )
        # Dark fibrin straps clasping over each egg sac
        for s_idx, sx in enumerate((sac_cx - 0.30, sac_cx + 0.24)):
            boss_b29._tube(
                f"EggStrap_{tag}_{s_idx}",
                [
                    (sx - 0.08, -0.48, side * (sac_cz - 0.44)),
                    (sx + 0.04, -0.70, side * (sac_cz + 0.04)),
                    (sx - 0.06, -0.40, side * (sac_cz + 0.46)),
                ],
                0.046,
                mats["crust"],
            )

    # 6. Flared ring-toothed leech maw facing +X (slightly angled toward camera so ring reads)
    mx, my, mz = geo["maw_center"]
    rx = geo["maw_ring_rx"]
    rz = geo["maw_ring_rz"]
    # Outer fleshy oral hood / sucker rim
    maw_outer_pts = []
    maw_inner_pts = []
    ring_steps = 20
    for i in range(ring_steps):
        ang = (2.0 * math.pi * i) / float(ring_steps)
        # Slightly canted in X-Y so the circular tooth ring is unmistakably visible from -Y
        px_out = mx + 0.22 * math.cos(ang)
        py_out = my - 0.34 * math.cos(ang) - 0.14
        pz_out = mz + rz * math.sin(ang)
        maw_outer_pts.append((px_out, py_out, pz_out))

        px_in = mx + 0.16 * math.cos(ang) + 0.10
        py_in = my - 0.24 * math.cos(ang) - 0.20
        pz_in = mz + (rz * 0.72) * math.sin(ang)
        maw_inner_pts.append((px_in, py_in, pz_in))

    boss_b29._tube("MawOuterLip", maw_outer_pts, 0.17, mats["crust"], cyclic=True, bevel_res=4)
    boss_b29._tube("MawInnerLip", maw_inner_pts, 0.11, mats["wet_core"], cyclic=True, bevel_res=4)

    # Deep dark gullet backing + glowing arterial throat core
    _blob("MawGulletDark", (mx - 0.08, my + 0.04, mz), (0.42, 0.36, rz * 0.88), mats["maw_deep"], 70.0, 0.06, 3)
    _blob("MawThroatGlow", (mx + 0.06, my - 0.12, mz), (0.30, 0.22, rz * 0.56), mats["maw_core"], 71.0, 0.08, 3)
    _blob("MawThroatHot", (mx + 0.14, my - 0.22, mz), (0.14, 0.12, 0.22), mats["sac_hot"], 72.0, 0.04, 2)

    # Concentric ring of curved ivory-amber leech teeth jutting forward (+X)
    tooth_count = geo["maw_tooth_count"]
    for i in range(tooth_count):
        ang = (2.0 * math.pi * i) / float(tooth_count)
        tx = mx + 0.24 + 0.16 * math.cos(ang)
        ty = my - 0.28 * math.cos(ang) - 0.18
        tz = mz + (rz * 0.78) * math.sin(ang)
        # Teeth point strongly forward (+X) and curl slightly inward toward the maw axis
        dir_vec = (1.0, -0.18 * math.cos(ang), -0.34 * math.sin(ang))
        tooth_len = 0.42 if (i % 2 == 0) else 0.32
        tooth_rad = 0.082 if (i % 2 == 0) else 0.064
        boss_b29._spur(
            f"MawTooth_{i}",
            (tx, ty, tz),
            tooth_rad,
            tooth_len,
            dir_vec,
            mats["tooth"],
            vertices=10,
        )

    # Dorsal & ventral jaw crests framing the maw
    for side, tag in ((1.0, "Top"), (-1.0, "Bot")):
        boss_b29._spur(
            f"JawCrest_{tag}",
            (1.52, -0.06, side * 0.68),
            0.14,
            0.52,
            (0.92, 0.0, side * 0.36),
            mats["crust"],
            vertices=12,
        )

    # 7. Caudal sucker / rear trailing blood tendrils at -X
    tail_tendrils = (
        ([(-2.06, 0.04, 0.38), (-2.38, -0.04, 0.52), (-2.56, 0.02, 0.36)], 0.092),
        ([(-2.14, 0.02, 0.08), (-2.46, -0.06, 0.12), (-2.62, 0.00, 0.04)], 0.105),
        ([(-2.06, 0.04, -0.26), (-2.38, -0.04, -0.44), (-2.56, 0.02, -0.32)], 0.092),
    )
    for idx, (pts, rad) in enumerate(tail_tendrils):
        boss_b29._tube(f"TailTendril_{idx}", pts, rad, mats["tendril"])

    # 8. Dripping bile-amber slime strands and hanging droplets
    for idx, (pts, strand_r, drop_r) in enumerate(geo["slime_drips"]):
        boss_b29._tube(f"SlimeStrand_{idx}", pts, strand_r, mats["slime"], bevel_res=3)
        end_x, end_y, end_z = pts[-1]
        _blob(
            f"SlimeDrop_{idx}",
            (end_x, end_y, end_z - drop_r * 0.55),
            (drop_r * 0.82, drop_r * 0.72, drop_r * 1.25),
            mats["slime"],
            80.0 + idx * 1.7,
            0.05,
            2,
        )
        _blob(
            f"SlimeDropHot_{idx}",
            (end_x + drop_r * 0.16, end_y - drop_r * 0.45, end_z - drop_r * 0.40),
            (drop_r * 0.34, drop_r * 0.30, drop_r * 0.48),
            mats["slime_hot"],
            90.0 + idx * 1.3,
            0.02,
            2,
        )

    # 9. Bile-amber pustules / sensory glints along the segmented flanks
    for idx, (gx, gy, gz, gr) in enumerate(geo["bile_nodes"]):
        _blob(
            f"BileNode_{idx}",
            (gx, gy, gz),
            (gr * 1.10, gr * 0.65, gr * 0.92),
            mats["bile_glint"],
            100.0 + idx * 1.9,
            0.04,
            2,
        )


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
    w, h = ASSETS["boss_leech_queen"]["size"]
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
        scene.view_settings.exposure = 0.15
    except (TypeError, ValueError):
        pass


def render_blood_sprite(out_path):
    boss_b29.reset_scene("blood")
    mats = build_materials()
    build_leech_queen_geometry(mats)
    boss_b29.add_lights("blood")
    add_ortho_camera()
    configure_render(out_path)
    print(f"[level3-b35] rendering blood -> {out_path}", flush=True)
    bpy.ops.render.render(write_still=True)
    boss_b29.apply_silhouette_outline(out_path, "blood")


def build_contact_sheet():
    """Assemble contact sheet showing boss_leech_queen at 1x (288x224) and 2x (576x448)."""
    cfg = STYLE["contact_sheet"]
    width, height = cfg["size"]
    margin = cfg["margin"]
    gap = cfg["panel_gap"]
    left_w = cfg["left_panel_width"]

    canvas = np.zeros((height, width, 4), dtype=np.float32)

    # Deep blood-maroon vertical gradient backdrop
    t = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    blood_bot = np.array((0.030, 0.004, 0.009), dtype=np.float32)
    blood_top = np.array((0.088, 0.013, 0.022), dtype=np.float32)
    canvas[..., :3] = blood_bot * (1.0 - t) + blood_top * t
    canvas[..., 3] = 1.0

    # Subtle grid lines
    for y in range(48, height - 32, 64):
        canvas[y : y + 1, :, :3] += np.array((0.08, 0.010, 0.016), dtype=np.float32)

    left_x0 = margin
    left_x1 = margin + left_w
    right_x0 = left_x1 + gap
    right_x1 = width - margin
    panel_y0 = 48
    panel_y1 = height - 48

    extras_build.draw_rect(canvas, left_x0, panel_y0, left_x1, panel_y1, (0.0, 0.0, 0.0, 0.30))
    extras_build.draw_rect(canvas, right_x0, panel_y0, right_x1, panel_y1, (0.0, 0.0, 0.0, 0.30))

    sprite_1x = extras_build.image_array(blood_path())
    h1, w1, _ = sprite_1x.shape
    sprite_2x = extras_build.resize_nearest(sprite_1x, w1 * 2, h1 * 2)
    h2, w2, _ = sprite_2x.shape

    x1 = left_x0 + (left_w - w1) // 2
    y1 = panel_y0 + ((panel_y1 - panel_y0) - h1) // 2
    x2 = right_x0 + ((right_x1 - right_x0) - w2) // 2
    y2 = panel_y0 + ((panel_y1 - panel_y0) - h2) // 2

    extras_build.composite(canvas, sprite_1x, x1, y1)
    extras_build.composite(canvas, sprite_2x, x2, y2)

    # Crimson top trim and bile-amber bottom trim on both panels
    crimson_bar = np.array((0.86, 0.10, 0.12), dtype=np.float32)
    amber_bar = np.array((0.94, 0.76, 0.18), dtype=np.float32)
    canvas[panel_y0 - 2 : panel_y0, left_x0:left_x1, :3] = crimson_bar
    canvas[panel_y1 : panel_y1 + 2, left_x0:left_x1, :3] = amber_bar
    canvas[panel_y0 - 2 : panel_y0, right_x0:right_x1, :3] = crimson_bar
    canvas[panel_y1 : panel_y1 + 2, right_x0:right_x1, :3] = amber_bar

    extras_build.write_image(contact_path(), canvas)
    print(f"[level3-b35] wrote contact sheet -> {contact_path()}", flush=True)


def main():
    t0 = time.monotonic()
    os.makedirs(LEVEL3_OUT, exist_ok=True)
    os.makedirs(LEVEL1_EXTRAS_OUT, exist_ok=True)
    out_l3 = blood_path()
    out_l1 = extras_path()
    render_blood_sprite(out_l3)
    shutil.copy2(out_l3, out_l1)
    print(f"[level3-b35] copied identical sprite -> {out_l1}", flush=True)
    build_contact_sheet()
    elapsed = time.monotonic() - t0
    print(f"[level3-b35] complete in {elapsed:.2f}s", flush=True)


if __name__ == "__main__":
    main()
