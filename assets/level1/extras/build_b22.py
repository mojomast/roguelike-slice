"""Procedural Level 1 neon synthwave B22 extras (boss_hive_mother, enemy_orbiter).

Builds:
  - assets/level1/extras/boss_hive_mother.png (288x224, facing +X): bloated
    insectoid mothership with two glowing egg sacs on its flanks and a ribbed
    carapace.
  - assets/level1/extras/enemy_orbiter.png (64x64, symmetric): compact
    four-armed emitter drone with a glowing hub.

Imports shared helpers from assets/level1/extras/build.py and
assets/level1/_shared/neon_style.py without modifying them.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level1/extras/build_b22.py
"""
import copy
import math
import os
import sys
import time

import bpy

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
SHARED_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "_shared"))
for path in (SCRIPT_DIR, SHARED_DIR):
    if path not in sys.path:
        sys.path.insert(0, path)

import build as extras_build  # noqa: E402
import neon_style  # noqa: E402

SEED = 2201
AREA = "extras_b22"
OUT_DIR = os.environ.get("LEVEL1_OUT") or SCRIPT_DIR

# Asset specifications for ART-B22 (side view, facing +X like enemy_sniper).
ASSETS = {
    "boss_hive_mother": {"kind": "sprite", "size": (288, 224)},
    "enemy_orbiter": {"kind": "sprite", "size": (64, 64)},
}

STYLE = copy.deepcopy(neon_style.STYLE)
STYLE["camera"]["frames"].update({
    "boss_hive_mother": (5.40, 4.20),
    "enemy_orbiter": (2.30, 2.30),
})
STYLE["palette"].update({
    "sac_glow": (1.00, 0.36, 0.04, 1.0),
    "sac_shell": (0.24, 0.02, 0.16, 1.0),
    "egg_hot": (1.00, 0.86, 0.30, 1.0),
})
STYLE["b22"] = {
    "hive_rim_scale": 1.60,
    "hive_rib_scale": 1.22,
    "hive_detail_scale": 0.92,
    "hive_sac_wire_scale": 1.18,
    "orbiter_rim_scale": 1.48,
    "orbiter_detail_scale": 0.96,
    "sac_fill_strength": 2.6,
    "egg_strength": 10.5,
    "hot_strength": 12.5,
    "glare_threshold": 0.55,
    "glare_size": 6,
    "glare_mix": -0.24,
}


def asset_path(name):
    return os.path.join(OUT_DIR, name + ".png")


def custom_emission(name, rgba, strength):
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


def configure_render(name):
    scene = bpy.context.scene
    width, height = ASSETS[name]["size"]
    cfg = STYLE["b22"]
    scene.render.engine = STYLE["render"]["engine"]
    if hasattr(scene, "eevee") and hasattr(scene.eevee, "taa_render_samples"):
        scene.eevee.taa_render_samples = STYLE["render"]["samples"]
    scene.render.resolution_x = width
    scene.render.resolution_y = height
    scene.render.resolution_percentage = int(
        STYLE["render"]["resolution_percentage"] * STYLE["render_scale"]
    )
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    scene.render.film_transparent = True
    scene.render.filepath = asset_path(name)
    try:
        scene.view_settings.view_transform = STYLE["shading"]["view_transform"]
        scene.view_settings.look = STYLE["shading"]["look"]
        scene.view_settings.exposure = STYLE["shading"]["exposure"]
    except (TypeError, ValueError):
        pass
    scene.use_nodes = False
    if STYLE["render"]["use_glare"]:
        scene.use_nodes = True
        nodes = scene.node_tree.nodes
        nodes.clear()
        layers = nodes.new("CompositorNodeRLayers")
        glare = nodes.new("CompositorNodeGlare")
        glare.glare_type = STYLE["render"]["glare_type"]
        glare.quality = STYLE["render"]["glare_quality"]
        extras_build._set_glare_param(
            glare, "threshold", "Threshold", cfg["glare_threshold"]
        )
        extras_build._set_glare_param(glare, "size", "Size", cfg["glare_size"])
        extras_build._set_glare_param(glare, "mix", "Mix", cfg["glare_mix"])
        comp = nodes.new("CompositorNodeComposite")
        scene.node_tree.links.new(layers.outputs["Image"], glare.inputs["Image"])
        scene.node_tree.links.new(glare.outputs["Image"], comp.inputs["Image"])


def render_asset(name):
    configure_render(name)
    print("[level1-b22] rendering " + name, flush=True)
    bpy.ops.render.render(write_still=True)


def _ellipse_arc(cx, cz, rx, rz, a0, a1, steps=14):
    return [
        (
            cx + math.cos(a0 + (a1 - a0) * i / (steps - 1)) * rx,
            cz + math.sin(a0 + (a1 - a0) * i / (steps - 1)) * rz,
        )
        for i in range(steps)
    ]


def build_boss_hive_mother():
    """288x224 bloated insectoid mothership with two glowing flank egg sacs and ribbed carapace, facing +X."""
    extras_build.reset_scene()
    mats = extras_build.shared_materials("_hive")
    cfg = STYLE["b22"]
    pal = STYLE["palette"]
    mats["sac_shell"] = custom_emission("hive_sac_shell", pal["sac_shell"], 1.2)
    mats["sac_glow"] = custom_emission("hive_sac_glow", pal["sac_glow"], cfg["sac_fill_strength"])
    mats["egg_hot"] = custom_emission("hive_egg_hot", pal["egg_hot"], cfg["egg_strength"])
    mats["white_hot"] = custom_emission("hive_white_hot", pal["white"], cfg["hot_strength"])

    r = STYLE["materials"]["wire_radius"]
    rim_r = r * cfg["hive_rim_scale"]
    rib_r = r * cfg["hive_rib_scale"]
    det_r = r * cfg["hive_detail_scale"]
    sac_r = r * cfg["hive_sac_wire_scale"]

    # 1. Rear ovipositor / brood tail stinger vents on -X
    tail_hull = [
        (-1.62, 0.44),
        (-2.14, 0.24),
        (-2.36, 0.00),
        (-2.14, -0.24),
        (-1.62, -0.44),
    ]
    extras_build.prism("hive_tail", tail_hull, 0.48, mats["hull_dark"])
    extras_build.wire(
        "hive_tail_rim", [extras_build.closed(tail_hull)], mats["violet"], det_r * 1.15, -0.34
    )
    extras_build.plate(
        "hive_tail_vent",
        [(-2.20, 0.14), (-2.44, 0.00), (-2.20, -0.14)],
        mats["orange"],
        -0.36,
    )
    extras_build.plate(
        "hive_tail_vent_hot",
        [(-2.20, 0.06), (-2.34, 0.00), (-2.20, -0.06)],
        mats["white_hot"],
        -0.37,
    )

    # 2. Bloated insectoid abdomen + thorax main carapace hull
    body_hull = [
        (-1.82, 0.36),
        (-1.46, 0.94),
        (-0.82, 1.18),
        (-0.08, 1.14),
        (0.62, 0.96),
        (1.24, 0.68),
        (1.66, 0.32),
        (1.78, 0.00),
        (1.66, -0.32),
        (1.24, -0.68),
        (0.62, -0.96),
        (-0.08, -1.14),
        (-0.82, -1.18),
        (-1.46, -0.94),
        (-1.82, -0.36),
    ]
    extras_build.prism("hive_body_hull", body_hull, 0.84, mats["hull_dark"])
    extras_build.wire(
        "hive_body_rim", [extras_build.closed(body_hull)], mats["magenta"], rim_r, -0.46
    )

    # 3. Two prominent glowing egg sacs on the upper (+Z) and lower (-Z) flanks
    for side, tag in ((1.0, "top"), (-1.0, "bot")):
        sac_cx, sac_cz = -0.34, side * 1.18
        sac_rx, sac_rz = 1.02, 0.56

        # Armored cradle flange anchoring the egg sac to the main carapace
        cradle = [
            (sac_cx - 1.14, side * 0.88),
            (sac_cx - 0.82, side * 1.38),
            (sac_cx + 0.72, side * 1.36),
            (sac_cx + 1.08, side * 0.86),
            (sac_cx + 0.68, side * 0.72),
            (sac_cx - 0.78, side * 0.74),
        ]
        extras_build.prism(f"hive_sac_cradle_{tag}", cradle, 0.50, mats["hull"])
        extras_build.wire(
            f"hive_sac_cradle_rim_{tag}",
            [extras_build.closed(cradle)],
            mats["cyan"],
            det_r * 1.1,
            -0.44,
        )

        # Glowing translucent sac membrane
        sac_outline = extras_build.circle(sac_cx, sac_cz, sac_rz, 32, xradius=sac_rx)
        extras_build.prism(f"hive_sac_base_{tag}", sac_outline, 0.56, mats["sac_shell"])
        extras_build.plate(
            f"hive_sac_glow_{tag}",
            extras_build.circle(sac_cx, sac_cz, sac_rz * 0.84, 28, xradius=sac_rx * 0.86),
            mats["sac_glow"],
            -0.48,
        )
        extras_build.wire(
            f"hive_sac_rim_{tag}",
            [extras_build.closed(sac_outline)],
            mats["orange"],
            sac_r,
            -0.50,
        )

        # Internal glowing egg nodes inside each flank sac
        egg_positions = (
            (sac_cx - 0.48, sac_cz + side * 0.04, 0.16),
            (sac_cx - 0.10, sac_cz + side * 0.12, 0.19),
            (sac_cx + 0.30, sac_cz + side * 0.06, 0.17),
            (sac_cx + 0.62, sac_cz - side * 0.04, 0.13),
        )
        for e_idx, (ex, ez, er) in enumerate(egg_positions):
            extras_build.plate(
                f"hive_egg_outer_{tag}_{e_idx}",
                extras_build.circle(ex, ez, er, 16, xradius=er * 1.12),
                mats["egg_hot"],
                -0.51,
            )
            extras_build.plate(
                f"hive_egg_core_{tag}_{e_idx}",
                extras_build.circle(ex + 0.02, ez, er * 0.46, 12),
                mats["white_hot"],
                -0.52,
            )

        # Chitinous rib straps clasping over each egg sac
        straps = []
        for sx in (sac_cx - 0.52, sac_cx + 0.02, sac_cx + 0.50):
            dx = (sx - sac_cx) / sac_rx
            h = sac_rz * math.sqrt(max(0.05, 1.0 - dx * dx))
            straps.append([
                (sx - 0.06, sac_cz - side * h * 0.85),
                (sx + 0.04, sac_cz + side * h * 0.98),
            ])
        extras_build.wire(f"hive_sac_straps_{tag}", straps, mats["magenta"], det_r * 0.95, -0.53)

    # 4. Ribbed carapace plates curving across the bloated insectoid body
    rib_xs = (-1.42, -1.04, -0.62, -0.18, 0.26, 0.68, 1.06)
    rib_curves = []
    for idx, rx in enumerate(rib_xs):
        # Match local vertical half-height of the bloated carapace
        norm = (rx + 0.20) / 1.80
        half_z = 1.06 * math.sqrt(max(0.18, 1.0 - 0.72 * norm * norm))
        curve = []
        for s in range(9):
            t = -1.0 + 2.0 * s / 8.0
            z = t * half_z
            # Curve each rib backward at the spine and forward at the midline
            x_bow = rx + 0.20 * (1.0 - t * t)
            curve.append((x_bow, z))
        rib_curves.append(curve)

        # Segmented raised armor plate band between ribs
        if idx < len(rib_xs) - 1:
            nx = rib_xs[idx + 1]
            mid_z = half_z * 0.72
            plate_poly = [
                (rx + 0.08, mid_z),
                (nx - 0.06, mid_z * 0.94),
                (nx + 0.06, 0.0),
                (nx - 0.06, -mid_z * 0.94),
                (rx + 0.08, -mid_z),
                (rx + 0.18, 0.0),
            ]
            extras_build.plate(f"hive_carapace_seg_{idx}", plate_poly, mats["hull"], -0.47)

    extras_build.wire("hive_carapace_ribs", rib_curves, mats["cyan"], rib_r, -0.49)

    # Central dorsal-to-ventral biomechanical spine conduit
    spine_lines = [
        [(-1.66, 0.00), (1.36, 0.00)],
        [(-1.38, 0.42), (1.14, 0.34)],
        [(-1.38, -0.42), (1.14, -0.34)],
    ]
    extras_build.wire("hive_spine_conduits", spine_lines, mats["violet"], det_r * 0.88, -0.48)

    # Pulsing central brood core reactor visible through the forward thorax
    extras_build.plate(
        "hive_core_outer",
        extras_build.circle(0.42, 0.00, 0.36, 24, xradius=0.44),
        mats["magenta"],
        -0.50,
    )
    extras_build.plate(
        "hive_core_mid",
        extras_build.circle(0.46, 0.00, 0.22, 20, xradius=0.26),
        mats["orange"],
        -0.51,
    )
    extras_build.plate(
        "hive_core_hot",
        extras_build.circle(0.50, 0.00, 0.11, 16, xradius=0.14),
        mats["white_hot"],
        -0.52,
    )

    # 5. Insectoid armored head crest, compound eye cluster, and twin mandibles facing +X
    head_hull = [
        (1.18, 0.54),
        (1.74, 0.46),
        (2.04, 0.18),
        (2.04, -0.18),
        (1.74, -0.46),
        (1.18, -0.54),
        (1.38, 0.00),
    ]
    extras_build.prism("hive_head", head_hull, 0.62, mats["hull"])
    extras_build.wire(
        "hive_head_rim", [extras_build.closed(head_hull)], mats["cyan"], rim_r * 0.90, -0.51
    )

    # Compound insectoid eyes on the forward brow (+X)
    for side, tag in ((1.0, "top"), (-1.0, "bot")):
        extras_build.plate(
            f"hive_eye_{tag}",
            extras_build.circle(1.68, side * 0.22, 0.11, 14, xradius=0.16),
            mats["egg_hot"],
            -0.53,
        )
        extras_build.plate(
            f"hive_eye_hot_{tag}",
            extras_build.circle(1.74, side * 0.22, 0.05, 12, xradius=0.07),
            mats["white_hot"],
            -0.54,
        )

    # Forward curved pincer mandibles pointing +X
    for side, tag in ((1.0, "top"), (-1.0, "bot")):
        mandible = [
            (1.72, side * 0.42),
            (2.26, side * 0.50),
            (2.46, side * 0.24),
            (2.14, side * 0.26),
            (1.78, side * 0.20),
        ]
        extras_build.prism(f"hive_mandible_{tag}", mandible, 0.34, mats["hull_dark"])
        extras_build.wire(
            f"hive_mandible_rim_{tag}",
            [extras_build.closed(mandible)],
            mats["magenta"],
            det_r * 1.15,
            -0.53,
        )
        # Forward-swept sensor antennae
        antenna = [
            (1.42, side * 0.52),
            (1.86, side * 0.84),
            (2.22, side * 0.88),
        ]
        extras_build.wire(
            f"hive_antenna_{tag}", [antenna], mats["cyan"], det_r * 0.80, -0.52
        )

    frame_w, _ = STYLE["camera"]["frames"]["boss_hive_mother"]
    extras_build.side_camera(frame_w)
    render_asset("boss_hive_mother")


def build_enemy_orbiter():
    """64x64 compact four-armed emitter drone with a glowing hub, symmetric."""
    extras_build.reset_scene()
    mats = extras_build.shared_materials("_orbiter")
    cfg = STYLE["b22"]
    mats["white_hot"] = custom_emission("orb_white_hot", STYLE["palette"]["white"], cfg["hot_strength"])

    r = STYLE["materials"]["wire_radius"]
    rim_r = r * cfg["orbiter_rim_scale"]
    det_r = r * cfg["orbiter_detail_scale"]

    # 1. Central octagonal armored chassis hub
    hub_outer = [
        (
            math.cos(i * math.tau / 8.0 + math.pi / 8.0) * 0.52,
            math.sin(i * math.tau / 8.0 + math.pi / 8.0) * 0.52,
        )
        for i in range(8)
    ]
    extras_build.prism("orbiter_hub", hub_outer, 0.40, mats["hull_dark"])
    extras_build.wire(
        "orbiter_hub_rim", [extras_build.closed(hub_outer)], mats["cyan"], rim_r, -0.26
    )

    # 2. Four symmetric emitter arms radiating along the cardinal axes (+X, +Z, -X, -Z)
    for idx in range(4):
        ang = idx * math.tau / 4.0
        ca, sa = math.cos(ang), math.sin(ang)

        def rot(lx, lz):
            return (lx * ca - lz * sa, lx * sa + lz * ca)

        # Tapered armored emitter arm
        arm_poly = [
            rot(0.42, 0.16),
            rot(0.84, 0.12),
            rot(0.94, 0.00),
            rot(0.84, -0.12),
            rot(0.42, -0.16),
        ]
        extras_build.prism(f"orbiter_arm_{idx}", arm_poly, 0.30, mats["hull"])
        extras_build.wire(
            f"orbiter_arm_rim_{idx}",
            [extras_build.closed(arm_poly)],
            mats["magenta"],
            det_r * 1.15,
            -0.28,
        )

        # Energy conduit running down the center of each arm
        extras_build.wire(
            f"orbiter_arm_conduit_{idx}",
            [[rot(0.44, 0.0), rot(0.86, 0.0)]],
            mats["cyan"],
            det_r * 0.95,
            -0.29,
        )

        # Glowing emitter node at the tip of each arm
        tip_x, tip_z = rot(0.92, 0.0)
        extras_build.plate(
            f"orbiter_tip_glow_{idx}",
            extras_build.circle(tip_x, tip_z, 0.10, 14),
            mats["orange"],
            -0.30,
        )
        extras_build.plate(
            f"orbiter_tip_hot_{idx}",
            extras_build.circle(tip_x, tip_z, 0.05, 10),
            mats["white_hot"],
            -0.31,
        )

    # 3. Four symmetric diagonal stabilizer struts linking the arms
    struts = []
    for idx in range(4):
        ang = idx * math.tau / 4.0 + math.pi / 4.0
        ca, sa = math.cos(ang), math.sin(ang)
        struts.append([
            (ca * 0.48, sa * 0.48),
            (ca * 0.64, sa * 0.64),
        ])
    extras_build.wire("orbiter_diag_struts", struts, mats["violet"], det_r * 0.90, -0.27)

    # 4. Central glowing emitter hub (concentric neon core)
    extras_build.plate(
        "orbiter_core_violet",
        extras_build.circle(0.0, 0.0, 0.36, 24),
        mats["violet"],
        -0.29,
    )
    extras_build.plate(
        "orbiter_core_magenta",
        extras_build.circle(0.0, 0.0, 0.27, 24),
        mats["magenta"],
        -0.30,
    )
    extras_build.wire(
        "orbiter_core_ring",
        [extras_build.closed(extras_build.circle(0.0, 0.0, 0.27, 24))],
        mats["cyan"],
        det_r * 0.85,
        -0.31,
    )
    extras_build.plate(
        "orbiter_core_orange",
        extras_build.circle(0.0, 0.0, 0.17, 20),
        mats["orange"],
        -0.32,
    )
    extras_build.plate(
        "orbiter_core_white",
        extras_build.circle(0.0, 0.0, 0.095, 16),
        mats["white_hot"],
        -0.33,
    )

    frame_w, _ = STYLE["camera"]["frames"]["enemy_orbiter"]
    extras_build.side_camera(frame_w)
    render_asset("enemy_orbiter")


BUILDERS = {
    "boss_hive_mother": build_boss_hive_mother,
    "enemy_orbiter": build_enemy_orbiter,
}


def main():
    t0 = time.monotonic()
    os.makedirs(OUT_DIR, exist_ok=True)
    for name in ASSETS:
        BUILDERS[name]()
    elapsed = time.monotonic() - t0
    print(f"[level1-b22] complete in {elapsed:.2f}s", flush=True)


if __name__ == "__main__":
    main()
