"""Procedural Level 3 blood mid-boss 'Plaque Titan' (ART-BOS11).

Builds:
  - assets/level3/boss_plaque_titan.png (300x240, RGBA 8-bit, facing +X):
      Hulking calcified artery blockage of cracked yellow-white plaque plates
      over dark red arterial tissue, with one glowing cracked armour plate and
      dripping bile-amber fatty deposits. Wet crimson / bile-amber palette with
      dark blood-ink outlines.
  - assets/level1/extras/boss_plaque_titan.png (300x240, RGBA 8-bit, facing +X):
      Exact copy of the Plaque Titan sprite so the `boss_plaque_titan` key
      resolves in both `blood_flesh` and `neon_synthwave`.
  - assets/level3/boss_b41_contact.png (1200x600, RGBA 8-bit):
      Contact sheet showing `boss_plaque_titan.png` at 1x (300x240) and
      2x (600x480) scale.

Imports shared palette and helper utilities from
`assets/level3/build_boss_b29.py`, `assets/level1/_shared/neon_style.py`,
and `assets/level1/extras/build.py` without modifying them.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level3/build_boss_b41.py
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

SEED = 4101
AREA = "level3_boss_b41"

LEVEL3_OUT = os.environ.get("LEVEL3_OUT") or SCRIPT_DIR
LEVEL1_EXTRAS_OUT = os.environ.get("LEVEL1_EXTRAS_OUT") or L1_EXTRAS_DIR

ASSETS = {
    "boss_plaque_titan": {"kind": "sprite", "size": (300, 240)},
}

# Data-driven style and geometry parameters (no scattered magic numbers).
STYLE = {
    "blood_palette": {
        **copy.deepcopy(boss_b29.STYLE["blood_palette"]),
        "plaque_shadow": (0.58, 0.50, 0.30, 1.0),
        "plaque_ivory": (0.94, 0.90, 0.72, 1.0),
        "plaque_pale": (0.98, 0.95, 0.82, 1.0),
        "fat_dark": (0.64, 0.44, 0.05, 1.0),
        "fat_bright": (0.98, 0.82, 0.16, 1.0),
        "fat_hot": (1.00, 0.95, 0.56, 1.0),
        "crack_amber": (1.00, 0.68, 0.10, 1.0),
        "crack_hot": (1.00, 0.96, 0.68, 1.0),
        "tissue_deep": (0.28, 0.010, 0.018, 1.0),
    },
    "neon": copy.deepcopy(neon_style.STYLE),
    "render": {
        "engine": "BLENDER_EEVEE_NEXT",
        "samples": 8,
        "resolution_percentage": 100,
    },
    "shading": {
        **copy.deepcopy(boss_b29.STYLE["shading"]),
        "wet_point_energy": 130.0,
        "wet_point_loc": (0.50, -3.8, 1.90),
    },
    "camera": {
        "distance": 18.0,
        "frame_width": 5.50,
        "margin": 1.04,
        "xcenter": -0.04,
        "zcenter": -0.06,
    },
    "outline": {
        "blood_radius_px": 2,
    },
    "geometry": {
        # Hulking dark-red arterial tissue core (heavier rear-mid, wedged prow at +X)
        "tissue_core": (
            ("TissueMain", (-0.18, 0.10, 0.04), (1.42, 0.74, 1.18), 1.1, 0.14, 3),
            ("TissueRear", (-1.18, 0.14, 0.06), (0.94, 0.64, 0.96), 2.3, 0.15, 3),
            ("TissueDorsal", (-0.36, 0.04, 0.88), (1.04, 0.58, 0.58), 3.7, 0.14, 3),
            ("TissueVentral", (-0.32, 0.04, -0.82), (1.02, 0.58, 0.54), 4.9, 0.14, 3),
            ("TissueProw", (0.98, 0.02, 0.02), (0.86, 0.56, 0.80), 6.1, 0.12, 3),
            ("TissueSnout", (1.64, -0.02, -0.02), (0.54, 0.40, 0.46), 7.3, 0.11, 3),
        ),
        # Dark scabbed arterial wall collars anchoring top and bottom of the blockage
        "wall_collars": (
            ("CollarTopRear", (-1.08, -0.18, 0.96), (0.64, 0.34, 0.30), 10.1, 0.14, 3),
            ("CollarTopMid", (-0.08, -0.22, 1.24), (0.72, 0.34, 0.28), 11.3, 0.13, 3),
            ("CollarBotRear", (-1.04, -0.18, -0.88), (0.62, 0.34, 0.28), 12.5, 0.14, 3),
            ("CollarBotMid", (-0.04, -0.22, -1.16), (0.70, 0.34, 0.28), 13.7, 0.13, 3),
        ),
        # Cracked yellow-white calcified plaque plates armoured over the dark red tissue
        # (name, loc, scale, rot_y_deg, seed_offset, wobble, subdiv)
        "plaque_plates": (
            ("PlaqueDorsalRear", (-1.16, -0.34, 0.72), (0.64, 0.26, 0.44), 14.0, 20.1, 0.13, 3),
            ("PlaqueDorsalMid", (-0.22, -0.44, 1.02), (0.74, 0.28, 0.38), -6.0, 21.4, 0.13, 3),
            ("PlaqueDorsalFore", (0.74, -0.38, 0.82), (0.68, 0.28, 0.36), -20.0, 22.7, 0.12, 3),
            ("PlaqueRearFlank", (-1.34, -0.42, -0.02), (0.58, 0.26, 0.56), 4.0, 24.0, 0.14, 3),
            ("PlaqueVentralRear", (-1.06, -0.36, -0.74), (0.64, 0.26, 0.40), -12.0, 25.3, 0.13, 3),
            ("PlaqueVentralMid", (-0.12, -0.44, -0.94), (0.76, 0.28, 0.36), 6.0, 26.6, 0.13, 3),
            ("PlaqueVentralFore", (0.82, -0.38, -0.72), (0.66, 0.28, 0.34), 18.0, 27.9, 0.12, 3),
            ("PlaqueProwUpper", (1.44, -0.32, 0.36), (0.56, 0.24, 0.30), -24.0, 29.2, 0.11, 3),
            ("PlaqueProwLower", (1.42, -0.32, -0.36), (0.56, 0.24, 0.28), 22.0, 30.5, 0.11, 3),
            ("PlaqueMidLower", (-0.42, -0.52, -0.26), (0.58, 0.24, 0.36), 8.0, 31.8, 0.12, 3),
        ),
        # Dark recessed fracture seams etched across the non-glowing plaque plates
        "plaque_cracks": (
            [(-1.50, -0.58, 0.78), (-1.18, -0.62, 0.66), (-0.84, -0.58, 0.74)],
            [(-0.56, -0.66, 1.08), (-0.18, -0.70, 0.96), (0.16, -0.64, 1.04)],
            [(0.42, -0.62, 0.88), (0.78, -0.64, 0.76), (1.06, -0.56, 0.82)],
            [(-1.58, -0.64, 0.16), (-1.32, -0.68, -0.04), (-1.12, -0.62, -0.26)],
            [(-0.48, -0.66, -0.96), (-0.08, -0.70, -0.88), (0.28, -0.64, -0.96)],
            [(0.52, -0.60, -0.74), (0.86, -0.62, -0.66), (1.14, -0.54, -0.70)],
        ),
        # ONE prominent glowing cracked armour plate (central-forward focal weak point)
        "glow_plate_center": (0.34, -0.56, 0.12),
        # Split halves of the glowing cracked armour plate (leaving a blazing jagged chasm)
        "glow_plate_halves": (
            ("GlowPlateUpper", (0.24, -0.58, 0.34), (0.54, 0.22, 0.26), -12.0, 40.1),
            ("GlowPlateLower", (0.44, -0.58, -0.10), (0.54, 0.22, 0.25), 10.0, 41.4),
            ("GlowPlateSide", (-0.12, -0.58, 0.10), (0.28, 0.20, 0.32), 6.0, 42.7),
        ),
        # Glowing fractured magma/bile-amber cracks radiating across the armour plate
        "glow_plate_cracks": (
            # Main diagonal chasm splitting the glowing plate
            ([(-0.18, -0.76, -0.02), (0.16, -0.80, 0.12), (0.54, -0.80, 0.18), (0.88, -0.74, 0.26)], 0.068),
            # Upper branching crack
            ([(0.16, -0.80, 0.12), (0.28, -0.80, 0.34), (0.40, -0.76, 0.54)], 0.046),
            # Lower branching crack
            ([(0.44, -0.80, 0.16), (0.52, -0.79, -0.08), (0.64, -0.74, -0.28)], 0.046),
            # Left spider fracture
            ([(0.06, -0.79, 0.08), (-0.10, -0.78, 0.28), (-0.24, -0.74, 0.40)], 0.038),
            # Right forward fracture
            ([(0.54, -0.80, 0.18), (0.74, -0.78, 0.04), (0.88, -0.72, -0.04)], 0.038),
        ),
        # Calcified forward ram tusks / jagged plaque spurs facing +X
        "prow_spurs": (
            ("ProwSpurTop", (1.68, -0.14, 0.44), 0.16, 0.68, (1.0, 0.0, 0.24)),
            ("ProwSpurMid", (1.84, -0.18, 0.02), 0.19, 0.78, (1.0, 0.0, 0.02)),
            ("ProwSpurBot", (1.66, -0.14, -0.42), 0.16, 0.64, (1.0, 0.0, -0.22)),
            ("DorsalSpurFore", (0.96, -0.16, 1.06), 0.14, 0.52, (0.82, 0.0, 0.56)),
            ("DorsalSpurMid", (-0.14, -0.14, 1.34), 0.15, 0.48, (0.45, 0.0, 0.88)),
            ("VentralSpurFore", (0.98, -0.16, -0.96), 0.14, 0.48, (0.82, 0.0, -0.56)),
        ),
        # Exposed pulsing arterial veins threading through gaps between plaque plates
        "arterial_veins": (
            [(-1.62, -0.44, 0.42), (-0.82, -0.60, 0.52), (-0.28, -0.64, 0.46), (0.34, -0.56, 0.62), (1.18, -0.46, 0.56)],
            [(-1.58, -0.44, -0.42), (-0.78, -0.60, -0.52), (-0.12, -0.64, -0.56), (0.58, -0.56, -0.48), (1.22, -0.46, -0.46)],
            [(-0.78, -0.58, 0.50), (-0.64, -0.64, 0.08), (-0.74, -0.60, -0.46)],
        ),
        # Rear torn arterial / fibrin tendrils trailing at -X
        "rear_tendrils": (
            ([(-1.74, 0.04, 0.72), (-2.18, -0.04, 0.88), (-2.48, 0.02, 0.72)], 0.105),
            ([(-1.86, 0.02, 0.24), (-2.30, -0.06, 0.30), (-2.60, 0.00, 0.18)], 0.118),
            ([(-1.86, 0.02, -0.24), (-2.28, -0.06, -0.34), (-2.56, 0.00, -0.22)], 0.112),
            ([(-1.70, 0.04, -0.72), (-2.12, -0.04, -0.86), (-2.42, 0.02, -0.70)], 0.098),
        ),
        # Fatty-deposit globules clinging to lower plate seams (x, y, z, scale_xyz)
        "fat_globules": (
            (-1.26, -0.54, -0.56, (0.24, 0.16, 0.20)),
            (-0.62, -0.60, -0.74, (0.28, 0.18, 0.22)),
            (0.18, -0.62, -0.76, (0.30, 0.18, 0.24)),
            (0.92, -0.56, -0.58, (0.25, 0.16, 0.20)),
            (1.48, -0.48, -0.24, (0.20, 0.14, 0.18)),
            (-0.76, -0.56, 0.52, (0.20, 0.14, 0.16)),
            (0.86, -0.54, 0.52, (0.22, 0.14, 0.18)),
        ),
        # Viscous fatty-deposit drip strands & hanging lipid droplets: (pts, strand_r, drop_r)
        "fat_drips": (
            # Forward prow chin drip
            ([(1.48, -0.46, -0.42), (1.50, -0.48, -0.82), (1.48, -0.48, -1.16)], 0.052, 0.110),
            # Ventral fore plate drip
            ([(0.90, -0.52, -0.84), (0.88, -0.54, -1.24), (0.86, -0.54, -1.58)], 0.056, 0.120),
            # Ventral mid heavy lipid drip
            ([(0.20, -0.56, -1.04), (0.18, -0.58, -1.42), (0.16, -0.58, -1.78)], 0.062, 0.132),
            # Secondary mid drip
            ([(-0.46, -0.56, -1.02), (-0.48, -0.58, -1.36), (-0.50, -0.58, -1.66)], 0.052, 0.112),
            # Ventral rear drip
            ([(-1.12, -0.52, -0.92), (-1.14, -0.54, -1.26), (-1.16, -0.54, -1.52)], 0.048, 0.102),
            # Short viscous ooze dripping directly from under the glowing cracked armour plate
            ([(0.48, -0.68, -0.26), (0.50, -0.70, -0.54)], 0.042, 0.088),
            ([(0.12, -0.68, -0.34), (0.10, -0.70, -0.62)], 0.036, 0.076),
        ),
        # Bile-amber cholesterol pustules / glints embedded along the tissue seams
        "bile_nodes": (
            (-1.44, -0.58, 0.34, 0.090),
            (-0.78, -0.64, 0.32, 0.105),
            (-0.74, -0.64, -0.38, 0.100),
            (0.96, -0.58, 0.38, 0.100),
            (1.14, -0.54, -0.18, 0.095),
            (-0.18, -0.64, 0.64, 0.095),
        ),
    },
    "contact_sheet": {
        "size": (1200, 600),
        "margin": 44,
        "panel_gap": 28,
        "left_panel_width": 384,
    },
}


def blood_path():
    return os.path.join(LEVEL3_OUT, "boss_plaque_titan.png")


def extras_path():
    return os.path.join(LEVEL1_EXTRAS_OUT, "boss_plaque_titan.png")


def contact_path():
    return os.path.join(LEVEL3_OUT, "boss_b41_contact.png")


def _blob(name, loc, scale, material, seed_offset, wobble=0.12, subdivisions=3, rot_y_deg=0.0):
    bpy.ops.mesh.primitive_ico_sphere_add(
        subdivisions=subdivisions, radius=1.0, location=loc
    )
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    if rot_y_deg:
        obj.rotation_euler = (0.0, math.radians(rot_y_deg), 0.0)
    if wobble > 0.0:
        boss_b29._organicize(obj, SEED * 0.01 + seed_offset, wobble)
    obj.data.materials.append(material)
    boss_b29._smooth(obj)
    return obj


def build_materials():
    """Build wet crimson / calcified yellow-white / bile-amber materials via b29 helpers."""
    pal = STYLE["blood_palette"]
    mats = boss_b29.build_blood_materials()

    # Calcified yellow-white plaque plate shader (rough chalky-bone crust with wet sheen)
    mats["plaque"] = boss_b29._make_noisy_bsdf(
        "plaque_calcified",
        pal["plaque_shadow"],
        pal["plaque_ivory"],
        roughness=0.28,
        subsurface=0.18,
        noise_scale=6.5,
        bump_strength=0.24,
        coat_weight=0.50,
    )
    # Slightly brighter calcified plate for the glowing cracked armour plate halves
    mats["plaque_armour"] = boss_b29._make_noisy_bsdf(
        "plaque_armour_plate",
        pal["plaque_ivory"],
        pal["plaque_pale"],
        roughness=0.22,
        subsurface=0.24,
        emission_color=pal["crack_amber"],
        emission_strength=0.35,
        noise_scale=7.5,
        bump_strength=0.22,
        coat_weight=0.70,
    )
    # Deep dark-red tissue recess backing behind the glowing cracked plate
    mats["tissue_deep"] = boss_b29._make_noisy_bsdf(
        "plaque_tissue_deep",
        pal["crust_dark"],
        pal["tissue_deep"],
        roughness=0.20,
        subsurface=0.35,
        noise_scale=6.0,
        bump_strength=0.18,
        coat_weight=0.85,
    )
    # Glowing fracture core and cracks on the single cracked armour plate
    mats["crack_glow"] = boss_b29._make_emission("plaque_crack_glow", pal["crack_amber"], 4.4)
    mats["crack_hot"] = boss_b29._make_emission("plaque_crack_hot", pal["crack_hot"], 6.2)
    # Viscous bile-amber fatty-deposit drips
    mats["fat_drip"] = boss_b29._make_noisy_bsdf(
        "plaque_fat_drip",
        pal["fat_dark"],
        pal["fat_bright"],
        roughness=0.07,
        subsurface=0.40,
        emission_color=pal["fat_bright"],
        emission_strength=1.15,
        noise_scale=5.5,
        bump_strength=0.10,
        coat_weight=1.0,
    )
    mats["fat_hot"] = boss_b29._make_emission("plaque_fat_hot", pal["fat_hot"], 3.4)
    return mats


def build_plaque_titan_geometry(mats):
    """Build the deterministic 3D silhouette for Plaque Titan (facing +X)."""
    geo = STYLE["geometry"]

    # 1. Hulking dark-red wet arterial tissue core
    for name, loc, scale, seed_off, wobble, subdiv in geo["tissue_core"]:
        _blob(name, loc, scale, mats["wet_core"], seed_off, wobble, subdiv)

    # 2. Dark arterial wall anchor collars along top and bottom margins
    for name, loc, scale, seed_off, wobble, subdiv in geo["wall_collars"]:
        _blob(name, loc, scale, mats["crust"], seed_off, wobble, subdiv)

    # 3. Exposed arterial veins threading through gaps between plaque plates
    for idx, pts in enumerate(geo["arterial_veins"]):
        boss_b29._tube(f"ArterialVein_{idx}", pts, 0.048, mats["fissure_vein"])

    # 4. Cracked yellow-white calcified plaque plates covering the dark-red tissue
    for name, loc, scale, rot_y, seed_off, wobble, subdiv in geo["plaque_plates"]:
        _blob(name, loc, scale, mats["plaque"], seed_off, wobble, subdiv, rot_y_deg=rot_y)

    # 5. Dark recessed fracture cracks etched into the outer calcified plaque plates
    for idx, pts in enumerate(geo["plaque_cracks"]):
        boss_b29._tube(f"PlaqueCrack_{idx}", pts, 0.032, mats["crust"], bevel_res=2)

    # 6. ONE prominent glowing cracked armour plate (focal weak point)
    gx, gy, gz = geo["glow_plate_center"]
    # Dark arterial socket rim framing the glowing armour plate
    _blob("GlowPlateRim", (gx, gy + 0.14, gz), (0.82, 0.24, 0.64), mats["tissue_deep"], 38.0, 0.10, 3)
    # Pulsing glowing amber-crimson core peeking out from behind the cracked halves
    _blob("GlowPlateCore", (gx + 0.04, gy - 0.02, gz + 0.04), (0.62, 0.18, 0.44), mats["crack_glow"], 39.0, 0.08, 3)
    _blob("GlowPlateHot", (gx + 0.06, gy - 0.14, gz + 0.06), (0.28, 0.12, 0.20), mats["crack_hot"], 39.5, 0.05, 2)

    # Split calcified armour plate shards over the glowing core
    for name, loc, scale, rot_y, seed_off in geo["glow_plate_halves"]:
        _blob(name, loc, scale, mats["plaque_armour"], seed_off, 0.11, 3, rot_y_deg=rot_y)

    # Blazing crack seams across the armour plate
    for idx, (pts, rad) in enumerate(geo["glow_plate_cracks"]):
        boss_b29._tube(f"GlowCrackOuter_{idx}", pts, rad, mats["crack_glow"], bevel_res=3)
        hot_pts = [(p[0], p[1] - 0.03, p[2]) for p in pts]
        boss_b29._tube(f"GlowCrackHot_{idx}", hot_pts, rad * 0.46, mats["crack_hot"], bevel_res=2)

    # 7. Calcified forward ram tusks and dorsal/ventral spurs pointing +X
    for name, loc, rad, length, direction in geo["prow_spurs"]:
        boss_b29._spur(name, loc, rad, length, direction, mats["plaque"], vertices=12)

    # 8. Rear torn arterial / fibrin tendrils trailing behind at -X
    for idx, (pts, rad) in enumerate(geo["rear_tendrils"]):
        boss_b29._tube(f"RearTendril_{idx}", pts, rad, mats["tendril"])

    # 9. Clinging fatty-deposit globules along the plate seams
    for idx, (fx, fy, fz, fscale) in enumerate(geo["fat_globules"]):
        _blob(
            f"FatGlobule_{idx}",
            (fx, fy, fz),
            fscale,
            mats["fat_drip"],
            60.0 + idx * 1.9,
            0.09,
            2,
        )
        _blob(
            f"FatGlobuleHot_{idx}",
            (fx + fscale[0] * 0.16, fy - fscale[1] * 0.55, fz + fscale[2] * 0.18),
            (fscale[0] * 0.36, fscale[1] * 0.34, fscale[2] * 0.36),
            mats["fat_hot"],
            70.0 + idx * 1.3,
            0.03,
            2,
        )

    # 10. Hanging viscous fatty-deposit drip strands and bulbous droplets
    for idx, (pts, strand_r, drop_r) in enumerate(geo["fat_drips"]):
        boss_b29._tube(f"FatStrand_{idx}", pts, strand_r, mats["fat_drip"], bevel_res=3)
        end_x, end_y, end_z = pts[-1]
        _blob(
            f"FatDrop_{idx}",
            (end_x, end_y, end_z - drop_r * 0.58),
            (drop_r * 0.86, drop_r * 0.74, drop_r * 1.28),
            mats["fat_drip"],
            80.0 + idx * 1.7,
            0.06,
            2,
        )
        _blob(
            f"FatDropHot_{idx}",
            (end_x + drop_r * 0.16, end_y - drop_r * 0.45, end_z - drop_r * 0.40),
            (drop_r * 0.36, drop_r * 0.30, drop_r * 0.50),
            mats["fat_hot"],
            90.0 + idx * 1.3,
            0.02,
            2,
        )

    # 11. Bile-amber cholesterol pustules along exposed tissue seams
    for idx, (bx, by, bz, br) in enumerate(geo["bile_nodes"]):
        _blob(
            f"BileNode_{idx}",
            (bx, by, bz),
            (br * 1.12, br * 0.65, br * 0.92),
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
    w, h = ASSETS["boss_plaque_titan"]["size"]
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
    build_plaque_titan_geometry(mats)
    boss_b29.add_lights("blood")
    add_ortho_camera()
    configure_render(out_path)
    print(f"[level3-b41] rendering blood -> {out_path}", flush=True)
    bpy.ops.render.render(write_still=True)
    boss_b29.apply_silhouette_outline(out_path, "blood")


def build_contact_sheet():
    """Assemble contact sheet showing boss_plaque_titan at 1x (300x240) and 2x (600x480)."""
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

    # Subtle horizontal grid lines
    for y in range(44, height - 32, 64):
        canvas[y : y + 1, :, :3] += np.array((0.08, 0.010, 0.016), dtype=np.float32)

    left_x0 = margin
    left_x1 = margin + left_w
    right_x0 = left_x1 + gap
    right_x1 = width - margin
    panel_y0 = 44
    panel_y1 = height - 44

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
    print(f"[level3-b41] wrote contact sheet -> {contact_path()}", flush=True)


def main():
    t0 = time.monotonic()
    os.makedirs(LEVEL3_OUT, exist_ok=True)
    os.makedirs(LEVEL1_EXTRAS_OUT, exist_ok=True)
    out_l3 = blood_path()
    out_l1 = extras_path()
    render_blood_sprite(out_l3)
    shutil.copy2(out_l3, out_l1)
    print(f"[level3-b41] copied identical sprite -> {out_l1}", flush=True)
    build_contact_sheet()
    elapsed = time.monotonic() - t0
    print(f"[level3-b41] complete in {elapsed:.2f}s", flush=True)


if __name__ == "__main__":
    main()
