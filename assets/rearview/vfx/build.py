"""Procedural rear-camera combat VFX for the Neon Reef tunnel.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/rearview/vfx/build.py

Set REARVIEW_OUT to redirect generated files.  The renderer is a deterministic
Blender/Python compositor: it uses no external textures, no network input and
no random state beyond fixed-seed procedural placement.
"""
import binascii
import math
import os
import random
import struct
import sys
import zlib

import bpy
import numpy as np

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "..", ".."))
SHARED_DIR = os.path.join(REPO_ROOT, "assets", "level1", "_shared")
if SHARED_DIR not in sys.path:
    sys.path.insert(0, SHARED_DIR)
import neon_style  # noqa: E402

OUT_DIR = os.environ.get("REARVIEW_OUT") or SCRIPT_DIR
TUNNEL_SOURCE = os.path.join(REPO_ROOT, "assets", "rearview", "neon_reef", "tunnel_far.png")

BASE_PALETTE = neon_style.STYLE["palette"]
PALETTE = {
    key: np.array(value[:3], dtype=np.float32)
    for key, value in BASE_PALETTE.items()
}
PALETTE.update({
    "deep": np.array((0.006, 0.002, 0.022), dtype=np.float32),
    "hot": np.array((1.0, 0.88, 0.58), dtype=np.float32),
})

CONFIG = {
    "seed": 73021,
    "sprite_sizes": {
        "reflect_flash": (256, 256),
        "perfect_reflect_flash": (256, 256),
        "charge_orb_1": (256, 256),
        "charge_orb_2": (256, 256),
        "charge_orb_3": (256, 256),
        "explosion_small": (256, 256),
        "explosion_large": (512, 512),
        "player_shot": (64, 128),
        "reticle": (128, 128),
        "lock_on": (128, 128),
    },
    "charge": {
        "radii": (0.22, 0.34, 0.48),
        "ring_counts": (1, 2, 3),
        "spark_counts": (4, 7, 11),
    },
    "explosions": {
        "small": {"radius": 0.67, "rays": 18, "embers": 24, "ring": False},
        "large": {"radius": 0.82, "rays": 30, "embers": 42, "ring": True},
    },
    "contact": {
        "size": (1600, 900),
        "background_dim": 0.43,
        "panel_alpha": 0.24,
        # filename, x, y, target width in output pixels.  Rows are stored in
        # Blender's bottom-up image order, matching the source compositor.
        "placements": (
            ("reflect_flash.png", 55, 78, 218),
            ("perfect_reflect_flash.png", 286, 58, 260),
            ("charge_orb_1.png", 590, 122, 142),
            ("charge_orb_2.png", 735, 100, 185),
            ("charge_orb_3.png", 920, 68, 240),
            ("explosion_small.png", 1190, 86, 220),
            ("explosion_large.png", 1030, 344, 390),
            ("player_shot.png", 114, 415, 126),
            ("reticle.png", 345, 454, 184),
            ("lock_on.png", 612, 454, 184),
        ),
    },
}


def smoothstep(edge0, edge1, value):
    span = np.maximum(np.asarray(edge1) - np.asarray(edge0), 1.0e-6)
    t = np.clip((value - edge0) / span, 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def coordinates(width, height):
    yy, xx = np.mgrid[0:height, 0:width].astype(np.float32)
    x = (xx + 0.5 - width * 0.5) / (width * 0.5)
    y = (yy + 0.5 - height * 0.5) / (height * 0.5)
    return x, y


def square_coords(size):
    x, y = coordinates(size, size)
    return x, y, np.sqrt(x * x + y * y), np.arctan2(y, x)


def blank(width, height):
    return np.zeros((height, width, 4), dtype=np.float32)


def paint(img, color_name, alpha, gain=1.0):
    """Add one luminous straight-alpha layer to the sprite."""
    color = PALETTE[color_name]
    a = np.clip(alpha, 0.0, 1.0).astype(np.float32)
    img[..., :3] = np.minimum(1.0, img[..., :3] + color * (a * gain)[..., None])
    img[..., 3] = 1.0 - (1.0 - img[..., 3]) * (1.0 - a)


def ring(r, radius, width):
    return np.exp(-0.5 * ((r - radius) / max(width, 1.0e-5)) ** 2)


def glow_disc(r, radius, power=2.0):
    return np.clip(1.0 - r / radius, 0.0, 1.0) ** power


def polygon_boundary(theta, sides, rotation=0.0):
    sector = math.pi / sides
    local = (theta - rotation + sector) % (2.0 * sector) - sector
    return math.cos(sector) / np.maximum(np.cos(local), 1.0e-5)


def polygon_ring(r, theta, radius, sides, width, rotation=0.0):
    boundary = radius * polygon_boundary(theta, sides, rotation)
    return ring(r, boundary, width)


def polygon_fill(r, theta, radius, sides, rotation=0.0, soft=0.018):
    boundary = radius * polygon_boundary(theta, sides, rotation)
    return 1.0 - smoothstep(boundary - soft, boundary + soft, r)


def tapered_rays(x, y, angles, start, end, width0, width1, feather=0.018, lengths=None):
    out = np.zeros_like(x, dtype=np.float32)
    for index, angle in enumerate(angles):
        length = end if lengths is None else lengths[index]
        ca, sa = math.cos(angle), math.sin(angle)
        u = x * ca + y * sa
        v = -x * sa + y * ca
        uu = np.clip(u / max(length, 1.0e-5), 0.0, 1.0)
        halfwidth = width0 * (1.0 - uu) + width1 * uu
        longitudinal = smoothstep(start, start + feather, u) * (1.0 - smoothstep(length - feather, length, u))
        lateral = 1.0 - smoothstep(halfwidth - feather, halfwidth + feather, np.abs(v))
        taper = np.clip(1.0 - uu * 0.72, 0.0, 1.0)
        out = np.maximum(out, longitudinal * lateral * taper)
    return out


def dashed(theta, count, phase=0.0, duty=0.62):
    wave = 0.5 + 0.5 * np.cos(theta * count + phase)
    return smoothstep(1.0 - duty, min(1.0, 1.0 - duty + 0.18), wave)


def png_chunk(chunk_type, body):
    return (struct.pack(">I", len(body)) + chunk_type + body
            + struct.pack(">I", binascii.crc32(chunk_type + body) & 0xffffffff))


def recompress_png(path):
    """Rewrite Blender's valid PNG with maximum zlib compression.

    The contact sheet otherwise exceeds the art budget because Blender's image
    saver favours write speed over compression.  Only the IDAT compression is
    changed; scanline filters, colour type and pixel bytes remain identical.
    """
    with open(path, "rb") as handle:
        data = handle.read()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        return
    pos = 8
    ihdr = None
    idat = []
    trailing = []
    while pos < len(data):
        length = struct.unpack(">I", data[pos:pos + 4])[0]
        chunk_type = data[pos + 4:pos + 8]
        body = data[pos + 8:pos + 8 + length]
        pos += 12 + length
        if chunk_type == b"IHDR":
            ihdr = body
        elif chunk_type == b"IDAT":
            idat.append(body)
        elif chunk_type == b"IEND":
            break
        else:
            trailing.append((chunk_type, body))
    if ihdr is None or not idat:
        return
    raw = zlib.decompress(b"".join(idat))
    packed = zlib.compress(raw, 9)
    out = [b"\x89PNG\r\n\x1a\n", png_chunk(b"IHDR", ihdr)]
    out.extend(png_chunk(kind, body) for kind, body in trailing)
    out.append(png_chunk(b"IDAT", packed))
    out.append(png_chunk(b"IEND", b""))
    with open(path, "wb") as handle:
        handle.write(b"".join(out))


def write_image(path, arr):
    arr = np.clip(arr, 0.0, 1.0).astype(np.float32)
    img = bpy.data.images.new(os.path.basename(path), width=arr.shape[1], height=arr.shape[0], alpha=True)
    img.pixels.foreach_set(arr.reshape(-1))
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)
    recompress_png(path)
    print("[rearview_vfx] wrote " + os.path.basename(path), flush=True)


def save_sprite(name, arr):
    write_image(os.path.join(OUT_DIR, name + ".png"), arr)


def build_reflect_flash():
    size = CONFIG["sprite_sizes"]["reflect_flash"][0]
    x, y, r, theta = square_coords(size)
    img = blank(size, size)
    paint(img, "cyan", glow_disc(r, 0.80, 3.2) * 0.18)
    paint(img, "violet", ring(r, 0.50, 0.035) * 0.55)
    paint(img, "cyan", ring(r, 0.31, 0.018) * 0.72)
    angles = [math.tau * i / 6.0 + math.pi / 6.0 for i in range(6)]
    paint(img, "magenta", tapered_rays(x, y, angles, 0.16, 0.76, 0.055, 0.004) * 0.78)
    paint(img, "white", tapered_rays(x, y, angles[::2], 0.08, 0.52, 0.025, 0.002) * 0.72)
    hexline = polygon_ring(r, theta, 0.42, 6, 0.015, math.pi / 6.0)
    paint(img, "cyan", hexline * 0.78)
    paint(img, "white", glow_disc(r, 0.16, 1.3) * 0.95)
    paint(img, "cyan", glow_disc(r, 0.075, 0.75) * 0.95)
    return img


def build_perfect_reflect_flash():
    size = CONFIG["sprite_sizes"]["perfect_reflect_flash"][0]
    x, y, r, theta = square_coords(size)
    img = blank(size, size)
    paint(img, "violet", glow_disc(r, 0.94, 3.0) * 0.23)
    for radius, width, color, alpha in (
        (0.23, 0.016, "white", 0.92),
        (0.40, 0.022, "cyan", 0.86),
        (0.58, 0.026, "magenta", 0.74),
        (0.76, 0.031, "violet", 0.60),
    ):
        paint(img, color, ring(r, radius, width) * alpha)
    triangle_a = polygon_ring(r, theta, 0.51, 3, 0.018, -math.pi * 0.5)
    triangle_b = polygon_ring(r, theta, 0.51, 3, 0.014, math.pi * 0.5)
    paint(img, "cyan", triangle_a * 0.70)
    paint(img, "orange", triangle_b * 0.56)
    angles = [math.tau * i / 3.0 - math.pi * 0.5 for i in range(3)]
    paint(img, "white", tapered_rays(x, y, angles, 0.23, 0.88, 0.065, 0.003) * 0.78)
    small_angles = [math.tau * i / 9.0 + math.pi / 9.0 for i in range(9)]
    paint(img, "magenta", tapered_rays(x, y, small_angles, 0.40, 0.71, 0.022, 0.002) * 0.66)
    for angle in angles:
        cx, cy = math.cos(angle) * 0.76, math.sin(angle) * 0.76
        dot = np.exp(-0.5 * ((r - 0.0) / 1.0) ** 2) * 0.0
        dot = np.exp(-((x - cx) ** 2 + (y - cy) ** 2) / (2.0 * 0.035 ** 2))
        paint(img, "white", dot * 0.92)
    paint(img, "white", glow_disc(r, 0.19, 1.1) * 1.0)
    paint(img, "hot", glow_disc(r, 0.095, 0.7) * 0.98)
    return img


def build_charge_orb(stage):
    size = CONFIG["sprite_sizes"]["charge_orb_1"][0]
    x, y, r, theta = square_coords(size)
    cfg = CONFIG["charge"]
    radius = cfg["radii"][stage - 1]
    rings = cfg["ring_counts"][stage - 1]
    sparks = cfg["spark_counts"][stage - 1]
    img = blank(size, size)
    paint(img, "violet", glow_disc(r, radius * 2.15, 3.0) * (0.16 + 0.04 * stage))
    paint(img, "cyan", glow_disc(r, radius * 1.16, 1.8) * 0.58)
    paint(img, "white", glow_disc(r, radius * 0.43, 1.0) * (0.62 + 0.12 * stage))
    for index in range(rings):
        rr = radius * (1.25 + index * 0.34)
        alpha = (0.72 - index * 0.14) * (0.78 + 0.07 * stage)
        paint(img, "cyan" if index % 2 == 0 else "magenta", ring(r, rr, 0.014 + index * 0.003) * alpha)
    swirl = []
    for arm in range(2 + stage):
        base = math.tau * arm / (2 + stage) + stage * 0.23
        points = []
        for step in range(18):
            u = step / 17.0
            angle = base + u * (1.20 + 0.22 * stage)
            rad = radius * (0.20 + 1.10 * u)
            points.append((math.cos(angle) * rad, math.sin(angle) * rad))
        # Convert each small arc segment into a short tapered ray-like streak.
        for p0, p1 in zip(points[:-1], points[1:]):
            mx, my = (p0[0] + p1[0]) * 0.5, (p0[1] + p1[1]) * 0.5
            dx, dy = p1[0] - p0[0], p1[1] - p0[1]
            length = math.sqrt(dx * dx + dy * dy)
            if length < 1.0e-5:
                continue
            angle = math.atan2(dy, dx)
            lx = x - mx
            ly = y - my
            u = lx * math.cos(angle) + ly * math.sin(angle)
            v = -lx * math.sin(angle) + ly * math.cos(angle)
            seg = (1.0 - smoothstep(length * 0.45, length * 0.62, np.abs(u)))
            seg *= 1.0 - smoothstep(0.012, 0.026, np.abs(v))
            swirl.append(seg)
    if swirl:
        paint(img, "magenta" if stage == 1 else "cyan", np.maximum.reduce(swirl) * (0.30 + 0.12 * stage))
    angles = [math.tau * i / sparks + stage * 0.31 for i in range(sparks)]
    lengths = [radius * (1.58 + 0.24 * math.sin(i * 2.17 + stage)) for i in range(sparks)]
    paint(img, "orange" if stage == 3 else "magenta",
          tapered_rays(x, y, angles, radius * 1.10, radius * 1.95, 0.018 + stage * 0.004, 0.002, lengths=lengths) * (0.40 + 0.12 * stage))
    if stage == 3:
        paint(img, "white", polygon_ring(r, theta, radius * 1.66, 6, 0.012, math.pi / 6.0) * 0.62)
    return img


def dot(x, y, cx, cy, radius):
    return np.exp(-((x - cx) ** 2 + (y - cy) ** 2) / (2.0 * radius * radius))


def build_explosion(kind):
    width, height = CONFIG["sprite_sizes"]["explosion_" + kind]
    x, y = coordinates(width, height)
    # Square explosion canvases, so the independently normalized axes still
    # produce circular screen-space forms.
    r = np.sqrt(x * x + y * y)
    theta = np.arctan2(y, x)
    cfg = CONFIG["explosions"][kind]
    rng = random.Random(CONFIG["seed"] + (11 if kind == "small" else 23))
    maxr = cfg["radius"]
    img = blank(width, height)
    boundary_noise = (1.0 + 0.095 * np.sin(theta * 5.0 + 0.7)
                      + 0.055 * np.sin(theta * 11.0 - 1.4)
                      + 0.032 * np.sin(theta * 17.0 + 2.1))
    body_edge = maxr * boundary_noise
    body = (1.0 - smoothstep(body_edge - 0.09, body_edge + 0.015, r))
    body *= 0.72 + 0.28 * np.sin(theta * 7.0 + r * 9.0) ** 2
    paint(img, "magenta", body * 0.38)
    mid = 1.0 - smoothstep(maxr * 0.48, maxr * 0.78, r)
    paint(img, "orange", mid * (0.40 + 0.18 * np.sin(theta * 9.0 + 0.5) ** 2))
    paint(img, "hot", glow_disc(r, maxr * 0.38, 1.25) * 0.82)
    paint(img, "white", glow_disc(r, maxr * 0.19, 0.85) * 0.96)

    angles = []
    lengths = []
    for i in range(cfg["rays"]):
        angles.append(math.tau * i / cfg["rays"] + rng.uniform(-0.09, 0.09))
        lengths.append(maxr * rng.uniform(0.72, 1.15))
    paint(img, "magenta", tapered_rays(x, y, angles, maxr * 0.18, maxr * 1.03,
                                        maxr * 0.060, 0.002, lengths=lengths) * 0.72)
    inner_angles = [a + 0.09 for a in angles[::2]]
    inner_lengths = [l * 0.72 for l in lengths[::2]]
    paint(img, "orange", tapered_rays(x, y, inner_angles, maxr * 0.10, maxr * 0.78,
                                        maxr * 0.038, 0.002, lengths=inner_lengths) * 0.70)

    for i in range(cfg["embers"]):
        angle = rng.uniform(0.0, math.tau)
        dist = maxr * rng.uniform(0.55, 1.20)
        cx, cy = math.cos(angle) * dist, math.sin(angle) * dist
        size = maxr * rng.uniform(0.015, 0.034)
        paint(img, "orange" if i % 3 else "white", dot(x, y, cx, cy, size) * rng.uniform(0.45, 0.88))
        if i % 4 == 0:
            tail_angle = angle + math.pi
            tx, ty = math.cos(tail_angle) * size * 4.2, math.sin(tail_angle) * size * 4.2
            lx, ly = x - cx, y - cy
            ca, sa = math.cos(angle), math.sin(angle)
            u = lx * ca + ly * sa
            v = -lx * sa + ly * ca
            streak = (1.0 - smoothstep(size * 0.8, size * 1.8, np.abs(v)))
            streak *= smoothstep(-size * 0.4, size * 0.4, u) * (1.0 - smoothstep(size * 3.0, size * 5.0, u))
            paint(img, "orange", streak * 0.28)

    if cfg["ring"]:
        paint(img, "cyan", ring(r, maxr * 1.03, 0.020) * 0.76)
        paint(img, "violet", ring(r, maxr * 0.88, 0.016) * 0.48)
        crack_angles = [math.tau * i / 10.0 + 0.12 for i in range(10)]
        paint(img, "cyan", tapered_rays(x, y, crack_angles, maxr * 0.80, maxr * 1.10,
                                        0.016, 0.002, feather=0.012) * dashed(theta, 10, 0.4) * 0.46)
    else:
        paint(img, "cyan", ring(r, maxr * 0.91, 0.018) * dashed(theta, 8, 0.2, 0.45) * 0.38)
    return img


def line_mask(x, y, p0, p1, width, feather=0.012):
    x0, y0 = p0
    x1, y1 = p1
    dx, dy = x1 - x0, y1 - y0
    length2 = dx * dx + dy * dy
    t = np.clip(((x - x0) * dx + (y - y0) * dy) / max(length2, 1.0e-6), 0.0, 1.0)
    px, py = x0 + t * dx, y0 + t * dy
    dist = np.sqrt((x - px) ** 2 + (y - py) ** 2)
    return 1.0 - smoothstep(width, width + feather, dist)


def polyline_mask(x, y, points, width, closed=False):
    out = np.zeros_like(x, dtype=np.float32)
    pairs = list(zip(points[:-1], points[1:]))
    if closed:
        pairs.append((points[-1], points[0]))
    for p0, p1 in pairs:
        out = np.maximum(out, line_mask(x, y, p0, p1, width))
    return out


def polygon_mask(x, y, points):
    inside = np.zeros_like(x, dtype=bool)
    j = len(points) - 1
    for i in range(len(points)):
        xi, yi = points[i]
        xj, yj = points[j]
        crosses = ((yi > y) != (yj > y)) & (x < (xj - xi) * (y - yi) / (yj - yi + 1.0e-9) + xi)
        inside ^= crosses
        j = i
    # Soften the hard edge with distance to the polygon outline.
    edge = polyline_mask(x, y, points, 0.010, True)
    return inside.astype(np.float32) * 0.92 + edge * 0.08


def build_player_shot():
    width, height = CONFIG["sprite_sizes"]["player_shot"]
    x, y = coordinates(width, height)
    img = blank(width, height)
    # Positive y is the forward/up-screen direction after Blender writes the
    # bottom-up image buffer to PNG.
    outer = [(0.00, 0.96), (0.20, 0.43), (0.48, 0.05), (0.20, -0.10),
             (0.085, -0.84), (0.00, -0.98), (-0.085, -0.84), (-0.20, -0.10),
             (-0.48, 0.05), (-0.20, 0.43)]
    inner = [(0.00, 0.88), (0.105, 0.37), (0.22, 0.06), (0.095, -0.08),
             (0.038, -0.76), (0.00, -0.88), (-0.038, -0.76), (-0.095, -0.08),
             (-0.22, 0.06), (-0.105, 0.37)]
    body = polygon_mask(x, y, outer)
    core = polygon_mask(x, y, inner)
    # Forward-pointing luminous wake is strongest behind the bolt and fades
    # toward the nose, preserving a readable direction at gameplay scale.
    wake = np.exp(-(x / 0.34) ** 2) * np.clip((0.30 - y) / 1.25, 0.0, 1.0)
    wake *= smoothstep(-1.0, -0.72, y) * (1.0 - smoothstep(0.34, 0.58, y))
    paint(img, "violet", wake * 0.42)
    paint(img, "cyan", body * 0.72)
    paint(img, "white", core * 0.90)
    paint(img, "cyan", polyline_mask(x, y, outer, 0.028, True) * 0.86)
    paint(img, "magenta", polyline_mask(x, y, [(0.0, -0.88), (0.0, 0.68)], 0.018) * 0.38)
    for side in (-1.0, 1.0):
        fin = [(side * 0.18, 0.02), (side * 0.58, -0.20), (side * 0.20, -0.24)]
        paint(img, "magenta", polygon_mask(x, y, fin) * 0.56)
    nose = dot(x, y, 0.0, 0.76, 0.12)
    paint(img, "white", nose * 0.68)
    return img


def build_reticle():
    size = CONFIG["sprite_sizes"]["reticle"][0]
    x, y, r, theta = square_coords(size)
    img = blank(size, size)
    paint(img, "cyan", glow_disc(r, 0.92, 4.0) * 0.09)
    paint(img, "cyan", ring(r, 0.62, 0.018) * dashed(theta, 24, 0.0, 0.68) * 0.88)
    paint(img, "violet", ring(r, 0.73, 0.010) * dashed(theta, 12, math.pi / 12.0, 0.45) * 0.48)
    for angle in (0.0, math.pi * 0.5, math.pi, math.pi * 1.5):
        ca, sa = math.cos(angle), math.sin(angle)
        tick = tapered_rays(x, y, [angle], 0.47, 0.83, 0.025, 0.015, feather=0.012)
        paint(img, "white", tick * 0.76)
        node = dot(x, y, ca * 0.62, sa * 0.62, 0.026)
        paint(img, "cyan", node * 0.75)
    # Corner-like diagonal brackets make the reticle readable against the
    # tunnel's mostly circular ribs while keeping the centre open.
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            points = [(sx * 0.89, sy * 0.73), (sx * 0.89, sy * 0.89), (sx * 0.73, sy * 0.89)]
            paint(img, "cyan", polyline_mask(x, y, points, 0.018) * 0.58)
    return img


def build_lock_on():
    size = CONFIG["sprite_sizes"]["lock_on"][0]
    x, y, r, theta = square_coords(size)
    img = blank(size, size)
    paint(img, "magenta", glow_disc(r, 0.96, 4.2) * 0.11)
    paint(img, "orange", ring(r, 0.80, 0.018) * dashed(theta, 18, 0.2, 0.48) * 0.68)
    paint(img, "magenta", ring(r, 0.54, 0.015) * dashed(theta, 9, 1.1, 0.58) * 0.74)
    tri_a = polygon_ring(r, theta, 0.72, 3, 0.020, -math.pi * 0.5)
    tri_b = polygon_ring(r, theta, 0.42, 3, 0.016, math.pi * 0.5)
    paint(img, "magenta", tri_a * 0.82)
    paint(img, "orange", tri_b * 0.70)
    angles = [math.tau * i / 3.0 - math.pi * 0.5 for i in range(3)]
    for angle in angles:
        ca, sa = math.cos(angle), math.sin(angle)
        paint(img, "white", dot(x, y, ca * 0.72, sa * 0.72, 0.036) * 0.88)
        inward = tapered_rays(x, y, [angle], 0.28, 0.48, 0.040, 0.010, feather=0.010)
        paint(img, "orange", inward * 0.66)
    diamond = polygon_ring(r, theta, 0.25, 4, 0.014, 0.0)
    paint(img, "white", diamond * 0.66)
    return img


def image_array(path):
    img = bpy.data.images.load(path, check_existing=False)
    arr = np.empty(len(img.pixels), dtype=np.float32)
    img.pixels.foreach_get(arr)
    arr = arr.reshape((img.size[1], img.size[0], 4)).copy()
    bpy.data.images.remove(img)
    return arr


def resize_bilinear(arr, width, height):
    in_h, in_w = arr.shape[:2]
    xs = np.linspace(0.0, in_w - 1.0, width)
    ys = np.linspace(0.0, in_h - 1.0, height)
    x0 = np.floor(xs).astype(np.int32)
    y0 = np.floor(ys).astype(np.int32)
    x1 = np.minimum(x0 + 1, in_w - 1)
    y1 = np.minimum(y0 + 1, in_h - 1)
    wx = (xs - x0).astype(np.float32)
    wy = (ys - y0).astype(np.float32)
    top = arr[y0][:, x0] * (1.0 - wx)[None, :, None] + arr[y0][:, x1] * wx[None, :, None]
    bottom = arr[y1][:, x0] * (1.0 - wx)[None, :, None] + arr[y1][:, x1] * wx[None, :, None]
    return top * (1.0 - wy)[:, None, None] + bottom * wy[:, None, None]


def alpha_over(dst, src, xpos, ypos):
    x0, y0 = int(xpos), int(ypos)
    x1, y1 = x0 + src.shape[1], y0 + src.shape[0]
    dx0, dy0 = max(0, x0), max(0, y0)
    dx1, dy1 = min(dst.shape[1], x1), min(dst.shape[0], y1)
    if dx0 >= dx1 or dy0 >= dy1:
        return
    sx0, sy0 = dx0 - x0, dy0 - y0
    src = src[sy0:sy0 + (dy1 - dy0), sx0:sx0 + (dx1 - dx0)]
    region = dst[dy0:dy1, dx0:dx1]
    sa = src[..., 3:4]
    da = region[..., 3:4]
    outa = sa + da * (1.0 - sa)
    rgb = (src[..., :3] * sa + region[..., :3] * da * (1.0 - sa)) / np.maximum(outa, 1.0e-5)
    region[..., :3] = rgb
    region[..., 3:4] = outa


def overlay_rect(dst, x0, y0, x1, y1, color, alpha):
    x0, y0 = max(0, int(x0)), max(0, int(y0))
    x1, y1 = min(dst.shape[1], int(x1)), min(dst.shape[0], int(y1))
    if x0 >= x1 or y0 >= y1:
        return
    region = dst[y0:y1, x0:x1]
    region[..., :3] = np.array(color, dtype=np.float32) * alpha + region[..., :3] * (1.0 - alpha)


def build_contact_sheet(sprites):
    width, height = CONFIG["contact"]["size"]
    if os.path.isfile(TUNNEL_SOURCE):
        bg = resize_bilinear(image_array(TUNNEL_SOURCE), width, height)
    else:
        yy, xx = np.mgrid[0:height, 0:width].astype(np.float32)
        gradient = (yy / max(1, height - 1))[:, :, None]
        bg = np.zeros((height, width, 4), dtype=np.float32)
        bg[..., :3] = PALETTE["deep"] * (0.65 + 0.35 * gradient)
        bg[..., 3] = 1.0
    bg[..., :3] *= CONFIG["contact"]["background_dim"]
    # Gentle centre vignette keeps the additive sprites legible while leaving
    # the Neon Reef tunnel clearly visible around them.
    yy, xx = np.mgrid[0:height, 0:width].astype(np.float32)
    nx = (xx - width * 0.5) / (width * 0.5)
    ny = (yy - height * 0.5) / (height * 0.5)
    vignette = np.clip(1.0 - (nx * nx + ny * ny) * 0.20, 0.78, 1.0)
    bg[..., :3] *= vignette[..., None]
    bg[..., 3] = 1.0

    panel_color = (0.002, 0.001, 0.012)
    panel_alpha = CONFIG["contact"]["panel_alpha"]
    overlay_rect(bg, 34, 42, 1425, 340, panel_color, panel_alpha)
    overlay_rect(bg, 54, 394, 900, 772, panel_color, panel_alpha)
    overlay_rect(bg, 990, 314, 1545, 810, panel_color, panel_alpha * 0.75)

    for filename, xpos, ypos, target_width in CONFIG["contact"]["placements"]:
        key = filename[:-4]
        src = sprites[key]
        scale = target_width / float(src.shape[1])
        target_height = max(1, int(round(src.shape[0] * scale)))
        src = resize_bilinear(src, target_width, target_height)
        alpha_over(bg, src, xpos, ypos)

    # Abstract neon caption bars: deliberately glyph-like decoration rather
    # than text, matching the language-free signage rule used by the tunnel.
    for x0, width_bar, color in ((64, 210, "cyan"), (300, 235, "magenta"),
                                  (596, 132, "cyan"), (748, 166, "violet"),
                                  (940, 205, "magenta"), (1212, 178, "orange"),
                                  (1050, 290, "cyan"), (122, 96, "cyan"),
                                  (366, 140, "violet"), (632, 140, "orange")):
        overlay_rect(bg, x0, 34, x0 + width_bar, 39, PALETTE[color], 0.42)
    write_image(os.path.join(OUT_DIR, "contact_sheet.png"), bg)


def build_all():
    os.makedirs(OUT_DIR, exist_ok=True)
    sprites = {
        "reflect_flash": build_reflect_flash(),
        "perfect_reflect_flash": build_perfect_reflect_flash(),
        "charge_orb_1": build_charge_orb(1),
        "charge_orb_2": build_charge_orb(2),
        "charge_orb_3": build_charge_orb(3),
        "explosion_small": build_explosion("small"),
        "explosion_large": build_explosion("large"),
        "player_shot": build_player_shot(),
        "reticle": build_reticle(),
        "lock_on": build_lock_on(),
    }
    for name, arr in sprites.items():
        save_sprite(name, arr)
    build_contact_sheet(sprites)


if __name__ == "__main__":
    build_all()
