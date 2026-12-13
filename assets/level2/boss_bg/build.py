"""Procedural Level 2 (Iron Lattice) boss-fight parallax backdrop builder.

Builds far.png, mid.png, near.png and contact_sheet.png in this folder.  The
look follows the hard-surface pixel audition: low-resolution Eevee renders are
nearest-neighbour upscaled into crisp 4x pixel blocks, with cool armoured
steel, warning-orange stripes, and small red alarm lamps.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level2/boss_bg/build.py

Set LEVEL2_BOSS_BG_OUT to redirect output to a custom directory.
"""
import math
import os
import sys
import time

import bpy
import numpy as np

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
LEVEL2_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, ".."))
AUDITION_DIR = os.path.abspath(os.path.join(LEVEL2_DIR, "..", "auditions", "hardsurface_pixel"))
SHARED_DIR = os.path.abspath(os.path.join(LEVEL2_DIR, "..", "level1", "_shared"))
for path in (AUDITION_DIR, SHARED_DIR):
    if path not in sys.path:
        sys.path.insert(0, path)

import build as hs  # noqa: E402  # hard-surface pixel helpers (imported, not edited)
import neon_style  # noqa: E402  # shared protagonist/neon reference style

STYLE = hs.STYLE

ENV_OUT = os.environ.get("LEVEL2_BOSS_BG_OUT")
OUT_DIR = os.path.abspath(ENV_OUT) if ENV_OUT else SCRIPT_DIR
hs.OUT_DIR = OUT_DIR

# ---------------------------------------------------------------------------
# Data-driven render and layout constants
# ---------------------------------------------------------------------------
ART_WIDTH = 1920
ART_HEIGHT = 1080
PERIOD = 24.0
VISIBLE_HEIGHT = PERIOD / (ART_WIDTH / ART_HEIGHT)  # 13.5 world units
HALF_PERIOD = PERIOD * 0.5
HALF_HEIGHT = VISIBLE_HEIGHT * 0.5
NEON_REFERENCE_SCALE = neon_style.STYLE.get("render_scale", 1.0)

LAYERS = ("far", "mid", "near")
EXPECTED_SIZES = {
    "far": (ART_WIDTH, ART_HEIGHT),
    "mid": (ART_WIDTH, ART_HEIGHT),
    "near": (ART_WIDTH, ART_HEIGHT),
    "contact_sheet": (ART_WIDTH, ART_HEIGHT),
}

# Pixel-art quantisation is inherited from the hard-surface audition: render at
# 25%, then repeat each pixel exactly 4x.  The central bullet lane is kept dark.
BULLET_LANE_Y0 = 180
BULLET_LANE_Y1 = 900
BULLET_LANE_VALUE_CAP = 0.48

SEED_FAR = 2027
SEED_MID = 2083
SEED_NEAR = 2141

FAR_LAYOUT = {
    "bay_width": 4.0,
    "bay_centres": (-10.0, -6.0, -2.0, 2.0, 6.0, 10.0),
    "wall_bottom": -5.95,
    "wall_tops": (0.75, 1.35, 0.35, 1.10, 0.55, 1.45),
    "lower_deck_z": -5.40,
    "upper_rails": (2.95, 4.25, 5.20),
    "alarm_zs": (2.72, 4.02, 4.98),
}

MID_LAYOUT = {
    "door_centres": (-8.0, 0.0, 8.0),
    "door_width": 3.05,
    "door_half_height": 3.10,
    "gantry_top": 4.85,
    "gantry_bottom": -4.90,
    "catwalk_zs": (-3.55, 3.45),
    "lamp_zs": (-2.65, 0.0, 2.65),
}

NEAR_LAYOUT = {
    "top_pipe_z": 5.75,
    "bottom_pipe_z": -5.78,
    "top_cable_z": 4.92,
    "bottom_cable_z": -4.98,
    "column_centres": (-9.0, -3.0, 3.0, 9.0),
    "strut_centres": (-6.0, 0.0, 6.0),
}

SHEET = {
    "width": ART_WIDTH,
    "height": ART_HEIGHT,
    "margin": 26,
    "gap_x": 20,
    "gap_y": 20,
}


# ---------------------------------------------------------------------------
# Small deterministic helpers
# ---------------------------------------------------------------------------
def det_hash(seed, idx):
    val = math.sin(seed * 127.1 + idx * 311.7) * 43758.5453123
    return val - math.floor(val)


def det_choice(seed, idx, values):
    return values[int(det_hash(seed, idx) * len(values)) % len(values)]


def periodic_box(name, x, y, z, dims, slot, rot=(0.0, 0.0, 0.0), bevel=0.02):
    for dx in (-PERIOD, 0.0, PERIOD):
        hs.box(name, (x + dx, y, z), dims, slot, rot, bevel)


def periodic_prism(name, points_xz, depth, y, slot, bevel=0.02):
    for dx in (-PERIOD, 0.0, PERIOD):
        pts = [(x + dx, z) for x, z in points_xz]
        hs.prism(name, pts, depth, y, slot, bevel)


def periodic_cylinder(name, x, y, z, radius, depth, slot, axis, vertices=10):
    for dx in (-PERIOD, 0.0, PERIOD):
        hs.cylinder(name, (x + dx, y, z), radius, depth, slot, axis, vertices, 0.015)


def setup_layer_scene():
    hs.reset_scene()
    hs.ortho_side_camera(ART_WIDTH, ART_HEIGHT, (0.0, 0.0), PERIOD)
    hs.add_lights((0.0, 0.0))


def cap_bullet_lane_value(arr, cap=BULLET_LANE_VALUE_CAP):
    """Darken only overbright visible pixels in the central combat lane."""
    out = arr.copy()
    h = out.shape[0]
    # Blender arrays are bottom-up; the logical lane constants are top-down.
    r0 = h - BULLET_LANE_Y1
    r1 = h - BULLET_LANE_Y0
    lane = out[r0:r1, :, :3]
    mx = np.max(lane, axis=2, keepdims=True)
    scale = np.where(mx > cap, cap / np.maximum(mx, 1e-6), 1.0)
    out[r0:r1, :, :3] = lane * scale
    return out


def finalize_layer(name):
    arr = hs.render_scene(ART_WIDTH, ART_HEIGHT)
    arr = cap_bullet_lane_value(arr)
    # Guaranteed transparent scanline at the visual top and a bit-perfect wrap.
    arr[-1, :, :] = 0.0
    arr[:, -1, :] = arr[:, 0, :]
    os.makedirs(OUT_DIR, exist_ok=True)
    path = os.path.join(OUT_DIR, name + ".png")
    hs.write_png(path, arr)
    print("[art_l2bossbg] wrote %s (%dx%d)" % (path, ART_WIDTH, ART_HEIGHT), flush=True)
    return arr


# ---------------------------------------------------------------------------
# Hard-surface background vocabulary
# ---------------------------------------------------------------------------
def add_hazard_stripes(x, z, width, count, y=-0.62, stripe_height=0.38, angle=0.64):
    step = width / count
    for i in range(count):
        xx = x - width * 0.5 + (i + 0.5) * step
        slot = "accent" if i % 2 == 0 else "outline"
        periodic_box(
            "hazard_pixel_stripe", xx, y, z,
            (step * 0.46, 0.13, stripe_height), slot,
            rot=(0.0, angle, 0.0), bevel=0.0,
        )


def add_alarm_lamp(x, z, hot=True, y=-0.72, scale=1.0):
    periodic_box("alarm_lamp_housing", x, y + 0.05, z, (0.30 * scale, 0.16, 0.26 * scale), "outline", bevel=0.018)
    periodic_box(
        "alarm_lamp_lens", x, y - 0.06, z,
        (0.16 * scale, 0.07, 0.13 * scale), "enemy_hot" if hot else "accent", bevel=0.006,
    )


def add_panel_lines(cx, width, z0, z1, count, y=-0.48):
    span = z1 - z0
    for i in range(1, count):
        zz = z0 + span * i / count
        periodic_box("panel_horizontal_seam", cx, y, zz, (width * 0.82, 0.09, 0.055), "outline", bevel=0.0)


def add_rivet_row(x0, x1, z, count, slot="light", y=-0.66):
    for i in range(count):
        xx = x0 + (x1 - x0) * (i + 0.5) / count
        periodic_box("square_rivet", xx, y, z, (0.075, 0.055, 0.075), slot, bevel=0.0)


def add_stepped_cable(x0, x1, z0, z1, steps, thickness, slot="outline", y=-0.82):
    """Pixelated cable made only from axis-aligned stair-step segments."""
    for i in range(steps):
        t0 = i / steps
        t1 = (i + 1) / steps
        xa = x0 + (x1 - x0) * t0
        xb = x0 + (x1 - x0) * t1
        za = z0 + (z1 - z0) * t0
        zb = z0 + (z1 - z0) * t1
        xm = (xa + xb) * 0.5
        zm = (za + zb) * 0.5
        periodic_box(
            "stepped_cable_h", xm, y, za,
            (abs(xb - xa) + thickness, thickness, thickness), slot, bevel=0.0,
        )
        periodic_box(
            "stepped_cable_v", xb, y, zm,
            (thickness, thickness, abs(zb - za) + thickness), slot, bevel=0.0,
        )


# ---------------------------------------------------------------------------
# Far layer: armoured dreadnought dock wall
# ---------------------------------------------------------------------------
def add_far_bay(cx, width, z_bottom, z_top, variant):
    zmid = (z_bottom + z_top) * 0.5
    height = z_top - z_bottom

    # Main recessed armour mass, intentionally separated by narrow black voids.
    periodic_box("far_bay_mass", cx, 0.55, zmid, (width * 0.88, 0.72, height), "gunmetal", bevel=0.045)
    periodic_box("far_bay_inner_shadow", cx + width * 0.13, -0.02, zmid - height * 0.03,
                 (width * 0.48, 0.18, height * 0.78), "dark", bevel=0.025)

    # Heavy vertical ribs and stepped corner armor create a bold pixel silhouette.
    edge_w = 0.22
    for side in (-1.0, 1.0):
        xx = cx + side * width * 0.39
        periodic_box("far_vertical_bulkhead_rib", xx, -0.18, zmid,
                     (edge_w, 0.32, height * 0.96), "steel", bevel=0.025)
        cap_z = z_top - 0.20 if side < 0 else z_top - 0.38
        periodic_box("far_rib_cap", xx, -0.34, cap_z, (0.44, 0.20, 0.22), "light", bevel=0.018)

    add_panel_lines(cx, width, z_bottom + 0.25, z_top - 0.25, 5, y=-0.28)
    add_rivet_row(cx - width * 0.34, cx + width * 0.34, z_top - 0.18, 5, y=-0.43)

    # Recessed dock doors in alternating bays; dark slit plus red/orange status lamps.
    if variant % 2 == 0:
        door_w = width * 0.46
        door_h = height * 0.54
        door_z = z_bottom + height * 0.42
        periodic_box("far_recessed_dock_door", cx, -0.42, door_z,
                     (door_w, 0.16, door_h), "outline", bevel=0.018)
        periodic_box("far_dock_door_plate", cx, -0.52, door_z,
                     (door_w * 0.78, 0.08, door_h * 0.78), "dark", bevel=0.010)
        periodic_box("far_dock_door_split", cx, -0.60, door_z,
                     (0.065, 0.045, door_h * 0.76), "light", bevel=0.0)
        add_alarm_lamp(cx - door_w * 0.34, door_z + door_h * 0.43, hot=(variant % 4 == 0), scale=0.75)
        add_alarm_lamp(cx + door_w * 0.34, door_z - door_h * 0.43, hot=True, scale=0.65)
    else:
        # Angular armored vent cluster on odd bays.
        vent_z = z_bottom + height * 0.43
        for row in range(3):
            periodic_box("far_vent_slit", cx - width * 0.05, -0.47, vent_z + (row - 1) * 0.38,
                         (width * 0.40, 0.08, 0.10), "outline", bevel=0.0)
        periodic_box("far_vent_warning_tab", cx + width * 0.27, -0.54, vent_z,
                     (0.18, 0.06, 0.68), "enemy", bevel=0.008)

    # Chunky warning-strip base, broken into unambiguous 4x-pixel blocks.
    add_hazard_stripes(cx, z_bottom + 0.22, width * 0.72, 6, stripe_height=0.28)


def build_far():
    """Vast armoured hangar/dreadnought dock wall with distant red alarms."""
    setup_layer_scene()
    cfg = FAR_LAYOUT

    # Deep lower dock apron: segmented heavy armor rather than a solid backdrop.
    deck_z = cfg["lower_deck_z"]
    for i in range(8):
        cx = -HALF_PERIOD + (i + 0.5) * PERIOD / 8.0
        periodic_box("far_lower_deck_plate", cx, 0.34, deck_z,
                     (PERIOD / 8.0 - 0.16, 0.78, 1.22), "dark" if i % 2 else "gunmetal", bevel=0.04)
        periodic_box("far_lower_deck_face", cx, -0.16, deck_z + 0.28,
                     (PERIOD / 8.0 - 0.42, 0.20, 0.30), "steel", bevel=0.02)
    add_hazard_stripes(0.0, deck_z + 0.78, PERIOD * 0.88, 30, stripe_height=0.24, angle=0.70)

    # Six repeating armored wall bays, with enough vertical negative space above
    # them for the boss arena to breathe.
    for idx, cx in enumerate(cfg["bay_centres"]):
        add_far_bay(cx, cfg["bay_width"], cfg["wall_bottom"] + 0.35, cfg["wall_tops"][idx], idx)

    # Distant overhead crane/dock rails and hanging supports, broken into segments.
    for ridx, rail_z in enumerate(cfg["upper_rails"]):
        segment_count = 5 + ridx
        for i in range(segment_count):
            cx = -HALF_PERIOD + (i + 0.5) * PERIOD / segment_count
            length = PERIOD / segment_count * (0.68 + 0.08 * ((i + ridx) % 2))
            slot = ("dark", "gunmetal", "steel")[(i + ridx) % 3]
            periodic_box("far_overhead_crane_rail", cx, 0.12 + ridx * 0.10, rail_z,
                         (length, 0.42, 0.22 + 0.05 * ridx), slot, bevel=0.022)
        for i in range(4):
            cx = -HALF_PERIOD + (i + 0.5) * PERIOD / 4.0
            periodic_box("far_overhead_hanger", cx, -0.06, rail_z - 0.44,
                         (0.18, 0.28, 0.86), "outline", bevel=0.015)

    # Sparse red alarm chain: small, hot, and clearly distant rather than bullet-like.
    lamp_idx = 0
    for z in cfg["alarm_zs"]:
        count = 5 if z < 4.8 else 4
        for i in range(count):
            x = -HALF_PERIOD + (i + 0.5) * PERIOD / count + (0.32 if lamp_idx % 2 else 0.0)
            add_alarm_lamp(x, z, hot=(i + lamp_idx) % 2 == 0, y=-0.64, scale=0.58)
        lamp_idx += 1

    # A few pixel stars/inspection sparks in the upper void, dim enough to stay architectural.
    for i in range(18):
        x = -HALF_PERIOD + PERIOD * det_hash(SEED_FAR, i)
        z = 1.65 + 4.65 * det_hash(SEED_FAR + 7, i)
        s = 0.055 + 0.035 * det_hash(SEED_FAR + 13, i)
        periodic_box("far_distant_spark", x, 0.85, z, (s, 0.04, s), "star", bevel=0.0)

    return finalize_layer("far")


# ---------------------------------------------------------------------------
# Mid layer: girders, gantries and lit bulkhead doors
# ---------------------------------------------------------------------------
def add_bulkhead_door(cx, width, half_height, variant):
    # Dense black reveal behind the door keeps the silhouette crisp.
    periodic_box("mid_door_reveal", cx, 0.12, 0.0, (width + 0.42, 0.70, half_height * 2.0 + 0.52), "outline", bevel=0.055)
    periodic_box("mid_door_body", cx, -0.20, 0.0, (width, 0.52, half_height * 2.0), "gunmetal", bevel=0.045)

    # Split armored leaves with stepped shoulders.
    leaf_w = width * 0.43
    for side in (-1.0, 1.0):
        lx = cx + side * width * 0.22
        periodic_box("mid_door_leaf", lx, -0.50, 0.0, (leaf_w, 0.16, half_height * 1.76), "dark", bevel=0.025)
        shoulder_z = half_height * (0.52 if side < 0 else 0.42)
        shoulder = [
            (lx - leaf_w * 0.42, shoulder_z - 0.52),
            (lx + leaf_w * 0.40, shoulder_z - 0.28),
            (lx + leaf_w * 0.40, shoulder_z + 0.24),
            (lx - leaf_w * 0.20, shoulder_z + 0.52),
        ]
        periodic_prism("mid_door_armor_step", shoulder, 0.12, -0.60, "steel", 0.018)

    # Bright center seam and red lock strips: readable, but narrow enough not to
    # be mistaken for enemy fire.
    periodic_box("mid_door_center_seam", cx, -0.66, 0.0, (0.095, 0.055, half_height * 1.78), "light", bevel=0.0)
    for z in (-half_height * 0.54, half_height * 0.54):
        periodic_box("mid_door_lock_light", cx, -0.72, z, (0.18, 0.055, 0.28), "enemy_hot", bevel=0.006)

    # Warning stripe lintel and threshold.
    add_hazard_stripes(cx, half_height + 0.03, width * 0.86, 7, y=-0.68, stripe_height=0.28, angle=0.66)
    add_hazard_stripes(cx, -half_height - 0.03, width * 0.86, 7, y=-0.68, stripe_height=0.28, angle=-0.66)

    # Side columns with square rivets and paired hazard lamps.
    for side in (-1.0, 1.0):
        xx = cx + side * (width * 0.5 + 0.22)
        periodic_box("mid_door_side_column", xx, -0.32, 0.0, (0.32, 0.44, half_height * 2.18), "steel", bevel=0.035)
        for z in cfg_lamp_zs():
            add_alarm_lamp(xx + side * 0.02, z, hot=(variant + (1 if z > 0 else 0)) % 2 == 0, y=-0.72, scale=0.72)


def cfg_lamp_zs():
    return MID_LAYOUT["lamp_zs"]


def add_gantry_run(z, upper=True, seed=SEED_MID):
    direction = 1.0 if upper else -1.0
    # Main segmented runway beam.
    for i in range(6):
        cx = -HALF_PERIOD + (i + 0.5) * PERIOD / 6.0
        length = PERIOD / 6.0 - 0.22
        periodic_box("mid_gantry_main", cx, -0.08, z, (length, 0.62, 0.34), "gunmetal", bevel=0.035)
        periodic_box("mid_gantry_highlight", cx, -0.45, z + direction * 0.13,
                     (length * 0.82, 0.08, 0.065), "light", bevel=0.0)

    # Repeating truss teeth and vertical hangers.
    for i in range(8):
        cx = -HALF_PERIOD + (i + 0.5) * PERIOD / 8.0
        inward = z - direction * 0.55
        periodic_box("mid_gantry_hanger", cx, -0.16, inward, (0.24, 0.46, 1.05), "dark", bevel=0.025)
        rot = 0.58 * direction * (-1.0 if i % 2 else 1.0)
        periodic_box("mid_gantry_diagonal", cx + 0.52, -0.22, inward - direction * 0.30,
                     (1.65, 0.32, 0.18), "steel", rot=(0.0, rot, 0.0), bevel=0.018)
        if i % 2 == 0:
            add_alarm_lamp(cx, z - direction * 0.30, hot=(i + seed) % 3 == 0, y=-0.70, scale=0.62)


def build_mid():
    """Closer girders, gantries and armored bulkhead doors lit by hazard lamps."""
    setup_layer_scene()
    cfg = MID_LAYOUT

    # Bulkhead doors define the mid-depth silhouettes.  They repeat exactly with
    # the 24-unit period through the shared periodic mesh helpers.
    for idx, cx in enumerate(cfg["door_centres"]):
        add_bulkhead_door(cx, cfg["door_width"], cfg["door_half_height"], idx)

    # Upper and lower gantry runs frame the combat lane without filling it.
    add_gantry_run(cfg["gantry_top"], upper=True)
    add_gantry_run(cfg["gantry_bottom"], upper=False)

    # Intermediate catwalk fragments, deliberately broken into negative space.
    for zidx, z in enumerate(cfg["catwalk_zs"]):
        for i in range(5):
            if (i + zidx) % 3 == 2:
                continue
            cx = -HALF_PERIOD + (i + 0.5) * PERIOD / 5.0
            periodic_box("mid_catwalk_fragment", cx, -0.28, z,
                         (PERIOD / 5.0 * 0.62, 0.42, 0.22), "dark", bevel=0.025)
            periodic_box("mid_catwalk_edge", cx, -0.54, z + (0.15 if z > 0 else -0.15),
                         (PERIOD / 5.0 * 0.50, 0.07, 0.055), "accent" if i % 4 == 0 else "steel", bevel=0.0)

    # Free-standing cross-braced lattice columns between the doors.
    for idx, cx in enumerate((-4.0, 4.0)):
        periodic_box("mid_lattice_column", cx, 0.04, 0.0, (0.40, 0.58, 7.20), "outline", bevel=0.035)
        for z in (-2.40, 0.0, 2.40):
            periodic_box("mid_lattice_node", cx, -0.42, z, (0.64, 0.20, 0.46), "gunmetal", bevel=0.025)
        for side in (-1.0, 1.0):
            rot = 0.56 * side * (-1.0 if idx else 1.0)
            periodic_box("mid_lattice_cross", cx + side * 0.72, -0.18, 1.30 * side,
                         (2.15, 0.30, 0.18), "steel", rot=(0.0, rot, 0.0), bevel=0.018)
            periodic_box("mid_lattice_cross", cx + side * 0.72, -0.18, -1.30 * side,
                         (2.15, 0.30, 0.18), "dark", rot=(0.0, -rot, 0.0), bevel=0.018)

    return finalize_layer("mid")


# ---------------------------------------------------------------------------
# Near layer: chunky foreground struts and cable bundles
# ---------------------------------------------------------------------------
def add_near_column(cx, top=True, idx=0):
    cfg = NEAR_LAYOUT
    sign = 1.0 if top else -1.0
    pipe_z = cfg["top_pipe_z"] if top else cfg["bottom_pipe_z"]
    inner_z = pipe_z - sign * 1.02

    # Heavy blocky frame column that stays outside the central playfield.
    periodic_box("near_frame_column", cx, -0.28, (pipe_z + inner_z) * 0.5,
                 (0.62, 0.82, abs(pipe_z - inner_z) + 0.58), "outline", bevel=0.055)
    periodic_box("near_frame_face", cx, -0.76, (pipe_z + inner_z) * 0.5,
                 (0.32, 0.16, abs(pipe_z - inner_z) * 0.72), "gunmetal", bevel=0.025)
    periodic_box("near_frame_light", cx, -0.88, inner_z - sign * 0.06,
                 (0.14, 0.06, 0.14), "hot" if idx % 2 == 0 else "enemy_hot", bevel=0.004)


def build_near():
    """Chunky close foreground struts/cables framing only the top and bottom."""
    setup_layer_scene()
    cfg = NEAR_LAYOUT

    # Massive horizontal pressure pipes, split into period-safe segments.  The
    # central 60% of the frame remains completely transparent.
    for top in (True, False):
        sign = 1.0 if top else -1.0
        pipe_z = cfg["top_pipe_z"] if top else cfg["bottom_pipe_z"]
        cable_z = cfg["top_cable_z"] if top else cfg["bottom_cable_z"]
        for i in range(5):
            cx = -HALF_PERIOD + (i + 0.5) * PERIOD / 5.0
            periodic_cylinder("near_pressure_pipe", cx, -0.34, pipe_z, 0.40 if top else 0.45,
                              PERIOD / 5.0 * 0.82, "outline", "X", 12)
            periodic_box("near_pipe_highlight", cx, -0.76, pipe_z + sign * 0.18,
                         (PERIOD / 5.0 * 0.62, 0.08, 0.07), "steel", bevel=0.0)
        for i, cx in enumerate(cfg["column_centres"]):
            add_near_column(cx, top=top, idx=i + (0 if top else 2))
            periodic_box("near_pipe_clamp", cx, -0.72, pipe_z,
                         (0.82, 0.32, 1.08), "gunmetal", bevel=0.045)
            periodic_box("near_clamp_tab", cx, -0.92, pipe_z - sign * 0.40,
                         (0.34, 0.10, 0.22), "accent" if i % 2 else "enemy", bevel=0.008)

        # Pixel-step cable catenary, built as stair-stepped rectangular segments.
        for i, x0 in enumerate((-11.5, -5.5, 0.5, 6.5)):
            x1 = x0 + 5.0
            sag = 0.48 + 0.16 * (i % 2)
            z_end = cable_z - sign * sag
            add_stepped_cable(x0, x1, cable_z, z_end, 7, 0.11, "outline", y=-0.94)
            # A second thinner steel data cable just inside the black power cable.
            add_stepped_cable(x0 + 0.45, x1 - 0.20, cable_z - sign * 0.12,
                              z_end - sign * 0.14, 6, 0.065, "dark", y=-0.98)

        # Chunky diagonal foreground struts.  They terminate before the central lane.
        for idx, cx in enumerate(cfg["strut_centres"]):
            direction = -1.0 if (idx + (0 if top else 1)) % 2 else 1.0
            z0 = pipe_z - sign * 0.42
            z1 = cable_z - sign * 0.74
            x1 = cx + direction * 1.45
            # Rotated rectangular hard-surface beam; low-res nearest upscale turns
            # its edge into large stepped pixels rather than smooth filtered blur.
            length = math.hypot(x1 - cx, z1 - z0)
            angle = math.atan2(z1 - z0, x1 - cx)
            periodic_box("near_diagonal_strut", (cx + x1) * 0.5, -0.62, (z0 + z1) * 0.5,
                         (length, 0.52, 0.34), "dark", rot=(0.0, -angle, 0.0), bevel=0.035)
            periodic_box("near_strut_heel", cx, -0.70, z0, (0.72, 0.40, 0.48), "gunmetal", bevel=0.04)

    return finalize_layer("near")


BUILDERS = {
    "far": build_far,
    "mid": build_mid,
    "near": build_near,
}


# ---------------------------------------------------------------------------
# Contact sheet and image composition
# ---------------------------------------------------------------------------
def alpha_over(dst, src):
    sa = src[..., 3:4]
    da = dst[..., 3:4]
    out_a = sa + da * (1.0 - sa)
    out_rgb = (src[..., :3] * sa + dst[..., :3] * da * (1.0 - sa)) / np.maximum(out_a, 1e-6)
    return np.concatenate([out_rgb, out_a], axis=-1)


def downsample_nearest(arr, dst_w, dst_h):
    src_h, src_w = arr.shape[:2]
    ys = (np.arange(dst_h) * src_h // dst_h).astype(np.int32)
    xs = (np.arange(dst_w) * src_w // dst_w).astype(np.int32)
    return arr[ys[:, None], xs[None, :], :]


def build_contact_sheet(rendered):
    sw, sh = SHEET["width"], SHEET["height"]
    margin = SHEET["margin"]
    gx, gy = SHEET["gap_x"], SHEET["gap_y"]
    cell_w = (sw - 2 * margin - gx) // 2
    cell_h = (sh - 2 * margin - gy) // 2

    # Transparent review-sheet backing: individual panels supply their own dark
    # checker backing, while the unused gutters remain transparent.
    sheet = np.zeros((sh, sw, 4), dtype=np.float32)

    comp = np.zeros((ART_HEIGHT, ART_WIDTH, 4), dtype=np.float32)
    comp[..., 0] = 0.010
    comp[..., 1] = 0.016
    comp[..., 2] = 0.038
    comp[..., 3] = 1.0
    for name in LAYERS:
        comp = alpha_over(comp, rendered[name])

    cb_y, cb_x = np.indices((cell_h, cell_w))
    checker = (((cb_y // 16) + (cb_x // 16)) % 2).astype(np.float32)
    bg_cell = np.zeros((cell_h, cell_w, 4), dtype=np.float32)
    bg_cell[..., 0] = 0.035 + 0.020 * checker
    bg_cell[..., 1] = 0.050 + 0.025 * checker
    bg_cell[..., 2] = 0.085 + 0.040 * checker
    bg_cell[..., 3] = 1.0

    cells = [
        (0, 1, rendered["far"], True),
        (1, 1, rendered["mid"], True),
        (0, 0, rendered["near"], True),
        (1, 0, comp, False),
    ]
    border_col = np.array([0.80, 0.24, 0.08, 1.0], dtype=np.float32)
    for col, row, img, use_checker in cells:
        x0 = margin + col * (cell_w + gx)
        y0 = margin + row * (cell_h + gy)
        thumb = downsample_nearest(img, cell_w, cell_h)
        tile = alpha_over(bg_cell, thumb) if use_checker else thumb
        sheet[y0:y0 + cell_h, x0:x0 + cell_w, :] = tile
        sheet[y0:y0 + 3, x0:x0 + cell_w, :] = border_col
        sheet[y0 + cell_h - 3:y0 + cell_h, x0:x0 + cell_w, :] = border_col
        sheet[y0:y0 + cell_h, x0:x0 + 3, :] = border_col
        sheet[y0:y0 + cell_h, x0 + cell_w - 3:x0 + cell_w, :] = border_col

    out_path = os.path.join(OUT_DIR, "contact_sheet.png")
    hs.write_png(out_path, sheet)
    print("[art_l2bossbg] wrote %s (%dx%d)" % (out_path, sw, sh), flush=True)


def main():
    t0 = time.time()
    os.makedirs(OUT_DIR, exist_ok=True)
    rendered = {}
    for layer in LAYERS:
        rendered[layer] = BUILDERS[layer]()
    build_contact_sheet(rendered)
    print("[art_l2bossbg] done in %.2fs" % (time.time() - t0), flush=True)


if __name__ == "__main__":
    main()
