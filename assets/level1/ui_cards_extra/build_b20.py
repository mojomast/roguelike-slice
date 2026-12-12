"""Procedural level 1 ui_cards_extra B20 asset: Rear Guard mutation card icon.

Run from the repository root:
    blender -b -P assets/level1/ui_cards_extra/build_b20.py
"""
import copy
import importlib.util
import math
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

AREA = "ui_cards_extra_b20"
OUT_DIR = os.environ.get("LEVEL1_OUT") or SCRIPT_DIR
SEED = 20042

ICON_NAMES = ("mut_rear_guard",)

ASSETS = {name: {"kind": "sprite", "size": (96, 96)} for name in ICON_NAMES}

STYLE = copy.deepcopy(neon_style.STYLE)
STYLE["palette"]["gold"] = ui_cards.STYLE["palette"]["gold"]
STYLE["icons"] = copy.deepcopy(ui_cards.STYLE["icons"])
STYLE["ui_cards_extra_b20"] = {
    "seed": SEED,
    "ship_outline": (
        (0.24, 0.00),
        (0.03, 0.10),
        (-0.19, 0.25),
        (-0.13, 0.08),
        (-0.22, 0.00),
        (-0.13, -0.08),
        (-0.19, -0.25),
        (0.03, -0.10),
    ),
    "ship_cockpit": (
        (0.11, 0.00),
        (0.00, 0.055),
        (-0.07, 0.00),
        (0.00, -0.055),
    ),
    "forward_start": (0.33, 0.00),
    "forward_end": (0.82, 0.00),
    "forward_core_end": (0.64, 0.00),
    "forward_head": 0.24,
    "rear_start_x": -0.24,
    "rear_start_z": 0.17,
    "rear_end_x": -0.78,
    "rear_end_z": 0.62,
    "rear_core_t": 0.72,
    "rear_head": 0.24,
    "guard_arc_center": (-0.06, 0.00),
    "guard_arc_radius": 0.36,
    "guard_arc_start_deg": 146.0,
    "guard_arc_end_deg": 214.0,
    "guard_arc_steps": 16,
    "ship_rim_scale": 0.92,
    "forward_wire_scale": 1.00,
    "rear_wire_scale": 0.96,
    "core_detail_scale": 0.80,
    "arc_detail_scale": 1.05,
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
    print("[ui_cards_extra_b20] rendering " + name, flush=True)
    bpy.ops.render.render(write_still=True)


def _lerp_pt(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)


# ---------------------------------------------------------------------------
# B20 mutation icon (96x96 RGBA, level 1 neon glyph style)
# ---------------------------------------------------------------------------

def build_mut_rear_guard():
    """One arrow-shot forward and two angled back around a small ship glyph (Rear Guard)."""
    mats, rw, rd = ui_cards.icon_scene()
    cfg = STYLE["ui_cards_extra_b20"]

    # Central small player ship glyph facing right (+X)
    ship_pts = list(cfg["ship_outline"])
    ui_cards.plate("rg_ship_hull", ship_pts, mats["hull"], -0.17)
    ui_cards.wire(
        "rg_ship_rim",
        [ui_cards.closed(ship_pts)],
        mats["cyan"],
        rw * cfg["ship_rim_scale"],
        -0.23,
    )
    ui_cards.plate("rg_ship_cockpit", list(cfg["ship_cockpit"]), mats["white"], -0.26)

    # Subtle rear-guard arc behind the ship tail
    acx, acz = cfg["guard_arc_center"]
    guard_arc = ui_cards.circle(
        acx,
        acz,
        cfg["guard_arc_radius"],
        cfg["guard_arc_steps"],
        start=math.radians(cfg["guard_arc_start_deg"]),
        end=math.radians(cfg["guard_arc_end_deg"]),
    )
    ui_cards.wire(
        "rg_guard_arc",
        [guard_arc],
        mats["violet"],
        rd * cfg["arc_detail_scale"],
        -0.20,
    )

    # Forward arrow-shot pointing right (+X)
    f_start = cfg["forward_start"]
    f_end = cfg["forward_end"]
    ui_cards.wire(
        "rg_forward_arrow",
        ui_cards.arrow_polys(f_start, f_end, cfg["forward_head"]),
        mats["gold"],
        rw * cfg["forward_wire_scale"],
        -0.24,
    )
    ui_cards.wire(
        "rg_forward_core",
        [[f_start, cfg["forward_core_end"]]],
        mats["white"],
        rd * cfg["core_detail_scale"],
        -0.27,
    )

    # Two angled rear-guard arrow-shots firing back-up and back-down
    rear_polys = []
    rear_cores = []
    for sign in (1.0, -1.0):
        r_start = (cfg["rear_start_x"], sign * cfg["rear_start_z"])
        r_end = (cfg["rear_end_x"], sign * cfg["rear_end_z"])
        rear_polys += ui_cards.arrow_polys(r_start, r_end, cfg["rear_head"])
        rear_cores.append([r_start, _lerp_pt(r_start, r_end, cfg["rear_core_t"])])

    ui_cards.wire(
        "rg_rear_arrows",
        rear_polys,
        mats["orange"],
        rw * cfg["rear_wire_scale"],
        -0.24,
    )
    ui_cards.wire(
        "rg_rear_cores",
        rear_cores,
        mats["white"],
        rd * cfg["core_detail_scale"],
        -0.27,
    )

    render_icon("mut_rear_guard")


BUILDERS = {
    "mut_rear_guard": build_mut_rear_guard,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    missing = [name for name in ASSETS if name not in BUILDERS]
    if missing:
        raise RuntimeError("missing builders: " + ", ".join(missing))
    for name in ICON_NAMES:
        BUILDERS[name]()
    print("[ui_cards_extra_b20] complete", flush=True)


if __name__ == "__main__":
    main()
