"""Procedural Level 1 neon synthwave B20 assets: enemy_sower (80x56) and enemy_brood_pod (96x96).

Builds:
  - assets/level1/extras/enemy_sower.png (80x56, facing +X): sleek aerodynamic
    seeder craft with a glowing seed hopper packed with energy seeds at its tail.
  - assets/level1/extras/enemy_brood_pod.png (96x96, facing +X): bulbous
    organic-mechanical egg pod with visible small swarmlings suspended inside
    translucent incubator panels.

Imports helpers from assets/level1/extras/build.py and
assets/level1/_shared/neon_style.py without modifying them.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level1/extras/build_b20.py
"""
import copy
import math
import os
import sys

import bpy

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
SHARED_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "_shared"))
for path in (SCRIPT_DIR, SHARED_DIR):
    if path not in sys.path:
        sys.path.insert(0, path)

import build as extras_build  # noqa: E402
import neon_style  # noqa: E402

SEED = 1020
OUT_DIR = os.environ.get("LEVEL1_OUT") or SCRIPT_DIR

ASSETS = {
    "enemy_sower": (80, 56),
    "enemy_brood_pod": (96, 96),
}

STYLE = copy.deepcopy(neon_style.STYLE)
STYLE["camera"]["frames"]["enemy_sower"] = (2.86, 2.00)
STYLE["camera"]["frames"]["enemy_brood_pod"] = (2.52, 2.52)
STYLE["b20"] = {
    "rim_scale": 1.38,
    "detail_scale": 0.90,
    "fin_scale": 1.12,
    "hull_depth": 0.34,
    "body_alpha": 0.94,
    "hopper_glass_alpha": 0.50,
    "hopper_glass_strength": 2.4,
    "panel_glass_alpha": 0.42,
    "panel_glass_strength": 1.7,
    "seed_hot_strength": 11.5,
    "eye_hot_strength": 10.5,
    "glare_threshold": 0.58,
    "glare_size": 5,
    "glare_mix": -0.26,
}


def asset_path(name):
    return os.path.join(OUT_DIR, name + ".png")


def _translucent_material(name, color_name, strength, alpha):
    """Translucent glowing glass/membrane material for hopper and incubator panels."""
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    mix = nodes.new("ShaderNodeMixShader")
    mix.inputs["Fac"].default_value = alpha
    transp = nodes.new("ShaderNodeBsdfTransparent")
    emit = nodes.new("ShaderNodeEmission")
    emit.inputs["Color"].default_value = STYLE["palette"][color_name]
    emit.inputs["Strength"].default_value = strength
    links.new(transp.outputs["BSDF"], mix.inputs[1])
    links.new(emit.outputs["Emission"], mix.inputs[2])
    links.new(mix.outputs["Shader"], out.inputs["Surface"])
    if hasattr(mat, "blend_method"):
        mat.blend_method = "BLEND"
    return mat


def _ellipse_points(cx, cz, rx, rz, count=28, start=0.0, end=math.tau):
    pts = []
    for i in range(count):
        t = start + (end - start) * (i / float(count))
        pts.append((cx + math.cos(t) * rx, cz + math.sin(t) * rz))
    return pts


def _arc_points(cx, cz, rx, rz, a0, a1, steps=12):
    return [
        (
            cx + math.cos(a0 + (a1 - a0) * (i / float(steps))) * rx,
            cz + math.sin(a0 + (a1 - a0) * (i / float(steps))) * rz,
        )
        for i in range(steps + 1)
    ]


def configure_render(name):
    scene = bpy.context.scene
    width, height = ASSETS[name]
    cfg = STYLE["b20"]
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


def build_enemy_sower():
    """80x56 neon synthwave sleek seeder craft facing +X with glowing tail seed hopper."""
    extras_build.reset_scene()
    cfg = STYLE["b20"]
    mats = extras_build.shared_materials("_sower")
    mats["hull_solid"] = extras_build.hull_material(
        "sow_hull_solid", alpha=cfg["body_alpha"]
    )
    mats["seed_hot"] = extras_build.emission_material(
        "sow_seed_hot", "white", cfg["seed_hot_strength"]
    )
    mats["hopper_glass"] = _translucent_material(
        "sow_hopper_glass",
        "orange",
        cfg["hopper_glass_strength"],
        cfg["hopper_glass_alpha"],
    )

    r = STYLE["materials"]["wire_radius"]
    rim_r = r * cfg["rim_scale"]
    det_r = r * cfg["detail_scale"]
    fin_r = r * cfg["fin_scale"]

    # 1. Swept dorsal & ventral stabilizer fins (swept back from mid-hull)
    top_fin = [
        (0.46, 0.22),
        (-0.08, 0.72),
        (-0.54, 0.68),
        (-0.34, 0.30),
    ]
    bot_fin = [
        (0.42, -0.22),
        (-0.10, -0.70),
        (-0.56, -0.64),
        (-0.34, -0.30),
    ]
    extras_build.prism("sow_top_fin", top_fin, 0.20, mats["hull_dark"])
    extras_build.prism("sow_bot_fin", bot_fin, 0.20, mats["hull_dark"])
    extras_build.wire("sow_top_fin_rim", [extras_build.closed(top_fin)], mats["magenta"], fin_r, -0.22)
    extras_build.wire("sow_bot_fin_rim", [extras_build.closed(bot_fin)], mats["magenta"], fin_r, -0.22)
    extras_build.wire(
        "sow_fin_trim",
        [
            [(0.28, 0.28), (-0.12, 0.60), (-0.42, 0.58)],
            [(0.26, -0.28), (-0.12, -0.58), (-0.44, -0.54)],
        ],
        mats["cyan"],
        det_r,
        -0.25,
    )

    # 2. Sleek tapered forward fuselage pointing right (+X)
    fuselage = [
        (-0.44, 0.34),
        (0.18, 0.32),
        (0.76, 0.17),
        (1.22, 0.00),
        (0.76, -0.17),
        (0.18, -0.30),
        (-0.44, -0.32),
        (-0.56, 0.00),
    ]
    extras_build.prism("sow_fuselage", fuselage, cfg["hull_depth"], mats["hull_solid"])
    extras_build.wire(
        "sow_fuselage_rim", [extras_build.closed(fuselage)], mats["magenta"], rim_r, -0.26
    )

    # Forward cyan canopy visor & nose sensor needle (+X)
    canopy = [
        (0.14, 0.22),
        (0.64, 0.14),
        (0.84, 0.04),
        (0.54, 0.02),
        (0.10, 0.08),
    ]
    extras_build.plate("sow_canopy_fill", canopy, mats["cyan"], -0.29)
    extras_build.wire(
        "sow_canopy_glint", [[(0.24, 0.16), (0.66, 0.09)]], mats["white"], det_r * 0.85, -0.31
    )
    extras_build.plate(
        "sow_nose_tip",
        [(1.02, 0.055), (1.26, 0.00), (1.02, -0.055)],
        mats["white"],
        -0.30,
    )

    # Mid-body energy conduits feeding the tail seed hopper
    conduits = [
        [(0.82, -0.04), (0.04, -0.08), (-0.42, -0.10)],
        [(0.06, 0.18), (-0.40, 0.20)],
        [(-0.08, 0.26), (-0.08, -0.24)],
        [(0.24, 0.24), (0.24, -0.22)],
    ]
    extras_build.wire("sow_conduits", conduits, mats["violet"], det_r, -0.28)

    # 3. Prominent glowing seed hopper at the tail (-X)
    hopper_cx, hopper_cz = -0.80, 0.00
    hopper_outline = _ellipse_points(hopper_cx, hopper_cz, 0.44, 0.42, count=24)
    extras_build.prism("sow_hopper_back", hopper_outline, 0.30, mats["hull_dark"])
    extras_build.plate("sow_hopper_glass", hopper_outline, mats["hopper_glass"], -0.24)
    extras_build.wire(
        "sow_hopper_rim",
        [extras_build.closed(hopper_outline)],
        mats["orange"],
        rim_r * 1.15,
        -0.28,
    )

    # Glowing energy seeds visibly packed inside the translucent tail hopper
    seed_specs = (
        (-0.62, 0.16, 0.095),
        (-0.90, 0.19, 0.090),
        (-0.76, 0.00, 0.115),
        (-1.02, -0.02, 0.085),
        (-0.64, -0.17, 0.095),
        (-0.90, -0.18, 0.085),
    )
    for idx, (sx, sz, sr) in enumerate(seed_specs):
        extras_build.plate(
            f"sow_seed_outer_{idx}",
            extras_build.circle(sx, sz, sr, 14),
            mats["orange"],
            -0.30,
        )
        extras_build.plate(
            f"sow_seed_core_{idx}",
            extras_build.circle(sx, sz, sr * 0.52, 10),
            mats["seed_hot"],
            -0.32,
        )

    # Structural cage ribs strapping the glowing hopper to the rear collar
    hopper_ribs = [
        _arc_points(hopper_cx + 0.14, hopper_cz, 0.24, 0.40, -1.35, 1.35, steps=10),
        _arc_points(hopper_cx - 0.12, hopper_cz, 0.24, 0.40, 1.75, 4.55, steps=10),
        [(-0.42, 0.34), (-0.42, -0.34)],
    ]
    extras_build.wire("sow_hopper_cage", hopper_ribs, mats["magenta"], det_r * 1.05, -0.33)

    # Rear seed-ejection chute nozzle at the tail tip (-X)
    chute = [
        (-1.14, 0.14),
        (-1.30, 0.10),
        (-1.30, -0.10),
        (-1.14, -0.14),
    ]
    extras_build.prism("sow_chute_body", chute, 0.22, mats["hull_dark"])
    extras_build.wire("sow_chute_rim", [extras_build.closed(chute)], mats["cyan"], det_r * 1.1, -0.31)
    extras_build.plate(
        "sow_chute_glow",
        [(-1.26, 0.06), (-1.36, 0.00), (-1.26, -0.06)],
        mats["seed_hot"],
        -0.33,
    )

    frame_w, _ = STYLE["camera"]["frames"]["enemy_sower"]
    extras_build.side_camera(frame_w)
    configure_render("enemy_sower")
    print("[level1-extras] rendering enemy_sower", flush=True)
    bpy.ops.render.render(write_still=True)


def _add_mini_swarmling(prefix, cx, cz, scale, mats, det_r, y_base=-0.27):
    """Add a readable miniature swarmling silhouette suspended inside a brood pod panel."""
    # Mini buzzing wings (swept up-back and down-back)
    up_wing = [
        (cx + 0.04 * scale, cz + 0.08 * scale),
        (cx - 0.10 * scale, cz + 0.28 * scale),
        (cx - 0.28 * scale, cz + 0.18 * scale),
    ]
    lo_wing = [
        (cx + 0.02 * scale, cz - 0.08 * scale),
        (cx - 0.10 * scale, cz - 0.26 * scale),
        (cx - 0.26 * scale, cz - 0.16 * scale),
    ]
    extras_build.wire(f"{prefix}_wings", [up_wing, lo_wing], mats["cyan"], det_r * 0.80, y_base - 0.01)

    # Mini dart insect body facing +X
    body = [
        (cx - 0.28 * scale, cz),
        (cx - 0.10 * scale, cz + 0.12 * scale),
        (cx + 0.14 * scale, cz + 0.10 * scale),
        (cx + 0.32 * scale, cz),
        (cx + 0.14 * scale, cz - 0.10 * scale),
        (cx - 0.10 * scale, cz - 0.12 * scale),
    ]
    extras_build.plate(f"{prefix}_body", body, mats["orange"], y_base - 0.02)
    extras_build.wire(
        f"{prefix}_rim", [extras_build.closed(body)], mats["magenta"], det_r * 0.65, y_base - 0.03
    )
    # Bright forward eye (+X)
    extras_build.plate(
        f"{prefix}_eye",
        extras_build.circle(cx + 0.16 * scale, cz + 0.02 * scale, 0.055 * scale, 10),
        mats["eye_hot"],
        y_base - 0.04,
    )


def build_enemy_brood_pod():
    """96x96 neon synthwave bulbous organic-mechanical egg pod with visible swarmlings."""
    extras_build.reset_scene()
    cfg = STYLE["b20"]
    mats = extras_build.shared_materials("_brood_pod")
    mats["hull_solid"] = extras_build.hull_material(
        "brp_hull_solid", alpha=cfg["body_alpha"]
    )
    mats["eye_hot"] = extras_build.emission_material(
        "brp_eye_hot", "white", cfg["eye_hot_strength"]
    )
    mats["panel_glass"] = _translucent_material(
        "brp_panel_glass",
        "cyan",
        cfg["panel_glass_strength"],
        cfg["panel_glass_alpha"],
    )
    mats["panel_bio"] = _translucent_material(
        "brp_panel_bio",
        "violet",
        cfg["panel_glass_strength"] * 0.85,
        cfg["panel_glass_alpha"] * 0.90,
    )

    r = STYLE["materials"]["wire_radius"]
    rim_r = r * cfg["rim_scale"]
    det_r = r * cfg["detail_scale"]

    # 1. Bulbous egg-pod organic-mechanical outer hull (fuller rear, armored prow at +X)
    pod_outline = [
        (-0.98, 0.00),
        (-0.90, 0.44),
        (-0.56, 0.78),
        (-0.08, 0.90),
        (0.46, 0.80),
        (0.86, 0.48),
        (1.04, 0.16),
        (1.04, -0.16),
        (0.86, -0.48),
        (0.46, -0.80),
        (-0.08, -0.90),
        (-0.56, -0.78),
        (-0.90, -0.44),
    ]
    extras_build.prism("brp_hull", pod_outline, cfg["hull_depth"], mats["hull_solid"])
    extras_build.wire(
        "brp_hull_rim", [extras_build.closed(pod_outline)], mats["magenta"], rim_r * 1.1, -0.24
    )

    # 2. Dorsal & ventral mechanical carapace clamps/fins anchoring the organic pod
    top_clamp = [
        (-0.52, 0.76),
        (-0.24, 0.98),
        (0.28, 0.94),
        (0.54, 0.74),
        (0.22, 0.72),
        (-0.28, 0.74),
    ]
    bot_clamp = [
        (-0.52, -0.76),
        (-0.28, -0.74),
        (0.22, -0.72),
        (0.54, -0.74),
        (0.28, -0.94),
        (-0.24, -0.98),
    ]
    extras_build.prism("brp_top_clamp", top_clamp, 0.28, mats["hull_dark"])
    extras_build.prism("brp_bot_clamp", bot_clamp, 0.28, mats["hull_dark"])
    extras_build.wire(
        "brp_clamps_rim",
        [extras_build.closed(top_clamp), extras_build.closed(bot_clamp)],
        mats["violet"],
        det_r * 1.15,
        -0.26,
    )

    # 3. Three translucent incubator window panels revealing the brood chamber inside
    upper_panel = [
        (-0.58, 0.16),
        (-0.44, 0.56),
        (-0.04, 0.68),
        (0.42, 0.56),
        (0.54, 0.22),
        (0.06, 0.12),
    ]
    lower_panel = [
        (-0.58, -0.16),
        (0.06, -0.12),
        (0.54, -0.22),
        (0.42, -0.56),
        (-0.04, -0.68),
        (-0.44, -0.56),
    ]
    center_cavity = _ellipse_points(-0.04, 0.00, 0.64, 0.64, count=24)
    extras_build.plate("brp_bio_cavity", center_cavity, mats["panel_bio"], -0.22)
    extras_build.plate("brp_upper_panel", upper_panel, mats["panel_glass"], -0.25)
    extras_build.plate("brp_lower_panel", lower_panel, mats["panel_glass"], -0.25)

    # Glowing cyan panel frames + mechanical rib spine separating the panels
    extras_build.wire(
        "brp_panel_frames",
        [extras_build.closed(upper_panel), extras_build.closed(lower_panel)],
        mats["cyan"],
        det_r * 1.15,
        -0.31,
    )
    spine_ribs = [
        [(-0.78, 0.00), (0.78, 0.00)],
        [(-0.20, 0.86), (-0.12, 0.00), (-0.20, -0.86)],
        [(0.34, 0.78), (0.42, 0.00), (0.34, -0.78)],
    ]
    extras_build.wire("brp_mech_ribs", spine_ribs, mats["magenta"], det_r * 1.1, -0.32)

    # 4. Visible small swarmlings suspended inside the translucent panels (facing +X)
    _add_mini_swarmling("brp_swm_top", -0.02, 0.39, 0.84, mats, det_r, y_base=-0.27)
    _add_mini_swarmling("brp_swm_bot", 0.00, -0.39, 0.84, mats, det_r, y_base=-0.27)
    _add_mini_swarmling("brp_swm_mid", -0.38, 0.00, 0.72, mats, det_r, y_base=-0.27)

    # 5. Forward (+X) armored hatching prow, mandible vents, and optic sensor
    prow = [
        (0.68, 0.34),
        (1.02, 0.22),
        (1.12, 0.00),
        (1.02, -0.22),
        (0.68, -0.34),
        (0.60, 0.00),
    ]
    extras_build.prism("brp_prow", prow, 0.30, mats["hull_dark"])
    extras_build.wire("brp_prow_rim", [extras_build.closed(prow)], mats["cyan"], det_r * 1.2, -0.33)
    extras_build.plate(
        "brp_prow_eye_outer",
        extras_build.circle(0.86, 0.00, 0.12, 16, xradius=0.14),
        mats["orange"],
        -0.34,
    )
    extras_build.plate(
        "brp_prow_eye_hot",
        extras_build.circle(0.89, 0.00, 0.06, 12, xradius=0.075),
        mats["eye_hot"],
        -0.35,
    )

    # 6. Rear (-X) bio-thruster vents
    for idx, zoff in enumerate((-0.26, 0.00, 0.26)):
        nozzle_x = -0.96 if zoff == 0.0 else -0.90
        extras_build.plate(
            f"brp_vent_{idx}",
            [(nozzle_x, zoff + 0.08), (nozzle_x - 0.16, zoff), (nozzle_x, zoff - 0.08)],
            mats["orange"] if zoff == 0.0 else mats["violet"],
            -0.29,
        )

    frame_w, _ = STYLE["camera"]["frames"]["enemy_brood_pod"]
    extras_build.side_camera(frame_w)
    configure_render("enemy_brood_pod")
    print("[level1-extras] rendering enemy_brood_pod", flush=True)
    bpy.ops.render.render(write_still=True)


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    build_enemy_sower()
    build_enemy_brood_pod()
    print("[level1-extras] b20 complete", flush=True)


if __name__ == "__main__":
    main()
