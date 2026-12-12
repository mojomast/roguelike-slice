"""Procedural level 1 ui_cards_extra B40 asset: Hemo Lance mutation card icon.

Run from the repository root:
    blender -b -P assets/level1/ui_cards_extra/build_b40.py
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

AREA = "ui_cards_extra_b40"
OUT_DIR = os.environ.get("LEVEL1_OUT") or SCRIPT_DIR
SEED = 40042

ICON_NAMES = ("mut_hemo_lance",)

ASSETS = {name: {"kind": "sprite", "size": (96, 96)} for name in ICON_NAMES}

STYLE = copy.deepcopy(neon_style.STYLE)
STYLE["palette"]["gold"] = ui_cards.STYLE["palette"]["gold"]
STYLE["palette"]["crimson"] = (1.00, 0.015, 0.060, 1.0)
STYLE["palette"]["crimson_deep"] = (0.48, 0.004, 0.032, 1.0)
STYLE["palette"]["crimson_glow"] = (1.00, 0.10, 0.16, 1.0)
STYLE["icons"] = copy.deepcopy(ui_cards.STYLE["icons"])
STYLE["ui_cards_extra_b40"] = {
    "seed": SEED,
    "crimson_rim_strength": 6.2,
    "crimson_fill_strength": 1.6,
    "crimson_glow_strength": 8.8,
    "lance_core_strength": 11.5,
    # Blood cell (biconcave erythrocyte disc) centred slightly left of lance tip
    "cell_center": (-0.02, 0.00),
    "cell_rx": 0.44,
    "cell_rz": 0.54,
    "cell_segments": 44,
    "cell_rim_scale": 0.92,
    "dimple_rx": 0.20,
    "dimple_rz": 0.26,
    "dimple_segments": 32,
    "dimple_wire_scale": 0.85,
    "highlight_arc_rx": 0.34,
    "highlight_arc_rz": 0.43,
    "highlight_arc_start_deg": 108.0,
    "highlight_arc_end_deg": 162.0,
    "highlight_arc_steps": 14,
    "highlight_wire_scale": 0.72,
    # Narrow crimson laser lance piercing horizontally left-to-right (+X)
    "lance_tail_x": -0.82,
    "lance_neck_x": 0.36,
    "lance_barb_x": 0.44,
    "lance_tip_x": 0.84,
    "lance_shaft_half_h": 0.032,
    "lance_barb_half_h": 0.145,
    "lance_rim_scale": 0.58,
    "lance_shaft_wire_scale": 0.68,
    "lance_core_scale": 0.64,
    "lance_core_start_x": -0.78,
    "lance_core_end_x": 0.78,
    # Tail convergence chevron on the left
    "tail_chevron_pts": (
        (-0.82, 0.13),
        (-0.68, 0.00),
        (-0.82, -0.13),
    ),
    "tail_chevron_scale": 0.78,
    # Entry and exit puncture rings + exit droplets / sparks
    "entry_x": -0.45,
    "entry_tick_h": 0.15,
    "entry_wire_scale": 0.72,
    "exit_x": 0.42,
    "exit_rays": (
        ((0.40, 0.09), (0.60, 0.32)),
        ((0.40, -0.09), (0.60, -0.32)),
        ((0.44, 0.05), (0.68, 0.18)),
        ((0.44, -0.05), (0.68, -0.18)),
    ),
    "exit_ray_scale": 0.76,
    "exit_droplets": (
        (0.64, 0.38, 0.045),
        (0.64, -0.38, 0.045),
        (0.54, 0.46, 0.032),
        (0.54, -0.46, 0.032),
    ),
    "tip_glint_radius": 0.13,
    "tip_glint_ratio": 0.25,
    "tip_glint_wire_scale": 0.62,
    "tip_dot_radius": 0.038,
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
    print("[ui_cards_extra_b40] rendering " + name, flush=True)
    bpy.ops.render.render(write_still=True)


def _emission_mat_rgba(name, rgba, strength):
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


# ---------------------------------------------------------------------------
# B40 mutation icon (96x96 RGBA, level 1 neon glyph style)
# ---------------------------------------------------------------------------

def build_mut_hemo_lance():
    """Narrow crimson laser lance piercing a blood cell (Hemo Lance)."""
    mats, rw, rd = ui_cards.icon_scene()
    cfg = STYLE["ui_cards_extra_b40"]

    crimson_rim_mat = _emission_mat_rgba(
        "hl_crimson_rim",
        STYLE["palette"]["crimson"],
        cfg["crimson_rim_strength"],
    )
    crimson_fill_mat = _emission_mat_rgba(
        "hl_crimson_fill",
        STYLE["palette"]["crimson_deep"],
        cfg["crimson_fill_strength"],
    )
    crimson_glow_mat = _emission_mat_rgba(
        "hl_crimson_glow",
        STYLE["palette"]["crimson_glow"],
        cfg["crimson_glow_strength"],
    )
    lance_core_mat = _emission_mat_rgba(
        "hl_lance_core",
        STYLE["palette"]["white"],
        cfg["lance_core_strength"],
    )

    # Central blood cell (biconcave disc) with deep crimson body, dark dimple, and neon rim
    ccx, ccz = cfg["cell_center"]
    cell_outer = ui_cards.circle(
        ccx,
        ccz,
        cfg["cell_rz"],
        cfg["cell_segments"],
        xradius=cfg["cell_rx"],
    )
    ui_cards.plate("hl_cell_fill", cell_outer, crimson_fill_mat, -0.14)

    dimple_ring = ui_cards.circle(
        ccx,
        ccz,
        cfg["dimple_rz"],
        cfg["dimple_segments"],
        xradius=cfg["dimple_rx"],
    )
    ui_cards.plate("hl_cell_dimple_fill", dimple_ring, mats["hull"], -0.16)
    ui_cards.wire(
        "hl_cell_dimple_rim",
        [dimple_ring],
        mats["magenta"],
        rd * cfg["dimple_wire_scale"],
        -0.18,
    )
    ui_cards.wire(
        "hl_cell_rim",
        [cell_outer],
        crimson_rim_mat,
        rw * cfg["cell_rim_scale"],
        -0.19,
    )

    # Subtle glossy upper-left highlight arc on the blood cell membrane
    highlight_arc = ui_cards.circle(
        ccx,
        ccz,
        cfg["highlight_arc_rz"],
        cfg["highlight_arc_steps"],
        xradius=cfg["highlight_arc_rx"],
        start=math.radians(cfg["highlight_arc_start_deg"]),
        end=math.radians(cfg["highlight_arc_end_deg"]),
    )
    ui_cards.wire(
        "hl_cell_highlight",
        [highlight_arc],
        crimson_glow_mat,
        rd * cfg["highlight_wire_scale"],
        -0.20,
    )

    # Entry puncture flare on the left membrane edge
    ex = cfg["entry_x"]
    eh = cfg["entry_tick_h"]
    entry_ticks = [
        [(ex - 0.05, eh), (ex + 0.03, 0.04)],
        [(ex - 0.05, -eh), (ex + 0.03, -0.04)],
    ]
    ui_cards.wire(
        "hl_entry_flare",
        entry_ticks,
        crimson_glow_mat,
        rd * cfg["entry_wire_scale"],
        -0.21,
    )

    # Tail convergence chevron anchoring the laser lance on the left
    ui_cards.wire(
        "hl_tail_chevron",
        [list(cfg["tail_chevron_pts"])],
        mats["magenta"],
        rd * cfg["tail_chevron_scale"],
        -0.21,
    )

    # Narrow crimson laser lance shaft + tapered spearhead piercing left-to-right (+X)
    tx = cfg["lance_tail_x"]
    nx = cfg["lance_neck_x"]
    bx = cfg["lance_barb_x"]
    tip_x = cfg["lance_tip_x"]
    sh = cfg["lance_shaft_half_h"]
    bh = cfg["lance_barb_half_h"]

    shaft_poly = [
        (tx, sh),
        (bx, sh),
        (bx, -sh),
        (tx, -sh),
    ]
    spearhead_poly = [
        (nx, sh),
        (bx, bh),
        (tip_x, 0.0),
        (bx, -bh),
        (nx, -sh),
    ]
    ui_cards.plate("hl_lance_shaft_fill", shaft_poly, crimson_glow_mat, -0.22)
    ui_cards.plate("hl_lance_head_fill", spearhead_poly, crimson_glow_mat, -0.225)
    ui_cards.wire(
        "hl_lance_shaft_wire",
        [[(tx, 0.0), (bx, 0.0)]],
        crimson_rim_mat,
        rw * cfg["lance_shaft_wire_scale"],
        -0.23,
    )
    ui_cards.wire(
        "hl_lance_head_rim",
        [ui_cards.closed(spearhead_poly)],
        crimson_rim_mat,
        rw * cfg["lance_rim_scale"],
        -0.235,
    )

    # Razor-thin white-hot laser core piercing cleanly through the cell
    ui_cards.wire(
        "hl_lance_core",
        [[(cfg["lance_core_start_x"], 0.0), (cfg["lance_core_end_x"], 0.0)]],
        lance_core_mat,
        rd * cfg["lance_core_scale"],
        -0.26,
    )

    # Exit rupture spray lines and tiny crimson droplets bursting from the right rim
    exit_polys = [[a, b] for a, b in cfg["exit_rays"]]
    ui_cards.wire(
        "hl_exit_rays",
        exit_polys,
        crimson_glow_mat,
        rd * cfg["exit_ray_scale"],
        -0.24,
    )
    for idx, (dx, dz, dr) in enumerate(cfg["exit_droplets"]):
        ui_cards.plate(
            "hl_droplet_%d" % idx,
            ui_cards.circle(dx, dz, dr, 12),
            crimson_rim_mat,
            -0.245,
        )

    # Crisp apex tip glint and core dot on the lance point
    ui_cards.plate(
        "hl_tip_dot",
        ui_cards.circle(tip_x, 0.0, cfg["tip_dot_radius"], 12),
        lance_core_mat,
        -0.27,
    )
    ui_cards.wire(
        "hl_tip_glint",
        ui_cards.star_polys(
            tip_x,
            0.0,
            cfg["tip_glint_radius"],
            count=4,
            ratio=cfg["tip_glint_ratio"],
        ),
        crimson_glow_mat,
        rd * cfg["tip_glint_wire_scale"],
        -0.255,
    )

    render_icon("mut_hemo_lance")


BUILDERS = {
    "mut_hemo_lance": build_mut_hemo_lance,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    missing = [name for name in ASSETS if name not in BUILDERS]
    if missing:
        raise RuntimeError("missing builders: " + ", ".join(missing))
    for name in ICON_NAMES:
        BUILDERS[name]()
    print("[ui_cards_extra_b40] complete", flush=True)


if __name__ == "__main__":
    main()
