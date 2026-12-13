"""Generate multi-pose damaged battle strips for the five Level 2 bosses.

Reads each boss's existing pose-0 hard-surface pixel art from assets/level2/,
leaves pose 0 pixel-for-pixel unchanged, and synthesizes damaged later poses
strictly on the native 4x4 pixel grid (crisp opaque pixels, zero blur):
  - Dented and cracked armor plates with sheared steel highlights
  - Missing armor cutouts revealing dark interior ribs and exposed wiring
  - Scorch marks, bright pixel sparks, and crisp pixel-art smoke plumes
  - Same silhouette, scale, and weak-point core position so hitboxes fit

Outputs:
  - assets/level2/boss_<name>.png (multi-pose horizontal strip, RGBA 8-bit)
  - assets/level1/extras/boss_<name>.png (byte-identical copy)
  - assets/level2/boss_poses_contact.png (contact sheet of every boss pose)

Run from the repository root:
    python3 assets/level2/build_boss_poses.py
"""
import os
import random
import shutil
import struct
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
LEVEL2_DIR = os.environ.get("LEVEL2_OUT", HERE)
L1_EXTRAS_DIR = os.path.join(ROOT, "assets", "level1", "extras")

CELL = 4  # Native hard-surface pixel block size (4x4 px per logical texel)
EDGE_MARGIN_CELLS = 3  # Keep smoke/sparks well clear of frame borders/corners

# Hard-surface pixel damage palette (RGBA 8-bit, opaque)
PAL = {
    "outline": (12, 16, 24, 255),
    "chassis_dark": (18, 24, 34, 255),
    "chassis_mid": (32, 42, 56, 255),
    "rib": (62, 76, 94, 255),
    "sheared_hi": (158, 180, 200, 255),
    "dent_dark": (24, 34, 46, 255),
    "wire_copper": (236, 122, 34, 255),
    "wire_cyan": (44, 198, 236, 255),
    "wire_red": (214, 48, 56, 255),
    "spark_white": (255, 248, 186, 255),
    "spark_gold": (255, 206, 56, 255),
    "spark_orange": (255, 118, 28, 255),
    "vent_hot": (255, 140, 32, 255),
    "vent_core": (255, 232, 112, 255),
    "smoke_out": (16, 20, 28, 255),
    "smoke_dark": (42, 48, 60, 255),
    "smoke_mid": (74, 82, 96, 255),
    "smoke_hi": (112, 122, 138, 255),
    "soot": (24, 22, 28, 255),
}

# Data-driven boss specifications: exact single-frame size, phase count, names, RNG seed.
BOSS_SPECS = (
    {
        "key": "boss_gatekeeper",
        "frame_size": (384, 256),
        "poses": 3,
        "phases": ("Lock", "Sweep", "Overdrive"),
        "seed": 2101,
        "breaches_p1": 4,
        "breaches_p2": 4,
        "smoke_p1": 2,
        "smoke_p2": 3,
    },
    {
        "key": "boss_dreadnought",
        "frame_size": (512, 256),
        "poses": 3,
        "phases": ("Broadside", "Flak", "Finale"),
        "seed": 2202,
        "breaches_p1": 5,
        "breaches_p2": 5,
        "smoke_p1": 2,
        "smoke_p2": 4,
    },
    {
        "key": "boss_overseer",
        "frame_size": (320, 320),
        "poses": 3,
        "phases": ("Gaze", "Cross", "Storm"),
        "seed": 2303,
        "breaches_p1": 4,
        "breaches_p2": 4,
        "smoke_p1": 2,
        "smoke_p2": 3,
    },
    {
        "key": "boss_seraph_engine",
        "frame_size": (384, 288),
        "poses": 3,
        "phases": ("Halo", "Wings", "Judgement"),
        "seed": 2404,
        "breaches_p1": 4,
        "breaches_p2": 5,
        "smoke_p1": 2,
        "smoke_p2": 3,
    },
    {
        "key": "boss_hive_mother",
        "frame_size": (288, 224),
        "poses": 2,
        "phases": ("Spores", "Lash"),
        "seed": 2505,
        "breaches_p1": 5,
        "breaches_p2": 0,
        "smoke_p1": 3,
        "smoke_p2": 0,
    },
)

SHEET_BG = (14, 17, 22, 255)
SHEET_PANEL = (22, 27, 36, 255)
SHEET_BORDER = (58, 72, 92, 255)
SHEET_TEXT = (226, 234, 244, 255)
SHEET_ACCENT = (255, 168, 52, 255)

# Minimal 5x7 pixel bitmap font for contact-sheet labels.
FONT_5X7 = {
    "A": ("01110", "10001", "10001", "11111", "10001", "10001", "10001"),
    "B": ("11110", "10001", "10001", "11110", "10001", "10001", "11110"),
    "C": ("01110", "10001", "10000", "10000", "10000", "10001", "01110"),
    "D": ("11100", "10010", "10001", "10001", "10001", "10010", "11100"),
    "E": ("11111", "10000", "10000", "11110", "10000", "10000", "11111"),
    "F": ("11111", "10000", "10000", "11110", "10000", "10000", "10000"),
    "G": ("01110", "10001", "10000", "10111", "10001", "10001", "01110"),
    "H": ("10001", "10001", "10001", "11111", "10001", "10001", "10001"),
    "I": ("01110", "00100", "00100", "00100", "00100", "00100", "01110"),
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
    "_": ("00000", "00000", "00000", "00000", "00000", "00000", "11111"),
    "-": ("00000", "00000", "00000", "11111", "00000", "00000", "00000"),
    ":": ("00000", "00100", "00100", "00000", "00100", "00100", "00000"),
    "(": ("00010", "00100", "01000", "01000", "01000", "00100", "00010"),
    ")": ("01000", "00100", "00010", "00010", "00010", "00100", "01000"),
    " ": ("00000", "00000", "00000", "00000", "00000", "00000", "00000"),
}


def read_png_rgba(path):
    """Read an 8-bit non-interlaced RGBA PNG into (w, h, list_of_row_bytes)."""
    with open(path, "rb") as f:
        data = f.read()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError("not a PNG: " + path)
    pos, idat = 8, []
    w = h = depth = ctype = interlace = None
    while pos < len(data):
        (n,) = struct.unpack(">I", data[pos:pos + 4])
        typ = data[pos + 4:pos + 8]
        body = data[pos + 8:pos + 8 + n]
        pos += 12 + n
        if typ == b"IHDR":
            w, h, depth, ctype, _, _, interlace = struct.unpack(">IIBBBBB", body)
        elif typ == b"IDAT":
            idat.append(body)
        elif typ == b"IEND":
            break
    if w is None or ctype != 6 or depth != 8 or interlace != 0:
        raise ValueError(f"expected 8-bit RGBA PNG at {path}, got {w}x{h} d={depth} c={ctype}")
    stride = w * 4
    raw = zlib.decompress(b"".join(idat))
    rows = []
    prev = bytearray(stride)
    idx = 0
    for _ in range(h):
        ft = raw[idx]
        line = bytearray(raw[idx + 1:idx + 1 + stride])
        idx += 1 + stride
        if ft == 1:
            for x in range(4, stride):
                line[x] = (line[x] + line[x - 4]) & 255
        elif ft == 2:
            for x in range(stride):
                line[x] = (line[x] + prev[x]) & 255
        elif ft == 3:
            for x in range(stride):
                left = line[x - 4] if x >= 4 else 0
                line[x] = (line[x] + ((left + prev[x]) >> 1)) & 255
        elif ft == 4:
            for x in range(stride):
                a = line[x - 4] if x >= 4 else 0
                b = prev[x]
                c = prev[x - 4] if x >= 4 else 0
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                pr = a if (pa <= pb and pa <= pc) else (b if pb <= pc else c)
                line[x] = (line[x] + pr) & 255
        rows.append(bytes(line))
        prev = line
    return w, h, rows


def write_png_rgba(path, w, h, rows):
    """Write (w, h, rows) as an 8-bit RGBA PNG."""
    def chunk(tag, payload):
        crc = zlib.crc32(tag + payload) & 0xFFFFFFFF
        return struct.pack(">I", len(payload)) + tag + payload + struct.pack(">I", crc)

    raw = bytearray()
    for r in rows:
        raw.append(0)  # Filter type 0 (None)
        raw.extend(r)
    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    data = (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", ihdr)
        + chunk(b"IDAT", zlib.compress(bytes(raw), 6))
        + chunk(b"IEND", b"")
    )
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(data)


def rows_to_grid(rows, w, h):
    """Downsample a 4x4-aligned RGBA image to a (gh, gw) grid of (r,g,b,a) tuples."""
    gw, gh = w // CELL, h // CELL
    grid = []
    for cy in range(gh):
        row = rows[cy * CELL]
        line = []
        for cx in range(gw):
            o = cx * CELL * 4
            line.append((row[o], row[o + 1], row[o + 2], row[o + 3]))
        grid.append(line)
    return grid


def grid_to_rows(grid):
    """Upsample a (gh, gw) cell grid back to 4x4 crisp RGBA pixel rows."""
    gh = len(grid)
    gw = len(grid[0])
    rows = []
    for cy in range(gh):
        row_buf = bytearray(gw * CELL * 4)
        for cx, (r, g, b, a) in enumerate(grid[cy]):
            px = bytes((r, g, b, a)) * CELL
            o = cx * CELL * 4
            row_buf[o:o + CELL * 4] = px
        row_bytes = bytes(row_buf)
        for _ in range(CELL):
            rows.append(row_bytes)
    return rows


def clone_grid(grid):
    return [list(row) for row in grid]


def compute_edge_distance(grid):
    """BFS Manhattan distance in cells from transparent pixels (0 = transparent)."""
    gh, gw = len(grid), len(grid[0])
    dist = [[999] * gw for _ in range(gh)]
    queue = []
    for y in range(gh):
        for x in range(gw):
            if grid[y][x][3] < 128:
                dist[y][x] = 0
                queue.append((x, y))
    head = 0
    while head < len(queue):
        x, y = queue[head]
        head += 1
        d = dist[y][x] + 1
        for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
            if 0 <= nx < gw and 0 <= ny < gh and dist[ny][nx] > d:
                dist[ny][nx] = d
                queue.append((nx, ny))
    return dist


def find_core_mask(grid):
    """Protect glowing core pixels near the center band so weak points stay crisp."""
    gh, gw = len(grid), len(grid[0])
    # Collect warm/hot glowing pixels in the central region of the sprite
    hot = []
    for y in range(gh):
        for x in range(gw):
            r, g, b, a = grid[y][x]
            if a >= 128 and r >= 210 and g >= 135 and b <= 180:
                if abs(y - gh * 0.5) <= gh * 0.25 and gw * 0.2 <= x <= gw * 0.8:
                    hot.append((x, y))
    protected = [[False] * gw for _ in range(gh)]
    if hot:
        cx = sum(p[0] for p in hot) / len(hot)
        cy = sum(p[1] for p in hot) / len(hot)
        pr = max(5, min(gw, gh) // 10)
        for y in range(gh):
            for x in range(gw):
                if (x - cx) ** 2 + (y - cy) ** 2 <= pr * pr:
                    protected[y][x] = True
    return protected


def blend_soot(rgba, strength):
    """Darken an opaque armor cell toward charcoal soot."""
    r, g, b, a = rgba
    if a < 128:
        return rgba
    sr, sg, sb, _ = PAL["soot"]
    inv = 1.0 - strength
    return (
        int(r * inv + sr * strength),
        int(g * inv + sg * strength),
        int(b * inv + sb * strength),
        255,
    )


def pick_breach_centers(dist, protected, count, rng, existing, min_dist_from_edge=4, min_sep=10):
    """Select well-spaced interior hull cells for armor breaches."""
    gh, gw = len(dist), len(dist[0])
    candidates = []
    for y in range(EDGE_MARGIN_CELLS, gh - EDGE_MARGIN_CELLS):
        for x in range(EDGE_MARGIN_CELLS, gw - EDGE_MARGIN_CELLS):
            if dist[y][x] >= min_dist_from_edge and not protected[y][x]:
                candidates.append((x, y))
    if not candidates:
        for y in range(EDGE_MARGIN_CELLS, gh - EDGE_MARGIN_CELLS):
            for x in range(EDGE_MARGIN_CELLS, gw - EDGE_MARGIN_CELLS):
                if dist[y][x] >= 3 and not protected[y][x]:
                    candidates.append((x, y))
    rng.shuffle(candidates)
    chosen = []
    all_pts = list(existing)
    for sep in (min_sep, max(6, min_sep - 3), 4):
        for cx, cy in candidates:
            if len(chosen) >= count:
                break
            if all((cx - ox) ** 2 + (cy - oy) ** 2 >= sep * sep for ox, oy in all_pts):
                chosen.append((cx, cy))
                all_pts.append((cx, cy))
        if len(chosen) >= count:
            break
    return chosen


def carve_breach(grid, dist, protected, cx, cy, rx, ry, rng, severe=False):
    """Carve a missing-armor plate breach with sheared rim, ribs, wiring, and scorching."""
    gh, gw = len(grid), len(grid[0])
    # Deterministic irregular angular cutout
    breach_cells = set()
    for y in range(max(1, cy - ry - 1), min(gh - 1, cy + ry + 2)):
        for x in range(max(1, cx - rx - 1), min(gw - 1, cx + rx + 2)):
            if dist[y][x] < 2 or protected[y][x]:
                continue
            dx = (x - cx) / max(1.0, float(rx))
            dy = (y - cy) / max(1.0, float(ry))
            # Chunky octagonal/jagged plate shape
            jitter = rng.uniform(-0.18, 0.18)
            if (dx * dx + dy * dy) + jitter <= 1.0:
                breach_cells.add((x, y))

    if not breach_cells:
        return

    # 1. Scorch surrounding hull armor
    scorch_r = max(rx, ry) + (3 if severe else 2)
    for y in range(max(0, cy - scorch_r), min(gh, cy + scorch_r + 1)):
        for x in range(max(0, cx - scorch_r), min(gw, cx + scorch_r + 1)):
            if (x, y) in breach_cells or dist[y][x] < 2 or protected[y][x]:
                continue
            d = ((x - cx) ** 2 + (y - cy) ** 2) ** 0.5
            if d <= scorch_r:
                s = max(0.15, (1.0 - d / (scorch_r + 0.5)) * (0.68 if severe else 0.48))
                grid[y][x] = blend_soot(grid[y][x], s)

    # 2. Sheared armor rim around the breach
    for x, y in breach_cells:
        for dx, dy in ((-1, 0), (0, -1)):
            nx, ny = x + dx, y + dy
            if (nx, ny) not in breach_cells and 0 <= nx < gw and 0 <= ny < gh:
                if dist[ny][nx] >= 2 and not protected[ny][nx]:
                    grid[ny][nx] = PAL["outline"]
        for dx, dy in ((1, 0), (0, 1)):
            nx, ny = x + dx, y + dy
            if (nx, ny) not in breach_cells and 0 <= nx < gw and 0 <= ny < gh:
                if dist[ny][nx] >= 2 and not protected[ny][nx]:
                    grid[ny][nx] = PAL["sheared_hi"]

    # 3. Fill recessed interior with dark bulkhead and structural ribs
    rib_stride = 2 if severe else 3
    for x, y in breach_cells:
        if (x - cx) % rib_stride == 0 and abs(y - cy) <= ry:
            grid[y][x] = PAL["rib"]
        elif (x + y) % 3 == 0:
            grid[y][x] = PAL["chassis_mid"]
        else:
            grid[y][x] = PAL["chassis_dark"]

    # 4. Exposed wiring crossing the breach cavity
    wire_colors = [PAL["wire_copper"], PAL["wire_cyan"], PAL["wire_red"]]
    rng.shuffle(wire_colors)
    num_wires = 3 if severe else 2
    for wi in range(num_wires):
        wcol = wire_colors[wi % len(wire_colors)]
        wy = cy + wi - (num_wires // 2)
        for x in range(cx - rx, cx + rx + 1):
            yy = wy + ((x + wi) % 2)
            if (x, yy) in breach_cells:
                grid[yy][x] = wcol

    # 5. Overheated glowing interior vent on severe breaches
    if severe:
        for dx, dy in ((0, 0), (1, 0), (0, 1)):
            pt = (cx + dx, cy + dy)
            if pt in breach_cells:
                grid[pt[1]][pt[0]] = PAL["vent_core"] if (dx == 0 and dy == 0) else PAL["vent_hot"]


def draw_cracks_and_dents(grid, dist, protected, centers, rng, severe=False):
    """Draw jagged armor cracks radiating from breaches and localized metal dents."""
    gh, gw = len(grid), len(grid[0])
    for cx, cy in centers:
        rays = 3 if severe else 2
        for _ in range(rays):
            x, y = cx, cy
            dx = rng.choice((-1, 1))
            dy = rng.choice((-1, 0, 1))
            steps = rng.randint(6, 12 if severe else 9)
            for _ in range(steps):
                x += dx if rng.random() < 0.75 else 0
                y += dy if rng.random() < 0.65 else rng.choice((-1, 0, 1))
                if not (1 <= x < gw - 1 and 1 <= y < gh - 1):
                    break
                if dist[y][x] < 2 or protected[y][x]:
                    break
                grid[y][x] = PAL["outline"]
                if dist[y][x + 1] >= 2 and not protected[y][x + 1] and rng.random() < 0.55:
                    grid[y][x + 1] = PAL["sheared_hi"]

    # Scattered armor plate dents (dark recessed pixel + rim highlight)
    dent_count = 14 if severe else 8
    for _ in range(dent_count):
        x = rng.randint(EDGE_MARGIN_CELLS, gw - EDGE_MARGIN_CELLS - 2)
        y = rng.randint(EDGE_MARGIN_CELLS, gh - EDGE_MARGIN_CELLS - 2)
        if dist[y][x] >= 3 and not protected[y][x]:
            grid[y][x] = PAL["dent_dark"]
            if dist[y][x + 1] >= 3 and not protected[y][x + 1]:
                grid[y][x + 1] = PAL["dent_dark"]
            if dist[y + 1][x + 1] >= 2 and not protected[y + 1][x + 1]:
                grid[y + 1][x + 1] = PAL["sheared_hi"]


def draw_sparks(grid, centers, rng, severe=False):
    """Draw crisp pixel-art spark bursts shooting from damaged wiring."""
    gh, gw = len(grid), len(grid[0])
    for cx, cy in centers:
        if not (EDGE_MARGIN_CELLS <= cx < gw - EDGE_MARGIN_CELLS and
                EDGE_MARGIN_CELLS <= cy < gh - EDGE_MARGIN_CELLS):
            continue
        sx = cx + rng.choice((-1, 0, 1))
        sy = cy + rng.choice((-1, 0, 1))
        grid[sy][sx] = PAL["spark_white"]
        offsets = [(-1, 0), (1, 0), (0, -1), (0, 1)]
        if severe:
            offsets += [(-2, -1), (2, -1), (-1, -2), (2, 1), (-2, 1)]
        else:
            offsets += [(-1, -1), (1, 1)]
        for dx, dy in offsets:
            nx, ny = sx + dx, sy + dy
            if (EDGE_MARGIN_CELLS <= nx < gw - EDGE_MARGIN_CELLS and
                    EDGE_MARGIN_CELLS <= ny < gh - EDGE_MARGIN_CELLS):
                dist_sq = dx * dx + dy * dy
                if dist_sq <= 1:
                    grid[ny][nx] = PAL["spark_gold"]
                elif rng.random() < 0.72:
                    grid[ny][nx] = PAL["spark_orange"]


def draw_smoke_plumes(grid, centers, count, rng, severe=False):
    """Draw crisp opaque pixel-art smoke puffs trailing upward from breaches."""
    gh, gw = len(grid), len(grid[0])
    chosen = centers[:count]
    for cx, cy in chosen:
        puffs = 4 if severe else 3
        for pi in range(puffs):
            px = cx - pi * rng.randint(1, 2) + rng.choice((-1, 0, 1))
            py = cy - (pi + 1) * 2
            pr = 1 if pi == 0 else (2 if pi < puffs - 1 else 1)
            if severe and pi == 1:
                pr = 2
            puff_cells = set()
            for y in range(py - pr, py + pr + 1):
                for x in range(px - pr, px + pr + 1):
                    if not (EDGE_MARGIN_CELLS <= x < gw - EDGE_MARGIN_CELLS and
                            EDGE_MARGIN_CELLS <= y < gh - EDGE_MARGIN_CELLS):
                        continue
                    if (x - px) ** 2 + (y - py) ** 2 <= pr * pr + 0.5:
                        puff_cells.add((x, y))
            # Crisp 1-cell outline around smoke puff
            for x, y in puff_cells:
                for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    nx, ny = x + dx, y + dy
                    if ((nx, ny) not in puff_cells and
                            EDGE_MARGIN_CELLS <= nx < gw - EDGE_MARGIN_CELLS and
                            EDGE_MARGIN_CELLS <= ny < gh - EDGE_MARGIN_CELLS and
                            grid[ny][nx][3] < 128):
                        grid[ny][nx] = PAL["smoke_out"]
            # Fill puff with stepped pixel shading
            for x, y in puff_cells:
                if y < py:
                    grid[y][x] = PAL["smoke_hi"]
                elif y == py:
                    grid[y][x] = PAL["smoke_mid"]
                else:
                    grid[y][x] = PAL["smoke_dark"]


def build_damaged_poses(pose0_rows, spec):
    """Return list of pose row-lists: [pose0, pose1, (pose2)]."""
    fw, fh = spec["frame_size"]
    poses = spec["poses"]
    rng = random.Random(spec["seed"])

    base_grid = rows_to_grid(pose0_rows, fw, fh)
    dist = compute_edge_distance(base_grid)
    protected = find_core_mask(base_grid)

    # Pose 1: noticeable battle damage (breaches, exposed wiring, cracks, sparks, smoke)
    grid1 = clone_grid(base_grid)
    p1_centers = pick_breach_centers(
        dist, protected, spec["breaches_p1"], rng, existing=[], min_dist_from_edge=4, min_sep=11
    )
    for cx, cy in p1_centers:
        carve_breach(grid1, dist, protected, cx, cy, rng.randint(2, 3), rng.randint(2, 3), rng, severe=False)
    draw_cracks_and_dents(grid1, dist, protected, p1_centers, rng, severe=False)
    draw_smoke_plumes(grid1, p1_centers, spec["smoke_p1"], rng, severe=False)
    draw_sparks(grid1, p1_centers[:max(2, len(p1_centers) - 1)], rng, severe=False)

    result = [pose0_rows, grid_to_rows(grid1)]
    if poses == 2:
        return result

    # Pose 2: heavy critical damage building on Pose 1
    grid2 = clone_grid(grid1)
    p2_new = pick_breach_centers(
        dist, protected, spec["breaches_p2"], rng, existing=p1_centers, min_dist_from_edge=3, min_sep=9
    )
    # Expand existing breaches + carve new severe breaches
    for cx, cy in p1_centers:
        carve_breach(grid2, dist, protected, cx, cy, rng.randint(3, 4), rng.randint(3, 4), rng, severe=True)
    for cx, cy in p2_new:
        carve_breach(grid2, dist, protected, cx, cy, rng.randint(3, 5), rng.randint(2, 4), rng, severe=True)
    all_centers = p1_centers + p2_new
    draw_cracks_and_dents(grid2, dist, protected, all_centers, rng, severe=True)
    draw_smoke_plumes(grid2, p2_new + p1_centers, spec["smoke_p2"], rng, severe=True)
    draw_sparks(grid2, all_centers, rng, severe=True)

    result.append(grid_to_rows(grid2))
    return result


def load_pose0(path, fw, fh, poses):
    """Load pose 0 from existing single-frame PNG or leftmost frame of an existing strip."""
    w, h, rows = read_png_rgba(path)
    if h != fh or w not in (fw, fw * poses):
        raise ValueError(f"{path}: unexpected size {w}x{h}, expected {fw}x{fh} or {fw * poses}x{fh}")
    if w == fw:
        return rows
    stride = fw * 4
    return [r[:stride] for r in rows]


def stitch_strip(pose_list):
    """Horizontally concatenate pose row-lists into one strip."""
    fh = len(pose_list[0])
    strip_rows = []
    for y in range(fh):
        strip_rows.append(b"".join(p[y] for p in pose_list))
    return strip_rows


def draw_rect(buf, bw, bh, x0, y0, w, h, color):
    r, g, b, a = color
    px = bytes((r, g, b, a))
    for y in range(max(0, y0), min(bh, y0 + h)):
        row = buf[y]
        for x in range(max(0, x0), min(bw, x0 + w)):
            o = x * 4
            row[o:o + 4] = px


def draw_text(buf, bw, bh, x, y, text, color, scale=2):
    cx = x
    for ch in text.upper():
        glyph = FONT_5X7.get(ch, FONT_5X7[" "])
        for gy, bits in enumerate(glyph):
            for gx, bit in enumerate(bits):
                if bit == "1":
                    draw_rect(buf, bw, bh, cx + gx * scale, y + gy * scale, scale, scale, color)
        cx += 6 * scale


def blit_rgba(buf, bw, bh, dx, dy, rows, sw, sh):
    for y in range(sh):
        ty = dy + y
        if not (0 <= ty < bh):
            continue
        dst = buf[ty]
        src = rows[y]
        for x in range(sw):
            tx = dx + x
            if not (0 <= tx < bw):
                continue
            so = x * 4
            sa = src[so + 3]
            if sa == 0:
                continue
            do = tx * 4
            if sa == 255:
                dst[do:do + 4] = src[so:so + 4]
            else:
                inv = 255 - sa
                dst[do] = (src[so] * sa + dst[do] * inv) // 255
                dst[do + 1] = (src[so + 1] * sa + dst[do + 1] * inv) // 255
                dst[do + 2] = (src[so + 2] * sa + dst[do + 2] * inv) // 255
                dst[do + 3] = 255


def build_contact_sheet(rendered):
    """Compose assets/level2/boss_poses_contact.png showing every boss and every pose."""
    pad = 24
    header_h = 56
    label_h = 30
    row_gap = 20

    max_strip_w = max(spec["frame_size"][0] * spec["poses"] for spec in BOSS_SPECS)
    sheet_w = max_strip_w + pad * 2 + 16
    sheet_h = header_h + pad
    for spec in BOSS_SPECS:
        sheet_h += label_h + spec["frame_size"][1] + 16 + row_gap
    sheet_h += pad

    bg_row = bytes(SHEET_BG) * sheet_w
    buf = [bytearray(bg_row) for _ in range(sheet_h)]

    draw_text(buf, sheet_w, sheet_h, pad, 18, "LEVEL 2 BOSS POSES - HARD-SURFACE PIXEL", SHEET_ACCENT, scale=3)

    y = header_h + pad
    for spec in BOSS_SPECS:
        key = spec["key"]
        fw, fh = spec["frame_size"]
        poses = spec["poses"]
        sw = fw * poses
        panel_w = sw + 16
        panel_h = label_h + fh + 16

        draw_rect(buf, sheet_w, sheet_h, pad - 2, y - 2, panel_w + 4, panel_h + 4, SHEET_BORDER)
        draw_rect(buf, sheet_w, sheet_h, pad, y, panel_w, panel_h, SHEET_PANEL)

        title = f"{key}  {sw}x{fh}  ({poses} POSES)"
        draw_text(buf, sheet_w, sheet_h, pad + 8, y + 8, title, SHEET_TEXT, scale=2)

        pose_list = rendered[key]
        for pi, prows in enumerate(pose_list):
            px = pad + 8 + pi * fw
            py = y + label_h + 4
            if pi > 0:
                draw_rect(buf, sheet_w, sheet_h, px - 1, py, 2, fh, SHEET_BORDER)
            blit_rgba(buf, sheet_w, sheet_h, px, py, prows, fw, fh)
            phase_label = f"P{pi}: {spec['phases'][pi]}"
            draw_text(buf, sheet_w, sheet_h, px + 6, py + fh - 16, phase_label, SHEET_ACCENT, scale=2)

        y += panel_h + row_gap

    out_path = os.path.join(LEVEL2_DIR, "boss_poses_contact.png")
    write_png_rgba(out_path, sheet_w, sheet_h, [bytes(r) for r in buf])
    print(f"wrote {out_path} ({sheet_w}x{sheet_h})", flush=True)


def main():
    rendered = {}
    for spec in BOSS_SPECS:
        key = spec["key"]
        fw, fh = spec["frame_size"]
        poses = spec["poses"]
        l2_path = os.path.join(LEVEL2_DIR, key + ".png")
        l1_path = os.path.join(L1_EXTRAS_DIR, key + ".png")

        pose0 = load_pose0(l2_path, fw, fh, poses)
        pose_list = build_damaged_poses(pose0, spec)
        strip_rows = stitch_strip(pose_list)
        strip_w = fw * poses

        write_png_rgba(l2_path, strip_w, fh, strip_rows)
        os.makedirs(L1_EXTRAS_DIR, exist_ok=True)
        shutil.copyfile(l2_path, l1_path)
        rendered[key] = pose_list
        print(f"wrote {key}.png ({strip_w}x{fh}, {poses} poses) + copied to level1/extras", flush=True)

    build_contact_sheet(rendered)


if __name__ == "__main__":
    main()
