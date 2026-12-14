"""Deterministic bespoke hit_flash sprites for levels 3, 4 and 5.

Pure Python standard library renderer: no Blender, numpy, network or external
assets are required. Run from the repository root:

    python3 assets/level3/fx/build_hit_flash.py

By default the script writes into the repository's assets tree. Set
HITFLASH_OUT to another asset-tree root for reproducibility checks; outputs are
then written below <root>/level3/fx, <root>/level4/fx and <root>/level5/fx.
"""
import math
import os
import random
import struct
import zlib

SIZE = 64
SUPERSAMPLE = 4
OUT_ENV = "HITFLASH_OUT"
SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
DEFAULT_ASSET_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, os.pardir, os.pardir))
ASSET_ORDER = ("level3", "level4", "level5")

STYLE = {
    "level3": {
        "seed": 34503,
        "ray_count": 9,
        "droplet_count": 8,
        "ray_length_min": 0.57,
        "ray_length_max": 0.82,
        "ray_width_min": 0.045,
        "ray_width_max": 0.085,
        "palette": {
            "maroon_dark": (74, 5, 22),
            "arterial_red": (166, 15, 38),
            "wet_crimson": (218, 35, 62),
            "wet_pink": (255, 112, 143),
            "pale_pink": (255, 190, 202),
            "bone_ivory": (255, 239, 214),
            "core_white": (255, 252, 238),
        },
    },
    "level4": {
        "seed": 34504,
        "tip_count": 8,
        "outer_radius": 0.86,
        "inner_radius": 0.47,
        "fill_scale": 0.84,
        "inner_scale": 0.56,
        "palette": {
            "ink": (13, 10, 24),
            "cyan": (22, 226, 255),
            "magenta": (255, 42, 138),
            "yellow": (255, 224, 46),
            "orange": (255, 158, 20),
            "cream": (255, 249, 214),
            "white": (255, 255, 255),
        },
    },
    "level5": {
        "seed": 34505,
        "ray_count": 8,
        "shard_count": 8,
        "long_ray_length": 0.82,
        "short_ray_length": 0.63,
        "palette": {
            "soot": (13, 15, 13),
            "chitin": (54, 67, 48),
            "bone": (226, 211, 169),
            "slag": (230, 83, 12),
            "amber": (255, 174, 31),
            "honey": (255, 210, 79),
            "core": (255, 248, 197),
            "teal": (62, 232, 196),
        },
    },
}

CONTACT = {
    "scale": 4,
    "margin": 24,
    "gap": 24,
    "header_h": 52,
    "row_label_h": 24,
    "row_gap": 18,
    "bottom_margin": 18,
    "dark_bg": (10, 8, 15, 255),
    "dark_panel": (19, 15, 27, 255),
    "mid_bg": (91, 91, 96, 255),
    "mid_panel": (112, 112, 117, 255),
    "text": (238, 234, 244, 255),
    "text_dark": (31, 28, 38, 255),
    "rule": (78, 70, 92, 255),
}

FONT_5X7 = {
    "A": ("01110", "10001", "10001", "11111", "10001", "10001", "10001"),
    "B": ("11110", "10001", "10001", "11110", "10001", "10001", "11110"),
    "C": ("01111", "10000", "10000", "10000", "10000", "10000", "01111"),
    "D": ("11110", "10001", "10001", "10001", "10001", "10001", "11110"),
    "E": ("11111", "10000", "10000", "11110", "10000", "10000", "11111"),
    "F": ("11111", "10000", "10000", "11110", "10000", "10000", "10000"),
    "G": ("01111", "10000", "10000", "10111", "10001", "10001", "01111"),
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
    "9": ("01110", "10001", "10001", "01111", "00001", "00010", "01100"),
    "-": ("00000", "00000", "00000", "11111", "00000", "00000", "00000"),
    " ": ("00000", "00000", "00000", "00000", "00000", "00000", "00000"),
}


def rgba(rgb, alpha=255):
    return (rgb[0] / 255.0, rgb[1] / 255.0, rgb[2] / 255.0, alpha / 255.0)


def shape(kind, color, *args):
    return (kind, color, args)


def star_points(tip_count, outer, inner, rotation=-math.pi / 2.0, scale=1.0, offset=(0.0, 0.0)):
    pts = []
    for i in range(tip_count * 2):
        radius = outer if i % 2 == 0 else inner
        radius *= scale
        angle = rotation + math.pi * i / tip_count
        pts.append((offset[0] + math.cos(angle) * radius, offset[1] + math.sin(angle) * radius))
    return pts


def hex_points(radius, center=(0.0, 0.0), rotation=0.0, scale=1.0):
    return [
        (
            center[0] + math.cos(rotation + math.tau * i / 6.0) * radius * scale,
            center[1] + math.sin(rotation + math.tau * i / 6.0) * radius * scale,
        )
        for i in range(6)
    ]


def spike_points(angle, length, width, base=0.035, bulge=1.45):
    ca = math.cos(angle)
    sa = math.sin(angle)
    px = -sa
    py = ca

    def at(dist, side):
        return (ca * dist + px * side, sa * dist + py * side)

    mid = length * 0.48
    return [
        at(base, -width),
        at(mid, -width * bulge),
        at(length, 0.0),
        at(mid, width * bulge),
        at(base, width),
    ]


def point_in_polygon(x, y, pts):
    inside = False
    j = len(pts) - 1
    for i in range(len(pts)):
        xi, yi = pts[i]
        xj, yj = pts[j]
        if (yi > y) != (yj > y):
            xcross = (xj - xi) * (y - yi) / (yj - yi) + xi
            if x < xcross:
                inside = not inside
        j = i
    return inside


def shape_hit(item, x, y):
    kind, _color, args = item
    if kind == "circle":
        cx, cy, radius = args
        return (x - cx) * (x - cx) + (y - cy) * (y - cy) <= radius * radius
    if kind == "ellipse":
        cx, cy, rx, ry, rot = args
        ca = math.cos(-rot)
        sa = math.sin(-rot)
        lx = (x - cx) * ca - (y - cy) * sa
        ly = (x - cx) * sa + (y - cy) * ca
        return (lx * lx) / (rx * rx) + (ly * ly) / (ry * ry) <= 1.0
    if kind == "polygon":
        return point_in_polygon(x, y, args[0])
    if kind == "polar":
        base, terms = args
        radius = math.hypot(x, y)
        angle = math.atan2(y, x)
        boundary = base
        for frequency, amplitude, phase in terms:
            boundary += amplitude * math.sin(angle * frequency + phase)
        return radius <= boundary
    raise ValueError("unknown shape kind " + kind)


def sample_shapes(shapes, x, y):
    dr = dg = db = da = 0.0
    for item in shapes:
        if not shape_hit(item, x, y):
            continue
        sr, sg, sb, sa = item[1]
        out_a = sa + da * (1.0 - sa)
        if out_a <= 0.0:
            continue
        dr = (sr * sa + dr * da * (1.0 - sa)) / out_a
        dg = (sg * sa + dg * da * (1.0 - sa)) / out_a
        db = (sb * sa + db * da * (1.0 - sa)) / out_a
        da = out_a
    return dr, dg, db, da


def render_sprite(shapes, size=SIZE, ss=SUPERSAMPLE):
    rows = []
    samples = ss * ss
    for py in range(size):
        row = bytearray()
        for px in range(size):
            pr = pg = pb = pa = 0.0
            for sy in range(ss):
                for sx in range(ss):
                    x = ((px + (sx + 0.5) / ss) / size) * 2.0 - 1.0
                    y = ((py + (sy + 0.5) / ss) / size) * 2.0 - 1.0
                    r, g, b, a = sample_shapes(shapes, x, y)
                    pr += r * a
                    pg += g * a
                    pb += b * a
                    pa += a
            alpha = pa / samples
            if alpha > 0.0:
                red = pr / pa
                green = pg / pa
                blue = pb / pa
            else:
                red = green = blue = 0.0
            row.extend((
                int(round(red * 255.0)),
                int(round(green * 255.0)),
                int(round(blue * 255.0)),
                int(round(alpha * 255.0)),
            ))
        rows.append(bytes(row))
    return rows


def build_level3_shapes():
    cfg = STYLE["level3"]
    pal = cfg["palette"]
    rng = random.Random(cfg["seed"])
    shapes = [
        shape("polar", rgba(pal["maroon_dark"], 72), 0.50, ((3, 0.045, 0.2), (7, 0.030, 1.1), (11, 0.018, 2.3))),
    ]

    angles = []
    for i in range(cfg["ray_count"]):
        angle = math.tau * i / cfg["ray_count"] + rng.uniform(-0.13, 0.13)
        length = rng.uniform(cfg["ray_length_min"], cfg["ray_length_max"])
        width = rng.uniform(cfg["ray_width_min"], cfg["ray_width_max"])
        angles.append((angle, length))
        shapes.append(shape("polygon", rgba(pal["maroon_dark"], 238), spike_points(angle, length + 0.025, width * 1.35)))
        shapes.append(shape("polygon", rgba(pal["arterial_red"], 244), spike_points(angle, length, width)))

    shapes.extend([
        shape("polar", rgba(pal["wet_crimson"], 246), 0.39, ((3, 0.035, 0.7), (8, 0.025, 1.9), (13, 0.012, 0.3))),
        shape("polar", rgba(pal["wet_pink"], 238), 0.285, ((4, 0.025, 1.4), (9, 0.018, 0.2))),
        shape("polar", rgba(pal["pale_pink"], 244), 0.195, ((5, 0.014, 0.5), (9, 0.010, 1.7))),
        shape("circle", rgba(pal["bone_ivory"], 255), 0.0, 0.0, 0.125),
        shape("circle", rgba(pal["core_white"], 255), 0.0, 0.0, 0.072),
        shape("ellipse", rgba(pal["core_white"], 190), -0.070, -0.082, 0.060, 0.025, -0.55),
        shape("ellipse", rgba(pal["bone_ivory"], 155), 0.082, 0.045, 0.044, 0.020, 0.45),
    ])

    for i in range(cfg["droplet_count"]):
        angle, length = angles[i % len(angles)]
        dist = min(0.82, length + rng.uniform(-0.04, 0.10))
        jitter = rng.uniform(-0.10, 0.10)
        radius = rng.uniform(0.022, 0.044)
        cx = math.cos(angle + jitter) * dist
        cy = math.sin(angle + jitter) * dist
        color = pal["wet_pink"] if i % 3 == 0 else pal["wet_crimson"]
        shapes.append(shape("circle", rgba(color, 226), cx, cy, radius))
    return shapes


def build_level4_shapes():
    cfg = STYLE["level4"]
    pal = cfg["palette"]
    tips = cfg["tip_count"]
    outer = cfg["outer_radius"]
    inner = cfg["inner_radius"]
    fill_scale = cfg["fill_scale"]
    inner_scale = cfg["inner_scale"]

    shapes = [
        shape("polygon", rgba(pal["cyan"], 235), star_points(tips, outer, inner, scale=0.91, offset=(0.050, 0.050))),
        shape("polygon", rgba(pal["magenta"], 235), star_points(tips, outer, inner, scale=0.94, offset=(-0.042, 0.034))),
        shape("polygon", rgba(pal["ink"], 255), star_points(tips, outer, inner)),
        shape("polygon", rgba(pal["yellow"], 255), star_points(tips, outer, inner, scale=fill_scale)),
        shape("polygon", rgba(pal["magenta"], 255), star_points(tips, outer, inner, rotation=-math.pi / 2.0 + 0.11, scale=inner_scale)),
        shape("polygon", rgba(pal["orange"], 255), star_points(tips, outer, inner, scale=0.43)),
        shape("circle", rgba(pal["yellow"], 255), 0.0, 0.0, 0.185),
        shape("circle", rgba(pal["cream"], 255), 0.0, 0.0, 0.115),
        shape("circle", rgba(pal["white"], 255), 0.0, 0.0, 0.064),
    ]

    for angle in (0.18, math.pi / 2.0 + 0.18, math.pi + 0.18, math.pi * 1.5 + 0.18):
        cx = math.cos(angle) * 0.31
        cy = math.sin(angle) * 0.31
        tx = math.cos(angle) * 0.47
        ty = math.sin(angle) * 0.47
        px = -math.sin(angle) * 0.045
        py = math.cos(angle) * 0.045
        shapes.append(shape("polygon", rgba(pal["cyan"], 255), [(cx + px, cy + py), (tx, ty), (cx - px, cy - py)]))
    return shapes


def build_level5_shapes():
    cfg = STYLE["level5"]
    pal = cfg["palette"]
    rng = random.Random(cfg["seed"])
    shapes = []

    for i in range(cfg["ray_count"]):
        angle = math.tau * i / cfg["ray_count"] + rng.uniform(-0.055, 0.055)
        long_ray = i % 2 == 0
        length = cfg["long_ray_length"] if long_ray else cfg["short_ray_length"]
        width = 0.060 if long_ray else 0.047
        color = pal["amber"] if long_ray else pal["slag"]
        shapes.append(shape("polygon", rgba(pal["soot"], 248), spike_points(angle, length + 0.025, width * 1.45, bulge=1.15)))
        shapes.append(shape("polygon", rgba(color, 255), spike_points(angle, length, width, bulge=1.05)))
        if long_ray:
            shapes.append(shape("polygon", rgba(pal["honey"], 235), spike_points(angle, length * 0.76, width * 0.43, base=0.045, bulge=0.9)))

    shapes.extend([
        shape("polygon", rgba(pal["soot"], 255), hex_points(0.285, rotation=math.pi / 6.0)),
        shape("polygon", rgba(pal["chitin"], 255), hex_points(0.255, rotation=math.pi / 6.0)),
        shape("polygon", rgba(pal["amber"], 255), hex_points(0.205, rotation=math.pi / 6.0)),
        shape("polygon", rgba(pal["honey"], 255), hex_points(0.155, rotation=math.pi / 6.0)),
        shape("circle", rgba(pal["core"], 255), 0.0, 0.0, 0.098),
    ])

    for i in range(cfg["shard_count"]):
        angle = math.tau * (i + 0.35) / cfg["shard_count"] + rng.uniform(-0.08, 0.08)
        dist = rng.uniform(0.46, 0.71)
        center = (math.cos(angle) * dist, math.sin(angle) * dist)
        radius = rng.uniform(0.055, 0.082)
        rot = rng.uniform(0.0, math.tau)
        shapes.append(shape("polygon", rgba(pal["soot"], 246), hex_points(radius * 1.28, center, rot)))
        shard_color = pal["amber"] if i % 3 else pal["bone"]
        shapes.append(shape("polygon", rgba(shard_color, 246), hex_points(radius, center, rot)))
        if i % 3 == 1:
            glint_center = (center[0] - radius * 0.20, center[1] - radius * 0.20)
            shapes.append(shape("circle", rgba(pal["teal"], 220), glint_center[0], glint_center[1], radius * 0.24))
    return shapes


BUILDERS = {
    "level3": build_level3_shapes,
    "level4": build_level4_shapes,
    "level5": build_level5_shapes,
}


def png_chunk(tag, body):
    crc = zlib.crc32(tag + body) & 0xFFFFFFFF
    return struct.pack(">I", len(body)) + tag + body + struct.pack(">I", crc)


def write_png(path, rows):
    height = len(rows)
    width = len(rows[0]) // 4
    raw = bytearray()
    for row in rows:
        raw.append(0)
        raw.extend(row)
    ihdr = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    data = b"\x89PNG\r\n\x1a\n" + png_chunk(b"IHDR", ihdr) + png_chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + png_chunk(b"IEND", b"")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(data)


def new_image(width, height, color):
    img = bytearray(width * height * 4)
    for y in range(height):
        for x in range(width):
            idx = (y * width + x) * 4
            img[idx:idx + 4] = bytes(color)
    return img


def set_pixel(img, width, height, x, y, color):
    if 0 <= x < width and 0 <= y < height:
        idx = (y * width + x) * 4
        img[idx:idx + 4] = bytes(color)


def blend_pixel(img, width, height, x, y, color):
    if not (0 <= x < width and 0 <= y < height):
        return
    idx = (y * width + x) * 4
    sa = color[3] / 255.0
    da = img[idx + 3] / 255.0
    out_a = sa + da * (1.0 - sa)
    if out_a <= 0.0:
        return
    for channel in range(3):
        src = color[channel]
        dst = img[idx + channel]
        out = (src * sa + dst * da * (1.0 - sa)) / out_a
        img[idx + channel] = int(round(out))
    img[idx + 3] = int(round(out_a * 255.0))


def fill_rect(img, width, height, x0, y0, w, h, color):
    for y in range(y0, y0 + h):
        for x in range(x0, x0 + w):
            set_pixel(img, width, height, x, y, color)


def draw_text(img, width, height, x, y, text, color, scale=2):
    cursor = x
    for ch in text.upper():
        glyph = FONT_5X7.get(ch, FONT_5X7[" "])
        for gy, line in enumerate(glyph):
            for gx, bit in enumerate(line):
                if bit == "1":
                    fill_rect(img, width, height, cursor + gx * scale, y + gy * scale, scale, scale, color)
        cursor += 6 * scale


def paste_scaled(img, width, height, rows, x0, y0, scale):
    src_size = len(rows)
    for dy in range(src_size * scale):
        sy = dy // scale
        row = rows[sy]
        for dx in range(src_size * scale):
            sx = dx // scale
            si = sx * 4
            color = (row[si], row[si + 1], row[si + 2], row[si + 3])
            if color[3]:
                blend_pixel(img, width, height, x0 + dx, y0 + dy, color)


def make_contact_sheet(rendered):
    scale = CONTACT["scale"]
    cell = SIZE * scale
    margin = CONTACT["margin"]
    gap = CONTACT["gap"]
    width = margin * 2 + cell * 3 + gap * 2
    row_h = CONTACT["row_label_h"] + cell + 8
    height = CONTACT["header_h"] + row_h * 2 + CONTACT["row_gap"] + CONTACT["bottom_margin"]
    img = new_image(width, height, CONTACT["dark_bg"])

    draw_text(img, width, height, margin, 18, "HIT FLASH L3 L4 L5 - 4X", CONTACT["text"], 2)
    fill_rect(img, width, height, margin, 42, width - margin * 2, 2, CONTACT["rule"])

    labels = ("LEVEL 3 BLOOD", "LEVEL 4 POW", "LEVEL 5 HIVE")
    rows_spec = (
        ("DARK", CONTACT["dark_panel"], CONTACT["text"]),
        ("MID", CONTACT["mid_panel"], CONTACT["text_dark"]),
    )
    for row_index, (row_name, panel_color, text_color) in enumerate(rows_spec):
        row_y = CONTACT["header_h"] + row_index * (row_h + CONTACT["row_gap"])
        fill_rect(img, width, height, margin - 8, row_y, width - margin * 2 + 16, row_h, panel_color)
        draw_text(img, width, height, margin, row_y + 4, row_name, text_color, 1)
        for col, level in enumerate(ASSET_ORDER):
            x0 = margin + col * (cell + gap)
            draw_text(img, width, height, x0 + 52, row_y + 4, labels[col], text_color, 1)
            paste_scaled(img, width, height, rendered[level], x0, row_y + CONTACT["row_label_h"], scale)
    return [bytes(img[y * width * 4:(y + 1) * width * 4]) for y in range(height)]


def asset_output_dir(root, level):
    return os.path.join(root, level, "fx")


def build_all(asset_root):
    rendered = {}
    written = []
    for level in ASSET_ORDER:
        rows = render_sprite(BUILDERS[level]())
        rendered[level] = rows
        path = os.path.join(asset_output_dir(asset_root, level), "hit_flash.png")
        write_png(path, rows)
        written.append(path)
    contact_rows = make_contact_sheet(rendered)
    contact_path = os.path.join(asset_output_dir(asset_root, "level3"), "hit_flash_contact.png")
    write_png(contact_path, contact_rows)
    written.append(contact_path)
    return written


def main():
    root = os.environ.get(OUT_ENV) or DEFAULT_ASSET_ROOT
    written = build_all(os.path.abspath(root))
    for path in written:
        print(os.path.relpath(path, os.path.abspath(root)))


if __name__ == "__main__":
    main()
