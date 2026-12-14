"""Deterministic hard-surface pixel misc art for Level 2 (ART-L2MISC).

Pure Python stdlib renderer: no PIL, numpy, Blender, network, or external assets.
Rebuild from the repository root with:
    python3 assets/level2/extras/build_misc.py

Set LEVEL2_MISC_OUT to redirect the five art strips and contact sheet.
"""
import math
import os
import random
import struct
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
OUT_DIR = os.environ.get("LEVEL2_MISC_OUT", HERE)
SEED = 21207

CORE_FRAME = (53, 53)
CORE_FRAMES = 6
CORE_STRIP = (CORE_FRAME[0] * CORE_FRAMES, CORE_FRAME[1])
HIT_FLASH_SIZE = (64, 64)
CAPSULE_FRAME = (48, 32)
CAPSULE_FRAMES = 2
CAPSULE_STRIP = (CAPSULE_FRAME[0] * CAPSULE_FRAMES, CAPSULE_FRAME[1])
NEEDLE_SIZE = (32, 8)
CONTACT_SIZE = (1400, 800)

# Same limited hard-surface language as the Level 2 enemies and VFX: gunmetal,
# blue steel, hazard amber, white-hot yellow, dark outlines, and small rivets.
PALETTE = {
    "outline": (5, 8, 13),
    "steel_dark": (24, 36, 49),
    "gunmetal": (43, 58, 74),
    "steel": (82, 103, 124),
    "steel_light": (151, 178, 199),
    "rivet": (202, 219, 229),
    "enemy": (169, 31, 43),
    "hazard": (255, 107, 20),
    "amber": (255, 157, 28),
    "warm_hot": (255, 211, 61),
    "white_hot": (255, 250, 218),
    "cyan": (35, 218, 244),
    "cyan_hot": (157, 250, 255),
    "cyan_dark": (12, 91, 119),
    "sheet_bg": (12, 15, 20),
    "panel_bg": (17, 22, 30),
    "panel_edge": (55, 72, 91),
    "panel_grid": (29, 38, 51),
}

# The loop is a pulse, not a rotation: frame 3 peaks and frame 5 nearly matches
# frame 0 while remaining visibly distinct under byte comparison.
PULSE = (0.45, 0.65, 0.90, 1.00, 0.75, 0.46)


def clamp8(value):
    return max(0, min(255, int(round(value))))


def shade(color, factor):
    return tuple(clamp8(channel * factor) for channel in color)


def rgba(name, alpha=255, factor=1.0):
    r, g, b = shade(PALETTE[name], factor)
    return (r, g, b, clamp8(alpha))


def _chunk(chunk_type, data):
    body = chunk_type + data
    return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body) & 0xFFFFFFFF)


def write_png(path, width, height, pixels):
    """Write deterministic 8-bit non-interlaced RGBA PNG bytes."""
    expected = width * height * 4
    if len(pixels) != expected:
        raise ValueError("expected %d RGBA bytes, got %d" % (expected, len(pixels)))
    stride = width * 4
    raw = bytearray((stride + 1) * height)
    for y in range(height):
        row = y * (stride + 1)
        src = y * stride
        raw[row] = 0
        raw[row + 1:row + 1 + stride] = pixels[src:src + stride]
    ihdr = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as handle:
        handle.write(b"\x89PNG\r\n\x1a\n")
        handle.write(_chunk(b"IHDR", ihdr))
        handle.write(_chunk(b"IDAT", zlib.compress(bytes(raw), level=9)))
        handle.write(_chunk(b"IEND", b""))


class PixelCanvas:
    """Integer-grid RGBA canvas. Shapes are hard-edged; nothing is anti-aliased."""

    def __init__(self, width, height):
        self.width = int(width)
        self.height = int(height)
        self.buf = bytearray(self.width * self.height * 4)

    def fill(self, color):
        r, g, b, a = color
        px = bytes((r, g, b, a))
        self.buf[:] = px * (self.width * self.height)

    def plot(self, x, y, color, additive=False):
        ix, iy = int(x), int(y)
        if ix < 0 or iy < 0 or ix >= self.width or iy >= self.height:
            return
        sr, sg, sb, sa = color
        if sa <= 0:
            return
        idx = (iy * self.width + ix) * 4
        dr, dg, db, da = self.buf[idx], self.buf[idx + 1], self.buf[idx + 2], self.buf[idx + 3]
        if additive and da:
            af = sa / 255.0
            self.buf[idx] = min(255, int(dr + sr * af))
            self.buf[idx + 1] = min(255, int(dg + sg * af))
            self.buf[idx + 2] = min(255, int(db + sb * af))
            self.buf[idx + 3] = max(da, sa)
            return
        if sa == 255 or da == 0:
            self.buf[idx:idx + 4] = bytes((sr, sg, sb, sa))
            return
        out_a = sa + (da * (255 - sa)) // 255
        if out_a <= 0:
            return
        keep = da * (255 - sa) // 255
        self.buf[idx] = min(255, (sr * sa + dr * keep) // out_a)
        self.buf[idx + 1] = min(255, (sg * sa + dg * keep) // out_a)
        self.buf[idx + 2] = min(255, (sb * sa + db * keep) // out_a)
        self.buf[idx + 3] = out_a

    def rect(self, x, y, w, h, color, additive=False):
        x0 = max(0, int(math.floor(x)))
        y0 = max(0, int(math.floor(y)))
        x1 = min(self.width, int(math.ceil(x + w)))
        y1 = min(self.height, int(math.ceil(y + h)))
        for py in range(y0, y1):
            for px in range(x0, x1):
                self.plot(px, py, color, additive=additive)

    def polygon(self, points, color, additive=False):
        if len(points) < 3:
            return
        min_y = max(0, int(math.floor(min(p[1] for p in points))))
        max_y = min(self.height - 1, int(math.ceil(max(p[1] for p in points))))
        for py in range(min_y, max_y + 1):
            scan_y = py + 0.5
            crossings = []
            for idx, p1 in enumerate(points):
                p2 = points[(idx + 1) % len(points)]
                y1, y2 = p1[1], p2[1]
                if y1 == y2:
                    continue
                if (y1 <= scan_y < y2) or (y2 <= scan_y < y1):
                    t = (scan_y - y1) / (y2 - y1)
                    crossings.append(p1[0] + t * (p2[0] - p1[0]))
            crossings.sort()
            for pair in range(0, len(crossings) - 1, 2):
                x0 = max(0, int(math.ceil(crossings[pair] - 0.5)))
                x1 = min(self.width - 1, int(math.floor(crossings[pair + 1] - 0.5)))
                for px in range(x0, x1 + 1):
                    self.plot(px, py, color, additive=additive)

    def ellipse(self, cx, cy, rx, ry, color, additive=False):
        if rx <= 0 or ry <= 0:
            return
        x0 = max(0, int(math.floor(cx - rx)))
        x1 = min(self.width - 1, int(math.ceil(cx + rx)))
        y0 = max(0, int(math.floor(cy - ry)))
        y1 = min(self.height - 1, int(math.ceil(cy + ry)))
        for py in range(y0, y1 + 1):
            dy = ((py + 0.5) - cy) / ry
            for px in range(x0, x1 + 1):
                dx = ((px + 0.5) - cx) / rx
                if dx * dx + dy * dy <= 1.0:
                    self.plot(px, py, color, additive=additive)

    def circle(self, cx, cy, radius, color, additive=False):
        self.ellipse(cx, cy, radius, radius, color, additive=additive)

    def ellipse_ring(self, cx, cy, rx_in, ry_in, rx_out, ry_out, color, additive=False):
        x0 = max(0, int(math.floor(cx - rx_out)))
        x1 = min(self.width - 1, int(math.ceil(cx + rx_out)))
        y0 = max(0, int(math.floor(cy - ry_out)))
        y1 = min(self.height - 1, int(math.ceil(cy + ry_out)))
        for py in range(y0, y1 + 1):
            for px in range(x0, x1 + 1):
                dxo = ((px + 0.5) - cx) / rx_out
                dyo = ((py + 0.5) - cy) / ry_out
                dxi = ((px + 0.5) - cx) / max(0.1, rx_in)
                dyi = ((py + 0.5) - cy) / max(0.1, ry_in)
                outer = dxo * dxo + dyo * dyo <= 1.0
                inner = dxi * dxi + dyi * dyi < 1.0
                if outer and not inner:
                    self.plot(px, py, color, additive=additive)

    def line(self, x0, y0, x1, y1, color, thickness=1, additive=False):
        min_x = max(0, int(math.floor(min(x0, x1) - thickness)))
        max_x = min(self.width - 1, int(math.ceil(max(x0, x1) + thickness)))
        min_y = max(0, int(math.floor(min(y0, y1) - thickness)))
        max_y = min(self.height - 1, int(math.ceil(max(y0, y1) + thickness)))
        dx = x1 - x0
        dy = y1 - y0
        length2 = dx * dx + dy * dy
        radius = max(0.5, thickness * 0.5)
        for py in range(min_y, max_y + 1):
            for px in range(min_x, max_x + 1):
                qx, qy = px + 0.5, py + 0.5
                if length2 == 0:
                    dist = math.hypot(qx - x0, qy - y0)
                else:
                    t = max(0.0, min(1.0, ((qx - x0) * dx + (qy - y0) * dy) / length2))
                    dist = math.hypot(qx - (x0 + t * dx), qy - (y0 + t * dy))
                if dist <= radius:
                    self.plot(px, py, color, additive=additive)

    def diamond(self, cx, cy, radius, color, additive=False):
        x0 = max(0, int(math.floor(cx - radius)))
        x1 = min(self.width - 1, int(math.ceil(cx + radius)))
        y0 = max(0, int(math.floor(cy - radius)))
        y1 = min(self.height - 1, int(math.ceil(cy + radius)))
        for py in range(y0, y1 + 1):
            dy = abs((py + 0.5) - cy)
            for px in range(x0, x1 + 1):
                dx = abs((px + 0.5) - cx)
                if dx + dy <= radius:
                    self.plot(px, py, color, additive=additive)

    def blit(self, other, dx, dy):
        for sy in range(other.height):
            ty = int(dy) + sy
            if ty < 0 or ty >= self.height:
                continue
            for sx in range(other.width):
                tx = int(dx) + sx
                if tx < 0 or tx >= self.width:
                    continue
                si = (sy * other.width + sx) * 4
                alpha = other.buf[si + 3]
                if alpha:
                    self.plot(tx, ty, (other.buf[si], other.buf[si + 1], other.buf[si + 2], alpha))

    def upscale(self, scale):
        out = PixelCanvas(self.width * scale, self.height * scale)
        for y in range(self.height):
            for x in range(self.width):
                si = (y * self.width + x) * 4
                if self.buf[si + 3] == 0:
                    continue
                px = self.buf[si:si + 4]
                for oy in range(scale):
                    for ox in range(scale):
                        di = ((y * scale + oy) * out.width + x * scale + ox) * 4
                        out.buf[di:di + 4] = px
        return out


def octagon_points(cx, cy, rx, ry, cut):
    return [
        (cx - rx + cut, cy - ry), (cx + rx - cut, cy - ry),
        (cx + rx, cy - ry + cut), (cx + rx, cy + ry - cut),
        (cx + rx - cut, cy + ry), (cx - rx + cut, cy + ry),
        (cx - rx, cy + ry - cut), (cx - rx, cy - ry + cut),
    ]


def draw_rivet(canvas, x, y, bright=True):
    color = "rivet" if bright else "steel_light"
    canvas.rect(x, y, 2, 2, rgba("outline"))
    canvas.plot(x, y, rgba(color))
    canvas.plot(x + 1, y, rgba("steel"))


def draw_shell(canvas, seed_salt, pulse):
    cx = cy = 26.5
    canvas.polygon(octagon_points(cx, cy, 24.0, 24.0, 7.0), rgba("outline"))
    canvas.polygon(octagon_points(cx, cy, 22.5, 22.5, 6.5), rgba("steel_dark"))
    canvas.polygon(octagon_points(cx, cy, 21.0, 21.0, 6.0), rgba("gunmetal"))

    # Faceted armor quadrants, deliberately blocky and asymmetrical like bolted plate.
    canvas.polygon([(cx - 20, cy - 9), (cx - 8, cy - 20), (cx - 3, cy - 14), (cx - 12, cy - 5)], rgba("steel", factor=0.82))
    canvas.polygon([(cx + 4, cy - 15), (cx + 11, cy - 19), (cx + 20, cy - 8), (cx + 13, cy - 4)], rgba("steel", factor=0.68))
    canvas.polygon([(cx - 20, cy + 8), (cx - 10, cy + 5), (cx - 4, cy + 15), (cx - 12, cy + 20)], rgba("steel_dark", factor=1.18))
    canvas.polygon([(cx + 5, cy + 15), (cx + 13, cy + 5), (cx + 20, cy + 8), (cx + 12, cy + 20)], rgba("gunmetal", factor=1.22))

    # Plate seams and amber hazard ticks.
    canvas.line(cx - 16, cy - 16, cx - 5, cy - 7, rgba("outline"), thickness=2)
    canvas.line(cx + 16, cy - 16, cx + 6, cy - 7, rgba("outline"), thickness=2)
    canvas.line(cx - 16, cy + 16, cx - 5, cy + 7, rgba("outline"), thickness=2)
    canvas.line(cx + 16, cy + 16, cx + 6, cy + 7, rgba("outline"), thickness=2)
    for x, y, horizontal in ((15, 7, True), (34, 7, True), (15, 44, True), (34, 44, True)):
        if horizontal:
            canvas.rect(x, y, 5, 2, rgba("hazard", alpha=int(170 + 55 * pulse)))
            canvas.plot(x + 1, y, rgba("warm_hot", alpha=int(120 + 90 * pulse)))

    # Fixed rivet pattern with a few deterministic chipped highlight pixels.
    for x, y in ((25, 4), (39, 10), (47, 25), (40, 41), (25, 47), (10, 41), (4, 25), (10, 10)):
        draw_rivet(canvas, x, y)
    rng = random.Random(SEED + seed_salt)
    for _ in range(9):
        angle = rng.uniform(0.0, math.tau)
        radius = rng.uniform(17.0, 21.0)
        x = int(round(cx + math.cos(angle) * radius))
        y = int(round(cy + math.sin(angle) * radius))
        canvas.plot(x, y, rgba("steel_light", alpha=130))
        if rng.random() < 0.45:
            canvas.plot(x + 1, y, rgba("outline", alpha=130))


def build_gatekeeper_core_frame(frame_index):
    pulse = PULSE[frame_index]
    canvas = PixelCanvas(*CORE_FRAME)
    cx = cy = 26.5
    draw_shell(canvas, 310, pulse)

    # Deep vertical lock cavity and amber containment glow.
    canvas.ellipse(cx, cy, 15.0, 20.0, rgba("outline"))
    canvas.ellipse(cx, cy, 13.4, 18.6, rgba("cyan_dark", factor=0.55 + 0.35 * pulse))
    canvas.ellipse(cx, cy, 11.5 + pulse, 16.5 + pulse, rgba("hazard", alpha=int(52 + 95 * pulse)), additive=True)

    # Four armored iris leaves close from the sides over the vertical cavity.
    aperture = 5.4 + 5.8 * pulse
    leaf_col = rgba("steel_dark", factor=1.05)
    edge_col = rgba("steel_light", alpha=210)
    left_inner = cx - aperture
    right_inner = cx + aperture
    canvas.polygon([(cx - 15, cy - 18), (left_inner, cy - 10), (left_inner, cy - 2), (cx - 15, cy + 1)], leaf_col)
    canvas.polygon([(cx - 15, cy + 18), (left_inner, cy + 10), (left_inner, cy + 2), (cx - 15, cy - 1)], rgba("gunmetal"))
    canvas.polygon([(cx + 15, cy - 18), (right_inner, cy - 10), (right_inner, cy - 2), (cx + 15, cy + 1)], rgba("gunmetal"))
    canvas.polygon([(cx + 15, cy + 18), (right_inner, cy + 10), (right_inner, cy + 2), (cx + 15, cy - 1)], leaf_col)
    canvas.line(left_inner, cy - 10, left_inner, cy + 10, edge_col, thickness=1)
    canvas.line(right_inner, cy - 10, right_inner, cy + 10, edge_col, thickness=1)

    # Amber gate clamps and tiny rivets make the mechanism readable at 53 px.
    for side in (-1, 1):
        y0 = cy + side * 15
        canvas.rect(cx - 8, y0 - 1, 16, 3, rgba("outline"))
        canvas.rect(cx - 6, y0, 12, 1, rgba("hazard", alpha=int(165 + 70 * pulse)))
        draw_rivet(canvas, int(cx - 13), int(y0 - 2), bright=False)
        draw_rivet(canvas, int(cx + 11), int(y0 - 2), bright=False)

    # The cyan/amber power core sits above the metal leaves.
    core_rx = 3.0 + 2.0 * pulse
    core_ry = 11.0 + 5.0 * pulse
    canvas.ellipse(cx, cy, core_rx + 2.2, core_ry + 2.0, rgba("hazard", alpha=int(80 + 90 * pulse)), additive=True)
    canvas.ellipse(cx, cy, core_rx + 0.9, core_ry + 0.8, rgba("cyan", alpha=int(150 + 90 * pulse)))
    canvas.ellipse(cx, cy, max(1.6, core_rx - 1.0), core_ry - 1.5, rgba("cyan_hot", alpha=int(170 + 75 * pulse)))
    canvas.ellipse(cx, cy, 1.3 + 0.5 * pulse, core_ry - 4.0, rgba("white_hot", alpha=int(185 + 70 * pulse)))
    canvas.rect(cx - 1, cy - core_ry - 4, 2, 3, rgba("cyan_hot", alpha=int(80 + 120 * pulse)), additive=True)
    canvas.rect(cx - 1, cy + core_ry + 1, 2, 3, rgba("cyan_hot", alpha=int(80 + 120 * pulse)), additive=True)
    return canvas


def build_dreadnought_core_frame(frame_index):
    pulse = PULSE[frame_index]
    canvas = PixelCanvas(*CORE_FRAME)
    cx = cy = 26.5
    draw_shell(canvas, 811, pulse)

    # Round reactor well, more circular and heavy than the Gatekeeper lock.
    canvas.circle(cx, cy, 18.0, rgba("outline"))
    canvas.circle(cx, cy, 16.4, rgba("steel_dark"))
    canvas.circle(cx, cy, 14.7, rgba("gunmetal", factor=0.72))
    canvas.ellipse_ring(cx, cy, 11.0, 11.0, 14.0, 14.0, rgba("steel", factor=0.82))

    # Oscillating vent/iris spokes. Frame 5 is nearly aligned with frame 0 for looping.
    vent_rot = (0.0, 7.0, 13.0, 18.0, 10.0, 0.5)[frame_index]
    for idx in range(8):
        ang = math.radians(idx * 45.0 + vent_rot)
        ux, uy = math.cos(ang), math.sin(ang)
        x0, y0 = cx + ux * 9.4, cy + uy * 9.4
        x1, y1 = cx + ux * 16.2, cy + uy * 16.2
        canvas.line(x0, y0, x1, y1, rgba("outline"), thickness=4)
        canvas.line(x0, y0, x1, y1, rgba("steel_light" if idx % 2 else "steel", alpha=205), thickness=2)
        # Amber vent glint on alternating heavy blades.
        if idx % 2 == 0:
            gx, gy = cx + ux * 13.4, cy + uy * 13.4
            canvas.plot(int(gx), int(gy), rgba("hazard", alpha=int(130 + 100 * pulse)))

    # Segment seams at the cardinal armor plates.
    for ang in (45, 135, 225, 315):
        rad = math.radians(ang)
        x0, y0 = cx + math.cos(rad) * 14.5, cy + math.sin(rad) * 14.5
        x1, y1 = cx + math.cos(rad) * 18.0, cy + math.sin(rad) * 18.0
        canvas.line(x0, y0, x1, y1, rgba("outline"), thickness=2)

    # Reactor glow: cyan containment ring around an amber-white furnace core.
    canvas.circle(cx, cy, 11.0 + pulse, rgba("cyan_dark", alpha=int(115 + 85 * pulse)))
    canvas.ellipse_ring(cx, cy, 8.0 + pulse, 8.0 + pulse, 10.7 + pulse, 10.7 + pulse, rgba("cyan", alpha=int(120 + 105 * pulse)))
    canvas.circle(cx, cy, 7.2 + 2.2 * pulse, rgba("hazard", alpha=int(105 + 90 * pulse)), additive=True)
    canvas.circle(cx, cy, 5.0 + 1.8 * pulse, rgba("amber", alpha=int(190 + 55 * pulse)))
    canvas.circle(cx, cy, 2.8 + 1.1 * pulse, rgba("warm_hot", alpha=int(210 + 45 * pulse)))
    canvas.circle(cx - 0.5, cy - 0.5, 1.4 + 0.5 * pulse, rgba("white_hot", alpha=int(225 + 30 * pulse)))

    # Heavy square retaining bolts on the inner reactor ring.
    for ang in (0, 90, 180, 270):
        rad = math.radians(ang + vent_rot * 0.35)
        x = int(round(cx + math.cos(rad) * 13.0))
        y = int(round(cy + math.sin(rad) * 13.0))
        canvas.rect(x - 1, y - 1, 3, 3, rgba("outline"))
        canvas.plot(x, y, rgba("rivet"))
    return canvas


def assemble_strip(frames):
    fw, fh = frames[0].width, frames[0].height
    strip = PixelCanvas(fw * len(frames), fh)
    for index, frame in enumerate(frames):
        strip.blit(frame, index * fw, 0)
    return strip


def ray_polygon(canvas, cx, cy, angle_deg, length, width, color):
    ang = math.radians(angle_deg)
    ux, uy = math.cos(ang), math.sin(ang)
    px, py = -uy, ux
    base = 3.0
    points = [
        (cx + ux * base + px * width, cy + uy * base + py * width),
        (cx + ux * length, cy + uy * length),
        (cx + ux * base - px * width, cy + uy * base - py * width),
    ]
    canvas.polygon(points, color)


def build_hit_flash():
    canvas = PixelCanvas(*HIT_FLASH_SIZE)
    cx = cy = 32.0

    # Broad amber impact spikes, then narrower hot inner spikes.
    for ang in (0, 90, 180, 270):
        ray_polygon(canvas, cx, cy, ang, 29.0, 4.0, rgba("outline"))
        ray_polygon(canvas, cx, cy, ang, 27.0, 3.0, rgba("hazard"))
        ray_polygon(canvas, cx, cy, ang, 21.0, 1.5, rgba("warm_hot"))
    for ang in (45, 135, 225, 315):
        ray_polygon(canvas, cx, cy, ang, 24.0, 3.5, rgba("outline"))
        ray_polygon(canvas, cx, cy, ang, 22.0, 2.4, rgba("amber"))
        ray_polygon(canvas, cx, cy, ang, 16.0, 1.2, rgba("white_hot"))

    # Hard metal fragments thrown off the impact, in chunky 2 px clusters.
    fragments = (
        (8, 14, 2), (50, 10, 2), (13, 49, 2), (52, 51, 2),
        (7, 33, 1), (56, 31, 1), (31, 7, 1), (33, 56, 1),
        (17, 10, 1), (47, 18, 1), (16, 55, 1), (55, 45, 1),
    )
    for x, y, size in fragments:
        canvas.rect(x, y, size + 1, size + 1, rgba("outline", alpha=210))
        canvas.rect(x, y, size, size, rgba("steel_light", alpha=230))
        canvas.plot(x, y, rgba("rivet"))

    canvas.diamond(cx, cy, 12.0, rgba("hazard", alpha=225), additive=True)
    canvas.diamond(cx, cy, 8.5, rgba("amber"))
    canvas.circle(cx, cy, 6.0, rgba("warm_hot"))
    canvas.circle(cx - 0.5, cy - 0.5, 3.7, rgba("white_hot"))
    canvas.rect(cx - 1, cy - 15, 2, 30, rgba("white_hot", alpha=150), additive=True)
    canvas.rect(cx - 15, cy - 1, 30, 2, rgba("white_hot", alpha=150), additive=True)
    return canvas


def rounded_rect(canvas, x, y, w, h, radius, color):
    # Radius is integer-pixel crude by design; overlaps keep the silhouette crisp.
    canvas.rect(x + radius, y, w - 2 * radius, h, color)
    canvas.rect(x, y + radius, w, h - 2 * radius, color)
    for cx, cy in ((x + radius, y + radius), (x + w - radius - 1, y + radius),
                   (x + radius, y + h - radius - 1), (x + w - radius - 1, y + h - radius - 1)):
        canvas.circle(cx + 0.5, cy + 0.5, radius, color)


def build_capsule_frame(frame_index):
    canvas = PixelCanvas(*CAPSULE_FRAME)
    bright = 1.0 if frame_index == 0 else 0.58
    cx, cy = 24.0, 16.0

    # Outer pickup glow and a squat unmistakable pill silhouette.
    canvas.ellipse(cx, cy, 22.0, 14.0, rgba("cyan", alpha=int((60 if frame_index == 0 else 28) * bright)), additive=True)
    rounded_rect(canvas, 3, 5, 42, 22, 8, rgba("outline"))
    rounded_rect(canvas, 4, 6, 40, 20, 7, rgba("steel_dark"))
    rounded_rect(canvas, 5, 7, 38, 18, 6, rgba("gunmetal"))

    # Armored end caps with hazard chevrons and rivets.
    canvas.rect(5, 8, 10, 16, rgba("steel_dark", factor=1.18))
    canvas.rect(33, 8, 10, 16, rgba("steel_dark", factor=1.18))
    canvas.rect(6, 8, 3, 16, rgba("steel", factor=0.82))
    canvas.rect(39, 8, 3, 16, rgba("steel", factor=0.82))
    for yy in (9, 13, 17, 21):
        canvas.line(8, yy + 3, 13, yy, rgba("hazard", alpha=int(145 + 65 * bright)), thickness=1)
        canvas.line(35, yy, 40, yy + 3, rgba("hazard", alpha=int(145 + 65 * bright)), thickness=1)
    for x, y in ((7, 7), (38, 7), (7, 23), (38, 23)):
        draw_rivet(canvas, x, y)

    # Recessed power-cell window in the middle: bright cyan in frame 0, amber blink in frame 1.
    rounded_rect(canvas, 15, 8, 18, 16, 4, rgba("outline"))
    rounded_rect(canvas, 16, 9, 16, 14, 3, rgba("cyan_dark" if frame_index == 0 else "steel_dark"))
    cell_color = "cyan" if frame_index == 0 else "amber"
    hot_color = "cyan_hot" if frame_index == 0 else "warm_hot"
    canvas.polygon([(24, 10), (30, 13), (30, 19), (24, 22), (18, 19), (18, 13)], rgba(cell_color, alpha=int(180 + 60 * bright)))
    canvas.polygon([(24, 12), (28, 14), (28, 18), (24, 20), (20, 18), (20, 14)], rgba(hot_color, alpha=int(185 + 55 * bright)))
    canvas.rect(23, 13, 2, 6, rgba("white_hot", alpha=int(170 + 70 * bright)))
    canvas.rect(21, 15, 6, 2, rgba("white_hot", alpha=int(125 + 70 * bright)))

    # Small pickup sparkle; absent in the dim blink frame except for one residual pixel.
    if frame_index == 0:
        canvas.rect(35, 4, 2, 6, rgba("cyan_hot", alpha=180), additive=True)
        canvas.rect(33, 6, 6, 2, rgba("cyan_hot", alpha=180), additive=True)
        canvas.plot(36, 5, rgba("white_hot"))
    else:
        canvas.plot(36, 6, rgba("warm_hot", alpha=150))
    return canvas


def build_needle():
    canvas = PixelCanvas(*NEEDLE_SIZE)
    # Tiny sprites need explicit rows rather than geometric scan conversion. This
    # stepped silhouette is a continuous armoured needle: narrow tail fins on the
    # left, a hot white point on the right, and no detached glow pixels.
    rows = {
        1: ((6, 9, "steel_dark"),),
        2: ((5, 23, "outline"),),
        3: ((2, 28, "outline"),),
        4: ((2, 30, "outline"),),
        5: ((5, 23, "outline"),),
        6: ((6, 9, "steel_dark"),),
    }
    for y, spans in rows.items():
        for x0, x1, color in spans:
            canvas.rect(x0, y, x1 - x0 + 1, 1, rgba(color))

    # Amber enamel upper/lower edges and the hot tracer core.
    canvas.rect(8, 2, 15, 1, rgba("hazard"))
    canvas.rect(8, 5, 15, 1, rgba("hazard"))
    canvas.rect(7, 3, 11, 2, rgba("amber"))
    canvas.rect(15, 3, 8, 2, rgba("warm_hot"))
    canvas.rect(22, 3, 5, 2, rgba("white_hot"))
    canvas.rect(26, 4, 3, 1, rgba("white_hot"))
    canvas.plot(29, 4, rgba("warm_hot"))

    # Gunmetal tail and bright rivet-like exhaust pixels clarify the left end.
    canvas.rect(3, 3, 4, 2, rgba("gunmetal"))
    canvas.plot(4, 3, rgba("steel_light"))
    canvas.plot(6, 2, rgba("steel_light"))
    canvas.plot(6, 6, rgba("steel_light"))
    canvas.plot(9, 3, rgba("white_hot"))
    canvas.plot(12, 4, rgba("warm_hot"))
    return canvas


def panel(canvas, x, y, w, h):
    canvas.rect(x, y, w, h, rgba("panel_edge"))
    canvas.rect(x + 1, y + 1, w - 2, h - 2, rgba("panel_bg"))
    # Subtle horizontal machining lines on the panel.
    for yy in range(y + 7, y + h - 3, 8):
        canvas.rect(x + 3, yy, w - 6, 1, rgba("panel_grid", alpha=150))


def paste_frame_cell(sheet, frame, x, y, scale=4):
    up = frame.upscale(scale)
    # A darker inset cell and one-pixel frame separator make every strip frame distinct.
    sheet.rect(x - 3, y - 3, up.width + 6, up.height + 6, rgba("panel_edge"))
    sheet.rect(x - 2, y - 2, up.width + 4, up.height + 4, rgba("sheet_bg"))
    sheet.blit(up, x, y)


def build_contact_sheet(gate_frames, dread_frames, hit_flash, capsule_frames, needle):
    sheet = PixelCanvas(*CONTACT_SIZE)
    sheet.fill(rgba("sheet_bg"))

    margin_x = 34
    cell_core = CORE_FRAME[0] * 4
    gap = 10
    row_w = CORE_FRAMES * cell_core + (CORE_FRAMES - 1) * gap + 12
    panel(sheet, margin_x - 8, 20, row_w + 16, 228)
    panel(sheet, margin_x - 8, 268, row_w + 16, 228)
    panel(sheet, margin_x - 8, 516, 1330, 260)

    for idx, frame in enumerate(gate_frames):
        paste_frame_cell(sheet, frame, margin_x + idx * (cell_core + gap), 28)
    for idx, frame in enumerate(dread_frames):
        paste_frame_cell(sheet, frame, margin_x + idx * (cell_core + gap), 276)

    paste_frame_cell(sheet, hit_flash, 44, 528)
    capsule_w = CAPSULE_FRAME[0] * 4
    for idx, frame in enumerate(capsule_frames):
        paste_frame_cell(sheet, frame, 340 + idx * (capsule_w + 20), 592)
    paste_frame_cell(sheet, needle, 820, 640)

    # Small index ticks under the core frames reinforce frame separation without text rendering.
    for row_y in (240, 488):
        for idx in range(CORE_FRAMES):
            x = margin_x + idx * (cell_core + gap)
            color = "cyan" if idx in (0, CORE_FRAMES - 1) else "hazard"
            sheet.rect(x + 96, row_y, 20, 3, rgba(color, alpha=180))
    # Pickup/projectile anchor ticks.
    sheet.rect(340, 736, capsule_w, 3, rgba("cyan", alpha=180))
    sheet.rect(340 + capsule_w + 20, 736, capsule_w, 3, rgba("amber", alpha=180))
    sheet.rect(820, 688, NEEDLE_SIZE[0] * 4, 3, rgba("hazard", alpha=180))
    return sheet


def build_all(out_dir):
    gate_frames = [build_gatekeeper_core_frame(i) for i in range(CORE_FRAMES)]
    dread_frames = [build_dreadnought_core_frame(i) for i in range(CORE_FRAMES)]
    hit_flash = build_hit_flash()
    capsule_frames = [build_capsule_frame(i) for i in range(CAPSULE_FRAMES)]
    needle = build_needle()

    assets = {
        "boss_gatekeeper_core.png": assemble_strip(gate_frames),
        "boss_dreadnought_core.png": assemble_strip(dread_frames),
        "hit_flash.png": hit_flash,
        "capsule.png": assemble_strip(capsule_frames),
        "bullet_enemy_needle.png": needle,
        "contact_sheet.png": build_contact_sheet(gate_frames, dread_frames, hit_flash, capsule_frames, needle),
    }
    written = []
    for filename in sorted(assets):
        canvas = assets[filename]
        path = os.path.join(out_dir, filename)
        write_png(path, canvas.width, canvas.height, canvas.buf)
        written.append(path)
    return written


def main():
    written = build_all(OUT_DIR)
    for path in written:
        print("rendered " + os.path.basename(path))


if __name__ == "__main__":
    main()
