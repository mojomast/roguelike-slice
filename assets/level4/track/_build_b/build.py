"""Procedural Level 4 (CEL SHOCK) track parallax builder for segments 3-4 (ART-L4B).

Renders full-length horizontal parallax layers matching the level track contract:
  - sky  (factor 0.10, LOOP):  1920x1080 opaque seamless tile per segment
  - far  (factor 0.25, STRIP): 960x1080 transparent RGBA, 192px overlap
  - mid  (factor 0.50, STRIP): 1728x1080 transparent RGBA, 192px overlap
  - near (factor 0.75, STRIP): 2496x1080 transparent RGBA, 192px overlap
  - contact_sheet.png:         1920x1080 overview of all layers + composites

Segments:
  s03_comic_city  - comic-book skyline, speech-bubble clouds, halftone shading
  s04_candy_chasm - candy chasm, lollipop trees, jelly cliffs and syrup falls

All shapes are procedural Blender geometry: flat emission plates and inked curve
lines rendered through an orthographic side camera. numpy is used only for
deterministic slicing, lane-value control and contact-sheet compositing.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level4/track/_build_b/build.py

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
from mathutils import Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
TRACK_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, ".."))
SHARED_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "..", "..", "level1", "_shared"))
if SHARED_DIR not in sys.path:
    sys.path.insert(0, SHARED_DIR)
import neon_style  # noqa: E402

ENV_OUT = os.environ.get("LEVEL4_OUT")
TRACK_OUT_DIR = os.path.abspath(ENV_OUT) if ENV_OUT else TRACK_DIR
BUILD_OUT_DIR = os.path.join(TRACK_OUT_DIR, "_build_b") if ENV_OUT else SCRIPT_DIR

# ---------------------------------------------------------------------------
# Data-driven track geometry and render constants
# ---------------------------------------------------------------------------
ART_SCALE = 1.5
SEG_WIDTH_LOGICAL = 2048
OVERLAP_LOGICAL = 64
SCREEN_WIDTH_LOGICAL = 1280
ART_HEIGHT = 1080
PX_PER_UNIT = 96.0
WORLD_HEIGHT = ART_HEIGHT / PX_PER_UNIT  # 11.25
HALF_H = WORLD_HEIGHT * 0.5  # 5.625

OVERLAP_ART = int(round(ART_SCALE * OVERLAP_LOGICAL))  # 96 px/side; 192 px shared
SKY_WIDTH_ART = int(round(ART_SCALE * SCREEN_WIDTH_LOGICAL))  # 1920
SKY_WIDTH_WU = SKY_WIDTH_ART / PX_PER_UNIT  # 20.0
SEAM_BLEND_PX = 20

LANE_Y_TOP = 180
LANE_Y_BOT = 900
LANE_VAL_CAP = 0.68
NEAR_LANE_VAL_CAP = 0.72

SEGMENTS = (
    ("s03_comic_city", "comic_city"),
    ("s04_candy_chasm", "candy_chasm"),
)

LAYER_SPECS = {
    "far": {"factor": 0.25},
    "mid": {"factor": 0.50},
    "near": {"factor": 0.75},
}

STYLE = copy.deepcopy(neon_style.STYLE)
STYLE.update({
    "render": dict(neon_style.STYLE["render"], use_glare=False, samples=2),
    "shading": dict(neon_style.STYLE["shading"], view_transform="Standard", look="Medium High Contrast", exposure=0.18),
    "toon_palette": {
        "ink": (0.004, 0.003, 0.012, 1.0),
        "ink_soft": (0.020, 0.012, 0.045, 1.0),
        "deep_violet": (0.055, 0.018, 0.155, 1.0),
        "violet": (0.33, 0.055, 0.82, 1.0),
        "violet_dark": (0.12, 0.025, 0.34, 1.0),
        "hot_pink": (0.92, 0.025, 0.45, 1.0),
        "pink_shadow": (0.55, 0.018, 0.28, 1.0),
        "bubblegum": (1.00, 0.20, 0.64, 1.0),
        "cyan": (0.00, 0.68, 0.96, 1.0),
        "cyan_dark": (0.015, 0.25, 0.48, 1.0),
        "sky_blue": (0.08, 0.42, 0.82, 1.0),
        "sunny_yellow": (1.00, 0.70, 0.025, 1.0),
        "yellow_shadow": (0.68, 0.32, 0.012, 1.0),
        "cream": (0.96, 0.88, 0.68, 1.0),
        "white": (0.92, 0.97, 1.00, 1.0),
        "mint": (0.08, 0.88, 0.54, 1.0),
        "lime": (0.48, 0.92, 0.05, 1.0),
        "orange": (1.00, 0.25, 0.025, 1.0),
        "red_candy": (0.88, 0.025, 0.10, 1.0),
        "chocolate": (0.20, 0.055, 0.035, 1.0),
        "syrup": (0.72, 0.10, 0.22, 1.0),
        "syrup_hi": (1.00, 0.48, 0.52, 1.0),
    },
    "sky_biomes": {
        "s03_comic_city": {
            "bottom": (0.07, 0.11, 0.30, 1.0),
            "horizon": (0.025, 0.27, 0.45, 1.0),
            "mid": (0.055, 0.035, 0.27, 1.0),
            "top": (0.035, 0.018, 0.19, 1.0),
        },
        "s04_candy_chasm": {
            "bottom": (0.12, 0.07, 0.30, 1.0),
            "horizon": (0.09, 0.22, 0.42, 1.0),
            "mid": (0.07, 0.03, 0.26, 1.0),
            "top": (0.045, 0.018, 0.20, 1.0),
        },
    },
    "toon_render": {
        "samples": 2,
        "fill_y": 0.34,
        "mid_y": 0.20,
        "sub_y": 0.08,
        "ink_y": 0.44,
        "front_y": -0.12,
        "fg_y": -0.24,
    },
    "sheet": {
        "width": 1920,
        "height": 1080,
        "margin": 24,
        "gap_x": 18,
        "gap_y": 12,
    },
})


def tpal(name):
    return STYLE["toon_palette"][name]


def det_hash(n, seed=31):
    v = math.sin(n * 12.9898 + seed * 78.233) * 43758.5453
    return v - math.floor(v)


def smoothstep(edge0, edge1, x):
    if edge1 == edge0:
        return 1.0 if x >= edge1 else 0.0
    t = max(0.0, min(1.0, (x - edge0) / (edge1 - edge0)))
    return t * t * (3.0 - 2.0 * t)


def closed(poly):
    return list(poly) + [poly[0]]


def rect(x0, x1, z0, z1):
    return [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]


def ellipse_pts(cx, cz, rx, rz, count=24, start=0.0, end=math.tau):
    return [
        (
            cx + math.cos(start + (end - start) * i / max(1, count - 1)) * rx,
            cz + math.sin(start + (end - start) * i / max(1, count - 1)) * rz,
        )
        for i in range(count)
    ]


def scaled_poly(poly, scale, center=None):
    if center is None:
        cx = sum(p[0] for p in poly) / len(poly)
        cz = sum(p[1] for p in poly) / len(poly)
    else:
        cx, cz = center
    return [(cx + (x - cx) * scale, cz + (z - cz) * scale) for x, z in poly]


def starburst_poly(cx, cz, r0, r1, points=12, rotation=0.0):
    out = []
    for i in range(points * 2):
        ang = rotation + math.tau * i / (points * 2)
        rr = r1 if i % 2 == 0 else r0
        out.append((cx + math.cos(ang) * rr, cz + math.sin(ang) * rr))
    return out


def strip_geometry(factor):
    step_art = int(round(ART_SCALE * factor * SEG_WIDTH_LOGICAL))
    chunk_w = step_art + 2 * OVERLAP_ART
    pano_w = (len(SEGMENTS) - 1) * step_art + chunk_w
    return step_art, chunk_w, pano_w


# ---------------------------------------------------------------------------
# Blender scene, materials, batching, and image I/O
# ---------------------------------------------------------------------------
def reset_scene():
    scene = bpy.context.scene
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for datablocks in (bpy.data.meshes, bpy.data.curves, bpy.data.cameras, bpy.data.materials):
        for block in list(datablocks):
            datablocks.remove(block)
    scene.camera = None
    if scene.world:
        scene.world.color = (0.0, 0.0, 0.0)
    return scene


def emission_material(name, rgba_color, strength=1.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    emit = nodes.new("ShaderNodeEmission")
    emit.inputs["Color"].default_value = rgba_color
    emit.inputs["Strength"].default_value = strength
    mat.node_tree.links.new(emit.outputs["Emission"], out.inputs["Surface"])
    return mat


def sky_gradient_material(name, stops):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    emit = nodes.new("ShaderNodeEmission")
    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.interpolation = "LINEAR"
    elems = ramp.color_ramp.elements
    elems[0].position = 0.0
    elems[0].color = stops["bottom"]
    elems[1].position = 1.0
    elems[1].color = stops["top"]
    e_hor = elems.new(0.36)
    e_hor.color = stops["horizon"]
    e_mid = elems.new(0.68)
    e_mid.color = stops["mid"]
    geom = nodes.new("ShaderNodeNewGeometry")
    sep = nodes.new("ShaderNodeSeparateXYZ")
    map_r = nodes.new("ShaderNodeMapRange")
    map_r.inputs["From Min"].default_value = -HALF_H
    map_r.inputs["From Max"].default_value = HALF_H
    map_r.inputs["To Min"].default_value = 0.0
    map_r.inputs["To Max"].default_value = 1.0
    links.new(geom.outputs["Position"], sep.inputs["Vector"])
    links.new(sep.outputs["Z"], map_r.inputs["Value"])
    links.new(map_r.outputs["Result"], ramp.inputs["Fac"])
    links.new(ramp.outputs["Color"], emit.inputs["Color"])
    links.new(emit.outputs["Emission"], out.inputs["Surface"])
    return mat


def make_materials(intensity_scale=1.0):
    s = intensity_scale
    return {
        "ink": emission_material("ink", tpal("ink"), 0.85),
        "ink_soft": emission_material("ink_soft", tpal("ink_soft"), 0.90),
        "deep_violet": emission_material("deep_violet", tpal("deep_violet"), 0.92 * s),
        "violet": emission_material("violet", tpal("violet"), 0.98 * s),
        "violet_dark": emission_material("violet_dark", tpal("violet_dark"), 0.92 * s),
        "hot_pink": emission_material("hot_pink", tpal("hot_pink"), 1.04 * s),
        "pink_shadow": emission_material("pink_shadow", tpal("pink_shadow"), 0.95 * s),
        "bubblegum": emission_material("bubblegum", tpal("bubblegum"), 1.00 * s),
        "cyan": emission_material("cyan", tpal("cyan"), 1.02 * s),
        "cyan_dark": emission_material("cyan_dark", tpal("cyan_dark"), 0.95 * s),
        "sky_blue": emission_material("sky_blue", tpal("sky_blue"), 0.95 * s),
        "sunny_yellow": emission_material("sunny_yellow", tpal("sunny_yellow"), 1.02 * s),
        "yellow_shadow": emission_material("yellow_shadow", tpal("yellow_shadow"), 0.95 * s),
        "cream": emission_material("cream", tpal("cream"), 0.98 * s),
        "white": emission_material("white", tpal("white"), 0.98 * s),
        "mint": emission_material("mint", tpal("mint"), 1.00 * s),
        "lime": emission_material("lime", tpal("lime"), 0.98 * s),
        "orange": emission_material("orange", tpal("orange"), 1.02 * s),
        "red_candy": emission_material("red_candy", tpal("red_candy"), 1.00 * s),
        "chocolate": emission_material("chocolate", tpal("chocolate"), 0.95 * s),
        "syrup": emission_material("syrup", tpal("syrup"), 1.00 * s),
        "syrup_hi": emission_material("syrup_hi", tpal("syrup_hi"), 1.02 * s),
    }


class MeshBatcher:
    """Batches 2D plates and beveled polylines into minimal Blender objects."""

    def __init__(self, mats):
        self.mats = mats
        self.plates = {}
        self.wires = {}

    def add_plate(self, outline, mat_key, y=None):
        if len(outline) < 3:
            return
        yy = STYLE["toon_render"]["fill_y"] if y is None else y
        key = (mat_key, round(yy, 3))
        verts, faces = self.plates.setdefault(key, ([], []))
        base = len(verts)
        for x, z in outline:
            verts.append((float(x), float(yy), float(z)))
        faces.append(tuple(range(base, base + len(outline))))

    def add_ribbon(self, top_pts, bot_pts, mat_key, y=None):
        if len(top_pts) < 2 or len(top_pts) != len(bot_pts):
            return
        yy = STYLE["toon_render"]["fill_y"] if y is None else y
        key = (mat_key, round(yy, 3))
        verts, faces = self.plates.setdefault(key, ([], []))
        for i in range(len(top_pts) - 1):
            base = len(verts)
            x0, z0 = top_pts[i]
            x1, z1 = top_pts[i + 1]
            xb1, zb1 = bot_pts[i + 1]
            xb0, zb0 = bot_pts[i]
            verts.extend(((x0, yy, z0), (x1, yy, z1), (xb1, yy, zb1), (xb0, yy, zb0)))
            faces.append((base, base + 1, base + 2, base + 3))

    def add_wire(self, polylines, mat_key, radius=0.04, y=None):
        yy = STYLE["toon_render"]["ink_y"] if y is None else y
        key = (mat_key, round(radius, 4), round(yy, 3))
        bucket = self.wires.setdefault(key, [])
        for poly in polylines:
            if len(poly) >= 2:
                bucket.append(poly)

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
            for poly in polylines:
                spline = curve.splines.new("POLY")
                spline.points.add(len(poly) - 1)
                for pt, (x, z) in zip(spline.points, poly):
                    pt.co = (float(x), float(yy), float(z), 1.0)
            curve.materials.append(self.mats[mat_key])
            obj = bpy.data.objects.new(f"wire_{mat_key}_{idx}", curve)
            bpy.context.collection.objects.link(obj)


def setup_camera_and_render(render_w, render_h, ortho_width, transparent=True):
    scene = bpy.context.scene
    cam_data = bpy.data.cameras.new("cel_ortho_cam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = ortho_width
    cam_data.clip_start = 0.01
    cam_data.clip_end = 100.0
    cam = bpy.data.objects.new("cel_ortho_cam", cam_data)
    bpy.context.collection.objects.link(cam)
    cam.location = (0.0, -STYLE["camera"]["distance"], 0.0)
    direction = Vector((0.0, 0.0, 0.0)) - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam

    scene.render.engine = STYLE["render"]["engine"]
    scene.eevee.taa_render_samples = STYLE["toon_render"]["samples"]
    scene.render.resolution_x = render_w
    scene.render.resolution_y = render_h
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    scene.render.film_transparent = transparent
    scene.use_nodes = False
    try:
        scene.view_settings.view_transform = STYLE["shading"]["view_transform"]
        scene.view_settings.look = STYLE["shading"]["look"]
        scene.view_settings.exposure = STYLE["shading"]["exposure"]
    except (TypeError, ValueError):
        pass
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
    img = bpy.data.images.new(os.path.basename(path), width=arr_f.shape[1], height=arr_f.shape[0], alpha=True)
    img.pixels.foreach_set(arr_f.reshape(-1))
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


def cap_bullet_lane_value(arr, max_val=LANE_VAL_CAP):
    h = arr.shape[0]
    r0 = h - LANE_Y_BOT
    r1 = h - LANE_Y_TOP
    lane = arr[r0:r1, :, :3]
    mx = np.max(lane, axis=2, keepdims=True)
    scale = np.where(mx > max_val, max_val / np.maximum(mx, 1e-6), 1.0)
    arr[r0:r1, :, :3] = lane * scale
    return arr


def finalize_seamless_opaque(arr):
    out = arr.copy()
    blend = SEAM_BLEND_PX
    if blend > 1 and out.shape[1] > blend * 2:
        edge_avg = 0.5 * (out[:, 0, :3] + out[:, -1, :3])
        fade = (0.5 * (1.0 + np.cos(np.linspace(0.0, math.pi, blend, dtype=np.float32))))[None, :, None]
        out[:, :blend, :3] = out[:, :blend, :3] * (1.0 - fade) + edge_avg[:, None, :] * fade
        out[:, -blend:, :3] = out[:, -blend:, :3] * (1.0 - fade[:, ::-1, :]) + edge_avg[:, None, :] * fade[:, ::-1, :]
    out[:, -1, :3] = out[:, 0, :3]
    out[..., 3] = 1.0
    return np.clip(out, 0.0, 1.0)


# ---------------------------------------------------------------------------
# Toon drawing helpers
# ---------------------------------------------------------------------------
def inked_plate(b, poly, fill_key, y=0.0, ink_scale=1.075):
    b.add_plate(scaled_poly(poly, ink_scale), "ink", y + 0.12)
    b.add_plate(poly, fill_key, y)


def inked_wire(b, pts, color_key, radius=0.035, y=0.0, ink_mult=2.15):
    b.add_wire([pts], "ink", radius * ink_mult, y + 0.10)
    b.add_wire([pts], color_key, radius, y)


def add_halftone_rect(b, x0, x1, z0, z1, spacing, radius, mat_key, y, seed=0, slope=0.0):
    cols = max(1, int((x1 - x0) / spacing))
    rows = max(1, int((z1 - z0) / spacing))
    for iy in range(rows + 1):
        for ix in range(cols + 1):
            xx = x0 + ix * spacing + (iy % 2) * spacing * 0.5
            if xx > x1:
                continue
            zz = z0 + iy * spacing + slope * (xx - x0)
            if zz < z0 or zz > z1:
                continue
            rr = radius * (0.72 + 0.38 * det_hash(ix + iy * 19, seed))
            b.add_plate(ellipse_pts(xx, zz, rr, rr, 8), mat_key, y)


def add_speech_cloud(b, cx, cz, rx, rz, seed=0, fill="white", tail=True, y=0.0):
    pts = []
    count = 30
    for i in range(count):
        a = math.tau * i / count
        bump = 1.0 + 0.12 * math.sin(a * 5.0 + seed) + 0.07 * math.cos(a * 3.0 - seed * 0.4)
        pts.append((cx + math.cos(a) * rx * bump, cz + math.sin(a) * rz * bump))
    inked_plate(b, pts, fill, y, 1.085)
    if tail:
        dir_sign = -1.0 if det_hash(seed, 91) < 0.5 else 1.0
        tail_poly = [
            (cx + dir_sign * rx * 0.18, cz - rz * 0.68),
            (cx + dir_sign * rx * 0.58, cz - rz * 0.50),
            (cx + dir_sign * rx * 0.88, cz - rz * 1.28),
        ]
        inked_plate(b, tail_poly, fill, y + 0.01, 1.14)
    shine = ellipse_pts(cx - rx * 0.28, cz + rz * 0.24, rx * 0.28, rz * 0.16, 14)
    b.add_plate(shine, "cyan" if fill == "white" else "white", y - 0.035)


def add_starburst(b, cx, cz, radius, fill, seed=0, y=0.0):
    star = starburst_poly(cx, cz, radius * 0.46, radius, 11, rotation=det_hash(seed, 17) * math.tau)
    inked_plate(b, star, fill, y, 1.10)
    inner = starburst_poly(cx, cz, radius * 0.20, radius * 0.48, 9, rotation=0.2)
    b.add_plate(inner, "white", y - 0.04)


def add_building(b, x, base_z, width, height, fill, seed=0, detail=1.0, y=0.0):
    z1 = base_z + height
    body = rect(x - width * 0.5, x + width * 0.5, base_z, z1)
    inked_plate(b, body, fill, y, 1.055)

    # Cel-shaded side plane and a darker inset strip.
    shade_w = width * (0.22 + 0.08 * det_hash(seed, 101))
    shade = rect(x + width * 0.5 - shade_w, x + width * 0.5, base_z + 0.03, z1 - 0.03)
    b.add_plate(shade, "violet_dark" if fill in ("cyan", "sky_blue") else "pink_shadow", y - 0.025)

    # Roof cap, antenna or water-tank silhouette.
    cap_h = 0.12 + 0.06 * det_hash(seed, 103)
    cap = rect(x - width * 0.55, x + width * 0.55, z1, z1 + cap_h)
    inked_plate(b, cap, "deep_violet", y + 0.005, 1.06)
    if detail > 0.7 and det_hash(seed, 107) > 0.42:
        ax = x + (det_hash(seed, 109) - 0.5) * width * 0.45
        inked_wire(b, [(ax, z1 + cap_h), (ax, z1 + cap_h + 0.65)], "ink_soft", 0.018 * detail, y - 0.02)
        b.add_plate(ellipse_pts(ax, z1 + cap_h + 0.68, 0.07, 0.07, 10), "sunny_yellow", y - 0.04)

    # Window grid: alternating cyan/yellow comic windows with ink mullions.
    cols = max(2, int(width / (0.34 / detail)))
    rows = max(2, int(height / (0.48 / detail)))
    ww = width * 0.12
    wh = 0.11 * detail
    for row in range(rows):
        zz = base_z + height * (row + 1.0) / (rows + 1.0)
        for col in range(cols):
            if det_hash(seed + row * 13 + col * 7, 113) < 0.22:
                continue
            xx = x - width * 0.34 + width * 0.68 * (col / max(1, cols - 1))
            win = rect(xx - ww * 0.5, xx + ww * 0.5, zz - wh * 0.5, zz + wh * 0.5)
            wfill = "sunny_yellow" if (row + col + seed) % 3 else "cyan"
            b.add_plate(win, wfill, y - 0.045)

    if detail > 0.75:
        add_halftone_rect(
            b,
            x - width * 0.43,
            x + width * 0.16,
            base_z + height * 0.12,
            base_z + height * 0.52,
            0.19 / detail,
            0.026 * detail,
            "ink_soft",
            y - 0.055,
            seed + 211,
        )


def add_lollipop(b, x, base_z, height, radius, fill, seed=0, y=0.0):
    top_z = base_z + height
    # Candy-cane stem.
    b.add_wire([[(x, base_z), (x + 0.08 * math.sin(seed), top_z)]], "ink", radius * 0.20, y + 0.08)
    b.add_wire([[(x, base_z), (x + 0.08 * math.sin(seed), top_z)]], "cream", radius * 0.105, y)
    for k in range(max(2, int(height / 0.55))):
        zz = base_z + (k + 0.5) * height / max(2, int(height / 0.55))
        band = [(x - radius * 0.10, zz - 0.10), (x + radius * 0.10, zz + 0.10)]
        b.add_wire([band], "red_candy" if k % 2 == 0 else "cyan", radius * 0.045, y - 0.03)

    cx = x + 0.08 * math.sin(seed)
    disc = ellipse_pts(cx, top_z + radius * 0.85, radius, radius, 28)
    inked_plate(b, disc, fill, y - 0.02, 1.10)
    # Spiral icing line, deterministic and clipped visually by staying inside the disc.
    spiral = []
    for i in range(34):
        t = i / 33.0
        a = math.tau * (1.55 * t) + seed * 0.17
        rr = radius * 0.78 * t
        spiral.append((cx + math.cos(a) * rr, top_z + radius * 0.85 + math.sin(a) * rr))
    b.add_wire([spiral], "ink", radius * 0.095, y + 0.02)
    b.add_wire([spiral], "white" if fill != "white" else "sunny_yellow", radius * 0.040, y - 0.055)


def add_syrup_fall(b, x, top_z, bottom_z, width, seed=0, y=0.0):
    steps = 13
    left, right = [], []
    for i in range(steps):
        t = i / (steps - 1.0)
        zz = top_z + (bottom_z - top_z) * t
        wobble = 0.08 * math.sin(t * math.tau * 2.0 + seed)
        left.append((x - width * 0.5 + wobble, zz))
        right.append((x + width * 0.5 + wobble * 0.6, zz))
    fill_poly = left + list(reversed(right))
    outline_poly = [
        (lx - 0.10, z + (0.08 if idx == 0 else -0.04 if idx == steps - 1 else 0.0))
        for idx, (lx, z) in enumerate(left)
    ] + [
        (rx + 0.10, z + (0.08 if idx == 0 else -0.04 if idx == steps - 1 else 0.0))
        for idx, (rx, z) in reversed(list(enumerate(right)))
    ]
    b.add_plate(outline_poly, "ink", y + 0.10)
    b.add_plate(fill_poly, "syrup", y)
    hi = [(x - width * 0.18 + 0.05 * math.sin(i * 0.8 + seed), top_z - 0.15 - i * (top_z - bottom_z - 0.3) / 8.0) for i in range(9)]
    b.add_wire([hi], "syrup_hi", width * 0.075, y - 0.05)
    splash = ellipse_pts(x, bottom_z - 0.03, width * 0.82, width * 0.25, 18)
    inked_plate(b, splash, "syrup_hi", y - 0.03, 1.10)


def terrain_top(x, layer_name):
    layer_bias = {"far": -2.85, "mid": -2.15, "near": -3.20}[layer_name]
    amp = {"far": 0.34, "mid": 0.45, "near": 0.34}[layer_name]
    return layer_bias + amp * math.sin(x * 0.58 + 0.8) + amp * 0.42 * math.cos(x * 1.31)


def add_continuous_terrain(b, x0, x1, layer_name, y=0.0):
    steps = max(64, int((x1 - x0) * 8))
    xs = [x0 + (x1 - x0) * i / steps for i in range(steps + 1)]
    top = [(x, terrain_top(x, layer_name)) for x in xs]
    bottom = [(x, -HALF_H - 0.15) for x in xs]
    b.add_ribbon(top, bottom, "deep_violet", y + 0.08)

    # Cel shade band immediately below the inked lip.
    shade_top = [(x, z - 0.08) for x, z in top]
    shade_bot = [(x, z - 0.46) for x, z in top]
    b.add_ribbon(shade_top, shade_bot, "violet_dark", y + 0.02)
    b.add_wire([[tuple(p) for p in top]], "ink", 0.105 if layer_name == "near" else 0.070, y - 0.02)
    accent = "hot_pink" if layer_name != "far" else "cyan"
    b.add_wire([[tuple(p) for p in top]], accent, 0.025 if layer_name != "near" else 0.034, y - 0.08)


def add_transition_confetti(b, x_center, z_min, z_max, count, seed, y):
    for i in range(count):
        xx = x_center + (det_hash(i, seed) - 0.5) * 2.0
        zz = z_min + (z_max - z_min) * det_hash(i, seed + 3)
        rr = 0.045 + 0.055 * det_hash(i, seed + 7)
        fill = ("sunny_yellow", "hot_pink", "cyan", "mint")[i % 4]
        if i % 3 == 0:
            b.add_plate(starburst_poly(xx, zz, rr * 0.5, rr * 1.4, 5, rotation=i), fill, y)
        else:
            b.add_plate(ellipse_pts(xx, zz, rr, rr, 8), fill, y)


# ---------------------------------------------------------------------------
# SKY builders (1920x1080 opaque seamless LOOP tiles)
# ---------------------------------------------------------------------------
def add_sky_backing(seg_id):
    mat = sky_gradient_material(f"sky_grad_{seg_id}", STYLE["sky_biomes"][seg_id])
    mesh = bpy.data.meshes.new(f"sky_plane_{seg_id}")
    w = SKY_WIDTH_WU * 0.5 + 0.8
    h = HALF_H + 0.4
    verts = [(-w, 2.0, -h), (w, 2.0, -h), (w, 2.0, h), (-w, 2.0, h)]
    mesh.from_pydata(verts, [], [(0, 1, 2, 3)])
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(f"sky_plane_{seg_id}", mesh)
    bpy.context.collection.objects.link(obj)


def periodic_cloud(b, cx, cz, rx, rz, seed, fill, candy=False):
    for shift in (-SKY_WIDTH_WU, 0.0, SKY_WIDTH_WU):
        xx = cx + shift
        if xx + rx * 1.4 < -SKY_WIDTH_WU * 0.5 or xx - rx * 1.4 > SKY_WIDTH_WU * 0.5:
            continue
        add_speech_cloud(b, xx, cz, rx, rz, seed, fill, tail=not candy, y=0.18)
        if candy:
            # Cotton-candy extra puffs make the bubble read as candy floss.
            for j in range(3):
                px = xx + (j - 1) * rx * 0.38
                puff = ellipse_pts(px, cz + rz * (0.28 - 0.12 * j), rx * 0.28, rz * 0.32, 14)
                b.add_plate(puff, "white" if j == 1 else "hot_pink", 0.10)


def add_periodic_disc(b, cx, cz, rx, rz, fill, seed=0):
    for shift in (-SKY_WIDTH_WU, 0.0, SKY_WIDTH_WU):
        xx = cx + shift
        if xx + rx < -SKY_WIDTH_WU * 0.5 or xx - rx > SKY_WIDTH_WU * 0.5:
            continue
        inked_plate(b, ellipse_pts(xx, cz, rx, rz, 28), fill, 0.22, 1.10)


def build_sky_tile(seg_id):
    reset_scene()
    add_sky_backing(seg_id)
    mats = make_materials(intensity_scale=0.78)
    b = MeshBatcher(mats)
    hw = SKY_WIDTH_WU * 0.5
    candy = seg_id == "s04_candy_chasm"

    # Periodic halftone dot fields, dense near the top corners and sparse at center.
    for shift in (-SKY_WIDTH_WU, 0.0, SKY_WIDTH_WU):
        for base_x, z0, z1, seed in (
            (-7.4, 2.20, 4.80, 301),
            (4.8, 2.70, 5.00, 337),
        ):
            for iy in range(10):
                for ix in range(12):
                    xx = base_x + shift + ix * 0.31 + (iy % 2) * 0.15
                    zz = z0 + iy * 0.27
                    if zz > z1 or xx < -hw - 0.5 or xx > hw + 0.5:
                        continue
                    edge_fade = 1.0 - abs(xx - (base_x + shift) - 1.7) / 2.6
                    rr = 0.030 + 0.032 * max(0.0, edge_fade)
                    b.add_plate(ellipse_pts(xx, zz, rr, rr, 8), "hot_pink" if not candy else "sunny_yellow", 0.42)

    # Large flat celestial shape: comic sun in the city, candy ring moon in the chasm.
    if candy:
        add_periodic_disc(b, 6.8, 3.55, 1.05, 1.05, "bubblegum", 5)
        add_periodic_disc(b, 6.8, 3.55, 0.58, 0.58, "cream", 6)
    else:
        add_periodic_disc(b, 6.6, 3.45, 1.15, 1.15, "sunny_yellow", 3)
        for k in range(10):
            a = math.tau * k / 10.0
            x0 = 6.6 + math.cos(a) * 1.38
            z0 = 3.45 + math.sin(a) * 1.38
            x1 = 6.6 + math.cos(a) * 1.82
            z1 = 3.45 + math.sin(a) * 1.82
            for shift in (-SKY_WIDTH_WU, 0.0, SKY_WIDTH_WU):
                inked_wire(b, [(x0 + shift, z0), (x1 + shift, z1)], "orange", 0.026, 0.28)

    # Speech-bubble / candy-floss clouds distributed periodically across the tile.
    cloud_fill = "bubblegum" if candy else "white"
    for idx, (cx, cz, rx, rz) in enumerate((
        (-7.8, 3.40, 1.60, 0.58),
        (-2.8, 4.20, 1.95, 0.66),
        (2.4, 3.05, 1.45, 0.52),
        (7.6, 4.35, 1.72, 0.60),
    )):
        periodic_cloud(b, cx, cz, rx, rz, idx * 1.7 + (8 if candy else 0), cloud_fill, candy=candy)

    # Distant bottom silhouette: angular city skyline or rounded candy cliffs.
    steps = 100
    xs = [-hw - 0.5 + (SKY_WIDTH_WU + 1.0) * i / steps for i in range(steps + 1)]
    if candy:
        top = []
        for x in xs:
            u = (x + hw) / SKY_WIDTH_WU
            z = -3.20 + 0.42 * math.sin(math.tau * 2.0 * u) + 0.24 * math.cos(math.tau * 3.0 * u)
            top.append((x, z))
    else:
        top = []
        for x in xs:
            u = (x + hw) / SKY_WIDTH_WU
            cell = math.floor((u * 10.0) % 10.0)
            z = -3.55 + 0.55 * det_hash(cell, 401) + 0.10 * math.sin(math.tau * u)
            top.append((x, z))
    bottom = [(x, -HALF_H - 0.3) for x in xs]
    b.add_ribbon(top, bottom, "violet_dark" if not candy else "pink_shadow", 0.34)
    b.add_wire([top], "ink", 0.045, 0.25)

    # Floating cosmetic sparkles keep the sky lively without feeding gameplay RNG.
    for i in range(18):
        xx = -hw + SKY_WIDTH_WU * det_hash(i, 421 + len(seg_id))
        zz = -0.4 + 4.7 * det_hash(i, 431)
        rr = 0.035 + 0.045 * det_hash(i, 439)
        for shift in (-SKY_WIDTH_WU, 0.0, SKY_WIDTH_WU):
            if -hw - 0.2 <= xx + shift <= hw + 0.2:
                fill = "cyan" if i % 3 == 0 else ("sunny_yellow" if i % 3 == 1 else "hot_pink")
                b.add_plate(starburst_poly(xx + shift, zz, rr * 0.45, rr * 1.4, 4, rotation=i), fill, 0.20)

    b.flush()
    cam = setup_camera_and_render(SKY_WIDTH_ART, ART_HEIGHT, SKY_WIDTH_WU, transparent=False)
    cam.location.x = 0.0
    with tempfile.TemporaryDirectory(prefix="l4-sky-") as tmpdir:
        raw_path = os.path.join(tmpdir, f"{seg_id}_sky.png")
        bpy.context.scene.render.filepath = raw_path
        bpy.ops.render.render(write_still=True)
        arr = load_image_array(raw_path)
    arr = finalize_seamless_opaque(arr)
    out_path = os.path.join(TRACK_OUT_DIR, seg_id, "sky.png")
    save_image_array(out_path, arr)
    print(f"[l4_track_b] wrote {out_path} ({arr.shape[1]}x{arr.shape[0]})", flush=True)
    return arr


# ---------------------------------------------------------------------------
# Continuous STRIP geometry spanning s03 -> s04
# ---------------------------------------------------------------------------
def add_city_content(b, layer_name, x_min, x_max, transition_x):
    cfg = STYLE["toon_render"]
    detail = {"far": 0.65, "mid": 1.0, "near": 1.22}[layer_name]
    spacing = {"far": 1.25, "mid": 1.55, "near": 2.35}[layer_name]
    palette = ("cyan", "violet", "sky_blue", "hot_pink", "sunny_yellow")
    idx = 0
    x = x_min - 0.7
    while x < min(x_max, transition_x + 0.8):
        width = spacing * (0.62 + 0.48 * det_hash(idx, 501))
        height_scale = {"far": 2.1, "mid": 3.0, "near": 2.6}[layer_name]
        height = height_scale * (0.62 + 0.65 * det_hash(idx, 503))
        # Fade comic-city content out inside the shared transition overlap.
        fade = 1.0 - smoothstep(transition_x - 1.1, transition_x + 0.7, x)
        if fade > 0.12:
            cx = x + width * 0.5
            bz = terrain_top(cx, layer_name) - 0.05
            fill = palette[idx % len(palette)]
            add_building(b, cx, bz, width * 0.82, height * (0.65 + 0.35 * fade), fill, idx + (10 if layer_name == "near" else 0), detail, cfg["mid_y"])
        x += spacing
        idx += 1

    if layer_name != "far":
        # Speech clouds and action starbursts float over the city half.
        for i, cx in enumerate(np.arange(x_min + 1.2, min(x_max, transition_x - 0.2), 4.0)):
            cz = 2.15 + 1.10 * det_hash(i, 521)
            add_speech_cloud(b, cx, cz, 0.92 + 0.24 * det_hash(i, 523), 0.36 + 0.12 * det_hash(i, 527), i, "white", tail=True, y=cfg["sub_y"])
            if i % 2 == 0:
                add_starburst(b, cx + 1.20, cz - 0.72, 0.34, "sunny_yellow" if i % 4 == 0 else "hot_pink", i, cfg["front_y"])

    if layer_name == "near":
        # Foreground rooftop parapets, wires and billboard-like blank comic bursts.
        for i, cx in enumerate(np.arange(x_min + 1.0, min(x_max, transition_x - 0.3), 4.8)):
            bz = terrain_top(cx, layer_name) + 0.05
            parapet = rect(cx - 1.15, cx + 1.15, bz, bz + 0.72 + 0.24 * det_hash(i, 541))
            inked_plate(b, parapet, "ink_soft", cfg["fg_y"], 1.04)
            wire_pts = []
            for k in range(16):
                t = k / 15.0
                wx = cx - 2.1 + 4.2 * t
                wz = bz + 1.05 - 0.26 * math.sin(t * math.pi)
                wire_pts.append((wx, wz))
            inked_wire(b, wire_pts, "cyan", 0.018, cfg["fg_y"], 1.8)


def add_candy_content(b, layer_name, x_min, x_max, transition_x):
    cfg = STYLE["toon_render"]
    # Jelly cliff blobs rise from the shared terrain. They begin inside the overlap,
    # so the handoff reads as one continuous world rather than a hard cut.
    spacing = {"far": 2.2, "mid": 2.7, "near": 3.2}[layer_name]
    height_base = {"far": 2.0, "mid": 2.75, "near": 2.45}[layer_name]
    idx = 0
    x = max(x_min, transition_x - 1.0)
    while x < x_max + 0.6:
        appear = smoothstep(transition_x - 0.9, transition_x + 1.0, x)
        if appear > 0.08:
            width = spacing * (0.72 + 0.34 * det_hash(idx, 601))
            height = height_base * (0.55 + 0.55 * det_hash(idx, 603)) * (0.65 + 0.35 * appear)
            cx = x + width * 0.45
            bz = terrain_top(cx, layer_name) - 0.08
            z_top = bz + height
            # Lumpy jelly cliff polygon with a rounded crown.
            cliff = [(cx - width * 0.48, bz - 0.10), (cx + width * 0.48, bz - 0.10), (cx + width * 0.46, z_top - 0.28)]
            for j in range(9):
                a = math.pi * j / 8.0
                cliff.append((cx + math.cos(a) * width * 0.46, z_top - 0.20 + math.sin(a) * 0.42))
            cliff.append((cx - width * 0.46, z_top - 0.28))
            fill = ("bubblegum", "mint", "cyan", "sunny_yellow")[idx % 4]
            inked_plate(b, cliff, fill, cfg["mid_y"], 1.055)
            # Cel-shadow wedge and halftone side.
            shade = [(cx + width * 0.10, bz), (cx + width * 0.46, bz), (cx + width * 0.43, z_top - 0.15), (cx + width * 0.20, z_top + 0.10)]
            b.add_plate(shade, "pink_shadow" if fill in ("bubblegum", "sunny_yellow") else "cyan_dark", cfg["sub_y"])
            add_halftone_rect(b, cx - width * 0.33, cx + width * 0.02, bz + 0.35, z_top - 0.25, 0.24, 0.030, "ink_soft", cfg["front_y"], idx + 607)

            if layer_name in ("mid", "near") and idx % 2 == 0:
                fall_x = cx + width * (0.12 if idx % 4 == 0 else -0.16)
                add_syrup_fall(b, fall_x, z_top + 0.05, bz - 0.25, width * 0.22, idx * 0.7, cfg["front_y"])
        x += spacing
        idx += 1

    # Lollipop trees are the clearest candy landmark in every layer.
    tree_spacing = {"far": 2.7, "mid": 3.1, "near": 3.8}[layer_name]
    for i, cx in enumerate(np.arange(max(x_min, transition_x - 0.4), x_max + 0.5, tree_spacing)):
        appear = smoothstep(transition_x - 0.8, transition_x + 1.1, cx)
        if appear < 0.12:
            continue
        bz = terrain_top(cx, layer_name) + 0.02
        size = {"far": 0.46, "mid": 0.68, "near": 0.92}[layer_name]
        height = {"far": 1.25, "mid": 1.85, "near": 2.30}[layer_name] * (0.85 + 0.32 * det_hash(i, 621))
        fill = ("hot_pink", "mint", "sunny_yellow", "cyan")[i % 4]
        add_lollipop(b, cx, bz, height * (0.7 + 0.3 * appear), size * (0.85 + 0.28 * det_hash(i, 623)), fill, i, cfg["front_y"] if layer_name == "near" else cfg["sub_y"])

    if layer_name != "far":
        # Cotton-candy clouds echo the speech bubbles from the comic city.
        for i, cx in enumerate(np.arange(max(x_min, transition_x + 0.3), x_max + 0.5, 4.4)):
            cz = 2.35 + 0.95 * det_hash(i, 641)
            add_speech_cloud(b, cx, cz, 0.94 + 0.20 * det_hash(i, 643), 0.38, i + 20, "bubblegum", tail=False, y=cfg["sub_y"])


def build_strip_geometry(b, layer_name, x0, x1, transition_x):
    cfg = STYLE["toon_render"]
    add_continuous_terrain(b, x0, x1, layer_name, cfg["fill_y"])
    add_city_content(b, layer_name, x0, x1, transition_x)
    add_candy_content(b, layer_name, x0, x1, transition_x)
    add_transition_confetti(b, transition_x, -0.8, 3.5, 22 if layer_name != "near" else 14, 701 + len(layer_name), cfg["front_y"])


def render_strip_layer(layer_name):
    spec = LAYER_SPECS[layer_name]
    step_art, chunk_w, pano_w_art = strip_geometry(spec["factor"])
    pano_start_x = -OVERLAP_ART / PX_PER_UNIT
    pano_w_x = pano_w_art / PX_PER_UNIT
    transition_x = pano_start_x + step_art / PX_PER_UNIT + OVERLAP_ART / PX_PER_UNIT

    reset_scene()
    intensity = 0.74 if layer_name == "far" else (0.88 if layer_name == "mid" else 1.0)
    mats = make_materials(intensity_scale=intensity)
    batcher = MeshBatcher(mats)
    build_strip_geometry(batcher, layer_name, pano_start_x - 1.0, pano_start_x + pano_w_x + 1.0, transition_x)
    batcher.flush()

    cam = setup_camera_and_render(pano_w_art, ART_HEIGHT, pano_w_x, transparent=True)
    cam.location.x = pano_start_x + pano_w_x * 0.5
    with tempfile.TemporaryDirectory(prefix=f"l4-{layer_name}-") as tmpdir:
        raw_path = os.path.join(tmpdir, "pano.png")
        bpy.context.scene.render.filepath = raw_path
        print(f"[l4_track_b] rendering {layer_name} panorama {pano_w_art}x{ART_HEIGHT}", flush=True)
        bpy.ops.render.render(write_still=True)
        pano_f = load_image_array(raw_path)

    if layer_name in ("far", "mid"):
        cap_bullet_lane_value(pano_f, LANE_VAL_CAP)
    else:
        cap_bullet_lane_value(pano_f, NEAR_LANE_VAL_CAP)

    # Quantize once before slicing, making the shared 192px overlap byte-identical.
    pano_u8 = np.clip(np.round(pano_f * 255.0), 0, 255).astype(np.uint8)
    chunks = {}
    for i, (seg_id, _theme) in enumerate(SEGMENTS):
        sx = i * step_art
        chunk_u8 = pano_u8[:, sx:sx + chunk_w, :]
        chunk_f = chunk_u8.astype(np.float32) / 255.0
        out_path = os.path.join(TRACK_OUT_DIR, seg_id, f"{layer_name}.png")
        save_image_array(out_path, chunk_f)
        chunks[seg_id] = chunk_f
        print(f"[l4_track_b] wrote {out_path} ({chunk_w}x{ART_HEIGHT})", flush=True)
    return chunks


# ---------------------------------------------------------------------------
# Contact sheet compositing
# ---------------------------------------------------------------------------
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


def draw_rect(dst, x0, y0, x1, y1, rgba):
    dx0, dy0 = max(0, int(x0)), max(0, int(y0))
    dx1, dy1 = min(dst.shape[1], int(x1)), min(dst.shape[0], int(y1))
    if dx0 >= dx1 or dy0 >= dy1:
        return
    src = np.empty((dy1 - dy0, dx1 - dx0, 4), dtype=np.float32)
    src[:, :] = rgba
    composite(dst, src, dx0, dy0)


def build_contact_sheet(all_layers):
    """1920x1080 sheet: 2 segment columns x 5 rows (sky/far/mid/near/composite)."""
    sh = STYLE["sheet"]
    width, height = sh["width"], sh["height"]
    margin, gap_x, gap_y = sh["margin"], sh["gap_x"], sh["gap_y"]
    canvas = np.zeros((height, width, 4), dtype=np.float32)
    top_col = np.array((0.030, 0.012, 0.095), dtype=np.float32)
    bot_col = np.array((0.010, 0.004, 0.026), dtype=np.float32)
    t = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    canvas[..., :3] = bot_col * (1.0 - t) + top_col * t
    canvas[..., 3] = 1.0
    # Checker grid makes transparent regions readable on the sheet.
    for yy in range(0, height, 32):
        canvas[yy:yy + 1, :, :3] += np.array((0.018, 0.008, 0.030), dtype=np.float32)
    for xx in range(0, width, 32):
        canvas[:, xx:xx + 1, :3] += np.array((0.018, 0.008, 0.030), dtype=np.float32)

    cols = len(SEGMENTS)
    rows = 5
    cell_w = (width - 2 * margin - (cols - 1) * gap_x) // cols
    cell_h = (height - 2 * margin - (rows - 1) * gap_y) // rows
    row_order = ("sky", "far", "mid", "near", "composite")
    row_accents = {
        "sky": (0.10, 0.55, 0.95, 1.0),
        "far": (0.45, 0.08, 0.95, 1.0),
        "mid": (1.00, 0.05, 0.48, 1.0),
        "near": (1.00, 0.70, 0.03, 1.0),
        "composite": (0.95, 0.97, 1.00, 1.0),
    }
    for r_idx, row_key in enumerate(row_order):
        y_pos = height - margin - (r_idx + 1) * cell_h - r_idx * gap_y
        accent = row_accents[row_key]
        for c_idx, (seg_id, _theme) in enumerate(SEGMENTS):
            x_pos = margin + c_idx * (cell_w + gap_x)
            draw_rect(canvas, x_pos - 2, y_pos - 2, x_pos + cell_w + 2, y_pos + cell_h + 2, (0.006, 0.003, 0.018, 0.94))
            draw_rect(canvas, x_pos - 2, y_pos + cell_h, x_pos + cell_w + 2, y_pos + cell_h + 2, accent)
            draw_rect(canvas, x_pos - 2, y_pos - 2, x_pos + cell_w + 2, y_pos, accent)
            if row_key == "composite":
                stacked = resize_nearest(all_layers["sky"][seg_id], cell_w, cell_h).copy()
                for lk in ("far", "mid", "near"):
                    composite(stacked, resize_nearest(all_layers[lk][seg_id], cell_w, cell_h), 0, 0)
                composite(canvas, stacked, x_pos, y_pos)
            else:
                composite(canvas, resize_nearest(all_layers[row_key][seg_id], cell_w, cell_h), x_pos, y_pos)

    sheet_path = os.path.join(BUILD_OUT_DIR, "contact_sheet.png")
    save_image_array(sheet_path, canvas)
    print(f"[l4_track_b] wrote {sheet_path} ({width}x{height})", flush=True)


def build_all():
    t0 = time.time()
    os.makedirs(TRACK_OUT_DIR, exist_ok=True)
    os.makedirs(BUILD_OUT_DIR, exist_ok=True)
    all_layers = {"sky": {}, "far": {}, "mid": {}, "near": {}}
    for seg_id, _theme in SEGMENTS:
        all_layers["sky"][seg_id] = build_sky_tile(seg_id)
    for layer_name in ("far", "mid", "near"):
        all_layers[layer_name] = render_strip_layer(layer_name)
    build_contact_sheet(all_layers)
    print(f"[l4_track_b] complete in {time.time() - t0:.1f}s", flush=True)


BUILDERS = {
    "all": build_all,
}


def main():
    BUILDERS["all"]()


if __name__ == "__main__":
    main()
