"""Procedural Per-Level Typing Mode Art Kit (ART-TYP-2).

Renders ten per-level Typing Mode assets plus a contact sheet on a dark
background using shared palettes and procedural helpers from
`assets/level1/_shared/neon_style.py` and `assets/ui/typing/build_typing_ui.py`:

For each level n in 1..5:
  - l<n>_frame.png (1280x720 RGBA): thin decorative playfield rim (~28 px deep
    with soft inner glow, completely transparent centre).
      L1: Neon Synthwave (cyan/magenta grid rim, no brown/tan/rust)
      L2: Iron Lattice (cool blue-grey steel girder rim, rivets, weld sparks)
      L3: Crimson Vein (dark crimson organic vein rim, wet highlights, pulsing)
      L4: Cel Shock (thick black ink comic-panel border, halftone dots, pink/yellow)
      L5: Hive Forge (hex cell rim in bone, chrome, and green-amber glow)
  - l<n>_path.png (256x256 RGBA, tileable on both axes, max alpha 140): faint
    enemy-approach decal matching each level's visual language.
      L1: eight converging neon spokes
      L2: rectilinear girder lattice grid
      L3: branching vein lines
      L4: comic burst of speed lines inside a panel corner
      L5: hex cell outlines
  - typing_levels_contact.png: all ten assets on a dark background.

Run from the repository root (with any Python that has numpy, e.g. Blender's python):
    /opt/blender/4.5/python/bin/python3.11 assets/ui/typing/levels/build_typing_levels.py
  or:
    blender -b --factory-startup -noaudio -P assets/ui/typing/levels/build_typing_levels.py
"""
import copy
import math
import os
import sys

import numpy as np

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
TYPING_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, ".."))
SHARED_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "..", "..", "level1", "_shared"))

for _p in (SHARED_DIR, TYPING_DIR):
    if _p not in sys.path:
        sys.path.insert(0, _p)

import neon_style  # noqa: E402
import build_typing_ui as ui  # noqa: E402

OUT_DIR = os.environ.get("TYPING_LEVELS_OUT") or SCRIPT_DIR

FRAME_SIZE = (1280, 720)
PATH_SIZE = (256, 256)
RIM_DEPTH = 28.0
GLOW_KEEPOUT_START = 64.0
GLOW_KEEPOUT_END = 96.0
MAX_PATH_ALPHA = 140
MAX_PATH_ALPHA_F = 136.0 / 255.0

CONTACT_SHEET_NAME = "typing_levels_contact"

ASSETS = {
    "l1_frame": FRAME_SIZE,
    "l1_path": PATH_SIZE,
    "l2_frame": FRAME_SIZE,
    "l2_path": PATH_SIZE,
    "l3_frame": FRAME_SIZE,
    "l3_path": PATH_SIZE,
    "l4_frame": FRAME_SIZE,
    "l4_path": PATH_SIZE,
    "l5_frame": FRAME_SIZE,
    "l5_path": PATH_SIZE,
}

STYLE = copy.deepcopy(neon_style.STYLE)
STYLE["typing_levels"] = {
    "rim_depth": RIM_DEPTH,
    "glow_keepout": (GLOW_KEEPOUT_START, GLOW_KEEPOUT_END),
    "max_path_alpha": MAX_PATH_ALPHA,
    "l1": {
        "name": "L1 NEON SYNTHWAVE",
        "void": STYLE["palette"]["void"][:3],
        "hull": STYLE["palette"]["hull"][:3],
        "hull_glow": STYLE["palette"]["hull_glow"][:3],
        "cyan": STYLE["palette"]["cyan"][:3],
        "magenta": STYLE["palette"]["magenta"][:3],
        "violet": STYLE["palette"]["violet"][:3],
        "white": STYLE["palette"]["white"][:3],
        "grid_pitch": 32.0,
        "spoke_count": 8,
    },
    "l2": {
        "name": "L2 IRON LATTICE",
        "outline": (0.025, 0.035, 0.055),
        "steel_dark": (0.10, 0.15, 0.20),
        "gunmetal": (0.18, 0.24, 0.30),
        "steel": (0.34, 0.42, 0.50),
        "steel_light": (0.62, 0.72, 0.80),
        "spark_warm": (1.00, 0.48, 0.12),
        "spark_hot": (1.00, 0.88, 0.42),
        "spark_white": (1.00, 1.00, 1.00),
        "rivet_pitch": 24.0,
        "truss_pitch": 48.0,
    },
    "l3": {
        "name": "L3 CRIMSON VEIN",
        "gullet_dark": (0.04, 0.005, 0.012),
        "vein_dark": (0.11, 0.012, 0.038),
        "vein_purple": (0.24, 0.025, 0.11),
        "crimson_deep": (0.28, 0.018, 0.036),
        "crimson_mid": (0.64, 0.055, 0.088),
        "crimson_bright": (0.94, 0.16, 0.21),
        "wet_spec": (1.00, 0.78, 0.82),
    },
    "l4": {
        "name": "L4 CEL SHOCK",
        "ink": (0.047, 0.039, 0.086),
        "hot_pink": (1.00, 0.165, 0.541),
        "hot_pink_deep": (0.769, 0.063, 0.408),
        "sunny_yellow": (1.00, 0.878, 0.180),
        "cyan": (0.086, 0.886, 1.00),
        "white": (1.00, 1.00, 1.00),
        "halftone_pitch": 9.0,
    },
    "l5": {
        "name": "L5 HIVE FORGE",
        "socket": (0.012, 0.016, 0.018),
        "bone_dark": (0.20, 0.15, 0.10),
        "bone_mid": (0.55, 0.46, 0.32),
        "bone_light": (0.82, 0.75, 0.57),
        "chrome_dark": (0.055, 0.070, 0.080),
        "chrome_mid": (0.30, 0.36, 0.38),
        "chrome_light": (0.68, 0.75, 0.76),
        "green_glow": (0.48, 1.00, 0.18),
        "amber": (1.00, 0.60, 0.055),
        "amber_hot": (1.00, 0.90, 0.28),
        "hex_cols": 4,
        "hex_rows": 7,
    },
    "contact_sheet": {
        "width": 1280,
        "row_height": 392,
        "header_height": 60,
        "footer_height": 24,
        "bg_rgba": (8, 5, 16, 255),
        "panel_rgba": (16, 12, 28, 255),
        "grid_rgba": (34, 42, 66, 255),
        "label_rgba": (220, 245, 255, 255),
        "sub_rgba": (255, 92, 196, 255),
    },
}

RENDER_CACHE = {}


# ---------------------------------------------------------------------------
# Periodic & geometric helpers
# ---------------------------------------------------------------------------

def blur_1d_wrap(arr, sigma, axis):
    """Periodic 1D Gaussian blur (exact tileable wrap on axis)."""
    if sigma <= 0.05:
        return arr.copy()
    k = ui.gaussian_kernel_1d(sigma)
    r = len(k) // 2
    pad_width = [(0, 0)] * arr.ndim
    pad_width[axis] = (r, r)
    padded = np.pad(arr, pad_width, mode="wrap")
    out = np.zeros_like(arr, dtype=np.float32)
    length = arr.shape[axis]
    for i, w in enumerate(k):
        sl = [slice(None)] * arr.ndim
        sl[axis] = slice(i, i + length)
        out += padded[tuple(sl)] * w
    return out


def gaussian_blur_wrap(arr, sigma_x, sigma_y=None):
    if sigma_y is None:
        sigma_y = sigma_x
    tmp = blur_1d_wrap(arr.astype(np.float32), sigma_x, axis=1)
    return blur_1d_wrap(tmp, sigma_y, axis=0)


def edge_distance(xx, yy, w, h):
    """Distance in pixels from the nearest playfield border."""
    return np.minimum(np.minimum(xx, w - xx), np.minimum(yy, h - yy))


def keepout_frame_center(canvas, xx, yy, w, h):
    """Fade out any faint glow well before the central 800x400 region."""
    d = edge_distance(xx, yy, w, h)
    fade = 1.0 - ui.smoothstep(GLOW_KEEPOUT_START, GLOW_KEEPOUT_END, d)
    canvas[:, :, 3] *= fade
    return canvas


def periodic_segment_dist(xx, yy, x0, y0, x1, y1, period=256.0):
    """Minimum distance to a segment on a torus of size period x period."""
    d_min = np.full_like(xx, 1e9, dtype=np.float32)
    for ox in (-period, 0.0, period):
        for oy in (-period, 0.0, period):
            d = ui.sdf_segment(xx, yy, x0 + ox, y0 + oy, x1 + ox, y1 + oy)
            d_min = np.minimum(d_min, d)
    return d_min


def periodic_hex_voronoi(xx, yy, period_x, period_y, cols, rows):
    """Exact seamless periodic Voronoi hex grid over [0, period_x) x [0, period_y).

    Returns (d_edge, d_center, cell_id) where d_edge is distance to the nearest
    hex cell boundary and d_center is distance to the cell center.
    """
    cell_w = period_x / float(cols)
    cell_h = period_y / float(rows)

    centers = []
    for c in range(-1, cols + 2):
        for r in range(-1, rows + 2):
            cx = c * cell_w
            cy = (r + (0.5 if (c % 2 == 0) else 0.0)) * cell_h
            centers.append((cx, cy, (c % cols) * 13 + (r % rows) * 7))

    d1 = np.full_like(xx, 1e9, dtype=np.float32)
    d2 = np.full_like(xx, 1e9, dtype=np.float32)
    cid = np.zeros_like(xx, dtype=np.int32)

    for cx, cy, tag in centers:
        dist = np.hypot(xx - cx, yy - cy)
        closer = dist < d1
        d2 = np.where(closer, d1, np.minimum(d2, dist))
        d1 = np.where(closer, dist, d1)
        cid = np.where(closer, tag, cid)

    d_edge = 0.5 * (d2 - d1)
    return d_edge, d1, cid


def save_frame(name, canvas_f32):
    arr_u8 = ui.to_uint8(canvas_f32)
    out_path = os.path.join(OUT_DIR, name + ".png")
    ui.write_png(out_path, arr_u8)
    RENDER_CACHE[name] = arr_u8
    print(f"typing_levels rendered {name} ({arr_u8.shape[1]}x{arr_u8.shape[0]}) -> {out_path}", flush=True)
    return arr_u8


def save_path(name, canvas_f32):
    arr_f32 = canvas_f32.copy()
    arr_f32[:, :, 3] = np.clip(arr_f32[:, :, 3], 0.0, MAX_PATH_ALPHA_F)
    arr_u8 = ui.to_uint8(arr_f32)
    arr_u8[:, :, 3] = np.minimum(arr_u8[:, :, 3], MAX_PATH_ALPHA)
    out_path = os.path.join(OUT_DIR, name + ".png")
    ui.write_png(out_path, arr_u8)
    RENDER_CACHE[name] = arr_u8
    print(
        f"typing_levels rendered {name} ({arr_u8.shape[1]}x{arr_u8.shape[0]}, max_a={int(arr_u8[:, :, 3].max())}) -> {out_path}",
        flush=True,
    )
    return arr_u8


# ---------------------------------------------------------------------------
# Level 1: Neon Synthwave (cyan & magenta grid rim; NO brown, tan or rust)
# ---------------------------------------------------------------------------

def build_l1_frame():
    w, h = FRAME_SIZE
    cfg = STYLE["typing_levels"]["l1"]
    xx, yy = ui.make_grid(w, h)
    d = edge_distance(xx, yy, w, h)
    rim = RIM_DEPTH

    canvas = ui.new_canvas(w, h)

    # Dark synthwave glass backing strictly inside the ~28 px rim
    rim_fill = ui.aa_fill(d - rim, aa=1.2)
    grad_t = np.clip(d / rim, 0.0, 1.0)
    bg_rgb = np.zeros((h, w, 3), dtype=np.float32)
    for c in range(3):
        bg_rgb[:, :, c] = cfg["void"][c] * (1.0 - grad_t) + cfg["hull"][c] * grad_t
    canvas = ui.add_layer(canvas, rim_fill * 0.88, bg_rgb, alpha_scale=1.0)

    # Diagonal color transition: cyan on top/left, magenta on bottom/right
    diag_t = ui.smoothstep(0.20, 0.80, (xx / w) * 0.55 + (yy / h) * 0.45)
    neon_rgb = np.zeros((h, w, 3), dtype=np.float32)
    core_rgb = np.zeros((h, w, 3), dtype=np.float32)
    for c in range(3):
        neon_rgb[:, :, c] = cfg["cyan"][c] * (1.0 - diag_t) + cfg["magenta"][c] * diag_t
        core_rgb[:, :, c] = neon_rgb[:, :, c] * 0.55 + cfg["white"][c] * 0.45

    # Perspective grid lines inside the rim (perpendicular ticks + mid rail)
    pitch = cfg["grid_pitch"]
    on_tb = np.minimum(yy, h - yy) <= np.minimum(xx, w - xx)
    grid_x = np.abs(((xx + pitch * 0.5) % pitch) - pitch * 0.5)
    grid_y = np.abs(((yy + pitch * 0.5) % pitch) - pitch * 0.5)
    tick_d = np.where(on_tb, grid_x, grid_y)
    grid_ticks = ui.aa_stroke(tick_d, 0.75, aa=0.9) * ui.aa_fill(d - (rim - 2.0), aa=1.0) * (1.0 - ui.aa_fill(d - 3.0, aa=1.0))
    mid_rail = ui.aa_stroke(d - (rim * 0.50), 0.75, aa=0.9)
    grid_mask = np.clip(np.maximum(grid_ticks * 0.75, mid_rail * 0.80), 0.0, 1.0)

    # Subtle violet glow behind grid lines
    canvas = ui.add_layer(canvas, np.clip(ui.gaussian_blur(grid_mask, 2.2) * 0.55, 0.0, 1.0), cfg["violet"], alpha_scale=1.0)
    canvas = ui.add_layer(canvas, grid_mask * 0.85, neon_rgb, alpha_scale=1.0)

    # Soft inner neon glow bleeding gently inward from the inner rim edge
    inner_dist = np.maximum(0.0, d - rim)
    inner_glow = np.exp(-((inner_dist / 13.5) ** 2)) * np.where(d >= rim - 2.0, 1.0, 0.35) * 0.48
    canvas = ui.add_layer(canvas, inner_glow, neon_rgb, alpha_scale=1.0)

    # Crisp inner neon rail (at d == rim) and outer edge highlight (at d == 2.0)
    inner_rail = ui.aa_stroke(d - rim, 1.35, aa=1.0)
    outer_rail = ui.aa_stroke(d - 2.0, 1.0, aa=1.0)
    rails = np.clip(np.maximum(inner_rail, outer_rail * 0.85), 0.0, 1.0)

    glow_w = np.clip(ui.gaussian_blur(rails, 5.0) * 0.65, 0.0, 1.0)
    glow_t = np.clip(ui.gaussian_blur(rails, 2.0) * 0.88, 0.0, 1.0)
    canvas = ui.add_layer(canvas, glow_w, neon_rgb, alpha_scale=1.0)
    canvas = ui.add_layer(canvas, glow_t, neon_rgb, alpha_scale=1.0)
    canvas = ui.add_layer(canvas, rails, core_rgb, alpha_scale=1.0)

    # Chamfered neon corner brackets
    bracket_mask = np.zeros((h, w), dtype=np.float32)
    corners = [
        (rim, rim, 1.0, 1.0),
        (w - rim, rim, -1.0, 1.0),
        (rim, h - rim, 1.0, -1.0),
        (w - rim, h - rim, -1.0, -1.0),
    ]
    for cx, cy, sx, sy in corners:
        d1 = ui.sdf_segment(xx, yy, cx, cy + sy * 22.0, cx + sx * 22.0, cy)
        d2 = ui.sdf_segment(xx, yy, cx - sx * 16.0, cy - sy * 16.0, cx + sx * 2.0, cy - sy * 16.0)
        d3 = ui.sdf_segment(xx, yy, cx - sx * 16.0, cy - sy * 16.0, cx - sx * 16.0, cy + sy * 2.0)
        bracket_mask = np.maximum(bracket_mask, ui.aa_fill(np.minimum(d1, np.minimum(d2, d3)) - 1.4, aa=0.9))
    canvas = ui.add_layer(canvas, np.clip(ui.gaussian_blur(bracket_mask, 3.0) * 0.75, 0.0, 1.0), neon_rgb, alpha_scale=1.0)
    canvas = ui.add_layer(canvas, bracket_mask, cfg["white"], alpha_scale=0.95)

    canvas = keepout_frame_center(canvas, xx, yy, w, h)
    return save_frame("l1_frame", canvas)


def build_l1_path():
    """256x256 tileable decal: eight converging neon spokes (cyan/magenta, max alpha <= 140)."""
    w, h = PATH_SIZE
    cfg = STYLE["typing_levels"]["l1"]
    xx, yy = ui.make_grid(w, h)
    cx, cy = w * 0.5, h * 0.5
    dx = xx - cx
    dy = yy - cy
    r = np.hypot(dx, dy)

    cyan_mask = np.zeros((h, w), dtype=np.float32)
    mag_mask = np.zeros((h, w), dtype=np.float32)

    # 8 spokes at 45-degree intervals meeting tile edges and corners seamlessly
    n_spokes = cfg["spoke_count"]
    for i in range(n_spokes):
        ang = i * (2.0 * math.pi / n_spokes)
        ux, uy = math.cos(ang), math.sin(ang)
        # Distance to line through center with direction (ux, uy)
        perp = np.abs(dx * (-uy) + dy * ux)
        proj = dx * ux + dy * uy
        in_ray = (proj >= 14.0).astype(np.float32)
        # Taper slightly thicker near edge, crisp toward center
        hw = 1.05 + 0.55 * np.clip(proj / 140.0, 0.0, 1.0)
        spoke = ui.aa_fill(perp - hw, aa=0.9) * in_ray
        # Subtle converging dash/chevron rhythm
        pulse = 0.72 + 0.28 * np.cos((proj / 32.0) * 2.0 * math.pi)
        spoke *= pulse
        if i % 2 == 0:
            cyan_mask = np.maximum(cyan_mask, spoke)
        else:
            mag_mask = np.maximum(mag_mask, spoke)

    # Central converging target ring (subtle)
    hub_ring = ui.aa_stroke(r - 14.0, 1.0, aa=0.9) * 0.85
    cyan_mask = np.maximum(cyan_mask, hub_ring)

    canvas = ui.new_canvas(w, h)
    c_glow = np.clip(gaussian_blur_wrap(cyan_mask, 3.2) * 0.45, 0.0, 1.0)
    m_glow = np.clip(gaussian_blur_wrap(mag_mask, 3.2) * 0.45, 0.0, 1.0)

    canvas = ui.add_layer(canvas, c_glow * 0.28, cfg["cyan"], alpha_scale=1.0)
    canvas = ui.add_layer(canvas, m_glow * 0.28, cfg["magenta"], alpha_scale=1.0)
    canvas = ui.add_layer(canvas, cyan_mask * 0.46, cfg["cyan"], alpha_scale=1.0)
    canvas = ui.add_layer(canvas, mag_mask * 0.46, cfg["magenta"], alpha_scale=1.0)

    # Crisp cool-white filament core
    core = np.maximum(cyan_mask, mag_mask)
    canvas = ui.add_layer(canvas, np.power(core, 2.0) * 0.24, cfg["white"], alpha_scale=1.0)

    return save_path("l1_path", canvas)


# ---------------------------------------------------------------------------
# Level 2: Iron Lattice (blue-grey steel girder rim, rivets, weld sparks)
# ---------------------------------------------------------------------------

def build_l2_frame():
    w, h = FRAME_SIZE
    cfg = STYLE["typing_levels"]["l2"]
    xx, yy = ui.make_grid(w, h)
    d = edge_distance(xx, yy, w, h)
    rim = RIM_DEPTH

    canvas = ui.new_canvas(w, h)

    # Main steel girder channel body (0..28 px from edge)
    rim_fill = ui.aa_fill(d - rim, aa=1.0)
    # Recessed dark channel interior (between outer flange 0..6 and inner flange 21..28)
    in_channel = (d > 6.0) & (d < rim - 6.0)
    # Bevel shading: lighter on top/left flanges, darker on bottom/right
    light_dir = ui.smoothstep(0.0, 1.0, 1.0 - ((xx / w) * 0.35 + (yy / h) * 0.65))
    body_rgb = np.zeros((h, w, 3), dtype=np.float32)
    for c in range(3):
        flange_col = cfg["gunmetal"][c] * (1.0 - light_dir * 0.6) + cfg["steel"][c] * (light_dir * 0.6)
        chan_col = cfg["steel_dark"][c]
        body_rgb[:, :, c] = np.where(in_channel, chan_col, flange_col)
    canvas = ui.add_layer(canvas, rim_fill * 0.96, body_rgb, alpha_scale=1.0)

    # Diagonal truss cross-braces inside the recessed girder channel
    pitch = cfg["truss_pitch"]
    on_tb = np.minimum(yy, h - yy) <= np.minimum(xx, w - xx)
    u = np.where(on_tb, xx, yy)
    v = d - 6.0  # 0..16 across channel
    u_mod = (u % pitch) / pitch  # 0..1
    # X-truss diagonal distances
    diag1 = np.abs(v - u_mod * 16.0)
    diag2 = np.abs(v - (1.0 - u_mod) * 16.0)
    truss_mask = ui.aa_fill(np.minimum(diag1, diag2) - 1.6, aa=0.9) * in_channel.astype(np.float32)
    canvas = ui.add_layer(canvas, truss_mask * 0.90, cfg["steel"], alpha_scale=1.0)
    truss_hi = ui.aa_fill(np.minimum(diag1, diag2) - 0.55, aa=0.7) * in_channel.astype(np.float32)
    canvas = ui.add_layer(canvas, truss_hi * 0.60, cfg["steel_light"], alpha_scale=1.0)

    # Metallic bevel edges on outer and inner flanges
    inner_bevel = ui.aa_stroke(d - rim, 1.4, aa=0.9)
    inner_hi = ui.aa_stroke(d - (rim - 2.2), 0.9, aa=0.8)
    outer_edge = ui.aa_stroke(d - 1.2, 1.2, aa=0.9)
    flange_seam1 = ui.aa_stroke(d - 6.0, 0.85, aa=0.8)
    flange_seam2 = ui.aa_stroke(d - (rim - 6.0), 0.85, aa=0.8)
    canvas = ui.add_layer(canvas, np.maximum(flange_seam1, flange_seam2) * 0.85, cfg["outline"], alpha_scale=1.0)
    canvas = ui.add_layer(canvas, inner_hi * 0.85, cfg["steel_light"], alpha_scale=1.0)
    canvas = ui.add_layer(canvas, np.maximum(inner_bevel, outer_edge), cfg["outline"], alpha_scale=0.95)

    # Corner gusset plates (reinforced steel squares at the 4 corners)
    gusset = np.zeros((h, w), dtype=np.float32)
    for gx, gy in [(0.0, 0.0), (w, 0.0), (0.0, h), (w, h)]:
        sd = np.maximum(np.abs(xx - gx) - 34.0, np.abs(yy - gy) - 34.0)
        gusset = np.maximum(gusset, ui.aa_fill(sd, aa=1.0))
    canvas = ui.add_layer(canvas, gusset * 0.95, cfg["steel"], alpha_scale=1.0)
    gusset_rim = ui.aa_stroke(
        np.minimum(
            np.minimum(
                np.maximum(np.abs(xx) - 34.0, np.abs(yy) - 34.0),
                np.maximum(np.abs(xx - w) - 34.0, np.abs(yy) - 34.0),
            ),
            np.minimum(
                np.maximum(np.abs(xx) - 34.0, np.abs(yy - h) - 34.0),
                np.maximum(np.abs(xx - w) - 34.0, np.abs(yy - h) - 34.0),
            ),
        ),
        1.1,
        aa=0.9,
    )
    canvas = ui.add_layer(canvas, gusset_rim * 0.9, cfg["outline"], alpha_scale=1.0)

    # Rivets evenly spaced along the flanges
    rp = cfg["rivet_pitch"]
    ru = ((u + rp * 0.5) % rp) - rp * 0.5
    rivet_d1 = np.hypot(ru, d - 3.2)
    rivet_d2 = np.hypot(ru, d - (rim - 3.0))
    rivet_d = np.minimum(rivet_d1, rivet_d2)
    rivet_ring = ui.aa_fill(rivet_d - 2.1, aa=0.7) * rim_fill
    rivet_hi = ui.aa_fill(np.hypot(ru + 0.6, np.minimum(np.abs(d - 3.2), np.abs(d - (rim - 3.0))) - 0.4) - 1.0, aa=0.7) * rim_fill
    canvas = ui.add_layer(canvas, rivet_ring * 0.9, cfg["outline"], alpha_scale=1.0)
    canvas = ui.add_layer(canvas, ui.aa_fill(rivet_d - 1.4, aa=0.7) * rim_fill, cfg["steel_light"], alpha_scale=0.9)
    canvas = ui.add_layer(canvas, rivet_hi * 0.75, cfg["spark_white"], alpha_scale=1.0)

    # Subtle cool steel inner glow
    inner_dist = np.maximum(0.0, d - rim)
    cool_glow = np.exp(-((inner_dist / 12.0) ** 2)) * np.where(d >= rim - 1.0, 1.0, 0.0) * 0.30
    canvas = ui.add_layer(canvas, cool_glow, cfg["steel_light"], alpha_scale=1.0)

    # Hot-white weld spark accents at two corner/girder joints
    spark_sites = [
        (34.0, 34.0, [0.35, 0.72, 1.12, 1.45, 0.05]),
        (w - 34.0, h - 34.0, [3.45, 3.85, 4.20, 4.62, 3.15]),
        (w * 0.68, rim, [1.25, 1.55, 1.95, 2.25]),
    ]
    spark_streaks = np.zeros((h, w), dtype=np.float32)
    spark_cores = np.zeros((h, w), dtype=np.float32)
    for sx, sy, angles in spark_sites:
        r_s = np.hypot(xx - sx, yy - sy)
        spark_cores = np.maximum(spark_cores, np.exp(-((r_s / 5.5) ** 2)))
        for idx, ang in enumerate(angles):
            length = 16.0 + (idx % 3) * 8.0
            sd = ui.sdf_segment(
                xx,
                yy,
                sx + math.cos(ang) * 3.0,
                sy + math.sin(ang) * 3.0,
                sx + math.cos(ang) * length,
                sy + math.sin(ang) * length,
            )
            spark_streaks = np.maximum(spark_streaks, ui.aa_fill(sd - 0.9, aa=0.85))

    canvas = ui.add_layer(canvas, np.clip(ui.gaussian_blur(spark_cores, 10.0) * 1.1, 0.0, 1.0), cfg["spark_warm"], alpha_scale=0.65)
    canvas = ui.add_layer(canvas, np.clip(ui.gaussian_blur(spark_streaks, 2.2) * 0.9, 0.0, 1.0), cfg["spark_warm"], alpha_scale=0.85)
    canvas = ui.add_layer(canvas, spark_streaks * 0.95, cfg["spark_hot"], alpha_scale=1.0)
    canvas = ui.add_layer(canvas, np.clip(spark_cores * 1.35, 0.0, 1.0), cfg["spark_white"], alpha_scale=1.0)

    canvas = keepout_frame_center(canvas, xx, yy, w, h)
    return save_frame("l2_frame", canvas)


def build_l2_path():
    """256x256 tileable decal: rectilinear girder lattice grid (max alpha <= 140)."""
    w, h = PATH_SIZE
    cfg = STYLE["typing_levels"]["l2"]
    xx, yy = ui.make_grid(w, h)

    # Major girder beams at 128 px pitch (x=0/128, y=0/128)
    dx_maj = np.minimum(xx % 128.0, 128.0 - (xx % 128.0))
    dy_maj = np.minimum(yy % 128.0, 128.0 - (yy % 128.0))
    maj_beam = np.maximum(ui.aa_fill(dx_maj - 4.0, aa=0.9), ui.aa_fill(dy_maj - 4.0, aa=0.9))
    maj_flange = np.maximum(
        ui.aa_stroke(dx_maj - 4.2, 0.7, aa=0.8),
        ui.aa_stroke(dy_maj - 4.2, 0.7, aa=0.8),
    )

    # Minor sub-lattice lines at 64 px pitch
    dx_min = np.minimum(xx % 64.0, 64.0 - (xx % 64.0))
    dy_min = np.minimum(yy % 64.0, 64.0 - (yy % 64.0))
    min_beam = np.maximum(ui.aa_fill(dx_min - 1.1, aa=0.8), ui.aa_fill(dy_min - 1.1, aa=0.8))

    # Rivet dots along major girders every 32 px
    rx = ((xx + 16.0) % 32.0) - 16.0
    ry = ((yy + 16.0) % 32.0) - 16.0
    rivets = np.maximum(
        ui.aa_fill(np.hypot(dx_maj, ry) - 1.6, aa=0.7),
        ui.aa_fill(np.hypot(rx, dy_maj) - 1.6, aa=0.7),
    )

    # Intersection gusset squares + faint weld pinpoints at (0,0) and (128,128)
    inter_d = np.maximum(dx_maj, dy_maj)
    gusset = ui.aa_fill(inter_d - 9.0, aa=0.9)
    spark_d = np.hypot(dx_maj, dy_maj)
    weld_dot = np.exp(-((spark_d / 3.2) ** 2))

    canvas = ui.new_canvas(w, h)
    canvas = ui.add_layer(canvas, min_beam * 0.22, cfg["steel"], alpha_scale=1.0)
    canvas = ui.add_layer(canvas, maj_beam * 0.34, cfg["steel"], alpha_scale=1.0)
    canvas = ui.add_layer(canvas, gusset * 0.36, cfg["steel_light"], alpha_scale=1.0)
    canvas = ui.add_layer(canvas, maj_flange * 0.44, cfg["steel_light"], alpha_scale=1.0)
    canvas = ui.add_layer(canvas, rivets * 0.42, cfg["steel_light"], alpha_scale=1.0)
    canvas = ui.add_layer(canvas, weld_dot * 0.45, cfg["spark_hot"], alpha_scale=1.0)

    return save_path("l2_path", canvas)


# ---------------------------------------------------------------------------
# Level 3: Crimson Vein (dark crimson organic vein rim, wet highlights, pulsing)
# ---------------------------------------------------------------------------

def build_l3_frame():
    w, h = FRAME_SIZE
    cfg = STYLE["typing_levels"]["l3"]
    xx, yy = ui.make_grid(w, h)
    d = edge_distance(xx, yy, w, h)
    rim = RIM_DEPTH

    # Organic undulating perimeter depth (frozen pulse waves along all 4 edges)
    on_tb = np.minimum(yy, h - yy) <= np.minimum(xx, w - xx)
    u = np.where(on_tb, xx, yy)
    pulse_wave = (
        3.2 * np.sin(u * 0.045)
        + 1.8 * np.sin(u * 0.115 + 1.1)
        + 1.1 * np.cos(u * 0.21)
    )
    local_rim = rim + pulse_wave
    rim_fill = ui.aa_fill(d - local_rim, aa=1.4)

    canvas = ui.new_canvas(w, h)

    # Dark fleshy arterial wall backing
    depth_t = np.clip(d / np.maximum(local_rim, 1.0), 0.0, 1.0)
    wall_rgb = np.zeros((h, w, 3), dtype=np.float32)
    for c in range(3):
        wall_rgb[:, :, c] = cfg["gullet_dark"][c] * (1.0 - depth_t) + cfg["crimson_deep"][c] * depth_t
    canvas = ui.add_layer(canvas, rim_fill * 0.94, wall_rgb, alpha_scale=1.0)

    # Two intertwined sinuous vein cords running around the rim
    cord1_center = 10.5 + 3.2 * np.sin(u * 0.055) + 1.2 * np.cos(u * 0.14)
    cord2_center = 19.5 + 3.0 * np.sin(u * 0.055 + 2.6) + 1.4 * np.sin(u * 0.12)
    # Periodic swollen pulse nodes along cord 2
    swelling = 1.0 + 0.45 * np.maximum(0.0, np.sin(u * 0.032)) ** 2
    cord1_r = 4.2
    cord2_r = 4.0 * swelling

    c1_d = np.abs(d - cord1_center)
    c2_d = np.abs(d - cord2_center)
    c1_mask = ui.aa_fill(c1_d - cord1_r, aa=1.1) * rim_fill
    c2_mask = ui.aa_fill(c2_d - cord2_r, aa=1.1) * rim_fill

    # Cylindrical shading across each vein cord (wet tubular look)
    c1_cyl = np.sqrt(np.clip(1.0 - (c1_d / (cord1_r + 1e-4)) ** 2, 0.0, 1.0))
    c2_cyl = np.sqrt(np.clip(1.0 - (c2_d / (cord2_r + 1e-4)) ** 2, 0.0, 1.0))

    c1_rgb = np.zeros((h, w, 3), dtype=np.float32)
    c2_rgb = np.zeros((h, w, 3), dtype=np.float32)
    for c in range(3):
        c1_rgb[:, :, c] = cfg["vein_dark"][c] * (1.0 - c1_cyl) + cfg["crimson_mid"][c] * c1_cyl
        c2_rgb[:, :, c] = cfg["vein_purple"][c] * (1.0 - c2_cyl) + cfg["crimson_bright"][c] * c2_cyl

    canvas = ui.add_layer(canvas, c1_mask * 0.95, c1_rgb, alpha_scale=1.0)
    canvas = ui.add_layer(canvas, c2_mask * 0.95, c2_rgb, alpha_scale=1.0)

    # Crisp wet specular highlights offset toward outer/upper side of each vein ridge
    spec1 = np.exp(-(((d - (cord1_center - 1.3)) / 1.1) ** 2)) * c1_mask * (0.55 + 0.45 * np.sin(u * 0.09) ** 2)
    spec2 = np.exp(-(((d - (cord2_center - 1.3)) / 1.05) ** 2)) * c2_mask * (0.60 + 0.40 * np.cos(u * 0.07) ** 2)
    wet_mask = np.clip(np.maximum(spec1, spec2), 0.0, 1.0)
    canvas = ui.add_layer(canvas, wet_mask * 0.72, cfg["wet_spec"], alpha_scale=1.0)

    # Soft arterial crimson inner glow pulsing inward from the rim edge
    inner_dist = np.maximum(0.0, d - local_rim)
    inner_glow = np.exp(-((inner_dist / 15.0) ** 2)) * np.where(d >= local_rim - 3.0, 1.0, 0.25) * 0.45
    canvas = ui.add_layer(canvas, inner_glow, cfg["crimson_bright"], alpha_scale=1.0)

    # Dark organic crevice outline along the inner lip
    lip = ui.aa_stroke(d - local_rim, 1.2, aa=1.0)
    canvas = ui.add_layer(canvas, lip * 0.78, cfg["gullet_dark"], alpha_scale=1.0)

    canvas = keepout_frame_center(canvas, xx, yy, w, h)
    return save_frame("l3_frame", canvas)


def build_l3_path():
    """256x256 tileable decal: branching crimson vein lines (max alpha <= 140)."""
    w, h = PATH_SIZE
    cfg = STYLE["typing_levels"]["l3"]
    xx, yy = ui.make_grid(w, h)
    period = float(w)

    # Periodic sinuous primary trunk (horizontal) + secondary vertical trunk
    # Integer frequencies over 256 px guarantee exact wrap-around continuity!
    k1 = 2.0 * math.pi / period
    trunk_h_y = 128.0 + 22.0 * np.sin(xx * k1) + 9.0 * np.sin(xx * 2.0 * k1 + 0.7)
    dy_h = np.abs(((yy - trunk_h_y + period * 0.5) % period) - period * 0.5)
    trunk_h = ui.aa_fill(dy_h - (2.4 + 0.7 * np.sin(xx * 3.0 * k1)), aa=0.95)
    spec_h = ui.aa_fill(np.abs(((yy - (trunk_h_y - 0.8) + period * 0.5) % period) - period * 0.5) - 0.65, aa=0.7)

    trunk_v_x = 128.0 + 20.0 * np.sin(yy * k1 + 1.3) + 8.0 * np.cos(yy * 2.0 * k1)
    dx_v = np.abs(((xx - trunk_v_x + period * 0.5) % period) - period * 0.5)
    trunk_v = ui.aa_fill(dx_v - (2.0 + 0.6 * np.cos(yy * 3.0 * k1)), aa=0.95)
    spec_v = ui.aa_fill(np.abs(((xx - (trunk_v_x - 0.7) + period * 0.5) % period) - period * 0.5) - 0.55, aa=0.7)

    # Organic branching capillary veins (periodic segments wrapping across 256x256)
    branch_segments = [
        (48.0, 146.0, 88.0, 198.0, 1.45),
        (88.0, 198.0, 118.0, 232.0, 1.00),
        (88.0, 198.0, 62.0, 236.0, 0.90),
        (164.0, 114.0, 206.0, 64.0, 1.45),
        (206.0, 64.0, 238.0, 28.0, 1.00),
        (206.0, 64.0, 178.0, 24.0, 0.90),
        (140.0, 48.0, 188.0, 12.0, 1.25),
        (114.0, 208.0, 56.0, 250.0, 1.25),
        (22.0, 128.0, 64.0, 74.0, 1.30),
        (64.0, 74.0, 44.0, 32.0, 0.90),
        (216.0, 136.0, 186.0, 188.0, 1.30),
        (186.0, 188.0, 224.0, 226.0, 0.90),
    ]
    branches = np.zeros((h, w), dtype=np.float32)
    for x0, y0, x1, y1, rad in branch_segments:
        d_seg = periodic_segment_dist(xx, yy, x0, y0, x1, y1, period=period)
        branches = np.maximum(branches, ui.aa_fill(d_seg - rad, aa=0.9))

    vein_body = np.clip(np.maximum(np.maximum(trunk_h, trunk_v), branches * 0.85), 0.0, 1.0)
    vein_glow = np.clip(gaussian_blur_wrap(vein_body, 3.6) * 0.50, 0.0, 1.0)
    wet_hi = np.clip(np.maximum(spec_h, spec_v), 0.0, 1.0)

    canvas = ui.new_canvas(w, h)
    canvas = ui.add_layer(canvas, vein_glow * 0.30, cfg["crimson_deep"], alpha_scale=1.0)
    canvas = ui.add_layer(canvas, vein_body * 0.46, cfg["crimson_bright"], alpha_scale=1.0)
    canvas = ui.add_layer(canvas, wet_hi * 0.30, cfg["wet_spec"], alpha_scale=1.0)

    return save_path("l3_path", canvas)


# ---------------------------------------------------------------------------
# Level 4: Cel Shock (thick black ink comic-panel border, halftone, pink/yellow)
# ---------------------------------------------------------------------------

def build_l4_frame():
    w, h = FRAME_SIZE
    cfg = STYLE["typing_levels"]["l4"]
    xx, yy = ui.make_grid(w, h)
    d = edge_distance(xx, yy, w, h)
    rim = RIM_DEPTH

    canvas = ui.new_canvas(w, h)

    # Outer thick black ink border (0..5 px) and inner thick black ink panel line (23..28 px)
    rim_fill = ui.aa_fill(d - rim, aa=0.8)

    # Energetic hot-pink & sunny-yellow graphic color-block inside the comic border
    # Alternating bold diagonal comic stripes in the border band
    stripe_phase = ((xx + yy) % 160.0) / 160.0
    is_yellow = (stripe_phase < 0.48).astype(np.float32)
    band_rgb = np.zeros((h, w, 3), dtype=np.float32)
    for c in range(3):
        band_rgb[:, :, c] = cfg["hot_pink"][c] * (1.0 - is_yellow) + cfg["sunny_yellow"][c] * is_yellow

    canvas = ui.add_layer(canvas, rim_fill * 0.98, band_rgb, alpha_scale=1.0)

    # Halftone dots inside the color band (dark ink dots) AND fading inward past the inner rim!
    pitch = cfg["halftone_pitch"]
    # Rotated 45-degree Ben-Day halftone screen
    rot_u = (xx + yy) * 0.70710678
    rot_v = (xx - yy) * 0.70710678
    du = ((rot_u % pitch) - pitch * 0.5)
    dv = ((rot_v % pitch) - pitch * 0.5)
    dot_dist = np.hypot(du, dv)

    # Dots inside rim band (near outer edge)
    band_dot_r = 2.1 * np.clip(1.0 - np.abs(d - 14.0) / 10.0, 0.0, 1.0)
    band_dots = ui.aa_fill(dot_dist - band_dot_r, aa=0.6) * ((d > 5.5) & (d < rim - 5.5)).astype(np.float32)
    canvas = ui.add_layer(canvas, band_dots * 0.80, cfg["ink"], alpha_scale=1.0)

    # Soft pop-art inner glow + fading halftone dot aura just inside the comic border (28..58 px)
    inner_dist = np.maximum(0.0, d - rim)
    aura_t = np.clip(1.0 - inner_dist / 30.0, 0.0, 1.0) * (d > rim).astype(np.float32)
    inner_glow = (aura_t ** 2) * 0.32
    canvas = ui.add_layer(canvas, inner_glow, band_rgb, alpha_scale=1.0)

    inner_dot_r = 2.6 * (aura_t ** 1.15)
    inner_dots = ui.aa_fill(dot_dist - inner_dot_r, aa=0.6) * (d > rim + 1.0).astype(np.float32) * (aura_t > 0.08).astype(np.float32)
    canvas = ui.add_layer(canvas, inner_dots * 0.72, band_rgb, alpha_scale=1.0)

    # Thick crisp black ink comic-panel outlines (outer 0..5.5 px, inner 22.5..28.5 px)
    outer_ink = ui.aa_fill(d - 5.5, aa=0.7)
    inner_ink = ui.aa_stroke(d - (rim - 2.5), 2.8, aa=0.7)
    # Crisp white pop-art highlight line just inside the outer ink edge
    white_zip = ui.aa_stroke(d - 7.5, 1.0, aa=0.7)
    canvas = ui.add_layer(canvas, white_zip * 0.85, cfg["white"], alpha_scale=1.0)
    canvas = ui.add_layer(canvas, np.maximum(outer_ink, inner_ink), cfg["ink"], alpha_scale=1.0)

    # Bold comic corner accent triangles / action flashes
    corner_mask = np.zeros((h, w), dtype=np.float32)
    corner_ink = np.zeros((h, w), dtype=np.float32)
    for cx, cy in [(0.0, 0.0), (w, 0.0), (0.0, h), (w, h)]:
        cd = np.abs(xx - cx) + np.abs(yy - cy)
        corner_mask = np.maximum(corner_mask, ui.aa_fill(cd - 44.0, aa=0.8))
        corner_ink = np.maximum(corner_ink, ui.aa_stroke(cd - 44.0, 2.4, aa=0.7))
    canvas = ui.add_layer(canvas, corner_mask * 0.98, cfg["sunny_yellow"], alpha_scale=1.0)
    canvas = ui.add_layer(canvas, corner_ink, cfg["ink"], alpha_scale=1.0)

    canvas = keepout_frame_center(canvas, xx, yy, w, h)
    return save_frame("l4_frame", canvas)


def build_l4_path():
    """256x256 tileable decal: comic burst of speed lines inside a panel corner (max alpha <= 140)."""
    w, h = PATH_SIZE
    cfg = STYLE["typing_levels"]["l4"]
    xx, yy = ui.make_grid(w, h)
    period = float(w)

    # Clean comic panel border along tile edges (tiles into a seamless comic-page grid!)
    dx_e = np.minimum(xx, period - xx)
    dy_e = np.minimum(yy, period - yy)
    edge_d = np.minimum(dx_e, dy_e)
    panel_border = ui.aa_fill(edge_d - 2.2, aa=0.7)
    panel_hi = ui.aa_stroke(edge_d - 4.2, 0.8, aa=0.7)

    # Comic burst of tapered speed lines radiating from the top-left panel corner (8, 8)
    ox, oy = 8.0, 8.0
    dx = xx - ox
    dy = yy - oy
    r = np.hypot(dx, dy)
    ang = np.arctan2(dy, dx)  # 0 .. pi/2 inside the panel

    pink_lines = np.zeros((h, w), dtype=np.float32)
    yellow_lines = np.zeros((h, w), dtype=np.float32)
    white_lines = np.zeros((h, w), dtype=np.float32)

    n_rays = 15
    for i in range(n_rays):
        t = (i + 0.5) / float(n_rays)
        ray_ang = t * (math.pi * 0.5)
        # Angular distance -> pixel perpendicular distance
        d_ang = np.abs(ang - ray_ang)
        perp = r * np.sin(np.minimum(d_ang, 1.0))
        # Start slightly away from corner, taper to a razor point at outer end
        r_start = 18.0 + (i % 3) * 14.0
        r_end = 228.0 - (i % 2) * 28.0
        along_t = np.clip((r - r_start) / (r_end - r_start), 0.0, 1.0)
        in_span = ((r >= r_start) & (r <= r_end)).astype(np.float32)
        # Sharp comic wedge profile: thicker near r_start, tapering to 0 at r_end
        half_w = (2.4 if i % 3 == 0 else 1.45) * (1.0 - along_t * 0.88)
        ray = ui.aa_fill(perp - half_w, aa=0.75) * in_span * (1.0 - panel_border)
        if i % 3 == 0:
            pink_lines = np.maximum(pink_lines, ray)
        elif i % 3 == 1:
            yellow_lines = np.maximum(yellow_lines, ray)
        else:
            white_lines = np.maximum(white_lines, ray)

    # Subtle Ben-Day halftone corner burst near (8, 8)
    pitch = 10.0
    du = ((xx % pitch) - pitch * 0.5)
    dv = ((yy % pitch) - pitch * 0.5)
    dot_r = 2.4 * np.clip(1.0 - r / 96.0, 0.0, 1.0)
    corner_dots = ui.aa_fill(np.hypot(du, dv) - dot_r, aa=0.6) * (r < 96.0).astype(np.float32) * (1.0 - panel_border)

    canvas = ui.new_canvas(w, h)
    canvas = ui.add_layer(canvas, corner_dots * 0.30, cfg["hot_pink"], alpha_scale=1.0)
    canvas = ui.add_layer(canvas, pink_lines * 0.48, cfg["hot_pink"], alpha_scale=1.0)
    canvas = ui.add_layer(canvas, yellow_lines * 0.45, cfg["sunny_yellow"], alpha_scale=1.0)
    canvas = ui.add_layer(canvas, white_lines * 0.36, cfg["white"], alpha_scale=1.0)
    canvas = ui.add_layer(canvas, panel_hi * 0.32, cfg["sunny_yellow"], alpha_scale=1.0)
    canvas = ui.add_layer(canvas, panel_border * 0.44, cfg["hot_pink_deep"], alpha_scale=1.0)

    return save_path("l4_path", canvas)


# ---------------------------------------------------------------------------
# Level 5: Hive Forge (hex cell rim in bone, chrome, and green-amber glow)
# ---------------------------------------------------------------------------

def build_l5_frame():
    w, h = FRAME_SIZE
    cfg = STYLE["typing_levels"]["l5"]
    xx, yy = ui.make_grid(w, h)
    d = edge_distance(xx, yy, w, h)
    rim = RIM_DEPTH

    canvas = ui.new_canvas(w, h)

    # Hexagonal cell lattice across the frame (evaluated cleanly in screen space)
    # Regular flat-top hex spacing: cell_w = 24, cell_h = 20.8
    hex_w, hex_h = 26.0, 22.5
    # Vectorized local-neighborhood hex Voronoi (only need 3x3 nearest grid cells!)
    col_f = np.floor(xx / hex_w).astype(np.int32)
    row_f = np.floor(yy / hex_h).astype(np.int32)
    d1 = np.full_like(xx, 1e9, dtype=np.float32)
    d2 = np.full_like(xx, 1e9, dtype=np.float32)
    cid = np.zeros_like(xx, dtype=np.int32)

    for dc in (-1, 0, 1):
        c_idx = col_f + dc
        cx = (c_idx + 0.5) * hex_w
        y_off = np.where((c_idx & 1) == 0, 0.5, 0.0)
        for dr in (-1, 0, 1):
            r_idx = row_f + dr
            cy = (r_idx + y_off) * hex_h
            dist = np.hypot(xx - cx, yy - cy)
            closer = dist < d1
            d2 = np.where(closer, d1, np.minimum(d2, dist))
            d1 = np.where(closer, dist, d1)
            cid = np.where(closer, (c_idx * 7 + r_idx * 13) & 3, cid)

    d_edge = 0.5 * (d2 - d1)

    # Rim body: bone-and-chrome exoskeleton backing
    rim_fill = ui.aa_fill(d - rim, aa=1.1)
    canvas = ui.add_layer(canvas, rim_fill * 0.95, cfg["chrome_dark"], alpha_scale=1.0)

    # Glowing green-amber bioluminescent cell sockets inside each hex
    is_amber = ((cid == 0) | (cid == 3)).astype(np.float32)
    cell_glow_rgb = np.zeros((h, w, 3), dtype=np.float32)
    for c in range(3):
        cell_glow_rgb[:, :, c] = cfg["green_glow"][c] * (1.0 - is_amber) + cfg["amber"][c] * is_amber
    socket_glow = np.exp(-((d1 / 7.5) ** 2)) * rim_fill * ui.aa_fill(2.4 - d_edge, aa=0.9)
    canvas = ui.add_layer(canvas, socket_glow * 0.85, cell_glow_rgb, alpha_scale=1.0)
    socket_hot = np.exp(-((d1 / 3.2) ** 2)) * rim_fill * ui.aa_fill(3.2 - d_edge, aa=0.8)
    canvas = ui.add_layer(canvas, socket_hot * 0.70, cfg["amber_hot"], alpha_scale=1.0)

    # Bone-ivory hex walls + chrome metallic inner bevel
    bone_wall = ui.aa_fill(d_edge - 2.6, aa=0.85) * rim_fill
    chrome_bevel = ui.aa_stroke(d_edge - 2.7, 0.8, aa=0.75) * rim_fill
    bone_hi = ui.aa_fill(d_edge - 1.1, aa=0.75) * rim_fill

    canvas = ui.add_layer(canvas, bone_wall * 0.96, cfg["bone_mid"], alpha_scale=1.0)
    canvas = ui.add_layer(canvas, bone_hi * 0.90, cfg["bone_light"], alpha_scale=1.0)
    canvas = ui.add_layer(canvas, chrome_bevel * 0.85, cfg["chrome_light"], alpha_scale=1.0)

    # Inner chrome-and-bone structural bezel along d == rim
    inner_bezel = ui.aa_stroke(d - rim, 1.9, aa=0.9)
    inner_chrome = ui.aa_stroke(d - (rim - 2.4), 1.1, aa=0.8)
    outer_frame = ui.aa_stroke(d - 1.8, 1.8, aa=0.9)
    canvas = ui.add_layer(canvas, inner_chrome * 0.95, cfg["chrome_light"], alpha_scale=1.0)
    canvas = ui.add_layer(canvas, np.maximum(inner_bezel, outer_frame), cfg["bone_dark"], alpha_scale=0.95)

    # Soft green-amber bioluminescent inner glow fading inward cleanly
    inner_dist = np.maximum(0.0, d - rim)
    glow_blend = 0.5 + 0.5 * np.sin((xx * 0.015 + yy * 0.015))
    ig_rgb = np.zeros((h, w, 3), dtype=np.float32)
    for c in range(3):
        ig_rgb[:, :, c] = cfg["green_glow"][c] * (1.0 - glow_blend) + cfg["amber"][c] * glow_blend
    inner_glow = np.exp(-((inner_dist / 14.5) ** 2)) * np.where(d >= rim - 2.0, 1.0, 0.25) * 0.44
    canvas = ui.add_layer(canvas, inner_glow, ig_rgb, alpha_scale=1.0)

    canvas = keepout_frame_center(canvas, xx, yy, w, h)
    return save_frame("l5_frame", canvas)


def build_l5_path():
    """256x256 tileable decal: hex cell outlines in bone/chrome/green-amber (max alpha <= 140)."""
    w, h = PATH_SIZE
    cfg = STYLE["typing_levels"]["l5"]
    xx, yy = ui.make_grid(w, h)

    d_edge, d_center, cid = periodic_hex_voronoi(
        xx, yy, float(w), float(h), cfg["hex_cols"], cfg["hex_rows"]
    )

    hex_outline = ui.aa_fill(d_edge - 1.5, aa=0.85)
    hex_inner_trim = ui.aa_stroke(d_edge - 3.6, 0.65, aa=0.75)

    # Subtle green-amber alternating glow on hex cell vertices/edges
    glow_mask = np.clip(gaussian_blur_wrap(hex_outline, 2.8) * 0.48, 0.0, 1.0)
    is_amber = ((cid % 3) == 0).astype(np.float32)
    glow_rgb = np.zeros((h, w, 3), dtype=np.float32)
    for c in range(3):
        glow_rgb[:, :, c] = cfg["green_glow"][c] * (1.0 - is_amber) + cfg["amber"][c] * is_amber

    # Faint central hex node pip
    pip = ui.aa_fill(d_center - 2.0, aa=0.75) * 0.55

    canvas = ui.new_canvas(w, h)
    canvas = ui.add_layer(canvas, glow_mask * 0.30, glow_rgb, alpha_scale=1.0)
    canvas = ui.add_layer(canvas, hex_inner_trim * 0.24, cfg["chrome_light"], alpha_scale=1.0)
    canvas = ui.add_layer(canvas, hex_outline * 0.48, cfg["bone_light"], alpha_scale=1.0)
    canvas = ui.add_layer(canvas, pip * 0.36, glow_rgb, alpha_scale=1.0)

    return save_path("l5_path", canvas)


# ---------------------------------------------------------------------------
# Contact Sheet (all ten assets on a dark background)
# ---------------------------------------------------------------------------

def downsample_u8(arr_u8, factor):
    """Area-average uint8 RGBA image by integer factor."""
    f32 = arr_u8.astype(np.float32) / 255.0
    ds = ui.downsample_premultiplied(f32, factor)
    return ui.to_uint8(ds)


def draw_dark_grid_box(canvas, x, y, w, h, panel_rgba, grid_rgba, step=32):
    canvas[y : y + h, x : x + w] = panel_rgba
    for gx in range(0, w, step):
        canvas[y : y + h, x + gx : x + gx + 1] = grid_rgba
    for gy in range(0, h, step):
        canvas[y + gy : y + gy + 1, x : x + w] = grid_rgba


def build_contact_sheet():
    """Render all 10 per-level Typing Mode assets on a dark background."""
    cs = STYLE["typing_levels"]["contact_sheet"]
    w = cs["width"]
    row_h = cs["row_height"]
    header_h = cs["header_height"]
    footer_h = cs["footer_height"]
    h = header_h + 5 * row_h + footer_h

    canvas = np.zeros((h, w, 4), dtype=np.uint8)
    canvas[:, :] = cs["bg_rgba"]

    ui.draw_text(
        canvas,
        24,
        18,
        "TYPING MODE PER-LEVEL ART KIT - L1..L5 FRAMES AND PATH TILES",
        cs["label_rgba"],
        scale=2,
    )

    for lvl in range(1, 6):
        key_f = f"l{lvl}_frame"
        key_p = f"l{lvl}_path"
        lcfg = STYLE["typing_levels"][f"l{lvl}"]
        y0 = header_h + (lvl - 1) * row_h

        # Row title
        ui.draw_text(canvas, 24, y0, f"{lcfg['name']}  -  {key_f.upper()} 1280X720 (0.5X)", cs["sub_rgba"], scale=1)
        ui.draw_text(canvas, 692, y0, f"{key_p.upper()} 256X256 (1X)", cs["sub_rgba"], scale=1)
        ui.draw_text(canvas, 976, y0, f"{key_p.upper()} 2X2 TILED", cs["sub_rgba"], scale=1)

        # Frame preview (half scale: 640x360) over a faint dark grid so clear centre shows
        fx, fy = 24, y0 + 16
        draw_dark_grid_box(canvas, fx, fy, 640, 360, cs["panel_rgba"], cs["grid_rgba"], step=32)
        frame_half = downsample_u8(RENDER_CACHE[key_f], 2)
        ui.alpha_blit(canvas, frame_half, fx, fy)

        # Path tile at 1x (256x256) on dark panel
        px, py = 692, y0 + 68
        canvas[py : py + 256, px : px + 256] = cs["panel_rgba"]
        ui.alpha_blit(canvas, RENDER_CACHE[key_p], px, py)

        # Path tile 2x2 tiled check (each tile 128x128) on dark panel
        tx, ty = 976, y0 + 68
        canvas[ty : ty + 256, tx : tx + 256] = cs["panel_rgba"]
        path_half = downsample_u8(RENDER_CACHE[key_p], 2)
        for ix in range(2):
            for iy in range(2):
                ui.alpha_blit(canvas, path_half, tx + ix * 128, ty + iy * 128)

    out_path = os.path.join(OUT_DIR, CONTACT_SHEET_NAME + ".png")
    ui.write_png(out_path, canvas)
    print(f"typing_levels rendered {CONTACT_SHEET_NAME} ({w}x{h}) -> {out_path}", flush=True)
    return canvas


BUILDERS = {
    "l1_frame": build_l1_frame,
    "l1_path": build_l1_path,
    "l2_frame": build_l2_frame,
    "l2_path": build_l2_path,
    "l3_frame": build_l3_frame,
    "l3_path": build_l3_path,
    "l4_frame": build_l4_frame,
    "l4_path": build_l4_path,
    "l5_frame": build_l5_frame,
    "l5_path": build_l5_path,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    for fn in BUILDERS.values():
        fn()
    build_contact_sheet()


if __name__ == "__main__":
    main()
