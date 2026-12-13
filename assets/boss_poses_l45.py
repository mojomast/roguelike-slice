"""Multi-pose damage strip generator for Level 4 and Level 5 bosses (ART-POSE45).

Imports and reuses the existing four boss build scripts without modifying them:
  - assets/level4/build_boss_l4m.py -> boss_windup_giant.png (560x250, 2 poses of 280x250)
  - assets/level4/build_boss_l4e.py -> boss_ink_tyrant.png   (1080x320, 3 poses of 360x320)
  - assets/level5/build_boss_l5m.py -> boss_hive_guardian.png (560x250, 2 poses of 280x250)
  - assets/level5/build_boss_l5e.py -> boss_forge_core.png   (1080x320, 3 poses of 360x320)

Pose 0 of every strip is rendered unchanged via the original build script.
Later poses add escalating phase-matched battle damage (cracks, missing plates,
sparks and ink leaks for Level 4; exposed bone, venting steam and glowing amber
seams for Level 5) while keeping the exact same camera, silhouette, scale, and
weak-point position.

Each strip is copied byte-identical to assets/level1/extras/ and summarized on
assets/poses_contact.png.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/boss_poses_l45.py
"""
import math
import os
import shutil
import sys
import tempfile
import time

import bpy
import numpy as np
from mathutils import Vector

ASSETS_DIR = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.abspath(os.path.join(ASSETS_DIR, ".."))
L1_EXTRAS_DIR = os.path.join(ASSETS_DIR, "level1", "extras")
L4_DIR = os.path.join(ASSETS_DIR, "level4")
L5_DIR = os.path.join(ASSETS_DIR, "level5")

for _p in (L1_EXTRAS_DIR, L4_DIR, L5_DIR):
    if _p not in sys.path:
        sys.path.insert(0, _p)

import build as extras_build  # noqa: E402
import build_boss_l4e  # noqa: E402
import build_boss_l4m  # noqa: E402
import build_boss_l5e  # noqa: E402
import build_boss_l5m  # noqa: E402


BOSS_SPECS = (
    {
        "key": "boss_windup_giant",
        "level_dir": L4_DIR,
        "frame_size": (280, 250),
        "poses": 2,
        "phases": ("Windup", "Overdrive"),
        "style": "toon",
    },
    {
        "key": "boss_ink_tyrant",
        "level_dir": L4_DIR,
        "frame_size": (360, 320),
        "poses": 3,
        "phases": ("Ink Wash", "Brush Burst", "Overpaint"),
        "style": "toon",
    },
    {
        "key": "boss_hive_guardian",
        "level_dir": L5_DIR,
        "frame_size": (280, 250),
        "poses": 2,
        "phases": ("Hive Volley", "Overdrive"),
        "style": "biomech",
    },
    {
        "key": "boss_forge_core",
        "level_dir": L5_DIR,
        "frame_size": (360, 320),
        "poses": 3,
        "phases": ("Furnace", "Pistons", "Overheat"),
        "style": "biomech",
    },
)

CONTACT_CFG = {
    "out_path": os.path.join(ASSETS_DIR, "poses_contact.png"),
    "margin": 24,
    "row_gap": 20,
    "col_gap": 16,
    "header_h": 14,
    "bg_top": (0.09, 0.08, 0.14, 1.0),
    "bg_bot": (0.05, 0.05, 0.09, 1.0),
    "panel_toon": (0.14, 0.11, 0.25, 1.0),
    "panel_biomech": (0.08, 0.13, 0.12, 1.0),
    "border_toon": (0.98, 0.26, 0.56, 0.85),
    "border_biomech": (0.96, 0.68, 0.14, 0.85),
    "accent_h": 4,
}


# ---------------------------------------------------------------------------
# Shared Blender geometry / material helpers for damage overlays
# ---------------------------------------------------------------------------


def _hide_objects(names):
    """Hide existing scene objects by exact name (simulates missing armor plates)."""
    for name in names:
        obj = bpy.data.objects.get(name)
        if obj is not None:
            obj.hide_render = True
            obj.hide_viewport = True


def _make_emission_mat(name, rgba, strength=3.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = rgba
    em.inputs["Strength"].default_value = strength
    nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
    return mat


def _make_pbr_mat(name, rgba, roughness=0.45, metallic=0.0, coat=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if coat > 0.0 and "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = coat
    return mat


def _make_steam_mat(name, rgba=(0.82, 0.88, 0.86, 1.0), alpha=0.52, emission_strength=0.45):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    if hasattr(mat, "blend_method"):
        mat.blend_method = "BLEND"
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    mix = nt.nodes.new("ShaderNodeMixShader")
    trans = nt.nodes.new("ShaderNodeBsdfTransparent")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Roughness"].default_value = 0.92
    if "Emission Color" in bsdf.inputs:
        bsdf.inputs["Emission Color"].default_value = rgba
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    mix.inputs["Fac"].default_value = alpha
    nt.links.new(trans.outputs["BSDF"], mix.inputs[1])
    nt.links.new(bsdf.outputs["BSDF"], mix.inputs[2])
    nt.links.new(mix.outputs["Shader"], out.inputs["Surface"])
    return mat


def _add_segment(name, p0, p1, radius, mat, vertices=10):
    v0 = Vector(p0)
    v1 = Vector(p1)
    delta = v1 - v0
    length = delta.length
    if length < 1e-4:
        return None
    mid = (v0 + v1) * 0.5
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=vertices, radius=radius, depth=length, location=mid
    )
    obj = bpy.context.active_object
    obj.name = name
    obj.rotation_euler = delta.normalized().to_track_quat("Z", "Y").to_euler()
    obj.data.materials.append(mat)
    return obj


def _add_polyline(prefix, pts_xz, y_pos, radius, mat, y_jitter=0.0):
    created = []
    for idx in range(len(pts_xz) - 1):
        x0, z0 = pts_xz[idx]
        x1, z1 = pts_xz[idx + 1]
        y0 = y_pos + (y_jitter if idx % 2 == 0 else -y_jitter)
        y1 = y_pos + (-y_jitter if idx % 2 == 0 else y_jitter)
        seg = _add_segment(f"{prefix}_{idx}", (x0, y0, z0), (x1, y1, z1), radius, mat)
        if seg is not None:
            created.append(seg)
    return created


def _add_crack_pair(prefix, pts_xz, y_pos, outer_r, inner_r, dark_mat, glow_mat=None):
    """Draw a jagged fracture line with an optional glowing seam inset."""
    _add_polyline(f"{prefix}_dark", pts_xz, y_pos, outer_r, dark_mat)
    if glow_mat is not None:
        _add_polyline(f"{prefix}_glow", pts_xz, y_pos - 0.025, inner_r, glow_mat)


def _add_spark_burst(prefix, center_xz, y_pos, scale, mat, ink_mat=None, rays=6, angle_offset=0.0):
    """Crisp cartoon starburst / electrical spark cluster at center_xz."""
    cx, cz = center_xz
    for i in range(rays):
        ang = angle_offset + (math.tau * i) / rays
        r_len = scale * (1.0 if i % 2 == 0 else 0.62)
        p0 = (cx, y_pos, cz)
        p1 = (cx + math.cos(ang) * r_len, y_pos, cz + math.sin(ang) * r_len)
        if ink_mat is not None:
            _add_segment(f"{prefix}_ink_{i}", (p0[0], y_pos + 0.02, p0[2]), (p1[0], y_pos + 0.02, p1[2]), scale * 0.14, ink_mat, vertices=8)
        _add_segment(f"{prefix}_ray_{i}", p0, p1, scale * 0.085, mat, vertices=8)
    bpy.ops.mesh.primitive_uv_sphere_add(
        segments=12, ring_count=8, radius=scale * 0.22, location=(cx, y_pos - 0.02, cz)
    )
    core = bpy.context.active_object
    core.name = f"{prefix}_core"
    core.data.materials.append(mat)


def _add_ink_drip(prefix, top_xz, length, y_pos, width, mat, highlight_mat=None):
    """Glossy cartoon ink leak strand ending in a hanging teardrop."""
    tx, tz = top_xz
    bot_z = tz - length
    _add_segment(f"{prefix}_stem", (tx, y_pos, tz), (tx, y_pos, bot_z + width * 1.1), width * 0.55, mat, vertices=12)
    bpy.ops.mesh.primitive_uv_sphere_add(
        segments=14, ring_count=10, radius=width, location=(tx, y_pos, bot_z)
    )
    drop = bpy.context.active_object
    drop.name = f"{prefix}_drop"
    drop.scale = (0.85, 0.55, 1.35)
    drop.data.materials.append(mat)
    if highlight_mat is not None:
        bpy.ops.mesh.primitive_uv_sphere_add(
            segments=10, ring_count=8, radius=width * 0.34,
            location=(tx - width * 0.25, y_pos - width * 0.45, bot_z + width * 0.25),
        )
        hl = bpy.context.active_object
        hl.name = f"{prefix}_hl"
        hl.data.materials.append(highlight_mat)


def _add_bone_rib(name, pts_xz, y_pos, radius, mat):
    """Curved biomechanical exposed bone rib made of tapered segments + joint knobs."""
    _add_polyline(name, pts_xz, y_pos, radius, mat)
    for idx, (px, pz) in enumerate(pts_xz):
        bpy.ops.mesh.primitive_uv_sphere_add(
            segments=12, ring_count=8, radius=radius * 1.18, location=(px, y_pos, pz)
        )
        knob = bpy.context.active_object
        knob.name = f"{name}_joint_{idx}"
        knob.data.materials.append(mat)


def _add_steam_plume(prefix, origin_xz, dir_xz, count, base_r, step, y_pos, mat):
    """Row of expanding translucent steam puffs drifting along dir_xz."""
    ox, oz = origin_xz
    dx, dz = dir_xz
    norm = math.hypot(dx, dz) or 1.0
    dx, dz = dx / norm, dz / norm
    for i in range(count):
        t = i + 0.5
        px = ox + dx * step * t
        pz = oz + dz * step * t + math.sin(i * 1.7) * base_r * 0.35
        rad = base_r * (0.75 + 0.38 * i)
        bpy.ops.mesh.primitive_uv_sphere_add(
            segments=14, ring_count=10, radius=rad, location=(px, y_pos - i * 0.015, pz)
        )
        puff = bpy.context.active_object
        puff.name = f"{prefix}_puff_{i}"
        puff.scale = (1.15, 0.55, 0.92)
        puff.data.materials.append(mat)


# ---------------------------------------------------------------------------
# Boss 1: Windup Giant (Level 4, 2 poses: Windup, Overdrive)
# ---------------------------------------------------------------------------


def _apply_windup_giant_damage(pose_index):
    if pose_index <= 0:
        return
    # Phase 1: Overdrive — missing shoulder plate, cracked visor/chest, bursting sparks
    _hide_objects(("ShoulderPauldron",))

    ink_mat = _make_emission_mat("DmgL4M_Ink", (0.012, 0.008, 0.025, 1.0), strength=1.0)
    spark_yellow = _make_emission_mat("DmgL4M_SparkYellow", (1.0, 0.92, 0.16, 1.0), strength=2.6)
    spark_cyan = _make_emission_mat("DmgL4M_SparkCyan", (0.0, 0.92, 1.0, 1.0), strength=2.4)
    spark_pink = _make_emission_mat("DmgL4M_SparkPink", (1.0, 0.14, 0.52, 1.0), strength=2.2)
    cavity_mat = _make_pbr_mat("DmgL4M_Cavity", (0.04, 0.02, 0.09, 1.0), roughness=0.9)

    # Exposed dark mechanical cavity where ShoulderPauldron tore off
    bpy.ops.mesh.primitive_uv_sphere_add(
        segments=18, ring_count=12, radius=0.34, location=(0.78, -0.58, 0.36)
    )
    cav = bpy.context.active_object
    cav.name = "DmgL4M_PauldronCavity"
    cav.scale = (1.15, 0.45, 0.95)
    cav.data.materials.append(cavity_mat)

    # Jagged cracks across chest armor, head dome, visor, and cannon barrel
    _add_crack_pair(
        "DmgL4M_ChestCrackA",
        [(-0.62, 0.72), (-0.34, 0.46), (-0.08, 0.54), (0.24, 0.22), (0.58, 0.30)],
        y_pos=-1.02, outer_r=0.042, inner_r=0.018, dark_mat=ink_mat, glow_mat=spark_yellow,
    )
    _add_crack_pair(
        "DmgL4M_ChestCrackB",
        [(-0.48, -0.45), (-0.18, -0.68), (0.16, -0.58), (0.52, -0.82)],
        y_pos=-1.02, outer_r=0.040, inner_r=0.016, dark_mat=ink_mat, glow_mat=spark_pink,
    )
    _add_crack_pair(
        "DmgL4M_VisorCrack",
        [(0.38, 1.48), (0.62, 1.24), (0.86, 1.32), (1.08, 1.02)],
        y_pos=-0.84, outer_r=0.036, inner_r=0.016, dark_mat=ink_mat, glow_mat=spark_cyan,
    )
    _add_crack_pair(
        "DmgL4M_CannonCrack",
        [(1.52, 0.42), (1.76, 0.16), (1.98, 0.24), (2.14, -0.06)],
        y_pos=-0.84, outer_r=0.034, inner_r=0.014, dark_mat=ink_mat, glow_mat=spark_yellow,
    )

    # Cartoon overdrive spark bursts from exposed shoulder, chest gear, and windup stem
    _add_spark_burst("DmgL4M_SparkShoulder", (0.82, 0.42), y_pos=-0.96, scale=0.38, mat=spark_yellow, ink_mat=ink_mat, rays=7, angle_offset=0.2)
    _add_spark_burst("DmgL4M_SparkGear", (-0.14, -0.18), y_pos=-1.06, scale=0.34, mat=spark_cyan, ink_mat=ink_mat, rays=6, angle_offset=0.5)
    _add_spark_burst("DmgL4M_SparkBack", (-1.18, 0.45), y_pos=-0.92, scale=0.28, mat=spark_pink, ink_mat=ink_mat, rays=5, angle_offset=0.1)


def render_windup_giant_pose(pose_index, out_path):
    build_boss_l4m.reset_scene()
    mats = build_boss_l4m.build_materials()
    build_boss_l4m.build_windup_giant_geometry(mats)
    _apply_windup_giant_damage(pose_index)
    build_boss_l4m.add_lights()
    build_boss_l4m.add_ortho_camera()
    build_boss_l4m.configure_render(out_path)
    bpy.ops.render.render(write_still=True)
    build_boss_l4m.apply_toon_ink_and_halftone(out_path)


# ---------------------------------------------------------------------------
# Boss 2: Ink Tyrant (Level 4, 3 poses: Ink Wash, Brush Burst, Overpaint)
# ---------------------------------------------------------------------------


def _apply_ink_tyrant_damage(pose_index):
    if pose_index <= 0:
        return

    ink_mat = _make_emission_mat("DmgL4E_Ink", (0.008, 0.005, 0.018, 1.0), strength=1.0)
    drip_mat = _make_pbr_mat("DmgL4E_Drip", (0.02, 0.01, 0.05, 1.0), roughness=0.20, coat=0.8)
    hl_mat = _make_emission_mat("DmgL4E_Hl", (0.95, 0.96, 1.0, 1.0), strength=1.5)
    spark_yellow = _make_emission_mat("DmgL4E_SparkYellow", (1.0, 0.90, 0.14, 1.0), strength=2.6)
    spark_pink = _make_emission_mat("DmgL4E_SparkPink", (1.0, 0.16, 0.54, 1.0), strength=2.5)
    spark_cyan = _make_emission_mat("DmgL4E_SparkCyan", (0.0, 0.92, 1.0, 1.0), strength=2.4)

    # Pose 1 (Brush Burst) & Pose 2 (Overpaint): cracks, ink leaks, sparks
    _add_crack_pair(
        "DmgL4E_TorsoCrack1",
        [(-0.98, 0.85), (-0.56, 0.52), (-0.28, 0.64), (0.04, 0.24)],
        y_pos=-0.96, outer_r=0.050, inner_r=0.022, dark_mat=ink_mat, glow_mat=spark_cyan,
    )
    _add_crack_pair(
        "DmgL4E_CannonCrackTop",
        [(0.62, 1.24), (1.02, 0.92), (1.38, 1.04), (1.76, 0.78)],
        y_pos=-0.92, outer_r=0.042, inner_r=0.018, dark_mat=ink_mat, glow_mat=spark_yellow,
    )
    _add_crack_pair(
        "DmgL4E_CannonCrackBot",
        [(0.58, -0.72), (0.98, -1.04), (1.42, -0.90), (1.78, -1.16)],
        y_pos=-0.92, outer_r=0.042, inner_r=0.018, dark_mat=ink_mat, glow_mat=spark_pink,
    )

    # Ink leaks weeping from mantle seams and tanks
    _add_ink_drip("DmgL4E_Drip1", (-0.92, 0.42), length=0.72, y_pos=-0.94, width=0.11, mat=drip_mat, highlight_mat=hl_mat)
    _add_ink_drip("DmgL4E_Drip2", (-0.36, -0.42), length=0.68, y_pos=-0.94, width=0.10, mat=drip_mat, highlight_mat=hl_mat)
    _add_ink_drip("DmgL4E_Drip3", (0.86, 1.18), length=0.55, y_pos=-0.92, width=0.09, mat=drip_mat, highlight_mat=hl_mat)

    _add_spark_burst("DmgL4E_SparkTop", (0.56, 0.96), y_pos=-0.98, scale=0.40, mat=spark_yellow, ink_mat=ink_mat, rays=6, angle_offset=0.25)
    _add_spark_burst("DmgL4E_SparkBot", (0.48, -0.92), y_pos=-0.98, scale=0.36, mat=spark_cyan, ink_mat=ink_mat, rays=6, angle_offset=0.6)

    if pose_index >= 2:
        # Phase 2: Overpaint — missing mantle armor plates, massive glowing fissures, heavy ink cascade
        _hide_objects(("MantleShoulderTop", "MantleHip"))

        _add_crack_pair(
            "DmgL4E_OverpaintFissureA",
            [(-1.26, 0.20), (-0.82, -0.10), (-0.38, 0.14), (0.08, -0.32), (0.46, -0.18)],
            y_pos=-0.98, outer_r=0.068, inner_r=0.032, dark_mat=ink_mat, glow_mat=spark_pink,
        )
        _add_crack_pair(
            "DmgL4E_OverpaintFissureB",
            [(-0.68, 1.56), (-0.34, 1.18), (0.06, 1.32), (0.48, 0.96)],
            y_pos=-0.96, outer_r=0.056, inner_r=0.026, dark_mat=ink_mat, glow_mat=spark_yellow,
        )
        _add_crack_pair(
            "DmgL4E_OverpaintFissureC",
            [(-1.35, -0.68), (-0.88, -0.96), (-0.42, -0.78), (0.14, -1.16)],
            y_pos=-0.96, outer_r=0.058, inner_r=0.026, dark_mat=ink_mat, glow_mat=spark_cyan,
        )

        # Heavy cascading ink drips & glowing paint splatters
        _add_ink_drip("DmgL4E_HeavyDrip1", (-1.24, 0.78), length=1.05, y_pos=-0.96, width=0.14, mat=drip_mat, highlight_mat=hl_mat)
        _add_ink_drip("DmgL4E_HeavyDrip2", (0.12, -0.58), length=0.92, y_pos=-0.96, width=0.13, mat=drip_mat, highlight_mat=hl_mat)
        _add_ink_drip("DmgL4E_HeavyDrip3", (1.28, -0.94), length=0.64, y_pos=-0.94, width=0.11, mat=drip_mat, highlight_mat=hl_mat)
        _add_ink_drip("DmgL4E_HeavyDrip4", (-0.58, 1.38), length=0.82, y_pos=-0.95, width=0.12, mat=drip_mat, highlight_mat=hl_mat)

        # Intense Overpaint spark bursts
        _add_spark_burst("DmgL4E_OverSparkCore", (-0.54, 0.08), y_pos=-1.02, scale=0.52, mat=spark_pink, ink_mat=ink_mat, rays=8, angle_offset=0.15)
        _add_spark_burst("DmgL4E_OverSparkCrown", (0.18, 1.54), y_pos=-0.98, scale=0.44, mat=spark_yellow, ink_mat=ink_mat, rays=7, angle_offset=0.4)
        _add_spark_burst("DmgL4E_OverSparkRear", (-1.42, -0.34), y_pos=-0.96, scale=0.42, mat=spark_cyan, ink_mat=ink_mat, rays=6, angle_offset=0.3)


def render_ink_tyrant_pose(pose_index, out_path):
    build_boss_l4e.reset_scene()
    objects = build_boss_l4e.build_ink_tyrant_geometry()
    build_boss_l4e.add_lights()
    w, h = build_boss_l4e.ASSETS["boss_ink_tyrant"]["size"]
    # Frame camera from base objects BEFORE damage meshes so silhouette/scale stay locked
    build_boss_l4e.add_ortho_camera(objects, w, h)
    _apply_ink_tyrant_damage(pose_index)

    scene = bpy.context.scene
    scene.render.resolution_x = w
    scene.render.resolution_y = h
    scene.render.filepath = out_path
    bpy.ops.render.render(write_still=True)
    build_boss_l4e.postprocess_toon_sprite(out_path)


# ---------------------------------------------------------------------------
# Boss 3: Hive Guardian (Level 5, 2 poses: Hive Volley, Overdrive)
# ---------------------------------------------------------------------------


def _apply_hive_guardian_damage(pose_index):
    if pose_index <= 0:
        return
    # Phase 1: Overdrive — cracked/missing upper carapace exposing ivory bone ribs,
    # glowing amber seams, and venting steam from dorsal/ventral exhaust pipes.
    _hide_objects(("CarapacePlate_Top",))

    bone_mat = _make_pbr_mat("DmgL5M_Bone", (0.86, 0.80, 0.64, 1.0), roughness=0.52)
    dark_fissure = _make_pbr_mat("DmgL5M_Fissure", (0.04, 0.02, 0.015, 1.0), roughness=0.95)
    amber_seam = _make_emission_mat("DmgL5M_AmberSeam", (1.0, 0.66, 0.08, 1.0), strength=5.5)
    hot_seam = _make_emission_mat("DmgL5M_HotSeam", (1.0, 0.92, 0.42, 1.0), strength=6.5)
    steam_mat = _make_steam_mat("DmgL5M_Steam", rgba=(0.82, 0.90, 0.86, 1.0), alpha=0.52, emission_strength=0.42)

    # Exposed ivory bone ribs arcing across the stripped upper thorax
    for i, x_off in enumerate((-0.86, -0.48, -0.10, 0.28)):
        _add_bone_rib(
            f"DmgL5M_BoneRib_{i}",
            [
                (x_off - 0.14, 0.42),
                (x_off - 0.04, 0.72),
                (x_off + 0.12, 0.92),
                (x_off + 0.26, 0.84),
            ],
            y_pos=-0.52,
            radius=0.055,
            mat=bone_mat,
        )

    # Glowing amber heat seams splitting the lower carapace, skull helm, and thorax
    _add_crack_pair(
        "DmgL5M_SeamBotCarapace",
        [(-0.98, -0.56), (-0.54, -0.78), (-0.12, -0.66), (0.34, -0.88), (0.62, -0.70)],
        y_pos=-0.60, outer_r=0.048, inner_r=0.026, dark_mat=dark_fissure, glow_mat=amber_seam,
    )
    _add_crack_pair(
        "DmgL5M_SeamSkull",
        [(0.64, 0.34), (0.94, 0.12), (1.18, 0.20), (1.44, -0.08)],
        y_pos=-0.65, outer_r=0.042, inner_r=0.022, dark_mat=dark_fissure, glow_mat=hot_seam,
    )
    _add_crack_pair(
        "DmgL5M_SeamThorax",
        [(-1.26, 0.18), (-0.82, 0.04), (-0.42, 0.22), (0.04, 0.48)],
        y_pos=-0.58, outer_r=0.046, inner_r=0.024, dark_mat=dark_fissure, glow_mat=amber_seam,
    )

    # Venting steam plumes from rear steam pipes and cracked dorsal hull
    _add_steam_plume("DmgL5M_SteamTop", (-1.52, 1.12), (-0.65, 0.45), count=4, base_r=0.11, step=0.16, y_pos=-0.42, mat=steam_mat)
    _add_steam_plume("DmgL5M_SteamBot", (-1.52, -1.12), (-0.65, -0.45), count=4, base_r=0.11, step=0.16, y_pos=-0.42, mat=steam_mat)
    _add_steam_plume("DmgL5M_SteamRib", (-0.36, 0.88), (-0.35, 0.72), count=3, base_r=0.09, step=0.14, y_pos=-0.56, mat=steam_mat)


def render_hive_guardian_pose(pose_index, out_path):
    build_boss_l5m.reset_biomech_scene()
    mats = build_boss_l5m.build_materials()
    build_boss_l5m.build_hive_guardian_geometry(mats)
    _apply_hive_guardian_damage(pose_index)
    build_boss_l5m.add_lights()
    build_boss_l5m.add_ortho_camera()
    build_boss_l5m.configure_render(out_path)
    bpy.ops.render.render(write_still=True)
    build_boss_l5m.apply_biomech_outline(out_path)


# ---------------------------------------------------------------------------
# Boss 4: Forge Core (Level 5, 3 poses: Furnace, Pistons, Overheat)
# ---------------------------------------------------------------------------


def _apply_forge_core_damage(pose_index):
    if pose_index <= 0:
        return

    bone_mat = _make_pbr_mat("DmgL5E_Bone", (0.86, 0.79, 0.62, 1.0), roughness=0.50)
    dark_fissure = _make_pbr_mat("DmgL5E_Fissure", (0.04, 0.02, 0.015, 1.0), roughness=0.95)
    amber_seam = _make_emission_mat("DmgL5E_AmberSeam", (1.0, 0.56, 0.05, 1.0), strength=6.0)
    hot_seam = _make_emission_mat("DmgL5E_HotSeam", (1.0, 0.94, 0.48, 1.0), strength=8.5)
    steam_mat = _make_steam_mat("DmgL5E_Steam", rgba=(0.86, 0.90, 0.86, 1.0), alpha=0.54, emission_strength=0.45)

    # Pose 1 (Pistons) & Pose 2 (Overheat): glowing amber seams, exposed bone struts, venting steam
    _add_crack_pair(
        "DmgL5E_BoilerSeam",
        [(-1.95, 0.68), (-1.42, 0.34), (-0.98, 0.52), (-0.52, 0.14)],
        y_pos=-0.56, outer_r=0.058, inner_r=0.032, dark_mat=dark_fissure, glow_mat=amber_seam,
    )
    _add_crack_pair(
        "DmgL5E_LowerBoilerSeam",
        [(-1.88, -0.58), (-1.36, -0.32), (-0.88, -0.56), (-0.42, -0.22)],
        y_pos=-0.56, outer_r=0.056, inner_r=0.030, dark_mat=dark_fissure, glow_mat=amber_seam,
    )

    # Exposed ivory bone ribs cracking through rear boiler casing
    for i, z_off in enumerate((-0.44, 0.0, 0.44)):
        _add_bone_rib(
            f"DmgL5E_RearBone_{i}",
            [(-1.72, z_off - 0.16), (-1.36, z_off), (-1.02, z_off + 0.14)],
            y_pos=-0.52,
            radius=0.062,
            mat=bone_mat,
        )

    # Venting steam from piston joints and upper/lower steam vents
    _add_steam_plume("DmgL5E_SteamVentTop", (-1.38, 2.08), (-0.55, 0.35), count=4, base_r=0.14, step=0.20, y_pos=-0.46, mat=steam_mat)
    _add_steam_plume("DmgL5E_SteamVentBot", (-1.38, -2.08), (-0.55, -0.35), count=4, base_r=0.14, step=0.20, y_pos=-0.46, mat=steam_mat)
    _add_steam_plume("DmgL5E_SteamPistonTop", (1.02, 1.38), (0.28, 0.65), count=3, base_r=0.12, step=0.18, y_pos=-0.54, mat=steam_mat)

    if pose_index >= 2:
        # Phase 2: Overheat — strip fore copper guards to expose bone ribcages,
        # blaze molten amber/white-hot cracks across the core ring, heavy steam eruption
        _hide_objects(("ForeCopperGuard_Top", "ForeCopperGuard_Bot"))

        for side_tag, sign in (("Top", 1.0), ("Bot", -1.0)):
            for i, x_off in enumerate((1.12, 1.48, 1.84)):
                _add_bone_rib(
                    f"DmgL5E_ForeBone_{side_tag}_{i}",
                    [
                        (x_off - 0.10, sign * 0.88),
                        (x_off + 0.04, sign * 1.16),
                        (x_off + 0.18, sign * 1.34),
                    ],
                    y_pos=-0.44,
                    radius=0.065,
                    mat=bone_mat,
                )

        # Molten overheat fissures across the core containment ring & boiler
        _add_crack_pair(
            "DmgL5E_OverheatCoreA",
            [(-0.78, 0.86), (-0.32, 0.56), (0.18, 0.72), (0.76, 0.44), (1.18, 0.62)],
            y_pos=-0.84, outer_r=0.070, inner_r=0.040, dark_mat=dark_fissure, glow_mat=hot_seam,
        )
        _add_crack_pair(
            "DmgL5E_OverheatCoreB",
            [(-0.78, -0.86), (-0.28, -0.54), (0.22, -0.74), (0.78, -0.46), (1.18, -0.64)],
            y_pos=-0.84, outer_r=0.070, inner_r=0.040, dark_mat=dark_fissure, glow_mat=hot_seam,
        )
        _add_crack_pair(
            "DmgL5E_OverheatCross",
            [(-1.25, 0.95), (-0.72, 0.28), (-0.92, -0.24), (-1.32, -0.92)],
            y_pos=-0.62, outer_r=0.066, inner_r=0.036, dark_mat=dark_fissure, glow_mat=hot_seam,
        )

        # Additional heavy steam clouds from fore vents and lower pistons
        _add_steam_plume("DmgL5E_OverSteamForeTop", (0.78, 1.92), (0.30, 0.45), count=4, base_r=0.14, step=0.18, y_pos=-0.52, mat=steam_mat)
        _add_steam_plume("DmgL5E_OverSteamForeBot", (0.78, -1.92), (0.30, -0.45), count=4, base_r=0.14, step=0.18, y_pos=-0.52, mat=steam_mat)
        _add_steam_plume("DmgL5E_OverSteamRear", (-2.12, 0.05), (-0.55, 0.15), count=3, base_r=0.15, step=0.18, y_pos=-0.54, mat=steam_mat)


def render_forge_core_pose(pose_index, out_path):
    build_boss_l5e.reset_scene()
    mats = build_boss_l5e.build_materials()
    build_boss_l5e.build_forge_core_geometry(mats)
    _apply_forge_core_damage(pose_index)
    build_boss_l5e.add_lights()
    if pose_index >= 2:
        glow = bpy.data.objects.get("CoreFurnaceGlow")
        if glow is not None and glow.data is not None:
            glow.data.energy *= 1.8
    build_boss_l5e.add_ortho_camera()
    build_boss_l5e.configure_render(out_path)
    bpy.ops.render.render(write_still=True)
    build_boss_l5e.apply_biomech_outline(out_path)


RENDERERS = {
    "boss_windup_giant": render_windup_giant_pose,
    "boss_ink_tyrant": render_ink_tyrant_pose,
    "boss_hive_guardian": render_hive_guardian_pose,
    "boss_forge_core": render_forge_core_pose,
}


# ---------------------------------------------------------------------------
# Strip assembly and contact sheet
# ---------------------------------------------------------------------------


def build_strip(spec, tmp_dir):
    key = spec["key"]
    fw, fh = spec["frame_size"]
    n_poses = spec["poses"]
    renderer = RENDERERS[key]

    frames = []
    for pose_idx in range(n_poses):
        tmp_path = os.path.join(tmp_dir, f"{key}_pose{pose_idx}.png")
        print(f"[poses-l45] rendering {key} pose {pose_idx}/{n_poses - 1} ({spec['phases'][pose_idx]})", flush=True)
        renderer(pose_idx, tmp_path)
        arr = extras_build.image_array(tmp_path)
        if arr.shape[0] != fh or arr.shape[1] != fw:
            raise RuntimeError(f"unexpected frame size for {key} pose {pose_idx}: {arr.shape[1]}x{arr.shape[0]} != {fw}x{fh}")
        frames.append(arr)

    strip = np.concatenate(frames, axis=1)
    out_level = os.path.join(spec["level_dir"], f"{key}.png")
    out_extras = os.path.join(L1_EXTRAS_DIR, f"{key}.png")
    extras_build.write_image(out_level, strip)
    shutil.copyfile(out_level, out_extras)
    print(
        f"[poses-l45] wrote {key}.png ({strip.shape[1]}x{strip.shape[0]}, {n_poses} poses) + extras copy",
        flush=True,
    )
    return frames


def build_contact_sheet(all_frames):
    """Assemble assets/poses_contact.png showing every pose of all four bosses."""
    cfg = CONTACT_CFG
    margin = cfg["margin"]
    row_gap = cfg["row_gap"]
    col_gap = cfg["col_gap"]
    header_h = cfg["header_h"]

    max_row_w = max(
        spec["poses"] * spec["frame_size"][0] + (spec["poses"] - 1) * col_gap
        for spec in BOSS_SPECS
    )
    total_h = (
        margin * 2
        + sum(spec["frame_size"][1] + header_h for spec in BOSS_SPECS)
        + row_gap * (len(BOSS_SPECS) - 1)
    )
    total_w = margin * 2 + max_row_w

    canvas = np.zeros((total_h, total_w, 4), dtype=np.float32)
    t = np.linspace(0.0, 1.0, total_h, dtype=np.float32)[:, None, None]
    bg_bot = np.array(cfg["bg_bot"], dtype=np.float32)
    bg_top = np.array(cfg["bg_top"], dtype=np.float32)
    canvas[:] = bg_bot * (1.0 - t) + bg_top * t

    # Blender image_array is bottom-up: place first boss at the top row.
    cursor_top = total_h - margin
    for spec in BOSS_SPECS:
        key = spec["key"]
        fw, fh = spec["frame_size"]
        frames = all_frames[key]
        is_toon = spec["style"] == "toon"
        panel_col = cfg["panel_toon"] if is_toon else cfg["panel_biomech"]
        border_col = cfg["border_toon"] if is_toon else cfg["border_biomech"]

        row_bottom = cursor_top - header_h - fh
        # Accent bar along the top of the row
        row_w = spec["poses"] * fw + (spec["poses"] - 1) * col_gap
        extras_build.draw_rect(
            canvas, margin, cursor_top - cfg["accent_h"], margin + row_w, cursor_top, border_col
        )

        for idx, frame in enumerate(frames):
            x0 = margin + idx * (fw + col_gap)
            y0 = row_bottom
            extras_build.draw_rect(canvas, x0 - 2, y0 - 2, x0 + fw + 2, y0 + fh + 2, border_col)
            extras_build.draw_rect(canvas, x0, y0, x0 + fw, y0 + fh, panel_col)
            extras_build.composite(canvas, frame, x0, y0)
            # Pose index pip markers along top-left of each cell
            for pip in range(idx + 1):
                px0 = x0 + 8 + pip * 12
                py0 = y0 + fh - 14
                extras_build.draw_rect(canvas, px0, py0, px0 + 8, py0 + 8, border_col)

        cursor_top = row_bottom - row_gap

    out_path = cfg["out_path"]
    extras_build.write_image(out_path, canvas)
    print(f"[poses-l45] wrote contact sheet {out_path} ({total_w}x{total_h})", flush=True)


def _split_strip(arr, n_poses):
    fw = arr.shape[1] // n_poses
    return [arr[:, i * fw:(i + 1) * fw, :].copy() for i in range(n_poses)]


def main():
    t0 = time.time()
    extra = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    only_key = None
    contact_only = "--contact-only" in extra
    if "--only" in extra:
        only_key = extra[extra.index("--only") + 1]

    all_frames = {}
    if not contact_only:
        with tempfile.TemporaryDirectory(prefix="boss_poses_l45_") as tmp_dir:
            for spec in BOSS_SPECS:
                if only_key is not None and spec["key"] != only_key:
                    continue
                all_frames[spec["key"]] = build_strip(spec, tmp_dir)

    if only_key is None:
        for spec in BOSS_SPECS:
            key = spec["key"]
            if key not in all_frames:
                strip_path = os.path.join(spec["level_dir"], f"{key}.png")
                all_frames[key] = _split_strip(extras_build.image_array(strip_path), spec["poses"])
        build_contact_sheet(all_frames)
    print(f"[poses-l45] done in {time.time() - t0:.1f}s", flush=True)


if __name__ == "__main__":
    main()
