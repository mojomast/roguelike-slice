#!/usr/bin/env python3
"""Grade Crimson Vein set pieces, boss arches, and enemy bullets.

Shifts muddy grey and brown toward deep red, maroon, and bone ivory, paints
stylized sinew into the set pieces, and gives enemy bullets an ivory core with
a dark maroon rim so they read on red. Alpha on the boss layers is unchanged,
so the clear play lane stays clear. Run once from the repo root:

    python3 assets/level3/grade_gore.py
"""
import math
import os
import struct
import zlib

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
LEVEL3 = os.path.join(ROOT, "assets", "level3")


def read_png(path):
    with open(path, "rb") as handle:
        data = handle.read()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError("not a png: " + path)
    pos = 8
    width = height = None
    idat = []
    while pos < len(data):
        (length,) = struct.unpack(">I", data[pos:pos + 4])
        kind = data[pos + 4:pos + 8]
        body = data[pos + 8:pos + 8 + length]
        pos += 12 + length
        if kind == b"IHDR":
            width, height, depth, ctype, _, _, interlace = struct.unpack(">IIBBBBB", body)
            if depth != 8 or ctype != 6 or interlace != 0:
                raise ValueError("need 8-bit RGBA: " + path)
        elif kind == b"IDAT":
            idat.append(body)
        elif kind == b"IEND":
            break
    raw = zlib.decompress(b"".join(idat))
    stride = width * 4
    rows = []
    prev = bytearray(stride)
    index = 0
    for _y in range(height):
        filt = raw[index]
        line = bytearray(raw[index + 1:index + 1 + stride])
        index += 1 + stride
        if filt == 1:
            for x in range(4, stride):
                line[x] = (line[x] + line[x - 4]) & 255
        elif filt == 2:
            for x in range(stride):
                line[x] = (line[x] + prev[x]) & 255
        elif filt == 3:
            for x in range(stride):
                left = line[x - 4] if x >= 4 else 0
                line[x] = (line[x] + ((left + prev[x]) >> 1)) & 255
        elif filt == 4:
            for x in range(stride):
                a = line[x - 4] if x >= 4 else 0
                b = prev[x]
                c = prev[x - 4] if x >= 4 else 0
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                pr = a if (pa <= pb and pa <= pc) else (b if pb <= pc else c)
                line[x] = (line[x] + pr) & 255
        elif filt != 0:
            raise ValueError("bad filter %s in %s" % (filt, path))
        rows.append(line)
        prev = line
    return width, height, rows


def write_png(path, width, height, rows):
    raw = bytearray()
    for row in rows:
        raw.append(0)
        raw.extend(row)
    chunk_data = zlib.compress(bytes(raw), 6)
    def chunk(kind, payload):
        return struct.pack(">I", len(payload)) + kind + payload + struct.pack(">I", zlib.crc32(kind + payload) & 0xFFFFFFFF)
    header = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    with open(path, "wb") as handle:
        handle.write(b"\x89PNG\r\n\x1a\n")
        handle.write(chunk(b"IHDR", header))
        handle.write(chunk(b"IDAT", chunk_data))
        handle.write(chunk(b"IEND", b""))


def grade_color(r, g, b, a):
    """Map grey and muddy brown onto deep red or bone ivory. Keep value."""
    if a < 8:
        return r, g, b, a
    mx = max(r, g, b)
    if mx == 0:
        return r, g, b, a
    mn = min(r, g, b)
    sat = (mx - mn) / float(mx)
    # Bile-gold lights stay. They are the small saturated accents, not the arches.
    if sat >= 0.55 and r > 180 and g > 140 and b < 120:
        return r, g, b, a
    # Already a saturated crimson.
    if sat >= 0.5 and r > g * 1.45 and r > b * 1.45:
        return r, g, b, a
    # Rose-grey and muddy brown: green or blue still close to red.
    muddy = sat < 0.55 and max(g, b) > r * 0.45
    if muddy or sat < 0.28:
        if mx / 255.0 > 0.72:
            return mx, int(mx * 0.90), int(mx * 0.74), a
        return mx, int(mx * 0.14), int(mx * 0.09), a
    return r, g, b, a


def paint_sinew(r, g, b, a, x, y):
    if a < 28:
        return r, g, b, a
    fiber = 0.5 + 0.5 * math.sin(x * 0.42 + math.sin(y * 0.2) * 2.1)
    if fiber > 0.8:
        return int(r * 0.52), int(g * 0.32 + 4), int(b * 0.3), a
    if fiber < 0.1:
        return min(255, int(r * 1.08)), min(255, int(g * 0.85 + 10)), int(b * 0.65), a
    return r, g, b, a


def grade_rows(rows, width, height, sinew):
    out = []
    for y, row in enumerate(rows):
        line = bytearray(row)
        for x in range(width):
            o = x * 4
            r, g, b, a = grade_color(row[o], row[o + 1], row[o + 2], row[o + 3])
            if sinew:
                r, g, b, a = paint_sinew(r, g, b, a, x, y)
            line[o] = r
            line[o + 1] = g
            line[o + 2] = b
            line[o + 3] = a
        out.append(line)
    return out


def hang_drips(rows, width, height):
    """A few stylized drips under opaque masses. Corners stay clear."""
    for x in range(2, width - 2, 7):
        bottom = -1
        for y in range(height - 2, 1, -1):
            if rows[y][x * 4 + 3] > 40:
                bottom = y
                break
        if bottom < 0 or bottom > height - 8:
            continue
        length = 6 + (x % 5)
        for i in range(length):
            y = bottom + 1 + i
            if y >= height - 1:
                break
            o = x * 4
            if y in (0, height - 1) or x in (0, width - 1):
                continue
            rows[y][o] = 150
            rows[y][o + 1] = 12
            rows[y][o + 2] = 18
            rows[y][o + 3] = 210 if i < length - 1 else 180
        tip = min(height - 2, bottom + length)
        if tip > bottom:
            o = x * 4
            rows[tip][o] = 190
            rows[tip][o + 1] = 24
            rows[tip][o + 2] = 28
            rows[tip][o + 3] = 220


def grade_bullet(rows, width, height):
    opaque = [[rows[y][x * 4 + 3] > 24 for x in range(width)] for y in range(height)]
    out = [bytearray(row) for row in rows]
    for y in range(height):
        for x in range(width):
            if not opaque[y][x]:
                continue
            edge = False
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    yy = y + dy
                    xx = x + dx
                    if yy < 0 or xx < 0 or yy >= height or xx >= width or not opaque[yy][xx]:
                        edge = True
            o = x * 4
            alpha = rows[y][o + 3]
            if edge:
                out[y][o:o + 4] = bytes((78, 6, 14, alpha))
            else:
                value = max(rows[y][o], rows[y][o + 1], rows[y][o + 2]) / 255.0
                if value > 0.72:
                    out[y][o:o + 4] = bytes((255, 236, 186, alpha))
                else:
                    out[y][o:o + 4] = bytes((255, int(148 + 80 * value), int(36 + 24 * value), alpha))
    return out


def seal_edges(rows):
    for row in rows:
        row[-4:] = row[:4]


def grade_file(path, sinew=False, drips=False, bullet=False, seal=False):
    width, height, rows = read_png(path)
    if bullet:
        rows = grade_bullet(rows, width, height)
    else:
        rows = grade_rows(rows, width, height, sinew)
        if drips:
            hang_drips(rows, width, height)
        if seal:
            seal_edges(rows)
    write_png(path, width, height, rows)
    print("graded", os.path.relpath(path, ROOT))


def main():
    # The shipped PNGs are already graded. Running this again stacks sinew,
    # drips, and the bullet rim, so it stays opt-in.
    #   LEVEL3_GRADE=pieces|boss|bullets|all python3 assets/level3/grade_gore.py
    only = os.environ.get("LEVEL3_GRADE", "")
    if only == "":
        print("set LEVEL3_GRADE=pieces|boss|bullets|all to grade source art")
        return
    if only == "all":
        only = ""
    if only in ("", "pieces"):
        for name in ("bone_arch", "vein_cluster", "heart_valve", "blood_fall", "pus_bubble"):
            grade_file(os.path.join(LEVEL3, "setpieces", name + ".png"), sinew=True, drips=True)
    if only in ("", "boss"):
        for name in ("far", "mid", "near"):
            grade_file(os.path.join(LEVEL3, "boss_bg", name + ".png"), seal=True)
    if only in ("", "bullets"):
        for name in (
            "bullet_enemy_round",
            "bullet_enemy_violet",
            "bullet_enemy_needle",
            "bullet_enemy_big",
            "bullet_enemy_curve",
        ):
            grade_file(os.path.join(LEVEL3, name + ".png"), bullet=True)


if __name__ == "__main__":
    main()
