"""Procedural level 1 ui_cards_extra assets: eight extra mutation card icons.

Run from the repository root:
    blender -b -P assets/level1/ui_cards_extra/build.py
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

if SHARED_DIR not in sys.path:
    sys.path.insert(0, SHARED_DIR)
import level1_assets  # noqa: E402
import neon_style  # noqa: E402


def _load_ui_cards_helpers():
    spec = importlib.util.spec_from_file_location("level1_ui_cards_build", UI_CARDS_BUILD_PATH)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


ui_cards = _load_ui_cards_helpers()

AREA = "ui_cards_extra"
OUT_DIR = os.environ.get("LEVEL1_OUT") or SCRIPT_DIR
SEED = 42

ICON_NAMES = (
    "mut_gamblers_bar",
    "mut_hot_wire",
    "mut_siege_mode",
    "mut_scatter_rounds",
    "mut_seeker_drones",
    "mut_spin_up",
    "mut_helix_coil",
    "mut_second_wind",
)

ASSETS = {name: {"kind": "sprite", "size": (96, 96)} for name in ICON_NAMES}

STYLE = copy.deepcopy(neon_style.STYLE)
STYLE["palette"]["gold"] = ui_cards.STYLE["palette"]["gold"]
STYLE["icons"] = copy.deepcopy(ui_cards.STYLE["icons"])
STYLE["ui_cards_extra"] = {
    "seed": SEED,
    "sheet_cols": 4,
    "sheet_rows": 2,
    "sheet_icon_scale": 2.0,
    "sheet_gap_x": 92,
    "sheet_gap_y": 84,
}


def asset_path(name):
    return os.path.join(OUT_DIR, level1_assets.filename(name))


def _set_glare_param(glare, attr_name, input_name, value):
    if input_name in glare.inputs:
        glare.inputs[input_name].default_value = value
    elif hasattr(glare, attr_name):
        setattr(glare, attr_name, value)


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
        _set_glare_param(glare, "threshold", "Threshold", STYLE["render"]["glare_threshold"])
        _set_glare_param(glare, "size", "Size", STYLE["render"]["glare_size"])
        _set_glare_param(glare, "mix", "Mix", STYLE["render"]["glare_mix"])
        comp = nodes.new("CompositorNodeComposite")
        scene.node_tree.links.new(layers.outputs["Image"], glare.inputs["Image"])
        scene.node_tree.links.new(glare.outputs["Image"], comp.inputs["Image"])


def render_icon(name):
    world_w = STYLE["icons"]["world_width"]
    ui_cards.side_camera(world_w, world_w)
    configure_render(name)
    print("[ui_cards_extra] rendering " + name, flush=True)
    bpy.ops.render.render(write_still=True)


def _rotate_pts(pts, angle_rad, cx=0.0, cz=0.0):
    ca = math.cos(angle_rad)
    sa = math.sin(angle_rad)
    out = []
    for x, z in pts:
        dx, dz = x - cx, z - cz
        out.append((cx + dx * ca - dz * sa, cz + dx * sa + dz * ca))
    return out


# ---------------------------------------------------------------------------
# Eight extra mutation icons (96x96 RGBA, level 1 neon glyph style)
# ---------------------------------------------------------------------------

def build_mut_gamblers_bar():
    """Dice + power-up capsule (Gambler's Bar)."""
    mats, rw, rd = ui_cards.icon_scene()

    # Upper-left neon die (tilted slightly for silhouette interest)
    dcx, dcz = -0.26, 0.22
    die_rect = _rotate_pts(ui_cards.rounded_rect(dcx, dcz, 0.36, 0.36, 0.09, 5), math.radians(-10.0), dcx, dcz)
    ui_cards.plate("die_hull", die_rect, mats["hull"], -0.16)
    ui_cards.wire("die_rim", [ui_cards.closed(die_rect)], mats["orange"], rw * 0.92, -0.20)

    # Classic 5-pip layout on the die face
    pip_offsets = [(-0.17, 0.17), (0.17, 0.17), (0.0, 0.0), (-0.17, -0.17), (0.17, -0.17)]
    pips_rot = _rotate_pts([(dcx + ox, dcz + oz) for ox, oz in pip_offsets], math.radians(-10.0), dcx, dcz)
    for i, (px, pz) in enumerate(pips_rot):
        ui_cards.plate("die_pip_" + str(i), ui_cards.circle(px, pz, 0.062, 14), mats["white"], -0.25)

    # Lower-right power-up capsule (pill shape pointing right)
    ccx, ccz = 0.28, -0.32
    cap_outline = ui_cards.rounded_rect(ccx, ccz, 0.42, 0.22, 0.20, 6)
    ui_cards.plate("cap_hull", cap_outline, mats["hull"], -0.18)
    ui_cards.wire("cap_rim", [ui_cards.closed(cap_outline)], mats["cyan"], rw * 0.92, -0.22)

    # Glowing inner energy core + center divider band on the capsule
    cap_core = ui_cards.rounded_rect(ccx, ccz, 0.28, 0.09, 0.08, 4)
    ui_cards.plate("cap_core", cap_core, mats["gold"], -0.23)
    ui_cards.wire(
        "cap_band",
        [[(ccx, ccz + 0.20), (ccx, ccz - 0.20)]],
        mats["white"],
        rd * 1.15,
        -0.26,
    )

    # Balancing lucky spark at upper-right
    ui_cards.wire(
        "gambler_spark",
        ui_cards.star_polys(0.46, 0.42, 0.20, 4, 0.25),
        mats["gold"],
        rd * 1.15,
        -0.24,
    )
    render_icon("mut_gamblers_bar")


def build_mut_hot_wire():
    """Sparking wire / lightning bolt cursor (Hot Wire)."""
    mats, rw, rd = ui_cards.icon_scene()

    # Rightward cursor arrowhead
    cursor = [(0.14, 0.44), (0.78, 0.0), (0.14, -0.44), (0.30, 0.0)]
    ui_cards.plate("cursor_hull", cursor, mats["hull"], -0.16)
    ui_cards.wire("cursor_rim", [ui_cards.closed(cursor)], mats["magenta"], rw, -0.22)
    ui_cards.wire(
        "cursor_inner",
        [[(0.28, 0.20), (0.58, 0.0), (0.28, -0.20)]],
        mats["white"],
        rd * 1.1,
        -0.26,
    )

    # Live jagged wire feeding the cursor from the left
    bolt_wire = [
        (-0.78, -0.14),
        (-0.50, 0.24),
        (-0.26, -0.22),
        (0.02, 0.20),
        (0.26, 0.0),
    ]
    ui_cards.wire("hot_wire_bolt", [bolt_wire], mats["orange"], rw * 1.05, -0.23)
    ui_cards.wire("hot_wire_core", [bolt_wire], mats["white"], rd * 0.85, -0.27)

    # Electric sparks around the wire bends
    sparks = (
        ui_cards.star_polys(-0.50, 0.46, 0.16, 4, 0.28)
        + ui_cards.star_polys(-0.26, -0.46, 0.16, 4, 0.28)
        + ui_cards.star_polys(0.04, 0.44, 0.14, 4, 0.28)
    )
    ui_cards.wire("hot_wire_sparks", sparks, mats["cyan"], rd * 1.1, -0.25)
    render_icon("mut_hot_wire")


def build_mut_siege_mode():
    """Heavy cannon shell pointing right (Siege Mode)."""
    mats, rw, rd = ui_cards.icon_scene()

    # Heavy artillery shell silhouette facing +X
    shell = [
        (-0.74, 0.36),
        (0.08, 0.36),
        (0.42, 0.28),
        (0.68, 0.14),
        (0.82, 0.0),
        (0.68, -0.14),
        (0.42, -0.28),
        (0.08, -0.36),
        (-0.74, -0.36),
    ]
    ui_cards.plate("shell_hull", shell, mats["hull"], -0.16)
    ui_cards.wire("shell_rim", [ui_cards.closed(shell)], mats["orange"], rw * 1.05, -0.22)

    # Heavy driving bands across the shell casing
    bands = [
        [(-0.54, 0.36), (-0.54, -0.36)],
        [(-0.26, 0.36), (-0.26, -0.36)],
        [(0.06, 0.35), (0.06, -0.35)],
    ]
    ui_cards.wire("shell_bands", bands, mats["gold"], rd * 1.25, -0.24)

    # Glowing warhead nose core
    nose_core = [(0.16, 0.12), (0.64, 0.0), (0.16, -0.12)]
    ui_cards.plate("shell_nose_core", nose_core, mats["white"], -0.25)

    # Rear blast chevrons / heavy charge lines
    rear = [
        [(-0.84, 0.26), (-0.84, -0.26)],
        [(-0.44, 0.56), (-0.10, 0.56)],
        [(-0.44, -0.56), (-0.10, -0.56)],
    ]
    ui_cards.wire("shell_accent", rear, mats["cyan"], rd * 1.15, -0.23)
    render_icon("mut_siege_mode")


def build_mut_scatter_rounds():
    """Shotgun fan of pellets firing right (Scatter Rounds)."""
    mats, rw, rd = ui_cards.icon_scene()

    # Compact shotgun muzzle on the left
    muzzle = [(-0.78, 0.22), (-0.42, 0.28), (-0.42, -0.28), (-0.78, -0.22)]
    ui_cards.plate("muzzle_hull", muzzle, mats["hull"], -0.16)
    ui_cards.wire("muzzle_rim", [ui_cards.closed(muzzle)], mats["cyan"], rw * 0.9, -0.21)

    # Muzzle blast arc
    blast = ui_cards.circle(-0.44, 0.0, 0.36, 18, start=math.radians(-58), end=math.radians(58))
    ui_cards.wire("muzzle_blast", [blast], mats["white"], rd * 1.15, -0.24)

    # Staggered fan of 7 bold shotgun pellets with short tracer streaks
    origin_x = -0.44
    pellets = [
        # inner arc (3 pellets)
        (0.56, -28.0),
        (0.60, 0.0),
        (0.56, 28.0),
        # outer arc (4 pellets)
        (1.12, -34.0),
        (1.18, -12.0),
        (1.18, 12.0),
        (1.12, 34.0),
    ]
    trails = []
    for idx, (dist, deg) in enumerate(pellets):
        rad = math.radians(deg)
        px = origin_x + math.cos(rad) * dist
        pz = math.sin(rad) * dist
        tx = origin_x + math.cos(rad) * (dist - 0.22)
        tz = math.sin(rad) * (dist - 0.22)
        trails.append([(tx, tz), (px, pz)])
        ui_cards.plate("pellet_glow_" + str(idx), ui_cards.circle(px, pz, 0.115, 16), mats["orange"], -0.22)
        ui_cards.plate("pellet_core_" + str(idx), ui_cards.circle(px, pz, 0.058, 12), mats["white"], -0.26)

    ui_cards.wire("pellet_trails", trails, mats["gold"], rd * 1.05, -0.20)
    render_icon("mut_scatter_rounds")


def build_mut_seeker_drones():
    """Small seeker drones locking onto a target reticle (Seeker Drones)."""
    mats, rw, rd = ui_cards.icon_scene()

    # Target reticle on the right
    tx, tz = 0.30, 0.0
    ui_cards.wire(
        "reticle_rings",
        [ui_cards.circle(tx, tz, 0.42, 36), ui_cards.circle(tx, tz, 0.17, 24)],
        mats["magenta"],
        rd * 1.35,
        -0.21,
    )
    ticks = []
    for a in (0.0, math.pi * 0.5, math.pi, math.pi * 1.5):
        ticks.append([
            (tx + math.cos(a) * 0.30, tz + math.sin(a) * 0.30),
            (tx + math.cos(a) * 0.54, tz + math.sin(a) * 0.54),
        ])
    ui_cards.wire("reticle_ticks", ticks, mats["magenta"], rw * 0.85, -0.22)
    ui_cards.plate("reticle_center", ui_cards.circle(tx, tz, 0.065, 14), mats["white"], -0.26)

    # Two sleek seeker drones on the left aiming inward toward the reticle
    drone_specs = [
        (-0.50, 0.42, math.radians(-22.0)),
        (-0.50, -0.42, math.radians(22.0)),
    ]
    for i, (dx, dz, ang) in enumerate(drone_specs):
        body = _rotate_pts(
            [
                (dx + 0.28, dz),
                (dx - 0.16, dz + 0.20),
                (dx - 0.08, dz),
                (dx - 0.16, dz - 0.20),
            ],
            ang,
            dx,
            dz,
        )
        ui_cards.plate("drone_hull_" + str(i), body, mats["hull"], -0.18)
        ui_cards.wire("drone_rim_" + str(i), [ui_cards.closed(body)], mats["cyan"], rw * 0.9, -0.23)
        ui_cards.plate("drone_core_" + str(i), ui_cards.circle(dx, dz, 0.06, 12), mats["white"], -0.26)

    # Tracking lock-on arcs from drones to reticle
    arcs = [
        [(-0.24, 0.30), (0.00, 0.22), (0.14, 0.12)],
        [(-0.24, -0.30), (0.00, -0.22), (0.14, -0.12)],
    ]
    ui_cards.wire("seeker_locks", arcs, mats["violet"], rd * 1.1, -0.20)
    render_icon("mut_seeker_drones")


def build_mut_spin_up():
    """Rotating gatling barrels with speed arcs (Spin-Up)."""
    mats, rw, rd = ui_cards.icon_scene()

    # Central gatling housing
    ui_cards.plate("gatling_hull", ui_cards.circle(0.0, 0.0, 0.48, 36), mats["hull"], -0.16)
    ui_cards.wire("gatling_outer", [ui_cards.circle(0.0, 0.0, 0.48, 40)], mats["cyan"], rw * 0.95, -0.21)

    # 6 rotary barrel bores around the axle
    barrels = []
    for i in range(6):
        a = math.tau * i / 6.0
        bx = math.cos(a) * 0.27
        bz = math.sin(a) * 0.27
        barrels.append(ui_cards.circle(bx, bz, 0.105, 18))
    ui_cards.wire("gatling_barrels", barrels, mats["gold"], rd * 1.25, -0.24)
    ui_cards.plate("gatling_axle", ui_cards.circle(0.0, 0.0, 0.075, 14), mats["white"], -0.26)

    # Three bold rotational speed arcs with directional arrowheads
    speed_arcs = []
    speed_heads = []
    for base_deg in (20.0, 140.0, 260.0):
        start = math.radians(base_deg)
        end = math.radians(base_deg + 74.0)
        arc = ui_cards.circle(0.0, 0.0, 0.72, 18, start=start, end=end)
        speed_arcs.append(arc)
        speed_heads += ui_cards.arrow_polys(arc[-4], arc[-1], 0.18)[1:]
    ui_cards.wire("spin_arcs", speed_arcs, mats["orange"], rw * 0.9, -0.22)
    ui_cards.wire("spin_heads", speed_heads, mats["white"], rd * 1.2, -0.25)
    render_icon("mut_spin_up")


def build_mut_helix_coil():
    """DNA double helix of two intertwined shots pointing right (Helix Coil)."""
    mats, rw, rd = ui_cards.icon_scene()

    samples = 40
    x_start, x_end = -0.78, 0.56
    amp = 0.42
    strand_a = []
    strand_b = []
    for i in range(samples):
        t = i / float(samples - 1)
        x = x_start + (x_end - x_start) * t
        phase = t * math.pi * 2.25
        z = math.sin(phase) * amp
        strand_a.append((x, z))
        strand_b.append((x, -z))

    # Energy rungs linking the two strands
    rungs = []
    for k in range(5):
        t = 0.12 + k * 0.19
        x = x_start + (x_end - x_start) * t
        z = math.sin(t * math.pi * 2.25) * amp
        if abs(z) > 0.12:
            rungs.append([(x, -z), (x, z)])
    ui_cards.wire("helix_rungs", rungs, mats["violet"], rd * 1.15, -0.19)

    ui_cards.wire("helix_strand_a", [strand_a], mats["cyan"], rw * 0.95, -0.22)
    ui_cards.wire("helix_strand_b", [strand_b], mats["magenta"], rw * 0.95, -0.23)

    # Two glowing shot tips pointing right (+X) at the ends of the strands
    tip_a = (0.78, strand_a[-1][1])
    tip_b = (0.78, strand_b[-1][1])
    ui_cards.wire("helix_tip_a", ui_cards.arrow_polys(strand_a[-1], tip_a, 0.20), mats["cyan"], rw * 0.95, -0.24)
    ui_cards.wire("helix_tip_b", ui_cards.arrow_polys(strand_b[-1], tip_b, 0.20), mats["magenta"], rw * 0.95, -0.24)
    ui_cards.plate("helix_dot_a", ui_cards.circle(tip_a[0], tip_a[1], 0.065, 12), mats["white"], -0.27)
    ui_cards.plate("helix_dot_b", ui_cards.circle(tip_b[0], tip_b[1], 0.065, 12), mats["white"], -0.27)
    render_icon("mut_helix_coil")


def build_mut_second_wind():
    """Shield with a regrowing arc and heart emblem (Second Wind)."""
    mats, rw, rd = ui_cards.icon_scene()

    # Outer neon shield (matching level 1 shield silhouette)
    shield = [
        (0.0, 0.74),
        (0.56, 0.50),
        (0.56, -0.08),
        (0.0, -0.72),
        (-0.56, -0.08),
        (-0.56, 0.50),
    ]
    ui_cards.plate("sw_shield_hull", shield, mats["hull"], -0.16)
    ui_cards.wire("sw_shield_rim", [ui_cards.closed(shield)], mats["cyan"], rw, -0.21)

    # Regrowing refresh arc around the center with an arrowhead
    regen_arc = ui_cards.circle(0.0, 0.04, 0.36, 28, start=math.radians(40.0), end=math.radians(315.0))
    ui_cards.wire("sw_regen_arc", [regen_arc], mats["gold"], rd * 1.25, -0.23)
    ui_cards.wire(
        "sw_regen_head",
        ui_cards.arrow_polys(regen_arc[-4], regen_arc[-1], 0.16)[1:],
        mats["gold"],
        rd * 1.25,
        -0.24,
    )

    # Crisp neon heart in the center of the shield
    heart = []
    for i in range(33):
        t = math.tau * i / 32.0
        hx = 16.0 * (math.sin(t) ** 3) * 0.0135
        hz = (
            13.0 * math.cos(t)
            - 5.0 * math.cos(2.0 * t)
            - 2.0 * math.cos(3.0 * t)
            - math.cos(4.0 * t)
        ) * 0.0135 + 0.05
        heart.append((hx, hz))
    ui_cards.plate("sw_heart_fill", heart, mats["magenta"], -0.24)
    ui_cards.wire("sw_heart_rim", [ui_cards.closed(heart)], mats["white"], rd * 0.9, -0.27)
    render_icon("mut_second_wind")


# ---------------------------------------------------------------------------
# Contact sheet showing all eight icons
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

    cfg = STYLE["ui_cards_extra"]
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

    # Subtle dark panel behind the icon grid
    pad = 44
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

    # Neon border bars
    bar_top = top_y + sh + pad
    bar_bot = top_y - (rows - 1) * (sh + gap_y) - pad
    canvas[bar_top:bar_top + 2, start_x - pad:start_x + total_w + pad, :3] = cyan[:3] * 0.60
    canvas[bar_bot - 2:bar_bot, start_x - pad:start_x + total_w + pad, :3] = magenta[:3] * 0.60

    ui_cards.write_image(asset_path("contact_sheet"), canvas)
    print("[ui_cards_extra] wrote contact_sheet", flush=True)


BUILDERS = {
    "mut_gamblers_bar": build_mut_gamblers_bar,
    "mut_hot_wire": build_mut_hot_wire,
    "mut_siege_mode": build_mut_siege_mode,
    "mut_scatter_rounds": build_mut_scatter_rounds,
    "mut_seeker_drones": build_mut_seeker_drones,
    "mut_spin_up": build_mut_spin_up,
    "mut_helix_coil": build_mut_helix_coil,
    "mut_second_wind": build_mut_second_wind,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    missing = [name for name in ASSETS if name not in BUILDERS]
    if missing:
        raise RuntimeError("missing builders: " + ", ".join(missing))
    for name in ICON_NAMES:
        BUILDERS[name]()
    build_contact_sheet()
    print("[ui_cards_extra] complete", flush=True)


if __name__ == "__main__":
    main()
