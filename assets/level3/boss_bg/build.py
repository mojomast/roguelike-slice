"""Procedural Level 3 (BLOOD) boss-fight parallax backdrop builder (ART-L3BOSSBG).

Renders a three-layer boss-fight backdrop for the blood level, used while a
boss is on screen (LevelDef.boss_backgrounds):
  - far.png  : 1920x1080 RGBA transparent, seamless horizontal loop tile
               (vast pulsing heart-chamber wall with arteries)
  - mid.png  : 1920x1080 RGBA transparent, seamless horizontal loop tile
               (ribcage arches and hanging veins with blood falls)
  - near.png : 1920x1080 RGBA transparent, seamless horizontal loop tile
               (wet foreground tendrils and clots framing top and bottom,
               mostly transparent)
  - contact_sheet.png : 1920x1080 RGBA 2x2 overview (far, mid, near, composite)

Matches the Level 3 track art scale (1.5x logical 1280x720 -> 1920x1080) and
wet crimson / bile-amber palette from assets/level3/track/_build_b, tuned
darker and more dramatic for boss-fight bullet readability.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level3/boss_bg/build.py

Set LEVEL3_BOSS_BG_OUT to redirect output to a custom directory.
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

ENV_OUT = os.environ.get("LEVEL3_BOSS_BG_OUT")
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

SEED_FAR = 701
SEED_MID = 809
SEED_NEAR = 911

STYLE = copy.deepcopy(neon_style.STYLE)
STYLE.update({
    "boss_palette": {
        # Deeper, darker visceral flesh & clot tones than the normal track
        "flesh_void": (0.008, 0.001, 0.004, 1.0),
        "flesh_abyss": (0.013, 0.002, 0.006, 1.0),
        "flesh_dark": (0.024, 0.003, 0.009, 1.0),
        "flesh_mid": (0.048, 0.006, 0.015, 1.0),
        "flesh_rib": (0.082, 0.011, 0.024, 1.0),
        "clot_dark": (0.016, 0.002, 0.006, 1.0),
        "clot_pool": (0.056, 0.005, 0.013, 1.0),
        # Darkened rose-ivory bone for dramatic ribcage arches
        "bone_shadow": (0.045, 0.018, 0.023, 1.0),
        "bone_mid": (0.078, 0.034, 0.040, 1.0),
        "bone_rim": (0.24, 0.11, 0.12, 1.0),
        # Wet crimson arteries, blood falls, specular rose, and bile-amber accents
        "crimson_deep": (0.22, 0.009, 0.036, 1.0),
        "crimson_bright": (0.62, 0.026, 0.105, 1.0),
        "crimson_fall": (0.34, 0.013, 0.052, 1.0),
        "wet_spec": (0.72, 0.22, 0.32, 1.0),
        "bile_dim": (0.28, 0.13, 0.012, 1.0),
        "bile_bright": (0.85, 0.48, 0.038, 1.0),
        "mist_crimson": (0.24, 0.014, 0.044, 1.0),
        "mist_amber": (0.32, 0.15, 0.018, 1.0),
        "heart_aura": (0.46, 0.025, 0.095, 1.0),
    },
    "boss_render": {
        "samples": 2,
        "exposure": 0.02,
        "glare_threshold": 0.56,
        "glare_mix": -0.30,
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
    """Dark, high-contrast wet crimson and bile-amber boss backdrop materials."""
    return {
        "flesh_void": emission_material("flesh_void", pal("flesh_void"), 0.90),
        "flesh_abyss": emission_material("flesh_abyss", pal("flesh_abyss"), 0.90),
        "flesh_dark": emission_material("flesh_dark", pal("flesh_dark"), 0.92),
        "flesh_mid": emission_material("flesh_mid", pal("flesh_mid"), 0.92),
        "flesh_rib": emission_material("flesh_rib", pal("flesh_rib"), 0.95),
        "flesh_veil": alpha_emission_material("flesh_veil", pal("flesh_mid"), 0.52, 0.88),
        "clot_dark": emission_material("clot_dark", pal("clot_dark"), 0.92),
        "clot_pool": emission_material("clot_pool", pal("clot_pool"), 0.98),
        "bone_shadow": emission_material("bone_shadow", pal("bone_shadow"), 0.92),
        "bone_mid": emission_material("bone_mid", pal("bone_mid"), 0.95),
        "bone_rim": emission_material("bone_rim", pal("bone_rim"), 1.08),
        "crimson_deep": emission_material("crimson_deep", pal("crimson_deep"), 1.12),
        "crimson_bright": emission_material("crimson_bright", pal("crimson_bright"), 1.48),
        "crimson_fall": alpha_emission_material("crimson_fall", pal("crimson_fall"), 0.72, 1.22),
        "crimson_fall_core": alpha_emission_material("crimson_fall_core", pal("crimson_bright"), 0.58, 1.45),
        "wet_spec": emission_material("wet_spec", pal("wet_spec"), 1.38),
        "wet_spec_soft": alpha_emission_material("wet_spec_soft", pal("wet_spec"), 0.48, 1.18),
        "bile_dim": emission_material("bile_dim", pal("bile_dim"), 1.05),
        "bile_bright": emission_material("bile_bright", pal("bile_bright"), 1.55),
        "bile_soft": alpha_emission_material("bile_soft", pal("bile_bright"), 0.40, 1.18),
        "mist_crimson": alpha_emission_material("mist_crimson", pal("mist_crimson"), 0.28, 1.02),
        "mist_crimson_dense": alpha_emission_material("mist_crimson_dense", pal("mist_crimson"), 0.44, 1.12),
        "mist_amber": alpha_emission_material("mist_amber", pal("mist_amber"), 0.24, 1.05),
        "heart_aura": alpha_emission_material("heart_aura", pal("heart_aura"), 0.34, 1.22),
    }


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

    def add_wire(self, polylines, mat_key, radius=0.032, y=-0.06):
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
# LAYER 1: FAR — Vast pulsing heart-chamber wall with arteries
# ---------------------------------------------------------------------------

def build_far_layer(batcher):
    """Vast pulsing heart-chamber wall with branching arteries & cardiac cavities.

    Periodically tiled across [-WORLD_W, 0, +WORLD_W] for seamless horizontal wrap.
    Keeps upper vault openings transparent (>25% clear) so the deep arena void
    reads behind the chamber wall while filling the heart-wall silhouette.
    """
    w = WORLD_W

    # Continuous undulating lower & mid muscular heart-chamber wall bands
    for copy_off in (-w, 0.0, w):
        # Upper vaulted muscular chamber canopy (leaves top margin + high cavities transparent)
        top_steps = 48
        upper_top = []
        upper_bot = []
        for i in range(top_steps + 1):
            t = i / top_steps
            x = copy_off + t * w
            ang = t * math.tau
            z_hi = 4.25 - 0.50 * math.sin(ang * 2.0) + 0.20 * math.cos(ang * 4.0)
            z_lo = 2.55 + 0.68 * math.cos(ang * 2.0) - 0.25 * math.sin(ang * 3.0)
            upper_top.append((x, z_hi))
            upper_bot.append((x, z_lo))
        batcher.add_plate(upper_top + list(reversed(upper_bot)), "flesh_dark", y=0.62)
        batcher.add_wire([upper_bot], "crimson_deep", radius=0.044, y=0.52)

        # Lower heavy ventricular chamber wall rising from bottom edge
        bot_top = []
        for i in range(top_steps + 1):
            t = i / top_steps
            x = copy_off + t * w
            ang = t * math.tau
            z_hi = -2.25 + 0.58 * math.sin(ang * 2.0 + 0.8) + 0.24 * math.cos(ang * 4.0)
            bot_top.append((x, z_hi))
        bot_poly = [(copy_off, -HALF_H - 0.3), (copy_off + w, -HALF_H - 0.3)] + list(reversed(bot_top))
        batcher.add_plate(bot_poly, "flesh_abyss", y=0.60)
        batcher.add_wire([bot_top], "crimson_deep", radius=0.042, y=0.50)

        # Two massive pulsing cardiac chambers / muscular alcoves per tile
        for c_idx in range(2):
            cx = copy_off + (c_idx + 0.5) * (w * 0.5)
            cz = -0.15 + (0.28 if c_idx == 0 else -0.22)
            rx = 4.15
            rz = 2.85

            # Outer muscular ring framing the heart-chamber recess
            outer = arc_points(cx, cz, rx, rz, 0.0, math.tau, 32)
            inner = arc_points(cx, cz, rx * 0.78, rz * 0.78, 0.0, math.tau, 32)
            # Split into upper and lower crescent plates for clean non-self-intersecting quads
            for k in range(32):
                k2 = (k + 1) % 32
                quad = [outer[k], outer[k2], inner[k2], inner[k]]
                batcher.add_plate(quad, "flesh_mid" if k % 2 == 0 else "flesh_dark", y=0.56)

            # Deep crimson pulsing heart-wall aura inside each chamber
            batcher.add_plate(ellipse_poly(cx, cz, rx * 0.68, rz * 0.64, 28), "heart_aura", y=0.58)
            batcher.add_plate(ellipse_poly(cx, cz, rx * 0.36, rz * 0.34, 22), "mist_crimson_dense", y=0.54)
            batcher.add_plate(ellipse_poly(cx, cz, rx * 0.16, rz * 0.15, 16), "bile_soft", y=0.50)

            # Concentric muscular striation rings
            ring_outer = arc_points(cx, cz, rx * 0.94, rz * 0.94, 0.0, math.tau, 32)
            ring_inner = arc_points(cx, cz, rx * 0.62, rz * 0.62, 0.0, math.tau, 28)
            batcher.add_wire([ring_outer], "crimson_deep", radius=0.048, y=0.46)
            batcher.add_wire([ring_inner], "crimson_bright", radius=0.026, y=0.44)

            # Radial muscular septum ribs
            for r_idx in range(8):
                ang = r_idx * (math.tau / 8.0) + 0.22
                p0 = (cx + math.cos(ang) * rx * 0.24, cz + math.sin(ang) * rz * 0.24)
                p1 = (cx + math.cos(ang) * rx * 0.95, cz + math.sin(ang) * rz * 0.95)
                batcher.add_wire([[p0, p1]], "flesh_rib", radius=0.065, y=0.48)
                batcher.add_wire([[p0, p1]], "crimson_deep", radius=0.022, y=0.43)

        # Vast branching arterial trunks sweeping seamlessly left-to-right
        for trunk_idx in range(3):
            z_base = -2.6 + trunk_idx * 2.55
            amp = 0.55 + trunk_idx * 0.14
            phase = trunk_idx * 1.35
            pts = []
            for s in range(33):
                t = s / 32.0
                x = copy_off + t * w
                z = z_base + math.sin(t * math.tau * 2.0 + phase) * amp
                pts.append((x, z))
            # Thick dark vessel body + bright pulsing crimson core + wet specular glint
            batcher.add_wire([pts], "flesh_rib", radius=0.14, y=0.45)
            batcher.add_wire([pts], "crimson_deep", radius=0.055, y=0.41)
            spec_pts = [(p[0], p[1] + 0.05) for p in pts]
            batcher.add_wire([spec_pts], "wet_spec_soft", radius=0.018, y=0.39)

            # Secondary arterial branches forking off each trunk
            for b_idx in range(4):
                bt = (b_idx + 0.35 + trunk_idx * 0.12) / 4.0
                bx0 = copy_off + bt * w
                bz0 = z_base + math.sin(bt * math.tau * 2.0 + phase) * amp
                direction = 1.0 if (b_idx + trunk_idx) % 2 == 0 else -1.0
                branch = []
                for k in range(8):
                    u = k / 7.0
                    bx = bx0 + u * 2.1 * (1.0 if b_idx % 2 == 0 else -1.0)
                    bz = bz0 + direction * (u * 1.45 + math.sin(u * math.pi) * 0.25)
                    branch.append((bx, bz))
                batcher.add_wire([branch], "crimson_deep", radius=0.032, y=0.42)
                if b_idx % 2 == 0:
                    # Pulsing bile-amber arterial valve node at fork
                    batcher.add_plate(ellipse_poly(bx0, bz0, 0.20, 0.14, 12), "bile_dim", y=0.38)
                    batcher.add_plate(ellipse_poly(bx0, bz0, 0.08, 0.06, 10), "bile_bright", y=0.36)

        # Vertical muscular buttress columns anchoring the heart wall between chambers
        for col_idx in range(2):
            bx = copy_off + col_idx * (w * 0.5)
            col_outline = [
                (bx - 1.15, -HALF_H - 0.2),
                (bx + 1.15, -HALF_H - 0.2),
                (bx + 0.72, -0.4),
                (bx + 0.92, 4.05),
                (bx - 0.92, 4.05),
                (bx - 0.72, -0.4),
            ]
            batcher.add_plate(col_outline, "flesh_dark", y=0.52)
            left_vein = [(bx - 0.85, -4.8), (bx - 0.55, -0.4), (bx - 0.80, 4.2)]
            right_vein = [(bx + 0.85, -4.8), (bx + 0.55, -0.4), (bx + 0.80, 4.2)]
            batcher.add_wire([left_vein], "crimson_deep", radius=0.038, y=0.44)
            batcher.add_wire([right_vein], "crimson_bright", radius=0.024, y=0.43)


# ---------------------------------------------------------------------------
# LAYER 2: MID — Ribcage arches and hanging veins with blood falls
# ---------------------------------------------------------------------------

def add_rib_arch(batcher, cx, span, base_z, crown_z, thickness, y_base, seed):
    """Curved bone-and-sinew ribcage arch spanning across the arena."""
    outer_pts = arc_points(cx, base_z, span * 0.5, crown_z - base_z, 0.05, math.pi - 0.05, 24)
    inner_pts = arc_points(cx, base_z, span * 0.5 - thickness, crown_z - base_z - thickness * 0.85,
                           0.08, math.pi - 0.08, 24)
    arch_poly = outer_pts + list(reversed(inner_pts))
    batcher.add_plate(arch_poly, "bone_shadow", y=y_base)

    # Inner curved bone ridge for 3D sculptural depth
    mid_outer = arc_points(cx, base_z, span * 0.5 - thickness * 0.20,
                           crown_z - base_z - thickness * 0.16, 0.10, math.pi - 0.10, 22)
    mid_inner = arc_points(cx, base_z, span * 0.5 - thickness * 0.62,
                           crown_z - base_z - thickness * 0.54, 0.12, math.pi - 0.12, 22)
    batcher.add_plate(mid_outer + list(reversed(mid_inner)), "bone_mid", y=y_base - 0.03)

    # Highlight edges (rose-ivory bone rim on top-left, wet crimson on inner underside)
    batcher.add_wire([outer_pts[2:-2]], "bone_rim", radius=0.036, y=y_base - 0.07)
    batcher.add_wire([inner_pts[2:-2]], "crimson_bright", radius=0.028, y=y_base - 0.08)
    batcher.add_wire([outer_pts[5:14]], "wet_spec", radius=0.018, y=y_base - 0.09)

    # Cartilage ribs / vertebrae notches along the arch
    for k in range(5):
        t = 0.18 + 0.64 * (k / 4.0)
        ang = math.pi * (1.0 - t)
        rx0 = cx + math.cos(ang) * (span * 0.5 - thickness * 0.88)
        rz0 = base_z + math.sin(ang) * (crown_z - base_z - thickness * 0.72)
        rx1 = cx + math.cos(ang) * (span * 0.5 + 0.08)
        rz1 = base_z + math.sin(ang) * (crown_z - base_z + 0.08)
        batcher.add_wire([[(rx0, rz0), (rx1, rz1)]], "flesh_dark", radius=0.042, y=y_base - 0.05)
        if k in (1, 3):
            mx, mz = 0.5 * (rx0 + rx1), 0.5 * (rz0 + rz1)
            r = det_range(seed, k, 0.11, 0.17)
            batcher.add_plate(ellipse_poly(mx, mz, r, r * 0.8, 12), "bile_dim", y=y_base - 0.10)
            batcher.add_plate(ellipse_poly(mx, mz, r * 0.45, r * 0.40, 10), "bile_bright", y=y_base - 0.11)


def add_blood_fall(batcher, cx, top_z, pool_z, width, y_base, seed):
    """Cascading crimson blood fall with wet streaks and churning crimson mist."""
    hw = width * 0.5
    batcher.add_plate(rect(cx - hw, cx + hw, pool_z, top_z), "crimson_fall", y=y_base)
    batcher.add_plate(rect(cx - hw * 0.42, cx + hw * 0.42, pool_z, top_z), "crimson_fall_core", y=y_base - 0.03)
    for s in range(3):
        sx = cx + (s - 1) * hw * 0.46
        pts = []
        for k in range(11):
            t = k / 10.0
            z = pool_z + t * (top_z - pool_z)
            wob = math.sin(t * math.tau * 1.5 + seed + s) * (hw * 0.14)
            pts.append((sx + wob, z))
        mat = "wet_spec" if s == 1 else "crimson_bright"
        batcher.add_wire([pts], mat, radius=0.018 if s == 1 else 0.024, y=y_base - 0.06)

    # Churning crimson/amber mist at impact pool
    batcher.add_plate(ellipse_poly(cx, pool_z + 0.18, width * 1.75, 0.46, 20), "mist_crimson_dense", y=y_base - 0.08)
    batcher.add_plate(ellipse_poly(cx - width * 0.65, pool_z + 0.12, width * 1.15, 0.34, 16), "mist_crimson", y=y_base - 0.10)
    batcher.add_plate(ellipse_poly(cx + width * 0.65, pool_z + 0.14, width * 1.15, 0.34, 16), "mist_crimson", y=y_base - 0.10)
    splash = arc_points(cx, pool_z + 0.06, width * 0.92, 0.22, 0.18, math.pi - 0.18, 14)
    batcher.add_wire([splash], "wet_spec", radius=0.020, y=y_base - 0.12)


def add_hanging_vein(batcher, x0, z0, x1, z1, sag, thickness, y_base, seed):
    """Catenary-like hanging vein slung between ribcage arches with dripping droplets."""
    pts = []
    steps = 16
    for i in range(steps + 1):
        t = i / steps
        x = x0 + t * (x1 - x0)
        z = z0 + t * (z1 - z0) - math.sin(t * math.pi) * sag
        pts.append((x, z))
    batcher.add_wire([pts], "flesh_dark", radius=thickness, y=y_base)
    batcher.add_wire([pts], "crimson_deep", radius=thickness * 0.48, y=y_base - 0.04)
    spec_pts = [(p[0], p[1] + thickness * 0.42) for p in pts[3:-3]]
    batcher.add_wire([spec_pts], "wet_spec_soft", radius=thickness * 0.20, y=y_base - 0.06)

    # Hanging secondary vein filaments & dripping blood beads near lowest point
    for k in range(3):
        t = 0.30 + 0.20 * k
        vx = x0 + t * (x1 - x0)
        vz = z0 + t * (z1 - z0) - math.sin(t * math.pi) * sag
        drop_len = det_range(seed, k, 0.55, 1.35)
        strand = [(vx, vz), (vx + det_range(seed + 3, k, -0.08, 0.08), vz - drop_len)]
        batcher.add_wire([strand], "crimson_bright", radius=0.016, y=y_base - 0.05)
        batcher.add_plate(ellipse_poly(strand[-1][0], strand[-1][1] - 0.10, 0.055, 0.10, 10),
                          "wet_spec", y=y_base - 0.07)


def build_mid_layer(batcher):
    """Ribcage arches, hanging veins, and cascading blood falls into dark basins."""
    w = WORLD_W

    for copy_off in (-w, 0.0, w):
        # Continuous dark blood-pool floor along lower edge
        floor_steps = 40
        floor_pts = []
        for i in range(floor_steps + 1):
            t = i / floor_steps
            x = copy_off + t * w
            z = -4.28 + 0.18 * math.sin(t * math.tau * 2.0) + 0.10 * math.cos(t * math.tau * 4.0)
            floor_pts.append((x, z))
        floor_poly = [(copy_off, -HALF_H - 0.3), (copy_off + w, -HALF_H - 0.3)] + list(reversed(floor_pts))
        batcher.add_plate(floor_poly, "clot_pool", y=0.38)
        batcher.add_wire([floor_pts], "crimson_bright", radius=0.026, y=0.30)

        # Two grand Gothic ribcage arches per tile (10 world units apart)
        for a_idx in range(2):
            acx = copy_off + (a_idx + 0.5) * (w * 0.5)
            add_rib_arch(
                batcher,
                cx=acx,
                span=9.4,
                base_z=-4.4,
                crown_z=4.55 if a_idx == 0 else 4.25,
                thickness=0.88,
                y_base=0.30,
                seed=SEED_MID + a_idx * 23,
            )
            # Secondary recessed inner rib arch for cathedral depth
            add_rib_arch(
                batcher,
                cx=acx,
                span=6.6,
                base_z=-4.3,
                crown_z=3.05 if a_idx == 0 else 2.80,
                thickness=0.52,
                y_base=0.40,
                seed=SEED_MID + 100 + a_idx * 23,
            )

        # Cascading blood falls pouring from ribcage crowns into the floor basin
        fall_specs = (
            (2.2, 3.65, 0.62),
            (7.8, 3.55, 0.48),
            (12.2, 3.40, 0.58),
            (17.8, 3.50, 0.44),
        )
        for f_idx, (fx_local, top_z, fw) in enumerate(fall_specs):
            fx = copy_off + fx_local
            pool_z = -4.25 + 0.15 * math.sin((fx_local / w) * math.tau * 2.0)
            add_blood_fall(batcher, fx, top_z, pool_z, fw, y_base=0.34, seed=SEED_MID + 200 + f_idx * 17)

        # Hanging veins slung across the upper vault and between rib piers
        vein_specs = (
            (0.4, 3.4, 5.2, 4.1, 1.35, 0.085),
            (4.8, 4.1, 9.8, 3.2, 1.55, 0.075),
            (10.2, 3.2, 15.0, 3.9, 1.40, 0.085),
            (14.8, 3.9, 19.6, 3.4, 1.50, 0.075),
            (2.0, -1.8, 8.0, -1.9, 0.85, 0.055),
            (12.0, -1.9, 18.0, -1.8, 0.90, 0.055),
        )
        for v_idx, (x0, z0, x1, z1, sag, th) in enumerate(vein_specs):
            add_hanging_vein(
                batcher,
                copy_off + x0, z0,
                copy_off + x1, z1,
                sag, th,
                y_base=0.22,
                seed=SEED_MID + 300 + v_idx * 19,
            )

        # Subtle wet specular reflection streaks on the blood basin floor
        for i in range(8):
            rx = copy_off + (i + 0.5) * (w / 8.0)
            rz = -4.75 + det_range(SEED_MID + 400, i, -0.25, 0.25)
            mat = "wet_spec_soft" if i % 2 == 0 else "bile_dim"
            batcher.add_wire([[(rx - 0.65, rz), (rx + 0.65, rz)]], mat, radius=0.018, y=0.26)


# ---------------------------------------------------------------------------
# LAYER 3: NEAR — Wet foreground tendrils & clots framing top & bottom
# ---------------------------------------------------------------------------

def add_clot_cluster(batcher, cx, base_z, rx, rz, invert, y_base, seed):
    """Coagulated foreground clot mound framing bottom (invert=False) or top (invert=True)."""
    if not invert:
        dome = arc_points(cx, base_z, rx, rz, 0.0, math.pi, 18)
        outline = [(cx + rx, base_z - 0.35), (cx - rx, base_z - 0.35)] + list(reversed(dome))
        crown = arc_points(cx, base_z, rx * 0.90, rz * 0.94, 0.32, math.pi - 0.32, 14)
        spec = arc_points(cx - rx * 0.14, base_z + rz * 0.04, rx * 0.45, rz * 0.86, 0.85, 2.05, 10)
    else:
        dome = arc_points(cx, base_z, rx, rz, math.pi, math.tau, 18)
        outline = [(cx - rx, base_z + 0.25), (cx + rx, base_z + 0.25)] + list(reversed(dome))
        crown = arc_points(cx, base_z, rx * 0.90, rz * 0.94, math.pi + 0.32, math.tau - 0.32, 14)
        spec = arc_points(cx - rx * 0.14, base_z - rz * 0.04, rx * 0.45, rz * 0.86, math.pi + 0.95, math.pi + 2.15, 10)

    batcher.add_plate(outline, "flesh_abyss", y=y_base)
    batcher.add_wire([crown], "crimson_bright", radius=0.028, y=y_base - 0.05)
    batcher.add_wire([spec], "wet_spec", radius=0.018, y=y_base - 0.07)

    # Sparse bile-amber blisters on the clot mass
    for k in range(2):
        bx = cx + det_range(seed + 1, k, -rx * 0.55, rx * 0.55)
        sign = -1.0 if invert else 1.0
        bz = base_z + sign * rz * det_range(seed + 2, k, 0.28, 0.72)
        br = det_range(seed + 3, k, 0.08, 0.15)
        batcher.add_plate(ellipse_poly(bx, bz, br, br * 0.82, 12), "bile_dim", y=y_base - 0.06)
        batcher.add_plate(ellipse_poly(bx - br * 0.2, bz + sign * br * 0.18, br * 0.42, br * 0.36, 10),
                          "bile_bright", y=y_base - 0.08)


def add_tendril(batcher, bx, bz, length, base_w, curl_dir, invert, y_base, seed):
    """Wet curling organic tendril reaching inward from top or bottom frame edge."""
    sign = -1.0 if invert else 1.0
    left_pts = []
    right_pts = []
    spine = []
    steps = 11
    for i in range(steps):
        t = i / (steps - 1)
        z = bz + sign * t * length
        sway = (math.sin(t * math.pi * 1.45 + seed) * 0.26 + curl_dir * (t ** 1.65) * 0.72)
        half = base_w * 0.5 * ((1.0 - t) ** 0.85 + 0.07)
        spine.append((bx + sway, z))
        left_pts.append((bx + sway - half, z))
        right_pts.append((bx + sway + half, z))

    batcher.add_plate(left_pts + list(reversed(right_pts)), "flesh_void", y=y_base)
    batcher.add_wire([spine], "crimson_bright", radius=0.022, y=y_base - 0.05)
    batcher.add_wire([right_pts[1:-2]], "wet_spec", radius=0.015, y=y_base - 0.07)

    # Wet blood droplet suspended off hanging top tendrils
    if invert:
        tip_x, tip_z = spine[-1]
        batcher.add_plate(ellipse_poly(tip_x, tip_z - 0.11, 0.048, 0.085, 10), "wet_spec", y=y_base - 0.08)


def build_near_layer(batcher):
    """Wet foreground tendrils and clots framing top & bottom, keeping center >65% clear."""
    w = WORLD_W

    for copy_off in (-w, 0.0, w):
        # Low dark clot ridge along bottom edge (z around -4.85 .. -5.625)
        steps = 48
        bot_pts = []
        for i in range(steps + 1):
            t = i / steps
            x = copy_off + t * w
            z = -4.92 + 0.16 * math.sin(t * math.tau * 3.0) + 0.09 * math.cos(t * math.tau * 5.0)
            bot_pts.append((x, z))
        bot_poly = [(copy_off, -HALF_H - 0.3), (copy_off + w, -HALF_H - 0.3)] + list(reversed(bot_pts))
        batcher.add_plate(bot_poly, "flesh_void", y=0.18)
        batcher.add_wire([bot_pts], "crimson_bright", radius=0.032, y=0.12)

        # Narrow dark fleshy ceiling fringe along top edge (stays below z=5.46 so row 0 is clear)
        top_ceiling_z = 5.42
        top_pts = []
        for i in range(steps + 1):
            t = i / steps
            x = copy_off + t * w
            z = 4.98 - 0.15 * math.sin(t * math.tau * 3.0 + 0.7) - 0.08 * math.cos(t * math.tau * 5.0)
            top_pts.append((x, z))
        top_poly = [(copy_off, top_ceiling_z), (copy_off + w, top_ceiling_z)] + list(reversed(top_pts))
        batcher.add_plate(top_poly, "flesh_void", y=0.18)
        batcher.add_wire([top_pts], "crimson_bright", radius=0.030, y=0.12)

        # Bottom foreground clot clusters & curling wet tendrils (z stays <= -3.1)
        for i in range(7):
            cx = copy_off + (i + 0.45) * (w / 7.0)
            rx = det_range(SEED_NEAR + 10, i, 0.85, 1.45)
            rz = det_range(SEED_NEAR + 11, i, 0.42, 0.82)
            add_clot_cluster(batcher, cx, -4.95, rx, rz, invert=False, y_base=0.15, seed=SEED_NEAR + 30 + i * 7)

            tx = cx + det_range(SEED_NEAR + 20, i, -0.55, 0.55)
            tlen = det_range(SEED_NEAR + 21, i, 0.65, 1.05)
            tw = det_range(SEED_NEAR + 22, i, 0.28, 0.48)
            curl = 1.0 if i % 2 == 0 else -1.0
            add_tendril(batcher, tx, -4.92, tlen, tw, curl, invert=False, y_base=0.14, seed=SEED_NEAR + 60 + i * 9)

        # Top foreground hanging clots & wet tendrils (z stays >= +3.2)
        for i in range(7):
            cx = copy_off + (i + 0.15) * (w / 7.0)
            rx = det_range(SEED_NEAR + 110, i, 0.78, 1.35)
            rz = det_range(SEED_NEAR + 111, i, 0.36, 0.72)
            add_clot_cluster(batcher, cx, 5.02, rx, rz, invert=True, y_base=0.15, seed=SEED_NEAR + 130 + i * 7)

            tx = cx + det_range(SEED_NEAR + 120, i, -0.50, 0.50)
            tlen = det_range(SEED_NEAR + 121, i, 0.58, 0.96)
            tw = det_range(SEED_NEAR + 122, i, 0.24, 0.42)
            curl = -1.0 if i % 2 == 0 else 1.0
            add_tendril(batcher, tx, 4.98, tlen, tw, curl, invert=True, y_base=0.14, seed=SEED_NEAR + 160 + i * 9)

        # Slung glistening foreground arterial cables hugging top and bottom edges
        for i in range(4):
            x0 = copy_off + i * (w / 4.0)
            x1 = x0 + (w / 4.0)
            bot_cable = []
            top_cable = []
            for k in range(13):
                t = k / 12.0
                cx = x0 + t * (x1 - x0)
                bot_cable.append((cx, -4.45 - math.sin(t * math.pi) * 0.34))
                top_cable.append((cx, 4.52 + math.sin(t * math.pi) * 0.30))
            batcher.add_wire([bot_cable], "crimson_deep", radius=0.032, y=0.11)
            batcher.add_wire([[(p[0], p[1] + 0.035) for p in bot_cable[2:-2]]], "wet_spec", radius=0.015, y=0.09)
            batcher.add_wire([top_cable], "crimson_deep", radius=0.030, y=0.11)
            batcher.add_wire([[(p[0], p[1] - 0.035) for p in top_cable[2:-2]]], "wet_spec", radius=0.014, y=0.09)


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

    with tempfile.TemporaryDirectory(prefix=f"l3bossbg-{layer_name}-") as tmpdir:
        tmp_path = os.path.join(tmpdir, f"{layer_name}.png")
        bpy.context.scene.render.filepath = tmp_path
        print(f"[art_l3bossbg] rendering {layer_name}.png ({ART_WIDTH}x{ART_HEIGHT})", flush=True)
        bpy.ops.render.render(write_still=True)
        full_f = load_image_array(tmp_path)

    core_f = full_f[:, GLARE_BLEED_PX:GLARE_BLEED_PX + ART_WIDTH, :].copy()
    # Guarantee PNG top row (Blender bottom-up index -1) is cleanly transparent
    core_f[-1, :, :] = 0.0

    out_path = os.path.join(OUT_DIR, f"{layer_name}.png")
    save_image_array(out_path, core_f)
    print(f"[art_l3bossbg] wrote {out_path}", flush=True)
    return core_f


def build_contact_sheet(layer_arrays):
    """Build a 1920x1080 2x2 contact sheet: far, mid, near, and stacked composite."""
    sh = STYLE["sheet"]
    width, height = sh["width"], sh["height"]
    canvas = np.zeros((height, width, 4), dtype=np.float32)

    # Dark studio maroon-black backdrop with subtle grid so transparency reads clearly
    top_col = np.array((0.024, 0.004, 0.010), dtype=np.float32)
    bot_col = np.array((0.006, 0.001, 0.004), dtype=np.float32)
    t = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    canvas[..., :3] = bot_col * (1.0 - t) + top_col * t
    canvas[..., 3] = 1.0

    for yy in range(0, height, 36):
        canvas[yy:yy + 1, :, :3] += np.array((0.032, 0.005, 0.011), dtype=np.float32)
    for xx in range(0, width, 48):
        canvas[:, xx:xx + 1, :3] += np.array((0.024, 0.004, 0.009), dtype=np.float32)

    margin = sh["margin"]
    gap_x = sh["gap_x"]
    gap_y = sh["gap_y"]
    cell_w = (width - 2 * margin - gap_x) // 2
    cell_h = (height - 2 * margin - gap_y) // 2

    # Build stacked composite (dark abyss backing + far + mid + near)
    comp = np.zeros((ART_HEIGHT, ART_WIDTH, 4), dtype=np.float32)
    comp[..., :3] = np.array(pal("flesh_void")[:3], dtype=np.float32)
    comp[..., 3] = 1.0
    for name in LAYERS:
        composite(comp, layer_arrays[name], 0, 0)

    panels = (
        (0, 0, layer_arrays["far"], pal("crimson_deep")),
        (1, 0, layer_arrays["mid"], pal("crimson_bright")),
        (0, 1, layer_arrays["near"], pal("bile_bright")),
        (1, 1, comp, pal("wet_spec")),
    )

    for col, row, arr_f, accent in panels:
        xpos = margin + col * (cell_w + gap_x)
        # row=0 at top (Blender array y=0 is bottom)
        ypos = height - margin - (row + 1) * cell_h - row * gap_y
        draw_rect(canvas, xpos - 4, ypos - 4, xpos + cell_w + 4, ypos + cell_h + 4, (0.018, 0.003, 0.008, 0.94))
        draw_rect(canvas, xpos - 3, ypos + cell_h + 1, xpos + cell_w + 3, ypos + cell_h + 4, accent)
        draw_rect(canvas, xpos - 3, ypos - 4, xpos + cell_w + 3, ypos - 1, accent)
        thumb = resize_nearest(arr_f, cell_w, cell_h)
        composite(canvas, thumb, xpos, ypos)

    sheet_path = os.path.join(OUT_DIR, "contact_sheet.png")
    save_image_array(sheet_path, canvas)
    print(f"[art_l3bossbg] wrote {sheet_path} ({width}x{height})", flush=True)


def build_all():
    t0 = time.time()
    os.makedirs(OUT_DIR, exist_ok=True)
    layer_arrays = {}
    for name in LAYERS:
        layer_arrays[name] = render_layer(name)
    build_contact_sheet(layer_arrays)
    elapsed = time.time() - t0
    print(f"[art_l3bossbg] complete in {elapsed:.1f}s", flush=True)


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
