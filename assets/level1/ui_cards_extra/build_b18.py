"""Procedural level 1 ui_cards_extra B18 assets: six extra mutation card icons.

Run from the repository root:
    blender -b -P assets/level1/ui_cards_extra/build_b18.py
"""
import copy
import importlib.util
import math
import os
import sys

import bpy
import numpy as np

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

AREA = "ui_cards_extra_b18"
OUT_DIR = os.environ.get("LEVEL1_OUT") or SCRIPT_DIR
SEED = 18042

ICON_NAMES = (
    "mut_bank_shot",
    "mut_mine_layer",
    "mut_wave_shot",
    "mut_bullet_eater",
    "mut_steady_hands",
    "mut_hive_mind",
)

CONTACT_SHEET_NAME = "contact_sheet_b18"

ASSETS = {name: {"kind": "sprite", "size": (96, 96)} for name in ICON_NAMES}

STYLE = copy.deepcopy(neon_style.STYLE)
STYLE["palette"]["gold"] = ui_cards.STYLE["palette"]["gold"]
STYLE["icons"] = copy.deepcopy(ui_cards.STYLE["icons"])
STYLE["ui_cards_extra_b18"] = {
    "seed": SEED,
    "sheet_cols": 3,
    "sheet_rows": 2,
    "sheet_icon_scale": 2.25,
    "sheet_gap_x": 120,
    "sheet_gap_y": 96,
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
    print("[ui_cards_extra_b18] rendering " + name, flush=True)
    bpy.ops.render.render(write_still=True)


def _hex_poly(cx, cz, radius):
    """Flat-top regular hexagon in the XZ plane."""
    return [
        (cx + math.cos(math.radians(60.0 * i)) * radius,
         cz + math.sin(math.radians(60.0 * i)) * radius)
        for i in range(6)
    ]


# ---------------------------------------------------------------------------
# Six B18 mutation icons (96x96 RGBA, level 1 neon glyph style)
# ---------------------------------------------------------------------------

def build_mut_bank_shot():
    """Shot bouncing cleanly off a neon wall line (Bank Shot)."""
    mats, rw, rd = ui_cards.icon_scene()

    # Solid top wall bar with hull backing and diagonal wall hatch marks
    wall_z = 0.50
    wall_top = 0.72
    wall_plate = [(-0.76, wall_z), (0.76, wall_z), (0.76, wall_top), (-0.76, wall_top)]
    ui_cards.plate("bank_wall_hull", wall_plate, mats["hull"], -0.16)
    ui_cards.wire(
        "bank_wall_edge",
        [[(-0.76, wall_z), (0.76, wall_z)]],
        mats["violet"],
        rw * 1.05,
        -0.22,
    )
    hatches = []
    for hx in (-0.64, -0.38, -0.12, 0.14, 0.40, 0.64):
        hatches.append([(hx - 0.08, wall_z + 0.02), (hx + 0.06, wall_top)])
    ui_cards.wire("bank_wall_hatch", hatches, mats["magenta"], rd * 0.95, -0.20)

    # Shot trajectory: incoming from lower-left, bouncing at (0.0, 0.44) to lower-right
    p_start = (-0.72, -0.60)
    p_bounce = (0.0, 0.44)
    p_end = (0.72, -0.58)
    ui_cards.wire("bank_in", [[p_start, p_bounce]], mats["cyan"], rw * 0.95, -0.23)
    ui_cards.wire("bank_out", ui_cards.arrow_polys(p_bounce, p_end, 0.28), mats["orange"], rw * 1.0, -0.24)
    ui_cards.wire("bank_out_core", [[p_bounce, (0.56, -0.36)]], mats["white"], rd * 0.85, -0.26)

    # Bright impact burst at the wall bounce point
    ui_cards.wire(
        "bank_spark",
        ui_cards.star_polys(p_bounce[0], p_bounce[1] - 0.02, 0.24, 6, 0.28),
        mats["gold"],
        rd * 1.15,
        -0.25,
    )
    ui_cards.plate("bank_impact_dot", ui_cards.circle(p_bounce[0], p_bounce[1] - 0.02, 0.075, 14), mats["white"], -0.27)
    render_icon("mut_bank_shot")


def build_mut_mine_layer():
    """Spiked proximity mine with an outer pulse ring (Mine Layer)."""
    mats, rw, rd = ui_cards.icon_scene()

    # Outer proximity sensor pulse ring (4 clean radar arcs + subtle inner ring)
    pulse_arcs = []
    for base_deg in (18.0, 108.0, 198.0, 288.0):
        pulse_arcs.append(
            ui_cards.circle(
                0.0,
                0.0,
                0.76,
                16,
                start=math.radians(base_deg),
                end=math.radians(base_deg + 54.0),
            )
        )
    ui_cards.wire("mine_pulse_ring", pulse_arcs, mats["cyan"], rd * 1.15, -0.20)

    # 8 radial contact spikes around the mine casing
    spikes = []
    for i in range(8):
        a = math.tau * i / 8.0
        r_in = 0.36
        r_out = 0.58
        x0, z0 = math.cos(a) * r_in, math.sin(a) * r_in
        x1, z1 = math.cos(a) * r_out, math.sin(a) * r_out
        spikes.append([(x0, z0), (x1, z1)])
        ui_cards.plate("mine_tip_" + str(i), ui_cards.circle(x1, z1, 0.055, 12), mats["gold"], -0.24)
    ui_cards.wire("mine_spikes", spikes, mats["orange"], rw * 0.85, -0.22)

    # Central armored mine hull + glowing blinking proximity core
    ui_cards.plate("mine_hull", ui_cards.circle(0.0, 0.0, 0.38, 32), mats["hull"], -0.17)
    ui_cards.wire("mine_rim", [ui_cards.circle(0.0, 0.0, 0.38, 36)], mats["orange"], rw * 0.95, -0.23)
    ui_cards.wire("mine_inner_ring", [ui_cards.circle(0.0, 0.0, 0.20, 24)], mats["magenta"], rd * 1.1, -0.25)
    ui_cards.plate("mine_core", ui_cards.circle(0.0, 0.0, 0.095, 16), mats["white"], -0.27)
    render_icon("mut_mine_layer")


def build_mut_wave_shot():
    """One bold bullet riding a big sine wave (Wave Shot)."""
    mats, rw, rd = ui_cards.icon_scene()

    # Large, high-amplitude sine wave trail leading right into the bullet
    samples = 44
    x_start, x_end = -0.80, 0.36
    amp = 0.50
    wave_pts = []
    echo_pts = []
    for i in range(samples):
        t = i / float(samples - 1)
        x = x_start + (x_end - x_start) * t
        z = math.sin(t * math.tau) * amp
        wave_pts.append((x, z))
        echo_pts.append((x - 0.03, z * 0.84))

    ui_cards.wire("wave_echo", [echo_pts], mats["violet"], rd * 1.1, -0.19)
    ui_cards.wire("wave_main", [wave_pts], mats["cyan"], rw * 1.05, -0.22)
    ui_cards.wire("wave_core", [wave_pts], mats["white"], rd * 0.78, -0.25)

    # One wide, bold bullet riding the leading edge, pointing right (+X)
    bullet = [
        (0.22, 0.22),
        (0.50, 0.20),
        (0.70, 0.11),
        (0.82, 0.0),
        (0.70, -0.11),
        (0.50, -0.20),
        (0.22, -0.22),
        (0.30, 0.0),
    ]
    ui_cards.plate("wave_bullet_hull", bullet, mats["hull"], -0.20)
    ui_cards.wire("wave_bullet_rim", [ui_cards.closed(bullet)], mats["gold"], rw * 0.92, -0.24)
    bullet_core = [(0.36, 0.09), (0.68, 0.0), (0.36, -0.09)]
    ui_cards.plate("wave_bullet_core", bullet_core, mats["white"], -0.27)

    # Subtle shockwave arc behind the bullet
    wake = ui_cards.circle(0.34, 0.0, 0.32, 16, start=math.radians(122.0), end=math.radians(238.0))
    ui_cards.wire("wave_wake", [wake], mats["magenta"], rd * 1.05, -0.23)
    render_icon("mut_wave_shot")


def build_mut_bullet_eater():
    """Swirling neon maw/vortex swallowing small bullets (Bullet Eater)."""
    mats, rw, rd = ui_cards.icon_scene()

    # Open cosmic maw centered slightly left, facing right (+X)
    mcx, mcz = -0.18, 0.0
    r_outer = 0.56
    jaw_deg = 42.0
    outer_arc = ui_cards.circle(
        mcx,
        mcz,
        r_outer,
        36,
        start=math.radians(jaw_deg),
        end=math.radians(360.0 - jaw_deg),
    )
    maw_poly = [(mcx - 0.04, mcz)] + outer_arc
    ui_cards.plate("eater_hull", maw_poly, mats["hull"], -0.16)
    ui_cards.wire("eater_rim", [ui_cards.closed(maw_poly)], mats["magenta"], rw * 0.95, -0.22)

    # Glowing energy fangs lining the upper and lower jaws
    upper_fangs = [
        (mcx + 0.08, mcz + 0.07),
        (mcx + 0.16, mcz + 0.02),
        (mcx + 0.24, mcz + 0.21),
        (mcx + 0.32, mcz + 0.14),
        (mcx + 0.40, mcz + 0.36),
    ]
    lower_fangs = [(x, -z) for x, z in upper_fangs]
    ui_cards.wire("eater_fangs", [upper_fangs, lower_fangs], mats["white"], rd * 0.95, -0.26)

    # Swirling vortex spiral arcs inside the maw
    swirls = []
    for offset_deg in (70.0, 190.0):
        pts = []
        for i in range(18):
            t = i / 17.0
            ang = math.radians(offset_deg + t * 155.0)
            rad = 0.40 * (1.0 - 0.65 * t)
            pts.append((mcx - 0.04 + math.cos(ang) * rad, mcz + math.sin(ang) * rad))
        swirls.append(pts)
    ui_cards.wire("eater_vortex", swirls, mats["violet"], rd * 1.2, -0.24)
    ui_cards.plate("eater_core", ui_cards.circle(mcx - 0.06, mcz, 0.085, 14), mats["cyan"], -0.25)

    # Small enemy bullets being pulled into the open maw from the right
    bullets = [
        (0.32, 0.00, 0.095),
        (0.58, 0.30, 0.090),
        (0.60, -0.30, 0.090),
        (0.72, 0.00, 0.080),
    ]
    suction_lines = [
        [(0.58, 0.30), (0.34, 0.16), (0.12, 0.05)],
        [(0.60, -0.30), (0.34, -0.16), (0.12, -0.05)],
        [(0.72, 0.00), (0.14, 0.00)],
    ]
    ui_cards.wire("eater_suction", suction_lines, mats["cyan"], rd * 0.95, -0.20)
    for i, (bx, bz, br) in enumerate(bullets):
        ui_cards.plate("eater_b_glow_" + str(i), ui_cards.circle(bx, bz, br, 16), mats["orange"], -0.23)
        ui_cards.plate("eater_b_core_" + str(i), ui_cards.circle(bx, bz, br * 0.5, 12), mats["white"], -0.27)
    render_icon("mut_bullet_eater")


def build_mut_steady_hands():
    """Precision crosshair centered over a glowing spirit-level bubble (Steady Hands)."""
    mats, rw, rd = ui_cards.icon_scene()

    # Horizontal spirit-level vial
    vial = ui_cards.rounded_rect(0.0, 0.0, 0.72, 0.23, 0.21, 6)
    ui_cards.plate("steady_vial_hull", vial, mats["hull"], -0.16)
    ui_cards.wire("steady_vial_rim", [ui_cards.closed(vial)], mats["cyan"], rw * 0.92, -0.22)

    # Center calibration gauge lines on the vial
    gauge = [
        [(-0.22, 0.22), (-0.22, -0.22)],
        [(0.22, 0.22), (0.22, -0.22)],
        [(-0.46, 0.14), (-0.46, -0.14)],
        [(0.46, 0.14), (0.46, -0.14)],
    ]
    ui_cards.wire("steady_gauge", gauge, mats["violet"], rd * 1.05, -0.23)

    # Dead-center glowing level bubble
    ui_cards.plate("steady_bubble_fill", ui_cards.circle(0.0, 0.0, 0.15, 22), mats["gold"], -0.24)
    ui_cards.wire("steady_bubble_rim", [ui_cards.circle(0.0, 0.0, 0.15, 24)], mats["white"], rd * 0.85, -0.26)
    ui_cards.plate("steady_bubble_dot", ui_cards.circle(0.0, 0.0, 0.055, 12), mats["white"], -0.27)

    # Precision crosshair ring & cardinal sight ticks centered over the bubble
    ring_arcs = []
    for base_deg in (24.0, 114.0, 204.0, 294.0):
        ring_arcs.append(
            ui_cards.circle(
                0.0,
                0.0,
                0.56,
                16,
                start=math.radians(base_deg),
                end=math.radians(base_deg + 42.0),
            )
        )
    ui_cards.wire("steady_reticle_ring", ring_arcs, mats["magenta"], rw * 0.85, -0.24)

    ticks = [
        [(0.0, 0.34), (0.0, 0.78)],
        [(0.0, -0.34), (0.0, -0.78)],
        [(-0.82, 0.0), (-0.54, 0.0)],
        [(0.54, 0.0), (0.82, 0.0)],
    ]
    ui_cards.wire("steady_reticle_ticks", ticks, mats["orange"], rw * 0.9, -0.25)
    render_icon("mut_steady_hands")


def build_mut_hive_mind():
    """Honeycomb hexes linking three glowing option orbs (Hive Mind)."""
    mats, rw, rd = ui_cards.icon_scene()

    # Three interlocking flat-top honeycomb hexes sharing edges symmetrically around (0, 0)
    hex_r = 0.41
    dx = 0.75 * hex_r
    dz = 0.5 * math.sqrt(3.0) * hex_r
    centers = [
        (-dx, 0.0),
        (dx, dz),
        (dx, -dz),
    ]

    for i, (cx, cz) in enumerate(centers):
        hpoly = _hex_poly(cx, cz, hex_r)
        ui_cards.plate("hive_hull_" + str(i), hpoly, mats["hull"], -0.16)
        ui_cards.wire("hive_hex_" + str(i), [ui_cards.closed(hpoly)], mats["gold"], rw * 0.88, -0.21)

    # Neural/hive link beams connecting the three option orb centers
    links = [
        [centers[0], centers[1]],
        [centers[1], centers[2]],
        [centers[2], centers[0]],
    ]
    ui_cards.wire("hive_links", links, mats["magenta"], rd * 1.15, -0.22)

    # Option orbs inside each honeycomb cell (matching mut_extra_option look)
    for i, (cx, cz) in enumerate(centers):
        ui_cards.wire("hive_orb_" + str(i), [ui_cards.circle(cx, cz, 0.17, 24)], mats["cyan"], rw * 0.78, -0.24)
        ui_cards.wire("hive_orb_mid_" + str(i), [ui_cards.circle(cx, cz, 0.095, 16)], mats["violet"], rd * 0.9, -0.25)
        ui_cards.plate("hive_orb_core_" + str(i), ui_cards.circle(cx, cz, 0.055, 12), mats["white"], -0.27)
    render_icon("mut_hive_mind")


# ---------------------------------------------------------------------------
# Contact sheet showing all six B18 icons
# ---------------------------------------------------------------------------

def build_contact_sheet():
    min_width, min_height = level1_assets.CONTACT_SHEET["size"]
    width = int(min_width * STYLE["contact_sheet_scale"])
    height = int(min_height * STYLE["contact_sheet_scale"])
    canvas = np.zeros((height, width, 4), dtype=np.float32)

    top = np.array(STYLE["palette"]["hull"][:3], dtype=np.float32)
    bottom = np.array((0.015, 0.001, 0.045), dtype=np.float32)
    t = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    canvas[..., :3] = bottom * (1.0 - t) + top * t
    canvas[..., 3] = 1.0

    cyan = np.array(STYLE["palette"]["cyan"], dtype=np.float32)
    magenta = np.array(STYLE["palette"]["magenta"], dtype=np.float32)
    for x in range(0, width, 80):
        canvas[:, x:x + 1, :3] += cyan[:3] * 0.045
    for y in range(0, height, 80):
        canvas[y:y + 1, :, :3] += magenta[:3] * 0.04

    cfg = STYLE["ui_cards_extra_b18"]
    cols = cfg["sheet_cols"]
    rows = cfg["sheet_rows"]
    scale = cfg["sheet_icon_scale"]
    iw, ih = ASSETS[ICON_NAMES[0]]["size"]
    sw, sh = int(iw * scale), int(ih * scale)
    gap_x = cfg["sheet_gap_x"]
    gap_y = cfg["sheet_gap_y"]

    total_w = cols * sw + (cols - 1) * gap_x
    total_h = rows * sh + (rows - 1) * gap_y
    start_x = (width - total_w) // 2
    top_y = (height + total_h) // 2 - sh

    pad = 48
    ui_cards.draw_rect(
        canvas,
        start_x - pad,
        top_y - (rows - 1) * (sh + gap_y) - pad,
        start_x + total_w + pad,
        top_y + sh + pad,
        (0.0, 0.0, 0.0, 0.28),
    )

    for idx, name in enumerate(ICON_NAMES):
        row = idx // cols
        col = idx % cols
        xpos = start_x + col * (sw + gap_x)
        ypos = top_y - row * (sh + gap_y)
        img = ui_cards.resize_nearest(ui_cards.image_array(asset_path(name)), sw, sh)
        ui_cards.composite(canvas, img, xpos, ypos)

    bar_top = top_y + sh + pad
    bar_bot = top_y - (rows - 1) * (sh + gap_y) - pad
    canvas[bar_top:bar_top + 2, start_x - pad:start_x + total_w + pad, :3] = cyan[:3] * 0.60
    canvas[bar_bot - 2:bar_bot, start_x - pad:start_x + total_w + pad, :3] = magenta[:3] * 0.60

    ui_cards.write_image(asset_path(CONTACT_SHEET_NAME), canvas)
    print("[ui_cards_extra_b18] wrote " + CONTACT_SHEET_NAME, flush=True)


BUILDERS = {
    "mut_bank_shot": build_mut_bank_shot,
    "mut_mine_layer": build_mut_mine_layer,
    "mut_wave_shot": build_mut_wave_shot,
    "mut_bullet_eater": build_mut_bullet_eater,
    "mut_steady_hands": build_mut_steady_hands,
    "mut_hive_mind": build_mut_hive_mind,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    missing = [name for name in ASSETS if name not in BUILDERS]
    if missing:
        raise RuntimeError("missing builders: " + ", ".join(missing))
    for name in ICON_NAMES:
        BUILDERS[name]()
    build_contact_sheet()
    print("[ui_cards_extra_b18] complete", flush=True)


if __name__ == "__main__":
    main()
