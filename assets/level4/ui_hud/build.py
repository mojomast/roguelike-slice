"""Deterministic Cel Shock HUD art for level 4.

Uses only the Python standard library. Run from the repository root:
    python3 assets/level4/ui_hud/build.py

Set LEVEL4HUD_OUT to redirect the generated PNGs for reproducibility checks.
"""
import math
import os
import struct
import zlib

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
OUT_DIR = os.path.abspath(os.environ.get("LEVEL4HUD_OUT") or SCRIPT_DIR)
SEED = 40440

SIZES = {
    "hud_frame": (1920, 1080),
    "hud_life_icon": (32, 32),
    "hud_power_bar": (768, 64),
    "hud_power_slot_lit": (128, 64),
    "hud_boss_bar_frame": (1024, 48),
    "hud_boss_bar_fill": (64, 32),
    "contact_sheet": (1600, 900),
}

PALETTE = {
    "ink": (12, 8, 22, 255),
    "ink_soft": (24, 13, 43, 255),
    "panel": (18, 11, 35, 232),
    "panel_deep": (9, 6, 20, 246),
    "violet": (103, 43, 191, 255),
    "violet_dark": (48, 22, 94, 255),
    "cyan": (34, 226, 255, 255),
    "cyan_dark": (0, 128, 158, 255),
    "magenta": (231, 48, 159, 255),
    "magenta_dark": (134, 20, 70, 255),
    "yellow": (255, 224, 46, 255),
    "orange": (239, 158, 20, 255),
    "paper": (255, 249, 214, 255),
    "paper_dim": (222, 198, 255, 255),
    "shadow": (5, 3, 12, 255),
    "transparent": (0, 0, 0, 0),
}

# Registration measurements lifted from the level 1 HUD construction. The power
# centers are the same world-space centers, converted at 64 px per world unit.
POWER_CENTERS = [89.6 + i * 117.76 for i in range(6)]
POWER_SLOT_WIDTH = 106.24
POWER_SLOT_HEIGHT = 40.96
POWER_SLOT_SLANT = 8.96

# The frame playfield is part of the contract: level 1 is completely clear in
# these rows, so this builder actively clears the same band after drawing.
PLAY_CLEAR_TOP = 116
PLAY_CLEAR_BOTTOM = 962

FONT = {
    "A": (".#.", "#.#", "###", "#.#", "#.#"), "B": ("##.", "#.#", "##.", "#.#", "##."),
    "C": (".##", "#..", "#..", "#..", ".##"), "D": ("##.", "#.#", "#.#", "#.#", "##."),
    "E": ("###", "#..", "##.", "#..", "###"), "F": ("###", "#..", "##.", "#..", "#.."),
    "G": (".##", "#..", "#.#", "#.#", ".##"), "H": ("#.#", "#.#", "###", "#.#", "#.#"),
    "I": ("###", ".#.", ".#.", ".#.", "###"), "J": ("..#", "..#", "..#", "#.#", ".#."),
    "K": ("#.#", "#.#", "##.", "#.#", "#.#"), "L": ("#..", "#..", "#..", "#..", "###"),
    "M": ("#.#", "###", "###", "#.#", "#.#"), "N": ("#.#", "###", "###", "#.#", "#.#"),
    "O": (".#.", "#.#", "#.#", "#.#", ".#."), "P": ("##.", "#.#", "##.", "#..", "#.."),
    "Q": (".#.", "#.#", "#.#", "##.", ".##"), "R": ("##.", "#.#", "##.", "#.#", "#.#"),
    "S": (".##", "#..", ".#.", "..#", "##."), "T": ("###", ".#.", ".#.", ".#.", ".#."),
    "U": ("#.#", "#.#", "#.#", "#.#", "###"), "V": ("#.#", "#.#", "#.#", "#.#", ".#."),
    "W": ("#.#", "#.#", "###", "###", "#.#"), "X": ("#.#", "#.#", ".#.", "#.#", "#.#"),
    "Y": ("#.#", "#.#", ".#.", ".#.", ".#."), "Z": ("###", "..#", ".#.", "#..", "###"),
    "0": ("###", "#.#", "#.#", "#.#", "###"), "1": (".#.", "##.", ".#.", ".#.", "###"),
    "2": ("##.", "..#", ".#.", "#..", "###"), "3": ("##.", "..#", ".#.", "..#", "##."),
    "4": ("#.#", "#.#", "###", "..#", "..#"), "5": ("###", "#..", "##.", "..#", "##."),
    "6": (".##", "#..", "##.", "#.#", ".#."), "7": ("###", "..#", ".#.", ".#.", ".#."),
    "8": (".#.", "#.#", ".#.", "#.#", ".#."), "9": (".#.", "#.#", ".##", "..#", "##."),
    "-": ("...", "...", "###", "...", "..."), ":": (".", "#", ".", "#", "."),
    ".": (".", ".", ".", ".", "#"), "/": ("..#", "..#", ".#.", "#..", "#.."),
    "_": ("...", "...", "...", "...", "###"), "+": (".#.", ".#.", "###", ".#.", ".#."),
    " ": ("...", "...", "...", "...", "..."), "?": ("##.", "..#", ".#.", "...", ".#."),
}


def clamp_byte(value):
    return max(0, min(255, int(round(value))))


def mix_color(a, b, t):
    return tuple(clamp_byte(a[i] * (1.0 - t) + b[i] * t) for i in range(3)) + (
        clamp_byte(a[3] * (1.0 - t) + b[3] * t),
    )


def hash01(seed, a, b=0, c=0):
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

    def pixel(self, x, y):
        i = (y * self.width + x) * 4
        return tuple(self.data[i:i + 4])

    def set_pixel(self, x, y, color):
        if 0 <= x < self.width and 0 <= y < self.height:
            i = (y * self.width + x) * 4
            self.data[i:i + 4] = bytes(color)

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
        den = out_a * 255
        for ch in range(3):
            num = color[ch] * sa * 255 + self.data[i + ch] * da * inv
            self.data[i + ch] = min(255, (num + den // 2) // den)
        self.data[i + 3] = out_a

    def rect(self, x, y, w, h, color):
        x0 = max(0, int(math.floor(x)))
        y0 = max(0, int(math.floor(y)))
        x1 = min(self.width, int(math.ceil(x + w)))
        y1 = min(self.height, int(math.ceil(y + h)))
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
            self.rect(cx - dx, cy + yy, dx * 2 + 1, 1, color)

    def rows(self):
        return [bytes(self.data[y * self.width * 4:(y + 1) * self.width * 4]) for y in range(self.height)]


def point_in_poly(x, y, points):
    inside = False
    j = len(points) - 1
    for i in range(len(points)):
        xi, yi = points[i]
        xj, yj = points[j]
        if (yi > y) != (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi) + xi:
            inside = not inside
        j = i
    return inside


def shrink_polygon(points, scale_x, scale_y, cx=None, cy=None):
    if cx is None:
        cx = sum(p[0] for p in points) / len(points)
    if cy is None:
        cy = sum(p[1] for p in points) / len(points)
    return [(cx + (x - cx) * scale_x, cy + (y - cy) * scale_y) for x, y in points]


def slot_polygon(cx, cy, width, height, slant):
    hw = width * 0.5
    hh = height * 0.5
    return [(cx - hw + slant, cy - hh), (cx + hw, cy - hh),
            (cx + hw - slant, cy + hh), (cx - hw, cy + hh)]


def draw_halftone(c, x0, y0, x1, y1, spacing, radius, color, seed, clip=None):
    row = 0
    y = y0 + spacing * 0.5
    while y < y1:
        x = x0 + spacing * (0.5 if row % 2 == 0 else 1.0)
        col = 0
        while x < x1:
            jitter = (hash01(seed, col, row) - 0.5) * spacing * 0.16
            xx = x + jitter
            if clip is None or point_in_poly(xx, y, clip):
                c.disc(xx, y, radius, color)
            x += spacing
            col += 1
        y += spacing
        row += 1


def draw_text(c, x, y, text, color, scale=2):
    cursor = int(x)
    for ch in text.upper():
        glyph = FONT.get(ch, FONT["?"])
        for gy, line in enumerate(glyph):
            for gx, bit in enumerate(line):
                if bit == "#":
                    c.rect(cursor + gx * scale, y + gy * scale, scale, scale, color)
        cursor += (max(len(row) for row in glyph) + 1) * scale


def png_chunk(tag, payload):
    return struct.pack(">I", len(payload)) + tag + payload + struct.pack(">I", zlib.crc32(tag + payload) & 0xFFFFFFFF)


def write_png(path, canvas):
    raw = bytearray()
    for row in canvas.rows():
        raw.append(0)
        raw.extend(row)
    compressor = zlib.compressobj(9, zlib.DEFLATED, 15, 8, zlib.Z_DEFAULT_STRATEGY)
    compressed = compressor.compress(bytes(raw)) + compressor.flush()
    payload = struct.pack(">IIBBBBB", canvas.width, canvas.height, 8, 6, 0, 0, 0)
    data = b"\x89PNG\r\n\x1a\n" + png_chunk(b"IHDR", payload) + png_chunk(b"IDAT", compressed) + png_chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(data)


def read_png(path):
    with open(path, "rb") as f:
        data = f.read()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError("not a PNG: " + path)
    pos = 8
    idat = []
    width = height = depth = ctype = interlace = None
    while pos < len(data):
        n = struct.unpack(">I", data[pos:pos + 4])[0]
        tag = data[pos + 4:pos + 8]
        body = data[pos + 8:pos + 8 + n]
        pos += 12 + n
        if tag == b"IHDR":
            width, height, depth, ctype, _comp, _filt, interlace = struct.unpack(">IIBBBBB", body)
        elif tag == b"IDAT":
            idat.append(body)
        elif tag == b"IEND":
            break
    if depth != 8 or ctype != 6 or interlace != 0:
        raise ValueError("expected non-interlaced 8-bit RGBA PNG: " + path)
    raw = zlib.decompress(b"".join(idat))
    stride = width * 4
    rows = []
    prev = bytearray(stride)
    idx = 0
    for _y in range(height):
        filt = raw[idx]
        line = bytearray(raw[idx + 1:idx + 1 + stride])
        idx += 1 + stride
        for x in range(stride):
            a = line[x - 4] if x >= 4 else 0
            b = prev[x]
            cc = prev[x - 4] if x >= 4 else 0
            if filt == 1:
                line[x] = (line[x] + a) & 255
            elif filt == 2:
                line[x] = (line[x] + b) & 255
            elif filt == 3:
                line[x] = (line[x] + ((a + b) >> 1)) & 255
            elif filt == 4:
                p = a + b - cc
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - cc)
                pred = a if pa <= pb and pa <= pc else (b if pb <= pc else cc)
                line[x] = (line[x] + pred) & 255
            elif filt != 0:
                raise ValueError("unknown PNG filter")
        rows.append(bytes(line))
        prev = line
    c = Canvas(width, height)
    for y, row in enumerate(rows):
        start = y * stride
        c.data[start:start + stride] = row
    return c


def resize_nearest(src, width, height):
    out = Canvas(width, height)
    for y in range(height):
        sy = min(src.height - 1, int(y * src.height / height))
        for x in range(width):
            sx = min(src.width - 1, int(x * src.width / width))
            si = (sy * src.width + sx) * 4
            di = (y * width + x) * 4
            out.data[di:di + 4] = src.data[si:si + 4]
    return out


def overlay(dst, src, x0, y0):
    for y in range(src.height):
        yy = y0 + y
        if yy < 0 or yy >= dst.height:
            continue
        for x in range(src.width):
            xx = x0 + x
            if xx < 0 or xx >= dst.width:
                continue
            si = (y * src.width + x) * 4
            sa = src.data[si + 3]
            if sa == 0:
                continue
            di = (yy * dst.width + xx) * 4
            if sa == 255:
                dst.data[di:di + 4] = src.data[si:si + 4]
            else:
                inv = 255 - sa
                da = dst.data[di + 3]
                out_a = sa + ((da * inv + 127) // 255)
                den = out_a * 255
                for ch in range(3):
                    num = src.data[si + ch] * sa * 255 + dst.data[di + ch] * da * inv
                    dst.data[di + ch] = min(255, (num + den // 2) // den)
                dst.data[di + 3] = out_a


def output_path(name):
    return os.path.join(OUT_DIR, name + ".png")


def save(name, canvas):
    expected = SIZES[name]
    if (canvas.width, canvas.height) != expected:
        raise RuntimeError("%s size mismatch" % name)
    write_png(output_path(name), canvas)
    print("[level4_ui_hud] wrote " + name, flush=True)


def build_hud_frame():
    c = Canvas(*SIZES["hud_frame"])
    ink = PALETTE["ink"]
    panel = PALETTE["panel"]
    deep = PALETTE["panel_deep"]

    top_outer = [(13, 30), (1907, 30), (1884, 107), (36, 107)]
    bottom_outer = [(36, 972), (1884, 972), (1907, 1049), (13, 1049)]
    c.polygon(top_outer, ink)
    c.polygon(bottom_outer, ink)

    top_inner = [(28, 39), (1892, 39), (1873, 97), (47, 97)]
    bottom_inner = [(47, 982), (1873, 982), (1892, 1040), (28, 1040)]
    c.polygon(top_inner, panel)
    c.polygon(bottom_inner, panel)

    # Flat cel colour strips with hand-register halftone dots.
    strips = [
        ([(56, 43), (1190, 43), (1185, 53), (59, 53)], "cyan", 40441),
        ([(610, 84), (1863, 84), (1859, 94), (614, 94)], "magenta", 40442),
        ([(57, 985), (1210, 985), (1206, 995), (61, 995)], "magenta", 40443),
        ([(610, 1027), (1864, 1027), (1860, 1038), (614, 1038)], "cyan", 40444),
    ]
    for poly, key, seed in strips:
        c.polygon(poly, PALETTE[key])
        draw_halftone(c, min(x for x, _ in poly) + 4, min(y for _, y in poly) + 1,
                      max(x for x, _ in poly) - 4, max(y for _, y in poly) - 1,
                      9, 1.35, ink, seed, poly)

    # Score/sector inset panels: dark enough for white text, with comic ink contours.
    score_outer = [(1238, 45), (1858, 45), (1846, 90), (1238, 90)]
    score_inner = shrink_polygon(score_outer, 0.985, 0.76)
    c.polygon(score_outer, ink)
    c.polygon(score_inner, deep)
    c.line(1252, 82, 1835, 82, PALETTE["yellow"], 2)

    sector_outer = [(62, 45), (360, 45), (352, 88), (70, 88)]
    sector_inner = shrink_polygon(sector_outer, 0.96, 0.72)
    c.polygon(sector_outer, ink)
    c.polygon(sector_inner, deep)
    c.line(82, 78, 330, 78, PALETTE["cyan"], 2)

    # Bottom lives and power-meter inset panels, registered to the level 1 layout.
    lives_outer = [(72, 1032), (269, 1032), (258, 986), (84, 986)]
    lives_inner = shrink_polygon(lives_outer, 0.91, 0.70)
    c.polygon(lives_outer, ink)
    c.polygon(lives_inner, deep)
    for i in range(3):
        x = 98 + i * 55
        c.line(x, 1020, x + 30, 1020, PALETTE["magenta"], 3)

    power_outer = [(751, 1032), (1169, 1032), (1157, 987), (763, 987)]
    power_inner = shrink_polygon(power_outer, 0.965, 0.74)
    c.polygon(power_outer, ink)
    c.polygon(power_inner, deep)
    for i in range(6):
        cx = 794.88 + i * 69.12
        outer = slot_polygon(cx, 1009.5, 53.76, 26.88, 5.76)
        inner = shrink_polygon(outer, 0.82, 0.62)
        c.polygon(outer, ink)
        c.polygon(inner, PALETTE["violet_dark"])
        c.line(cx - 16, 1018, cx + 13, 1018, PALETTE["paper"], 1)

    # Chunky corner brackets. Black ink comes first, then a flat cel-colour inlay.
    brackets = [
        [(28, 79), (28, 36), (145, 36)], [(1892, 79), (1892, 36), (1775, 36)],
        [(28, 1001), (28, 1045), (145, 1045)], [(1892, 1001), (1892, 1045), (1775, 1045)],
    ]
    for poly in brackets:
        for i in range(len(poly) - 1):
            c.line(poly[i][0], poly[i][1], poly[i + 1][0], poly[i + 1][1], ink, 10)
    for poly, key in zip(brackets, ("cyan", "yellow", "magenta", "cyan")):
        for i in range(len(poly) - 1):
            c.line(poly[i][0], poly[i][1], poly[i + 1][0], poly[i + 1][1], PALETTE[key], 4)

    # Small ink/paper corner ticks reproduce the level 1 registration spill without
    # entering the gameplay window.
    for sx in (0, 1):
        x = 59 if sx == 0 else 1861
        flip = 1 if sx == 0 else -1
        c.polygon([(x, 108), (x + flip * 26, 108), (x + flip * 10, 115), (x - flip * 3, 115)], ink)
        c.polygon([(x, 963), (x + flip * 27, 963), (x + flip * 13, 973), (x - flip * 2, 973)], ink)
        c.line(x, 110, x + flip * 18, 110, PALETTE["paper"], 2)
        c.line(x, 966, x + flip * 18, 966, PALETTE["paper"], 2)

    # Comic sparkle accents and panel hatch marks.
    for i in range(9):
        x = 1295 + i * 58
        c.rect(x, 52, 18, 4, PALETTE["magenta" if i % 2 else "yellow"])
    for i in range(7):
        x = 420 + i * 32
        c.line(x, 1028, x + 16, 1028, PALETTE["paper_dim"], 2)

    # Contractual clear play area: identical rows to the level 1 transparent centre.
    zero = bytes(1920 * 4)
    for y in range(PLAY_CLEAR_TOP, PLAY_CLEAR_BOTTOM + 1):
        start = y * 1920 * 4
        c.data[start:start + len(zero)] = zero
    return c


def build_hud_power_bar():
    c = Canvas(*SIZES["hud_power_bar"])
    ink = PALETTE["ink"]
    # Rails sit behind the six separate comic panels.
    c.line(27, 5, 741, 5, ink, 3)
    c.line(31, 59, 737, 59, ink, 3)
    c.line(31, 5, 737, 5, PALETTE["paper"], 1)
    c.line(35, 59, 733, 59, PALETTE["cyan"], 1)

    for i, cx in enumerate(POWER_CENTERS):
        cy = 32.0
        outer = slot_polygon(cx, cy, POWER_SLOT_WIDTH, POWER_SLOT_HEIGHT, POWER_SLOT_SLANT)
        inner = shrink_polygon(outer, 0.84, 0.68)
        c.polygon(outer, ink)
        c.polygon(inner, PALETTE["panel_deep"])
        # A flat cel edge, not a glow: cyan top-left and magenta bottom-right.
        c.line(cx - 42, cy - 13, cx + 40, cy - 13, PALETTE["cyan"], 3)
        c.line(cx - 38, cy + 14, cx + 33, cy + 14, PALETTE["magenta"], 3)
        c.line(cx + 37, cy - 10, cx + 30, cy + 12, PALETTE["yellow"], 2)
        # Small ink halftone cluster in the shadow corner.
        for dx, dy in ((30, 4), (36, 7), (25, 9)):
            c.disc(cx + dx, cy + dy, 1.2, ink)
        # Matching underside tick from the level 1 bar.
        c.line(cx - 27, 55, cx + 14, 55, PALETTE["yellow" if i % 2 else "magenta"], 3)
    return c


def build_hud_power_slot_lit():
    c = Canvas(*SIZES["hud_power_slot_lit"])
    outer = slot_polygon(64.0, 32.0, 112.0, 54.0, 10.0)
    inner = shrink_polygon(outer, 0.82, 0.68)
    shadow = shrink_polygon(outer, 0.68, 0.48, cx=66.0, cy=35.0)
    c.polygon(outer, PALETTE["ink"])
    c.polygon(inner, PALETTE["yellow"])
    c.polygon(shadow, PALETTE["magenta"])
    # Paper flash and black comic contour details.
    c.line(27, 17, 96, 17, PALETTE["paper"], 4)
    c.line(27, 21, 91, 21, PALETTE["ink"], 2)
    c.line(25, 45, 92, 45, PALETTE["ink"], 3)
    c.line(92, 18, 82, 45, PALETTE["ink"], 3)
    for x, y in ((36, 30), (44, 33), (52, 30), (60, 33), (68, 30)):
        c.disc(x, y, 1.8, PALETTE["ink"])
    c.line(19, 31, 105, 31, PALETTE["paper"], 1)
    return c


def build_hud_life_icon():
    c = Canvas(*SIZES["hud_life_icon"])
    ink = PALETTE["ink"]
    outer = [(30, 16), (23, 9), (16, 11), (10, 5), (8, 12), (2, 14),
             (6, 16), (2, 18), (8, 20), (10, 27), (16, 21), (23, 23)]
    inner = [(27, 16), (22, 11), (16, 13), (12, 9), (10, 14), (6, 15),
             (9, 16), (6, 17), (10, 18), (12, 23), (16, 19), (22, 21)]
    c.polygon(outer, ink)
    c.polygon(inner, PALETTE["paper"])
    c.polygon([(27, 16), (21, 12), (17, 14), (20, 17), (17, 20), (22, 20)], PALETTE["cyan"])
    c.polygon([(16, 14), (12, 11), (11, 15), (14, 17)], PALETTE["magenta"])
    c.line(8, 16, 20, 16, ink, 2)
    c.line(24, 15, 28, 16, PALETTE["paper"], 1)
    c.disc(13, 15, 1.5, PALETTE["yellow"])
    return c


def build_hud_boss_bar_frame():
    c = Canvas(*SIZES["hud_boss_bar_frame"])
    ink = PALETTE["ink"]
    outer = [(34, 5), (990, 5), (1009, 24), (990, 43), (34, 43), (15, 24)]
    inner = shrink_polygon(outer, 0.972, 0.66)
    c.polygon(outer, ink)
    c.polygon(inner, PALETTE["panel"])

    # End caps are chunky flat comic chevrons.
    c.polygon([(24, 24), (42, 10), (63, 10), (45, 24), (63, 38), (42, 38)], PALETTE["cyan"])
    c.polygon([(1000, 24), (982, 10), (961, 10), (979, 24), (961, 38), (982, 38)], PALETTE["magenta"])
    c.polygon([(29, 24), (43, 14), (53, 14), (39, 24), (53, 34), (43, 34)], ink)
    c.polygon([(995, 24), (981, 14), (971, 14), (985, 24), (971, 34), (981, 34)], ink)

    # Fill track exactly under the layout's normalized boss_fill_area.
    track_outer = [(70, 14), (985, 14), (985, 35), (70, 35)]
    track_inner = [(75, 18), (980, 18), (980, 31), (75, 31)]
    c.polygon(track_outer, ink)
    c.polygon(track_inner, PALETTE["panel_deep"])
    c.line(76, 18, 979, 18, PALETTE["violet"], 1)
    for i in range(15):
        x = 105 + i * 59
        c.line(x, 31, x + 7, 31, PALETTE["yellow"], 2)
    draw_halftone(c, 70, 8, 985, 13, 8, 1.0, PALETTE["paper_dim"], SEED + 8)
    return c


def build_hud_boss_bar_fill():
    c = Canvas(*SIZES["hud_boss_bar_fill"])
    # Constant horizontal bands make the left and right edge columns identical.
    c.rect(0, 4, 64, 2, PALETTE["ink"])
    c.rect(0, 6, 64, 4, PALETTE["magenta_dark"])
    c.rect(0, 10, 64, 12, PALETTE["magenta"])
    c.rect(0, 13, 64, 6, PALETTE["yellow"])
    c.rect(0, 15, 64, 2, PALETTE["paper"])
    c.rect(0, 22, 64, 4, PALETTE["magenta_dark"])
    c.rect(0, 26, 64, 1, PALETTE["ink"])
    # Interior ink slash accents never touch either edge, preserving exact tiling.
    for cx in (16, 48):
        c.polygon([(cx - 5, 23), (cx + 4, 9), (cx + 8, 9), (cx - 1, 23)], PALETTE["ink"])
        c.polygon([(cx - 2, 22), (cx + 5, 11), (cx + 6, 11), (cx - 1, 22)], PALETTE["paper_dim"])
    return c


def load_background_composite(width, height):
    bg_dir = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "backgrounds"))
    names = ("bg_l4a_sky.png", "bg_l4a_far.png", "bg_l4a_mid.png", "bg_l4a_near.png")
    base = Canvas(width, height, PALETTE["ink_soft"])
    first = True
    for filename in names:
        path = os.path.join(bg_dir, filename)
        if not os.path.isfile(path):
            continue
        layer = resize_nearest(read_png(path), width, height)
        if first:
            overlay(base, layer, 0, 0)
            first = False
        else:
            overlay(base, layer, 0, 0)
    return base


def draw_panel_label(c, x, y, w, h, label):
    c.rect(x, y, w, h, PALETTE["ink_soft"])
    c.rect(x, y, w, 2, PALETTE["cyan"])
    c.rect(x, y + h - 2, w, 2, PALETTE["magenta"])
    c.rect(x, y, 2, h, PALETTE["ink"])
    c.rect(x + w - 2, y, 2, h, PALETTE["ink"])
    draw_text(c, x + 8, y + 7, label, PALETTE["yellow"], 2)


def build_contact_sheet():
    c = Canvas(*SIZES["contact_sheet"], fill=(8, 5, 18, 255))
    draw_text(c, 24, 18, "LEVEL 4 CEL SHOCK HUD", PALETTE["yellow"], 3)
    draw_text(c, 25, 43, "COMIC INK  FLAT CEL  HALFTONE", PALETTE["paper_dim"], 1)

    comp_w, comp_h = 990, 557
    back = load_background_composite(comp_w, comp_h)
    frame = resize_nearest(read_png(output_path("hud_frame")), comp_w, comp_h)
    c.rect(22, 56, comp_w + 8, comp_h + 8, PALETTE["ink"])
    overlay(c, back, 26, 60)
    overlay(c, frame, 26, 60)
    c.rect(22, 56, comp_w + 8, 3, PALETTE["cyan"])
    c.rect(22, 56 + comp_h + 5, comp_w + 8, 3, PALETTE["magenta"])
    draw_text(c, 32, 626, "FRAME COMPOSITED OVER LEVEL 4 BACKGROUND", PALETTE["paper"], 1)

    # Right column: each functional piece at a readable scale.
    x = 1040
    draw_panel_label(c, x, 58, 536, 558, "ASSET PIECES")
    pieces = [
        ("hud_power_bar", 0.64, x + 22, 100, "POWER BAR"),
        ("hud_power_slot_lit", 1.55, x + 22, 176, "LIT SLOT"),
        ("hud_life_icon", 3.0, x + 330, 176, "LIFE ICON"),
        ("hud_boss_bar_frame", 0.50, x + 12, 338, "BOSS BAR FRAME"),
        ("hud_boss_bar_fill", 3.0, x + 22, 432, "BOSS FILL TILE"),
    ]
    for name, scale, px, py, label in pieces:
        src = read_png(output_path(name))
        pic = resize_nearest(src, max(1, int(src.width * scale)), max(1, int(src.height * scale)))
        c.rect(px - 8, py - 8, pic.width + 16, pic.height + 28, PALETTE["panel_deep"])
        overlay(c, pic, px, py)
        draw_text(c, px, py + pic.height + 8, label, PALETTE["paper_dim"], 1)

    # Palette swatches and registration notes.
    py = 540
    draw_text(c, x + 20, py - 20, "PALETTE", PALETTE["yellow"], 2)
    for i, key in enumerate(("cyan", "magenta", "yellow", "violet", "ink", "paper")):
        sx = x + 22 + (i % 3) * 160
        sy = py + (i // 3) * 44
        c.rect(sx, sy, 52, 24, PALETTE[key])
        border = PALETTE["paper"] if key == "ink" else PALETTE["ink"]
        c.rect(sx, sy, 52, 2, border)
        c.rect(sx, sy + 22, 52, 2, border)
        c.rect(sx, sy, 2, 24, border)
        c.rect(sx + 50, sy, 2, 24, border)
        draw_text(c, sx + 60, sy + 8, key.upper(), PALETTE["paper_dim"], 1)

    # Lower strip demonstrates power-slot registration and boss-fill tiling.
    c.rect(22, 654, 1554, 220, PALETTE["ink_soft"])
    c.rect(22, 654, 1554, 3, PALETTE["cyan"])
    c.rect(22, 871, 1554, 3, PALETTE["magenta"])
    draw_text(c, 34, 666, "NATIVE SCALE AND TILE CHECK", PALETTE["yellow"], 2)

    power = read_png(output_path("hud_power_bar"))
    overlay(c, power, 34, 704)
    draw_text(c, 34, 774, "SIX GRADIUS PANELS / LEVEL 1 CENTERS", PALETTE["paper_dim"], 1)

    lit = resize_nearest(read_png(output_path("hud_power_slot_lit")), 256, 128)
    overlay(c, lit, 826, 690)
    life = resize_nearest(read_png(output_path("hud_life_icon")), 96, 96)
    overlay(c, life, 1118, 706)
    draw_text(c, 1118, 810, "LIFE", PALETTE["paper_dim"], 1)

    fill = read_png(output_path("hud_boss_bar_fill"))
    tx = 1238
    for i in range(5):
        overlay(c, fill, tx + i * 64, 708)
    draw_text(c, tx, 750, "FILL TILES HORIZONTALLY", PALETTE["paper_dim"], 1)
    draw_text(c, tx, 782, "FIXED SEED " + str(SEED), PALETTE["cyan"], 1)
    draw_text(c, tx, 806, "NO NETWORK / STDLIB", PALETTE["magenta"], 1)
    return c


BUILDERS = {
    "hud_frame": build_hud_frame,
    "hud_life_icon": build_hud_life_icon,
    "hud_power_bar": build_hud_power_bar,
    "hud_power_slot_lit": build_hud_power_slot_lit,
    "hud_boss_bar_frame": build_hud_boss_bar_frame,
    "hud_boss_bar_fill": build_hud_boss_bar_fill,
}


def build_all():
    os.makedirs(OUT_DIR, exist_ok=True)
    for name in ("hud_frame", "hud_life_icon", "hud_power_bar", "hud_power_slot_lit",
                 "hud_boss_bar_frame", "hud_boss_bar_fill"):
        save(name, BUILDERS[name]())
    save("contact_sheet", build_contact_sheet())
    print("[level4_ui_hud] complete", flush=True)


if __name__ == "__main__":
    build_all()
