"""Procedural level 1 ui_cards_extra B38 assets: three extra mutation card icons.

Icons:
  - mut_synapse_chain: a branching neuron firing a cyan lightning chain
  - mut_hemoglobin: a glossy red blood cell with a small glowing iron core
  - mut_vasodilator: a widening artery with speed lines

Run from the repository root:
    blender -b -P assets/level1/ui_cards_extra/build_b38.py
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

AREA = "ui_cards_extra_b38"
OUT_DIR = os.environ.get("LEVEL1_OUT") or SCRIPT_DIR
SEED = 38042

ICON_NAMES = (
    "mut_synapse_chain",
    "mut_hemoglobin",
    "mut_vasodilator",
)

ASSETS = {name: {"kind": "sprite", "size": (96, 96)} for name in ICON_NAMES}

STYLE = copy.deepcopy(neon_style.STYLE)
STYLE["palette"]["gold"] = ui_cards.STYLE["palette"]["gold"]
STYLE["palette"]["crimson"] = (1.00, 0.04, 0.14, 1.0)
STYLE["palette"]["crimson_deep"] = (0.52, 0.012, 0.07, 1.0)
STYLE["palette"]["iron_glow"] = (1.00, 0.56, 0.12, 1.0)
STYLE["icons"] = copy.deepcopy(ui_cards.STYLE["icons"])
STYLE["ui_cards_extra_b38"] = {
    "seed": SEED,
    "synapse_chain": {
        "soma_center": (-0.42, 0.00),
        "soma_radius": 0.24,
        "soma_rim_scale": 0.92,
        "nucleus_radius": 0.11,
        "nucleus_core_r": 0.055,
        "dendrites": (
            ((-0.54, 0.16), (-0.70, 0.42), (-0.78, 0.54)),
            ((-0.70, 0.42), (-0.52, 0.56)),
            ((-0.62, 0.02), (-0.80, 0.06)),
            ((-0.54, -0.16), (-0.70, -0.42), (-0.78, -0.54)),
            ((-0.70, -0.42), (-0.50, -0.56)),
        ),
        "dendrite_tips": (
            (-0.78, 0.54),
            (-0.52, 0.56),
            (-0.80, 0.06),
            (-0.78, -0.54),
            (-0.50, -0.56),
        ),
        "dendrite_tip_r": 0.042,
        "dendrite_scale": 0.92,
        "main_bolt": (
            (-0.18, 0.00),
            (0.02, 0.12),
            (0.16, -0.06),
            (0.40, 0.10),
            (0.56, -0.04),
            (0.78, 0.04),
        ),
        "upper_fork": (
            (0.16, -0.06),
            (0.32, 0.28),
            (0.48, 0.24),
            (0.72, 0.52),
        ),
        "lower_fork": (
            (0.16, -0.06),
            (0.34, -0.32),
            (0.50, -0.26),
            (0.72, -0.52),
        ),
        "bolt_wire_scale": 1.00,
        "fork_wire_scale": 0.78,
        "bolt_core_scale": 0.65,
        "spark_nodes": (
            (0.16, -0.06, 0.075),
            (0.78, 0.04, 0.085),
            (0.72, 0.52, 0.065),
            (0.72, -0.52, 0.065),
        ),
        "spark_star_r": 0.13,
    },
    "hemoglobin": {
        "center": (0.00, 0.00),
        "outer_rx": 0.72,
        "outer_rz": 0.68,
        "outer_rim_scale": 1.12,
        "accent_rx": 0.62,
        "accent_rz": 0.58,
        "dimple_rx": 0.40,
        "dimple_rz": 0.36,
        "dimple_rim_scale": 0.95,
        "gloss_arc_rx": 0.54,
        "gloss_arc_rz": 0.50,
        "gloss_start_deg": 112.0,
        "gloss_end_deg": 164.0,
        "gloss_scale": 1.15,
        "gloss_dot": (-0.28, 0.46),
        "gloss_dot_r": 0.045,
        "gloss_bot_start_deg": 302.0,
        "gloss_bot_end_deg": 338.0,
        "gloss_bot_scale": 0.72,
        "iron_ring_r": 0.18,
        "iron_ring_scale": 0.95,
        "iron_core_r": 0.095,
        "iron_star_r": 0.28,
        "iron_star_ratio": 0.56,
    },
    "vasodilator": {
        "upper_wall_ctrl": (
            (-0.76, 0.22),
            (-0.36, 0.23),
            (0.16, 0.42),
            (0.72, 0.62),
        ),
        "lower_wall_ctrl": (
            (-0.76, -0.22),
            (-0.36, -0.23),
            (0.16, -0.42),
            (0.72, -0.62),
        ),
        "wall_wire_scale": 1.05,
        "inner_wall_inset": 0.075,
        "inner_wall_scale": 0.72,
        "inlet_x": -0.76,
        "inlet_rx": 0.08,
        "inlet_rz": 0.22,
        "outlet_x": 0.72,
        "outlet_rx": 0.14,
        "outlet_rz": 0.62,
        "ribs": (
            (-0.38, 0.06, 0.23),
            (0.10, 0.09, 0.39),
        ),
        "rib_scale": 0.72,
        "speed_lines": (
            ((-0.68, 0.10), (0.34, 0.28)),
            ((-0.72, 0.00), (0.64, 0.00)),
            ((-0.68, -0.10), (0.34, -0.28)),
        ),
        "center_arrow_start": (-0.72, 0.00),
        "center_arrow_end": (0.66, 0.00),
        "center_arrow_head": 0.22,
        "speed_wire_scale": 0.82,
        "speed_core_scale": 0.62,
        "dilate_arrows": (
            ((0.18, 0.48), (0.18, 0.76)),
            ((0.18, -0.48), (0.18, -0.76)),
        ),
        "dilate_head": 0.16,
        "dilate_scale": 0.78,
    },
}


def asset_path(name):
    return os.path.join(OUT_DIR, level1_assets.filename(name))


def _emission_color_material(name, rgba, strength):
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


def _b38_icon_scene():
    mats, rw, rd = ui_cards.icon_scene()
    mats["crimson"] = _emission_color_material(
        "crimson_wire",
        STYLE["palette"]["crimson"],
        STYLE["materials"]["accent_strength"],
    )
    mats["crimson_fill"] = _emission_color_material(
        "crimson_fill",
        STYLE["palette"]["crimson_deep"],
        STYLE["materials"]["fill_strength"],
    )
    mats["iron_glow"] = _emission_color_material(
        "iron_glow_wire",
        STYLE["palette"]["iron_glow"],
        STYLE["materials"]["accent_strength"] * 1.1,
    )
    return mats, rw, rd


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
    print("[ui_cards_extra_b38] rendering " + name, flush=True)
    bpy.ops.render.render(write_still=True)


def _smooth_polyline(ctrl_pts, subdivisions=3):
    """Chaikin corner-cutting for smooth deterministic curves."""
    pts = list(ctrl_pts)
    for _ in range(subdivisions):
        nxt = [pts[0]]
        for i in range(len(pts) - 1):
            ax, az = pts[i]
            bx, bz = pts[i + 1]
            nxt.append((ax * 0.75 + bx * 0.25, az * 0.75 + bz * 0.25))
            nxt.append((ax * 0.25 + bx * 0.75, az * 0.25 + bz * 0.75))
        nxt.append(pts[-1])
        pts = nxt
    return pts


def _hex_polygon(cx, cz, radius):
    return [
        (cx + math.cos(math.tau * i / 6.0) * radius, cz + math.sin(math.tau * i / 6.0) * radius)
        for i in range(6)
    ]


# ---------------------------------------------------------------------------
# B38 mutation icons (96x96 RGBA, level 1 neon glyph style)
# ---------------------------------------------------------------------------

def build_mut_synapse_chain():
    """Branching neuron firing a cyan lightning chain (Synapse Chain)."""
    mats, rw, rd = _b38_icon_scene()
    cfg = STYLE["ui_cards_extra_b38"]["synapse_chain"]

    # Branching dendrites radiating from the left side of the neuron soma
    dendrite_polys = [list(branch) for branch in cfg["dendrites"]]
    ui_cards.wire(
        "sc_dendrites",
        dendrite_polys,
        mats["violet"],
        rd * cfg["dendrite_scale"],
        -0.21,
    )
    tip_r = cfg["dendrite_tip_r"]
    for idx, (tx, tz) in enumerate(cfg["dendrite_tips"]):
        ui_cards.plate(
            f"sc_dendrite_tip_{idx}",
            ui_cards.circle(tx, tz, tip_r, 12),
            mats["cyan"],
            -0.23,
        )

    # Neuron soma body (dark hull fill + magenta/violet neon outline + bright nucleus)
    scx, scz = cfg["soma_center"]
    soma_poly = ui_cards.circle(scx, scz, cfg["soma_radius"], 28)
    ui_cards.plate("sc_soma_hull", soma_poly, mats["hull"], -0.18)
    ui_cards.wire(
        "sc_soma_rim",
        [soma_poly],
        mats["magenta"],
        rw * cfg["soma_rim_scale"],
        -0.22,
    )
    ui_cards.wire(
        "sc_nucleus_ring",
        [ui_cards.circle(scx, scz, cfg["nucleus_radius"], 20)],
        mats["cyan"],
        rd * 0.85,
        -0.24,
    )
    ui_cards.plate(
        "sc_nucleus_core",
        ui_cards.circle(scx, scz, cfg["nucleus_core_r"], 14),
        mats["white"],
        -0.26,
    )

    # Cyan lightning chain firing rightward (+X) with upper and lower branching forks
    main_bolt = list(cfg["main_bolt"])
    upper_fork = list(cfg["upper_fork"])
    lower_fork = list(cfg["lower_fork"])

    ui_cards.wire(
        "sc_bolt_main",
        [main_bolt],
        mats["cyan"],
        rw * cfg["bolt_wire_scale"],
        -0.24,
    )
    ui_cards.wire(
        "sc_bolt_forks",
        [upper_fork, lower_fork],
        mats["cyan"],
        rw * cfg["fork_wire_scale"],
        -0.235,
    )
    ui_cards.wire(
        "sc_bolt_cores",
        [main_bolt, upper_fork, lower_fork],
        mats["white"],
        rd * cfg["bolt_core_scale"],
        -0.265,
    )

    # Synaptic spark nodes at the chain junction and discharge tips
    spark_rays = []
    for idx, (nx, nz, nr) in enumerate(cfg["spark_nodes"]):
        ui_cards.plate(
            f"sc_spark_core_{idx}",
            ui_cards.circle(nx, nz, nr, 14),
            mats["white"],
            -0.275,
        )
        spark_rays += ui_cards.star_polys(nx, nz, cfg["spark_star_r"], 4, 0.45)
    ui_cards.wire("sc_spark_rays", spark_rays, mats["cyan"], rd * 0.72, -0.255)

    render_icon("mut_synapse_chain")


def build_mut_hemoglobin():
    """Glossy red blood cell with a small glowing iron core (Hemoglobin)."""
    mats, rw, rd = _b38_icon_scene()
    cfg = STYLE["ui_cards_extra_b38"]["hemoglobin"]
    cx, cz = cfg["center"]

    # Outer plump erythrocyte disc (deep crimson fill + vivid crimson neon rim)
    outer_disc = ui_cards.circle(cx, cz, cfg["outer_rz"], 44, xradius=cfg["outer_rx"])
    ui_cards.plate("hb_cell_fill", outer_disc, mats["crimson_fill"], -0.16)
    ui_cards.wire(
        "hb_cell_rim",
        [outer_disc],
        mats["crimson"],
        rw * cfg["outer_rim_scale"],
        -0.22,
    )

    # Subtle inner magenta contour ring for volumetric depth
    accent_ring = ui_cards.circle(cx, cz, cfg["accent_rz"], 40, xradius=cfg["accent_rx"])
    ui_cards.wire("hb_cell_accent", [accent_ring], mats["magenta"], rd * 0.65, -0.19)

    # Biconcave dark centre dimple so the erythrocyte silhouette reads immediately
    dimple_disc = ui_cards.circle(cx, cz, cfg["dimple_rz"], 36, xradius=cfg["dimple_rx"])
    ui_cards.plate("hb_dimple_hull", dimple_disc, mats["hull"], -0.20)
    ui_cards.wire(
        "hb_dimple_rim",
        [dimple_disc],
        mats["crimson"],
        rd * cfg["dimple_rim_scale"],
        -0.225,
    )

    # Glossy upper-left specular highlight arc + glint dot + subtle lower-right rim sheen
    gloss_arc = ui_cards.circle(
        cx,
        cz,
        cfg["gloss_arc_rz"],
        20,
        xradius=cfg["gloss_arc_rx"],
        start=math.radians(cfg["gloss_start_deg"]),
        end=math.radians(cfg["gloss_end_deg"]),
    )
    ui_cards.wire(
        "hb_gloss_arc",
        [gloss_arc],
        mats["white"],
        rd * cfg["gloss_scale"],
        -0.255,
    )
    gx, gz = cfg["gloss_dot"]
    ui_cards.plate(
        "hb_gloss_dot",
        ui_cards.circle(gx, gz, cfg["gloss_dot_r"], 14),
        mats["white"],
        -0.265,
    )
    gloss_bot = ui_cards.circle(
        cx,
        cz,
        cfg["gloss_arc_rz"],
        14,
        xradius=cfg["gloss_arc_rx"],
        start=math.radians(cfg["gloss_bot_start_deg"]),
        end=math.radians(cfg["gloss_bot_end_deg"]),
    )
    ui_cards.wire(
        "hb_gloss_bot",
        [gloss_bot],
        mats["magenta"],
        rd * cfg["gloss_bot_scale"],
        -0.24,
    )

    # Small glowing metallic iron core centred in the dimple
    iron_hex = _hex_polygon(cx, cz, cfg["iron_ring_r"])
    ui_cards.plate("hb_iron_fill", iron_hex, mats["iron_glow"], -0.245)
    ui_cards.wire(
        "hb_iron_rim",
        [ui_cards.closed(iron_hex)],
        mats["gold"],
        rd * cfg["iron_ring_scale"],
        -0.26,
    )
    ui_cards.plate(
        "hb_iron_core",
        ui_cards.circle(cx, cz, cfg["iron_core_r"], 16),
        mats["white"],
        -0.275,
    )
    ui_cards.wire(
        "hb_iron_gleam",
        ui_cards.star_polys(cx, cz, cfg["iron_star_r"], 4, cfg["iron_star_ratio"]),
        mats["gold"],
        rd * 0.72,
        -0.265,
    )

    render_icon("mut_hemoglobin")


def build_mut_vasodilator():
    """Widening artery with speed lines (Vasodilator)."""
    mats, rw, rd = _b38_icon_scene()
    cfg = STYLE["ui_cards_extra_b38"]["vasodilator"]

    upper_wall = _smooth_polyline(cfg["upper_wall_ctrl"], subdivisions=3)
    lower_wall = _smooth_polyline(cfg["lower_wall_ctrl"], subdivisions=3)

    # Translucent crimson lumen fill spanning the widening vessel
    lumen_poly = list(upper_wall) + list(reversed(lower_wall))
    ui_cards.plate("vd_lumen_fill", lumen_poly, mats["crimson_fill"], -0.17)

    # Elliptical inlet (narrow, left) and outlet (wide, right) vessel openings
    inlet = ui_cards.circle(cfg["inlet_x"], 0.0, cfg["inlet_rz"], 24, xradius=cfg["inlet_rx"])
    outlet = ui_cards.circle(cfg["outlet_x"], 0.0, cfg["outlet_rz"], 32, xradius=cfg["outlet_rx"])
    ui_cards.plate("vd_outlet_hull", outlet, mats["hull"], -0.185)
    ui_cards.wire("vd_inlet_rim", [inlet], mats["crimson"], rd * 1.05, -0.22)
    ui_cards.wire("vd_outlet_rim", [outlet], mats["crimson"], rw * 0.90, -0.225)

    # Bold widening upper and lower arterial walls + inner magenta lining
    ui_cards.wire(
        "vd_artery_walls",
        [upper_wall, lower_wall],
        mats["crimson"],
        rw * cfg["wall_wire_scale"],
        -0.23,
    )
    inset = cfg["inner_wall_inset"]
    upper_in = [(x, z - inset) for x, z in upper_wall]
    lower_in = [(x, z + inset) for x, z in lower_wall]
    ui_cards.wire(
        "vd_inner_walls",
        [upper_in, lower_in],
        mats["magenta"],
        rd * cfg["inner_wall_scale"],
        -0.215,
    )

    # Curved arterial rib arcs showing the vessel expanding left-to-right
    rib_arcs = []
    for rx, half_x, half_z in cfg["ribs"]:
        rib_arcs.append(
            ui_cards.circle(
                rx, 0.0, half_z, 18, xradius=half_x, start=-math.pi * 0.5, end=math.pi * 0.5
            )
        )
    ui_cards.wire("vd_ribs", rib_arcs, mats["violet"], rd * cfg["rib_scale"], -0.205)

    # Outward vertical dilation arrows above and below the flaring artery
    dilate_polys = []
    for start, end in cfg["dilate_arrows"]:
        dilate_polys += ui_cards.arrow_polys(start, end, cfg["dilate_head"])
    ui_cards.wire(
        "vd_dilate_arrows",
        dilate_polys,
        mats["orange"],
        rd * cfg["dilate_scale"],
        -0.24,
    )

    # Rightward (+X) high-speed flow lines accelerating through the widened artery
    speed_polys = [list(seg) for seg in cfg["speed_lines"]]
    center_arrow = ui_cards.arrow_polys(
        cfg["center_arrow_start"], cfg["center_arrow_end"], cfg["center_arrow_head"]
    )
    ui_cards.wire(
        "vd_speed_lines",
        speed_polys + center_arrow,
        mats["cyan"],
        rw * cfg["speed_wire_scale"],
        -0.25,
    )
    ui_cards.wire(
        "vd_speed_cores",
        speed_polys,
        mats["white"],
        rd * cfg["speed_core_scale"],
        -0.27,
    )

    render_icon("mut_vasodilator")


BUILDERS = {
    "mut_synapse_chain": build_mut_synapse_chain,
    "mut_hemoglobin": build_mut_hemoglobin,
    "mut_vasodilator": build_mut_vasodilator,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    missing = [name for name in ASSETS if name not in BUILDERS]
    if missing:
        raise RuntimeError("missing builders: " + ", ".join(missing))
    for name in ICON_NAMES:
        BUILDERS[name]()
    print("[ui_cards_extra_b38] complete", flush=True)


if __name__ == "__main__":
    main()
