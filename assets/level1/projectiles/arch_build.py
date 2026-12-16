"""Deterministic side-view projectile sprites for the four evolution proof archetypes.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level1/projectiles/arch_build.py

The sprites are procedural neon raster builds rendered through Blender's image
writer.  They are original designs for Shotty Pew Pew 2 and use the level 1
neon palette rather than any outside game's shapes or effects.
"""
import math
import os
import sys

import bpy
import numpy as np

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
SHARED_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "_shared"))
if SHARED_DIR not in sys.path:
    sys.path.insert(0, SHARED_DIR)
import neon_style  # noqa: E402

OUT_DIR = os.environ.get("ARCH_OUT") or SCRIPT_DIR
PALETTE = neon_style.STYLE["palette"]
TAU = math.tau

ASSETS = {
    "arch_mirror_shard": (64, 64),
    "arch_solar_lance_beam": (256, 32),
    "arch_solar_lance_charge": (128, 128),
    "arch_graviton_well": (256, 256),
    "arch_chrono_echo": (96, 48),
}
CONTACT_SIZE = (1280, 720)


def rgb(name):
    return np.array(PALETTE[name][:3], dtype=np.float32)


def new_canvas(width, height):
    return np.zeros((height, width, 4), dtype=np.float32)


def normalized_coords(width, height):
    """Centred isotropic coordinates: y is roughly [-1, 1], x keeps aspect."""
    scale = (min(width, height) - 1) * 0.5
    xs = (np.arange(width, dtype=np.float32)[None, :] - (width - 1) * 0.5) / scale
    ys = ((height - 1) * 0.5 - np.arange(height, dtype=np.float32)[:, None]) / scale
    return np.broadcast_to(xs, (height, width)), np.broadcast_to(ys, (height, width))


def polygon_mask(width, height, points, xoff=0.0, yoff=0.0, scale=1.0):
    xv, yv = normalized_coords(width, height)
    x = xv / scale - xoff
    y = yv / scale - yoff
    inside = np.zeros((height, width), dtype=bool)
    count = len(points)
    for index in range(count):
        x1, y1 = points[index]
        x2, y2 = points[(index + 1) % count]
        crosses = ((y1 > y) != (y2 > y))
        x_at = (x2 - x1) * (y - y1) / ((y2 - y1) if y2 != y1 else 1.0e-8) + x1
        inside ^= crosses & (x < x_at)
    return inside.astype(np.float32)


def line_mask(width, height, start, end, radius):
    xv, yv = normalized_coords(width, height)
    x1, y1 = start
    x2, y2 = end
    dx, dy = x2 - x1, y2 - y1
    length_sq = max(dx * dx + dy * dy, 1.0e-8)
    t = np.clip(((xv - x1) * dx + (yv - y1) * dy) / length_sq, 0.0, 1.0)
    px = x1 + t * dx
    py = y1 + t * dy
    dist = np.sqrt((xv - px) ** 2 + (yv - py) ** 2)
    soft = max(radius * 0.30, 0.010)
    return np.clip((radius + soft - dist) / soft, 0.0, 1.0).astype(np.float32)


def radial_mask(width, height, radius, xoff=0.0, yoff=0.0, xscale=1.0, softness=0.018):
    xv, yv = normalized_coords(width, height)
    rr = np.sqrt(((xv - xoff) * xscale) ** 2 + (yv - yoff) ** 2)
    return np.clip((radius + softness - rr) / softness, 0.0, 1.0).astype(np.float32)


def box_axis(arr, radius, axis):
    radius = int(max(0, radius))
    if radius == 0:
        return arr.copy()
    out = np.zeros_like(arr, dtype=np.float32)
    size = arr.shape[axis]
    for shift in range(-radius, radius + 1):
        src0 = max(0, -shift)
        src1 = min(size, size - shift)
        dst0 = max(0, shift)
        dst1 = min(size, size + shift)
        if src1 <= src0 or dst1 <= dst0:
            continue
        if axis == 0:
            out[dst0:dst1] += arr[src0:src1]
        else:
            out[:, dst0:dst1] += arr[:, src0:src1]
    return out / float(radius * 2 + 1)


def blur(arr, radius, passes=1):
    result = arr.astype(np.float32, copy=True)
    for _ in range(passes):
        result = box_axis(result, radius, 0)
        result = box_axis(result, radius, 1)
    return result


def paint(canvas, mask, color, opacity):
    """Alpha-composite a constant-colour layer over canvas."""
    source_alpha = np.clip(mask, 0.0, 1.0).astype(np.float32) * float(opacity)
    if not np.any(source_alpha > 0.0):
        return
    dst_alpha = canvas[..., 3]
    out_alpha = source_alpha + dst_alpha * (1.0 - source_alpha)
    safe = np.maximum(out_alpha, 1.0e-6)
    colour = np.asarray(color, dtype=np.float32)
    for channel in range(3):
        canvas[..., channel] = (
            colour[channel] * source_alpha +
            canvas[..., channel] * dst_alpha * (1.0 - source_alpha)
        ) / safe
    canvas[..., 3] = out_alpha


def paint_glow(canvas, mask, color, opacity, radius, passes=2):
    glow = blur(mask, radius, passes)
    paint(canvas, glow, color, opacity)


def write_image(path, arr):
    arr = np.clip(arr, 0.0, 1.0).astype(np.float32)
    img = bpy.data.images.new(os.path.basename(path), width=arr.shape[1], height=arr.shape[0], alpha=True)
    img.pixels.foreach_set(arr.reshape(-1))
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


def image_array(path):
    img = bpy.data.images.load(path, check_existing=False)
    arr = np.empty(len(img.pixels), dtype=np.float32)
    img.pixels.foreach_get(arr)
    arr = arr.reshape((img.size[1], img.size[0], 4)).copy()
    bpy.data.images.remove(img)
    return arr


def resize_nearest(arr, width, height):
    ys = np.linspace(0, arr.shape[0] - 1, height).astype(np.int32)
    xs = np.linspace(0, arr.shape[1] - 1, width).astype(np.int32)
    return arr[ys][:, xs]


def composite(dst, src, xpos, ypos):
    x0, y0 = int(xpos), int(ypos)
    x1, y1 = x0 + src.shape[1], y0 + src.shape[0]
    dx0, dy0 = max(0, x0), max(0, y0)
    dx1, dy1 = min(dst.shape[1], x1), min(dst.shape[0], y1)
    if dx0 >= dx1 or dy0 >= dy1:
        return
    sx0, sy0 = dx0 - x0, dy0 - y0
    src = src[sy0:sy0 + (dy1 - dy0), sx0:sx0 + (dx1 - dx0)]
    region = dst[dy0:dy1, dx0:dx1]
    alpha = src[..., 3:4]
    region[..., :3] = src[..., :3] * alpha + region[..., :3] * (1.0 - alpha)
    region[..., 3:4] = alpha + region[..., 3:4] * (1.0 - alpha)


def crystal_lines(canvas, width, height):
    cyan = rgb("cyan")
    white = rgb("white")
    magenta = rgb("magenta")
    # Facet seams radiating from the centre sell this as one compact crystal cluster.
    seams = [
        ((0.0, 0.0), (0.0, 0.76)),
        ((0.0, 0.0), (0.52, 0.54)),
        ((0.0, 0.0), (0.74, 0.0)),
        ((0.0, 0.0), (0.49, -0.54)),
        ((0.0, 0.0), (0.0, -0.76)),
        ((0.0, 0.0), (-0.51, -0.52)),
        ((0.0, 0.0), (-0.68, 0.0)),
        ((0.0, 0.0), (-0.47, 0.51)),
        ((-0.47, 0.51), (0.52, -0.54)),
        ((-0.51, -0.52), (0.52, 0.54)),
    ]
    for a, b in seams:
        paint(canvas, line_mask(width, height, a, b, 0.035), cyan, 0.72)
    bright = [((0.0, 0.0), (0.52, 0.54)), ((0.0, 0.0), (-0.68, 0.0)),
              ((-0.51, -0.52), (0.52, 0.54))]
    for a, b in bright:
        paint(canvas, line_mask(width, height, a, b, 0.014), white, 0.78)
    # Captured hostile sliver visible inside the mirror shell.
    captive = [(-0.24, -0.08), (0.24, 0.08)]
    paint(canvas, line_mask(width, height, captive[0], captive[1], 0.105), magenta, 0.55)
    paint(canvas, line_mask(width, height, captive[0], captive[1], 0.042), white, 0.72)


def build_mirror_shard():
    width, height = ASSETS["arch_mirror_shard"]
    canvas = new_canvas(width, height)
    cyan, violet, magenta, white = rgb("cyan"), rgb("violet"), rgb("magenta"), rgb("white")

    # The silhouette is intentionally a compact octagonal cluster, not a thin shard:
    # broad enough to read as a captured object in normal horizontal play.
    body = [(-0.66, 0.0), (-0.48, 0.50), (-0.08, 0.73), (0.28, 0.66),
            (0.67, 0.34), (0.73, -0.08), (0.48, -0.54), (0.03, -0.73),
            (-0.45, -0.57)]
    mask = polygon_mask(width, height, body)
    paint_glow(canvas, mask, violet, 0.42, 2, 2)
    paint(canvas, mask, violet, 0.72)

    # Large filled facets keep alpha coverage high while giving crystalline planes.
    facets = [
        ([(0.0, 0.0), (-0.48, 0.50), (-0.08, 0.73)], cyan, 0.38),
        ([(0.0, 0.0), (-0.08, 0.73), (0.28, 0.66), (0.52, 0.54)], white, 0.30),
        ([(0.0, 0.0), (0.52, 0.54), (0.73, -0.08)], cyan, 0.34),
        ([(0.0, 0.0), (0.73, -0.08), (0.48, -0.54)], magenta, 0.28),
        ([(0.0, 0.0), (0.48, -0.54), (0.03, -0.73), (-0.45, -0.57)], cyan, 0.27),
        ([(0.0, 0.0), (-0.45, -0.57), (-0.66, 0.0)], white, 0.24),
        ([(0.0, 0.0), (-0.66, 0.0), (-0.48, 0.50)], magenta, 0.22),
    ]
    for points, colour, alpha in facets:
        paint(canvas, polygon_mask(width, height, points), colour, alpha)

    # Smaller attached prisms remain inside the bounding silhouette and add cluster detail.
    small_prisms = [
        [(-0.31, 0.18), (-0.18, 0.53), (0.02, 0.30)],
        [(0.10, -0.05), (0.49, 0.20), (0.36, -0.18)],
        [(-0.36, -0.16), (-0.06, -0.30), (-0.24, -0.53)],
        [(0.08, 0.13), (0.32, 0.52), (0.42, 0.12)],
    ]
    for index, points in enumerate(small_prisms):
        colour = (cyan, white, magenta, cyan)[index]
        paint(canvas, polygon_mask(width, height, points), colour, 0.40)

    crystal_lines(canvas, width, height)
    rim = []
    for index, point in enumerate(body):
        rim.append((point, body[(index + 1) % len(body)]))
    for a, b in rim:
        paint(canvas, line_mask(width, height, a, b, 0.042), cyan, 0.88)
    for a, b in rim[1:6:2]:
        paint(canvas, line_mask(width, height, a, b, 0.016), white, 0.9)
    paint(canvas, radial_mask(width, height, 0.115), white, 0.95)
    return canvas


def build_solar_lance_beam():
    width, height = ASSETS["arch_solar_lance_beam"]
    canvas = new_canvas(width, height)
    xv, yv = normalized_coords(width, height)
    orange, cyan, magenta, white = rgb("orange"), rgb("cyan"), rgb("magenta"), rgb("white")

    # Three full periods across the width make the body tile horizontally.  The last
    # column is copied exactly after all layers as a belt-and-braces edge contract.
    x01 = np.arange(width, dtype=np.float32)[None, :] / float(width)
    phase = np.broadcast_to(TAU * 3.0 * x01, (height, width))
    modulation = 0.84 + 0.16 * np.cos(phase)
    glow = np.exp(-np.abs(yv) ** 1.55 / 0.34) * modulation
    paint(canvas, glow, orange, 0.42)
    body = np.exp(-np.abs(yv) ** 1.30 / 0.115) * (0.90 + 0.10 * np.cos(phase + 0.65))
    paint(canvas, body, orange, 0.72)
    core = np.exp(-np.abs(yv) ** 1.10 / 0.035)
    paint(canvas, core, white, 0.96)

    edge_top = np.clip(1.0 - np.abs(yv - 0.62) / 0.12, 0.0, 1.0)
    edge_bottom = np.clip(1.0 - np.abs(yv + 0.62) / 0.12, 0.0, 1.0)
    edge_mod = 0.68 + 0.32 * np.cos(phase + math.pi)
    paint(canvas, edge_top * edge_mod, cyan, 0.52)
    paint(canvas, edge_bottom * edge_mod, cyan, 0.52)

    braided = np.abs(((x01 * 3.0 + yv * 0.23) % 1.0) - 0.5)
    filament = np.clip(1.0 - braided / 0.070, 0.0, 1.0) * np.exp(-np.abs(yv) / 0.72)
    paint(canvas, filament, magenta, 0.30)
    hot_filament = np.clip(1.0 - braided / 0.025, 0.0, 1.0) * np.exp(-np.abs(yv) / 0.44)
    paint(canvas, hot_filament, white, 0.34)

    canvas[:, -1, :] = canvas[:, 0, :]
    return canvas


def build_solar_lance_charge():
    width, height = ASSETS["arch_solar_lance_charge"]
    canvas = new_canvas(width, height)
    xv, yv = normalized_coords(width, height)
    orange, magenta, cyan, white = rgb("orange"), rgb("magenta"), rgb("cyan"), rgb("white")
    rr = np.sqrt((xv * 0.90) ** 2 + yv ** 2)
    theta = np.arctan2(yv, xv)
    # A four-point corona, elongated horizontally like the committed firing lane.
    boundary = 0.57 + 0.16 * np.cos(4.0 * theta) + 0.07 * np.cos(8.0 * theta + 0.4)
    flare = np.clip((boundary - rr) / 0.030, 0.0, 1.0)
    paint_glow(canvas, flare, orange, 0.44, 4, 2)
    paint(canvas, flare, orange, 0.70)

    radial_heat = np.clip(1.0 - rr / 0.62, 0.0, 1.0)
    paint(canvas, radial_heat ** 1.5, magenta, 0.30)
    paint(canvas, radial_mask(width, height, 0.31, xscale=0.90, softness=0.025), orange, 0.86)
    paint(canvas, radial_mask(width, height, 0.16, xscale=0.82, softness=0.020), white, 0.98)

    # Lens-like horizontal commitment line and four charging spikes.
    paint(canvas, line_mask(width, height, (-0.91, 0.0), (0.91, 0.0), 0.070), orange, 0.68)
    paint(canvas, line_mask(width, height, (-0.84, 0.0), (0.84, 0.0), 0.024), white, 0.90)
    for angle in (math.pi * 0.5, -math.pi * 0.5):
        end = (math.cos(angle) * 0.72, math.sin(angle) * 0.72)
        paint(canvas, line_mask(width, height, (0.0, 0.0), end, 0.050), orange, 0.58)
        paint(canvas, line_mask(width, height, (0.0, 0.0), end, 0.018), white, 0.68)

    for radius, colour, alpha in ((0.44, cyan, 0.72), (0.69, magenta, 0.46)):
        ring = np.clip(1.0 - np.abs(rr - radius) / 0.018, 0.0, 1.0)
        # Break the rings into arcs so the flare reads as energy rather than a solid shield.
        arc = (np.cos(6.0 * theta + radius * 4.0) > -0.25).astype(np.float32)
        paint(canvas, ring * arc, colour, alpha)
    return canvas


def build_graviton_well():
    width, height = ASSETS["arch_graviton_well"]
    canvas = new_canvas(width, height)
    xv, yv = normalized_coords(width, height)
    violet, cyan, magenta, white = rgb("violet"), rgb("cyan"), rgb("magenta"), rgb("white")
    rr = np.sqrt(xv ** 2 + yv ** 2)
    theta = np.arctan2(yv, xv)

    disk = np.clip((0.76 - rr) / 0.025, 0.0, 1.0)
    paint_glow(canvas, disk, violet, 0.30, 5, 2)
    paint(canvas, disk, np.array((0.006, 0.002, 0.022), dtype=np.float32), 0.74)

    # Three logarithmic inward spiral arms.  They converge toward the black centre,
    # making the gravity direction readable even before animation.
    spiral_phase = theta + 7.5 * np.log(np.maximum(rr, 0.035))
    arm_distance = np.abs(np.sin(spiral_phase * 1.5))
    radial_window = np.clip((0.72 - rr) / 0.05, 0.0, 1.0) * np.clip((rr - 0.12) / 0.08, 0.0, 1.0)
    broad = np.clip(1.0 - arm_distance / 0.34, 0.0, 1.0) * radial_window
    fine = np.clip(1.0 - arm_distance / 0.105, 0.0, 1.0) * radial_window
    paint(canvas, broad, violet, 0.42)
    paint(canvas, fine, cyan, 0.66)
    hot = np.clip(1.0 - arm_distance / 0.035, 0.0, 1.0) * radial_window * np.clip(rr / 0.55, 0.0, 1.0)
    paint(canvas, hot, white, 0.44)

    # Event-horizon rings; the outer ring is dashed into inward ticks.
    for radius, colour, alpha, thickness in ((0.76, cyan, 0.78, 0.018), (0.48, magenta, 0.42, 0.012)):
        ring = np.clip(1.0 - np.abs(rr - radius) / thickness, 0.0, 1.0)
        dashes = (np.cos(theta * 12.0 + radius * 3.0) > -0.20).astype(np.float32)
        paint(canvas, ring * dashes, colour, alpha)

    # Clear dark core, with a violet rim rather than a filled plasma ball.
    hole = np.clip((0.27 - rr) / 0.025, 0.0, 1.0)
    canvas[..., 3] *= (1.0 - hole)
    hole_rim = np.clip(1.0 - np.abs(rr - 0.28) / 0.020, 0.0, 1.0)
    paint(canvas, hole_rim, violet, 0.86)
    paint(canvas, np.clip(1.0 - np.abs(rr - 0.28) / 0.007, 0.0, 1.0), white, 0.48)
    return canvas


def dart_mask(width, height, xoff, yoff, length=1.00, thickness=0.42):
    dart = [(0.50 * length, 0.0), (0.12 * length, thickness * 0.50),
            (-0.39 * length, thickness * 0.34), (-0.52 * length, 0.0),
            (-0.39 * length, -thickness * 0.34), (0.12 * length, -thickness * 0.50)]
    return polygon_mask(width, height, dart, xoff=xoff, yoff=yoff), dart


def build_chrono_echo():
    width, height = ASSETS["arch_chrono_echo"]
    canvas = new_canvas(width, height)
    cyan, violet, magenta, white = rgb("cyan"), rgb("violet"), rgb("magenta"), rgb("white")
    # Three offset temporal copies: old echoes are violet ghosts, the live bolt is cyan.
    echoes = [
        (-0.92, -0.18, violet, 0.34, 0.88, False),
        (-0.27, 0.10, magenta, 0.48, 0.95, False),
        (0.48, 0.0, cyan, 0.82, 1.00, True),
    ]
    for xoff, yoff, colour, alpha, scale, live in echoes:
        mask, dart = dart_mask(width, height, xoff, yoff, scale, 0.40 * scale)
        paint_glow(canvas, mask, colour, alpha * 0.35, 2, 1)
        paint(canvas, mask, colour, alpha)
        shifted = [(x + xoff, y + yoff) for x, y in dart]
        for index, point in enumerate(shifted):
            paint(canvas, line_mask(width, height, point, shifted[(index + 1) % len(shifted)], 0.025),
                  white if live else cyan, 0.35 + alpha * 0.35)
        core = line_mask(width, height,
                         (xoff - 0.30 * scale, yoff), (xoff + 0.34 * scale, yoff), 0.045 * scale)
        paint(canvas, core, white, 0.22 + alpha * 0.50)

    # Short horizontal tick trails are deliberately broken, separating this ghosted
    # bolt silhouette from the continuous solar beam.
    for yoff, x0, x1, colour, alpha in (
            (-0.18, -1.55, -1.23, violet, 0.42),
            (0.10, -0.91, -0.61, magenta, 0.48),
            (0.0, -0.20, 0.10, cyan, 0.60)):
        paint(canvas, line_mask(width, height, (x0, yoff), (x1, yoff), 0.025), colour, alpha)
    return canvas


def build_contact_sheet():
    width, height = CONTACT_SIZE
    canvas = np.zeros((height, width, 4), dtype=np.float32)
    top = np.array(PALETTE["hull"][:3], dtype=np.float32)
    bottom = np.array((0.008, 0.001, 0.028), dtype=np.float32)
    t = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    canvas[..., :3] = bottom * (1.0 - t) + top * t
    canvas[..., 3] = 1.0
    cyan = rgb("cyan")
    magenta = rgb("magenta")
    for x in range(0, width, 80):
        canvas[:, x:x + 1, :3] += cyan * 0.018
    for y in range(0, height, 80):
        canvas[y:y + 1, :, :3] += magenta * 0.018
    canvas[2:5, :, :3] = magenta * 0.62
    canvas[-5:-2, :, :3] = cyan * 0.62

    entries = [
        ("player_ship", os.path.abspath(os.path.join(SCRIPT_DIR, "..", "player", "player_ship.png"))),
        ("bullet_vulcan", os.path.join(SCRIPT_DIR, "bullet_vulcan.png")),
        ("arch_mirror_shard", os.path.join(OUT_DIR, "arch_mirror_shard.png")),
        ("arch_solar_lance_beam", os.path.join(OUT_DIR, "arch_solar_lance_beam.png")),
        ("arch_solar_lance_charge", os.path.join(OUT_DIR, "arch_solar_lance_charge.png")),
        ("arch_graviton_well", os.path.join(OUT_DIR, "arch_graviton_well.png")),
        ("arch_chrono_echo", os.path.join(OUT_DIR, "arch_chrono_echo.png")),
    ]
    cols, rows = 4, 2
    cell_w, cell_h = width // cols, height // rows
    for index, (name, path) in enumerate(entries):
        img = image_array(path)
        col, row = index % cols, index // cols
        cx = col * cell_w + cell_w // 2
        cy = row * cell_h + cell_h // 2
        fit = min((cell_w - 42) / float(img.shape[1]), (cell_h - 48) / float(img.shape[0]), 3.4)
        nw = max(1, int(img.shape[1] * fit))
        nh = max(1, int(img.shape[0] * fit))
        thumb = resize_nearest(img, nw, nh)
        composite(canvas, thumb, cx - nw // 2, cy - nh // 2)
        # A small underline colour-code separates the source reference shots from archetypes.
        underline_y = min(height - 10, cy + nh // 2 + 13)
        colour = cyan if index < 2 else (magenta if name == "arch_mirror_shard" else cyan)
        x0 = max(0, cx - min(cell_w // 3, nw // 2))
        x1 = min(width, cx + min(cell_w // 3, nw // 2))
        canvas[underline_y:underline_y + 3, x0:x1, :3] = colour
    write_image(os.path.join(OUT_DIR, "arch_contact_sheet.png"), canvas)


BUILDERS = {
    "arch_mirror_shard": build_mirror_shard,
    "arch_solar_lance_beam": build_solar_lance_beam,
    "arch_solar_lance_charge": build_solar_lance_charge,
    "arch_graviton_well": build_graviton_well,
    "arch_chrono_echo": build_chrono_echo,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    for name in ASSETS:
        print("[arch_projectiles] rendering " + name, flush=True)
        write_image(os.path.join(OUT_DIR, name + ".png"), BUILDERS[name]())
    build_contact_sheet()
    print("[arch_projectiles] complete", flush=True)


if __name__ == "__main__":
    main()
