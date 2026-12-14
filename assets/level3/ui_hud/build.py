"""Deterministic procedural HUD art for level 3, Crimson Vein.

The level 1 HUD PNGs are read as layout references: their alpha support is
preserved, so every transparent gameplay region, power-slot position and
functional inset stays exactly aligned. Reference brightness is used only to
separate opaque inset fill from emissive structural strokes; the output RGB
artwork is repainted as blood, sinew, bruise membrane and bone.  System Python does not need numpy; when run directly
this script re-executes once through the installed headless Blender Python.

Run from the repository root:
    python3 assets/level3/ui_hud/build.py

Set LEVEL3HUD_OUT to write the same deliverables into another directory.
"""
import math
import os
import shutil
import struct
import sys
import zlib

try:
    import numpy as np
except ImportError:  # pragma: no cover - exercised only outside Blender Python
    blender = os.environ.get("BLENDER") or shutil.which("blender")
    if blender and os.environ.get("LEVEL3HUD_BLENDER") != "1":
        env = dict(os.environ, LEVEL3HUD_BLENDER="1")
        os.execvpe(
            blender,
            [blender, "-b", "--factory-startup", "-noaudio", "-P", os.path.abspath(__file__)],
            env,
        )
    raise

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "..", ".."))
LEVEL1_DIR = os.path.join(ROOT, "assets", "level1", "ui_hud")
LEVEL3_BG_DIR = os.path.join(ROOT, "assets", "level3", "backgrounds")
OUT_DIR = os.environ.get("LEVEL3HUD_OUT") or SCRIPT_DIR

TAU = 2.0 * math.pi
PNG_COMPRESS_LEVEL = 6
SHEET_SIZE = (1600, 900)

ASSET_FILES = (
    "hud_frame.png",
    "hud_life_icon.png",
    "hud_power_bar.png",
    "hud_power_slot_lit.png",
    "hud_boss_bar_frame.png",
    "hud_boss_bar_fill.png",
)

BACKGROUND_FILES = (
    "bg_l3a_sky.png",
    "bg_l3a_far.png",
    "bg_l3a_mid.png",
    "bg_l3a_near.png",
)

STYLE = {
    "palette": {
        "void": (5, 1, 6),
        "black_red": (13, 2, 8),
        "deep_red": (37, 4, 13),
        "maroon": (72, 8, 21),
        "artery": (124, 15, 32),
        "crimson": (178, 30, 49),
        "hot_crimson": (224, 55, 67),
        "bruise_dark": (31, 10, 39),
        "bruise": (65, 22, 71),
        "violet_shadow": (42, 12, 50),
        "membrane": (113, 35, 62),
        "wet_pink": (230, 104, 105),
        "bone": (226, 199, 154),
        "dim_bone": (156, 119, 91),
    },
    "paint": {
        "line_alpha_low": 0.55,
        "line_alpha_high": 0.86,
        "frame_seed": 3101,
        "life_seed": 3102,
        "power_seed": 3103,
        "lit_seed": 3104,
        "boss_frame_seed": 3105,
        "boss_fill_seed": 3106,
        "wet_amount": 0.42,
        "bone_amount": 0.32,
    },
    "frame": {
        # Normalized rectangles over the score, power and lives inset panels.
        # Only translucent panel fill is darkened; rims and slots stay legible.
        "text_zones": (
            (0.635, 0.025, 0.975, 0.125),
            (0.385, 0.865, 0.615, 0.970),
            (0.035, 0.865, 0.150, 0.970),
        ),
        "text_darken": 0.58,
        "capillary_strength": 0.28,
        "sinews": (
            # base y, amplitude, x frequency, phase, thickness and strength;
            # all in normalized screen units. These long low-frequency strands
            # counter the naturally vertical striping of a thin horizontal UI panel.
            (0.052, 0.0040, 1.7, 0.2, 0.0028, 0.46),
            (0.078, 0.0055, 2.3, 1.8, 0.0035, 0.40),
            (0.108, 0.0045, 1.9, 3.0, 0.0027, 0.38),
            (0.895, 0.0050, 2.0, 0.9, 0.0032, 0.42),
            (0.923, 0.0042, 2.6, 2.4, 0.0028, 0.40),
            (0.952, 0.0054, 1.8, 4.1, 0.0034, 0.44),
        ),
        "sinew_text_suppression": 0.74,
        "nodules": (
            # x, y, radius x, radius y in normalized screen coordinates.
            (0.105, 0.064, 0.018, 0.018),
            (0.275, 0.083, 0.014, 0.014),
            (0.520, 0.060, 0.020, 0.015),
            (0.745, 0.083, 0.015, 0.014),
            (0.890, 0.060, 0.018, 0.016),
            (0.175, 0.930, 0.017, 0.015),
            (0.335, 0.910, 0.013, 0.013),
            (0.685, 0.925, 0.019, 0.016),
            (0.865, 0.910, 0.015, 0.014),
        ),
        "nodule_strength": 0.30,
    },
    "power": {
        "rail_top": 0.18,
        "rail_bottom": 0.82,
        "slot_darken": 0.32,
        "capillary_strength": 0.34,
    },
    "lit_slot": {
        "core_strength": 0.76,
        "ring_strength": 0.38,
        "rim_strength": 0.28,
        "ring_frequency": 13.0,
    },
    "life": {
        "nose_strength": 0.46,
        "dimple_strength": 0.42,
        "rim_bone": 0.26,
    },
    "boss": {
        "track_darken": 0.46,
        "vein_strength": 0.34,
        "fill_core_strength": 0.72,
        "fill_pulse_strength": 0.40,
    },
    "sheet": {
        "panel": (8, 1, 10),
        "panel_alpha": 0.78,
        "edge": (124, 15, 32),
        "label": (226, 199, 154),
        "panel_rect": (812, 300, 1548, 612),
        "placements": {
            "hud_boss_bar_frame.png": (840, 350, 0.65),
            "hud_boss_bar_fill.png": (840, 435, 2.50),
            "hud_power_bar.png": (840, 558, 0.70),
            "hud_power_slot_lit.png": (1060, 435, 1.50),
            "hud_life_icon.png": (1400, 435, 4.00),
        },
    },
}

FONT = {
    "A": ("010", "101", "111", "101", "101"),
    "B": ("110", "101", "110", "101", "110"),
    "C": ("111", "100", "100", "100", "111"),
    "D": ("110", "101", "101", "101", "110"),
    "E": ("111", "100", "110", "100", "111"),
    "F": ("111", "100", "110", "100", "100"),
    "H": ("101", "101", "111", "101", "101"),
    "I": ("111", "010", "010", "010", "111"),
    "L": ("100", "100", "100", "100", "111"),
    "M": ("101", "111", "111", "101", "101"),
    "N": ("101", "111", "111", "111", "101"),
    "O": ("111", "101", "101", "101", "111"),
    "P": ("111", "101", "111", "100", "100"),
    "R": ("111", "101", "110", "101", "101"),
    "S": ("111", "100", "111", "001", "111"),
    "T": ("111", "010", "010", "010", "010"),
    "U": ("101", "101", "101", "101", "111"),
    "V": ("101", "101", "101", "101", "010"),
    "W": ("101", "101", "111", "111", "101"),
    "Y": ("101", "101", "010", "010", "010"),
    "3": ("111", "001", "111", "001", "111"),
    "-": ("000", "000", "111", "000", "000"),
    " ": ("000", "000", "000", "000", "000"),
}


def rgb(name):
    return np.array(STYLE["palette"][name], dtype=np.float32)


def clamp8(values):
    return np.clip(values, 0, 255).astype(np.uint8)


def smoothstep(edge0, edge1, values):
    t = np.clip((values - edge0) / (edge1 - edge0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def lerp_rgb(first, second, amount):
    return first * (1.0 - amount[..., None]) + second * amount[..., None]


def png_chunk(kind, payload):
    return (
        struct.pack(">I", len(payload))
        + kind
        + payload
        + struct.pack(">I", zlib.crc32(kind + payload) & 0xFFFFFFFF)
    )


def write_png(path, image):
    """Write a uint8 HxWx4 image as a deterministic non-interlaced RGBA PNG."""
    image = np.ascontiguousarray(image.astype(np.uint8, copy=False))
    height, width, channels = image.shape
    if channels != 4:
        raise ValueError("PNG writer requires RGBA pixels")
    header = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    raw = b"".join(b"\x00" + image[y].tobytes() for y in range(height))
    payload = zlib.compress(raw, PNG_COMPRESS_LEVEL)
    with open(path, "wb") as handle:
        handle.write(b"\x89PNG\r\n\x1a\n")
        handle.write(png_chunk(b"IHDR", header))
        handle.write(png_chunk(b"IDAT", payload))
        handle.write(png_chunk(b"IEND", b""))


def read_png(path):
    """Read an 8-bit non-interlaced RGBA PNG into a uint8 numpy array."""
    with open(path, "rb") as handle:
        data = handle.read()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError("not a PNG: " + path)
    pos = 8
    idat = []
    width = height = None
    depth = ctype = interlace = None
    while pos < len(data):
        (length,) = struct.unpack(">I", data[pos:pos + 4])
        kind = data[pos + 4:pos + 8]
        body = data[pos + 8:pos + 8 + length]
        pos += 12 + length
        if kind == b"IHDR":
            width, height, depth, ctype, _compression, _filter, interlace = struct.unpack(">IIBBBBB", body)
        elif kind == b"IDAT":
            idat.append(body)
        elif kind == b"IEND":
            break
    if width is None:
        raise ValueError("missing IHDR: " + path)
    if depth != 8 or ctype != 6 or interlace != 0:
        raise ValueError("expected 8-bit non-interlaced RGBA PNG: " + path)

    bpp = 4
    stride = width * bpp
    raw = zlib.decompress(b"".join(idat))
    rows = []
    prev = bytearray(stride)
    offset = 0
    for _y in range(height):
        filter_type = raw[offset]
        line = bytearray(raw[offset + 1:offset + 1 + stride])
        offset += 1 + stride
        if filter_type == 1:
            for x in range(bpp, stride):
                line[x] = (line[x] + line[x - bpp]) & 255
        elif filter_type == 2:
            for x in range(stride):
                line[x] = (line[x] + prev[x]) & 255
        elif filter_type == 3:
            for x in range(stride):
                left = line[x - bpp] if x >= bpp else 0
                line[x] = (line[x] + ((left + prev[x]) >> 1)) & 255
        elif filter_type == 4:
            for x in range(stride):
                left = line[x - bpp] if x >= bpp else 0
                up = prev[x]
                upper_left = prev[x - bpp] if x >= bpp else 0
                estimate = left + up - upper_left
                pa = abs(estimate - left)
                pb = abs(estimate - up)
                pc = abs(estimate - upper_left)
                predictor = left if (pa <= pb and pa <= pc) else (up if pb <= pc else upper_left)
                line[x] = (line[x] + predictor) & 255
        elif filter_type != 0:
            raise ValueError("unsupported PNG filter %d in %s" % (filter_type, path))
        rows.append(bytes(line))
        prev = line
    return np.frombuffer(b"".join(rows), dtype=np.uint8).reshape((height, width, 4)).copy()


def alpha_over(dst, src):
    """Alpha-composite equal-shaped float RGBA arrays."""
    src_a = src[..., 3:4] / 255.0
    dst_a = dst[..., 3:4] / 255.0
    out_a = src_a + dst_a * (1.0 - src_a)
    out_rgb = (
        src[..., :3] * src_a + dst[..., :3] * dst_a * (1.0 - src_a)
    ) / np.maximum(out_a, 1.0 / 255.0)
    return np.concatenate((out_rgb, out_a * 255.0), axis=2)


def resize_bilinear(image, out_width, out_height):
    in_height, in_width = image.shape[:2]
    xs = (np.arange(out_width, dtype=np.float32) + 0.5) * in_width / out_width - 0.5
    ys = (np.arange(out_height, dtype=np.float32) + 0.5) * in_height / out_height - 0.5
    x0 = np.clip(np.floor(xs).astype(np.int32), 0, in_width - 1)
    y0 = np.clip(np.floor(ys).astype(np.int32), 0, in_height - 1)
    x1 = np.clip(x0 + 1, 0, in_width - 1)
    y1 = np.clip(y0 + 1, 0, in_height - 1)
    wx = np.clip(xs - np.floor(xs), 0.0, 1.0).astype(np.float32)[None, :, None]
    wy = np.clip(ys - np.floor(ys), 0.0, 1.0).astype(np.float32)[:, None, None]
    source = image.astype(np.float32)
    top = source[np.ix_(y0, x0)] * (1.0 - wx) + source[np.ix_(y0, x1)] * wx
    bottom = source[np.ix_(y1, x0)] * (1.0 - wx) + source[np.ix_(y1, x1)] * wx
    return clamp8(top * (1.0 - wy) + bottom * wy)


def hash_noise(xx, yy, seed):
    values = np.sin(xx * 12.9898 + yy * 78.233 + float(seed) * 37.719) * 43758.5453
    return values - np.floor(values)


def organic_paint(alpha, seed, wet_amount=None, bone_amount=None, reference=None):
    """Repaint a level-1 alpha support as layered flesh without moving the mask.

    The reference RGB separates opaque dark inset panels from emissive wires;
    alpha alone cannot make that distinction because the inset panels are opaque.
    """
    if wet_amount is None:
        wet_amount = STYLE["paint"]["wet_amount"]
    if bone_amount is None:
        bone_amount = STYLE["paint"]["bone_amount"]
    height, width = alpha.shape
    yy, xx = np.mgrid[0:height, 0:width].astype(np.float32)
    xf = xx / max(1.0, float(width - 1))
    yf = yy / max(1.0, float(height - 1))
    alpha_f = alpha.astype(np.float32) / 255.0
    if reference is None:
        line = smoothstep(
            STYLE["paint"]["line_alpha_low"],
            STYLE["paint"]["line_alpha_high"],
            alpha_f,
        )
    else:
        emission = np.max(reference[..., :3].astype(np.float32), axis=2) / 255.0
        line = smoothstep(0.34, 0.72, emission)

    long_wave = 0.5 + 0.5 * np.sin(
        TAU * (5.0 * xf + 0.32 * yf)
        + 1.45 * np.sin(TAU * (2.0 * xf - 0.18 * yf) + 0.7)
        + 0.35 * np.sin(TAU * (11.0 * xf + 0.11 * yf) + 2.1)
    )
    cross_wave = 0.5 + 0.5 * np.sin(
        TAU * (2.0 * xf + 1.40 * yf)
        + 0.85 * np.sin(TAU * (4.0 * xf - 0.35 * yf) + 1.3)
    )
    fine_wave = 0.5 + 0.5 * np.sin(
        TAU * (17.0 * xf + 0.72 * yf)
        + 0.75 * np.sin(TAU * (7.0 * xf - 0.61 * yf) + 2.4)
    )
    noise = hash_noise(xx, yy, seed)
    ridge = smoothstep(0.66, 0.96, long_wave) * (0.70 + 0.30 * noise)
    capillary = smoothstep(0.72, 0.98, fine_wave) * (0.62 + 0.38 * cross_wave)

    fill_tone = np.clip(0.20 + 0.48 * cross_wave + 0.18 * noise, 0.0, 1.0)
    fill_rgb = lerp_rgb(rgb("bruise_dark"), rgb("maroon"), fill_tone)
    fill_rgb = lerp_rgb(fill_rgb, rgb("deep_red"), capillary * 0.34)
    fill_rgb = lerp_rgb(fill_rgb, rgb("membrane"), ridge * wet_amount)
    fill_rgb = lerp_rgb(fill_rgb, rgb("wet_pink"), capillary * ridge * wet_amount * 0.32)

    cord_tone = np.clip(0.32 + 0.48 * long_wave + 0.20 * fine_wave, 0.0, 1.0)
    line_rgb = lerp_rgb(rgb("artery"), rgb("crimson"), cord_tone)
    wet_ridge = smoothstep(0.74, 0.98, fine_wave) * smoothstep(0.35, 0.80, long_wave)
    line_rgb = lerp_rgb(line_rgb, rgb("wet_pink"), wet_ridge * wet_amount)
    glint = smoothstep(0.955, 0.995, noise) * smoothstep(0.45, 0.82, cross_wave)
    line_rgb = lerp_rgb(line_rgb, rgb("bone"), glint * bone_amount)

    pixels = lerp_rgb(fill_rgb, line_rgb, line)
    shade = 0.80 + 0.15 * cross_wave + 0.05 * noise
    pixels *= shade[..., None]

    out = np.zeros((height, width, 4), dtype=np.uint8)
    out[..., :3] = clamp8(pixels)
    out[..., 3] = alpha
    support = alpha == 0
    out[support, :3] = 0
    return out, line, ridge, capillary, noise, xf, yf


def darken_normalized_zones(pixels, xf, yf, zones, keep, amount, target="black_red"):
    for x0, y0, x1, y1 in zones:
        zone = ((xf >= x0) & (xf <= x1) & (yf >= y0) & (yf <= y1)).astype(np.float32)
        pixels[:] = lerp_rgb(pixels, rgb(target), zone * keep * amount)


def add_nodules(pixels, xf, yf, nodules, strength):
    for nx, ny, rx, ry in nodules:
        dist2 = ((xf - nx) / rx) ** 2 + ((yf - ny) / ry) ** 2
        node = np.exp(-dist2)
        core = np.exp(-dist2 * 2.6)
        pixels[:] = lerp_rgb(pixels, rgb("crimson"), node * strength)
        pixels[:] = lerp_rgb(pixels, rgb("wet_pink"), core * strength * 0.58)
        pixels[:] = lerp_rgb(pixels, rgb("dim_bone"), core * core * strength * 0.20)


def paint_frame(source):
    alpha = source[..., 3]
    out, line, ridge, capillary, noise, xf, yf = organic_paint(
        alpha, STYLE["paint"]["frame_seed"], wet_amount=0.50, bone_amount=0.36, reference=source,
    )
    pixels = out[..., :3].astype(np.float32)
    fill = 1.0 - line
    vessels = ridge * capillary * fill * STYLE["frame"]["capillary_strength"]
    pixels[:] = lerp_rgb(pixels, rgb("hot_crimson"), vessels)
    pixels[:] = lerp_rgb(pixels, rgb("wet_pink"), vessels * 0.28)

    text_zone = np.zeros_like(xf)
    for x0, y0, x1, y1 in STYLE["frame"]["text_zones"]:
        text_zone = np.maximum(
            text_zone,
            ((xf >= x0) & (xf <= x1) & (yf >= y0) & (yf <= y1)).astype(np.float32),
        )
    for base_y, amplitude, frequency, phase, thickness, strength in STYLE["frame"]["sinews"]:
        centre = base_y + amplitude * np.sin(TAU * frequency * xf + phase)
        centre += amplitude * 0.45 * np.sin(TAU * (frequency + 1.7) * xf + phase * 0.6)
        strand = np.exp(-((yf - centre) / thickness) ** 2)
        strand *= 0.78 + 0.22 * np.sin(TAU * (frequency + 3.0) * xf + phase * 1.4)
        weight = strand * fill * strength * (1.0 - text_zone * STYLE["frame"]["sinew_text_suppression"])
        pixels[:] = lerp_rgb(pixels, rgb("artery"), weight)
        highlight = np.exp(-((yf - centre + thickness * 0.55) / (thickness * 0.55)) ** 2)
        pixels[:] = lerp_rgb(pixels, rgb("wet_pink"), highlight * weight * 0.44)
        glint = smoothstep(0.955, 0.995, noise) * highlight * weight
        pixels[:] = lerp_rgb(pixels, rgb("bone"), glint * 0.26)

    darken_normalized_zones(
        pixels, xf, yf, STYLE["frame"]["text_zones"], fill,
        STYLE["frame"]["text_darken"],
    )
    add_nodules(pixels, xf, yf, STYLE["frame"]["nodules"], STYLE["frame"]["nodule_strength"])
    out[..., :3] = clamp8(pixels)
    out[alpha == 0, :3] = 0
    return out


def paint_power_bar(source):
    alpha = source[..., 3]
    out, line, ridge, capillary, _noise, xf, yf = organic_paint(
        alpha, STYLE["paint"]["power_seed"], wet_amount=0.40, bone_amount=0.42, reference=source,
    )
    pixels = out[..., :3].astype(np.float32)
    fill = 1.0 - line
    slot_zone = smoothstep(0.16, 0.28, yf) * (1.0 - smoothstep(0.72, 0.84, yf))
    pixels[:] = lerp_rgb(
        pixels, rgb("black_red"), fill * slot_zone * STYLE["power"]["slot_darken"],
    )
    veins = ridge * capillary * fill * STYLE["power"]["capillary_strength"]
    pixels[:] = lerp_rgb(pixels, rgb("crimson"), veins)
    rails = (1.0 - smoothstep(STYLE["power"]["rail_top"] - 0.05, STYLE["power"]["rail_top"] + 0.05, yf))
    rails += smoothstep(STYLE["power"]["rail_bottom"] - 0.05, STYLE["power"]["rail_bottom"] + 0.05, yf)
    rails = np.clip(rails, 0.0, 1.0) * line
    pixels[:] = lerp_rgb(pixels, rgb("bone"), rails * 0.34)
    pixels[:] = lerp_rgb(pixels, rgb("hot_crimson"), line * (1.0 - rails) * 0.12)
    out[..., :3] = clamp8(pixels)
    out[alpha == 0, :3] = 0
    return out


def paint_power_slot_lit(source):
    alpha = source[..., 3]
    out, line, ridge, capillary, _noise, xf, yf = organic_paint(
        alpha, STYLE["paint"]["lit_seed"], wet_amount=0.54, bone_amount=0.28, reference=source,
    )
    pixels = out[..., :3].astype(np.float32)
    cx = (xf - 0.5) * 2.0
    cy = (yf - 0.5) * 2.0
    radius = np.sqrt(cx * cx + (cy * 1.55) ** 2)
    core = np.exp(-radius * radius * 2.1)
    rings = 0.5 + 0.5 * np.sin(radius * STYLE["lit_slot"]["ring_frequency"] - 0.8)
    rings = smoothstep(0.55, 0.95, rings) * np.exp(-radius * radius * 1.1)
    rim = np.exp(-((radius - 0.88) / 0.09) ** 2)
    pixels[:] = lerp_rgb(pixels, rgb("hot_crimson"), core * STYLE["lit_slot"]["core_strength"])
    pixels[:] = lerp_rgb(pixels, rgb("wet_pink"), rings * STYLE["lit_slot"]["ring_strength"])
    pixels[:] = lerp_rgb(pixels, rgb("bone"), rim * line * STYLE["lit_slot"]["rim_strength"])
    pixels[:] = lerp_rgb(pixels, rgb("crimson"), ridge * capillary * 0.16)
    out[..., :3] = clamp8(pixels)
    out[alpha == 0, :3] = 0
    return out


def paint_life_icon(source):
    alpha = source[..., 3]
    out, line, ridge, capillary, _noise, xf, yf = organic_paint(
        alpha, STYLE["paint"]["life_seed"], wet_amount=0.42, bone_amount=0.22, reference=source,
    )
    pixels = out[..., :3].astype(np.float32)
    nose = smoothstep(0.50, 0.96, xf)
    dimple = np.exp(-(((xf - 0.43) / 0.27) ** 2 + ((yf - 0.50) / 0.34) ** 2))
    upper_wet = np.exp(-(((xf - 0.62) / 0.22) ** 2 + ((yf - 0.30) / 0.20) ** 2))
    pixels[:] = lerp_rgb(pixels, rgb("crimson"), nose * STYLE["life"]["nose_strength"])
    pixels[:] = lerp_rgb(pixels, rgb("deep_red"), dimple * STYLE["life"]["dimple_strength"])
    pixels[:] = lerp_rgb(pixels, rgb("wet_pink"), upper_wet * 0.24)
    pixels[:] = lerp_rgb(pixels, rgb("crimson"), line * 0.22 + 0.18)
    pixels[:] = lerp_rgb(pixels, rgb("bone"), line * STYLE["life"]["rim_bone"] * 0.62)
    pixels[:] = lerp_rgb(pixels, rgb("hot_crimson"), ridge * capillary * 0.16)
    out[..., :3] = clamp8(pixels)
    out[alpha == 0, :3] = 0
    return out


def paint_boss_bar_frame(source):
    alpha = source[..., 3]
    out, line, ridge, capillary, _noise, xf, yf = organic_paint(
        alpha, STYLE["paint"]["boss_frame_seed"], wet_amount=0.44, bone_amount=0.40, reference=source,
    )
    pixels = out[..., :3].astype(np.float32)
    fill = 1.0 - line
    track = smoothstep(0.24, 0.36, yf) * (1.0 - smoothstep(0.64, 0.76, yf))
    pixels[:] = lerp_rgb(pixels, rgb("black_red"), fill * track * STYLE["boss"]["track_darken"])
    vessel_wave = 0.5 + 0.5 * np.sin(TAU * (9.0 * xf + 0.18 * yf) + 0.9 * np.sin(TAU * 3.0 * xf))
    vessel = smoothstep(0.68, 0.97, vessel_wave) * fill * STYLE["boss"]["vein_strength"]
    pixels[:] = lerp_rgb(pixels, rgb("artery"), vessel)
    pixels[:] = lerp_rgb(pixels, rgb("wet_pink"), vessel * ridge * 0.30)
    pixels[:] = lerp_rgb(pixels, rgb("bone"), line * capillary * 0.18)
    out[..., :3] = clamp8(pixels)
    out[alpha == 0, :3] = 0
    return out


def paint_boss_bar_fill(source):
    alpha = source[..., 3]
    out, line, ridge, capillary, _noise, xf, yf = organic_paint(
        alpha, STYLE["paint"]["boss_fill_seed"], wet_amount=0.52, bone_amount=0.24, reference=source,
    )
    pixels = out[..., :3].astype(np.float32)
    vertical = np.exp(-((yf - 0.5) / 0.29) ** 2)
    core = np.exp(-((yf - 0.5) / 0.16) ** 2)
    pulse = np.zeros_like(xf)
    for centre in (0.25, 0.75):
        dx = np.minimum((xf - centre) % 1.0, (centre - xf) % 1.0)
        pulse += np.exp(-(dx / 0.095) ** 2)
    pulse = np.clip(pulse, 0.0, 1.0) * vertical
    pixels[:] = lerp_rgb(pixels, rgb("crimson"), vertical * 0.52)
    pixels[:] = lerp_rgb(pixels, rgb("hot_crimson"), core * STYLE["boss"]["fill_core_strength"])
    pixels[:] = lerp_rgb(pixels, rgb("wet_pink"), pulse * STYLE["boss"]["fill_pulse_strength"])
    pixels[:] = lerp_rgb(pixels, rgb("bone"), pulse * ridge * 0.16)
    edge_shade = smoothstep(0.34, 0.50, np.abs(yf - 0.5))
    pixels[:] = lerp_rgb(pixels, rgb("deep_red"), edge_shade * 0.32)
    out[..., :3] = clamp8(pixels)
    out[alpha == 0, :3] = 0
    # This strip tiles horizontally. The waveform is periodic by construction;
    # copying column zero removes any final floating-point sampling difference.
    out[:, -1, :] = out[:, 0, :]
    return out


def draw_rect(image, x, y, width, height, color):
    x0, x1 = max(0, int(x)), min(image.shape[1], int(x + width))
    y0, y1 = max(0, int(y)), min(image.shape[0], int(y + height))
    if x0 < x1 and y0 < y1:
        image[y0:y1, x0:x1, :3] = color[:3]
        image[y0:y1, x0:x1, 3] = color[3]


def draw_text(image, x, y, text, color=None, scale=2):
    if color is None:
        color = STYLE["sheet"]["label"] + (255,)
    cursor = int(x)
    for char in text.upper():
        pattern = FONT.get(char, FONT[" "])
        for row, bits in enumerate(pattern):
            for col, bit in enumerate(bits):
                if bit == "1":
                    draw_rect(image, cursor + col * scale, int(y) + row * scale, scale, scale, color)
        cursor += (len(pattern[0]) + 1) * scale


def overlay_color_rect(image, x0, y0, x1, y1, color, alpha):
    x0, x1 = max(0, int(x0)), min(image.shape[1], int(x1))
    y0, y1 = max(0, int(y0)), min(image.shape[0], int(y1))
    if x0 >= x1 or y0 >= y1:
        return
    region = image[y0:y1, x0:x1].astype(np.float32)
    src = np.zeros_like(region)
    src[..., :3] = np.asarray(color, dtype=np.float32)
    src[..., 3] = alpha * 255.0
    image[y0:y1, x0:x1] = clamp8(alpha_over(region, src))


def composite_at(dst, src, xpos, ypos):
    xpos, ypos = int(xpos), int(ypos)
    height, width = src.shape[:2]
    x0, y0 = max(0, xpos), max(0, ypos)
    x1, y1 = min(dst.shape[1], xpos + width), min(dst.shape[0], ypos + height)
    if x0 >= x1 or y0 >= y1:
        return
    sx0, sy0 = x0 - xpos, y0 - ypos
    region = dst[y0:y1, x0:x1].astype(np.float32)
    piece = src[sy0:sy0 + (y1 - y0), sx0:sx0 + (x1 - x0)].astype(np.float32)
    dst[y0:y1, x0:x1] = clamp8(alpha_over(region, piece))


def build_background_composite():
    canvas = np.zeros((1080, 1920, 4), dtype=np.float32)
    canvas[..., :3] = rgb("void")
    canvas[..., 3] = 255.0
    for filename in BACKGROUND_FILES:
        layer = read_png(os.path.join(LEVEL3_BG_DIR, filename)).astype(np.float32)
        canvas = alpha_over(canvas, layer)
    return resize_bilinear(clamp8(canvas), SHEET_SIZE[0], SHEET_SIZE[1])


def build_contact_sheet(images):
    sheet = build_background_composite().astype(np.float32)
    frame = resize_bilinear(images["hud_frame.png"], SHEET_SIZE[0], SHEET_SIZE[1]).astype(np.float32)
    sheet = alpha_over(sheet, frame)

    # A quiet blood-red review grid keeps the opaque sheet cohesive without
    # pretending to be part of the game overlay.
    sheet[::36, :, :3] += 2.0
    sheet[:, ::36, :3] += 2.0

    x0, y0, x1, y1 = STYLE["sheet"]["panel_rect"]
    overlay_color_rect(
        sheet, x0, y0, x1, y1,
        STYLE["sheet"]["panel"], STYLE["sheet"]["panel_alpha"],
    )
    edge = STYLE["sheet"]["edge"] + (255,)
    draw_rect(sheet, x0, y0, x1 - x0, 2, edge)
    draw_rect(sheet, x0, y1 - 2, x1 - x0, 2, edge)
    draw_rect(sheet, x0, y0, 2, y1 - y0, edge)
    draw_rect(sheet, x1 - 2, y0, 2, y1 - y0, edge)

    draw_text(sheet, 28, 16, "CRIMSON VEIN HUD", scale=3)
    draw_text(sheet, 828, 318, "BOSS BAR", scale=2)
    draw_text(sheet, 828, 405, "BOSS FILL", scale=2)
    draw_text(sheet, 828, 530, "POWER BAR", scale=2)
    draw_text(sheet, 1064, 405, "LIT SLOT", scale=2)
    draw_text(sheet, 1404, 405, "LIFE", scale=2)

    for filename, (xpos, ypos, scale) in STYLE["sheet"]["placements"].items():
        source = images[filename]
        width = max(1, int(round(source.shape[1] * scale)))
        height = max(1, int(round(source.shape[0] * scale)))
        piece = resize_bilinear(source, width, height)
        composite_at(sheet, piece, xpos, ypos)

    sheet[..., 3] = 255.0
    return clamp8(sheet)


def render_all(out_dir):
    os.makedirs(out_dir, exist_ok=True)
    sources = {
        filename: read_png(os.path.join(LEVEL1_DIR, filename))
        for filename in ASSET_FILES
    }
    painters = {
        "hud_frame.png": paint_frame,
        "hud_life_icon.png": paint_life_icon,
        "hud_power_bar.png": paint_power_bar,
        "hud_power_slot_lit.png": paint_power_slot_lit,
        "hud_boss_bar_frame.png": paint_boss_bar_frame,
        "hud_boss_bar_fill.png": paint_boss_bar_fill,
    }
    images = {}
    for filename in ASSET_FILES:
        alpha = sources[filename][..., 3]
        image = painters[filename](sources[filename])
        if image.shape != sources[filename].shape:
            raise AssertionError(filename + " changed dimensions")
        images[filename] = image
        write_png(os.path.join(out_dir, filename), image)
    sheet = build_contact_sheet(images)
    if tuple(sheet.shape[:2]) != (SHEET_SIZE[1], SHEET_SIZE[0]):
        raise AssertionError("contact sheet has incorrect dimensions")
    write_png(os.path.join(out_dir, "contact_sheet.png"), sheet)
    return images


def main():
    render_all(OUT_DIR)
    print("wrote level 3 Crimson Vein HUD assets to " + OUT_DIR)


if __name__ == "__main__":
    main()
