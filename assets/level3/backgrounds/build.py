"""Deterministic procedural parallax backgrounds for level 3, Crimson Vein.

The script uses numpy for raster generation and the Python standard library for
PNG output.  System Python does not need numpy: when run directly it re-executes
itself once through the installed headless Blender Python, which ships numpy.

Run from the repository root:
    python3 assets/level3/backgrounds/build.py

Set LEVEL3BG_OUT to write the same deliverables into another directory.
"""
import math
import os
import random
import shutil
import struct
import sys
import zlib

try:
    import numpy as np
except ImportError:  # pragma: no cover - exercised only outside Blender Python
    blender = os.environ.get("BLENDER") or shutil.which("blender")
    if blender and os.environ.get("LEVEL3BG_BLENDER") != "1":
        env = dict(os.environ, LEVEL3BG_BLENDER="1")
        os.execvpe(
            blender,
            [blender, "-b", "--factory-startup", "-noaudio", "-P", os.path.abspath(__file__)],
            env,
        )
    raise

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
OUT_DIR = os.environ.get("LEVEL3BG_OUT") or SCRIPT_DIR

WIDTH = 1920
HEIGHT = 1080
SHEET_SIZE = (1600, 900)
PNG_COMPRESS_LEVEL = 6

STYLE = {
    "seeds": {
        "motes": 31031,
        "glints": 31032,
        "strands": 31033,
        "drips": 31034,
        "pools": 31035,
    },
    "palette": {
        "void": (5, 1, 6),
        "black_red": (13, 2, 8),
        "deep_red": (37, 4, 13),
        "maroon": (72, 8, 21),
        "artery": (124, 15, 32),
        "crimson": (178, 30, 49),
        "hot_crimson": (224, 55, 67),
        "bruise_dark": (42, 6, 16),
        "bruise": (92, 14, 32),
        "violet_shadow": (48, 8, 18),
        "membrane": (128, 22, 40),
        "wet_pink": (214, 64, 72),
        "bone": (232, 214, 186),
        # Ivory, not the old muddy tan. Highlights stay bone; nothing reads grey.
        "dim_bone": (214, 196, 170),
    },
    "sky": {
        # Sparse crimson motes. The old bone/pink field read as white speckle.
        "mote_count": 18,
        "mote_alpha": 0.14,
        "grain_strength": 0.45,
    },
    "far": {
        "vessel_curves": (
            # base y, amplitude, x frequency, phase, thickness, alpha, colour key
            (505, 42, 2, 0.25, 19, 0.20, "bruise_dark"),
            (575, 58, 3, 1.60, 24, 0.27, "maroon"),
            (650, 48, 2, 2.70, 30, 0.31, "deep_red"),
            (735, 72, 4, 0.90, 26, 0.28, "bruise_dark"),
            (820, 54, 3, 2.15, 34, 0.34, "maroon"),
            (910, 44, 2, 4.40, 42, 0.38, "deep_red"),
        ),
        "capillaries": (
            (430, 30, 7, 0.20, 5, 0.11),
            (486, 44, 8, 2.10, 4, 0.10),
            (548, 36, 9, 4.00, 4, 0.12),
            (620, 50, 8, 1.10, 5, 0.12),
            (690, 42, 10, 3.30, 4, 0.11),
            (770, 54, 9, 5.20, 5, 0.13),
            (850, 46, 11, 0.70, 4, 0.12),
            (940, 38, 10, 2.80, 5, 0.13),
        ),
    },
    "mid": {
        "membranes": (
            # centre x fraction, slope, width fraction, vertical centre, vertical width, alpha
            (0.10, 0.17, 0.025, 0.48, 0.27, 0.32),
            (0.36, -0.12, 0.022, 0.53, 0.24, 0.29),
            (0.62, 0.14, 0.027, 0.47, 0.25, 0.33),
            (0.88, -0.16, 0.023, 0.54, 0.25, 0.29),
        ),
        "valves": (
            # x fraction, top(1)/bottom(-1), radius x, radius y
            (0.115, 1, 92, 54),
            (0.345, -1, 104, 62),
            (0.585, 1, 88, 50),
            (0.815, -1, 112, 66),
        ),
        "glint_count": 42,
    },
    "near": {
        "top_strands": (
            # x fraction, width px, reach px, sway px, vertical frequency, phase
            (0.045, 24, 178, 20, 2.3, 0.1),
            (0.170, 15, 152, 28, 1.8, 1.4),
            (0.315, 28, 198, 22, 2.1, 2.2),
            (0.485, 17, 168, 34, 1.7, 3.1),
            (0.660, 26, 204, 24, 2.0, 4.2),
            (0.820, 15, 158, 30, 1.9, 5.0),
            (0.955, 22, 186, 18, 2.4, 0.8),
        ),
        "bottom_strands": (
            (0.095, 25, 190, 24, 2.0, 1.1),
            (0.250, 16, 162, 30, 1.8, 2.6),
            (0.420, 30, 210, 22, 2.2, 3.4),
            (0.585, 18, 174, 32, 1.7, 4.7),
            (0.745, 27, 204, 25, 2.1, 5.5),
            (0.900, 16, 168, 28, 1.9, 0.4),
        ),
    },
}

LAYER_FILES = (
    "bg_l3a_sky.png",
    "bg_l3a_far.png",
    "bg_l3a_mid.png",
    "bg_l3a_near.png",
)


def rgb(name):
    return np.array(STYLE["palette"][name], dtype=np.float32)


def clamp8(values):
    return np.clip(values, 0, 255).astype(np.uint8)


def smoothstep(edge0, edge1, values):
    t = np.clip((values - edge0) / (edge1 - edge0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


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


def normalize_edges(image):
    # The horizontal period is continuous mathematically; copying the first
    # sample to the last removes the final one-pixel sampling discontinuity.
    image[:, -1, :] = image[:, 0, :]
    return image


def alpha_over(dst, src):
    """Alpha-composite two float RGBA arrays of equal shape, returning floats."""
    src_a = src[..., 3:4] / 255.0
    dst_a = dst[..., 3:4] / 255.0
    out_a = src_a + dst_a * (1.0 - src_a)
    out_rgb = (
        src[..., :3] * src_a + dst[..., :3] * dst_a * (1.0 - src_a)
    ) / np.maximum(out_a, 1.0 / 255.0)
    return np.concatenate((out_rgb, out_a * 255.0), axis=2)


def overlay_full(image, color, alpha):
    """Composite one unpremultiplied colour with a per-pixel alpha over image."""
    src = np.empty_like(image, dtype=np.float32)
    src[..., :3] = np.asarray(color, dtype=np.float32)
    src[..., 3] = np.clip(alpha, 0.0, 1.0) * 255.0
    image[...] = alpha_over(image.astype(np.float32), src)


def blend_patch(image, color, alpha_mask, x0, y0):
    if alpha_mask.size == 0:
        return
    x1 = x0 + alpha_mask.shape[1]
    y1 = y0 + alpha_mask.shape[0]
    if x0 < 0 or y0 < 0 or x1 > WIDTH or y1 > HEIGHT:
        raise ValueError("blend_patch must be clipped before compositing")
    patch = image[y0:y1, x0:x1].astype(np.float32)
    src_a = np.clip(alpha_mask, 0.0, 1.0).astype(np.float32)[..., None]
    dst_a = patch[..., 3:4] / 255.0
    out_a = src_a + dst_a * (1.0 - src_a)
    color_rgb = np.asarray(color, dtype=np.float32)
    out_rgb = (
        color_rgb * src_a + patch[..., :3] * dst_a * (1.0 - src_a)
    ) / np.maximum(out_a, 1.0 / 255.0)
    patch[..., :3] = out_rgb
    patch[..., 3] = out_a[..., 0] * 255.0
    image[y0:y1, x0:x1] = clamp8(patch)


def stamp_ellipse(image, cx, cy, rx, ry, color_name, alpha, soft_edge=0.18):
    """Stamp a wrapped, soft-edged ellipse into a full-size image."""
    color = rgb(color_name)
    for shifted_cx in (cx - WIDTH, cx, cx + WIDTH):
        x0 = int(math.floor(shifted_cx - rx - 1))
        x1 = int(math.ceil(shifted_cx + rx + 1))
        y0 = int(math.floor(cy - ry - 1))
        y1 = int(math.ceil(cy + ry + 1))
        cx0, cx1 = max(0, x0), min(WIDTH, x1)
        cy0, cy1 = max(0, y0), min(HEIGHT, y1)
        if cx0 >= cx1 or cy0 >= cy1:
            continue
        ys, xs = np.mgrid[cy0:cy1, cx0:cx1].astype(np.float32)
        dist2 = ((xs - shifted_cx) / max(rx, 1.0)) ** 2 + ((ys - cy) / max(ry, 1.0)) ** 2
        edge = max(soft_edge, 0.001)
        mask = np.clip((1.0 - dist2) / edge, 0.0, 1.0) * alpha
        blend_patch(image, color, mask, cx0, cy0)


def stamp_vertical_streak(image, cx, cy, rx, ry, color_name, alpha):
    stamp_ellipse(image, cx, cy, rx, ry, color_name, alpha, soft_edge=0.45)


def coordinates():
    x = np.arange(WIDTH, dtype=np.float32)
    y = np.arange(HEIGHT, dtype=np.float32)
    return x, y, (2.0 * math.pi * x / WIDTH)


def build_sky():
    x, y, phase = coordinates()
    v = (y / float(HEIGHT - 1))[:, None]
    p = phase[None, :]

    stops = np.array([
        STYLE["palette"]["void"],
        STYLE["palette"]["black_red"],
        STYLE["palette"]["deep_red"],
        STYLE["palette"]["maroon"],
    ], dtype=np.float32)
    # Piecewise vertical gradient through void -> arterial red -> dark maroon.
    first = smoothstep(0.0, 0.52, v)
    second = smoothstep(0.44, 1.0, v)
    base = stops[0] * (1.0 - first) + stops[1] * first
    base = base * (1.0 - second) + (stops[2] * 0.72 + stops[3] * 0.28) * second

    slow = np.sin(2.0 * p + 0.45) + 0.52 * np.sin(5.0 * p + 1.8) + 0.28 * np.sin(9.0 * p + 4.1)
    cloud = 0.5 + 0.5 * np.sin(
        3.0 * p + 1.35 * np.sin(4.0 * p + 0.8) + 4.8 * v + 0.55 * np.sin(11.0 * p - 2.0 * v)
    )
    arterial_band = np.exp(-((v - 0.64) / 0.22) ** 2) * (0.45 + 0.55 * (0.5 + 0.5 * slow))
    upper_gloom = np.exp(-((v - 0.12) / 0.30) ** 2) * (0.5 + 0.5 * np.sin(6.0 * p + 1.2))
    grain = (
        np.sin(17.0 * p + 12.0 * v)
        + 0.55 * np.sin(31.0 * p - 17.0 * v + 0.8)
        + 0.35 * np.sin(47.0 * p + 23.0 * v + 2.3)
    )

    pixels = np.zeros((HEIGHT, WIDTH, 4), dtype=np.float32)
    modulation = 0.78 + 0.20 * cloud + 0.06 * slow
    pixels[..., :3] = base[:, None, :] * modulation[..., None]
    pixels[..., 0] += arterial_band * 54.0
    pixels[..., 1] += arterial_band * 4.5
    pixels[..., 2] += arterial_band * 10.0
    pixels[..., 2] += upper_gloom * 8.0
    pixels[..., :3] -= (cloud * upper_gloom * 10.0)[..., None]
    pixels[..., :3] += grain[..., None] * (STYLE["sky"]["grain_strength"] * (0.25 + 0.75 * v))[:, :, None]
    pixels[..., 3] = 255.0
    image = clamp8(pixels).astype(np.float32)

    rng = random.Random(STYLE["seeds"]["motes"])
    mote_colors = ("crimson", "maroon", "artery", "deep_red")
    for index in range(STYLE["sky"]["mote_count"]):
        cx = rng.randrange(0, WIDTH)
        cy = int(HEIGHT * (0.08 + 0.82 * rng.random()))
        radius = 1.1 + 2.8 * rng.random() ** 2
        stretch = 1.0 + 1.8 * rng.random()
        color_name = mote_colors[min(len(mote_colors) - 1, int(rng.random() * len(mote_colors)))]
        alpha = STYLE["sky"]["mote_alpha"] * (0.25 + 0.75 * rng.random())
        if index % 5 == 0:
            alpha *= 0.55
        stamp_vertical_streak(image, cx, cy, radius * stretch, radius, color_name, alpha)

    return normalize_edges(clamp8(image))


def add_curve(image, base_y, amplitude, frequency, curve_phase, thickness, alpha, color_name,
              secondary=0.0, secondary_frequency=5, vertical_fade=None):
    x, y, phase = coordinates()
    yy = y[:, None]
    pp = phase[None, :]
    centre = (
        base_y
        + amplitude * np.sin(frequency * pp + curve_phase)
        + secondary * np.sin(secondary_frequency * pp + 0.7 * curve_phase)
    )
    dist = (yy - centre) / max(float(thickness), 1.0)
    shape = np.exp(-dist * dist)
    if vertical_fade is not None:
        shape *= smoothstep(vertical_fade[0], vertical_fade[1], yy)
    overlay_full(image, rgb(color_name), shape * alpha)


def build_far():
    image = np.zeros((HEIGHT, WIDTH, 4), dtype=np.float32)
    x, y, phase = coordinates()
    yy = y[:, None]
    pp = phase[None, :]

    # Low-contrast vessel wall silhouettes gather around the lower horizon band.
    lower_edge = (
        760.0
        + 48.0 * np.sin(2.0 * pp + 0.5)
        + 24.0 * np.sin(5.0 * pp + 2.0)
    )
    lower_alpha = smoothstep(lower_edge - 34.0, lower_edge + 120.0, yy) * 0.54
    overlay_full(image, rgb("bruise_dark"), lower_alpha)

    upper_edge = (
        178.0
        + 36.0 * np.sin(3.0 * pp + 1.3)
        + 15.0 * np.sin(7.0 * pp + 0.2)
    )
    upper_alpha = (1.0 - smoothstep(upper_edge - 88.0, upper_edge + 16.0, yy)) * 0.22
    overlay_full(image, rgb("black_red"), upper_alpha)

    for params in STYLE["far"]["vessel_curves"]:
        base_y, amplitude, frequency, curve_phase, thickness, alpha, color_name = params
        add_curve(
            image, base_y, amplitude, frequency, curve_phase, thickness, alpha, color_name,
            secondary=amplitude * 0.32, secondary_frequency=frequency + 3,
        )

    # Fine capillary webs are deliberately faint and sit mostly below mid-screen.
    for base_y, amplitude, frequency, curve_phase, thickness, alpha in STYLE["far"]["capillaries"]:
        add_curve(
            image, base_y, amplitude, frequency, curve_phase, thickness, alpha, "maroon",
            secondary=amplitude * 0.45, secondary_frequency=frequency + 4,
            vertical_fade=(310.0, 520.0),
        )
        mirrored = base_y + 42.0 * math.sin(curve_phase)
        add_curve(
            image, mirrored, amplitude * 0.62, frequency + 2, curve_phase + 1.9,
            max(3.0, thickness * 0.75), alpha * 0.72, "bruise",
            vertical_fade=(360.0, 560.0),
        )

    # Occasional dim arterial glows embedded in the silhouette web.
    for cx, cy, rx, ry in (
        (240, 690, 180, 18),
        (690, 790, 230, 22),
        (1180, 620, 170, 15),
        (1630, 850, 210, 20),
    ):
        stamp_ellipse(image, cx, cy, rx, ry, "artery", 0.10, soft_edge=0.65)

    return normalize_edges(clamp8(image))


def build_mid():
    image = np.zeros((HEIGHT, WIDTH, 4), dtype=np.float32)
    x, y, phase = coordinates()
    yy = y[:, None]
    pp = phase[None, :]
    xf = (x / float(WIDTH))[None, :]
    yf = yy / float(HEIGHT)

    top_edge = (
        168.0
        + 46.0 * np.sin(2.0 * pp + 0.7)
        + 26.0 * np.sin(5.0 * pp + 2.6)
        + 10.0 * np.sin(11.0 * pp + 0.3)
    )
    bottom_edge = (
        900.0
        + 52.0 * np.sin(2.0 * pp + 2.0)
        + 28.0 * np.sin(5.0 * pp + 0.9)
        + 12.0 * np.sin(10.0 * pp + 3.8)
    )
    top_alpha = 1.0 - smoothstep(top_edge - 18.0, top_edge + 34.0, yy)
    bottom_alpha = smoothstep(bottom_edge - 34.0, bottom_edge + 18.0, yy)
    wall_alpha = np.maximum(top_alpha, bottom_alpha) * 0.91

    rib_carrier = (
        0.56 * np.sin(13.0 * pp + yy * 0.038)
        + 0.31 * np.sin(23.0 * pp - yy * 0.021 + 1.2)
        + 0.20 * np.sin(37.0 * pp + yy * 0.012 + 2.5)
    )
    ribs = 0.5 + 0.5 * rib_carrier
    flesh_shade = 0.40 + 0.58 * ribs
    red_mix = 0.28 + 0.48 * (0.5 + 0.5 * np.sin(7.0 * pp + yy * 0.017 + 0.9))
    base_colour = (
        rgb("maroon") * (1.0 - red_mix[..., None])
        + rgb("crimson") * red_mix[..., None]
    ) * flesh_shade[..., None]

    src = np.zeros_like(image)
    src[..., :3] = base_colour
    src[..., 3] = wall_alpha * 255.0
    image[...] = alpha_over(image, src)

    # Deep creases between the ribs, with sparse warm wet ridges.
    crease = (1.0 - ribs) ** 2 * wall_alpha
    overlay_full(image, rgb("black_red"), crease * 0.28)
    wet = smoothstep(0.78, 0.98, ribs) * smoothstep(0.20, 0.65, wall_alpha)
    overlay_full(image, rgb("wet_pink"), wet * 0.18)
    bone_wet = smoothstep(0.90, 1.0, ribs) * smoothstep(0.35, 0.85, wall_alpha)
    overlay_full(image, rgb("bone"), bone_wet * 0.08)
    # Sinew striations and a slow vein web, baked into the rib walls.
    sinew = 0.5 + 0.5 * np.sin(41.0 * pp + yy * 0.09 + 1.7 * np.sin(6.0 * pp))
    vein = np.exp(-((np.sin(7.5 * pp + yy * 0.012) * 1.4) ** 2) * 18.0)
    overlay_full(image, rgb("black_red"), sinew * wall_alpha * 0.28)
    overlay_full(image, rgb("hot_crimson"), vein * wall_alpha * 0.22)

    # Translucent diagonal membrane sheets. Their x coordinate is evaluated on
    # the unit circle, so the sheets remain part of one horizontal period.
    for centre, slope, width, vertical_centre, vertical_width, alpha in STYLE["mid"]["membranes"]:
        dx = (xf - centre - slope * (yf - 0.5) + 0.5) % 1.0 - 0.5
        edge_waver = 1.0 + 0.20 * np.sin(7.0 * pp + 31.0 * yf + centre * 19.0)
        sheet = np.exp(-(dx / (width * edge_waver)) ** 2)
        vertical = np.exp(-((yf - vertical_centre) / vertical_width) ** 2)
        fibres = 0.70 + 0.30 * (
            0.5 + 0.5 * np.sin(2.0 * math.pi * 19.0 * yf + 2.4 * np.sin(5.0 * pp) + centre * 23.0)
        )
        membrane_alpha = sheet * vertical * alpha * fibres
        overlay_full(image, rgb("membrane"), membrane_alpha)
        rim = np.exp(-((np.abs(dx) - width * 1.8) / (width * 0.45)) ** 2) * vertical
        overlay_full(image, rgb("wet_pink"), rim * alpha * fibres * 0.16)

    # Valve mouths interrupt the walls as dark openings with glossy red lips.
    for fraction, side, rx, ry in STYLE["mid"]["valves"]:
        cx = fraction * WIDTH
        wave_at_cx = math.sin(2.0 * (2.0 * math.pi * fraction) + (0.7 if side > 0 else 2.0))
        if side > 0:
            cy = 178.0 + 40.0 * wave_at_cx
        else:
            cy = 902.0 - 44.0 * wave_at_cx
        # Wet arterial throats: deep red and maroon, with a bone-ivory lip.
        # The old void fill read as a muddy black tube.
        stamp_ellipse(image, cx, cy, rx * 1.12, ry * 1.10, "maroon", 0.96, soft_edge=0.16)
        stamp_ellipse(image, cx, cy + side * 3, rx * 0.78, ry * 0.66, "deep_red", 0.98, soft_edge=0.18)
        stamp_ellipse(image, cx, cy + side * 2, rx * 0.46, ry * 0.36, "crimson", 0.55, soft_edge=0.28)
        stamp_ellipse(image, cx - rx * 0.22, cy - side * ry * 0.36, rx * 0.42, ry * 0.14, "hot_crimson", 0.42, soft_edge=0.48)
        stamp_ellipse(image, cx + rx * 0.16, cy - side * ry * 0.16, rx * 0.22, ry * 0.08, "bone", 0.34, soft_edge=0.46)

    # Small deterministic specular glints sit on the top and bottom tissue only.
    rng = random.Random(STYLE["seeds"]["glints"])
    for _unused in range(STYLE["mid"]["glint_count"]):
        cx = rng.randrange(0, WIDTH)
        if rng.random() < 0.5:
            cy = rng.randrange(32, 230)
            direction = 1
        else:
            cy = rng.randrange(850, HEIGHT - 24)
            direction = -1
        length = 7.0 + 20.0 * rng.random()
        width = 1.1 + 2.3 * rng.random()
        color_name = "bone" if rng.random() < 0.18 else "hot_crimson"
        stamp_vertical_streak(
            image, cx, cy, width, length, color_name,
            0.14 + 0.20 * rng.random(),
        )
        if rng.random() < 0.34:
            stamp_vertical_streak(
                image, cx + direction * width * 2.2, cy + direction * length * 0.25,
                width * 0.55, length * 0.35, "bone", 0.08,
            )

    # Ceiling drips and floor pools. They stay on the rib walls, out of the
    # bright centre of the lane, and use the same horizontal period.
    drip_rng = random.Random(STYLE["seeds"]["drips"])
    for _unused in range(36):
        cx = drip_rng.randrange(0, WIDTH)
        length = 28.0 + 70.0 * drip_rng.random()
        cy = 168.0 + length * 0.45
        width = 1.6 + 1.8 * drip_rng.random()
        stamp_vertical_streak(image, cx, cy, width, length * 0.5, "crimson", 0.62)
        stamp_ellipse(image, cx, cy + length * 0.48, 4.5 + width, 6.5, "hot_crimson", 0.72, soft_edge=0.35)
    pool_rng = random.Random(STYLE["seeds"]["pools"])
    for index in range(7):
        cx = (index + 0.35 + pool_rng.random() * 0.3) * WIDTH / 7.0
        stamp_ellipse(image, cx, 1012, 108, 26, "maroon", 0.82, soft_edge=0.22)
        stamp_ellipse(image, cx, 1004, 64, 12, "crimson", 0.48, soft_edge=0.34)
        stamp_ellipse(image, cx - 18, 998, 22, 5, "bone", 0.16, soft_edge=0.5)

    return normalize_edges(clamp8(image))


def build_near():
    image = np.zeros((HEIGHT, WIDTH, 4), dtype=np.float32)
    x, y, phase = coordinates()
    yy = y[:, None]
    pp = phase[None, :]
    xf = (x / float(WIDTH))[None, :]

    top_lip = (
        82.0
        + 36.0 * np.sin(2.0 * pp + 1.1)
        + 22.0 * np.sin(5.0 * pp + 3.0)
        + 9.0 * np.sin(12.0 * pp + 0.4)
    )
    bottom_lip = (
        1002.0
        + 34.0 * np.sin(2.0 * pp + 2.4)
        + 20.0 * np.sin(5.0 * pp + 0.5)
        + 8.0 * np.sin(11.0 * pp + 4.4)
    )
    upper = 1.0 - smoothstep(top_lip - 22.0, top_lip + 20.0, yy)
    lower = smoothstep(bottom_lip - 20.0, bottom_lip + 22.0, yy)
    lip_alpha = np.maximum(upper, lower) * 0.84

    texture = 0.5 + 0.5 * (
        np.sin(17.0 * pp + yy * 0.045)
        + 0.45 * np.sin(29.0 * pp - yy * 0.025 + 1.8)
    ) / 1.45
    lip_color = (
        rgb("black_red") * (0.72 + 0.18 * texture[..., None])
        + rgb("bruise_dark") * (0.20 + 0.12 * texture[..., None])
    )
    src = np.zeros_like(image)
    src[..., :3] = lip_color
    src[..., 3] = lip_alpha * 255.0
    image[...] = alpha_over(image, src)

    # Near sinews are separate hanging/rising strands rather than a solid wall.
    def strand_alpha(centre, width_px, reach, sway, frequency, strand_phase, from_top):
        yn = yy if from_top else (HEIGHT - 1.0 - yy)
        envelope = (1.0 - smoothstep(reach * 0.55, reach, yn)) * smoothstep(-8.0, 18.0, yn)
        swayed = centre + (sway / WIDTH) * np.sin(frequency * math.pi * yn / max(reach, 1.0) + strand_phase)
        dx = (xf - swayed + 0.5) % 1.0 - 0.5
        return np.exp(-((dx * WIDTH) / width_px) ** 2) * envelope

    for params in STYLE["near"]["top_strands"]:
        alpha = strand_alpha(*params, from_top=True)
        overlay_full(image, rgb("maroon"), alpha * 0.92)
        overlay_full(image, rgb("crimson"), alpha * 0.34)
        highlight = np.roll(alpha, 3, axis=1)
        overlay_full(image, rgb("hot_crimson"), highlight * 0.16)

    for params in STYLE["near"]["bottom_strands"]:
        alpha = strand_alpha(*params, from_top=False)
        overlay_full(image, rgb("maroon"), alpha * 0.92)
        overlay_full(image, rgb("deep_red"), alpha * 0.40)
        highlight = np.roll(alpha, -3, axis=1)
        overlay_full(image, rgb("bone"), highlight * 0.08)

    # The gameplay lane must remain unobstructed: exactly the middle 60% of the
    # frame (20%-80%) is transparent regardless of the lip/strand noise above.
    image[int(HEIGHT * 0.20):int(HEIGHT * 0.80) + 1, :, 3] = 0.0
    return normalize_edges(clamp8(image))


FONT = {
    "A": ("010", "101", "111", "101", "101"),
    "C": ("111", "100", "100", "100", "111"),
    "D": ("110", "101", "101", "101", "110"),
    "E": ("111", "100", "110", "100", "111"),
    "F": ("111", "100", "110", "100", "100"),
    "I": ("111", "010", "010", "010", "111"),
    "K": ("101", "101", "110", "101", "101"),
    "L": ("100", "100", "100", "100", "111"),
    "M": ("101", "111", "111", "101", "101"),
    "N": ("101", "111", "111", "111", "101"),
    "O": ("111", "101", "101", "101", "111"),
    "P": ("111", "101", "111", "100", "100"),
    "R": ("111", "101", "110", "101", "101"),
    "S": ("111", "100", "111", "001", "111"),
    "T": ("111", "010", "010", "010", "010"),
    "V": ("101", "101", "101", "101", "010"),
    "Y": ("101", "101", "010", "010", "010"),
    "0": ("111", "101", "101", "101", "111"),
    "1": ("010", "110", "010", "010", "111"),
    "2": ("111", "001", "111", "100", "111"),
    "3": ("111", "001", "111", "001", "111"),
    "4": ("101", "101", "111", "001", "001"),
    "5": ("111", "100", "111", "001", "111"),
    "6": ("111", "100", "111", "101", "111"),
    "7": ("111", "001", "001", "010", "010"),
    "8": ("111", "101", "111", "101", "111"),
    "9": ("111", "101", "111", "001", "111"),
    "-": ("000", "000", "111", "000", "000"),
    "_": ("000", "000", "000", "000", "111"),
    " ": ("000", "000", "000", "000", "000"),
}


def draw_rect(image, x, y, width, height, color):
    x0, x1 = max(0, x), min(image.shape[1], x + width)
    y0, y1 = max(0, y), min(image.shape[0], y + height)
    if x0 < x1 and y0 < y1:
        image[y0:y1, x0:x1, :3] = color[:3]
        image[y0:y1, x0:x1, 3] = color[3]


def draw_text(image, x, y, text, color=(226, 199, 154, 255), scale=3):
    cursor = x
    for char in text.upper():
        pattern = FONT.get(char, FONT[" "])
        for row, bits in enumerate(pattern):
            for col, bit in enumerate(bits):
                if bit == "1":
                    draw_rect(
                        image,
                        cursor + col * scale,
                        y + row * scale,
                        scale,
                        scale,
                        color,
                    )
        cursor += (len(pattern[0]) + 1) * scale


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


def backing(width, height, checker=False):
    image = np.zeros((height, width, 4), dtype=np.float32)
    image[..., :3] = np.array((12, 4, 12), dtype=np.float32)
    image[..., 3] = 255.0
    if checker:
        ys, xs = np.mgrid[0:height, 0:width]
        cells = ((xs // 18) + (ys // 18)) % 2
        image[..., :3] += (cells * 9)[..., None]
    return image


def composite_over_backing(layer, width=None, height=None, checker=False):
    if width is not None and height is not None:
        layer = resize_bilinear(layer, width, height)
    else:
        width, height = layer.shape[1], layer.shape[0]
    base = backing(width, height, checker)
    return clamp8(alpha_over(base, layer.astype(np.float32)))


def paste(dst, src, x, y):
    h, w = src.shape[:2]
    dst[y:y + h, x:x + w] = src


def make_contact_sheet(layers):
    sheet = backing(SHEET_SIZE[0], SHEET_SIZE[1])
    # Fine maroon grid gives the opaque review sheet a quiet structural rhythm.
    sheet[::36, :, :3] += 3
    sheet[:, ::36, :3] += 3

    composite = backing(WIDTH, HEIGHT)
    for name in LAYER_FILES:
        composite = alpha_over(composite, layers[name].astype(np.float32))
    composite_thumb = resize_bilinear(clamp8(composite), 1120, 630)

    draw_text(sheet, 34, 12, "COMPOSITE", scale=3)
    paste(sheet, composite_thumb, 32, 40)
    draw_rect(sheet, 32, 40, 1120, 2, (72, 8, 21, 255))
    draw_rect(sheet, 32, 668, 1120, 2, (72, 8, 21, 255))

    # A magnified crop shows the rib/valve/membrane relationship at gameplay scale.
    crop = clamp8(composite)[285:735, 720:1200]
    detail = resize_bilinear(crop, 360, 360)
    draw_text(sheet, 1186, 12, "DETAIL", scale=3)
    paste(sheet, detail, 1184, 40)
    draw_rect(sheet, 1184, 40, 360, 2, (72, 8, 21, 255))
    draw_rect(sheet, 1184, 398, 360, 2, (72, 8, 21, 255))

    draw_text(sheet, 1186, 424, "ARTERIAL PALETTE", scale=2)
    swatch_names = (
        "void", "black_red", "deep_red", "maroon", "artery", "crimson",
        "hot_crimson", "bruise_dark", "bruise", "membrane", "wet_pink", "bone",
    )
    for index, name in enumerate(swatch_names):
        sx = 1184 + (index % 4) * 90
        sy = 452 + (index // 4) * 58
        color = STYLE["palette"][name]
        draw_rect(sheet, sx, sy, 72, 34, (color[0], color[1], color[2], 255))
        draw_rect(sheet, sx, sy + 34, 72, 2, (72, 8, 21, 255))

    labels = ("SKY", "FAR", "MID", "NEAR")
    for index, (filename, label) in enumerate(zip(LAYER_FILES, labels)):
        x = 32 + index * 384
        y = 690
        draw_text(sheet, x + 2, 668, label, scale=2)
        panel = composite_over_backing(layers[filename], 360, 202, checker=(label != "SKY"))
        paste(sheet, panel, x, y)
        draw_rect(sheet, x, y, 360, 2, (72, 8, 21, 255))

    sheet[..., 3] = 255
    return clamp8(sheet)


def render_all(out_dir):
    os.makedirs(out_dir, exist_ok=True)
    builders = {
        "bg_l3a_sky.png": build_sky,
        "bg_l3a_far.png": build_far,
        "bg_l3a_mid.png": build_mid,
        "bg_l3a_near.png": build_near,
    }
    layers = {}
    for filename in LAYER_FILES:
        image = builders[filename]()
        if image.shape != (HEIGHT, WIDTH, 4):
            raise AssertionError(filename + " has incorrect dimensions")
        layers[filename] = image
        write_png(os.path.join(out_dir, filename), image)
    write_png(os.path.join(out_dir, "contact_sheet.png"), make_contact_sheet(layers))
    return layers


def main():
    render_all(OUT_DIR)
    print("wrote level 3 background layers to " + OUT_DIR)


if __name__ == "__main__":
    main()
