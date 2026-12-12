"""Procedural Level 3 (BLOOD) track parallax builder — segments 4 to 6 (ART-L3B).

Renders full-length horizontal parallax layers (sky, far, mid, near) for:
  - s04_marrow_falls  (towering bone pillars, blood falls pouring into pools, mist)
  - s05_clot_fields   (dark clotted blood pools, coagulated mounds, bubbling, organic spires)
  - s06_womb_arena    (boss arena: pulsating flesh dome, vein lattice walls, glowing core membrane)

Same sizes, scroll factors, and layer roles as assets/level1/track/:
  - sky  (0.10, LOOP)  : 1920x1080 opaque seamless horizontal loop tile
  - far  (0.25, STRIP) : 960x1080  (s06_womb_arena: 2400x1080) RGBA transparent
  - mid  (0.50, STRIP) : 1728x1080 (s06_womb_arena: 2688x1080) RGBA transparent
  - near (0.75, STRIP) : 2496x1080 (s06_womb_arena: 2976x1080) RGBA transparent

Each STRIP layer is rendered as one continuous panorama across s04 -> s05 -> s06
and sliced with 192 art px (2 * 96 px) pixel-identical overlap between consecutive
segments. Sky tiles repeat seamlessly left-to-right with matching horizon bands.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level3/track/_build_b/build.py

Set LEVEL3_OUT to redirect output to a custom track root directory.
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

ENV_OUT = os.environ.get("LEVEL3_OUT")
TRACK_OUT_DIR = os.path.abspath(ENV_OUT) if ENV_OUT else TRACK_DIR
BUILD_OUT_DIR = os.path.join(TRACK_OUT_DIR, "_build_b") if ENV_OUT else SCRIPT_DIR

# Track & art-scale constants (matches docs/art/LEVEL_TRACK_SPEC.md & level1/track)
ART_SCALE = 1.5
SEG_WIDTH_LOGICAL = 2048
OVERLAP_LOGICAL = 64
SCREEN_WIDTH_LOGICAL = 1280
ART_HEIGHT = 1080
PX_PER_UNIT = 96.0  # 1080 art px = 11.25 world units
WORLD_HEIGHT = ART_HEIGHT / PX_PER_UNIT  # 11.25
HALF_H = WORLD_HEIGHT * 0.5  # 5.625

OVERLAP_ART = int(round(ART_SCALE * OVERLAP_LOGICAL))  # 96 px per side; 192 px shared
SKY_WIDTH_ART = int(round(ART_SCALE * SCREEN_WIDTH_LOGICAL))  # 1920 px
SKY_WIDTH_X = SKY_WIDTH_ART / PX_PER_UNIT  # 20.0 world units
GLARE_BLEED_PX = 192  # 2.0 world units per side for seamless Fog Glow

SEGMENTS = (
    ("s04_marrow_falls", "marrow_falls"),
    ("s05_clot_fields", "clot_fields"),
    ("s06_womb_arena", "womb_arena"),
)

LAYERS = ("sky", "far", "mid", "near")

LAYER_SPECS = {
    "far": {"factor": 0.25, "tiles": 2},
    "mid": {"factor": 0.50, "tiles": 3},
    "near": {"factor": 0.75, "tiles": 4},
}


def strip_geometry(factor):
    """Return (step_art, chunk_w, last_chunk_w, pano_w) for 3 segments ending in boss arena."""
    step_art = int(round(ART_SCALE * factor * SEG_WIDTH_LOGICAL))
    chunk_w = step_art + 2 * OVERLAP_ART
    last_extra = int(round(ART_SCALE * (1.0 - factor) * SCREEN_WIDTH_LOGICAL))
    last_chunk_w = chunk_w + last_extra
    pano_w = (len(SEGMENTS) - 1) * step_art + last_chunk_w
    return step_art, chunk_w, last_chunk_w, pano_w


EXPECTED_SIZES = {
    seg_id: {
        "sky": (SKY_WIDTH_ART, ART_HEIGHT),
        "far": (strip_geometry(0.25)[2 if i == len(SEGMENTS) - 1 else 1], ART_HEIGHT),
        "mid": (strip_geometry(0.50)[2 if i == len(SEGMENTS) - 1 else 1], ART_HEIGHT),
        "near": (strip_geometry(0.75)[2 if i == len(SEGMENTS) - 1 else 1], ART_HEIGHT),
    }
    for i, (seg_id, _theme) in enumerate(SEGMENTS)
}

STYLE = copy.deepcopy(neon_style.STYLE)
STYLE.update({
    "blood_palette": {
        # Deep maroon/black sky & visceral organic silhouettes
        "sky_zenith": (0.010, 0.002, 0.006, 1.0),
        "sky_upper": (0.024, 0.003, 0.010, 1.0),
        "sky_mid": (0.052, 0.006, 0.016, 1.0),
        "sky_horizon": (0.115, 0.010, 0.024, 1.0),
        "sky_glow": (0.20, 0.018, 0.040, 1.0),
        # Far / mid / near flesh & clot silhouettes
        "flesh_abyss": (0.016, 0.002, 0.007, 1.0),
        "flesh_dark": (0.032, 0.005, 0.012, 1.0),
        "flesh_mid": (0.068, 0.010, 0.022, 1.0),
        "flesh_rib": (0.110, 0.016, 0.032, 1.0),
        "clot_dark": (0.022, 0.003, 0.009, 1.0),
        "clot_pool": (0.085, 0.007, 0.018, 1.0),
        # Bone & marrow (tinted rose-ivory so it sits naturally in deep maroon)
        "bone_shadow": (0.065, 0.028, 0.034, 1.0),
        "bone_mid": (0.145, 0.072, 0.076, 1.0),
        "bone_rim": (0.42, 0.24, 0.24, 1.0),
        # Bioluminescent crimson, wet specular rose, and bile-amber accents
        "crimson_deep": (0.36, 0.018, 0.060, 1.0),
        "crimson_bright": (0.88, 0.045, 0.16, 1.0),
        "crimson_fall": (0.64, 0.028, 0.10, 1.0),
        "wet_spec": (0.94, 0.36, 0.48, 1.0),
        "bile_dim": (0.36, 0.17, 0.015, 1.0),
        "bile_bright": (0.92, 0.54, 0.045, 1.0),
        "mist_crimson": (0.34, 0.022, 0.065, 1.0),
        "mist_amber": (0.42, 0.20, 0.025, 1.0),
        "core_membrane": (0.76, 0.065, 0.19, 1.0),
    },
    "blood_render": {
        "samples": 2,
        "glare_threshold": 0.52,
        "glare_mix": -0.26,
        "glare_size": 6,
    },
    "sheet": {
        "width": 1920,
        "height": 1080,
        "margin": 24,
        "gap_x": 14,
        "gap_y": 22,
    },
})


def bpal(name):
    return STYLE["blood_palette"][name]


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
        scene.world.color = (0.0, 0.0, 0.0) if transparent else bpal("sky_zenith")[:3]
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
    """Shared visceral blood-level materials tuned for bullet-lane readability."""
    return {
        # Sky bands
        "sky_zenith": emission_material("sky_zenith", bpal("sky_zenith"), 1.0),
        "sky_upper": emission_material("sky_upper", bpal("sky_upper"), 1.0),
        "sky_mid": emission_material("sky_mid", bpal("sky_mid"), 1.0),
        "sky_horizon": emission_material("sky_horizon", bpal("sky_horizon"), 1.0),
        "sky_glow": alpha_emission_material("sky_glow", bpal("sky_glow"), 0.42, 1.05),
        # Silhouettes
        "flesh_abyss": emission_material("flesh_abyss", bpal("flesh_abyss"), 0.92),
        "flesh_dark": emission_material("flesh_dark", bpal("flesh_dark"), 0.92),
        "flesh_mid": emission_material("flesh_mid", bpal("flesh_mid"), 0.92),
        "flesh_rib": emission_material("flesh_rib", bpal("flesh_rib"), 0.96),
        "flesh_soft": alpha_emission_material("flesh_soft", bpal("flesh_mid"), 0.58, 0.90),
        "clot_dark": emission_material("clot_dark", bpal("clot_dark"), 0.92),
        "clot_pool": emission_material("clot_pool", bpal("clot_pool"), 1.02),
        # Bone pillars
        "bone_shadow": emission_material("bone_shadow", bpal("bone_shadow"), 0.95),
        "bone_mid": emission_material("bone_mid", bpal("bone_mid"), 0.95),
        "bone_rim": emission_material("bone_rim", bpal("bone_rim"), 1.10),
        # Bioluminescent crimson, falls, wet highlights, bile-amber
        "crimson_deep": emission_material("crimson_deep", bpal("crimson_deep"), 1.15),
        "crimson_bright": emission_material("crimson_bright", bpal("crimson_bright"), 1.55),
        "crimson_fall": alpha_emission_material("crimson_fall", bpal("crimson_fall"), 0.78, 1.28),
        "crimson_fall_core": alpha_emission_material("crimson_fall_core", bpal("crimson_bright"), 0.65, 1.55),
        "wet_spec": emission_material("wet_spec", bpal("wet_spec"), 1.45),
        "wet_spec_soft": alpha_emission_material("wet_spec_soft", bpal("wet_spec"), 0.55, 1.25),
        "bile_dim": emission_material("bile_dim", bpal("bile_dim"), 1.10),
        "bile_bright": emission_material("bile_bright", bpal("bile_bright"), 1.65),
        "bile_soft": alpha_emission_material("bile_soft", bpal("bile_bright"), 0.45, 1.25),
        # Mist & core membrane
        "mist_crimson": alpha_emission_material("mist_crimson", bpal("mist_crimson"), 0.28, 1.05),
        "mist_crimson_dense": alpha_emission_material("mist_crimson_dense", bpal("mist_crimson"), 0.46, 1.15),
        "mist_amber": alpha_emission_material("mist_amber", bpal("mist_amber"), 0.24, 1.10),
        "core_membrane": alpha_emission_material("core_membrane", bpal("core_membrane"), 0.36, 1.30),
        "core_membrane_inner": alpha_emission_material("core_membrane_inner", bpal("crimson_bright"), 0.48, 1.55),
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


def setup_camera_and_render(render_w, render_h, ortho_scale_x, transparent=True):
    scene = bpy.context.scene
    scene.render.engine = STYLE["render"]["engine"]
    scene.eevee.taa_render_samples = STYLE["blood_render"]["samples"]
    scene.render.resolution_x = int(render_w)
    scene.render.resolution_y = int(render_h)
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = transparent
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"

    scene.view_settings.view_transform = STYLE["shading"]["view_transform"]
    scene.view_settings.look = STYLE["shading"]["look"]
    scene.view_settings.exposure = STYLE["shading"]["exposure"]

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

    if STYLE["render"]["use_glare"]:
        scene.use_nodes = True
        nodes = scene.node_tree.nodes
        nodes.clear()
        rl = nodes.new("CompositorNodeRLayers")
        glare = nodes.new("CompositorNodeGlare")
        glare.glare_type = STYLE["render"]["glare_type"]
        glare.quality = STYLE["render"]["glare_quality"]
        glare.threshold = STYLE["blood_render"]["glare_threshold"]
        glare.size = STYLE["blood_render"]["glare_size"]
        glare.mix = STYLE["blood_render"]["glare_mix"]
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
# SKY BUILDERS (1920x1080 opaque seamless horizontal LOOP tiles)
# ---------------------------------------------------------------------------

def add_sky_gradient_bands(batcher, x0, x1):
    """Layered deep maroon-to-black sky gradient spanning full camera height."""
    bands = [
        (-HALF_H - 0.5, -2.2, "sky_horizon"),
        (-2.2, -0.4, "sky_mid"),
        (-0.4, 2.0, "sky_upper"),
        (2.0, HALF_H + 0.5, "sky_zenith"),
    ]
    for z0, z1, mat_key in bands:
        batcher.add_plate(rect(x0, x1, z0, z1), mat_key, y=1.20)
    # Soft horizon crimson glow bands
    batcher.add_plate(rect(x0, x1, -3.2, -0.9), "sky_glow", y=1.05)
    batcher.add_plate(rect(x0, x1, -2.5, -1.5), "mist_crimson", y=0.98)


def populate_sky_tile(batcher, theme, seed_base):
    """Build periodic sky geometry across [-W, 0, +W] so edges wrap seamlessly."""
    w = SKY_WIDTH_X  # 20.0 world units
    add_sky_gradient_bands(batcher, -w * 1.25, w * 2.25)

    for copy_off in (-w, 0.0, w):
        if theme == "marrow_falls":
            # Vaulted cavern veins & faint marrow-mist strata
            for i in range(6):
                x_anchor = copy_off + (i + 0.5) * (w / 6.0)
                pts = []
                for s in range(13):
                    t = s / 12.0
                    z = HALF_H + 0.2 - t * 6.8
                    x = x_anchor + math.sin(t * math.pi * 2.0 + i) * 0.55
                    pts.append((x, z))
                batcher.add_wire([pts], "crimson_deep", radius=0.022, y=0.72)
            # Soft horizontal mist ribbons
            for i in range(5):
                cx = copy_off + det_range(seed_base + 1, i, 1.5, w - 1.5)
                cz = det_range(seed_base + 2, i, -3.6, -1.2)
                rx = det_range(seed_base + 3, i, 2.4, 4.2)
                rz = det_range(seed_base + 4, i, 0.28, 0.55)
                batcher.add_plate(ellipse_poly(cx, cz, rx, rz, 20), "mist_crimson", y=0.82)
            # Faint bioluminescent amber spore motes
            for i in range(18):
                cx = copy_off + det_range(seed_base + 10, i, 0.4, w - 0.4)
                cz = det_range(seed_base + 11, i, -2.8, 4.4)
                r = det_range(seed_base + 12, i, 0.04, 0.09)
                mat = "bile_soft" if (i % 3 == 0) else "wet_spec_soft"
                batcher.add_plate(ellipse_poly(cx, cz, r, r, 10), mat, y=0.55)

        elif theme == "clot_fields":
            # Heavy coagulated cloud strata & low pulsing amber haze
            for i in range(7):
                cx = copy_off + (i + 0.35) * (w / 7.0)
                cz = det_range(seed_base + 20, i, -0.8, 3.6)
                rx = det_range(seed_base + 21, i, 2.6, 4.8)
                rz = det_range(seed_base + 22, i, 0.32, 0.72)
                batcher.add_plate(ellipse_poly(cx, cz, rx, rz, 22), "flesh_soft", y=0.86)
            for i in range(6):
                cx = copy_off + det_range(seed_base + 24, i, 1.0, w - 1.0)
                cz = det_range(seed_base + 25, i, -3.8, -1.6)
                rx = det_range(seed_base + 26, i, 2.2, 4.4)
                rz = det_range(seed_base + 27, i, 0.24, 0.48)
                mat = "mist_amber" if (i % 2 == 0) else "mist_crimson"
                batcher.add_plate(ellipse_poly(cx, cz, rx, rz, 20), mat, y=0.78)
            # Subtle meandering sky arteries
            for row in range(2):
                pts = []
                z_base = 1.6 + row * 1.9
                for s in range(25):
                    t = s / 24.0
                    x = copy_off + t * w
                    z = z_base + math.sin(t * math.tau * 2.0 + row * 1.4) * 0.45
                    pts.append((x, z))
                batcher.add_wire([pts], "crimson_deep", radius=0.020, y=0.68)
            for i in range(22):
                cx = copy_off + det_range(seed_base + 30, i, 0.4, w - 0.4)
                cz = det_range(seed_base + 31, i, -3.2, 4.2)
                r = det_range(seed_base + 32, i, 0.035, 0.085)
                mat = "bile_soft" if (i % 2 == 0) else "mist_crimson_dense"
                batcher.add_plate(ellipse_poly(cx, cz, r, r, 10), mat, y=0.52)

        elif theme == "womb_arena":
            # Organic pulsing dome sky with radial vascular ribs & warm crimson aura
            for i in range(8):
                x0 = copy_off + i * (w / 8.0)
                arch = arc_points(x0 + w / 16.0, -5.0, w / 12.0, 9.6, 0.25, math.pi - 0.25, 18)
                batcher.add_wire([arch], "crimson_deep", radius=0.028, y=0.76)
            # Deep rhythmic arterial rings
            for i in range(4):
                cx = copy_off + (i + 0.5) * (w / 4.0)
                cz = -0.4 + math.sin(i * 1.7) * 0.6
                batcher.add_plate(ellipse_poly(cx, cz, 3.4, 2.2, 24), "mist_crimson", y=0.84)
                batcher.add_plate(ellipse_poly(cx, cz, 1.6, 1.1, 20), "sky_glow", y=0.78)
            # Soft glowing capillary filaments
            for row in range(3):
                pts = []
                z_base = -2.2 + row * 2.2
                for s in range(25):
                    t = s / 24.0
                    x = copy_off + t * w
                    z = z_base + math.sin(t * math.tau * 3.0 + row) * 0.35
                    pts.append((x, z))
                mat = "crimson_deep" if row != 1 else "bile_dim"
                batcher.add_wire([pts], mat, radius=0.018, y=0.64)


def render_sky_layers():
    sky_arrays = {}
    render_w = SKY_WIDTH_ART + 2 * GLARE_BLEED_PX  # 2304 px
    ortho_x = render_w / PX_PER_UNIT  # 24.0 units
    with tempfile.TemporaryDirectory(prefix="l3b-sky-") as tmpdir:
        tile_path = os.path.join(tmpdir, "sky_tile.png")
        for idx, (seg_id, theme) in enumerate(SEGMENTS):
            reset_scene(transparent=False)
            mats = make_materials()
            batcher = MeshBatcher(mats)
            populate_sky_tile(batcher, theme, seed_base=400 + idx * 100)
            batcher.flush()

            cam = setup_camera_and_render(render_w, ART_HEIGHT, ortho_x, transparent=False)
            cam.location.x = SKY_WIDTH_X * 0.5
            bpy.context.scene.render.filepath = tile_path
            print(f"[art_l3b] rendering {seg_id}/sky.png", flush=True)
            bpy.ops.render.render(write_still=True)

            full_f = load_image_array(tile_path)
            core_f = full_f[:, GLARE_BLEED_PX:GLARE_BLEED_PX + SKY_WIDTH_ART, :].copy()
            core_f[..., 3] = 1.0  # Guarantee fully opaque sky
            out_path = os.path.join(TRACK_OUT_DIR, seg_id, "sky.png")
            save_image_array(out_path, core_f)
            sky_arrays[seg_id] = np.clip(np.round(core_f * 255.0), 0, 255).astype(np.uint8)
    return sky_arrays


# ---------------------------------------------------------------------------
# ORGANIC GEOMETRY HELPERS FOR FAR / MID / NEAR PANORAMAS
# ---------------------------------------------------------------------------

def add_bone_pillar(batcher, cx, base_z, top_z, width, y_base, detail_level="mid", seed=1):
    """Fluted marrow-bone pillar with widened epiphyses, marrow hollows, and wet highlights."""
    hw = width * 0.5
    waist = hw * 0.72
    mid_z = (base_z + top_z) * 0.5
    # Main silhouette polygon
    outline = [
        (cx - hw * 1.18, base_z),
        (cx + hw * 1.18, base_z),
        (cx + hw * 0.92, base_z + (top_z - base_z) * 0.16),
        (cx + waist, mid_z),
        (cx + hw * 0.95, top_z - (top_z - base_z) * 0.15),
        (cx + hw * 1.25, top_z),
        (cx - hw * 1.25, top_z),
        (cx - hw * 0.95, top_z - (top_z - base_z) * 0.15),
        (cx - waist, mid_z),
        (cx - hw * 0.92, base_z + (top_z - base_z) * 0.16),
    ]
    mat_body = "bone_shadow" if detail_level == "far" else "bone_mid"
    batcher.add_plate(outline, mat_body, y=y_base)

    # Dark marrow cavity / fluting
    inner = [
        (cx - waist * 0.46, base_z + 0.4),
        (cx + waist * 0.46, base_z + 0.4),
        (cx + waist * 0.34, mid_z),
        (cx + waist * 0.46, top_z - 0.5),
        (cx - waist * 0.46, top_z - 0.5),
        (cx - waist * 0.34, mid_z),
    ]
    batcher.add_plate(inner, "flesh_dark", y=y_base - 0.04)

    # Left/right rim highlights (bone ivory + wet specular)
    left_edge = [(cx - hw * 0.95, base_z + 0.5), (cx - waist, mid_z), (cx - hw * 0.95, top_z - 0.4)]
    right_edge = [(cx + hw * 0.95, base_z + 0.5), (cx + waist, mid_z), (cx + hw * 0.95, top_z - 0.4)]
    rim_r = 0.024 if detail_level == "far" else 0.036
    batcher.add_wire([left_edge], "bone_rim", radius=rim_r, y=y_base - 0.08)
    batcher.add_wire([right_edge], "wet_spec" if detail_level != "far" else "crimson_deep", radius=rim_r * 0.85, y=y_base - 0.09)

    # Marrow glowing bile-amber pores along shaft
    if detail_level != "far":
        for k in range(3):
            pz = base_z + (top_z - base_z) * (0.24 + 0.25 * k)
            px = cx + det_range(seed, k, -waist * 0.25, waist * 0.25)
            batcher.add_plate(ellipse_poly(px, pz, width * 0.11, width * 0.18, 12), "bile_dim", y=y_base - 0.10)
            batcher.add_plate(ellipse_poly(px, pz, width * 0.05, width * 0.09, 10), "bile_bright", y=y_base - 0.12)


def add_blood_fall(batcher, cx, top_z, pool_z, width, y_base, seed=1):
    """Multi-strand cascading crimson blood fall with wet specular streaks and pool mist."""
    hw = width * 0.5
    # Main translucent crimson cascade
    fall_poly = rect(cx - hw, cx + hw, pool_z, top_z)
    batcher.add_plate(fall_poly, "crimson_fall", y=y_base)
    # Brighter central arterial stream
    core_poly = rect(cx - hw * 0.45, cx + hw * 0.45, pool_z, top_z)
    batcher.add_plate(core_poly, "crimson_fall_core", y=y_base - 0.04)
    # Wet glistening streak lines
    for s in range(3):
        sx = cx + (s - 1) * hw * 0.48
        pts = []
        for k in range(10):
            t = k / 9.0
            z = pool_z + t * (top_z - pool_z)
            wob = math.sin(t * math.tau * 1.5 + seed + s) * (hw * 0.12)
            pts.append((sx + wob, z))
        mat = "wet_spec" if s == 1 else "crimson_bright"
        batcher.add_wire([pts], mat, radius=0.022 if s == 1 else 0.028, y=y_base - 0.08)
    # Churning mist puffs at the base of the fall
    batcher.add_plate(ellipse_poly(cx, pool_z + 0.20, width * 1.65, 0.52, 20), "mist_crimson_dense", y=y_base - 0.10)
    batcher.add_plate(ellipse_poly(cx - width * 0.6, pool_z + 0.12, width * 1.1, 0.36, 16), "mist_crimson", y=y_base - 0.12)
    batcher.add_plate(ellipse_poly(cx + width * 0.6, pool_z + 0.15, width * 1.1, 0.38, 16), "mist_crimson", y=y_base - 0.12)
    # Splash rim highlight
    splash = arc_points(cx, pool_z + 0.08, width * 0.95, 0.24, 0.15, math.pi - 0.15, 14)
    batcher.add_wire([splash], "wet_spec", radius=0.024, y=y_base - 0.14)


def add_clot_mound(batcher, cx, base_z, rx, rz, y_base, detail_level="mid", seed=1):
    """Coagulated dark blood mound with glistening specular crown and pulsing bile blisters."""
    dome = arc_points(cx, base_z, rx, rz, 0.0, math.pi, 20)
    outline = [(cx + rx, base_z - 0.4), (cx - rx, base_z - 0.4)] + list(reversed(dome))
    mat_body = "flesh_dark" if detail_level == "far" else "clot_dark"
    batcher.add_plate(outline, mat_body, y=y_base)

    # Wet crimson ridge along the crown
    crown = arc_points(cx, base_z, rx * 0.92, rz * 0.96, 0.35, math.pi - 0.35, 14)
    batcher.add_wire([crown], "crimson_deep" if detail_level == "far" else "crimson_bright", radius=0.026, y=y_base - 0.06)
    spec_arc = arc_points(cx - rx * 0.12, base_z + rz * 0.04, rx * 0.48, rz * 0.88, 0.8, 2.1, 10)
    batcher.add_wire([spec_arc], "wet_spec", radius=0.018, y=y_base - 0.08)

    # Bubbling bile-amber pustules
    if detail_level != "far":
        for k in range(3):
            bx = cx + det_range(seed + 5, k, -rx * 0.62, rx * 0.62)
            bz = base_z + rz * det_range(seed + 6, k, 0.25, 0.78)
            br = det_range(seed + 7, k, 0.09, 0.20)
            batcher.add_plate(ellipse_poly(bx, bz, br, br * 0.85, 12), "bile_dim", y=y_base - 0.09)
            batcher.add_plate(ellipse_poly(bx - br * 0.2, bz + br * 0.2, br * 0.45, br * 0.38, 10), "bile_bright", y=y_base - 0.11)


def add_organic_spire(batcher, cx, base_z, height, base_w, lean, y_base, detail_level="mid", seed=1):
    """Twisted sinew/bone organic spire jutting up from the clot plain."""
    pts_left = []
    pts_right = []
    spine = []
    steps = 10
    for i in range(steps):
        t = i / (steps - 1)
        z = base_z + t * height
        sway = math.sin(t * math.pi * 1.6 + seed) * (base_w * 0.35) + lean * (t ** 1.4)
        half = base_w * 0.5 * ((1.0 - t) ** 0.78 + 0.08)
        spine.append((cx + sway, z))
        pts_left.append((cx + sway - half, z))
        pts_right.append((cx + sway + half, z))
    poly = pts_left + list(reversed(pts_right))
    batcher.add_plate(poly, "flesh_dark" if detail_level == "far" else "flesh_mid", y=y_base)
    batcher.add_wire([spine], "crimson_bright" if detail_level != "far" else "crimson_deep", radius=0.024, y=y_base - 0.06)
    # Bioluminescent tip node
    tip_x, tip_z = spine[-1]
    node_r = 0.10 if detail_level == "far" else 0.14
    batcher.add_plate(ellipse_poly(tip_x, tip_z, node_r, node_r * 1.2, 12), "bile_bright", y=y_base - 0.08)
    batcher.add_wire([pts_right[2:-1]], "wet_spec", radius=0.016, y=y_base - 0.09)


def add_bubble_cluster(batcher, cx, pool_z, count, y_base, seed=1):
    """Rising translucent blood/bile bubbles above a clotted blood pool."""
    for i in range(count):
        bx = cx + det_range(seed + 1, i, -0.85, 0.85)
        bz = pool_z + det_range(seed + 2, i, 0.08, 1.35)
        r = det_range(seed + 3, i, 0.07, 0.22)
        ring = arc_points(bx, bz, r, r, 0.0, math.tau, 16)
        mat_fill = "mist_crimson_dense" if (i % 3 != 0) else "bile_soft"
        mat_rim = "wet_spec" if (i % 3 != 0) else "bile_bright"
        batcher.add_plate(ellipse_poly(bx, bz, r, r, 14), mat_fill, y=y_base)
        batcher.add_wire([ring], mat_rim, radius=0.014, y=y_base - 0.04)


def add_ground_ribbon(batcher, x0, x1, base_fn, y_base, mat_fill, mat_rim, rim_r=0.030, steps=48):
    """Continuous undulating organic terrain floor silhouette across a panorama range."""
    top_pts = []
    for i in range(steps + 1):
        t = i / steps
        x = x0 + t * (x1 - x0)
        z = base_fn(x)
        top_pts.append((x, z))
    poly = [(x0, -HALF_H - 0.4), (x1, -HALF_H - 0.4)] + list(reversed(top_pts))
    batcher.add_plate(poly, mat_fill, y=y_base)
    batcher.add_wire([top_pts], mat_rim, radius=rim_r, y=y_base - 0.06)


# ---------------------------------------------------------------------------
# LAYER-SPECIFIC PANORAMA BUILDERS (s04 -> s05 -> s06 continuous)
# ---------------------------------------------------------------------------

def build_far_panorama(batcher, pano_w_x, seg_step_x):
    """Far layer (factor 0.25): distant bone cathedral, clot horizon, vast flesh dome + core."""
    s04_end = seg_step_x
    s05_end = 2.0 * seg_step_x
    x_min = -1.5
    x_max = pano_w_x + 1.5

    # Continuous distant horizon floor so s04 -> s05 -> s06 line up seamlessly
    def far_floor_z(x):
        base = -3.45 + 0.22 * math.sin(x * 0.35) + 0.12 * math.cos(x * 0.82)
        # Gentle dip into blood basin in s04, flat plain in s05, slight rise into dome base in s06
        if x > s05_end:
            t = min(1.0, (x - s05_end) / 6.0)
            base += 0.35 * t
        return base

    add_ground_ribbon(batcher, x_min, x_max, far_floor_z, y_base=0.55,
                      mat_fill="flesh_dark", mat_rim="crimson_deep", rim_r=0.028, steps=80)

    # --- s04_marrow_falls (far): towering distant bone pillars & slender blood falls ---
    pillar_xs = [0.6, 2.3, 4.1, 5.9, 7.6, 8.9]
    for i, px in enumerate(pillar_xs):
        top_z = det_range(101, i, 2.6, 4.2) if i < 5 else 2.2  # taper down toward s05
        w = det_range(102, i, 0.75, 1.15)
        add_bone_pillar(batcher, px, far_floor_z(px) - 0.2, top_z, w, y_base=0.46, detail_level="far", seed=10 + i)
        if i < len(pillar_xs) - 1:
            mid_x = 0.5 * (px + pillar_xs[i + 1])
            # Rib arch connecting pillars
            arch = arc_points(mid_x, top_z - 0.8, (pillar_xs[i + 1] - px) * 0.52, 0.95, 0.15, math.pi - 0.15, 14)
            batcher.add_wire([arch], "bone_rim", radius=0.026, y=0.42)
            # Slender distant blood fall between pillars
            add_blood_fall(batcher, mid_x, top_z - 0.2, far_floor_z(mid_x), 0.36, y_base=0.50, seed=20 + i)

    # --- s05_clot_fields (far): wide plain of clotted mounds & distant organic spires ---
    for i in range(6):
        mx = s04_end + 0.8 + i * (seg_step_x / 5.5)
        rx = det_range(201, i, 1.1, 1.8)
        rz = det_range(202, i, 0.55, 1.10)
        add_clot_mound(batcher, mx, far_floor_z(mx) - 0.1, rx, rz, y_base=0.45, detail_level="far", seed=40 + i)
    for i in range(5):
        sx = s04_end + 1.2 + i * (seg_step_x / 4.8)
        h = det_range(205, i, 2.2, 3.8)
        lean = det_range(206, i, -0.45, 0.45)
        add_organic_spire(batcher, sx, far_floor_z(sx) - 0.15, h, 0.52, lean, y_base=0.48, detail_level="far", seed=60 + i)
    # Distant blood mist over clot plain
    for i in range(4):
        mx = s04_end + 1.5 + i * 2.0
        batcher.add_plate(ellipse_poly(mx, far_floor_z(mx) + 0.35, 2.0, 0.42, 18), "mist_crimson", y=0.40)

    # --- s06_womb_arena (far): vast pulsating flesh dome & glowing core membrane ---
    # Centered on the parked boss camera inside the widened 2400px far chunk
    arena_cx = s05_end + (pano_w_x - s05_end) * 0.56
    arena_cz = -0.35
    dome_rx = 9.4
    dome_rz = 5.4

    # Outer muscular dome shell (upper vaulted arch leaving top edge transparent)
    outer_arch = arc_points(arena_cx, arena_cz - 1.2, dome_rx, dome_rz, 0.08, math.pi - 0.08, 36)
    inner_arch = arc_points(arena_cx, arena_cz - 1.2, dome_rx * 0.86, dome_rz * 0.86, 0.10, math.pi - 0.10, 36)
    dome_ring = outer_arch + list(reversed(inner_arch))
    batcher.add_plate(dome_ring, "flesh_dark", y=0.44)
    batcher.add_wire([outer_arch], "crimson_deep", radius=0.045, y=0.38)
    batcher.add_wire([inner_arch], "wet_spec", radius=0.026, y=0.36)

    # Pulsating radial flesh ribs inside the dome
    for i in range(9):
        ang = 0.25 + (math.pi - 0.50) * (i / 8.0)
        p0 = (arena_cx + math.cos(ang) * 2.4, arena_cz + math.sin(ang) * 1.5)
        p1 = (arena_cx + math.cos(ang) * dome_rx * 0.88, arena_cz - 1.2 + math.sin(ang) * dome_rz * 0.88)
        batcher.add_wire([[p0, p1]], "crimson_deep", radius=0.032, y=0.40)

    # Glowing core membrane at heart of the womb arena (subdued translucent layers for bullet readability)
    batcher.add_plate(ellipse_poly(arena_cx, arena_cz, 3.6, 2.5, 32), "core_membrane", y=0.42)
    batcher.add_plate(ellipse_poly(arena_cx, arena_cz, 2.2, 1.55, 28), "core_membrane_inner", y=0.38)
    batcher.add_plate(ellipse_poly(arena_cx, arena_cz, 1.15, 0.82, 24), "bile_soft", y=0.35)
    # Concentric pulsing membrane rings & wet highlights
    for r_scale, mat_key, rad in (
        (1.00, "crimson_bright", 0.030),
        (0.72, "wet_spec", 0.022),
        (0.45, "bile_bright", 0.020),
    ):
        ring = arc_points(arena_cx, arena_cz, 3.4 * r_scale, 2.35 * r_scale, 0.0, math.tau, 32)
        batcher.add_wire([ring], mat_key, radius=rad, y=0.32)


def build_mid_panorama(batcher, pano_w_x, seg_step_x):
    """Mid layer (factor 0.50): massive bone pillars + blood falls, bubbling clot pools, vein lattice walls."""
    s04_end = seg_step_x
    s05_end = 2.0 * seg_step_x
    x_min = -1.5
    x_max = pano_w_x + 1.5

    def mid_floor_z(x):
        return -4.15 + 0.25 * math.sin(x * 0.28) + 0.14 * math.cos(x * 0.65)

    # Continuous dark blood basin / clot plain floor
    add_ground_ribbon(batcher, x_min, x_max, mid_floor_z, y_base=0.36,
                      mat_fill="clot_pool", mat_rim="crimson_bright", rim_r=0.026, steps=110)

    # --- s04_marrow_falls (mid): towering bone pillars with cascading blood falls & mist ---
    pillar_xs = [1.4, 4.6, 8.0, 11.4, 14.5]
    for i, px in enumerate(pillar_xs):
        top_z = det_range(301, i, 2.8, 4.1) if i < 4 else 2.2
        w = det_range(302, i, 1.25, 1.75)
        add_bone_pillar(batcher, px, mid_floor_z(px) - 0.3, top_z, w, y_base=0.28, detail_level="mid", seed=300 + i)
        if i < len(pillar_xs) - 1:
            fx = 0.5 * (px + pillar_xs[i + 1])
            fw = det_range(305, i, 0.65, 1.05)
            # Upper bone aqueduct lintel feeding the fall
            lintel = rect(px + w * 0.4, pillar_xs[i + 1] - w * 0.4, top_z - 0.95, top_z - 0.45)
            batcher.add_plate(lintel, "bone_shadow", y=0.30)
            add_blood_fall(batcher, fx, top_z - 0.65, mid_floor_z(fx) + 0.05, fw, y_base=0.24, seed=320 + i)

    # Rolling mist banks across s04 base
    for i in range(8):
        mx = 0.8 + i * 2.1
        batcher.add_plate(ellipse_poly(mx, mid_floor_z(mx) + 0.32, 2.2, 0.55, 20), "mist_crimson", y=0.14)

    # --- s05_clot_fields (mid): clotted blood pools, coagulated mounds, bubbles, organic spires ---
    for i in range(9):
        mx = s04_end + 1.0 + i * (seg_step_x / 8.8)
        rx = det_range(401, i, 1.25, 2.15)
        rz = det_range(402, i, 0.65, 1.35)
        add_clot_mound(batcher, mx, mid_floor_z(mx) - 0.15, rx, rz, y_base=0.26, detail_level="mid", seed=410 + i)
        if i % 2 == 0:
            add_bubble_cluster(batcher, mx + 0.8, mid_floor_z(mx) + 0.15, 5, y_base=0.18, seed=430 + i)
    for i in range(6):
        sx = s04_end + 2.0 + i * (seg_step_x / 6.2)
        h = det_range(406, i, 2.4, 4.3)
        lean = det_range(407, i, -0.65, 0.65)
        add_organic_spire(batcher, sx, mid_floor_z(sx) - 0.2, h, 0.72, lean, y_base=0.30, detail_level="mid", seed=450 + i)
    # Wet specular blood-pool reflection streaks
    for i in range(10):
        px = s04_end + 0.8 + i * 1.55
        pz = mid_floor_z(px) - 0.38
        batcher.add_wire([[(px - 0.55, pz), (px + 0.55, pz)]], "wet_spec" if i % 2 == 0 else "bile_dim", radius=0.020, y=0.20)

    # --- s06_womb_arena (mid): crisscrossing vein-lattice walls & arterial conduits ---
    arena_cx = s05_end + (pano_w_x - s05_end) * 0.55
    wall_span = 11.2
    # Left and right curved fleshy buttress walls framing the arena
    for side in (-1.0, 1.0):
        wx = arena_cx + side * wall_span * 0.78
        pts = []
        for k in range(14):
            t = k / 13.0
            z = -4.6 + t * 8.6
            curve_in = math.sin(t * math.pi) * 1.9 * (-side)
            pts.append((wx + curve_in, z))
        # Thick fleshy wall backing
        outer_x = wx + side * 2.8
        wall_poly = pts + [(outer_x, 4.0), (outer_x, -4.6)]
        batcher.add_plate(wall_poly, "flesh_dark", y=0.30)
        batcher.add_wire([pts], "crimson_bright", radius=0.044, y=0.22)
        batcher.add_wire([[(p[0] - side * 0.14, p[1]) for p in pts]], "wet_spec", radius=0.022, y=0.20)

        # Crisscrossing vein lattice struts along each wall
        for j in range(6):
            z0 = -3.8 + j * 1.35
            z1 = z0 + 1.55
            x_in = wx - side * (1.2 + math.sin(j * 0.9) * 0.5)
            x_out = wx + side * 1.6
            batcher.add_wire([[(x_in, z0), (x_out, z1)]], "crimson_deep", radius=0.030, y=0.24)
            batcher.add_wire([[(x_in, z1), (x_out, z0)]], "crimson_deep", radius=0.026, y=0.24)
            # Pulsing bile-amber ganglion nodes at lattice intersections
            nx = 0.5 * (x_in + x_out)
            nz = 0.5 * (z0 + z1)
            batcher.add_plate(ellipse_poly(nx, nz, 0.22, 0.18, 12), "bile_dim", y=0.21)
            batcher.add_plate(ellipse_poly(nx, nz, 0.10, 0.08, 10), "bile_bright", y=0.19)

    # Overhead & lower arterial conduits feeding into the arena center
    for sign in (-1.0, 1.0):
        z_arch = sign * 3.8
        conduit = arc_points(arena_cx, z_arch - sign * 2.6, 9.6, 3.0,
                             0.22 if sign > 0 else math.pi + 0.22,
                             math.pi - 0.22 if sign > 0 else math.tau - 0.22, 26)
        batcher.add_wire([conduit], "flesh_rib", radius=0.14, y=0.26)
        batcher.add_wire([conduit], "crimson_bright", radius=0.036, y=0.21)


def build_near_panorama(batcher, pano_w_x, seg_step_x):
    """Near layer (factor 0.75): dark foreground silhouettes, wet highlights, open bullet lane."""
    s04_end = seg_step_x
    s05_end = 2.0 * seg_step_x
    x_min = -1.5
    x_max = pano_w_x + 1.5

    # Low foreground organic ridge along bottom edge (y_art > 900 -> z < -3.75)
    def near_floor_z(x):
        return -4.72 + 0.24 * math.sin(x * 0.24) + 0.14 * math.cos(x * 0.58)

    add_ground_ribbon(batcher, x_min, x_max, near_floor_z, y_base=0.18,
                      mat_fill="flesh_abyss", mat_rim="crimson_bright", rim_r=0.034, steps=150)

    # --- s04_marrow_falls (near): foreground bone spurs, dripping stalactites, splash crests ---
    for i in range(10):
        px = 1.2 + i * (seg_step_x / 9.8)
        # Bottom foreground bone rib buttress (stays below bullet lane z < -3.3)
        h = det_range(501, i, 0.85, 1.45)
        w = det_range(502, i, 0.65, 1.05)
        base = near_floor_z(px) - 0.2
        spur = [
            (px - w * 0.55, base),
            (px + w * 0.55, base),
            (px + w * 0.22, base + h),
            (px - w * 0.18, base + h * 0.92),
        ]
        batcher.add_plate(spur, "flesh_abyss", y=0.14)
        batcher.add_wire([[(px - w * 0.50, base + 0.2), (px - w * 0.18, base + h * 0.92)]], "bone_rim", radius=0.026, y=0.10)
        batcher.add_wire([[(px + w * 0.50, base + 0.2), (px + w * 0.22, base + h)]], "wet_spec", radius=0.022, y=0.09)

        # Occasional hanging bone stalactites along the top margin (z > 3.85, keeping row 0 clear)
        if i % 2 == 0:
            top_base = 5.32
            sh = det_range(505, i, 0.75, 1.35)
            stal = [
                (px - 0.42, top_base),
                (px + 0.42, top_base),
                (px + 0.08, top_base - sh),
                (px - 0.08, top_base - sh),
            ]
            batcher.add_plate(stal, "flesh_abyss", y=0.14)
            batcher.add_wire([[(px, top_base - 0.1), (px, top_base - sh)]], "crimson_bright", radius=0.022, y=0.10)
            # Dripping blood droplet below stalactite
            batcher.add_plate(ellipse_poly(px, top_base - sh - 0.28, 0.055, 0.10, 10), "wet_spec", y=0.08)

    # Slung glistening arterial cables near bottom of s04
    for i in range(6):
        x0 = 0.8 + i * 3.8
        x1 = x0 + 3.8
        cable = []
        for k in range(13):
            t = k / 12.0
            cx = x0 + t * (x1 - x0)
            cz = -4.25 - math.sin(t * math.pi) * 0.42
            cable.append((cx, cz))
        batcher.add_wire([cable], "crimson_deep", radius=0.036, y=0.12)
        batcher.add_wire([[(p[0], p[1] + 0.04) for p in cable]], "wet_spec", radius=0.016, y=0.09)

    # --- s05_clot_fields (near): dark clot ridges, bile-amber blisters, foreground tendrils ---
    for i in range(12):
        mx = s04_end + 1.0 + i * (seg_step_x / 11.8)
        rx = det_range(601, i, 0.95, 1.65)
        rz = det_range(602, i, 0.48, 0.95)
        add_clot_mound(batcher, mx, near_floor_z(mx) - 0.15, rx, rz, y_base=0.14, detail_level="near", seed=610 + i)
        if i % 3 == 0:
            add_bubble_cluster(batcher, mx + 0.6, near_floor_z(mx) + 0.25, 4, y_base=0.10, seed=640 + i)
    # Low foreground organic sinew arches along bottom
    for i in range(5):
        ax = s04_end + 2.2 + i * 4.4
        arch = arc_points(ax, -4.9, 1.65, 1.15, 0.15, math.pi - 0.15, 16)
        batcher.add_wire([arch], "flesh_dark", radius=0.09, y=0.13)
        batcher.add_wire([arch], "bile_bright" if i % 2 == 0 else "crimson_bright", radius=0.024, y=0.09)

    # --- s06_womb_arena (near): symmetrical muscular frame & corner rib-arches ---
    arena_cx = s05_end + (pano_w_x - s05_end) * 0.54
    for side in (-1.0, 1.0):
        # Corner muscular buttresses framing the boss arena while keeping the center open
        bx = arena_cx + side * 10.6
        # Lower buttress
        low_poly = [
            (bx - side * 2.8, -5.6),
            (bx + side * 2.4, -5.6),
            (bx + side * 2.4, -1.6),
            (bx + side * 0.6, -2.5),
            (bx - side * 0.9, -3.6),
        ]
        batcher.add_plate(low_poly, "flesh_abyss", y=0.14)
        batcher.add_wire([[(bx - side * 0.9, -3.6), (bx + side * 0.6, -2.5), (bx + side * 2.4, -1.6)]],
                         "crimson_bright", radius=0.040, y=0.10)
        batcher.add_wire([[(bx - side * 0.75, -3.55), (bx + side * 0.65, -2.48)]],
                         "wet_spec", radius=0.020, y=0.08)

        # Upper hanging muscular crown arch (stays below z = 5.45 so row 0 is transparent)
        hi_poly = [
            (bx - side * 2.6, 5.38),
            (bx + side * 2.4, 5.38),
            (bx + side * 2.4, 1.9),
            (bx + side * 0.5, 2.8),
            (bx - side * 0.9, 3.8),
        ]
        batcher.add_plate(hi_poly, "flesh_abyss", y=0.14)
        batcher.add_wire([[(bx - side * 0.9, 3.8), (bx + side * 0.5, 2.8), (bx + side * 2.4, 1.9)]],
                         "crimson_bright", radius=0.038, y=0.10)
        # Pulsing bile-amber nodes on the arena buttresses
        for nz in (-3.1, 3.3):
            nx = bx + side * 0.35
            batcher.add_plate(ellipse_poly(nx, nz, 0.24, 0.16, 12), "bile_dim", y=0.11)
            batcher.add_plate(ellipse_poly(nx, nz, 0.11, 0.08, 10), "bile_bright", y=0.09)

    # Lower symmetrical arterial cradle under the boss arena
    cradle = arc_points(arena_cx, -6.2, 8.6, 2.4, 0.30, math.pi - 0.30, 28)
    batcher.add_wire([cradle], "flesh_dark", radius=0.12, y=0.13)
    batcher.add_wire([cradle], "crimson_bright", radius=0.032, y=0.09)
    batcher.add_wire([[(p[0], p[1] + 0.05) for p in cradle[4:-4]]], "wet_spec", radius=0.016, y=0.07)


STRIP_POPULATORS = {
    "far": build_far_panorama,
    "mid": build_mid_panorama,
    "near": build_near_panorama,
}


def render_strip_layer(layer_name):
    spec = LAYER_SPECS[layer_name]
    factor = spec["factor"]
    tile_count = spec["tiles"]
    step_art, chunk_w, last_chunk_w, pano_w_art = strip_geometry(factor)
    pano_w_x = pano_w_art / PX_PER_UNIT
    seg_step_x = step_art / PX_PER_UNIT

    assert pano_w_art % tile_count == 0, f"{layer_name} pano_w {pano_w_art} not divisible by {tile_count}"
    tile_core_w = pano_w_art // tile_count
    tile_render_w = tile_core_w + 2 * GLARE_BLEED_PX
    tile_core_x = tile_core_w / PX_PER_UNIT
    tile_render_x = tile_render_w / PX_PER_UNIT

    reset_scene(transparent=True)
    mats = make_materials()
    batcher = MeshBatcher(mats)
    STRIP_POPULATORS[layer_name](batcher, pano_w_x, seg_step_x)
    batcher.flush()

    cam = setup_camera_and_render(tile_render_w, ART_HEIGHT, tile_render_x, transparent=True)
    pano_u8 = np.zeros((ART_HEIGHT, pano_w_art, 4), dtype=np.uint8)

    with tempfile.TemporaryDirectory(prefix=f"l3b-{layer_name}-") as tmpdir:
        tile_path = os.path.join(tmpdir, "tile.png")
        bpy.context.scene.render.filepath = tile_path
        for t in range(tile_count):
            cx = (t + 0.5) * tile_core_x
            cam.location.x = cx
            print(f"[art_l3b] rendering {layer_name} tile {t + 1}/{tile_count} (cx={cx:.2f})", flush=True)
            bpy.ops.render.render(write_still=True)
            tile_f = load_image_array(tile_path)
            core_f = tile_f[:, GLARE_BLEED_PX:GLARE_BLEED_PX + tile_core_w, :]
            core_u8 = np.clip(np.round(core_f * 255.0), 0, 255).astype(np.uint8)
            x0 = t * tile_core_w
            pano_u8[:, x0:x0 + tile_core_w, :] = core_u8

    # Ensure top row (row -1 in Blender bottom-up array -> row 0 in PNG top-down) is clear
    pano_u8[-1, :, 3] = 0

    chunks = {}
    for i, (seg_id, _theme) in enumerate(SEGMENTS):
        start_px = i * step_art
        width_px = last_chunk_w if i == len(SEGMENTS) - 1 else chunk_w
        chunk_u8 = pano_u8[:, start_px:start_px + width_px, :]
        chunks[seg_id] = chunk_u8
        out_path = os.path.join(TRACK_OUT_DIR, seg_id, f"{layer_name}.png")
        save_image_array(out_path, chunk_u8.astype(np.float32) / 255.0)
        print(f"[art_l3b] wrote {out_path} ({width_px}x{ART_HEIGHT})", flush=True)
    return chunks


# ---------------------------------------------------------------------------
# CONTACT SHEET (all 4 layers + composite preview for s04, s05, s06)
# ---------------------------------------------------------------------------

def build_contact_sheet(all_layers):
    sh = STYLE["sheet"]
    width, height = sh["width"], sh["height"]
    canvas = np.zeros((height, width, 4), dtype=np.float32)

    # Dark maroon-black studio backdrop
    top_col = np.array((0.030, 0.005, 0.012), dtype=np.float32)
    bot_col = np.array((0.008, 0.002, 0.005), dtype=np.float32)
    t = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    canvas[..., :3] = bot_col * (1.0 - t) + top_col * t
    canvas[..., 3] = 1.0

    # Subtle grid so transparent areas of far/mid/near read clearly
    for yy in range(0, height, 36):
        canvas[yy:yy + 1, :, :3] += np.array((0.035, 0.006, 0.012), dtype=np.float32)
    for xx in range(0, width, 48):
        canvas[:, xx:xx + 1, :3] += np.array((0.025, 0.004, 0.010), dtype=np.float32)

    margin = sh["margin"]
    gap_x = sh["gap_x"]
    gap_y = sh["gap_y"]
    cols = 5  # sky, far, mid, near, composite
    rows = len(SEGMENTS)  # 3 segments (s04 top -> s06 bottom)
    cell_w = (width - 2 * margin - (cols - 1) * gap_x) // cols
    cell_h = (height - 2 * margin - (rows - 1) * gap_y) // rows

    seg_accents = {
        "s04_marrow_falls": bpal("crimson_bright"),
        "s05_clot_fields": bpal("bile_bright"),
        "s06_womb_arena": bpal("wet_spec"),
    }

    for r_idx, (seg_id, _theme) in enumerate(SEGMENTS):
        # Row 0 at top of image (Blender array y=0 is bottom)
        ypos = height - margin - (r_idx + 1) * cell_h - r_idx * gap_y
        accent = seg_accents[seg_id]

        # Prepare composite preview (sky + far + mid + near resized to cell)
        comp_cell = np.zeros((cell_h, cell_w, 4), dtype=np.float32)
        comp_cell[..., 3] = 1.0

        for c_idx, layer_name in enumerate(LAYERS):
            xpos = margin + c_idx * (cell_w + gap_x)
            # Frame panel
            draw_rect(canvas, xpos - 3, ypos - 3, xpos + cell_w + 3, ypos + cell_h + 3, (0.020, 0.004, 0.009, 0.92))
            draw_rect(canvas, xpos - 2, ypos + cell_h + 1, xpos + cell_w + 2, ypos + cell_h + 3, accent)
            draw_rect(canvas, xpos - 2, ypos - 3, xpos + cell_w + 2, ypos - 1, accent)

            arr_f = all_layers[layer_name][seg_id].astype(np.float32) / 255.0
            thumb = resize_nearest(arr_f, cell_w, cell_h)
            composite(canvas, thumb, xpos, ypos)
            composite(comp_cell, thumb, 0, 0)

        # Column 5: stacked parallax composite preview
        xpos = margin + 4 * (cell_w + gap_x)
        draw_rect(canvas, xpos - 3, ypos - 3, xpos + cell_w + 3, ypos + cell_h + 3, (0.020, 0.004, 0.009, 0.92))
        draw_rect(canvas, xpos - 2, ypos + cell_h + 1, xpos + cell_w + 2, ypos + cell_h + 3, bpal("wet_spec"))
        draw_rect(canvas, xpos - 2, ypos - 3, xpos + cell_w + 2, ypos - 1, bpal("wet_spec"))
        composite(canvas, comp_cell, xpos, ypos)

    sheet_path = os.path.join(BUILD_OUT_DIR, "contact_sheet.png")
    save_image_array(sheet_path, canvas)
    print(f"[art_l3b] wrote {sheet_path} ({width}x{height})", flush=True)


def build_all():
    t0 = time.time()
    all_layers = {}
    all_layers["sky"] = render_sky_layers()
    for layer_name in ("far", "mid", "near"):
        all_layers[layer_name] = render_strip_layer(layer_name)
    build_contact_sheet(all_layers)
    elapsed = time.time() - t0
    print(f"[art_l3b] complete in {elapsed:.1f}s", flush=True)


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
