"""Deterministic toon/cel parallax backgrounds for level 4, Cel Shock.

The art is drawn at 960x540 and nearest-neighbour upscaled to the shipped
1920x1080 RGBA PNGs. It uses only the Python standard library and fixed integer
seeds, so rebuilding does not need Blender, a GPU, or network access.

Run from the repository root:
    python3 assets/level4/backgrounds/build.py

Set LEVEL4_BG_OUT to write the PNGs somewhere else (used by the asset tests).
"""
import math
import os
import struct
import sys
import zlib

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
OUT_DIR = os.path.abspath(os.environ.get("LEVEL4_BG_OUT") or SCRIPT_DIR)

DRAW_W = 960
DRAW_H = 540
OUT_W = 1920
OUT_H = 1080
SCALE = 2
TAU = math.tau

SEED_SKY = 40410
SEED_FAR = 40411
SEED_MID = 40412
SEED_NEAR = 40413

PALETTE = {
    "ink": (12, 8, 22, 255),
    "ink_soft": (24, 13, 43, 255),
    "sky_top": (55, 20, 116, 255),
    "sky_high": (103, 43, 191, 255),
    "sky_mid": (191, 28, 100, 255),
    "sky_low": (238, 128, 35, 255),
    "spark_cyan": (34, 226, 255, 255),
    "spark_yellow": (255, 224, 46, 255),
    "spark_lavender": (222, 198, 255, 255),
    "far_body": (74, 35, 139, 255),
    "far_alt": (38, 82, 150, 255),
    "far_shadow": (40, 20, 82, 255),
    "far_edge": (102, 63, 173, 255),
    "far_window": (224, 178, 44, 255),
    "cyan": (0, 171, 191, 255),
    "cyan_light": (34, 226, 255, 255),
    "cyan_dark": (10, 106, 142, 255),
    "magenta": (191, 28, 100, 255),
    "magenta_light": (231, 48, 159, 255),
    "magenta_dark": (134, 20, 70, 255),
    "violet": (103, 43, 191, 255),
    "violet_light": (157, 77, 255, 255),
    "violet_dark": (64, 25, 124, 255),
    "yellow": (255, 224, 46, 255),
    "yellow_warm": (239, 158, 20, 255),
    "yellow_dark": (177, 116, 24, 255),
    "cream": (255, 249, 214, 255),
    "halftone": (12, 8, 22, 150),
    "near_fill": (30, 17, 52, 255),
    "near_edge": (82, 45, 139, 255),
    "sheet_bg": (8, 5, 18, 255),
    "sheet_panel": (18, 11, 35, 255),
    "sheet_frame": (0, 171, 191, 255),
    "sheet_text": (255, 224, 46, 255),
    "sheet_dim": (222, 198, 255, 255),
}

SKY_LAYOUT = {
    "bands": (
        (0, 150, "sky_top"),
        (150, 285, "sky_high"),
        (285, 405, "sky_mid"),
        (405, DRAW_H, "sky_low"),
    ),
    "sparkle_count": 18,
    "sparkle_min_y": 22,
    "sparkle_max_y": 335,
    "sparkle_min_radius": 5,
    "sparkle_radius_span": 8,
}

FAR_LAYOUT = {
    "cells": 8,
    "cell_width": 120,
    "min_width": 44,
    "width_span": 27,
    "min_top": 278,
    "top_span": 82,
    "base_y": 438,
    "base_amp_a": 11,
    "base_amp_b": 5,
    "antenna_every": 2,
}

MID_LAYOUT = {
    "cells": 8,
    "cell_width": 120,
    "min_width": 68,
    "width_span": 30,
    "min_top": 190,
    "top_span": 128,
    "outline": 4,
    "roof_height": 20,
    "billboard_cells": (1, 4, 6),
    "water_tank_cells": (2, 7),
    "wire_lines": (
        (128, 8, 2, 0.2, 7, 3, "ink", "violet_light"),
        (158, 10, 3, 1.3, 6, 2, "ink", "cyan_light"),
        (202, 7, 2, 2.1, 6, 2, "ink", "magenta_light"),
    ),
}

NEAR_LAYOUT = {
    "safe_top": 108,
    "safe_bottom": 432,
    "top_beam_h": 18,
    "bottom_beam_y": 512,
    "top_sign_cells": (0, 3, 5),
    "bottom_sign_cells": (1, 4, 6),
    "wire_lines": (
        (34, 6, 2, 0.4, 7, 3, "ink", "cyan_light"),
        (62, 5, 3, 1.8, 6, 2, "ink", "magenta_light"),
        (462, 6, 2, 2.2, 7, 3, "ink", "yellow"),
        (490, 5, 3, 0.9, 6, 2, "ink", "cyan_light"),
    ),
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
    "sky": "bg_l4a_sky.png",
    "far": "bg_l4a_far.png",
    "mid": "bg_l4a_mid.png",
    "near": "bg_l4a_near.png",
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
            row = bytes(fill) * width
            for y in range(height):
                start = y * width * 4
                self.data[start:start + width * 4] = row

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
        if x1 <= x0 or y1 <= y0:
            return
        if color[3] >= 255:
            row = bytes(color) * (x1 - x0)
            for yy in range(y0, y1):
                start = (yy * self.width + x0) * 4
                self.data[start:start + len(row)] = row
            return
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
                if x1 >= x0:
                    self.rect(x0, y, x1 - x0 + 1, 1, color)

    def disc(self, cx, cy, radius, color):
        r = int(math.ceil(radius))
        for yy in range(-r, r + 1):
            remain = radius * radius - yy * yy
            if remain < 0:
                continue
            dx = int(math.sqrt(remain))
            self.rect(int(cx - dx), int(cy + yy), dx * 2 + 1, 1, color)

    def ellipse(self, cx, cy, rx, ry, color):
        for yy in range(-int(math.ceil(ry)), int(math.ceil(ry)) + 1):
            t = min(1.0, abs(yy) / max(0.001, ry))
            dx = int(rx * math.sqrt(max(0.0, 1.0 - t * t)))
            self.rect(int(cx - dx), int(cy + yy), dx * 2 + 1, 1, color)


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


def wrap_ellipse(c, x, y, rx, ry, color):
    for dx in (-DRAW_W, 0, DRAW_W):
        c.ellipse(x + dx, y, rx, ry, color)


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


def sparkle_points(x, y, r, inset):
    return (
        (x, y - r),
        (x + inset, y - inset),
        (x + r, y),
        (x + inset, y + inset),
        (x, y + r),
        (x - inset, y + inset),
        (x - r, y),
        (x - inset, y - inset),
    )


def draw_sparkle(c, x, y, radius, fill):
    wrap_polygon(c, sparkle_points(x, y, radius + 3, 3), PALETTE["ink"])
    wrap_polygon(c, sparkle_points(x, y, radius, 2), fill)
    wrap_rect(c, x - 1, y - 1, 2, 2, PALETTE["cream"])


def build_sky():
    c = Canvas(DRAW_W, DRAW_H)
    for y0, y1, key in SKY_LAYOUT["bands"]:
        c.rect(0, y0, DRAW_W, y1 - y0, PALETTE[key])

    # A subtle two-step horizon glow keeps the hard cel bands while adding depth.
    c.rect(0, 394, DRAW_W, 11, mix_color(PALETTE["sky_mid"], PALETTE["sky_low"], 0.45))
    c.rect(0, 405, DRAW_W, 12, PALETTE["sky_low"])

    sparkle_colors = (PALETTE["spark_cyan"], PALETTE["spark_yellow"], PALETTE["spark_lavender"])
    for i in range(SKY_LAYOUT["sparkle_count"]):
        x = 24 + int(hash01(SEED_SKY, i, 1) * (DRAW_W - 48))
        y_span = SKY_LAYOUT["sparkle_max_y"] - SKY_LAYOUT["sparkle_min_y"]
        y = SKY_LAYOUT["sparkle_min_y"] + int(hash01(SEED_SKY, i, 2) * y_span)
        radius = SKY_LAYOUT["sparkle_min_radius"] + int(hash01(SEED_SKY, i, 3) * SKY_LAYOUT["sparkle_radius_span"])
        color = sparkle_colors[int(hash01(SEED_SKY, i, 4) * len(sparkle_colors)) % len(sparkle_colors)]
        draw_sparkle(c, x, y, radius, color)
    return c


def rounded_tower(c, x, top, w, bottom, fill, shade, outline=PALETTE["ink"], outline_width=3):
    dome_h = max(12, w // 3)
    cx = x + w // 2
    wrap_ellipse(c, cx, top + dome_h, w // 2 + outline_width, dome_h + outline_width, outline)
    wrap_rect(c, x - outline_width, top + dome_h, w + outline_width * 2, bottom - top - dome_h + outline_width, outline)
    wrap_ellipse(c, cx, top + dome_h, w // 2, dome_h, fill)
    wrap_rect(c, x, top + dome_h, w, bottom - top - dome_h, fill)
    shade_x = x + int(w * 0.58)
    wrap_rect(c, shade_x, top + dome_h + 2, x + w - shade_x, bottom - top - dome_h - 2, shade)
    wrap_rect(c, x + 3, top + dome_h + 4, 3, bottom - top - dome_h - 8, mix_color(fill, PALETTE["cream"], 0.16))


def draw_far_tower(c, cell):
    slot = cell % FAR_LAYOUT["cells"]
    cw = FAR_LAYOUT["cell_width"]
    x = cell * cw + 16 + int(hash01(SEED_FAR, slot, 1) * 28)
    w = FAR_LAYOUT["min_width"] + int(hash01(SEED_FAR, slot, 2) * FAR_LAYOUT["width_span"])
    top = FAR_LAYOUT["min_top"] + int(hash01(SEED_FAR, slot, 3) * FAR_LAYOUT["top_span"])
    bottom = DRAW_H + 8
    fill = PALETTE["far_body"] if slot % 3 else PALETTE["far_alt"]
    shade = PALETTE["far_shadow"]
    rounded_tower(c, x, top, w, bottom, fill, shade, outline_width=3)

    if slot % FAR_LAYOUT["antenna_every"] == 0:
        ax = x + w // 2
        ay = top - 20 - int(hash01(SEED_FAR, slot, 4) * 18)
        wrap_line(c, ax, ay, ax, top + 9, PALETTE["ink"], 5)
        wrap_line(c, ax, ay, ax, top + 9, PALETTE["far_edge"], 2)
        wrap_disc(c, ax, ay - 3, 5, PALETTE["ink"])
        wrap_disc(c, ax, ay - 3, 3, PALETTE["spark_cyan"] if slot % 4 == 0 else PALETTE["far_window"])

    rows = 2 + int(hash01(SEED_FAR, slot, 5) * 3)
    cols = max(1, w // 22)
    for row in range(rows):
        for col in range(cols):
            if hash01(SEED_FAR, slot, row + 9, col) < 0.46:
                wx = x + 8 + col * 18
                wy = top + 26 + row * 28
                wrap_rect(c, wx, wy, 5, 7, PALETTE["ink_soft"])
                wrap_rect(c, wx + 1, wy + 1, 3, 4, PALETTE["far_window"])


def build_far():
    c = Canvas(DRAW_W, DRAW_H)

    # Rounded cartoon roofline hills anchor the skyline without closing the sky.
    for x in range(DRAW_W):
        top = int(round(
            FAR_LAYOUT["base_y"]
            + FAR_LAYOUT["base_amp_a"] * math.sin(TAU * 2 * x / DRAW_W + 0.35)
            + FAR_LAYOUT["base_amp_b"] * math.sin(TAU * 5 * x / DRAW_W + 1.1)
        ))
        c.rect(x, top, 1, DRAW_H - top, PALETTE["far_shadow"])

    for cell in range(-1, FAR_LAYOUT["cells"] + 2):
        draw_far_tower(c, cell)
    return c


def periodic_cable(c, base_y, amplitude, frequency, phase, outer_width, inner_width, outer_key, inner_key):
    for width, color in ((outer_width, PALETTE[outer_key]), (inner_width, PALETTE[inner_key])):
        previous = None
        for x in range(DRAW_W + 1):
            y = int(round(base_y + amplitude * math.sin(TAU * frequency * x / DRAW_W + phase)))
            if previous is not None:
                px, py = previous
                c.line(px, py, x, y, color, width)
            previous = (x, y)


def draw_halftone(c, x0, y0, x1, y1, spacing=9, radius=1):
    for y in range(int(y0) + 4, int(y1), spacing):
        offset = (spacing // 2) if ((y - int(y0)) // spacing) % 2 else 0
        for x in range(int(x0) + 4 + offset, int(x1), spacing):
            wrap_disc(c, x, y, radius, PALETTE["halftone"])


def roofed_building(c, x, top, w, bottom, fill, dark, light, roof_kind, outline_width=4):
    roof_h = MID_LAYOUT["roof_height"]
    if roof_kind == "flat":
        outer = ((x - outline_width, top - outline_width), (x + w + outline_width, top - outline_width),
                 (x + w + outline_width, bottom), (x - outline_width, bottom))
        inner = ((x, top), (x + w, top), (x + w, bottom), (x, bottom))
    elif roof_kind == "peak":
        outer = ((x - outline_width, bottom), (x - outline_width, top + roof_h),
                 (x + w // 2, top - outline_width), (x + w + outline_width, top + roof_h),
                 (x + w + outline_width, bottom))
        inner = ((x, bottom), (x, top + roof_h), (x + w // 2, top),
                 (x + w, top + roof_h), (x + w, bottom))
    else:
        outer = ((x - outline_width, bottom), (x - outline_width, top + roof_h // 2),
                 (x + w // 3, top - outline_width), (x + 2 * w // 3, top + roof_h // 2),
                 (x + w + outline_width, top + roof_h // 2), (x + w + outline_width, bottom))
        inner = ((x, bottom), (x, top + roof_h // 2 + outline_width),
                 (x + w // 3, top), (x + 2 * w // 3, top + roof_h // 2 + outline_width),
                 (x + w, top + roof_h // 2 + outline_width), (x + w, bottom))
    wrap_polygon(c, outer, PALETTE["ink"])
    wrap_polygon(c, inner, fill)

    shade_x = x + int(w * 0.58)
    shade_poly = ((shade_x, top + roof_h + 2), (x + w - 2, top + roof_h + 8),
                  (x + w - 2, bottom), (shade_x, bottom))
    wrap_polygon(c, shade_poly, dark)
    wrap_rect(c, x + 4, top + roof_h + 4, 4, bottom - top - roof_h - 8, light)
    draw_halftone(c, shade_x + 4, top + roof_h + 10, x + w - 5, bottom - 8)
    return roof_h


def draw_windows(c, slot, x, top, w, bottom, accent):
    cols = max(2, w // 22)
    rows = max(2, (bottom - top - 28) // 34)
    for row in range(rows):
        for col in range(cols):
            if hash01(SEED_MID, slot, row + 20, col) < 0.35:
                continue
            wx = x + 9 + col * max(15, (w - 18) // max(1, cols))
            wy = top + 24 + row * 30
            wrap_rect(c, wx - 1, wy - 1, 8, 10, PALETTE["ink"])
            wrap_rect(c, wx, wy, 5, 7, accent if (row + col + slot) % 3 else PALETTE["yellow"])


def draw_billboard(c, cell, x, top, w):
    slot = cell % MID_LAYOUT["cells"]
    bw = 48 + int(hash01(SEED_MID, slot, 31) * 22)
    bh = 27 + int(hash01(SEED_MID, slot, 32) * 10)
    bx = x + (w - bw) // 2
    by = max(126, top - bh - 18)
    accent = (PALETTE["yellow"], PALETTE["magenta_light"], PALETTE["cyan_light"])[slot % 3]
    wrap_line(c, x + w // 3, by + bh, x + w // 3, top + 4, PALETTE["ink"], 6)
    wrap_line(c, x + 2 * w // 3, by + bh, x + 2 * w // 3, top + 4, PALETTE["ink"], 6)
    wrap_rect(c, bx - 4, by - 4, bw + 8, bh + 8, PALETTE["ink"])
    wrap_rect(c, bx, by, bw, bh, accent)
    wrap_rect(c, bx + bw - 12, by + 3, 8, bh - 6, PALETTE["ink_soft"])
    if slot % 2:
        draw_sparkle(c, bx + 17, by + bh // 2, 8, PALETTE["cream"])
        wrap_rect(c, bx + 30, by + 8, max(6, bw - 44), 3, PALETTE["ink_soft"])
        wrap_rect(c, bx + 30, by + 15, max(5, bw - 52), 3, PALETTE["ink_soft"])
    else:
        wrap_polygon(c, ((bx + 8, by + bh - 7), (bx + 18, by + 7), (bx + 28, by + bh - 7),
                         (bx + 38, by + 7), (bx + 46, by + bh - 7)), PALETTE["ink_soft"])
        wrap_rect(c, bx + 8, by + 5, bw - 20, 3, PALETTE["cream"])


def draw_water_tank(c, cell, x, top, w):
    slot = cell % MID_LAYOUT["cells"]
    tx = x + w // 2 - 13 + int(hash01(SEED_MID, slot, 35) * 10)
    ty = top - 34
    tw = 29
    th = 25
    for lx in (tx + 5, tx + tw - 7):
        wrap_line(c, lx, ty + th - 2, lx - 4, top + 7, PALETTE["ink"], 4)
    wrap_ellipse(c, tx + tw // 2, ty + 5, tw // 2 + 3, 8, PALETTE["ink"])
    wrap_rect(c, tx - 3, ty + 5, tw + 6, th - 5, PALETTE["ink"])
    wrap_ellipse(c, tx + tw // 2, ty + 5, tw // 2, 5, PALETTE["violet"])
    wrap_rect(c, tx, ty + 5, tw, th - 7, PALETTE["violet"])
    wrap_rect(c, tx + tw // 2, ty + 6, tw // 2 - 2, th - 9, PALETTE["violet_dark"])
    wrap_rect(c, tx + 4, ty + 8, 3, th - 12, PALETTE["violet_light"])


def draw_mid_building(c, cell):
    slot = cell % MID_LAYOUT["cells"]
    cw = MID_LAYOUT["cell_width"]
    x = cell * cw + 4 + int(hash01(SEED_MID, slot, 1) * 18)
    w = MID_LAYOUT["min_width"] + int(hash01(SEED_MID, slot, 2) * MID_LAYOUT["width_span"])
    top = MID_LAYOUT["min_top"] + int(hash01(SEED_MID, slot, 3) * MID_LAYOUT["top_span"])
    bottom = DRAW_H + 6
    body_keys = (
        ("cyan", "cyan_dark", "cyan_light"),
        ("magenta", "magenta_dark", "magenta_light"),
        ("violet", "violet_dark", "violet_light"),
        ("yellow_warm", "yellow_dark", "yellow"),
    )
    fill_key, dark_key, light_key = body_keys[slot % len(body_keys)]
    fill = PALETTE[fill_key]
    dark = PALETTE[dark_key]
    light = PALETTE[light_key]
    roof_kind = ("flat", "peak", "step", "flat")[slot % 4]
    roof_h = roofed_building(c, x, top, w, bottom, fill, dark, light, roof_kind, MID_LAYOUT["outline"])
    accent = PALETTE["cyan_light"] if slot % 2 else PALETTE["spark_lavender"]
    draw_windows(c, slot, x, top + roof_h - 8, w, bottom, accent)

    if slot in MID_LAYOUT["billboard_cells"]:
        draw_billboard(c, cell, x, top, w)
    if slot in MID_LAYOUT["water_tank_cells"]:
        draw_water_tank(c, cell, x, top, w)
    if slot % 3 == 0:
        ax = x + w - 12
        ay = top - 26 - int(hash01(SEED_MID, slot, 38) * 18)
        wrap_line(c, ax, ay, ax, top + 5, PALETTE["ink"], 5)
        wrap_line(c, ax, ay, ax, top + 5, PALETTE["cyan_light"], 2)
        wrap_disc(c, ax, ay - 2, 4, PALETTE["ink"])
        wrap_rect(c, ax - 1, ay - 4, 3, 3, PALETTE["yellow"])


def build_mid():
    c = Canvas(DRAW_W, DRAW_H)
    for args in MID_LAYOUT["wire_lines"]:
        periodic_cable(c, *args)
    for cell in range(-1, MID_LAYOUT["cells"] + 2):
        draw_mid_building(c, cell)
    return c


def near_beam(c, y, h, top=False):
    c.rect(0, y, DRAW_W, h, PALETTE["ink"])
    inset = 3 if h > 8 else 1
    c.rect(0, y + inset, DRAW_W, h - inset, PALETTE["near_fill"])
    if top:
        c.rect(0, y + h - 3, DRAW_W, 2, PALETTE["near_edge"])
    else:
        c.rect(0, y + 1, DRAW_W, 2, PALETTE["near_edge"])


def draw_hanging_sign(c, cell, bottom=False):
    slot = cell % 8
    x = cell * 120 + 38 + int(hash01(SEED_NEAR, slot, 1) * 36)
    w = 38 + int(hash01(SEED_NEAR, slot, 2) * 20)
    h = 26 + int(hash01(SEED_NEAR, slot, 3) * 13)
    accent = (PALETTE["cyan_light"], PALETTE["magenta_light"], PALETTE["yellow"])[slot % 3]
    if bottom:
        y = 454 + int(hash01(SEED_NEAR, slot, 4) * 16)
        wrap_line(c, x + 8, y + h, x + 8, DRAW_H, PALETTE["ink"], 5)
        wrap_line(c, x + w - 8, y + h, x + w - 8, DRAW_H, PALETTE["ink"], 5)
    else:
        y = 54 + int(hash01(SEED_NEAR, slot, 4) * 18)
        wrap_line(c, x + 8, 18, x + 8, y, PALETTE["ink"], 5)
        wrap_line(c, x + w - 8, 18, x + w - 8, y, PALETTE["ink"], 5)
    wrap_rect(c, x - 4, y - 4, w + 8, h + 8, PALETTE["ink"])
    wrap_rect(c, x, y, w, h, accent)
    wrap_rect(c, x + w - 10, y + 3, 6, h - 6, PALETTE["ink_soft"])
    if slot % 2:
        draw_sparkle(c, x + 14, y + h // 2, 7, PALETTE["cream"])
        wrap_rect(c, x + 25, y + 8, max(5, w - 36), 3, PALETTE["ink_soft"])
        wrap_rect(c, x + 25, y + 15, max(4, w - 43), 3, PALETTE["ink_soft"])
    else:
        wrap_rect(c, x + 7, y + 7, w - 19, 3, PALETTE["ink_soft"])
        wrap_rect(c, x + 7, y + 14, w - 26, 3, PALETTE["cream"])


def build_near():
    c = Canvas(DRAW_W, DRAW_H)
    near_beam(c, 0, NEAR_LAYOUT["top_beam_h"], top=True)
    near_beam(c, NEAR_LAYOUT["bottom_beam_y"], DRAW_H - NEAR_LAYOUT["bottom_beam_y"])

    for args in NEAR_LAYOUT["wire_lines"]:
        periodic_cable(c, *args)

    for cell in range(-1, 9):
        if cell % 8 in NEAR_LAYOUT["top_sign_cells"]:
            draw_hanging_sign(c, cell, bottom=False)
        if cell % 8 in NEAR_LAYOUT["bottom_sign_cells"]:
            draw_hanging_sign(c, cell, bottom=True)

    # Chunky rooftop caps and ink bolts stay below the playfield-safe boundary.
    for cell in range(-1, 9):
        slot = cell % 8
        x = cell * 120 + 6 + int(hash01(SEED_NEAR, slot, 7) * 38)
        w = 36 + int(hash01(SEED_NEAR, slot, 8) * 35)
        y = 506 + int(hash01(SEED_NEAR, slot, 9) * 8)
        wrap_rect(c, x - 3, y - 3, w + 6, DRAW_H - y + 6, PALETTE["ink"])
        wrap_rect(c, x, y, w, DRAW_H - y, PALETTE["near_fill"])
        wrap_rect(c, x + 3, y + 3, w - 6, 3, PALETTE["near_edge"])
        if slot % 2 == 0:
            wrap_rect(c, x + w // 2 - 2, y - 13, 5, 12, PALETTE["ink"])
            wrap_rect(c, x + w // 2 - 1, y - 11, 3, 8, PALETTE["yellow"])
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
    draw_text(sheet, 30, 18, "LEVEL 4 CEL SHOCK BACKGROUNDS", PALETTE["sheet_text"], 3)
    draw_text(sheet, 1030, 22, "DETERMINISTIC TOON CEL BUILD", PALETTE["sheet_dim"], 2)

    comp = Canvas(DRAW_W, DRAW_H)
    for name in LAYER_ORDER:
        paste(comp, layers[name], 0, 0)

    cx = SHEET_LAYOUT["composite_x"]
    cy = SHEET_LAYOUT["composite_y"]
    frame_panel(sheet, cx, cy, DRAW_W, DRAW_H)
    paste(sheet, comp, cx, cy)
    draw_text(sheet, cx, cy - 22, "COMPOSITE SKY FAR MID NEAR", PALETTE["sheet_dim"], 2)

    panel_x = 1030
    panel_y = 58
    sheet.rect(panel_x - 12, panel_y - 12, 540, 552, PALETTE["sheet_panel"])
    sheet.rect(panel_x - 12, panel_y - 12, 540, 2, PALETTE["sheet_frame"])
    draw_text(sheet, panel_x, panel_y, "ASSET KEYS", PALETTE["sheet_text"], 2)
    key_lines = (
        "BG_L4A_SKY   HARD BAND DUSK SKY",
        "BG_L4A_FAR   ROUNDED SKYLINE SILHOUETTES",
        "BG_L4A_MID   CHUNKY SIGNS AND BUILDINGS",
        "BG_L4A_NEAR  EDGE ONLY ROOFS AND CABLES",
    )
    for i, line in enumerate(key_lines):
        draw_text(sheet, panel_x, panel_y + 34 + i * 24, line, PALETTE["sheet_dim"], 2)
    draw_text(sheet, panel_x, panel_y + 152, "FORMAT", PALETTE["sheet_text"], 2)
    for i, line in enumerate((
        "1920X1080 RGBA 8 BIT",
        "DRAWN 960X540 NEAREST 2X",
        "LEFT EDGE MATCHES RIGHT EDGE",
        "INK OUTLINES CYAN MAGENTA VIOLET",
    )):
        draw_text(sheet, panel_x, panel_y + 184 + i * 24, line, PALETTE["sheet_dim"], 2)
    draw_text(sheet, panel_x, panel_y + 306, "PALETTE", PALETTE["sheet_text"], 2)
    swatches = ("cyan_light", "magenta_light", "yellow", "violet_light", "ink", "cream")
    for i, key in enumerate(swatches):
        sx = panel_x + (i % 3) * 128
        sy = panel_y + 340 + (i // 3) * 58
        sheet.rect(sx, sy, 62, 28, PALETTE[key])
        sheet.rect(sx, sy, 62, 2, PALETTE["sheet_dim"])
        draw_text(sheet, sx, sy + 36, key.replace("_", " ")[:13], PALETTE["sheet_dim"], 1)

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
