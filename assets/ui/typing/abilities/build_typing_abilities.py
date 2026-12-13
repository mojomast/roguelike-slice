"""Procedural Neon Synthwave Typing Mode Ability Icons & Mode Badge (ART-TYP-4).

Renders all six 64x64 Typing Mode ability icons, the 192x64 TYPE PEW mode badge,
and the 1x + 2x contact sheet using the shared Level 1 neon synthwave palette
from `assets/level1/_shared/neon_style.py` and the repo display font
`assets/fonts/Bungee-Regular.ttf`:
  - ability_mend.png           (64x64)   shield with a plus, cyan
  - ability_purge.png          (64x64)   ring burst clearing dots, magenta
  - ability_slow.png           (64x64)   hourglass, violet
  - ability_lance.png          (64x64)   long piercing beam arrow, hot pink
  - ability_surge.png          (64x64)   lightning bolt in a rising arc, white-gold
  - ability_echo.png           (64x64)   letter shape repeated 3x fading, cyan to violet
  - mode_type_pew.png          (192x64)  TYPE PEW title badge + keyboard-key motif
  - typing_abilities_contact.png         all seven at 1x and 2x on dark background

Run from the repository root (with any Python that has numpy, e.g. Blender's python):
    /opt/blender/4.5/python/bin/python3.11 assets/ui/typing/abilities/build_typing_abilities.py
  or:
    blender -b --factory-startup -noaudio -P assets/ui/typing/abilities/build_typing_abilities.py
"""
import copy
import ctypes
import math
import os
import struct
import sys
import zlib

import numpy as np

try:
    from PIL import Image, ImageDraw, ImageFont
except ImportError:
    Image = None
    ImageDraw = None
    ImageFont = None

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "..", "..", ".."))
SHARED_DIR = os.path.join(REPO_ROOT, "assets", "level1", "_shared")
FONT_PATH = os.path.join(REPO_ROOT, "assets", "fonts", "Bungee-Regular.ttf")

if SHARED_DIR not in sys.path:
    sys.path.insert(0, SHARED_DIR)
import neon_style  # noqa: E402

OUT_DIR = os.environ.get("TYPING_ABILITIES_OUT") or SCRIPT_DIR

ASSETS = {
    "ability_mend": (64, 64),
    "ability_purge": (64, 64),
    "ability_slow": (64, 64),
    "ability_lance": (64, 64),
    "ability_surge": (64, 64),
    "ability_echo": (64, 64),
    "mode_type_pew": (192, 64),
}

ABILITY_ORDER = (
    "ability_mend",
    "ability_purge",
    "ability_slow",
    "ability_lance",
    "ability_surge",
    "ability_echo",
)

CONTACT_SHEET_NAME = "typing_abilities_contact"

STYLE = copy.deepcopy(neon_style.STYLE)
STYLE["typing_abilities"] = {
    "supersample": 2,
    "colors": {
        "void": STYLE["palette"]["void"][:3],
        "hull": STYLE["palette"]["hull"][:3],
        "hull_glow": STYLE["palette"]["hull_glow"][:3],
        "cyan": STYLE["palette"]["cyan"][:3],
        "magenta": STYLE["palette"]["magenta"][:3],
        "violet": STYLE["palette"]["violet"][:3],
        "white_cool": STYLE["palette"]["white"][:3],
        "white_pure": (1.0, 1.0, 1.0),
        "cyan_tint_fill": (0.02, 0.22, 0.30),
        "violet_tint_fill": (0.14, 0.04, 0.32),
        "lavender": (0.82, 0.68, 1.00),
        "cyan_violet_mid": (0.24, 0.52, 1.00),
        "hot_pink": (1.00, 0.14, 0.58),
        "hot_pink_core": (1.00, 0.72, 0.88),
        "gold_bright": (1.00, 0.90, 0.42),
        "gold_white": (1.00, 0.98, 0.84),
        "glass_top": (0.038, 0.018, 0.092),
        "glass_bot": (0.012, 0.006, 0.036),
    },
    "mend": {
        "rim_half_width": 2.3,
        "fill_alpha": 0.30,
        "plus_arm": 10.0,
        "plus_half_width": 3.0,
        "plus_core_half_width": 1.35,
        "glow_wide": 4.2,
        "glow_tight": 1.8,
    },
    "purge": {
        "ring_radius": 15.5,
        "ring_half_width": 2.2,
        "outer_arc_radius": 22.5,
        "outer_arc_half_width": 1.15,
        "dot_count": 8,
        "dot_orbit_min": 21.5,
        "dot_orbit_max": 26.0,
        "dot_radius_big": 3.2,
        "dot_radius_small": 2.2,
        "streak_length": 5.5,
        "glow_wide": 4.2,
        "glow_tight": 1.7,
    },
    "slow": {
        "cap_half_width": 17.5,
        "cap_thickness": 2.2,
        "cap_y_offset": 21.5,
        "frame_half_width": 2.0,
        "neck_width": 1.4,
        "glow_wide": 4.2,
        "glow_tight": 1.7,
    },
    "lance": {
        "tail_x": 7.0,
        "head_base_x": 42.0,
        "tip_x": 57.5,
        "barb_x": 36.5,
        "barb_y": 14.5,
        "shaft_half_width": 2.7,
        "core_half_width": 1.2,
        "chevron_xs": (17.5, 28.5),
        "chevron_span": 8.5,
        "chevron_back": 4.5,
        "glow_wide": 4.5,
        "glow_tight": 1.8,
    },
    "surge": {
        "arc_cx": 46.0,
        "arc_cy": 54.0,
        "arc_radius": 38.0,
        "arc_half_width": 2.2,
        "arc_angle_start": math.radians(190.0),
        "arc_angle_end": math.radians(268.0),
        "glow_wide": 4.5,
        "glow_tight": 1.8,
    },
    "echo": {
        "letter": "E",
        "font_size": 37,
        "offsets": ((-12.0, 4.5), (-1.5, 0.0), (9.5, -4.5)),
        "alphas": (0.48, 0.76, 1.00),
        "glow_wide": 3.8,
        "glow_tight": 1.5,
    },
    "mode_badge": {
        "text": "TYPE PEW",
        "font_size": 24,
        "inset": 4.5,
        "corner_radius": 11.0,
        "rim_width": 2.0,
        "glass_alpha_top": 0.84,
        "glass_alpha_bot": 0.92,
        "scanline_amp": 0.035,
        "key_cx": 27.5,
        "key_cy": 32.0,
        "key_half_w": 11.5,
        "key_half_h": 11.0,
        "key_radius": 3.2,
        "key_bevel_y": 3.0,
        "text_center_x": 116.5,
        "text_center_y": 32.0,
        "glow_wide": 4.0,
        "glow_tight": 1.7,
    },
    "contact_sheet": {
        "width": 1024,
        "height": 640,
        "bg_rgba": (8, 4, 18, 255),
        "panel_rgba": (16, 8, 34, 255),
        "border_rgba": (0, 180, 220, 255),
        "label_rgba": (210, 245, 255, 255),
        "sub_rgba": (255, 80, 195, 255),
    },
}

RENDER_CACHE = {}


# ---------------------------------------------------------------------------
# Pure-stdlib + numpy 8-bit RGBA PNG writer
# ---------------------------------------------------------------------------

def _png_chunk(tag, body):
    crc = zlib.crc32(tag + body) & 0xFFFFFFFF
    return struct.pack(">I", len(body)) + tag + body + struct.pack(">I", crc)


def write_png(path, arr):
    """Write an (H, W, 4) uint8 numpy array to an 8-bit RGBA PNG."""
    h, w, c = arr.shape
    assert c == 4 and arr.dtype == np.uint8
    raw = bytearray()
    for y in range(h):
        raw.append(0)
        raw.extend(arr[y].tobytes())
    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    data = b"\x89PNG\r\n\x1a\n"
    data += _png_chunk(b"IHDR", ihdr)
    data += _png_chunk(b"IDAT", zlib.compress(bytes(raw), level=6))
    data += _png_chunk(b"IEND", b"")
    os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
    with open(path, "wb") as f:
        f.write(data)


# ---------------------------------------------------------------------------
# TrueType text rasterizer (PIL ImageFont primary, libfreetype ctypes fallback)
# ---------------------------------------------------------------------------

class _FTVector(ctypes.Structure):
    _fields_ = [("x", ctypes.c_long), ("y", ctypes.c_long)]


class _FTGlyphMetrics(ctypes.Structure):
    _fields_ = [
        ("width", ctypes.c_long),
        ("height", ctypes.c_long),
        ("horiBearingX", ctypes.c_long),
        ("horiBearingY", ctypes.c_long),
        ("horiAdvance", ctypes.c_long),
        ("vertBearingX", ctypes.c_long),
        ("vertBearingY", ctypes.c_long),
        ("vertAdvance", ctypes.c_long),
    ]


class _FTBitmap(ctypes.Structure):
    _fields_ = [
        ("rows", ctypes.c_uint),
        ("width", ctypes.c_uint),
        ("pitch", ctypes.c_int),
        ("buffer", ctypes.POINTER(ctypes.c_ubyte)),
        ("num_grays", ctypes.c_ushort),
        ("pixel_mode", ctypes.c_ubyte),
        ("palette_mode", ctypes.c_ubyte),
        ("palette", ctypes.c_void_p),
    ]


class _FTGeneric(ctypes.Structure):
    _fields_ = [("data", ctypes.c_void_p), ("finalizer", ctypes.c_void_p)]


class _FTGlyphSlotRec(ctypes.Structure):
    _fields_ = [
        ("library", ctypes.c_void_p),
        ("face", ctypes.c_void_p),
        ("next", ctypes.c_void_p),
        ("glyph_index", ctypes.c_uint),
        ("generic", _FTGeneric),
        ("metrics", _FTGlyphMetrics),
        ("linearHoriAdvance", ctypes.c_long),
        ("linearVertAdvance", ctypes.c_long),
        ("advance", _FTVector),
        ("format", ctypes.c_uint),
        ("bitmap", _FTBitmap),
        ("bitmap_left", ctypes.c_int),
        ("bitmap_top", ctypes.c_int),
    ]


class _FTFaceRec(ctypes.Structure):
    _fields_ = [
        ("num_faces", ctypes.c_long),
        ("face_index", ctypes.c_long),
        ("face_flags", ctypes.c_long),
        ("style_flags", ctypes.c_long),
        ("num_glyphs", ctypes.c_long),
        ("family_name", ctypes.c_char_p),
        ("style_name", ctypes.c_char_p),
        ("num_fixed_sizes", ctypes.c_int),
        ("available_sizes", ctypes.c_void_p),
        ("num_charmaps", ctypes.c_int),
        ("charmaps", ctypes.c_void_p),
        ("generic", _FTGeneric),
        ("bbox_xMin", ctypes.c_long),
        ("bbox_yMin", ctypes.c_long),
        ("bbox_xMax", ctypes.c_long),
        ("bbox_yMax", ctypes.c_long),
        ("units_per_EM", ctypes.c_ushort),
        ("ascender", ctypes.c_short),
        ("descender", ctypes.c_short),
        ("height", ctypes.c_short),
        ("max_advance_width", ctypes.c_short),
        ("max_advance_height", ctypes.c_short),
        ("underline_position", ctypes.c_short),
        ("underline_thickness", ctypes.c_short),
        ("glyph", ctypes.POINTER(_FTGlyphSlotRec)),
    ]


def _rasterize_text_pil(text, font_path, pixel_size):
    font = ImageFont.truetype(font_path, pixel_size)
    bbox = font.getbbox(text)
    tw = max(1, bbox[2] - bbox[0])
    th = max(1, bbox[3] - bbox[1])
    img = Image.new("L", (tw + 4, th + 4), 0)
    draw = ImageDraw.Draw(img)
    draw.text((2 - bbox[0], 2 - bbox[1]), text, fill=255, font=font)
    arr = np.asarray(img, dtype=np.float32) / 255.0
    return _trim_mask(arr)


def _rasterize_text_freetype(text, font_path, pixel_size, tracking=0):
    ft = ctypes.CDLL("libfreetype.so.6")
    lib = ctypes.c_void_p()
    if ft.FT_Init_FreeType(ctypes.byref(lib)) != 0:
        raise RuntimeError("FT_Init_FreeType failed")
    face_p = ctypes.POINTER(_FTFaceRec)()
    try:
        if ft.FT_New_Face(lib, font_path.encode("utf-8"), 0, ctypes.byref(face_p)) != 0:
            raise RuntimeError("FT_New_Face failed for " + font_path)
        ft.FT_Set_Pixel_Sizes(face_p, 0, int(pixel_size))
        glyphs = []
        pen_x = 0
        min_x = 10**9
        max_x = -10**9
        min_y = 10**9
        max_y = -10**9
        for ch in text:
            idx = ft.FT_Get_Char_Index(face_p, ord(ch))
            ft.FT_Load_Glyph(face_p, idx, 4)  # FT_LOAD_RENDER = 4
            slot = face_p.contents.glyph.contents
            bm = slot.bitmap
            bw, bh, pitch = int(bm.width), int(bm.rows), int(bm.pitch)
            x0 = pen_x + int(slot.bitmap_left)
            y0 = -int(slot.bitmap_top)
            if bw > 0 and bh > 0:
                buf = np.ctypeslib.as_array(bm.buffer, shape=(bh, abs(pitch)))
                g_arr = buf[:, :bw].astype(np.float32) / 255.0
                glyphs.append((x0, y0, g_arr))
                min_x = min(min_x, x0)
                max_x = max(max_x, x0 + bw)
                min_y = min(min_y, y0)
                max_y = max(max_y, y0 + bh)
            adv = int(slot.advance.x >> 6)
            if ch == " ":
                adv = max(adv, int(pixel_size * 0.28))
            pen_x += adv + tracking
        if not glyphs:
            return np.zeros((1, 1), dtype=np.float32)
        out = np.zeros((max_y - min_y, max_x - min_x), dtype=np.float32)
        for x0, y0, g_arr in glyphs:
            gh, gw = g_arr.shape
            ox = x0 - min_x
            oy = y0 - min_y
            out[oy : oy + gh, ox : ox + gw] = np.maximum(
                out[oy : oy + gh, ox : ox + gw], g_arr
            )
        return _trim_mask(out)
    finally:
        if face_p:
            ft.FT_Done_Face(face_p)
        ft.FT_Done_FreeType(lib)


def _trim_mask(mask):
    ys, xs = np.nonzero(mask > 0.01)
    if len(xs) == 0:
        return mask
    return mask[ys.min() : ys.max() + 1, xs.min() : xs.max() + 1].copy()


def rasterize_text_mask(text, font_path, pixel_size):
    """Rasterize TrueType text to a tight (H, W) float32 [0..1] alpha mask."""
    if not os.path.isfile(font_path):
        raise FileNotFoundError("Missing font file: " + font_path)
    if ImageFont is not None:
        return _rasterize_text_pil(text, font_path, pixel_size)
    return _rasterize_text_freetype(text, font_path, pixel_size)


def stamp_mask(canvas_h, canvas_w, sub_mask, cx, cy):
    """Place a tight mask centered at (cx, cy) onto a (canvas_h, canvas_w) float32 grid."""
    out = np.zeros((canvas_h, canvas_w), dtype=np.float32)
    mh, mw = sub_mask.shape
    x0 = int(round(cx - mw * 0.5))
    y0 = int(round(cy - mh * 0.5))
    sx0 = max(0, -x0)
    sy0 = max(0, -y0)
    dx0 = max(0, x0)
    dy0 = max(0, y0)
    copy_w = min(mw - sx0, canvas_w - dx0)
    copy_h = min(mh - sy0, canvas_h - dy0)
    if copy_w > 0 and copy_h > 0:
        out[dy0 : dy0 + copy_h, dx0 : dx0 + copy_w] = sub_mask[
            sy0 : sy0 + copy_h, sx0 : sx0 + copy_w
        ]
    return out


# ---------------------------------------------------------------------------
# Vectorized numpy image & SDF helpers (matching assets/ui/typing/build_typing_ui.py)
# ---------------------------------------------------------------------------

def make_grid(w, h):
    xs = np.arange(w, dtype=np.float32) + 0.5
    ys = np.arange(h, dtype=np.float32) + 0.5
    return np.meshgrid(xs, ys)


def smoothstep(edge0, edge1, x):
    t = np.clip((x - edge0) / (edge1 - edge0 + 1e-8), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def aa_fill(sdf, aa=1.0):
    return np.clip(0.5 - sdf / aa, 0.0, 1.0)


def aa_stroke(sdf, half_width, aa=1.0):
    return aa_fill(np.abs(sdf) - half_width, aa=aa)


def gaussian_kernel_1d(sigma):
    if sigma <= 0.05:
        return np.array([1.0], dtype=np.float32)
    radius = max(1, int(math.ceil(sigma * 3.0)))
    xs = np.arange(-radius, radius + 1, dtype=np.float32)
    k = np.exp(-0.5 * (xs / sigma) ** 2)
    return (k / k.sum()).astype(np.float32)


def blur_1d(arr, sigma, axis):
    if sigma <= 0.05:
        return arr.copy()
    k = gaussian_kernel_1d(sigma)
    r = len(k) // 2
    pad_width = [(0, 0)] * arr.ndim
    pad_width[axis] = (r, r)
    padded = np.pad(arr, pad_width, mode="constant", constant_values=0.0)
    out = np.zeros_like(arr, dtype=np.float32)
    length = arr.shape[axis]
    for i, w in enumerate(k):
        sl = [slice(None)] * arr.ndim
        sl[axis] = slice(i, i + length)
        out += padded[tuple(sl)] * w
    return out


def gaussian_blur(arr, sigma_x, sigma_y=None):
    if sigma_y is None:
        sigma_y = sigma_x
    tmp = blur_1d(arr.astype(np.float32), sigma_x, axis=1)
    return blur_1d(tmp, sigma_y, axis=0)


def sdf_rounded_box(xx, yy, cx, cy, half_w, half_h, radius):
    dx = np.abs(xx - cx) - (half_w - radius)
    dy = np.abs(yy - cy) - (half_h - radius)
    outside = np.hypot(np.maximum(dx, 0.0), np.maximum(dy, 0.0))
    inside = np.minimum(np.maximum(dx, dy), 0.0)
    return outside + inside - radius


def sdf_segment(xx, yy, x0, y0, x1, y1):
    px = xx - x0
    py = yy - y0
    bx = x1 - x0
    by = y1 - y0
    denom = bx * bx + by * by + 1e-8
    t = np.clip((px * bx + py * by) / denom, 0.0, 1.0)
    return np.hypot(px - bx * t, py - by * t)


def sdf_polygon(xx, yy, verts):
    n = len(verts)
    min_d2 = np.full_like(xx, 1e12, dtype=np.float32)
    inside = np.zeros(xx.shape, dtype=bool)
    for i in range(n):
        x0, y0 = verts[i]
        x1, y1 = verts[(i + 1) % n]
        ex, ey = x1 - x0, y1 - y0
        px, py = xx - x0, yy - y0
        t = np.clip((px * ex + py * ey) / (ex * ex + ey * ey + 1e-8), 0.0, 1.0)
        dx = px - ex * t
        dy = py - ey * t
        min_d2 = np.minimum(min_d2, dx * dx + dy * dy)
        cond = ((y0 > yy) != (y1 > yy)) & (
            xx < (x1 - x0) * (yy - y0) / ((y1 - y0) + 1e-12) + x0
        )
        inside ^= cond
    dist = np.sqrt(min_d2)
    return np.where(inside, -dist, dist)


def new_canvas(w, h):
    return np.zeros((h, w, 4), dtype=np.float32)


def composite_over(dst, src):
    sa = src[:, :, 3:4]
    da = dst[:, :, 3:4]
    out_a = sa + da * (1.0 - sa)
    num = src[:, :, :3] * sa + dst[:, :, :3] * da * (1.0 - sa)
    out_rgb = np.where(out_a > 1e-6, num / np.maximum(out_a, 1e-6), 0.0)
    return np.concatenate([np.clip(out_rgb, 0.0, 1.0), np.clip(out_a, 0.0, 1.0)], axis=2)


def add_layer(dst, mask, rgb, alpha_scale=1.0):
    h, w = mask.shape
    src = np.zeros((h, w, 4), dtype=np.float32)
    if np.ndim(rgb) == 1:
        src[:, :, 0] = rgb[0]
        src[:, :, 1] = rgb[1]
        src[:, :, 2] = rgb[2]
    else:
        src[:, :, :3] = rgb
    src[:, :, 3] = np.clip(mask * alpha_scale, 0.0, 1.0)
    return composite_over(dst, src)


def add_neon_glow(dst, mask, color_rgb, glows, core_rgb=None, core_alpha=1.0):
    out = dst
    for sigma, strength in glows:
        g = np.clip(gaussian_blur(mask, sigma) * strength, 0.0, 1.0)
        out = add_layer(out, g, color_rgb, alpha_scale=1.0)
    if core_alpha > 0.0:
        out = add_layer(
            out, mask, core_rgb if core_rgb is not None else color_rgb, core_alpha
        )
    return out


def downsample_premultiplied(arr, factor):
    if factor == 1:
        return arr
    h, w, _ = arr.shape
    nh, nw = h // factor, w // factor
    rgb = arr[:, :, :3] * arr[:, :, 3:4]
    a = arr[:, :, 3:4]
    rgb_ds = rgb.reshape(nh, factor, nw, factor, 3).mean(axis=(1, 3))
    a_ds = a.reshape(nh, factor, nw, factor, 1).mean(axis=(1, 3))
    out_rgb = np.where(a_ds > 1e-6, rgb_ds / np.maximum(a_ds, 1e-6), 0.0)
    return np.concatenate([np.clip(out_rgb, 0.0, 1.0), np.clip(a_ds, 0.0, 1.0)], axis=2)


def to_uint8(arr):
    return np.round(np.clip(arr, 0.0, 1.0) * 255.0).astype(np.uint8)


def save_asset(name, arr_f32):
    arr_u8 = to_uint8(arr_f32)
    out_path = os.path.join(OUT_DIR, name + ".png")
    write_png(out_path, arr_u8)
    RENDER_CACHE[name] = arr_u8
    print(
        f"typing_abilities rendered {name} ({arr_u8.shape[1]}x{arr_u8.shape[0]}) -> {out_path}",
        flush=True,
    )
    return arr_u8


# ---------------------------------------------------------------------------
# Six 64x64 Ability Icons (neon glyph on transparent background, reads at 32 px)
# ---------------------------------------------------------------------------

def build_ability_mend():
    """64x64 RGBA: glowing cyan shield with a bold plus."""
    w, h = ASSETS["ability_mend"]
    ss = STYLE["typing_abilities"]["supersample"]
    cfg = STYLE["typing_abilities"]["mend"]
    col = STYLE["typing_abilities"]["colors"]
    sw, sh = w * ss, h * ss
    xx, yy = make_grid(sw, sh)
    cx, cy = sw * 0.5, sh * 0.5

    # Bold futuristic heater shield silhouette
    shield_pts = [
        (0.0, -23.0),
        (19.5, -17.5),
        (18.5, 2.5),
        (11.0, 14.5),
        (0.0, 23.5),
        (-11.0, 14.5),
        (-18.5, 2.5),
        (-19.5, -17.5),
    ]
    verts = [(cx + px * ss, cy + py * ss) for px, py in shield_pts]
    shield_sdf = sdf_polygon(xx, yy, verts)

    canvas = new_canvas(sw, sh)

    # Translucent cyan-tinted glass interior so the shield reads solidly at 32 px
    interior = aa_fill(shield_sdf, aa=1.0)
    canvas = add_layer(canvas, interior * cfg["fill_alpha"], col["cyan_tint_fill"], 1.0)

    # Glowing cyan shield rim
    rim_mask = aa_stroke(shield_sdf, cfg["rim_half_width"] * ss, aa=1.0)
    rim_core = aa_stroke(shield_sdf, cfg["rim_half_width"] * 0.42 * ss, aa=1.0)
    canvas = add_neon_glow(
        canvas,
        rim_mask,
        col["cyan"],
        glows=[(cfg["glow_wide"] * ss, 0.72), (cfg["glow_tight"] * ss, 0.90)],
        core_rgb=col["cyan"],
        core_alpha=1.0,
    )
    canvas = add_layer(canvas, rim_core, col["white_cool"], alpha_scale=0.88)

    # Bold central plus sign
    arm = cfg["plus_arm"] * ss
    phw = cfg["plus_half_width"] * ss
    pchw = cfg["plus_core_half_width"] * ss
    py_c = cy - 1.0 * ss
    d_h = sdf_segment(xx, yy, cx - arm, py_c, cx + arm, py_c)
    d_v = sdf_segment(xx, yy, cx, py_c - arm, cx, py_c + arm)
    d_plus = np.minimum(d_h, d_v)
    plus_mask = aa_fill(d_plus - phw, aa=1.0)
    plus_core = aa_fill(d_plus - pchw, aa=1.0)

    canvas = add_neon_glow(
        canvas,
        plus_mask,
        col["cyan"],
        glows=[(3.2 * ss, 0.78), (1.4 * ss, 0.92)],
        core_rgb=col["cyan"],
        core_alpha=1.0,
    )
    canvas = add_layer(canvas, plus_core, col["white_pure"], alpha_scale=0.96)

    return save_asset("ability_mend", downsample_premultiplied(canvas, ss))


def build_ability_purge():
    """64x64 RGBA: glowing magenta ring burst clearing dots."""
    w, h = ASSETS["ability_purge"]
    ss = STYLE["typing_abilities"]["supersample"]
    cfg = STYLE["typing_abilities"]["purge"]
    col = STYLE["typing_abilities"]["colors"]
    sw, sh = w * ss, h * ss
    xx, yy = make_grid(sw, sh)
    cx, cy = sw * 0.5, sh * 0.5

    r = np.hypot(xx - cx, yy - cy)
    ang = np.arctan2(yy - cy, xx - cx)

    canvas = new_canvas(sw, sh)

    # Main expanding shockwave ring
    r_main = cfg["ring_radius"] * ss
    ring_mask = aa_stroke(r - r_main, cfg["ring_half_width"] * ss, aa=1.0)
    ring_core = aa_stroke(r - r_main, cfg["ring_half_width"] * 0.42 * ss, aa=1.0)

    # Subtle inner shock ripple
    inner_ripple = aa_stroke(r - (r_main - 5.0 * ss), 0.75 * ss, aa=1.0) * 0.55

    # Outer broken blast arcs + radial burst streaks pushing dots outward
    outer_r = cfg["outer_arc_radius"] * ss
    arc_gate = (np.cos(ang * 4.0) > 0.25).astype(np.float32)
    outer_arcs = aa_stroke(r - outer_r, cfg["outer_arc_half_width"] * ss, aa=1.0) * arc_gate * 0.65

    dots_mask = np.zeros((sh, sw), dtype=np.float32)
    dots_core = np.zeros((sh, sw), dtype=np.float32)
    streaks_mask = np.zeros((sh, sw), dtype=np.float32)

    n_dots = cfg["dot_count"]
    for i in range(n_dots):
        theta = i * (2.0 * math.pi / n_dots) + math.pi / 8.0
        ca, sa = math.cos(theta), math.sin(theta)
        orbit = (cfg["dot_orbit_max"] if i % 2 == 0 else cfg["dot_orbit_min"]) * ss
        dot_rad = (cfg["dot_radius_big"] if i % 2 == 0 else cfg["dot_radius_small"]) * ss
        dx = cx + ca * orbit
        dy = cy + sa * orbit
        d_dot = np.hypot(xx - dx, yy - dy)
        dots_mask = np.maximum(dots_mask, aa_fill(d_dot - dot_rad, aa=1.0))
        dots_core = np.maximum(dots_core, aa_fill(d_dot - dot_rad * 0.48, aa=1.0))

        # Inward motion streak from ring edge toward dot
        s_in = max(r_main + 1.5 * ss, orbit - cfg["streak_length"] * ss)
        d_st = sdf_segment(xx, yy, cx + ca * s_in, cy + sa * s_in, dx, dy)
        streaks_mask = np.maximum(streaks_mask, aa_fill(d_st - 1.1 * ss, aa=1.0) * 0.78)

    burst_body = np.clip(np.maximum.reduce([ring_mask, outer_arcs, streaks_mask, dots_mask]), 0.0, 1.0)
    canvas = add_neon_glow(
        canvas,
        burst_body,
        col["magenta"],
        glows=[(cfg["glow_wide"] * ss, 0.78), (cfg["glow_tight"] * ss, 0.92)],
        core_rgb=col["magenta"],
        core_alpha=1.0,
    )
    canvas = add_layer(canvas, inner_ripple, col["hot_pink_core"], alpha_scale=0.65)
    canvas = add_layer(canvas, ring_core, col["hot_pink_core"], alpha_scale=0.92)
    canvas = add_layer(canvas, dots_core, col["white_pure"], alpha_scale=0.95)

    return save_asset("ability_purge", downsample_premultiplied(canvas, ss))


def build_ability_slow():
    """64x64 RGBA: glowing violet hourglass."""
    w, h = ASSETS["ability_slow"]
    ss = STYLE["typing_abilities"]["supersample"]
    cfg = STYLE["typing_abilities"]["slow"]
    col = STYLE["typing_abilities"]["colors"]
    sw, sh = w * ss, h * ss
    xx, yy = make_grid(sw, sh)
    cx, cy = sw * 0.5, sh * 0.5

    cap_hw = cfg["cap_half_width"] * ss
    cap_t = cfg["cap_thickness"] * ss
    cap_y = cfg["cap_y_offset"] * ss
    f_hw = cfg["frame_half_width"] * ss

    top_y = cy - cap_y
    bot_y = cy + cap_y

    # Top and bottom horizontal caps
    d_cap_top = sdf_segment(xx, yy, cx - cap_hw, top_y, cx + cap_hw, top_y)
    d_cap_bot = sdf_segment(xx, yy, cx - cap_hw, bot_y, cx + cap_hw, bot_y)
    caps_mask = aa_fill(np.minimum(d_cap_top, d_cap_bot) - cap_t, aa=1.0)

    # Hourglass diagonal walls meeting at the waist
    bulb_w = 14.5 * ss
    neck_w = cfg["neck_width"] * ss
    d_ul = sdf_segment(xx, yy, cx - bulb_w, top_y + 1.0 * ss, cx - neck_w, cy)
    d_ur = sdf_segment(xx, yy, cx + bulb_w, top_y + 1.0 * ss, cx + neck_w, cy)
    d_ll = sdf_segment(xx, yy, cx - neck_w, cy, cx - bulb_w, bot_y - 1.0 * ss)
    d_lr = sdf_segment(xx, yy, cx + neck_w, cy, cx + bulb_w, bot_y - 1.0 * ss)
    d_walls = np.minimum(np.minimum(d_ul, d_ur), np.minimum(d_ll, d_lr))
    walls_mask = aa_fill(d_walls - f_hw, aa=1.0)

    # Translucent violet glass bulbs interior
    upper_bulb = [
        (cx - bulb_w, top_y + 1.5 * ss),
        (cx + bulb_w, top_y + 1.5 * ss),
        (cx, cy),
    ]
    lower_bulb = [
        (cx, cy),
        (cx + bulb_w, bot_y - 1.5 * ss),
        (cx - bulb_w, bot_y - 1.5 * ss),
    ]
    bulb_fill = np.maximum(
        aa_fill(sdf_polygon(xx, yy, upper_bulb), aa=1.0),
        aa_fill(sdf_polygon(xx, yy, lower_bulb), aa=1.0),
    )

    # Glowing sand pockets (upper triangle + trickle + lower mound)
    sand_top_verts = [
        (cx - 8.2 * ss, cy - 12.5 * ss),
        (cx + 8.2 * ss, cy - 12.5 * ss),
        (cx, cy - 2.0 * ss),
    ]
    sand_bot_verts = [
        (cx, cy + 10.5 * ss),
        (cx + 10.5 * ss, bot_y - 3.2 * ss),
        (cx - 10.5 * ss, bot_y - 3.2 * ss),
    ]
    sand_top = aa_fill(sdf_polygon(xx, yy, sand_top_verts), aa=1.0)
    sand_bot = aa_fill(sdf_polygon(xx, yy, sand_bot_verts), aa=1.0)
    d_trickle = sdf_segment(xx, yy, cx, cy - 2.0 * ss, cx, cy + 13.0 * ss)
    trickle = aa_fill(d_trickle - 1.35 * ss, aa=1.0)
    sand_mask = np.clip(np.maximum.reduce([sand_top, sand_bot, trickle]), 0.0, 1.0)

    canvas = new_canvas(sw, sh)
    canvas = add_layer(canvas, bulb_fill * 0.34, col["violet_tint_fill"], 1.0)

    frame_mask = np.clip(np.maximum(caps_mask, walls_mask), 0.0, 1.0)
    canvas = add_neon_glow(
        canvas,
        frame_mask,
        col["violet"],
        glows=[(cfg["glow_wide"] * ss, 0.82), (cfg["glow_tight"] * ss, 0.95)],
        core_rgb=col["violet"],
        core_alpha=1.0,
    )
    frame_core = np.clip(
        np.maximum(
            aa_fill(np.minimum(d_cap_top, d_cap_bot) - cap_t * 0.42, aa=1.0),
            aa_fill(d_walls - f_hw * 0.42, aa=1.0),
        ),
        0.0,
        1.0,
    )
    canvas = add_layer(canvas, frame_core, col["lavender"], alpha_scale=0.92)

    canvas = add_neon_glow(
        canvas,
        sand_mask,
        col["lavender"],
        glows=[(2.6 * ss, 0.72)],
        core_rgb=col["white_cool"],
        core_alpha=0.92,
    )

    return save_asset("ability_slow", downsample_premultiplied(canvas, ss))


def build_ability_lance():
    """64x64 RGBA: long piercing beam arrow, hot pink."""
    w, h = ASSETS["ability_lance"]
    ss = STYLE["typing_abilities"]["supersample"]
    cfg = STYLE["typing_abilities"]["lance"]
    col = STYLE["typing_abilities"]["colors"]
    sw, sh = w * ss, h * ss
    xx, yy = make_grid(sw, sh)
    cy = sh * 0.5

    tail_x = cfg["tail_x"] * ss
    head_base_x = cfg["head_base_x"] * ss
    tip_x = cfg["tip_x"] * ss
    barb_x = cfg["barb_x"] * ss
    barb_y = cfg["barb_y"] * ss

    # Main horizontal piercing beam shaft
    d_shaft = sdf_segment(xx, yy, tail_x, cy, tip_x - 4.0 * ss, cy)
    shaft_mask = aa_fill(d_shaft - cfg["shaft_half_width"] * ss, aa=1.0)
    shaft_core = aa_fill(d_shaft - cfg["core_half_width"] * ss, aa=1.0)

    # Sharp elongated piercing arrowhead
    head_verts = [
        (tip_x, cy),
        (barb_x, cy - barb_y),
        (head_base_x, cy - 3.0 * ss),
        (head_base_x, cy + 3.0 * ss),
        (barb_x, cy + barb_y),
    ]
    head_sdf = sdf_polygon(xx, yy, head_verts)
    head_mask = aa_fill(head_sdf, aa=1.0)
    head_core = aa_fill(head_sdf + 2.2 * ss, aa=1.0)

    # Piercing shock-chevrons along the shaft
    chev_mask = np.zeros((sh, sw), dtype=np.float32)
    span = cfg["chevron_span"] * ss
    back = cfg["chevron_back"] * ss
    for cx_val in cfg["chevron_xs"]:
        cxp = cx_val * ss
        d_top = sdf_segment(xx, yy, cxp - back, cy - span, cxp + 1.5 * ss, cy)
        d_bot = sdf_segment(xx, yy, cxp - back, cy + span, cxp + 1.5 * ss, cy)
        chev_mask = np.maximum(
            chev_mask, aa_fill(np.minimum(d_top, d_bot) - 1.5 * ss, aa=1.0)
        )

    full_body = np.clip(np.maximum.reduce([shaft_mask, head_mask, chev_mask]), 0.0, 1.0)
    full_core = np.clip(np.maximum(shaft_core, head_core), 0.0, 1.0)

    canvas = new_canvas(sw, sh)
    canvas = add_neon_glow(
        canvas,
        full_body,
        col["hot_pink"],
        glows=[(cfg["glow_wide"] * ss, 0.82), (cfg["glow_tight"] * ss, 0.94)],
        core_rgb=col["hot_pink"],
        core_alpha=1.0,
    )
    canvas = add_layer(canvas, full_core, col["hot_pink_core"], alpha_scale=0.92)
    # Blazing white-hot piercing filament
    hot_line = aa_fill(sdf_segment(xx, yy, tail_x + 2.0 * ss, cy, tip_x - 3.0 * ss, cy) - 0.85 * ss, aa=1.0)
    canvas = add_layer(canvas, hot_line, col["white_pure"], alpha_scale=0.98)

    return save_asset("ability_lance", downsample_premultiplied(canvas, ss))


def build_ability_surge():
    """64x64 RGBA: lightning bolt in a rising arc, white-gold."""
    w, h = ASSETS["ability_surge"]
    ss = STYLE["typing_abilities"]["supersample"]
    cfg = STYLE["typing_abilities"]["surge"]
    col = STYLE["typing_abilities"]["colors"]
    sw, sh = w * ss, h * ss
    xx, yy = make_grid(sw, sh)

    # Sweeping rising energy arc curving from lower-left upward to upper-right
    acx = cfg["arc_cx"] * ss
    acy = cfg["arc_cy"] * ss
    ar = cfg["arc_radius"] * ss
    r = np.hypot(xx - acx, yy - acy)
    theta = np.arctan2(yy - acy, xx - acx)
    theta = np.where(theta < 0.0, theta + 2.0 * math.pi, theta)

    a0 = cfg["arc_angle_start"]
    a1 = cfg["arc_angle_end"]
    t_arc = np.clip((theta - a0) / (a1 - a0 + 1e-8), 0.0, 1.0)
    # Taper arc thickness smoothly at start and end
    arc_env = smoothstep(0.0, 0.12, t_arc) * smoothstep(1.0, 0.88, t_arc)
    in_arc = ((theta >= a0) & (theta <= a1)).astype(np.float32)
    arc_mask = aa_stroke(r - ar, cfg["arc_half_width"] * ss, aa=1.0) * in_arc * arc_env
    arc_core = aa_stroke(r - ar, cfg["arc_half_width"] * 0.45 * ss, aa=1.0) * in_arc * arc_env

    # Bold jagged lightning bolt surging upward along the rising arc
    bolt_pts = [
        (46.0, 8.0),
        (21.5, 33.5),
        (32.5, 33.5),
        (17.5, 56.0),
        (44.5, 29.0),
        (33.5, 29.0),
    ]
    bolt_verts = [(px * ss, py * ss) for px, py in bolt_pts]
    bolt_sdf = sdf_polygon(xx, yy, bolt_verts)
    bolt_mask = aa_fill(bolt_sdf, aa=1.0)
    bolt_core = aa_fill(bolt_sdf + 1.8 * ss, aa=1.0)

    # Spark node at the top-right apex of the rising arc
    apex_d = np.hypot(xx - 47.0 * ss, yy - 15.5 * ss)
    apex_spark = aa_fill(apex_d - 2.6 * ss, aa=1.0)

    full_mask = np.clip(np.maximum.reduce([arc_mask, bolt_mask, apex_spark]), 0.0, 1.0)

    canvas = new_canvas(sw, sh)
    canvas = add_neon_glow(
        canvas,
        full_mask,
        col["gold_bright"],
        glows=[(cfg["glow_wide"] * ss, 0.84), (cfg["glow_tight"] * ss, 0.95)],
        core_rgb=col["gold_bright"],
        core_alpha=1.0,
    )
    canvas = add_layer(canvas, arc_core, col["gold_white"], alpha_scale=0.90)
    canvas = add_layer(canvas, bolt_core, col["white_pure"], alpha_scale=0.98)

    return save_asset("ability_surge", downsample_premultiplied(canvas, ss))


def build_ability_echo():
    """64x64 RGBA: letter shape repeated three times fading, cyan to violet."""
    w, h = ASSETS["ability_echo"]
    ss = STYLE["typing_abilities"]["supersample"]
    cfg = STYLE["typing_abilities"]["echo"]
    col = STYLE["typing_abilities"]["colors"]
    sw, sh = w * ss, h * ss
    cx, cy = sw * 0.5, sh * 0.5

    glyph_mask = rasterize_text_mask(cfg["letter"], FONT_PATH, cfg["font_size"] * ss)
    copy_colors = (col["violet"], col["cyan_violet_mid"], col["cyan"])

    canvas = new_canvas(sw, sh)
    # Composite back-to-front: fading violet ghost -> mid cyan-violet -> crisp cyan lead
    for idx, ((ox, oy), alpha, rgb) in enumerate(
        zip(cfg["offsets"], cfg["alphas"], copy_colors)
    ):
        placed = stamp_mask(sh, sw, glyph_mask, cx + ox * ss, cy + oy * ss)
        glow_scale = 0.55 + 0.22 * idx
        canvas = add_neon_glow(
            canvas,
            placed * alpha,
            rgb,
            glows=[
                (cfg["glow_wide"] * ss, 0.65 * glow_scale),
                (cfg["glow_tight"] * ss, 0.85 * glow_scale),
            ],
            core_rgb=rgb,
            core_alpha=alpha,
        )
        if idx == 2:
            # Bright white-cool inner highlight on the lead letter for 32 px crispness
            eroded = np.clip((placed - 0.55) / 0.45, 0.0, 1.0)
            canvas = add_layer(canvas, eroded * 0.72, col["white_cool"], alpha_scale=1.0)

    return save_asset("ability_echo", downsample_premultiplied(canvas, ss))


# ---------------------------------------------------------------------------
# 192x64 Title-Screen Badge: TYPE PEW + Keyboard-Key Motif
# ---------------------------------------------------------------------------

def build_mode_type_pew():
    """192x64 RGBA: TYPE PEW title badge in Bungee-Regular, neon rim/glow, keycap motif."""
    w, h = ASSETS["mode_type_pew"]
    ss = STYLE["typing_abilities"]["supersample"]
    cfg = STYLE["typing_abilities"]["mode_badge"]
    col = STYLE["typing_abilities"]["colors"]
    sw, sh = w * ss, h * ss
    xx, yy = make_grid(sw, sh)

    inset = cfg["inset"] * ss
    half_w = sw * 0.5 - inset
    half_h = sh * 0.5 - inset
    badge_sdf = sdf_rounded_box(
        xx, yy, sw * 0.5, sh * 0.5, half_w, half_h, cfg["corner_radius"] * ss
    )

    canvas = new_canvas(sw, sh)

    # Dark translucent synthwave glass backing
    interior = aa_fill(badge_sdf, aa=1.0)
    vt = np.clip((yy - inset) / (sh - 2.0 * inset), 0.0, 1.0)
    glass_rgb = np.zeros((sh, sw, 3), dtype=np.float32)
    for c in range(3):
        glass_rgb[:, :, c] = col["glass_top"][c] * (1.0 - vt) + col["glass_bot"][c] * vt
    scan = 1.0 + cfg["scanline_amp"] * np.sin((yy / ss) * math.pi)
    glass_rgb = np.clip(glass_rgb * scan[:, :, None], 0.0, 1.0)
    glass_alpha = (
        cfg["glass_alpha_top"] * (1.0 - vt) + cfg["glass_alpha_bot"] * vt
    ) * interior
    canvas = add_layer(canvas, glass_alpha, glass_rgb, alpha_scale=1.0)

    # Subtle top sheen highlight inside glass
    top_sheen = np.exp(-(((yy - (inset + 5.0 * ss)) / (3.0 * ss)) ** 2)) * interior * 0.16
    canvas = add_layer(canvas, top_sheen, col["cyan"], alpha_scale=1.0)

    # Glowing cyan-to-magenta neon rim
    rim_mask = aa_stroke(badge_sdf, cfg["rim_width"] * ss * 0.5, aa=1.0)
    rim_blend = smoothstep(0.28, 0.72, vt)
    rim_rgb = np.zeros((sh, sw, 3), dtype=np.float32)
    rim_core_rgb = np.zeros((sh, sw, 3), dtype=np.float32)
    for c in range(3):
        rim_rgb[:, :, c] = col["cyan"][c] * (1.0 - rim_blend) + col["magenta"][c] * rim_blend
        rim_core_rgb[:, :, c] = rim_rgb[:, :, c] * 0.55 + col["white_cool"][c] * 0.45

    glow_w = np.clip(gaussian_blur(rim_mask, cfg["glow_wide"] * ss) * 0.68, 0.0, 1.0)
    glow_t = np.clip(gaussian_blur(rim_mask, cfg["glow_tight"] * ss) * 0.85, 0.0, 1.0)
    canvas = add_layer(canvas, glow_w, rim_rgb, alpha_scale=1.0)
    canvas = add_layer(canvas, glow_t, rim_rgb, alpha_scale=1.0)
    canvas = add_layer(canvas, rim_mask, rim_core_rgb, alpha_scale=1.0)

    # Tiny keyboard-key motif on the left
    kcx = cfg["key_cx"] * ss
    kcy = cfg["key_cy"] * ss
    khw = cfg["key_half_w"] * ss
    khh = cfg["key_half_h"] * ss
    kr = cfg["key_radius"] * ss
    kbev = cfg["key_bevel_y"] * ss

    # 3D keycap base (slightly lower, magenta/violet skirt)
    base_sdf = sdf_rounded_box(xx, yy, kcx, kcy + kbev * 0.65, khw + 1.2 * ss, khh + 1.0 * ss, kr + 0.8 * ss)
    base_fill = aa_fill(base_sdf, aa=1.0)
    base_rim = aa_stroke(base_sdf, 1.0 * ss, aa=1.0)
    canvas = add_layer(canvas, base_fill * 0.88, col["hull"], alpha_scale=1.0)
    canvas = add_neon_glow(
        canvas,
        base_rim,
        col["magenta"],
        glows=[(2.0 * ss, 0.60)],
        core_rgb=col["magenta"],
        core_alpha=0.85,
    )

    # Keycap top face (cyan neon outline + crisp key legend)
    top_sdf = sdf_rounded_box(xx, yy, kcx, kcy - kbev * 0.45, khw - 1.2 * ss, khh - 1.5 * ss, kr)
    top_fill = aa_fill(top_sdf, aa=1.0)
    top_rim = aa_stroke(top_sdf, 1.15 * ss, aa=1.0)
    canvas = add_layer(canvas, top_fill * 0.90, col["glass_top"], alpha_scale=1.0)
    canvas = add_neon_glow(
        canvas,
        top_rim,
        col["cyan"],
        glows=[(2.2 * ss, 0.72)],
        core_rgb=col["white_cool"],
        core_alpha=0.92,
    )
    # Tiny glowing "T" legend on the keycap
    key_glyph = rasterize_text_mask("T", FONT_PATH, int(11 * ss))
    key_glyph_placed = stamp_mask(sh, sw, key_glyph, kcx, kcy - kbev * 0.45)
    canvas = add_neon_glow(
        canvas,
        key_glyph_placed,
        col["cyan"],
        glows=[(1.6 * ss, 0.75)],
        core_rgb=col["white_pure"],
        core_alpha=0.95,
    )

    # Vertical neon divider tick between keycap and TYPE PEW label
    div_x = 46.5 * ss
    div_d = sdf_segment(xx, yy, div_x, 16.0 * ss, div_x, 48.0 * ss)
    div_mask = aa_fill(div_d - 0.8 * ss, aa=1.0)
    canvas = add_layer(canvas, div_mask * 0.48, col["violet"], alpha_scale=1.0)

    # "TYPE PEW" in Bungee-Regular.ttf
    text_mask = rasterize_text_mask(cfg["text"], FONT_PATH, cfg["font_size"] * ss)
    placed_text = stamp_mask(
        sh,
        sw,
        text_mask,
        cfg["text_center_x"] * ss,
        cfg["text_center_y"] * ss,
    )

    # Vibrant cyan-to-white-cool vertical neon gradient for the title text
    text_vt = np.clip((yy - 18.0 * ss) / (28.0 * ss), 0.0, 1.0)
    text_rgb = np.zeros((sh, sw, 3), dtype=np.float32)
    for c in range(3):
        text_rgb[:, :, c] = col["white_pure"][c] * (1.0 - text_vt) + col["cyan"][c] * text_vt

    # Soft magenta-cyan neon aura behind the letters
    text_glow_w = np.clip(gaussian_blur(placed_text, 3.6 * ss) * 0.75, 0.0, 1.0)
    text_glow_t = np.clip(gaussian_blur(placed_text, 1.5 * ss) * 0.90, 0.0, 1.0)
    canvas = add_layer(canvas, text_glow_w, col["hot_pink"], alpha_scale=0.65)
    canvas = add_layer(canvas, text_glow_t, col["cyan"], alpha_scale=0.88)
    canvas = add_layer(canvas, placed_text, text_rgb, alpha_scale=1.0)

    return save_asset("mode_type_pew", downsample_premultiplied(canvas, ss))


# ---------------------------------------------------------------------------
# 1x and 2x Contact Sheet on dark background
# ---------------------------------------------------------------------------

FONT_5X7 = {
    "A": ("01110", "10001", "10001", "11111", "10001", "10001", "10001"),
    "B": ("11110", "10001", "10001", "11110", "10001", "10001", "11110"),
    "C": ("01111", "10000", "10000", "10000", "10000", "10000", "01111"),
    "D": ("11110", "10001", "10001", "10001", "10001", "10001", "11110"),
    "E": ("11111", "10000", "10000", "11110", "10000", "10000", "11111"),
    "F": ("11111", "10000", "10000", "11110", "10000", "10000", "10000"),
    "G": ("01111", "10000", "10000", "10111", "10001", "10001", "01110"),
    "H": ("10001", "10001", "10001", "11111", "10001", "10001", "10001"),
    "I": ("01110", "00100", "00100", "00100", "00100", "00100", "01110"),
    "K": ("10001", "10010", "10100", "11000", "10100", "10010", "10001"),
    "L": ("10000", "10000", "10000", "10000", "10000", "10000", "11111"),
    "M": ("10001", "11011", "10101", "10001", "10001", "10001", "10001"),
    "N": ("10001", "11001", "10101", "10011", "10001", "10001", "10001"),
    "O": ("01110", "10001", "10001", "10001", "10001", "10001", "01110"),
    "P": ("11110", "10001", "10001", "11110", "10000", "10000", "10000"),
    "R": ("11110", "10001", "10001", "11110", "10100", "10010", "10001"),
    "S": ("01111", "10000", "10000", "01110", "00001", "00001", "11110"),
    "T": ("11111", "00100", "00100", "00100", "00100", "00100", "00100"),
    "U": ("10001", "10001", "10001", "10001", "10001", "10001", "01110"),
    "V": ("10001", "10001", "10001", "10001", "10001", "01010", "00100"),
    "W": ("10001", "10001", "10001", "10001", "10101", "11011", "10001"),
    "X": ("10001", "01010", "00100", "00100", "00100", "01010", "10001"),
    "Y": ("10001", "01010", "00100", "00100", "00100", "00100", "00100"),
    "0": ("01110", "10001", "10011", "10101", "11001", "10001", "01110"),
    "1": ("00100", "01100", "00100", "00100", "00100", "00100", "01110"),
    "2": ("01110", "10001", "00001", "00110", "01000", "10000", "11111"),
    "4": ("00010", "00110", "01010", "10010", "11111", "00010", "00010"),
    "6": ("01110", "10000", "11110", "10001", "10001", "10001", "01110"),
    "9": ("01110", "10001", "10001", "01111", "00001", "00001", "01110"),
    "_": ("00000", "00000", "00000", "00000", "00000", "00000", "11111"),
    "-": ("00000", "00000", "00000", "11111", "00000", "00000", "00000"),
    "&": ("01100", "10010", "10100", "01000", "10101", "10010", "01101"),
    " ": ("00000", "00000", "00000", "00000", "00000", "00000", "00000"),
}


def draw_text(canvas, x, y, text, color, scale=2):
    ch_h, ch_w = canvas.shape[:2]
    cx = x
    for ch in text.upper():
        glyph = FONT_5X7.get(ch, FONT_5X7[" "])
        for row_i, row in enumerate(glyph):
            for col_i, bit in enumerate(row):
                if bit == "1":
                    y0 = y + row_i * scale
                    x0 = cx + col_i * scale
                    if 0 <= y0 and y0 + scale <= ch_h and 0 <= x0 and x0 + scale <= ch_w:
                        canvas[y0 : y0 + scale, x0 : x0 + scale] = color
        cx += 6 * scale


def alpha_blit(canvas, sprite, x, y):
    sh, sw, _ = sprite.shape
    ch, cw, _ = canvas.shape
    if x < 0 or y < 0 or x + sw > cw or y + sh > ch:
        return
    dst = canvas[y : y + sh, x : x + sw].astype(np.float32) / 255.0
    src = sprite.astype(np.float32) / 255.0
    sa = src[:, :, 3:4]
    out_rgb = src[:, :, :3] * sa + dst[:, :, :3] * (1.0 - sa)
    out_a = sa + dst[:, :, 3:4] * (1.0 - sa)
    out = np.concatenate([np.clip(out_rgb, 0.0, 1.0), np.clip(out_a, 0.0, 1.0)], axis=2)
    canvas[y : y + sh, x : x + sw] = np.round(out * 255.0).astype(np.uint8)


def upscale_nearest(sprite, factor):
    return np.repeat(np.repeat(sprite, factor, axis=0), factor, axis=1)


def build_contact_sheet():
    """Render all 7 assets at 1x and 2x on a dark synthwave background."""
    cs = STYLE["typing_abilities"]["contact_sheet"]
    w, h = cs["width"], cs["height"]
    canvas = np.zeros((h, w, 4), dtype=np.uint8)
    canvas[:, :] = cs["bg_rgba"]

    draw_text(
        canvas,
        32,
        20,
        "TYPING ABILITIES & MODE BADGE - 1X & 2X CONTACT SHEET",
        cs["label_rgba"],
        scale=2,
    )

    # Section 1: 1X scale (all six 64x64 icons + 192x64 mode_type_pew badge)
    y_1x = 64
    draw_text(canvas, 32, y_1x, "1X SCALE - ABILITY ICONS 64X64 & MODE BADGE 192X64", cs["sub_rgba"], scale=1)
    for idx, key in enumerate(ABILITY_ORDER):
        bx = 32 + idx * 116
        by = y_1x + 20
        canvas[by - 4 : by + 68, bx - 4 : bx + 68] = cs["panel_rgba"]
        alpha_blit(canvas, RENDER_CACHE[key], bx, by)
        short_label = key.replace("ability_", "").upper()
        draw_text(canvas, bx, by + 74, short_label, cs["label_rgba"], scale=1)

    badge_1x_x = 760
    badge_1x_y = y_1x + 20
    canvas[badge_1x_y - 4 : badge_1x_y + 68, badge_1x_x - 4 : badge_1x_x + 196] = cs["panel_rgba"]
    alpha_blit(canvas, RENDER_CACHE["mode_type_pew"], badge_1x_x, badge_1x_y)
    draw_text(canvas, badge_1x_x, badge_1x_y + 74, "MODE_TYPE_PEW 192X64", cs["label_rgba"], scale=1)

    # Section 2: 2X scale (all six icons at 128x128, then mode_type_pew at 384x128)
    y_2x = 204
    draw_text(canvas, 32, y_2x, "2X SCALE - ABILITY ICONS 128X128", cs["sub_rgba"], scale=1)
    for idx, key in enumerate(ABILITY_ORDER):
        bx = 32 + idx * 160
        by = y_2x + 20
        canvas[by - 4 : by + 132, bx - 4 : bx + 132] = cs["panel_rgba"]
        alpha_blit(canvas, upscale_nearest(RENDER_CACHE[key], 2), bx, by)
        short_label = key.replace("ability_", "").upper()
        draw_text(canvas, bx + 20, by + 138, short_label + " 2X", cs["label_rgba"], scale=1)

    y_b2x = 408
    draw_text(canvas, 32, y_b2x, "2X SCALE - MODE_TYPE_PEW 384X128", cs["sub_rgba"], scale=1)
    bx2 = 32
    by2 = y_b2x + 20
    canvas[by2 - 4 : by2 + 132, bx2 - 4 : bx2 + 388] = cs["panel_rgba"]
    alpha_blit(canvas, upscale_nearest(RENDER_CACHE["mode_type_pew"], 2), bx2, by2)
    draw_text(canvas, bx2, by2 + 138, "MODE_TYPE_PEW 2X", cs["label_rgba"], scale=1)

    out_path = os.path.join(OUT_DIR, CONTACT_SHEET_NAME + ".png")
    write_png(out_path, canvas)
    print(
        f"typing_abilities rendered {CONTACT_SHEET_NAME} ({w}x{h}) -> {out_path}",
        flush=True,
    )
    return canvas


BUILDERS = {
    "ability_mend": build_ability_mend,
    "ability_purge": build_ability_purge,
    "ability_slow": build_ability_slow,
    "ability_lance": build_ability_lance,
    "ability_surge": build_ability_surge,
    "ability_echo": build_ability_echo,
    "mode_type_pew": build_mode_type_pew,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    for fn in BUILDERS.values():
        fn()
    build_contact_sheet()


if __name__ == "__main__":
    main()
