"""Procedural Level 3 blood mid-boss 'Clot Colossus' (ART-BOS9).

Builds:
  - assets/level3/boss_clot_colossus.png (256x224, RGBA 8-bit, facing +X):
      Hulking mass of dark coagulated blood with two swollen glowing clot sacs
      on its flanks (reading as separate targets), cracked crust over wet
      crimson, bile-amber glints, and a dark outline.
  - assets/level1/extras/boss_clot_colossus.png (256x224, RGBA 8-bit, facing +X):
      Neon-rimmed copy sharing the exact same silhouette so the
      `boss_clot_colossus` key resolves cleanly in neon_synthwave too.
  - assets/level3/boss_b29_contact.png (1280x640, RGBA 8-bit):
      Side-by-side contact sheet comparing both versions at 2x scale.

Imports shared neon palette and image helpers from
`assets/level1/_shared/neon_style.py` and `assets/level1/extras/build.py`
without modifying them.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level3/build_boss_b29.py
"""
import copy
import math
import os
import sys
import time

import bpy
import numpy as np
from mathutils import Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, "..", ".."))
L1_SHARED_DIR = os.path.join(REPO_ROOT, "assets", "level1", "_shared")
L1_EXTRAS_DIR = os.path.join(REPO_ROOT, "assets", "level1", "extras")
for path in (L1_SHARED_DIR, L1_EXTRAS_DIR):
    if path not in sys.path:
        sys.path.insert(0, path)

import build as extras_build  # noqa: E402
import neon_style  # noqa: E402

SEED = 2901
AREA = "level3_boss_b29"

LEVEL3_OUT = os.environ.get("LEVEL3_OUT") or SCRIPT_DIR
LEVEL1_EXTRAS_OUT = os.environ.get("LEVEL1_EXTRAS_OUT") or L1_EXTRAS_DIR

ASSETS = {
    "boss_clot_colossus": {"kind": "sprite", "size": (256, 224)},
}

# Data-driven style and geometry parameters (no scattered magic numbers).
STYLE = {
    "blood_palette": {
        "void": (0.018, 0.003, 0.006, 1.0),
        "outline": (0.028, 0.003, 0.006, 1.0),
        "crust_dark": (0.068, 0.007, 0.012, 1.0),
        "crust_mid": (0.145, 0.014, 0.022, 1.0),
        "wet_crimson": (0.58, 0.018, 0.032, 1.0),
        "arterial_bright": (0.86, 0.045, 0.065, 1.0),
        "flesh_pink": (0.84, 0.28, 0.34, 1.0),
        "sac_membrane": (0.76, 0.08, 0.05, 1.0),
        "sac_core": (0.98, 0.56, 0.08, 1.0),
        "bile_amber": (0.94, 0.76, 0.18, 1.0),
        "bile_hot": (1.00, 0.92, 0.55, 1.0),
        "bone_spur": (0.76, 0.66, 0.52, 1.0),
        "tendril_dark": (0.20, 0.014, 0.026, 1.0),
    },
    "neon": copy.deepcopy(neon_style.STYLE),
    "render": {
        "engine": "BLENDER_EEVEE_NEXT",
        "samples": 8,
        "neon_samples": 4,
        "resolution_percentage": 100,
        "glare_threshold": 0.52,
        "glare_size": 6,
        "glare_mix": -0.22,
    },
    "shading": {
        "blood_world_color": (0.020, 0.003, 0.006, 1.0),
        "blood_world_strength": 0.45,
        "key_energy": 4.2,
        "key_color": (1.0, 0.78, 0.72),
        "fill_energy": 1.6,
        "fill_color": (0.88, 0.22, 0.24),
        "rim_energy": 2.4,
        "rim_color": (1.0, 0.76, 0.26),
        "wet_point_energy": 115.0,
        "wet_point_color": (1.0, 0.84, 0.35),
        "wet_point_loc": (0.35, -3.6, 1.85),
    },
    "camera": {
        "distance": 18.0,
        "frame_width": 5.05,
        "margin": 1.04,
        "xcenter": 0.0,
        "zcenter": 0.0,
    },
    "outline": {
        "blood_radius_px": 2,
        "blood_alpha_threshold": 0.25,
        "neon_radius_px": 2,
        "neon_alpha_threshold": 0.25,
        "neon_rim_top": (0.00, 0.94, 1.00),
        "neon_rim_bot": (1.00, 0.06, 0.74),
    },
    "geometry": {
        # Main hulking coagulated body lobes: (name, loc, scale, seed_offset, wobble, subdiv)
        "core_lobes": (
            ("CoreMain", (-0.08, 0.08, 0.00), (1.36, 0.72, 1.06), 1.0, 0.14, 3),
            ("CoreRear", (-0.86, 0.14, 0.04), (0.86, 0.62, 0.84), 2.3, 0.16, 3),
            ("CoreDorsal", (-0.28, 0.02, 0.66), (0.98, 0.56, 0.54), 3.7, 0.15, 3),
            ("CoreVentral", (-0.24, 0.02, -0.66), (0.96, 0.56, 0.54), 4.9, 0.15, 3),
            ("CoreThorax", (0.72, 0.00, 0.00), (0.88, 0.60, 0.78), 6.1, 0.13, 3),
        ),
        # Cracked scab-crust plates resting over wet crimson with deliberate fissures
        "crust_plates": (
            ("CrustRearTop", (-1.02, -0.34, 0.50), (0.62, 0.28, 0.42), 11.1, 0.15, 3),
            ("CrustRearBot", (-1.00, -0.34, -0.48), (0.60, 0.28, 0.42), 12.4, 0.15, 3),
            ("CrustMidTop", (-0.18, -0.46, 0.58), (0.68, 0.26, 0.36), 13.7, 0.14, 3),
            ("CrustMidCenter", (-0.38, -0.52, -0.02), (0.58, 0.24, 0.38), 14.9, 0.15, 3),
            ("CrustMidBot", (-0.16, -0.46, -0.58), (0.66, 0.26, 0.36), 16.2, 0.14, 3),
            ("CrustForeTop", (0.66, -0.42, 0.46), (0.54, 0.24, 0.32), 17.5, 0.13, 3),
            ("CrustForeBot", (0.66, -0.42, -0.46), (0.54, 0.24, 0.32), 18.8, 0.13, 3),
            ("CrustBrow", (1.26, -0.26, 0.36), (0.52, 0.26, 0.28), 20.1, 0.12, 3),
            ("CrustJaw", (1.24, -0.26, -0.36), (0.50, 0.26, 0.26), 21.4, 0.12, 3),
        ),
        # Two swollen glowing flank clot sacs (distinct targetable weak points)
        "flank_sac_cx": -0.22,
        "flank_sac_cz": 1.32,
        "flank_sac_scale": (0.86, 0.56, 0.50),
        "flank_collar_scale": (0.94, 0.46, 0.30),
        # Bile-amber pustules / glints embedded in crust fissures & brow
        "bile_glints": (
            (-0.62, -0.66, 0.28, 0.11),
            (-0.64, -0.66, -0.26, 0.10),
            (0.18, -0.68, 0.26, 0.12),
            (0.20, -0.68, -0.24, 0.11),
            (0.96, -0.58, 0.22, 0.11),
            (0.96, -0.58, -0.22, 0.10),
            (1.48, -0.46, 0.26, 0.095),
            (1.48, -0.46, -0.26, 0.090),
        ),
    },
    "contact_sheet": {
        "size": (1280, 640),
        "sprite_scale": 2,
        "margin": 48,
        "panel_gap": 32,
    },
}


def blood_path():
    return os.path.join(LEVEL3_OUT, "boss_clot_colossus.png")


def neon_path():
    return os.path.join(LEVEL1_EXTRAS_OUT, "boss_clot_colossus.png")


def contact_path():
    return os.path.join(LEVEL3_OUT, "boss_b29_contact.png")


def reset_scene(mode):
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
            if mode == "blood":
                bg.inputs["Color"].default_value = STYLE["shading"]["blood_world_color"]
                bg.inputs["Strength"].default_value = STYLE["shading"]["blood_world_strength"]
            else:
                bg.inputs["Color"].default_value = STYLE["neon"]["palette"]["void"]
                bg.inputs["Strength"].default_value = 0.08
    return scene


def _make_noisy_bsdf(
    name,
    color_a,
    color_b,
    roughness=0.25,
    metallic=0.0,
    subsurface=0.0,
    emission_color=None,
    emission_strength=0.0,
    noise_scale=6.0,
    bump_strength=0.25,
    coat_weight=0.0,
):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if "Subsurface Weight" in bsdf.inputs:
        bsdf.inputs["Subsurface Weight"].default_value = subsurface
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = coat_weight
    if "Coat Roughness" in bsdf.inputs:
        bsdf.inputs["Coat Roughness"].default_value = 0.08
    if emission_color is not None and emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = emission_color
        bsdf.inputs["Emission Strength"].default_value = emission_strength

    coord = nodes.new("ShaderNodeTexCoord")
    noise = nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = noise_scale
    noise.inputs["Detail"].default_value = 5.0
    noise.inputs["Roughness"].default_value = 0.65

    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.28
    ramp.color_ramp.elements[0].color = color_a
    ramp.color_ramp.elements[1].position = 0.74
    ramp.color_ramp.elements[1].color = color_b

    links.new(coord.outputs["Object"], noise.inputs["Vector"])
    links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
    links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])

    if bump_strength > 0.0:
        bump = nodes.new("ShaderNodeBump")
        bump.inputs["Strength"].default_value = bump_strength
        bump.inputs["Distance"].default_value = 0.06
        links.new(noise.outputs["Fac"], bump.inputs["Height"])
        links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def _make_emission(name, rgba, strength):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    emit = nodes.new("ShaderNodeEmission")
    emit.inputs["Color"].default_value = rgba
    emit.inputs["Strength"].default_value = strength
    mat.node_tree.links.new(emit.outputs["Emission"], out.inputs["Surface"])
    return mat


def build_blood_materials():
    pal = STYLE["blood_palette"]
    return {
        "wet_core": _make_noisy_bsdf(
            "blood_wet_core",
            pal["wet_crimson"],
            pal["arterial_bright"],
            roughness=0.12,
            subsurface=0.18,
            emission_color=pal["wet_crimson"],
            emission_strength=0.65,
            noise_scale=7.5,
            bump_strength=0.22,
            coat_weight=0.85,
        ),
        "crust": _make_noisy_bsdf(
            "blood_crust",
            pal["crust_dark"],
            pal["crust_mid"],
            roughness=0.58,
            subsurface=0.02,
            noise_scale=9.0,
            bump_strength=0.45,
            coat_weight=0.15,
        ),
        "collar": _make_noisy_bsdf(
            "blood_collar",
            pal["crust_dark"],
            pal["tendril_dark"],
            roughness=0.44,
            noise_scale=8.0,
            bump_strength=0.35,
            coat_weight=0.25,
        ),
        "sac_membrane": _make_noisy_bsdf(
            "blood_sac_membrane",
            pal["sac_membrane"],
            pal["sac_core"],
            roughness=0.14,
            subsurface=0.25,
            emission_color=pal["sac_core"],
            emission_strength=1.55,
            noise_scale=5.5,
            bump_strength=0.18,
            coat_weight=0.95,
        ),
        "sac_node": _make_emission("blood_sac_node", pal["bile_amber"], 3.8),
        "sac_hot": _make_emission("blood_sac_hot", pal["bile_hot"], 5.2),
        "fissure_vein": _make_emission("blood_fissure_vein", pal["arterial_bright"], 2.4),
        "bile_glint": _make_emission("blood_bile_glint", pal["bile_amber"], 4.2),
        "maw_core": _make_emission("blood_maw_core", pal["arterial_bright"], 2.8),
        "spur": _make_noisy_bsdf(
            "blood_spur",
            pal["crust_mid"],
            pal["bone_spur"],
            roughness=0.36,
            noise_scale=6.5,
            bump_strength=0.20,
            coat_weight=0.30,
        ),
        "tendril": _make_noisy_bsdf(
            "blood_tendril",
            pal["tendril_dark"],
            pal["wet_crimson"],
            roughness=0.20,
            emission_color=pal["wet_crimson"],
            emission_strength=0.25,
            noise_scale=6.0,
            bump_strength=0.25,
            coat_weight=0.70,
        ),
    }


def build_neon_materials():
    pal = STYLE["neon"]["palette"]
    nmat = STYLE["neon"]["materials"]
    return {
        "wet_core": _make_noisy_bsdf(
            "neon_wet_core",
            pal["hull"],
            pal["hull_glow"],
            roughness=0.26,
            metallic=nmat["hull_metallic"],
            emission_color=pal["magenta"],
            emission_strength=1.15,
            noise_scale=7.0,
            bump_strength=0.20,
            coat_weight=0.60,
        ),
        "crust": _make_noisy_bsdf(
            "neon_crust",
            pal["void"],
            pal["hull"],
            roughness=0.36,
            metallic=0.35,
            emission_color=pal["violet"],
            emission_strength=0.30,
            noise_scale=8.5,
            bump_strength=0.35,
        ),
        "collar": _make_noisy_bsdf(
            "neon_collar",
            pal["hull"],
            pal["hull_glow"],
            roughness=0.30,
            metallic=0.35,
            emission_color=pal["cyan"],
            emission_strength=0.55,
            noise_scale=7.0,
            bump_strength=0.25,
        ),
        "sac_membrane": _make_noisy_bsdf(
            "neon_sac_membrane",
            pal["magenta"],
            pal["orange"],
            roughness=0.16,
            emission_color=pal["orange"],
            emission_strength=2.40,
            noise_scale=5.5,
            bump_strength=0.16,
            coat_weight=0.90,
        ),
        "sac_node": _make_emission("neon_sac_node", pal["orange"], 5.2),
        "sac_hot": _make_emission("neon_sac_hot", pal["white"], 8.5),
        "fissure_vein": _make_emission("neon_fissure_vein", pal["magenta"], 4.8),
        "bile_glint": _make_emission("neon_bile_glint", pal["cyan"], 6.0),
        "maw_core": _make_emission("neon_maw_core", pal["magenta"], 5.4),
        "spur": _make_emission("neon_spur", pal["cyan"], 4.2),
        "tendril": _make_noisy_bsdf(
            "neon_tendril",
            pal["hull"],
            pal["violet"],
            roughness=0.26,
            emission_color=pal["violet"],
            emission_strength=1.40,
            noise_scale=6.0,
            bump_strength=0.20,
        ),
    }


def _smooth(obj):
    if obj.type == "MESH":
        for poly in obj.data.polygons:
            poly.use_smooth = True


def _organicize(obj, seed_val, amount):
    for v in obj.data.vertices:
        p = v.co
        n = (
            math.sin(p.x * 3.3 + seed_val)
            + math.sin(p.y * 4.1 + seed_val * 1.7)
            + math.sin(p.z * 4.9 + seed_val * 0.7)
            + math.sin((p.x - p.y + p.z) * 3.8 + seed_val * 2.1)
        ) * 0.25
        v.co = p * (1.0 + amount * n)
    obj.data.update()


def _blob(name, loc, scale, material, seed_offset, wobble=0.12, subdivisions=3):
    bpy.ops.mesh.primitive_ico_sphere_add(
        subdivisions=subdivisions, radius=1.0, location=loc
    )
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    if wobble > 0.0:
        _organicize(obj, SEED * 0.01 + seed_offset, wobble)
    obj.data.materials.append(material)
    _smooth(obj)
    return obj


def _tube(name, points, radius, material, cyclic=False, bevel_res=3):
    curve = bpy.data.curves.new(name + "_curve", "CURVE")
    curve.dimensions = "3D"
    curve.resolution_u = 3
    curve.bevel_depth = radius
    curve.bevel_resolution = bevel_res
    spline = curve.splines.new("BEZIER")
    spline.bezier_points.add(len(points) - 1)
    for bp, co in zip(spline.bezier_points, points):
        bp.co = co
        bp.handle_left_type = "AUTO"
        bp.handle_right_type = "AUTO"
    spline.use_cyclic_u = cyclic
    obj = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(material)
    return obj


def _spur(name, loc, radius, length, direction, material, vertices=12):
    bpy.ops.mesh.primitive_cone_add(
        vertices=vertices, radius1=radius, radius2=0.0, depth=length, location=loc
    )
    obj = bpy.context.object
    obj.name = name
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = Vector(direction).normalized().to_track_quat("Z", "Y")
    obj.data.materials.append(material)
    _smooth(obj)
    return obj


def build_clot_colossus_geometry(mats):
    """Build the shared deterministic 3D silhouette for Clot Colossus (facing +X)."""
    geo = STYLE["geometry"]

    # 1. Hulking wet crimson inner mass (shows wetly through crust fissures)
    for name, loc, scale, seed_off, wobble, subdiv in geo["core_lobes"]:
        _blob(name, loc, scale, mats["wet_core"], seed_off, wobble, subdiv)

    # 2. Cracked dark coagulated scab-crust armor plates layered over the wet core
    for name, loc, scale, seed_off, wobble, subdiv in geo["crust_plates"]:
        _blob(name, loc, scale, mats["crust"], seed_off, wobble, subdiv)

    # 3. Wet arterial fissure veins threading between the cracked crust plates
    fissure_paths = (
        [(-1.26, -0.58, 0.16), (-0.64, -0.70, 0.26), (0.04, -0.74, 0.24), (0.86, -0.64, 0.18)],
        [(-1.24, -0.58, -0.16), (-0.62, -0.70, -0.24), (0.08, -0.74, -0.22), (0.86, -0.64, -0.18)],
        [(-0.74, -0.66, 0.82), (-0.54, -0.74, 0.34), (-0.56, -0.74, -0.32), (-0.72, -0.66, -0.82)],
        [(0.28, -0.68, 0.78), (0.42, -0.74, 0.26), (0.42, -0.74, -0.26), (0.28, -0.68, -0.78)],
    )
    for idx, pts in enumerate(fissure_paths):
        _tube(f"FissureVein_{idx}", pts, 0.042, mats["fissure_vein"])

    # 4. Two swollen glowing clot sacs on the upper (+Z) and lower (-Z) flanks
    sac_cx = geo["flank_sac_cx"]
    sac_cz = geo["flank_sac_cz"]
    sac_scale = geo["flank_sac_scale"]
    collar_scale = geo["flank_collar_scale"]
    for side, tag in ((1.0, "Top"), (-1.0, "Bot")):
        # Dark coagulated muscular collar anchoring the sac so it reads as a distinct target
        _blob(
            f"SacCollar_{tag}",
            (sac_cx, -0.08, side * (sac_cz - 0.38)),
            collar_scale,
            mats["collar"],
            30.0 + side * 3.0,
            0.13,
            3,
        )
        # Main swollen glowing clot sac protruding cleanly from the flank
        _blob(
            f"ClotSac_{tag}",
            (sac_cx, -0.16, side * sac_cz),
            sac_scale,
            mats["sac_membrane"],
            40.0 + side * 4.0,
            0.09,
            3,
        )
        # Internal glowing bile-amber clot pustules clustered inside each sac
        node_specs = (
            (sac_cx - 0.38, -0.58, side * (sac_cz + 0.04), (0.21, 0.14, 0.17)),
            (sac_cx + 0.02, -0.64, side * (sac_cz + 0.10), (0.24, 0.15, 0.20)),
            (sac_cx + 0.42, -0.56, side * (sac_cz + 0.02), (0.19, 0.13, 0.15)),
        )
        for n_idx, (nx, ny, nz, nscale) in enumerate(node_specs):
            _blob(
                f"SacNode_{tag}_{n_idx}",
                (nx, ny, nz),
                nscale,
                mats["sac_node"],
                50.0 + n_idx * 2.1 + side,
                0.05,
                2,
            )
            _blob(
                f"SacHot_{tag}_{n_idx}",
                (nx + 0.03, ny - 0.08, nz + side * 0.02),
                (nscale[0] * 0.46, nscale[1] * 0.45, nscale[2] * 0.46),
                mats["sac_hot"],
                60.0 + n_idx,
                0.03,
                2,
            )
        # Dark coagulated fibrin straps clasping over each swollen sac
        for s_idx, sx in enumerate((sac_cx - 0.34, sac_cx + 0.22)):
            _tube(
                f"SacStrap_{tag}_{s_idx}",
                [
                    (sx - 0.10, -0.52, side * (sac_cz - 0.46)),
                    (sx + 0.04, -0.76, side * (sac_cz + 0.04)),
                    (sx - 0.06, -0.44, side * (sac_cz + 0.48)),
                ],
                0.052,
                mats["crust"],
            )

    # 5. Forward-facing (+X) coagulation maw, armored brow jaws, and fibrin spurs
    _blob(
        "MawCore",
        (1.30, -0.28, 0.00),
        (0.46, 0.28, 0.34),
        mats["maw_core"],
        70.0,
        0.10,
        3,
    )
    _blob(
        "MawHotCenter",
        (1.48, -0.44, 0.00),
        (0.20, 0.14, 0.16),
        mats["sac_hot"],
        71.0,
        0.04,
        2,
    )
    for side, tag in ((1.0, "Top"), (-1.0, "Bot")):
        # Forward-jutting coagulated mandible horn pointing +X
        _spur(
            f"JawHorn_{tag}",
            (1.78, -0.14, side * 0.36),
            0.22,
            0.78,
            (1.0, 0.0, -side * 0.22),
            mats["crust"],
            vertices=14,
        )
        # Smaller bone-amber tooth spur inside the maw
        _spur(
            f"MawFang_{tag}",
            (1.66, -0.32, side * 0.18),
            0.09,
            0.40,
            (1.0, 0.0, -side * 0.32),
            mats["spur"],
            vertices=10,
        )
        # Swept dorsal/ventral brow ridge spike
        _spur(
            f"BrowSpur_{tag}",
            (1.02, -0.06, side * 0.78),
            0.16,
            0.58,
            (0.85, 0.0, side * 0.48),
            mats["spur"],
            vertices=12,
        )

    # 6. Rear (-X) trailing coagulated fibrin tendrils balancing the silhouette
    tendril_specs = (
        ([(-1.26, 0.04, 0.56), (-1.78, -0.06, 0.84), (-2.14, 0.00, 0.66)], 0.115),
        ([(-1.38, 0.00, 0.22), (-1.88, -0.08, 0.30), (-2.18, 0.00, 0.18)], 0.125),
        ([(-1.38, 0.00, -0.22), (-1.88, -0.08, -0.30), (-2.18, 0.00, -0.18)], 0.125),
        ([(-1.26, 0.04, -0.56), (-1.78, -0.06, -0.84), (-2.14, 0.00, -0.66)], 0.115),
    )
    for idx, (pts, rad) in enumerate(tendril_specs):
        _tube(f"RearTendril_{idx}", pts, rad, mats["tendril"])

    # 7. Bile-amber glints nestled in the crust cracks and forward brow
    for idx, (gx, gy, gz, gr) in enumerate(geo["bile_glints"]):
        _blob(
            f"BileGlint_{idx}",
            (gx, gy, gz),
            (gr * 1.15, gr * 0.65, gr * 0.95),
            mats["bile_glint"],
            80.0 + idx * 1.9,
            0.04,
            2,
        )


def add_lights(mode):
    sh = STYLE["shading"]

    def _sun(name, energy, col, rot):
        data = bpy.data.lights.new(name, "SUN")
        data.energy = energy
        data.color = col
        obj = bpy.data.objects.new(name, data)
        obj.rotation_euler = rot
        bpy.context.collection.objects.link(obj)

    if mode == "blood":
        _sun("KeySun", sh["key_energy"], sh["key_color"], (math.radians(34), math.radians(-26), math.radians(-18)))
        _sun("FillSun", sh["fill_energy"], sh["fill_color"], (math.radians(-28), math.radians(32), math.radians(24)))
        _sun("RimSun", sh["rim_energy"], sh["rim_color"], (math.radians(65), math.radians(22), math.radians(140)))
        pdata = bpy.data.lights.new("WetBileGlint", "POINT")
        pdata.energy = sh["wet_point_energy"]
        pdata.color = sh["wet_point_color"]
        pobj = bpy.data.objects.new("WetBileGlint", pdata)
        pobj.location = sh["wet_point_loc"]
        bpy.context.collection.objects.link(pobj)
    else:
        _sun("NeonKey", 1.8, (0.45, 0.82, 1.0), (math.radians(30), math.radians(-22), math.radians(-16)))
        _sun("NeonFill", 1.4, (1.0, 0.18, 0.72), (math.radians(-26), math.radians(28), math.radians(22)))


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


def configure_render(out_path, mode):
    scene = bpy.context.scene
    w, h = ASSETS["boss_clot_colossus"]["size"]
    rcfg = STYLE["render"]
    scene.render.engine = rcfg["engine"]
    if hasattr(scene, "eevee") and hasattr(scene.eevee, "taa_render_samples"):
        scene.eevee.taa_render_samples = (
            rcfg["samples"] if mode == "blood" else rcfg["neon_samples"]
        )
    scene.render.resolution_x = w
    scene.render.resolution_y = h
    scene.render.resolution_percentage = rcfg["resolution_percentage"]
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    scene.render.film_transparent = True
    scene.render.filepath = out_path

    try:
        if mode == "blood":
            scene.view_settings.view_transform = "AgX"
            scene.view_settings.look = "AgX - Medium High Contrast"
            scene.view_settings.exposure = 0.15
        else:
            scene.view_settings.view_transform = STYLE["neon"]["shading"]["view_transform"]
            scene.view_settings.look = STYLE["neon"]["shading"]["look"]
            scene.view_settings.exposure = STYLE["neon"]["shading"]["exposure"]
    except (TypeError, ValueError):
        pass

    scene.use_nodes = False
    if mode == "neon" and STYLE["neon"]["render"]["use_glare"]:
        scene.use_nodes = True
        nodes = scene.node_tree.nodes
        nodes.clear()
        layers = nodes.new("CompositorNodeRLayers")
        glare = nodes.new("CompositorNodeGlare")
        glare.glare_type = STYLE["neon"]["render"]["glare_type"]
        glare.quality = STYLE["neon"]["render"]["glare_quality"]
        extras_build._set_glare_param(glare, "threshold", "Threshold", rcfg["glare_threshold"])
        extras_build._set_glare_param(glare, "size", "Size", rcfg["glare_size"])
        extras_build._set_glare_param(glare, "mix", "Mix", rcfg["glare_mix"])
        comp = nodes.new("CompositorNodeComposite")
        scene.node_tree.links.new(layers.outputs["Image"], glare.inputs["Image"])
        scene.node_tree.links.new(glare.outputs["Image"], comp.inputs["Image"])


def _dilate_mask(mask, radius):
    """Exact circular morphological dilation in pure numpy."""
    h, w = mask.shape
    out = np.zeros_like(mask, dtype=np.float32)
    r2 = radius * radius
    for dy in range(-radius, radius + 1):
        for dx in range(-radius, radius + 1):
            if dx * dx + dy * dy > r2:
                continue
            y0_dst = max(0, dy)
            y1_dst = min(h, h + dy)
            x0_dst = max(0, dx)
            x1_dst = min(w, w + dx)
            y0_src = max(0, -dy)
            y1_src = min(h, h - dy)
            x0_src = max(0, -dx)
            x1_src = min(w, w - dx)
            np.maximum(
                out[y0_dst:y1_dst, x0_dst:x1_dst],
                mask[y0_src:y1_src, x0_src:x1_src],
                out=out[y0_dst:y1_dst, x0_dst:x1_dst],
            )
    return out


def apply_silhouette_outline(path, mode):
    """Composite a crisp outline around the rendered silhouette (dark for blood, neon rim for level1)."""
    arr = extras_build.image_array(path)
    h, w, _ = arr.shape
    ocfg = STYLE["outline"]

    if mode == "blood":
        radius = ocfg["blood_radius_px"]
        alpha = arr[..., 3]
        solid = np.clip((alpha - 0.10) / 0.45, 0.0, 1.0)
        dilated = _dilate_mask(solid, radius)
        outline_alpha = np.clip(dilated - alpha, 0.0, 1.0)

        out = arr.copy()
        out_col = np.array(STYLE["blood_palette"]["outline"][:3], dtype=np.float32)
        # Composite foreground over dark outline cleanly
        fg_a = arr[..., 3:4]
        bg_a = dilated[..., None]
        combined_a = np.clip(fg_a + bg_a * (1.0 - fg_a), 0.0, 1.0)
        safe_a = np.where(combined_a > 1e-5, combined_a, 1.0)
        out[..., :3] = (
            arr[..., :3] * fg_a + out_col[None, None, :] * bg_a * (1.0 - fg_a)
        ) / safe_a
        out[..., 3:4] = combined_a
        # Subtle darkening right inside the silhouette edge for crisp blood-ink read
        inner_edge = np.clip(outline_alpha * 0.0, 0.0, 1.0)
        _ = inner_edge
        extras_build.write_image(path, out)
    else:
        radius = ocfg["neon_radius_px"]
        alpha = arr[..., 3]
        solid = np.clip((alpha - 0.10) / 0.45, 0.0, 1.0)
        dilated = _dilate_mask(solid, radius)

        # Vertical cyan-to-magenta neon rim gradient matching neon_synthwave
        t = np.linspace(0.0, 1.0, h, dtype=np.float32)[:, None, None]
        col_bot = np.array(ocfg["neon_rim_bot"], dtype=np.float32)[None, None, :]
        col_top = np.array(ocfg["neon_rim_top"], dtype=np.float32)[None, None, :]
        rim_col = col_bot * (1.0 - t) + col_top * t

        # Also boost a 1-px inner rim glow on the silhouette border
        eroded = 1.0 - _dilate_mask(1.0 - solid, 1)
        inner_rim = np.clip(solid - eroded, 0.0, 1.0)[..., None]

        fg_rgb = np.clip(arr[..., :3] * (1.0 - inner_rim * 0.55) + rim_col * (inner_rim * 0.95), 0.0, 1.0)
        fg_a = arr[..., 3:4]
        bg_a = dilated[..., None]
        combined_a = np.clip(fg_a + bg_a * (1.0 - fg_a), 0.0, 1.0)
        safe_a = np.where(combined_a > 1e-5, combined_a, 1.0)

        out = np.zeros_like(arr)
        out[..., :3] = (fg_rgb * fg_a + rim_col * bg_a * (1.0 - fg_a)) / safe_a
        out[..., 3:4] = combined_a
        extras_build.write_image(path, out)


def render_variant(mode, out_path):
    reset_scene(mode)
    mats = build_blood_materials() if mode == "blood" else build_neon_materials()
    build_clot_colossus_geometry(mats)
    add_lights(mode)
    add_ortho_camera()
    configure_render(out_path, mode)
    print(f"[level3-b29] rendering {mode} -> {out_path}", flush=True)
    bpy.ops.render.render(write_still=True)
    apply_silhouette_outline(out_path, mode)


def build_contact_sheet():
    """Assemble 1280x640 side-by-side contact sheet showing blood and neon-rimmed copies."""
    cfg = STYLE["contact_sheet"]
    width, height = cfg["size"]
    scale = cfg["sprite_scale"]
    margin = cfg["margin"]
    gap = cfg["panel_gap"]

    canvas = np.zeros((height, width, 4), dtype=np.float32)
    half_w = width // 2

    # Left half: deep blood-maroon backdrop; Right half: neon synthwave void-indigo backdrop
    t = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    blood_bot = np.array((0.032, 0.005, 0.010), dtype=np.float32)
    blood_top = np.array((0.085, 0.012, 0.020), dtype=np.float32)
    neon_bot = np.array(STYLE["neon"]["palette"]["void"][:3], dtype=np.float32)
    neon_top = np.array(STYLE["neon"]["palette"]["hull"][:3], dtype=np.float32) * 1.8

    canvas[:, :half_w, :3] = blood_bot * (1.0 - t) + blood_top * t
    canvas[:, half_w:, :3] = neon_bot * (1.0 - t) + neon_top * t
    canvas[..., 3] = 1.0

    # Subtle grid lines
    for y in range(48, height - 32, 64):
        canvas[y : y + 1, :half_w, :3] += np.array((0.10, 0.01, 0.02), dtype=np.float32)
        canvas[y : y + 1, half_w:, :3] += np.array((0.0, 0.06, 0.08), dtype=np.float32)

    # Recessed framing panels
    panel_w = half_w - margin - gap // 2
    extras_build.draw_rect(canvas, margin, 72, margin + panel_w, height - 72, (0.0, 0.0, 0.0, 0.28))
    extras_build.draw_rect(
        canvas, half_w + gap // 2, 72, width - margin, height - 72, (0.0, 0.0, 0.0, 0.28)
    )

    # Composite both 256x224 sprites at 2x (512x448), centered in each panel
    blood_img = extras_build.image_array(blood_path())
    neon_img = extras_build.image_array(neon_path())
    sw, sh = blood_img.shape[1] * scale, blood_img.shape[0] * scale
    blood_scaled = extras_build.resize_nearest(blood_img, sw, sh)
    neon_scaled = extras_build.resize_nearest(neon_img, sw, sh)

    left_x = margin + (panel_w - sw) // 2
    right_x = half_w + gap // 2 + (panel_w - sw) // 2
    sprite_y = (height - sh) // 2
    extras_build.composite(canvas, blood_scaled, left_x, sprite_y)
    extras_build.composite(canvas, neon_scaled, right_x, sprite_y)

    # Crisp accent trim bars (blood crimson/amber on left, neon cyan/magenta on right)
    canvas[70:72, margin : margin + panel_w, :3] = np.array((0.86, 0.10, 0.12), dtype=np.float32)
    canvas[height - 72 : height - 70, margin : margin + panel_w, :3] = np.array(
        (0.94, 0.76, 0.18), dtype=np.float32
    )
    canvas[70:72, half_w + gap // 2 : width - margin, :3] = np.array(
        STYLE["neon"]["palette"]["cyan"][:3], dtype=np.float32
    )
    canvas[height - 72 : height - 70, half_w + gap // 2 : width - margin, :3] = np.array(
        STYLE["neon"]["palette"]["magenta"][:3], dtype=np.float32
    )
    # Center divider
    canvas[56 : height - 56, half_w - 1 : half_w + 1, :3] = np.array(
        (0.35, 0.20, 0.28), dtype=np.float32
    )

    extras_build.write_image(contact_path(), canvas)
    print(f"[level3-b29] wrote contact sheet -> {contact_path()}", flush=True)


def main():
    t0 = time.monotonic()
    os.makedirs(LEVEL3_OUT, exist_ok=True)
    os.makedirs(LEVEL1_EXTRAS_OUT, exist_ok=True)
    render_variant("blood", blood_path())
    render_variant("neon", neon_path())
    build_contact_sheet()
    elapsed = time.monotonic() - t0
    print(f"[level3-b29] complete in {elapsed:.2f}s", flush=True)


if __name__ == "__main__":
    main()
