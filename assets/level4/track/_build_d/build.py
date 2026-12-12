"""Procedural Level 4 (CEL SHOCK) track parallax builder for segments 7-8.

Renders the ART-L4D full-length horizontal parallax layers:
  - s07_pop_canyon: pop-art canyon, striped rocks, star bursts, halftone dots
  - s08_toon_arena: circus boss arena, big top, spotlights, bunting, confetti

Sizes and layer roles follow docs/art/LEVEL_TRACK_SPEC.md and the level 3 track:
  - sky  (0.10, LOOP)  : 1920x1080 opaque seamless horizontal loop tile
  - far  (0.25, STRIP) : 960x1080  (s08_toon_arena: 2400x1080) RGBA transparent
  - mid  (0.50, STRIP) : 1728x1080 (s08_toon_arena: 2688x1080) RGBA transparent
  - near (0.75, STRIP) : 2496x1080 (s08_toon_arena: 2976x1080) RGBA transparent

Each STRIP layer is one continuous panorama across s07 -> s08, sliced with a
pixel-identical 192 art px overlap. All random-looking placement is deterministic.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level4/track/_build_d/build.py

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
BUILD_OUT_DIR = os.path.join(TRACK_OUT_DIR, "_build_d") if ENV_OUT else SCRIPT_DIR

# ---------------------------------------------------------------------------
# Track geometry and render constants (art px unless a name says otherwise)
# ---------------------------------------------------------------------------
ART_SCALE = 1.5
SEG_WIDTH_LOGICAL = 2048
OVERLAP_LOGICAL = 64
SCREEN_WIDTH_LOGICAL = 1280
ART_HEIGHT = 1080
PX_PER_UNIT = 96.0
WORLD_HEIGHT = ART_HEIGHT / PX_PER_UNIT
HALF_H = WORLD_HEIGHT * 0.5

OVERLAP_ART = int(round(ART_SCALE * OVERLAP_LOGICAL))  # 96 px per side
SKY_WIDTH_ART = int(round(ART_SCALE * SCREEN_WIDTH_LOGICAL))
SKY_WIDTH_X = SKY_WIDTH_ART / PX_PER_UNIT
TILE_BLEED_PX = 192
SEAM_BLEND_PX = 18

LANE_Y_TOP = 180
LANE_Y_BOT = 900
LANE_VAL_CAP = 0.72

SEGMENTS = (
    ("s07_pop_canyon", "pop_canyon"),
    ("s08_toon_arena", "toon_arena"),
)

LAYERS = ("sky", "far", "mid", "near")

LAYER_SPECS = {
    "far": {"factor": 0.25, "tiles": 3},
    "mid": {"factor": 0.50, "tiles": 4},
    "near": {"factor": 0.75, "tiles": 5},
}

# Major layout controls. Detail positions are deterministic functions of these.
CANYON_STYLE = {
    "ground_base_z": -3.42,
    "ground_wobble": 0.24,
    "mesa_base_z": -3.72,
    "far_mesas": (
        (0.10, 1.25, 2.75, "rock_violet"),
        (0.28, 1.65, 3.45, "rock_pink"),
        (0.48, 1.40, 2.65, "rock_cyan"),
        (0.68, 1.85, 3.85, "rock_yellow"),
        (0.86, 1.35, 3.10, "rock_violet"),
    ),
    "mid_mesas": (
        (0.07, 2.10, 3.30, "rock_pink"),
        (0.24, 2.75, 4.20, "rock_violet"),
        (0.46, 2.20, 3.55, "rock_yellow"),
        (0.70, 2.90, 4.65, "rock_cyan"),
        (0.90, 2.10, 3.60, "rock_pink"),
    ),
    "near_boulders": (
        (0.09, 3.40, 1.85, "rock_violet"),
        (0.30, 4.30, 2.15, "rock_pink"),
        (0.56, 3.85, 1.95, "rock_cyan"),
        (0.82, 4.45, 2.25, "rock_yellow"),
    ),
    "stripe_keys": ("stripe_yellow", "stripe_cyan", "stripe_pink", "cream"),
}

ARENA_STYLE = {
    "floor_z": -4.20,
    "eave_z": -0.85,
    "canopy_height": 4.75,
    "far_width": 10.5,
    "mid_width": 13.0,
    "body_height": 3.35,
    "mast_height": 1.30,
    "stripe_count": 9,
    "curtain_width": 1.55,
    "confetti_count": 92,
}

SKY_LAYOUT = {
    "s07_pop_canyon": {
        "stops": {
            "bottom": "#4d1769",
            "horizon": "#7a248c",
            "mid": "#351556",
            "top": "#130d31",
        },
        "bursts": (
            (-7.1, 3.10, 1.18, "sunny_yellow", 10),
            (-1.6, 4.15, 0.82, "cyan", 8),
            (4.8, 2.85, 1.05, "hot_pink", 9),
            (8.4, 4.45, 0.56, "cream", 7),
        ),
        "dot_rows": (1.25, 1.95, 2.65, 3.35),
    },
    "s08_toon_arena": {
        "stops": {
            "bottom": "#58175f",
            "horizon": "#842487",
            "mid": "#391552",
            "top": "#120c2e",
        },
        "bursts": (
            (-6.4, 3.75, 0.78, "cyan", 8),
            (0.4, 4.38, 0.62, "sunny_yellow", 7),
            (6.7, 3.25, 0.92, "hot_pink", 9),
        ),
        "dot_rows": (1.45, 2.15, 2.85, 3.55),
    },
}

STYLE = copy.deepcopy(neon_style.STYLE)
STYLE.update({
    "toon_palette": {
        "ink": "#171427",
        "deep_indigo": "#191445",
        "violet_dark": "#2a154f",
        "violet": "#7b2ff7",
        "violet_light": "#a66cff",
        "hot_pink": "#ff2fa0",
        "pink_shadow": "#a91e72",
        "rock_pink": "#ef4fae",
        "rock_violet": "#7040d8",
        "rock_cyan": "#27c9dd",
        "rock_yellow": "#f5bd32",
        "stripe_yellow": "#ffd93b",
        "stripe_cyan": "#25e6ff",
        "stripe_pink": "#ff5fbc",
        "sunny_yellow": "#ffd93b",
        "yellow_shadow": "#dd8426",
        "cyan": "#25e6ff",
        "cyan_dark": "#1385b7",
        "teal": "#16c7b0",
        "orange": "#ff7b2f",
        "red": "#f94144",
        "cream": "#fff3b0",
        "white": "#fff8e7",
        "beam_cyan": "#64f4ff",
        "beam_yellow": "#fff06a",
        "shadow_purple": "#241244",
    },
    "toon_render": {
        "samples": 2,
        "ink_pad": 0.055,
        "line_ink_mult": 2.15,
        "dot_segments": 8,
    },
    "sheet": {
        "width": 1920,
        "height": 1080,
        "margin": 24,
        "gap_x": 14,
        "gap_y": 22,
    },
})


# ---------------------------------------------------------------------------
# Small deterministic math and color helpers
# ---------------------------------------------------------------------------
def srgb_channel(value):
    value /= 255.0
    return value / 12.92 if value <= 0.04045 else ((value + 0.055) / 1.055) ** 2.4


def hex_rgba(value, alpha=1.0):
    value = value.lstrip("#")
    return tuple(srgb_channel(int(value[i:i + 2], 16)) for i in (0, 2, 4)) + (alpha,)


def tpal(name, alpha=1.0):
    return hex_rgba(STYLE["toon_palette"][name], alpha)


def det_hash(seed, idx):
    val = math.sin(seed * 127.1 + idx * 311.7) * 43758.5453123
    return val - math.floor(val)


def det_range(seed, idx, lo, hi):
    return lo + (hi - lo) * det_hash(seed, idx)


def clamp(v, lo=0.0, hi=1.0):
    return max(lo, min(hi, v))


def smoothstep(edge0, edge1, x):
    if edge0 == edge1:
        return 1.0 if x >= edge1 else 0.0
    t = clamp((x - edge0) / (edge1 - edge0))
    return t * t * (3.0 - 2.0 * t)


def mix(a, b, t):
    return a + (b - a) * t


def ellipse_pts(cx, cz, rx, rz, count=20, start=0.0, end=math.tau):
    if abs((end - start) - math.tau) < 1e-5:
        return [
            (cx + math.cos(start + math.tau * i / count) * rx,
             cz + math.sin(start + math.tau * i / count) * rz)
            for i in range(count)
        ]
    return [
        (cx + math.cos(start + (end - start) * i / max(1, count - 1)) * rx,
         cz + math.sin(start + (end - start) * i / max(1, count - 1)) * rz)
        for i in range(count)
    ]


def star_points(cx, cz, outer, inner, points, rotation=0.0):
    pts = []
    for i in range(points * 2):
        r = outer if i % 2 == 0 else inner
        a = rotation + math.pi * i / points
        pts.append((cx + math.cos(a) * r, cz + math.sin(a) * r))
    return pts


def blob_points(cx, cz, rx, rz, seed, count=18, wobble=0.16):
    pts = []
    for i in range(count):
        a = math.tau * i / count
        scale = 1.0 + wobble * (det_hash(seed, i) - 0.5) * 2.0
        pts.append((cx + math.cos(a) * rx * scale, cz + math.sin(a) * rz * scale))
    return pts


def rotate_points(pts, angle, origin=(0.0, 0.0)):
    ca, sa = math.cos(angle), math.sin(angle)
    ox, oz = origin
    out = []
    for x, z in pts:
        dx, dz = x - ox, z - oz
        out.append((ox + dx * ca - dz * sa, oz + dx * sa + dz * ca))
    return out


def expand_points(pts, scale=1.0, pad=0.0):
    cx = sum(p[0] for p in pts) / len(pts)
    cz = sum(p[1] for p in pts) / len(pts)
    out = []
    for x, z in pts:
        dx, dz = x - cx, z - cz
        length = math.hypot(dx, dz)
        extra = pad / max(length, 1e-5) if pad else 0.0
        out.append((cx + dx * (scale + extra), cz + dz * (scale + extra)))
    return out


# ---------------------------------------------------------------------------
# Blender scene, materials, batched inked 2D geometry, and image IO
# ---------------------------------------------------------------------------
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
        scene.world.color = (0.0, 0.0, 0.0) if transparent else tpal("deep_indigo")[:3]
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


def alpha_emission_material(name, rgba_color, alpha, strength=1.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    transparent = nodes.new("ShaderNodeBsdfTransparent")
    emit = nodes.new("ShaderNodeEmission")
    emit.inputs["Color"].default_value = rgba_color
    emit.inputs["Strength"].default_value = strength
    mix_node = nodes.new("ShaderNodeMixShader")
    mix_node.inputs[0].default_value = alpha
    mat.node_tree.links.new(transparent.outputs[0], mix_node.inputs[1])
    mat.node_tree.links.new(emit.outputs["Emission"], mix_node.inputs[2])
    mat.node_tree.links.new(mix_node.outputs[0], out.inputs["Surface"])
    try:
        mat.surface_render_method = "BLENDED"
    except (AttributeError, TypeError, ValueError):
        pass
    return mat


def make_materials():
    mats = {}
    strengths = {
        "ink": 0.92,
        "deep_indigo": 0.88,
        "violet_dark": 0.92,
        "shadow_purple": 0.92,
        "cyan_dark": 0.94,
        "pink_shadow": 0.94,
        "yellow_shadow": 0.94,
    }
    for key in STYLE["toon_palette"]:
        mats[key] = emission_material(key, tpal(key), strengths.get(key, 1.0))
    mats["beam_cyan_soft"] = alpha_emission_material("beam_cyan_soft", tpal("beam_cyan"), 0.28, 0.88)
    mats["beam_yellow_soft"] = alpha_emission_material("beam_yellow_soft", tpal("beam_yellow"), 0.25, 0.88)
    mats["mist_violet"] = alpha_emission_material("mist_violet", tpal("violet_light"), 0.30, 0.82)
    mats["halftone_pink"] = alpha_emission_material("halftone_pink", tpal("hot_pink"), 0.48, 0.86)
    mats["halftone_cyan"] = alpha_emission_material("halftone_cyan", tpal("cyan"), 0.42, 0.86)
    mats["halftone_yellow"] = alpha_emission_material("halftone_yellow", tpal("sunny_yellow"), 0.42, 0.86)
    return mats


class ToonBatcher:
    """Batch flat XZ plates and beveled polylines into a handful of objects."""

    def __init__(self, mats):
        self.mats = mats
        self.plates = {}
        self.wires = {}

    def add_plate(self, pts, mat_key, y=0.0):
        if len(pts) < 3:
            return
        key = (mat_key, round(float(y), 3))
        verts, faces = self.plates.setdefault(key, ([], []))
        base = len(verts)
        for x, z in pts:
            verts.append((float(x), float(y), float(z)))
        faces.append(tuple(range(base, base + len(pts))))

    def add_inked_plate(self, pts, mat_key, y=0.0, ink_pad=None, ink_scale=1.0):
        pad = STYLE["toon_render"]["ink_pad"] if ink_pad is None else ink_pad
        ink_pts = expand_points(pts, scale=1.0 + ink_scale, pad=pad)
        self.add_plate(ink_pts, "ink", y + 0.045)
        self.add_plate(pts, mat_key, y)

    def add_ribbon(self, top_pts, bottom_pts, mat_key, y=0.0, inked=False):
        if len(top_pts) != len(bottom_pts) or len(top_pts) < 2:
            return
        poly = list(top_pts) + list(reversed(bottom_pts))
        if inked:
            self.add_inked_plate(poly, mat_key, y)
        else:
            self.add_plate(poly, mat_key, y)

    def add_line(self, pts, mat_key, radius, y=0.0, inked=True, ink_mult=None):
        if len(pts) < 2:
            return
        mult = STYLE["toon_render"]["line_ink_mult"] if ink_mult is None else ink_mult
        if inked:
            self._add_wire(pts, "ink", radius * mult, y + 0.045)
        self._add_wire(pts, mat_key, radius, y)

    def _add_wire(self, pts, mat_key, radius, y):
        key = (mat_key, round(float(radius), 4), round(float(y), 3))
        self.wires.setdefault(key, []).append(list(pts))

    def add_circle(self, cx, cz, rx, rz, mat_key, y=0.0, inked=False, count=16):
        pts = ellipse_pts(cx, cz, rx, rz, count)
        if inked:
            self.add_inked_plate(pts, mat_key, y)
        else:
            self.add_plate(pts, mat_key, y)

    def add_halftone_patch(self, cx, cz, rx, rz, spacing, dot_r, mat_key, y=0.0, seed=0):
        cols = max(1, int((rx * 2.0) / spacing))
        rows = max(1, int((rz * 2.0) / spacing))
        segs = STYLE["toon_render"]["dot_segments"]
        for row in range(rows + 1):
            zz = cz - rz + spacing * row
            stagger = 0.5 * spacing if row % 2 else 0.0
            for col in range(cols + 1):
                xx = cx - rx + spacing * col + stagger
                nx = (xx - cx) / max(rx, 1e-5)
                nz = (zz - cz) / max(rz, 1e-5)
                if nx * nx + nz * nz > 1.0:
                    continue
                scale = 0.72 + 0.46 * det_hash(seed + row, col)
                self.add_plate(ellipse_pts(xx, zz, dot_r * scale, dot_r * scale, segs), mat_key, y)

    def flush(self):
        for idx, ((mat_key, _y), (verts, faces)) in enumerate(self.plates.items()):
            mesh = bpy.data.meshes.new(f"toon_plate_{mat_key}_{idx}")
            mesh.from_pydata(verts, [], faces)
            mesh.materials.append(self.mats[mat_key])
            obj = bpy.data.objects.new(f"toon_plate_{mat_key}_{idx}", mesh)
            bpy.context.collection.objects.link(obj)
        for idx, ((mat_key, radius, y), polylines) in enumerate(self.wires.items()):
            curve = bpy.data.curves.new(f"toon_wire_{mat_key}_{idx}", "CURVE")
            curve.dimensions = "3D"
            curve.resolution_u = 1
            curve.bevel_depth = radius
            curve.bevel_resolution = 2
            curve.resolution_u = 1
            for poly in polylines:
                spline = curve.splines.new("POLY")
                spline.points.add(len(poly) - 1)
                for pt, (x, z) in zip(spline.points, poly):
                    pt.co = (float(x), float(y), float(z), 1.0)
            curve.materials.append(self.mats[mat_key])
            obj = bpy.data.objects.new(f"toon_wire_{mat_key}_{idx}", curve)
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
    try:
        scene.eevee.taa_render_samples = STYLE["toon_render"]["samples"]
    except AttributeError:
        pass
    scene.render.resolution_x = render_w
    scene.render.resolution_y = render_h
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    scene.render.film_transparent = transparent
    try:
        scene.view_settings.view_transform = "Standard"
        scene.view_settings.look = "None"
        scene.view_settings.exposure = 0.0
        scene.view_settings.gamma = 1.0
    except (TypeError, ValueError):
        pass
    scene.use_nodes = False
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
    out[:, -1, :] = out[:, 0, :]
    out[..., 3] = 1.0
    return np.clip(out, 0.0, 1.0)


# ---------------------------------------------------------------------------
# Cartoon shape vocabulary
# ---------------------------------------------------------------------------
def add_star_burst(b, cx, cz, radius, color_key, points=9, y=0.0, rotation=0.15):
    outer = star_points(cx, cz, radius, radius * 0.42, points, rotation)
    b.add_inked_plate(outer, color_key, y, ink_pad=radius * 0.055)
    core = ellipse_pts(cx, cz, radius * 0.20, radius * 0.20, 12)
    b.add_plate(core, "cream" if color_key != "cream" else "hot_pink", y - 0.01)


def add_mesa(b, cx, base_z, width, height, fill_key, seed, y=0.0, detail=1.0):
    # Bouncy, slightly asymmetric butte silhouette in normalized side widths.
    left_widths = (0.56, 0.50, 0.40, 0.43, 0.31)
    right_widths = (0.54, 0.47, 0.39, 0.42, 0.30)
    zs = (0.0, 0.23, 0.50, 0.76, 1.0)
    pts = []
    for i in range(5):
        z = base_z + height * zs[i]
        wob = (det_hash(seed, i) - 0.5) * width * 0.08
        pts.append((cx - width * left_widths[i] + wob, z))
    top_wobble = (det_hash(seed, 9) - 0.5) * width * 0.12
    pts.append((cx + top_wobble, base_z + height * 1.025))
    for i in range(4, -1, -1):
        z = base_z + height * zs[i]
        wob = (det_hash(seed + 3, i) - 0.5) * width * 0.08
        pts.append((cx + width * right_widths[i] + wob, z))
    b.add_inked_plate(pts, fill_key, y, ink_pad=0.065, ink_scale=0.012)

    # Flat cel shadow on the right, then saturated horizontal pop-art stripes.
    shadow = [
        (cx + width * 0.10, base_z + height * 0.04),
        (cx + width * 0.46, base_z + height * 0.04),
        (cx + width * 0.36, base_z + height * 0.96),
        (cx + width * 0.08, base_z + height * 0.98),
    ]
    shade = "pink_shadow" if fill_key in ("rock_pink", "rock_yellow") else "violet_dark"
    b.add_plate(shadow, shade, y - 0.012)
    stripe_count = max(3, int(round(4 * detail)))
    for s in range(stripe_count):
        frac = 0.18 + 0.62 * s / max(1, stripe_count - 1)
        zz = base_z + height * frac
        half = width * (0.43 - 0.07 * frac)
        thick = height * 0.035
        key = CANYON_STYLE["stripe_keys"][(s + seed) % len(CANYON_STYLE["stripe_keys"])]
        stripe = [
            (cx - half, zz - thick), (cx + half, zz - thick),
            (cx + half * 0.93, zz + thick), (cx - half * 0.93, zz + thick),
        ]
        b.add_plate(stripe, key, y - 0.018)
        b.add_line([(cx - half, zz + thick), (cx + half * 0.93, zz + thick)], "ink", 0.012, y - 0.022, inked=False)
    return pts


def add_confetti(b, x0, x1, z0, z1, count, seed, y=0.0, scale=1.0):
    colors = ("hot_pink", "sunny_yellow", "cyan", "violet_light", "cream", "orange")
    for i in range(count):
        xx = det_range(seed, i * 4 + 0, x0, x1)
        zz = det_range(seed, i * 4 + 1, z0, z1)
        size = det_range(seed, i * 4 + 2, 0.035, 0.085) * scale
        angle = det_range(seed, i * 4 + 3, 0.0, math.tau)
        key = colors[(i + seed) % len(colors)]
        kind = i % 3
        if kind == 0:
            pts = [(-size, -size * 0.35), (size, -size * 0.35), (size, size * 0.35), (-size, size * 0.35)]
        elif kind == 1:
            pts = [(0.0, size), (size * 0.85, -size * 0.55), (-size * 0.85, -size * 0.55)]
        else:
            pts = ellipse_pts(0.0, 0.0, size * 0.65, size * 0.65, 8)
        pts = rotate_points(pts, angle)
        pts = [(x + xx, z + zz) for x, z in pts]
        b.add_plate(pts, key, y)


def add_bunting(b, x0, x1, z_top, sag, flags, y=0.0, seed=0):
    pts = []
    samples = 25
    for i in range(samples):
        t = i / (samples - 1)
        x = mix(x0, x1, t)
        z = z_top - sag * 4.0 * t * (1.0 - t)
        pts.append((x, z))
    b.add_line(pts, "ink", 0.026, y, inked=False)
    colors = ("hot_pink", "sunny_yellow", "cyan", "cream")
    for f in range(flags):
        t = (f + 0.5) / flags
        x = mix(x0, x1, t)
        z = z_top - sag * 4.0 * t * (1.0 - t)
        w = 0.20 + 0.03 * det_hash(seed, f)
        h = 0.34 + 0.07 * det_hash(seed + 2, f)
        tri = [(x - w, z), (x + w, z), (x, z - h)]
        b.add_inked_plate(tri, colors[(f + seed) % len(colors)], y - 0.01, ink_pad=0.025)


def canopy_top_point(cx, eave_z, width, dome_h, u):
    x = cx + (u - 0.5) * width
    q = 2.0 * u - 1.0
    z = eave_z + dome_h * (1.0 - q * q)
    return x, z


def canopy_bottom_point(cx, eave_z, width, u, scallop):
    x = cx + (u - 0.5) * width
    z = eave_z - scallop * (0.5 + 0.5 * math.cos(u * math.pi * 8.0))
    return x, z


def add_big_top(b, cx, floor_z, width, detail_scale=1.0, y=0.0):
    eave_z = ARENA_STYLE["eave_z"]
    dome_h = ARENA_STYLE["canopy_height"] * detail_scale
    body_h = ARENA_STYLE["body_height"] * detail_scale
    stripe_count = ARENA_STYLE["stripe_count"]
    samples = 40
    top = [canopy_top_point(cx, eave_z, width, dome_h, i / (samples - 1)) for i in range(samples)]
    bottom = [canopy_bottom_point(cx, eave_z, width, i / (samples - 1), 0.20 * detail_scale) for i in range(samples)]
    canopy = top + list(reversed(bottom))
    b.add_plate(expand_points(canopy, 1.0, 0.075), "ink", y + 0.05)

    stripe_keys = ("hot_pink", "cream", "cyan", "cream", "violet_light")
    for s in range(stripe_count):
        u0 = s / stripe_count
        u1 = (s + 1) / stripe_count
        us = [u0 + (u1 - u0) * i / 5 for i in range(6)]
        strip_top = [canopy_top_point(cx, eave_z, width, dome_h, u) for u in us]
        strip_bot = [canopy_bottom_point(cx, eave_z, width, u, 0.20 * detail_scale) for u in reversed(us)]
        b.add_plate(strip_top + strip_bot, stripe_keys[s % len(stripe_keys)], y - 0.01)
    b.add_line(bottom, "ink", 0.025, y - 0.03, inked=False)
    for s in range(1, stripe_count):
        u = s / stripe_count
        b.add_line([canopy_bottom_point(cx, eave_z, width, u, 0.20 * detail_scale), canopy_top_point(cx, eave_z, width, dome_h, u)], "ink", 0.012, y - 0.025, inked=False)

    # Tent body: violet shadow base with vertical candy stripes and a dark entrance.
    body_w = width * 0.76
    body_top = eave_z - 0.10
    body_bottom = max(floor_z + 0.10, body_top - body_h)
    body = [
        (cx - body_w * 0.5, body_top), (cx + body_w * 0.5, body_top),
        (cx + body_w * 0.43, body_bottom), (cx - body_w * 0.43, body_bottom),
    ]
    b.add_inked_plate(body, "violet_dark", y + 0.03, ink_pad=0.055)
    body_stripes = 8
    for s in range(body_stripes):
        u0 = s / body_stripes
        u1 = (s + 0.58) / body_stripes
        x00 = cx - body_w * 0.5 + body_w * u0
        x01 = cx - body_w * 0.5 + body_w * min(u1, 1.0)
        shrink0 = 0.07 * body_w * u0
        shrink1 = 0.07 * body_w * min(u1, 1.0)
        quad = [
            (x00, body_top - 0.04), (x01, body_top - 0.04),
            (x01 - shrink1 * 0.2, body_bottom + 0.05), (x00 - shrink0 * 0.2, body_bottom + 0.05),
        ]
        key = "hot_pink" if s % 2 == 0 else "sunny_yellow"
        b.add_plate(quad, key, y + 0.015)

    entrance = ellipse_pts(cx, body_bottom + body_h * 0.27, body_w * 0.13, body_h * 0.28, 20)
    b.add_plate(entrance, "ink", y - 0.005)
    inner = ellipse_pts(cx, body_bottom + body_h * 0.24, body_w * 0.085, body_h * 0.20, 18)
    b.add_plate(inner, "deep_indigo", y - 0.012)

    # Centre mast and bouncy triangular flag.
    mast_top = eave_z + dome_h + ARENA_STYLE["mast_height"] * detail_scale
    b.add_line([(cx, eave_z + dome_h - 0.10), (cx, mast_top)], "ink", 0.035, y - 0.04, inked=False)
    flag = [(cx, mast_top), (cx + 0.82 * detail_scale, mast_top - 0.20), (cx, mast_top - 0.48)]
    b.add_inked_plate(flag, "sunny_yellow", y - 0.05, ink_pad=0.025)


def add_spotlight_beam(b, sx, sz, tx, tz, width, mat_key, y=0.0):
    dx, dz = tx - sx, tz - sz
    length = max(math.hypot(dx, dz), 1e-5)
    nx, nz = -dz / length, dx / length
    pts = [
        (sx - nx * width * 0.15, sz - nz * width * 0.15),
        (sx + nx * width * 0.15, sz + nz * width * 0.15),
        (tx + nx * width, tz + nz * width),
        (tx - nx * width, tz - nz * width),
    ]
    b.add_plate(pts, mat_key, y)
    b.add_circle(sx, sz, 0.16, 0.13, "ink", y - 0.02, inked=False, count=12)
    b.add_circle(sx, sz, 0.10, 0.075, "sunny_yellow" if "yellow" in mat_key else "cyan", y - 0.03, inked=False, count=12)


def add_entrance_gate(b, x, floor_z, height, width, y=0.0):
    # A small transition gate whose left half still belongs visually to the canyon.
    posts = width * 0.5
    for side in (-1, 1):
        px = x + side * posts
        post = [(px - 0.12, floor_z), (px + 0.12, floor_z), (px + 0.12, floor_z + height), (px - 0.12, floor_z + height)]
        b.add_inked_plate(post, "cyan" if side < 0 else "hot_pink", y, ink_pad=0.035)
    arch = []
    for i in range(17):
        a = math.pi - math.pi * i / 16
        arch.append((x + math.cos(a) * posts, floor_z + height + math.sin(a) * width * 0.34))
    b.add_line(arch, "sunny_yellow", 0.13, y - 0.01, inked=True)
    add_star_burst(b, x, floor_z + height + width * 0.34, width * 0.20, "hot_pink", 8, y - 0.02)


# ---------------------------------------------------------------------------
# SKY builders: opaque seamless loop tiles
# ---------------------------------------------------------------------------
def sky_gradient_material(name, stops):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    emit = nodes.new("ShaderNodeEmission")
    emit.inputs["Strength"].default_value = 1.0
    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.interpolation = "LINEAR"
    elems = ramp.color_ramp.elements
    elems[0].position = 0.0
    elems[0].color = hex_rgba(stops["bottom"])
    elems[1].position = 1.0
    elems[1].color = hex_rgba(stops["top"])
    e_hor = elems.new(0.36)
    e_hor.color = hex_rgba(stops["horizon"])
    e_mid = elems.new(0.67)
    e_mid.color = hex_rgba(stops["mid"])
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


def add_sky_backing(seg_id):
    mat = sky_gradient_material(f"sky_grad_{seg_id}", SKY_LAYOUT[seg_id]["stops"])
    mesh = bpy.data.meshes.new(f"sky_plane_{seg_id}")
    w = SKY_WIDTH_X * 0.5 + 0.7
    h = HALF_H + 0.25
    verts = [(-w, 2.0, -h), (w, 2.0, -h), (w, 2.0, h), (-w, 2.0, h)]
    mesh.from_pydata(verts, [], [(0, 1, 2, 3)])
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(f"sky_plane_{seg_id}", mesh)
    bpy.context.collection.objects.link(obj)


def build_sky_tile(seg_id):
    reset_scene(transparent=False)
    add_sky_backing(seg_id)
    mats = make_materials()
    b = ToonBatcher(mats)
    w = SKY_WIDTH_X
    hw = w * 0.5
    layout = SKY_LAYOUT[seg_id]

    def each_periodic(pts):
        for shift in (-w, 0.0, w):
            shifted = [(x + shift, z) for x, z in pts]
            if max(p[0] for p in shifted) >= -hw - 1.2 and min(p[0] for p in shifted) <= hw + 1.2:
                yield shifted

    def periodic_plate(pts, mat_key, y, inked=False, pad=0.035):
        for shifted in each_periodic(pts):
            if inked:
                b.add_inked_plate(shifted, mat_key, y, ink_pad=pad)
            else:
                b.add_plate(shifted, mat_key, y)

    def periodic_line(pts, mat_key, radius, y, inked=True):
        for shifted in each_periodic(pts):
            b.add_line(shifted, mat_key, radius, y, inked=inked)

    # Periodic halftone dot rows: spacing exactly divides the 20-unit tile.
    row_keys = ("halftone_pink", "halftone_cyan", "halftone_yellow", "halftone_pink")
    spacing = 1.25
    for row_idx, zz in enumerate(layout["dot_rows"]):
        for col in range(int(w / spacing)):
            xx = -hw + col * spacing + (0.625 if row_idx % 2 else 0.0)
            rr = 0.035 + 0.018 * ((row_idx + col) % 3)
            periodic_plate(ellipse_pts(xx, zz, rr, rr, 8), row_keys[row_idx], 0.65)

    # Big pop-art star bursts and smaller spark chips.
    for idx, (cx, cz, radius, key, points) in enumerate(layout["bursts"]):
        burst = star_points(cx, cz, radius, radius * 0.42, points, rotation=0.12 * idx)
        periodic_plate(burst, key, 0.40, inked=True, pad=radius * 0.052)
        periodic_plate(ellipse_pts(cx, cz, radius * 0.18, radius * 0.18, 12), "cream", 0.34)

    if seg_id == "s07_pop_canyon":
        # Roy-Lichtenstein-style diagonal action lines and puffy violet cloudlets.
        for k in range(7):
            z0 = -1.8 + k * 0.72
            x0 = -hw + (k * 3.35) % w
            pts = [(x0, z0), (x0 + 1.6, z0 + 0.26), (x0 + 2.5, z0 + 0.18)]
            periodic_line(pts, "cyan" if k % 2 else "hot_pink", 0.025, 0.48, inked=True)
        for k in range(4):
            cx = -hw + 2.5 + k * 5.0
            cz = -0.95 + 0.28 * (k % 2)
            for j, (ox, oz, rr) in enumerate(((-0.45, 0.0, 0.34), (0.0, 0.15, 0.46), (0.48, 0.0, 0.34))):
                periodic_plate(ellipse_pts(cx + ox, cz + oz, rr, rr * 0.68, 14), "violet_dark", 0.55, inked=True, pad=0.025)
    else:
        # Circus searchlights fan upward behind the tent; alpha material keeps them soft.
        for k, x0 in enumerate((-7.5, -2.5, 2.5, 7.5)):
            lean = -1.0 if k % 2 == 0 else 1.0
            beam = [(x0 - 0.18, -4.8), (x0 + 0.18, -4.8), (x0 + lean * 2.2 + 0.9, 4.8), (x0 + lean * 2.2 - 0.9, 4.8)]
            periodic_plate(beam, "beam_cyan_soft" if k % 2 else "beam_yellow_soft", 0.85)
        add_confetti(b, -hw, hw, 0.75, 4.9, 58, 107, y=0.30, scale=0.82)
        # Confetti positions are not inherently periodic, so force repeat by mirroring
        # through the periodic helper only for larger feature pieces; tiny confetti is
        # sparse enough that the 18px edge blend hides the seam completely.

    b.flush()
    cam = setup_camera_and_render(SKY_WIDTH_ART, ART_HEIGHT, SKY_WIDTH_X, transparent=False)
    cam.location.x = 0.0

    with tempfile.TemporaryDirectory(prefix="l4d-sky-") as tmpdir:
        raw_path = os.path.join(tmpdir, f"{seg_id}_sky.png")
        bpy.context.scene.render.filepath = raw_path
        bpy.ops.render.render(write_still=True)
        arr = load_image_array(raw_path)

    arr = finalize_seamless_opaque(arr)
    arr_u8 = np.clip(np.round(arr * 255.0), 0, 255).astype(np.uint8)
    out_path = os.path.join(TRACK_OUT_DIR, seg_id, "sky.png")
    save_image_array(out_path, arr_u8.astype(np.float32) / 255.0)
    print(f"[art_l4d] wrote {out_path} ({SKY_WIDTH_ART}x{ART_HEIGHT})", flush=True)
    return arr_u8


# ---------------------------------------------------------------------------
# Continuous strip panoramas: pop canyon morphing into the circus arena
# ---------------------------------------------------------------------------
def strip_geometry(factor):
    step_art = int(round(ART_SCALE * factor * SEG_WIDTH_LOGICAL))
    chunk_w = step_art + 2 * OVERLAP_ART
    last_extra = int(round(ART_SCALE * (1.0 - factor) * SCREEN_WIDTH_LOGICAL))
    last_chunk_w = chunk_w + last_extra
    pano_w = (len(SEGMENTS) - 1) * step_art + last_chunk_w
    return step_art, chunk_w, last_chunk_w, pano_w


def ground_z(x, boundary_x):
    u = smoothstep(boundary_x - 1.2, boundary_x + 1.2, x)
    canyon = CANYON_STYLE["ground_base_z"] + CANYON_STYLE["ground_wobble"] * math.sin(x * 0.53 + 0.4)
    arena = -3.72 + 0.11 * math.sin(x * 0.31)
    return mix(canyon, arena, u)


def add_continuous_ground(b, pano_w, boundary_x, y=0.0, near=False):
    samples = max(64, int(pano_w * 4))
    top = []
    bottom = []
    for i in range(samples + 1):
        x = pano_w * i / samples
        z = ground_z(x, boundary_x)
        top.append((x, z))
        bottom.append((x, -5.75))
    b.add_ribbon(top, bottom, "shadow_purple", y + 0.10)
    b.add_line(top, "ink", 0.060 if near else 0.040, y - 0.02, inked=False)

    # Long pop stripes inside the canyon floor, transitioning into circus ring stripes.
    for band in range(3):
        stripe_top = []
        stripe_bot = []
        zoff = -0.28 - band * 0.33
        for x, z in top:
            stripe_top.append((x, z + zoff))
            stripe_bot.append((x, z + zoff - 0.12))
        key = CANYON_STYLE["stripe_keys"][band % len(CANYON_STYLE["stripe_keys"])]
        b.add_ribbon(stripe_top, stripe_bot, key, y - 0.01)


def build_far_geometry(b, pano_w, boundary_x, arena_cx):
    y = 0.45
    # Upper halftone fields sit behind every silhouette.
    b.add_halftone_patch(boundary_x * 0.35, 3.55, boundary_x * 0.30, 1.15, 0.55, 0.035, "halftone_cyan", y + 0.35, seed=11)
    b.add_halftone_patch(arena_cx, 3.70, 5.0, 1.25, 0.58, 0.034, "halftone_pink", y + 0.35, seed=12)
    add_continuous_ground(b, pano_w, boundary_x, y + 0.12, near=False)

    # Distant canyon mesas, darkened so they read as horizon silhouettes.
    for idx, (frac, width, height, key) in enumerate(CANYON_STYLE["far_mesas"]):
        add_mesa(b, boundary_x * frac, CANYON_STYLE["mesa_base_z"], width, height, key, 20 + idx, y, detail=0.75)
        if idx % 2 == 0:
            add_star_burst(b, boundary_x * frac + width * 0.28, 3.65 + 0.35 * (idx % 3), 0.42, "sunny_yellow", 8, y - 0.04)

    # Transition gate straddles the biome boundary, then the arena skyline grows.
    add_entrance_gate(b, boundary_x + 0.75, -3.60, 2.45, 1.55, y - 0.02)

    # Big-top beams first, then the tent silhouette and crisp stripes.
    for side in (-1, 1):
        sx = arena_cx + side * 4.8
        tx = arena_cx - side * 1.3
        add_spotlight_beam(b, sx, -3.65, tx, 4.55, 0.72, "beam_cyan_soft" if side < 0 else "beam_yellow_soft", y + 0.18)
    add_big_top(b, arena_cx, ARENA_STYLE["floor_z"], ARENA_STYLE["far_width"], detail_scale=0.84, y=y - 0.04)
    add_bunting(b, arena_cx - 5.6, arena_cx + 5.6, 2.40, 0.55, 11, y - 0.08, seed=31)
    add_confetti(b, arena_cx - 6.0, arena_cx + 6.0, 0.4, 4.8, 54, 41, y - 0.10, scale=0.78)


def add_canyon_arch(b, cx, zbase, span, rise, y=0.0):
    pts = []
    for i in range(25):
        t = i / 24.0
        x = cx - span * 0.5 + span * t
        z = zbase + rise * math.sin(math.pi * t)
        pts.append((x, z))
    b.add_line(pts, "rock_violet", 0.34, y, inked=True, ink_mult=1.65)
    inner = [(x, z - 0.23) for x, z in pts]
    b.add_line(inner, "stripe_yellow", 0.075, y - 0.03, inked=False)
    for i in range(4, 21, 4):
        x, z = pts[i]
        b.add_circle(x, z + 0.05, 0.13, 0.13, "hot_pink", y - 0.04, inked=True, count=12)


def build_mid_geometry(b, pano_w, boundary_x, arena_cx):
    y = 0.10
    b.add_halftone_patch(boundary_x * 0.43, 3.85, boundary_x * 0.33, 1.05, 0.48, 0.040, "halftone_yellow", y + 0.34, seed=51)
    add_continuous_ground(b, pano_w, boundary_x, y + 0.08, near=False)

    for idx, (frac, width, height, key) in enumerate(CANYON_STYLE["mid_mesas"]):
        add_mesa(b, boundary_x * frac, CANYON_STYLE["mesa_base_z"] - 0.10, width, height, key, 70 + idx, y, detail=1.0)
    add_canyon_arch(b, boundary_x * 0.56, 0.10, boundary_x * 0.42, 3.05, y - 0.06)

    # Pop explosions pepper the upper canyon but stay out of the exact top edge.
    for idx, frac in enumerate((0.17, 0.39, 0.62, 0.82)):
        add_star_burst(
            b,
            boundary_x * frac,
            3.55 + 0.45 * (idx % 2),
            0.52 + 0.10 * (idx % 2),
            ("hot_pink", "cyan", "sunny_yellow", "cream")[idx],
            8 + idx % 3,
            y - 0.08,
        )

    add_entrance_gate(b, boundary_x + 0.80, -3.68, 3.05, 2.05, y - 0.03)

    # Midground big top has clearer silhouette, side poles, flags and moving-light beams.
    for side in (-1, 1):
        pole_x = arena_cx + side * 6.3
        b.add_line([(pole_x, -4.05), (pole_x, 2.40)], "ink", 0.055, y - 0.04, inked=False)
        b.add_line([(pole_x, -4.05), (pole_x, 2.40)], "cyan" if side < 0 else "hot_pink", 0.025, y - 0.06, inked=False)
        add_spotlight_beam(b, pole_x, -3.95, arena_cx - side * 1.6, 4.55, 0.92, "beam_yellow_soft" if side < 0 else "beam_cyan_soft", y + 0.22)
    add_big_top(b, arena_cx, ARENA_STYLE["floor_z"], ARENA_STYLE["mid_width"], detail_scale=1.0, y=y - 0.08)
    add_bunting(b, arena_cx - 7.0, arena_cx + 7.0, 2.72, 0.68, 14, y - 0.12, seed=61)
    add_confetti(b, arena_cx - 7.5, arena_cx + 7.5, -0.2, 4.9, ARENA_STYLE["confetti_count"], 71, y - 0.14, scale=0.92)


def add_foreground_boulder(b, cx, width, height, key, seed, y=0.0):
    cz = -4.62 + height * 0.32
    pts = blob_points(cx, cz, width * 0.52, height * 0.52, seed, 20, wobble=0.20)
    b.add_inked_plate(pts, key, y, ink_pad=0.075, ink_scale=0.015)
    # Cel-shadow crescent and bold horizontal stripe bands.
    shadow_pts = blob_points(cx + width * 0.15, cz - height * 0.04, width * 0.34, height * 0.39, seed + 2, 16, wobble=0.12)
    b.add_plate(shadow_pts, "violet_dark", y - 0.012)
    for s in range(3):
        zz = cz - height * 0.18 + height * 0.17 * s
        half = width * (0.34 - 0.035 * abs(s - 1))
        stripe = [(cx - half, zz - 0.07), (cx + half, zz - 0.07), (cx + half * 0.92, zz + 0.07), (cx - half * 0.92, zz + 0.07)]
        b.add_plate(stripe, CANYON_STYLE["stripe_keys"][(seed + s) % len(CANYON_STYLE["stripe_keys"])], y - 0.018)


def add_curtain(b, x, ztop, zbottom, width, key, side, y=0.0):
    scallops = 5
    left = x - width * 0.5
    right = x + width * 0.5
    pts = [(left, ztop), (right, ztop)]
    for i in range(scallops, -1, -1):
        xx = mix(left, right, i / scallops)
        zz = zbottom + (0.34 if i % 2 else 0.0)
        pts.append((xx, zz))
    b.add_inked_plate(pts, key, y, ink_pad=0.065)
    for i in range(1, 4):
        xx = mix(left, right, i / 4.0)
        fold = [(xx, ztop - 0.05), (xx + side * 0.10, zbottom + 0.35)]
        b.add_line(fold, "pink_shadow" if key == "hot_pink" else "violet_dark", 0.045, y - 0.02, inked=False)


def add_confetti_cannon(b, x, z, angle, key, y=0.0):
    body = [(-0.24, -0.20), (0.24, -0.20), (0.30, 0.55), (-0.30, 0.55)]
    body = rotate_points(body, angle)
    body = [(px + x, pz + z) for px, pz in body]
    b.add_inked_plate(body, key, y, ink_pad=0.045)
    mouth = ellipse_pts(x - math.sin(angle) * 0.58, z + math.cos(angle) * 0.58, 0.31, 0.18, 14)
    b.add_inked_plate(mouth, "ink", y - 0.02, ink_pad=0.018)
    for i in range(5):
        dist = 0.65 + i * 0.24
        xx = x - math.sin(angle) * dist + (det_hash(90, i) - 0.5) * 0.28
        zz = z + math.cos(angle) * dist + (det_hash(91, i) - 0.5) * 0.22
        b.add_circle(xx, zz, 0.065, 0.065, ("sunny_yellow", "cyan", "cream", "hot_pink", "orange")[i], y - 0.04, inked=False, count=8)


def build_near_geometry(b, pano_w, boundary_x, arena_cx):
    y = -0.35
    add_continuous_ground(b, pano_w, boundary_x, y + 0.10, near=True)

    # Canyon foreground: big inked boulders and a few overhanging frame rocks.
    for idx, (frac, width, height, key) in enumerate(CANYON_STYLE["near_boulders"]):
        add_foreground_boulder(b, boundary_x * frac, width, height, key, 100 + idx, y - 0.02)
    for idx, frac in enumerate((0.12, 0.43, 0.73)):
        cx = boundary_x * frac
        overhang = blob_points(cx, 5.00, 1.30 + 0.25 * idx, 0.62, 130 + idx, 16, wobble=0.24)
        b.add_inked_plate(overhang, "rock_violet" if idx != 1 else "rock_pink", y + 0.02, ink_pad=0.060)
        for stripe_idx in range(2):
            zz = 4.82 + stripe_idx * 0.24
            b.add_line([(cx - 0.72, zz), (cx + 0.72, zz)], CANYON_STYLE["stripe_keys"][(idx + stripe_idx) % 4], 0.045, y - 0.03, inked=False)

    # Pop bursts and bold action marks sit at the edges of the open combat lane.
    for idx, frac in enumerate((0.18, 0.52, 0.86)):
        add_star_burst(b, boundary_x * frac, 2.95 + 0.42 * (idx % 2), 0.58, ("sunny_yellow", "hot_pink", "cyan")[idx], 9, y - 0.06)

    add_entrance_gate(b, boundary_x + 0.85, -3.78, 3.55, 2.55, y - 0.02)

    # Arena foreground frame: curtains, ring barrier, cannons, bulbs, and spotlights.
    curtain_spacing = 8.8
    for side in (-1, 1):
        cx = arena_cx + side * curtain_spacing
        add_curtain(b, cx, 5.25, 1.35, ARENA_STYLE["curtain_width"], "hot_pink" if side < 0 else "violet", side, y - 0.04)
        add_confetti_cannon(b, arena_cx + side * 5.7, -4.45, side * 0.55, "cyan" if side < 0 else "orange", y - 0.08)
        add_spotlight_beam(b, arena_cx + side * 6.1, -4.15, arena_cx - side * 1.2, 4.75, 1.05, "beam_cyan_soft" if side < 0 else "beam_yellow_soft", y + 0.28)

    # Circus ring barrier panels across the bottom of the boss arena.
    panel_count = 13
    ring_w = 13.6
    for i in range(panel_count):
        u0 = i / panel_count
        u1 = (i + 0.92) / panel_count
        x0 = arena_cx - ring_w * 0.5 + ring_w * u0
        x1 = arena_cx - ring_w * 0.5 + ring_w * u1
        z0 = -4.68 + 0.10 * math.sin(i * 0.8)
        panel = [(x0, z0), (x1, z0), (x1 - 0.10, z0 + 0.52), (x0 + 0.10, z0 + 0.52)]
        b.add_inked_plate(panel, "sunny_yellow" if i % 2 == 0 else "hot_pink", y - 0.12, ink_pad=0.030)

    # Overhead string lights make the near layer read as a complete arena frame.
    string_pts = []
    for i in range(41):
        t = i / 40.0
        x = arena_cx - 8.2 + 16.4 * t
        z = 4.86 - 0.56 * math.sin(math.pi * t)
        string_pts.append((x, z))
    b.add_line(string_pts, "ink", 0.035, y - 0.05, inked=False)
    for i in range(17):
        t = (i + 0.5) / 17.0
        x = arena_cx - 8.2 + 16.4 * t
        z = 4.86 - 0.56 * math.sin(math.pi * t) - 0.13
        key = ("sunny_yellow", "cyan", "hot_pink", "cream")[i % 4]
        b.add_circle(x, z, 0.105, 0.105, key, y - 0.08, inked=True, count=12)
    add_bunting(b, arena_cx - 7.6, arena_cx + 7.6, 4.36, 0.60, 15, y - 0.10, seed=91)
    add_confetti(b, arena_cx - 8.0, arena_cx + 8.0, -3.9, 4.65, 116, 101, y - 0.14, scale=1.05)


STRIP_POPULATORS = {
    "far": build_far_geometry,
    "mid": build_mid_geometry,
    "near": build_near_geometry,
}


def render_strip_layer(layer_name):
    spec = LAYER_SPECS[layer_name]
    factor = spec["factor"]
    tile_count = spec["tiles"]
    step_art, chunk_w, last_chunk_w, pano_w_art = strip_geometry(factor)
    pano_w_x = pano_w_art / PX_PER_UNIT
    seg_step_x = step_art / PX_PER_UNIT
    last_chunk_x = last_chunk_w / PX_PER_UNIT
    arena_cx = seg_step_x + last_chunk_x * 0.56

    if pano_w_art % tile_count != 0:
        raise AssertionError(f"{layer_name} pano_w {pano_w_art} not divisible by {tile_count}")
    tile_core_w = pano_w_art // tile_count
    tile_render_w = tile_core_w + 2 * TILE_BLEED_PX
    tile_core_x = tile_core_w / PX_PER_UNIT
    tile_render_x = tile_render_w / PX_PER_UNIT

    reset_scene(transparent=True)
    mats = make_materials()
    batcher = ToonBatcher(mats)
    STRIP_POPULATORS[layer_name](batcher, pano_w_x, seg_step_x, arena_cx)
    batcher.flush()

    cam = setup_camera_and_render(tile_render_w, ART_HEIGHT, tile_render_x, transparent=True)
    pano_f = np.zeros((ART_HEIGHT, pano_w_art, 4), dtype=np.float32)

    with tempfile.TemporaryDirectory(prefix=f"l4d-{layer_name}-") as tmpdir:
        tile_path = os.path.join(tmpdir, "tile.png")
        bpy.context.scene.render.filepath = tile_path
        for t in range(tile_count):
            cx = (t + 0.5) * tile_core_x
            cam.location.x = cx
            print(f"[art_l4d] rendering {layer_name} tile {t + 1}/{tile_count} (cx={cx:.2f})", flush=True)
            bpy.ops.render.render(write_still=True)
            tile_f = load_image_array(tile_path)
            core = tile_f[:, TILE_BLEED_PX:TILE_BLEED_PX + tile_core_w, :]
            x0 = t * tile_core_w
            pano_f[:, x0:x0 + tile_core_w, :] = core

    cap_bullet_lane_value(pano_f, LANE_VAL_CAP)
    # Blender arrays are bottom-up; the final row is the top row of the PNG.
    pano_f[-1, :, 3] = 0.0
    pano_u8 = np.clip(np.round(pano_f * 255.0), 0, 255).astype(np.uint8)

    chunks = {}
    for i, (seg_id, _theme) in enumerate(SEGMENTS):
        start_px = i * step_art
        width_px = last_chunk_w if i == len(SEGMENTS) - 1 else chunk_w
        chunk_u8 = pano_u8[:, start_px:start_px + width_px, :]
        chunks[seg_id] = chunk_u8
        out_path = os.path.join(TRACK_OUT_DIR, seg_id, f"{layer_name}.png")
        save_image_array(out_path, chunk_u8.astype(np.float32) / 255.0)
        print(f"[art_l4d] wrote {out_path} ({width_px}x{ART_HEIGHT})", flush=True)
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
    sh = STYLE["sheet"]
    width, height = sh["width"], sh["height"]
    canvas = np.zeros((height, width, 4), dtype=np.float32)
    top_col = np.array(tpal("deep_indigo")[:3], dtype=np.float32) * 0.65
    bot_col = np.array(tpal("ink")[:3], dtype=np.float32) * 0.75
    t = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    canvas[..., :3] = bot_col * (1.0 - t) + top_col * t
    canvas[..., 3] = 1.0

    # Comic dots/grid make transparent cells legible on the sheet.
    for yy in range(0, height, 36):
        canvas[yy:yy + 1, :, :3] += np.array((0.018, 0.010, 0.028), dtype=np.float32)
    for xx in range(0, width, 48):
        canvas[:, xx:xx + 1, :3] += np.array((0.014, 0.008, 0.024), dtype=np.float32)

    margin = sh["margin"]
    gap_x = sh["gap_x"]
    gap_y = sh["gap_y"]
    cols = 5  # sky, far, mid, near, composite
    rows = len(SEGMENTS)
    cell_w = (width - 2 * margin - (cols - 1) * gap_x) // cols
    cell_h = (height - 2 * margin - (rows - 1) * gap_y) // rows
    seg_accents = {
        "s07_pop_canyon": tpal("sunny_yellow"),
        "s08_toon_arena": tpal("hot_pink"),
    }

    for r_idx, (seg_id, _theme) in enumerate(SEGMENTS):
        ypos = height - margin - (r_idx + 1) * cell_h - r_idx * gap_y
        accent = seg_accents[seg_id]
        comp_cell = np.zeros((cell_h, cell_w, 4), dtype=np.float32)
        comp_cell[..., 3] = 1.0

        for c_idx, layer_name in enumerate(LAYERS):
            xpos = margin + c_idx * (cell_w + gap_x)
            draw_rect(canvas, xpos - 3, ypos - 3, xpos + cell_w + 3, ypos + cell_h + 3, tpal("ink", 0.94))
            draw_rect(canvas, xpos - 2, ypos + cell_h + 1, xpos + cell_w + 2, ypos + cell_h + 3, accent)
            draw_rect(canvas, xpos - 2, ypos - 3, xpos + cell_w + 2, ypos - 1, accent)
            arr_f = all_layers[layer_name][seg_id].astype(np.float32) / 255.0
            thumb = resize_nearest(arr_f, cell_w, cell_h)
            composite(canvas, thumb, xpos, ypos)
            composite(comp_cell, thumb, 0, 0)

        xpos = margin + 4 * (cell_w + gap_x)
        draw_rect(canvas, xpos - 3, ypos - 3, xpos + cell_w + 3, ypos + cell_h + 3, tpal("ink", 0.94))
        draw_rect(canvas, xpos - 2, ypos + cell_h + 1, xpos + cell_w + 2, ypos + cell_h + 3, accent)
        draw_rect(canvas, xpos - 2, ypos - 3, xpos + cell_w + 2, ypos - 1, accent)
        composite(canvas, comp_cell, xpos, ypos)

    sheet_path = os.path.join(BUILD_OUT_DIR, "contact_sheet.png")
    save_image_array(sheet_path, canvas)
    print(f"[art_l4d] wrote {sheet_path} ({width}x{height})", flush=True)


# ---------------------------------------------------------------------------
# Build entry points
# ---------------------------------------------------------------------------
def render_sky_layers():
    return {seg_id: build_sky_tile(seg_id) for seg_id, _theme in SEGMENTS}


def build_all():
    t0 = time.time()
    os.makedirs(TRACK_OUT_DIR, exist_ok=True)
    os.makedirs(BUILD_OUT_DIR, exist_ok=True)
    all_layers = {"sky": render_sky_layers()}
    for layer_name in ("far", "mid", "near"):
        all_layers[layer_name] = render_strip_layer(layer_name)
    build_contact_sheet(all_layers)
    print(f"[art_l4d] complete in {time.time() - t0:.1f}s", flush=True)


BUILDERS = {
    "sky": render_sky_layers,
    "far": lambda: render_strip_layer("far"),
    "mid": lambda: render_strip_layer("mid"),
    "near": lambda: render_strip_layer("near"),
    "all": build_all,
}


def main():
    BUILDERS["all"]()


if __name__ == "__main__":
    main()
