"""Procedural ambient foreground particles for level 2, Iron Lattice.

Run from the repository root:
    blender -b -P assets/level2/ambient/build.py

The sprites are deterministic pixel composites made with numpy inside Blender's
Python.  A transparent low-sample Eevee scene and orthographic camera are still
configured for the particle stage; no textures, addons, network access, or
external assets are used.
"""
import math
import os
import struct
import time
import zlib

import bpy
import numpy as np

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
OUT_DIR = os.environ.get("LEVEL2_AMBIENT_OUT") or SCRIPT_DIR

FRAME_COUNT = 8
FRAME_W = 32
FRAME_H = 32
STRIP_W = FRAME_W * FRAME_COUNT
CENTER = (FRAME_W - 1) * 0.5
TAU = math.tau

# Iron Lattice hard-surface palette, matching data/levels/palettes/hardsurface_pixel.tres.
PALETTE = {
    "outline": (4, 8, 15),
    "steel_dark": (30, 43, 58),
    "steel": (87, 108, 128),
    "steel_light": (158, 184, 204),
    "ice": (214, 235, 248),
    "rust_dark": (78, 35, 22),
    "rust": (145, 65, 31),
    "rust_light": (199, 98, 42),
    "ember": (255, 92, 28),
    "orange": (255, 140, 46),
    "hot": (255, 209, 61),
    "white_hot": (255, 244, 184),
    "sheet_dark": (7, 12, 25),
    "sheet_grey": (70, 76, 86),
    "sheet_line": (116, 130, 148),
}

CONFIG = {
    "mote_radii": (3.4, 4.4, 3.8),
    "mote_sizes": (1.75, 1.45, 1.25),
    "mote_alpha": 0.93,
    "flake_points": ((-5.0, -1.8), (-3.1, -4.6), (0.8, -4.0), (5.0, -0.8),
                     (3.2, 3.4), (-0.3, 4.8), (-4.5, 2.8)),
    "flake_noise": 0.22,
    "bolt_radius": 6.7,
    "bolt_inner_radius": 5.55,
    "bolt_core_radius": 2.15,
    "bolt_glow_radius": 13.0,
    "sheet": {
        "width": 1600,
        "height": 900,
        "panel_x": 180,
        "panel_w": 1360,
        "rows": (42, 342, 642),
        "group_h": 224,
        "scale1_y": 22,
        "scale4_y": 74,
        "glyph_scale": 5,
    },
}

GLYPHS = {
    "A": ("01110", "10001", "10001", "11111", "10001", "10001", "10001"),
    "B": ("11110", "10001", "10001", "11110", "10001", "10001", "11110"),
    "C": ("01111", "10000", "10000", "10000", "10000", "10000", "01111"),
    "1": ("00100", "01100", "00100", "00100", "00100", "00100", "01110"),
    "4": ("00010", "00110", "01010", "10010", "11111", "00010", "00010"),
    "X": ("10001", "01010", "00100", "00100", "00100", "01010", "10001"),
}


def configure_blender_stage():
    """Set the deterministic transparent ortho stage required by the asset contract."""
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE_NEXT"
    scene.render.resolution_x = FRAME_W
    scene.render.resolution_y = FRAME_H
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    scene.render.film_transparent = True
    scene.view_settings.view_transform = "Standard"
    if hasattr(scene, "eevee"):
        scene.eevee.taa_render_samples = 1
    bpy.ops.object.camera_add(location=(0.0, -16.0, 0.0), rotation=(math.pi * 0.5, 0.0, 0.0))
    cam = bpy.context.object
    cam.name = "ambient_ortho_particle_camera"
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = float(FRAME_W)
    cam.data.clip_start = 0.01
    cam.data.clip_end = 100.0
    scene.camera = cam


def rgba_canvas(width=FRAME_W, height=FRAME_H):
    return np.zeros((height, width, 4), dtype=np.float32)


def blend_rgba(dst, src):
    sa = src[..., 3:4]
    da = dst[..., 3:4]
    out_a = sa + da * (1.0 - sa)
    denom = np.maximum(out_a, 1e-6)
    dst[..., :3] = (src[..., :3] * sa + dst[..., :3] * da * (1.0 - sa)) / denom
    dst[..., 3:4] = out_a


def blend_mask(dst, mask, color, alpha=1.0, noise=0.0, salt=0):
    h, w = mask.shape
    yy, xx = np.mgrid[0:h, 0:w]
    grain = hash_noise(xx, yy, salt) - 0.5
    shade = 1.0 + noise * grain + 0.08 * ((CENTER - yy) / FRAME_H)
    src = np.zeros((h, w, 4), dtype=np.float32)
    rgb = np.array(color, dtype=np.float32) / 255.0
    src[..., :3] = np.clip(rgb * shade[..., None], 0.0, 1.0)
    src[..., 3] = mask * alpha
    blend_rgba(dst, src)


def hash_noise(xx, yy, salt):
    vals = np.sin(xx * 127.1 + yy * 311.7 + salt * 74.7) * 43758.5453123
    return vals - np.floor(vals)


def polygon_mask(points, width=FRAME_W, height=FRAME_H, samples=3):
    yy, xx = np.mgrid[0:height, 0:width]
    acc = np.zeros((height, width), dtype=np.float32)
    count = float(samples * samples)
    for sy in range(samples):
        for sx in range(samples):
            px = xx + (sx + 0.5) / samples
            py = yy + (sy + 0.5) / samples
            inside = np.zeros((height, width), dtype=bool)
            for i in range(len(points)):
                x1, y1 = points[i]
                x2, y2 = points[(i + 1) % len(points)]
                crosses = ((y1 > py) != (y2 > py))
                xhit = (x2 - x1) * (py - y1) / (y2 - y1 + 1e-9) + x1
                inside ^= crosses & (px < xhit)
            acc += inside.astype(np.float32)
    return acc / count


def disk_mask(cx, cy, radius, width=FRAME_W, height=FRAME_H):
    yy, xx = np.mgrid[0:height, 0:width]
    dist = np.sqrt((xx + 0.5 - cx) ** 2 + (yy + 0.5 - cy) ** 2)
    return np.clip(radius + 0.5 - dist, 0.0, 1.0)


def radial_glow_mask(cx, cy, radius, width=FRAME_W, height=FRAME_H):
    yy, xx = np.mgrid[0:height, 0:width]
    dist = np.sqrt((xx + 0.5 - cx) ** 2 + (yy + 0.5 - cy) ** 2) / radius
    return np.clip(1.0 - dist, 0.0, 1.0) ** 2


def segment_mask(x1, y1, x2, y2, width, frame_w=FRAME_W, frame_h=FRAME_H):
    yy, xx = np.mgrid[0:frame_h, 0:frame_w]
    px = xx + 0.5
    py = yy + 0.5
    dx = x2 - x1
    dy = y2 - y1
    length_sq = max(dx * dx + dy * dy, 1e-6)
    t = np.clip(((px - x1) * dx + (py - y1) * dy) / length_sq, 0.0, 1.0)
    dist = np.sqrt((px - (x1 + t * dx)) ** 2 + (py - (y1 + t * dy)) ** 2)
    return np.clip(width * 0.5 + 0.5 - dist, 0.0, 1.0)


def rotate_points(points, angle, cx=CENTER + 0.5, cy=CENTER + 0.5, scale=1.0):
    ca = math.cos(angle)
    sa = math.sin(angle)
    return [(cx + (x * ca - y * sa) * scale, cy + (x * sa + y * ca) * scale) for x, y in points]


def diamond_points(cx, cy, radius):
    return [(cx, cy - radius), (cx + radius, cy), (cx, cy + radius), (cx - radius, cy)]


def draw_mote(canvas, cx, cy, radius, salt):
    blend_mask(canvas, polygon_mask(diamond_points(cx, cy, radius + 0.85)), PALETTE["outline"], 0.96)
    blend_mask(canvas, polygon_mask(diamond_points(cx, cy, radius)), PALETTE["steel_light"], 0.88, 0.10, salt)
    core = polygon_mask(diamond_points(cx + radius * 0.18, cy - radius * 0.18, max(0.7, radius * 0.46)))
    blend_mask(canvas, core, PALETTE["hot"], 0.88)


def frame_ambient_a(frame):
    canvas = rgba_canvas()
    phase = TAU * frame / FRAME_COUNT
    for idx, radius in enumerate(CONFIG["mote_radii"]):
        angle = phase + idx * TAU / 3.0
        cx = CENTER + 0.5 + math.cos(angle) * radius
        cy = CENTER + 0.5 + math.sin(angle) * radius * 0.78
        draw_mote(canvas, cx, cy, CONFIG["mote_sizes"][idx], 20 + idx)
    # A near-centre grain makes the cluster readable even at 1x.
    cx = CENTER + 0.5 + math.cos(phase * 2.0) * 0.55
    cy = CENTER + 0.5 + math.sin(phase * 2.0) * 0.45
    draw_mote(canvas, cx, cy, 1.15, 40)
    return canvas


def frame_ambient_b(frame):
    canvas = rgba_canvas()
    angle = TAU * frame / FRAME_COUNT
    flicker = 0.90 + 0.10 * math.cos(TAU * frame / FRAME_COUNT)
    base = tuple(int(c * flicker) for c in PALETTE["rust"])
    outer = rotate_points(CONFIG["flake_points"], angle, scale=1.18)
    inner = rotate_points(CONFIG["flake_points"], angle)
    blend_mask(canvas, polygon_mask(outer), PALETTE["outline"], 0.98)
    blend_mask(canvas, polygon_mask(inner), base, 0.96, CONFIG["flake_noise"], 70 + frame)

    center_local = (0.0, 0.0)
    center_rot = rotate_points([center_local], angle)[0]
    local = CONFIG["flake_points"]
    for idx in (0, 2, 4):
        tri_local = [center_local, local[idx], local[(idx + 1) % len(local)]]
        tri = rotate_points(tri_local, angle)
        shade = PALETTE["rust_dark"] if idx != 2 else PALETTE["rust_light"]
        blend_mask(canvas, polygon_mask(tri), shade, 0.43, 0.08, 90 + idx)

    glint = rotate_points([(1.1, -3.0), (4.1, -0.7)], angle)
    blend_mask(canvas, segment_mask(*glint[0], *glint[1], 1.05), PALETTE["orange"], 0.84)
    chip = rotate_points([(-2.8, 1.8)], angle)[0]
    blend_mask(canvas, disk_mask(chip[0], chip[1], 1.0), PALETTE["steel"], 0.72)
    return canvas


def frame_ambient_c(frame):
    canvas = rgba_canvas()
    cx = CENTER + 0.5
    cy = CENTER + 0.5 + math.sin(TAU * frame / FRAME_COUNT) * 0.45
    pulse = 0.82 + 0.18 * math.cos(TAU * frame / FRAME_COUNT)
    angle = math.pi * frame / FRAME_COUNT

    glow = radial_glow_mask(cx, cy, CONFIG["bolt_glow_radius"])
    blend_mask(canvas, glow, PALETTE["orange"], 0.24 * pulse)
    blend_mask(canvas, disk_mask(cx, cy, CONFIG["bolt_radius"]), PALETTE["outline"], 0.98)
    blend_mask(canvas, disk_mask(cx, cy, CONFIG["bolt_inner_radius"]), PALETTE["steel_dark"], 0.98, 0.16, 130)

    rust_arc = []
    for step in range(7):
        a = angle + math.pi * 0.12 + step * math.pi / 8.0
        rust_arc.append((cx + math.cos(a) * 5.25, cy + math.sin(a) * 5.25))
    rust_arc.append((cx, cy))
    blend_mask(canvas, polygon_mask(rust_arc), PALETTE["rust"], 0.66, 0.11, 140)

    length = 4.4
    dx = math.cos(angle) * length
    dy = math.sin(angle) * length
    blend_mask(canvas, segment_mask(cx - dx, cy - dy, cx + dx, cy + dy, 1.75), PALETTE["outline"], 0.94)
    perpendicular = angle + math.pi * 0.5
    hx = math.cos(perpendicular) * 0.55
    hy = math.sin(perpendicular) * 0.55
    blend_mask(canvas, segment_mask(cx - dx + hx, cy - dy + hy, cx + dx + hx, cy + dy + hy, 0.65),
               PALETTE["steel_light"], 0.70)

    blend_mask(canvas, disk_mask(cx, cy, CONFIG["bolt_core_radius"]), PALETTE["ember"], 0.95)
    blend_mask(canvas, disk_mask(cx - 0.35, cy - 0.55, 1.15), PALETTE["hot"], 0.92 * pulse)
    blend_mask(canvas, disk_mask(cx - 0.75, cy - 1.05, 0.55), PALETTE["white_hot"], 0.92)

    # Two ember grains trail in a cyclic path, suggesting a hot bolt drifting downward.
    for idx, side in enumerate((1.0, -1.0)):
        trail_a = angle + side * 2.15
        tx = cx + math.cos(trail_a) * (7.8 + idx)
        ty = cy + math.sin(trail_a) * (5.7 + idx * 0.8)
        draw_mote(canvas, tx, ty, 0.88 - idx * 0.12, 170 + idx)
    return canvas


def finish_strip(frames):
    arr = np.concatenate(frames, axis=1)
    arr[:, :, :3] = np.clip(arr[:, :, :3], 0.0, 1.0)
    arr[:, :, 3] = np.clip(arr[:, :, 3], 0.0, 1.0)
    out = np.rint(arr * 255.0).astype(np.uint8)
    out[0, 0, 3] = out[0, -1, 3] = out[-1, 0, 3] = out[-1, -1, 3] = 0
    return out


def write_png(path, arr):
    height, width = arr.shape[:2]
    raw = b"".join(b"\x00" + arr[y].tobytes() for y in range(height))

    def chunk(kind, body):
        return struct.pack(">I", len(body)) + kind + body + struct.pack(">I", zlib.crc32(kind + body) & 0xffffffff)

    ihdr = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    data = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")
    with open(path, "wb") as handle:
        handle.write(data)


def alpha_over(dst, src, x0, y0):
    h, w = src.shape[:2]
    region = dst[y0:y0 + h, x0:x0 + w].astype(np.float32) / 255.0
    overlay = src.astype(np.float32) / 255.0
    blend_rgba(region, overlay)
    dst[y0:y0 + h, x0:x0 + w] = np.rint(region * 255.0).astype(np.uint8)


def fill_rect(dst, x0, y0, x1, y1, color):
    dst[y0:y1, x0:x1, :3] = color
    dst[y0:y1, x0:x1, 3] = 255


def draw_glyph(dst, glyph, x0, y0, scale, color):
    rows = GLYPHS[glyph]
    for gy, row in enumerate(rows):
        for gx, bit in enumerate(row):
            if bit == "1":
                fill_rect(dst, x0 + gx * scale, y0 + gy * scale,
                          x0 + (gx + 1) * scale, y0 + (gy + 1) * scale, color)


def draw_label(dst, text, x0, y0, scale, color):
    xx = x0
    for ch in text:
        if ch in GLYPHS:
            draw_glyph(dst, ch, xx, y0, scale, color)
        xx += 6 * scale


def contact_sheet(strips):
    cfg = CONFIG["sheet"]
    width = cfg["width"]
    height = cfg["height"]
    sheet = np.zeros((height, width, 4), dtype=np.uint8)
    fill_rect(sheet, 0, 0, width, height, (3, 6, 14))

    panel_x = cfg["panel_x"]
    panel_w = cfg["panel_w"]
    split_x = panel_x + panel_w // 2
    for row_index, row_y in enumerate(cfg["rows"]):
        group_h = cfg["group_h"]
        fill_rect(sheet, panel_x, row_y, split_x, row_y + group_h, PALETTE["sheet_dark"])
        fill_rect(sheet, split_x, row_y, panel_x + panel_w, row_y + group_h, PALETTE["sheet_grey"])

        # Quiet lattice texture keeps the review panels in the Iron Lattice idiom.
        for lx in range(panel_x + 20, panel_x + panel_w, 72):
            fill_rect(sheet, lx, row_y + 6, lx + 2, row_y + group_h - 6, (16, 24, 39))
        for ly in range(row_y + 18, row_y + group_h, 52):
            fill_rect(sheet, panel_x + 8, ly, panel_x + panel_w - 8, ly + 2, (22, 31, 48))
        fill_rect(sheet, split_x - 1, row_y, split_x + 1, row_y + group_h, PALETTE["sheet_line"])
        for x0, y0, x1, y1 in ((panel_x, row_y, panel_x + panel_w, row_y + 2),
                               (panel_x, row_y + group_h - 2, panel_x + panel_w, row_y + group_h),
                               (panel_x, row_y, panel_x + 2, row_y + group_h),
                               (panel_x + panel_w - 2, row_y, panel_x + panel_w, row_y + group_h)):
            fill_rect(sheet, x0, y0, x1, y1, PALETTE["sheet_line"])

        strip = strips[row_index]
        y1x = row_y + cfg["scale1_y"]
        x_dark = panel_x + panel_w // 4 - STRIP_W // 2
        x_grey = split_x + panel_w // 4 - STRIP_W // 2
        alpha_over(sheet, strip, x_dark, y1x)
        alpha_over(sheet, strip, x_grey, y1x)

        zoom = np.repeat(np.repeat(strip, 4, axis=0), 4, axis=1)
        x4 = panel_x + (panel_w - zoom.shape[1]) // 2
        y4 = row_y + cfg["scale4_y"]
        alpha_over(sheet, zoom, x4, y4)

        glyph_y = row_y + 86
        draw_label(sheet, chr(ord("A") + row_index), 54, glyph_y, cfg["glyph_scale"], PALETTE["hot"])
        draw_label(sheet, "1X", 54, row_y + 18, 3, PALETTE["ice"])
        draw_label(sheet, "4X", 54, row_y + 142, 3, PALETTE["ice"])
    return sheet


def build_all():
    started = time.time()
    configure_blender_stage()
    builders = (
        ("ambient_a_strip.png", frame_ambient_a),
        ("ambient_b_strip.png", frame_ambient_b),
        ("ambient_c_strip.png", frame_ambient_c),
    )
    strips = []
    for filename, frame_builder in builders:
        frames = [frame_builder(frame) for frame in range(FRAME_COUNT)]
        strip = finish_strip(frames)
        write_png(os.path.join(OUT_DIR, filename), strip)
        strips.append(strip)
        print("[art_amb_l2] wrote %s (%dx%d)" % (filename, strip.shape[1], strip.shape[0]), flush=True)
    sheet = contact_sheet(strips)
    write_png(os.path.join(OUT_DIR, "contact_sheet.png"), sheet)
    print("[art_amb_l2] wrote contact_sheet.png (%dx%d)" % (sheet.shape[1], sheet.shape[0]), flush=True)
    print("[art_amb_l2] completed in %.2fs" % (time.time() - started), flush=True)


if __name__ == "__main__":
    os.makedirs(OUT_DIR, exist_ok=True)
    build_all()
