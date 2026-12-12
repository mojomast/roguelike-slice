"""Procedural Level 5 (Hive Forge) boss-fight parallax backdrop builder (ART-L5BOSSBG).

Renders a three-layer biomechanical boss-fight backdrop for Level 5 'Hive Forge',
used while a boss is on screen (LevelDef.boss_backgrounds):
  - far.png  : 1920x1080 RGBA transparent, seamless horizontal loop tile
               (vast forge-hive wall with furnaces and hex cells)
  - mid.png  : 1920x1080 RGBA transparent, seamless horizontal loop tile
               (piston towers, ribbed bone arches and steam vents)
  - near.png : 1920x1080 RGBA transparent, seamless horizontal loop tile
               (foreground cables and rivet clusters framing top and bottom,
               mostly transparent)
  - contact_sheet.png : 1920x1080 RGBA 2x2 overview (far, mid, near, composite)

Matches the Level 5 track art scale (1.5x logical 1280x720 -> 1920x1080) and
biomechanical ribbed-bone, wet-sinew, chrome-piston, oxidised-copper, and
green-amber palette from assets/level5/track/_build_a..c, tuned darker and more
dramatic with bold silhouettes and generous negative space for neon protagonist
and enemy-bullet readability.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level5/boss_bg/build.py

Set LEVEL5_BOSS_BG_OUT to redirect output to a custom directory.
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
SHARED_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "..", "level1", "_shared"))
if SHARED_DIR not in sys.path:
    sys.path.insert(0, SHARED_DIR)
import neon_style  # noqa: E402

ENV_OUT = os.environ.get("LEVEL5_BOSS_BG_OUT")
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
HALF_H = WORLD_H * 0.5               # 5.625
GLARE_BLEED_PX = 192                 # 2.0 world units per side for seamless Fog Glow

LAYERS = ("far", "mid", "near")

EXPECTED_SIZES = {
    "far": (ART_WIDTH, ART_HEIGHT),
    "mid": (ART_WIDTH, ART_HEIGHT),
    "near": (ART_WIDTH, ART_HEIGHT),
    "contact_sheet": (ART_WIDTH, ART_HEIGHT),
}

SEED_FAR = 503
SEED_MID = 607
SEED_NEAR = 719

# Layout & silhouette constants (fewer, thicker shapes; strong negative space)
FAR_FURNACE_COUNT = 2
FAR_HEX_RADIUS_X = 0.88
FAR_HEX_RADIUS_Z = 0.76
MID_TOWER_XS = (3.4, 10.0, 16.6)
NEAR_BRACKET_COUNT = 4
NEAR_TOP_MARGIN_Z = 4.28
NEAR_BOT_MARGIN_Z = -4.28

STYLE = copy.deepcopy(neon_style.STYLE)
STYLE.update({
    "boss_palette": {
        # Darker, more dramatic Hive Forge biomechanical palette
        "forge_void": (0.004, 0.009, 0.007, 1.0),
        "forge_abyss": (0.009, 0.016, 0.013, 1.0),
        "forge_dark": (0.017, 0.028, 0.022, 1.0),
        "forge_mid": (0.032, 0.048, 0.038, 1.0),
        # Ribbed bone (darkened for dramatic contrast)
        "bone_shadow": (0.048, 0.042, 0.030, 1.0),
        "bone_mid": (0.115, 0.098, 0.068, 1.0),
        "bone_rim": (0.310, 0.265, 0.175, 1.0),
        # Wet sinew (deep visceral crimson-brown)
        "sinew_dark": (0.040, 0.011, 0.013, 1.0),
        "sinew_mid": (0.098, 0.022, 0.022, 1.0),
        "sinew_wet": (0.285, 0.068, 0.056, 1.0),
        # Chrome pistons & dark industrial steel
        "chrome_dark": (0.024, 0.040, 0.040, 1.0),
        "chrome_mid": (0.082, 0.130, 0.122, 1.0),
        "chrome_rim": (0.300, 0.435, 0.395, 1.0),
        # Oxidised copper & verdigris patina
        "copper_dark": (0.052, 0.028, 0.012, 1.0),
        "copper_mid": (0.155, 0.072, 0.022, 1.0),
        "copper_rim": (0.365, 0.175, 0.044, 1.0),
        "oxide_dark": (0.016, 0.078, 0.058, 1.0),
        "oxide_patina": (0.032, 0.175, 0.125, 1.0),
        # Green-amber forge glow & steam (restrained in bullet lane)
        "green_dim": (0.048, 0.195, 0.090, 1.0),
        "green_glow": (0.170, 0.640, 0.210, 1.0),
        "amber_dim": (0.210, 0.095, 0.012, 1.0),
        "amber_glow": (0.740, 0.365, 0.030, 1.0),
        "ember_core": (0.880, 0.260, 0.025, 1.0),
        "steam": (0.165, 0.280, 0.220, 1.0),
    },
    "boss_render": {
        "samples": 2,
        "exposure": 0.0,
        "glare_threshold": 0.58,
        "glare_mix": -0.32,
        "glare_size": 6,
    },
    "sheet": {
        "width": ART_WIDTH,
        "height": ART_HEIGHT,
        "margin": 28,
        "gap_x": 22,
        "gap_y": 22,
    },
})


def pal(name):
    return STYLE["boss_palette"][name]


def det_hash(seed, idx):
    """Deterministic pseudo-random float in [0, 1)."""
    val = math.sin(seed * 127.1 + idx * 311.7) * 43758.5453123
    return val - math.floor(val)


def det_range(seed, idx, lo, hi):
    return lo + (hi - lo) * det_hash(seed, idx)


def rect(x0, x1, z0, z1):
    return [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]


def closed(poly):
    return list(poly) + [poly[0]]


def ellipse_poly(cx, cz, rx, rz, count=24):
    return [
        (cx + math.cos(math.tau * i / count) * rx,
         cz + math.sin(math.tau * i / count) * rz)
        for i in range(count)
    ]


def hex_poly(cx, cz, rx, rz):
    return [
        (cx + math.cos(math.tau * i / 6.0 + math.pi / 6.0) * rx,
         cz + math.sin(math.tau * i / 6.0 + math.pi / 6.0) * rz)
        for i in range(6)
    ]


def arc_points(cx, cz, rx, rz, a0, a1, count=18):
    return [
        (cx + math.cos(a0 + (a1 - a0) * i / max(1, count - 1)) * rx,
         cz + math.sin(a0 + (a1 - a0) * i / max(1, count - 1)) * rz)
        for i in range(count)
    ]


def catenary_points(x0, z0, x1, z1, sag, count=18):
    pts = []
    for i in range(count):
        t = i / max(1, count - 1)
        x = x0 + (x1 - x0) * t
        z = z0 + (z1 - z0) * t - sag * math.sin(math.pi * t)
        pts.append((x, z))
    return pts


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
    mix = nodes.new("ShaderNodeMixShader")
    mix.inputs[0].default_value = alpha
    mat.node_tree.links.new(transparent.outputs[0], mix.inputs[1])
    mat.node_tree.links.new(emit.outputs["Emission"], mix.inputs[2])
    mat.node_tree.links.new(mix.outputs[0], out.inputs["Surface"])
    mat.surface_render_method = "BLENDED"
    return mat


def make_materials():
    """Dark, high-contrast biomechanical Hive Forge boss backdrop materials."""
    return {
        "forge_void": emission_material("forge_void", pal("forge_void"), 0.90),
        "forge_abyss": emission_material("forge_abyss", pal("forge_abyss"), 0.90),
        "forge_dark": emission_material("forge_dark", pal("forge_dark"), 0.92),
        "forge_mid": emission_material("forge_mid", pal("forge_mid"), 0.94),
        "bone_shadow": emission_material("bone_shadow", pal("bone_shadow"), 0.92),
        "bone_mid": emission_material("bone_mid", pal("bone_mid"), 0.96),
        "bone_rim": emission_material("bone_rim", pal("bone_rim"), 1.08),
        "sinew_dark": emission_material("sinew_dark", pal("sinew_dark"), 0.92),
        "sinew_mid": emission_material("sinew_mid", pal("sinew_mid"), 0.98),
        "sinew_wet": emission_material("sinew_wet", pal("sinew_wet"), 1.15),
        "chrome_dark": emission_material("chrome_dark", pal("chrome_dark"), 0.92),
        "chrome_mid": emission_material("chrome_mid", pal("chrome_mid"), 0.96),
        "chrome_rim": emission_material("chrome_rim", pal("chrome_rim"), 1.15),
        "copper_dark": emission_material("copper_dark", pal("copper_dark"), 0.92),
        "copper_mid": emission_material("copper_mid", pal("copper_mid"), 0.98),
        "copper_rim": emission_material("copper_rim", pal("copper_rim"), 1.12),
        "oxide_dark": emission_material("oxide_dark", pal("oxide_dark"), 0.94),
        "oxide_patina": emission_material("oxide_patina", pal("oxide_patina"), 1.05),
        "green_dim": emission_material("green_dim", pal("green_dim"), 1.02),
        "green_glow": emission_material("green_glow", pal("green_glow"), 1.32),
        "green_aura": alpha_emission_material("green_aura", pal("green_glow"), 0.24, 1.08),
        "amber_dim": emission_material("amber_dim", pal("amber_dim"), 1.05),
        "amber_glow": emission_material("amber_glow", pal("amber_glow"), 1.38),
        "amber_aura": alpha_emission_material("amber_aura", pal("amber_glow"), 0.28, 1.12),
        "ember_core": alpha_emission_material("ember_core", pal("ember_core"), 0.52, 1.25),
        "steam_soft": alpha_emission_material("steam_soft", pal("steam"), 0.20, 0.95),
        "steam_dense": alpha_emission_material("steam_dense", pal("steam"), 0.34, 1.02),
    }


class MeshBatcher:
    """Collects 2D polygons & beveled 3D curves per (material, y) into minimal meshes."""

    def __init__(self, mats):
        self.mats = mats
        self.plates = {}
        self.wires = {}

    def add_plate(self, outline, mat_key, y=0.30):
        if len(outline) < 3:
            return
        key = (mat_key, round(y, 3))
        verts, faces = self.plates.setdefault(key, ([], []))
        base = len(verts)
        for x, z in outline:
            verts.append((float(x), float(y), float(z)))
        faces.append(tuple(range(base, base + len(outline))))

    def add_wire(self, polylines, mat_key, radius=0.045, y=-0.06):
        key = (mat_key, round(radius, 4), round(y, 3))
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
            curve.bevel_resolution = STYLE["materials"]["bevel_resolution"]
            curve.use_fill_caps = True
            for poly in polylines:
                spline = curve.splines.new("POLY")
                spline.points.add(len(poly) - 1)
                for p_idx, (x, z) in enumerate(poly):
                    spline.points[p_idx].co = (float(x), float(yy), float(z), 1.0)
            curve.materials.append(self.mats[mat_key])
            obj = bpy.data.objects.new(f"wire_{mat_key}_{idx}", curve)
            bpy.context.collection.objects.link(obj)


def setup_camera_and_render(render_w, render_h, ortho_scale_x):
    scene = bpy.context.scene
    scene.render.engine = STYLE["render"]["engine"]
    scene.eevee.taa_render_samples = STYLE["boss_render"]["samples"]
    scene.render.resolution_x = int(render_w)
    scene.render.resolution_y = int(render_h)
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"

    scene.view_settings.view_transform = STYLE["shading"]["view_transform"]
    scene.view_settings.look = STYLE["shading"]["look"]
    scene.view_settings.exposure = STYLE["boss_render"]["exposure"]

    cam_data = bpy.data.cameras.new("OrthoCam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = float(ortho_scale_x)
    cam_data.clip_start = 0.1
    cam_data.clip_end = 100.0
    cam = bpy.data.objects.new("OrthoCam", cam_data)
    bpy.context.collection.objects.link(cam)
    cam.location = (WORLD_W * 0.5, -STYLE["camera"]["distance"], 0.0)
    cam.rotation_euler = (math.radians(90.0), 0.0, 0.0)
    scene.camera = cam

    if STYLE["render"]["use_glare"]:
        scene.use_nodes = True
        nodes = scene.node_tree.nodes
        nodes.clear()
        rl = nodes.new("CompositorNodeRLayers")
        glare = nodes.new("CompositorNodeGlare")
        glare.glare_type = STYLE["render"]["glare_type"]
        glare.quality = STYLE["render"]["glare_quality"]
        glare.threshold = STYLE["boss_render"]["glare_threshold"]
        glare.size = STYLE["boss_render"]["glare_size"]
        glare.mix = STYLE["boss_render"]["glare_mix"]
        comp = nodes.new("CompositorNodeComposite")
        scene.node_tree.links.new(rl.outputs["Image"], glare.inputs["Image"])
        scene.node_tree.links.new(glare.outputs["Image"], comp.inputs["Image"])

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
# LAYER 1: FAR — Vast forge-hive wall with furnaces and hex cells
# ---------------------------------------------------------------------------

def add_hex_cell(batcher, cx, cz, rx, rz, lit_mode, y_base=0.52):
    """Add one bold biomechanical hex brood/forge cell with thick copper/bone rim."""
    outer = hex_poly(cx, cz, rx, rz)
    inner = hex_poly(cx, cz, rx * 0.78, rz * 0.78)
    batcher.add_plate(outer, "forge_dark", y=y_base + 0.04)
    batcher.add_plate(inner, "forge_abyss", y=y_base)

    if lit_mode == "amber":
        batcher.add_plate(hex_poly(cx, cz, rx * 0.56, rz * 0.56), "amber_dim", y=y_base - 0.04)
        batcher.add_plate(ellipse_poly(cx, cz, rx * 0.34, rz * 0.30, 16), "amber_aura", y=y_base - 0.07)
        batcher.add_wire([closed(inner)], "copper_mid", radius=0.048, y=y_base - 0.08)
    elif lit_mode == "green":
        batcher.add_plate(hex_poly(cx, cz, rx * 0.54, rz * 0.54), "green_dim", y=y_base - 0.04)
        batcher.add_plate(ellipse_poly(cx, cz, rx * 0.32, rz * 0.28, 16), "green_aura", y=y_base - 0.07)
        batcher.add_wire([closed(inner)], "oxide_patina", radius=0.046, y=y_base - 0.08)
    else:
        batcher.add_wire([closed(inner)], "bone_shadow", radius=0.044, y=y_base - 0.06)

    batcher.add_wire([closed(outer)], "copper_dark", radius=0.062, y=y_base - 0.10)


def add_forge_furnace(batcher, cx, cz, fw, fh, idx):
    """Add a massive recessed biomechanical forge furnace with bone-and-copper arch."""
    hw = fw * 0.5
    hh = fh * 0.5

    # Heavy dark armored housing
    housing = [
        (cx - hw * 1.18, cz - hh),
        (cx + hw * 1.18, cz - hh),
        (cx + hw * 1.05, cz + hh * 0.55),
        (cx + hw * 0.72, cz + hh * 1.12),
        (cx - hw * 0.72, cz + hh * 1.12),
        (cx - hw * 1.05, cz + hh * 0.55),
    ]
    batcher.add_plate(housing, "forge_dark", y=0.56)
    batcher.add_wire([closed(housing)], "copper_mid", radius=0.070, y=0.46)

    # Vertical exhaust flues rising above the furnace crown
    for side in (-1.0, 1.0):
        fx = cx + side * hw * 0.42
        flue = rect(fx - 0.34, fx + 0.34, cz + hh * 0.92, 4.35)
        batcher.add_plate(flue, "chrome_dark", y=0.58)
        batcher.add_wire([[(fx - 0.34, cz + hh * 0.95), (fx - 0.34, 4.30)]], "chrome_mid", radius=0.046, y=0.48)
        batcher.add_wire([[(fx + 0.34, cz + hh * 0.95), (fx + 0.34, 4.30)]], "copper_dark", radius=0.046, y=0.48)

    # Recessed arched hearth opening
    arch_pts = arc_points(cx, cz + hh * 0.10, hw * 0.72, hh * 0.78, 0.0, math.pi, 18)
    hearth = [(cx - hw * 0.72, cz - hh * 0.78), (cx + hw * 0.72, cz - hh * 0.78)] + list(reversed(arch_pts))
    batcher.add_plate(hearth, "forge_void", y=0.52)

    # Smoldering furnace core glow (dramatic amber/ember heart, restrained brightness)
    glow_arch = arc_points(cx, cz + hh * 0.06, hw * 0.56, hh * 0.62, 0.0, math.pi, 16)
    glow_poly = [(cx - hw * 0.56, cz - hh * 0.68), (cx + hw * 0.56, cz - hh * 0.68)] + list(reversed(glow_arch))
    batcher.add_plate(glow_poly, "amber_dim", y=0.49)
    batcher.add_plate(ellipse_poly(cx, cz - hh * 0.15, hw * 0.46, hh * 0.42, 20), "ember_core", y=0.46)
    batcher.add_plate(ellipse_poly(cx, cz - hh * 0.18, hw * 0.28, hh * 0.24, 16), "amber_aura", y=0.43)

    # Thick ribbed bone-and-iron furnace grate bars (just 3 bold vertical bars, no thin noise)
    for bar_x in (-hw * 0.34, 0.0, hw * 0.34):
        bx = cx + bar_x
        batcher.add_wire(
            [[(bx, cz - hh * 0.76), (bx, cz + hh * 0.74)]],
            "bone_shadow",
            radius=0.085,
            y=0.40,
        )
        batcher.add_wire(
            [[(bx - 0.03, cz - hh * 0.68), (bx - 0.03, cz + hh * 0.64)]],
            "bone_mid",
            radius=0.034,
            y=0.37,
        )

    # Bold oxidised copper arch lintel and lower sill
    batcher.add_wire([arch_pts], "copper_rim", radius=0.068, y=0.38)
    batcher.add_wire(
        [[(cx - hw * 0.88, cz - hh * 0.80), (cx + hw * 0.88, cz - hh * 0.80)]],
        "oxide_patina",
        radius=0.066,
        y=0.38,
    )

    # Subtle green coolant indicator slit on upper brow
    brow_z = cz + hh * 0.96 + (0.04 if idx % 2 == 0 else -0.04)
    batcher.add_wire(
        [[(cx - hw * 0.32, brow_z), (cx + hw * 0.32, brow_z)]],
        "green_glow",
        radius=0.042,
        y=0.36,
    )


def build_far_layer(batcher):
    """Vast forge-hive wall with furnaces and hex cells.

    Periodically tiled across (-WORLD_W, 0, +WORLD_W) for seamless horizontal wrap.
    Leaves generous transparent openings along the upper vault and between hex
    clusters so the deep arena void reads cleanly behind the boss.
    """
    w = WORLD_W

    for copy_off in (-w, 0.0, w):
        # Upper vaulted forge-hive crown (leaves top ~18% open & transparent)
        steps = 40
        upper_top = []
        upper_bot = []
        for i in range(steps + 1):
            t = i / steps
            x = copy_off + t * w
            ang = t * math.tau
            z_hi = 4.48 - 0.36 * math.sin(ang * 2.0)
            z_lo = 3.05 + 0.52 * math.cos(ang * 2.0)
            upper_top.append((x, z_hi))
            upper_bot.append((x, z_lo))
        batcher.add_plate(upper_top + list(reversed(upper_bot)), "forge_abyss", y=0.64)
        batcher.add_wire([upper_bot], "copper_dark", radius=0.064, y=0.56)

        # Heavy lower forge foundation rising from the bottom edge
        bot_top = []
        for i in range(steps + 1):
            t = i / steps
            x = copy_off + t * w
            ang = t * math.tau
            z_hi = -2.65 + 0.48 * math.sin(ang * 2.0 + 0.6)
            bot_top.append((x, z_hi))
        bot_poly = [(copy_off, -HALF_H - 0.3), (copy_off + w, -HALF_H - 0.3)] + list(reversed(bot_top))
        batcher.add_plate(bot_poly, "forge_abyss", y=0.62)
        batcher.add_wire([bot_top], "oxide_dark", radius=0.064, y=0.54)

        # Seamless horizontal structural bone-and-copper conduits
        for cz_band, mat_key, rad in (
            (3.45, "bone_shadow", 0.080),
            (-3.25, "copper_dark", 0.088),
            (-4.25, "sinew_dark", 0.095),
        ):
            pts = []
            for i in range(steps + 1):
                t = i / steps
                x = copy_off + t * w
                z = cz_band + 0.18 * math.sin(t * math.tau * 2.0)
                pts.append((x, z))
            batcher.add_wire([pts], mat_key, radius=rad, y=0.52)

        # Two massive arched forge furnaces per tile
        for f_idx in range(FAR_FURNACE_COUNT):
            fx = copy_off + (f_idx + 0.5) * (w / FAR_FURNACE_COUNT)
            fz = -0.35 + (0.20 if f_idx == 0 else -0.18)
            add_forge_furnace(batcher, fx, fz, fw=3.60, fh=3.95, idx=f_idx)

        # Bold honeycomb hex-cell clusters flanking the furnaces (leaving negative space)
        hex_clusters = (
            # Left boundary cluster (wraps seamlessly across x = 0 / x = WORLD_W)
            (0.0, 1.30, "green"),
            (0.0, -0.35, "dark"),
            (0.0, -2.00, "amber"),
            (1.42, 0.48, "dark"),
            (1.42, -1.18, "green"),
            # Mid-bridge cluster between the two furnaces
            (10.0, 1.35, "amber"),
            (10.0, -0.30, "dark"),
            (10.0, -1.95, "green"),
            (8.58, 0.52, "dark"),
            (11.42, -1.12, "dark"),
            # Right approach toward tile wrap
            (18.58, 0.48, "dark"),
            (18.58, -1.18, "amber"),
        )
        for h_idx, (hx, hz, mode) in enumerate(hex_clusters):
            jitter_z = det_range(SEED_FAR, h_idx, -0.06, 0.06)
            add_hex_cell(
                batcher,
                copy_off + hx,
                hz + jitter_z,
                FAR_HEX_RADIUS_X,
                FAR_HEX_RADIUS_Z,
                mode,
                y_base=0.50,
            )


# ---------------------------------------------------------------------------
# LAYER 2: MID — Piston towers, ribs and steam
# ---------------------------------------------------------------------------

def add_piston_tower(batcher, cx, idx):
    """Build one tall biomechanical piston tower with chrome shafts, copper collars, and steam."""
    col_w = 1.65 if idx % 2 == 0 else 1.45
    hw = col_w * 0.5

    # Dark vertical structural spine (stops below top edge so top row stays transparent)
    top_z = 4.68
    bot_z = -HALF_H - 0.25
    batcher.add_plate(rect(cx - hw, cx + hw, bot_z, top_z), "forge_dark", y=0.38)
    batcher.add_wire([[(cx - hw, bot_z), (cx - hw, top_z)]], "chrome_mid", radius=0.062, y=0.28)
    batcher.add_wire([[(cx + hw, bot_z), (cx + hw, top_z)]], "copper_dark", radius=0.058, y=0.28)

    # Upper & lower chrome hydraulic piston sleeves with bold specular edge
    piston_z_offset = 0.35 if idx % 2 == 0 else -0.35
    for sleeve_z0, sleeve_z1 in ((-4.6, -1.7 + piston_z_offset), (1.8 + piston_z_offset, 4.35)):
        sw = hw * 0.68
        batcher.add_plate(rect(cx - sw, cx + sw, sleeve_z0, sleeve_z1), "chrome_dark", y=0.32)
        batcher.add_plate(rect(cx - sw * 0.85, cx - sw * 0.25, sleeve_z0 + 0.12, sleeve_z1 - 0.12), "chrome_mid", y=0.29)
        batcher.add_wire(
            [[(cx - sw * 0.62, sleeve_z0 + 0.16), (cx - sw * 0.62, sleeve_z1 - 0.16)]],
            "chrome_rim",
            radius=0.052,
            y=0.24,
        )

    # Exposed central chrome piston rod connecting upper & lower sleeves
    rod_w = hw * 0.32
    rod_z0 = -1.75 + piston_z_offset
    rod_z1 = 1.85 + piston_z_offset
    batcher.add_plate(rect(cx - rod_w, cx + rod_w, rod_z0, rod_z1), "chrome_mid", y=0.30)
    batcher.add_wire([[(cx - rod_w * 0.45, rod_z0), (cx - rod_w * 0.45, rod_z1)]], "chrome_rim", radius=0.044, y=0.23)

    # Heavy oxidised copper piston collars / exhaust valves
    for collar_z in (-2.05 + piston_z_offset, 1.95 + piston_z_offset, 3.65):
        cw = hw * 1.24
        ch = 0.28
        batcher.add_plate(rect(cx - cw, cx + cw, collar_z - ch, collar_z + ch), "copper_dark", y=0.26)
        batcher.add_plate(rect(cx - cw * 0.92, cx + cw * 0.92, collar_z - ch * 0.38, collar_z + ch * 0.38), "copper_mid", y=0.24)
        batcher.add_wire([closed(rect(cx - cw, cx + cw, collar_z - ch, collar_z + ch))], "copper_rim", radius=0.044, y=0.20)
        # Small green-amber pressure vent glow
        glow_mat = "green_glow" if idx % 2 == 0 else "amber_glow"
        batcher.add_wire([[(cx - cw * 0.45, collar_z), (cx + cw * 0.45, collar_z)]], glow_mat, radius=0.036, y=0.18)

    # Ribbed bone flanges gripping the tower base and upper crown
    for side in (-1.0, 1.0):
        for r_i, rz in enumerate((-3.4, -2.55, 2.75, 3.55)):
            x0 = cx + side * hw * 0.85
            x1 = cx + side * (hw + 0.82 + 0.14 * (r_i % 2))
            z_tip = rz + (0.28 if rz > 0 else -0.28)
            rib_pts = [
                (x0, rz),
                ((x0 + x1) * 0.5, rz + (0.26 if rz > 0 else -0.26)),
                (x1, z_tip),
            ]
            batcher.add_wire([rib_pts], "bone_shadow", radius=0.125, y=0.25)
            batcher.add_wire([rib_pts], "bone_rim", radius=0.042, y=0.21)

    # Translucent steam plumes venting cleanly into the negative space beside collars
    vent_side = 1.0 if idx % 2 == 0 else -1.0
    for vz, scale in ((-2.05 + piston_z_offset, 1.0), (1.95 + piston_z_offset, 0.85)):
        sx = cx + vent_side * (hw + 0.95)
        batcher.add_plate(ellipse_poly(sx, vz + 0.25, 0.95 * scale, 0.52 * scale, 20), "steam_dense", y=0.35)
        batcher.add_plate(ellipse_poly(sx + vent_side * 0.85, vz + 0.65, 1.35 * scale, 0.68 * scale, 20), "steam_soft", y=0.37)
        batcher.add_plate(ellipse_poly(sx + vent_side * 1.55, vz + 1.05, 1.10 * scale, 0.58 * scale, 18), "steam_soft", y=0.39)


def build_mid_layer(batcher):
    """Piston towers, ribbed bone arches, wet sinew tendons, and venting steam.

    Periodically tiled across (-WORLD_W, 0, +WORLD_W) for seamless horizontal wrap.
    Keeps wide open bays between towers for high-contrast combat readability.
    """
    w = WORLD_W

    for copy_off in (-w, 0.0, w):
        # Three bold piston towers per tile
        for idx, tx in enumerate(MID_TOWER_XS):
            add_piston_tower(batcher, copy_off + tx, idx)

        # Sweeping ribbed bone arches spanning between adjacent towers (top and bottom)
        spans = (
            (MID_TOWER_XS[0], MID_TOWER_XS[1]),
            (MID_TOWER_XS[1], MID_TOWER_XS[2]),
            (MID_TOWER_XS[2], MID_TOWER_XS[0] + w),
        )
        for s_idx, (x0, x1) in enumerate(spans):
            xm = copy_off + (x0 + x1) * 0.5
            span_rx = (x1 - x0) * 0.48

            # Upper bone rib arch
            top_arch = arc_points(xm, 3.05, span_rx, 1.48, 0.14 * math.pi, 0.86 * math.pi, 22)
            batcher.add_wire([top_arch], "bone_shadow", radius=0.19, y=0.34)
            batcher.add_wire([top_arch], "bone_mid", radius=0.11, y=0.29)
            top_rim = [(px, pz + 0.06) for px, pz in top_arch[2:-2]]
            batcher.add_wire([top_rim], "bone_rim", radius=0.044, y=0.25)

            # Lower inverted bone cradle arch
            bot_arch = arc_points(xm, -3.20, span_rx, 1.45, 1.14 * math.pi, 1.86 * math.pi, 22)
            batcher.add_wire([bot_arch], "bone_shadow", radius=0.19, y=0.34)
            batcher.add_wire([bot_arch], "bone_mid", radius=0.11, y=0.29)
            bot_rim = [(px, pz + 0.07) for px, pz in bot_arch[2:-2]]
            batcher.add_wire([bot_rim], "bone_rim", radius=0.042, y=0.25)

            # Wet sinew tension cable slung beneath each upper arch
            sag = 0.62 + det_range(SEED_MID, s_idx, -0.10, 0.12)
            sinew = catenary_points(copy_off + x0 + 0.65, 3.15, copy_off + x1 - 0.65, 3.15, sag, 20)
            batcher.add_wire([sinew], "sinew_dark", radius=0.11, y=0.27)
            batcher.add_wire([sinew], "sinew_mid", radius=0.056, y=0.23)
            batcher.add_wire([[(px, pz + 0.03) for px, pz in sinew[3:-3]]], "sinew_wet", radius=0.026, y=0.20)


# ---------------------------------------------------------------------------
# LAYER 3: NEAR — Foreground cables and rivet clusters framing top and bottom
# ---------------------------------------------------------------------------

def add_rivet_cluster(batcher, cx, cz, is_top, idx):
    """Add a bold riveted biomechanical armor bracket along top or bottom margin."""
    sign = 1.0 if is_top else -1.0
    bw = 2.45 if idx % 2 == 0 else 2.05
    hw = bw * 0.5
    outer_z = (HALF_H - 0.12) if is_top else (-HALF_H - 0.10)
    inner_z = (NEAR_TOP_MARGIN_Z + (0.06 if idx % 2 == 0 else 0.18)) if is_top else (
        NEAR_BOT_MARGIN_Z - (0.06 if idx % 2 == 0 else 0.18)
    )

    # Heavy beveled silhouette plate
    plate = [
        (cx - hw * 1.12, outer_z),
        (cx + hw * 1.12, outer_z),
        (cx + hw * 0.86, inner_z),
        (cx - hw * 0.86, inner_z),
    ]
    batcher.add_plate(plate, "forge_abyss", y=0.18)
    batcher.add_wire([closed(plate)], "copper_mid", radius=0.058, y=0.12)

    # Oxidised copper inner fascia plate
    fascia_z0 = inner_z + sign * 0.14
    fascia_z1 = inner_z + sign * 0.62
    fascia = rect(cx - hw * 0.72, cx + hw * 0.72, min(fascia_z0, fascia_z1), max(fascia_z0, fascia_z1))
    batcher.add_plate(fascia, "copper_dark", y=0.15)
    batcher.add_wire([[(cx - hw * 0.72, fascia_z0), (cx + hw * 0.72, fascia_z0)]], "oxide_patina", radius=0.044, y=0.10)

    # Bold rivet cluster (3-4 large rivet heads with crisp chrome rim highlights)
    rivet_offsets = (-0.75, -0.25, 0.25, 0.75) if idx % 2 == 0 else (-0.55, 0.0, 0.55)
    rivet_z = inner_z + sign * 0.38
    for r_off in rivet_offsets:
        rx = cx + r_off
        batcher.add_plate(ellipse_poly(rx, rivet_z, 0.14, 0.14, 14), "chrome_dark", y=0.11)
        batcher.add_plate(ellipse_poly(rx - 0.03, rivet_z + 0.03, 0.07, 0.07, 10), "chrome_rim", y=0.08)

    # Restrained green/amber status indicator pip
    pip_mat = "green_glow" if (idx + (1 if is_top else 0)) % 2 == 0 else "amber_glow"
    batcher.add_wire(
        [[(cx - 0.24, inner_z + sign * 0.12), (cx + 0.24, inner_z + sign * 0.12)]],
        pip_mat,
        radius=0.036,
        y=0.07,
    )


def build_near_layer(batcher):
    """Foreground cables and rivet clusters framing top and bottom, mostly transparent.

    Periodically tiled across (-WORLD_W, 0, +WORLD_W) for seamless horizontal wrap.
    Keeps the central 65%+ playfield completely open (>90% clear in central 60%).
    """
    w = WORLD_W
    step_x = w / NEAR_BRACKET_COUNT

    for copy_off in (-w, 0.0, w):
        # Top and bottom riveted armor clusters (offset horizontally for dynamic rhythm)
        for i in range(NEAR_BRACKET_COUNT):
            tx = copy_off + (i + 0.5) * step_x
            bx = copy_off + ((i + 0.15) % NEAR_BRACKET_COUNT) * step_x + 0.75
            add_rivet_cluster(batcher, tx, NEAR_TOP_MARGIN_Z, is_top=True, idx=i)
            add_rivet_cluster(batcher, bx, NEAR_BOT_MARGIN_Z, is_top=False, idx=i)

        # Heavy foreground cables draping seamlessly along the top border
        for i in range(NEAR_BRACKET_COUNT):
            x0 = copy_off + i * step_x
            x1 = copy_off + (i + 1) * step_x
            sag_top = 0.44 + det_range(SEED_NEAR, i * 2, 0.0, 0.18)
            top_cable_a = catenary_points(x0, 4.92, x1, 4.92, sag_top, 20)
            top_cable_b = catenary_points(x0, 4.62, x1, 4.62, sag_top * 0.78, 20)
            batcher.add_wire([top_cable_a], "chrome_dark", radius=0.115, y=0.14)
            batcher.add_wire([[(px, pz + 0.04) for px, pz in top_cable_a[2:-2]]], "chrome_rim", radius=0.032, y=0.10)
            batcher.add_wire([top_cable_b], "sinew_dark", radius=0.082, y=0.13)
            batcher.add_wire([[(px, pz - 0.03) for px, pz in top_cable_b[3:-3]]], "sinew_wet", radius=0.024, y=0.09)

        # Heavy foreground cables & conduits framing the bottom border
        for i in range(NEAR_BRACKET_COUNT):
            x0 = copy_off + i * step_x
            x1 = copy_off + (i + 1) * step_x
            arch_bot = -(0.40 + det_range(SEED_NEAR, i * 2 + 1, 0.0, 0.18))
            bot_cable_a = catenary_points(x0, -4.96, x1, -4.96, arch_bot, 20)
            bot_cable_b = catenary_points(x0, -4.64, x1, -4.64, arch_bot * 0.72, 20)
            batcher.add_wire([bot_cable_a], "copper_dark", radius=0.120, y=0.14)
            batcher.add_wire([[(px, pz + 0.04) for px, pz in bot_cable_a[2:-2]]], "copper_rim", radius=0.034, y=0.10)
            batcher.add_wire([bot_cable_b], "chrome_dark", radius=0.078, y=0.13)
            batcher.add_wire([[(px, pz + 0.03) for px, pz in bot_cable_b[3:-3]]], "oxide_patina", radius=0.026, y=0.09)


LAYER_BUILDERS = {
    "far": build_far_layer,
    "mid": build_mid_layer,
    "near": build_near_layer,
}


def render_layer(layer_name):
    """Render one 1920x1080 seamlessly tiling RGBA layer with glare-bleed crop."""
    render_w = ART_WIDTH + 2 * GLARE_BLEED_PX  # 2304 px
    ortho_x = render_w / PX_PER_UNIT           # 24.0 world units

    reset_scene()
    mats = make_materials()
    batcher = MeshBatcher(mats)
    LAYER_BUILDERS[layer_name](batcher)
    batcher.flush()

    setup_camera_and_render(render_w, ART_HEIGHT, ortho_x)

    with tempfile.TemporaryDirectory(prefix=f"l5bossbg-{layer_name}-") as tmpdir:
        tmp_path = os.path.join(tmpdir, f"{layer_name}.png")
        bpy.context.scene.render.filepath = tmp_path
        print(f"[art_l5bossbg] rendering {layer_name}.png ({ART_WIDTH}x{ART_HEIGHT})", flush=True)
        bpy.ops.render.render(write_still=True)
        full_f = load_image_array(tmp_path)

    core_f = full_f[:, GLARE_BLEED_PX:GLARE_BLEED_PX + ART_WIDTH, :].copy()
    # Guarantee PNG top row (Blender bottom-up index -1) is cleanly transparent
    core_f[-1, :, :] = 0.0

    out_path = os.path.join(OUT_DIR, f"{layer_name}.png")
    save_image_array(out_path, core_f)
    print(f"[art_l5bossbg] wrote {out_path}", flush=True)
    return core_f


def build_contact_sheet(layer_arrays):
    """Build a 1920x1080 2x2 contact sheet: far, mid, near, and stacked composite."""
    sh = STYLE["sheet"]
    width, height = sh["width"], sh["height"]
    canvas = np.zeros((height, width, 4), dtype=np.float32)

    # Dark studio forge-green backdrop with subtle grid so transparency reads clearly
    top_col = np.array((0.012, 0.022, 0.018), dtype=np.float32)
    bot_col = np.array((0.004, 0.009, 0.007), dtype=np.float32)
    t = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    canvas[..., :3] = bot_col * (1.0 - t) + top_col * t
    canvas[..., 3] = 1.0

    for yy in range(0, height, 36):
        canvas[yy:yy + 1, :, :3] += np.array((0.014, 0.026, 0.020), dtype=np.float32)
    for xx in range(0, width, 48):
        canvas[:, xx:xx + 1, :3] += np.array((0.010, 0.020, 0.015), dtype=np.float32)

    margin = sh["margin"]
    gap_x = sh["gap_x"]
    gap_y = sh["gap_y"]
    cell_w = (width - 2 * margin - gap_x) // 2
    cell_h = (height - 2 * margin - gap_y) // 2

    # Build stacked composite (dark forge-void backing + far + mid + near)
    comp = np.zeros((ART_HEIGHT, ART_WIDTH, 4), dtype=np.float32)
    comp[..., :3] = np.array(pal("forge_void")[:3], dtype=np.float32)
    comp[..., 3] = 1.0
    for name in LAYERS:
        composite(comp, layer_arrays[name], 0, 0)

    panels = (
        (0, 0, layer_arrays["far"], pal("copper_rim")),
        (1, 0, layer_arrays["mid"], pal("chrome_rim")),
        (0, 1, layer_arrays["near"], pal("green_glow")),
        (1, 1, comp, pal("amber_glow")),
    )

    for col, row, arr_f, accent in panels:
        xpos = margin + col * (cell_w + gap_x)
        # row=0 at top (Blender array y=0 is bottom)
        ypos = height - margin - (row + 1) * cell_h - row * gap_y
        draw_rect(canvas, xpos - 4, ypos - 4, xpos + cell_w + 4, ypos + cell_h + 4, (0.008, 0.015, 0.012, 0.94))
        draw_rect(canvas, xpos - 3, ypos + cell_h + 1, xpos + cell_w + 3, ypos + cell_h + 4, accent)
        draw_rect(canvas, xpos - 3, ypos - 4, xpos + cell_w + 3, ypos - 1, accent)
        thumb = resize_nearest(arr_f, cell_w, cell_h)
        composite(canvas, thumb, xpos, ypos)

    sheet_path = os.path.join(OUT_DIR, "contact_sheet.png")
    save_image_array(sheet_path, canvas)
    print(f"[art_l5bossbg] wrote {sheet_path} ({width}x{height})", flush=True)


def build_all():
    t0 = time.time()
    os.makedirs(OUT_DIR, exist_ok=True)
    layer_arrays = {}
    for name in LAYERS:
        layer_arrays[name] = render_layer(name)
    build_contact_sheet(layer_arrays)
    elapsed = time.time() - t0
    print(f"[art_l5bossbg] complete in {elapsed:.1f}s", flush=True)


BUILDERS = {
    "far": lambda: render_layer("far"),
    "mid": lambda: render_layer("mid"),
    "near": lambda: render_layer("near"),
    "all": build_all,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    BUILDERS["all"]()


if __name__ == "__main__":
    main()
