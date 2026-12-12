"""Procedural Level 1 neon synthwave enemy_hornet asset (80x48, facing +X).

Builds a wasp-like striker with a needle stinger nose, swept-back insectoid
wings, predator eye visor, and a bold striped abdomen. Imports helpers from
assets/level1/extras/build.py and assets/level1/_shared/neon_style.py without
modifying them.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level1/extras/build_b19.py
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

SEED = 1901
ASSET_NAME = "enemy_hornet"
ASSET_SIZE = (80, 48)
OUT_DIR = os.environ.get("LEVEL1_OUT") or SCRIPT_DIR

STYLE = copy.deepcopy(neon_style.STYLE)
STYLE["camera"]["frames"][ASSET_NAME] = (2.80, 1.68)
STYLE["hornet"] = {
    "rim_scale": 1.38,
    "detail_scale": 0.90,
    "stinger_scale": 1.15,
    "stripe_scale": 1.18,
    "stinger_hot_strength": 13.5,
    "stripe_hot_strength": 10.5,
    "hull_depth": 0.30,
    "wing_depth": 0.18,
    "abdomen_depth": 0.32,
    "stripe_xs": (-0.98, -0.74, -0.50),
    "stripe_half_h": (0.145, 0.215, 0.205),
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


def build_enemy_hornet():
    """80x48 neon synthwave wasp-like striker facing +X."""
    extras_build.reset_scene()
    cfg = STYLE["hornet"]
    mats = extras_build.shared_materials("_hornet")
    mats["stinger_hot"] = extras_build.emission_material(
        "hornet_stinger_hot", "white", cfg["stinger_hot_strength"]
    )
    mats["stripe_hot"] = extras_build.emission_material(
        "hornet_stripe_hot", "orange", cfg["stripe_hot_strength"]
    )

    r = STYLE["materials"]["wire_radius"]
    rim_r = r * cfg["rim_scale"]
    det_r = r * cfg["detail_scale"]
    stinger_r = r * cfg["stinger_scale"]
    stripe_r = r * cfg["stripe_scale"]

    # 1. Swept-back wasp striker wings (upper and lower, angled sharply aft)
    for side in (-1, 1):
        wing_outer = [
            (0.18, side * 0.20),
            (-0.42, side * 0.68),
            (-0.94, side * 0.60),
            (-0.66, side * 0.36),
            (-0.26, side * 0.17),
        ]
        extras_build.prism(
            f"hornet_wing_{side}", wing_outer, cfg["wing_depth"], mats["hull"]
        )
        extras_build.wire(
            f"hornet_wing_rim_{side}",
            [extras_build.closed(wing_outer)],
            mats["cyan"],
            det_r * 1.15,
            -0.23,
        )
        # Inner swept wing vein / leading-edge neon trim
        extras_build.wire(
            f"hornet_wing_vein_{side}",
            [
                [(0.04, side * 0.24), (-0.46, side * 0.57), (-0.82, side * 0.53)],
                [(-0.18, side * 0.26), (-0.54, side * 0.44)],
            ],
            mats["magenta"],
            det_r * 0.80,
            -0.25,
        )

    # 2. Tapered segmented wasp abdomen (aft, behind pinched waist)
    abdomen = [
        (-0.24, 0.13),
        (-0.44, 0.25),
        (-0.78, 0.26),
        (-1.08, 0.17),
        (-1.24, 0.0),
        (-1.08, -0.17),
        (-0.78, -0.26),
        (-0.44, -0.25),
        (-0.24, -0.13),
    ]
    extras_build.prism("hornet_abdomen", abdomen, cfg["abdomen_depth"], mats["hull_dark"])
    extras_build.wire(
        "hornet_abdomen_rim",
        [extras_build.closed(abdomen)],
        mats["magenta"],
        rim_r,
        -0.25,
    )

    # Bold warning stripes across the abdomen (angled forward chevrons)
    for idx, (sx, sh) in enumerate(zip(cfg["stripe_xs"], cfg["stripe_half_h"])):
        band = [
            (sx + 0.06, sh),
            (sx - 0.03, sh),
            (sx - 0.09, 0.0),
            (sx - 0.03, -sh),
            (sx + 0.06, -sh),
            (sx, 0.0),
        ]
        extras_build.plate(f"hornet_stripe_fill_{idx}", band, mats["stripe_hot"], -0.27)
        extras_build.wire(
            f"hornet_stripe_edge_{idx}",
            [[(sx + 0.06, sh), (sx, 0.0), (sx + 0.06, -sh)]],
            mats["orange"],
            stripe_r * 0.65,
            -0.29,
        )

    # Rear thruster tail tip glow
    tail_glow = [
        (-1.16, 0.07),
        (-1.26, 0.0),
        (-1.16, -0.07),
        (-1.10, 0.0),
    ]
    extras_build.plate("hornet_tail_glow", tail_glow, mats["cyan"], -0.28)

    # 3. Compact armored thorax and pinched wasp waist (petiole)
    thorax = [
        (0.56, 0.14),
        (0.28, 0.27),
        (-0.08, 0.25),
        (-0.28, 0.12),
        (-0.28, -0.12),
        (-0.08, -0.25),
        (0.28, -0.27),
        (0.56, -0.14),
    ]
    extras_build.prism("hornet_thorax", thorax, cfg["hull_depth"], mats["hull_dark"])
    extras_build.wire(
        "hornet_thorax_rim",
        [extras_build.closed(thorax)],
        mats["magenta"],
        rim_r,
        -0.26,
    )
    # Thorax dorsal/ventral shoulder plates
    extras_build.wire(
        "hornet_thorax_seam",
        [
            [(0.22, 0.22), (0.04, 0.0), (0.22, -0.22)],
            [(-0.18, 0.12), (-0.18, -0.12)],
        ],
        mats["violet"],
        det_r * 0.95,
        -0.28,
    )

    # 4. Aggressive hornet head, mandible prongs, and glowing compound eye visor
    head = [
        (0.86, 0.08),
        (0.62, 0.20),
        (0.36, 0.17),
        (0.36, -0.17),
        (0.62, -0.20),
        (0.86, -0.08),
    ]
    extras_build.prism("hornet_head", head, cfg["hull_depth"] * 0.9, mats["hull"])
    extras_build.wire(
        "hornet_head_rim",
        [extras_build.closed(head)],
        mats["cyan"],
        rim_r * 0.92,
        -0.27,
    )

    # Forward mandible guard prongs framing the stinger base
    for side in (-1, 1):
        mandible = [
            (0.54, side * 0.18),
            (0.92, side * 0.14),
            (1.06, side * 0.065),
            (0.82, side * 0.06),
            (0.54, side * 0.10),
        ]
        extras_build.wire(
            f"hornet_mandible_{side}",
            [extras_build.closed(mandible)],
            mats["orange"],
            det_r * 0.95,
            -0.28,
        )

    # Glowing predator eye slit on the head
    eye = [
        (0.74, 0.085),
        (0.54, 0.125),
        (0.46, 0.045),
        (0.68, 0.025),
    ]
    extras_build.plate("hornet_eye_outer", eye, mats["orange"], -0.30)
    eye_core = [
        (0.70, 0.072),
        (0.56, 0.098),
        (0.52, 0.055),
        (0.66, 0.042),
    ]
    extras_build.plate("hornet_eye_core", eye_core, mats["stinger_hot"], -0.31)

    # 5. Needle-sharp forward stinger nose (+X)
    stinger_blade = [
        (1.28, 0.0),
        (0.84, 0.062),
        (0.48, 0.036),
        (0.48, -0.036),
        (0.84, -0.062),
    ]
    extras_build.plate("hornet_stinger_glow", stinger_blade, mats["orange"], -0.29)
    extras_build.wire(
        "hornet_stinger_core",
        [[(0.44, 0.0), (1.28, 0.0)]],
        mats["stinger_hot"],
        stinger_r * 0.72,
        -0.32,
    )
    # Energy collar rings along the stinger
    extras_build.wire(
        "hornet_stinger_collars",
        [
            [(0.72, 0.085), (0.72, -0.085)],
            [(0.96, 0.055), (0.96, -0.055)],
        ],
        mats["cyan"],
        det_r * 0.85,
        -0.31,
    )

    frame_w, _ = STYLE["camera"]["frames"][ASSET_NAME]
    extras_build.side_camera(frame_w)
    configure_render(ASSET_NAME)
    print("[level1-extras] rendering " + ASSET_NAME, flush=True)
    bpy.ops.render.render(write_still=True)


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    build_enemy_hornet()
    print("[level1-extras] hornet complete", flush=True)


if __name__ == "__main__":
    main()
