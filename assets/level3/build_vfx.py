"""Procedural Level 3 (Crimson Vein) VFX flipbook strips (ART-L3VFX).

Imports shared Level 3 blood palette, PNG I/O, downsampling, and contact-sheet
drawing helpers from assets/level3/build_bullets.py and build_enemies.py
(read-only) when available, with a pure-numpy fallback if run outside Blender.

Generates six deterministic 8-bit RGBA PNG animation strips (organic blood,
wet crimson/dark maroon, glossy droplets, cell-membrane rings, pale plasma
highlights, additive-friendly bright cores, transparent background, subject
centred per frame) plus an enlarged contact sheet on a dark background:
  - explosion_small_strip8.png  (512x64,   8 x 64x64)
  - explosion_large_strip10.png (1280x128, 10 x 128x128)
  - impact_spark_strip4.png     (128x32,   4 x 32x32)
  - smoke_puff_strip6.png       (384x64,   6 x 64x64)
  - shockwave_ring_strip6.png   (768x128,  6 x 128x128)
  - muzzle_flash_strip3.png     (96x32,    3 x 32x32, pointing right +X)
  - vfx_contact.png             (all six strips enlarged on a dark background)

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level3/build_vfx.py
"""
import math
import os
import struct
import sys
import zlib

import numpy as np

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

try:
    import build_bullets as l3_bul  # noqa: E402
    import build_enemies as l3_en  # noqa: E402
except ImportError:
    l3_bul = None
    l3_en = None

OUT_DIR = os.environ.get("LEVEL3_OUT") or SCRIPT_DIR

SEED = 3719

ASSETS = {
    "explosion_small": {
        "filename": "explosion_small_strip8.png",
        "kind": "strip",
        "size": (512, 64),
        "frames": 8,
        "cell": (64, 64),
    },
    "explosion_large": {
        "filename": "explosion_large_strip10.png",
        "kind": "strip",
        "size": (1280, 128),
        "frames": 10,
        "cell": (128, 128),
    },
    "impact_spark": {
        "filename": "impact_spark_strip4.png",
        "kind": "strip",
        "size": (128, 32),
        "frames": 4,
        "cell": (32, 32),
    },
    "smoke_puff": {
        "filename": "smoke_puff_strip6.png",
        "kind": "strip",
        "size": (384, 64),
        "frames": 6,
        "cell": (64, 64),
    },
    "shockwave_ring": {
        "filename": "shockwave_ring_strip6.png",
        "kind": "strip",
        "size": (768, 128),
        "frames": 6,
        "cell": (128, 128),
    },
    "muzzle_flash": {
        "filename": "muzzle_flash_strip3.png",
        "kind": "strip",
        "size": (96, 32),
        "frames": 3,
        "cell": (32, 32),
    },
}

CONTACT_SHEET_NAME = "vfx_contact"

STYLE = {
    "seed": SEED,
    "supersample": 2,
    "palette": {
        "maroon_dark": (0.20, 0.015, 0.048),
        "crimson_deep": (0.46, 0.025, 0.068),
        "crimson_mid": (0.78, 0.075, 0.135),
        "crimson_bright": (0.96, 0.20, 0.28),
        "membrane_pink": (0.99, 0.48, 0.60),
        "plasma_mid": (1.00, 0.64, 0.84),
        "plasma_pale": (1.00, 0.90, 0.94),
        "core_white": (1.00, 0.98, 0.96),
        "mist_maroon": (0.36, 0.040, 0.105),
        "mist_rose": (0.74, 0.19, 0.30),
        "specular": (1.00, 0.96, 0.98),
    },
    "contact_sheet": {
        "width": 1400,
        "height": 1000,
        "bg_dark": (12, 5, 9, 255),
        "panel_bg": (20, 8, 14, 255),
        "frame_border": (96, 28, 46, 255),
        "cell_tick": (64, 20, 34, 255),
        "label_color": (246, 218, 224, 255),
        "sub_label_color": (196, 134, 150, 255),
    },
    "fx": {
        "explosion_small": {
            "salt": 101,
            "droplet_count": 10,
            "lobe_count": 7,
            "max_radius": 0.78,
        },
        "explosion_large": {
            "salt": 202,
            "droplet_count": 18,
            "lobe_count": 11,
            "max_radius": 0.82,
        },
        "impact_spark": {
            "salt": 303,
            "ray_count": 5,
            "droplet_count": 6,
            "max_radius": 0.78,
        },
        "smoke_puff": {
            "salt": 404,
            "lobe_count": 8,
            "max_radius": 0.78,
        },
        "shockwave_ring": {
            "salt": 505,
            "node_count": 12,
            "min_radius": 0.16,
            "max_radius": 0.80,
        },
        "muzzle_flash": {
            "salt": 606,
            "tendril_count": 5,
            "droplet_count": 4,
        },
    },
}

# Sync base blood tones from build_bullets if imported.
if l3_bul is not None and isinstance(getattr(l3_bul, "STYLE", None), dict):
    _bp = l3_bul.STYLE.get("palette", {})
    if "crimson_deep" in _bp:
        STYLE["palette"]["crimson_deep"] = tuple(_bp["crimson_deep"][:3])
    if "crimson_bright" in _bp:
        STYLE["palette"]["crimson_bright"] = tuple(_bp["crimson_bright"][:3])
    if "plasma_hot" in _bp:
        STYLE["palette"]["plasma_pale"] = tuple(_bp["plasma_hot"][:3])

RENDER_CACHE = {}


# ---------------------------------------------------------------------------
# PNG I/O & pixel helpers (reusing build_enemies when available)
# ---------------------------------------------------------------------------

def _fallback_png_chunk(tag, body):
    crc = zlib.crc32(tag + body) & 0xFFFFFFFF
    return struct.pack(">I", len(body)) + tag + body + struct.pack(">I", crc)


def write_png(path, arr):
    if l3_en is not None and hasattr(l3_en, "write_png"):
        return l3_en.write_png(path, arr)
    arr = np.ascontiguousarray(arr, dtype=np.uint8)
    h, w, c = arr.shape
    if c != 4:
        raise ValueError("write_png expects RGBA (H, W, 4)")
    raw = bytearray()
    for y in range(h):
        raw.append(0)
        raw.extend(arr[y].tobytes())
    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    data = b"".join([
        b"\x89PNG\r\n\x1a\n",
        _fallback_png_chunk(b"IHDR", ihdr),
        _fallback_png_chunk(b"IDAT", zlib.compress(bytes(raw), level=6)),
        _fallback_png_chunk(b"IEND", b""),
    ])
    os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
    with open(path, "wb") as f:
        f.write(data)


def downsample_premultiplied(arr, factor):
    if factor <= 1:
        return arr
    if l3_en is not None and hasattr(l3_en, "downsample_premultiplied"):
        return l3_en.downsample_premultiplied(arr, factor)
    h, w, _ = arr.shape
    nh, nw = h // factor, w // factor
    f = arr.astype(np.float32) / 255.0
    a = f[:, :, 3:4]
    pm = np.concatenate([f[:, :, :3] * a, a], axis=2)
    pm = pm.reshape(nh, factor, nw, factor, 4).mean(axis=(1, 3))
    out_a = pm[:, :, 3:4]
    out_rgb = np.where(out_a > 1e-5, pm[:, :, :3] / np.maximum(out_a, 1e-5), 0.0)
    out = np.concatenate([np.clip(out_rgb, 0.0, 1.0), np.clip(out_a, 0.0, 1.0)], axis=2)
    return np.round(out * 255.0).astype(np.uint8)


def draw_text(canvas, x, y, text, color, scale=2):
    if l3_en is not None and hasattr(l3_en, "draw_text"):
        return l3_en.draw_text(canvas, x, y, text, color, scale=scale)


def alpha_blit(canvas, sprite, x, y, scale=1):
    if l3_en is not None and hasattr(l3_en, "alpha_blit"):
        return l3_en.alpha_blit(canvas, sprite, x, y, scale=scale)
    if scale > 1:
        sprite = np.repeat(np.repeat(sprite, scale, axis=0), scale, axis=1)
    sh, sw = sprite.shape[:2]
    ch, cw = canvas.shape[:2]
    x0, y0 = max(0, x), max(0, y)
    x1, y1 = min(cw, x + sw), min(ch, y + sh)
    if x1 <= x0 or y1 <= y0:
        return
    src = sprite[y0 - y:y1 - y, x0 - x:x1 - x].astype(np.float32) / 255.0
    dst = canvas[y0:y1, x0:x1].astype(np.float32) / 255.0
    sa = src[:, :, 3:4]
    out_rgb = src[:, :, :3] * sa + dst[:, :, :3] * (1.0 - sa)
    out_a = sa + dst[:, :, 3:4] * (1.0 - sa)
    out = np.concatenate([np.clip(out_rgb, 0.0, 1.0), np.clip(out_a, 0.0, 1.0)], axis=2)
    canvas[y0:y1, x0:x1] = np.round(out * 255.0).astype(np.uint8)


# ---------------------------------------------------------------------------
# Procedural canvas & organic blood-VFX math helpers
# ---------------------------------------------------------------------------

def _pal(key):
    return np.array(STYLE["palette"][key], dtype=np.float32)


def _grid(w, h):
    """Return normalized (X, Y) coordinates in [-1, 1] with (0, 0) at frame centre."""
    xs = (np.arange(w, dtype=np.float32) + 0.5) / float(w) * 2.0 - 1.0
    ys = (np.arange(h, dtype=np.float32) + 0.5) / float(h) * 2.0 - 1.0
    return np.meshgrid(xs, ys)


def _smoothstep(edge0, edge1, x):
    t = np.clip((x - edge0) / max(edge1 - edge0, 1e-6), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def _fbm_trig(x, y, rng, octaves=3, freq=3.0):
    """Fast deterministic trigonometric organic noise in [-1, 1]."""
    val = np.zeros_like(x, dtype=np.float32)
    amp = 0.55
    f = float(freq)
    norm = 0.0
    for _ in range(octaves):
        ang = float(rng.uniform(0.0, math.tau))
        ca, sa = math.cos(ang), math.sin(ang)
        p1 = float(rng.uniform(0.0, math.tau))
        p2 = float(rng.uniform(0.0, math.tau))
        rx = x * ca - y * sa
        ry = x * sa + y * ca
        val += amp * (np.sin(rx * f + p1) * np.cos(ry * f * 1.13 + p2))
        norm += amp
        amp *= 0.52
        f *= 1.95
    return val / max(norm, 1e-5)


def _new_layer(w, h):
    """Premultiplied float32 RGBA accumulator (H, W, 4)."""
    return np.zeros((h, w, 4), dtype=np.float32)


def _over(acc, rgb, alpha):
    """Porter-Duff source-over onto premultiplied float32 accumulator."""
    a = np.clip(alpha, 0.0, 1.0).astype(np.float32)
    a3 = a[:, :, None]
    if rgb.ndim == 1:
        src_pm = rgb[None, None, :] * a3
    else:
        src_pm = rgb * a3
    inv_a = 1.0 - a3
    acc[:, :, :3] = src_pm + acc[:, :, :3] * inv_a
    acc[:, :, 3:4] = a3 + acc[:, :, 3:4] * inv_a


def _add_glow(acc, rgb, intensity, alpha_gain=0.85):
    """Additive-friendly bright plasma core lift."""
    g = np.clip(intensity, 0.0, 1.5).astype(np.float32)
    g3 = g[:, :, None]
    if rgb.ndim == 1:
        add_rgb = rgb[None, None, :] * g3
    else:
        add_rgb = rgb * g3
    acc[:, :, :3] = np.clip(acc[:, :, :3] + add_rgb, 0.0, 1.0)
    acc[:, :, 3:4] = np.clip(acc[:, :, 3:4] + g3 * alpha_gain * (1.0 - acc[:, :, 3:4]), 0.0, 1.0)


def _edge_fade_mask(x, y, margin=0.92):
    """Keep corners and frame borders strictly transparent."""
    mx = 1.0 - _smoothstep(margin - 0.10, margin, np.abs(x))
    my = 1.0 - _smoothstep(margin - 0.10, margin, np.abs(y))
    return mx * my


def _finalize_frame(acc, x, y, ss):
    """Convert premultiplied float32 canvas to straight uint8 RGBA and downsample."""
    mask = _edge_fade_mask(x, y, margin=0.94)
    acc[:, :, :3] *= mask[:, :, None]
    acc[:, :, 3] *= mask
    a = np.clip(acc[:, :, 3:4], 0.0, 1.0)
    rgb = np.where(a > 1e-4, np.clip(acc[:, :, :3] / np.maximum(a, 1e-4), 0.0, 1.0), 0.0)
    # Zero out imperceptible sub-1/255 alpha dust for clean alpha channels
    clean_a = np.where(a * 255.0 >= 1.5, a, 0.0)
    rgb = np.where(clean_a > 0.0, rgb, 0.0)
    hi = np.round(np.concatenate([rgb, clean_a], axis=2) * 255.0).astype(np.uint8)
    return downsample_premultiplied(hi, ss)


def _draw_blood_droplet(acc, x, y, cx, cy, rad, angle, stretch, opacity):
    """Paint a glossy wet blood droplet with dark rim, crimson body & specular glint."""
    dx = x - cx
    dy = y - cy
    ca = math.cos(-angle)
    sa = math.sin(-angle)
    lx = dx * ca - dy * sa
    ly = dx * sa + dy * ca
    # Teardrop taper toward the trailing (-lx) side
    taper = np.where(lx < 0.0, 1.0 + np.clip(-lx / max(rad * stretch, 1e-4), 0.0, 1.2) * 0.65, 1.0)
    d = np.sqrt((lx / max(rad * stretch, 1e-4)) ** 2 + (ly * taper / max(rad, 1e-4)) ** 2)
    mask = (1.0 - _smoothstep(0.72, 1.05, d)) * opacity
    if float(mask.max()) < 1e-3:
        return
    # Rim shading: dark maroon outer edge -> bright wet crimson interior
    rim_t = _smoothstep(0.25, 0.92, d)[:, :, None]
    body_rgb = _pal("crimson_bright") * (1.0 - rim_t) + _pal("maroon_dark") * rim_t
    _over(acc, body_rgb, mask)
    # Wet specular highlight offset toward upper-left (-0.28, -0.28)
    sd = np.sqrt(((dx + rad * 0.28) / max(rad * 0.42, 1e-4)) ** 2
                 + ((dy + rad * 0.28) / max(rad * 0.36, 1e-4)) ** 2)
    spec = (1.0 - _smoothstep(0.0, 1.0, sd)) * opacity * 0.92 * (mask > 0.05)
    _add_glow(acc, _pal("specular"), spec, alpha_gain=0.45)


def _draw_membrane_ring(acc, x, y, r, theta, radius, thickness, wobble_amp, wobble_phase, opacity, rng_freqs):
    """Paint an organic cell-membrane ring with crimson outer wall and pale plasma inner crest."""
    wob = np.zeros_like(theta)
    for freq, amp, ph in rng_freqs:
        wob += amp * np.sin(theta * freq + ph + wobble_phase)
    ring_r = radius * (1.0 + wobble_amp * wob)
    dist = np.abs(r - ring_r)
    outer = np.exp(-((dist / max(thickness, 1e-4)) ** 2)) * opacity
    inner_crest = np.exp(-(((r - (ring_r - thickness * 0.22)) / max(thickness * 0.42, 1e-4)) ** 2)) * opacity
    # Outer dark maroon/crimson wall
    wall_t = _smoothstep(0.0, thickness * 1.4, dist)[:, :, None]
    wall_rgb = _pal("membrane_pink") * (1.0 - wall_t) + _pal("crimson_deep") * wall_t
    _over(acc, wall_rgb, outer * 0.92)
    # Luminous pale-plasma inner crest
    _add_glow(acc, _pal("plasma_pale"), inner_crest * 0.85, alpha_gain=0.55)


def _render_strip(key, frame_fn):
    spec = ASSETS[key]
    frames = spec["frames"]
    cw, ch = spec["cell"]
    ss = STYLE["supersample"]
    sw, sh = cw * ss, ch * ss
    x, y = _grid(sw, sh)
    cells = []
    for idx in range(frames):
        acc = _new_layer(sw, sh)
        frame_fn(acc, x, y, idx, frames)
        cells.append(_finalize_frame(acc, x, y, ss))
    strip = np.concatenate(cells, axis=1)
    assert strip.shape == (spec["size"][1], spec["size"][0], 4), (
        f"{key} size mismatch: {strip.shape} vs {spec['size']}"
    )
    out_path = os.path.join(OUT_DIR, spec["filename"])
    write_png(out_path, strip)
    RENDER_CACHE[key] = strip
    print(f"level3 vfx rendered {spec['filename']} ({strip.shape[1]}x{strip.shape[0]}) -> {out_path}", flush=True)
    return strip


# ---------------------------------------------------------------------------
# Six Level 3 Blood-VFX Strip Builders
# ---------------------------------------------------------------------------

def build_explosion_small():
    """512x64 (8 x 64x64): small organic blood-cell rupture burst."""
    cfg = STYLE["fx"]["explosion_small"]
    rng = np.random.default_rng(SEED + cfg["salt"])
    lobe_angles = np.linspace(0.0, math.tau, cfg["lobe_count"], endpoint=False) + rng.uniform(-0.22, 0.22, cfg["lobe_count"])
    lobe_speeds = rng.uniform(0.65, 1.05, cfg["lobe_count"])
    lobe_radii = rng.uniform(0.18, 0.28, cfg["lobe_count"])
    drop_angles = np.linspace(0.0, math.tau, cfg["droplet_count"], endpoint=False) + rng.uniform(-0.25, 0.25, cfg["droplet_count"])
    drop_speeds = rng.uniform(0.58, 0.96, cfg["droplet_count"])
    drop_sizes = rng.uniform(0.048, 0.088, cfg["droplet_count"])
    ring_freqs = [(3, 0.55, float(rng.uniform(0, math.tau))), (5, 0.35, float(rng.uniform(0, math.tau)))]

    def draw_frame(acc, x, y, idx, total):
        t = idx / float(total - 1)
        r = np.sqrt(x * x + y * y)
        theta = np.arctan2(y, x)
        # Grow quickly, peak around frame 2-3, fade cleanly by frame 7
        grow = math.pow(t, 0.58) if t > 0.0 else 0.0
        fade = math.pow(1.0 - t, 1.15) if t < 1.0 else 0.0
        env = 0.38 + 0.62 * math.sin(min(t * 2.2, 1.0) * math.pi * 0.5)
        alpha_env = max(0.18, fade * 1.15) if idx == total - 1 else min(1.0, env * (0.28 + 0.92 * fade))
        if idx == 0:
            alpha_env = 0.92

        # 1. Outer dark-maroon / crimson organic rupture lobes
        base_rad = (0.17 + 0.50 * grow) * cfg["max_radius"]
        noise_rng = np.random.default_rng(SEED + cfg["salt"] + 17)
        warp = _fbm_trig(x * 1.6, y * 1.6, noise_rng, octaves=3, freq=3.4)
        cloud_alpha = 0.90 * (1.0 - 0.78 * math.pow(t, 1.25))
        if idx == 0:
            cloud_alpha = 0.85
        for ang, spd, lr in zip(lobe_angles, lobe_speeds, lobe_radii):
            dist_c = base_rad * (0.14 + 0.58 * grow) * spd
            lx = math.cos(ang) * dist_c
            ly = math.sin(ang) * dist_c
            rad = lr * (0.45 + 0.88 * grow) * (1.0 - 0.30 * t)
            d = np.sqrt((x - lx) ** 2 + (y - ly) ** 2) + warp * 0.06 * (0.3 + grow)
            # Hollow out center slightly in late frames
            hollow = _smoothstep(0.05, 0.30 * grow + 0.05, r) if t > 0.45 else 1.0
            m = (1.0 - _smoothstep(rad * 0.45, rad, d)) * cloud_alpha * (0.35 + 0.65 * hollow)
            shade = _smoothstep(rad * 0.15, rad * 0.95, d)[:, :, None]
            col = _pal("crimson_bright") * (1.0 - shade) + _pal("maroon_dark") * shade
            _over(acc, col, m)

        # 2. Expanding organic cell-membrane ring (frames 1..6)
        if 0 < idx < total - 1:
            ring_r = (0.20 + 0.64 * grow) * cfg["max_radius"]
            ring_op = 0.88 * math.sin(t * math.pi)
            _draw_membrane_ring(acc, x, y, r, theta, ring_r, 0.045 * (1.15 - 0.5 * t), 0.08, t * 2.0, ring_op, ring_freqs)

        # 3. Additive-friendly bright pale-plasma core (strong early, fades fast)
        core_r = (0.15 + 0.24 * math.sin(min(t * 2.6, 1.0) * math.pi)) * (1.0 - 0.65 * t)
        core_str = max(0.0, 1.15 * math.pow(1.0 - t, 1.55))
        if core_str > 0.02 and core_r > 0.02:
            core_g = np.exp(-((r / max(core_r, 1e-4)) ** 2)) * core_str
            _add_glow(acc, _pal("plasma_mid"), core_g * 0.75, alpha_gain=0.65)
            hot_g = np.exp(-((r / max(core_r * 0.55, 1e-4)) ** 2)) * core_str
            _add_glow(acc, _pal("core_white"), hot_g * 0.95, alpha_gain=0.70)

        # 4. Ejecting glossy wet blood droplets
        if idx >= 1:
            drop_op = 0.96 * (1.0 - 0.72 * math.pow(t, 1.45))
            if idx == total - 1:
                drop_op = 0.28
            for ang, spd, dsz in zip(drop_angles, drop_speeds, drop_sizes):
                dist_d = (0.14 + 0.68 * grow) * spd * cfg["max_radius"]
                dx = math.cos(ang) * dist_d
                dy = math.sin(ang) * dist_d
                sz = dsz * (1.10 - 0.45 * t)
                stretch = 1.15 + 0.65 * (1.0 - t)
                _draw_blood_droplet(acc, x, y, dx, dy, sz, ang, stretch, drop_op)

        # 5. Gentle late-frame attenuation so the final frame is wispy & nearly transparent
        if idx == total - 1:
            acc[:, :, :3] *= 0.42
            acc[:, :, 3] *= 0.42

    return _render_strip("explosion_small", draw_frame)


def build_explosion_large():
    """1280x128 (10 x 128x128): big visceral crimson-vein rupture burst."""
    cfg = STYLE["fx"]["explosion_large"]
    rng = np.random.default_rng(SEED + cfg["salt"])
    lobe_angles = np.linspace(0.0, math.tau, cfg["lobe_count"], endpoint=False) + rng.uniform(-0.18, 0.18, cfg["lobe_count"])
    lobe_speeds = rng.uniform(0.55, 1.05, cfg["lobe_count"])
    lobe_radii = rng.uniform(0.16, 0.27, cfg["lobe_count"])
    drop_angles = np.linspace(0.0, math.tau, cfg["droplet_count"], endpoint=False) + rng.uniform(-0.16, 0.16, cfg["droplet_count"])
    drop_speeds = rng.uniform(0.48, 0.98, cfg["droplet_count"])
    drop_sizes = rng.uniform(0.036, 0.072, cfg["droplet_count"])
    ring_freqs = [
        (4, 0.48, float(rng.uniform(0, math.tau))),
        (7, 0.28, float(rng.uniform(0, math.tau))),
    ]
    inner_ring_freqs = [
        (3, 0.52, float(rng.uniform(0, math.tau))),
        (6, 0.30, float(rng.uniform(0, math.tau))),
    ]

    def draw_frame(acc, x, y, idx, total):
        t = idx / float(total - 1)
        r = np.sqrt(x * x + y * y)
        theta = np.arctan2(y, x)
        grow = math.pow(t, 0.55) if t > 0.0 else 0.0
        noise_rng = np.random.default_rng(SEED + cfg["salt"] + 29)
        warp = _fbm_trig(x * 2.0, y * 2.0, noise_rng, octaves=3, freq=3.6)

        # 1. Layered maroon/crimson organic blast lobes
        base_rad = (0.14 + 0.56 * grow) * cfg["max_radius"]
        cloud_alpha = 0.94 * (1.0 - 0.80 * math.pow(t, 1.3))
        if idx == 0:
            cloud_alpha = 0.86
        for i, (ang, spd, lr) in enumerate(zip(lobe_angles, lobe_speeds, lobe_radii)):
            dist_c = base_rad * (0.10 + 0.62 * grow) * spd
            lx = math.cos(ang) * dist_c
            ly = math.sin(ang) * dist_c
            rad = lr * (0.40 + 0.95 * grow) * (1.0 - 0.28 * t)
            d = np.sqrt((x - lx) ** 2 + (y - ly) ** 2) + warp * 0.07 * (0.25 + grow)
            hollow = _smoothstep(0.06, 0.34 * grow + 0.06, r) if t > 0.40 else 1.0
            m = (1.0 - _smoothstep(rad * 0.42, rad, d)) * cloud_alpha * (0.30 + 0.70 * hollow)
            shade = _smoothstep(rad * 0.12, rad * 0.94, d)[:, :, None]
            inner_col = _pal("crimson_bright") if (i % 2 == 0) else _pal("crimson_mid")
            col = inner_col * (1.0 - shade) + _pal("maroon_dark") * shade
            _over(acc, col, m)

        # 2. Primary & secondary expanding cell-membrane rings
        if 0 < idx < total - 1:
            ring_r = (0.18 + 0.68 * grow) * cfg["max_radius"]
            ring_op = 0.92 * math.sin(t * math.pi)
            _draw_membrane_ring(acc, x, y, r, theta, ring_r, 0.040 * (1.2 - 0.55 * t), 0.07, t * 2.2, ring_op, ring_freqs)
        if 1 < idx < total - 2:
            t2 = (idx - 1) / float(total - 2)
            ring_r2 = (0.14 + 0.52 * math.pow(t2, 0.65)) * cfg["max_radius"]
            ring_op2 = 0.68 * math.sin(t2 * math.pi)
            _draw_membrane_ring(acc, x, y, r, theta, ring_r2, 0.030, 0.09, -t2 * 1.8, ring_op2, inner_ring_freqs)

        # 3. Additive-friendly pale plasma core & radiating arterial filaments
        core_r = (0.14 + 0.28 * math.sin(min(t * 2.4, 1.0) * math.pi)) * (1.0 - 0.58 * t)
        core_str = max(0.0, 1.20 * math.pow(1.0 - t, 1.45))
        if core_str > 0.02 and core_r > 0.02:
            filaments = 0.75 + 0.25 * np.sin(theta * 7.0 + warp * 3.0)
            mid_g = np.exp(-((r / max(core_r * 1.25, 1e-4)) ** 2)) * core_str * filaments
            _add_glow(acc, _pal("membrane_pink"), mid_g * 0.65, alpha_gain=0.60)
            core_g = np.exp(-((r / max(core_r * 0.78, 1e-4)) ** 2)) * core_str
            _add_glow(acc, _pal("plasma_pale"), core_g * 0.85, alpha_gain=0.65)
            hot_g = np.exp(-((r / max(core_r * 0.44, 1e-4)) ** 2)) * core_str
            _add_glow(acc, _pal("core_white"), hot_g * 0.95, alpha_gain=0.70)

        # 4. Glossy arterial blood droplets spraying outward
        if idx >= 1:
            drop_op = 0.96 * (1.0 - 0.74 * math.pow(t, 1.45))
            if idx == total - 1:
                drop_op = 0.26
            for ang, spd, dsz in zip(drop_angles, drop_speeds, drop_sizes):
                dist_d = (0.14 + 0.74 * grow) * spd * cfg["max_radius"]
                dx = math.cos(ang) * dist_d
                dy = math.sin(ang) * dist_d
                sz = dsz * (1.12 - 0.48 * t)
                stretch = 1.20 + 0.75 * (1.0 - t)
                _draw_blood_droplet(acc, x, y, dx, dy, sz, ang, stretch, drop_op)

        if idx == total - 1:
            acc[:, :, :3] *= 0.38
            acc[:, :, 3] *= 0.38

    return _render_strip("explosion_large", draw_frame)


def build_impact_spark():
    """128x32 (4 x 32x32): tiny organic crimson-plasma hit spark."""
    cfg = STYLE["fx"]["impact_spark"]
    rng = np.random.default_rng(SEED + cfg["salt"])
    ray_angles = np.linspace(0.0, math.tau, cfg["ray_count"], endpoint=False) + rng.uniform(-0.22, 0.22, cfg["ray_count"])
    ray_lens = rng.uniform(0.55, 0.82, cfg["ray_count"])
    drop_angles = np.linspace(0.25, math.tau + 0.25, cfg["droplet_count"], endpoint=False) + rng.uniform(-0.2, 0.2, cfg["droplet_count"])
    drop_speeds = rng.uniform(0.55, 0.88, cfg["droplet_count"])

    def draw_frame(acc, x, y, idx, total):
        t = idx / float(total - 1)
        r = np.sqrt(x * x + y * y)
        # Frame 0: small ignition; Frame 1: peak splash; Frame 2: expanding; Frame 3: faint
        scale_curve = (0.36, 0.92, 0.88, 0.78)[idx]
        alpha_curve = (0.88, 1.00, 0.72, 0.28)[idx]

        # 1. Organic crimson splash rays
        for ang, rlen in zip(ray_angles, ray_lens):
            ca, sa = math.cos(-ang), math.sin(-ang)
            lx = x * ca - y * sa
            ly = x * sa + y * ca
            length = rlen * scale_curve * cfg["max_radius"]
            width = 0.14 * (1.0 - 0.35 * t) * (1.0 - np.clip(lx / max(length, 1e-4), 0.0, 1.0) * 0.72)
            in_ray = (lx >= -0.06) & (lx <= length)
            d_lat = np.abs(ly) / np.maximum(width, 1e-4)
            tip_fade = 1.0 - _smoothstep(length * 0.55, length, lx)
            ray_m = np.where(in_ray, (1.0 - _smoothstep(0.3, 1.0, d_lat)) * tip_fade, 0.0) * alpha_curve
            col_t = _smoothstep(0.0, length, lx)[:, :, None]
            ray_rgb = _pal("plasma_pale") * (1.0 - col_t) + _pal("crimson_bright") * col_t
            _over(acc, ray_rgb, ray_m)

        # 2. Glossy micro blood droplets popping outward on frames 1..3
        if idx >= 1:
            for ang, spd in zip(drop_angles, drop_speeds):
                dist_d = (0.28 + 0.48 * t) * spd * cfg["max_radius"]
                dx = math.cos(ang) * dist_d
                dy = math.sin(ang) * dist_d
                sz = 0.11 * (1.10 - 0.45 * t)
                _draw_blood_droplet(acc, x, y, dx, dy, sz, ang, 1.35, alpha_curve)

        # 3. Hot pale-plasma center spark
        core_r = (0.22, 0.30, 0.18, 0.12)[idx]
        core_g = np.exp(-((r / max(core_r, 1e-4)) ** 2)) * alpha_curve * (0.45 if idx == total - 1 else 1.15)
        _add_glow(acc, _pal("core_white"), core_g, alpha_gain=0.72)

    return _render_strip("impact_spark", draw_frame)


def build_smoke_puff():
    """384x64 (6 x 64x64): dissipating organic crimson-maroon blood-mist puff."""
    cfg = STYLE["fx"]["smoke_puff"]
    rng = np.random.default_rng(SEED + cfg["salt"])
    lobe_angles = np.linspace(0.0, math.tau, cfg["lobe_count"], endpoint=False) + rng.uniform(-0.25, 0.25, cfg["lobe_count"])
    lobe_speeds = rng.uniform(0.42, 0.92, cfg["lobe_count"])
    lobe_radii = rng.uniform(0.24, 0.36, cfg["lobe_count"])
    lobe_spin = rng.uniform(-0.35, 0.35, cfg["lobe_count"])

    def draw_frame(acc, x, y, idx, total):
        t = idx / float(total - 1)
        r = np.sqrt(x * x + y * y)
        grow = math.pow(t, 0.62) if t > 0.0 else 0.0
        # Frame 0 compact, frames 1-2 peak density/area, frames 3-5 billow & dissipate
        density = (0.78, 0.88, 0.82, 0.58, 0.34, 0.11)[idx]
        spread = (0.14, 0.32, 0.48, 0.60, 0.68, 0.74)[idx] * cfg["max_radius"]
        noise_rng = np.random.default_rng(SEED + cfg["salt"] + 41)
        warp = _fbm_trig(x * 1.9 + t * 0.4, y * 1.9 - t * 0.3, noise_rng, octaves=3, freq=3.2)

        for i, (ang, spd, lr, spin) in enumerate(zip(lobe_angles, lobe_speeds, lobe_radii, lobe_spin)):
            a_now = ang + spin * t
            lx = math.cos(a_now) * spread * spd
            ly = math.sin(a_now) * spread * spd
            rad = lr * (0.48 + 0.85 * grow)
            d = np.sqrt((x - lx) ** 2 + (y - ly) ** 2) + warp * 0.08 * (0.3 + grow)
            soft = np.exp(-((d / max(rad * 0.72, 1e-4)) ** 2)) * density
            # Slight hollowing in late frames so mist dissipates organically
            hollow = 1.0 - 0.55 * max(0.0, t - 0.35) * np.exp(-((r / 0.28) ** 2))
            m = soft * hollow
            # Dark venous maroon body with translucent rose-plasma rim highlight
            col_t = _smoothstep(rad * 0.2, rad * 0.95, d)[:, :, None]
            base_c = _pal("mist_rose") if (i % 3 == 0) else _pal("crimson_deep")
            col = base_c * (1.0 - col_t) + _pal("mist_maroon") * col_t
            _over(acc, col, m)

        # Subtle pale-plasma aerosol highlight near center on early frames
        if idx < 3:
            hl = np.exp(-((r / (0.18 + 0.14 * t)) ** 2)) * (0.45 * (1.0 - t * 0.8))
            _add_glow(acc, _pal("plasma_pale"), hl, alpha_gain=0.35)

    return _render_strip("smoke_puff", draw_frame)


def build_shockwave_ring():
    """768x128 (6 x 128x128): expanding organic cell-membrane shockwave ring."""
    cfg = STYLE["fx"]["shockwave_ring"]
    rng = np.random.default_rng(SEED + cfg["salt"])
    ring_freqs = [
        (3, 0.42, float(rng.uniform(0, math.tau))),
        (5, 0.30, float(rng.uniform(0, math.tau))),
        (8, 0.18, float(rng.uniform(0, math.tau))),
    ]
    node_angles = np.linspace(0.0, math.tau, cfg["node_count"], endpoint=False) + rng.uniform(-0.15, 0.15, cfg["node_count"])

    def draw_frame(acc, x, y, idx, total):
        t = idx / float(total - 1)
        r = np.sqrt(x * x + y * y)
        theta = np.arctan2(y, x)
        # Smooth organic expansion from compact ring (frame 0) to wide dissolving ring (frame 5)
        eased = math.pow(t, 0.68) if t > 0.0 else 0.0
        radius = cfg["min_radius"] + (cfg["max_radius"] - cfg["min_radius"]) * eased
        thickness = (0.095, 0.090, 0.078, 0.062, 0.044, 0.030)[idx]
        opacity = (0.94, 1.00, 0.92, 0.72, 0.45, 0.22)[idx]

        # Main organic cell-membrane ring
        _draw_membrane_ring(acc, x, y, r, theta, radius, thickness, 0.045, t * 1.6, opacity, ring_freqs)

        # Secondary trailing crimson-maroon plasma ripple just inside the main ring
        if idx >= 1:
            inner_r = radius * 0.82
            inner_op = opacity * 0.52
            _draw_membrane_ring(acc, x, y, r, theta, inner_r, thickness * 0.65, 0.06, -t * 1.4, inner_op, ring_freqs)

        # Wet membrane beads / droplets riding along the expanding ring
        for i, ang in enumerate(node_angles):
            a_now = ang + 0.10 * t * (1 if i % 2 == 0 else -1)
            nx = math.cos(a_now) * radius
            ny = math.sin(a_now) * radius
            bsz = (0.042 if i % 2 == 0 else 0.030) * (1.05 - 0.38 * t)
            _draw_blood_droplet(acc, x, y, nx, ny, bsz, a_now, 1.15, opacity * 0.92)

        # Bright pale-plasma center flash on frame 0 and soft fade on frame 1
        if idx <= 1:
            flash_r = 0.14 if idx == 0 else 0.18
            flash_s = 0.95 if idx == 0 else 0.32
            flash = np.exp(-((r / flash_r) ** 2)) * flash_s
            _add_glow(acc, _pal("core_white"), flash, alpha_gain=0.65)

    return _render_strip("shockwave_ring", draw_frame)


def build_muzzle_flash():
    """96x32 (3 x 32x32): forward-pointing (+X) organic crimson-plasma muzzle flash."""
    cfg = STYLE["fx"]["muzzle_flash"]
    rng = np.random.default_rng(SEED + cfg["salt"])
    tendril_angles = np.array([-0.52, -0.24, 0.0, 0.24, 0.52], dtype=np.float32) + rng.uniform(-0.06, 0.06, cfg["tendril_count"])
    tendril_lens = np.array([0.48, 0.72, 1.05, 0.72, 0.48], dtype=np.float32)
    drop_angles = np.array([-0.38, -0.14, 0.14, 0.38], dtype=np.float32)
    drop_speeds = np.array([0.62, 0.85, 0.85, 0.62], dtype=np.float32)

    def draw_frame(acc, x, y, idx, total):
        # Frame 0: compact ignition; Frame 1: full forward (+X) discharge; Frame 2: fading wisp
        scale = (0.52, 1.00, 0.76)[idx]
        opacity = (0.90, 1.00, 0.34)[idx]
        origin_x = (-0.20, -0.34, -0.14)[idx]

        # 1. Forward-pointing arterial tendrils fanning toward +X
        for ang, tlen in zip(tendril_angles, tendril_lens):
            ca, sa = math.cos(-ang), math.sin(-ang)
            dx = x - origin_x
            dy = y
            lx = dx * ca - dy * sa
            ly = dx * sa + dy * ca
            length = tlen * scale * 0.92
            base_w = (0.24 if abs(ang) < 0.1 else 0.14) * (0.85 if idx == 0 else (1.0 if idx == 1 else 0.68))
            frac = np.clip(lx / max(length, 1e-4), 0.0, 1.0)
            w_now = base_w * (1.0 - frac * 0.78)
            in_seg = (lx >= -0.12) & (lx <= length)
            d_lat = np.abs(ly) / np.maximum(w_now, 1e-4)
            tip_fade = 1.0 - _smoothstep(length * 0.50, length, lx)
            back_fade = _smoothstep(-0.12, 0.04, lx)
            m = np.where(in_seg, (1.0 - _smoothstep(0.25, 1.0, d_lat)) * tip_fade * back_fade, 0.0) * opacity
            col_t = _smoothstep(0.0, length * 0.88, lx)[:, :, None]
            rgb = _pal("plasma_pale") * (1.0 - col_t) + _pal("crimson_bright") * col_t
            _over(acc, rgb, m)

        # 2. Glossy forward-jetting blood droplets (+X) on frames 1..2
        if idx >= 1:
            for ang, spd in zip(drop_angles, drop_speeds):
                dist = (0.68 if idx == 1 else 0.84) * spd
                dx = origin_x + math.cos(ang) * dist
                dy = math.sin(ang) * dist
                sz = 0.10 if idx == 1 else 0.075
                _draw_blood_droplet(acc, x, y, dx, dy, sz, ang, 1.45, opacity * 0.95)

        # 3. Hot pale-plasma muzzle core (elongated slightly along +X)
        cx = origin_x + 0.16 * scale
        rx = 0.28 * scale
        ry = 0.22 * scale
        d_core = np.sqrt(((x - cx) / max(rx, 1e-4)) ** 2 + (y / max(ry, 1e-4)) ** 2)
        core_g = np.exp(-(d_core ** 2)) * opacity * (0.45 if idx == total - 1 else 1.15)
        _add_glow(acc, _pal("core_white"), core_g, alpha_gain=0.72)

    return _render_strip("muzzle_flash", draw_frame)


# ---------------------------------------------------------------------------
# Contact sheet (every strip enlarged on a dark background)
# ---------------------------------------------------------------------------

def build_contact_sheet():
    cs = STYLE["contact_sheet"]
    w, h = cs["width"], cs["height"]
    canvas = np.zeros((h, w, 4), dtype=np.uint8)
    canvas[:, :] = cs["bg_dark"]

    draw_text(canvas, 24, 16, "LEVEL 3 CRIMSON VEIN VFX STRIPS", cs["label_color"], scale=2)

    rows = [
        ("explosion_small", 2),
        ("explosion_large", 1),
        ("shockwave_ring", 1),
        ("smoke_puff", 2),
        ("impact_spark", 3),
        ("muzzle_flash", 3),
    ]

    y_cur = 56
    pad_x = 24
    for key, scale in rows:
        spec = ASSETS[key]
        strip = RENDER_CACHE[key]
        sh, sw = strip.shape[:2]
        ew, eh = sw * scale, sh * scale
        label = f"{spec['filename'].upper()}  {sw}X{sh} ({spec['frames']}F)  @{scale}X"
        draw_text(canvas, pad_x, y_cur, label, cs["sub_label_color"], scale=1)
        y_box = y_cur + 16

        # Dark panel behind strip
        bx0, by0 = pad_x, y_box
        bx1, by1 = min(w - pad_x, bx0 + ew + 4), min(h - 12, by0 + eh + 4)
        canvas[by0:by1, bx0:bx1] = cs["panel_bg"]
        # Border
        canvas[by0:by0 + 1, bx0:bx1] = cs["frame_border"]
        canvas[by1 - 1:by1, bx0:bx1] = cs["frame_border"]
        canvas[by0:by1, bx0:bx0 + 1] = cs["frame_border"]
        canvas[by0:by1, bx1 - 1:bx1] = cs["frame_border"]

        # Subtle frame divider ticks
        cell_w = spec["cell"][0] * scale
        for f_idx in range(1, spec["frames"]):
            tx = bx0 + 2 + f_idx * cell_w
            if tx < bx1 - 1:
                canvas[by0 + 1:by0 + 6, tx:tx + 1] = cs["cell_tick"]
                canvas[by1 - 6:by1 - 1, tx:tx + 1] = cs["cell_tick"]

        alpha_blit(canvas, strip, bx0 + 2, by0 + 2, scale=scale)
        y_cur = by1 + 16

    out_path = os.path.join(OUT_DIR, CONTACT_SHEET_NAME + ".png")
    write_png(out_path, canvas)
    print(f"level3 vfx rendered {CONTACT_SHEET_NAME} ({w}x{h}) -> {out_path}", flush=True)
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
    for fn in BUILDERS.values():
        fn()
    build_contact_sheet()


if __name__ == "__main__":
    main()
