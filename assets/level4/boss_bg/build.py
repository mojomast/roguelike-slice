"""Procedural Level 4 (CEL SHOCK) boss-fight parallax backdrop builder (ART-L4BOSSBG).

Renders a three-layer boss-fight backdrop for Level 4 'Cel Shock', used while a
boss is on screen (LevelDef.boss_backgrounds):
  - far.png  : 1920x1080 RGBA transparent, seamless horizontal loop tile
               (giant comic-panel stage wall with spotlights and halftone sky)
  - mid.png  : 1920x1080 RGBA transparent, seamless horizontal loop tile
               (cartoon curtains, stage lights and bouncy props)
  - near.png : 1920x1080 RGBA transparent, seamless horizontal loop tile
               (bold ink-outlined foreground props framing top and bottom,
               mostly transparent)
  - contact_sheet.png : 1920x1080 RGBA 2x2 overview (far, mid, near, composite)

Matches the Level 4 Cel Shock TOON style and 1.5x loop-tile dimensions
(1920x1080, 16:9) from assets/level4/track/_build_d and assets/level3/boss_bg,
tuned darker and more dramatic with heavy black ink outlines, cel shading,
saturated fills, halftone dots, and bold silhouettes for boss-fight readability.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level4/boss_bg/build.py

Set LEVEL4_BOSS_BG_OUT to redirect output to a custom directory.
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
SHARED_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "..", "level1", "_shared"))
if SHARED_DIR not in sys.path:
    sys.path.insert(0, SHARED_DIR)
import neon_style  # noqa: E402

ENV_OUT = os.environ.get("LEVEL4_BOSS_BG_OUT")
OUT_DIR = os.path.abspath(ENV_OUT) if ENV_OUT else SCRIPT_DIR

# ---------------------------------------------------------------------------
# Data-driven geometry, scale, and render constants
# ---------------------------------------------------------------------------
ART_SCALE = 1.5
SCREEN_WIDTH_LOGICAL = 1280
ART_WIDTH = int(round(ART_SCALE * SCREEN_WIDTH_LOGICAL))  # 1920 px
ART_HEIGHT = 1080
PX_PER_UNIT = 96.0  # 1080 px = 11.25 world units; 1920 px = 20.0 world units
WORLD_W = ART_WIDTH / PX_PER_UNIT    # 20.0
WORLD_H = ART_HEIGHT / PX_PER_UNIT   # 11.25
HALF_W = WORLD_W * 0.5               # 10.0
HALF_H = WORLD_H * 0.5               # 5.625
TILE_BLEED_PX = 192                  # 2.0 world units per side for seamless crop

# Bullet-lane readability clamp (120..600 logical px -> 180..900 art px)
LANE_Y_TOP = 180
LANE_Y_BOT = 900
LANE_VAL_CAP = 0.56

LAYERS = ("far", "mid", "near")

EXPECTED_SIZES = {
    "far": (ART_WIDTH, ART_HEIGHT),
    "mid": (ART_WIDTH, ART_HEIGHT),
    "near": (ART_WIDTH, ART_HEIGHT),
    "contact_sheet": (ART_WIDTH, ART_HEIGHT),
}

SEED_FAR = 4109
SEED_MID = 4217
SEED_NEAR = 4327

# Top-row safety ceiling: keeps alpha == 0 on row 0 (z = +5.625)
TOP_SAFE_Z = 5.32
BOT_SAFE_Z = -5.42

STYLE = copy.deepcopy(neon_style.STYLE)
STYLE.update({
    "toon_palette": {
        # Heavy comic ink & deep dramatic stage shadows (darker than normal track)
        "ink": "#0b0714",
        "void_indigo": "#120c2c",
        "wall_violet": "#1f1140",
        "wall_plum": "#2e134b",
        "wall_indigo": "#181444",
        "panel_shade": "#150a30",
        # Darker, dramatic cel-shaded hot pink / magenta
        "pink_deep": "#540c36",
        "pink_shadow": "#821455",
        "hot_pink": "#c4207c",
        "pink_pop": "#e03a96",
        # Darker, dramatic cel-shaded sunny yellow / gold
        "yellow_shadow": "#8f4f0e",
        "sunny_yellow": "#cc9618",
        "yellow_pop": "#e8bc2e",
        # Darker, dramatic cel-shaded cyan / teal
        "cyan_shadow": "#0c5275",
        "cyan": "#1698b8",
        "cyan_pop": "#2ec8e6",
        # Darker, dramatic cel-shaded violet
        "violet_shadow": "#24104b",
        "violet": "#5320b0",
        "violet_pop": "#7a44d6",
        # Muted cream & stage metal for lights / trim
        "cream": "#dfd08c",
        "stage_metal": "#2b2442",
        "stage_metal_hi": "#483d6b",
    },
    "toon_render": {
        "samples": 2,
        "ink_pad": 0.085,
        "line_ink_mult": 2.35,
        "dot_segments": 10,
    },
    "far_layout": {
        "wall_bottom_z": -5.28,
        "wall_top_z": 2.25,
        "gutter_half_w": 0.15,
        "panels": (
            # (x0, x1, fill_key, shade_key, accent_key)
            (-10.0, -5.2, "wall_violet", "panel_shade", "pink_deep"),
            (-5.2, 0.2, "wall_indigo", "void_indigo", "cyan_shadow"),
            (0.2, 5.4, "wall_plum", "panel_shade", "violet_shadow"),
            (5.4, 10.0, "wall_violet", "void_indigo", "pink_deep"),
        ),
        "spotlights": (
            # (sx, sz, tx, tz, width, mat_key, lamp_key)
            (-7.8, -4.55, -3.2, 4.95, 1.35, "beam_cyan_soft", "cyan_pop"),
            (-2.4, -4.55, 2.8, 4.95, 1.45, "beam_yellow_soft", "yellow_pop"),
            (2.6, -4.55, -2.5, 4.95, 1.40, "beam_pink_soft", "pink_pop"),
            (7.6, -4.55, 3.0, 4.95, 1.35, "beam_cyan_soft", "cyan_pop"),
        ),
        "bursts": (
            (-7.4, 3.85, 0.88, "hot_pink", 8),
            (-1.2, 4.10, 0.96, "sunny_yellow", 9),
            (5.0, 3.75, 0.84, "cyan", 8),
        ),
    },
    "mid_layout": {
        "valance_top_z": 5.12,
        "valance_bot_z": 3.55,
        "curtain_xs": (-8.4, -1.6, 1.6, 8.4),
        "stage_deck_z": -4.25,
        "truss_z": 4.55,
        "rig_lights": (
            (-6.5, 4.45, -4.0, -2.2, 0.95, "beam_yellow_soft", "yellow_pop"),
            (-0.2, 4.45, 2.2, -2.4, 1.00, "beam_cyan_soft", "cyan_pop"),
            (6.2, 4.45, 3.8, -2.2, 0.95, "beam_pink_soft", "pink_pop"),
        ),
    },
    "near_layout": {
        "top_z_hi": 5.18,
        "top_z_lo": 3.82,
        "bot_z_hi": -3.82,
        "bot_z_lo": -5.35,
    },
    "sheet": {
        "width": ART_WIDTH,
        "height": ART_HEIGHT,
        "margin": 26,
        "gap_x": 20,
        "gap_y": 20,
    },
})


# ---------------------------------------------------------------------------
# Deterministic math & color helpers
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


def rect_pts(x0, z0, x1, z1):
    return [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]


def clamp_pts_z(pts, z_min=BOT_SAFE_Z, z_max=TOP_SAFE_Z):
    return [(x, max(z_min, min(z_max, z))) for x, z in pts]


# ---------------------------------------------------------------------------
# Blender scene, materials, periodic inked 2D batcher, and image IO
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
        scene.world.use_nodes = False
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
    for key in STYLE["toon_palette"]:
        mats[key] = emission_material(key, tpal(key), 1.0)
    mats["beam_cyan_soft"] = alpha_emission_material("beam_cyan_soft", tpal("cyan_pop"), 0.20, 0.90)
    mats["beam_yellow_soft"] = alpha_emission_material("beam_yellow_soft", tpal("yellow_pop"), 0.18, 0.90)
    mats["beam_pink_soft"] = alpha_emission_material("beam_pink_soft", tpal("pink_pop"), 0.18, 0.90)
    mats["halftone_pink"] = alpha_emission_material("halftone_pink", tpal("hot_pink"), 0.42, 0.88)
    mats["halftone_cyan"] = alpha_emission_material("halftone_cyan", tpal("cyan"), 0.38, 0.88)
    mats["halftone_yellow"] = alpha_emission_material("halftone_yellow", tpal("sunny_yellow"), 0.38, 0.88)
    mats["halftone_violet"] = alpha_emission_material("halftone_violet", tpal("violet_pop"), 0.34, 0.85)
    return mats


class PeriodicToonBatcher:
    """Batch flat XZ plates and beveled polylines tiled periodically across WORLD_W."""

    def __init__(self, mats):
        self.mats = mats
        self.plates = {}
        self.wires = {}
        self.bleed_x = HALF_W + (TILE_BLEED_PX / PX_PER_UNIT) + 1.5

    def _periodic_shifts(self, pts):
        xs = [p[0] for p in pts]
        lo, hi = min(xs), max(xs)
        for shift in (-WORLD_W, 0.0, WORLD_W):
            if hi + shift >= -self.bleed_x and lo + shift <= self.bleed_x:
                yield [(x + shift, z) for x, z in pts]

    def _add_raw_plate(self, pts, mat_key, y):
        if len(pts) < 3:
            return
        key = (mat_key, round(float(y), 3))
        verts, faces = self.plates.setdefault(key, ([], []))
        base = len(verts)
        for x, z in pts:
            verts.append((float(x), float(y), float(z)))
        faces.append(tuple(range(base, base + len(pts))))

    def add_plate(self, pts, mat_key, y=0.0):
        clamped = clamp_pts_z(pts)
        for shifted in self._periodic_shifts(clamped):
            self._add_raw_plate(shifted, mat_key, y)

    def add_inked_plate(self, pts, mat_key, y=0.0, ink_pad=None, ink_scale=0.0):
        pad = STYLE["toon_render"]["ink_pad"] if ink_pad is None else ink_pad
        clamped = clamp_pts_z(pts)
        ink_pts = clamp_pts_z(expand_points(clamped, scale=1.0 + ink_scale, pad=pad))
        for shifted in self._periodic_shifts(ink_pts):
            self._add_raw_plate(shifted, "ink", y + 0.045)
        for shifted in self._periodic_shifts(clamped):
            self._add_raw_plate(shifted, mat_key, y)

    def add_line(self, pts, mat_key, radius, y=0.0, inked=True, ink_mult=None):
        if len(pts) < 2:
            return
        clamped = clamp_pts_z(pts)
        mult = STYLE["toon_render"]["line_ink_mult"] if ink_mult is None else ink_mult
        for shifted in self._periodic_shifts(clamped):
            if inked:
                self._add_raw_wire(shifted, "ink", radius * mult, y + 0.045)
            self._add_raw_wire(shifted, mat_key, radius, y)

    def _add_raw_wire(self, pts, mat_key, radius, y):
        key = (mat_key, round(float(radius), 4), round(float(y), 3))
        self.wires.setdefault(key, []).append(list(pts))

    def add_circle(self, cx, cz, rx, rz, mat_key, y=0.0, inked=False, ink_pad=None, count=16):
        pts = ellipse_pts(cx, cz, rx, rz, count)
        if inked:
            self.add_inked_plate(pts, mat_key, y, ink_pad=ink_pad)
        else:
            self.add_plate(pts, mat_key, y)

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
            for poly in polylines:
                spline = curve.splines.new("POLY")
                spline.points.add(len(poly) - 1)
                for pt, (x, z) in zip(spline.points, poly):
                    pt.co = (float(x), float(y), float(z), 1.0)
            curve.materials.append(self.mats[mat_key])
            obj = bpy.data.objects.new(f"toon_wire_{mat_key}_{idx}", curve)
            bpy.context.collection.objects.link(obj)


def setup_camera_and_render(render_w, render_h, ortho_width):
    scene = bpy.context.scene
    cam_data = bpy.data.cameras.new("cel_boss_ortho_cam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = ortho_width
    cam_data.clip_start = 0.01
    cam_data.clip_end = 100.0
    cam = bpy.data.objects.new("cel_boss_ortho_cam", cam_data)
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
    scene.render.film_transparent = True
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


def render_periodic_layer(layer_name):
    render_w = ART_WIDTH + 2 * TILE_BLEED_PX
    ortho_w = render_w / PX_PER_UNIT
    setup_camera_and_render(render_w, ART_HEIGHT, ortho_w)
    with tempfile.TemporaryDirectory(prefix=f"l4-bossbg-{layer_name}-") as tmpdir:
        raw_path = os.path.join(tmpdir, f"{layer_name}.png")
        bpy.context.scene.render.filepath = raw_path
        bpy.ops.render.render(write_still=True)
        full = load_image_array(raw_path)

    cropped = full[:, TILE_BLEED_PX:TILE_BLEED_PX + ART_WIDTH, :].copy()
    cropped = cap_bullet_lane_value(cropped)
    # Guarantee exact top-row transparency and crisp wrap match on edges.
    cropped[-1, :, :] = 0.0
    cropped[:, -1, :] = cropped[:, 0, :]
    arr_u8 = np.clip(np.round(cropped * 255.0), 0, 255).astype(np.uint8)
    out_path = os.path.join(OUT_DIR, f"{layer_name}.png")
    save_image_array(out_path, arr_u8.astype(np.float32) / 255.0)
    print(f"[art_l4bossbg] wrote {out_path} ({ART_WIDTH}x{ART_HEIGHT})", flush=True)
    return arr_u8


# ---------------------------------------------------------------------------
# Shared cartoon stage primitives (bold silhouettes, heavy ink, cel shading)
# ---------------------------------------------------------------------------
def add_star_burst(b, cx, cz, radius, color_key, points=8, y=0.0, rotation=0.14):
    outer = star_points(cx, cz, radius, radius * 0.44, points, rotation)
    b.add_inked_plate(outer, color_key, y, ink_pad=max(0.06, radius * 0.09))
    b.add_circle(cx, cz, radius * 0.22, radius * 0.22, "cream", y - 0.015, inked=False, count=12)


def add_spotlight_beam(b, sx, sz, tx, tz, width, beam_mat, lamp_key, y=0.0):
    dx, dz = tx - sx, tz - sz
    length = max(math.hypot(dx, dz), 1e-5)
    nx, nz = -dz / length, dx / length
    pts = [
        (sx - nx * width * 0.14, sz - nz * width * 0.14),
        (sx + nx * width * 0.14, sz + nz * width * 0.14),
        (tx + nx * width, tz + nz * width),
        (tx - nx * width, tz - nz * width),
    ]
    b.add_plate(pts, beam_mat, y + 0.04)
    # Chunky inked cartoon spotlight housing
    ux, uz = dx / length, dz / length
    can = [
        (sx - ux * 0.24 - nx * 0.22, sz - uz * 0.24 - nz * 0.22),
        (sx - ux * 0.24 + nx * 0.22, sz - uz * 0.24 + nz * 0.22),
        (sx + ux * 0.22 + nx * 0.30, sz + uz * 0.22 + nz * 0.30),
        (sx + ux * 0.22 - nx * 0.30, sz + uz * 0.22 - nz * 0.30),
    ]
    b.add_inked_plate(can, "stage_metal", y - 0.02, ink_pad=0.075)
    b.add_circle(sx + ux * 0.18, sz + uz * 0.18, 0.18, 0.16, lamp_key, y - 0.04, inked=True, ink_pad=0.04, count=14)


def add_periodic_halftone_band(b, z_rows, spacing, base_r, mat_keys, y=0.0, seed=0):
    cols = int(round(WORLD_W / spacing))
    segs = STYLE["toon_render"]["dot_segments"]
    for row_idx, zz in enumerate(z_rows):
        key = mat_keys[row_idx % len(mat_keys)]
        stagger = 0.5 * spacing if row_idx % 2 else 0.0
        for col in range(cols):
            xx = -HALF_W + col * spacing + stagger
            rr = base_r * (0.78 + 0.44 * det_hash(seed + row_idx * 17, col))
            b.add_plate(ellipse_pts(xx, zz, rr, rr, segs), key, y)


def add_scallop_valance(b, z_top, z_bot, lobes, fill_key, shadow_key, trim_key, y=0.0):
    lobe_w = WORLD_W / lobes
    for i in range(lobes):
        x0 = -HALF_W + i * lobe_w
        x1 = x0 + lobe_w
        cx = 0.5 * (x0 + x1)
        pts = [(x0, z_top), (x1, z_top)]
        samples = 11
        for k in range(samples):
            t = 1.0 - k / (samples - 1)
            xx = mix(x0, x1, t)
            zz = z_bot + 0.38 * (1.0 - math.sin(math.pi * t))
            pts.append((xx, zz))
        b.add_inked_plate(pts, fill_key, y, ink_pad=0.09)
        # Bold flat cel shadow on the right half of each scallop
        sh = [
            (cx + lobe_w * 0.06, z_top - 0.05),
            (x1 - 0.06, z_top - 0.05),
            (x1 - 0.08, z_bot + 0.34),
            (cx + lobe_w * 0.08, z_bot + 0.08),
        ]
        b.add_plate(sh, shadow_key, y - 0.015)
        # Bold golden trim arc at the bottom of the scallop
        arc = []
        for k in range(9):
            t = k / 8.0
            xx = mix(x0 + 0.08, x1 - 0.08, t)
            zz = z_bot + 0.38 * (1.0 - math.sin(math.pi * t)) + 0.07
            arc.append((xx, zz))
        b.add_line(arc, trim_key, 0.065, y - 0.03, inked=True, ink_mult=1.9)


def add_bouncy_spring_star(b, cx, base_z, height, star_r, fill_key, y=0.0):
    # Chunky cartoon zigzag coil spring
    zigs = 5
    pts = [(cx, base_z)]
    for i in range(1, zigs):
        t = i / zigs
        side = -1.0 if i % 2 else 1.0
        pts.append((cx + side * 0.28, base_z + height * t))
    pts.append((cx, base_z + height))
    b.add_line(pts, "stage_metal_hi", 0.08, y + 0.01, inked=True, ink_mult=2.2)
    add_star_burst(b, cx, base_z + height + star_r * 0.35, star_r, fill_key, points=7, y=y - 0.02, rotation=0.22)


def add_drum_prop(b, cx, base_z, width, height, fill_key, stripe_key, y=0.0):
    hw = width * 0.5
    body = [
        (cx - hw, base_z), (cx + hw, base_z),
        (cx + hw * 0.94, base_z + height), (cx - hw * 0.94, base_z + height),
    ]
    b.add_inked_plate(body, fill_key, y, ink_pad=0.085)
    # Cel shadow on right side
    shade = [
        (cx + hw * 0.14, base_z + 0.04), (cx + hw * 0.94, base_z + 0.04),
        (cx + hw * 0.88, base_z + height - 0.04), (cx + hw * 0.14, base_z + height - 0.04),
    ]
    b.add_plate(shade, "violet_shadow" if fill_key != "hot_pink" else "pink_shadow", y - 0.012)
    # Two bold diagonal cartoon zigzag stripes
    zig = [
        (cx - hw * 0.85, base_z + height * 0.25),
        (cx - hw * 0.28, base_z + height * 0.72),
        (cx + hw * 0.28, base_z + height * 0.25),
        (cx + hw * 0.82, base_z + height * 0.72),
    ]
    b.add_line(zig, stripe_key, 0.075, y - 0.025, inked=True, ink_mult=2.0)
    # Top rim cap
    cap = rect_pts(cx - hw * 1.04, base_z + height - 0.12, cx + hw * 1.04, base_z + height + 0.16)
    b.add_inked_plate(cap, "sunny_yellow", y - 0.035, ink_pad=0.06)


def add_bunting_chain(b, x0, x1, z_top, sag, flags, y=0.0, seed=0):
    pts = []
    for i in range(17):
        t = i / 16.0
        pts.append((mix(x0, x1, t), z_top - sag * 4.0 * t * (1.0 - t)))
    b.add_line(pts, "ink", 0.055, y, inked=False)
    colors = ("hot_pink", "sunny_yellow", "cyan", "violet_pop")
    for f in range(flags):
        t = (f + 0.5) / flags
        x = mix(x0, x1, t)
        z = z_top - sag * 4.0 * t * (1.0 - t)
        tri = [(x - 0.28, z), (x + 0.28, z), (x, z - 0.52)]
        b.add_inked_plate(tri, colors[(f + seed) % len(colors)], y - 0.015, ink_pad=0.055)


# ---------------------------------------------------------------------------
# Layer builders: far, mid, near
# ---------------------------------------------------------------------------
def build_far():
    """Giant comic-panel stage wall with spotlights and halftone sky."""
    reset_scene()
    mats = make_materials()
    b = PeriodicToonBatcher(mats)
    cfg = STYLE["far_layout"]

    # 1. Halftone sky rows in the upper negative-space band (leaving top row clear)
    add_periodic_halftone_band(
        b,
        z_rows=(2.75, 3.35, 3.95, 4.55),
        spacing=1.0,
        base_r=0.11,
        mat_keys=("halftone_pink", "halftone_cyan", "halftone_violet", "halftone_yellow"),
        y=0.95,
        seed=SEED_FAR,
    )

    # Bold comic star-burst emblems floating in the halftone sky
    for idx, (cx, cz, rad, key, pts_n) in enumerate(cfg["bursts"]):
        add_star_burst(b, cx, cz, rad, key, points=pts_n, y=0.72, rotation=0.18 * idx)

    # 2. Giant comic-panel stage wall with thick black ink gutters
    wb = cfg["wall_bottom_z"]
    wt = cfg["wall_top_z"]
    g = cfg["gutter_half_w"]

    # Heavy black backing frame for the comic wall
    b.add_plate(rect_pts(-HALF_W, wb - 0.10, HALF_W, wt + 0.16), "ink", 0.60)

    # Recessed upper arch crest on alternating panels for bold silhouette variety
    for idx, (x0, x1, fill_key, shade_key, accent_key) in enumerate(cfg["panels"]):
        px0 = x0 + g
        px1 = x1 - g
        cx = 0.5 * (px0 + px1)
        pw = px1 - px0
        # Slight comic-panel slant on top edge
        tilt = 0.22 if idx % 2 == 0 else -0.22
        panel_poly = [
            (px0, wb + 0.14),
            (px1, wb + 0.14),
            (px1, wt + tilt),
            (px0, wt - tilt),
        ]
        b.add_plate(panel_poly, fill_key, 0.52)

        # Flat cel shadow block on the lower-right third of each panel
        shade_poly = [
            (cx + pw * 0.08, wb + 0.16),
            (px1 - 0.04, wb + 0.16),
            (px1 - 0.04, wt + tilt - 0.06),
            (cx + pw * 0.24, wt + tilt * 0.3),
        ]
        b.add_plate(shade_poly, shade_key, 0.48)

        # Bold recessed comic arch & single dramatic diagonal wedge per panel
        arch_rx = pw * 0.34
        arch_rz = 2.65
        arch_cz = wb + 1.85
        arch_pts = [(cx - arch_rx, wb + 0.20), (cx + arch_rx, wb + 0.20)]
        arch_pts.extend(ellipse_pts(cx, arch_cz, arch_rx, arch_rz, 14, 0.0, math.pi))
        b.add_inked_plate(arch_pts, accent_key, 0.42, ink_pad=0.09)

        # Bold diagonal comic action wedge (fewer, thicker shapes)
        wedge = [
            (px0 + pw * 0.08, wt - tilt - 0.18),
            (px0 + pw * 0.44, wt - tilt * 0.2 - 0.18),
            (px0 + pw * 0.16, wb + 1.35),
        ]
        b.add_plate(wedge, "halftone_violet" if idx % 2 == 0 else "halftone_pink", 0.38)

        # Corner halftone dots inside the panel
        for r in range(3):
            for c in range(4):
                dx = px0 + 0.45 + c * 0.48 + (0.24 if r % 2 else 0.0)
                dz = wt - 0.55 - r * 0.46
                dot_r = 0.095 - r * 0.015
                b.add_plate(ellipse_pts(dx, dz, dot_r, dot_r, 8), "halftone_cyan" if idx % 2 else "halftone_pink", 0.35)

    # Bold comic-panel top parapet trim strip
    b.add_line([(-HALF_W, wt + 0.12), (HALF_W, wt + 0.12)], "violet_pop", 0.09, 0.30, inked=True, ink_mult=2.2)

    # 3. Dramatic crisscrossing stage spotlights from the lower stage wall
    for sx, sz, tx, tz, width, beam_mat, lamp_key in cfg["spotlights"]:
        add_spotlight_beam(b, sx, sz, tx, tz, width, beam_mat, lamp_key, y=0.20)

    # Lower dark stage apron band grounding the spotlights
    b.add_plate(rect_pts(-HALF_W, wb - 0.10, HALF_W, -4.65), "void_indigo", 0.14)
    b.add_line([(-HALF_W, -4.65), (HALF_W, -4.65)], "hot_pink", 0.08, 0.10, inked=True, ink_mult=2.3)

    b.flush()
    return render_periodic_layer("far")


def build_mid():
    """Cartoon curtains, stage lights and bouncy props."""
    reset_scene()
    mats = make_materials()
    b = PeriodicToonBatcher(mats)
    cfg = STYLE["mid_layout"]

    # 1. Overhead theatrical rigging truss + hanging stage lights
    tz = cfg["truss_z"]
    b.add_line([(-HALF_W, tz), (HALF_W, tz)], "stage_metal", 0.12, 0.34, inked=True, ink_mult=2.1)
    for sx, sz, tx, tz_end, width, beam_mat, lamp_key in cfg["rig_lights"]:
        add_spotlight_beam(b, sx, sz, tx, tz_end, width, beam_mat, lamp_key, y=0.28)

    # 2. Cartoon proscenium valance curtains along the top
    add_scallop_valance(
        b,
        z_top=cfg["valance_top_z"],
        z_bot=cfg["valance_bot_z"],
        lobes=6,
        fill_key="hot_pink",
        shadow_key="pink_shadow",
        trim_key="sunny_yellow",
        y=0.14,
    )

    # Tied-back vertical cartoon side curtains framing stage bays
    for idx, cx in enumerate(cfg["curtain_xs"]):
        side = -1.0 if idx % 2 == 0 else 1.0
        fill = "hot_pink" if idx % 2 == 0 else "violet"
        shade = "pink_shadow" if idx % 2 == 0 else "violet_shadow"
        # Sweeping hourglass curtain silhouette
        pts = [
            (cx - 0.85, cfg["valance_bot_z"] + 0.35),
            (cx + 0.85, cfg["valance_bot_z"] + 0.35),
            (cx + 0.42 + side * 0.20, 0.35),
            (cx + 0.95 + side * 0.15, cfg["stage_deck_z"] + 0.15),
            (cx - 0.72 + side * 0.15, cfg["stage_deck_z"] + 0.15),
            (cx - 0.40 + side * 0.20, 0.35),
        ]
        b.add_inked_plate(pts, fill, 0.22, ink_pad=0.095)
        # Single thick curved fold line & cel shadow
        fold = [
            (cx + side * 0.18, cfg["valance_bot_z"] + 0.15),
            (cx + side * 0.12, 0.35),
            (cx + side * 0.24, cfg["stage_deck_z"] + 0.25),
        ]
        b.add_line(fold, shade, 0.085, 0.19, inked=False)
        # Chunky sunny-yellow tie-back sash
        sash = rect_pts(cx - 0.56 + side * 0.20, 0.18, cx + 0.56 + side * 0.20, 0.52)
        b.add_inked_plate(sash, "sunny_yellow", 0.16, ink_pad=0.065)

    # 3. Bold cartoon stage deck along the bottom
    dz = cfg["stage_deck_z"]
    b.add_plate(rect_pts(-HALF_W, -5.38, HALF_W, dz), "wall_violet", 0.26)
    b.add_line([(-HALF_W, dz), (HALF_W, dz)], "cyan", 0.095, 0.20, inked=True, ink_mult=2.2)

    # Alternating bold stage-apron stripes
    stripe_n = 10
    sw = WORLD_W / stripe_n
    for i in range(stripe_n):
        x0 = -HALF_W + i * sw + 0.18
        x1 = x0 + sw - 0.36
        key = ("pink_deep", "violet_shadow")[i % 2]
        b.add_inked_plate(rect_pts(x0, -5.24, x1, dz - 0.16), key, 0.22, ink_pad=0.045)

    # 4. Bouncy cartoon stage props on the deck
    add_drum_prop(b, -5.2, dz - 0.05, 1.95, 1.45, "cyan", "sunny_yellow", y=0.12)
    add_bouncy_spring_star(b, -5.2, dz + 1.45, 1.05, 0.64, "sunny_yellow", y=0.08)

    add_drum_prop(b, 0.0, dz - 0.05, 2.20, 1.25, "hot_pink", "cyan_pop", y=0.12)
    add_bouncy_spring_star(b, 0.0, dz + 1.25, 0.95, 0.72, "cyan_pop", y=0.08)

    add_drum_prop(b, 5.2, dz - 0.05, 1.95, 1.45, "violet", "hot_pink", y=0.12)
    add_bouncy_spring_star(b, 5.2, dz + 1.45, 1.05, 0.64, "pink_pop", y=0.08)

    # Stage footlights spaced across the deck edge
    for i in range(8):
        fx = -HALF_W + (i + 0.5) * (WORLD_W / 8.0)
        lamp_key = ("yellow_pop", "cyan_pop", "pink_pop")[i % 3]
        b.add_circle(fx, dz + 0.06, 0.22, 0.17, lamp_key, 0.06, inked=True, ink_pad=0.06, count=12)

    b.flush()
    return render_periodic_layer("mid")


def build_near():
    """Bold ink-outlined foreground props framing top and bottom, mostly transparent."""
    reset_scene()
    mats = make_materials()
    b = PeriodicToonBatcher(mats)
    cfg = STYLE["near_layout"]

    # Central playfield [z = -3.45 .. +3.45] stays 100% transparent!
    # 1. Top frame: heavy inked proscenium valance + bunting + hanging light cans
    add_scallop_valance(
        b,
        z_top=cfg["top_z_hi"],
        z_bot=cfg["top_z_lo"] + 0.25,
        lobes=5,
        fill_key="violet_shadow",
        shadow_key="void_indigo",
        trim_key="hot_pink",
        y=0.16,
    )
    add_bunting_chain(b, -HALF_W, 0.0, cfg["top_z_lo"] + 0.35, 0.34, 5, y=0.08, seed=SEED_NEAR)
    add_bunting_chain(b, 0.0, HALF_W, cfg["top_z_lo"] + 0.35, 0.34, 5, y=0.08, seed=SEED_NEAR + 3)

    # Chunky hanging foreground spotlight housings at top
    for idx, hx in enumerate((-7.0, -0.5, 6.2)):
        can = [
            (hx - 0.36, cfg["top_z_hi"] - 0.08),
            (hx + 0.36, cfg["top_z_hi"] - 0.08),
            (hx + 0.48, cfg["top_z_lo"] + 0.18),
            (hx - 0.48, cfg["top_z_lo"] + 0.18),
        ]
        b.add_inked_plate(can, "stage_metal", 0.04, ink_pad=0.095)
        lens_key = ("cyan_pop", "yellow_pop", "pink_pop")[idx % 3]
        b.add_circle(hx, cfg["top_z_lo"] + 0.18, 0.34, 0.16, lens_key, 0.01, inked=True, ink_pad=0.06, count=14)

    # 2. Bottom frame: heavy inked foreground stage apron, footlights & bouncy cutouts
    bz_lo = cfg["bot_z_lo"]
    bz_hi = cfg["bot_z_hi"]
    b.add_plate(rect_pts(-HALF_W, bz_lo, HALF_W, bz_hi - 0.55), "ink", 0.20)

    # Bold striped comic stage-apron blocks across bottom
    block_n = 8
    bw = WORLD_W / block_n
    block_colors = ("pink_deep", "violet_shadow", "cyan_shadow", "wall_plum")
    for i in range(block_n):
        x0 = -HALF_W + i * bw + 0.12
        x1 = x0 + bw - 0.24
        poly = [
            (x0, bz_lo + 0.08),
            (x1, bz_lo + 0.08),
            (x1 - 0.12, bz_hi - 0.48),
            (x0 + 0.12, bz_hi - 0.48),
        ]
        b.add_inked_plate(poly, block_colors[i % len(block_colors)], 0.14, ink_pad=0.075)

    # Bold comic star-burst cutouts & hooded footlights along the bottom rim
    for idx, cx in enumerate((-7.8, -2.6, 2.6, 7.8)):
        add_star_burst(
            b,
            cx,
            bz_hi - 0.22,
            0.62,
            ("sunny_yellow", "hot_pink", "cyan", "violet_pop")[idx % 4],
            points=7,
            y=0.05,
            rotation=0.15 + 0.2 * idx,
        )

    for idx, fx in enumerate((-5.2, 0.0, 5.2)):
        hood = [
            (fx - 0.52, bz_lo + 0.15),
            (fx + 0.52, bz_lo + 0.15),
            (fx + 0.38, bz_hi - 0.10),
            (fx - 0.38, bz_hi - 0.10),
        ]
        b.add_inked_plate(hood, "stage_metal", 0.06, ink_pad=0.085)
        lamp = ("cyan_pop", "yellow_pop", "pink_pop")[idx % 3]
        b.add_circle(fx, bz_hi - 0.16, 0.26, 0.16, lamp, 0.02, inked=True, ink_pad=0.05, count=12)

    b.flush()
    return render_periodic_layer("near")


BUILDERS = {
    "far": build_far,
    "mid": build_mid,
    "near": build_near,
}


# ---------------------------------------------------------------------------
# Contact sheet (2x2 overview: far, mid, near, stacked 3-layer composite)
# ---------------------------------------------------------------------------
def alpha_over(dst, src):
    """Straight-alpha composite src over dst (both float32 in [0, 1])."""
    sa = src[..., 3:4]
    da = dst[..., 3:4]
    out_a = sa + da * (1.0 - sa)
    out_rgb = (src[..., :3] * sa + dst[..., :3] * da * (1.0 - sa)) / np.maximum(out_a, 1e-6)
    return np.concatenate([out_rgb, out_a], axis=-1)


def downsample_nearest(arr, dst_w, dst_h):
    src_h, src_w = arr.shape[:2]
    ys = (np.arange(dst_h) * src_h // dst_h).astype(np.int32)
    xs = (np.arange(dst_w) * src_w // dst_w).astype(np.int32)
    return arr[ys[:, None], xs[None, :], :]


def build_contact_sheet(rendered):
    cfg = STYLE["sheet"]
    sw, sh = cfg["width"], cfg["height"]
    margin = cfg["margin"]
    gx, gy = cfg["gap_x"], cfg["gap_y"]
    cell_w = (sw - 2 * margin - gx) // 2
    cell_h = (sh - 2 * margin - gy) // 2

    # Dark comic studio backdrop for the contact sheet
    sheet = np.zeros((sh, sw, 4), dtype=np.float32)
    sheet[..., 0] = 0.045
    sheet[..., 1] = 0.028
    sheet[..., 2] = 0.085
    sheet[..., 3] = 1.0

    # Prepare stacked composite over a deep indigo arena backing
    comp = np.zeros((ART_HEIGHT, ART_WIDTH, 4), dtype=np.float32)
    comp[..., 0] = 0.055
    comp[..., 1] = 0.032
    comp[..., 2] = 0.120
    comp[..., 3] = 1.0
    for name in LAYERS:
        layer_f = rendered[name].astype(np.float32) / 255.0
        comp = alpha_over(comp, layer_f)

    # Checkerboard backing for individual transparent layers
    cb_y, cb_x = np.indices((cell_h, cell_w))
    checker = (((cb_y // 16) + (cb_x // 16)) % 2).astype(np.float32)
    bg_cell = np.zeros((cell_h, cell_w, 4), dtype=np.float32)
    bg_cell[..., 0] = 0.07 + 0.03 * checker
    bg_cell[..., 1] = 0.05 + 0.02 * checker
    bg_cell[..., 2] = 0.12 + 0.04 * checker
    bg_cell[..., 3] = 1.0

    # Note: Blender arrays are bottom-up (row 0 = bottom)
    cells = [
        (0, 1, rendered["far"].astype(np.float32) / 255.0, True),
        (1, 1, rendered["mid"].astype(np.float32) / 255.0, True),
        (0, 0, rendered["near"].astype(np.float32) / 255.0, True),
        (1, 0, comp, False),
    ]
    border_col = np.array([0.85, 0.25, 0.58, 1.0], dtype=np.float32)

    for col, row, img_f, use_checker in cells:
        x0 = margin + col * (cell_w + gx)
        y0 = margin + row * (cell_h + gy)
        thumb = downsample_nearest(img_f, cell_w, cell_h)
        tile = alpha_over(bg_cell, thumb) if use_checker else thumb
        sheet[y0:y0 + cell_h, x0:x0 + cell_w, :] = tile
        # Crisp 2px comic border around each cell
        sheet[y0:y0 + 2, x0:x0 + cell_w, :] = border_col
        sheet[y0 + cell_h - 2:y0 + cell_h, x0:x0 + cell_w, :] = border_col
        sheet[y0:y0 + cell_h, x0:x0 + 2, :] = border_col
        sheet[y0:y0 + cell_h, x0 + cell_w - 2:x0 + cell_w, :] = border_col

    out_path = os.path.join(OUT_DIR, "contact_sheet.png")
    save_image_array(out_path, sheet)
    print(f"[art_l4bossbg] wrote {out_path} ({sw}x{sh})", flush=True)


def main():
    t0 = time.time()
    os.makedirs(OUT_DIR, exist_ok=True)
    rendered = {}
    for layer in LAYERS:
        rendered[layer] = BUILDERS[layer]()
    build_contact_sheet(rendered)
    print(f"[art_l4bossbg] done in {time.time() - t0:.2f}s", flush=True)


if __name__ == "__main__":
    main()
