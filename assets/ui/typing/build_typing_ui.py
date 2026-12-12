"""Procedural Neon Synthwave Typing Mode UI Art Kit (ART-TYP-1).

Renders all Typing Mode UI sprites and the 1x contact sheet using the shared
Level 1 neon synthwave palette from `assets/level1/_shared/neon_style.py`:
  - ticker_frame.png      (512x96)   9-slice translucent dark glass bar (24 px margins)
  - caret.png             (8x48)     bright cyan bar with soft glow
  - glyph_shot.png        (40x40)    round letter capsule, empty centre, white/greyscale
  - deflect_ring.png      (128x128)  thin white ring with glow, transparent centre
  - lock_reticle.png      (96x96)    four white corner brackets, tintable
  - letterbox_bar.png     (1280x96)  near-black bar with 2 px neon bottom edge
  - iris_vignette.png     (1280x720) transparent ~760 px centre circle fading to dark edges
  - combo_badge_1..5.png  (96x96)    5 escalating neon tier badges (readable at 48 px)
  - typing_ui_contact.png (1x contact sheet on dark background)

Run from the repository root (with any Python that has numpy, e.g. Blender's python):
    /opt/blender/4.5/python/bin/python3.11 assets/ui/typing/build_typing_ui.py
  or:
    blender -b --factory-startup -noaudio -P assets/ui/typing/build_typing_ui.py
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
    os.path.join(SCRIPT_DIR, "..", "..", "level1", "_shared")
)
if SHARED_DIR not in sys.path:
    sys.path.insert(0, SHARED_DIR)
import neon_style  # noqa: E402

OUT_DIR = os.environ.get("TYPING_UI_OUT") or SCRIPT_DIR

ASSETS = {
    "ticker_frame": (512, 96),
    "caret": (8, 48),
    "glyph_shot": (40, 40),
    "deflect_ring": (128, 128),
    "lock_reticle": (96, 96),
    "letterbox_bar": (1280, 96),
    "iris_vignette": (1280, 720),
    "combo_badge_1": (96, 96),
    "combo_badge_2": (96, 96),
    "combo_badge_3": (96, 96),
    "combo_badge_4": (96, 96),
    "combo_badge_5": (96, 96),
}

CONTACT_SHEET_NAME = "typing_ui_contact"

STYLE = copy.deepcopy(neon_style.STYLE)
STYLE["typing_ui"] = {
    "supersample": 2,
    "colors": {
        "void": STYLE["palette"]["void"][:3],
        "hull": STYLE["palette"]["hull"][:3],
        "hull_glow": STYLE["palette"]["hull_glow"][:3],
        "cyan": STYLE["palette"]["cyan"][:3],
        "magenta": STYLE["palette"]["magenta"][:3],
        "violet": STYLE["palette"]["violet"][:3],
        "white_cool": STYLE["palette"]["white"][:3],
        "white_pure": (1.0, 1.0, 1.0),
        "grey_light": (0.86, 0.86, 0.86),
        "hot_pink": (1.00, 0.14, 0.58),
        "hot_pink_core": (1.00, 0.72, 0.88),
        "gold_bright": (1.00, 0.90, 0.42),
        "gold_white": (1.00, 0.98, 0.84),
        "glass_top": (0.035, 0.018, 0.085),
        "glass_bot": (0.012, 0.006, 0.036),
        "letterbox_bg": (0.015, 0.008, 0.036),
        "vignette_edge": (0.014, 0.006, 0.042),
    },
    "ticker_frame": {
        "slice_margin": 24,
        "inset": 4.0,
        "corner_radius": 11.0,
        "rim_width": 2.0,
        "glass_alpha_top": 0.72,
        "glass_alpha_bot": 0.82,
        "scanline_amp": 0.03,
        "glow_inner_sigma": 2.2,
        "glow_outer_sigma": 4.5,
    },
    "caret": {
        "core_half_width": 1.15,
        "glow_sigma_x": 1.65,
        "glow_sigma_y": 2.0,
        "v_margin": 3.0,
    },
    "glyph_shot": {
        "outer_radius": 15.2,
        "inner_radius": 12.6,
        "sub_ring_radius": 11.4,
        "sub_ring_width": 0.65,
        "clear_center_radius": 10.2,
        "tick_inner": 15.0,
        "tick_outer": 17.5,
        "tick_half_width": 0.9,
        "glow_sigma": 1.8,
    },
    "deflect_ring": {
        "ring_radius": 50.0,
        "ring_half_width": 1.8,
        "inner_hairline_radius": 42.5,
        "inner_hairline_width": 0.75,
        "glow_tight_sigma": 2.5,
        "glow_wide_sigma": 6.5,
    },
    "lock_reticle": {
        "outer_inset": 10.0,
        "arm_length": 22.0,
        "stroke_width": 3.2,
        "tick_length": 5.5,
        "tick_width": 1.6,
        "glow_sigma": 2.4,
    },
    "letterbox_bar": {
        "neon_edge_height": 2,
        "bloom_height": 14,
        "bg_alpha": 0.96,
    },
    "iris_vignette": {
        "clear_radius": 310.0,
        "mid_radius": 380.0,
        "outer_radius": 710.0,
        "max_alpha": 0.92,
    },
    "badges": {
        "backing_radius": 37.0,
        "rim_width": 2.4,
        "backing_alpha": 0.86,
        "glow_tight": 2.2,
        "glow_wide": 5.5,
    },
    "contact_sheet": {
        "width": 1344,
        "height": 1280,
        "bg_rgba": (8, 4, 18, 255),
        "panel_rgba": (16, 8, 34, 255),
        "border_rgba": (0, 210, 240, 255),
        "label_rgba": (210, 245, 255, 255),
        "sub_rgba": (255, 80, 195, 255),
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
    """Return (xx, yy) float32 pixel-center coordinate grids."""
    xs = np.arange(w, dtype=np.float32) + 0.5
    ys = np.arange(h, dtype=np.float32) + 0.5
    return np.meshgrid(xs, ys)


def smoothstep(edge0, edge1, x):
    t = np.clip((x - edge0) / (edge1 - edge0 + 1e-8), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def aa_fill(sdf, aa=1.0):
    """Anti-aliased interior coverage [0..1] for sdf <= 0."""
    return np.clip(0.5 - sdf / aa, 0.0, 1.0)


def aa_stroke(sdf, half_width, aa=1.0):
    """Anti-aliased stroke coverage [0..1] around sdf == 0."""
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


def sdf_segment(xx, yy, x0, y0, x1, y1):
    px = xx - x0
    py = yy - y0
    bx = x1 - x0
    by = y1 - y0
    denom = bx * bx + by * by + 1e-8
    t = np.clip((px * bx + py * by) / denom, 0.0, 1.0)
    return np.hypot(px - bx * t, py - by * t)


def sdf_regular_polygon(xx, yy, cx, cy, radius, n_sides, angle_offset=0.0):
    """Exact-ish SDF for a regular convex polygon (negative inside)."""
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
    """Signed distance to a closed 2D polygon defined by list of (x, y) vertices."""
    n = len(verts)
    min_d2 = np.full_like(xx, 1e12, dtype=np.float32)
    inside = np.zeros(xx.shape, dtype=bool)
    for i in range(n):
        x0, y0 = verts[i]
        x1, y1 = verts[(i + 1) % n]
        # Edge distance
        ex, ey = x1 - x0, y1 - y0
        px, py = xx - x0, yy - y0
        t = np.clip((px * ex + py * ey) / (ex * ex + ey * ey + 1e-8), 0.0, 1.0)
        dx = px - ex * t
        dy = py - ey * t
        min_d2 = np.minimum(min_d2, dx * dx + dy * dy)
        # Winding / ray-cast parity
        cond = ((y0 > yy) != (y1 > yy)) & (
            xx < (x1 - x0) * (yy - y0) / ((y1 - y0) + 1e-12) + x0
        )
        inside ^= cond
    dist = np.sqrt(min_d2)
    return np.where(inside, -dist, dist)


def new_canvas(w, h):
    return np.zeros((h, w, 4), dtype=np.float32)


def composite_over(dst, src):
    """Porter-Duff straight-alpha src over dst, both (H, W, 4) float32 in [0..1]."""
    sa = src[:, :, 3:4]
    da = dst[:, :, 3:4]
    out_a = sa + da * (1.0 - sa)
    num = src[:, :, :3] * sa + dst[:, :, :3] * da * (1.0 - sa)
    out_rgb = np.where(out_a > 1e-6, num / np.maximum(out_a, 1e-6), 0.0)
    return np.concatenate([np.clip(out_rgb, 0.0, 1.0), np.clip(out_a, 0.0, 1.0)], axis=2)


def add_layer(dst, mask, rgb, alpha_scale=1.0):
    """Composite a single-color (or per-pixel RGB) layer using mask [0..1]."""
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


def add_neon_glow(dst, mask, color_rgb, glows, core_rgb=None, core_alpha=1.0):
    """Composite soft neon glow halos followed by the crisp core mask."""
    out = dst
    for sigma, strength in glows:
        g = np.clip(gaussian_blur(mask, sigma) * strength, 0.0, 1.0)
        out = add_layer(out, g, color_rgb, alpha_scale=1.0)
    if core_alpha > 0.0:
        out = add_layer(out, mask, core_rgb if core_rgb is not None else color_rgb, core_alpha)
    return out


def downsample_premultiplied(arr, factor):
    """Area-average (H*f, W*f, 4) float32 [0..1] to (H, W, 4) float32 [0..1]."""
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
    print(f"typing_ui rendered {name} ({arr_u8.shape[1]}x{arr_u8.shape[0]}) -> {out_path}", flush=True)
    return arr_u8


# ---------------------------------------------------------------------------
# Individual asset builders
# ---------------------------------------------------------------------------

def build_ticker_frame():
    """512x96 translucent dark glass 9-slice bar (24 px margins) with cyan/magenta rim."""
    w, h = ASSETS["ticker_frame"]
    cfg = STYLE["typing_ui"]["ticker_frame"]
    col = STYLE["typing_ui"]["colors"]
    xx, yy = make_grid(w, h)

    inset = cfg["inset"]
    half_w = w * 0.5 - inset
    half_h = h * 0.5 - inset
    sdf = sdf_rounded_box(xx, yy, w * 0.5, h * 0.5, half_w, half_h, cfg["corner_radius"])

    canvas = new_canvas(w, h)

    # Translucent dark glass fill (horizontally uniform across the 9-slice center)
    interior = aa_fill(sdf, aa=1.0)
    v_t = np.clip((yy - inset) / (h - 2.0 * inset), 0.0, 1.0)
    glass_rgb = np.zeros((h, w, 3), dtype=np.float32)
    for c in range(3):
        glass_rgb[:, :, c] = col["glass_top"][c] * (1.0 - v_t) + col["glass_bot"][c] * v_t
    # Subtle horizontal scanline shimmer + soft top specular bevel
    scan = 1.0 + cfg["scanline_amp"] * np.sin(yy * math.pi)
    glass_rgb = np.clip(glass_rgb * scan[:, :, None], 0.0, 1.0)
    glass_alpha = (
        cfg["glass_alpha_top"] * (1.0 - v_t) + cfg["glass_alpha_bot"] * v_t
    ) * interior
    canvas = add_layer(canvas, glass_alpha, glass_rgb, alpha_scale=1.0)

    # Subtle inner glass top sheen line (uniform horizontally for clean 9-slice)
    top_sheen = np.exp(-((yy - (inset + 5.0)) / 3.0) ** 2) * interior * 0.14
    canvas = add_layer(canvas, top_sheen, col["cyan"], alpha_scale=1.0)

    # Thin neon rim: cyan on upper half transitioning smoothly to magenta on lower half
    rim_mask = aa_stroke(sdf, cfg["rim_width"] * 0.5, aa=1.0)
    rim_blend = smoothstep(0.32, 0.68, v_t)
    rim_rgb = np.zeros((h, w, 3), dtype=np.float32)
    core_rgb = np.zeros((h, w, 3), dtype=np.float32)
    for c in range(3):
        rim_rgb[:, :, c] = col["cyan"][c] * (1.0 - rim_blend) + col["magenta"][c] * rim_blend
        core_rgb[:, :, c] = rim_rgb[:, :, c] * 0.55 + col["white_cool"][c] * 0.45

    # Multi-scale glow around rim
    glow_wide = np.clip(gaussian_blur(rim_mask, cfg["glow_outer_sigma"]) * 0.72, 0.0, 1.0)
    glow_tight = np.clip(gaussian_blur(rim_mask, cfg["glow_inner_sigma"]) * 0.85, 0.0, 1.0)
    canvas = add_layer(canvas, glow_wide, rim_rgb, alpha_scale=1.0)
    canvas = add_layer(canvas, glow_tight, rim_rgb, alpha_scale=1.0)
    canvas = add_layer(canvas, rim_mask, core_rgb, alpha_scale=1.0)

    # Subtle corner accent ticks strictly inside the 24 px corner margins
    margin = cfg["slice_margin"]
    tick_mask = np.zeros((h, w), dtype=np.float32)
    corner_ticks = [
        (10.0, 10.0, 19.0, 10.0),
        (10.0, 10.0, 10.0, 19.0),
        (w - 10.0, 10.0, w - 19.0, 10.0),
        (w - 10.0, 10.0, w - 10.0, 19.0),
        (10.0, h - 10.0, 19.0, h - 10.0),
        (10.0, h - 10.0, 10.0, h - 19.0),
        (w - 10.0, h - 10.0, w - 19.0, h - 10.0),
        (w - 10.0, h - 10.0, w - 10.0, h - 19.0),
    ]
    for x0, y0, x1, y1 in corner_ticks:
        d = sdf_segment(xx, yy, x0, y0, x1, y1)
        tick_mask = np.maximum(tick_mask, aa_fill(d - 0.85, aa=0.8))
    # Ensure corner accents never spill into center 9-slice region
    in_corner = ((xx < margin - 2) | (xx > w - margin + 2)) & (
        (yy < margin - 2) | (yy > h - margin + 2)
    )
    tick_mask *= in_corner.astype(np.float32)
    canvas = add_layer(canvas, tick_mask * 0.75, core_rgb, alpha_scale=1.0)

    return save_asset("ticker_frame", canvas)


def build_caret():
    """8x48 bright cyan vertical bar with soft glow."""
    w, h = ASSETS["caret"]
    cfg = STYLE["typing_ui"]["caret"]
    col = STYLE["typing_ui"]["colors"]
    xx, yy = make_grid(w, h)

    cx = w * 0.5
    vm = cfg["v_margin"]
    sdf = sdf_segment(xx, yy, cx, vm + 1.0, cx, h - vm - 1.0) - cfg["core_half_width"]
    core_mask = aa_fill(sdf, aa=0.85)

    # Soft horizontal and vertical glow falloff
    glow_mask = np.clip(
        gaussian_blur(core_mask, cfg["glow_sigma_x"], cfg["glow_sigma_y"]) * 1.45,
        0.0,
        1.0,
    )
    # Taper softly to 0 at extreme horizontal edges so no hard clipping occurs
    edge_fade_x = smoothstep(0.0, 1.5, xx) * smoothstep(0.0, 1.5, w - xx)
    edge_fade_y = smoothstep(0.0, 2.5, yy) * smoothstep(0.0, 2.5, h - yy)
    glow_mask *= edge_fade_x * edge_fade_y

    canvas = new_canvas(w, h)
    canvas = add_layer(canvas, glow_mask * 0.88, col["cyan"], alpha_scale=1.0)
    canvas = add_layer(canvas, core_mask, col["cyan"], alpha_scale=1.0)

    # Hot white-cyan inner filament
    hot_mask = aa_fill(
        sdf_segment(xx, yy, cx, vm + 2.0, cx, h - vm - 2.0) - 0.55, aa=0.6
    )
    canvas = add_layer(canvas, hot_mask * 0.92, col["white_cool"], alpha_scale=1.0)

    return save_asset("caret", canvas)


def build_glyph_shot():
    """40x40 round letter capsule, empty centre, pure white/greyscale (tintable)."""
    w, h = ASSETS["glyph_shot"]
    ss = STYLE["typing_ui"]["supersample"]
    cfg = STYLE["typing_ui"]["glyph_shot"]
    col = STYLE["typing_ui"]["colors"]

    sw, sh = w * ss, h * ss
    xx, yy = make_grid(sw, sh)
    cx, cy = sw * 0.5, sh * 0.5
    r = np.hypot(xx - cx, yy - cy)

    r_out = cfg["outer_radius"] * ss
    r_in = cfg["inner_radius"] * ss
    r_sub = cfg["sub_ring_radius"] * ss
    sub_hw = cfg["sub_ring_width"] * ss * 0.5
    r_clear = cfg["clear_center_radius"] * ss

    # Main capsule ring
    main_ring = aa_fill(r - r_out, aa=1.0) * (1.0 - aa_fill(r - r_in, aa=1.0))
    # Delicate inner tech hairline ring
    sub_ring = aa_stroke(r - r_sub, sub_hw, aa=1.0) * 0.55

    # 4 cardinal alignment ticks around the outer rim
    ticks = np.zeros((sh, sw), dtype=np.float32)
    t_in = cfg["tick_inner"] * ss
    t_out = cfg["tick_outer"] * ss
    t_hw = cfg["tick_half_width"] * ss
    for ang in (0.0, math.pi * 0.5, math.pi, math.pi * 1.5):
        ca, sa = math.cos(ang), math.sin(ang)
        d = sdf_segment(xx, yy, cx + ca * t_in, cy + sa * t_in, cx + ca * t_out, cy + sa * t_out)
        ticks = np.maximum(ticks, aa_fill(d - t_hw, aa=1.0))

    shape_mask = np.clip(np.maximum(main_ring, ticks), 0.0, 1.0)

    canvas = new_canvas(sw, sh)
    # Soft white outer halo (kept strictly outside the empty center)
    glow = np.clip(gaussian_blur(shape_mask, cfg["glow_sigma"] * ss) * 0.85, 0.0, 1.0)
    # Carve empty center completely clean so code-drawn glyph reads sharply
    center_keepout = smoothstep(r_clear - 1.0 * ss, r_clear + 1.2 * ss, r)
    glow *= center_keepout

    canvas = add_layer(canvas, glow, col["grey_light"], alpha_scale=1.0)
    canvas = add_layer(canvas, sub_ring * center_keepout, col["grey_light"], alpha_scale=1.0)
    canvas = add_layer(canvas, shape_mask, col["white_pure"], alpha_scale=1.0)

    # Guarantee absolute transparency in the empty center
    canvas[:, :, 3] *= np.where(r < r_clear - 0.5 * ss, 0.0, 1.0)

    return save_asset("glyph_shot", downsample_premultiplied(canvas, ss))


def build_deflect_ring():
    """128x128 thin white ring with glow, transparent centre, tintable."""
    w, h = ASSETS["deflect_ring"]
    cfg = STYLE["typing_ui"]["deflect_ring"]
    col = STYLE["typing_ui"]["colors"]
    xx, yy = make_grid(w, h)
    cx, cy = w * 0.5, h * 0.5
    r = np.hypot(xx - cx, yy - cy)

    main_ring = aa_stroke(r - cfg["ring_radius"], cfg["ring_half_width"], aa=1.0)
    inner_ring = aa_stroke(
        r - cfg["inner_hairline_radius"], cfg["inner_hairline_width"], aa=1.0
    ) * 0.45

    canvas = new_canvas(w, h)
    canvas = add_neon_glow(
        canvas,
        main_ring,
        col["grey_light"],
        glows=[
            (cfg["glow_wide_sigma"], 0.65),
            (cfg["glow_tight_sigma"], 0.90),
        ],
        core_rgb=col["white_pure"],
        core_alpha=1.0,
    )
    canvas = add_layer(canvas, inner_ring, col["white_pure"], alpha_scale=0.65)

    # Keep centre and outer corners cleanly transparent
    center_fade = smoothstep(26.0, 34.0, r)
    outer_fade = 1.0 - smoothstep(58.0, 63.5, r)
    canvas[:, :, 3] *= center_fade * outer_fade

    return save_asset("deflect_ring", canvas)


def build_lock_reticle():
    """96x96 four white corner brackets, tintable."""
    w, h = ASSETS["lock_reticle"]
    ss = STYLE["typing_ui"]["supersample"]
    cfg = STYLE["typing_ui"]["lock_reticle"]
    col = STYLE["typing_ui"]["colors"]

    sw, sh = w * ss, h * ss
    xx, yy = make_grid(sw, sh)

    ins = cfg["outer_inset"] * ss
    arm = cfg["arm_length"] * ss
    hw = cfg["stroke_width"] * ss * 0.5
    t_len = cfg["tick_length"] * ss
    t_hw = cfg["tick_width"] * ss * 0.5

    mask = np.zeros((sh, sw), dtype=np.float32)
    corners = [
        (ins, ins, 1.0, 1.0),
        (sw - ins, ins, -1.0, 1.0),
        (ins, sh - ins, 1.0, -1.0),
        (sw - ins, sh - ins, -1.0, -1.0),
    ]
    for cx, cy, sx, sy in corners:
        d_h = sdf_segment(xx, yy, cx, cy, cx + sx * arm, cy)
        d_v = sdf_segment(xx, yy, cx, cy, cx, cy + sy * arm)
        mask = np.maximum(mask, aa_fill(np.minimum(d_h, d_v) - hw, aa=1.0))
        # Small outer diagonal corner tick
        d_t = sdf_segment(
            xx,
            yy,
            cx - sx * (1.2 * ss),
            cy - sy * (1.2 * ss),
            cx - sx * t_len,
            cy - sy * t_len,
        )
        mask = np.maximum(mask, aa_fill(d_t - t_hw, aa=1.0) * 0.85)

    canvas = new_canvas(sw, sh)
    canvas = add_neon_glow(
        canvas,
        mask,
        col["grey_light"],
        glows=[(cfg["glow_sigma"] * ss, 0.78)],
        core_rgb=col["white_pure"],
        core_alpha=1.0,
    )
    return save_asset("lock_reticle", downsample_premultiplied(canvas, ss))


def build_letterbox_bar():
    """1280x96 near-black bar with a 2 px neon edge on the bottom long side."""
    w, h = ASSETS["letterbox_bar"]
    cfg = STYLE["typing_ui"]["letterbox_bar"]
    col = STYLE["typing_ui"]["colors"]
    xx, yy = make_grid(w, h)

    canvas = new_canvas(w, h)
    # Near-black synthwave bar body
    canvas[:, :, 0] = col["letterbox_bg"][0]
    canvas[:, :, 1] = col["letterbox_bg"][1]
    canvas[:, :, 2] = col["letterbox_bg"][2]
    canvas[:, :, 3] = cfg["bg_alpha"]

    # Subtle upward neon bloom above the 2 px bottom edge
    edge_h = cfg["neon_edge_height"]
    bloom_h = cfg["bloom_height"]
    dist_from_edge = np.maximum(0.0, (h - edge_h) - yy)
    bloom = np.exp(-((dist_from_edge / (bloom_h * 0.42)) ** 2)) * 0.36
    # Gentle horizontal cyan-to-magenta-accent sheen along the neon rim
    hx = np.abs((xx / w) - 0.5) * 2.0  # 0 at center, 1 at left/right edges
    edge_blend = smoothstep(0.55, 1.0, hx) * 0.35
    neon_rgb = np.zeros((h, w, 3), dtype=np.float32)
    for c in range(3):
        neon_rgb[:, :, c] = col["cyan"][c] * (1.0 - edge_blend) + col["magenta"][c] * edge_blend

    canvas = add_layer(canvas, bloom, neon_rgb, alpha_scale=1.0)

    # Crisp 2 px neon edge strictly on the bottom two rows (y = h-2, h-1)
    canvas[h - edge_h : h, :, :3] = (
        neon_rgb[h - edge_h : h, :, :] * 0.70 + np.array(col["white_cool"], dtype=np.float32) * 0.30
    )
    canvas[h - edge_h : h, :, 3] = 1.0

    return save_asset("letterbox_bar", canvas)


def build_iris_vignette():
    """1280x720 transparent ~760 px centre circle fading smoothly to dark edges."""
    w, h = ASSETS["iris_vignette"]
    cfg = STYLE["typing_ui"]["iris_vignette"]
    col = STYLE["typing_ui"]["colors"]
    xx, yy = make_grid(w, h)

    cx, cy = w * 0.5, h * 0.5
    r = np.hypot(xx - cx, yy - cy)

    # Transparent inside ~310 px, ~380 px half-radius (760 px diameter) smooth falloff
    t_inner = smoothstep(cfg["clear_radius"], cfg["mid_radius"] + 70.0, r)
    t_outer = smoothstep(cfg["mid_radius"], cfg["outer_radius"], r)
    alpha = np.clip((0.35 * t_inner + 0.65 * t_outer) * cfg["max_alpha"], 0.0, cfg["max_alpha"])

    # Deep void-indigo tint with subtle violet hue in mid-falloff (no brown/tan)
    canvas = new_canvas(w, h)
    mid_tint = np.exp(-(((r - cfg["mid_radius"]) / 140.0) ** 2)) * 0.16
    for c in range(3):
        canvas[:, :, c] = np.clip(
            col["vignette_edge"][c] * (1.0 - mid_tint) + col["hull_glow"][c] * mid_tint,
            0.0,
            1.0,
        )
    canvas[:, :, 3] = alpha

    return save_asset("iris_vignette", canvas)


# ---------------------------------------------------------------------------
# Escalating Combo Badges 1..5 (96x96, supersampled 2x, legible at 48 px)
# ---------------------------------------------------------------------------

def _badge_backing(xx, yy, cx, cy, ss, rim_color, sides=8, angle_off=math.pi / 8.0):
    """Dark synthwave glass emblem backing with glowing neon rim."""
    bcfg = STYLE["typing_ui"]["badges"]
    col = STYLE["typing_ui"]["colors"]
    r = bcfg["backing_radius"] * ss
    sdf = sdf_regular_polygon(xx, yy, cx, cy, r, sides, angle_offset=angle_off)

    canvas = new_canvas(xx.shape[1], xx.shape[0])
    fill = aa_fill(sdf, aa=1.0)
    # Dark glass gradient inside emblem
    vt = np.clip((yy - (cy - r)) / (2.0 * r), 0.0, 1.0)
    bg_rgb = np.zeros((xx.shape[0], xx.shape[1], 3), dtype=np.float32)
    for c in range(3):
        bg_rgb[:, :, c] = col["glass_top"][c] * (1.0 - vt) + col["void"][c] * vt
    canvas = add_layer(canvas, fill * bcfg["backing_alpha"], bg_rgb, alpha_scale=1.0)

    # Subtle inner radial aura behind central icon
    dist = np.hypot(xx - cx, yy - cy)
    aura = np.exp(-((dist / (r * 0.62)) ** 2)) * fill * 0.30
    canvas = add_layer(canvas, aura, rim_color, alpha_scale=1.0)

    # Glowing neon outer rim
    rim_mask = aa_stroke(sdf, bcfg["rim_width"] * ss * 0.5, aa=1.0)
    core_rgb = tuple(rim_color[c] * 0.6 + col["white_cool"][c] * 0.4 for c in range(3))
    canvas = add_neon_glow(
        canvas,
        rim_mask,
        rim_color,
        glows=[
            (bcfg["glow_wide"] * ss, 0.55),
            (bcfg["glow_tight"] * ss, 0.80),
        ],
        core_rgb=core_rgb,
        core_alpha=1.0,
    )
    return canvas


def build_combo_badge_1():
    """Tier 1: Cyan Spark (96x96)."""
    w, h = ASSETS["combo_badge_1"]
    ss = STYLE["typing_ui"]["supersample"]
    col = STYLE["typing_ui"]["colors"]
    sw, sh = w * ss, h * ss
    xx, yy = make_grid(sw, sh)
    cx, cy = sw * 0.5, sh * 0.5

    canvas = _badge_backing(xx, yy, cx, cy, ss, col["cyan"], sides=8, angle_off=math.pi / 8.0)

    # 4-point electric cyan star spark
    outer_r = 25.0 * ss
    inner_r = 7.2 * ss
    verts = []
    for i in range(8):
        ang = -math.pi * 0.5 + i * (math.pi * 0.25)
        rad = outer_r if (i % 2 == 0) else inner_r
        verts.append((cx + math.cos(ang) * rad, cy + math.sin(ang) * rad))
    spark_mask = aa_fill(sdf_polygon(xx, yy, verts), aa=1.0)

    # 4 smaller diagonal spark needles
    diag_mask = np.zeros((sh, sw), dtype=np.float32)
    for i in range(4):
        ang = math.pi * 0.25 + i * (math.pi * 0.5)
        d = sdf_segment(
            xx,
            yy,
            cx + math.cos(ang) * (8.0 * ss),
            cy + math.sin(ang) * (8.0 * ss),
            cx + math.cos(ang) * (17.5 * ss),
            cy + math.sin(ang) * (17.5 * ss),
        )
        diag_mask = np.maximum(diag_mask, aa_fill(d - 1.5 * ss, aa=1.0))

    full_spark = np.clip(np.maximum(spark_mask, diag_mask), 0.0, 1.0)
    canvas = add_neon_glow(
        canvas,
        full_spark,
        col["cyan"],
        glows=[(4.5 * ss, 0.75), (1.8 * ss, 0.90)],
        core_rgb=col["cyan"],
        core_alpha=1.0,
    )
    # Hot white inner spark core
    inner_verts = [
        (cx + (vx - cx) * 0.52, cy + (vy - cy) * 0.52) for vx, vy in verts
    ]
    core_mask = aa_fill(sdf_polygon(xx, yy, inner_verts), aa=1.0)
    canvas = add_layer(canvas, core_mask, col["white_cool"], alpha_scale=0.95)

    return save_asset("combo_badge_1", downsample_premultiplied(canvas, ss))


def build_combo_badge_2():
    """Tier 2: Magenta Chevron (96x96)."""
    w, h = ASSETS["combo_badge_2"]
    ss = STYLE["typing_ui"]["supersample"]
    col = STYLE["typing_ui"]["colors"]
    sw, sh = w * ss, h * ss
    xx, yy = make_grid(sw, sh)
    cx, cy = sw * 0.5, sh * 0.5

    canvas = _badge_backing(xx, yy, cx, cy, ss, col["magenta"], sides=6, angle_off=math.pi / 2.0)

    # Bold double upward chevron (reads crisply at 48 px)
    chev_mask = np.zeros((sh, sw), dtype=np.float32)
    core_mask = np.zeros((sh, sw), dtype=np.float32)
    for y_off in (-7.5 * ss, 7.5 * ss):
        apex_y = cy + y_off - 10.5 * ss
        wing_y = cy + y_off + 6.5 * ss
        wing_x = 18.5 * ss
        d_l = sdf_segment(xx, yy, cx - wing_x, wing_y, cx, apex_y)
        d_r = sdf_segment(xx, yy, cx, apex_y, cx + wing_x, wing_y)
        d = np.minimum(d_l, d_r)
        chev_mask = np.maximum(chev_mask, aa_fill(d - 4.0 * ss, aa=1.0))
        core_mask = np.maximum(core_mask, aa_fill(d - 1.6 * ss, aa=1.0))

    canvas = add_neon_glow(
        canvas,
        chev_mask,
        col["magenta"],
        glows=[(4.8 * ss, 0.78), (2.0 * ss, 0.90)],
        core_rgb=col["magenta"],
        core_alpha=1.0,
    )
    canvas = add_layer(canvas, core_mask, col["hot_pink_core"], alpha_scale=0.92)

    return save_asset("combo_badge_2", downsample_premultiplied(canvas, ss))


def build_combo_badge_3():
    """Tier 3: Violet Star (96x96)."""
    w, h = ASSETS["combo_badge_3"]
    ss = STYLE["typing_ui"]["supersample"]
    col = STYLE["typing_ui"]["colors"]
    sw, sh = w * ss, h * ss
    xx, yy = make_grid(sw, sh)
    cx, cy = sw * 0.5, sh * 0.5

    canvas = _badge_backing(xx, yy, cx, cy, ss, col["violet"], sides=10, angle_off=math.pi / 10.0)

    # Crisp 5-point electric violet star
    outer_r = 25.5 * ss
    inner_r = 10.8 * ss
    verts = []
    for i in range(10):
        ang = -math.pi * 0.5 + i * (math.pi / 5.0)
        rad = outer_r if (i % 2 == 0) else inner_r
        verts.append((cx + math.cos(ang) * rad, cy + math.sin(ang) * rad))

    star_mask = aa_fill(sdf_polygon(xx, yy, verts), aa=1.0)
    canvas = add_neon_glow(
        canvas,
        star_mask,
        col["violet"],
        glows=[(5.0 * ss, 0.82), (2.0 * ss, 0.95)],
        core_rgb=col["violet"],
        core_alpha=1.0,
    )

    # Bright lavender-white faceted inner star
    inner_verts = [
        (cx + (vx - cx) * 0.58, cy + (vy - cy) * 0.58) for vx, vy in verts
    ]
    inner_star = aa_fill(sdf_polygon(xx, yy, inner_verts), aa=1.0)
    lavender = (0.82, 0.68, 1.0)
    canvas = add_layer(canvas, inner_star, lavender, alpha_scale=0.92)

    center_dot = aa_fill(np.hypot(xx - cx, yy - cy) - 4.2 * ss, aa=1.0)
    canvas = add_layer(canvas, center_dot, col["white_cool"], alpha_scale=0.95)

    return save_asset("combo_badge_3", downsample_premultiplied(canvas, ss))


def build_combo_badge_4():
    """Tier 4: Hot-Pink Flame (96x96)."""
    w, h = ASSETS["combo_badge_4"]
    ss = STYLE["typing_ui"]["supersample"]
    col = STYLE["typing_ui"]["colors"]
    sw, sh = w * ss, h * ss
    xx, yy = make_grid(sw, sh)
    cx, cy = sw * 0.5, sh * 0.5

    canvas = _badge_backing(xx, yy, cx, cy, ss, col["hot_pink"], sides=12, angle_off=0.0)

    # Stylized 3-tongue synthwave flame polygon (bold silhouette for 48 px legibility)
    flame_pts = [
        (0.0, -26.0),
        (5.5, -14.0),
        (11.0, -18.5),
        (13.5, -7.0),
        (20.5, -9.5),
        (19.5, 4.0),
        (15.5, 16.0),
        (7.0, 23.0),
        (0.0, 24.5),
        (-7.0, 23.0),
        (-15.5, 16.0),
        (-19.5, 4.0),
        (-20.5, -9.5),
        (-13.5, -7.0),
        (-11.0, -18.5),
        (-5.5, -14.0),
    ]
    verts = [(cx + px * ss, cy + py * ss) for px, py in flame_pts]
    flame_mask = aa_fill(sdf_polygon(xx, yy, verts), aa=1.0)

    canvas = add_neon_glow(
        canvas,
        flame_mask,
        col["hot_pink"],
        glows=[(5.2 * ss, 0.85), (2.2 * ss, 0.95)],
        core_rgb=col["hot_pink"],
        core_alpha=1.0,
    )

    # Incandescent inner flame tongue
    inner_pts = [
        (0.0, -12.0),
        (5.0, -2.0),
        (9.5, 5.5),
        (8.0, 14.5),
        (0.0, 19.0),
        (-8.0, 14.5),
        (-9.5, 5.5),
        (-5.0, -2.0),
    ]
    inner_verts = [(cx + px * ss, cy + py * ss) for px, py in inner_pts]
    inner_mask = aa_fill(sdf_polygon(xx, yy, inner_verts), aa=1.0)
    canvas = add_layer(canvas, inner_mask, col["hot_pink_core"], alpha_scale=0.92)

    hot_core = aa_fill(
        np.hypot((xx - cx) * 1.15, (yy - (cy + 9.0 * ss)) * 0.85) - 5.2 * ss, aa=1.0
    )
    canvas = add_layer(canvas, hot_core, col["white_pure"], alpha_scale=0.92)

    return save_asset("combo_badge_4", downsample_premultiplied(canvas, ss))


def build_combo_badge_5():
    """Tier 5: White-Gold Crown Burst (96x96)."""
    w, h = ASSETS["combo_badge_5"]
    ss = STYLE["typing_ui"]["supersample"]
    col = STYLE["typing_ui"]["colors"]
    sw, sh = w * ss, h * ss
    xx, yy = make_grid(sw, sh)
    cx, cy = sw * 0.5, sh * 0.5

    canvas = _badge_backing(xx, yy, cx, cy, ss, col["gold_bright"], sides=16, angle_off=0.0)

    # Radiant 12-ray sunburst behind the crown
    burst_mask = np.zeros((sh, sw), dtype=np.float32)
    for i in range(12):
        ang = i * (2.0 * math.pi / 12.0)
        r_len = (31.5 if i % 2 == 0 else 25.0) * ss
        d = sdf_segment(
            xx,
            yy,
            cx + math.cos(ang) * (10.0 * ss),
            cy + math.sin(ang) * (10.0 * ss),
            cx + math.cos(ang) * r_len,
            cy + math.sin(ang) * r_len,
        )
        burst_mask = np.maximum(burst_mask, aa_fill(d - 1.45 * ss, aa=1.0))

    canvas = add_neon_glow(
        canvas,
        burst_mask * 0.85,
        col["gold_bright"],
        glows=[(4.0 * ss, 0.72), (1.8 * ss, 0.85)],
        core_rgb=col["gold_white"],
        core_alpha=0.85,
    )

    # Bold 3-peak crown silhouette (with base band)
    crown_pts = [
        (-21.0, 15.0),
        (-24.0, -10.5),
        (-11.0, 1.5),
        (0.0, -17.5),
        (11.0, 1.5),
        (24.0, -10.5),
        (21.0, 15.0),
    ]
    crown_verts = [(cx + px * ss, cy + py * ss) for px, py in crown_pts]
    crown_mask = aa_fill(sdf_polygon(xx, yy, crown_verts), aa=1.0)

    # Base band bar underneath crown
    band_sdf = sdf_rounded_box(xx, yy, cx, cy + 18.5 * ss, 20.5 * ss, 2.8 * ss, 1.5 * ss)
    band_mask = aa_fill(band_sdf, aa=1.0)
    full_crown = np.clip(np.maximum(crown_mask, band_mask), 0.0, 1.0)

    canvas = add_neon_glow(
        canvas,
        full_crown,
        col["gold_bright"],
        glows=[(5.0 * ss, 0.88), (2.2 * ss, 0.95)],
        core_rgb=col["gold_bright"],
        core_alpha=1.0,
    )

    # Bright white-gold inner crown highlight + glowing peak orbs
    inner_crown_verts = [
        (cx + (vx - cx) * 0.72, cy + 2.0 * ss + (vy - cy) * 0.72)
        for vx, vy in crown_verts
    ]
    inner_crown = aa_fill(sdf_polygon(xx, yy, inner_crown_verts), aa=1.0)
    canvas = add_layer(canvas, inner_crown, col["gold_white"], alpha_scale=0.95)

    for px, py, pr in [(-24.0, -13.0, 3.0), (0.0, -20.5, 3.6), (24.0, -13.0, 3.0)]:
        orb = aa_fill(np.hypot(xx - (cx + px * ss), yy - (cy + py * ss)) - pr * ss, aa=1.0)
        canvas = add_layer(canvas, orb, col["white_pure"], alpha_scale=1.0)

    return save_asset("combo_badge_5", downsample_premultiplied(canvas, ss))


# ---------------------------------------------------------------------------
# 1x Contact Sheet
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
    "K": ("10001", "10010", "10100", "11000", "10100", "10010", "10001"),
    "L": ("10000", "10000", "10000", "10000", "10000", "10000", "11111"),
    "M": ("10001", "11011", "10101", "10001", "10001", "10001", "10001"),
    "N": ("10001", "11001", "10101", "10011", "10001", "10001", "10001"),
    "O": ("01110", "10001", "10001", "10001", "10001", "10001", "01110"),
    "P": ("11110", "10001", "10001", "11110", "10000", "10000", "10000"),
    "R": ("11110", "10001", "10001", "11110", "10100", "10010", "10001"),
    "S": ("01111", "10000", "10000", "01110", "00001", "00001", "11110"),
    "T": ("11111", "00100", "00100", "00100", "00100", "00100", "00100"),
    "U": ("10001", "10001", "10001", "10001", "10001", "10001", "01110"),
    "V": ("10001", "10001", "10001", "10001", "10001", "01010", "00100"),
    "W": ("10001", "10001", "10001", "10001", "10101", "11011", "10001"),
    "X": ("10001", "01010", "00100", "00100", "00100", "01010", "10001"),
    "Y": ("10001", "01010", "00100", "00100", "00100", "00100", "00100"),
    "0": ("01110", "10001", "10011", "10101", "11001", "10001", "01110"),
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
    """Render all 12 Typing Mode UI assets at 1x on a dark background."""
    cs = STYLE["contact_sheet"] if "contact_sheet" in STYLE else STYLE["typing_ui"]["contact_sheet"]
    w, h = cs["width"], cs["height"]
    canvas = np.zeros((h, w, 4), dtype=np.uint8)
    canvas[:, :] = cs["bg_rgba"]

    draw_text(canvas, 32, 20, "TYPING MODE UI ART KIT - 1X CONTACT SHEET", cs["label_rgba"], scale=2)

    # Row 1: letterbox_bar (1280x96) at 1x
    y_lb = 56
    draw_text(canvas, 32, y_lb, "LETTERBOX_BAR 1280X96", cs["sub_rgba"], scale=1)
    alpha_blit(canvas, RENDER_CACHE["letterbox_bar"], 32, y_lb + 14)

    # Row 2: ticker_frame (512x96), caret (8x48), glyph_shot (40x40), lock_reticle (96x96), deflect_ring (128x128)
    y_r2 = 186
    draw_text(canvas, 32, y_r2, "TICKER_FRAME 512X96", cs["sub_rgba"], scale=1)
    alpha_blit(canvas, RENDER_CACHE["ticker_frame"], 32, y_r2 + 16)

    draw_text(canvas, 576, y_r2, "CARET 8X48", cs["sub_rgba"], scale=1)
    alpha_blit(canvas, RENDER_CACHE["caret"], 604, y_r2 + 40)

    draw_text(canvas, 680, y_r2, "GLYPH_SHOT 40X40", cs["sub_rgba"], scale=1)
    alpha_blit(canvas, RENDER_CACHE["glyph_shot"], 716, y_r2 + 44)

    draw_text(canvas, 840, y_r2, "LOCK_RETICLE 96X96", cs["sub_rgba"], scale=1)
    alpha_blit(canvas, RENDER_CACHE["lock_reticle"], 864, y_r2 + 16)

    draw_text(canvas, 1040, y_r2, "DEFLECT_RING 128X128", cs["sub_rgba"], scale=1)
    alpha_blit(canvas, RENDER_CACHE["deflect_ring"], 1064, y_r2 + 14)

    # Row 3: combo_badge_1..5 (96x96 each) at 1x
    y_r3 = 348
    draw_text(canvas, 32, y_r3, "COMBO_BADGE_1..5 96X96", cs["sub_rgba"], scale=1)
    for idx in range(1, 6):
        key = f"combo_badge_{idx}"
        bx = 32 + (idx - 1) * 144
        alpha_blit(canvas, RENDER_CACHE[key], bx, y_r3 + 16)
        draw_text(canvas, bx + 20, y_r3 + 118, f"TIER {idx}", cs["label_rgba"], scale=1)

    # Row 4: iris_vignette (1280x720) at 1x over a faint synthwave grid so transparency is visible
    y_r4 = 508
    draw_text(canvas, 32, y_r4, "IRIS_VIGNETTE 1280X720 OVER GRID", cs["sub_rgba"], scale=1)
    vx, vy = 32, y_r4 + 16
    canvas[vy : vy + 720, vx : vx + 1280] = (28, 18, 56, 255)
    for gx in range(0, 1280, 40):
        canvas[vy : vy + 720, vx + gx : vx + gx + 1] = (46, 84, 120, 255)
    for gy in range(0, 720, 40):
        canvas[vy + gy : vy + gy + 1, vx : vx + 1280] = (46, 84, 120, 255)
    alpha_blit(canvas, RENDER_CACHE["iris_vignette"], vx, vy)

    out_path = os.path.join(OUT_DIR, CONTACT_SHEET_NAME + ".png")
    write_png(out_path, canvas)
    print(f"typing_ui rendered {CONTACT_SHEET_NAME} ({w}x{h}) -> {out_path}", flush=True)
    return canvas


BUILDERS = {
    "ticker_frame": build_ticker_frame,
    "caret": build_caret,
    "glyph_shot": build_glyph_shot,
    "deflect_ring": build_deflect_ring,
    "lock_reticle": build_lock_reticle,
    "letterbox_bar": build_letterbox_bar,
    "iris_vignette": build_iris_vignette,
    "combo_badge_1": build_combo_badge_1,
    "combo_badge_2": build_combo_badge_2,
    "combo_badge_3": build_combo_badge_3,
    "combo_badge_4": build_combo_badge_4,
    "combo_badge_5": build_combo_badge_5,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    for fn in BUILDERS.values():
        fn()
    build_contact_sheet()


if __name__ == "__main__":
    main()
