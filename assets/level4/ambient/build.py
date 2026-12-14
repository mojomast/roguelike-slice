"""Procedural ambient foreground particles for Level 4 'Cel Shock' (ART-AMB-L4).

Run from the repository root:
    blender -b -P assets/level4/ambient/build.py

Outputs deterministic 8-frame RGBA strips (256x32) and a 1600x900 contact
sheet. Set LEVEL4_AMBIENT_OUT to redirect output.
"""
import math
import os
import struct
import time
import zlib

import bpy
import numpy as np
from mathutils import Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
OUT_DIR = os.path.abspath(os.environ.get("LEVEL4_AMBIENT_OUT") or SCRIPT_DIR)

FRAME_COUNT = 8
FRAME_SIZE = 32
STRIP_WIDTH = FRAME_COUNT * FRAME_SIZE
STRIP_HEIGHT = FRAME_SIZE
WORLD_CELL = 1.0
WORLD_WIDTH = float(FRAME_COUNT)
ORTHO_MARGIN = 1.0
RENDER_SAMPLES = 2

STRIPS = {
    "a": "ambient_a_strip.png",
    "b": "ambient_b_strip.png",
    "c": "ambient_c_strip.png",
}
CONTACT_SHEET = "contact_sheet.png"
CONTACT_SIZE = (1600, 900)

STYLE = {
    "palette": {
        "ink": "#0b0714",
        "ink_soft": "#181026",
        "void": "#0d0718",
        "cyan": "#22e2ff",
        "cyan_deep": "#0b8bd6",
        "hot_pink": "#ff2a8a",
        "pink_deep": "#c41068",
        "sunny_yellow": "#ffe02e",
        "yellow_warm": "#ff9e14",
        "violet": "#9d4dff",
        "violet_deep": "#4c1d95",
        "lavender": "#dec6ff",
        "cream": "#fff9d6",
        "white": "#ffffff",
    },
    "sheet": {
        "bg": (8, 5, 18, 255),
        "dark_panel": (13, 8, 28, 255),
        "grey_panel": (96, 90, 118, 255),
        "border": (34, 226, 255, 255),
        "title": (255, 224, 46, 255),
        "label": (222, 198, 255, 255),
        "label_shadow": (11, 7, 20, 255),
    },
    "a": {
        "rx": 0.105,
        "ry": 0.082,
        "outline_pad": 0.027,
        "scale_amp": 0.045,
        "angle_amp": 0.12,
        "drift_x": 0.012,
        "drift_z": 0.007,
    },
    "b": {
        "angle_amp": 0.14,
        "scale_amp": 0.038,
        "drift_x": 0.009,
        "drift_z": 0.006,
        "outline_scale": 1.15,
        "scrap": (
            (-0.190, -0.100),
            (0.130, -0.130),
            (0.210, 0.055),
            (0.040, 0.120),
            (-0.160, 0.095),
        ),
        "stripe": (
            (-0.150, -0.065),
            (0.110, -0.090),
            (0.150, -0.045),
            (-0.120, -0.018),
        ),
        "fold": ((0.040, 0.120), (0.210, 0.055), (0.100, 0.032)),
    },
    "c": {
        "body_radius": 0.195,
        "outline_radius": 0.248,
        "glow_radii": (0.345, 0.292, 0.238),
        "glow_alphas": (0.11, 0.14, 0.18),
        "squash_x": 0.045,
        "squash_y": 0.055,
        "drift_x": 0.007,
        "drift_z": 0.006,
        "satellite_orbit": 0.268,
        "satellite_radius": 0.033,
    },
}

# Compact 5x7 bitmap font used only for contact-sheet labels.
FONT_5X7 = {
    " ": ("00000", "00000", "00000", "00000", "00000", "00000", "00000"),
    "1": ("00100", "01100", "00100", "00100", "00100", "00100", "01110"),
    "4": ("00010", "00110", "01010", "10010", "11111", "00010", "00010"),
    "A": ("01110", "10001", "10001", "11111", "10001", "10001", "10001"),
    "B": ("11110", "10001", "10001", "11110", "10001", "10001", "11110"),
    "C": ("01110", "10001", "10000", "10000", "10000", "10001", "01110"),
    "D": ("11100", "10010", "10001", "10001", "10001", "10010", "11100"),
    "E": ("11111", "10000", "10000", "11110", "10000", "10000", "11111"),
    "G": ("01110", "10001", "10000", "10111", "10001", "10001", "01110"),
    "H": ("10001", "10001", "10001", "11111", "10001", "10001", "10001"),
    "I": ("01110", "00100", "00100", "00100", "00100", "00100", "01110"),
    "K": ("10001", "10010", "10100", "11000", "10100", "10010", "10001"),
    "L": ("10000", "10000", "10000", "10000", "10000", "10000", "11111"),
    "M": ("10001", "11011", "10101", "10101", "10001", "10001", "10001"),
    "N": ("10001", "11001", "10101", "10011", "10001", "10001", "10001"),
    "O": ("01110", "10001", "10001", "10001", "10001", "10001", "01110"),
    "P": ("11110", "10001", "10001", "11110", "10000", "10000", "10000"),
    "R": ("11110", "10001", "10001", "11110", "10100", "10010", "10001"),
    "S": ("01111", "10000", "10000", "01110", "00001", "00001", "11110"),
    "T": ("11111", "00100", "00100", "00100", "00100", "00100", "00100"),
    "U": ("10001", "10001", "10001", "10001", "10001", "10001", "01110"),
    "V": ("10001", "10001", "10001", "10001", "10001", "01010", "00100"),
    "X": ("10001", "10001", "01010", "00100", "01010", "10001", "10001"),
    "Y": ("10001", "10001", "01010", "00100", "00100", "00100", "00100"),
}


def srgb_channel(value):
    value /= 255.0
    return value / 12.92 if value <= 0.04045 else ((value + 0.055) / 1.055) ** 2.4


def hex_rgba(value, alpha=1.0):
    value = value.lstrip("#")
    return tuple(srgb_channel(int(value[i:i + 2], 16)) for i in (0, 2, 4)) + (alpha,)


def mix_hex(a, b, amount):
    ca = [int(a.lstrip("#")[i:i + 2], 16) for i in (0, 2, 4)]
    cb = [int(b.lstrip("#")[i:i + 2], 16) for i in (0, 2, 4)]
    return "#%02x%02x%02x" % tuple(round(ca[i] * (1.0 - amount) + cb[i] * amount) for i in range(3))


def pal(name):
    return STYLE["palette"][name]


def material(name, hex_color, alpha=1.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    emit = nodes.new("ShaderNodeEmission")
    emit.inputs["Color"].default_value = hex_rgba(hex_color)
    emit.inputs["Strength"].default_value = 1.0
    if alpha < 0.999:
        transparent = nodes.new("ShaderNodeBsdfTransparent")
        mix = nodes.new("ShaderNodeMixShader")
        mix.inputs[0].default_value = alpha
        mat.node_tree.links.new(transparent.outputs[0], mix.inputs[1])
        mat.node_tree.links.new(emit.outputs[0], mix.inputs[2])
        mat.node_tree.links.new(mix.outputs[0], out.inputs["Surface"])
    else:
        mat.node_tree.links.new(emit.outputs[0], out.inputs["Surface"])
    try:
        mat.surface_render_method = "BLENDED"
    except (TypeError, ValueError, AttributeError):
        pass
    return mat


def reset_scene():
    scene = bpy.context.scene
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for datablocks in (bpy.data.meshes, bpy.data.curves, bpy.data.cameras, bpy.data.materials):
        for block in list(datablocks):
            datablocks.remove(block)
    scene.camera = None
    return scene


def configure_scene(path):
    scene = reset_scene()
    scene.render.engine = "BLENDER_EEVEE_NEXT"
    try:
        scene.eevee.taa_render_samples = RENDER_SAMPLES
    except (AttributeError, TypeError):
        pass
    scene.render.resolution_x = STRIP_WIDTH
    scene.render.resolution_y = STRIP_HEIGHT
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    scene.render.film_transparent = True
    scene.render.filepath = path
    try:
        scene.view_settings.view_transform = "Standard"
        scene.view_settings.look = "None"
        scene.view_settings.exposure = 0.0
    except (TypeError, ValueError):
        pass
    if scene.world:
        scene.world.color = (0.0, 0.0, 0.0)

    cam_data = bpy.data.cameras.new("ambient_ortho_camera")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = WORLD_WIDTH * ORTHO_MARGIN
    cam_data.clip_start = 0.01
    cam_data.clip_end = 100.0
    cam = bpy.data.objects.new("ambient_ortho_camera", cam_data)
    bpy.context.collection.objects.link(cam)
    target = Vector((WORLD_WIDTH * 0.5, 0.0, 0.0))
    cam.location = (target.x, -10.0, target.z)
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam
    return scene


def add_poly(name, points, mat, y):
    mesh = bpy.data.meshes.new(name + "_mesh")
    mesh.from_pydata([(x, y, z) for x, z in points], [], [tuple(range(len(points)))])
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def transform_points(points, cx, cz, angle, sx=1.0, sz=1.0):
    ca, sa = math.cos(angle), math.sin(angle)
    out = []
    for x, z in points:
        x *= sx
        z *= sz
        out.append((cx + x * ca - z * sa, cz + x * sa + z * ca))
    return out


def ellipse_points(cx, cz, rx, rz, angle=0.0, segments=28):
    pts = []
    for i in range(segments):
        a = math.tau * i / segments
        pts.append((math.cos(a) * rx, math.sin(a) * rz))
    return transform_points(pts, cx, cz, angle)


def blob_points(cx, cz, rx, rz, angle, phase=0.0, segments=28):
    pts = []
    for i in range(segments):
        a = math.tau * i / segments
        wobble = 1.0 + 0.075 * math.cos(3.0 * a + phase) + 0.035 * math.sin(5.0 * a - phase)
        pts.append((math.cos(a) * rx * wobble, math.sin(a) * rz * wobble))
    return transform_points(pts, cx, cz, angle)


def frame_phase(index):
    return math.tau * index / FRAME_COUNT


def periodic_values(t, amp_a, amp_b):
    # Cosine keeps frames 7 and 0 close; the small second harmonic prevents duplicate frames.
    return amp_a * math.cos(t) + amp_b * math.sin(2.0 * t)


def build_mote(frame):
    spec = STYLE["a"]
    t = frame_phase(frame)
    cx = frame + 0.5 + periodic_values(t, spec["drift_x"], spec["drift_x"] * 0.22)
    cz = periodic_values(t, spec["drift_z"], -spec["drift_z"] * 0.25)
    scale = 1.0 + periodic_values(t, spec["scale_amp"], spec["scale_amp"] * 0.25)
    angle = periodic_values(t, spec["angle_amp"], spec["angle_amp"] * 0.30)
    rx, rz = spec["rx"] * scale, spec["ry"] * (2.0 - scale)
    pad = spec["outline_pad"]
    fill_mix = 0.5 + 0.5 * math.cos(t)
    fill_hex = mix_hex(pal("cyan"), pal("lavender"), 0.28 + 0.28 * fill_mix)

    add_poly("a%02d_outline" % frame,
             blob_points(cx, cz, rx + pad, rz + pad, angle, 0.55, 22),
             material("a%02d_ink" % frame, pal("ink"), 0.96), 0.02)
    add_poly("a%02d_fill" % frame,
             blob_points(cx, cz, rx, rz, angle, 0.55, 22),
             material("a%02d_fill_mat" % frame, fill_hex, 0.88), -0.02)
    add_poly("a%02d_highlight" % frame,
             ellipse_points(cx - 0.032 * scale, cz + 0.029 * scale, 0.020, 0.012, -0.35, 14),
             material("a%02d_hi_mat" % frame, pal("white"), 0.72), -0.05)
    add_poly("a%02d_halftone" % frame,
             ellipse_points(cx + 0.026 * scale, cz - 0.019 * scale, 0.016, 0.014, 0.0, 12),
             material("a%02d_dot_mat" % frame, pal("violet_deep"), 0.62), -0.055)


def build_confetti(frame):
    spec = STYLE["b"]
    t = frame_phase(frame)
    cx = frame + 0.5 + periodic_values(t, spec["drift_x"], spec["drift_x"] * 0.25)
    cz = periodic_values(t, spec["drift_z"], -spec["drift_z"] * 0.20)
    scale = 1.0 + periodic_values(t, spec["scale_amp"], spec["scale_amp"] * 0.3)
    angle = periodic_values(t, spec["angle_amp"], spec["angle_amp"] * 0.28)
    hue_mix = 0.5 + 0.5 * math.cos(t)
    fill_hex = mix_hex(pal("hot_pink"), pal("violet"), 0.18 + 0.18 * hue_mix)

    outline_pts = [(x * spec["outline_scale"], z * spec["outline_scale"]) for x, z in spec["scrap"]]
    add_poly("b%02d_outline" % frame,
             transform_points(outline_pts, cx, cz, angle, scale, scale),
             material("b%02d_ink" % frame, pal("ink"), 1.0), 0.02)
    add_poly("b%02d_fill" % frame,
             transform_points(spec["scrap"], cx, cz, angle, scale, scale),
             material("b%02d_fill_mat" % frame, fill_hex, 0.97), -0.02)
    add_poly("b%02d_stripe" % frame,
             transform_points(spec["stripe"], cx, cz, angle, scale, scale),
             material("b%02d_stripe_mat" % frame, pal("sunny_yellow"), 0.95), -0.045)
    add_poly("b%02d_fold" % frame,
             transform_points(spec["fold"], cx, cz, angle, scale, scale),
             material("b%02d_fold_mat" % frame, pal("cyan"), 0.95), -0.055)
    for dot_i, (dx, dz, rr) in enumerate(((-0.070, 0.037, 0.014), (-0.015, -0.043, 0.012))):
        local = [(math.cos(math.tau * j / 10) * rr, math.sin(math.tau * j / 10) * rr) for j in range(10)]
        pts = transform_points(local, cx + dx * scale, cz + dz * scale, angle, scale, scale)
        add_poly("b%02d_dot%d" % (frame, dot_i), pts,
                 material("b%02d_dot%d_mat" % (frame, dot_i), pal("ink_soft"), 0.62), -0.065)


def build_accent(frame):
    spec = STYLE["c"]
    t = frame_phase(frame)
    cx = frame + 0.5 + periodic_values(t, spec["drift_x"], spec["drift_x"] * 0.2)
    cz = periodic_values(t, spec["drift_z"], -spec["drift_z"] * 0.2)
    squash_term = periodic_values(t, 1.0, 0.18)
    sx = 1.0 + spec["squash_x"] * squash_term
    sz = 1.0 - spec["squash_y"] * squash_term
    angle = 0.08 * math.cos(t) + 0.025 * math.sin(2.0 * t)
    glow_keys = ("cyan", "violet", "hot_pink")

    for glow_i, (radius, alpha) in enumerate(zip(spec["glow_radii"], spec["glow_alphas"])):
        pulse = 1.0 + 0.035 * math.cos(t + glow_i * 0.55)
        add_poly("c%02d_glow%d" % (frame, glow_i),
                 ellipse_points(cx, cz, radius * sx * pulse, radius * sz * pulse, angle, 30),
                 material("c%02d_glow%d_mat" % (frame, glow_i), pal(glow_keys[glow_i]), alpha), 0.10 + glow_i * 0.012)

    fill_hex = mix_hex(pal("violet"), pal("hot_pink"), 0.32 + 0.16 * math.cos(t))
    add_poly("c%02d_outline" % frame,
             blob_points(cx, cz, spec["outline_radius"] * sx, spec["outline_radius"] * sz, angle, 0.35, 30),
             material("c%02d_ink" % frame, pal("ink"), 1.0), 0.02)
    add_poly("c%02d_fill" % frame,
             blob_points(cx, cz, spec["body_radius"] * sx, spec["body_radius"] * sz, angle, 0.35, 30),
             material("c%02d_fill_mat" % frame, fill_hex, 0.98), -0.025)
    add_poly("c%02d_shade" % frame,
             ellipse_points(cx + 0.035 * sx, cz - 0.035 * sz, 0.145 * sx, 0.130 * sz, angle, 26),
             material("c%02d_shade_mat" % frame, pal("violet_deep"), 0.66), -0.045)
    add_poly("c%02d_highlight" % frame,
             ellipse_points(cx - 0.070 * sx, cz + 0.067 * sz, 0.052 * sx, 0.027 * sz, -0.35, 16),
             material("c%02d_hi_mat" % frame, pal("cream"), 0.92), -0.065)
    for dot_i, (dx, dz, rr) in enumerate(((0.052, 0.020, 0.022), (-0.028, -0.054, 0.019), (0.012, -0.095, 0.015))):
        add_poly("c%02d_dot%d" % (frame, dot_i),
                 ellipse_points(cx + dx * sx, cz + dz * sz, rr * sx, rr * sz, 0.0, 12),
                 material("c%02d_dot%d_mat" % (frame, dot_i), pal("pink_deep"), 0.78), -0.070)

    sat_angle = 0.72 + 0.16 * math.cos(t) + 0.04 * math.sin(2.0 * t)
    sat_x = cx + math.cos(sat_angle) * spec["satellite_orbit"]
    sat_z = cz + math.sin(sat_angle) * spec["satellite_orbit"]
    sat_r = spec["satellite_radius"] * (1.0 + 0.06 * math.cos(t))
    add_poly("c%02d_satellite_outline" % frame,
             ellipse_points(sat_x, sat_z, sat_r + 0.016, sat_r + 0.016, 0.0, 14),
             material("c%02d_sat_ink" % frame, pal("ink"), 1.0), -0.01)
    add_poly("c%02d_satellite" % frame,
             ellipse_points(sat_x, sat_z, sat_r, sat_r, 0.0, 14),
             material("c%02d_sat_mat" % frame, pal("sunny_yellow"), 0.98), -0.075)


def render_strip(kind):
    path = os.path.join(OUT_DIR, STRIPS[kind])
    configure_scene(path)
    builders = {"a": build_mote, "b": build_confetti, "c": build_accent}
    for frame in range(FRAME_COUNT):
        builders[kind](frame)
    os.makedirs(OUT_DIR, exist_ok=True)
    bpy.ops.render.render(write_still=True)
    print("ART-AMB-L4 rendered", os.path.relpath(path, os.getcwd()))


# --- PNG IO and contact-sheet compositing (stdlib + numpy inside Blender) ---

def png_chunk(chunk_type, data):
    crc = zlib.crc32(chunk_type + data) & 0xFFFFFFFF
    return struct.pack(">I", len(data)) + chunk_type + data + struct.pack(">I", crc)


def write_png(path, arr):
    h, w, channels = arr.shape
    if channels != 4 or arr.dtype != np.uint8:
        raise ValueError("write_png expects uint8 RGBA")
    raw = bytearray()
    for y in range(h):
        raw.append(0)
        raw.extend(arr[y].tobytes())
    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    data = (b"\x89PNG\r\n\x1a\n" + png_chunk(b"IHDR", ihdr)
            + png_chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + png_chunk(b"IEND", b""))
    os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
    with open(path, "wb") as handle:
        handle.write(data)


def read_png(path):
    with open(path, "rb") as handle:
        data = handle.read()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError("not a PNG: " + path)
    pos, idat, header = 8, [], None
    while pos < len(data):
        (length,) = struct.unpack(">I", data[pos:pos + 4])
        chunk_type = data[pos + 4:pos + 8]
        body = data[pos + 8:pos + 8 + length]
        pos += 12 + length
        if chunk_type == b"IHDR":
            header = struct.unpack(">IIBBBBB", body)
        elif chunk_type == b"IDAT":
            idat.append(body)
        elif chunk_type == b"IEND":
            break
    if header is None:
        raise ValueError("no IHDR: " + path)
    w, h, depth, ctype, _, _, interlace = header
    if depth != 8 or ctype != 6 or interlace != 0:
        raise ValueError("expected non-interlaced 8-bit RGBA PNG: " + path)
    stride = w * 4
    raw = zlib.decompress(b"".join(idat))
    rows = []
    prev = bytearray(stride)
    index = 0
    for _ in range(h):
        filter_type = raw[index]
        line = bytearray(raw[index + 1:index + 1 + stride])
        index += 1 + stride
        if filter_type == 1:
            for x in range(4, stride):
                line[x] = (line[x] + line[x - 4]) & 255
        elif filter_type == 2:
            for x in range(stride):
                line[x] = (line[x] + prev[x]) & 255
        elif filter_type == 3:
            for x in range(stride):
                left = line[x - 4] if x >= 4 else 0
                line[x] = (line[x] + ((left + prev[x]) >> 1)) & 255
        elif filter_type == 4:
            for x in range(stride):
                a = line[x - 4] if x >= 4 else 0
                b = prev[x]
                c = prev[x - 4] if x >= 4 else 0
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                pred = a if (pa <= pb and pa <= pc) else (b if pb <= pc else c)
                line[x] = (line[x] + pred) & 255
        rows.append(bytes(line))
        prev = line
    return np.frombuffer(b"".join(rows), dtype=np.uint8).reshape((h, w, 4)).copy()


def fill_rect(arr, x, y, w, h, color):
    arr[y:y + h, x:x + w, :] = np.array(color, dtype=np.uint8)


def paste_rgba(dst, src, x0, y0):
    h, w = src.shape[:2]
    region = dst[y0:y0 + h, x0:x0 + w].astype(np.float32)
    srcf = src.astype(np.float32) / 255.0
    alpha = srcf[:, :, 3:4]
    out_a = alpha + (region[:, :, 3:4] / 255.0) * (1.0 - alpha)
    safe = np.maximum(out_a, 1e-6)
    out_rgb = (srcf[:, :, :3] * alpha + (region[:, :, :3] / 255.0) * (region[:, :, 3:4] / 255.0) * (1.0 - alpha)) / safe
    dst[y0:y0 + h, x0:x0 + w, :3] = np.clip(np.round(out_rgb * 255.0), 0, 255).astype(np.uint8)
    dst[y0:y0 + h, x0:x0 + w, 3] = np.clip(np.round(out_a[:, :, 0] * 255.0), 0, 255).astype(np.uint8)


def draw_text(arr, x, y, text, color, scale=2):
    cursor = x
    for char in text.upper():
        glyph = FONT_5X7.get(char, FONT_5X7[" "])
        for gy, row in enumerate(glyph):
            for gx, bit in enumerate(row):
                if bit == "1":
                    fill_rect(arr, cursor + gx * scale, y + gy * scale, scale, scale, color)
        cursor += 6 * scale


def make_contact_sheet():
    sheet_style = STYLE["sheet"]
    width, height = CONTACT_SIZE
    sheet = np.zeros((height, width, 4), dtype=np.uint8)
    sheet[:, :] = np.array(sheet_style["bg"], dtype=np.uint8)
    draw_text(sheet, 42, 26, "LEVEL 4 CEL SHOCK AMBIENT STRIPS", sheet_style["title"], 3)
    draw_text(sheet, 44, 58, "1X AND 4X NEAREST NEIGHBOUR  DARK / MID GREY", sheet_style["label"], 1)

    row_y = (92, 342, 592)
    panel_h = 205
    for row, kind in enumerate(("a", "b", "c")):
        strip = read_png(os.path.join(OUT_DIR, STRIPS[kind]))
        y = row_y[row]
        fill_rect(sheet, 60, y, 740, panel_h, sheet_style["dark_panel"])
        fill_rect(sheet, 800, y, 740, panel_h, sheet_style["grey_panel"])
        # Thin panel keylines separate the two readability backgrounds.
        fill_rect(sheet, 60, y, 740, 2, sheet_style["border"])
        fill_rect(sheet, 800, y, 740, 2, sheet_style["border"])
        fill_rect(sheet, 798, y, 4, panel_h, sheet_style["label_shadow"])
        label = "AMBIENT " + kind.upper()
        draw_text(sheet, 76, y + 15, label, sheet_style["label"], 2)
        draw_text(sheet, 76, y + 39, "1X 4X LOOP", sheet_style["title"], 1)

        strip4 = np.repeat(np.repeat(strip, 4, axis=0), 4, axis=1)
        paste_rgba(sheet, strip4, 288, y + 18)
        paste_rgba(sheet, strip, 672, y + 158)

    # Palette key at the foot of the sheet.
    swatches = ("ink", "cyan", "hot_pink", "sunny_yellow", "violet", "lavender")
    for i, key in enumerate(swatches):
        rgb = tuple(int(pal(key).lstrip("#")[j:j + 2], 16) for j in (0, 2, 4)) + (255,)
        fill_rect(sheet, 48 + i * 42, 842, 32, 24, rgb)
    draw_text(sheet, 330, 846, "TRANSPARENT LOOPING TOON PARTICLES", sheet_style["label"], 1)

    path = os.path.join(OUT_DIR, CONTACT_SHEET)
    write_png(path, sheet)
    print("ART-AMB-L4 wrote", os.path.relpath(path, os.getcwd()))


def main():
    started = time.time()
    for kind in ("a", "b", "c"):
        render_strip(kind)
    make_contact_sheet()
    print("ART-AMB-L4 complete in %.2fs" % (time.time() - started))


if __name__ == "__main__":
    main()
