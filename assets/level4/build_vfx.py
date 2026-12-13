"""Procedural Cel Shock (toon) hit VFX flipbook strips for Level 4 (ART-L4VFX).

Generates six deterministic comic/toon-style VFX strips (thick black outlines,
flat cel shading, saturated hot pink / sunny yellow / cyan / violet fills,
comic 'POW' star silhouettes, ink splats, and additive-friendly bright cores)
plus an enlarged dark-background contact sheet:
  - explosion_small_strip8.png   (512x64,   8 frames of 64x64)
  - explosion_large_strip10.png  (1280x128, 10 frames of 128x128)
  - impact_spark_strip4.png      (128x32,   4 frames of 32x32)
  - smoke_puff_strip6.png        (384x64,   6 frames of 64x64)
  - shockwave_ring_strip6.png    (768x128,  6 frames of 128x128)
  - muzzle_flash_strip3.png      (96x32,    3 frames of 32x32)
  - vfx_contact.png              (enlarged contact sheet on dark background)

Uses numpy + stdlib only (no Blender scene render needed), so it runs quickly
under either Blender's bundled Python or any Python 3 environment with numpy:
    blender -b --factory-startup -noaudio -P assets/level4/build_vfx.py
"""
import math
import os
import random
import struct
import sys
import zlib

import numpy as np

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
SHARED_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "level1", "_shared"))
if SHARED_DIR not in sys.path:
    sys.path.insert(0, SHARED_DIR)
import level1_assets  # noqa: E402

OUT_DIR = os.environ.get("LEVEL4_OUT") or SCRIPT_DIR

SEED = 4421
SUPERSAMPLE = 3

ASSETS = {
    "explosion_small": {
        "filename": "explosion_small_strip8.png",
        "size": level1_assets.AREAS["fx"]["explosion_small"]["size"],
        "frames": level1_assets.AREAS["fx"]["explosion_small"]["frames"],
        "salt": 11,
    },
    "explosion_large": {
        "filename": "explosion_large_strip10.png",
        "size": level1_assets.AREAS["fx"]["explosion_large"]["size"],
        "frames": level1_assets.AREAS["fx"]["explosion_large"]["frames"],
        "salt": 23,
    },
    "impact_spark": {
        "filename": "impact_spark_strip4.png",
        "size": level1_assets.AREAS["fx"]["impact_spark"]["size"],
        "frames": level1_assets.AREAS["fx"]["impact_spark"]["frames"],
        "salt": 37,
    },
    "smoke_puff": {
        "filename": "smoke_puff_strip6.png",
        "size": level1_assets.AREAS["fx"]["smoke_puff"]["size"],
        "frames": level1_assets.AREAS["fx"]["smoke_puff"]["frames"],
        "salt": 51,
    },
    "shockwave_ring": {
        "filename": "shockwave_ring_strip6.png",
        "size": level1_assets.AREAS["fx"]["shockwave_ring"]["size"],
        "frames": level1_assets.AREAS["fx"]["shockwave_ring"]["frames"],
        "salt": 67,
    },
    "muzzle_flash": {
        "filename": "muzzle_flash_strip3.png",
        "size": level1_assets.AREAS["projectiles"]["muzzle_flash"]["size"],
        "frames": level1_assets.AREAS["projectiles"]["muzzle_flash"]["frames"],
        "salt": 83,
    },
}

CONTACT_SHEET_FILENAME = "vfx_contact.png"

STYLE = {
    "seed": SEED,
    "supersample": SUPERSAMPLE,
    "palette": {
        "ink": (12, 10, 22),
        "hot_pink": (255, 42, 138),
        "hot_pink_deep": (196, 16, 104),
        "sunny_yellow": (255, 224, 46),
        "yellow_warm": (255, 158, 20),
        "cyan": (22, 226, 255),
        "cyan_deep": (11, 139, 214),
        "violet": (157, 77, 255),
        "violet_deep": (76, 29, 149),
        "lavender": (222, 198, 255),
        "cream": (255, 249, 214),
        "white": (255, 255, 255),
    },
    "light_dir": (-0.65, -0.76),  # Upper-left comic key light in screen coords (+x right, +y down)
    "contact_sheet": {
        "bg_dark": (18, 14, 30, 255),
        "panel_bg": (28, 22, 46, 255),
        "panel_border": (10, 8, 18, 255),
        "cell_grid": (48, 38, 76, 255),
        "title_color": (255, 224, 46, 255),
        "label_color": (22, 226, 255, 255),
        "sub_color": (235, 230, 250, 255),
        "scales": {
            "explosion_large": 2,
            "shockwave_ring": 2,
            "explosion_small": 3,
            "smoke_puff": 3,
            "impact_spark": 4,
            "muzzle_flash": 4,
        },
    },
}

RENDER_CACHE = {}

# Compact 5x7 bitmap font for contact-sheet labels
_FONT_5X7 = {
    "A": ("01110", "10001", "10001", "11111", "10001", "10001", "10001"),
    "B": ("11110", "10001", "10001", "11110", "10001", "10001", "11110"),
    "C": ("01110", "10001", "10000", "10000", "10000", "10001", "01110"),
    "D": ("11100", "10010", "10001", "10001", "10001", "10010", "11100"),
    "E": ("11111", "10000", "10000", "11110", "10000", "10000", "11111"),
    "F": ("11111", "10000", "10000", "11110", "10000", "10000", "10000"),
    "G": ("01110", "10001", "10000", "10111", "10001", "10001", "01110"),
    "H": ("10001", "10001", "10001", "11111", "10001", "10001", "10001"),
    "I": ("01110", "00100", "00100", "00100", "00100", "00100", "01110"),
    "J": ("00111", "00010", "00010", "00010", "10010", "10010", "01100"),
    "K": ("10001", "10010", "10100", "11000", "10100", "10010", "10001"),
    "L": ("10000", "10000", "10000", "10000", "10000", "10000", "11111"),
    "M": ("10001", "11011", "10101", "10101", "10001", "10001", "10001"),
    "N": ("10001", "11001", "10101", "10011", "10001", "10001", "10001"),
    "O": ("01110", "10001", "10001", "10001", "10001", "10001", "01110"),
    "P": ("11110", "10001", "10001", "11110", "10000", "10000", "10000"),
    "Q": ("01110", "10001", "10001", "10001", "10101", "10010", "01101"),
    "R": ("11110", "10001", "10001", "11110", "10100", "10010", "10001"),
    "S": ("01111", "10000", "10000", "01110", "00001", "00001", "11110"),
    "T": ("11111", "00100", "00100", "00100", "00100", "00100", "00100"),
    "U": ("10001", "10001", "10001", "10001", "10001", "10001", "01110"),
    "V": ("10001", "10001", "10001", "10001", "10001", "01010", "00100"),
    "W": ("10001", "10001", "10001", "10101", "10101", "11011", "10001"),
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
    "9": ("01110", "10001", "10001", "01111", "00001", "00010", "01100"),
    "-": ("00000", "00000", "00000", "11111", "00000", "00000", "00000"),
    "_": ("00000", "00000", "00000", "00000", "00000", "00000", "11111"),
    "(": ("00010", "00100", "01000", "01000", "01000", "00100", "00010"),
    ")": ("01000", "00100", "00010", "00010", "00010", "00100", "01000"),
    ":": ("00000", "00100", "00100", "00000", "00100", "00100", "00000"),
    " ": ("00000", "00000", "00000", "00000", "00000", "00000", "00000"),
}


# ---------------------------------------------------------------------------
# PNG I/O & Canvas Helpers (pure numpy + stdlib)
# ---------------------------------------------------------------------------

def _png_chunk(chunk_type, data):
    crc = zlib.crc32(chunk_type + data) & 0xFFFFFFFF
    return struct.pack(">I", len(data)) + chunk_type + data + struct.pack(">I", crc)


def write_png(path, arr):
    """Write an (H, W, 4) uint8 RGBA array as an 8-bit non-interlaced PNG."""
    h, w, c = arr.shape
    assert c == 4 and arr.dtype == np.uint8
    raw = bytearray()
    for y in range(h):
        raw.append(0)
        raw.extend(arr[y].tobytes())
    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    data = (
        b"\x89PNG\r\n\x1a\n"
        + _png_chunk(b"IHDR", ihdr)
        + _png_chunk(b"IDAT", zlib.compress(bytes(raw), 9))
        + _png_chunk(b"IEND", b"")
    )
    os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
    with open(path, "wb") as f:
        f.write(data)


def downsample_premultiplied(arr, factor):
    """Box-filter downsample an (H*f, W*f, 4) float32 [0..1] RGBA image."""
    if factor == 1:
        return np.clip(np.round(arr * 255.0), 0, 255).astype(np.uint8)
    h, w, _ = arr.shape
    nh, nw = h // factor, w // factor
    a = arr[:, :, 3:4]
    pm_rgb = arr[:, :, :3] * a
    pm_rgb = pm_rgb.reshape(nh, factor, nw, factor, 3).mean(axis=(1, 3))
    out_a = a.reshape(nh, factor, nw, factor, 1).mean(axis=(1, 3))
    safe_a = np.where(out_a > 1e-6, out_a, 1.0)
    out_rgb = np.where(out_a > 1e-6, pm_rgb / safe_a, 0.0)
    out = np.concatenate([np.clip(out_rgb, 0.0, 1.0), np.clip(out_a, 0.0, 1.0)], axis=2)
    return np.clip(np.round(out * 255.0), 0, 255).astype(np.uint8)


def pal(name):
    r, g, b = STYLE["palette"][name]
    return np.array([r / 255.0, g / 255.0, b / 255.0], dtype=np.float32)


def make_grid(size):
    """Return normalized [-1, 1] x, y coordinate grids for a square frame."""
    coords = (np.arange(size, dtype=np.float32) + 0.5) / float(size) * 2.0 - 1.0
    return np.meshgrid(coords, coords)


def smoothstep(edge0, edge1, x):
    t = np.clip((x - edge0) / max(edge1 - edge0, 1e-6), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def composite_layer(canvas, rgb, alpha):
    """Porter-Duff source-over composite rgb (3,) or (H,W,3) with alpha (H,W) onto canvas."""
    a = np.clip(alpha, 0.0, 1.0).astype(np.float32)
    if a.ndim == 2:
        a = a[:, :, None]
    if rgb.ndim == 1:
        rgb_img = np.broadcast_to(rgb[None, None, :], canvas[:, :, :3].shape)
    else:
        rgb_img = rgb
    dst_rgb = canvas[:, :, :3]
    dst_a = canvas[:, :, 3:4]
    out_a = a + dst_a * (1.0 - a)
    safe_a = np.where(out_a > 1e-6, out_a, 1.0)
    out_rgb = (rgb_img * a + dst_rgb * dst_a * (1.0 - a)) / safe_a
    canvas[:, :, :3] = np.where(out_a > 1e-6, out_rgb, 0.0)
    canvas[:, :, 3:4] = out_a


def sdf_to_alpha(sdf, aa_px):
    """Convert signed distance (negative inside) to clean anti-aliased alpha."""
    return 1.0 - smoothstep(-aa_px, aa_px, sdf)


# ---------------------------------------------------------------------------
# 2D Signed Distance Field Primitives (Comic / Cel Shock Shapes)
# ---------------------------------------------------------------------------

def sdf_circle(x, y, cx, cy, r):
    return np.hypot(x - cx, y - cy) - r


def sdf_ellipse(x, y, cx, cy, rx, ry, angle=0.0):
    dx = x - cx
    dy = y - cy
    ca, sa = math.cos(angle), math.sin(angle)
    lx = dx * ca + dy * sa
    ly = -dx * sa + dy * ca
    # Approximate Euclidean distance for ellipses
    k0 = np.hypot(lx / max(rx, 1e-5), ly / max(ry, 1e-5))
    k1 = np.hypot(lx / max(rx * rx, 1e-5), ly / max(ry * ry, 1e-5))
    return np.where(k1 > 1e-6, k0 * (k0 - 1.0) / k1, -min(rx, ry))


def sdf_polygon(x, y, vertices):
    """Exact signed distance to a 2D simple polygon (CCW or CW vertices)."""
    n = len(vertices)
    d2 = np.full_like(x, 1e9, dtype=np.float32)
    inside = np.zeros_like(x, dtype=bool)
    for i in range(n):
        x0, y0 = vertices[i]
        x1, y1 = vertices[(i + 1) % n]
        ex = x1 - x0
        ey = y1 - y0
        wx = x - x0
        wy = y - y0
        denom = ex * ex + ey * ey
        t = np.clip((wx * ex + wy * ey) / max(denom, 1e-8), 0.0, 1.0)
        bx = wx - ex * t
        by = wy - ey * t
        d2 = np.minimum(d2, bx * bx + by * by)
        cond = ((y0 <= y) & (y < y1)) | ((y1 <= y) & (y < y0))
        x_int = x0 + (y - y0) * ex / (ey if abs(ey) > 1e-8 else 1e-8)
        inside ^= cond & (x < x_int)
    dist = np.sqrt(d2)
    return np.where(inside, -dist, dist)


def star_vertices(cx, cy, points, r_outer, r_inner, rot=0.0, jitter=None):
    """Build a comic 'POW' star polygon with alternating outer/inner vertices."""
    verts = []
    step = math.pi / points
    for i in range(points * 2):
        ang = rot + i * step
        base_r = r_outer if (i % 2 == 0) else r_inner
        if jitter is not None:
            r = base_r * jitter[i % len(jitter)]
        else:
            r = base_r
        verts.append((cx + math.cos(ang) * r, cy + math.sin(ang) * r))
    return verts


def sdf_segment(x, y, x0, y0, x1, y1, r0, r1=None):
    """Signed distance to a tapered capsule/spike from (x0,y0) to (x1,y1)."""
    if r1 is None:
        r1 = r0
    ex = x1 - x0
    ey = y1 - y0
    wx = x - x0
    wy = y - y0
    denom = max(ex * ex + ey * ey, 1e-8)
    t = np.clip((wx * ex + wy * ey) / denom, 0.0, 1.0)
    dist = np.hypot(wx - ex * t, wy - ey * t)
    rad = r0 * (1.0 - t) + r1 * t
    return dist - rad


def sdf_ring(x, y, cx, cy, radius, half_width):
    return np.abs(np.hypot(x - cx, y - cy) - radius) - half_width


def sdf_arc(x, y, cx, cy, radius, half_width, a_start, a_end):
    """Signed distance to a circular arc segment."""
    dx = x - cx
    dy = y - cy
    ang = np.arctan2(dy, dx)
    mid = 0.5 * (a_start + a_end)
    half_span = 0.5 * (a_end - a_start)
    # Wrap angle difference into [-pi, pi]
    diff = (ang - mid + math.pi) % (2.0 * math.pi) - math.pi
    clamped = np.clip(diff, -half_span, half_span) + mid
    px = cx + np.cos(clamped) * radius
    py = cy + np.sin(clamped) * radius
    return np.hypot(x - px, y - py) - half_width


def paint_cel_shape(canvas, sdf, x, y, cx, cy, fill_key, shadow_key=None,
                    outline_w=0.06, aa_px=0.015, alpha_mul=1.0,
                    shadow_shift=0.18, ink_key="ink"):
    """Paint a flat cel-shaded shape with a thick black comic outline."""
    if alpha_mul <= 0.0:
        return
    if outline_w > 0.0:
        out_a = sdf_to_alpha(sdf - outline_w, aa_px) * alpha_mul
        composite_layer(canvas, pal(ink_key), out_a)

    fill_a = sdf_to_alpha(sdf, aa_px) * alpha_mul
    if shadow_key is not None:
        lx, ly = STYLE["light_dir"]
        # Flat 2-tone cel shading band based on direction from shape center
        proj = (x - cx) * (-lx) + (y - cy) * (-ly)
        in_shadow = proj > shadow_shift
        fill_rgb = np.where(in_shadow[:, :, None], pal(shadow_key), pal(fill_key))
        composite_layer(canvas, fill_rgb, fill_a)
    else:
        composite_layer(canvas, pal(fill_key), fill_a)


def paint_ink_splats(canvas, x, y, splats, outline_w, aa_px, alpha_mul):
    """Paint comic ink splat droplets with thick outlines."""
    if alpha_mul <= 0.0 or not splats:
        return
    for sx, sy, sr, stretch, ang, col_key in splats:
        d = sdf_ellipse(x, y, sx, sy, sr * stretch, sr, ang)
        paint_cel_shape(
            canvas, d, x, y, sx, sy, col_key,
            shadow_key=None, outline_w=outline_w, aa_px=aa_px, alpha_mul=alpha_mul,
        )


def apply_frame_alpha_scale(canvas, scale):
    """Scale overall frame alpha cleanly (for final fade frames)."""
    if scale >= 0.999:
        return
    canvas[:, :, 3] = np.clip(canvas[:, :, 3] * scale, 0.0, 1.0)


def _clamp_corners_clear(arr):
    """Guarantee all 4 corner pixels of a rendered frame are strictly transparent."""
    arr[0, 0] = 0
    arr[0, -1] = 0
    arr[-1, 0] = 0
    arr[-1, -1] = 0
    return arr


# ---------------------------------------------------------------------------
# Strip Builders (All deterministic, centred per frame, grow -> peak -> fade)
# ---------------------------------------------------------------------------

def build_explosion_small():
    """512x64 (8 frames of 64x64): small comic 'POW' star burst + ink splats."""
    spec = ASSETS["explosion_small"]
    fw = spec["size"][0] // spec["frames"]
    fh = spec["size"][1]
    ss = STYLE["supersample"]
    hi = fw * ss
    x, y = make_grid(hi)
    aa = 2.0 / hi
    rng = random.Random(SEED + spec["salt"])

    outer_jit = [rng.uniform(0.86, 1.14) for _ in range(16)]
    inner_jit = [rng.uniform(0.88, 1.12) for _ in range(14)]
    splat_dirs = [rng.uniform(0.0, 2.0 * math.pi) for _ in range(6)]
    splat_speeds = [rng.uniform(0.75, 1.05) for _ in range(6)]
    splat_cols = ["hot_pink", "sunny_yellow", "cyan", "violet", "hot_pink", "sunny_yellow"]
    puff_angles = [i * (2.0 * math.pi / 5.0) + rng.uniform(-0.2, 0.2) for i in range(5)]

    frames = []
    # 8 frames: small -> grow -> peak (f2-f3) -> break into puffs -> nearly transparent (f7)
    for fi in range(spec["frames"]):
        canvas = np.zeros((hi, hi, 4), dtype=np.float32)
        t = fi / float(spec["frames"] - 1)
        rot = fi * 0.14

        if fi == 0:
            # Small tight initial flash star
            verts = star_vertices(0.0, 0.0, 6, 0.30, 0.14, rot=0.2, jitter=inner_jit)
            paint_cel_shape(canvas, sdf_polygon(x, y, verts), x, y, 0.0, 0.0,
                            "sunny_yellow", outline_w=0.075, aa_px=aa)
            paint_cel_shape(canvas, sdf_circle(x, y, 0.0, 0.0, 0.13), x, y, 0.0, 0.0,
                            "white", outline_w=0.0, aa_px=aa)

        elif fi in (1, 2, 3):
            # Grow to bold comic POW star peak
            scale = (0.58, 0.80, 0.86)[fi - 1]
            # Flying comic ink splats
            splats = []
            n_splats = (2, 4, 6)[fi - 1]
            for i in range(n_splats):
                ang = splat_dirs[i]
                dist = (0.42 + 0.14 * fi) * splat_speeds[i]
                dist = min(dist, 0.80)
                sr = 0.055 if fi < 3 else 0.065
                splats.append((math.cos(ang) * dist, math.sin(ang) * dist, sr, 1.45, ang, splat_cols[i]))
            paint_ink_splats(canvas, x, y, splats, outline_w=0.045, aa_px=aa, alpha_mul=1.0)

            # Outer hot-pink POW star
            outer_v = star_vertices(0.0, 0.0, 8, scale * 0.92, scale * 0.44, rot=rot, jitter=outer_jit)
            paint_cel_shape(canvas, sdf_polygon(x, y, outer_v), x, y, 0.0, 0.0,
                            "hot_pink", shadow_key="hot_pink_deep", outline_w=0.075,
                            aa_px=aa, shadow_shift=0.14)
            # Inner sunny-yellow star
            mid_v = star_vertices(0.0, 0.0, 7, scale * 0.66, scale * 0.32, rot=-rot + 0.3, jitter=inner_jit)
            paint_cel_shape(canvas, sdf_polygon(x, y, mid_v), x, y, 0.0, 0.0,
                            "sunny_yellow", shadow_key="yellow_warm", outline_w=0.055,
                            aa_px=aa, shadow_shift=0.16)
            # Additive-friendly blazing white core
            core_r = scale * (0.34 if fi < 3 else 0.30)
            paint_cel_shape(canvas, sdf_circle(x, y, 0.0, 0.0, core_r), x, y, 0.0, 0.0,
                            "white", outline_w=0.0, aa_px=aa)

        elif fi in (4, 5):
            # Transition into billowing comic puffs + receding star spikes
            alpha = 0.86 if fi == 4 else 0.58
            spread = 0.30 if fi == 4 else 0.42
            puff_r = 0.27 if fi == 4 else 0.23
            d_cloud = np.full_like(x, 1e9)
            for idx, ang in enumerate(puff_angles):
                px = math.cos(ang) * spread
                py = math.sin(ang) * spread
                r_i = puff_r * (1.08 if idx % 2 == 0 else 0.92)
                d_cloud = np.minimum(d_cloud, sdf_circle(x, y, px, py, r_i))
            if fi == 4:
                d_cloud = np.minimum(d_cloud, sdf_circle(x, y, 0.0, 0.0, 0.28))
            col_fill = "hot_pink" if fi == 4 else "violet"
            col_shad = "hot_pink_deep" if fi == 4 else "violet_deep"
            paint_cel_shape(canvas, d_cloud, x, y, 0.0, 0.0, col_fill,
                            shadow_key=col_shad, outline_w=0.07, aa_px=aa, shadow_shift=0.12)
            # Inner yellow spark core fading
            if fi == 4:
                mid_v = star_vertices(0.0, 0.0, 6, 0.38, 0.16, rot=rot, jitter=inner_jit)
                paint_cel_shape(canvas, sdf_polygon(x, y, mid_v), x, y, 0.0, 0.0,
                                "sunny_yellow", outline_w=0.045, aa_px=aa)
                paint_cel_shape(canvas, sdf_circle(x, y, 0.0, 0.0, 0.16), x, y, 0.0, 0.0,
                                "cream", outline_w=0.0, aa_px=aa)
            else:
                paint_cel_shape(canvas, sdf_circle(x, y, 0.0, 0.0, 0.15), x, y, 0.0, 0.0,
                                "sunny_yellow", outline_w=0.04, aa_px=aa, alpha_mul=0.85)
            # Flying droplets
            splats = []
            for i in range(4):
                ang = splat_dirs[i]
                dist = min(0.68 + 0.08 * (fi - 4), 0.78)
                splats.append((math.cos(ang) * dist, math.sin(ang) * dist, 0.048, 1.3, ang, splat_cols[i]))
            paint_ink_splats(canvas, x, y, splats, outline_w=0.04, aa_px=aa, alpha_mul=0.9)
            apply_frame_alpha_scale(canvas, alpha)

        else:
            # Frames 6 & 7: dissipating puffs -> nearly transparent
            alpha = 0.34 if fi == 6 else 0.16
            spread = 0.48 if fi == 6 else 0.50
            puff_r = 0.17 if fi == 6 else 0.12
            for idx, ang in enumerate(puff_angles):
                px = math.cos(ang) * spread
                py = math.sin(ang) * spread
                col = "violet" if idx % 2 == 0 else "cyan"
                d = sdf_circle(x, y, px, py, puff_r)
                paint_cel_shape(canvas, d, x, y, px, py, col,
                                outline_w=0.055, aa_px=aa)
            apply_frame_alpha_scale(canvas, alpha)

        frame_u8 = _clamp_corners_clear(downsample_premultiplied(canvas, ss))
        frames.append(frame_u8)

    strip = np.concatenate(frames, axis=1)
    assert strip.shape == (fh, spec["size"][0], 4)
    out_path = os.path.join(OUT_DIR, spec["filename"])
    write_png(out_path, strip)
    RENDER_CACHE["explosion_small"] = strip
    print(f"level4 vfx rendered {spec['filename']} ({strip.shape[1]}x{strip.shape[0]})", flush=True)
    return strip


def build_explosion_large():
    """1280x128 (10 frames of 128x128): big multi-layer comic 'POW!' explosion."""
    spec = ASSETS["explosion_large"]
    fw = spec["size"][0] // spec["frames"]
    fh = spec["size"][1]
    ss = STYLE["supersample"]
    hi = fw * ss
    x, y = make_grid(hi)
    aa = 2.0 / hi
    rng = random.Random(SEED + spec["salt"])

    outer_jit = [rng.uniform(0.84, 1.16) for _ in range(20)]
    mid_jit = [rng.uniform(0.86, 1.14) for _ in range(16)]
    splat_dirs = [i * (2.0 * math.pi / 8.0) + rng.uniform(-0.18, 0.18) for i in range(8)]
    splat_speeds = [rng.uniform(0.82, 1.05) for _ in range(8)]
    splat_cols = ["cyan", "hot_pink", "sunny_yellow", "violet"] * 2
    cloud_angles = [i * (2.0 * math.pi / 6.0) + rng.uniform(-0.15, 0.15) for i in range(6)]

    frames = []
    for fi in range(spec["frames"]):
        canvas = np.zeros((hi, hi, 4), dtype=np.float32)
        rot = fi * 0.11

        if fi == 0:
            # Compact blazing comic flash core
            v0 = star_vertices(0.0, 0.0, 8, 0.27, 0.12, rot=0.1, jitter=mid_jit)
            paint_cel_shape(canvas, sdf_polygon(x, y, v0), x, y, 0.0, 0.0,
                            "sunny_yellow", outline_w=0.055, aa_px=aa)
            paint_cel_shape(canvas, sdf_circle(x, y, 0.0, 0.0, 0.13), x, y, 0.0, 0.0,
                            "white", outline_w=0.0, aa_px=aa)

        elif fi in (1, 2, 3):
            # Explosive growth to peak POW! blast
            scale = (0.52, 0.78, 0.90)[fi - 1]
            # Outer cyan shock ring on frames 2-3
            if fi >= 2:
                ring_r = 0.66 if fi == 2 else 0.78
                d_ring = sdf_ring(x, y, 0.0, 0.0, ring_r, 0.032)
                paint_cel_shape(canvas, d_ring, x, y, 0.0, 0.0, "cyan",
                                outline_w=0.038, aa_px=aa, alpha_mul=0.92)

            # Chunky flying ink splats
            splats = []
            for i in range(4 + fi * 2 if fi < 3 else 8):
                ang = splat_dirs[i]
                dist = min((0.38 + 0.16 * fi) * splat_speeds[i], 0.84)
                sr = 0.042 + 0.008 * fi
                splats.append((math.cos(ang) * dist, math.sin(ang) * dist, sr, 1.55, ang, splat_cols[i]))
            paint_ink_splats(canvas, x, y, splats, outline_w=0.036, aa_px=aa, alpha_mul=1.0)

            # Outer hot-pink 10-point POW star
            outer_v = star_vertices(0.0, 0.0, 10, scale * 0.92, scale * 0.45, rot=rot, jitter=outer_jit)
            paint_cel_shape(canvas, sdf_polygon(x, y, outer_v), x, y, 0.0, 0.0,
                            "hot_pink", shadow_key="hot_pink_deep", outline_w=0.06,
                            aa_px=aa, shadow_shift=0.14)
            # Mid sunny-yellow 8-point star
            mid_v = star_vertices(0.0, 0.0, 8, scale * 0.68, scale * 0.34, rot=-rot + 0.25, jitter=mid_jit)
            paint_cel_shape(canvas, sdf_polygon(x, y, mid_v), x, y, 0.0, 0.0,
                            "sunny_yellow", shadow_key="yellow_warm", outline_w=0.048,
                            aa_px=aa, shadow_shift=0.16)
            # Hot white-cream core
            core_v = star_vertices(0.0, 0.0, 6, scale * 0.40, scale * 0.24, rot=rot * 1.4)
            paint_cel_shape(canvas, sdf_polygon(x, y, core_v), x, y, 0.0, 0.0,
                            "white", outline_w=0.0, aa_px=aa)

        elif fi in (4, 5, 6):
            # Peak-to-billow comic cloud expansion
            idx_b = fi - 4
            alpha = (0.94, 0.80, 0.62)[idx_b]
            spread = (0.32, 0.42, 0.50)[idx_b]
            puff_r = (0.31, 0.28, 0.24)[idx_b]

            # Receding outer POW spikes on frame 4
            if fi == 4:
                outer_v = star_vertices(0.0, 0.0, 10, 0.84, 0.42, rot=rot, jitter=outer_jit)
                paint_cel_shape(canvas, sdf_polygon(x, y, outer_v), x, y, 0.0, 0.0,
                                "yellow_warm", outline_w=0.052, aa_px=aa, alpha_mul=0.9)

            # Billowing cel-shaded comic smoke/fire lobes
            d_cloud = np.full_like(x, 1e9)
            for idx, ang in enumerate(cloud_angles):
                px = math.cos(ang) * spread
                py = math.sin(ang) * spread
                r_i = puff_r * (1.10 if idx % 2 == 0 else 0.90)
                d_cloud = np.minimum(d_cloud, sdf_circle(x, y, px, py, r_i))
            if fi <= 5:
                d_cloud = np.minimum(d_cloud, sdf_circle(x, y, 0.0, 0.0, 0.30 - 0.06 * idx_b))
            fill_c = ("hot_pink", "violet", "violet")[idx_b]
            shad_c = ("hot_pink_deep", "violet_deep", "violet_deep")[idx_b]
            paint_cel_shape(canvas, d_cloud, x, y, 0.0, 0.0, fill_c,
                            shadow_key=shad_c, outline_w=0.058, aa_px=aa, shadow_shift=0.14)

            # Bright inner flash fading out
            inner_r = (0.34, 0.24, 0.14)[idx_b]
            inner_v = star_vertices(0.0, 0.0, 7, inner_r, inner_r * 0.48, rot=-rot)
            paint_cel_shape(canvas, sdf_polygon(x, y, inner_v), x, y, 0.0, 0.0,
                            "sunny_yellow" if fi < 6 else "cyan",
                            outline_w=0.036, aa_px=aa, alpha_mul=0.95 - 0.15 * idx_b)
            if fi <= 5:
                paint_cel_shape(canvas, sdf_circle(x, y, 0.0, 0.0, inner_r * 0.48), x, y, 0.0, 0.0,
                                "cream", outline_w=0.0, aa_px=aa)

            # Flying splat droplets
            splats = []
            for i in range(6):
                ang = splat_dirs[i]
                dist = min(0.68 + 0.06 * idx_b, 0.84)
                sr = 0.048 - 0.008 * idx_b
                splats.append((math.cos(ang) * dist, math.sin(ang) * dist, sr, 1.35, ang, splat_cols[i]))
            paint_ink_splats(canvas, x, y, splats, outline_w=0.032, aa_px=aa, alpha_mul=0.9)
            apply_frame_alpha_scale(canvas, alpha)

        else:
            # Frames 7, 8, 9: separating comic puffs fading to nearly transparent
            idx_f = fi - 7
            alpha = (0.44, 0.26, 0.13)[idx_f]
            spread = (0.54, 0.57, 0.58)[idx_f]
            puff_r = (0.19, 0.14, 0.10)[idx_f]
            for idx, ang in enumerate(cloud_angles):
                px = math.cos(ang) * spread
                py = math.sin(ang) * spread
                col = ("violet", "hot_pink", "cyan")[idx % 3]
                d = sdf_circle(x, y, px, py, puff_r)
                paint_cel_shape(canvas, d, x, y, px, py, col,
                                outline_w=0.045, aa_px=aa)
            apply_frame_alpha_scale(canvas, alpha)

        frame_u8 = _clamp_corners_clear(downsample_premultiplied(canvas, ss))
        frames.append(frame_u8)

    strip = np.concatenate(frames, axis=1)
    assert strip.shape == (fh, spec["size"][0], 4)
    out_path = os.path.join(OUT_DIR, spec["filename"])
    write_png(out_path, strip)
    RENDER_CACHE["explosion_large"] = strip
    print(f"level4 vfx rendered {spec['filename']} ({strip.shape[1]}x{strip.shape[0]})", flush=True)
    return strip


def build_impact_spark():
    """128x32 (4 frames of 32x32): tiny snappy comic hit spark."""
    spec = ASSETS["impact_spark"]
    fw = spec["size"][0] // spec["frames"]
    fh = spec["size"][1]
    ss = STYLE["supersample"]
    hi = fw * ss
    x, y = make_grid(hi)
    aa = 2.0 / hi
    rng = random.Random(SEED + spec["salt"])
    jit = [rng.uniform(0.88, 1.12) for _ in range(12)]

    frames = []
    for fi in range(spec["frames"]):
        canvas = np.zeros((hi, hi, 4), dtype=np.float32)

        if fi == 0:
            # Small snappy 4-point star
            v = star_vertices(0.0, 0.0, 4, 0.42, 0.14, rot=0.25)
            paint_cel_shape(canvas, sdf_polygon(x, y, v), x, y, 0.0, 0.0,
                            "sunny_yellow", outline_w=0.10, aa_px=aa)
            paint_cel_shape(canvas, sdf_circle(x, y, 0.0, 0.0, 0.16), x, y, 0.0, 0.0,
                            "white", outline_w=0.0, aa_px=aa)

        elif fi == 1:
            # Peak 6-point comic spark with cyan + yellow + white core
            v_out = star_vertices(0.0, 0.0, 6, 0.78, 0.28, rot=0.12, jitter=jit)
            paint_cel_shape(canvas, sdf_polygon(x, y, v_out), x, y, 0.0, 0.0,
                            "cyan", outline_w=0.10, aa_px=aa)
            v_mid = star_vertices(0.0, 0.0, 6, 0.56, 0.20, rot=0.45)
            paint_cel_shape(canvas, sdf_polygon(x, y, v_mid), x, y, 0.0, 0.0,
                            "sunny_yellow", outline_w=0.06, aa_px=aa)
            paint_cel_shape(canvas, sdf_circle(x, y, 0.0, 0.0, 0.24), x, y, 0.0, 0.0,
                            "white", outline_w=0.0, aa_px=aa)

        elif fi == 2:
            # Outward comic dart sparks + fading center
            for i in range(4):
                ang = i * (math.pi * 0.5) + 0.35
                x0, y0 = math.cos(ang) * 0.26, math.sin(ang) * 0.26
                x1, y1 = math.cos(ang) * 0.70, math.sin(ang) * 0.70
                col = "hot_pink" if i % 2 == 0 else "sunny_yellow"
                d = sdf_segment(x, y, x0, y0, x1, y1, 0.10, 0.03)
                paint_cel_shape(canvas, d, x, y, 0.0, 0.0, col, outline_w=0.08, aa_px=aa)
            paint_cel_shape(canvas, sdf_circle(x, y, 0.0, 0.0, 0.15), x, y, 0.0, 0.0,
                            "white", outline_w=0.06, aa_px=aa)
            apply_frame_alpha_scale(canvas, 0.62)

        else:
            # Nearly transparent final spark flecks
            for i in range(4):
                ang = i * (math.pi * 0.5) + 0.35
                px, py = math.cos(ang) * 0.58, math.sin(ang) * 0.58
                col = "cyan" if i % 2 == 0 else "sunny_yellow"
                paint_cel_shape(canvas, sdf_circle(x, y, px, py, 0.10), x, y, px, py,
                                col, outline_w=0.07, aa_px=aa)
            apply_frame_alpha_scale(canvas, 0.22)

        frame_u8 = _clamp_corners_clear(downsample_premultiplied(canvas, ss))
        frames.append(frame_u8)

    strip = np.concatenate(frames, axis=1)
    assert strip.shape == (fh, spec["size"][0], 4)
    out_path = os.path.join(OUT_DIR, spec["filename"])
    write_png(out_path, strip)
    RENDER_CACHE["impact_spark"] = strip
    print(f"level4 vfx rendered {spec['filename']} ({strip.shape[1]}x{strip.shape[0]})", flush=True)
    return strip


def build_smoke_puff():
    """384x64 (6 frames of 64x64): dissipating cel-shaded comic smoke puff."""
    spec = ASSETS["smoke_puff"]
    fw = spec["size"][0] // spec["frames"]
    fh = spec["size"][1]
    ss = STYLE["supersample"]
    hi = fw * ss
    x, y = make_grid(hi)
    aa = 2.0 / hi
    rng = random.Random(SEED + spec["salt"])

    lobe_angles = [i * (2.0 * math.pi / 5.0) + rng.uniform(-0.18, 0.18) for i in range(5)]
    lobe_scales = [rng.uniform(0.88, 1.12) for _ in range(5)]

    frames = []
    # Grow -> peak (f2) -> expand/split -> nearly transparent (f5)
    configs = [
        # (spread, lobe_r, center_r, alpha, split)
        (0.14, 0.18, 0.20, 0.92, False),
        (0.24, 0.27, 0.28, 0.98, False),
        (0.32, 0.30, 0.30, 1.00, False),
        (0.40, 0.26, 0.14, 0.72, False),
        (0.47, 0.19, 0.00, 0.42, True),
        (0.50, 0.13, 0.00, 0.18, True),
    ]

    for fi, (spread, lobe_r, center_r, alpha, split) in enumerate(configs):
        canvas = np.zeros((hi, hi, 4), dtype=np.float32)

        if not split:
            d = np.full_like(x, 1e9)
            for idx, ang in enumerate(lobe_angles):
                px = math.cos(ang + fi * 0.06) * spread
                py = math.sin(ang + fi * 0.06) * spread
                d = np.minimum(d, sdf_circle(x, y, px, py, lobe_r * lobe_scales[idx]))
            if center_r > 0.0:
                d = np.minimum(d, sdf_circle(x, y, 0.0, 0.0, center_r))
            # Flat 2-tone cel shading: bright lavender/cream top-left, violet bottom-right
            paint_cel_shape(
                canvas, d, x, y, 0.0, 0.0,
                fill_key="lavender", shadow_key="violet",
                outline_w=0.075, aa_px=aa, shadow_shift=0.10,
            )
            # Crisp comic white highlight crescent on upper-left of cloud
            if fi <= 2:
                hl_r = 0.12 + 0.04 * fi
                d_hl = sdf_circle(x, y, -spread * 0.45, -spread * 0.45, hl_r)
                paint_cel_shape(canvas, d_hl, x, y, 0.0, 0.0, "white",
                                outline_w=0.0, aa_px=aa, alpha_mul=0.85)
        else:
            # Separate into individual outlined puff wisps
            for idx, ang in enumerate(lobe_angles):
                px = math.cos(ang + fi * 0.06) * spread
                py = math.sin(ang + fi * 0.06) * spread
                d = sdf_circle(x, y, px, py, lobe_r * lobe_scales[idx])
                fill_k = "lavender" if idx % 2 == 0 else "cyan"
                paint_cel_shape(canvas, d, x, y, px, py, fill_k,
                                shadow_key="violet", outline_w=0.065, aa_px=aa, shadow_shift=0.05)

        apply_frame_alpha_scale(canvas, alpha)
        frame_u8 = _clamp_corners_clear(downsample_premultiplied(canvas, ss))
        frames.append(frame_u8)

    strip = np.concatenate(frames, axis=1)
    assert strip.shape == (fh, spec["size"][0], 4)
    out_path = os.path.join(OUT_DIR, spec["filename"])
    write_png(out_path, strip)
    RENDER_CACHE["smoke_puff"] = strip
    print(f"level4 vfx rendered {spec['filename']} ({strip.shape[1]}x{strip.shape[0]})", flush=True)
    return strip


def build_shockwave_ring():
    """768x128 (6 frames of 128x128): expanding comic shockwave ring."""
    spec = ASSETS["shockwave_ring"]
    fw = spec["size"][0] // spec["frames"]
    fh = spec["size"][1]
    ss = STYLE["supersample"]
    hi = fw * ss
    x, y = make_grid(hi)
    aa = 2.0 / hi

    # (radius, half_width, alpha, broken_arcs)
    configs = [
        (0.22, 0.065, 0.95, False),
        (0.42, 0.080, 1.00, False),
        (0.60, 0.075, 1.00, False),
        (0.72, 0.055, 0.72, False),
        (0.79, 0.040, 0.42, True),
        (0.83, 0.026, 0.17, True),
    ]

    frames = []
    for fi, (rad, hw, alpha, broken) in enumerate(configs):
        canvas = np.zeros((hi, hi, 4), dtype=np.float32)

        if not broken:
            # Outer hot-pink comic accent ring on peak frames (f1-f3)
            if fi in (1, 2, 3):
                d_outer = sdf_ring(x, y, 0.0, 0.0, rad + hw * 0.55, hw * 0.48)
                paint_cel_shape(canvas, d_outer, x, y, 0.0, 0.0, "hot_pink",
                                outline_w=0.042, aa_px=aa, alpha_mul=0.95)
            # Main electric cyan ring with thick comic black outline
            d_main = sdf_ring(x, y, 0.0, 0.0, rad, hw)
            paint_cel_shape(canvas, d_main, x, y, 0.0, 0.0, "cyan",
                            shadow_key="cyan_deep", outline_w=0.048, aa_px=aa, shadow_shift=0.18)
            # Additive-friendly bright white core band
            d_core = sdf_ring(x, y, 0.0, 0.0, rad, hw * 0.42)
            paint_cel_shape(canvas, d_core, x, y, 0.0, 0.0, "white",
                            outline_w=0.0, aa_px=aa, alpha_mul=0.95)
            # 6 bold comic speed-notches around the ring on f1-f3
            if fi in (1, 2, 3):
                for k in range(6):
                    ang = k * (math.pi / 3.0) + fi * 0.18
                    r0 = rad - hw * 1.4
                    r1 = rad + hw * 1.6
                    d_tick = sdf_segment(
                        x, y,
                        math.cos(ang) * r0, math.sin(ang) * r0,
                        math.cos(ang) * r1, math.sin(ang) * r1,
                        0.026, 0.012,
                    )
                    paint_cel_shape(canvas, d_tick, x, y, 0.0, 0.0, "sunny_yellow",
                                    outline_w=0.030, aa_px=aa)
        else:
            # 6 breaking comic arc segments expanding & fading
            n_arcs = 6
            span = 0.62 if fi == 4 else 0.44
            for k in range(n_arcs):
                center_a = k * (2.0 * math.pi / n_arcs) + fi * 0.16
                d_arc = sdf_arc(x, y, 0.0, 0.0, rad, hw, center_a - span * 0.5, center_a + span * 0.5)
                col = "cyan" if k % 2 == 0 else "hot_pink"
                paint_cel_shape(canvas, d_arc, x, y, 0.0, 0.0, col,
                                outline_w=0.036, aa_px=aa)
                d_arc_core = sdf_arc(x, y, 0.0, 0.0, rad, hw * 0.42, center_a - span * 0.4, center_a + span * 0.4)
                paint_cel_shape(canvas, d_arc_core, x, y, 0.0, 0.0, "white",
                                outline_w=0.0, aa_px=aa, alpha_mul=0.85)

        apply_frame_alpha_scale(canvas, alpha)
        frame_u8 = _clamp_corners_clear(downsample_premultiplied(canvas, ss))
        frames.append(frame_u8)

    strip = np.concatenate(frames, axis=1)
    assert strip.shape == (fh, spec["size"][0], 4)
    out_path = os.path.join(OUT_DIR, spec["filename"])
    write_png(out_path, strip)
    RENDER_CACHE["shockwave_ring"] = strip
    print(f"level4 vfx rendered {spec['filename']} ({strip.shape[1]}x{strip.shape[0]})", flush=True)
    return strip


def build_muzzle_flash():
    """96x32 (3 frames of 32x32): forward comic muzzle flash pointing right (+X)."""
    spec = ASSETS["muzzle_flash"]
    fw = spec["size"][0] // spec["frames"]
    fh = spec["size"][1]
    ss = STYLE["supersample"]
    hi = fw * ss
    x, y = make_grid(hi)
    aa = 2.0 / hi

    frames = []
    # Frame 0: small compact forward flash pointing +X
    # Frame 1: peak comic muzzle blast pointing +X (hot pink fins + yellow spike + white core)
    # Frame 2: fading forward streak + trailing comic spark dots, nearly transparent
    for fi in range(spec["frames"]):
        canvas = np.zeros((hi, hi, 4), dtype=np.float32)

        if fi == 0:
            # Small forward-pointing comic diamond-star centred in cell
            verts = [
                (0.46, 0.0),
                (0.06, 0.22),
                (-0.34, 0.0),
                (0.06, -0.22),
            ]
            paint_cel_shape(canvas, sdf_polygon(x, y, verts), x, y, 0.0, 0.0,
                            "sunny_yellow", outline_w=0.10, aa_px=aa)
            paint_cel_shape(canvas, sdf_ellipse(x, y, 0.02, 0.0, 0.20, 0.11), x, y, 0.0, 0.0,
                            "white", outline_w=0.0, aa_px=aa)

        elif fi == 1:
            # Peak comic directional muzzle blast pointing +X (centred bbox)
            outer_verts = [
                (0.76, 0.0),     # Sharp forward +X tip
                (0.14, 0.24),
                (-0.08, 0.62),   # Upper swept comic fin
                (-0.26, 0.24),
                (-0.68, 0.0),    # Rear base
                (-0.26, -0.24),
                (-0.08, -0.62),  # Lower swept comic fin
                (0.14, -0.24),
            ]
            paint_cel_shape(canvas, sdf_polygon(x, y, outer_verts), x, y, 0.0, 0.0,
                            "hot_pink", shadow_key="hot_pink_deep", outline_w=0.10,
                            aa_px=aa, shadow_shift=0.12)
            inner_verts = [
                (0.60, 0.0),
                (0.06, 0.16),
                (-0.08, 0.36),
                (-0.22, 0.14),
                (-0.46, 0.0),
                (-0.22, -0.14),
                (-0.08, -0.36),
                (0.06, -0.16),
            ]
            paint_cel_shape(canvas, sdf_polygon(x, y, inner_verts), x, y, 0.0, 0.0,
                            "sunny_yellow", outline_w=0.06, aa_px=aa)
            paint_cel_shape(canvas, sdf_ellipse(x, y, 0.04, 0.0, 0.28, 0.14), x, y, 0.0, 0.0,
                            "white", outline_w=0.0, aa_px=aa)

        else:
            # Dissipating forward flash streak + 2 small spark dots
            d_streak = sdf_segment(x, y, -0.46, 0.0, 0.56, 0.0, 0.11, 0.03)
            paint_cel_shape(canvas, d_streak, x, y, 0.0, 0.0, "cyan",
                            outline_w=0.08, aa_px=aa)
            paint_cel_shape(canvas, sdf_circle(x, y, -0.16, -0.34, 0.09), x, y, -0.16, -0.34,
                            "sunny_yellow", outline_w=0.07, aa_px=aa)
            paint_cel_shape(canvas, sdf_circle(x, y, -0.16, 0.34, 0.09), x, y, -0.16, 0.34,
                            "sunny_yellow", outline_w=0.07, aa_px=aa)
            apply_frame_alpha_scale(canvas, 0.26)

        frame_u8 = _clamp_corners_clear(downsample_premultiplied(canvas, ss))
        frames.append(frame_u8)

    strip = np.concatenate(frames, axis=1)
    assert strip.shape == (fh, spec["size"][0], 4)
    out_path = os.path.join(OUT_DIR, spec["filename"])
    write_png(out_path, strip)
    RENDER_CACHE["muzzle_flash"] = strip
    print(f"level4 vfx rendered {spec['filename']} ({strip.shape[1]}x{strip.shape[0]})", flush=True)
    return strip


# ---------------------------------------------------------------------------
# Contact Sheet (every strip enlarged on a dark background)
# ---------------------------------------------------------------------------

def draw_text(canvas, x0, y0, text, color, scale=2):
    ch_h, ch_w = canvas.shape[:2]
    col = np.array(color, dtype=np.uint8)
    cx = x0
    for ch in text.upper():
        glyph = _FONT_5X7.get(ch, _FONT_5X7[" "])
        for ry, row in enumerate(glyph):
            for rx, bit in enumerate(row):
                if bit == "1":
                    px0 = cx + rx * scale
                    py0 = y0 + ry * scale
                    px1 = min(ch_w, px0 + scale)
                    py1 = min(ch_h, py0 + scale)
                    if px0 < ch_w and py0 < ch_h and px1 > 0 and py1 > 0:
                        canvas[max(0, py0):py1, max(0, px0):px1] = col
        cx += 6 * scale


def alpha_blit_scaled(canvas, src, x0, y0, scale=1):
    if scale > 1:
        src = np.repeat(np.repeat(src, scale, axis=0), scale, axis=1)
    sh, sw = src.shape[:2]
    ch, cw = canvas.shape[:2]
    if x0 >= cw or y0 >= ch or x0 + sw <= 0 or y0 + sh <= 0:
        return
    sx0 = max(0, -x0)
    sy0 = max(0, -y0)
    dx0 = max(0, x0)
    dy0 = max(0, y0)
    w = min(sw - sx0, cw - dx0)
    h = min(sh - sy0, ch - dy0)
    s = src[sy0:sy0 + h, sx0:sx0 + w].astype(np.float32) / 255.0
    d = canvas[dy0:dy0 + h, dx0:dx0 + w].astype(np.float32) / 255.0
    sa = s[:, :, 3:4]
    out_rgb = s[:, :, :3] * sa + d[:, :, :3] * (1.0 - sa)
    out_a = sa + d[:, :, 3:4] * (1.0 - sa)
    out = np.concatenate([np.clip(out_rgb, 0.0, 1.0), np.clip(out_a, 0.0, 1.0)], axis=2)
    canvas[dy0:dy0 + h, dx0:dx0 + w] = np.round(out * 255.0).astype(np.uint8)


def build_contact_sheet():
    cs = STYLE["contact_sheet"]
    order = (
        "explosion_large",
        "shockwave_ring",
        "explosion_small",
        "smoke_puff",
        "impact_spark",
        "muzzle_flash",
    )
    pad_x = 32
    header_h = 56
    row_label_h = 26
    row_gap = 20

    max_row_w = 0
    total_h = header_h + 16
    for key in order:
        arr = RENDER_CACHE[key]
        sc = cs["scales"][key]
        max_row_w = max(max_row_w, arr.shape[1] * sc)
        total_h += row_label_h + arr.shape[0] * sc + row_gap

    w = max_row_w + pad_x * 2
    h = total_h + 16
    canvas = np.zeros((h, w, 4), dtype=np.uint8)
    canvas[:, :] = cs["bg_dark"]

    draw_text(canvas, pad_x, 18, "LEVEL 4 CEL SHOCK VFX STRIPS - ENLARGED CONTACT SHEET", cs["title_color"], scale=3)

    y = header_h + 12
    for key in order:
        arr = RENDER_CACHE[key]
        spec = ASSETS[key]
        sc = cs["scales"][key]
        sw, sh = arr.shape[1] * sc, arr.shape[0] * sc
        fw_scaled = (arr.shape[1] // spec["frames"]) * sc

        label = f"{spec['filename']}  ({spec['size'][0]}X{spec['size'][1]}, {spec['frames']}F)  {sc}X"
        draw_text(canvas, pad_x, y + 4, label, cs["label_color"], scale=2)
        y += row_label_h

        # Dark panel backdrop behind the strip with faint cell dividers
        canvas[y:y + sh, pad_x:pad_x + sw] = cs["panel_bg"]
        for fi in range(1, spec["frames"]):
            gx = pad_x + fi * fw_scaled
            canvas[y:y + sh, gx:gx + 1] = cs["cell_grid"]

        # Thick comic panel border
        b = 2
        canvas[y - b:y, pad_x - b:pad_x + sw + b] = cs["panel_border"]
        canvas[y + sh:y + sh + b, pad_x - b:pad_x + sw + b] = cs["panel_border"]
        canvas[y:y + sh, pad_x - b:pad_x] = cs["panel_border"]
        canvas[y:y + sh, pad_x + sw:pad_x + sw + b] = cs["panel_border"]

        alpha_blit_scaled(canvas, arr, pad_x, y, scale=sc)
        y += sh + row_gap

    out_path = os.path.join(OUT_DIR, CONTACT_SHEET_FILENAME)
    write_png(out_path, canvas)
    print(f"level4 vfx rendered {CONTACT_SHEET_FILENAME} ({w}x{h}) -> {out_path}", flush=True)
    return canvas


BUILDERS = {
    "explosion_small": build_explosion_small,
    "explosion_large": build_explosion_large,
    "impact_spark": build_impact_spark,
    "smoke_puff": build_smoke_puff,
    "shockwave_ring": build_shockwave_ring,
    "muzzle_flash": build_muzzle_flash,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    for _, fn in BUILDERS.items():
        fn()
    build_contact_sheet()


if __name__ == "__main__":
    main()
