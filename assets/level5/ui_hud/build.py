"""Deterministic procedural level 5 "Hive Forge" HUD assets.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level5/ui_hud/build.py

The script uses only Blender's bundled Python/numpy plus the standard library.
It writes PNGs directly (no Blender scene render), so a complete build is fast
and bit-for-bit repeatable.  Set LEVEL5HUD_OUT to redirect the output.

Layout contract: the level 1 neon HUD (assets/level1/ui_hud/) defines the
functional geometry of the HUD - exact image sizes, the transparent play area,
the power-slot positions and the boss-bar tiling.  This script loads those
PNGs as *shape templates*: the alpha channel of every asset is copied
pixel-for-pixel, while every visible colour is repainted in the biomech
Hive Forge palette (riveted iron, brass trim, honey-amber glow, sickly green
accents).  Brightness and hue of the template decide which biomech material
each pixel becomes, so the functional wire layout, insets and text areas stay
exactly where the game expects them.
"""
import hashlib
import math
import os
import struct
import zlib

import numpy as np

TAU = math.tau
SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
OUT_DIR = os.environ.get("LEVEL5HUD_OUT") or SCRIPT_DIR
ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "..", ".."))
L1_HUD = os.path.join(ROOT, "assets", "level1", "ui_hud")
L5_BG = os.path.join(ROOT, "assets", "level5", "backgrounds")

STYLE = {
    "seed": 7150,
    "palette": {
        "iron_dark": (18, 16, 14),
        "iron": (34, 30, 26),
        "iron_light": (56, 49, 41),
        "brass_dark": (96, 68, 30),
        "brass": (168, 122, 54),
        "brass_light": (226, 178, 92),
        "amber": (255, 190, 65),
        "honey": (255, 224, 150),
        "ember": (255, 138, 34),
        "molten": (255, 168, 48),
        "bile": (104, 172, 96),
        "bile_dim": (48, 88, 54),
        "void": (5, 6, 5),
    },
    # Procedural detail tuning. All frequencies are in pixels.
    "hex_radius": 15.0,       # honeycomb cell radius embossed into panels
    "hex_edge_width": 1.6,    # width of the brass hex cell rims
    "hex_strength": 0.34,     # how strongly the honeycomb reads on panels
    "rivet_spacing": 34.0,    # grid pitch of panel rivets
    "rivet_radius": 2.6,      # rivet dome radius
    "rivet_strength": 0.85,   # rivet highlight intensity
    "noise_strength": 0.06,   # cast-iron grain amplitude
    "cable_spacing": 13.0,    # vertical pitch of the organic cable strands
    "cable_strength": 0.22,   # darkening of the cable shadows on panels
    "emit_noise": 0.035,       # hammered-metal grain on glowing trim
    "contact": {
        "width": 1600,
        "height": 900,
        "panel": (10, 14, 11),
    },
}

ASSET_SIZES = {
    "hud_frame": (1920, 1080),
    "hud_power_bar": (768, 64),
    "hud_power_slot_lit": (128, 64),
    "hud_life_icon": (32, 32),
    "hud_boss_bar_frame": (1024, 48),
    "hud_boss_bar_fill": (64, 32),
}

# A tiny 3x5 uppercase font keeps the contact sheet self-contained and deterministic.
FONT = {
    " ": ("000", "000", "000", "000", "000"),
    "-": ("000", "000", "111", "000", "000"),
    "0": ("111", "101", "101", "101", "111"),
    "1": ("010", "110", "010", "010", "111"),
    "2": ("111", "001", "111", "100", "111"),
    "3": ("111", "001", "111", "001", "111"),
    "4": ("101", "101", "111", "001", "001"),
    "5": ("111", "100", "111", "001", "111"),
    "6": ("111", "100", "111", "101", "111"),
    "7": ("111", "001", "010", "010", "010"),
    "8": ("111", "101", "111", "101", "111"),
    "9": ("111", "101", "111", "001", "111"),
    "A": ("010", "101", "111", "101", "101"),
    "B": ("110", "101", "110", "101", "110"),
    "C": ("011", "100", "100", "100", "011"),
    "D": ("110", "101", "101", "101", "110"),
    "E": ("111", "100", "110", "100", "111"),
    "F": ("111", "100", "110", "100", "100"),
    "H": ("101", "101", "111", "101", "101"),
    "I": ("111", "010", "010", "010", "111"),
    "L": ("100", "100", "100", "100", "111"),
    "M": ("101", "111", "111", "101", "101"),
    "O": ("010", "101", "101", "101", "010"),
    "P": ("110", "101", "110", "100", "100"),
    "R": ("110", "101", "110", "101", "101"),
    "S": ("011", "100", "010", "001", "110"),
    "T": ("111", "010", "010", "010", "010"),
    "U": ("101", "101", "101", "101", "111"),
    "W": ("101", "101", "111", "111", "101"),
}


def color(name):
    r, g, b = STYLE["palette"][name]
    return np.array((r / 255.0, g / 255.0, b / 255.0), dtype=np.float32)


def load_template(name):
    """Load a level 1 HUD PNG through Blender and return float32 RGBA rows, top-down."""
    import bpy
    path = os.path.join(L1_HUD, name + ".png")
    img = bpy.data.images.load(path, check_existing=False)
    arr = np.empty(len(img.pixels), dtype=np.float32)
    img.pixels.foreach_get(arr)
    arr = arr.reshape((img.size[1], img.size[0], 4)).copy()
    bpy.data.images.remove(img)
    # Blender pixel rows run bottom-up; flip to PNG row order.
    return arr[::-1, :, :]


def load_background(name):
    import bpy
    path = os.path.join(L5_BG, name)
    img = bpy.data.images.load(path, check_existing=False)
    arr = np.empty(len(img.pixels), dtype=np.float32)
    img.pixels.foreach_get(arr)
    arr = arr.reshape((img.size[1], img.size[0], 4)).copy()
    bpy.data.images.remove(img)
    return arr[::-1, :, :]


def hue_of(rgb):
    """Vectorized hue in 0..1 and saturation/value for an (h, w, 3) array."""
    r = rgb[..., 0]
    g = rgb[..., 1]
    b = rgb[..., 2]
    v = rgb.max(axis=-1)
    mn = rgb.min(axis=-1)
    delta = np.maximum(v - mn, 1.0e-6)
    sat = delta / np.maximum(v, 1.0e-6)
    rc = (v - r) / delta
    gc = (v - g) / delta
    bc = (v - b) / delta
    hue = np.zeros_like(v)
    is_r = (v == r)
    is_g = (~is_r) & (v == g)
    is_b = (~is_r) & (~is_g)
    hue[is_r] = (bc - gc)[is_r]
    hue[is_g] = (2.0 + rc - bc)[is_g]
    hue[is_b] = (4.0 + gc - rc)[is_b]
    hue = (hue / 6.0) % 1.0
    hue = np.where(delta < 1.0e-5, 0.0, hue)
    return hue, sat, v


def hex_edge_field(width, height, radius):
    """Distance to the nearest honeycomb cell border, normalized 0..1 (1 = on the rim)."""
    x = np.arange(width, dtype=np.float32)[None, :]
    y = np.arange(height, dtype=np.float32)[:, None]
    dx = radius * 1.5
    dy = radius * math.sqrt(3.0)
    col = np.floor(x / dx)
    row = np.floor((y - (col % 2) * (dy * 0.5)) / dy)
    cx = (col + 0.5) * dx
    cy = (row + 0.5) * dy + (col % 2) * (dy * 0.5)
    lx = np.abs(x - cx)
    ly = np.abs(y - cy)
    # Pointy-top hexagon distance approximation, folded into one sextant.
    px = lx / radius
    py = ly / radius
    dot = px * 0.8660254 + py * 0.5
    dist = np.maximum(dot, py)
    rim = 1.0 - np.clip((dist - 0.78) / 0.16, 0.0, 1.0)
    return rim.astype(np.float32)


def rivet_field(width, height, spacing, radius):
    """Signed dome lighting for a grid of rivets: positive highlight, negative shadow."""
    x = np.arange(width, dtype=np.float32)[None, :]
    y = np.arange(height, dtype=np.float32)[:, None]
    lx = (x + spacing * 0.5) % spacing - spacing * 0.5
    ly = (y + spacing * 0.5) % spacing - spacing * 0.5
    d = np.sqrt(lx * lx + ly * ly) / max(radius, 1.0)
    inside = np.clip(1.0 - d, 0.0, 1.0)
    # Key light from the upper left: highlight shifts up-left, shadow down-right.
    shade = inside * (0.5 - 0.5 * np.clip((lx + ly) / (2.0 * radius), -1.0, 1.0))
    ring = np.clip(1.0 - np.abs(d - 1.05) * 2.2, 0.0, 1.0)
    return (shade - ring * 0.5).astype(np.float32)


def grain(width, height, seed, strength):
    rng = np.random.RandomState(seed)
    return (rng.rand(height, width).astype(np.float32) - 0.5) * 2.0 * strength


def cable_shadow(width, height):
    """Wavy organic cable strands running horizontally, as a darkening factor."""
    x = np.arange(width, dtype=np.float32)[None, :]
    y = np.arange(height, dtype=np.float32)[:, None]
    spacing = STYLE["cable_spacing"]
    wave = y + 4.0 * np.sin(x / 47.0) + 2.0 * np.sin(x / 19.0 + 1.7)
    phase = np.abs((wave / spacing) % 1.0 - 0.5) * 2.0
    line = np.clip(1.0 - phase * 3.2, 0.0, 1.0)
    return (1.0 - STYLE["cable_strength"] * line).astype(np.float32)


def paint_biomech(template, seed, cables=False):
    """Repaint a level 1 template in the Hive Forge palette. Alpha is copied exactly."""
    height, width = template.shape[:2]
    rgb = template[..., :3]
    alpha = template[..., 3:4]
    hue, sat, val = hue_of(rgb)
    covered = (alpha[..., 0] > 0.0)
    # Only genuinely bright wire pixels become glowing trim; the dim violet
    # bloom of the neon panel plates is repainted as riveted iron instead.
    emit = covered & (val >= 0.38)
    panel = covered & ~emit

    out = np.zeros((height, width, 4), dtype=np.float32)

    # --- panels: riveted cast iron with honeycomb embossing ----------------
    yy = np.arange(height, dtype=np.float32)[:, None] / max(1, height - 1)
    iron = color("iron") * (1.0 - 0.30 * yy[..., None]) + color("iron_dark") * (0.30 * yy[..., None])
    iron = np.broadcast_to(iron, (height, width, 3)).copy()
    iron += grain(width, height, seed, STYLE["noise_strength"])[..., None]
    rim = hex_edge_field(width, height, STYLE["hex_radius"])[..., None]
    iron *= (1.0 - STYLE["hex_strength"] * 0.5)
    iron += color("brass_dark") * (rim * STYLE["hex_strength"])
    riv = rivet_field(width, height, STYLE["rivet_spacing"], STYLE["rivet_radius"])[..., None]
    iron += color("brass_light") * np.clip(riv, 0.0, 1.0) * (STYLE["rivet_strength"] * 0.45)
    iron += color("void") * np.clip(-riv, 0.0, 1.0) * 0.9
    if cables:
        iron *= cable_shadow(width, height)[..., None]
    panel_mask = panel[..., None].astype(np.float32)
    out[..., :3] = iron * panel_mask

    # --- glowing trim: hue of the neon template picks the biomech material -
    hot = np.clip((val - 0.20) / 0.80, 0.0, 1.0)[..., None]
    shade = (0.30 + 0.70 * val)[..., None]
    hammer = 1.0 + grain(width, height, seed + 5, STYLE["emit_noise"])[..., None]

    def blend(dim_rgb, hot_rgb):
        base = np.array(dim_rgb, dtype=np.float32)[None, None, :]
        top = np.array(hot_rgb, dtype=np.float32)[None, None, :]
        return (base * (1.0 - hot) + top * hot) * shade

    white_hot = emit & (sat < 0.25)
    cyan = emit & ~white_hot & (hue >= 0.42) & (hue < 0.58)
    violet = emit & ~white_hot & (hue >= 0.58) & (hue < 0.76)
    magenta = emit & ~white_hot & ((hue >= 0.76) | (hue < 0.02))
    orange = emit & ~white_hot & ~cyan & ~violet & ~magenta

    out[..., :3] += blend(color("brass_dark"), color("brass_light")) * cyan[..., None]
    out[..., :3] += blend(color("ember") * 0.55, color("amber")) * magenta[..., None]
    out[..., :3] += blend(color("bile_dim"), color("bile")) * violet[..., None]
    out[..., :3] += blend(color("brass_dark"), color("molten")) * orange[..., None]
    out[..., :3] += blend(color("amber"), color("honey")) * white_hot[..., None]
    out[..., :3] *= np.where(emit[..., None], hammer, 1.0)

    out[..., 3:4] = alpha
    out[..., :3] = np.clip(out[..., :3], 0.0, 1.0) * covered[..., None]
    return out


def compose(dst, src):
    sa = src[..., 3:4]
    da = dst[..., 3:4]
    out_a = sa + da * (1.0 - sa)
    dst[..., :3] = (src[..., :3] * sa + dst[..., :3] * da * (1.0 - sa)) / np.maximum(out_a, 1.0e-6)
    dst[..., 3:4] = out_a
    return dst


def resize_nearest(img, width, height):
    xi = np.minimum((np.arange(width) * img.shape[1]) // width, img.shape[1] - 1).astype(np.int32)
    yi = np.minimum((np.arange(height) * img.shape[0]) // height, img.shape[0] - 1).astype(np.int32)
    return img[yi][:, xi, :]


def paste_over(dst, src, x0, y0):
    h, w = src.shape[:2]
    x1 = min(dst.shape[1], x0 + w)
    y1 = min(dst.shape[0], y0 + h)
    if x1 <= x0 or y1 <= y0:
        return
    region = dst[y0:y1, x0:x1].copy()
    compose(region, src[:y1 - y0, :x1 - x0])
    dst[y0:y1, x0:x1] = region


def draw_rect(img, x0, y0, w, h, rgb, alpha=1.0):
    x1 = min(img.shape[1], max(0, int(round(x0 + w))))
    y1 = min(img.shape[0], max(0, int(round(y0 + h))))
    x0 = max(0, int(round(x0)))
    y0 = max(0, int(round(y0)))
    if x1 <= x0 or y1 <= y0:
        return
    region = img[y0:y1, x0:x1, :]
    a = float(alpha)
    region[..., :3] = region[..., :3] * (1.0 - a) + np.asarray(rgb, dtype=np.float32) * a
    region[..., 3] = 1.0


def draw_text(img, x, y, text, rgb, scale=2):
    cursor = int(x)
    for char in text.upper():
        glyph = FONT.get(char, FONT[" "])
        for row, bits in enumerate(glyph):
            for col, bit in enumerate(bits):
                if bit == "1":
                    draw_rect(img, cursor + col * scale, y + row * scale, scale, scale, rgb, 1.0)
        cursor += 4 * scale


def png_chunk(typ, body):
    return struct.pack(">I", len(body)) + typ + body + struct.pack(">I", zlib.crc32(typ + body) & 0xFFFFFFFF)


def write_png(path, img):
    pixels = np.clip(img * 255.0 + 0.5, 0.0, 255.0).astype(np.uint8, copy=False)
    height, width = pixels.shape[:2]
    raw_parts = []
    stride = width * 4
    flat = pixels.reshape(height, stride)
    for y in range(height):
        raw_parts.append(b"\x00" + flat[y].tobytes())
    compressed = zlib.compress(b"".join(raw_parts), 6)
    header = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    data = b"\x89PNG\r\n\x1a\n" + png_chunk(b"IHDR", header) + png_chunk(b"IDAT", compressed) + png_chunk(b"IEND", b"")
    with open(path, "wb") as handle:
        handle.write(data)


def build_asset(name):
    template = load_template(name)
    width, height = ASSET_SIZES[name]
    if template.shape[0] != height or template.shape[1] != width:
        raise RuntimeError(name + " template size mismatch")
    img = paint_biomech(template, STYLE["seed"] + len(name), cables=(name == "hud_frame"))
    if name == "hud_boss_bar_fill":
        # The fill tiles horizontally: force the seam columns to match exactly.
        img[:, -1, :] = img[:, 0, :]
    print("[level5_ui_hud] painted " + name, flush=True)
    return img


def make_contact_sheet(assets):
    spec = STYLE["contact"]
    width, height = spec["width"], spec["height"]
    sky = resize_nearest(load_background("bg_l5a_sky.png"), width, height)
    mid = resize_nearest(load_background("bg_l5a_mid.png"), width, height)
    sheet = sky.copy()
    sheet[..., 3] = 1.0
    compose(sheet, mid)
    frame = resize_nearest(assets["hud_frame"], width, height)
    compose(sheet, frame)

    panel = tuple(c / 255.0 for c in spec["panel"])
    amber = tuple(color("amber"))
    brass = tuple(color("brass"))

    def plate(x0, y0, w, h, label):
        draw_rect(sheet, x0, y0, w, h, panel, 0.86)
        draw_rect(sheet, x0, y0, w, 2, brass, 0.9)
        draw_rect(sheet, x0, y0 + h - 2, w, 2, brass, 0.9)
        draw_text(sheet, x0 + 8, y0 + 6, label, amber, scale=2)

    entries = [
        ("hud_power_bar", 1.15, 416, 300, "POWER BAR"),
        ("hud_power_slot_lit", 2.0, 442, 396, "LIT SLOT"),
        ("hud_life_icon", 3.2, 700, 392, "LIFE"),
        ("hud_boss_bar_frame", 0.9, 288, 520, "BOSS FRAME"),
        ("hud_boss_bar_fill", 3.0, 320, 628, "BOSS FILL"),
    ]
    for name, scale, xpos, ypos, label in entries:
        img = assets[name]
        w = max(1, int(round(img.shape[1] * scale / 2)) * 2)
        h = max(1, int(round(img.shape[0] * scale / 2)) * 2)
        scaled = resize_nearest(img, w, h)
        pad = 12
        plate(xpos - pad, ypos - pad - 8, w + 2 * pad, h + 2 * pad + 8, label)
        paste_over(sheet, scaled, xpos, ypos)
    print("[level5_ui_hud] wrote contact_sheet", flush=True)
    return sheet


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    assets = {}
    outputs = []
    for name in ASSET_SIZES:
        assets[name] = build_asset(name)
        path = os.path.join(OUT_DIR, name + ".png")
        write_png(path, assets[name])
        outputs.append(path)
    sheet = make_contact_sheet(assets)
    sheet_path = os.path.join(OUT_DIR, "contact_sheet.png")
    write_png(sheet_path, sheet)
    outputs.append(sheet_path)
    for path in sorted(outputs):
        with open(path, "rb") as handle:
            print(os.path.basename(path) + " " + hashlib.sha256(handle.read()).hexdigest(), flush=True)
    print("[level5_ui_hud] complete", flush=True)


if __name__ == "__main__":
    main()
