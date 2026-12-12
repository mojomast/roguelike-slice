"""Procedural Level 4 (CEL SHOCK) track parallax builder — segments 5 to 6 (ART-L4C).

Renders full-length horizontal parallax layers (sky, far, mid, near) in a
flat-shaded TOON / CEL comic style (heavy black ink outlines, cel shading,
saturated hot-pink / sunny-yellow / cyan / violet fills, halftone dots, bouncy
cartoon shapes) built to sit with the NEON protagonist ship:
  - s05_balloon_sky    (bright cartoon sky full of giant balloons & puffy outlined clouds)
  - s06_paint_factory  (paint factory with huge vats, looping pipes & dripping colour)

Same sizes, scroll factors, and layer roles as assets/level3/track/ and
docs/art/LEVEL_TRACK_SPEC.md:
  - sky  (0.10, LOOP)  : 1920x1080 opaque seamless horizontal loop tile
  - far  (0.25, STRIP) : 960x1080  RGBA transparent (192px overlap)
  - mid  (0.50, STRIP) : 1728x1080 RGBA transparent (192px overlap)
  - near (0.75, STRIP) : 2496x1080 RGBA transparent (192px overlap)

Each STRIP layer is rendered as one continuous panorama across s05 -> s06 and
sliced with 192 art px (2 * 96 px) pixel-identical overlap between consecutive
segments. Sky tiles repeat seamlessly left-to-right with matching horizon bands.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level4/track/_build_c/build.py

Set LEVEL4_OUT to redirect output to a custom track root directory.
"""
import copy
import math
import os
import sys
import tempfile
import time

import bpy
import numpy as np

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
TRACK_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, ".."))
SHARED_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "..", "..", "level1", "_shared"))
if SHARED_DIR not in sys.path:
    sys.path.insert(0, SHARED_DIR)
import neon_style  # noqa: E402

ENV_OUT = os.environ.get("LEVEL4_OUT")
TRACK_OUT_DIR = os.path.abspath(ENV_OUT) if ENV_OUT else TRACK_DIR
BUILD_OUT_DIR = os.path.join(TRACK_OUT_DIR, "_build_c") if ENV_OUT else SCRIPT_DIR

# ---------------------------------------------------------------------------
# Data-driven track geometry and render constants
# ---------------------------------------------------------------------------
ART_SCALE = 1.5
SEG_WIDTH_LOGICAL = 2048
OVERLAP_LOGICAL = 64
SCREEN_WIDTH_LOGICAL = 1280
ART_HEIGHT = 1080
PX_PER_UNIT = 96.0  # 1080 art px = 11.25 world units
WORLD_HEIGHT = ART_HEIGHT / PX_PER_UNIT  # 11.25
HALF_H = WORLD_HEIGHT * 0.5  # 5.625

OVERLAP_ART = int(round(ART_SCALE * OVERLAP_LOGICAL))  # 96 px/side; 192 px shared
SKY_WIDTH_ART = int(round(ART_SCALE * SCREEN_WIDTH_LOGICAL))  # 1920 px
SKY_WIDTH_X = SKY_WIDTH_ART / PX_PER_UNIT  # 20.0 world units
TILE_BLEED_PX = 96  # 1.0 world unit per side for clean antialiasing at tile edges

SEGMENTS = (
    ("s05_balloon_sky", "balloon_sky"),
    ("s06_paint_factory", "paint_factory"),
)

LAYERS = ("sky", "far", "mid", "near")

LAYER_SPECS = {
    "far": {"factor": 0.25, "tiles": 1},
    "mid": {"factor": 0.50, "tiles": 2},
    "near": {"factor": 0.75, "tiles": 3},
}


def strip_geometry(factor):
    """Return (step_art, chunk_w, pano_w) for 2 consecutive non-arena segments."""
    step_art = int(round(ART_SCALE * factor * SEG_WIDTH_LOGICAL))
    chunk_w = step_art + 2 * OVERLAP_ART
    pano_w = (len(SEGMENTS) - 1) * step_art + chunk_w
    return step_art, chunk_w, pano_w


EXPECTED_SIZES = {
    seg_id: {
        "sky": (SKY_WIDTH_ART, ART_HEIGHT),
        "far": (strip_geometry(0.25)[1], ART_HEIGHT),
        "mid": (strip_geometry(0.50)[1], ART_HEIGHT),
        "near": (strip_geometry(0.75)[1], ART_HEIGHT),
    }
    for seg_id, _theme in SEGMENTS
}


def hex_to_linear_rgba(hex_str, alpha=1.0):
    """Convert #RRGGBB sRGB hex to Blender scene-linear RGBA tuple."""
    h = hex_str.lstrip("#")
    srgb = [int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]

    def to_lin(c):
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    return (to_lin(srgb[0]), to_lin(srgb[1]), to_lin(srgb[2]), float(alpha))


# Extend neon_style.STYLE with Level 4 Cel Shock toon palette and render knobs
STYLE = copy.deepcopy(neon_style.STYLE)
STYLE.update({
    "toon_palette": {
        # Heavy comic ink outline (deep navy-black, matches toon_cel audition)
        "ink": hex_to_linear_rgba("#141024"),
        "ink_soft": hex_to_linear_rgba("#231c3d"),
        # Sky cel bands (vivid cartoon sky tuned < 0.70 bullet-lane value for neon readability)
        "sky_top_s05": hex_to_linear_rgba("#2450a3"),
        "sky_mid_s05": hex_to_linear_rgba("#2b71b2"),
        "sky_low_s05": hex_to_linear_rgba("#3891ab"),
        "sky_hor_s05": hex_to_linear_rgba("#55a19b"),
        "sky_ray_s05": hex_to_linear_rgba("#459db5"),
        "sky_top_s06": hex_to_linear_rgba("#352470"),
        "sky_mid_s06": hex_to_linear_rgba("#54318c"),
        "sky_low_s06": hex_to_linear_rgba("#7d398f"),
        "sky_hor_s06": hex_to_linear_rgba("#9e4680"),
        "sky_ray_s06": hex_to_linear_rgba("#8d4499"),
        # Saturated toon fills: hot pink, sunny yellow, cyan, violet (+ cel shadow & highlight)
        "pink": hex_to_linear_rgba("#c72674"),
        "pink_dark": hex_to_linear_rgba("#85144f"),
        "pink_hi": hex_to_linear_rgba("#e65fa0"),
        "yellow": hex_to_linear_rgba("#c49a18"),
        "yellow_dark": hex_to_linear_rgba("#91660b"),
        "yellow_hi": hex_to_linear_rgba("#dec24e"),
        "cyan": hex_to_linear_rgba("#1598b5"),
        "cyan_dark": hex_to_linear_rgba("#0a6080"),
        "cyan_hi": hex_to_linear_rgba("#4ec2d9"),
        "violet": hex_to_linear_rgba("#6f38c4"),
        "violet_dark": hex_to_linear_rgba("#421c82"),
        "violet_hi": hex_to_linear_rgba("#9c70e6"),
        # Puffy clouds & basket / factory neutrals
        "cloud_hi": hex_to_linear_rgba("#afc2d6"),
        "cloud_mid": hex_to_linear_rgba("#8da6c4"),
        "cloud_shade": hex_to_linear_rgba("#5e79a3"),
        "cloud_s06_hi": hex_to_linear_rgba("#c9b5d9"),
        "cloud_s06_shade": hex_to_linear_rgba("#8268a3"),
        "basket": hex_to_linear_rgba("#b86b2c"),
        "basket_dark": hex_to_linear_rgba("#783e16"),
        "steel": hex_to_linear_rgba("#525a82"),
        "steel_dark": hex_to_linear_rgba("#313657"),
        "steel_hi": hex_to_linear_rgba("#8591ba"),
        "vat_dark": hex_to_linear_rgba("#272347"),
        "cream_hi": hex_to_linear_rgba("#ebe4c8"),
    },
    "toon_render": {
        "samples": 4,
        "view_transform": "Standard",
        "look": "None",
        "exposure": 0.0,
        "ink_far": 0.042,
        "ink_mid": 0.052,
        "ink_near": 0.068,
    },
    "halftone": {
        "sky_period": 18,
        "sky_dot_r": 3.4,
        "sky_strength": 0.16,
        "strip_period": 14,
        "strip_dot_r": 2.6,
        "strip_strength": 0.18,
    },
    "sheet": {
        "width": 1920,
        "height": 1080,
        "margin": 28,
        "gap_x": 16,
        "gap_y": 28,
    },
})


def tpal(name):
    return STYLE["toon_palette"][name]


def det_hash(seed, idx):
    """Deterministic pseudo-random float in [0, 1)."""
    val = math.sin(seed * 127.1 + idx * 311.7) * 43758.5453123
    return val - math.floor(val)


def det_range(seed, idx, lo, hi):
    return lo + (hi - lo) * det_hash(seed, idx)


def reset_scene(transparent=True):
    scene = bpy.context.scene
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for datablocks in (bpy.data.meshes, bpy.data.curves, bpy.data.cameras, bpy.data.materials):
        for block in list(datablocks):
            datablocks.remove(block)
    scene.camera = None
    if scene.world:
        scene.world.use_nodes = False
        scene.world.color = (0.0, 0.0, 0.0) if transparent else tpal("sky_top_s05")[:3]
    return scene


def flat_emission_material(name, rgba_color):
    """Flat graphic cel emission material (unlit, exact palette color)."""
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    emit = nodes.new("ShaderNodeEmission")
    emit.inputs["Color"].default_value = rgba_color
    emit.inputs["Strength"].default_value = 1.0
    mat.node_tree.links.new(emit.outputs["Emission"], out.inputs["Surface"])
    return mat


def make_materials():
    """Build flat-shaded toon materials from STYLE['toon_palette']."""
    return {name: flat_emission_material(name, rgba) for name, rgba in STYLE["toon_palette"].items()}


def rect(x0, x1, z0, z1):
    return [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]


def ellipse_poly(cx, cz, rx, rz, count=24):
    return [
        (cx + math.cos(math.tau * i / count) * rx,
         cz + math.sin(math.tau * i / count) * rz)
        for i in range(count)
    ]


def arc_points(cx, cz, rx, rz, a0, a1, count=18):
    return [
        (cx + math.cos(a0 + (a1 - a0) * i / max(1, count - 1)) * rx,
         cz + math.sin(a0 + (a1 - a0) * i / max(1, count - 1)) * rz)
        for i in range(count)
    ]


def closed_loop(pts):
    return list(pts) + [pts[0]] if len(pts) >= 2 else list(pts)


class MeshBatcher:
    """Collects 2D cel plates & heavy ink curves per (material, y) into minimal meshes."""

    def __init__(self, mats):
        self.mats = mats
        self.plates = {}  # (mat_key, y) -> (verts, faces)
        self.wires = {}   # (mat_key, radius, y) -> [polyline, ...]

    def add_plate(self, outline, mat_key, y=0.30):
        if len(outline) < 3:
            return
        key = (mat_key, round(y, 3))
        verts, faces = self.plates.setdefault(key, ([], []))
        base = len(verts)
        for x, z in outline:
            verts.append((float(x), float(y), float(z)))
        faces.append(tuple(range(base, base + len(outline))))

    def add_wire(self, polylines, mat_key, radius=0.045, y=0.20):
        key = (mat_key, round(radius, 4), round(y, 3))
        bucket = self.wires.setdefault(key, [])
        for poly in polylines:
            if len(poly) >= 2:
                bucket.append(poly)

    def add_outlined_plate(self, outline, mat_key, ink_r=0.045, y=0.30, ink_key="ink"):
        """Draw a cel-filled polygon with a bold closed comic ink contour."""
        self.add_plate(outline, mat_key, y=y)
        self.add_wire([closed_loop(outline)], ink_key, radius=ink_r, y=y - 0.015)

    def flush(self):
        for idx, ((mat_key, _yy), (verts, faces)) in enumerate(self.plates.items()):
            mesh = bpy.data.meshes.new(f"plate_{mat_key}_{idx}")
            mesh.from_pydata(verts, [], faces)
            mesh.materials.append(self.mats[mat_key])
            obj = bpy.data.objects.new(f"plate_{mat_key}_{idx}", mesh)
            bpy.context.collection.objects.link(obj)
        for idx, ((mat_key, rr, yy), polylines) in enumerate(self.wires.items()):
            curve = bpy.data.curves.new(f"wire_{mat_key}_{idx}", "CURVE")
            curve.dimensions = "3D"
            curve.resolution_u = 1
            curve.bevel_depth = rr
            curve.bevel_resolution = 1
            curve.use_fill_caps = True
            for poly in polylines:
                spline = curve.splines.new("POLY")
                spline.points.add(len(poly) - 1)
                for p_idx, (x, z) in enumerate(poly):
                    spline.points[p_idx].co = (float(x), float(yy), float(z), 1.0)
            curve.materials.append(self.mats[mat_key])
            obj = bpy.data.objects.new(f"wire_{mat_key}_{idx}", curve)
            bpy.context.collection.objects.link(obj)


def setup_camera_and_render(render_w, render_h, ortho_scale_x, transparent=True):
    scene = bpy.context.scene
    scene.render.engine = STYLE["render"]["engine"]
    scene.eevee.taa_render_samples = STYLE["toon_render"]["samples"]
    scene.render.resolution_x = int(render_w)
    scene.render.resolution_y = int(render_h)
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = transparent
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"

    scene.view_settings.view_transform = STYLE["toon_render"]["view_transform"]
    scene.view_settings.look = STYLE["toon_render"]["look"]
    scene.view_settings.exposure = STYLE["toon_render"]["exposure"]
    scene.use_nodes = False  # Crisp flat toon edges without neon fog blur

    cam_data = bpy.data.cameras.new("OrthoCam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = float(ortho_scale_x)
    cam_data.clip_start = 0.1
    cam_data.clip_end = 100.0
    cam = bpy.data.objects.new("OrthoCam", cam_data)
    bpy.context.collection.objects.link(cam)
    cam.location = (0.0, -STYLE["camera"]["distance"], 0.0)
    cam.rotation_euler = (math.radians(90.0), 0.0, 0.0)
    scene.camera = cam
    return cam


def load_image_array(path):
    img = bpy.data.images.load(path, check_existing=False)
    arr = np.empty(len(img.pixels), dtype=np.float32)
    img.pixels.foreach_get(arr)
    arr = arr.reshape((img.size[1], img.size[0], 4)).copy()
    bpy.data.images.remove(img)
    return arr


def save_image_array(path, arr):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    arr_f = np.clip(arr, 0.0, 1.0).astype(np.float32)
    img = bpy.data.images.new(
        os.path.basename(path),
        width=arr_f.shape[1],
        height=arr_f.shape[0],
        alpha=True,
    )
    img.pixels.foreach_set(arr_f.reshape(-1))
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


def apply_comic_halftone_sky(arr_f, period=18, dot_r=3.4, strength=0.16):
    """Apply periodic comic Ben-Day halftone dots along sky cel band transitions.

    Uses period that divides SKY_WIDTH_ART (1920 % 16 == 0, or 1920 % 20 == 0)
    so left and right edges wrap seamlessly!
    """
    h, w, _ = arr_f.shape
    # Pick exact divisor of w near requested period so horizontal wrap is exact
    divisors = [d for d in range(12, 33) if w % d == 0]
    p = min(divisors, key=lambda d: abs(d - period)) if divisors else period

    yy = np.arange(h, dtype=np.float32)[:, None]
    xx = np.arange(w, dtype=np.float32)[None, :]
    # Staggered 45-degree comic halftone lattice (exact horizontal periodicity)
    row_idx = np.floor(yy / (p * 0.5))
    x_shift = (row_idx % 2) * (p * 0.5)
    gx = ((xx + x_shift) % p) - (p * 0.5)
    gy = (yy % (p * 0.5)) - (p * 0.25)
    dist = np.sqrt(gx * gx + gy * gy)

    # Concentrate halftone dots in upper sky band and near cel transition bands
    y_norm = yy / float(h)  # 0=bottom, 1=top in Blender array
    band_mask = (
        np.exp(-((y_norm - 0.78) / 0.14) ** 2)
        + 0.75 * np.exp(-((y_norm - 0.48) / 0.09) ** 2)
        + 0.65 * np.exp(-((y_norm - 0.24) / 0.08) ** 2)
    )
    radius_map = dot_r * np.clip(band_mask, 0.0, 1.0)
    dot_mask = np.clip((radius_map - dist) * 1.4, 0.0, 1.0)[..., None]

    # Subtle comic darken/tint inside halftone dots
    out = arr_f.copy()
    out[..., :3] = out[..., :3] * (1.0 - strength * dot_mask)
    return out


def apply_comic_halftone_strip(arr_f, period=14, dot_r=2.5, strength=0.16):
    """Apply subtle comic halftone dots onto cel-shaded opaque regions of a STRIP panorama.

    Applied to the full continuous panorama before slicing so the 192px overlap
    between consecutive segments remains 100% pixel-identical!
    """
    h, w, _ = arr_f.shape
    yy = np.arange(h, dtype=np.float32)[:, None]
    xx = np.arange(w, dtype=np.float32)[None, :]
    row_idx = np.floor(yy / (period * 0.5))
    x_shift = (row_idx % 2) * (period * 0.5)
    gx = ((xx + x_shift) % period) - (period * 0.5)
    gy = (yy % (period * 0.5)) - (period * 0.25)
    dist = np.sqrt(gx * gx + gy * gy)
    dot_mask = np.clip((dot_r - dist) * 1.5, 0.0, 1.0)

    # Only dot medium-dark cel-shaded fills (avoid ink outlines and transparent sky)
    lum = np.max(arr_f[..., :3], axis=-1)
    alpha = arr_f[..., 3]
    target = ((alpha > 0.85) & (lum > 0.18) & (lum < 0.78)).astype(np.float32)
    mask = (dot_mask * target)[..., None]

    out = arr_f.copy()
    out[..., :3] = out[..., :3] * (1.0 - strength * mask)
    return out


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
    sub = src[sy0:sy0 + (dy1 - dy0), sx0:sx0 + (dx1 - dx0)]
    region = dst[dy0:dy1, dx0:dx1]
    alpha = sub[..., 3:4]
    region[..., :3] = sub[..., :3] * alpha + region[..., :3] * (1.0 - alpha)
    region[..., 3:4] = alpha + region[..., 3:4] * (1.0 - alpha)


def draw_rect(dst, x0, y0, x1, y1, rgba_color):
    x0, x1 = sorted((int(x0), int(x1)))
    y0, y1 = sorted((int(y0), int(y1)))
    x0, y0 = max(0, x0), max(0, y0)
    x1, y1 = min(dst.shape[1], x1), min(dst.shape[0], y1)
    if x0 >= x1 or y0 >= y1:
        return
    src = np.zeros((y1 - y0, x1 - x0, 4), dtype=np.float32)
    src[:, :] = rgba_color
    composite(dst, src, x0, y0)


# ---------------------------------------------------------------------------
# TOON / CEL GEOMETRY PRIMITIVES (clouds, balloons, paint vats, pipes, drips)
# ---------------------------------------------------------------------------

def add_puffy_cloud(batcher, cx, cz, scale, y_base, ink_r=0.048,
                    hi_key="cloud_hi", mid_key="cloud_mid", shade_key="cloud_shade",
                    ink_key="ink"):
    """Bouncy multi-lobe cartoon cloud with heavy outer ink silhouette & 2-tone cel fill."""
    lobes = [
        (-0.95 * scale, -0.05 * scale, 0.62 * scale, 0.46 * scale),
        (-0.42 * scale, 0.30 * scale, 0.68 * scale, 0.58 * scale),
        (0.24 * scale, 0.36 * scale, 0.74 * scale, 0.62 * scale),
        (0.88 * scale, 0.02 * scale, 0.60 * scale, 0.46 * scale),
        (0.00 * scale, -0.18 * scale, 1.18 * scale, 0.42 * scale),
    ]
    # 1. Expanded ink backing silhouette behind all lobes (clean merged comic outline)
    for ox, oz, rx, rz in lobes:
        batcher.add_plate(
            ellipse_poly(cx + ox, cz + oz, rx + ink_r * 1.6, rz + ink_r * 1.6, 20),
            ink_key, y=y_base + 0.04,
        )
    # 2. Cel shadow base lobes
    for ox, oz, rx, rz in lobes:
        batcher.add_plate(
            ellipse_poly(cx + ox, cz + oz, rx, rz, 20),
            shade_key, y=y_base + 0.02,
        )
    # 3. Midtone body shifted slightly up-left (cel lighting)
    for ox, oz, rx, rz in lobes[:-1]:
        batcher.add_plate(
            ellipse_poly(cx + ox - 0.04 * scale, cz + oz + 0.08 * scale, rx * 0.90, rz * 0.84, 18),
            mid_key, y=y_base,
        )
    # 4. Bright cel highlight domes on top lobes
    for ox, oz, rx, rz in lobes[1:3]:
        batcher.add_plate(
            ellipse_poly(cx + ox - 0.08 * scale, cz + oz + 0.16 * scale, rx * 0.62, rz * 0.52, 16),
            hi_key, y=y_base - 0.02,
        )
    # 5. Crisp internal cartoon puff crease arc
    crease = arc_points(cx - 0.08 * scale, cz + 0.02 * scale, 0.48 * scale, 0.24 * scale, 0.2, 2.2, 10)
    batcher.add_wire([crease], ink_key, radius=ink_r * 0.62, y=y_base - 0.03)


def add_cartoon_balloon(batcher, cx, cz, rx, rz, color_name, stripe_color, y_base,
                        ink_r=0.050, with_basket=True, seed=1):
    """Giant bouncy cartoon hot-air or party balloon with cel shading, stripes & ink."""
    dark_key = color_name + "_dark"
    hi_key = color_name + "_hi"

    # Balloon envelope silhouette (teardrop-bulbous cartoon shape)
    pts = []
    steps = 28
    for i in range(steps):
        ang = math.tau * i / steps
        s = math.sin(ang)
        c = math.cos(ang)
        # Slightly pinched bottom, bouncy wide upper crown
        taper = 0.72 + 0.28 * (0.5 * (s + 1.0)) ** 0.65
        px = cx + c * rx * taper
        pz = cz + s * rz
        pts.append((px, pz))

    # Ink backing + main saturated fill
    batcher.add_outlined_plate(pts, color_name, ink_r=ink_r, y=y_base)

    # Vertical cartoon stripe panel down center
    if stripe_color:
        stripe_pts = []
        for i in range(steps):
            ang = math.tau * i / steps
            s = math.sin(ang)
            c = math.cos(ang)
            taper = 0.72 + 0.28 * (0.5 * (s + 1.0)) ** 0.65
            px = cx + c * rx * 0.42 * taper
            pz = cz + s * rz * 0.96
            stripe_pts.append((px, pz))
        batcher.add_plate(stripe_pts, stripe_color, y=y_base - 0.015)
        # Ink seam lines flanking stripe
        left_seam = [(cx - rx * 0.42 * (0.72 + 0.28 * (0.5 * (math.sin(a) + 1.0)) ** 0.65) * math.cos(a),
                      cz + math.sin(a) * rz * 0.96)
                     for a in [math.pi * 0.5 + math.pi * k / 12.0 for k in range(13)]]
        right_seam = [(cx + rx * 0.42 * (0.72 + 0.28 * (0.5 * (math.sin(a) + 1.0)) ** 0.65) * math.cos(a),
                       cz + math.sin(a) * rz * 0.96)
                      for a in [-math.pi * 0.5 + math.pi * k / 12.0 for k in range(13)]]
        batcher.add_wire([left_seam, right_seam], "ink", radius=ink_r * 0.55, y=y_base - 0.025)

    # Cel crescent shadow on lower-right side
    shadow_arc = arc_points(cx + rx * 0.14, cz - rz * 0.10, rx * 0.74, rz * 0.76, -1.35, 0.65, 16)
    shadow_inner = arc_points(cx - rx * 0.02, cz + rz * 0.04, rx * 0.62, rz * 0.66, 0.65, -1.35, 16)
    batcher.add_plate(shadow_arc + shadow_inner, dark_key, y=y_base - 0.020)

    # Glossy cartoon highlight bean on upper-left crown
    batcher.add_plate(
        ellipse_poly(cx - rx * 0.42, cz + rz * 0.36, rx * 0.16, rz * 0.24, 14),
        hi_key, y=y_base - 0.030,
    )
    batcher.add_plate(
        ellipse_poly(cx - rx * 0.46, cz + rz * 0.40, rx * 0.08, rz * 0.11, 10),
        "cream_hi", y=y_base - 0.035,
    )

    # Bottom collar / knot
    knot_z = cz - rz
    collar = rect(cx - rx * 0.24, cx + rx * 0.24, knot_z - rz * 0.12, knot_z + rz * 0.05)
    batcher.add_outlined_plate(collar, dark_key, ink_r=ink_r * 0.75, y=y_base - 0.01)

    if with_basket:
        # Ropes + woven cartoon basket
        bw = rx * 0.36
        bh = rz * 0.32
        bz_top = knot_z - rz * 0.36
        bz_bot = bz_top - bh
        ropes = [
            [(cx - rx * 0.18, knot_z - rz * 0.10), (cx - bw * 0.82, bz_top)],
            [(cx + rx * 0.18, knot_z - rz * 0.10), (cx + bw * 0.82, bz_top)],
        ]
        batcher.add_wire(ropes, "ink", radius=ink_r * 0.52, y=y_base - 0.01)
        basket_poly = [
            (cx - bw * 0.85, bz_bot),
            (cx + bw * 0.85, bz_bot),
            (cx + bw, bz_top),
            (cx - bw, bz_top),
        ]
        batcher.add_outlined_plate(basket_poly, "basket", ink_r=ink_r * 0.85, y=y_base - 0.01)
        # Basket rim & cel shadow stripe
        rim = rect(cx - bw * 1.08, cx + bw * 1.08, bz_top - bh * 0.20, bz_top + bh * 0.08)
        batcher.add_outlined_plate(rim, "basket_dark", ink_r=ink_r * 0.65, y=y_base - 0.02)
        # Sandbag accent
        batcher.add_plate(ellipse_poly(cx + bw * 0.92, bz_top - bh * 0.35, bw * 0.18, bh * 0.24, 10),
                          "yellow_dark", y=y_base - 0.025)
    else:
        # Squiggly cartoon balloon string
        string_pts = []
        for k in range(12):
            t = k / 11.0
            sx = cx + math.sin(t * math.pi * 2.4 + seed) * (rx * 0.22)
            sz = knot_z - rz * 0.10 - t * (rz * 1.45)
            string_pts.append((sx, sz))
        batcher.add_wire([string_pts], "ink", radius=ink_r * 0.45, y=y_base - 0.01)


def add_paint_vat(batcher, cx, base_z, width, height, paint_color, y_base, ink_r=0.052, seed=1):
    """Huge cartoon paint factory vat with bold ink outlines, cel steel, and overflowing paint."""
    hw = width * 0.5
    top_z = base_z + height
    dark_paint = paint_color + "_dark"
    hi_paint = paint_color + "_hi"

    # Main chunky cylindrical vat body
    body = rect(cx - hw, cx + hw, base_z, top_z)
    batcher.add_outlined_plate(body, "steel", ink_r=ink_r, y=y_base)

    # Cel shading vertical bands (left highlight strip, right shadow strip)
    batcher.add_plate(rect(cx - hw * 0.84, cx - hw * 0.56, base_z + 0.1, top_z - 0.1),
                      "steel_hi", y=y_base - 0.01)
    batcher.add_plate(rect(cx + hw * 0.42, cx + hw * 0.96, base_z + 0.1, top_z - 0.1),
                      "steel_dark", y=y_base - 0.01)

    # Heavy horizontal bolted reinforcement bands
    for frac in (0.28, 0.68):
        bz = base_z + height * frac
        band = rect(cx - hw * 1.05, cx + hw * 1.05, bz - 0.11, bz + 0.11)
        batcher.add_outlined_plate(band, "vat_dark", ink_r=ink_r * 0.72, y=y_base - 0.02)
        for r_i in range(4):
            rx = cx - hw * 0.75 + r_i * (hw * 0.50)
            batcher.add_plate(ellipse_poly(rx, bz, 0.055, 0.055, 10), "steel_hi", y=y_base - 0.03)

    # Paint level sight-glass window on the vat front
    gw = hw * 0.26
    gz0 = base_z + height * 0.18
    gz1 = base_z + height * 0.82
    batcher.add_outlined_plate(rect(cx - gw, cx + gw, gz0, gz1), "vat_dark", ink_r=ink_r * 0.65, y=y_base - 0.025)
    fill_h = (gz1 - gz0) * det_range(seed + 3, 1, 0.58, 0.88)
    batcher.add_plate(rect(cx - gw * 0.76, cx + gw * 0.76, gz0 + 0.06, gz0 + fill_h),
                      paint_color, y=y_base - 0.032)
    batcher.add_plate(rect(cx - gw * 0.62, cx - gw * 0.25, gz0 + 0.10, gz0 + fill_h - 0.06),
                      hi_paint, y=y_base - 0.036)

    # Chunky top lip rim
    lip = rect(cx - hw * 1.12, cx + hw * 1.12, top_z - 0.16, top_z + 0.14)
    batcher.add_outlined_plate(lip, "steel_dark", ink_r=ink_r * 0.85, y=y_base - 0.025)

    # Bubbling overflowing saturated paint mound on top of vat
    batcher.add_outlined_plate(
        ellipse_poly(cx, top_z + 0.18, hw * 0.96, 0.34, 22),
        paint_color, ink_r=ink_r * 0.80, y=y_base - 0.030,
    )
    batcher.add_plate(
        ellipse_poly(cx - hw * 0.28, top_z + 0.24, hw * 0.42, 0.14, 14),
        hi_paint, y=y_base - 0.036,
    )

    # Thick cartoon paint drips oozing down the vat rim!
    drip_specs = [
        (-0.72, 0.95, 0.15),
        (-0.32, 1.55, 0.19),
        (0.18, 1.18, 0.16),
        (0.64, 1.75, 0.20),
    ]
    for d_idx, (xf, dlen, dw) in enumerate(drip_specs):
        dx = cx + xf * hw
        dl = dlen * det_range(seed + 10, d_idx, 0.78, 1.18)
        # Drip stem + bulbous rounded droplet tip
        stem = rect(dx - dw * 0.7, dx + dw * 0.7, top_z - dl, top_z + 0.14)
        batcher.add_plate(stem, "ink", y=y_base - 0.028)
        batcher.add_plate(
            ellipse_poly(dx, top_z - dl, dw * 1.15 + ink_r, dw * 1.25 + ink_r, 14),
            "ink", y=y_base - 0.028,
        )
        batcher.add_plate(rect(dx - dw * 0.55, dx + dw * 0.55, top_z - dl, top_z + 0.14),
                          paint_color, y=y_base - 0.035)
        batcher.add_plate(ellipse_poly(dx, top_z - dl, dw * 0.95, dw * 1.05, 14),
                          paint_color, y=y_base - 0.035)
        batcher.add_plate(ellipse_poly(dx - dw * 0.28, top_z - dl + dw * 0.15, dw * 0.30, dw * 0.42, 10),
                          hi_paint, y=y_base - 0.040)
        # Shadow edge on drip
        batcher.add_plate(rect(dx + dw * 0.20, dx + dw * 0.52, top_z - dl * 0.85, top_z + 0.05),
                          dark_paint, y=y_base - 0.038)


def add_cartoon_pipe(batcher, points, radius, mat_key, hi_key, y_base, ink_r=0.050, flanges=True):
    """Chunky cartoon pipe with heavy ink casing, cel highlight strip, and bolted collar flanges."""
    if len(points) < 2:
        return
    # Heavy ink outer jacket
    batcher.add_wire([points], "ink", radius=radius + ink_r * 1.25, y=y_base + 0.02)
    # Main pipe fill
    batcher.add_wire([points], mat_key, radius=radius, y=y_base)
    # Offset cel highlight strip
    hi_pts = [(p[0] - radius * 0.25, p[1] + radius * 0.28) for p in points]
    batcher.add_wire([hi_pts], hi_key, radius=radius * 0.34, y=y_base - 0.015)

    # Chunky pipe flanges at joints
    if flanges and len(points) >= 3:
        for px, pz in points[1:-1]:
            fw = radius * 1.55
            batcher.add_outlined_plate(
                rect(px - fw, px + fw, pz - fw * 0.65, pz + fw * 0.65),
                "steel_dark", ink_r=ink_r * 0.72, y=y_base - 0.022,
            )


def add_paint_pour(batcher, x, top_z, bot_z, width, paint_color, y_base, ink_r=0.044):
    """Pouring stream of saturated paint with cartoon wobble, ink edges, and splash crown."""
    hw = width * 0.5
    hi_paint = paint_color + "_hi"
    left_pts = []
    right_pts = []
    steps = 12
    for i in range(steps):
        t = i / (steps - 1)
        z = bot_z + t * (top_z - bot_z)
        wob = math.sin(t * math.pi * 3.0) * (hw * 0.22)
        left_pts.append((x - hw + wob, z))
        right_pts.append((x + hw + wob, z))
    poly = left_pts + list(reversed(right_pts))
    batcher.add_outlined_plate(poly, paint_color, ink_r=ink_r, y=y_base)
    hi_strip = [(p[0] + hw * 0.35, p[1]) for p in left_pts]
    batcher.add_wire([hi_strip], hi_paint, radius=hw * 0.28, y=y_base - 0.015)

    # Cartoon splash droplets around bottom
    for s in (-1.0, 1.0):
        sx = x + s * (hw * 2.1)
        sz = bot_z + 0.35
        batcher.add_outlined_plate(ellipse_poly(sx, sz, hw * 0.85, hw * 1.15, 12),
                                   paint_color, ink_r=ink_r * 0.65, y=y_base - 0.02)


def add_ground_ribbon(batcher, x0, x1, base_fn, y_base, mat_fill, mat_hi, ink_r=0.052, steps=64):
    """Continuous bouncy cartoon terrain/cloud/factory base silhouette across panorama."""
    top_pts = []
    for i in range(steps + 1):
        t = i / steps
        x = x0 + t * (x1 - x0)
        z = base_fn(x)
        top_pts.append((x, z))
    poly = [(x0, -HALF_H - 0.4), (x1, -HALF_H - 0.4)] + list(reversed(top_pts))
    batcher.add_plate(poly, mat_fill, y=y_base)
    # Cel rim highlight just beneath top ink line
    hi_pts = [(x, z - 0.14) for x, z in top_pts]
    batcher.add_wire([hi_pts], mat_hi, radius=0.09, y=y_base - 0.015)
    # Bold cartoon ink top contour
    batcher.add_wire([top_pts], "ink", radius=ink_r, y=y_base - 0.030)


# ---------------------------------------------------------------------------
# SKY BUILDERS (1920x1080 opaque seamless horizontal LOOP tiles)
# ---------------------------------------------------------------------------

def populate_sky_tile(batcher, theme, seed_base):
    """Build periodic cartoon sky geometry across [-W, 0, +W] so edges wrap seamlessly."""
    w = SKY_WIDTH_X  # 20.0 world units
    if theme == "balloon_sky":
        bands = [
            (-HALF_H - 0.5, -2.0, "sky_hor_s05"),
            (-2.0, 0.3, "sky_low_s05"),
            (0.3, 2.7, "sky_mid_s05"),
            (2.7, HALF_H + 0.5, "sky_top_s05"),
        ]
        ray_mat = "sky_ray_s05"
    else:
        bands = [
            (-HALF_H - 0.5, -2.0, "sky_hor_s06"),
            (-2.0, 0.3, "sky_low_s06"),
            (0.3, 2.7, "sky_mid_s06"),
            (2.7, HALF_H + 0.5, "sky_top_s06"),
        ]
        ray_mat = "sky_ray_s06"

    for z0, z1, mat_key in bands:
        batcher.add_plate(rect(-w * 1.25, w * 2.25, z0, z1), mat_key, y=1.40)

    # Periodic diagonal comic sunburst rays rising from horizon
    for copy_off in (-w, 0.0, w):
        for i in range(6):
            rx0 = copy_off + i * (w / 6.0)
            ray_poly = [
                (rx0, -HALF_H - 0.4),
                (rx0 + 0.95, -HALF_H - 0.4),
                (rx0 + 2.65, HALF_H + 0.4),
                (rx0 + 1.10, HALF_H + 0.4),
            ]
            batcher.add_plate(ray_poly, ray_mat, y=1.32)

        if theme == "balloon_sky":
            # Soft distant outlined cartoon clouds drifting across upper & lower sky
            cloud_specs = [
                (2.4, 3.3, 1.35),
                (7.8, 2.1, 1.10),
                (13.2, 3.6, 1.45),
                (17.9, 2.5, 1.15),
                (5.0, -2.8, 1.55),
                (15.2, -3.1, 1.45),
            ]
            for cx, cz, sc in cloud_specs:
                add_puffy_cloud(batcher, copy_off + cx, cz, sc, y_base=1.10, ink_r=0.026,
                                hi_key="cloud_hi", mid_key="cloud_mid", shade_key="cloud_shade",
                                ink_key="ink_soft")
            # Tiny faraway drifting party balloons in the sky
            mini_colors = ("pink", "yellow", "cyan", "violet")
            for i in range(8):
                bx = copy_off + det_range(seed_base + 1, i, 0.8, w - 0.8)
                bz = det_range(seed_base + 2, i, -1.2, 4.3)
                br = det_range(seed_base + 3, i, 0.24, 0.40)
                col = mini_colors[i % len(mini_colors)]
                add_cartoon_balloon(batcher, bx, bz, br, br * 1.18, col, None,
                                    y_base=0.95, ink_r=0.022, with_basket=False, seed=seed_base + i)
        else:
            # Playful cartoon factory smoke puffs tinted violet/lavender
            puff_specs = [
                (2.8, 3.2, 1.40),
                (8.2, 2.3, 1.20),
                (13.8, 3.5, 1.45),
                (18.1, 2.4, 1.15),
                (5.4, -2.9, 1.50),
                (15.0, -3.0, 1.45),
            ]
            for cx, cz, sc in puff_specs:
                add_puffy_cloud(batcher, copy_off + cx, cz, sc, y_base=1.10, ink_r=0.026,
                                hi_key="cloud_s06_hi", mid_key="cloud_s06_hi", shade_key="cloud_s06_shade",
                                ink_key="ink_soft")
            # Floating comic paint-splat bubbles in the factory sky
            splat_cols = ("pink", "yellow", "cyan", "violet")
            for i in range(10):
                sx = copy_off + det_range(seed_base + 20, i, 0.8, w - 0.8)
                sz = det_range(seed_base + 21, i, -1.5, 4.2)
                sr = det_range(seed_base + 22, i, 0.16, 0.34)
                col = splat_cols[i % len(splat_cols)]
                batcher.add_outlined_plate(ellipse_poly(sx, sz, sr, sr * 0.92, 14),
                                           col, ink_r=0.020, y=0.95, ink_key="ink_soft")


def render_sky_layers():
    sky_arrays = {}
    render_w = SKY_WIDTH_ART + 2 * TILE_BLEED_PX
    ortho_x = render_w / PX_PER_UNIT
    ht = STYLE["halftone"]
    with tempfile.TemporaryDirectory(prefix="l4c-sky-") as tmpdir:
        tile_path = os.path.join(tmpdir, "sky_tile.png")
        for idx, (seg_id, theme) in enumerate(SEGMENTS):
            reset_scene(transparent=False)
            mats = make_materials()
            batcher = MeshBatcher(mats)
            populate_sky_tile(batcher, theme, seed_base=500 + idx * 100)
            batcher.flush()

            cam = setup_camera_and_render(render_w, ART_HEIGHT, ortho_x, transparent=False)
            cam.location.x = SKY_WIDTH_X * 0.5
            bpy.context.scene.render.filepath = tile_path
            print(f"[art_l4c] rendering {seg_id}/sky.png", flush=True)
            bpy.ops.render.render(write_still=True)

            full_f = load_image_array(tile_path)
            core_f = full_f[:, TILE_BLEED_PX:TILE_BLEED_PX + SKY_WIDTH_ART, :].copy()
            core_f = apply_comic_halftone_sky(
                core_f, period=ht["sky_period"], dot_r=ht["sky_dot_r"], strength=ht["sky_strength"]
            )
            core_f[..., 3] = 1.0  # Guarantee fully opaque sky
            out_path = os.path.join(TRACK_OUT_DIR, seg_id, "sky.png")
            save_image_array(out_path, core_f)
            sky_arrays[seg_id] = np.clip(np.round(core_f * 255.0), 0, 255).astype(np.uint8)
    return sky_arrays


# ---------------------------------------------------------------------------
# CONTINUOUS PANORAMA BUILDERS (s05_balloon_sky -> s06_paint_factory)
# ---------------------------------------------------------------------------

def build_far_panorama(batcher, pano_w_x, seg_step_x):
    """Far layer (factor 0.25): bouncy clouds & giant distant balloons -> paint silos & smokestacks."""
    ink_r = STYLE["toon_render"]["ink_far"]
    s05_end = seg_step_x  # 8.0 world units
    x_min = -1.5
    x_max = pano_w_x + 1.5

    # Continuous undulating cartoon cloud/hill horizon line across both segments
    def far_floor_z(x):
        return -3.45 + 0.38 * math.sin(x * 0.65) + 0.18 * math.cos(x * 1.45)

    add_ground_ribbon(batcher, x_min, x_max, far_floor_z, y_base=0.60,
                      mat_fill="violet_dark", mat_hi="violet", ink_r=ink_r, steps=72)

    # --- s05_balloon_sky (far): giant outlined balloons + puffy cloud banks ---
    s05_clouds = [
        (1.4, -2.55, 1.35),
        (4.3, -2.35, 1.55),
        (7.1, -2.60, 1.40),
        (2.6, 2.95, 1.15),
        (6.2, 3.25, 1.25),
    ]
    for cx, cz, sc in s05_clouds:
        add_puffy_cloud(batcher, cx, cz, sc, y_base=0.52, ink_r=ink_r)

    far_balloons = [
        (1.8, 1.15, 1.05, 1.28, "pink", "yellow"),
        (4.6, 2.05, 1.22, 1.48, "cyan", "violet"),
        (7.4, 0.85, 0.98, 1.20, "yellow", "pink"),
        (9.2, 2.25, 0.90, 1.12, "violet", "cyan"),  # straddles seam into s06!
    ]
    for idx, (bx, bz, rx, rz, col, stripe) in enumerate(far_balloons):
        add_cartoon_balloon(batcher, bx, bz, rx, rz, col, stripe,
                            y_base=0.45, ink_r=ink_r, with_basket=True, seed=100 + idx)

    # --- s06_paint_factory (far): distant giant paint silos, storage spheres, smokestacks ---
    silo_specs = [
        (10.2, 1.65, 4.8, "pink"),
        (12.6, 2.05, 5.8, "yellow"),
        (15.2, 1.85, 5.2, "cyan"),
        (17.4, 1.90, 4.9, "violet"),
    ]
    for idx, (sx, sw, sh, pcol) in enumerate(silo_specs):
        base_z = far_floor_z(sx) - 0.45
        add_paint_vat(batcher, sx, base_z, sw, sh, pcol, y_base=0.48, ink_r=ink_r, seed=200 + idx)
        # Tall cartoon smokestack + puffy cloud puff behind alternating silos
        if idx % 2 == 0:
            st_x = sx + sw * 0.55
            st_top = base_z + sh + 2.35
            batcher.add_outlined_plate(
                rect(st_x - 0.34, st_x + 0.34, base_z + 1.0, st_top),
                "steel_dark", ink_r=ink_r, y=0.54,
            )
            batcher.add_outlined_plate(
                rect(st_x - 0.46, st_x + 0.46, st_top - 0.25, st_top + 0.10),
                pcol, ink_r=ink_r * 0.8, y=0.52,
            )
            add_puffy_cloud(batcher, st_x + 0.35, min(3.75, st_top + 0.85), 1.05, y_base=0.50, ink_r=ink_r,
                            hi_key="cloud_s06_hi", mid_key="cloud_s06_hi", shade_key="cloud_s06_shade")

    # Elevated cartoon pipe bridge linking the distant factory silos
    pipe_pts = [
        (s05_end + 1.2, 2.1),
        (11.4, 2.8),
        (14.0, 2.2),
        (16.4, 3.0),
        (pano_w_x + 0.8, 2.3),
    ]
    add_cartoon_pipe(batcher, pipe_pts, 0.20, "steel", "steel_hi", y_base=0.42, ink_r=ink_r)


def build_mid_panorama(batcher, pano_w_x, seg_step_x):
    """Mid layer (factor 0.50): hero giant balloons & puffy clouds -> huge paint vats, pipes & drips."""
    ink_r = STYLE["toon_render"]["ink_mid"]
    s05_end = seg_step_x  # 16.0 world units
    x_min = -1.5
    x_max = pano_w_x + 1.5

    # Continuous lower cartoon ridge (clouds in s05 transitioning into factory floor deck in s06)
    def mid_floor_z(x):
        return -4.15 + 0.28 * math.sin(x * 0.42) + 0.14 * math.cos(x * 0.95)

    add_ground_ribbon(batcher, x_min, x_max, mid_floor_z, y_base=0.42,
                      mat_fill="steel_dark", mat_hi="cyan_dark", ink_r=ink_r, steps=100)

    # --- s05_balloon_sky (mid): hero-scale giant balloons, baskets, ribbons & puffy clouds ---
    s05_mid_clouds = [
        (1.8, -3.45, 1.85),
        (5.6, -3.20, 2.10),
        (9.8, -3.50, 1.95),
        (13.8, -3.30, 1.90),
        (16.6, -3.45, 1.65),  # straddles seam into s06!
        (3.4, 3.45, 1.45),
        (10.8, 3.65, 1.55),
    ]
    for cx, cz, sc in s05_mid_clouds:
        add_puffy_cloud(batcher, cx, cz, sc, y_base=0.34, ink_r=ink_r)

    mid_balloons = [
        (2.4, 0.85, 1.45, 1.75, "pink", "yellow", True),
        (6.4, 1.85, 1.65, 2.00, "yellow", "violet", True),
        (10.2, 0.45, 1.38, 1.68, "cyan", "pink", True),
        (14.0, 1.75, 1.58, 1.92, "violet", "cyan", True),
        (4.5, -1.15, 0.78, 0.92, "cyan", None, False),
        (8.3, 2.65, 0.82, 0.98, "pink", None, False),
        (12.2, -1.05, 0.84, 1.00, "yellow", None, False),
        (16.2, 1.25, 1.22, 1.48, "pink", "cyan", True),  # spans s05->s06 overlap!
    ]
    for idx, (bx, bz, rx, rz, col, stripe, basket) in enumerate(mid_balloons):
        add_cartoon_balloon(batcher, bx, bz, rx, rz, col, stripe,
                            y_base=0.28 - (idx % 2) * 0.03, ink_r=ink_r,
                            with_basket=basket, seed=300 + idx)

    # Festive cartoon pennant streamer draped between balloons in s05
    for seg_i in range(3):
        x0 = 2.4 + seg_i * 3.8
        x1 = x0 + 3.8
        rope = []
        for k in range(13):
            t = k / 12.0
            rx = x0 + t * (x1 - x0)
            rz = -1.65 - math.sin(t * math.pi) * 0.72
            rope.append((rx, rz))
        batcher.add_wire([rope], "ink", radius=0.028, y=0.24)
        flag_cols = ("pink", "yellow", "cyan", "violet")
        for k in range(1, 12, 2):
            fx0, fz0 = rope[k]
            fx1, fz1 = rope[min(12, k + 1)]
            flag = [(fx0, fz0), (fx1, fz1), (0.5 * (fx0 + fx1), 0.5 * (fz0 + fz1) - 0.42)]
            batcher.add_outlined_plate(flag, flag_cols[(seg_i + k) % 4], ink_r=0.024, y=0.22)

    # --- s06_paint_factory (mid): huge paint vats, looping pipes, pouring & dripping colour ---
    vat_specs = [
        (s05_end + 2.8, 2.65, 4.10, "pink"),
        (s05_end + 6.9, 3.05, 4.85, "yellow"),
        (s05_end + 11.2, 2.85, 4.35, "cyan"),
        (s05_end + 15.2, 2.95, 4.65, "violet"),
    ]
    for idx, (vx, vw, vh, pcol) in enumerate(vat_specs):
        base_z = mid_floor_z(vx) - 0.35
        add_paint_vat(batcher, vx, base_z, vw, vh, pcol, y_base=0.26, ink_r=ink_r, seed=400 + idx)

    # Overhead looping cartoon paint pipes feeding pouring paint into each vat!
    main_pipe_pts = [
        (s05_end + 0.6, 3.85),
        (s05_end + 3.4, 3.85),
        (s05_end + 5.0, 2.75),
        (s05_end + 7.2, 2.75),
        (s05_end + 9.2, 3.95),
        (s05_end + 11.8, 3.95),
        (s05_end + 13.6, 2.85),
        (pano_w_x + 0.8, 2.85),
    ]
    add_cartoon_pipe(batcher, main_pipe_pts, 0.30, "steel", "steel_hi", y_base=0.30, ink_r=ink_r)

    # Secondary colourful bent pipe feeding from top
    col_pipe_pts = [
        (s05_end + 1.6, 4.55),
        (s05_end + 6.9, 4.55),
        (s05_end + 6.9, 3.55),
        (s05_end + 11.2, 3.55),
        (s05_end + 11.2, 4.45),
        (s05_end + 16.4, 4.45),
    ]
    add_cartoon_pipe(batcher, col_pipe_pts, 0.22, "violet", "violet_hi", y_base=0.34, ink_r=ink_r)

    # Pouring saturated colour streams from overhead spouts down into the vats!
    pour_specs = [
        (s05_end + 2.8, 3.70, mid_floor_z(s05_end + 2.8) + 3.85, 0.34, "pink"),
        (s05_end + 6.9, 2.62, mid_floor_z(s05_end + 6.9) + 4.60, 0.40, "yellow"),
        (s05_end + 11.2, 3.80, mid_floor_z(s05_end + 11.2) + 4.10, 0.36, "cyan"),
        (s05_end + 15.2, 2.72, mid_floor_z(s05_end + 15.2) + 4.40, 0.38, "violet"),
    ]
    for px, top_z, bot_z, pw, pcol in pour_specs:
        # Chunky spout nozzle on the overhead pipe
        batcher.add_outlined_plate(
            rect(px - pw * 0.95, px + pw * 0.95, top_z - 0.18, top_z + 0.25),
            "steel_dark", ink_r=ink_r * 0.8, y=0.22,
        )
        add_paint_pour(batcher, px, top_z - 0.12, bot_z, pw, pcol, y_base=0.24, ink_r=ink_r * 0.82)


def build_near_panorama(batcher, pano_w_x, seg_step_x):
    """Near layer (factor 0.75): bold foreground clouds/balloons -> dripping paint pipes & splashes."""
    ink_r = STYLE["toon_render"]["ink_near"]
    s05_end = seg_step_x  # 24.0 world units
    x_min = -1.5
    x_max = pano_w_x + 1.5

    # Low foreground bouncy base ridge (stays below bullet lane z < -3.8)
    def near_floor_z(x):
        return -4.70 + 0.26 * math.sin(x * 0.36) + 0.14 * math.cos(x * 0.78)

    add_ground_ribbon(batcher, x_min, x_max, near_floor_z, y_base=0.22,
                      mat_fill="vat_dark", mat_hi="violet", ink_r=ink_r, steps=140)

    # --- s05_balloon_sky (near): foreground puffy cloud crests, framing top puffs & balloons ---
    for i in range(9):
        cx = 1.6 + i * 2.85
        sc = det_range(601, i, 1.35, 1.85)
        add_puffy_cloud(batcher, cx, near_floor_z(cx) + 0.35, sc, y_base=0.16, ink_r=ink_r)
        # Upper framing cartoon cloud puffs (stay strictly below z = 5.35 so row 0 is transparent!)
        if i % 2 == 0:
            add_puffy_cloud(batcher, cx + 1.0, 4.18, sc * 0.78, y_base=0.16, ink_r=ink_r)

    # Foreground mini party balloons floating near bottom & top edges (keeping center lane clear)
    near_balloons = [
        (3.8, -2.85, 0.92, 1.12, "pink", "yellow"),
        (9.6, 3.15, 0.88, 1.05, "cyan", "pink"),
        (15.2, -2.75, 0.96, 1.16, "yellow", "violet"),
        (20.4, 3.05, 0.90, 1.08, "violet", "cyan"),
        (24.6, -2.95, 0.85, 1.02, "pink", "cyan"),  # spans s05->s06 seam!
    ]
    for idx, (bx, bz, rx, rz, col, stripe) in enumerate(near_balloons):
        add_cartoon_balloon(batcher, bx, bz, rx, rz, col, stripe,
                            y_base=0.12, ink_r=ink_r, with_basket=False, seed=650 + idx)

    # --- s06_paint_factory (near): foreground overhead dripping pipes, valve wheels, splash mounds ---
    # Heavy overhanging cartoon pipe running along top margin (z ~ 4.45, safely below z = 5.45)
    top_pipe = [
        (s05_end + 0.5, 4.42),
        (s05_end + 6.5, 4.42),
        (s05_end + 8.5, 4.12),
        (s05_end + 15.0, 4.12),
        (s05_end + 17.5, 4.45),
        (pano_w_x + 1.0, 4.45),
    ]
    add_cartoon_pipe(batcher, top_pipe, 0.36, "steel_dark", "steel_hi", y_base=0.15, ink_r=ink_r)

    # Big bulbous cartoon paint drips hanging from the top foreground pipe!
    drip_colors = ("pink", "yellow", "cyan", "violet")
    for i in range(11):
        dx = s05_end + 1.8 + i * 2.15
        pcol = drip_colors[i % 4]
        hi_col = pcol + "_hi"
        top_z = 4.10 if (6.5 <= (dx - s05_end) <= 16.5) else 4.35
        dlen = det_range(701, i, 0.85, 1.65)
        dw = det_range(702, i, 0.18, 0.28)
        # Ink + fill drip stem & hanging glob
        batcher.add_plate(rect(dx - dw * 0.72, dx + dw * 0.72, top_z - dlen, top_z), "ink", y=0.14)
        batcher.add_plate(ellipse_poly(dx, top_z - dlen, dw * 1.15 + ink_r, dw * 1.25 + ink_r, 14), "ink", y=0.14)
        batcher.add_plate(rect(dx - dw * 0.52, dx + dw * 0.52, top_z - dlen, top_z), pcol, y=0.11)
        batcher.add_plate(ellipse_poly(dx, top_z - dlen, dw * 0.95, dw * 1.05, 14), pcol, y=0.11)
        batcher.add_plate(ellipse_poly(dx - dw * 0.25, top_z - dlen + dw * 0.15, dw * 0.30, dw * 0.42, 10),
                          hi_col, y=0.09)
        # Detached falling cartoon paint droplet below alternating drips
        if i % 2 == 0:
            drop_z = top_z - dlen - 0.55
            batcher.add_outlined_plate(ellipse_poly(dx, drop_z, dw * 0.58, dw * 0.82, 12),
                                       pcol, ink_r=ink_r * 0.7, y=0.10)

    # Foreground bottom paint splash pools & chunky cartoon valve wheels along factory floor
    for i in range(9):
        px = s05_end + 1.6 + i * 2.75
        pcol = drip_colors[i % 4]
        hi_col = pcol + "_hi"
        fz = near_floor_z(px)
        # Cartoon paint puddle crest
        batcher.add_outlined_plate(ellipse_poly(px, fz + 0.18, 1.35, 0.52, 18),
                                   pcol, ink_r=ink_r * 0.85, y=0.14)
        batcher.add_plate(ellipse_poly(px - 0.32, fz + 0.28, 0.52, 0.16, 12),
                          hi_col, y=0.12)
        # Chunky valve wheel every 3rd station
        if i % 3 == 1:
            vx = px + 1.25
            vz = fz + 0.85
            ring = arc_points(vx, vz, 0.58, 0.58, 0.0, math.tau, 20)
            batcher.add_wire([ring], "ink", radius=0.14, y=0.14)
            batcher.add_wire([ring], "yellow", radius=0.08, y=0.11)
            for sp in range(4):
                ang = sp * math.pi * 0.25
                p0 = (vx - math.cos(ang) * 0.55, vz - math.sin(ang) * 0.55)
                p1 = (vx + math.cos(ang) * 0.55, vz + math.sin(ang) * 0.55)
                batcher.add_wire([[p0, p1]], "ink", radius=0.055, y=0.12)


STRIP_POPULATORS = {
    "far": build_far_panorama,
    "mid": build_mid_panorama,
    "near": build_near_panorama,
}


def render_strip_layer(layer_name):
    spec = LAYER_SPECS[layer_name]
    factor = spec["factor"]
    tile_count = spec["tiles"]
    step_art, chunk_w, pano_w_art = strip_geometry(factor)
    pano_w_x = pano_w_art / PX_PER_UNIT
    seg_step_x = step_art / PX_PER_UNIT

    assert pano_w_art % tile_count == 0, f"{layer_name} pano_w {pano_w_art} not divisible by {tile_count}"
    tile_core_w = pano_w_art // tile_count
    tile_render_w = tile_core_w + 2 * TILE_BLEED_PX
    tile_core_x = tile_core_w / PX_PER_UNIT
    tile_render_x = tile_render_w / PX_PER_UNIT

    reset_scene(transparent=True)
    mats = make_materials()
    batcher = MeshBatcher(mats)
    STRIP_POPULATORS[layer_name](batcher, pano_w_x, seg_step_x)
    batcher.flush()

    cam = setup_camera_and_render(tile_render_w, ART_HEIGHT, tile_render_x, transparent=True)
    pano_f = np.zeros((ART_HEIGHT, pano_w_art, 4), dtype=np.float32)

    with tempfile.TemporaryDirectory(prefix=f"l4c-{layer_name}-") as tmpdir:
        tile_path = os.path.join(tmpdir, "tile.png")
        bpy.context.scene.render.filepath = tile_path
        for t in range(tile_count):
            cx = (t + 0.5) * tile_core_x
            cam.location.x = cx
            print(f"[art_l4c] rendering {layer_name} tile {t + 1}/{tile_count} (cx={cx:.2f})", flush=True)
            bpy.ops.render.render(write_still=True)
            tile_f = load_image_array(tile_path)
            core_f = tile_f[:, TILE_BLEED_PX:TILE_BLEED_PX + tile_core_w, :]
            x0 = t * tile_core_w
            pano_f[:, x0:x0 + tile_core_w, :] = core_f

    # Apply subtle comic halftone dots across the continuous panorama BEFORE slicing
    ht = STYLE["halftone"]
    pano_f = apply_comic_halftone_strip(
        pano_f, period=ht["strip_period"], dot_r=ht["strip_dot_r"], strength=ht["strip_strength"]
    )
    pano_u8 = np.clip(np.round(pano_f * 255.0), 0, 255).astype(np.uint8)
    # Guarantee top row (row -1 in Blender bottom-up array -> row 0 in PNG) is transparent
    pano_u8[-1, :, 3] = 0

    chunks = {}
    for i, (seg_id, _theme) in enumerate(SEGMENTS):
        start_px = i * step_art
        chunk_u8 = pano_u8[:, start_px:start_px + chunk_w, :]
        chunks[seg_id] = chunk_u8
        out_path = os.path.join(TRACK_OUT_DIR, seg_id, f"{layer_name}.png")
        save_image_array(out_path, chunk_u8.astype(np.float32) / 255.0)
        print(f"[art_l4c] wrote {out_path} ({chunk_w}x{ART_HEIGHT})", flush=True)
    return chunks


# ---------------------------------------------------------------------------
# CONTACT SHEET (all 4 layers + composite preview for s05 and s06)
# ---------------------------------------------------------------------------

def build_contact_sheet(all_layers):
    sh = STYLE["sheet"]
    width, height = sh["width"], sh["height"]
    canvas = np.zeros((height, width, 4), dtype=np.float32)

    # Deep comic navy backdrop with subtle halftone grid so transparent layers read clearly
    top_col = np.array((0.10, 0.08, 0.20), dtype=np.float32)
    bot_col = np.array((0.05, 0.04, 0.12), dtype=np.float32)
    t = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    canvas[..., :3] = bot_col * (1.0 - t) + top_col * t
    canvas[..., 3] = 1.0

    for yy in range(0, height, 36):
        canvas[yy:yy + 1, :, :3] += np.array((0.03, 0.03, 0.06), dtype=np.float32)
    for xx in range(0, width, 48):
        canvas[:, xx:xx + 1, :3] += np.array((0.02, 0.02, 0.05), dtype=np.float32)

    margin = sh["margin"]
    gap_x = sh["gap_x"]
    gap_y = sh["gap_y"]
    cols = 5  # sky, far, mid, near, composite
    rows = len(SEGMENTS)  # s05 top, s06 bottom
    cell_w = (width - 2 * margin - (cols - 1) * gap_x) // cols
    cell_h = (height - 2 * margin - (rows - 1) * gap_y) // rows

    seg_accents = {
        "s05_balloon_sky": (0.95, 0.30, 0.65, 1.0),
        "s06_paint_factory": (0.98, 0.80, 0.18, 1.0),
    }

    for r_idx, (seg_id, _theme) in enumerate(SEGMENTS):
        ypos = height - margin - (r_idx + 1) * cell_h - r_idx * gap_y
        accent = seg_accents[seg_id]

        comp_cell = np.zeros((cell_h, cell_w, 4), dtype=np.float32)
        comp_cell[..., 3] = 1.0

        for c_idx, layer_name in enumerate(LAYERS):
            xpos = margin + c_idx * (cell_w + gap_x)
            draw_rect(canvas, xpos - 4, ypos - 4, xpos + cell_w + 4, ypos + cell_h + 4, (0.04, 0.03, 0.09, 0.95))
            draw_rect(canvas, xpos - 3, ypos + cell_h + 1, xpos + cell_w + 3, ypos + cell_h + 4, accent)
            draw_rect(canvas, xpos - 3, ypos - 4, xpos + cell_w + 3, ypos - 1, accent)

            arr_f = all_layers[layer_name][seg_id].astype(np.float32) / 255.0
            thumb = resize_nearest(arr_f, cell_w, cell_h)
            composite(canvas, thumb, xpos, ypos)
            composite(comp_cell, thumb, 0, 0)

        # Column 5: stacked parallax composite preview
        xpos = margin + 4 * (cell_w + gap_x)
        draw_rect(canvas, xpos - 4, ypos - 4, xpos + cell_w + 4, ypos + cell_h + 4, (0.04, 0.03, 0.09, 0.95))
        draw_rect(canvas, xpos - 3, ypos + cell_h + 1, xpos + cell_w + 3, ypos + cell_h + 4, (0.25, 0.88, 0.98, 1.0))
        draw_rect(canvas, xpos - 3, ypos - 4, xpos + cell_w + 3, ypos - 1, (0.25, 0.88, 0.98, 1.0))
        composite(canvas, comp_cell, xpos, ypos)

    sheet_path = os.path.join(BUILD_OUT_DIR, "contact_sheet.png")
    save_image_array(sheet_path, canvas)
    print(f"[art_l4c] wrote {sheet_path} ({width}x{height})", flush=True)


def build_all():
    t0 = time.time()
    all_layers = {}
    all_layers["sky"] = render_sky_layers()
    for layer_name in ("far", "mid", "near"):
        all_layers[layer_name] = render_strip_layer(layer_name)
    build_contact_sheet(all_layers)
    elapsed = time.time() - t0
    print(f"[art_l4c] complete in {elapsed:.1f}s", flush=True)


BUILDERS = {
    "sky": render_sky_layers,
    "far": lambda: render_strip_layer("far"),
    "mid": lambda: render_strip_layer("mid"),
    "near": lambda: render_strip_layer("near"),
    "all": build_all,
}


def main():
    os.makedirs(TRACK_OUT_DIR, exist_ok=True)
    os.makedirs(BUILD_OUT_DIR, exist_ok=True)
    BUILDERS["all"]()


if __name__ == "__main__":
    main()
