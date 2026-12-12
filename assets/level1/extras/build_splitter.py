"""Procedural Level 1 neon synthwave enemy_splitter asset (96x64, facing +X).

Builds a chunky pod visibly composed of three smaller dart-like segments
clamped together around a pressurized split-core (bursts into three darts
on death). Imports helpers from assets/level1/extras/build.py and
assets/level1/_shared/neon_style.py without modifying them.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level1/extras/build_splitter.py
"""
import copy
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

SEED = 1042
ASSET_NAME = "enemy_splitter"
ASSET_SIZE = (96, 64)
OUT_DIR = os.environ.get("LEVEL1_OUT") or SCRIPT_DIR

STYLE = copy.deepcopy(neon_style.STYLE)
STYLE["camera"]["frames"][ASSET_NAME] = (3.00, 2.00)
STYLE["splitter"] = {
    "rim_scale": 1.44,
    "detail_scale": 0.90,
    "seam_scale": 0.80,
    "clamp_scale": 1.25,
    "core_hot_strength": 13.0,
    "hull_depth": 0.34,
    "center_depth": 0.38,
    "clamp_depth": 0.44,
}


def asset_path(name=ASSET_NAME):
    return os.path.join(OUT_DIR, name + ".png")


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
            glare, "threshold", "Threshold", STYLE["render"]["glare_threshold"]
        )
        extras_build._set_glare_param(
            glare, "size", "Size", STYLE["render"]["glare_size"]
        )
        extras_build._set_glare_param(
            glare, "mix", "Mix", STYLE["render"]["glare_mix"]
        )
        comp = nodes.new("CompositorNodeComposite")
        scene.node_tree.links.new(layers.outputs["Image"], glare.inputs["Image"])
        scene.node_tree.links.new(glare.outputs["Image"], comp.inputs["Image"])


def _dart_outline(x_tip, x_back, z_center, half_h, flare=0.0):
    """Return a sleek forward-pointing (+X) dart polygon centered near z_center."""
    return [
        (x_tip, z_center),
        (x_tip - 0.56, z_center + half_h * 0.72),
        (x_back + 0.14, z_center + half_h + flare),
        (x_back - 0.14, z_center + half_h * 0.55),
        (x_back, z_center),
        (x_back - 0.14, z_center - half_h * 0.55),
        (x_back + 0.14, z_center - half_h - flare),
        (x_tip - 0.56, z_center - half_h * 0.72),
    ]


def build_enemy_splitter():
    """96x64 neon synthwave splitter pod facing +X: 3 clamped dart segments + glowing split-core."""
    extras_build.reset_scene()
    mats = extras_build.shared_materials("_splitter")
    mats["hot_core"] = extras_build.emission_material(
        "splitter_hot_core", "white", STYLE["splitter"]["core_hot_strength"]
    )
    r = STYLE["materials"]["wire_radius"]
    rim_r = r * STYLE["splitter"]["rim_scale"]
    det_r = r * STYLE["splitter"]["detail_scale"]
    seam_r = r * STYLE["splitter"]["seam_scale"]
    clamp_r = r * STYLE["splitter"]["clamp_scale"]

    # Backing pod cradle (subtle dark silhouette connecting the 3 dart segments)
    cradle = [
        (-0.88, 0.58),
        (0.28, 0.56),
        (0.56, 0.24),
        (0.56, -0.24),
        (0.28, -0.56),
        (-0.88, -0.58),
        (-1.12, -0.32),
        (-1.12, 0.32),
    ]
    extras_build.prism("splitter_cradle", cradle, 0.24, mats["hull"])

    # Upper and lower dart segments (clamped at top and bottom, pointing +X)
    for sign, tag in ((1.0, "top"), (-1.0, "bot")):
        z_mid = sign * 0.50
        dart = [
            (0.96, z_mid - sign * 0.04),
            (0.32, z_mid + sign * 0.22),
            (-0.62, z_mid + sign * 0.28),
            (-1.04, z_mid + sign * 0.16),
            (-0.90, z_mid),
            (-1.04, z_mid - sign * 0.14),
            (-0.46, z_mid - sign * 0.19),
            (0.40, z_mid - sign * 0.16),
        ]
        if sign < 0:
            dart = list(reversed(dart))
        extras_build.prism(
            "splitter_dart_" + tag,
            dart,
            STYLE["splitter"]["hull_depth"],
            mats["hull_dark"],
        )
        extras_build.wire(
            "splitter_dart_rim_" + tag,
            [extras_build.closed(dart)],
            mats["cyan"],
            rim_r,
            -0.25,
        )
        # Inner dart chevron stripe emphasizing its forward-pointing dart silhouette
        chevron = [
            [
                (-0.68, z_mid + sign * 0.11),
                (0.58, z_mid - sign * 0.02),
                (-0.52, z_mid - sign * 0.08),
            ]
        ]
        extras_build.wire(
            "splitter_dart_chevron_" + tag, chevron, mats["magenta"], det_r, -0.28
        )
        # Dart nose tip highlight
        extras_build.plate(
            "splitter_dart_tip_" + tag,
            extras_build.circle(0.92, z_mid - sign * 0.04, 0.045, 14, xradius=0.075),
            mats["white"],
            -0.29,
        )
        # Individual dart rear thruster glow
        thruster = [
            (-0.94, z_mid + 0.075),
            (-1.24, z_mid),
            (-0.94, z_mid - 0.075),
        ]
        extras_build.plate("splitter_thruster_" + tag, thruster, mats["magenta"], -0.26)

    # Center dart segment (protrudes furthest right as the pod's main nose)
    center_dart = _dart_outline(1.24, -0.96, 0.0, 0.23, flare=0.02)
    extras_build.prism(
        "splitter_dart_center",
        center_dart,
        STYLE["splitter"]["center_depth"],
        mats["hull_dark"],
    )
    extras_build.wire(
        "splitter_dart_center_rim",
        [extras_build.closed(center_dart)],
        mats["magenta"],
        rim_r * 1.05,
        -0.28,
    )
    extras_build.wire(
        "splitter_dart_center_spine",
        [[(-0.74, 0.0), (1.06, 0.0)]],
        mats["cyan"],
        det_r,
        -0.30,
    )
    extras_build.plate(
        "splitter_dart_center_tip",
        extras_build.circle(1.18, 0.0, 0.052, 16, xradius=0.090),
        mats["cyan"],
        -0.31,
    )
    extras_build.plate(
        "splitter_dart_center_tip_hot",
        extras_build.circle(1.20, 0.0, 0.026, 12, xradius=0.048),
        mats["hot_core"],
        -0.32,
    )
    # Center dart thruster
    extras_build.plate(
        "splitter_thruster_center",
        [(-1.00, 0.095), (-1.34, 0.0), (-1.00, -0.095)],
        mats["orange"],
        -0.27,
    )
    extras_build.plate(
        "splitter_thruster_center_hot",
        [(-1.02, 0.045), (-1.22, 0.0), (-1.02, -0.045)],
        mats["hot_core"],
        -0.28,
    )

    # Heavy vertical clamp collar gripping all three darts together
    clamp_band = [
        (-0.56, 0.80),
        (-0.04, 0.82),
        (0.10, 0.56),
        (0.10, -0.56),
        (-0.04, -0.82),
        (-0.56, -0.80),
        (-0.68, -0.52),
        (-0.68, 0.52),
    ]
    extras_build.prism(
        "splitter_clamp_collar",
        clamp_band,
        STYLE["splitter"]["clamp_depth"],
        mats["hull"],
    )
    extras_build.wire(
        "splitter_clamp_rim",
        [extras_build.closed(clamp_band)],
        mats["violet"],
        clamp_r,
        -0.32,
    )

    # Top and bottom clamp lock hooks visually holding the outer darts in place
    for sign, tag in ((1.0, "top"), (-1.0, "bot")):
        hook = [
            [(-0.54, sign * 0.78), (-0.06, sign * 0.80), (0.06, sign * 0.62)],
            [(-0.46, sign * 0.68), (-0.12, sign * 0.68)],
        ]
        extras_build.wire(
            "splitter_clamp_hook_" + tag, hook, mats["orange"], det_r * 1.10, -0.34
        )

    # Glowing pressurized split-seams radiating between the 3 clamped darts
    seams = [
        [(-0.62, 0.27), (0.52, 0.27)],
        [(-0.62, -0.27), (0.52, -0.27)],
        [(-0.28, 0.62), (-0.28, -0.62)],
    ]
    extras_build.wire("splitter_seams", seams, mats["orange"], seam_r, -0.35)

    # Central unstable release core right on the clamp junction
    extras_build.plate(
        "splitter_core_outer",
        extras_build.circle(-0.28, 0.0, 0.15, 20, xradius=0.19),
        mats["orange"],
        -0.36,
    )
    extras_build.plate(
        "splitter_core_inner",
        extras_build.circle(-0.28, 0.0, 0.08, 16, xradius=0.10),
        mats["hot_core"],
        -0.37,
    )

    frame_w, _ = STYLE["camera"]["frames"][ASSET_NAME]
    extras_build.side_camera(frame_w)
    configure_render(ASSET_NAME)
    print("[level1-extras] rendering " + ASSET_NAME, flush=True)
    bpy.ops.render.render(write_still=True)


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    build_enemy_splitter()
    print("[level1-extras] splitter complete", flush=True)


if __name__ == "__main__":
    main()
