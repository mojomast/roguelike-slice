"""Procedural level 1 ui_cards_extra B23 assets: four extra mutation card icons.

Run from the repository root:
    blender -b -P assets/level1/ui_cards_extra/build_b23.py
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

AREA = "ui_cards_extra_b23"
OUT_DIR = os.environ.get("LEVEL1_OUT") or SCRIPT_DIR
SEED = 23042

ICON_NAMES = (
    "mut_side_winder",
    "mut_heavy_rounds",
    "mut_thrill_seeker",
    "mut_combo_keeper",
)

ASSETS = {name: {"kind": "sprite", "size": (96, 96)} for name in ICON_NAMES}

STYLE = copy.deepcopy(neon_style.STYLE)
STYLE["palette"]["gold"] = ui_cards.STYLE["palette"]["gold"]
STYLE["icons"] = copy.deepcopy(ui_cards.STYLE["icons"])
STYLE["ui_cards_extra_b23"] = {
    "seed": SEED,
    "side_winder": {
        "ship_offset": (-0.18, 0.00),
        "ship_outline": (
            (0.26, 0.00),
            (0.04, 0.11),
            (-0.20, 0.24),
            (-0.13, 0.08),
            (-0.24, 0.00),
            (-0.13, -0.08),
            (-0.20, -0.24),
            (0.04, -0.11),
        ),
        "ship_cockpit": (
            (0.12, 0.00),
            (0.00, 0.055),
            (-0.07, 0.00),
            (0.00, -0.055),
        ),
        "thruster_pts": (
            (-0.46, 0.10),
            (-0.66, 0.00),
            (-0.46, -0.10),
        ),
        "forward_start": (0.18, 0.00),
        "forward_end": (0.80, 0.00),
        "forward_core_end": (0.62, 0.00),
        "forward_head": 0.24,
        "vertical_x": -0.18,
        "vertical_start_z": 0.28,
        "vertical_end_z": 0.82,
        "vertical_core_t": 0.72,
        "vertical_head": 0.23,
        "ship_rim_scale": 0.92,
        "forward_wire_scale": 1.00,
        "vertical_wire_scale": 0.96,
        "core_detail_scale": 0.82,
    },
    "heavy_rounds": {
        "slug_outline": (
            (-0.62, 0.40),
            (0.10, 0.40),
            (0.42, 0.34),
            (0.66, 0.20),
            (0.78, 0.00),
            (0.66, -0.20),
            (0.42, -0.34),
            (0.10, -0.40),
            (-0.62, -0.40),
            (-0.68, -0.28),
            (-0.68, 0.28),
        ),
        "slug_rim_scale": 1.08,
        "bands_x": (-0.42, -0.14, 0.14),
        "band_half_h": 0.39,
        "band_detail_scale": 1.25,
        "nose_core": (
            (0.24, 0.16),
            (0.62, 0.00),
            (0.24, -0.16),
        ),
        "weight_lines": (
            ((-0.56, 0.62), (0.34, 0.62)),
            ((-0.34, 0.76), (0.14, 0.76)),
            ((-0.56, -0.62), (0.34, -0.62)),
            ((-0.34, -0.76), (0.14, -0.76)),
        ),
        "recoil_bars": (
            ((-0.82, 0.28), (-0.82, -0.28)),
        ),
        "weight_wire_scale": 0.82,
        "recoil_detail_scale": 1.20,
    },
    "thrill_seeker": {
        "pulse_pts": (
            (-0.78, -0.48),
            (-0.46, -0.36),
            (-0.32, -0.64),
            (-0.08, 0.44),
            (0.12, -0.28),
            (0.32, 0.22),
            (0.48, 0.34),
        ),
        "echo_offset": (0.04, -0.11),
        "pulse_wire_scale": 1.05,
        "pulse_core_scale": 0.80,
        "echo_detail_scale": 1.05,
        "star_center": (0.56, 0.48),
        "star_outer_r": 0.26,
        "star_inner_r": 0.11,
        "star_points": 5,
        "star_rim_scale": 0.90,
        "star_core_r": 0.065,
        "baseline_ticks": (
            ((-0.78, -0.68), (-0.54, -0.68)),
            ((0.30, -0.58), (0.68, -0.58)),
        ),
    },
    "combo_keeper": {
        "clock_center": (0.00, -0.02),
        "clock_radius": 0.39,
        "clock_rim_scale": 0.92,
        "clock_ticks_inner": 0.27,
        "clock_ticks_outer": 0.37,
        "clock_hand_up": (0.00, 0.24),
        "clock_hand_side": (0.20, 0.08),
        "clock_hand_scale": 1.15,
        "clock_hub_r": 0.06,
        "crown_rect": (0.00, 0.47, 0.12, 0.06, 0.03),
        "link_half_w": 0.34,
        "link_half_h": 0.22,
        "link_corner_r": 0.20,
        "link_offset_x": 0.44,
        "link_offset_z": 0.16,
        "link_angle_deg": 24.0,
        "link_wire_scale": 0.98,
        "link_core_scale": 0.65,
        "wrap_arc_r": 0.54,
        "wrap_arc_scale": 0.90,
    },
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
    print("[ui_cards_extra_b23] rendering " + name, flush=True)
    bpy.ops.render.render(write_still=True)


def _lerp_pt(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)


def _offset_pts(pts, ox, oz):
    return [(x + ox, z + oz) for x, z in pts]


def _star_polygon(cx, cz, outer_r, inner_r, points=5, start_deg=90.0):
    poly = []
    step = math.pi / float(points)
    base = math.radians(start_deg)
    for i in range(points * 2):
        r = outer_r if i % 2 == 0 else inner_r
        a = base + i * step
        poly.append((cx + math.cos(a) * r, cz + math.sin(a) * r))
    return poly


# ---------------------------------------------------------------------------
# B23 mutation icons (96x96 RGBA, level 1 neon glyph style)
# ---------------------------------------------------------------------------

def build_mut_side_winder():
    """Ship glyph firing forward plus straight up and down (Side Winder)."""
    mats, rw, rd = ui_cards.icon_scene()
    cfg = STYLE["ui_cards_extra_b23"]["side_winder"]
    ox, oz = cfg["ship_offset"]

    # Central player ship glyph facing right (+X)
    ship_pts = _offset_pts(cfg["ship_outline"], ox, oz)
    cockpit_pts = _offset_pts(cfg["ship_cockpit"], ox, oz)
    ui_cards.plate("sw_ship_hull", ship_pts, mats["hull"], -0.17)
    ui_cards.wire(
        "sw_ship_rim",
        [ui_cards.closed(ship_pts)],
        mats["cyan"],
        rw * cfg["ship_rim_scale"],
        -0.23,
    )
    ui_cards.plate("sw_ship_cockpit", cockpit_pts, mats["white"], -0.26)

    # Compact thruster flame chevron behind the tail for silhouette balance
    ui_cards.wire(
        "sw_thruster",
        [list(cfg["thruster_pts"])],
        mats["violet"],
        rd * 1.15,
        -0.21,
    )

    # Forward arrow-shot pointing right (+X)
    f_start = cfg["forward_start"]
    f_end = cfg["forward_end"]
    ui_cards.wire(
        "sw_forward_arrow",
        ui_cards.arrow_polys(f_start, f_end, cfg["forward_head"]),
        mats["gold"],
        rw * cfg["forward_wire_scale"],
        -0.24,
    )
    ui_cards.wire(
        "sw_forward_core",
        [[f_start, cfg["forward_core_end"]]],
        mats["white"],
        rd * cfg["core_detail_scale"],
        -0.27,
    )

    # Straight up (+Z) and straight down (-Z) side-winder shots
    vert_polys = []
    vert_cores = []
    vx = cfg["vertical_x"]
    for sign in (1.0, -1.0):
        v_start = (vx, sign * cfg["vertical_start_z"])
        v_end = (vx, sign * cfg["vertical_end_z"])
        vert_polys += ui_cards.arrow_polys(v_start, v_end, cfg["vertical_head"])
        vert_cores.append([v_start, _lerp_pt(v_start, v_end, cfg["vertical_core_t"])])

    ui_cards.wire(
        "sw_vertical_arrows",
        vert_polys,
        mats["magenta"],
        rw * cfg["vertical_wire_scale"],
        -0.24,
    )
    ui_cards.wire(
        "sw_vertical_cores",
        vert_cores,
        mats["white"],
        rd * cfg["core_detail_scale"],
        -0.27,
    )
    render_icon("mut_side_winder")


def build_mut_heavy_rounds():
    """One fat slug-shaped bullet with weight lines (Heavy Rounds)."""
    mats, rw, rd = ui_cards.icon_scene()
    cfg = STYLE["ui_cards_extra_b23"]["heavy_rounds"]

    # Fat slug-shaped bullet silhouette pointing right (+X)
    slug = list(cfg["slug_outline"])
    ui_cards.plate("hr_slug_hull", slug, mats["hull"], -0.16)
    ui_cards.wire(
        "hr_slug_rim",
        [ui_cards.closed(slug)],
        mats["orange"],
        rw * cfg["slug_rim_scale"],
        -0.22,
    )

    # Thick reinforcing casing bands across the slug body
    bh = cfg["band_half_h"]
    bands = [[(bx, bh), (bx, -bh)] for bx in cfg["bands_x"]]
    ui_cards.wire(
        "hr_slug_bands",
        bands,
        mats["gold"],
        rd * cfg["band_detail_scale"],
        -0.24,
    )

    # Bright white core highlight in the blunt warhead nose
    ui_cards.plate("hr_nose_core", list(cfg["nose_core"]), mats["white"], -0.26)

    # Heavy weight / mass lines above and below the slug
    weight_polys = [[a, b] for a, b in cfg["weight_lines"]]
    ui_cards.wire(
        "hr_weight_lines",
        weight_polys,
        mats["cyan"],
        rw * cfg["weight_wire_scale"],
        -0.23,
    )

    # Heavy recoil charge bar behind the slug base
    recoil_polys = [[a, b] for a, b in cfg["recoil_bars"]]
    ui_cards.wire(
        "hr_recoil_bars",
        recoil_polys,
        mats["violet"],
        rd * cfg["recoil_detail_scale"],
        -0.23,
    )
    render_icon("mut_heavy_rounds")


def build_mut_thrill_seeker():
    """Upward zigzag/heartbeat line with a small star (Thrill Seeker)."""
    mats, rw, rd = ui_cards.icon_scene()
    cfg = STYLE["ui_cards_extra_b23"]["thrill_seeker"]

    pulse = list(cfg["pulse_pts"])
    ex, ez = cfg["echo_offset"]
    echo = _offset_pts(pulse, ex, ez)

    # Subtle lower-right neon echo trace for depth
    ui_cards.wire(
        "ts_pulse_echo",
        [echo],
        mats["violet"],
        rd * cfg["echo_detail_scale"],
        -0.19,
    )

    # Bold upward heartbeat/zigzag line
    ui_cards.wire(
        "ts_pulse_main",
        [pulse],
        mats["magenta"],
        rw * cfg["pulse_wire_scale"],
        -0.23,
    )
    ui_cards.wire(
        "ts_pulse_core",
        [pulse],
        mats["white"],
        rd * cfg["pulse_core_scale"],
        -0.26,
    )

    # Subtle cyan telemetry ticks anchoring the lower baseline
    ticks = [[a, b] for a, b in cfg["baseline_ticks"]]
    ui_cards.wire("ts_baseline_ticks", ticks, mats["cyan"], rd * 0.95, -0.20)

    # Small crisp 5-point star crowning the upper-right climb
    scx, scz = cfg["star_center"]
    star_poly = _star_polygon(
        scx,
        scz,
        cfg["star_outer_r"],
        cfg["star_inner_r"],
        cfg["star_points"],
    )
    ui_cards.plate("ts_star_fill", star_poly, mats["gold"], -0.24)
    ui_cards.wire(
        "ts_star_rim",
        [ui_cards.closed(star_poly)],
        mats["gold"],
        rd * cfg["star_rim_scale"],
        -0.25,
    )
    ui_cards.plate(
        "ts_star_core",
        ui_cards.circle(scx, scz, cfg["star_core_r"], 14),
        mats["white"],
        -0.27,
    )
    render_icon("mut_thrill_seeker")


def build_mut_combo_keeper():
    """Chain link wrapped around a small clock (Combo Keeper)."""
    mats, rw, rd = ui_cards.icon_scene()
    cfg = STYLE["ui_cards_extra_b23"]["combo_keeper"]

    # Two interlocking diagonal chain links wrapping around the central clock
    lx = cfg["link_offset_x"]
    lz = cfg["link_offset_z"]
    ang = math.radians(cfg["link_angle_deg"])
    hw = cfg["link_half_w"]
    hh = cfg["link_half_h"]
    cr = cfg["link_corner_r"]

    left_link = ui_cards_extra._rotate_pts(
        ui_cards.rounded_rect(-lx, -lz, hw, hh, cr, 6),
        ang,
        -lx,
        -lz,
    )
    right_link = ui_cards_extra._rotate_pts(
        ui_cards.rounded_rect(lx, lz, hw, hh, cr, 6),
        ang,
        lx,
        lz,
    )
    ui_cards.wire(
        "ck_link_left",
        [ui_cards.closed(left_link)],
        mats["gold"],
        rw * cfg["link_wire_scale"],
        -0.20,
    )
    ui_cards.wire(
        "ck_link_right",
        [ui_cards.closed(right_link)],
        mats["orange"],
        rw * cfg["link_wire_scale"],
        -0.21,
    )
    ui_cards.wire(
        "ck_link_cores",
        [ui_cards.closed(left_link), ui_cards.closed(right_link)],
        mats["white"],
        rd * cfg["link_core_scale"],
        -0.22,
    )

    # Wrapping chain arcs hugging the top and bottom of the clock bezel
    ccx, ccz = cfg["clock_center"]
    wrap_r = cfg["wrap_arc_r"]
    top_wrap = ui_cards.circle(
        ccx, ccz, wrap_r, 18, start=math.radians(48.0), end=math.radians(132.0)
    )
    bot_wrap = ui_cards.circle(
        ccx, ccz, wrap_r, 18, start=math.radians(228.0), end=math.radians(312.0)
    )
    ui_cards.wire(
        "ck_wrap_arcs",
        [top_wrap, bot_wrap],
        mats["gold"],
        rw * cfg["wrap_arc_scale"],
        -0.23,
    )

    # Small central clock face with dark hull backing and cyan neon bezel
    clock_r = cfg["clock_radius"]
    clock_disc = ui_cards.circle(ccx, ccz, clock_r, 36)
    ui_cards.plate("ck_clock_hull", clock_disc, mats["hull"], -0.235)
    ui_cards.wire(
        "ck_clock_rim",
        [clock_disc],
        mats["cyan"],
        rw * cfg["clock_rim_scale"],
        -0.25,
    )

    # Top stopwatch crown nub
    cx, cz, chw, chh, ccr = cfg["crown_rect"]
    crown = ui_cards.rounded_rect(cx, cz, chw, chh, ccr, 4)
    ui_cards.wire("ck_clock_crown", [ui_cards.closed(crown)], mats["cyan"], rd * 1.05, -0.25)

    # 4 cardinal hour ticks inside the dial
    ticks = []
    r_in = cfg["clock_ticks_inner"]
    r_out = cfg["clock_ticks_outer"]
    for a in (0.0, math.pi * 0.5, math.pi, math.pi * 1.5):
        ticks.append([
            (ccx + math.cos(a) * r_in, ccz + math.sin(a) * r_in),
            (ccx + math.cos(a) * r_out, ccz + math.sin(a) * r_out),
        ])
    ui_cards.wire("ck_clock_ticks", ticks, mats["violet"], rd * 0.90, -0.255)

    # Crisp white clock hands and center hub
    hu_x, hu_z = cfg["clock_hand_up"]
    hs_x, hs_z = cfg["clock_hand_side"]
    hands = [
        [(ccx, ccz), (ccx + hu_x, ccz + hu_z)],
        [(ccx, ccz), (ccx + hs_x, ccz + hs_z)],
    ]
    ui_cards.wire(
        "ck_clock_hands",
        hands,
        mats["white"],
        rd * cfg["clock_hand_scale"],
        -0.265,
    )
    ui_cards.plate(
        "ck_clock_hub",
        ui_cards.circle(ccx, ccz, cfg["clock_hub_r"], 14),
        mats["white"],
        -0.275,
    )
    render_icon("mut_combo_keeper")


BUILDERS = {
    "mut_side_winder": build_mut_side_winder,
    "mut_heavy_rounds": build_mut_heavy_rounds,
    "mut_thrill_seeker": build_mut_thrill_seeker,
    "mut_combo_keeper": build_mut_combo_keeper,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    missing = [name for name in ASSETS if name not in BUILDERS]
    if missing:
        raise RuntimeError("missing builders: " + ", ".join(missing))
    for name in ICON_NAMES:
        BUILDERS[name]()
    print("[ui_cards_extra_b23] complete", flush=True)


if __name__ == "__main__":
    main()
