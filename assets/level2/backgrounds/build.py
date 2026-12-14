"""Deterministic pixel-art parallax backgrounds for level 2, Iron Lattice.

The art is drawn at 960x540 and nearest-neighbour upscaled to the shipped
1920x1080 RGBA PNGs.  It uses only the Python standard library, so rebuilding
does not need Blender, a GPU, or network access.

Run from the repository root:
    python3 assets/level2/backgrounds/build.py

Set LEVEL2_BG_OUT to write the PNGs somewhere else (used by the asset tests).
"""
import math
import os
import struct
import sys
import zlib

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
OUT_DIR = os.path.abspath(os.environ.get("LEVEL2_BG_OUT") or SCRIPT_DIR)

DRAW_W = 960
DRAW_H = 540
OUT_W = 1920
OUT_H = 1080
SCALE = 2
TAU = math.tau

SEED_SKY = 20260
SEED_FAR = 20261
SEED_MID = 20262
SEED_NEAR = 20263

PALETTE = {
    "sky_top": (4, 10, 22, 255),
    "sky_mid": (13, 28, 48, 255),
    "sky_bottom": (31, 52, 72, 255),
    "haze": (68, 91, 111, 34),
    "haze_deep": (36, 59, 82, 48),
    "star": (154, 184, 205, 118),
    "star_dim": (86, 116, 145, 72),
    "far_fill": (18, 32, 47, 102),
    "far_body": (16, 29, 43, 214),
    "far_shadow": (8, 17, 29, 232),
    "far_edge": (53, 75, 94, 172),
    "far_rivet": (93, 114, 130, 128),
    "steel_dark": (12, 22, 34, 255),
    "steel": (45, 66, 86, 255),
    "steel_light": (99, 126, 148, 255),
    "steel_blue": (30, 48, 68, 255),
    "chain": (75, 94, 111, 255),
    "near_shadow": (3, 7, 13, 112),
    "near_dark": (7, 13, 22, 226),
    "near_edge": (38, 55, 73, 196),
    "amber": (255, 151, 38, 255),
    "amber_hot": (255, 225, 122, 255),
    "amber_dim": (190, 91, 24, 210),
    "sheet_bg": (5, 9, 17, 255),
    "sheet_panel": (13, 22, 34, 255),
    "sheet_frame": (55, 76, 96, 255),
    "sheet_text": (180, 203, 220, 255),
    "sheet_dim": (93, 119, 140, 255),
}

FAR_LAYOUT = {
    "cells": 8,
    "cell_width": 120,
    "base_y": 430,
    "tower_min_top": 244,
    "tower_top_span": 116,
    "min_width": 32,
    "width_span": 24,
    "crane_cells": (1, 4, 6),
}

MID_LAYOUT = {
    "bay_width": 120,
    "catwalk_y": 354,
    "rail_y": 326,
    "lower_beam_y": 470,
    "bottom_beam_y": 516,
    "gantry_y": 94,
    "mast_spacing": 240,
    "chain_spacing": 240,
}

NEAR_LAYOUT = {
    "safe_top": 108,
    "safe_bottom": 432,
    "bottom_beam_y": 518,
    "top_beam_h": 28,
    "strut_spacing": 240,
    "bottom_strut_top": 452,
    "top_strut_bottom": 92,
}

SHEET_LAYOUT = {
    "width": 1600,
    "height": 900,
    "composite_x": 30,
    "composite_y": 58,
    "thumb_y": 655,
    "thumb_w": 360,
    "thumb_h": 202,
    "thumb_xs": (30, 420, 810, 1200),
}

LAYER_ORDER = ("sky", "far", "mid", "near")
OUTPUT_NAMES = {
    "sky": "bg_l2a_sky.png",
    "far": "bg_l2a_far.png",
    "mid": "bg_l2a_mid.png",
    "near": "bg_l2a_near.png",
}


def clamp_byte(value):
    return max(0, min(255, int(round(value))))


def mix_color(a, b, t):
    return tuple(clamp_byte(a[i] * (1.0 - t) + b[i] * t) for i in range(3)) + (
        clamp_byte(a[3] * (1.0 - t) + b[3] * t),
    )


def hash01(seed, a, b=0, c=0):
    """Small integer avalanche hash; deterministic across Python builds."""
    n = (seed * 374761393 + a * 668265263 + b * 2246822519 + c * 3266489917) & 0xFFFFFFFF
    n = (n ^ (n >> 13)) * 1274126177 & 0xFFFFFFFF
    n ^= n >> 16
    return n / 4294967295.0


class Canvas:
    def __init__(self, width, height, fill=(0, 0, 0, 0)):
        self.width = width
        self.height = height
        self.data = bytearray(width * height * 4)
        if fill[3] or any(fill[:3]):
            for y in range(height):
                row = y * width * 4
                for x in range(width):
                    i = row + x * 4
                    self.data[i:i + 4] = bytes(fill)

    def set_pixel(self, x, y, color):
        if 0 <= x < self.width and 0 <= y < self.height:
            i = (y * self.width + x) * 4
            self.data[i:i + 4] = bytes(color)

    def pixel(self, x, y):
        i = (y * self.width + x) * 4
        return tuple(self.data[i:i + 4])

    def plot(self, x, y, color):
        if not (0 <= x < self.width and 0 <= y < self.height):
            return
        sa = color[3]
        if sa <= 0:
            return
        i = (y * self.width + x) * 4
        if sa >= 255:
            self.data[i:i + 4] = bytes(color)
            return
        da = self.data[i + 3]
        inv = 255 - sa
        out_a = sa + ((da * inv + 127) // 255)
        if out_a <= 0:
            self.data[i:i + 4] = b"\x00\x00\x00\x00"
            return
        den = out_a * 255
        for ch in range(3):
            num = color[ch] * sa * 255 + self.data[i + ch] * da * inv
            self.data[i + ch] = min(255, (num + den // 2) // den)
        self.data[i + 3] = out_a

    def rect(self, x, y, w, h, color):
        x0 = max(0, int(x))
        y0 = max(0, int(y))
        x1 = min(self.width, int(x + w))
        y1 = min(self.height, int(y + h))
        for yy in range(y0, y1):
            for xx in range(x0, x1):
                self.plot(xx, yy, color)

    def line(self, x0, y0, x1, y1, color, width=1):
        dx = x1 - x0
        dy = y1 - y0
        steps = int(max(abs(dx), abs(dy), 1))
        half = width // 2
        for i in range(steps + 1):
            t = i / steps
            x = int(round(x0 + dx * t))
            y = int(round(y0 + dy * t))
            self.rect(x - half, y - half, width, width, color)

    def polygon(self, points, color):
        min_y = max(0, int(math.floor(min(p[1] for p in points))))
        max_y = min(self.height - 1, int(math.ceil(max(p[1] for p in points))))
        count = len(points)
        for y in range(min_y, max_y + 1):
            scan = y + 0.5
            xs = []
            for i in range(count):
                x0, y0 = points[i]
                x1, y1 = points[(i + 1) % count]
                if (y0 <= scan < y1) or (y1 <= scan < y0):
                    xs.append(x0 + (scan - y0) * (x1 - x0) / (y1 - y0))
            xs.sort()
            for i in range(0, len(xs) - 1, 2):
                x0 = int(math.ceil(xs[i]))
                x1 = int(math.floor(xs[i + 1]))
                for x in range(x0, x1 + 1):
                    self.plot(x, y, color)

    def disc(self, cx, cy, radius, color):
        r2 = radius * radius
        for y in range(int(cy - radius), int(cy + radius) + 1):
            for x in range(int(cx - radius), int(cx + radius) + 1):
                if (x - cx) * (x - cx) + (y - cy) * (y - cy) <= r2:
                    self.plot(x, y, color)


def wrap_rect(c, x, y, w, h, color):
    for dx in (-DRAW_W, 0, DRAW_W):
        c.rect(x + dx, y, w, h, color)


def wrap_line(c, x0, y0, x1, y1, color, width=1):
    for dx in (-DRAW_W, 0, DRAW_W):
        c.line(x0 + dx, y0, x1 + dx, y1, color, width)


def wrap_polygon(c, points, color):
    for dx in (-DRAW_W, 0, DRAW_W):
        c.polygon([(x + dx, y) for x, y in points], color)


def wrap_disc(c, x, y, radius, color):
    for dx in (-DRAW_W, 0, DRAW_W):
        c.disc(x + dx, y, radius, color)


def normalize_edges(c):
    """Copy column zero over the final column before upscaling for an exact tile."""
    for y in range(c.height):
        left = (y * c.width) * 4
        right = (y * c.width + c.width - 1) * 4
        c.data[right:right + 4] = c.data[left:left + 4]


def png_chunk(tag, payload):
    return struct.pack(">I", len(payload)) + tag + payload + struct.pack(">I", zlib.crc32(tag + payload) & 0xFFFFFFFF)


def write_png(path, width, height, rows):
    raw = bytearray()
    for row in rows:
        raw.append(0)
        raw.extend(row)
    compressor = zlib.compressobj(9, zlib.DEFLATED, 15, 8, zlib.Z_DEFAULT_STRATEGY)
    compressed = compressor.compress(bytes(raw)) + compressor.flush()
    payload = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    data = b"\x89PNG\r\n\x1a\n" + png_chunk(b"IHDR", payload) + png_chunk(b"IDAT", compressed) + png_chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(data)


def upscaled_rows(c):
    rows = []
    for y in range(c.height):
        src = y * c.width * 4
        row = bytearray()
        for x in range(c.width):
            px = c.data[src + x * 4:src + x * 4 + 4]
            row.extend(px)
            row.extend(px)
        final_row = bytes(row)
        rows.append(final_row)
        rows.append(final_row)
    return rows


def write_layer(c, path):
    normalize_edges(c)
    write_png(path, OUT_W, OUT_H, upscaled_rows(c))


def draw_star(c, x, y, bright, cross):
    color = PALETTE["star"] if bright else PALETTE["star_dim"]
    wrap_rect(c, x, y, 1 if not bright else 2, 1 if not bright else 2, color)
    if cross:
        wrap_rect(c, x - 1, y, 4, 1, (color[0], color[1], color[2], color[3] // 2))
        wrap_rect(c, x, y - 1, 1, 4, (color[0], color[1], color[2], color[3] // 2))


def build_sky():
    c = Canvas(DRAW_W, DRAW_H)
    top = PALETTE["sky_top"]
    mid = PALETTE["sky_mid"]
    bottom = PALETTE["sky_bottom"]
    for y in range(DRAW_H):
        t = y / (DRAW_H - 1)
        if t < 0.58:
            color = mix_color(top, mid, t / 0.58)
        else:
            color = mix_color(mid, bottom, (t - 0.58) / 0.42)
        for x in range(DRAW_W):
            c.set_pixel(x, y, color)

    for y in range(284, 506):
        band = math.sin((y - 284) / 222.0 * math.pi)
        for x in range(DRAW_W):
            wave = 0.5 + 0.5 * math.sin(TAU * 2 * x / DRAW_W + y * 0.031)
            wave += 0.25 * math.sin(TAU * 5 * x / DRAW_W - y * 0.017)
            alpha = int((7 + 24 * max(0.0, wave - 0.35)) * band)
            if alpha > 0:
                c.plot(x, y, (PALETTE["haze"][0], PALETTE["haze"][1], PALETTE["haze"][2], alpha))

    for y in range(410, DRAW_H):
        t = (y - 410) / 130.0
        for x in range(0, DRAW_W, 2):
            wave = 0.5 + 0.5 * math.sin(TAU * 3 * x / DRAW_W + y * 0.021)
            alpha = int(12 * t * wave)
            if alpha:
                c.rect(x, y, 2, 1, (PALETTE["haze_deep"][0], PALETTE["haze_deep"][1], PALETTE["haze_deep"][2], alpha))

    for i in range(54):
        x = 18 + int(hash01(SEED_SKY, i, 1) * (DRAW_W - 36))
        y = 12 + int(hash01(SEED_SKY, i, 2) * 238)
        bright = hash01(SEED_SKY, i, 3) > 0.70
        cross = bright and hash01(SEED_SKY, i, 4) > 0.72
        draw_star(c, x, y, bright, cross)
    return c


def draw_far_tower(c, cell):
    cw = FAR_LAYOUT["cell_width"]
    x = cell * cw + 18 + int(hash01(SEED_FAR, cell, 1) * 32)
    w = FAR_LAYOUT["min_width"] + int(hash01(SEED_FAR, cell, 2) * FAR_LAYOUT["width_span"])
    top = FAR_LAYOUT["tower_min_top"] + int(hash01(SEED_FAR, cell, 3) * FAR_LAYOUT["tower_top_span"])
    bottom = DRAW_H + 8
    lean = int(hash01(SEED_FAR, cell, 4) * 8) - 4

    body = [
        (x + lean, top + 10),
        (x + w // 2 + lean, top),
        (x + w + lean, top + 10),
        (x + w, bottom),
        (x, bottom),
    ]
    wrap_polygon(c, body, PALETTE["far_fill"])
    wrap_line(c, x + lean, top + 10, x, bottom, PALETTE["far_body"], 4)
    wrap_line(c, x + w + lean, top + 10, x + w, bottom, PALETTE["far_body"], 4)
    wrap_line(c, x + 2, bottom - 2, x + w - 2, bottom - 2, PALETTE["far_shadow"], 8)

    step = 28 + int(hash01(SEED_FAR, cell, 5) * 12)
    y = top + 24
    flip = False
    while y < DRAW_H - 14:
        wrap_line(c, x + 3, y, x + w - 3, y, PALETTE["far_edge"], 2)
        if flip:
            wrap_line(c, x + 3, y, x + w - 3, y + step, PALETTE["far_edge"], 2)
        else:
            wrap_line(c, x + w - 3, y, x + 3, y + step, PALETTE["far_edge"], 2)
        flip = not flip
        y += step

    for ry in range(top + 18, DRAW_H - 20, 22):
        wrap_rect(c, x + 2, ry, 2, 2, PALETTE["far_rivet"])
        wrap_rect(c, x + w - 4, ry + 7, 2, 2, PALETTE["far_rivet"])

    if cell % FAR_LAYOUT["cells"] in FAR_LAYOUT["crane_cells"]:
        mast_x = x + w // 2 + lean
        jib_dir = 1 if cell % 2 else -1
        jib_len = 48 + int(hash01(SEED_FAR, cell, 6) * 28)
        back_len = 24 + int(hash01(SEED_FAR, cell, 7) * 12)
        z = top - 5
        wrap_line(c, mast_x, z, mast_x, top + 22, PALETTE["far_body"], 5)
        wrap_line(c, mast_x - back_len * jib_dir, z + 4, mast_x + jib_len * jib_dir, z - 5, PALETTE["far_body"], 5)
        wrap_line(c, mast_x, z + 1, mast_x + jib_len * jib_dir, z - 5, PALETTE["far_edge"], 2)
        wrap_line(c, mast_x, z + 1, mast_x - back_len * jib_dir, z + 4, PALETTE["far_edge"], 2)
        hook_x = mast_x + int(jib_len * 0.72) * jib_dir
        wrap_line(c, hook_x, z - 3, hook_x, z + 28, PALETTE["far_edge"], 2)
        wrap_rect(c, hook_x - 2, z + 27, 5, 4, PALETTE["far_shadow"])
        wrap_disc(c, mast_x + jib_len * jib_dir, z - 6, 2, PALETTE["amber_dim"])
        wrap_rect(c, mast_x + jib_len * jib_dir - 1, z - 7, 2, 2, PALETTE["amber_hot"])


def build_far():
    c = Canvas(DRAW_W, DRAW_H)
    for x in range(DRAW_W):
        top = int(round(
            FAR_LAYOUT["base_y"]
            + 15 * math.sin(TAU * 2 * x / DRAW_W)
            + 8 * math.sin(TAU * 5 * x / DRAW_W + 1.7)
        ))
        for y in range(top, DRAW_H):
            c.plot(x, y, (15, 28, 43, 108))

    for cell in range(FAR_LAYOUT["cells"]):
        draw_far_tower(c, cell)

    for cell in range(FAR_LAYOUT["cells"]):
        x = cell * 120 + 72 + int(hash01(SEED_FAR, cell, 8) * 24)
        y = 408 + int(hash01(SEED_FAR, cell, 9) * 68)
        wrap_rect(c, x, y, 3, 2, PALETTE["amber_dim"])
        if hash01(SEED_FAR, cell, 10) > 0.45:
            wrap_rect(c, x + 8, y + 16, 2, 2, PALETTE["amber"])
    return c


def beam_horizontal(c, y, thickness, color=None):
    base = color or PALETTE["steel_dark"]
    c.rect(0, y, DRAW_W, thickness, base)
    c.rect(0, y, DRAW_W, 1, PALETTE["steel_light"])
    c.rect(0, y + thickness - 2, DRAW_W, 2, PALETTE["steel_blue"])


def draw_chain(c, x, y0, y1):
    phase = 0
    for y in range(y0, y1, 6):
        if phase % 2:
            wrap_rect(c, x - 1, y, 3, 5, PALETTE["chain"])
            wrap_rect(c, x, y + 1, 1, 3, PALETTE["steel_dark"])
        else:
            wrap_rect(c, x - 2, y, 5, 3, PALETTE["chain"])
            wrap_rect(c, x - 1, y + 1, 3, 1, PALETTE["steel_dark"])
        phase += 1


def warning_lamp(c, x, y):
    wrap_rect(c, x - 1, y - 1, 4, 4, PALETTE["amber_dim"])
    wrap_rect(c, x, y, 2, 2, PALETTE["amber"])
    wrap_rect(c, x, y, 1, 1, PALETTE["amber_hot"])


def draw_mid_mast(c, cell):
    spacing = MID_LAYOUT["mast_spacing"]
    x = cell * spacing + 42 + int(hash01(SEED_MID, cell, 1) * 58)
    top = 180 + int(hash01(SEED_MID, cell, 2) * 74)
    width = 18 + int(hash01(SEED_MID, cell, 3) * 9)
    bottom = DRAW_H
    wrap_rect(c, x, top, width, bottom - top, PALETTE["steel_dark"])
    wrap_rect(c, x + 2, top + 2, width - 4, bottom - top - 2, PALETTE["steel_blue"])
    wrap_rect(c, x, top, width, 3, PALETTE["steel_light"])
    y = top + 10
    flip = cell % 2 == 0
    while y < DRAW_H - 16:
        if flip:
            wrap_line(c, x + 2, y, x + width - 2, y + 28, PALETTE["steel"], 3)
        else:
            wrap_line(c, x + width - 2, y, x + 2, y + 28, PALETTE["steel"], 3)
        flip = not flip
        y += 28
    warning_lamp(c, x + width // 2, top - 4)


def build_mid():
    c = Canvas(DRAW_W, DRAW_H)

    beam_horizontal(c, MID_LAYOUT["gantry_y"], 13)
    beam_horizontal(c, MID_LAYOUT["gantry_y"] + 34, 7)
    for x in range(0, DRAW_W, 60):
        wrap_line(c, x, MID_LAYOUT["gantry_y"] + 12, x + 30, MID_LAYOUT["gantry_y"] + 39, PALETTE["steel"], 3)
        wrap_line(c, x + 30, MID_LAYOUT["gantry_y"] + 39, x + 60, MID_LAYOUT["gantry_y"] + 12, PALETTE["steel"], 3)

    beam_horizontal(c, MID_LAYOUT["catwalk_y"], 12)
    beam_horizontal(c, MID_LAYOUT["rail_y"], 4, PALETTE["steel_blue"])
    for x in range(0, DRAW_W, 24):
        wrap_rect(c, x, MID_LAYOUT["rail_y"], 3, MID_LAYOUT["catwalk_y"] - MID_LAYOUT["rail_y"], PALETTE["steel"])
    for x in range(20, DRAW_W, 120):
        wrap_line(c, x, MID_LAYOUT["catwalk_y"] + 10, x + 42, MID_LAYOUT["lower_beam_y"], PALETTE["steel_dark"], 5)
        wrap_line(c, x + 1, MID_LAYOUT["catwalk_y"] + 10, x + 43, MID_LAYOUT["lower_beam_y"], PALETTE["steel"], 2)

    beam_horizontal(c, MID_LAYOUT["lower_beam_y"], 12)
    beam_horizontal(c, MID_LAYOUT["bottom_beam_y"], 20)
    for x in range(0, DRAW_W, MID_LAYOUT["bay_width"]):
        wrap_rect(c, x + 8, MID_LAYOUT["lower_beam_y"], 10, DRAW_H - MID_LAYOUT["lower_beam_y"], PALETTE["steel_dark"])
        wrap_rect(c, x + 10, MID_LAYOUT["lower_beam_y"] + 2, 6, DRAW_H - MID_LAYOUT["lower_beam_y"] - 2, PALETTE["steel"])
        wrap_line(c, x + 18, MID_LAYOUT["lower_beam_y"] + 12, x + MID_LAYOUT["bay_width"] - 4, MID_LAYOUT["bottom_beam_y"], PALETTE["steel_dark"], 6)
        wrap_line(c, x + 18, MID_LAYOUT["lower_beam_y"] + 12, x + MID_LAYOUT["bay_width"] - 4, MID_LAYOUT["bottom_beam_y"], PALETTE["steel"], 2)
        wrap_line(c, x + MID_LAYOUT["bay_width"] - 4, MID_LAYOUT["lower_beam_y"] + 12, x + 18, MID_LAYOUT["bottom_beam_y"], PALETTE["steel_dark"], 6)
        wrap_line(c, x + MID_LAYOUT["bay_width"] - 4, MID_LAYOUT["lower_beam_y"] + 12, x + 18, MID_LAYOUT["bottom_beam_y"], PALETTE["steel"], 2)

    for cell in range(-1, DRAW_W // MID_LAYOUT["mast_spacing"] + 2):
        draw_mid_mast(c, cell)

    for i in range(5):
        x = 74 + i * MID_LAYOUT["chain_spacing"] + int(hash01(SEED_MID, i, 5) * 52)
        y1 = 205 + int(hash01(SEED_MID, i, 6) * 76)
        draw_chain(c, x, MID_LAYOUT["gantry_y"] + 40, y1)
        wrap_rect(c, x - 5, y1, 11, 7, PALETTE["steel_dark"])
        wrap_rect(c, x - 3, y1 + 2, 7, 2, PALETTE["steel"])

    for x in range(45, DRAW_W, 180):
        warning_lamp(c, x, MID_LAYOUT["catwalk_y"] - 7)
    for x in range(96, DRAW_W, 240):
        warning_lamp(c, x, MID_LAYOUT["lower_beam_y"] - 6)
    return c


def periodic_cable(c, base_y, amplitude, frequency, phase, shadow_width, core_width):
    previous = None
    for x in range(DRAW_W):
        y = base_y + amplitude * math.sin(TAU * frequency * x / DRAW_W + phase)
        if previous is not None:
            px, py = previous
            c.line(px, py, x, int(round(y)), PALETTE["near_shadow"], shadow_width)
        previous = (x, int(round(y)))
    previous = None
    for x in range(DRAW_W):
        y = base_y + amplitude * math.sin(TAU * frequency * x / DRAW_W + phase)
        if previous is not None:
            px, py = previous
            c.line(px, py, x, int(round(y)), PALETTE["near_dark"], core_width)
        previous = (x, int(round(y)))


def near_horizontal_beam(c, y, h, top=False):
    c.rect(0, y, DRAW_W, h, PALETTE["near_shadow"])
    inset = 3 if h > 8 else 1
    c.rect(0, y + inset, DRAW_W, h - inset, PALETTE["near_dark"])
    if top:
        c.rect(0, y + h - 3, DRAW_W, 2, PALETTE["near_edge"])
    else:
        c.rect(0, y + 1, DRAW_W, 2, PALETTE["near_edge"])
    for x in range(26, DRAW_W, 96):
        wrap_rect(c, x, y + h // 2 - 2, 4, 4, PALETTE["steel"])
        wrap_rect(c, x + 1, y + h // 2 - 1, 2, 2, PALETTE["steel_dark"])


def draw_near_struts(c):
    spacing = NEAR_LAYOUT["strut_spacing"]
    for cell in range(5):
        x = cell * spacing - 38
        if cell % 2:
            bx0, by0 = x + 38, DRAW_H + 8
            bx1, by1 = x + 142, NEAR_LAYOUT["bottom_strut_top"]
        else:
            bx0, by0 = x + 142, DRAW_H + 8
            bx1, by1 = x + 38, NEAR_LAYOUT["bottom_strut_top"]
        wrap_line(c, bx0, by0, bx1, by1, PALETTE["near_shadow"], 20)
        wrap_line(c, bx0, by0, bx1, by1, PALETTE["near_dark"], 13)
        wrap_line(c, bx0 - 2, by0 - 2, bx1 - 2, by1 - 2, PALETTE["near_edge"], 3)

        tx0 = x + 64
        tx1 = x + 150 if cell % 2 else x - 18
        wrap_line(c, tx0, -8, tx1, NEAR_LAYOUT["top_strut_bottom"], PALETTE["near_shadow"], 17)
        wrap_line(c, tx0, -8, tx1, NEAR_LAYOUT["top_strut_bottom"], PALETTE["near_dark"], 11)
        wrap_line(c, tx0 + 2, -6, tx1 + 2, NEAR_LAYOUT["top_strut_bottom"] - 2, PALETTE["near_edge"], 3)


def build_near():
    c = Canvas(DRAW_W, DRAW_H)
    near_horizontal_beam(c, 0, NEAR_LAYOUT["top_beam_h"], top=True)
    near_horizontal_beam(c, NEAR_LAYOUT["bottom_beam_y"], DRAW_H - NEAR_LAYOUT["bottom_beam_y"])

    periodic_cable(c, 44, 8, 2, 0.2, 7, 4)
    periodic_cable(c, 72, 6, 3, 1.1, 5, 3)
    periodic_cable(c, 468, 7, 2, 2.0, 7, 4)
    periodic_cable(c, 496, 5, 3, 0.5, 5, 3)

    draw_near_struts(c)

    for cell in range(4):
        x = cell * 240 + 112
        wrap_line(c, x, 22, x, 76, PALETTE["near_dark"], 5)
        wrap_rect(c, x - 5, 74, 11, 8, PALETTE["near_dark"])
        wrap_rect(c, x - 3, 76, 7, 3, PALETTE["near_edge"])
    for x in range(58, DRAW_W, 240):
        wrap_rect(c, x, 526, 6, 3, PALETTE["amber_dim"])
        wrap_rect(c, x + 1, 526, 2, 2, PALETTE["amber"])
    return c


FONT = {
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
    "J": ("001", "001", "001", "101", "010"),
    "K": ("101", "101", "110", "101", "101"),
    "L": ("100", "100", "100", "100", "111"),
    "M": ("101", "111", "111", "101", "101"),
    "N": ("101", "111", "111", "111", "101"),
    "O": ("111", "101", "101", "101", "111"),
    "P": ("111", "101", "111", "100", "100"),
    "Q": ("111", "101", "101", "111", "001"),
    "R": ("111", "101", "110", "101", "101"),
    "S": ("011", "100", "010", "001", "110"),
    "T": ("111", "010", "010", "010", "010"),
    "U": ("101", "101", "101", "101", "111"),
    "V": ("101", "101", "101", "101", "010"),
    "W": ("101", "101", "111", "111", "101"),
    "X": ("101", "101", "010", "101", "101"),
    "Y": ("101", "101", "010", "010", "010"),
    "Z": ("111", "001", "010", "100", "111"),
    "_": ("000", "000", "000", "000", "111"),
    "-": ("000", "000", "111", "000", "000"),
    ":": ("000", "010", "000", "010", "000"),
    ".": ("000", "000", "000", "000", "010"),
    "/": ("001", "001", "010", "100", "100"),
    " ": ("000", "000", "000", "000", "000"),
}


def draw_text(c, x, y, text, color, scale=2):
    cursor = x
    for char in text.upper():
        glyph = FONT.get(char, FONT[" "])
        for gy, row in enumerate(glyph):
            for gx, bit in enumerate(row):
                if bit == "1":
                    c.rect(cursor + gx * scale, y + gy * scale, scale, scale, color)
        cursor += 4 * scale


def paste(dst, src, x0, y0):
    for y in range(src.height):
        dy = y0 + y
        if not (0 <= dy < dst.height):
            continue
        for x in range(src.width):
            dx = x0 + x
            if 0 <= dx < dst.width:
                i = (y * src.width + x) * 4
                dst.plot(dx, dy, tuple(src.data[i:i + 4]))


def resample_nearest(src, width, height):
    out = Canvas(width, height)
    for y in range(height):
        sy = min(src.height - 1, y * src.height // height)
        for x in range(width):
            sx = min(src.width - 1, x * src.width // width)
            si = (sy * src.width + sx) * 4
            di = (y * width + x) * 4
            out.data[di:di + 4] = src.data[si:si + 4]
    return out


def frame_panel(c, x, y, w, h):
    c.rect(x - 2, y - 2, w + 4, h + 4, PALETTE["sheet_frame"])
    c.rect(x - 1, y - 1, w + 2, h + 2, PALETTE["sheet_panel"])


def build_contact_sheet(layers):
    sw = SHEET_LAYOUT["width"]
    sh = SHEET_LAYOUT["height"]
    sheet = Canvas(sw, sh, PALETTE["sheet_bg"])
    sheet.rect(0, 0, sw, sh, PALETTE["sheet_bg"])
    draw_text(sheet, 30, 18, "LEVEL 2 IRON LATTICE BACKGROUNDS", PALETTE["sheet_text"], 3)
    draw_text(sheet, 1030, 22, "DETERMINISTIC 2X PIXEL BUILD", PALETTE["sheet_dim"], 2)

    comp = Canvas(DRAW_W, DRAW_H)
    for name in LAYER_ORDER:
        paste(comp, layers[name], 0, 0)

    cx = SHEET_LAYOUT["composite_x"]
    cy = SHEET_LAYOUT["composite_y"]
    frame_panel(sheet, cx, cy, DRAW_W, DRAW_H)
    paste(sheet, comp, cx, cy)
    draw_text(sheet, cx, cy - 22, "COMPOSITE SKY FAR MID NEAR", PALETTE["sheet_text"], 2)

    panel_x = 1030
    panel_y = 58
    sheet.rect(panel_x - 12, panel_y - 12, 540, 552, PALETTE["sheet_panel"])
    sheet.rect(panel_x - 12, panel_y - 12, 540, 2, PALETTE["sheet_frame"])
    draw_text(sheet, panel_x, panel_y, "ASSET KEYS", PALETTE["sheet_text"], 2)
    key_lines = (
        "BG_L2A_SKY   OPAQUE STEEL SKY",
        "BG_L2A_FAR   RIVETED TOWER SILHOUETTES",
        "BG_L2A_MID   TRUSSES CATWALKS CHAINS",
        "BG_L2A_NEAR  EDGE ONLY FOREGROUND",
    )
    for i, line in enumerate(key_lines):
        draw_text(sheet, panel_x, panel_y + 34 + i * 24, line, PALETTE["sheet_dim"], 2)
    draw_text(sheet, panel_x, panel_y + 152, "FORMAT", PALETTE["sheet_text"], 2)
    for i, line in enumerate((
        "1920X1080 RGBA 8 BIT",
        "DRAWN 960X540 NEAREST 2X",
        "LEFT EDGE MATCHES RIGHT EDGE",
        "COLD STEEL PLUS AMBER WARNINGS",
    )):
        draw_text(sheet, panel_x, panel_y + 184 + i * 24, line, PALETTE["sheet_dim"], 2)
    draw_text(sheet, panel_x, panel_y + 306, "PALETTE", PALETTE["sheet_text"], 2)
    swatches = ("sky_mid", "steel", "steel_light", "far_body", "amber", "amber_hot")
    for i, key in enumerate(swatches):
        sx = panel_x + (i % 3) * 92
        sy = panel_y + 340 + (i // 3) * 58
        sheet.rect(sx, sy, 52, 28, PALETTE[key])
        sheet.rect(sx, sy, 52, 2, PALETTE["sheet_text"])
        draw_text(sheet, sx, sy + 36, key.replace("_", " ")[:11], PALETTE["sheet_dim"], 1)

    labels = ("SKY", "FAR", "MID", "NEAR")
    for i, name in enumerate(LAYER_ORDER):
        tx = SHEET_LAYOUT["thumb_xs"][i]
        ty = SHEET_LAYOUT["thumb_y"]
        tw = SHEET_LAYOUT["thumb_w"]
        th = SHEET_LAYOUT["thumb_h"]
        draw_text(sheet, tx, ty - 23, labels[i] + " LAYER", PALETTE["sheet_text"], 2)
        frame_panel(sheet, tx, ty, tw, th)
        thumb = resample_nearest(layers[name], tw, th)
        backing = Canvas(tw, th, PALETTE["sheet_panel"])
        paste(backing, thumb, 0, 0)
        paste(sheet, backing, tx, ty)
    return sheet


def build_all(out_dir=OUT_DIR):
    os.makedirs(out_dir, exist_ok=True)
    layers = {
        "sky": build_sky(),
        "far": build_far(),
        "mid": build_mid(),
        "near": build_near(),
    }
    written = []
    for name in LAYER_ORDER:
        path = os.path.join(out_dir, OUTPUT_NAMES[name])
        write_layer(layers[name], path)
        written.append(path)
    sheet = build_contact_sheet(layers)
    rows = []
    for y in range(sheet.height):
        start = y * sheet.width * 4
        rows.append(bytes(sheet.data[start:start + sheet.width * 4]))
    sheet_path = os.path.join(out_dir, "contact_sheet.png")
    write_png(sheet_path, sheet.width, sheet.height, rows)
    written.append(sheet_path)
    return written


def main():
    written = build_all()
    for path in written:
        print(os.path.relpath(path, os.getcwd()) if path.startswith(os.getcwd()) else path)


if __name__ == "__main__":
    sys.exit(main())
