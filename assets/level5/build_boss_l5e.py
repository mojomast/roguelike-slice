"""Procedural Level 5 biomechanical boss 'Forge Core' (ART-BOS-L5E).

Builds:
  - assets/level5/boss_forge_core.png (360x320, RGBA 8-bit, facing +X):
      Exposed biomechanical furnace core glowing green-amber, ringed by heavy
      chrome pistons, oxidised copper manifolds, coolant valves, ribbed ivory
      bone arches, wet crimson sinew, and flared steam vents. Built with a bold
      silhouette, thick readable forms, and clear negative space to sit cleanly
      alongside the neon protagonist.
  - assets/level1/extras/boss_forge_core.png (360x320, RGBA 8-bit, facing +X):
      Identical copy of the Forge Core sprite so the `boss_forge_core` key
      resolves in `neon_synthwave` as well as Level 5.
  - assets/level5/boss_l5e_contact.png (1344x760, RGBA 8-bit):
      Contact sheet showing `boss_forge_core.png` at 1x (360x320) and
      2x (720x640) scale.

Imports shared palette and helper utilities from
`assets/level1/_shared/neon_style.py`, `assets/level1/extras/build.py`,
and `assets/level3/build_boss_b29.py` without modifying them.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level5/build_boss_l5e.py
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

SEED = 5501
AREA = "level5_boss_l5e"

LEVEL5_OUT = os.environ.get("LEVEL5_OUT") or SCRIPT_DIR
LEVEL1_EXTRAS_OUT = os.environ.get("LEVEL1_EXTRAS_OUT") or L1_EXTRAS_DIR

ASSETS = {
    "boss_forge_core": {"kind": "sprite", "size": (360, 320)},
}

# Data-driven style, lighting, camera, and geometry parameters.
STYLE = {
    "biomech_palette": {
        "void": (0.014, 0.012, 0.016, 1.0),
        "outline": (0.018, 0.014, 0.020, 1.0),
        "iron_dark": (0.065, 0.068, 0.078, 1.0),
        "iron_mid": (0.16, 0.17, 0.19, 1.0),
        "chrome_bright": (0.86, 0.90, 0.94, 1.0),
        "chrome_shadow": (0.34, 0.40, 0.46, 1.0),
        "copper_base": (0.54, 0.24, 0.11, 1.0),
        "copper_dark": (0.20, 0.085, 0.045, 1.0),
        "patina_teal": (0.16, 0.50, 0.42, 1.0),
        "patina_dark": (0.06, 0.22, 0.19, 1.0),
        "bone_ivory": (0.84, 0.77, 0.60, 1.0),
        "bone_aged": (0.38, 0.31, 0.22, 1.0),
        "sinew_dark": (0.20, 0.024, 0.036, 1.0),
        "sinew_wet": (0.58, 0.075, 0.095, 1.0),
        "furnace_amber": (1.00, 0.58, 0.06, 1.0),
        "furnace_hot": (1.00, 0.95, 0.56, 1.0),
        "glow_green": (0.34, 0.96, 0.24, 1.0),
        "glow_chartreuse": (0.76, 1.00, 0.18, 1.0),
    },
    "neon": copy.deepcopy(neon_style.STYLE),
    "render": {
        "engine": "BLENDER_EEVEE_NEXT",
        "samples": 8,
        "resolution_percentage": 100,
    },
    "shading": {
        "world_color": (0.016, 0.018, 0.020, 1.0),
        "world_strength": 0.42,
        "key_energy": 4.2,
        "key_color": (1.00, 0.92, 0.78),
        "fill_energy": 1.8,
        "fill_color": (0.38, 0.86, 0.62),
        "rim_energy": 2.6,
        "rim_color": (1.00, 0.68, 0.26),
        "core_point_energy": 135.0,
        "core_point_color": (0.95, 0.86, 0.28),
        "core_point_loc": (0.12, -2.20, 0.00),
        "spec_point_energy": 110.0,
        "spec_point_color": (0.82, 0.96, 1.00),
        "spec_point_loc": (-1.40, -4.20, 2.40),
    },
    "camera": {
        "distance": 18.0,
        "frame_width": 6.40,
        "margin": 1.05,
        "xcenter": 0.0,
        "zcenter": 0.0,
    },
    "outline": {
        "radius_px": 2,
    },
    "geometry": {
        "core_center": (0.14, -0.05, 0.0),
        "core_outer_radius": 0.98,
        "core_amber_radius": 0.74,
        "core_hot_radius": 0.42,
        # 6 heavy chrome pistons ringed around the exposed furnace core:
        # (angle_deg, inner_r, outer_r, rod_radius, sleeve_radius, has_valve)
        "pistons": (
            (52.0, 0.96, 2.34, 0.145, 0.27, True),
            (108.0, 0.96, 2.38, 0.145, 0.28, True),
            (156.0, 0.98, 2.46, 0.155, 0.29, False),
            (-156.0, 0.98, 2.46, 0.155, 0.29, False),
            (-108.0, 0.96, 2.38, 0.145, 0.28, True),
            (-52.0, 0.96, 2.34, 0.145, 0.27, True),
        ),
        # Flared dorsal & ventral steam vents: (loc, direction, base_r, tip_r, length)
        "steam_vents": (
            ((-1.25, 0.10, 1.98), (-0.42, 0.0, 0.91), 0.26, 0.36, 0.92),
            ((-1.25, 0.10, -1.98), (-0.42, 0.0, -0.91), 0.26, 0.36, 0.92),
            ((0.76, 0.14, 1.92), (0.36, 0.0, 0.93), 0.22, 0.30, 0.78),
            ((0.76, 0.14, -1.92), (0.36, 0.0, -0.93), 0.22, 0.30, 0.78),
        ),
        # Coolant valve wheel hubs placed on the copper manifolds: (x, y, z, radius)
        "coolant_valves": (
            (-1.58, -0.58, 1.06, 0.34),
            (-1.58, -0.58, -1.06, 0.34),
            (-0.46, -0.66, 1.72, 0.30),
            (-0.46, -0.66, -1.72, 0.30),
        ),
    },
    "contact_sheet": {
        "size": (1344, 760),
        "margin": 44,
        "panel_gap": 28,
        "left_panel_width": 436,
    },
}


def level5_path():
    return os.path.join(LEVEL5_OUT, "boss_forge_core.png")


def extras_path():
    return os.path.join(LEVEL1_EXTRAS_OUT, "boss_forge_core.png")


def contact_path():
    return os.path.join(LEVEL5_OUT, "boss_l5e_contact.png")


def reset_scene():
    scene = bpy.context.scene
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for datablocks in (
        bpy.data.meshes,
        bpy.data.curves,
        bpy.data.cameras,
        bpy.data.lights,
        bpy.data.materials,
    ):
        for block in list(datablocks):
            datablocks.remove(block)
    scene.camera = None
    if scene.world:
        scene.world.use_nodes = True
        bg = scene.world.node_tree.nodes.get("Background")
        if bg:
            bg.inputs["Color"].default_value = STYLE["shading"]["world_color"]
            bg.inputs["Strength"].default_value = STYLE["shading"]["world_strength"]
    return scene


def build_materials():
    """Build biomechanical furnace materials: chrome, oxidised copper, bone, wet sinew, green-amber core."""
    pal = STYLE["biomech_palette"]
    return {
        "iron": boss_b29._make_noisy_bsdf(
            "forge_iron",
            pal["iron_dark"],
            pal["iron_mid"],
            roughness=0.38,
            metallic=0.78,
            noise_scale=7.5,
            bump_strength=0.22,
            coat_weight=0.15,
        ),
        "chrome": boss_b29._make_noisy_bsdf(
            "forge_chrome",
            pal["chrome_shadow"],
            pal["chrome_bright"],
            roughness=0.12,
            metallic=0.96,
            noise_scale=9.0,
            bump_strength=0.04,
            coat_weight=0.85,
        ),
        "copper_oxidised": boss_b29._make_noisy_bsdf(
            "forge_copper_oxidised",
            pal["copper_base"],
            pal["patina_teal"],
            roughness=0.34,
            metallic=0.68,
            noise_scale=5.2,
            bump_strength=0.26,
            coat_weight=0.20,
        ),
        "copper_dark": boss_b29._make_noisy_bsdf(
            "forge_copper_dark",
            pal["copper_dark"],
            pal["patina_dark"],
            roughness=0.42,
            metallic=0.62,
            noise_scale=6.0,
            bump_strength=0.28,
        ),
        "bone": boss_b29._make_noisy_bsdf(
            "forge_bone",
            pal["bone_aged"],
            pal["bone_ivory"],
            roughness=0.36,
            metallic=0.04,
            subsurface=0.05,
            noise_scale=5.8,
            bump_strength=0.24,
            coat_weight=0.18,
        ),
        "sinew": boss_b29._make_noisy_bsdf(
            "forge_sinew",
            pal["sinew_dark"],
            pal["sinew_wet"],
            roughness=0.16,
            subsurface=0.22,
            emission_color=pal["sinew_dark"],
            emission_strength=0.18,
            noise_scale=6.5,
            bump_strength=0.24,
            coat_weight=0.90,
        ),
        "furnace_outer": boss_b29._make_noisy_bsdf(
            "forge_furnace_outer",
            pal["glow_green"],
            pal["furnace_amber"],
            roughness=0.14,
            emission_color=pal["glow_chartreuse"],
            emission_strength=2.6,
            noise_scale=4.5,
            bump_strength=0.10,
            coat_weight=0.85,
        ),
        "furnace_amber": boss_b29._make_emission(
            "forge_furnace_amber", pal["furnace_amber"], 4.6
        ),
        "furnace_hot": boss_b29._make_emission(
            "forge_furnace_hot", pal["furnace_hot"], 6.8
        ),
        "glow_green": boss_b29._make_emission(
            "forge_glow_green", pal["glow_green"], 4.2
        ),
        "glow_chartreuse": boss_b29._make_emission(
            "forge_glow_chartreuse", pal["glow_chartreuse"], 4.8
        ),
    }


def _blob(name, loc, scale, material, seed_offset, wobble=0.08, subdivisions=3):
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


def _cylinder(name, p0, p1, radius, material, vertices=18):
    v0 = Vector(p0)
    v1 = Vector(p1)
    diff = v1 - v0
    length = diff.length
    if length < 1e-5:
        return None
    mid = (v0 + v1) * 0.5
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=vertices, radius=radius, depth=length, location=mid
    )
    obj = bpy.context.object
    obj.name = name
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = diff.normalized().to_track_quat("Z", "Y")
    obj.data.materials.append(material)
    boss_b29._smooth(obj)
    return obj


def _cone_frustum(name, loc, direction, r1, r2, length, material, vertices=18):
    bpy.ops.mesh.primitive_cone_add(
        vertices=vertices, radius1=r1, radius2=r2, depth=length, location=loc
    )
    obj = bpy.context.object
    obj.name = name
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = Vector(direction).normalized().to_track_quat("Z", "Y")
    obj.data.materials.append(material)
    boss_b29._smooth(obj)
    return obj


def _torus_xz(name, center, major_r, minor_r, material, segs=28):
    """Build a closed ring in the X-Z plane facing the side camera (-Y)."""
    cx, cy, cz = center
    pts = []
    for i in range(segs):
        ang = (2.0 * math.pi * i) / float(segs)
        pts.append((cx + math.cos(ang) * major_r, cy, cz + math.sin(ang) * major_r))
    return boss_b29._tube(name, pts, minor_r, material, cyclic=True, bevel_res=3)


def _arc_xz(name, center, radius, deg_start, deg_end, tube_r, material, steps=12):
    """Build an open curved arch in the X-Z plane."""
    cx, cy, cz = center
    pts = []
    for i in range(steps):
        t = i / float(steps - 1)
        ang = math.radians(deg_start + (deg_end - deg_start) * t)
        pts.append((cx + math.cos(ang) * radius, cy, cz + math.sin(ang) * radius))
    return boss_b29._tube(name, pts, tube_r, material, cyclic=False, bevel_res=3)


def _build_valve_wheel(name, cx, cy, cz, radius, mats):
    """Build a chunky oxidised-copper and chrome coolant valve wheel."""
    # Outer valve rim
    _torus_xz(name + "_Rim", (cx, cy, cz), radius, radius * 0.24, mats["copper_oxidised"], segs=18)
    # Central chrome hub nut
    _cylinder(
        name + "_Hub",
        (cx, cy + 0.16, cz),
        (cx, cy - 0.18, cz),
        radius * 0.34,
        mats["chrome"],
        vertices=12,
    )
    # Glowing green pressure indicator dot at valve center
    _blob(
        name + "_Glow",
        (cx, cy - 0.20, cz),
        (radius * 0.22, radius * 0.12, radius * 0.22),
        mats["glow_green"],
        cx * 3.1 + cz * 2.3,
        wobble=0.02,
        subdivisions=2,
    )
    # 4 thick spokes
    for s in range(4):
        ang = math.radians(s * 45.0 + 22.5)
        dx = math.cos(ang) * radius * 0.92
        dz = math.sin(ang) * radius * 0.92
        _cylinder(
            f"{name}_Spoke_{s}",
            (cx - dx, cy, cz - dz),
            (cx + dx, cy, cz + dz),
            radius * 0.11,
            mats["iron"],
            vertices=10,
        )


def build_forge_core_geometry(mats):
    """Build the deterministic 3D silhouette for Forge Core (facing +X)."""
    geo = STYLE["geometry"]
    cx, cy, cz = geo["core_center"]

    # 1. Dark recessed furnace chamber backing (anchors the silhouette cleanly without clutter)
    _blob("ChamberBack", (cx - 0.12, 0.56, cz), (1.42, 0.52, 1.38), mats["iron"], 1.1, 0.04, 3)
    _blob("RearBoilerCore", (-1.18, 0.38, 0.0), (0.98, 0.62, 1.12), mats["copper_dark"], 2.3, 0.06, 3)

    # 2. Exposed glowing biomechanical furnace core (green-amber outer, amber mid, hot center)
    r_out = geo["core_outer_radius"]
    r_amb = geo["core_amber_radius"]
    r_hot = geo["core_hot_radius"]
    _blob(
        "FurnaceOuter",
        (cx, cy, cz),
        (r_out, 0.62, r_out * 0.96),
        mats["furnace_outer"],
        10.1,
        0.05,
        3,
    )
    _blob(
        "FurnaceAmber",
        (cx + 0.05, cy - 0.32, cz),
        (r_amb, 0.42, r_amb * 0.94),
        mats["furnace_amber"],
        11.2,
        0.04,
        3,
    )
    _blob(
        "FurnaceHotHeart",
        (cx + 0.10, cy - 0.54, cz),
        (r_hot, 0.24, r_hot * 0.92),
        mats["furnace_hot"],
        12.3,
        0.03,
        2,
    )

    # Thick oxidised copper containment collar framing the exposed core
    _torus_xz("CoreContainmentRing", (cx, cy - 0.10, cz), 1.24, 0.19, mats["copper_oxidised"], segs=32)
    _torus_xz("CoreInnerBezel", (cx, cy - 0.28, cz), 1.06, 0.085, mats["chrome"], segs=28)

    # 3. Bold ribbed ivory bone cage bars arching across the furnace (few thick lines, open negative space)
    for idx, (z_off, x_shift) in enumerate(((0.56, -0.06), (-0.56, -0.06))):
        boss_b29._tube(
            f"CoreBoneRib_{idx}",
            [
                (cx - 0.92, cy - 0.36, z_off * 1.05),
                (cx + x_shift, cy - 0.82, z_off * 0.88),
                (cx + 0.88, cy - 0.36, z_off * 0.98),
            ],
            0.105,
            mats["bone"],
            bevel_res=3,
        )

    # 4. Outer oxidised-copper & iron structural horseshoe manifold wrapping the rear/top/bottom
    #    (leaves the forward +X lane cleanly open to the glowing furnace core)
    _arc_xz("OuterCopperArch", (cx, 0.08, cz), 2.02, 54.0, 306.0, 0.28, mats["copper_oxidised"], steps=18)
    _arc_xz("OuterIronSpine", (cx - 0.14, 0.24, cz), 2.26, 78.0, 282.0, 0.22, mats["iron"], steps=16)

    # 5. Thick wet crimson sinew bundles fusing the organic ribs to the mechanical housing
    sinew_paths = (
        [(-1.72, -0.18, 1.18), (-1.10, -0.44, 0.72), (-0.64, -0.34, 0.24)],
        [(-1.72, -0.18, -1.18), (-1.10, -0.44, -0.72), (-0.64, -0.34, -0.24)],
        [(-0.34, -0.22, 1.88), (0.28, -0.42, 1.48), (0.94, -0.28, 1.18)],
        [(-0.34, -0.22, -1.88), (0.28, -0.42, -1.48), (0.94, -0.28, -1.18)],
        [(-1.98, 0.06, 0.56), (-1.48, -0.22, 0.0), (-1.98, 0.06, -0.56)],
    )
    for idx, pts in enumerate(sinew_paths):
        boss_b29._tube(f"WetSinew_{idx}", pts, 0.165, mats["sinew"], bevel_res=3)

    # 6. Six heavy radial chrome pistons ringed around the furnace core
    for idx, (deg, r_in, r_out_p, rod_r, sleeve_r, has_valve) in enumerate(geo["pistons"]):
        ang = math.radians(deg)
        dx, dz = math.cos(ang), math.sin(ang)
        p_in = (cx + dx * r_in, -0.18, cz + dz * r_in)
        p_mid = (cx + dx * (r_in + (r_out_p - r_in) * 0.44), -0.18, cz + dz * (r_in + (r_out_p - r_in) * 0.44))
        p_out = (cx + dx * r_out_p, -0.14, cz + dz * r_out_p)
        p_cap = (cx + dx * (r_out_p + 0.18), -0.14, cz + dz * (r_out_p + 0.18))

        # Gleaming chrome piston rod plunging into the furnace collar
        _cylinder(f"PistonRod_{idx}", p_in, p_out, rod_r, mats["chrome"], vertices=16)
        # Heavy outer iron/copper hydraulic cylinder sleeve
        _cylinder(f"PistonSleeve_{idx}", p_mid, p_out, sleeve_r, mats["iron"], vertices=16)
        # Oxidised copper end-cap & pressure collar
        _cylinder(f"PistonCap_{idx}", p_out, p_cap, sleeve_r * 1.16, mats["copper_oxidised"], vertices=16)
        # Bright green-amber pressure ring around the piston collar
        p_glow0 = (cx + dx * (r_in + (r_out_p - r_in) * 0.40), -0.18, cz + dz * (r_in + (r_out_p - r_in) * 0.40))
        p_glow1 = (cx + dx * (r_in + (r_out_p - r_in) * 0.50), -0.18, cz + dz * (r_in + (r_out_p - r_in) * 0.50))
        glow_mat = mats["glow_green"] if idx % 2 == 0 else mats["glow_chartreuse"]
        _cylinder(f"PistonGlowRing_{idx}", p_glow0, p_glow1, sleeve_r * 1.08, glow_mat, vertices=16)

        # Optional small brass/chrome pressure cap bolt
        if has_valve:
            _blob(
                f"PistonBolt_{idx}",
                (cx + dx * (r_out_p + 0.24), -0.16, cz + dz * (r_out_p + 0.24)),
                (0.14, 0.14, 0.14),
                mats["chrome"],
                30.0 + idx,
                wobble=0.0,
                subdivisions=2,
            )

    # 7. Forward-facing (+X) biomechanical furnace baffle jaws (bone + oxidised copper)
    #    Creates an unmistakable forward-facing boss silhouette with a clear firing lane to the core
    for side, tag in ((1.0, "Top"), (-1.0, "Bot")):
        # Swept ivory bone jaw arch curving forward (+X) above and below the core
        boss_b29._tube(
            f"ForeBoneJaw_{tag}",
            [
                (0.32, -0.22, side * 1.62),
                (1.42, -0.26, side * 1.38),
                (2.38, -0.18, side * 0.86),
                (2.74, -0.12, side * 0.52),
            ],
            0.20,
            mats["bone"],
            bevel_res=3,
        )
        # Forward oxidised copper shroud plating reinforcing each jaw
        _blob(
            f"ForeCopperGuard_{tag}",
            (1.66, -0.04, side * 1.18),
            (0.68, 0.34, 0.34),
            mats["copper_oxidised"],
            40.0 + side * 2.0,
            0.06,
            3,
        )
        # Heavy chrome emitter barrel tucked under each jaw pointing straight +X
        _cylinder(
            f"ForeChromeBarrel_{tag}",
            (1.36, -0.34, side * 0.92),
            (2.48, -0.34, side * 0.72),
            0.13,
            mats["chrome"],
            vertices=16,
        )
        # Glowing green-amber muzzle tip
        _blob(
            f"ForeMuzzleGlow_{tag}",
            (2.50, -0.34, side * 0.72),
            (0.14, 0.11, 0.14),
            mats["glow_chartreuse"],
            45.0 + side,
            0.02,
            2,
        )
        # Sharp forward bone fang/horn tip
        boss_b29._spur(
            f"ForeBoneHorn_{tag}",
            (2.78, -0.12, side * 0.52),
            0.18,
            0.62,
            (0.95, 0.0, -side * 0.30),
            mats["bone"],
            vertices=12,
        )
        # Heavy curved dorsal/ventral bone spine crest along the rear shoulders
        boss_b29._tube(
            f"RearBoneCrest_{tag}",
            [
                (-0.46, -0.16, side * 2.10),
                (-1.46, -0.18, side * 1.78),
                (-2.22, -0.08, side * 1.06),
            ],
            0.18,
            mats["bone"],
            bevel_res=3,
        )

    # 8. Flared steam vents on upper and lower shoulders with glowing internal heat slits
    for idx, (loc, direction, r1, r2, length) in enumerate(geo["steam_vents"]):
        _cone_frustum(f"SteamVent_{idx}", loc, direction, r1, r2, length, mats["copper_dark"], vertices=16)
        dvec = Vector(direction).normalized()
        tip = Vector(loc) + dvec * (length * 0.46)
        _cone_frustum(
            f"SteamVentLip_{idx}",
            (tip.x, tip.y, tip.z),
            direction,
            r2 * 1.02,
            r2 * 1.12,
            0.14,
            mats["chrome"],
            vertices=16,
        )
        _blob(
            f"SteamVentGlow_{idx}",
            (tip.x, tip.y - 0.12, tip.z),
            (r2 * 0.62, 0.16, r2 * 0.48),
            mats["glow_green"],
            60.0 + idx,
            0.03,
            2,
        )

    # 9. Chunky coolant valve wheels & rear coolant sight-tubes
    for idx, (vx, vy, vz, vr) in enumerate(geo["coolant_valves"]):
        _build_valve_wheel(f"CoolantValve_{idx}", vx, vy, vz, vr, mats)

    # Rear (-X) heavy exhaust counterweight & glowing green coolant reservoir manifold
    _blob("RearExhaustBlock", (-2.26, 0.06, 0.0), (0.46, 0.52, 0.72), mats["iron"], 70.0, 0.04, 3)
    _cylinder("RearCoolantTube", (-2.38, -0.34, -0.58), (-2.38, -0.34, 0.58), 0.16, mats["glow_green"], vertices=16)
    for z_cap in (-0.64, 0.0, 0.64):
        _cylinder(
            f"RearCoolantBand_{z_cap:+.2f}",
            (-2.38, -0.34, z_cap - 0.08),
            (-2.38, -0.34, z_cap + 0.08),
            0.22,
            mats["chrome"],
            vertices=16,
        )


def add_lights():
    """Set up upper-left key light, patina fill, warm furnace rim, and metallic specular accent."""
    sh = STYLE["shading"]

    def _sun(name, energy, col, rot):
        data = bpy.data.lights.new(name, "SUN")
        data.energy = energy
        data.color = col
        obj = bpy.data.objects.new(name, data)
        obj.rotation_euler = rot
        bpy.context.collection.objects.link(obj)

    _sun("KeySun", sh["key_energy"], sh["key_color"], (math.radians(32), math.radians(-28), math.radians(-18)))
    _sun("FillSun", sh["fill_energy"], sh["fill_color"], (math.radians(-26), math.radians(34), math.radians(24)))
    _sun("RimSun", sh["rim_energy"], sh["rim_color"], (math.radians(62), math.radians(20), math.radians(142)))

    for name, energy, col, loc in (
        ("CoreFurnaceGlow", sh["core_point_energy"], sh["core_point_color"], sh["core_point_loc"]),
        ("ChromeSpecLight", sh["spec_point_energy"], sh["spec_point_color"], sh["spec_point_loc"]),
    ):
        pdata = bpy.data.lights.new(name, "POINT")
        pdata.energy = energy
        pdata.color = col
        pobj = bpy.data.objects.new(name, pdata)
        pobj.location = loc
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
    w, h = ASSETS["boss_forge_core"]["size"]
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
    """Composite a crisp 2-px dark biomechanical ink outline around the rendered silhouette."""
    arr = extras_build.image_array(path)
    radius = STYLE["outline"]["radius_px"]
    alpha = arr[..., 3]
    solid = np.clip((alpha - 0.10) / 0.45, 0.0, 1.0)
    dilated = boss_b29._dilate_mask(solid, radius)

    out = arr.copy()
    out_col = np.array(STYLE["biomech_palette"]["outline"][:3], dtype=np.float32)
    fg_a = arr[..., 3:4]
    bg_a = dilated[..., None]
    combined_a = np.clip(fg_a + bg_a * (1.0 - fg_a), 0.0, 1.0)
    safe_a = np.where(combined_a > 1e-5, combined_a, 1.0)
    out[..., :3] = (
        arr[..., :3] * fg_a + out_col[None, None, :] * bg_a * (1.0 - fg_a)
    ) / safe_a
    out[..., 3:4] = combined_a
    extras_build.write_image(path, out)


def render_forge_core(out_path):
    reset_scene()
    mats = build_materials()
    build_forge_core_geometry(mats)
    add_lights()
    add_ortho_camera()
    configure_render(out_path)
    print(f"[level5-l5e] rendering Forge Core -> {out_path}", flush=True)
    bpy.ops.render.render(write_still=True)
    apply_biomech_outline(out_path)


def build_contact_sheet():
    """Assemble contact sheet showing boss_forge_core.png at 1x (360x320) and 2x (720x640)."""
    cfg = STYLE["contact_sheet"]
    width, height = cfg["size"]
    margin = cfg["margin"]
    gap = cfg["panel_gap"]
    left_w = cfg["left_panel_width"]

    canvas = np.zeros((height, width, 4), dtype=np.float32)

    # Dark oxidised-foundry backdrop gradient (dark teal-slate to warm iron-charcoal)
    t = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    bg_bot = np.array((0.022, 0.026, 0.028), dtype=np.float32)
    bg_top = np.array((0.048, 0.058, 0.052), dtype=np.float32)
    canvas[..., :3] = bg_bot * (1.0 - t) + bg_top * t
    canvas[..., 3] = 1.0

    # Subtle foundry grid lines
    for y in range(44, height - 32, 64):
        canvas[y : y + 1, :, :3] += np.array((0.020, 0.036, 0.030), dtype=np.float32)

    left_x0 = margin
    left_x1 = margin + left_w
    right_x0 = left_x1 + gap
    right_x1 = width - margin
    panel_y0 = 44
    panel_y1 = height - 44

    extras_build.draw_rect(canvas, left_x0, panel_y0, left_x1, panel_y1, (0.0, 0.0, 0.0, 0.34))
    extras_build.draw_rect(canvas, right_x0, panel_y0, right_x1, panel_y1, (0.0, 0.0, 0.0, 0.34))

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

    # Oxidised-patina top trim and furnace-amber bottom trim on both panels
    patina_bar = np.array(STYLE["biomech_palette"]["patina_teal"][:3], dtype=np.float32)
    amber_bar = np.array(STYLE["biomech_palette"]["furnace_amber"][:3], dtype=np.float32)
    canvas[panel_y0 - 2 : panel_y0, left_x0:left_x1, :3] = patina_bar
    canvas[panel_y1 : panel_y1 + 2, left_x0:left_x1, :3] = amber_bar
    canvas[panel_y0 - 2 : panel_y0, right_x0:right_x1, :3] = patina_bar
    canvas[panel_y1 : panel_y1 + 2, right_x0:right_x1, :3] = amber_bar

    extras_build.write_image(contact_path(), canvas)
    print(f"[level5-l5e] wrote contact sheet -> {contact_path()}", flush=True)


def main():
    t0 = time.monotonic()
    os.makedirs(LEVEL5_OUT, exist_ok=True)
    os.makedirs(LEVEL1_EXTRAS_OUT, exist_ok=True)
    out_l5 = level5_path()
    out_l1 = extras_path()
    render_forge_core(out_l5)
    shutil.copy2(out_l5, out_l1)
    print(f"[level5-l5e] copied identical sprite -> {out_l1}", flush=True)
    build_contact_sheet()
    elapsed = time.monotonic() - t0
    print(f"[level5-l5e] complete in {elapsed:.2f}s", flush=True)


if __name__ == "__main__":
    main()
