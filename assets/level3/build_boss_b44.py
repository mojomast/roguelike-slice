"""Procedural Level 3 blood mid-boss 'Aneurysm' (ART-BOS12).

Builds:
  - assets/level3/boss_aneurysm.png (280x250, RGBA 8-bit, facing +X):
      Swollen translucent red vessel wall bulging like an over-pressurized
      balloon, thin stretched veined skin, a glowing weak-point vessel at the
      centre, and dark clotted blood visible inside. Wet crimson / bile-amber
      palette with dark blood-ink outlines.
  - assets/level1/extras/boss_aneurysm.png (280x250, RGBA 8-bit, facing +X):
      Exact copy of the Aneurysm sprite so the `boss_aneurysm` key resolves in
      both `blood_flesh` and `neon_synthwave`.
  - assets/level3/boss_b44_contact.png (1152x620, RGBA 8-bit):
      Contact sheet showing `boss_aneurysm.png` at 1x (280x250) and
      2x (560x500) scale.

Imports shared palette and helper utilities from
`assets/level3/build_boss_b29.py`, `assets/level1/_shared/neon_style.py`,
and `assets/level1/extras/build.py` without modifying them.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level3/build_boss_b44.py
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

SEED = 4401
AREA = "level3_boss_b44"

LEVEL3_OUT = os.environ.get("LEVEL3_OUT") or SCRIPT_DIR
LEVEL1_EXTRAS_OUT = os.environ.get("LEVEL1_EXTRAS_OUT") or L1_EXTRAS_DIR

ASSETS = {
    "boss_aneurysm": {"kind": "sprite", "size": (280, 250)},
}

# Data-driven style and geometry parameters (no scattered magic numbers).
STYLE = {
    "blood_palette": {
        **copy.deepcopy(boss_b29.STYLE["blood_palette"]),
        "membrane_thin": (0.88, 0.085, 0.095, 1.0),
        "membrane_rim": (0.46, 0.012, 0.025, 1.0),
        "membrane_glow": (0.78, 0.045, 0.055, 1.0),
        "clot_deep": (0.045, 0.004, 0.009, 1.0),
        "clot_wet": (0.16, 0.009, 0.018, 1.0),
        "vein_dark": (0.28, 0.012, 0.028, 1.0),
        "vein_stretched": (0.94, 0.14, 0.12, 1.0),
        "core_vessel": (1.00, 0.44, 0.06, 1.0),
        "core_amber": (1.00, 0.80, 0.18, 1.0),
        "core_hot": (1.00, 0.96, 0.68, 1.0),
        "cavity_fluid": (0.26, 0.010, 0.020, 1.0),
    },
    "neon": copy.deepcopy(neon_style.STYLE),
    "render": {
        "engine": "BLENDER_EEVEE_NEXT",
        "samples": 8,
        "resolution_percentage": 100,
    },
    "shading": {
        **copy.deepcopy(boss_b29.STYLE["shading"]),
        "key_energy": 4.4,
        "rim_energy": 2.8,
        "wet_point_energy": 140.0,
        "wet_point_loc": (0.30, -3.6, 1.85),
        "core_point_energy": 65.0,
        "core_point_color": (1.0, 0.68, 0.18),
        "core_point_loc": (0.02, -0.35, 0.02),
    },
    "camera": {
        "distance": 18.0,
        "frame_width": 5.25,
        "margin": 1.04,
        "xcenter": 0.0,
        "zcenter": 0.0,
    },
    "outline": {
        "blood_radius_px": 2,
    },
    "geometry": {
        # Translucent outer swollen balloon lobes: (name, loc, scale, seed_off, wobble, subdiv)
        "balloon_lobes": (
            ("BalloonMain", (0.02, 0.00, 0.00), (1.56, 1.18, 1.48), 1.1, 0.07, 4),
            ("BalloonDorsal", (-0.08, 0.04, 0.92), (1.06, 0.86, 0.78), 2.5, 0.08, 3),
            ("BalloonVentral", (-0.06, 0.04, -0.92), (1.06, 0.86, 0.78), 3.9, 0.08, 3),
            ("BalloonForeBulge", (0.76, -0.02, 0.02), (0.86, 0.78, 0.98), 5.3, 0.07, 3),
        ),
        # Dark clotted blood masses suspended inside the translucent balloon cavity
        "internal_clots": (
            ("ClotBottomMain", (-0.18, 0.06, -0.92), (0.78, 0.50, 0.48), 11.2, 0.18, 3),
            ("ClotBottomFore", (0.48, 0.04, -0.78), (0.52, 0.40, 0.38), 12.6, 0.16, 3),
            ("ClotRearUpper", (-0.78, 0.08, 0.58), (0.58, 0.42, 0.46), 14.0, 0.17, 3),
            ("ClotRearLower", (-0.82, 0.08, -0.46), (0.56, 0.42, 0.44), 15.4, 0.17, 3),
            ("ClotTopPocket", (-0.10, 0.10, 0.96), (0.64, 0.42, 0.36), 16.8, 0.16, 3),
            ("ClotForeUpper", (0.66, 0.06, 0.56), (0.44, 0.34, 0.36), 18.2, 0.16, 3),
            ("ClotBackMass", (-0.28, 0.42, 0.04), (0.92, 0.36, 0.82), 19.6, 0.15, 3),
            ("ClotFloatA", (-0.42, -0.26, 0.52), (0.24, 0.18, 0.20), 21.0, 0.18, 2),
            ("ClotFloatB", (0.42, -0.24, -0.46), (0.22, 0.18, 0.19), 22.4, 0.18, 2),
            ("ClotFloatC", (-0.54, -0.22, -0.28), (0.20, 0.16, 0.18), 23.8, 0.18, 2),
        ),
        # Central glowing weak-point vessel knot: (x, y, z)
        "weak_point_center": (0.04, -0.18, 0.02),
        # Vessel collars / cuffs at rear (-X) feeding artery and forward (+X) nozzle
        "rear_stalk_x": -1.58,
        "fore_nozzle_x": 1.62,
        # Bile-amber pressure pustules around vessel cuffs and forward valve
        "bile_pustules": (
            (-1.38, -0.58, 0.42, 0.095),
            (-1.40, -0.58, -0.40, 0.090),
            (-0.76, -0.88, 0.88, 0.090),
            (-0.76, -0.88, -0.86, 0.088),
            (0.92, -0.80, 0.68, 0.095),
            (0.92, -0.80, -0.66, 0.092),
            (1.48, -0.56, 0.38, 0.105),
            (1.48, -0.56, -0.38, 0.100),
            (1.76, -0.42, 0.18, 0.085),
            (1.76, -0.42, -0.18, 0.085),
        ),
    },
    "contact_sheet": {
        "size": (1152, 620),
        "margin": 44,
        "panel_gap": 28,
        "left_panel_width": 368,
    },
}


def blood_path():
    return os.path.join(LEVEL3_OUT, "boss_aneurysm.png")


def extras_path():
    return os.path.join(LEVEL1_EXTRAS_OUT, "boss_aneurysm.png")


def contact_path():
    return os.path.join(LEVEL3_OUT, "boss_b44_contact.png")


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


def _make_translucent_membrane(name):
    """Build thin stretched translucent red vessel wall material (fresnel rim + glossy wet coat)."""
    pal = STYLE["blood_palette"]
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    if hasattr(mat, "surface_render_method"):
        mat.surface_render_method = "BLENDED"
    if hasattr(mat, "use_backface_culling"):
        mat.use_backface_culling = True

    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    bsdf.inputs["Roughness"].default_value = 0.09
    bsdf.inputs["Metallic"].default_value = 0.0
    if "Subsurface Weight" in bsdf.inputs:
        bsdf.inputs["Subsurface Weight"].default_value = 0.35
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = 1.0
    if "Coat Roughness" in bsdf.inputs:
        bsdf.inputs["Coat Roughness"].default_value = 0.05
    if "Emission Color" in bsdf.inputs:
        bsdf.inputs["Emission Color"].default_value = pal["membrane_glow"]
        bsdf.inputs["Emission Strength"].default_value = 0.55

    # Fresnel-driven thickness: thin/translucent across the stretched center, thick crimson at rim
    lw = nodes.new("ShaderNodeLayerWeight")
    lw.inputs["Blend"].default_value = 0.38

    col_ramp = nodes.new("ShaderNodeValToRGB")
    col_ramp.color_ramp.elements[0].position = 0.15
    col_ramp.color_ramp.elements[0].color = pal["membrane_thin"]
    col_ramp.color_ramp.elements[1].position = 0.78
    col_ramp.color_ramp.elements[1].color = pal["membrane_rim"]

    alpha_ramp = nodes.new("ShaderNodeValToRGB")
    alpha_ramp.color_ramp.elements[0].position = 0.08
    alpha_ramp.color_ramp.elements[0].color = (0.34, 0.34, 0.34, 1.0)
    alpha_ramp.color_ramp.elements[1].position = 0.72
    alpha_ramp.color_ramp.elements[1].color = (0.94, 0.94, 0.94, 1.0)

    links.new(lw.outputs["Facing"], col_ramp.inputs["Fac"])
    links.new(col_ramp.outputs["Color"], bsdf.inputs["Base Color"])
    links.new(lw.outputs["Facing"], alpha_ramp.inputs["Fac"])
    links.new(alpha_ramp.outputs["Color"], bsdf.inputs["Alpha"])

    # Fine stretched tissue bump
    coord = nodes.new("ShaderNodeTexCoord")
    noise = nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 9.5
    noise.inputs["Detail"].default_value = 6.0
    noise.inputs["Roughness"].default_value = 0.62
    bump = nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.14
    bump.inputs["Distance"].default_value = 0.04
    links.new(coord.outputs["Object"], noise.inputs["Vector"])
    links.new(noise.outputs["Fac"], bump.inputs["Height"])
    links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def build_materials():
    """Build wet crimson / translucent membrane / internal clot / glowing core materials."""
    pal = STYLE["blood_palette"]
    mats = boss_b29.build_blood_materials()
    mats["membrane"] = _make_translucent_membrane("aneurysm_membrane")
    mats["cavity_back"] = boss_b29._make_noisy_bsdf(
        "aneurysm_cavity_back",
        pal["clot_deep"],
        pal["cavity_fluid"],
        roughness=0.22,
        subsurface=0.12,
        emission_color=pal["cavity_fluid"],
        emission_strength=0.40,
        noise_scale=6.5,
        bump_strength=0.18,
        coat_weight=0.65,
    )
    mats["clot_internal"] = boss_b29._make_noisy_bsdf(
        "aneurysm_clot_internal",
        pal["clot_deep"],
        pal["clot_wet"],
        roughness=0.18,
        subsurface=0.05,
        noise_scale=9.5,
        bump_strength=0.38,
        coat_weight=0.80,
    )
    mats["vein_dark"] = boss_b29._make_noisy_bsdf(
        "aneurysm_vein_dark",
        pal["clot_deep"],
        pal["vein_dark"],
        roughness=0.20,
        emission_color=pal["vein_dark"],
        emission_strength=0.30,
        noise_scale=7.5,
        bump_strength=0.22,
        coat_weight=0.80,
    )
    mats["vein_stretched"] = boss_b29._make_emission(
        "aneurysm_vein_stretched", pal["vein_stretched"], 1.9
    )
    mats["core_vessel"] = boss_b29._make_noisy_bsdf(
        "aneurysm_core_vessel",
        pal["core_vessel"],
        pal["core_amber"],
        roughness=0.12,
        subsurface=0.30,
        emission_color=pal["core_vessel"],
        emission_strength=2.8,
        noise_scale=5.5,
        bump_strength=0.16,
        coat_weight=0.95,
    )
    mats["core_amber"] = boss_b29._make_emission("aneurysm_core_amber", pal["core_amber"], 4.6)
    mats["core_hot"] = boss_b29._make_emission("aneurysm_core_hot", pal["core_hot"], 6.5)
    return mats


def _ring_points(cx, cz, ry, rz, count=18, y_center=-0.04):
    """Build a closed elliptical ring in the Y-Z plane around the X axis."""
    pts = []
    for i in range(count):
        ang = (2.0 * math.pi * i) / float(count)
        py = y_center + math.cos(ang) * ry
        pz = cz + math.sin(ang) * rz
        px = cx + 0.03 * math.sin(ang * 2.0)
        pts.append((px, py, pz))
    return pts


def _surface_arc_points(x0, z0, x1, z1, bulge_z, radius_x=1.58, radius_y=1.18, radius_z=1.50, steps=7):
    """Generate a curved 3D vein hugging the front (-Y) surface of the swollen balloon."""
    pts = []
    for i in range(steps):
        t = i / float(steps - 1)
        px = x0 + (x1 - x0) * t
        pz = z0 + (z1 - z0) * t + bulge_z * math.sin(math.pi * t)
        # Project onto front (-Y) hemisphere of the ellipsoid
        nx = (px - 0.02) / radius_x
        nz = pz / radius_z
        inside = max(0.06, 1.0 - nx * nx - nz * nz)
        py = -radius_y * math.sqrt(inside) - 0.03
        pts.append((px, py, pz))
    return pts


def build_aneurysm_geometry(mats):
    """Build the deterministic 3D silhouette for Aneurysm (facing +X)."""
    geo = STYLE["geometry"]

    # 1. Rear-side dark crimson blood cavity shell (backs the translucent front wall so
    #    the silhouette stays rich and readable without hollowing out the alpha)
    _blob("CavityBackMain", (0.02, 0.34, 0.00), (1.46, 0.66, 1.38), mats["cavity_back"], 0.5, 0.06, 3)
    _blob("CavityBackDorsal", (-0.08, 0.32, 0.86), (0.98, 0.52, 0.70), mats["cavity_back"], 0.7, 0.07, 3)
    _blob("CavityBackVentral", (-0.06, 0.32, -0.86), (0.98, 0.52, 0.70), mats["cavity_back"], 0.9, 0.07, 3)

    # 2. Dark clotted blood masses visible inside the swollen vessel cavity
    for name, loc, scale, seed_off, wobble, subdiv in geo["internal_clots"]:
        _blob(name, loc, scale, mats["clot_internal"], seed_off, wobble, subdiv)

    # Dark coagulated clot strands tethering internal clots inside the cavity
    clot_strands = (
        [(-0.82, 0.02, 0.52), (-0.42, -0.10, 0.22), (-0.18, 0.04, -0.84)],
        [(0.62, 0.00, 0.48), (0.36, -0.10, -0.12), (0.48, 0.02, -0.74)],
        [(-0.76, 0.04, -0.44), (-0.28, -0.12, -0.52), (0.44, -0.04, -0.70)],
    )
    for idx, pts in enumerate(clot_strands):
        boss_b29._tube(f"ClotStrand_{idx}", pts, 0.052, mats["clot_internal"], bevel_res=3)

    # 3. Glowing weak-point vessel at the centre (clearly visible through the translucent wall)
    wx, wy, wz = geo["weak_point_center"]
    # Central pulsing arterial aneurysm core node
    _blob("WeakPointCore", (wx, wy, wz), (0.48, 0.36, 0.44), mats["core_vessel"], 30.1, 0.08, 3)
    _blob("WeakPointAmber", (wx + 0.02, wy - 0.14, wz), (0.31, 0.24, 0.29), mats["core_amber"], 31.2, 0.06, 3)
    _blob("WeakPointHot", (wx + 0.04, wy - 0.24, wz), (0.16, 0.14, 0.16), mats["core_hot"], 32.3, 0.04, 2)

    # Glowing arterial vessel trunks feeding into and out of the central weak point
    core_vessels = (
        # Main horizontal core vessel running through the centre
        ([(-1.25, -0.06, 0.06), (-0.52, -0.22, 0.08), (wx, wy - 0.08, wz), (0.68, -0.22, 0.02), (1.32, -0.12, 0.00)], 0.115),
        # Upper and lower glowing vessel loops branching off the central weak point
        ([(-0.68, -0.14, 0.48), (-0.22, -0.28, 0.34), (wx, wy - 0.10, wz), (0.42, -0.28, 0.30), (0.86, -0.14, 0.36)], 0.072),
        ([(-0.66, -0.14, -0.46), (-0.20, -0.28, -0.32), (wx, wy - 0.10, wz), (0.44, -0.28, -0.28), (0.86, -0.14, -0.34)], 0.072),
        # Vertical pulsing shunt vessels
        ([(wx - 0.04, wy - 0.12, wz + 0.18), (wx + 0.02, -0.32, 0.64), (wx - 0.06, -0.18, 1.02)], 0.056),
        ([(wx - 0.02, wy - 0.12, wz - 0.18), (wx + 0.04, -0.32, -0.62), (wx - 0.04, -0.18, -0.98)], 0.056),
    )
    for idx, (pts, rad) in enumerate(core_vessels):
        boss_b29._tube(f"CoreVessel_{idx}", pts, rad, mats["core_vessel"], bevel_res=3)
    # Bright amber highlight filaments right on the central weak-point core
    hot_filaments = (
        [(-0.46, -0.28, 0.06), (wx, wy - 0.20, wz), (0.52, -0.28, 0.02)],
        [(wx - 0.14, wy - 0.22, 0.28), (wx, wy - 0.22, wz), (wx + 0.16, wy - 0.22, -0.26)],
    )
    for idx, pts in enumerate(hot_filaments):
        boss_b29._tube(f"CoreFilament_{idx}", pts, 0.042, mats["core_amber"], bevel_res=3)

    # 4. Translucent swollen red vessel wall bulging like a balloon
    for name, loc, scale, seed_off, wobble, subdiv in geo["balloon_lobes"]:
        _blob(name, loc, scale, mats["membrane"], seed_off, wobble, subdiv)

    # 5. Thin stretched veined skin (branching capillary network stretched taut over the balloon)
    stretched_vein_specs = (
        # Primary taut arterial veins stretching across the balloon dome
        ((-1.42, 0.34), (1.36, 0.36), 0.72, 0.038, "vein_dark"),
        ((-1.42, -0.34), (1.36, -0.36), -0.72, 0.038, "vein_dark"),
        ((-1.36, 0.18), (1.28, 0.22), 0.36, 0.030, "vein_stretched"),
        ((-1.36, -0.18), (1.28, -0.22), -0.36, 0.030, "vein_stretched"),
        ((-1.18, 0.64), (1.06, 0.62), 0.66, 0.032, "vein_dark"),
        ((-1.18, -0.64), (1.06, -0.62), -0.66, 0.032, "vein_dark"),
        # Vertical / diagonal cross-capillaries showing balloon tension
        ((-0.72, 1.18), (-0.42, -1.16), -0.14, 0.024, "vein_dark"),
        ((0.46, 1.12), (0.62, -1.10), 0.12, 0.024, "vein_dark"),
        ((-0.24, 1.32), (0.28, 0.42), 0.12, 0.022, "vein_stretched"),
        ((-0.22, -1.30), (0.30, -0.40), -0.12, 0.022, "vein_stretched"),
        ((-0.94, 0.86), (-0.34, 0.28), 0.10, 0.020, "vein_stretched"),
        ((-0.92, -0.84), (-0.34, -0.26), -0.10, 0.020, "vein_stretched"),
        ((0.36, 0.36), (0.98, 0.78), 0.14, 0.020, "vein_stretched"),
        ((0.36, -0.36), (0.98, -0.76), -0.14, 0.020, "vein_stretched"),
    )
    for idx, ((x0, z0), (x1, z1), bulge_z, rad, mat_key) in enumerate(stretched_vein_specs):
        pts = _surface_arc_points(x0, z0, x1, z1, bulge_z)
        boss_b29._tube(f"SurfaceVein_{idx}", pts, rad, mats[mat_key], bevel_res=2)

    # 6. Rear (-X) arterial feeding trunk, muscular constriction cuffs, and trailing venous tendrils
    rx = geo["rear_stalk_x"]
    _blob("RearArteryBase", (rx + 0.04, 0.04, 0.00), (0.58, 0.56, 0.68), mats["wet_core"], 40.1, 0.11, 3)
    _blob("RearArteryCollar", (rx + 0.24, -0.02, 0.00), (0.34, 0.62, 0.82), mats["crust"], 41.2, 0.13, 3)
    boss_b29._tube(
        "RearCuffRingA",
        _ring_points(rx + 0.12, 0.0, 0.56, 0.74, count=18),
        0.11,
        mats["crust"],
        cyclic=True,
        bevel_res=3,
    )
    boss_b29._tube(
        "RearCuffRingB",
        _ring_points(rx - 0.18, 0.0, 0.48, 0.62, count=18),
        0.095,
        mats["collar"],
        cyclic=True,
        bevel_res=3,
    )
    rear_tendrils = (
        ([(rx - 0.12, 0.02, 0.44), (rx - 0.56, -0.04, 0.74), (rx - 0.86, 0.00, 0.58)], 0.105),
        ([(rx - 0.18, 0.00, 0.14), (rx - 0.64, -0.06, 0.22), (rx - 0.92, 0.00, 0.10)], 0.115),
        ([(rx - 0.18, 0.00, -0.14), (rx - 0.64, -0.06, -0.22), (rx - 0.92, 0.00, -0.10)], 0.115),
        ([(rx - 0.12, 0.02, -0.44), (rx - 0.56, -0.04, -0.74), (rx - 0.86, 0.00, -0.58)], 0.105),
    )
    for idx, (pts, rad) in enumerate(rear_tendrils):
        boss_b29._tube(f"RearVessel_{idx}", pts, rad, mats["tendril"], bevel_res=3)

    # 7. Forward-facing (+X) pressurized arterial valve-nozzle and swept vessel clasps
    fx = geo["fore_nozzle_x"]
    _blob("ForeArteryNeck", (fx - 0.12, 0.00, 0.00), (0.56, 0.54, 0.64), mats["wet_core"], 50.1, 0.10, 3)
    boss_b29._tube(
        "ForeCuffRing",
        _ring_points(fx - 0.18, 0.0, 0.56, 0.72, count=18),
        0.115,
        mats["crust"],
        cyclic=True,
        bevel_res=3,
    )
    # Flared arterial valve rim canted slightly toward camera so nozzle opening reads clearly
    valve_pts = []
    for i in range(20):
        ang = (2.0 * math.pi * i) / 20.0
        px = fx + 0.26 + 0.16 * math.cos(ang)
        py = -0.24 * math.cos(ang) - 0.12
        pz = 0.46 * math.sin(ang)
        valve_pts.append((px, py, pz))
    boss_b29._tube("ForeValveOuter", valve_pts, 0.145, mats["crust"], cyclic=True, bevel_res=4)

    valve_inner_pts = []
    for i in range(20):
        ang = (2.0 * math.pi * i) / 20.0
        px = fx + 0.30 + 0.12 * math.cos(ang)
        py = -0.18 * math.cos(ang) - 0.16
        pz = 0.32 * math.sin(ang)
        valve_inner_pts.append((px, py, pz))
    boss_b29._tube("ForeValveInner", valve_inner_pts, 0.085, mats["wet_core"], cyclic=True, bevel_res=4)

    # Glowing pressurized lumen inside the forward nozzle
    _blob("ForeLumenGlow", (fx + 0.18, -0.14, 0.00), (0.28, 0.22, 0.28), mats["core_vessel"], 52.1, 0.06, 3)
    _blob("ForeLumenHot", (fx + 0.28, -0.24, 0.00), (0.14, 0.12, 0.15), mats["core_hot"], 53.2, 0.04, 2)

    # Forward-pointing dorsal/ventral arterial clasps and bone-amber pressure spurs (+X)
    for side, tag in ((1.0, "Top"), (-1.0, "Bot")):
        boss_b29._spur(
            f"ForeValveHorn_{tag}",
            (fx + 0.44, -0.10, side * 0.40),
            0.16,
            0.66,
            (1.0, 0.0, -side * 0.24),
            mats["crust"],
            vertices=12,
        )
        boss_b29._spur(
            f"ForeBrowSpur_{tag}",
            (1.16, -0.10, side * 0.96),
            0.14,
            0.54,
            (0.86, 0.0, side * 0.46),
            mats["spur"],
            vertices=12,
        )
        # Dorsal / ventral dark scab-crust anchor caps gripping the swollen balloon poles
        _blob(
            f"PoleCap_{tag}",
            (-0.18, -0.16, side * 1.48),
            (0.68, 0.40, 0.28),
            mats["crust"],
            60.0 + side * 2.5,
            0.14,
            3,
        )
        # Small arterial branch stubs protruding from top/bottom poles
        boss_b29._tube(
            f"PoleStub_{tag}",
            [
                (-0.22, -0.04, side * 1.44),
                (-0.42, -0.08, side * 1.72),
                (-0.62, -0.04, side * 1.84),
            ],
            0.11,
            mats["tendril"],
            bevel_res=3,
        )

    # 8. Bile-amber pressure pustules nestled along vessel cuffs and stretched seams
    for idx, (gx, gy, gz, gr) in enumerate(geo["bile_pustules"]):
        _blob(
            f"BilePustule_{idx}",
            (gx, gy, gz),
            (gr * 1.12, gr * 0.65, gr * 0.94),
            mats["bile_glint"],
            80.0 + idx * 1.9,
            0.04,
            2,
        )


def add_lights():
    """Set up blood-level directional lighting plus an internal warm glow inside the balloon."""
    boss_b29.add_lights("blood")
    sh = STYLE["shading"]
    cdata = bpy.data.lights.new("CoreInternalGlow", "POINT")
    cdata.energy = sh["core_point_energy"]
    cdata.color = sh["core_point_color"]
    cobj = bpy.data.objects.new("CoreInternalGlow", cdata)
    cobj.location = sh["core_point_loc"]
    bpy.context.collection.objects.link(cobj)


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
    w, h = ASSETS["boss_aneurysm"]["size"]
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
    build_aneurysm_geometry(mats)
    add_lights()
    add_ortho_camera()
    configure_render(out_path)
    print(f"[level3-b44] rendering blood -> {out_path}", flush=True)
    bpy.ops.render.render(write_still=True)
    boss_b29.apply_silhouette_outline(out_path, "blood")


def build_contact_sheet():
    """Assemble contact sheet showing boss_aneurysm at 1x (280x250) and 2x (560x500)."""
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
    print(f"[level3-b44] wrote contact sheet -> {contact_path()}", flush=True)


def main():
    t0 = time.monotonic()
    os.makedirs(LEVEL3_OUT, exist_ok=True)
    os.makedirs(LEVEL1_EXTRAS_OUT, exist_ok=True)
    out_l3 = blood_path()
    out_l1 = extras_path()
    render_blood_sprite(out_l3)
    shutil.copy2(out_l3, out_l1)
    print(f"[level3-b44] copied identical sprite -> {out_l1}", flush=True)
    build_contact_sheet()
    elapsed = time.monotonic() - t0
    print(f"[level3-b44] complete in {elapsed:.2f}s", flush=True)


if __name__ == "__main__":
    main()
