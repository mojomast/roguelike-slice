"""Deterministic procedural level 5 parallax backgrounds.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level5/backgrounds/build.py

The script uses only Blender's bundled Python/numpy plus the standard library.  It
writes PNGs directly (no Blender scene render), so a complete build is fast and
bit-for-bit repeatable.  Set LEVEL5_BACKGROUNDS_OUT to redirect the output.
"""
import hashlib
import math
import os
import random
import struct
import zlib

import numpy as np

TAU = math.tau
WIDTH = 1920
HEIGHT = 1080
OUT_DIR = os.environ.get("LEVEL5_BACKGROUNDS_OUT") or os.path.dirname(os.path.abspath(__file__))

STYLE = {
    "seed": 5150,
    "palette": {
        "soot": (5, 8, 7),
        "soot_green": (10, 18, 14),
        "deep_chitin": (19, 28, 22),
        "chitin": (48, 67, 51),
        "chitin_light": (91, 112, 82),
        "bone_dim": (116, 111, 82),
        "amber_dim": (142, 91, 23),
        "amber": (224, 145, 31),
        "honey": (255, 190, 65),
        "ember": (255, 112, 28),
        "bile": (99, 173, 112),
        "shadow_brown": (29, 20, 16),
    },
    "sky": {
        "stops": (
            (0.00, (4, 8, 8)),
            (0.36, (9, 18, 15)),
            (0.66, (33, 39, 22)),
            (0.80, (82, 55, 19)),
            (0.91, (28, 30, 18)),
            (1.00, (6, 9, 8)),
        ),
        "forge_glows": (
            (230, 855, 360, 180, 0.42),
            (820, 895, 430, 210, 0.50),
            (1470, 865, 390, 190, 0.46),
        ),
        "embers": 96,
        "hex_rows": 5,
    },
    "far": {
        "seed": 5151,
        "tower_count": 10,
        "spire_count": 7,
        "base_y": 940,
        "ridge_base": 906,
    },
    "mid": {
        "seed": 5152,
        "hex_cell_width": 160,
        "hex_radius": 66,
        "hex_rows": (410, 502, 594, 686, 778),
        "pipes": (
            (150, 32, 0.19, 18, 2),
            (475, 44, 0.15, 24, 3),
            (835, 38, 0.22, 20, 2),
            (1215, 50, 0.17, 26, 3),
            (1620, 36, 0.24, 18, 2),
        ),
        "vents": (150, 470, 790, 1110, 1430, 1750),
    },
    "near": {
        "seed": 5153,
        "rib_centers": (0, 320, 640, 960, 1280, 1600),
        "top_reach": 156,
        "bottom_reach": 166,
    },
    "contact": {
        "width": 1600,
        "height": 900,
        "background": (8, 12, 10),
        "panel": (14, 22, 18),
    },
}

# A tiny 3x5 uppercase font keeps the contact sheet self-contained and deterministic.
FONT = {
    " ": ("000", "000", "000", "000", "000"),
    "-": ("000", "000", "111", "000", "000"),
    "/": ("001", "001", "010", "100", "100"),
    "0": ("111", "101", "101", "101", "111"),
    "1": ("010", "110", "010", "010", "111"),
    "2": ("111", "001", "111", "100", "111"),
    "3": ("111", "001", "111", "001", "111"),
    "4": ("101", "101", "111", "001", "001"),
    "5": ("111", "100", "111", "001", "111"),
    "6": ("111", "100", "111", "101", "111"),
    "7": ("111", "001", "010", "010", "010"),
    "8": ("111", "101", "111", "101", "111"),
    "9": ("111", "101", "111", "001", "111"),
    "A": ("010", "101", "111", "101", "101"),
    "B": ("110", "101", "110", "101", "110"),
    "C": ("011", "100", "100", "100", "011"),
    "D": ("110", "101", "101", "101", "110"),
    "E": ("111", "100", "110", "100", "111"),
    "F": ("111", "100", "110", "100", "100"),
    "G": ("011", "100", "101", "101", "011"),
    "H": ("101", "101", "111", "101", "101"),
    "I": ("111", "010", "010", "010", "111"),
    "K": ("101", "101", "110", "101", "101"),
    "L": ("100", "100", "100", "100", "111"),
    "M": ("101", "111", "111", "101", "101"),
    "N": ("101", "111", "111", "111", "101"),
    "O": ("010", "101", "101", "101", "010"),
    "P": ("110", "101", "110", "100", "100"),
    "R": ("110", "101", "110", "101", "101"),
    "S": ("011", "100", "010", "001", "110"),
    "T": ("111", "010", "010", "010", "010"),
    "U": ("101", "101", "101", "101", "111"),
    "V": ("101", "101", "101", "101", "010"),
    "W": ("101", "101", "111", "111", "101"),
    "X": ("101", "101", "010", "101", "101"),
    "Y": ("101", "101", "010", "010", "010"),
}


def color(name):
    value = np.array(STYLE["palette"][name], dtype=np.float32) / 255.0
    return value


def smoothstep(edge0, edge1, value):
    t = np.clip((value - edge0) / (edge1 - edge0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def wrap_delta(x, centre):
    return (x - centre + WIDTH * 0.5) % WIDTH - WIDTH * 0.5


def vertical_mask(y0, y1, feather=2.0):
    return smoothstep(y0 - feather, y0 + feather, Y) * (1.0 - smoothstep(y1 - feather, y1 + feather, Y))


def over(img, rgb, alpha):
    """Normal source-over blend. img and alpha are float arrays in 0..1."""
    alpha = np.clip(alpha, 0.0, 1.0).astype(np.float32, copy=False)
    if not np.any(alpha):
        return
    sa = alpha[..., None]
    da = img[..., 3:4]
    out_a = sa + da * (1.0 - sa)
    rgb = np.asarray(rgb, dtype=np.float32)
    img[..., :3] = (rgb * sa + img[..., :3] * da * (1.0 - sa)) / np.maximum(out_a, 1.0e-6)
    img[..., 3:4] = out_a


def tint(img, rgb, alpha):
    """Colour-only blend used for glows in the opaque sky layer."""
    a = np.clip(alpha, 0.0, 1.0)[..., None].astype(np.float32, copy=False)
    img[..., :3] = img[..., :3] * (1.0 - a) + np.asarray(rgb, dtype=np.float32) * a


def ellipse_mask(cx, cy, rx, ry, softness=0.10):
    dx = wrap_delta(X, cx) / rx
    dy = (Y - cy) / ry
    d2 = dx * dx + dy * dy
    return 1.0 - smoothstep(1.0 - softness, 1.0, d2)


def radial_glow(cx, cy, rx, ry, power=2.2):
    dx = wrap_delta(X, cx) / rx
    dy = (Y - cy) / ry
    return np.exp(-(dx * dx + dy * dy) * power)


def rect_mask(cx, cy, half_w, half_h, soft=2.0):
    dx = np.abs(wrap_delta(X, cx))
    dy = np.abs(Y - cy)
    return (1.0 - smoothstep(half_w - soft, half_w + soft, dx)) * (
        1.0 - smoothstep(half_h - soft, half_h + soft, dy)
    )


def hex_distance(dx, dy, radius):
    ry = radius * math.sqrt(3.0) * 0.5
    return np.maximum(
        np.abs(dy) / ry,
        (np.abs(dx) + np.abs(dy) / math.sqrt(3.0)) / radius,
    )


def hex_metrics(cx, cy, radius):
    return hex_distance(wrap_delta(X, cx), Y - cy, radius)


def add_hex_cell(img, cx, cy, radius, fill_rgb, line_rgb, fill_alpha, line_alpha):
    hd = hex_metrics(cx, cy, radius)
    fill = 1.0 - smoothstep(0.88, 1.0, hd)
    line = 1.0 - smoothstep(0.025, 0.085, np.abs(hd - 1.0))
    over(img, fill_rgb, fill * fill_alpha)
    over(img, line_rgb, line * line_alpha)


def add_cable(img, base_y, amplitude, frequency, phase, thickness, rgb, alpha):
    y_curve = base_y + amplitude * np.sin(TAU * frequency * X / WIDTH + phase)
    line = 1.0 - smoothstep(thickness, thickness + 2.5, np.abs(Y - y_curve))
    over(img, rgb, line * alpha)
    return y_curve


def add_pipe(img, cx, y0, y1, width, drift, wave_freq, phase, body_rgb, rib_rgb):
    centre = cx + drift * np.sin(TAU * wave_freq * Y / HEIGHT + phase)
    dxs = wrap_delta(X, centre)
    adx = np.abs(dxs)
    vertical = vertical_mask(y0, y1, 3.0)
    body = (1.0 - smoothstep(width - 2.0, width + 2.0, adx)) * vertical
    over(img, body_rgb, body * 0.88)

    shade_side = np.clip(dxs / max(width, 1.0), -1.0, 1.0)
    highlight = body * np.clip(-shade_side, 0.0, 1.0) * 0.32
    tint_alpha = highlight
    over(img, color("chitin_light"), tint_alpha)

    rib_wave = 0.5 + 0.5 * np.sin(TAU * Y / 34.0 + phase)
    ribs = body * smoothstep(0.72, 0.94, rib_wave)
    over(img, rib_rgb, ribs * 0.42)


def add_parabolic_rib(img, cx, edge_inset, reach, half_width, thickness, top, rgb):
    dx = wrap_delta(X, cx)
    u = np.abs(dx) / half_width
    inside = 1.0 - smoothstep(0.96, 1.0, u)
    if top:
        y_curve = edge_inset + reach * (1.0 - u * u)
    else:
        y_curve = HEIGHT - edge_inset - reach * (1.0 - u * u)
    line = (1.0 - smoothstep(thickness, thickness + 3.0, np.abs(Y - y_curve))) * inside
    over(img, rgb, line * 0.96)

    hi_offset = -thickness * 0.35 if top else thickness * 0.35
    highlight = (1.0 - smoothstep(1.4, 3.0, np.abs(Y - y_curve + hi_offset))) * inside
    over(img, color("chitin_light"), highlight * 0.24)


def make_canvas():
    return np.zeros((HEIGHT, WIDTH, 4), dtype=np.float32)


def gradient_rows(stops):
    ys = np.arange(HEIGHT, dtype=np.float32) / float(HEIGHT - 1)
    pos = np.array([s[0] for s in stops], dtype=np.float32)
    rows = np.zeros((HEIGHT, 1, 3), dtype=np.float32)
    for channel in range(3):
        vals = np.array([s[1][channel] / 255.0 for s in stops], dtype=np.float32)
        rows[:, 0, channel] = np.interp(ys, pos, vals)
    return rows


def lattice_masks(rows, cell_width, radius):
    fill_all = np.zeros((HEIGHT, WIDTH), dtype=np.float32)
    line_all = np.zeros((HEIGHT, WIDTH), dtype=np.float32)
    for row_index, cy in enumerate(rows):
        offset = (cell_width * 0.5) if row_index % 2 else 0.0
        dx = ((X - offset + cell_width * 0.5) % cell_width) - cell_width * 0.5
        hd = hex_distance(dx, Y - cy, radius)
        fill = 1.0 - smoothstep(0.88, 1.0, hd)
        line = 1.0 - smoothstep(0.025, 0.085, np.abs(hd - 1.0))
        fill_all = np.maximum(fill_all, fill)
        line_all = np.maximum(line_all, line)
    return fill_all, line_all


def build_sky():
    spec = STYLE["sky"]
    img = make_canvas()
    img[..., :3] = gradient_rows(spec["stops"])
    img[..., 3] = 1.0

    xp = X / WIDTH
    broad_smoke = 0.5 + 0.5 * np.sin(TAU * (3 * xp) + 0.45 * np.sin(Y * 0.013) + 0.8)
    band = broad_smoke * smoothstep(250.0, 520.0, Y) * (1.0 - smoothstep(760.0, 990.0, Y))
    tint(img, color("deep_chitin"), band * 0.16)

    fill, line = lattice_masks(
        tuple(150 + i * 92 for i in range(spec["hex_rows"])),
        160,
        52,
    )
    sky_hexes = (fill * 0.018 + line * 0.040) * (1.0 - smoothstep(610.0, 760.0, Y))
    tint(img, color("bile"), sky_hexes)

    for cx, cy, rx, ry, strength in spec["forge_glows"]:
        tint(img, color("amber_dim"), radial_glow(cx, cy, rx, ry, 2.0) * strength)
        tint(img, color("ember"), radial_glow(cx, cy + 18, rx * 0.48, ry * 0.42, 2.7) * strength * 0.42)

    rng = random.Random(spec.get("seed", STYLE["seed"] + 11))
    for index in range(spec["embers"]):
        cx = rng.uniform(0.0, WIDTH)
        cy = rng.uniform(45.0, 900.0)
        radius = rng.uniform(1.4, 3.8)
        rx = radius * rng.uniform(1.0, 2.8)
        strength = rng.uniform(0.18, 0.62) * smoothstep(930.0, 620.0, cy + 310.0)
        ember_color = color("honey" if index % 5 else "bile")
        tint(img, ember_color, ellipse_mask(cx, cy, rx, radius, 0.45) * strength)

    img[..., 3] = 1.0
    return img


def ridge_mask(base_y):
    xp = X / WIDTH
    ridge = (
        base_y
        + 20.0 * np.sin(TAU * (2.0 * xp + 0.13))
        + 11.0 * np.sin(TAU * (5.0 * xp + 0.41))
        + 6.0 * np.sin(TAU * (9.0 * xp + 0.72))
    )
    return smoothstep(ridge - 2.0, ridge + 2.0, Y), ridge


def add_tower(img, cx, base_y, top_y, half_width, seed_index):
    body_rgb = color("deep_chitin") * 0.75 + color("shadow_brown") * 0.25
    yn = np.clip((Y - top_y) / max(base_y - top_y, 1.0), 0.0, 1.0)
    adx = np.abs(wrap_delta(X, cx))
    dxs = wrap_delta(X, cx)
    half = half_width * (0.58 + 0.42 * yn)
    body = (1.0 - smoothstep(half - 2.0, half + 2.0, adx)) * vertical_mask(top_y, base_y, 2.0)
    over(img, body_rgb, body * 0.78)

    side = np.clip(dxs / np.maximum(half, 1.0), -1.0, 1.0)
    over(img, color("chitin"), body * np.clip(-side, 0.0, 1.0) * 0.18)
    over(img, color("soot"), body * np.clip(side, 0.0, 1.0) * 0.22)

    spire_top = top_y - half_width * (0.85 + 0.08 * (seed_index % 3))
    spire_yn = np.clip((Y - spire_top) / max(top_y - spire_top, 1.0), 0.0, 1.0)
    spire_half = half_width * 0.34 * spire_yn
    spire = (1.0 - smoothstep(spire_half - 1.5, spire_half + 1.5, adx)) * vertical_mask(spire_top, top_y + 3.0, 1.5)
    over(img, color("shadow_brown"), spire * 0.72)

    # Honeycomb furnace windows: sparse, dim and regular enough to read at distance.
    row_spacing = 54.0 + 5.0 * (seed_index % 2)
    row_count = int(max(1, (base_y - top_y - 70.0) / row_spacing))
    for row in range(row_count):
        wy = top_y + 48.0 + row * row_spacing
        if wy > base_y - 28.0:
            continue
        cell_w = max(13.0, half_width * (0.18 + 0.02 * ((row + seed_index) % 2)))
        hd = hex_metrics(cx, wy, cell_w)
        glow = 1.0 - smoothstep(0.70, 1.0, hd)
        active = 0.20 if (row * 7 + seed_index) % 4 else 0.42
        over(img, color("amber_dim"), glow * active)
        rim = 1.0 - smoothstep(0.04, 0.16, np.abs(hd - 1.0))
        over(img, color("chitin"), rim * 0.16)


def build_far():
    spec = STYLE["far"]
    rng = random.Random(spec["seed"])
    img = make_canvas()

    haze = radial_glow(900, 850, 1150, 170, 1.7) * 0.10
    over(img, color("amber_dim"), haze)

    towers = []
    for index in range(spec["tower_count"]):
        cx = (index + 0.5) * WIDTH / spec["tower_count"] + rng.uniform(-62.0, 62.0)
        half_width = rng.uniform(46.0, 82.0)
        height = rng.uniform(250.0, 455.0)
        towers.append((cx, spec["base_y"], spec["base_y"] - height, half_width, index))

    # Distant independent chitin needles sit between the blockier foundry towers.
    for index in range(spec["spire_count"]):
        cx = (index + 0.22) * WIDTH / spec["spire_count"] + rng.uniform(-80.0, 80.0)
        base = spec["base_y"] + rng.uniform(-12.0, 8.0)
        tip = base - rng.uniform(390.0, 560.0)
        width = rng.uniform(18.0, 32.0)
        adx = np.abs(wrap_delta(X, cx))
        yn = np.clip((Y - tip) / max(base - tip, 1.0), 0.0, 1.0)
        half = width * yn
        spire = (1.0 - smoothstep(half - 1.6, half + 1.6, adx)) * vertical_mask(tip, base, 2.0)
        over(img, color("shadow_brown"), spire * 0.66)

    for tower in towers:
        add_tower(img, *tower)

    ground, ridge = ridge_mask(spec["ridge_base"])
    over(img, color("shadow_brown"), ground * 0.91)
    ridge_line = 1.0 - smoothstep(2.0, 5.0, np.abs(Y - ridge))
    over(img, color("chitin"), ridge_line * 0.24)

    return img


def add_furnace(img, cx, cy, width, height, index):
    glow = radial_glow(cx, cy + height * 0.16, width * 1.35, height * 1.15, 2.1)
    over(img, color("amber_dim"), glow * 0.16)

    top = cy - height * 0.5
    bottom = cy + height * 0.5
    yn = np.clip((Y - top) / height, 0.0, 1.0)
    adx = np.abs(wrap_delta(X, cx))
    half = width * 0.5 * (0.82 + 0.18 * yn)
    frame = (1.0 - smoothstep(half - 2.0, half + 2.0, adx)) * vertical_mask(top, bottom, 2.0)
    over(img, color("deep_chitin"), frame * 0.92)

    inner = ellipse_mask(cx, cy + height * 0.04, width * 0.29, height * 0.31, 0.16)
    over(img, color("amber"), inner * 0.82)
    core = ellipse_mask(cx, cy + height * 0.04, width * 0.15, height * 0.17, 0.20)
    over(img, color("honey"), core * 0.74)

    arch = 1.0 - smoothstep(0.04, 0.16, np.abs(hex_metrics(cx, cy + height * 0.02, width * 0.36) - 1.0))
    over(img, color("bone_dim"), arch * frame * 0.36)

    for bar_index, frac in enumerate((-0.21, 0.0, 0.21)):
        bar = rect_mask(cx + frac * width, cy + height * 0.04, 3.2, height * 0.28, 1.0)
        over(img, color("soot"), bar * frame * 0.68)

    cap = rect_mask(cx, top + 4.0, width * 0.43, 4.0, 1.5)
    over(img, color("chitin_light"), cap * 0.36)
    if index % 2 == 0:
        lamp = ellipse_mask(cx + width * 0.33, top - 8.0, 5.0, 5.0, 0.30)
        over(img, color("bile"), lamp * 0.62)


def build_mid():
    spec = STYLE["mid"]
    img = make_canvas()

    # Rear suspended cables are continuous integer-frequency waves, so they wrap exactly.
    for base_y, amp, freq, phase, thick, alpha in (
        (286, 18, 2, 0.2, 4.2, 0.32),
        (338, 22, 3, 1.4, 3.2, 0.25),
        (830, 16, 4, 2.1, 4.0, 0.28),
    ):
        add_cable(img, base_y, amp, freq, phase, thick, color("chitin"), alpha)

    # Heavy ribbed bio-pipes behind the scaffold.
    for index, (cx, width, phase, drift, freq) in enumerate(spec["pipes"]):
        add_pipe(
            img,
            cx,
            270.0 + 18.0 * (index % 2),
            HEIGHT + 8.0,
            width,
            drift,
            freq,
            phase,
            color("deep_chitin"),
            color("bone_dim"),
        )

    # Hex-cell scaffold lattice: dim membrane fills with greened metal rims.
    fill, line = lattice_masks(spec["hex_rows"], spec["hex_cell_width"], spec["hex_radius"])
    lattice_fade = vertical_mask(360.0, 842.0, 8.0)
    over(img, color("shadow_brown"), fill * lattice_fade * 0.20)
    over(img, color("bile"), line * lattice_fade * 0.42)
    over(img, color("bone_dim"), line * lattice_fade * 0.14)

    # Selected living furnace cells glow through the scaffold.
    rng = random.Random(spec["seed"])
    for row_index, cy in enumerate(spec["hex_rows"]):
        for col in range(12):
            if (row_index * 5 + col * 3) % 7 not in (0, 4):
                continue
            offset = spec["hex_cell_width"] * 0.5 if row_index % 2 else 0.0
            cx = (col * spec["hex_cell_width"] + offset) % WIDTH
            jitter = rng.uniform(-2.0, 2.0)
            hd = hex_metrics(cx + jitter, cy, spec["hex_radius"] * 0.60)
            cell = 1.0 - smoothstep(0.82, 1.0, hd)
            over(img, color("amber_dim"), cell * 0.42)
            core = 1.0 - smoothstep(0.25, 0.58, hd)
            over(img, color("honey"), core * 0.30)

    # Furnace vent row along the foundry floor.
    floor, ridge = ridge_mask(932.0)
    over(img, color("shadow_brown"), floor * 0.92)
    for index, cx in enumerate(spec["vents"]):
        add_furnace(img, cx, 960.0 + 8.0 * (index % 2), 145.0 + 10.0 * (index % 3), 105.0, index)
    ridge_line = 1.0 - smoothstep(2.0, 5.0, np.abs(Y - ridge))
    over(img, color("amber_dim"), ridge_line * 0.18)

    return img


def build_near():
    spec = STYLE["near"]
    img = make_canvas()
    rng = random.Random(spec["seed"])

    # Large wrapped chitin ribs frame the extreme top and bottom only.
    for index, cx in enumerate(spec["rib_centers"]):
        jittered = (cx + rng.uniform(-24.0, 24.0)) % WIDTH
        half_width = 178.0 + 16.0 * (index % 2)
        thickness = 8.0 + 2.0 * (index % 3)
        add_parabolic_rib(
            img, jittered, 12.0, spec["top_reach"] - 10.0 * (index % 2),
            half_width, thickness, True, color("soot"),
        )
        add_parabolic_rib(
            img, (jittered + 95.0) % WIDTH, 12.0, spec["bottom_reach"] - 12.0 * ((index + 1) % 2),
            half_width * 0.92, thickness + 1.0, False, color("soot"),
        )

    # Heavy sagging cables, then thinner amber/bile signal lines riding beside them.
    for base_y, amp, freq, phase, thick in (
        (42, 13, 2, 0.4, 8.0),
        (92, 18, 3, 1.8, 6.0),
        (147, 11, 4, 2.7, 5.0),
        (1038, 14, 2, 1.1, 9.0),
        (978, 18, 3, 2.4, 6.5),
        (918, 10, 4, 0.6, 5.0),
    ):
        add_cable(img, base_y, amp, freq, phase, thick, color("shadow_brown"), 0.96)
        add_cable(img, base_y - 3.0 if base_y < 500 else base_y + 3.0, amp, freq, phase, max(1.8, thick * 0.28), color("chitin_light"), 0.28)

    # Sinuous hanging tendrils terminate in dim forge-lamp pods.
    for index in range(10):
        top_side = index < 5
        cx = (index * 197.0 + 83.0 + rng.uniform(-32.0, 32.0)) % WIDTH
        length = rng.uniform(82.0, 156.0)
        if top_side:
            y0, y1 = -4.0, length
            pod_y = length + 3.0
        else:
            y0, y1 = HEIGHT - length, HEIGHT + 4.0
            pod_y = HEIGHT - length - 3.0
        add_pipe(
            img, cx, y0, y1, 5.0 + (index % 3), 7.0, 2, index * 0.7,
            color("shadow_brown"), color("chitin"),
        )
        pod = ellipse_mask(cx, pod_y, 6.5, 9.0, 0.22)
        over(img, color("amber_dim" if index % 2 else "bile"), pod * 0.52)

    # Contract requirement: the central 60% is completely clear gameplay space.
    y0 = int(HEIGHT * 0.20)
    y1 = int(HEIGHT * 0.80)
    img[y0:y1, :, :] = 0.0
    return img


def compose(dst, src):
    sa = src[..., 3:4]
    da = dst[..., 3:4]
    out_a = sa + da * (1.0 - sa)
    dst[..., :3] = (src[..., :3] * sa + dst[..., :3] * da * (1.0 - sa)) / np.maximum(out_a, 1.0e-6)
    dst[..., 3:4] = out_a
    return dst


def flatten_on(src, rgb):
    a = src[..., 3:4]
    out = np.zeros_like(src)
    out[..., :3] = src[..., :3] * a + np.asarray(rgb, dtype=np.float32) * (1.0 - a)
    out[..., 3] = 1.0
    return out


def resize_nearest(img, width, height):
    xi = np.minimum((np.arange(width) * img.shape[1]) // width, img.shape[1] - 1).astype(np.int32)
    yi = np.minimum((np.arange(height) * img.shape[0]) // height, img.shape[0] - 1).astype(np.int32)
    return img[yi][:, xi, :]


def paste(dst, src, x0, y0):
    h, w = src.shape[:2]
    dst[y0:y0 + h, x0:x0 + w, :] = src


def draw_rect(img, x0, y0, w, h, rgb, alpha=1.0):
    x1 = min(img.shape[1], max(0, int(round(x0 + w))))
    y1 = min(img.shape[0], max(0, int(round(y0 + h))))
    x0 = max(0, int(round(x0)))
    y0 = max(0, int(round(y0)))
    if x1 <= x0 or y1 <= y0:
        return
    region = img[y0:y1, x0:x1, :]
    a = float(alpha)
    region[..., :3] = region[..., :3] * (1.0 - a) + np.asarray(rgb, dtype=np.float32) * a
    region[..., 3] = 1.0


def draw_text(img, x, y, text, rgb, scale=2):
    cursor = int(x)
    for char in text.upper():
        glyph = FONT.get(char, FONT[" "])
        for row, bits in enumerate(glyph):
            for col, bit in enumerate(bits):
                if bit == "1":
                    draw_rect(img, cursor + col * scale, y + row * scale, scale, scale, rgb, 1.0)
        cursor += 4 * scale


def make_contact_sheet(layers):
    spec = STYLE["contact"]
    sheet = np.zeros((spec["height"], spec["width"], 4), dtype=np.float32)
    sheet[..., :3] = color("soot")
    sheet[..., 3] = 1.0

    composite = layers["sky"].copy()
    for key in ("far", "mid", "near"):
        composite = compose(composite, layers[key])

    # Large composite preview.
    comp_panel = resize_nearest(composite, 1120, 630)
    paste(sheet, comp_panel, 20, 58)
    draw_rect(sheet, 20, 58, 1120, 28, color("soot"), 0.62)
    draw_text(sheet, 32, 64, "COMPOSITE - SKY FAR MID NEAR", color("honey"), 2)

    # Upper-right wiring notes panel.
    draw_rect(sheet, 1160, 58, 420, 630, color("deep_chitin"), 1.0)
    draw_rect(sheet, 1160, 58, 420, 3, color("amber_dim"), 1.0)
    draw_text(sheet, 1180, 78, "HIVE FORGE", color("honey"), 3)
    draw_text(sheet, 1180, 116, "LAYER KEYS", color("bile"), 2)
    labels = (
        ("BG L5A SKY", "SPEED 6"),
        ("BG L5A FAR", "SPEED 14"),
        ("BG L5A MID", "SPEED 32"),
        ("BG L5A NEAR", "SPEED 70"),
    )
    for index, (key, speed) in enumerate(labels):
        yy = 150 + index * 72
        draw_rect(sheet, 1180, yy, 42, 24, color(("amber_dim", "chitin", "bile", "bone_dim")[index]), 1.0)
        draw_text(sheet, 1236, yy, key, color("bone_dim"), 2)
        draw_text(sheet, 1236, yy + 24, speed, color("amber"), 2)
    draw_text(sheet, 1180, 470, "PALETTE", color("bile"), 2)
    swatches = ("soot_green", "deep_chitin", "chitin", "chitin_light", "bone_dim", "amber_dim", "amber", "honey")
    for index, name in enumerate(swatches):
        xx = 1180 + (index % 4) * 82
        yy = 502 + (index // 4) * 58
        draw_rect(sheet, xx, yy, 58, 32, color(name), 1.0)
    draw_text(sheet, 1180, 630, "1920 X 1080 RGBA TILE X", color("bone_dim"), 2)

    # Bottom row: every layer alone, flattened over the same dark backing.
    panel_bg = np.array(STYLE["contact"]["panel"], dtype=np.float32) / 255.0
    panel_specs = (
        ("sky", "SKY", 20),
        ("far", "FAR", 340),
        ("mid", "MID", 660),
        ("near", "NEAR", 980),
    )
    for key, label, x0 in panel_specs:
        flat = flatten_on(layers[key], panel_bg)
        thumb = resize_nearest(flat, 304, 171)
        paste(sheet, thumb, x0, 706)
        draw_rect(sheet, x0, 706, 304, 22, color("soot"), 0.72)
        draw_text(sheet, x0 + 8, 711, label, color("honey"), 2)

    # Lower-right repeat proof: two narrow slices of the composite butted together.
    draw_rect(sheet, 1300, 706, 280, 171, color("deep_chitin"), 1.0)
    seam_a = resize_nearest(composite[:, 0:280, :], 140, 120)
    seam_b = resize_nearest(composite[:, WIDTH - 280:WIDTH, :], 140, 120)
    paste(sheet, seam_b, 1308, 735)
    paste(sheet, seam_a, 1448, 735)
    draw_text(sheet, 1310, 712, "RIGHT + LEFT SEAM", color("bile"), 2)
    return sheet


def png_chunk(tag, payload):
    return struct.pack(">I", len(payload)) + tag + payload + struct.pack(">I", zlib.crc32(tag + payload) & 0xFFFFFFFF)


def write_png(path, img):
    pixels = np.clip(img * 255.0 + 0.5, 0.0, 255.0).astype(np.uint8, copy=False)
    height, width = pixels.shape[:2]
    raw_parts = []
    stride = width * 4
    flat = pixels.reshape(height, stride)
    for y in range(height):
        raw_parts.append(b"\x00" + flat[y].tobytes())
    compressed = zlib.compress(b"".join(raw_parts), 6)
    header = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    data = b"\x89PNG\r\n\x1a\n" + png_chunk(b"IHDR", header) + png_chunk(b"IDAT", compressed) + png_chunk(b"IEND", b"")
    with open(path, "wb") as handle:
        handle.write(data)


def checksums(paths):
    result = {}
    for path in paths:
        with open(path, "rb") as handle:
            result[os.path.basename(path)] = hashlib.sha256(handle.read()).hexdigest()
    return result


# Meshgrid coordinates are broadcast-friendly: X is 1xWIDTH and Y is HEIGHTx1.
X = np.arange(WIDTH, dtype=np.float32)[None, :]
Y = np.arange(HEIGHT, dtype=np.float32)[:, None]

BUILDERS = {
    "bg_l5a_sky.png": build_sky,
    "bg_l5a_far.png": build_far,
    "bg_l5a_mid.png": build_mid,
    "bg_l5a_near.png": build_near,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    layers = {}
    outputs = []
    for filename, builder in BUILDERS.items():
        layers[filename[len("bg_l5a_"):-4]] = builder()
    for filename in BUILDERS:
        key = filename[len("bg_l5a_"):-4]
        path = os.path.join(OUT_DIR, filename)
        write_png(path, layers[key])
        outputs.append(path)

    sheet = make_contact_sheet(layers)
    sheet_path = os.path.join(OUT_DIR, "contact_sheet.png")
    write_png(sheet_path, sheet)
    outputs.append(sheet_path)

    for name, digest in sorted(checksums(outputs).items()):
        print(name + " " + digest)


if __name__ == "__main__":
    main()
