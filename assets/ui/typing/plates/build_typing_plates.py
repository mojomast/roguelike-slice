"""Procedural Boss-Fight Typing Phase Word Plates & Lock Slots (ART-TYP-3).

Generates all eleven typing-phase boss word plates and lock slots plus a 1x/2x
contact sheet on a dark background using pure stdlib + numpy (matching the rest
of `assets/ui/typing/` and importing the Level 1 neon palette from
`assets/level1/_shared/neon_style.py`):
  - l1_plate.png (192x56)     L1 neon glass with cyan & magenta rim (no brown/tan/rust)
  - l1_slot.png  (64x64)      L1 round neon glass lock socket, empty centre
  - l2_plate.png (192x56)     L2 riveted steel plate
  - l2_slot.png  (64x64)      L2 octagonal riveted steel socket, empty centre
  - l3_plate.png (192x56)     L3 dark crimson flesh with organic vein rim
  - l3_slot.png  (64x64)      L3 fleshy crimson socket with braided vein rim, empty centre
  - l4_plate.png (192x56)     L4 comic speech-bubble plate, thick black ink, bottom-left tail, flat colour
  - l4_slot.png  (64x64)      L4 comic round badge socket, thick black ink, flat colour, empty centre
  - l5_plate.png (192x56)     L5 chrome and bone hex plate with green-amber glow
  - l5_slot.png  (64x64)      L5 chrome and bone hex socket with green-amber glow, empty centre
  - plate_cleared.png (192x56) shared dimmed, cracked, mostly transparent cleared plate
  - typing_plates_contact.png all eleven assets on dark background at 1x and 2x

Run from the repository root (with any Python that has numpy, e.g. Blender's python):
    /opt/blender/4.5/python/bin/python3.11 assets/ui/typing/plates/build_typing_plates.py
  or:
    blender -b --factory-startup -noaudio -P assets/ui/typing/plates/build_typing_plates.py
"""
import copy
import math
import os
import struct
import sys
import zlib

import numpy as np

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
SHARED_DIR = os.path.abspath(
    os.path.join(SCRIPT_DIR, "..", "..", "..", "level1", "_shared")
)
if SHARED_DIR not in sys.path:
    sys.path.insert(0, SHARED_DIR)
import neon_style  # noqa: E402

OUT_DIR = os.environ.get("TYPING_PLATES_OUT") or SCRIPT_DIR

PLATE_SIZE = (192, 56)
SLOT_SIZE = (64, 64)
SLICE_MARGIN = 14

ASSETS = {
    "l1_plate": PLATE_SIZE,
    "l1_slot": SLOT_SIZE,
    "l2_plate": PLATE_SIZE,
    "l2_slot": SLOT_SIZE,
    "l3_plate": PLATE_SIZE,
    "l3_slot": SLOT_SIZE,
    "l4_plate": PLATE_SIZE,
    "l4_slot": SLOT_SIZE,
    "l5_plate": PLATE_SIZE,
    "l5_slot": SLOT_SIZE,
    "plate_cleared": PLATE_SIZE,
}

CONTACT_SHEET_NAME = "typing_plates_contact"

STYLE = copy.deepcopy(neon_style.STYLE)
STYLE["plates"] = {
    "supersample": 2,
    "slice_margin": SLICE_MARGIN,
    "l1": {
        "void": STYLE["palette"]["void"][:3],
        "hull": STYLE["palette"]["hull"][:3],
        "glass_top": (0.045, 0.024, 0.115),
        "glass_bot": (0.014, 0.008, 0.046),
        "cyan": STYLE["palette"]["cyan"][:3],
        "magenta": STYLE["palette"]["magenta"][:3],
        "violet": STYLE["palette"]["violet"][:3],
        "white_cool": STYLE["palette"]["white"][:3],
        "glass_alpha_top": 0.89,
        "glass_alpha_bot": 0.94,
        "inset": 3.5,
        "corner_radius": 9.0,
        "rim_width": 2.0,
        "glow_inner_sigma": 1.8,
        "glow_outer_sigma": 3.8,
        "scanline_amp": 0.04,
    },
    "l2": {
        "outline": (0.030, 0.042, 0.064),
        "steel_dark": (0.105, 0.145, 0.195),
        "panel_top": (0.085, 0.115, 0.155),
        "panel_bot": (0.050, 0.070, 0.098),
        "gunmetal": (0.20, 0.26, 0.33),
        "steel": (0.38, 0.46, 0.55),
        "steel_light": (0.68, 0.77, 0.85),
        "steel_hi": (0.86, 0.92, 0.96),
        "rivet_dark": (0.08, 0.11, 0.15),
        "warm_led": (1.00, 0.52, 0.12),
        "inset": 2.5,
        "chamfer": 8.0,
        "rim_thickness": 6.5,
        "panel_alpha": 0.97,
    },
    "l3": {
        "gullet_dark": (0.075, 0.012, 0.024),
        "flesh_panel_top": (0.135, 0.020, 0.038),
        "flesh_panel_bot": (0.065, 0.010, 0.022),
        "crimson_deep": (0.28, 0.022, 0.042),
        "crimson_mid": (0.58, 0.055, 0.085),
        "crimson_bright": (0.90, 0.16, 0.21),
        "vein_dark": (0.12, 0.014, 0.045),
        "vein_purple": (0.34, 0.040, 0.16),
        "wet_spec": (1.00, 0.72, 0.76),
        "inset": 3.0,
        "corner_radius": 11.0,
        "rim_thickness": 7.5,
        "panel_alpha": 0.96,
    },
    "l4": {
        "ink": (0.047, 0.039, 0.086),
        "panel_fill": (0.098, 0.074, 0.180),
        "panel_shade": (0.072, 0.052, 0.138),
        "rim_yellow": (1.00, 0.878, 0.180),
        "rim_cyan": (0.086, 0.886, 1.00),
        "rim_pink": (1.00, 0.165, 0.541),
        "cream_hi": (1.00, 0.976, 0.839),
        "outer_ink_w": 3.4,
        "inner_ink_w": 2.0,
        "rim_band_w": 4.2,
        "corner_radius": 10.5,
    },
    "l5": {
        "socket_dark": (0.048, 0.064, 0.068),
        "socket_deep": (0.026, 0.036, 0.040),
        "chrome_dark": (0.090, 0.115, 0.128),
        "chrome_mid": (0.34, 0.40, 0.43),
        "chrome_light": (0.72, 0.80, 0.82),
        "chrome_hi": (0.92, 0.97, 0.98),
        "bone_dark": (0.28, 0.22, 0.15),
        "bone_mid": (0.60, 0.52, 0.37),
        "bone_light": (0.86, 0.80, 0.62),
        "green_glow": (0.45, 1.00, 0.20),
        "amber_glow": (1.00, 0.64, 0.08),
        "amber_hot": (1.00, 0.92, 0.36),
        "inset": 3.0,
        "chamfer": 12.5,
        "panel_alpha": 0.96,
    },
    "cleared": {
        "fill_top": (0.16, 0.19, 0.24),
        "fill_bot": (0.09, 0.11, 0.15),
        "rim_dim": (0.40, 0.46, 0.54),
        "crack_dark": (0.05, 0.06, 0.09),
        "crack_edge": (0.62, 0.70, 0.78),
        "fill_alpha": 0.24,
        "rim_alpha": 0.46,
        "inset": 3.5,
        "corner_radius": 9.0,
    },
    "contact_sheet": {
        "width": 1024,
        "height": 1040,
        "bg_rgba": (10, 8, 20, 255),
        "panel_rgba": (18, 15, 32, 255),
        "checker_a": (24, 20, 40, 255),
        "checker_b": (34, 30, 52, 255),
        "border_rgba": (70, 90, 125, 255),
        "label_rgba": (225, 240, 255, 255),
        "sub_rgba": (130, 225, 255, 255),
        "accent_rgba": (255, 110, 200, 255),
    },
}

RENDER_CACHE = {}


# ---------------------------------------------------------------------------
# Pure-stdlib + numpy 8-bit RGBA PNG writer
# ---------------------------------------------------------------------------

def _png_chunk(tag, body):
    crc = zlib.crc32(tag + body) & 0xFFFFFFFF
    return struct.pack(">I", len(body)) + tag + body + struct.pack(">I", crc)


def write_png(path, arr):
    """Write an (H, W, 4) uint8 numpy array to an 8-bit RGBA PNG."""
    h, w, c = arr.shape
    assert c == 4 and arr.dtype == np.uint8
    raw = bytearray()
    for y in range(h):
        raw.append(0)
        raw.extend(arr[y].tobytes())
    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    data = b"\x89PNG\r\n\x1a\n"
    data += _png_chunk(b"IHDR", ihdr)
    data += _png_chunk(b"IDAT", zlib.compress(bytes(raw), level=6))
    data += _png_chunk(b"IEND", b"")
    os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
    with open(path, "wb") as f:
        f.write(data)


# ---------------------------------------------------------------------------
# Vectorized numpy image & SDF helpers
# ---------------------------------------------------------------------------

def make_grid(w, h):
    xs = np.arange(w, dtype=np.float32) + 0.5
    ys = np.arange(h, dtype=np.float32) + 0.5
    return np.meshgrid(xs, ys)


def smoothstep(edge0, edge1, x):
    t = np.clip((x - edge0) / (edge1 - edge0 + 1e-8), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def aa_fill(sdf, aa=1.0):
    return np.clip(0.5 - sdf / aa, 0.0, 1.0)


def aa_stroke(sdf, half_width, aa=1.0):
    return aa_fill(np.abs(sdf) - half_width, aa=aa)


def gaussian_kernel_1d(sigma):
    if sigma <= 0.05:
        return np.array([1.0], dtype=np.float32)
    radius = max(1, int(math.ceil(sigma * 3.0)))
    xs = np.arange(-radius, radius + 1, dtype=np.float32)
    k = np.exp(-0.5 * (xs / sigma) ** 2)
    return (k / k.sum()).astype(np.float32)


def blur_1d(arr, sigma, axis):
    if sigma <= 0.05:
        return arr.copy()
    k = gaussian_kernel_1d(sigma)
    r = len(k) // 2
    pad_width = [(0, 0)] * arr.ndim
    pad_width[axis] = (r, r)
    padded = np.pad(arr, pad_width, mode="constant", constant_values=0.0)
    out = np.zeros_like(arr, dtype=np.float32)
    length = arr.shape[axis]
    for i, w in enumerate(k):
        sl = [slice(None)] * arr.ndim
        sl[axis] = slice(i, i + length)
        out += padded[tuple(sl)] * w
    return out


def gaussian_blur(arr, sigma_x, sigma_y=None):
    if sigma_y is None:
        sigma_y = sigma_x
    tmp = blur_1d(arr.astype(np.float32), sigma_x, axis=1)
    return blur_1d(tmp, sigma_y, axis=0)


def sdf_rounded_box(xx, yy, cx, cy, half_w, half_h, radius):
    dx = np.abs(xx - cx) - (half_w - radius)
    dy = np.abs(yy - cy) - (half_h - radius)
    outside = np.hypot(np.maximum(dx, 0.0), np.maximum(dy, 0.0))
    inside = np.minimum(np.maximum(dx, dy), 0.0)
    return outside + inside - radius


def sdf_chamfered_box(xx, yy, cx, cy, half_w, half_h, chamfer):
    """Exact-ish SDF for an octagonally chamfered rectangle."""
    ax = np.abs(xx - cx)
    ay = np.abs(yy - cy)
    d_box = np.maximum(ax - half_w, ay - half_h)
    d_diag = ((ax + ay) - (half_w + half_h - chamfer)) / math.sqrt(2.0)
    return np.maximum(d_box, d_diag)


def sdf_elongated_hex(xx, yy, cx, cy, half_w, half_h, tip_len):
    """Pointed-left/right elongated hexagon SDF (negative inside)."""
    verts = [
        (cx - half_w + tip_len, cy - half_h),
        (cx + half_w - tip_len, cy - half_h),
        (cx + half_w, cy),
        (cx + half_w - tip_len, cy + half_h),
        (cx - half_w + tip_len, cy + half_h),
        (cx - half_w, cy),
    ]
    return sdf_polygon(xx, yy, verts)


def sdf_circle(xx, yy, cx, cy, r):
    return np.hypot(xx - cx, yy - cy) - r


def sdf_segment(xx, yy, x0, y0, x1, y1):
    px = xx - x0
    py = yy - y0
    bx = x1 - x0
    by = y1 - y0
    denom = bx * bx + by * by + 1e-8
    t = np.clip((px * bx + py * by) / denom, 0.0, 1.0)
    return np.hypot(px - bx * t, py - by * t)


def sdf_polyline(xx, yy, pts):
    d = np.full_like(xx, 1e9, dtype=np.float32)
    for i in range(len(pts) - 1):
        d = np.minimum(d, sdf_segment(xx, yy, pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1]))
    return d


def sdf_regular_polygon(xx, yy, cx, cy, radius, n_sides, angle_offset=0.0):
    px = xx - cx
    py = yy - cy
    d = np.full_like(xx, -1e9, dtype=np.float32)
    apothem = radius * math.cos(math.pi / n_sides)
    for i in range(n_sides):
        ang = angle_offset + i * (2.0 * math.pi / n_sides)
        nx = math.cos(ang)
        ny = math.sin(ang)
        d = np.maximum(d, px * nx + py * ny - apothem)
    return d


def sdf_polygon(xx, yy, verts):
    n = len(verts)
    min_d2 = np.full_like(xx, 1e12, dtype=np.float32)
    inside = np.zeros(xx.shape, dtype=bool)
    for i in range(n):
        x0, y0 = verts[i]
        x1, y1 = verts[(i + 1) % n]
        ex, ey = x1 - x0, y1 - y0
        px, py = xx - x0, yy - y0
        t = np.clip((px * ex + py * ey) / (ex * ex + ey * ey + 1e-8), 0.0, 1.0)
        dx = px - ex * t
        dy = py - ey * t
        min_d2 = np.minimum(min_d2, dx * dx + dy * dy)
        cond = ((y0 > yy) != (y1 > yy)) & (
            xx < (x1 - x0) * (yy - y0) / ((y1 - y0) + 1e-12) + x0
        )
        inside ^= cond
    dist = np.sqrt(min_d2)
    return np.where(inside, -dist, dist)


def new_canvas(w, h):
    return np.zeros((h, w, 4), dtype=np.float32)


def composite_over(dst, src):
    sa = src[:, :, 3:4]
    da = dst[:, :, 3:4]
    out_a = sa + da * (1.0 - sa)
    num = src[:, :, :3] * sa + dst[:, :, :3] * da * (1.0 - sa)
    out_rgb = np.where(out_a > 1e-6, num / np.maximum(out_a, 1e-6), 0.0)
    return np.concatenate([np.clip(out_rgb, 0.0, 1.0), np.clip(out_a, 0.0, 1.0)], axis=2)


def add_layer(dst, mask, rgb, alpha_scale=1.0):
    h, w = mask.shape
    src = np.zeros((h, w, 4), dtype=np.float32)
    if np.ndim(rgb) == 1:
        src[:, :, 0] = rgb[0]
        src[:, :, 1] = rgb[1]
        src[:, :, 2] = rgb[2]
    else:
        src[:, :, :3] = rgb
    src[:, :, 3] = np.clip(mask * alpha_scale, 0.0, 1.0)
    return composite_over(dst, src)


def lerp_rgb(c0, c1, t):
    t3 = np.clip(t, 0.0, 1.0)[:, :, None]
    a = np.array(c0, dtype=np.float32)[None, None, :]
    b = np.array(c1, dtype=np.float32)[None, None, :]
    return a * (1.0 - t3) + b * t3


def downsample_premultiplied(arr, factor):
    if factor == 1:
        return arr
    h, w, _ = arr.shape
    nh, nw = h // factor, w // factor
    rgb = arr[:, :, :3] * arr[:, :, 3:4]
    a = arr[:, :, 3:4]
    rgb_ds = rgb.reshape(nh, factor, nw, factor, 3).mean(axis=(1, 3))
    a_ds = a.reshape(nh, factor, nw, factor, 1).mean(axis=(1, 3))
    out_rgb = np.where(a_ds > 1e-6, rgb_ds / np.maximum(a_ds, 1e-6), 0.0)
    return np.concatenate([np.clip(out_rgb, 0.0, 1.0), np.clip(a_ds, 0.0, 1.0)], axis=2)


def to_uint8(arr):
    return np.round(np.clip(arr, 0.0, 1.0) * 255.0).astype(np.uint8)


def save_asset(name, arr_f32):
    arr_u8 = to_uint8(arr_f32)
    out_path = os.path.join(OUT_DIR, name + ".png")
    write_png(out_path, arr_u8)
    RENDER_CACHE[name] = arr_u8
    print(f"typing_plates rendered {name} ({arr_u8.shape[1]}x{arr_u8.shape[0]}) -> {out_path}", flush=True)
    return arr_u8


def draw_rivet(canvas, xx, yy, rx, ry, r, cfg):
    """Draw a beveled metallic rivet with upper-left highlight and lower-right shadow."""
    d = sdf_circle(xx, yy, rx, ry, r)
    # Recessed ring shadow
    ring = aa_fill(d - 0.85, aa=0.7) * (1.0 - aa_fill(d + 0.1, aa=0.6))
    canvas = add_layer(canvas, ring * 0.9, cfg["rivet_dark"])
    # Dome shading from upper-left key light
    dome = aa_fill(d, aa=0.7)
    nx = (xx - rx) / max(r, 1e-5)
    ny = (yy - ry) / max(r, 1e-5)
    light = np.clip(0.52 - 0.38 * nx - 0.42 * ny, 0.0, 1.0)
    rgb = lerp_rgb(cfg["steel_dark"], cfg["steel_hi"], light)
    canvas = add_layer(canvas, dome, rgb)
    # Specular glint
    glint = aa_fill(sdf_circle(xx, yy, rx - r * 0.30, ry - r * 0.32, r * 0.32), aa=0.6)
    canvas = add_layer(canvas, glint * 0.85, cfg["steel_hi"])
    return canvas


# ---------------------------------------------------------------------------
# L1: Neon Glass (cyan & magenta rim, NO brown/tan/rust)
# ---------------------------------------------------------------------------

def build_l1_plate():
    w, h = ASSETS["l1_plate"]
    ss = STYLE["plates"]["supersample"]
    cfg = STYLE["plates"]["l1"]
    sw, sh = w * ss, h * ss
    xx, yy = make_grid(sw, sh)
    xx /= ss
    yy /= ss

    inset = cfg["inset"]
    sdf = sdf_rounded_box(xx, yy, w * 0.5, h * 0.5, w * 0.5 - inset, h * 0.5 - inset, cfg["corner_radius"])
    canvas = new_canvas(sw, sh)

    # Near-opaque dark neon-indigo glass interior (horizontally uniform for 9-slice)
    interior = aa_fill(sdf, aa=0.75)
    v_t = np.clip((yy - inset) / (h - 2.0 * inset), 0.0, 1.0)
    glass_rgb = lerp_rgb(cfg["glass_top"], cfg["glass_bot"], v_t)
    scan = 1.0 + cfg["scanline_amp"] * np.sin(yy * math.pi * 1.5)
    glass_rgb = np.clip(glass_rgb * scan[:, :, None], 0.0, 1.0)
    glass_a = (cfg["glass_alpha_top"] * (1.0 - v_t) + cfg["glass_alpha_bot"] * v_t) * interior
    canvas = add_layer(canvas, glass_a, glass_rgb)

    # Subtle top cyan glass sheen and bottom magenta bounce (uniform horizontally)
    top_sheen = np.exp(-((yy - (inset + 4.2)) / 2.4) ** 2) * interior * 0.18
    bot_bounce = np.exp(-((yy - (h - inset - 4.2)) / 2.6) ** 2) * interior * 0.14
    canvas = add_layer(canvas, top_sheen, cfg["cyan"])
    canvas = add_layer(canvas, bot_bounce, cfg["magenta"])

    # Inner recessed frame hairline inside the 14px margins
    inner_sdf = sdf_rounded_box(xx, yy, w * 0.5, h * 0.5, w * 0.5 - 8.0, h * 0.5 - 8.0, 4.5)
    inner_line = aa_stroke(inner_sdf, 0.55, aa=0.7) * interior
    rim_blend = smoothstep(0.28, 0.72, v_t)
    rim_rgb = lerp_rgb(cfg["cyan"], cfg["magenta"], rim_blend)
    core_rgb = lerp_rgb(rim_rgb, cfg["white_cool"], np.full_like(v_t, 0.45))
    canvas = add_layer(canvas, inner_line * 0.40, rim_rgb)

    # Glowing cyan-to-magenta neon rim
    rim_mask = aa_stroke(sdf, cfg["rim_width"] * 0.5, aa=0.75)
    glow_wide = np.clip(gaussian_blur(rim_mask, cfg["glow_outer_sigma"] * ss) * 0.65, 0.0, 1.0)
    glow_tight = np.clip(gaussian_blur(rim_mask, cfg["glow_inner_sigma"] * ss) * 0.85, 0.0, 1.0)
    canvas = add_layer(canvas, glow_wide, rim_rgb)
    canvas = add_layer(canvas, glow_tight, rim_rgb)
    canvas = add_layer(canvas, rim_mask, core_rgb)

    # Crisp corner L-brackets strictly inside the 14px corner margins
    margin = SLICE_MARGIN
    tick_mask = np.zeros_like(xx)
    brackets = [
        (7.5, 7.5, 13.0, 7.5), (7.5, 7.5, 7.5, 13.0),
        (w - 7.5, 7.5, w - 13.0, 7.5), (w - 7.5, 7.5, w - 7.5, 13.0),
        (7.5, h - 7.5, 13.0, h - 7.5), (7.5, h - 7.5, 7.5, h - 13.0),
        (w - 7.5, h - 7.5, w - 13.0, h - 7.5), (w - 7.5, h - 7.5, w - 7.5, h - 13.0),
    ]
    for x0, y0, x1, y1 in brackets:
        tick_mask = np.maximum(tick_mask, aa_fill(sdf_segment(xx, yy, x0, y0, x1, y1) - 0.75, aa=0.6))
    in_corner = ((xx < margin) | (xx > w - margin)) & ((yy < margin) | (yy > h - margin))
    canvas = add_layer(canvas, tick_mask * in_corner * 0.82, core_rgb)

    return save_asset("l1_plate", downsample_premultiplied(canvas, ss))


def build_l1_slot():
    w, h = ASSETS["l1_slot"]
    ss = STYLE["plates"]["supersample"]
    cfg = STYLE["plates"]["l1"]
    sw, sh = w * ss, h * ss
    xx, yy = make_grid(sw, sh)
    xx /= ss
    yy /= ss
    cx, cy = w * 0.5, h * 0.5

    d_outer = sdf_circle(xx, yy, cx, cy, 25.5)
    d_inner = sdf_circle(xx, yy, cx, cy, 16.5)
    ring_sdf = np.maximum(d_outer, -d_inner)

    canvas = new_canvas(sw, sh)
    v_t = np.clip((yy - 6.0) / (h - 12.0), 0.0, 1.0)
    rim_blend = smoothstep(0.25, 0.75, v_t)
    rim_rgb = lerp_rgb(cfg["cyan"], cfg["magenta"], rim_blend)
    core_rgb = lerp_rgb(rim_rgb, cfg["white_cool"], np.full_like(v_t, 0.45))

    # Translucent dark neon glass collar (empty centre!)
    collar = aa_fill(ring_sdf, aa=0.75)
    glass_rgb = lerp_rgb(cfg["glass_top"], cfg["glass_bot"], v_t)
    canvas = add_layer(canvas, collar * 0.82, glass_rgb)

    # Outer and inner neon rims with glow
    outer_stroke = aa_stroke(d_outer, 1.15, aa=0.75)
    inner_stroke = aa_stroke(d_inner, 0.85, aa=0.75)
    combined_rim = np.maximum(outer_stroke, inner_stroke * 0.85)
    glow_w = np.clip(gaussian_blur(combined_rim, 3.0 * ss) * 0.65, 0.0, 1.0)
    glow_t = np.clip(gaussian_blur(combined_rim, 1.4 * ss) * 0.85, 0.0, 1.0)
    # Keep very centre strictly transparent
    center_cut = smoothstep(11.0, 14.5, np.hypot(xx - cx, yy - cy))
    canvas = add_layer(canvas, glow_w * center_cut, rim_rgb)
    canvas = add_layer(canvas, glow_t * center_cut, rim_rgb)
    canvas = add_layer(canvas, outer_stroke, core_rgb)
    canvas = add_layer(canvas, inner_stroke * 0.88, core_rgb)

    # 4 cardinal alignment ticks on the collar
    ticks = np.zeros_like(xx)
    for ang in (0.0, math.pi * 0.5, math.pi, math.pi * 1.5):
        x0, y0 = cx + math.cos(ang) * 18.0, cy + math.sin(ang) * 18.0
        x1, y1 = cx + math.cos(ang) * 24.0, cy + math.sin(ang) * 24.0
        ticks = np.maximum(ticks, aa_fill(sdf_segment(xx, yy, x0, y0, x1, y1) - 0.85, aa=0.6))
    canvas = add_layer(canvas, ticks * 0.90, core_rgb)

    return save_asset("l1_slot", downsample_premultiplied(canvas, ss))


# ---------------------------------------------------------------------------
# L2: Riveted Steel Plate
# ---------------------------------------------------------------------------

def build_l2_plate():
    w, h = ASSETS["l2_plate"]
    ss = STYLE["plates"]["supersample"]
    cfg = STYLE["plates"]["l2"]
    sw, sh = w * ss, h * ss
    xx, yy = make_grid(sw, sh)
    xx /= ss
    yy /= ss

    inset = cfg["inset"]
    outer_sdf = sdf_chamfered_box(xx, yy, w * 0.5, h * 0.5, w * 0.5 - inset, h * 0.5 - inset, cfg["chamfer"])
    inner_sdf = sdf_chamfered_box(
        xx, yy, w * 0.5, h * 0.5,
        w * 0.5 - inset - cfg["rim_thickness"],
        h * 0.5 - inset - cfg["rim_thickness"],
        cfg["chamfer"] * 0.45,
    )

    canvas = new_canvas(sw, sh)

    # Dark steel outline
    outline_mask = aa_fill(outer_sdf - 1.2, aa=0.7)
    canvas = add_layer(canvas, outline_mask, cfg["outline"])

    # Outer beveled metallic steel flange
    body_mask = aa_fill(outer_sdf, aa=0.7)
    v_t = np.clip((yy - inset) / (h - 2.0 * inset), 0.0, 1.0)
    # Brushed horizontal metal micro-grain
    grain = 0.035 * np.sin(yy * 2.7) + 0.02 * np.sin(yy * 6.1)
    flange_light = np.clip(0.85 - 0.65 * v_t + grain, 0.0, 1.0)
    flange_rgb = lerp_rgb(cfg["gunmetal"], cfg["steel_light"], flange_light)
    canvas = add_layer(canvas, body_mask, flange_rgb)

    # Top-left bevel highlight & bottom-right bevel shadow on outer rim
    top_bevel = aa_fill(outer_sdf, aa=0.7) * (1.0 - aa_fill(outer_sdf + 2.2, aa=0.7))
    tl_weight = smoothstep(0.65, 0.20, v_t)
    br_weight = smoothstep(0.35, 0.80, v_t)
    canvas = add_layer(canvas, top_bevel * tl_weight * 0.85, cfg["steel_hi"])
    canvas = add_layer(canvas, top_bevel * br_weight * 0.80, cfg["outline"])

    # Recessed dark gunmetal inner text well
    well_shadow = aa_fill(inner_sdf - 1.5, aa=0.7) * (1.0 - aa_fill(inner_sdf + 0.3, aa=0.7))
    canvas = add_layer(canvas, well_shadow * 0.90, cfg["outline"])
    well_mask = aa_fill(inner_sdf, aa=0.7)
    well_v = np.clip((yy - 10.0) / (h - 20.0), 0.0, 1.0)
    well_rgb = lerp_rgb(cfg["panel_top"], cfg["panel_bot"], well_v)
    well_rgb = np.clip(well_rgb + (grain * 0.25)[:, :, None], 0.0, 1.0)
    canvas = add_layer(canvas, well_mask * cfg["panel_alpha"], well_rgb)

    # Subtle bottom lip highlight inside recessed well
    inner_lip = aa_stroke(inner_sdf + 0.5, 0.65, aa=0.7) * smoothstep(0.45, 0.85, v_t)
    canvas = add_layer(canvas, inner_lip * 0.45, cfg["steel"])

    # Seam lines in the 14px left/right margins
    for sx in (13.0, w - 13.0):
        seam = aa_fill(sdf_segment(xx, yy, sx, 4.5, sx, h - 4.5) - 0.55, aa=0.6) * body_mask * (1.0 - well_mask)
        canvas = add_layer(canvas, seam * 0.75, cfg["outline"])

    # Corner rivets strictly inside the 14px margins
    rivet_positions = [
        (8.0, 11.0), (8.0, h - 11.0),
        (w - 8.0, 11.0), (w - 8.0, h - 11.0),
        (8.0, h * 0.5), (w - 8.0, h * 0.5),
    ]
    for rx, ry in rivet_positions:
        canvas = draw_rivet(canvas, xx, yy, rx, ry, 2.15, cfg)

    return save_asset("l2_plate", downsample_premultiplied(canvas, ss))


def build_l2_slot():
    w, h = ASSETS["l2_slot"]
    ss = STYLE["plates"]["supersample"]
    cfg = STYLE["plates"]["l2"]
    sw, sh = w * ss, h * ss
    xx, yy = make_grid(sw, sh)
    xx /= ss
    yy /= ss
    cx, cy = w * 0.5, h * 0.5

    d_outer = sdf_regular_polygon(xx, yy, cx, cy, 27.0, 8, angle_offset=math.pi / 8.0)
    d_inner = sdf_circle(xx, yy, cx, cy, 15.8)
    ring_sdf = np.maximum(d_outer, -d_inner)

    canvas = new_canvas(sw, sh)
    # Dark outer outline
    canvas = add_layer(canvas, aa_fill(np.maximum(d_outer - 1.3, -(d_inner + 1.3)), aa=0.7), cfg["outline"])

    # Beveled steel collar
    collar = aa_fill(ring_sdf, aa=0.7)
    light = np.clip(0.56 - 0.30 * (xx - cx) / 26.0 - 0.36 * (yy - cy) / 26.0, 0.0, 1.0)
    steel_rgb = lerp_rgb(cfg["gunmetal"], cfg["steel_light"], light)
    canvas = add_layer(canvas, collar, steel_rgb)

    # Outer edge bevel highlight & shadow
    edge = collar * (1.0 - aa_fill(d_outer + 2.2, aa=0.7))
    tl = smoothstep(0.65, 0.25, ((xx - cx) + (yy - cy)) / 52.0 + 0.5)
    canvas = add_layer(canvas, edge * tl * 0.85, cfg["steel_hi"])
    canvas = add_layer(canvas, edge * (1.0 - tl) * 0.75, cfg["outline"])

    # Inner recessed socket lip (empty transparent centre!)
    lip = aa_stroke(d_inner - 1.0, 1.1, aa=0.7)
    canvas = add_layer(canvas, lip * 0.90, cfg["steel_dark"])
    inner_hi = aa_stroke(d_inner - 1.4, 0.6, aa=0.7) * (1.0 - tl)
    canvas = add_layer(canvas, inner_hi * 0.65, cfg["steel_light"])

    # 4 diagonal steel rivets on the collar
    for ang in (math.pi * 0.25, math.pi * 0.75, math.pi * 1.25, math.pi * 1.75):
        rx = cx + math.cos(ang) * 20.8
        ry = cy + math.sin(ang) * 20.8
        canvas = draw_rivet(canvas, xx, yy, rx, ry, 2.2, cfg)

    return save_asset("l2_slot", downsample_premultiplied(canvas, ss))


# ---------------------------------------------------------------------------
# L3: Dark Crimson Flesh with Vein Rim
# ---------------------------------------------------------------------------

def build_l3_plate():
    w, h = ASSETS["l3_plate"]
    ss = STYLE["plates"]["supersample"]
    cfg = STYLE["plates"]["l3"]
    sw, sh = w * ss, h * ss
    xx, yy = make_grid(sw, sh)
    xx /= ss
    yy /= ss

    # Subtle organic wobble along rim (smooth and periodic so 9-slice middle stays clean)
    wobble = 0.65 * np.sin(xx * 0.22) * np.cos(yy * 0.24) + 0.35 * np.sin(xx * 0.48 + yy * 0.31)
    inset = cfg["inset"]
    outer_sdf = sdf_rounded_box(xx, yy, w * 0.5, h * 0.5, w * 0.5 - inset, h * 0.5 - inset, cfg["corner_radius"]) + wobble
    inner_sdf = sdf_rounded_box(
        xx, yy, w * 0.5, h * 0.5,
        w * 0.5 - inset - cfg["rim_thickness"],
        h * 0.5 - inset - cfg["rim_thickness"],
        6.0,
    ) + wobble * 0.45

    canvas = new_canvas(sw, sh)

    # Dark fleshy outline
    canvas = add_layer(canvas, aa_fill(outer_sdf - 1.3, aa=0.8), cfg["vein_dark"])

    # Swollen dark crimson muscle rim
    body = aa_fill(outer_sdf, aa=0.8)
    v_t = np.clip((yy - inset) / (h - 2.0 * inset), 0.0, 1.0)
    # Organic muscle fiber modulation
    fiber = 0.5 + 0.5 * np.sin(xx * 0.18 + 1.4 * np.sin(yy * 0.22))
    rim_light = np.clip(0.70 - 0.48 * v_t + 0.18 * fiber, 0.0, 1.0)
    flesh_rgb = lerp_rgb(cfg["crimson_deep"], cfg["crimson_mid"], rim_light)
    canvas = add_layer(canvas, body, flesh_rgb)

    # Recessed dark gullet/crimson text interior
    well = aa_fill(inner_sdf, aa=0.8)
    tissue = 0.5 + 0.5 * np.sin(xx * 0.16) * np.cos(yy * 0.28)
    panel_rgb = lerp_rgb(cfg["flesh_panel_bot"], cfg["flesh_panel_top"], np.clip(0.65 - 0.45 * v_t + 0.15 * tissue, 0.0, 1.0))
    canvas = add_layer(canvas, well * cfg["panel_alpha"], panel_rgb)

    # Dark recessed shadow ring between flesh rim and interior well
    inner_shadow = aa_stroke(inner_sdf + 0.5, 1.4, aa=0.8) * body
    canvas = add_layer(canvas, inner_shadow * 0.85, cfg["vein_dark"])

    # Organic braided veins running along the rim
    rim_band = body * (1.0 - aa_fill(inner_sdf + 1.0, aa=0.8))
    # Two sinuous vein strands hugging the perimeter
    vein_wave1 = np.sin(xx * 0.26 + yy * 0.18) * 1.4
    vein_wave2 = np.cos(xx * 0.34 - yy * 0.24) * 1.2
    d_vein1 = np.abs((outer_sdf + 3.4) + vein_wave1)
    d_vein2 = np.abs((outer_sdf + 5.2) + vein_wave2)
    vein1_mask = aa_fill(d_vein1 - 1.15, aa=0.65) * rim_band
    vein2_mask = aa_fill(d_vein2 - 0.80, aa=0.65) * rim_band
    canvas = add_layer(canvas, vein1_mask * 0.90, cfg["vein_purple"])
    canvas = add_layer(canvas, vein2_mask * 0.78, cfg["crimson_bright"])

    # Corner branching veins inside 14px corner margins
    branch_mask = np.zeros_like(xx)
    branches = [
        [(6.0, 14.0), (10.5, 10.0), (14.5, 7.0)],
        [(6.0, h - 14.0), (10.5, h - 10.0), (14.5, h - 7.0)],
        [(w - 6.0, 14.0), (w - 10.5, 10.0), (w - 14.5, 7.0)],
        [(w - 6.0, h - 14.0), (w - 10.5, h - 10.0), (w - 14.5, h - 7.0)],
    ]
    for pts in branches:
        branch_mask = np.maximum(branch_mask, aa_fill(sdf_polyline(xx, yy, pts) - 0.95, aa=0.65))
    canvas = add_layer(canvas, branch_mask * rim_band * 0.88, cfg["crimson_bright"])

    # Wet upper-left specular glints along top rim & veins
    wet_top = aa_fill(np.abs(outer_sdf + 2.0) - 0.75, aa=0.65) * smoothstep(0.42, 0.08, v_t)
    wet_vein = aa_fill(d_vein1 - 0.35, aa=0.55) * rim_band * smoothstep(0.65, 0.15, v_t)
    canvas = add_layer(canvas, wet_top * 0.42, cfg["wet_spec"])
    canvas = add_layer(canvas, wet_vein * 0.35, cfg["wet_spec"])

    return save_asset("l3_plate", downsample_premultiplied(canvas, ss))


def build_l3_slot():
    w, h = ASSETS["l3_slot"]
    ss = STYLE["plates"]["supersample"]
    cfg = STYLE["plates"]["l3"]
    sw, sh = w * ss, h * ss
    xx, yy = make_grid(sw, sh)
    xx /= ss
    yy /= ss
    cx, cy = w * 0.5, h * 0.5

    ang = np.arctan2(yy - cy, xx - cx)
    rad = np.hypot(xx - cx, yy - cy)
    wobble = 0.75 * np.sin(ang * 5.0) + 0.40 * np.cos(ang * 9.0 + 0.8)
    d_outer = (rad - 26.0) + wobble
    d_inner = (rad - 15.5) + wobble * 0.45
    ring_sdf = np.maximum(d_outer, -d_inner)

    canvas = new_canvas(sw, sh)
    # Dark vein outline
    canvas = add_layer(canvas, aa_fill(np.maximum(d_outer - 1.4, -(d_inner + 1.3)), aa=0.8), cfg["vein_dark"])

    # Fleshy crimson muscle ring
    collar = aa_fill(ring_sdf, aa=0.8)
    light = np.clip(0.58 - 0.32 * (xx - cx) / 26.0 - 0.36 * (yy - cy) / 26.0, 0.0, 1.0)
    flesh_rgb = lerp_rgb(cfg["crimson_deep"], cfg["crimson_mid"], light)
    canvas = add_layer(canvas, collar, flesh_rgb)

    # Braided dark-purple & bright-crimson veins wrapping the socket ring
    r_vein1 = 21.2 + 2.1 * np.sin(ang * 4.0)
    r_vein2 = 20.5 + 1.9 * np.sin(ang * 4.0 + math.pi)
    v1 = aa_fill(np.abs(rad - r_vein1) - 1.35, aa=0.65) * collar
    v2 = aa_fill(np.abs(rad - r_vein2) - 0.95, aa=0.65) * collar
    canvas = add_layer(canvas, v1 * 0.90, cfg["vein_purple"])
    canvas = add_layer(canvas, v2 * 0.82, cfg["crimson_bright"])

    # Inner dark sphincter lip (empty transparent centre!)
    inner_lip = aa_stroke(d_inner - 0.8, 1.0, aa=0.75) * collar
    canvas = add_layer(canvas, inner_lip * 0.85, cfg["vein_dark"])

    # Wet glossy highlights on upper-left arc
    wet_arc = aa_fill(np.abs(rad - 23.2) - 0.95, aa=0.65) * collar
    tl_arc = smoothstep(0.25, -0.45, ((xx - cx) + (yy - cy)) / 36.0)
    canvas = add_layer(canvas, wet_arc * tl_arc * 0.50, cfg["wet_spec"])

    return save_asset("l3_slot", downsample_premultiplied(canvas, ss))


# ---------------------------------------------------------------------------
# L4: Comic Speech-Bubble Plate (thick black ink outline, bottom-left tail, flat colour)
# ---------------------------------------------------------------------------

def build_l4_plate():
    w, h = ASSETS["l4_plate"]
    ss = STYLE["plates"]["supersample"]
    cfg = STYLE["plates"]["l4"]
    sw, sh = w * ss, h * ss
    xx, yy = make_grid(sw, sh)
    xx /= ss
    yy /= ss

    # Main bubble body sits at y in [3.5, 48.0] so the bottom-left tail fits cleanly down to y=54.5
    # while keeping y in [14, 42] fully inside the dark interior text panel!
    bx_cx, bx_cy = w * 0.5, 25.8
    bx_hw, bx_hh = w * 0.5 - 4.0, 21.8
    body_sdf = sdf_rounded_box(xx, yy, bx_cx, bx_cy, bx_hw, bx_hh, cfg["corner_radius"])

    # Pointed comic speech-bubble tail at the bottom-left (kept in the left margin zone)
    tail_verts = [(15.5, 44.0), (8.5, 53.5), (27.0, 45.5)]
    tail_sdf = sdf_polygon(xx, yy, tail_verts)

    # Smooth union of bubble body and tail
    bubble_sdf = np.minimum(body_sdf, tail_sdf)

    # Inner dark text panel (keeps central 140x28 [26..166, 14..42] 100% dark & opaque)
    rim_offset = cfg["outer_ink_w"] + cfg["rim_band_w"]
    panel_sdf = sdf_rounded_box(
        xx, yy, bx_cx, bx_cy,
        bx_hw - rim_offset,
        bx_hh - rim_offset + 1.6,
        5.0,
    )

    canvas = new_canvas(sw, sh)

    # 1. Thick black ink outer silhouette
    canvas = add_layer(canvas, aa_fill(bubble_sdf, aa=0.65), cfg["ink"])

    # 2. Flat comic colour rim band (sunny yellow fill inside thick ink border, including tail!)
    rim_fill_sdf = bubble_sdf + cfg["outer_ink_w"]
    rim_fill = aa_fill(rim_fill_sdf, aa=0.65)
    canvas = add_layer(canvas, rim_fill, cfg["rim_yellow"])

    # Flat comic two-tone cel band along bottom edge of rim (hot pink flat accent strip)
    pink_band = rim_fill * (yy > 39.5).astype(np.float32)
    canvas = add_layer(canvas, pink_band, cfg["rim_pink"])

    # Flat comic specular highlight bar at top-left rim (pure cel-shaded look)
    hi_bar = aa_fill(sdf_segment(xx, yy, 14.0, 8.6, 44.0, 8.6) - 1.15, aa=0.55) * rim_fill
    canvas = add_layer(canvas, hi_bar, cfg["cream_hi"])

    # 3. Crisp black ink inner border framing the dark text panel
    inner_ink = aa_fill(panel_sdf - cfg["inner_ink_w"], aa=0.65)
    canvas = add_layer(canvas, inner_ink, cfg["ink"])

    # 4. Flat dark violet-ink text panel (opaque, very dark so white text pops)
    panel_mask = aa_fill(panel_sdf, aa=0.65)
    canvas = add_layer(canvas, panel_mask, cfg["panel_fill"])

    # Subtle flat cel shadow strip at bottom of interior panel (below y=39)
    panel_bot_shade = panel_mask * (yy > 38.5).astype(np.float32)
    canvas = add_layer(canvas, panel_bot_shade, cfg["panel_shade"])

    return save_asset("l4_plate", downsample_premultiplied(canvas, ss))


def build_l4_slot():
    w, h = ASSETS["l4_slot"]
    ss = STYLE["plates"]["supersample"]
    cfg = STYLE["plates"]["l4"]
    sw, sh = w * ss, h * ss
    xx, yy = make_grid(sw, sh)
    xx /= ss
    yy /= ss
    cx, cy = w * 0.5, h * 0.5

    d_outer = sdf_circle(xx, yy, cx, cy, 27.0)
    d_inner = sdf_circle(xx, yy, cx, cy, 15.0)
    ring_sdf = np.maximum(d_outer, -d_inner)

    canvas = new_canvas(sw, sh)
    # Thick black ink ring (outer + inner outlines)
    canvas = add_layer(canvas, aa_fill(ring_sdf, aa=0.65), cfg["ink"])

    # Flat comic yellow ring interior
    color_ring = aa_fill(np.maximum(d_outer + 3.2, -(d_inner - 2.6)), aa=0.65)
    canvas = add_layer(canvas, color_ring, cfg["rim_yellow"])

    # Flat cel cyan lower-right crescent accent
    cyan_half = color_ring * ((xx - cx) + (yy - cy) > 6.0).astype(np.float32)
    canvas = add_layer(canvas, cyan_half, cfg["rim_cyan"])

    # Crisp comic white highlight arc at upper-left
    rad = np.hypot(xx - cx, yy - cy)
    ang = np.arctan2(yy - cy, xx - cx)
    arc = (
        aa_fill(np.abs(rad - 21.5) - 1.2, aa=0.55)
        * ((ang > -2.65) & (ang < -1.75)).astype(np.float32)
        * color_ring
    )
    canvas = add_layer(canvas, arc, cfg["cream_hi"])

    return save_asset("l4_slot", downsample_premultiplied(canvas, ss))


# ---------------------------------------------------------------------------
# L5: Chrome and Bone Hex Plate with Green-Amber Glow
# ---------------------------------------------------------------------------

def build_l5_plate():
    w, h = ASSETS["l5_plate"]
    ss = STYLE["plates"]["supersample"]
    cfg = STYLE["plates"]["l5"]
    sw, sh = w * ss, h * ss
    xx, yy = make_grid(sw, sh)
    xx /= ss
    yy /= ss

    inset = cfg["inset"]
    outer_sdf = sdf_elongated_hex(xx, yy, w * 0.5, h * 0.5, w * 0.5 - inset, h * 0.5 - inset, cfg["chamfer"])
    glow_sdf = sdf_elongated_hex(xx, yy, w * 0.5, h * 0.5, w * 0.5 - inset - 4.2, h * 0.5 - inset - 4.2, cfg["chamfer"] * 0.72)
    panel_sdf = sdf_elongated_hex(xx, yy, w * 0.5, h * 0.5, w * 0.5 - inset - 7.0, h * 0.5 - inset - 6.8, cfg["chamfer"] * 0.52)

    canvas = new_canvas(sw, sh)

    # Dark chrome outline
    canvas = add_layer(canvas, aa_fill(outer_sdf - 1.1, aa=0.7), cfg["socket_deep"])

    # Layered metallic chrome outer frame
    body = aa_fill(outer_sdf, aa=0.7)
    v_t = np.clip((yy - inset) / (h - 2.0 * inset), 0.0, 1.0)
    # Sharp chrome horizon reflection gradient
    chrome_band = np.where(v_t < 0.45, 0.92 - 0.55 * (v_t / 0.45), 0.18 + 0.55 * ((v_t - 0.45) / 0.55))
    chrome_rgb = lerp_rgb(cfg["chrome_dark"], cfg["chrome_light"], chrome_band)
    canvas = add_layer(canvas, body, chrome_rgb)

    # Upper chrome specular rim
    chrome_hi = aa_stroke(outer_sdf + 1.0, 0.85, aa=0.65) * smoothstep(0.55, 0.15, v_t)
    canvas = add_layer(canvas, chrome_hi * 0.85, cfg["chrome_hi"])

    # Ivory bone ridge plates clamping the left & right hex tips (inside 14px margins)
    bone_left = sdf_polygon(xx, yy, [(3.5, 28.0), (13.0, 12.0), (17.5, 14.5), (10.5, 28.0), (17.5, 41.5), (13.0, 44.0)])
    bone_right = sdf_polygon(xx, yy, [(w - 3.5, 28.0), (w - 13.0, 12.0), (w - 17.5, 14.5), (w - 10.5, 28.0), (w - 17.5, 41.5), (w - 13.0, 44.0)])
    bone_sdf = np.minimum(bone_left, bone_right)
    bone_mask = aa_fill(bone_sdf, aa=0.7) * body
    bone_shade = np.clip(0.82 - 0.52 * v_t + 0.12 * np.sin(yy * 0.9), 0.0, 1.0)
    bone_rgb = lerp_rgb(cfg["bone_dark"], cfg["bone_light"], bone_shade)
    canvas = add_layer(canvas, aa_stroke(bone_sdf, 0.75, aa=0.6) * body * 0.85, cfg["socket_deep"])
    canvas = add_layer(canvas, bone_mask, bone_rgb)

    # Dark chrome-socket central text panel
    panel_mask = aa_fill(panel_sdf, aa=0.7)
    panel_rgb = lerp_rgb(cfg["socket_dark"], cfg["socket_deep"], v_t)
    canvas = add_layer(canvas, panel_mask * cfg["panel_alpha"], panel_rgb)

    # Green-to-amber glowing energy channel running along the hex bevel
    glow_line = aa_stroke(glow_sdf, 1.15, aa=0.7)
    h_t = np.clip(np.abs(xx - w * 0.5) / (w * 0.45), 0.0, 1.0)
    # Green glow along top/center transitioning to warm amber toward the flanks & bottom
    ga_t = np.clip(0.55 * v_t + 0.45 * h_t, 0.0, 1.0)
    ga_rgb = lerp_rgb(cfg["green_glow"], cfg["amber_glow"], ga_t)
    ga_core = lerp_rgb(ga_rgb, cfg["amber_hot"], np.full_like(v_t, 0.42))

    glow_w = np.clip(gaussian_blur(glow_line, 2.8 * ss) * 0.65, 0.0, 1.0)
    glow_t = np.clip(gaussian_blur(glow_line, 1.2 * ss) * 0.85, 0.0, 1.0)
    # Keep glow concentrated on the frame, not washing out the dark text center
    frame_gate = 1.0 - aa_fill(panel_sdf + 2.5, aa=1.5) * 0.75
    canvas = add_layer(canvas, glow_w * frame_gate, ga_rgb)
    canvas = add_layer(canvas, glow_t * frame_gate, ga_rgb)
    canvas = add_layer(canvas, glow_line, ga_core)

    return save_asset("l5_plate", downsample_premultiplied(canvas, ss))


def build_l5_slot():
    w, h = ASSETS["l5_slot"]
    ss = STYLE["plates"]["supersample"]
    cfg = STYLE["plates"]["l5"]
    sw, sh = w * ss, h * ss
    xx, yy = make_grid(sw, sh)
    xx /= ss
    yy /= ss
    cx, cy = w * 0.5, h * 0.5

    d_outer = sdf_regular_polygon(xx, yy, cx, cy, 27.0, 6, angle_offset=math.pi / 6.0)
    d_inner = sdf_regular_polygon(xx, yy, cx, cy, 16.0, 6, angle_offset=math.pi / 6.0)
    d_glow = sdf_regular_polygon(xx, yy, cx, cy, 18.8, 6, angle_offset=math.pi / 6.0)
    ring_sdf = np.maximum(d_outer, -d_inner)

    canvas = new_canvas(sw, sh)
    # Dark chrome outline
    canvas = add_layer(canvas, aa_fill(np.maximum(d_outer - 1.2, -(d_inner + 1.1)), aa=0.7), cfg["socket_deep"])

    # Metallic chrome hex collar
    collar = aa_fill(ring_sdf, aa=0.7)
    v_t = np.clip((yy - 6.0) / (h - 12.0), 0.0, 1.0)
    chrome_band = np.where(v_t < 0.48, 0.90 - 0.55 * (v_t / 0.48), 0.20 + 0.55 * ((v_t - 0.48) / 0.52))
    chrome_rgb = lerp_rgb(cfg["chrome_dark"], cfg["chrome_light"], chrome_band)
    canvas = add_layer(canvas, collar, chrome_rgb)

    # Ivory bone struts at the 6 hex vertices
    bone_mask = np.zeros_like(xx)
    for i in range(6):
        ang = i * (math.pi / 3.0)
        x0, y0 = cx + math.cos(ang) * 19.5, cy + math.sin(ang) * 19.5
        x1, y1 = cx + math.cos(ang) * 26.2, cy + math.sin(ang) * 26.2
        bone_mask = np.maximum(bone_mask, aa_fill(sdf_segment(xx, yy, x0, y0, x1, y1) - 2.1, aa=0.65))
    bone_mask *= collar
    bone_rgb = lerp_rgb(cfg["bone_light"], cfg["bone_mid"], v_t)
    canvas = add_layer(canvas, bone_mask, bone_rgb)

    # Green-amber glowing inner hex ring (empty transparent centre!)
    glow_line = aa_stroke(d_glow, 1.15, aa=0.7)
    ga_rgb = lerp_rgb(cfg["green_glow"], cfg["amber_glow"], v_t)
    ga_core = lerp_rgb(ga_rgb, cfg["amber_hot"], np.full_like(v_t, 0.40))
    center_cut = smoothstep(11.0, 14.2, np.hypot(xx - cx, yy - cy))
    glow_w = np.clip(gaussian_blur(glow_line, 2.6 * ss) * 0.65, 0.0, 1.0) * center_cut
    glow_t = np.clip(gaussian_blur(glow_line, 1.2 * ss) * 0.85, 0.0, 1.0) * center_cut
    canvas = add_layer(canvas, glow_w, ga_rgb)
    canvas = add_layer(canvas, glow_t, ga_rgb)
    canvas = add_layer(canvas, glow_line, ga_core)

    return save_asset("l5_slot", downsample_premultiplied(canvas, ss))


# ---------------------------------------------------------------------------
# Shared: plate_cleared.png (dimmed, cracked, mostly transparent)
# ---------------------------------------------------------------------------

def build_plate_cleared():
    w, h = ASSETS["plate_cleared"]
    ss = STYLE["plates"]["supersample"]
    cfg = STYLE["plates"]["cleared"]
    sw, sh = w * ss, h * ss
    xx, yy = make_grid(sw, sh)
    xx /= ss
    yy /= ss

    inset = cfg["inset"]
    sdf = sdf_rounded_box(xx, yy, w * 0.5, h * 0.5, w * 0.5 - inset, h * 0.5 - inset, cfg["corner_radius"])

    # Chipped notches knocked out of the shattered rim
    notch1 = sdf_polygon(xx, yy, [(54.0, 1.0), (62.0, 1.0), (59.0, 9.5), (55.5, 6.5)])
    notch2 = sdf_polygon(xx, yy, [(134.0, h - 1.0), (144.0, h - 1.0), (138.0, h - 9.0)])
    notch3 = sdf_polygon(xx, yy, [(186.0, 18.0), (191.0, 21.0), (183.5, 25.5)])
    chipped_sdf = np.maximum(sdf, -np.minimum(np.minimum(notch1, notch2), notch3))

    # Jagged fracture crack polylines across the plate
    cracks = [
        [(58.0, 6.0), (66.0, 19.0), (79.0, 26.0), (92.0, 23.0), (104.0, 35.0), (118.0, 40.0), (137.0, 50.0)],
        [(79.0, 26.0), (72.0, 38.0), (63.0, 48.0)],
        [(104.0, 35.0), (116.0, 24.0), (129.0, 14.0), (138.0, 5.5)],
        [(24.0, 14.0), (35.0, 23.0), (47.0, 21.0)],
        [(154.0, 34.0), (166.0, 27.0), (183.0, 23.0)],
    ]
    crack_d = np.full_like(xx, 1e9, dtype=np.float32)
    for pts in cracks:
        crack_d = np.minimum(crack_d, sdf_polyline(xx, yy, pts))

    canvas = new_canvas(sw, sh)

    # Dimmed, mostly transparent ghost fill with fracture gap cut out
    interior = aa_fill(chipped_sdf, aa=0.75)
    crack_cut = 1.0 - aa_fill(crack_d - 0.65, aa=0.55) * 0.88
    v_t = np.clip((yy - inset) / (h - 2.0 * inset), 0.0, 1.0)
    fill_rgb = lerp_rgb(cfg["fill_top"], cfg["fill_bot"], v_t)
    canvas = add_layer(canvas, interior * crack_cut * cfg["fill_alpha"], fill_rgb)

    # Dimmed, broken outer rim
    rim_mask = aa_stroke(chipped_sdf, 1.15, aa=0.75) * crack_cut
    canvas = add_layer(canvas, rim_mask * cfg["rim_alpha"], cfg["rim_dim"])

    # Crisp dark fracture core + pale glass-edge highlight along cracks
    crack_core = aa_fill(crack_d - 0.55, aa=0.55) * interior
    crack_hi = aa_fill(np.abs(crack_d - 1.1) - 0.45, aa=0.55) * interior
    canvas = add_layer(canvas, crack_core * 0.52, cfg["crack_dark"])
    canvas = add_layer(canvas, crack_hi * 0.40, cfg["crack_edge"])

    return save_asset("plate_cleared", downsample_premultiplied(canvas, ss))


# ---------------------------------------------------------------------------
# Contact sheet (all 11 assets on dark background at 1x and 2x)
# ---------------------------------------------------------------------------

FONT_5X7 = {
    "A": ("01110", "10001", "10001", "11111", "10001", "10001", "10001"),
    "B": ("11110", "10001", "10001", "11110", "10001", "10001", "11110"),
    "C": ("01111", "10000", "10000", "10000", "10000", "10000", "01111"),
    "D": ("11110", "10001", "10001", "10001", "10001", "10001", "11110"),
    "E": ("11111", "10000", "10000", "11110", "10000", "10000", "11111"),
    "F": ("11111", "10000", "10000", "11110", "10000", "10000", "10000"),
    "G": ("01111", "10000", "10000", "10111", "10001", "10001", "01110"),
    "H": ("10001", "10001", "10001", "11111", "10001", "10001", "10001"),
    "I": ("01110", "00100", "00100", "00100", "00100", "00100", "01110"),
    "J": ("00111", "00010", "00010", "00010", "10010", "10010", "01100"),
    "K": ("10001", "10010", "10100", "11000", "10100", "10010", "10001"),
    "L": ("10000", "10000", "10000", "10000", "10000", "10000", "11111"),
    "M": ("10001", "11011", "10101", "10001", "10001", "10001", "10001"),
    "N": ("10001", "11001", "10101", "10011", "10001", "10001", "10001"),
    "O": ("01110", "10001", "10001", "10001", "10001", "10001", "01110"),
    "P": ("11110", "10001", "10001", "11110", "10000", "10000", "10000"),
    "Q": ("01110", "10001", "10001", "10001", "10101", "10010", "01101"),
    "R": ("11110", "10001", "10001", "11110", "10100", "10010", "10001"),
    "S": ("01111", "10000", "10000", "01110", "00001", "00001", "11110"),
    "T": ("11111", "00100", "00100", "00100", "00100", "00100", "00100"),
    "U": ("10001", "10001", "10001", "10001", "10001", "10001", "01110"),
    "V": ("10001", "10001", "10001", "10001", "10001", "01010", "00100"),
    "W": ("10001", "10001", "10001", "10001", "10101", "11011", "10001"),
    "X": ("10001", "10001", "01010", "00100", "01010", "10001", "10001"),
    "Y": ("10001", "10001", "01010", "00100", "00100", "00100", "00100"),
    "Z": ("11111", "00001", "00010", "00100", "01000", "10000", "11111"),
    "0": ("01110", "10011", "10101", "10101", "11001", "10001", "01110"),
    "1": ("00100", "01100", "00100", "00100", "00100", "00100", "01110"),
    "2": ("01110", "10001", "00001", "00110", "01000", "10000", "11111"),
    "3": ("11110", "00001", "00001", "01110", "00001", "00001", "11110"),
    "4": ("00010", "00110", "01010", "10010", "11111", "00010", "00010"),
    "5": ("11111", "10000", "11110", "00001", "00001", "10001", "01110"),
    "6": ("01110", "10000", "11110", "10001", "10001", "10001", "01110"),
    "7": ("11111", "00001", "00010", "00100", "01000", "01000", "01000"),
    "8": ("01110", "10001", "10001", "01110", "10001", "10001", "01110"),
    "9": ("01110", "10001", "10001", "01111", "00001", "00001", "01110"),
    "_": ("00000", "00000", "00000", "00000", "00000", "00000", "11111"),
    "-": ("00000", "00000", "00000", "11111", "00000", "00000", "00000"),
    "&": ("01100", "10010", "10100", "01000", "10101", "10010", "01101"),
    " ": ("00000", "00000", "00000", "00000", "00000", "00000", "00000"),
}


def draw_text(canvas, x, y, text, color, scale=2):
    ch_h, ch_w = canvas.shape[:2]
    cx = x
    for ch in text.upper():
        glyph = FONT_5X7.get(ch, FONT_5X7[" "])
        for row_i, row in enumerate(glyph):
            for col_i, bit in enumerate(row):
                if bit == "1":
                    y0 = y + row_i * scale
                    x0 = cx + col_i * scale
                    if 0 <= y0 and y0 + scale <= ch_h and 0 <= x0 and x0 + scale <= ch_w:
                        canvas[y0 : y0 + scale, x0 : x0 + scale] = color
        cx += 6 * scale


def scale_nearest(sprite, factor):
    if factor == 1:
        return sprite
    return np.repeat(np.repeat(sprite, factor, axis=0), factor, axis=1)


def fill_checker(canvas, x, y, w, h, col_a, col_b, cell=8):
    for yy in range(y, y + h):
        for xx in range(x, x + w):
            if 0 <= yy < canvas.shape[0] and 0 <= xx < canvas.shape[1]:
                canvas[yy, xx] = col_a if ((xx // cell) + (yy // cell)) % 2 == 0 else col_b


def alpha_blit(canvas, sprite, x, y):
    sh, sw, _ = sprite.shape
    ch, cw, _ = canvas.shape
    if x < 0 or y < 0 or x + sw > cw or y + sh > ch:
        return
    dst = canvas[y : y + sh, x : x + sw].astype(np.float32) / 255.0
    src = sprite.astype(np.float32) / 255.0
    sa = src[:, :, 3:4]
    out_rgb = src[:, :, :3] * sa + dst[:, :, :3] * (1.0 - sa)
    out_a = sa + dst[:, :, 3:4] * (1.0 - sa)
    out = np.concatenate([np.clip(out_rgb, 0.0, 1.0), np.clip(out_a, 0.0, 1.0)], axis=2)
    canvas[y : y + sh, x : x + sw] = np.round(out * 255.0).astype(np.uint8)


def build_contact_sheet():
    """Render all 11 typing plate & lock slot assets on a dark background at 1x and 2x."""
    cs = STYLE["plates"]["contact_sheet"]
    w, h = cs["width"], cs["height"]
    canvas = np.zeros((h, w, 4), dtype=np.uint8)
    canvas[:, :] = cs["bg_rgba"]

    draw_text(canvas, 28, 18, "TYPING PLATES & LOCK SLOTS - 1X AND 2X", cs["label_rgba"], scale=2)
    draw_text(canvas, 28, 46, "1X ACTUAL SIZE", cs["sub_rgba"], scale=1)
    draw_text(canvas, 392, 46, "2X INSPECTION", cs["accent_rgba"], scale=1)

    row_labels = [
        ("L1 NEON GLASS", "l1_plate", "l1_slot"),
        ("L2 RIVETED STEEL", "l2_plate", "l2_slot"),
        ("L3 CRIMSON FLESH", "l3_plate", "l3_slot"),
        ("L4 COMIC BUBBLE", "l4_plate", "l4_slot"),
        ("L5 CHROME BONE HEX", "l5_plate", "l5_slot"),
        ("SHARED CLEARED", "plate_cleared", None),
    ]

    row_y = 66
    row_step = 160
    for idx, (title, plate_key, slot_key) in enumerate(row_labels):
        y = row_y + idx * row_step
        # Subtle dark card row background
        canvas[y : y + 148, 20 : w - 20] = cs["panel_rgba"]
        draw_text(canvas, 28, y + 8, title, cs["label_rgba"], scale=1)

        plate_1x = RENDER_CACHE[plate_key]
        plate_2x = scale_nearest(plate_1x, 2)

        # 1x plate (with subtle dark checker behind cleared plate to show transparency)
        px1, py1 = 28, y + 48
        if plate_key == "plate_cleared":
            fill_checker(canvas, px1, py1, plate_1x.shape[1], plate_1x.shape[0], cs["checker_a"], cs["checker_b"], cell=8)
        alpha_blit(canvas, plate_1x, px1, py1)
        draw_text(canvas, px1, py1 + 64, plate_key.upper(), cs["sub_rgba"], scale=1)

        # 2x plate
        px2, py2 = 392, y + 24
        if plate_key == "plate_cleared":
            fill_checker(canvas, px2, py2, plate_2x.shape[1], plate_2x.shape[0], cs["checker_a"], cs["checker_b"], cell=12)
        alpha_blit(canvas, plate_2x, px2, py2)

        if slot_key is not None:
            slot_1x = RENDER_CACHE[slot_key]
            slot_2x = scale_nearest(slot_1x, 2)
            # 1x slot
            sx1, sy1 = 256, y + 44
            fill_checker(canvas, sx1, sy1, slot_1x.shape[1], slot_1x.shape[0], cs["checker_a"], cs["checker_b"], cell=8)
            alpha_blit(canvas, slot_1x, sx1, sy1)
            draw_text(canvas, sx1, sy1 + 70, slot_key.upper(), cs["sub_rgba"], scale=1)

            # 2x slot
            sx2, sy2 = 824, y + 14
            fill_checker(canvas, sx2, sy2, slot_2x.shape[1], slot_2x.shape[0], cs["checker_a"], cs["checker_b"], cell=12)
            alpha_blit(canvas, slot_2x, sx2, sy2)

    out_path = os.path.join(OUT_DIR, CONTACT_SHEET_NAME + ".png")
    write_png(out_path, canvas)
    print(f"typing_plates rendered {CONTACT_SHEET_NAME} ({w}x{h}) -> {out_path}", flush=True)
    return canvas


BUILDERS = {
    "l1_plate": build_l1_plate,
    "l1_slot": build_l1_slot,
    "l2_plate": build_l2_plate,
    "l2_slot": build_l2_slot,
    "l3_plate": build_l3_plate,
    "l3_slot": build_l3_slot,
    "l4_plate": build_l4_plate,
    "l4_slot": build_l4_slot,
    "l5_plate": build_l5_plate,
    "l5_slot": build_l5_slot,
    "plate_cleared": build_plate_cleared,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    for fn in BUILDERS.values():
        fn()
    build_contact_sheet()


if __name__ == "__main__":
    main()
