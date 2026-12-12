"""Procedural Level 1 neon synthwave B17 asset: enemy_swarmling (32x32).

Builds:
  - assets/level1/extras/enemy_swarmling.png (32x32, facing +X): tiny
    insect-like dart drone with buzzing wing streaks, readable at small size,
    matching enemy_sniper's facing.

Imports helpers from assets/level1/extras/build.py and
assets/level1/_shared/neon_style.py without modifying them.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level1/extras/build_b17.py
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

SEED = 1017
ASSET_NAME = "enemy_swarmling"
ASSET_SIZE = (32, 32)
CAMERA_FRAME = (2.25, 2.25)
OUT_DIR = os.environ.get("LEVEL1_OUT") or SCRIPT_DIR

STYLE = copy.deepcopy(neon_style.STYLE)
STYLE["camera"]["frames"][ASSET_NAME] = CAMERA_FRAME
STYLE["b17"] = {
    "rim_scale": 1.85,
    "detail_scale": 1.30,
    "wing_scale": 1.50,
    "wing_streak_scale": 1.10,
    "body_depth": 0.30,
    "body_alpha": 0.94,
    "wing_fill_alpha": 0.48,
    "wing_fill_strength": 1.8,
    "eye_hot_strength": 11.0,
    "glare_threshold": 0.65,
    "glare_size": 4,
    "glare_mix": -0.30,
}


def asset_path(name=ASSET_NAME):
    return os.path.join(OUT_DIR, name + ".png")


def _wing_fill_material(name, color_name, strength, alpha):
    """Translucent glowing wing-blur material for buzzing wing streaks."""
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


def _arc_points(cx, cz, rx, rz, a0, a1, steps=12):
    """Sample an elliptical arc in the XZ plane."""
    pts = []
    for i in range(steps + 1):
        t = a0 + (a1 - a0) * (i / float(steps))
        pts.append((cx + math.cos(t) * rx, cz + math.sin(t) * rz))
    return pts


def configure_render(name=ASSET_NAME):
    scene = bpy.context.scene
    width, height = ASSET_SIZE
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
            glare, "threshold", "Threshold", STYLE["b17"]["glare_threshold"]
        )
        extras_build._set_glare_param(
            glare, "size", "Size", STYLE["b17"]["glare_size"]
        )
        extras_build._set_glare_param(
            glare, "mix", "Mix", STYLE["b17"]["glare_mix"]
        )
        comp = nodes.new("CompositorNodeComposite")
        scene.node_tree.links.new(layers.outputs["Image"], glare.inputs["Image"])
        scene.node_tree.links.new(glare.outputs["Image"], comp.inputs["Image"])


def build_enemy_swarmling():
    """32x32 neon synthwave insect-like dart drone facing +X with buzzing wing streaks."""
    extras_build.reset_scene()
    mats = extras_build.shared_materials("_swarmling")
    mats["hull_solid"] = extras_build.hull_material(
        "swm_hull_solid", alpha=STYLE["b17"]["body_alpha"]
    )
    mats["eye_hot"] = extras_build.emission_material(
        "swm_eye_hot", "white", STYLE["b17"]["eye_hot_strength"]
    )
    mats["wing_cyan"] = _wing_fill_material(
        "swm_wing_cyan",
        "cyan",
        STYLE["b17"]["wing_fill_strength"],
        STYLE["b17"]["wing_fill_alpha"],
    )
    mats["wing_violet"] = _wing_fill_material(
        "swm_wing_violet",
        "violet",
        STYLE["b17"]["wing_fill_strength"] * 0.9,
        STYLE["b17"]["wing_fill_alpha"] * 0.85,
    )

    r = STYLE["materials"]["wire_radius"]
    rim_r = r * STYLE["b17"]["rim_scale"]
    det_r = r * STYLE["b17"]["detail_scale"]
    wing_r = r * STYLE["b17"]["wing_scale"]
    streak_r = r * STYLE["b17"]["wing_streak_scale"]

    # Upper buzzing wing-blur fan (swept up and back from the thorax)
    upper_wing_poly = [
        (0.14, 0.22),
        (0.06, 0.62),
        (-0.34, 0.86),
        (-0.76, 0.68),
        (-0.68, 0.36),
        (-0.24, 0.20),
    ]
    extras_build.plate("swm_upper_wing_fill", upper_wing_poly, mats["wing_cyan"], -0.14)
    upper_outer_arc = [
        (0.14, 0.24),
        (0.04, 0.64),
        (-0.34, 0.86),
        (-0.76, 0.66),
    ]
    upper_mid_streak = [
        (0.02, 0.30),
        (-0.20, 0.64),
        (-0.62, 0.52),
    ]
    upper_after_streak = [
        (-0.18, 0.26),
        (-0.44, 0.48),
        (-0.78, 0.36),
    ]
    extras_build.wire("swm_upper_wing_rim", [upper_outer_arc], mats["cyan"], wing_r, -0.18)
    extras_build.wire(
        "swm_upper_wing_mid", [upper_mid_streak], mats["white"], streak_r, -0.20
    )
    extras_build.wire(
        "swm_upper_wing_after", [upper_after_streak], mats["violet"], streak_r, -0.17
    )

    # Lower buzzing wing-blur fan (swept down and back, balancing the silhouette vertically)
    lower_wing_poly = [
        (0.10, -0.22),
        (0.00, -0.58),
        (-0.36, -0.80),
        (-0.74, -0.60),
        (-0.64, -0.32),
        (-0.22, -0.20),
    ]
    extras_build.plate("swm_lower_wing_fill", lower_wing_poly, mats["wing_violet"], -0.14)
    lower_outer_arc = [
        (0.10, -0.24),
        (-0.02, -0.58),
        (-0.36, -0.80),
        (-0.74, -0.58),
    ]
    lower_mid_streak = [
        (-0.02, -0.28),
        (-0.24, -0.58),
        (-0.60, -0.44),
    ]
    extras_build.wire("swm_lower_wing_rim", [lower_outer_arc], mats["cyan"], wing_r, -0.18)
    extras_build.wire(
        "swm_lower_wing_mid", [lower_mid_streak], mats["violet"], streak_r, -0.19
    )

    # Segmented insectoid dart hull (abdomen -> bulbous thorax -> sharp +X dart prow)
    body_outline = [
        (-0.84, 0.00),
        (-0.56, 0.22),
        (-0.14, 0.30),
        (0.32, 0.28),
        (0.68, 0.14),
        (0.94, 0.00),
        (0.68, -0.16),
        (0.30, -0.26),
        (-0.16, -0.28),
        (-0.56, -0.20),
    ]
    extras_build.prism(
        "swm_body_hull", body_outline, STYLE["b17"]["body_depth"], mats["hull_solid"]
    )
    extras_build.wire(
        "swm_body_rim", [extras_build.closed(body_outline)], mats["magenta"], rim_r, -0.26
    )

    # Insect abdomen/thorax segmentation ribs
    ribs = [
        [(-0.42, 0.19), (-0.36, 0.00), (-0.42, -0.18)],
        [(-0.08, 0.26), (-0.02, 0.00), (-0.08, -0.24)],
        [(0.28, 0.24), (0.34, 0.00), (0.28, -0.22)],
    ]
    extras_build.wire("swm_body_ribs", ribs, mats["violet"], det_r, -0.28)

    # Bright orange thorax core pulse
    extras_build.plate(
        "swm_thorax_core",
        extras_build.circle(-0.04, 0.00, 0.11, 14, xradius=0.16),
        mats["orange"],
        -0.29,
    )

    # Forward glowing compound eye / dart sensor (+X side) for unmistakable facing
    extras_build.plate(
        "swm_eye_outer",
        extras_build.circle(0.50, 0.04, 0.11, 14, xradius=0.15),
        mats["cyan"],
        -0.31,
    )
    extras_build.plate(
        "swm_eye_hot",
        extras_build.circle(0.54, 0.05, 0.055, 10, xradius=0.075),
        mats["eye_hot"],
        -0.33,
    )

    # Sharp dart nose highlight tip (+X)
    extras_build.plate(
        "swm_nose_tip",
        [(0.78, 0.06), (0.96, 0.00), (0.78, -0.06)],
        mats["white"],
        -0.32,
    )

    # Rear stinger thruster spark (-X)
    extras_build.plate(
        "swm_stinger_glow",
        [(-0.78, 0.08), (-1.00, 0.00), (-0.78, -0.08)],
        mats["orange"],
        -0.28,
    )
    extras_build.plate(
        "swm_stinger_hot",
        [(-0.80, 0.035), (-0.92, 0.00), (-0.80, -0.035)],
        mats["eye_hot"],
        -0.30,
    )

    frame_w, _ = STYLE["camera"]["frames"][ASSET_NAME]
    extras_build.side_camera(frame_w)
    configure_render(ASSET_NAME)
    print("[level1-extras] rendering " + ASSET_NAME, flush=True)
    bpy.ops.render.render(write_still=True)


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    build_enemy_swarmling()
    print("[level1-extras] b17 complete", flush=True)


if __name__ == "__main__":
    main()
