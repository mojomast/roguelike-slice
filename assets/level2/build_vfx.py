"""Procedural hard-surface pixel-art VFX strips for Level 2 (assets/level2/).

Pure Python stdlib (no PIL/numpy/Blender required) so it runs deterministically
in any Python 3 environment. Uses the Level 2 Hard-Surface Pixel palette
(gunmetal greys, steel highlights, hazard orange, white-hot yellow) with crisp
nearest-neighbour pixel clusters, debris squares, and rivets.

Run from the repository root:
    python3 assets/level2/build_vfx.py
"""
import math
import os
import random
import struct
import time
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
OUT_DIR = os.environ.get("LEVEL2_VFX_OUT", HERE)

SEED = 2048

# Limited hard-surface pixel palette aligned with assets/auditions/hardsurface_pixel/build.py
PALETTE = {
    "outline": (6, 9, 14),
    "steel_dark": (26, 38, 51),
    "gunmetal": (46, 61, 77),
    "steel": (87, 107, 128),
    "steel_light": (158, 184, 204),
    "enemy": (184, 31, 41),
    "enemy_hot": (255, 51, 31),
    "hazard": (255, 107, 20),
    "warm_hot": (255, 209, 61),
    "white_hot": (255, 248, 214),
    "sheet_bg": (14, 17, 22),
    "panel_bg": (18, 22, 30),
    "panel_border": (54, 70, 88),
    "cell_grid": (30, 38, 50),
}

# Authoritative strip layout matching data/art/level1_keys.tres frame counts
STRIP_SPECS = {
    "explosion_small": {
        "filename": "explosion_small_strip8.png",
        "frames": 8,
        "frame_size": (64, 64),
        "block": 2,
        "seed_salt": 101,
    },
    "explosion_large": {
        "filename": "explosion_large_strip10.png",
        "frames": 10,
        "frame_size": (128, 128),
        "block": 4,
        "seed_salt": 202,
    },
    "impact_spark": {
        "filename": "impact_spark_strip4.png",
        "frames": 4,
        "frame_size": (32, 32),
        "block": 2,
        "seed_salt": 303,
    },
    "smoke_puff": {
        "filename": "smoke_puff_strip6.png",
        "frames": 6,
        "frame_size": (64, 64),
        "block": 2,
        "seed_salt": 404,
    },
    "shockwave_ring": {
        "filename": "shockwave_ring_strip6.png",
        "frames": 6,
        "frame_size": (128, 128),
        "block": 4,
        "seed_salt": 505,
    },
    "muzzle_flash": {
        "filename": "muzzle_flash_strip3.png",
        "frames": 3,
        "frame_size": (32, 32),
        "block": 2,
        "seed_salt": 606,
    },
}

CONTACT_SPEC = {
    "filename": "vfx_contact.png",
    "size": (1440, 1020),
    "rows": (
        ("explosion_large", 1, 24, 24),
        ("explosion_small", 2, 24, 188),
        ("shockwave_ring", 1, 24, 352),
        ("smoke_puff", 2, 24, 516),
        ("impact_spark", 4, 24, 680),
        ("muzzle_flash", 4, 24, 844),
    ),
}


def rgba(color_name, alpha=255):
    r, g, b = PALETTE[color_name]
    return (r, g, b, max(0, min(255, int(round(alpha)))))


def _png_chunk(chunk_type, data):
    body = chunk_type + data
    return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body) & 0xFFFFFFFF)


def write_png(path, width, height, pixels):
    """Write an 8-bit RGBA (color type 6) non-interlaced PNG from a flat bytearray."""
    expected = width * height * 4
    if len(pixels) != expected:
        raise ValueError(f"Expected {expected} bytes for {width}x{height} RGBA, got {len(pixels)}")
    stride = width * 4
    raw = bytearray((stride + 1) * height)
    for y in range(height):
        row_off = y * (stride + 1)
        raw[row_off] = 0  # Filter type 0 (None)
        src_off = y * stride
        raw[row_off + 1 : row_off + 1 + stride] = pixels[src_off : src_off + stride]
    ihdr = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    compressed = zlib.compress(bytes(raw), level=9)
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n")
        f.write(_png_chunk(b"IHDR", ihdr))
        f.write(_png_chunk(b"IDAT", compressed))
        f.write(_png_chunk(b"IEND", b""))


class PixelCanvas:
    """Crisp integer-grid RGBA canvas with zero anti-aliasing."""

    def __init__(self, width, height):
        self.width = width
        self.height = height
        self.buf = bytearray(width * height * 4)

    def clear_corners(self, margin=1):
        """Ensure outer corner pixels stay strictly transparent."""
        for y in range(margin):
            for x in range(margin):
                self.erase_px(x, y)
                self.erase_px(self.width - 1 - x, y)
                self.erase_px(x, self.height - 1 - y)
                self.erase_px(self.width - 1 - x, self.height - 1 - y)

    def erase_px(self, x, y):
        if 0 <= x < self.width and 0 <= y < self.height:
            i = (y * self.width + x) * 4
            self.buf[i] = 0
            self.buf[i + 1] = 0
            self.buf[i + 2] = 0
            self.buf[i + 3] = 0

    def plot(self, x, y, color, additive=False):
        ix, iy = int(x), int(y)
        if not (0 <= ix < self.width and 0 <= iy < self.height):
            return
        sr, sg, sb, sa = color
        if sa <= 0:
            return
        i = (iy * self.width + ix) * 4
        dr, dg, db, da = self.buf[i], self.buf[i + 1], self.buf[i + 2], self.buf[i + 3]
        if additive and da > 0:
            a_f = sa / 255.0
            self.buf[i] = min(255, int(dr + sr * a_f))
            self.buf[i + 1] = min(255, int(dg + sg * a_f))
            self.buf[i + 2] = min(255, int(db + sb * a_f))
            self.buf[i + 3] = max(da, sa)
            return
        if sa == 255 or da == 0:
            self.buf[i] = sr
            self.buf[i + 1] = sg
            self.buf[i + 2] = sb
            self.buf[i + 3] = sa
            return
        out_a = sa + (da * (255 - sa)) // 255
        if out_a <= 0:
            return
        self.buf[i] = (sr * sa + dr * da * (255 - sa) // 255) // out_a
        self.buf[i + 1] = (sg * sa + dg * da * (255 - sa) // 255) // out_a
        self.buf[i + 2] = (sb * sa + db * da * (255 - sa) // 255) // out_a
        self.buf[i + 3] = out_a

    def rect(self, x, y, w, h, color, additive=False):
        for py in range(int(y), int(y) + int(h)):
            for px in range(int(x), int(x) + int(w)):
                self.plot(px, py, color, additive=additive)

    def circle(self, cx, cy, r, color, additive=False):
        if r <= 0.0:
            return
        r2 = r * r
        x0 = max(0, int(math.floor(cx - r)))
        x1 = min(self.width - 1, int(math.ceil(cx + r)))
        y0 = max(0, int(math.floor(cy - r)))
        y1 = min(self.height - 1, int(math.ceil(cy + r)))
        for py in range(y0, y1 + 1):
            dy = (py + 0.5) - cy
            for px in range(x0, x1 + 1):
                dx = (px + 0.5) - cx
                if dx * dx + dy * dy <= r2:
                    self.plot(px, py, color, additive=additive)

    def diamond(self, cx, cy, r, color, additive=False):
        if r <= 0.0:
            return
        x0 = max(0, int(math.floor(cx - r)))
        x1 = min(self.width - 1, int(math.ceil(cx + r)))
        y0 = max(0, int(math.floor(cy - r)))
        y1 = min(self.height - 1, int(math.ceil(cy + r)))
        for py in range(y0, y1 + 1):
            dy = abs((py + 0.5) - cy)
            for px in range(x0, x1 + 1):
                dx = abs((px + 0.5) - cx)
                if dx + dy <= r:
                    self.plot(px, py, color, additive=additive)

    def ring(self, cx, cy, r_in, r_out, color, additive=False):
        if r_out <= 0.0 or r_out <= r_in:
            return
        r_in2 = max(0.0, r_in) ** 2
        r_out2 = r_out * r_out
        x0 = max(0, int(math.floor(cx - r_out)))
        x1 = min(self.width - 1, int(math.ceil(cx + r_out)))
        y0 = max(0, int(math.floor(cy - r_out)))
        y1 = min(self.height - 1, int(math.ceil(cy + r_out)))
        for py in range(y0, y1 + 1):
            dy = (py + 0.5) - cy
            for px in range(x0, x1 + 1):
                dx = (px + 0.5) - cx
                d2 = dx * dx + dy * dy
                if r_in2 <= d2 <= r_out2:
                    self.plot(px, py, color, additive=additive)

    def line(self, x0, y0, x1, y1, color, additive=False):
        ix0, iy0 = int(round(x0)), int(round(y0))
        ix1, iy1 = int(round(x1)), int(round(y1))
        dx = abs(ix1 - ix0)
        dy = -abs(iy1 - iy0)
        sx = 1 if ix0 < ix1 else -1
        sy = 1 if iy0 < iy1 else -1
        err = dx + dy
        while True:
            self.plot(ix0, iy0, color, additive=additive)
            if ix0 == ix1 and iy0 == iy1:
                break
            e2 = 2 * err
            if e2 >= dy:
                err += dy
                ix0 += sx
            if e2 <= dx:
                err += dx
                iy0 += sy

    def debris_chunk(self, x, y, size, alpha, rivet=False):
        """Draw a hard-surface armor plate square with optional bright rivet pixel."""
        ix, iy = int(round(x)), int(round(y))
        if size <= 1:
            self.plot(ix, iy, rgba("steel", alpha))
            return
        self.rect(ix, iy, size, size, rgba("steel_dark", alpha))
        self.rect(ix, iy, size - 1, size - 1, rgba("gunmetal", alpha))
        self.plot(ix, iy, rgba("steel_light" if rivet else "steel", alpha))

    def upscale(self, scale):
        if scale == 1:
            return self
        out = PixelCanvas(self.width * scale, self.height * scale)
        src = self.buf
        dst = out.buf
        w = self.width
        out_w = out.width
        for y in range(self.height):
            for x in range(w):
                si = (y * w + x) * 4
                px = src[si : si + 4]
                if px[3] == 0:
                    continue
                for dy in range(scale):
                    row_base = ((y * scale + dy) * out_w + x * scale) * 4
                    for dx in range(scale):
                        di = row_base + dx * 4
                        dst[di : di + 4] = px
        return out

    def blit(self, other, dx, dy):
        for y in range(other.height):
            ty = dy + y
            if not (0 <= ty < self.height):
                continue
            for x in range(other.width):
                tx = dx + x
                if not (0 <= tx < self.width):
                    continue
                si = (y * other.width + x) * 4
                sa = other.buf[si + 3]
                if sa == 0:
                    continue
                self.plot(tx, ty, (other.buf[si], other.buf[si + 1], other.buf[si + 2], sa))


def assemble_strip(frames):
    fw = frames[0].width
    fh = frames[0].height
    strip = PixelCanvas(fw * len(frames), fh)
    for idx, frame in enumerate(frames):
        strip.blit(frame, idx * fw, 0)
    return strip


def _make_debris_particles(rng, count, min_speed, max_speed, min_size=1, max_size=2):
    particles = []
    for i in range(count):
        base_ang = (i / count) * math.tau + rng.uniform(-0.22, 0.22)
        speed = rng.uniform(min_speed, max_speed)
        size = rng.randint(min_size, max_size)
        rivet = (i % 2 == 0)
        particles.append((base_ang, speed, size, rivet))
    return particles


def build_explosion_small():
    spec = STRIP_SPECS["explosion_small"]
    n = spec["frames"]
    gw = spec["frame_size"][0] // spec["block"]
    gh = spec["frame_size"][1] // spec["block"]
    cx, cy = gw * 0.5, gh * 0.5
    rng = random.Random(SEED + spec["seed_salt"])
    debris = _make_debris_particles(rng, 8, 5.5, 11.5, 1, 2)
    lobes = [(i * math.tau / 6.0 + rng.uniform(-0.2, 0.2), rng.uniform(0.75, 1.05)) for i in range(6)]

    # Envelope curves across 8 frames: small start -> peak at f=2..3 -> sparse low-alpha fade
    fire_r = (3.4, 6.2, 8.8, 9.6, 8.2, 6.0, 3.6, 0.0)
    smoke_r = (0.0, 4.5, 7.6, 10.2, 10.8, 9.8, 8.2, 5.4)
    alpha_env = (255, 255, 255, 255, 235, 185, 125, 72)

    frames = []
    for f in range(n):
        t = f / (n - 1)
        c = PixelCanvas(gw, gh)
        a = alpha_env[f]

        # Chunky gunmetal smoke shell behind/around fireball
        if smoke_r[f] > 0.0:
            sr = smoke_r[f]
            for ang, scale in lobes:
                dist = sr * (0.42 + 0.34 * t) * scale
                lx = cx + math.cos(ang) * dist
                ly = cy + math.sin(ang) * dist
                lr = max(1.6, sr * (0.40 - 0.16 * t))
                if f <= 5:
                    c.circle(lx, ly, lr, rgba("steel_dark", int(a * 0.85)))
                    c.circle(lx - 0.6, ly - 0.6, max(1.0, lr - 1.1), rgba("gunmetal", a))
                else:
                    # Late frames break into sparse crisp pixel clusters
                    c.rect(lx - 1, ly - 1, 2, 2, rgba("gunmetal", int(a * 0.85)))
                    if f == 6:
                        c.plot(lx - 1, ly - 1, rgba("steel", a))

        # Expanding fireball with stepped hard-surface pixel layers
        fr = fire_r[f]
        if fr > 0.0:
            c.circle(cx, cy, fr, rgba("enemy", a))
            for ang, scale in lobes:
                lx = cx + math.cos(ang) * fr * 0.42 * scale
                ly = cy + math.sin(ang) * fr * 0.42 * scale
                c.circle(lx, ly, fr * 0.54, rgba("hazard", a))
            c.circle(cx, cy, fr * 0.72, rgba("hazard", a))
            c.diamond(cx, cy, fr * 0.62, rgba("warm_hot", a))
            if f <= 4:
                c.circle(cx, cy, max(1.2, fr * 0.36), rgba("white_hot", 255))

        # Flying hard-surface debris squares and rivets
        if f >= 1:
            for idx, (ang, spd, sz, rivet) in enumerate(debris):
                if f == n - 1 and idx % 2 == 1:
                    continue
                dist = 2.2 + spd * (t ** 0.78)
                px = cx + math.cos(ang) * dist
                py = cy + math.sin(ang) * dist
                c.debris_chunk(px - sz * 0.5, py - sz * 0.5, sz, a, rivet=rivet)
                if f <= 5:
                    # Hot ember trailing pixel
                    tx = cx + math.cos(ang) * max(1.0, dist - 1.6)
                    ty = cy + math.sin(ang) * max(1.0, dist - 1.6)
                    c.plot(tx, ty, rgba("warm_hot" if f <= 3 else "hazard", a), additive=True)

        c.clear_corners(margin=1)
        frames.append(c.upscale(spec["block"]))
    return assemble_strip(frames)


def build_explosion_large():
    spec = STRIP_SPECS["explosion_large"]
    n = spec["frames"]
    gw = spec["frame_size"][0] // spec["block"]
    gh = spec["frame_size"][1] // spec["block"]
    cx, cy = gw * 0.5, gh * 0.5
    rng = random.Random(SEED + spec["seed_salt"])
    debris = _make_debris_particles(rng, 12, 6.5, 13.0, 1, 2)
    lobes = [(i * math.tau / 8.0 + rng.uniform(-0.18, 0.18), rng.uniform(0.80, 1.08)) for i in range(8)]

    fire_r = (3.6, 6.4, 9.2, 11.4, 11.8, 10.2, 7.6, 4.6, 2.2, 0.0)
    smoke_r = (0.0, 4.8, 8.2, 10.8, 12.2, 12.6, 11.6, 9.8, 7.4, 5.0)
    alpha_env = (255, 255, 255, 255, 255, 240, 205, 155, 105, 64)

    frames = []
    for f in range(n):
        t = f / (n - 1)
        c = PixelCanvas(gw, gh)
        a = alpha_env[f]

        # Inner blast shockwave ring on early/peak frames
        if 1 <= f <= 4:
            rr = 4.5 + f * 2.6
            c.ring(cx, cy, rr - 1.2, rr, rgba("warm_hot" if f <= 2 else "hazard", int(a * 0.85)))

        # Outer layered gunmetal smoke blocks
        if smoke_r[f] > 0.0:
            sr = smoke_r[f]
            for idx, (ang, scale) in enumerate(lobes):
                dist = sr * (0.44 + 0.34 * t) * scale
                lx = cx + math.cos(ang) * dist
                ly = cy + math.sin(ang) * dist
                lr = max(1.4, sr * (0.38 - 0.16 * t))
                if f <= 6:
                    c.circle(lx, ly, lr, rgba("outline", int(a * 0.75)))
                    c.circle(lx, ly, max(1.0, lr - 0.7), rgba("steel_dark", a))
                    c.circle(lx - 0.7, ly - 0.7, max(1.0, lr - 1.4), rgba("gunmetal", a))
                    if f <= 5 and idx % 2 == 0:
                        c.plot(lx - 1, ly - 1, rgba("steel", a))
                else:
                    if f == n - 1 and idx % 2 == 1:
                        continue
                    sz = 2 if f <= 8 else 1
                    c.rect(lx - 1, ly - 1, sz, sz, rgba("gunmetal", int(a * 0.85)))
                    if f == 7:
                        c.plot(lx - 1, ly - 1, rgba("steel_light", a))

        # Core fireball
        fr = fire_r[f]
        if fr > 0.0:
            c.circle(cx, cy, fr, rgba("enemy", a))
            for ang, scale in lobes:
                lx = cx + math.cos(ang) * fr * 0.44 * scale
                ly = cy + math.sin(ang) * fr * 0.44 * scale
                c.circle(lx, ly, fr * 0.48, rgba("enemy_hot", a))
                c.circle(lx * 0.5 + cx * 0.5, ly * 0.5 + cy * 0.5, fr * 0.44, rgba("hazard", a))
            c.diamond(cx, cy, fr * 0.76, rgba("hazard", a))
            c.circle(cx, cy, fr * 0.56, rgba("warm_hot", a))
            if f <= 5:
                c.diamond(cx, cy, max(1.4, fr * 0.38), rgba("white_hot", 255))

        # Riveted armor debris squares & ember trails
        if f >= 1:
            for idx, (ang, spd, sz, rivet) in enumerate(debris):
                if f >= n - 2 and idx % 2 == 1:
                    continue
                dist = 2.6 + spd * (t ** 0.76)
                px = cx + math.cos(ang) * dist
                py = cy + math.sin(ang) * dist
                c.debris_chunk(px - sz * 0.5, py - sz * 0.5, sz, a, rivet=rivet)
                if f <= 6:
                    tx = cx + math.cos(ang) * max(1.0, dist - 1.8)
                    ty = cy + math.sin(ang) * max(1.0, dist - 1.8)
                    c.plot(tx, ty, rgba("white_hot" if f <= 3 else "hazard", a), additive=True)

        c.clear_corners(margin=1)
        frames.append(c.upscale(spec["block"]))
    return assemble_strip(frames)


def build_impact_spark():
    spec = STRIP_SPECS["impact_spark"]
    n = spec["frames"]
    gw = spec["frame_size"][0] // spec["block"]
    gh = spec["frame_size"][1] // spec["block"]
    cx, cy = gw * 0.5, gh * 0.5
    rng = random.Random(SEED + spec["seed_salt"])
    ray_angles = [i * math.tau / 8.0 + rng.uniform(-0.10, 0.10) for i in range(8)]
    alpha_env = (255, 255, 195, 84)

    frames = []
    for f in range(n):
        c = PixelCanvas(gw, gh)
        a = alpha_env[f]

        if f == 0:
            # Small crisp ignition star
            c.diamond(cx, cy, 2.6, rgba("hazard", a))
            c.diamond(cx, cy, 1.6, rgba("white_hot", 255))
        elif f == 1:
            # Peak sharp metallic spark burst
            for i, ang in enumerate(ray_angles):
                length = 6.2 if i % 2 == 0 else 4.6
                x1 = cx + math.cos(ang) * length
                y1 = cy + math.sin(ang) * length
                c.line(cx, cy, x1, y1, rgba("hazard" if i % 2 == 0 else "warm_hot", a))
                if i % 2 == 1:
                    c.plot(x1, y1, rgba("steel_light", a))
            c.diamond(cx, cy, 3.2, rgba("warm_hot", 255))
            c.circle(cx, cy, 1.8, rgba("white_hot", 255))
        elif f == 2:
            # Rays detach outward with gunmetal flecks
            for i, ang in enumerate(ray_angles):
                r0 = 2.6 if i % 2 == 0 else 2.2
                r1 = 6.4 if i % 2 == 0 else 5.2
                x0, y0 = cx + math.cos(ang) * r0, cy + math.sin(ang) * r0
                x1, y1 = cx + math.cos(ang) * r1, cy + math.sin(ang) * r1
                c.line(x0, y0, x1, y1, rgba("hazard" if i % 2 == 0 else "steel", a))
                c.plot(x1, y1, rgba("warm_hot" if i % 2 == 0 else "steel_light", a))
            c.plot(cx - 0.5, cy - 0.5, rgba("warm_hot", int(a * 0.8)))
        else:
            # Frame 3: sparse fading outer sparks & rivets
            for i, ang in enumerate(ray_angles):
                if i % 2 == 1:
                    continue
                dist = 5.8
                px = cx + math.cos(ang) * dist
                py = cy + math.sin(ang) * dist
                c.plot(px, py, rgba("hazard" if i % 4 == 0 else "steel_light", a))

        c.clear_corners(margin=1)
        frames.append(c.upscale(spec["block"]))
    return assemble_strip(frames)


def build_smoke_puff():
    spec = STRIP_SPECS["smoke_puff"]
    n = spec["frames"]
    gw = spec["frame_size"][0] // spec["block"]
    gh = spec["frame_size"][1] // spec["block"]
    cx, cy = gw * 0.5, gh * 0.5
    rng = random.Random(SEED + spec["seed_salt"])
    puffs = [
        (i * math.tau / 6.0 + rng.uniform(-0.22, 0.22), rng.uniform(0.75, 1.05), rng.uniform(0.85, 1.15))
        for i in range(6)
    ]

    # Grow -> peak at f=2 -> dissipate to sparse low-alpha wisps at f=5
    spread = (1.8, 4.2, 6.2, 7.6, 8.8, 9.6)
    lobe_r = (3.4, 4.8, 5.4, 4.2, 2.8, 1.6)
    alpha_env = (235, 245, 245, 185, 120, 68)

    frames = []
    for f in range(n):
        c = PixelCanvas(gw, gh)
        a = alpha_env[f]

        if f <= 2:
            # Core body fills center on early/peak frames
            core_r = lobe_r[f] * (0.95 if f < 2 else 0.85)
            c.circle(cx, cy, core_r + 1.0, rgba("steel_dark", a))
            c.circle(cx, cy, core_r, rgba("gunmetal", a))
            if f == 0:
                c.circle(cx, cy, 2.2, rgba("hazard", 210))
                c.plot(cx - 0.5, cy - 0.5, rgba("warm_hot", 230))
            elif f == 1:
                c.circle(cx, cy, 1.6, rgba("hazard", 150))

        for idx, (ang, d_scale, r_scale) in enumerate(puffs):
            if f == n - 1 and idx % 2 == 1:
                continue
            dist = spread[f] * d_scale
            lx = cx + math.cos(ang) * dist
            ly = cy + math.sin(ang) * dist
            lr = lobe_r[f] * r_scale
            if f <= 3:
                c.circle(lx, ly, lr, rgba("steel_dark", int(a * 0.90)))
                c.circle(lx - 0.5, ly - 0.5, max(1.0, lr - 0.9), rgba("gunmetal", a))
                c.circle(lx - 1.0, ly - 1.0, max(0.9, lr * 0.55), rgba("steel", a))
                if f <= 2 and idx % 2 == 0:
                    c.plot(lx - 1.5, ly - 1.5, rgba("steel_light", a))
            else:
                sz = 3 if f == 4 else 2
                c.rect(lx - sz * 0.5, ly - sz * 0.5, sz, sz, rgba("gunmetal", a))
                c.plot(lx - sz * 0.5, ly - sz * 0.5, rgba("steel", a))

        c.clear_corners(margin=1)
        frames.append(c.upscale(spec["block"]))
    return assemble_strip(frames)


def build_shockwave_ring():
    spec = STRIP_SPECS["shockwave_ring"]
    n = spec["frames"]
    gw = spec["frame_size"][0] // spec["block"]
    gh = spec["frame_size"][1] // spec["block"]
    cx, cy = gw * 0.5, gh * 0.5

    outer_r = (4.8, 7.6, 10.6, 12.6, 13.8, 14.4)
    thickness = (2.2, 2.8, 3.0, 2.2, 1.6, 1.1)
    alpha_env = (255, 255, 255, 200, 130, 68)

    frames = []
    for f in range(n):
        c = PixelCanvas(gw, gh)
        a = alpha_env[f]
        ro = outer_r[f]
        th = thickness[f]
        ri = max(1.0, ro - th)

        if f <= 3:
            # Solid crisp concentric ring with hard-surface metal rim & hot inner edge
            c.ring(cx, cy, ri, ro, rgba("hazard", a))
            c.ring(cx, cy, max(0.8, ri), ri + th * 0.55, rgba("warm_hot", a))
            if f <= 2:
                c.ring(cx, cy, max(0.8, ri), ri + 0.9, rgba("white_hot", 255))
            # 8 hard-surface rivet/chevron nodes around the ring
            for i in range(8):
                ang = i * math.tau / 8.0
                nx = cx + math.cos(ang) * (ro - 0.5)
                ny = cy + math.sin(ang) * (ro - 0.5)
                c.plot(nx, ny, rgba("steel_light" if i % 2 == 0 else "gunmetal", a))
        else:
            # Late frames fragment into segmented arc brackets & fading sparks
            seg_count = 8 if f == 4 else 6
            for i in range(seg_count):
                base_ang = i * math.tau / seg_count + (0.2 if f == 5 else 0.0)
                steps = 4 if f == 4 else 2
                for s in range(-steps, steps + 1):
                    ang = base_ang + s * 0.09
                    px = cx + math.cos(ang) * (ro - 0.4)
                    py = cy + math.sin(ang) * (ro - 0.4)
                    col = "warm_hot" if abs(s) <= 1 and f == 4 else ("hazard" if s % 2 == 0 else "steel")
                    c.plot(px, py, rgba(col, a))

        c.clear_corners(margin=2)
        frames.append(c.upscale(spec["block"]))
    return assemble_strip(frames)


def build_muzzle_flash():
    spec = STRIP_SPECS["muzzle_flash"]
    n = spec["frames"]
    gw = spec["frame_size"][0] // spec["block"]
    gh = spec["frame_size"][1] // spec["block"]
    cy = gh * 0.5
    alpha_env = (255, 255, 92)

    frames = []
    for f in range(n):
        c = PixelCanvas(gw, gh)
        a = alpha_env[f]

        if f == 0:
            # Small tight ignition flash pointing right (+X)
            c.rect(5, 6, 4, 4, rgba("hazard", a))
            c.rect(6, 7, 5, 2, rgba("warm_hot", a))
            c.rect(6, 7, 3, 2, rgba("white_hot", 255))
            c.plot(11, 7, rgba("hazard", a))
            c.plot(11, 8, rgba("hazard", a))
        elif f == 1:
            # Peak directional muzzle blast pointing right (+X) with side brake vents
            # Outer crimson/orange forward cone
            for dx in range(12):
                x = 2 + dx
                half_h = max(1, int(round(4.2 - dx * 0.34)))
                if dx < 2:
                    half_h = 2 + dx
                y0 = int(cy - half_h)
                c.rect(x, y0, 1, half_h * 2, rgba("enemy_hot" if dx >= 8 else "hazard", a))
            # Side muzzle-brake vent spikes (up & down)
            c.line(4, 5, 6, 2, rgba("hazard", a))
            c.line(4, 10, 6, 13, rgba("hazard", a))
            c.plot(6, 2, rgba("warm_hot", a))
            c.plot(6, 13, rgba("warm_hot", a))
            # Hot yellow inner spear
            for dx in range(9):
                x = 3 + dx
                half_h = max(1, int(round(2.6 - dx * 0.25)))
                c.rect(x, int(cy - half_h), 1, half_h * 2, rgba("warm_hot", 255))
            # White-hot core at breech/center
            c.rect(3, 6, 4, 4, rgba("white_hot", 255))
            c.rect(7, 7, 3, 2, rgba("white_hot", 255))
            # Flying muzzle sparks ahead (+X)
            c.plot(14, 7, rgba("warm_hot", 255))
            c.plot(13, 5, rgba("steel_light", 220))
            c.plot(13, 10, rgba("steel_light", 220))
        else:
            # Frame 2: dissipating low-alpha muzzle smoke & forward spark flecks
            c.rect(5, 6, 4, 4, rgba("gunmetal", a))
            c.rect(6, 7, 3, 2, rgba("hazard", a))
            c.plot(10, 7, rgba("warm_hot", a))
            c.plot(11, 8, rgba("hazard", a))
            c.plot(13, 6, rgba("steel_light", a))
            c.plot(12, 10, rgba("steel", a))

        c.clear_corners(margin=1)
        frames.append(c.upscale(spec["block"]))
    return assemble_strip(frames)


def build_contact_sheet(strips):
    cw, ch = CONTACT_SPEC["size"]
    canvas = PixelCanvas(cw, ch)
    bg = rgba("sheet_bg", 255)
    canvas.rect(0, 0, cw, ch, bg)

    # Subtle dark scanlines matching assets/level2/build.py
    scan = (10, 12, 16, 255)
    for y in range(0, ch, 16):
        canvas.rect(0, y, cw, 1, scan)

    panel_bg = rgba("panel_bg", 255)
    border = rgba("panel_border", 255)
    grid = rgba("cell_grid", 255)

    for key, zoom, px, py in CONTACT_SPEC["rows"]:
        strip = strips[key]
        spec = STRIP_SPECS[key]
        enlarged = strip.upscale(zoom)
        pad = 12
        pw = enlarged.width + pad * 2
        ph = enlarged.height + pad * 2

        canvas.rect(px, py, pw, ph, panel_bg)
        # 1px panel border
        canvas.rect(px, py, pw, 1, border)
        canvas.rect(px, py + ph - 1, pw, 1, border)
        canvas.rect(px, py, 1, ph, border)
        canvas.rect(px + pw - 1, py, 1, ph, border)

        # Vertical frame dividers inside panel
        cell_w = spec["frame_size"][0] * zoom
        for i in range(1, spec["frames"]):
            gx = px + pad + i * cell_w
            canvas.rect(gx, py + 4, 1, ph - 8, grid)

        canvas.blit(enlarged, px + pad, py + pad)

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
    t0 = time.monotonic()
    os.makedirs(OUT_DIR, exist_ok=True)
    strips = {}
    for key, builder in BUILDERS.items():
        strip = builder()
        strips[key] = strip
        out_path = os.path.join(OUT_DIR, STRIP_SPECS[key]["filename"])
        write_png(out_path, strip.width, strip.height, strip.buf)
        print(f"level2 vfx wrote {STRIP_SPECS[key]['filename']} ({strip.width}x{strip.height})", flush=True)

    contact = build_contact_sheet(strips)
    contact_path = os.path.join(OUT_DIR, CONTACT_SPEC["filename"])
    write_png(contact_path, contact.width, contact.height, contact.buf)
    print(f"level2 vfx wrote {CONTACT_SPEC['filename']} ({contact.width}x{contact.height})", flush=True)
    print(f"level2 vfx complete in {time.monotonic() - t0:.2f}s", flush=True)


if __name__ == "__main__":
    main()
