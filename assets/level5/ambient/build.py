"""Procedural ambient foreground particles for Level 5: Hive Forge.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level5/ambient/build.py

The sprites are modeled as flat biomech polygons and rendered through Blender's
Workbench engine with an orthographic camera and transparent film. Numpy is used
only for deterministic glow compositing, strip assembly and the contact sheet.
"""
import binascii
import math
import os
import struct
import tempfile
import zlib

import bpy
import numpy as np

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
OUT_DIR = os.environ.get("LEVEL5_AMBIENT_OUT") or SCRIPT_DIR

FRAME_COUNT = 8
FRAME_SIZE = 32
STRIP_WIDTH = FRAME_COUNT * FRAME_SIZE
TAU = math.tau
PX = 2.0 / FRAME_SIZE
SEED = 5205

ASSETS = {
    "ambient_a": {
        "filename": "ambient_a_strip.png",
        "builder": "mote",
        "glow_color": (1.00, 0.48, 0.08),
        "glow_radius": 1,
        "glow_strength": 0.30,
    },
    "ambient_b": {
        "filename": "ambient_b_strip.png",
        "builder": "fleck",
        "glow_color": (1.00, 0.62, 0.12),
        "glow_radius": 1,
        "glow_strength": 0.38,
    },
    "ambient_c": {
        "filename": "ambient_c_strip.png",
        "builder": "spore",
        "glow_color": (1.00, 0.66, 0.10),
        "glow_radius": 2,
        "glow_strength": 0.72,
    },
}
ASSET_ORDER = ("ambient_a", "ambient_b", "ambient_c")
CONTACT_SHEET = {
    "filename": "contact_sheet.png",
    "size": (1600, 900),
    "base": (0.010, 0.025, 0.020),
    "dark_panel": (0.018, 0.045, 0.036),
    "grey_panel": (0.390, 0.390, 0.360),
    "panel_line": (0.12, 0.48, 0.40),
    "border": (0.82, 0.46, 0.10),
    "title": (1.00, 0.74, 0.16),
    "label": (0.80, 0.95, 0.82),
    "dim": (0.25, 0.78, 0.64),
}

# Palette sampled from the Hive Forge level set: amber honeycombs, bone ash,
# charred gunmetal outlines and small teal coolant glints.
PALETTE = {
    "outline": (0.055, 0.070, 0.060),
    "ash_dark": (0.28, 0.27, 0.23),
    "ash_mid": (0.56, 0.50, 0.41),
    "bone_light": (0.89, 0.84, 0.72),
    "amber_deep": (0.68, 0.18, 0.03),
    "amber": (1.00, 0.46, 0.06),
    "honey": (1.00, 0.74, 0.16),
    "hot": (1.00, 0.96, 0.72),
    "teal": (0.16, 0.78, 0.65),
    "teal_dark": (0.05, 0.32, 0.28),
}

MOTE = {
    "drift_x": 1.15 * PX,
    "drift_y": 0.85 * PX,
    "outline_radius": 3.20 * PX,
    "body_radius": 2.55 * PX,
    "core_radius": 1.20 * PX,
    "pulse": 0.075,
}
FLECK = {
    "drift_x": 0.95 * PX,
    "drift_y": 0.70 * PX,
    "pulse": 0.055,
    "rock": 0.08,
    "outline_scale": 1.16,
    "shape": (
        (5.0 * PX, 0.0),
        (2.0 * PX, 1.65 * PX),
        (-3.5 * PX, 1.15 * PX),
        (-5.0 * PX, 0.0),
        (-2.0 * PX, -1.65 * PX),
        (3.5 * PX, -1.15 * PX),
    ),
    "inlay": (
        (3.1 * PX, 0.0),
        (0.7 * PX, 0.55 * PX),
        (-2.7 * PX, 0.38 * PX),
        (-3.1 * PX, 0.0),
        (-0.7 * PX, -0.55 * PX),
        (2.7 * PX, -0.38 * PX),
    ),
}
SPORE = {
    "drift_x": 0.70 * PX,
    "drift_y": 0.55 * PX,
    "pulse": 0.065,
    "turn": 0.16,
    "outline_radius": 7.05 * PX,
    "body_radius": 6.20 * PX,
    "membrane_radius": 1.25 * PX,
    "membrane_orbit": 3.55 * PX,
    "core_outline_radius": 2.25 * PX,
    "core_radius": 1.55 * PX,
    "core_orbit": 0.72 * PX,
}

FONT_5X7 = {
    "A": ("01110", "10001", "10001", "11111", "10001", "10001", "10001"),
    "B": ("11110", "10001", "10001", "11110", "10001", "10001", "11110"),
    "C": ("01111", "10000", "10000", "10000", "10000", "10000", "01111"),
    "D": ("11110", "10001", "10001", "10001", "10001", "10001", "11110"),
    "E": ("11111", "10000", "10000", "11110", "10000", "10000", "11111"),
    "F": ("11111", "10000", "10000", "11110", "10000", "10000", "10000"),
    "G": ("01111", "10000", "10000", "10111", "10001", "10001", "01110"),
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
    "9": ("01110", "10001", "10001", "01111", "00001", "00001", "01110"),
    "-": ("00000", "00000", "00000", "11111", "00000", "00000", "00000"),
    "_": ("00000", "00000", "00000", "00000", "00000", "00000", "11111"),
    ":": ("00000", "00100", "00100", "00000", "00100", "00100", "00000"),
    "(": ("00010", "00100", "01000", "01000", "01000", "00100", "00010"),
    ")": ("01000", "00100", "00010", "00010", "00010", "00100", "01000"),
    " ": ("00000", "00000", "00000", "00000", "00000", "00000", "00000"),
}


def srgb_channel_to_linear(value):
    if value <= 0.04045:
        return value / 12.92
    return ((value + 0.055) / 1.055) ** 2.4


def make_material(name, rgb):
    mat = bpy.data.materials.get("ambient_" + name)
    if mat is None:
        mat = bpy.data.materials.new("ambient_" + name)
    mat.diffuse_color = tuple(srgb_channel_to_linear(c) for c in rgb) + (1.0,)
    return mat


def init_scene():
    scene = bpy.context.scene
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "FLAT"
    scene.display.shading.color_type = "MATERIAL"
    scene.display.shading.show_shadows = False
    scene.display.shading.show_cavity = False
    scene.display.shading.show_object_outline = False
    scene.display.render_aa = "5"
    scene.render.resolution_x = FRAME_SIZE
    scene.render.resolution_y = FRAME_SIZE
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"
    scene.view_settings.exposure = 0.0
    scene.view_settings.gamma = 1.0

    cam_data = bpy.data.cameras.new("ambient_ortho_camera")
    cam = bpy.data.objects.new("ambient_ortho_camera", cam_data)
    bpy.context.collection.objects.link(cam)
    cam.location = (0.0, 0.0, 5.0)
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = 2.0
    scene.camera = cam
    return scene, cam


def clear_particles(camera):
    for obj in list(bpy.data.objects):
        if obj != camera:
            bpy.data.objects.remove(obj, do_unlink=True)
    for mesh in list(bpy.data.meshes):
        bpy.data.meshes.remove(mesh)


def regular_poly(radius, sides, rotation=0.0):
    return [
        (radius * math.cos(rotation + TAU * i / sides),
         radius * math.sin(rotation + TAU * i / sides))
        for i in range(sides)
    ]


def transform(points, center, angle=0.0, scale=1.0):
    ca = math.cos(angle)
    sa = math.sin(angle)
    cx, cy = center
    return [
        (cx + scale * (x * ca - y * sa), cy + scale * (x * sa + y * ca))
        for x, y in points
    ]


def add_poly(name, points, material, z):
    mesh = bpy.data.meshes.new(name + "_mesh")
    mesh.from_pydata([(x, y, z) for x, y in points], [], [tuple(range(len(points)))])
    mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def add_shape(prefix, local_points, center, angle, scale, material, z):
    add_poly(prefix, transform(local_points, center, angle, scale), material, z)


def build_mote(frame, mats):
    phase = frame / float(FRAME_COUNT)
    wave = TAU * phase
    center = (MOTE["drift_x"] * math.cos(wave), MOTE["drift_y"] * math.sin(wave))
    scale = 1.0 + MOTE["pulse"] * math.sin(wave + 0.45)
    angle = (TAU / 6.0) * phase + 0.06 * math.sin(wave)
    sides = 6

    add_shape("mote_outline", regular_poly(MOTE["outline_radius"], sides, math.pi / 6.0),
              center, angle, scale, mats["outline"], 0.00)
    add_shape("mote_body", regular_poly(MOTE["body_radius"], sides, math.pi / 6.0),
              center, angle, scale, mats["amber"], 0.01)
    add_shape("mote_core", regular_poly(MOTE["core_radius"], sides, math.pi / 6.0),
              center, angle, scale, mats["hot"], 0.02)
    glint = ((0.65 * PX, 0.0), (0.0, 0.45 * PX), (-0.65 * PX, 0.0), (0.0, -0.45 * PX))
    glint_center = (center[0] - 0.55 * PX, center[1] + 0.70 * PX)
    add_shape("mote_glint", glint, glint_center, angle, scale, mats["bone_light"], 0.03)


def build_fleck(frame, mats):
    phase = frame / float(FRAME_COUNT)
    wave = TAU * phase
    center = (FLECK["drift_x"] * math.cos(wave), FLECK["drift_y"] * math.sin(wave))
    scale = 1.0 + FLECK["pulse"] * math.sin(wave + 0.70)
    angle = math.pi * phase + FLECK["rock"] * math.sin(wave)

    add_shape("fleck_outline", FLECK["shape"], center, angle,
              scale * FLECK["outline_scale"], mats["outline"], 0.00)
    add_shape("fleck_body", FLECK["shape"], center, angle, scale, mats["ash_mid"], 0.01)
    add_shape("fleck_inlay", FLECK["inlay"], center, angle, scale, mats["amber_deep"], 0.02)
    ember = regular_poly(0.82 * PX, 6, math.pi / 6.0)
    add_shape("fleck_ember", ember, center, angle, scale, mats["honey"], 0.03)
    glint = regular_poly(0.52 * PX, 4, math.pi / 4.0)
    for idx, sx in enumerate((-2.65 * PX, 2.65 * PX)):
        local_center = (center[0] + sx * math.cos(angle), center[1] + sx * math.sin(angle))
        add_shape("fleck_teal_%d" % idx, glint, local_center, angle, scale, mats["teal"], 0.04)


def build_spore(frame, mats):
    phase = frame / float(FRAME_COUNT)
    wave = TAU * phase
    center = (SPORE["drift_x"] * math.cos(wave), SPORE["drift_y"] * math.sin(wave))
    scale = 1.0 + SPORE["pulse"] * math.sin(wave)
    angle = SPORE["turn"] * math.sin(wave + 0.35)
    sides = 8

    add_shape("spore_outline", regular_poly(SPORE["outline_radius"], sides, math.pi / 8.0),
              center, angle, scale, mats["outline"], 0.00)
    add_shape("spore_body", regular_poly(SPORE["body_radius"], sides, math.pi / 8.0),
              center, angle, scale, mats["amber_deep"], 0.01)
    inner = regular_poly(4.55 * PX, sides, math.pi / 8.0)
    add_shape("spore_honey", inner, center, angle, scale, mats["amber"], 0.02)

    membrane = regular_poly(SPORE["membrane_radius"], 5, math.pi / 2.0)
    for idx, membrane_angle in enumerate((math.pi / 2.0, math.pi * 7.0 / 6.0, math.pi * 11.0 / 6.0)):
        a = angle + membrane_angle
        mc = (center[0] + math.cos(a) * SPORE["membrane_orbit"] * scale,
              center[1] + math.sin(a) * SPORE["membrane_orbit"] * scale)
        mat = mats["teal"] if idx == 0 else mats["teal_dark"]
        add_shape("spore_membrane_%d" % idx, membrane, mc, a, scale, mat, 0.03)

    highlight = ((1.0 * PX, 0.55 * PX), (-0.35 * PX, 1.15 * PX), (-1.35 * PX, 0.25 * PX),
                 (-0.55 * PX, -0.35 * PX), (0.75 * PX, -0.30 * PX))
    hc = (center[0] - 1.35 * PX * scale, center[1] + 1.35 * PX * scale)
    add_shape("spore_highlight", highlight, hc, angle, scale, mats["bone_light"], 0.04)

    core_angle = wave
    core_center = (center[0] + math.cos(core_angle) * SPORE["core_orbit"],
                   center[1] + math.sin(core_angle) * SPORE["core_orbit"])
    add_shape("spore_core_outline", regular_poly(SPORE["core_outline_radius"], 6, math.pi / 6.0),
              core_center, -angle, scale, mats["outline"], 0.05)
    add_shape("spore_core", regular_poly(SPORE["core_radius"], 6, math.pi / 6.0),
              core_center, -angle, scale, mats["hot"], 0.06)


def render_frame(scene, camera, builder, frame, mats, temp_dir, serial):
    clear_particles(camera)
    if builder == "mote":
        build_mote(frame, mats)
    elif builder == "fleck":
        build_fleck(frame, mats)
    else:
        build_spore(frame, mats)
    path = os.path.join(temp_dir, "frame_%03d.png" % serial)
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    image = bpy.data.images.load(path, check_existing=False)
    width, height = image.size
    arr = np.array(image.pixels[:], dtype=np.float32).reshape((height, width, 4))
    bpy.data.images.remove(image)
    return arr[::-1].copy()


def box_blur(channel, radius):
    if radius <= 0:
        return channel.copy()
    h, w = channel.shape
    padded = np.pad(channel, radius, mode="constant")
    out = np.zeros_like(channel, dtype=np.float32)
    kernel = 2 * radius + 1
    for dy in range(kernel):
        for dx in range(kernel):
            out += padded[dy:dy + h, dx:dx + w]
    return out / float(kernel * kernel)


def add_soft_glow(rgba, color, radius, strength):
    alpha = rgba[:, :, 3]
    halo = box_blur(box_blur(alpha, radius), radius)
    halo_alpha = np.clip(halo * strength, 0.0, 1.0)
    base_a = alpha[:, :, None]
    add_a = halo_alpha[:, :, None] * (1.0 - base_a)
    out_a = np.clip(base_a + add_a, 0.0, 1.0)
    glow_rgb = np.array(color, dtype=np.float32).reshape((1, 1, 3))
    numerator = rgba[:, :, :3] * base_a + glow_rgb * add_a
    out_rgb = numerator / np.maximum(out_a, 1.0e-6)
    out = np.concatenate((out_rgb, out_a), axis=2)
    out[out_a[:, :, 0] <= 0.0, :3] = 0.0
    return np.clip(out, 0.0, 1.0)


def as_rgba8(arr):
    out = np.clip(arr * 255.0 + 0.5, 0.0, 255.0).astype(np.uint8)
    clear = out[:, :, 3] == 0
    out[clear, 0:3] = 0
    return out


def png_chunk(kind, body):
    return struct.pack(">I", len(body)) + kind + body + struct.pack(">I", binascii.crc32(kind + body) & 0xffffffff)


def write_png(path, rgba8):
    h, w = rgba8.shape[:2]
    header = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    raw = b"".join(b"\x00" + rgba8[y].tobytes() for y in range(h))
    data = (b"\x89PNG\r\n\x1a\n" + png_chunk(b"IHDR", header) +
            png_chunk(b"IDAT", zlib.compress(raw, 9)) + png_chunk(b"IEND", b""))
    with open(path, "wb") as f:
        f.write(data)


def fill_rect(img, x, y, w, h, color):
    img[y:y + h, x:x + w, :3] = np.array(color, dtype=np.float32)
    img[y:y + h, x:x + w, 3] = 1.0


def composite_over(dest, src, x, y):
    srcf = src.astype(np.float32) / 255.0
    h, w = srcf.shape[:2]
    region = dest[y:y + h, x:x + w]
    sa = srcf[:, :, 3:4]
    region[:, :, :3] = srcf[:, :, :3] * sa + region[:, :, :3] * (1.0 - sa)
    region[:, :, 3] = 1.0


def draw_text(img, x, y, text, color, scale=2):
    cursor = x
    rgb = np.array(color, dtype=np.float32)
    for char in text.upper():
        glyph = FONT_5X7.get(char, FONT_5X7[" "])
        for gy, line in enumerate(glyph):
            for gx, bit in enumerate(line):
                if bit == "1":
                    img[y + gy * scale:y + (gy + 1) * scale,
                        cursor + gx * scale:cursor + (gx + 1) * scale, :3] = rgb
        cursor += 6 * scale


def nearest_scale(src, factor):
    return np.repeat(np.repeat(src, factor, axis=0), factor, axis=1)


def build_contact_sheet(strips):
    cfg = CONTACT_SHEET
    w, h = cfg["size"]
    sheet = np.zeros((h, w, 4), dtype=np.float32)
    fill_rect(sheet, 0, 0, w, h, cfg["base"])
    draw_text(sheet, 42, 28, "LEVEL 5 HIVE FORGE - AMBIENT PARTICLES", cfg["title"], 3)
    draw_text(sheet, 42, 66, "1X AND 4X NEAREST NEIGHBOUR OVER DARK AND MID GREY", cfg["dim"], 2)

    labels = {
        "ambient_a": "AMBIENT A - SLOW EMBER MOTE",
        "ambient_b": "AMBIENT B - SPINNING ASH FLECK",
        "ambient_c": "AMBIENT C - AMBER HIVE SPORE",
    }
    row_starts = (106, 360, 614)
    small_y_offset = 38
    large_y_offset = 106
    small_h = 54
    small_w = 304
    strip_x1 = 288
    strip_x2 = 1008
    large_x = 288
    large_w = STRIP_WIDTH * 4
    large_h = FRAME_SIZE * 4

    for key, row_y in zip(ASSET_ORDER, row_starts):
        strip = strips[key]
        draw_text(sheet, 42, row_y, labels[key], cfg["label"], 2)
        draw_text(sheet, strip_x1, row_y + 16, "1X DARK", cfg["dim"], 1)
        draw_text(sheet, strip_x2, row_y + 16, "1X MID GREY", cfg["dim"], 1)
        fill_rect(sheet, strip_x1, row_y + small_y_offset, small_w, small_h, cfg["dark_panel"])
        fill_rect(sheet, strip_x2, row_y + small_y_offset, small_w, small_h, cfg["grey_panel"])
        composite_over(sheet, strip, strip_x1 + 24, row_y + small_y_offset + 11)
        composite_over(sheet, strip, strip_x2 + 24, row_y + small_y_offset + 11)

        ly = row_y + large_y_offset
        fill_rect(sheet, large_x - 8, ly - 6, large_w + 16, large_h + 12, cfg["border"])
        fill_rect(sheet, large_x, ly, large_w // 2, large_h, cfg["dark_panel"])
        fill_rect(sheet, large_x + large_w // 2, ly, large_w // 2, large_h, cfg["grey_panel"])
        fill_rect(sheet, large_x + large_w // 2, ly, 2, large_h, cfg["panel_line"])
        composite_over(sheet, nearest_scale(strip, 4), large_x, ly)
        draw_text(sheet, large_x + 8, ly + large_h + 2, "4X SPLIT BACKDROP", cfg["dim"], 1)

    return as_rgba8(sheet)


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    scene, camera = init_scene()
    mats = {name: make_material(name, rgb) for name, rgb in PALETTE.items()}
    strips = {}
    serial = 0
    with tempfile.TemporaryDirectory(prefix="hive_ambient_") as temp_dir:
        for key in ASSET_ORDER:
            spec = ASSETS[key]
            frames = []
            for frame in range(FRAME_COUNT):
                rgba = render_frame(scene, camera, spec["builder"], frame, mats, temp_dir, serial)
                serial += 1
                rgba = add_soft_glow(rgba, spec["glow_color"], spec["glow_radius"], spec["glow_strength"])
                frames.append(as_rgba8(rgba))
            strip = np.concatenate(frames, axis=1)
            strips[key] = strip
            write_png(os.path.join(OUT_DIR, spec["filename"]), strip)
    write_png(os.path.join(OUT_DIR, CONTACT_SHEET["filename"]), build_contact_sheet(strips))
    print("Hive Forge ambient particles written to " + OUT_DIR)


if __name__ == "__main__":
    main()
