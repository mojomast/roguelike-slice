"""Procedural Hive Forge (biomech) VFX sprite strips for Level 5 (ART-L5VFX).

Generates six horizontal VFX animation strips plus an enlarged dark-background
contact sheet using deterministic numpy procedural rendering (no bpy scene
required; runs under Blender's bundled Python or any Python 3 with numpy):

  - explosion_small_strip8.png   (512x64,   8 x 64x64)
  - explosion_large_strip10.png  (1280x128, 10 x 128x128)
  - impact_spark_strip4.png      (128x32,   4 x 32x32)
  - smoke_puff_strip6.png        (384x64,   6 x 64x64)
  - shockwave_ring_strip6.png    (768x128,  6 x 128x128)
  - muzzle_flash_strip3.png      (96x32,    3 x 32x32)
  - vfx_contact.png              (all strips enlarged on a dark background)

Style: Hive Forge biomech — chrome and bone with amber honey glow, hex-cell
shards, steam, sparks of molten slag, dark gunmetal with bioluminescent teal
accents. Additive-friendly bright cores, clean straight alpha, transparent
background, subject centred per frame, grow -> peak -> fade timing.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level5/build_vfx.py
"""
import math
import os
import struct
import zlib

import numpy as np

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
OUT_DIR = os.environ.get("LEVEL5_OUT") or SCRIPT_DIR

SEED = 5409

ASSETS = {
    "explosion_small": {
        "filename": "explosion_small_strip8.png",
        "frames": 8,
        "frame_size": (64, 64),
        "size": (512, 64),
        "salt": 101,
    },
    "explosion_large": {
        "filename": "explosion_large_strip10.png",
        "frames": 10,
        "frame_size": (128, 128),
        "size": (1280, 128),
        "salt": 202,
    },
    "impact_spark": {
        "filename": "impact_spark_strip4.png",
        "frames": 4,
        "frame_size": (32, 32),
        "size": (128, 32),
        "salt": 303,
    },
    "smoke_puff": {
        "filename": "smoke_puff_strip6.png",
        "frames": 6,
        "frame_size": (64, 64),
        "size": (384, 64),
        "salt": 404,
    },
    "shockwave_ring": {
        "filename": "shockwave_ring_strip6.png",
        "frames": 6,
        "frame_size": (128, 128),
        "size": (768, 128),
        "salt": 505,
    },
    "muzzle_flash": {
        "filename": "muzzle_flash_strip3.png",
        "frames": 3,
        "frame_size": (32, 32),
        "size": (96, 32),
        "salt": 606,
    },
}

ASSET_ORDER = (
    "explosion_small",
    "explosion_large",
    "impact_spark",
    "smoke_puff",
    "shockwave_ring",
    "muzzle_flash",
)

CONTACT_SHEET_NAME = "vfx_contact.png"

STYLE = {
    "seed": SEED,
    "palette": {
        # Dark gunmetal & biomech metals
        "gunmetal_dark": (0.09, 0.12, 0.13),
        "gunmetal_mid": (0.20, 0.24, 0.26),
        "chrome": (0.78, 0.85, 0.88),
        "chrome_hot": (0.96, 0.99, 1.00),
        # Bone & steam
        "bone_dark": (0.56, 0.50, 0.41),
        "bone_light": (0.89, 0.84, 0.72),
        "steam_mid": (0.72, 0.78, 0.75),
        "steam_hot": (0.94, 0.97, 0.95),
        # Amber honey & molten slag
        "slag_dark": (0.68, 0.18, 0.03),
        "slag_orange": (1.00, 0.38, 0.06),
        "amber_honey": (1.00, 0.74, 0.16),
        "amber_hot": (1.00, 0.97, 0.80),
        # Bioluminescent teal accents
        "teal_deep": (0.07, 0.48, 0.42),
        "teal_bright": (0.24, 0.96, 0.82),
        "teal_hot": (0.80, 1.00, 0.96),
    },
    "contact_sheet": {
        "bg": (10, 14, 16, 255),
        "panel_bg": (15, 21, 24, 255),
        "grid_line": (36, 52, 56, 255),
        "border": (118, 76, 28, 255),
        "title_color": (255, 208, 96, 255),
        "label_color": (222, 238, 228, 255),
        "sub_color": (96, 232, 200, 255),
        "padding": 20,
        "row_gap": 16,
        "header_h": 44,
        "row_label_h": 22,
    },
}

# 5x7 minimal bitmap font for contact sheet headers (uppercase + digits + symbols)
FONT_5X7 = {
    "A": ("01110", "10001", "10001", "11111", "10001", "10001", "10001"),
    "B": ("11110", "10001", "10001", "11110", "10001", "10001", "11110"),
    "C": ("01111", "10000", "10000", "10000", "10000", "10000", "01111"),
    "D": ("11110", "10001", "10001", "10001", "10001", "10001", "11110"),
    "E": ("11111", "10000", "10000", "11110", "10000", "10000", "11111"),
    "F": ("11111", "10000", "10000", "11110", "10000", "10000", "10000"),
    "G": ("01111", "10000", "10000", "10111", "10001", "10001", "01110"),
    "H": ("10001", "10001", "10001", "11111", "10001", "10001", "10001"),
    "I": ("11111", "00100", "00100", "00100", "00100", "00100", "11111"),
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
    "9": ("01110", "10001", "10001", "01111", "00001", "00001", "01110"),
    "-": ("00000", "00000", "00000", "11111", "00000", "00000", "00000"),
    "_": ("00000", "00000", "00000", "00000", "00000", "00000", "11111"),
    ":": ("00000", "00100", "00100", "00000", "00100", "00100", "00000"),
    "(": ("00010", "00100", "01000", "01000", "01000", "00100", "00010"),
    ")": ("01000", "00100", "00010", "00010", "00010", "00100", "01000"),
    " ": ("00000", "00000", "00000", "00000", "00000", "00000", "00000"),
}

RENDER_CACHE = {}


# ---------------------------------------------------------------------------
# Pure-Python PNG I/O & pixel helpers
# ---------------------------------------------------------------------------

def _png_chunk(tag, payload):
    crc = zlib.crc32(tag + payload) & 0xFFFFFFFF
    return struct.pack(">I", len(payload)) + tag + payload + struct.pack(">I", crc)


def write_png(path, rgba_u8):
    """Write an (H, W, 4) uint8 array as a non-interlaced 8-bit RGBA PNG."""
    h, w, c = rgba_u8.shape
    assert c == 4 and rgba_u8.dtype == np.uint8
    raw = bytearray()
    for y in range(h):
        raw.append(0)  # filter type 0 (None)
        raw.extend(rgba_u8[y].tobytes())
    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    data = (
        b"\x89PNG\r\n\x1a\n"
        + _png_chunk(b"IHDR", ihdr)
        + _png_chunk(b"IDAT", zlib.compress(bytes(raw), level=6))
        + _png_chunk(b"IEND", b"")
    )
    os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
    with open(path, "wb") as f:
        f.write(data)


def draw_text(canvas, x0, y0, text, rgba, scale=1):
    h, w, _ = canvas.shape
    color = np.array(rgba, dtype=np.uint8)
    cx = x0
    for ch in text.upper():
        glyph = FONT_5X7.get(ch, FONT_5X7[" "])
        for gy, row in enumerate(glyph):
            for gx, bit in enumerate(row):
                if bit == "1":
                    py0 = y0 + gy * scale
                    px0 = cx + gx * scale
                    py1 = min(h, py0 + scale)
                    px1 = min(w, px0 + scale)
                    if py0 >= 0 and px0 >= 0 and py0 < h and px0 < w:
                        canvas[py0:py1, px0:px1] = color
        cx += 6 * scale


def alpha_blit(dst, src, x0, y0, scale=1):
    """Nearest-neighbor upscale src and alpha-composite onto dst."""
    if scale > 1:
        src = np.repeat(np.repeat(src, scale, axis=0), scale, axis=1)
    sh, sw, _ = src.shape
    dh, dw, _ = dst.shape
    dx0, dy0 = max(0, x0), max(0, y0)
    dx1, dy1 = min(dw, x0 + sw), min(dh, y0 + sh)
    if dx1 <= dx0 or dy1 <= dy0:
        return
    sx0, sy0 = dx0 - x0, dy0 - y0
    sx1, sy1 = sx0 + (dx1 - dx0), sy0 + (dy1 - dy0)

    s = src[sy0:sy1, sx0:sx1].astype(np.float32) / 255.0
    d = dst[dy0:dy1, dx0:dx1].astype(np.float32) / 255.0
    sa = s[:, :, 3:4]
    out_rgb = s[:, :, :3] * sa + d[:, :, :3] * (1.0 - sa)
    out_a = sa + d[:, :, 3:4] * (1.0 - sa)
    out = np.concatenate([np.clip(out_rgb, 0.0, 1.0), np.clip(out_a, 0.0, 1.0)], axis=2)
    dst[dy0:dy1, dx0:dx1] = np.round(out * 255.0).astype(np.uint8)


# ---------------------------------------------------------------------------
# Procedural math, noise & SDF primitives (normalised [-1, 1] frame coords)
# ---------------------------------------------------------------------------

def make_grid(w, h):
    xs = (np.arange(w, dtype=np.float32) + 0.5) / float(w) * 2.0 - 1.0
    ys = (np.arange(h, dtype=np.float32) + 0.5) / float(h) * 2.0 - 1.0
    return np.meshgrid(xs, ys)


def smoothstep(edge0, edge1, x):
    t = np.clip((x - edge0) / (edge1 - edge0 + 1e-8), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def value_noise(x, y, freq, rng):
    """Smooth 2D value noise on a deterministic lattice."""
    gx = x * freq + 17.3
    gy = y * freq + 31.7
    ix = np.floor(gx).astype(np.int32)
    iy = np.floor(gy).astype(np.int32)
    fx = gx - ix
    fy = gy - iy
    ux = fx * fx * (3.0 - 2.0 * fx)
    uy = fy * fy * (3.0 - 2.0 * fy)

    size = 64
    grid = rng.random((size, size), dtype=np.float32)
    ix0 = ix % size
    iy0 = iy % size
    ix1 = (ix + 1) % size
    iy1 = (iy + 1) % size

    v00 = grid[iy0, ix0]
    v10 = grid[iy0, ix1]
    v01 = grid[iy1, ix0]
    v11 = grid[iy1, ix1]
    a = v00 * (1.0 - ux) + v10 * ux
    b = v01 * (1.0 - ux) + v11 * ux
    return a * (1.0 - uy) + b * uy


def fbm(x, y, rng, octaves=3, base_freq=3.0):
    acc = np.zeros_like(x, dtype=np.float32)
    amp = 0.55
    freq = base_freq
    norm = 0.0
    for _ in range(octaves):
        acc += amp * value_noise(x, y, freq, rng)
        norm += amp
        freq *= 2.05
        amp *= 0.5
    return acc / max(norm, 1e-6)


def hex_sdf(px, py, radius, rot=0.0):
    """Signed distance to a regular hexagon centred at origin."""
    c, s = math.cos(rot), math.sin(rot)
    rx = np.abs(px * c - py * s)
    ry = np.abs(px * s + py * c)
    # Regular hex with flat top/bottom
    d = np.maximum(rx * 0.8660254 + ry * 0.5, ry) - radius
    return d


def segment_dist(px, py, x0, y0, x1, y1):
    vx, vy = x1 - x0, y1 - y0
    l2 = vx * vx + vy * vy + 1e-8
    t = np.clip(((px - x0) * vx + (py - y0) * vy) / l2, 0.0, 1.0)
    dx = px - (x0 + t * vx)
    dy = py - (y0 + t * vy)
    return np.sqrt(dx * dx + dy * dy), t


class FrameBuffer:
    """Premultiplied linear RGBA accumulator with additive glow & over compositing."""

    def __init__(self, w, h):
        self.w = w
        self.h = h
        self.rgb = np.zeros((h, w, 3), dtype=np.float32)
        self.a = np.zeros((h, w), dtype=np.float32)

    def over(self, color, alpha):
        """Standard Porter-Duff over with straight color (3,) and mask alpha (H,W)."""
        a = np.clip(alpha, 0.0, 1.0)
        c = np.asarray(color, dtype=np.float32)
        self.rgb = c * a[:, :, None] + self.rgb * (1.0 - a[:, :, None])
        self.a = a + self.a * (1.0 - a)

    def add_glow(self, color, intensity, alpha_gain=0.90):
        """Additive-friendly luminous layer (bright core, clean alpha)."""
        g = np.clip(intensity, 0.0, 2.5)
        c = np.asarray(color, dtype=np.float32)
        self.rgb += c * g[:, :, None]
        # Clean alpha rises smoothly with glow strength so additive/alpha both look great
        ga = np.clip(g * alpha_gain, 0.0, 1.0)
        self.a = np.clip(self.a + ga * (1.0 - self.a * 0.72), 0.0, 1.0)

    def finalize(self, x, y, edge_margin=0.90):
        """Apply soft edge vignette (guarantees transparent corners) and convert to straight uint8 RGBA."""
        edge = np.maximum(np.abs(x), np.abs(y))
        border_fade = 1.0 - smoothstep(edge_margin, 0.995, edge)
        # Also force exact corner radial safety
        r_corner = np.sqrt(x * x + y * y)
        corner_fade = 1.0 - smoothstep(1.18, 1.34, r_corner)
        mask = border_fade * corner_fade

        a = np.clip(self.a * mask, 0.0, 1.0)
        rgb_pre = self.rgb * mask[:, :, None]

        # Unpremultiply cleanly to straight RGBA, preserving bright cores without dark fringes
        safe_a = np.maximum(a, 1e-4)
        straight = rgb_pre / safe_a[:, :, None]
        # Soft shoulder tone-mapping on bright additive cores so highlights stay rich
        straight = np.where(
            straight > 0.85,
            0.85 + 0.15 * np.tanh((straight - 0.85) * 2.2),
            straight,
        )
        straight = np.clip(straight, 0.0, 1.0)
        straight[a < 1.0 / 255.0] = 0.0

        out = np.zeros((self.h, self.w, 4), dtype=np.uint8)
        out[:, :, :3] = np.round(straight * 255.0).astype(np.uint8)
        out[:, :, 3] = np.round(a * 255.0).astype(np.uint8)
        return out


def _pal(name):
    return STYLE["palette"][name]


# ---------------------------------------------------------------------------
# VFX Strip Builders
# ---------------------------------------------------------------------------

def _draw_hex_shards(fb, x, y, t, count, rng, base_r, spread, size_scale, fade, spin_rate=2.2):
    """Scatter rotating chrome/bone/amber-edged hex-cell shards radially."""
    for i in range(count):
        ang = (i / float(count)) * math.tau + rng.uniform(-0.22, 0.22)
        speed = rng.uniform(0.65, 1.25)
        dist = base_r + spread * (t ** 0.72) * speed
        sx = math.cos(ang) * dist
        sy = math.sin(ang) * dist
        shard_r = rng.uniform(0.055, 0.105) * size_scale * (1.0 - 0.35 * t)
        rot = ang + t * spin_rate * (1.0 if i % 2 == 0 else -1.0)
        d = hex_sdf(x - sx, y - sy, shard_r, rot=rot)
        fill = (1.0 - smoothstep(-0.015, 0.022, d)) * fade
        edge = (1.0 - smoothstep(0.0, 0.032, np.abs(d))) * fade

        body_col = _pal("bone_light") if i % 3 == 0 else (
            _pal("chrome") if i % 3 == 1 else _pal("gunmetal_mid")
        )
        edge_col = _pal("amber_honey") if i % 2 == 0 else _pal("teal_bright")
        fb.over(body_col, fill * 0.92)
        fb.add_glow(edge_col, edge * (0.95 - 0.35 * t), alpha_gain=0.85)


def _draw_slag_sparks(fb, x, y, t, count, rng, r_start, r_end, width, fade, teal_ratio=0.25):
    """Radial molten slag & bioluminescent teal sparks with motion streaks."""
    for i in range(count):
        ang = (i / float(count)) * math.tau + rng.uniform(-0.28, 0.28)
        spd = rng.uniform(0.65, 1.28)
        head_r = r_start + (r_end - r_start) * (t ** 0.78) * spd
        tail_len = (0.12 + 0.16 * (1.0 - t)) * spd
        tail_r = max(0.0, head_r - tail_len)
        x0, y0 = math.cos(ang) * tail_r, math.sin(ang) * tail_r
        x1, y1 = math.cos(ang) * head_r, math.sin(ang) * head_r
        dist, seg_t = segment_dist(x, y, x0, y0, x1, y1)
        streak = np.exp(-((dist / (width * (0.45 + 0.55 * seg_t))) ** 2)) * (0.25 + 0.75 * seg_t)
        is_teal = (i % int(round(1.0 / max(teal_ratio, 0.05))) == 0)
        outer = _pal("teal_bright") if is_teal else _pal("slag_orange")
        core = _pal("teal_hot") if is_teal else _pal("amber_hot")
        fb.add_glow(outer, streak * 0.95 * fade, alpha_gain=0.88)
        head_d = np.sqrt((x - x1) ** 2 + (y - y1) ** 2)
        head_glow = np.exp(-((head_d / (width * 1.45)) ** 2))
        fb.add_glow(core, head_glow * 1.15 * fade, alpha_gain=0.95)


def build_explosion_small():
    """512x64 (8 x 64x64): Small biomech burst (grow -> peak -> fade)."""
    spec = ASSETS["explosion_small"]
    fw, fh = spec["frame_size"]
    n_frames = spec["frames"]
    x, y = make_grid(fw, fh)
    r = np.sqrt(x * x + y * y)
    ang = np.arctan2(y, x)

    # Pre-bake deterministic noise fields so animation flows coherently
    rng_noise = np.random.default_rng(SEED + spec["salt"])
    n1 = fbm(x, y, rng_noise, octaves=3, base_freq=3.2)
    n2 = fbm(x + 1.3, y - 0.9, rng_noise, octaves=3, base_freq=5.0)

    frames = []
    for f in range(n_frames):
        t = f / float(n_frames - 1)  # 0.0 -> 1.0
        fb = FrameBuffer(fw, fh)

        # Envelope: frame 0 small & hot, peaks at f2-f3, fades smoothly to tiny embers at f7
        grow = smoothstep(0.0, 0.36, t)
        fade = (1.0 - smoothstep(0.32, 1.0, t)) ** 1.35
        late_fade = (1.0 - smoothstep(0.45, 1.0, t)) ** 1.65
        if f == n_frames - 1:
            fade *= 0.42
            late_fade *= 0.45

        # 1. Gunmetal/steam smoke ring behind the blast (grows mid->late, then wisps away)
        smoke_r = 0.16 + 0.56 * (t ** 0.72)
        smoke_warp = (n1 - 0.5) * 0.24
        smoke_ring = np.exp(-(((r + smoke_warp - smoke_r * 0.72) / (0.18 + 0.12 * t)) ** 2))
        smoke_a = smoke_ring * smoothstep(0.08, 0.35, t) * (1.0 - smoothstep(0.55, 1.0, t)) * 0.68
        if f == n_frames - 1:
            smoke_a *= 0.35
        fb.over(_pal("gunmetal_mid"), smoke_a * 0.85)
        fb.over(_pal("bone_dark"), smoke_a * n2 * 0.45)

        # 2. Bioluminescent teal inner pressure pulse (early-mid)
        teal_r = 0.14 + 0.54 * (t ** 0.68)
        teal_ring = np.exp(-(((r - teal_r) / (0.065 + 0.03 * t)) ** 2))
        teal_env = smoothstep(0.0, 0.20, t) * (1.0 - smoothstep(0.28, 0.82, t))
        fb.add_glow(_pal("teal_bright"), teal_ring * teal_env * 0.85, alpha_gain=0.80)

        # 3. Amber honey & molten slag fireball core
        core_r = (0.16 + 0.36 * grow) * (1.0 - 0.42 * smoothstep(0.42, 1.0, t))
        # Hex-faceted organic warp
        hex_mod = 0.05 * np.cos(6.0 * ang + t * 1.4) + (n1 - 0.5) * 0.18
        r_eff = np.maximum(0.0, r + hex_mod)
        slag_glow = np.exp(-((r_eff / max(core_r * 1.32, 0.05)) ** 2.2)) * fade
        honey_glow = np.exp(-((r_eff / max(core_r * 0.88, 0.04)) ** 2.4)) * fade
        hot_core = np.exp(-((r / max(core_r * 0.48, 0.03)) ** 2.0)) * (1.0 - smoothstep(0.18, 0.78, t))

        fb.add_glow(_pal("slag_orange"), slag_glow * 1.05, alpha_gain=0.92)
        fb.add_glow(_pal("amber_honey"), honey_glow * 1.15, alpha_gain=0.95)
        fb.add_glow(_pal("amber_hot"), hot_core * 1.45, alpha_gain=0.98)

        # 4. Hex-cell chrome/bone shards flying out
        rng_shards = np.random.default_rng(SEED + spec["salt"] + 11)
        shard_env = smoothstep(0.06, 0.25, t) * late_fade
        if shard_env > 0.02:
            _draw_hex_shards(
                fb, x, y, t, count=6, rng=rng_shards,
                base_r=0.06, spread=0.68, size_scale=1.05, fade=shard_env,
            )

        # 5. Molten slag & teal sparks
        rng_sparks = np.random.default_rng(SEED + spec["salt"] + 23)
        spark_env = (0.45 + 0.55 * smoothstep(0.0, 0.22, t)) * (1.0 - smoothstep(0.45, 1.0, t))
        if f == n_frames - 1:
            spark_env = 0.20
        _draw_slag_sparks(
            fb, x, y, t, count=8, rng=rng_sparks,
            r_start=0.08, r_end=0.80, width=0.036, fade=spark_env, teal_ratio=0.25,
        )

        frames.append(fb.finalize(x, y, edge_margin=0.88))

    strip = np.concatenate(frames, axis=1)
    RENDER_CACHE["explosion_small"] = strip
    return strip


def build_explosion_large():
    """1280x128 (10 x 128x128): Large biomech Hive Forge detonation."""
    spec = ASSETS["explosion_large"]
    fw, fh = spec["frame_size"]
    n_frames = spec["frames"]
    x, y = make_grid(fw, fh)
    r = np.sqrt(x * x + y * y)
    ang = np.arctan2(y, x)

    rng_noise = np.random.default_rng(SEED + spec["salt"])
    n1 = fbm(x, y, rng_noise, octaves=4, base_freq=3.4)
    n2 = fbm(x - 1.7, y + 1.1, rng_noise, octaves=3, base_freq=6.0)

    frames = []
    for f in range(n_frames):
        t = f / float(n_frames - 1)
        fb = FrameBuffer(fw, fh)

        grow = smoothstep(0.0, 0.34, t)
        fade = (1.0 - smoothstep(0.36, 1.0, t)) ** 1.35
        late_fade = (1.0 - smoothstep(0.48, 1.0, t)) ** 1.65
        if f == n_frames - 1:
            fade *= 0.38
            late_fade *= 0.38

        # 1. Expanding gunmetal & bone-steam blast cloud
        cloud_r = 0.18 + 0.62 * (t ** 0.70)
        cloud_warp = (n1 - 0.5) * 0.26 + (n2 - 0.5) * 0.10
        cloud_ring = np.exp(-(((r + cloud_warp - cloud_r * 0.68) / (0.20 + 0.14 * t)) ** 2))
        cloud_env = smoothstep(0.08, 0.32, t) * (1.0 - smoothstep(0.54, 1.0, t))
        if f == n_frames - 1:
            cloud_env *= 0.32
        fb.over(_pal("gunmetal_dark"), cloud_ring * cloud_env * 0.72)
        fb.over(_pal("steam_mid"), cloud_ring * n2 * cloud_env * 0.48)

        # 2. Outer bioluminescent teal shockwave halo
        ring_r = 0.14 + 0.70 * (t ** 0.65)
        hex_d = hex_sdf(x, y, ring_r * 0.92, rot=t * 0.55)
        ring_band = np.exp(-((hex_d / (0.048 + 0.025 * t)) ** 2))
        ring_env = smoothstep(0.04, 0.22, t) * (1.0 - smoothstep(0.35, 0.90, t))
        fb.add_glow(_pal("teal_deep"), ring_band * ring_env * 0.65, alpha_gain=0.75)
        fb.add_glow(_pal("teal_bright"), np.exp(-((hex_d / 0.024) ** 2)) * ring_env * 1.15, alpha_gain=0.90)

        # 3. Multi-layered molten slag & amber honey fireball
        core_r = (0.14 + 0.44 * grow) * (1.0 - 0.46 * smoothstep(0.40, 1.0, t))
        hex_mod = 0.055 * np.cos(6.0 * ang - t * 1.6) + (n1 - 0.5) * 0.22
        r_eff = np.maximum(0.0, r + hex_mod)

        slag_outer = np.exp(-((r_eff / max(core_r * 1.38, 0.05)) ** 2.1)) * fade
        honey_mid = np.exp(-((r_eff / max(core_r * 0.92, 0.04)) ** 2.3)) * fade
        hot_center = np.exp(-((r / max(core_r * 0.52, 0.03)) ** 2.0)) * (1.0 - smoothstep(0.20, 0.76, t))

        fb.add_glow(_pal("slag_dark"), slag_outer * 0.60, alpha_gain=0.80)
        fb.add_glow(_pal("slag_orange"), slag_outer * 1.05, alpha_gain=0.92)
        fb.add_glow(_pal("amber_honey"), honey_mid * 1.25, alpha_gain=0.96)
        fb.add_glow(_pal("amber_hot"), hot_center * 1.55, alpha_gain=0.98)

        # 4. Chrome & bone hex-cell hull shards
        rng_shards = np.random.default_rng(SEED + spec["salt"] + 17)
        shard_env = smoothstep(0.05, 0.22, t) * late_fade
        if shard_env > 0.02:
            _draw_hex_shards(
                fb, x, y, t, count=10, rng=rng_shards,
                base_r=0.05, spread=0.74, size_scale=0.95, fade=shard_env, spin_rate=2.8,
            )

        # 5. Molten slag & teal sparks
        rng_sparks = np.random.default_rng(SEED + spec["salt"] + 31)
        spark_env = (0.40 + 0.60 * smoothstep(0.0, 0.20, t)) * (1.0 - smoothstep(0.48, 1.0, t))
        if f == n_frames - 1:
            spark_env = 0.18
        _draw_slag_sparks(
            fb, x, y, t, count=14, rng=rng_sparks,
            r_start=0.06, r_end=0.86, width=0.026, fade=spark_env, teal_ratio=0.28,
        )

        frames.append(fb.finalize(x, y, edge_margin=0.90))

    strip = np.concatenate(frames, axis=1)
    RENDER_CACHE["explosion_large"] = strip
    return strip


def build_impact_spark():
    """128x32 (4 x 32x32): Crisp biomech molten-slag & teal hit spark."""
    spec = ASSETS["impact_spark"]
    fw, fh = spec["frame_size"]
    n_frames = spec["frames"]
    x, y = make_grid(fw, fh)
    r = np.sqrt(x * x + y * y)
    ang = np.arctan2(y, x)

    frames = []
    # Explicit timing curve: f0 small pinprick, f1 peak burst, f2 expanding fade, f3 faint embers
    radii = (0.24, 0.52, 0.44, 0.26)
    intensities = (0.78, 1.25, 0.85, 0.28)
    for f in range(n_frames):
        t = f / float(n_frames - 1)
        fb = FrameBuffer(fw, fh)

        core_r = radii[f]
        amp = intensities[f]

        # Starburst rays (6-point hex star + diagonal slag spikes)
        star = (np.abs(np.cos(3.0 * ang + 0.25)) ** 5.0) * np.exp(-((r / max(core_r * 1.45, 0.08)) ** 1.6))
        fb.add_glow(_pal("amber_honey"), star * amp * 1.10, alpha_gain=0.92)

        # Central hot flash
        core = np.exp(-((r / max(core_r * 0.55, 0.06)) ** 2.0))
        fb.add_glow(_pal("amber_hot"), core * amp * 1.35, alpha_gain=0.98)

        # Teal bioluminescent cross-glint
        teal_star = (np.abs(np.sin(2.0 * ang + 0.4)) ** 6.0) * np.exp(-((r / max(core_r * 1.20, 0.08)) ** 1.8))
        fb.add_glow(_pal("teal_bright"), teal_star * amp * 0.85, alpha_gain=0.85)

        # Outgoing molten slag micro-sparks
        rng_sp = np.random.default_rng(SEED + spec["salt"] + 7)
        spark_fade = (0.35, 1.0, 0.72, 0.26)[f]
        _draw_slag_sparks(
            fb, x, y, t, count=6, rng=rng_sp,
            r_start=0.10, r_end=0.76, width=0.055, fade=spark_fade, teal_ratio=0.33,
        )

        frames.append(fb.finalize(x, y, edge_margin=0.84))

    strip = np.concatenate(frames, axis=1)
    RENDER_CACHE["impact_spark"] = strip
    return strip


def build_smoke_puff():
    """384x64 (6 x 64x64): Dissipating biomech steam & gunmetal puff."""
    spec = ASSETS["smoke_puff"]
    fw, fh = spec["frame_size"]
    n_frames = spec["frames"]
    x, y = make_grid(fw, fh)

    rng = np.random.default_rng(SEED + spec["salt"])
    n1 = fbm(x, y, rng, octaves=4, base_freq=3.0)
    n2 = fbm(x + 2.1, y - 1.4, rng, octaves=3, base_freq=5.2)

    # 6 deterministic billowing steam lobes orbiting center
    lobes = []
    for i in range(6):
        a = (i / 6.0) * math.tau + rng.uniform(-0.25, 0.25)
        lobes.append((a, rng.uniform(0.65, 1.10), rng.uniform(0.22, 0.34)))

    frames = []
    # Grow -> peak (f2) -> dissipate (f5 nearly transparent)
    alpha_curve = (0.52, 0.86, 0.96, 0.76, 0.46, 0.16)
    scale_curve = (0.34, 0.56, 0.74, 0.86, 0.94, 1.00)

    for f in range(n_frames):
        t = f / float(n_frames - 1)
        fb = FrameBuffer(fw, fh)
        sc = scale_curve[f]
        env = alpha_curve[f]

        density = np.zeros_like(x, dtype=np.float32)
        for idx, (a, spd, lr) in enumerate(lobes):
            curl = a + t * (0.45 if idx % 2 == 0 else -0.45)
            dist = 0.28 * sc * spd
            lx = math.cos(curl) * dist
            ly = math.sin(curl) * dist
            d = np.sqrt((x - lx) ** 2 + (y - ly) ** 2)
            lobe_r = lr * (0.55 + 0.65 * sc)
            lobe_val = np.exp(-((d / max(lobe_r, 0.08)) ** 2.1))
            density = np.maximum(density, lobe_val)

        # Central steam body that hollows slightly as it dissipates
        r = np.sqrt(x * x + y * y)
        center_puff = np.exp(-((r / max(0.36 * sc, 0.08)) ** 2.0)) * (1.0 - 0.55 * t)
        density = np.maximum(density, center_puff)

        # Modulate with billowing FBM noise for steamy wisps
        wispy = np.clip(density * (0.62 + 0.65 * n1) - 0.12 * t * (1.0 - n2), 0.0, 1.0)
        puff_a = wispy * env

        # Gunmetal base shadow -> bone/steam highlight -> faint warm amber/teal vent glow early on
        fb.over(_pal("gunmetal_mid"), puff_a * 0.88)
        fb.over(_pal("steam_mid"), puff_a * (0.35 + 0.55 * n2))
        fb.over(_pal("bone_light"), puff_a * np.clip((n1 - 0.35) * 1.4, 0.0, 1.0) * 0.55)

        # Early hot steam core + subtle teal coolant vapor
        core_glow = np.exp(-((r / max(0.24 * sc, 0.06)) ** 2.0)) * (1.0 - smoothstep(0.0, 0.65, t))
        fb.add_glow(_pal("amber_honey"), core_glow * 0.42, alpha_gain=0.50)
        fb.add_glow(_pal("teal_bright"), puff_a * (1.0 - t) * 0.22, alpha_gain=0.30)

        frames.append(fb.finalize(x, y, edge_margin=0.88))

    strip = np.concatenate(frames, axis=1)
    RENDER_CACHE["smoke_puff"] = strip
    return strip


def build_shockwave_ring():
    """768x128 (6 x 128x128): Expanding hex-faceted biomech shockwave ring."""
    spec = ASSETS["shockwave_ring"]
    fw, fh = spec["frame_size"]
    n_frames = spec["frames"]
    x, y = make_grid(fw, fh)
    r = np.sqrt(x * x + y * y)
    ang = np.arctan2(y, x)

    frames = []
    radii = (0.18, 0.34, 0.50, 0.64, 0.76, 0.84)
    thicknesses = (0.070, 0.068, 0.056, 0.044, 0.032, 0.022)
    env_curve = (0.82, 1.15, 1.08, 0.82, 0.48, 0.18)

    for f in range(n_frames):
        t = f / float(n_frames - 1)
        fb = FrameBuffer(fw, fh)

        rad = radii[f]
        thick = thicknesses[f]
        env = env_curve[f]

        # Blend circle and regular hexagon for unmistakable biomech Hive Forge geometry
        d_hex = hex_sdf(x, y, rad * 0.90, rot=t * 0.35)
        d_circ = r - rad
        d_ring = 0.55 * d_circ + 0.45 * d_hex

        # Outer bioluminescent teal aura
        outer_halo = np.exp(-(((d_ring - thick * 0.35) / (thick * 1.45)) ** 2)) * env
        fb.add_glow(_pal("teal_deep"), outer_halo * 0.65, alpha_gain=0.72)
        fb.add_glow(_pal("teal_bright"), outer_halo * 0.95, alpha_gain=0.88)

        # Primary amber-honey shock ridge
        main_ring = np.exp(-((d_ring / max(thick * 0.72, 0.012)) ** 2)) * env
        fb.add_glow(_pal("amber_honey"), main_ring * 1.25, alpha_gain=0.95)

        # Razor-bright chrome/white inner crest
        crest = np.exp(-((d_ring / max(thick * 0.32, 0.008)) ** 2)) * env
        fb.add_glow(_pal("amber_hot"), crest * 1.35, alpha_gain=0.98)

        # 6 hex-vertex energy nodes riding the shockwave
        node_mod = (np.abs(np.cos(3.0 * ang - t * 1.05)) ** 8.0) * main_ring
        fb.add_glow(_pal("chrome_hot"), node_mod * 0.95, alpha_gain=0.90)

        # Small central flash on frame 0-1 only
        if f <= 1:
            flash = np.exp(-((r / (0.14 + 0.06 * f)) ** 2)) * (0.90 if f == 0 else 0.40)
            fb.add_glow(_pal("amber_hot"), flash, alpha_gain=0.95)

        frames.append(fb.finalize(x, y, edge_margin=0.90))

    strip = np.concatenate(frames, axis=1)
    RENDER_CACHE["shockwave_ring"] = strip
    return strip


def build_muzzle_flash():
    """96x32 (3 x 32x32): Forward-pointing (+X) biomech muzzle flash."""
    spec = ASSETS["muzzle_flash"]
    fw, fh = spec["frame_size"]
    n_frames = spec["frames"]
    x, y = make_grid(fw, fh)

    frames = []
    # f0: compact ignition, f1: peak forward lance + side vents, f2: fading forward wisps
    for f in range(n_frames):
        fb = FrameBuffer(fw, fh)

        if f == 0:
            # Small ignition spark slightly left-of-center pointing right
            dx = (x + 0.06) / 0.38
            dy = y / 0.24
            cone = np.exp(-(dx * dx + dy * dy))
            tip = np.exp(-(((x - 0.14) / 0.26) ** 2 + (y / 0.10) ** 2)) * smoothstep(-0.15, 0.10, x)
            fb.add_glow(_pal("amber_honey"), (cone * 0.95 + tip * 0.85), alpha_gain=0.92)
            fb.add_glow(_pal("amber_hot"), np.exp(-(((x + 0.02) / 0.16) ** 2 + (y / 0.14) ** 2)) * 1.25, alpha_gain=0.96)
            fb.add_glow(_pal("teal_bright"), np.exp(-(((x + 0.12) / 0.18) ** 2 + (y / 0.28) ** 2)) * 0.55, alpha_gain=0.75)

        elif f == 1:
            # Peak forward-pointing (+X) teardrop/lance cone + angled chrome/teal side vents
            # Tapered width narrows toward +X tip
            t_x = np.clip((x + 0.42) / 1.18, 0.0, 1.0)
            half_w = 0.42 * (1.0 - 0.82 * (t_x ** 0.85)) * smoothstep(-0.55, -0.22, x) * (1.0 - smoothstep(0.62, 0.86, x))
            cone_d = np.abs(y) / np.maximum(half_w, 0.02)
            cone = np.exp(-(cone_d ** 2.0)) * smoothstep(-0.52, -0.25, x) * (1.0 - smoothstep(0.55, 0.85, x))

            fb.add_glow(_pal("slag_orange"), cone * 0.90, alpha_gain=0.90)
            fb.add_glow(_pal("amber_honey"), cone * 1.25, alpha_gain=0.96)

            # Hot incandescent inner lance
            core_d = np.abs(y) / np.maximum(half_w * 0.48, 0.015)
            core = np.exp(-(core_d ** 2.0)) * smoothstep(-0.44, -0.18, x) * (1.0 - smoothstep(0.32, 0.72, x))
            fb.add_glow(_pal("amber_hot"), core * 1.50, alpha_gain=0.98)

            # Biomech side-vent flare jets sweep BACK from the lance so the chevron reads as pointing forward (+X)
            for sign in (-1.0, 1.0):
                d_vent, seg_t = segment_dist(x, y, -0.02, 0.0, -0.40, sign * 0.52)
                vent = np.exp(-((d_vent / (0.095 * (1.0 - 0.45 * seg_t))) ** 2)) * (1.0 - 0.35 * seg_t)
                fb.add_glow(_pal("teal_bright"), vent * 0.92, alpha_gain=0.88)
                fb.add_glow(_pal("chrome_hot"), np.exp(-((d_vent / 0.042) ** 2)) * 0.80, alpha_gain=0.90)

        else:
            # Frame 2: fading forward embers & steam wisps (much lower alpha than peak)
            d_jet, seg_t = segment_dist(x, y, -0.18, 0.0, 0.46, 0.0)
            jet = np.exp(-((d_jet / (0.14 * (1.0 - 0.35 * seg_t))) ** 2)) * (0.42 - 0.12 * seg_t)
            fb.add_glow(_pal("amber_honey"), jet * 0.55, alpha_gain=0.62)
            fb.add_glow(_pal("steam_mid"), np.exp(-(((x + 0.02) / 0.28) ** 2 + (y / 0.22) ** 2)) * 0.26, alpha_gain=0.45)

            # Two tiny trailing sparks flying forward-right
            for sy in (-0.22, 0.20):
                d_sp = np.sqrt((x - 0.32) ** 2 + (y - sy) ** 2)
                fb.add_glow(_pal("teal_bright"), np.exp(-((d_sp / 0.085) ** 2)) * 0.38, alpha_gain=0.65)

        frames.append(fb.finalize(x, y, edge_margin=0.86))

    strip = np.concatenate(frames, axis=1)
    RENDER_CACHE["muzzle_flash"] = strip
    return strip


# ---------------------------------------------------------------------------
# Contact sheet (all 6 strips enlarged on a dark background)
# ---------------------------------------------------------------------------

def build_contact_sheet():
    cs = STYLE["contact_sheet"]
    pad = cs["padding"]
    gap = cs["row_gap"]
    header_h = cs["header_h"]
    label_h = cs["row_label_h"]

    # Enlarge smaller strips so every strip is big, legible, and fits cleanly
    row_scales = {
        "explosion_small": 2,
        "explosion_large": 1,
        "impact_spark": 4,
        "smoke_puff": 2,
        "shockwave_ring": 1,
        "muzzle_flash": 4,
    }

    row_infos = []
    max_row_w = 0
    total_h = pad + header_h
    for key in ASSET_ORDER:
        strip = RENDER_CACHE[key]
        sh, sw, _ = strip.shape
        sc = row_scales[key]
        dw, dh = sw * sc, sh * sc
        max_row_w = max(max_row_w, dw)
        row_infos.append((key, strip, sc, dw, dh))
        total_h += label_h + dh + 8 + gap
    total_h += pad - gap

    canvas_w = max_row_w + pad * 2 + 8
    canvas_h = total_h
    canvas = np.zeros((canvas_h, canvas_w, 4), dtype=np.uint8)
    canvas[:, :] = cs["bg"]

    draw_text(
        canvas,
        pad,
        pad + 4,
        "LEVEL 5 HIVE FORGE VFX STRIPS - BIOMECH HIT EFFECTS",
        cs["title_color"],
        scale=2,
    )
    draw_text(
        canvas,
        pad,
        pad + 24,
        "ENLARGED ON DARK BACKGROUND - GROW PEAK FADE",
        cs["sub_color"],
        scale=1,
    )

    y_cur = pad + header_h
    for key, strip, sc, dw, dh in row_infos:
        spec = ASSETS[key]
        fw, fh = spec["frame_size"]
        n_frames = spec["frames"]
        label = f"{key} ({spec['size'][0]}x{spec['size'][1]}, {n_frames}x {fw}x{fh}, {sc}x preview)"
        draw_text(canvas, pad, y_cur + 4, label, cs["label_color"], scale=1)
        y_cur += label_h

        px0, py0 = pad, y_cur
        pw, ph = dw + 8, dh + 8
        canvas[py0:py0 + ph, px0:px0 + pw] = cs["panel_bg"]

        # Frame grid dividers
        cell_w = fw * sc
        for i in range(1, n_frames):
            gx = px0 + 4 + i * cell_w
            canvas[py0 + 2:py0 + ph - 2, gx:gx + 1] = cs["grid_line"]

        # Border
        canvas[py0:py0 + 2, px0:px0 + pw] = cs["border"]
        canvas[py0 + ph - 2:py0 + ph, px0:px0 + pw] = cs["border"]
        canvas[py0:py0 + ph, px0:px0 + 2] = cs["border"]
        canvas[py0:py0 + ph, px0 + pw - 2:px0 + pw] = cs["border"]

        alpha_blit(canvas, strip, px0 + 4, py0 + 4, scale=sc)
        y_cur += ph + gap

    out_path = os.path.join(OUT_DIR, CONTACT_SHEET_NAME)
    write_png(out_path, canvas)
    print(f"level5 vfx rendered {CONTACT_SHEET_NAME} ({canvas_w}x{canvas_h}) -> {out_path}", flush=True)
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
    for key in ASSET_ORDER:
        strip = BUILDERS[key]()
        out_path = os.path.join(OUT_DIR, ASSETS[key]["filename"])
        write_png(out_path, strip)
        print(
            f"level5 vfx rendered {ASSETS[key]['filename']} "
            f"({strip.shape[1]}x{strip.shape[0]}) -> {out_path}",
            flush=True,
        )
    build_contact_sheet()


if __name__ == "__main__":
    main()
