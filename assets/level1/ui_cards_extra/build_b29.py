"""Procedural level 1 ui_cards_extra B29 asset: Split Beam mutation card icon.

Run from the repository root:
    blender -b -P assets/level1/ui_cards_extra/build_b29.py
"""
import copy
import importlib.util
import os
import sys

import bpy

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
SHARED_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "_shared"))
UI_CARDS_BUILD_PATH = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "ui_cards", "build.py"))
UI_CARDS_EXTRA_BUILD_PATH = os.path.abspath(os.path.join(SCRIPT_DIR, "build.py"))

if SHARED_DIR not in sys.path:
    sys.path.insert(0, SHARED_DIR)
import level1_assets  # noqa: E402
import neon_style  # noqa: E402


def _load_module(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


ui_cards = _load_module("level1_ui_cards_build", UI_CARDS_BUILD_PATH)
ui_cards_extra = _load_module("level1_ui_cards_extra_build", UI_CARDS_EXTRA_BUILD_PATH)

AREA = "ui_cards_extra_b29"
OUT_DIR = os.environ.get("LEVEL1_OUT") or SCRIPT_DIR
SEED = 29042

ICON_NAMES = ("mut_split_beam",)

ASSETS = {name: {"kind": "sprite", "size": (96, 96)} for name in ICON_NAMES}

STYLE = copy.deepcopy(neon_style.STYLE)
STYLE["palette"]["gold"] = ui_cards.STYLE["palette"]["gold"]
STYLE["icons"] = copy.deepcopy(ui_cards.STYLE["icons"])
STYLE["ui_cards_extra_b29"] = {
    "seed": SEED,
    "emitter_outline": (
        (-0.82, 0.22),
        (-0.62, 0.28),
        (-0.46, 0.16),
        (-0.46, -0.16),
        (-0.62, -0.28),
        (-0.82, -0.22),
        (-0.86, 0.00),
    ),
    "emitter_coil": (
        ((-0.74, 0.16), (-0.74, -0.16)),
        ((-0.62, 0.20), (-0.62, -0.20)),
    ),
    "emitter_muzzle_core": (
        (-0.56, 0.09),
        (-0.44, 0.05),
        (-0.44, -0.05),
        (-0.56, -0.09),
    ),
    "beam_start": (-0.44, 0.00),
    "fork_node": (-0.04, 0.00),
    "fork_tips": (
        (0.78, 0.56),
        (0.78, -0.56),
    ),
    "prism_half_w": 0.16,
    "prism_half_h": 0.21,
    "prism_core_r": 0.08,
    "tip_flare_r": 0.16,
    "tip_flare_rays": 4,
    "tip_flare_ratio": 0.35,
    "emitter_rim_scale": 0.94,
    "coil_detail_scale": 0.90,
    "trunk_wire_scale": 1.15,
    "trunk_core_scale": 0.90,
    "branch_wire_scale": 1.02,
    "branch_core_scale": 0.80,
    "prism_rim_scale": 1.15,
    "flare_detail_scale": 0.90,
}


def asset_path(name):
    return os.path.join(OUT_DIR, level1_assets.filename(name))


def configure_render(name):
    scene = bpy.context.scene
    width, height = ASSETS[name]["size"]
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
        ui_cards_extra._set_glare_param(
            glare, "threshold", "Threshold", STYLE["render"]["glare_threshold"]
        )
        ui_cards_extra._set_glare_param(
            glare, "size", "Size", STYLE["render"]["glare_size"]
        )
        ui_cards_extra._set_glare_param(
            glare, "mix", "Mix", STYLE["render"]["glare_mix"]
        )
        comp = nodes.new("CompositorNodeComposite")
        scene.node_tree.links.new(layers.outputs["Image"], glare.inputs["Image"])
        scene.node_tree.links.new(glare.outputs["Image"], comp.inputs["Image"])


def render_icon(name):
    world_w = STYLE["icons"]["world_width"]
    ui_cards.side_camera(world_w, world_w)
    configure_render(name)
    print("[ui_cards_extra_b29] rendering " + name, flush=True)
    bpy.ops.render.render(write_still=True)


# ---------------------------------------------------------------------------
# B29 mutation icon (96x96 RGBA, level 1 neon glyph style)
# ---------------------------------------------------------------------------

def build_mut_split_beam():
    """One laser beam forking into two angled beams from a small emitter (Split Beam)."""
    mats, rw, rd = ui_cards.icon_scene()
    cfg = STYLE["ui_cards_extra_b29"]

    # Small compact emitter housing on the left facing right (+X)
    emitter_pts = list(cfg["emitter_outline"])
    ui_cards.plate("sb_emitter_hull", emitter_pts, mats["hull"], -0.16)
    ui_cards.wire(
        "sb_emitter_rim",
        [ui_cards.closed(emitter_pts)],
        mats["cyan"],
        rw * cfg["emitter_rim_scale"],
        -0.23,
    )
    coil_polys = [[a, b] for a, b in cfg["emitter_coil"]]
    ui_cards.wire(
        "sb_emitter_coil",
        coil_polys,
        mats["violet"],
        rd * cfg["coil_detail_scale"],
        -0.21,
    )
    ui_cards.plate("sb_emitter_core", list(cfg["emitter_muzzle_core"]), mats["white"], -0.25)

    # Primary incoming laser beam from emitter nozzle to fork prism
    beam_start = cfg["beam_start"]
    fork_node = cfg["fork_node"]
    ui_cards.wire(
        "sb_trunk_beam",
        [[beam_start, fork_node]],
        mats["magenta"],
        rw * cfg["trunk_wire_scale"],
        -0.22,
    )
    ui_cards.wire(
        "sb_trunk_core",
        [[beam_start, fork_node]],
        mats["white"],
        rd * cfg["trunk_core_scale"],
        -0.26,
    )

    # Two angled forked laser beams radiating upper-right and lower-right
    branch_polys = [[fork_node, tip] for tip in cfg["fork_tips"]]
    ui_cards.wire(
        "sb_branch_beams",
        branch_polys,
        mats["magenta"],
        rw * cfg["branch_wire_scale"],
        -0.22,
    )
    ui_cards.wire(
        "sb_branch_cores",
        branch_polys,
        mats["white"],
        rd * cfg["branch_core_scale"],
        -0.26,
    )

    # Crisp splitter prism diamond at the fork junction
    fx, fz = fork_node
    pw = cfg["prism_half_w"]
    ph = cfg["prism_half_h"]
    prism_pts = [
        (fx, fz + ph),
        (fx + pw, fz),
        (fx, fz - ph),
        (fx - pw, fz),
    ]
    ui_cards.plate("sb_prism_hull", prism_pts, mats["hull"], -0.23)
    ui_cards.wire(
        "sb_prism_rim",
        [ui_cards.closed(prism_pts)],
        mats["gold"],
        rd * cfg["prism_rim_scale"],
        -0.25,
    )
    ui_cards.plate(
        "sb_prism_core",
        ui_cards.circle(fx, fz, cfg["prism_core_r"], 16),
        mats["white"],
        -0.27,
    )

    # Crisp cyan energy flares at the two forked beam tips
    flares = []
    for tx, tz in cfg["fork_tips"]:
        flares += ui_cards.star_polys(
            tx,
            tz,
            cfg["tip_flare_r"],
            cfg["tip_flare_rays"],
            cfg["tip_flare_ratio"],
        )
    ui_cards.wire(
        "sb_tip_flares",
        flares,
        mats["cyan"],
        rd * cfg["flare_detail_scale"],
        -0.25,
    )

    render_icon("mut_split_beam")


BUILDERS = {
    "mut_split_beam": build_mut_split_beam,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    missing = [name for name in ASSETS if name not in BUILDERS]
    if missing:
        raise RuntimeError("missing builders: " + ", ".join(missing))
    for name in ICON_NAMES:
        BUILDERS[name]()
    print("[ui_cards_extra_b29] complete", flush=True)


if __name__ == "__main__":
    main()
