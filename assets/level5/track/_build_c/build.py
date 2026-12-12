"""Procedural Level 5 biomech track parallax builder, segments 5-6 (ART-L5C).

Builds full-length horizontal parallax layers for:
  - s05_hive_forge   (forge hive: furnaces, hex cells, drone cradles)
  - s06_neural_spire (tall neural spire, wiring, firing synapse nodes)

The geometry follows docs/art/LEVEL_TRACK_SPEC.md and the level 3 track sizes:
  - sky  (0.10 LOOP)  : 1920x1080 opaque seamless tile
  - far  (0.25 STRIP) : 960x1080, final segment 2400x1080
  - mid  (0.50 STRIP) : 1728x1080, final segment 2688x1080
  - near (0.75 STRIP) : 2496x1080, final segment 2976x1080

Each strip is a continuous panorama across s05 -> s06, sliced so neighbouring
chunks share the same 192 art px overlap. Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level5/track/_build_c/build.py

Set LEVEL5_OUT to redirect output to a custom track root directory.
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

ENV_OUT = os.environ.get("LEVEL5_OUT")
TRACK_OUT_DIR = os.path.abspath(ENV_OUT) if ENV_OUT else TRACK_DIR
BUILD_OUT_DIR = os.path.join(TRACK_OUT_DIR, "_build_c") if ENV_OUT else SCRIPT_DIR

# Data-driven track geometry. Units are world units; 96 art px per unit.
ART_SCALE = 1.5
SEG_WIDTH_LOGICAL = 2048
OVERLAP_LOGICAL = 64
SCREEN_WIDTH_LOGICAL = 1280
ART_HEIGHT = 1080
PX_PER_UNIT = 96.0
WORLD_HEIGHT = ART_HEIGHT / PX_PER_UNIT
HALF_H = WORLD_HEIGHT * 0.5
OVERLAP_ART = int(round(ART_SCALE * OVERLAP_LOGICAL))
SKY_WIDTH_ART = int(round(ART_SCALE * SCREEN_WIDTH_LOGICAL))
SKY_WIDTH_X = SKY_WIDTH_ART / PX_PER_UNIT
GLARE_BLEED_PX = 192

SEGMENTS = (
    ("s05_hive_forge", "hive_forge"),
    ("s06_neural_spire", "neural_spire"),
)
LAYERS = ("sky", "far", "mid", "near")
LAYER_SPECS = {
    "far": {"factor": 0.25, "tiles": 2},
    "mid": {"factor": 0.50, "tiles": 3},
    "near": {"factor": 0.75, "tiles": 4},
}


def strip_geometry(factor):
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
    "biomech_palette": {
        # Opaque sky strata: sooty green-black, oxidised copper haze, amber forge light.
        "sky_zenith": (0.006, 0.014, 0.012, 1.0),
        "sky_upper": (0.014, 0.034, 0.026, 1.0),
        "sky_mid": (0.036, 0.066, 0.042, 1.0),
        "sky_horizon": (0.110, 0.105, 0.042, 1.0),
        "sky_glow": (0.22, 0.16, 0.045, 1.0),
        # Ribbed bone and wet sinew.
        "bone_shadow": (0.055, 0.050, 0.038, 1.0),
        "bone_mid": (0.16, 0.135, 0.085, 1.0),
        "bone_rim": (0.43, 0.34, 0.19, 1.0),
        "sinew_dark": (0.045, 0.018, 0.020, 1.0),
        "sinew_mid": (0.115, 0.034, 0.032, 1.0),
        "wet_spec": (0.55, 0.25, 0.20, 1.0),
        # Chrome pistons and oxidised copper.
        "chrome_dark": (0.035, 0.060, 0.058, 1.0),
        "chrome_mid": (0.12, 0.19, 0.17, 1.0),
        "chrome_rim": (0.35, 0.52, 0.46, 1.0),
        "copper_dark": (0.075, 0.055, 0.026, 1.0),
        "copper_mid": (0.20, 0.12, 0.045, 1.0),
        "oxide": (0.035, 0.20, 0.15, 1.0),
        # Green-amber bioluminescence; deliberately restrained in the bullet lane.
        "green_dim": (0.09, 0.30, 0.16, 1.0),
        "green_glow": (0.28, 0.78, 0.32, 1.0),
        "amber_dim": (0.34, 0.18, 0.025, 1.0),
        "amber_glow": (0.92, 0.52, 0.055, 1.0),
        "ember": (1.0, 0.24, 0.035, 1.0),
        "neural_cyan": (0.18, 0.68, 0.58, 1.0),
        "steam": (0.19, 0.30, 0.25, 1.0),
    },
    "alpha_materials": {
        "steam": 0.34,
        "sky_glow": 0.72,
        "green_dim": 0.78,
    },
    "biomech_render": {
        "samples": 2,
        "glare_threshold": 0.50,
        "glare_mix": -0.28,
        "glare_size": 6,
    },
    "sheet": {
        "width": 1920,
        "height": 1080,
        "margin": 24,
        "gap_x": 16,
        "gap_y": 24,
    },
})


def bpal(name):
    return STYLE["biomech_palette"][name]


def det_hash(seed, idx):
    v = math.sin((seed + 11.0) * 12.9898 + (idx + 3.0) * 78.233) * 43758.5453
    return v - math.floor(v)


def det_range(seed, idx, lo, hi):
    return lo + (hi - lo) * det_hash(seed, idx)


def rect(x0, x1, z0, z1):
    return [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]


def closed(poly):
    return list(poly) + [poly[0]]


def ellipse_poly(cx, cz, rx, rz, count=24):
    return [(cx + math.cos(math.tau * i / count) * rx,
             cz + math.sin(math.tau * i / count) * rz) for i in range(count)]


def hex_poly(cx, cz, rx, rz):
    return [(cx + math.cos(math.tau * i / 6.0 + math.pi / 6.0) * rx,
             cz + math.sin(math.tau * i / 6.0 + math.pi / 6.0) * rz) for i in range(6)]


def arc_points(cx, cz, rx, rz, a0, a1, count=20):
    return [(cx + math.cos(a0 + (a1 - a0) * i / (count - 1)) * rx,
             cz + math.sin(a0 + (a1 - a0) * i / (count - 1)) * rz) for i in range(count)]


def tapered_column(cx, z0, z1, w0, w1):
    return [(cx - w0 * 0.5, z0), (cx + w0 * 0.5, z0),
            (cx + w1 * 0.5, z1), (cx - w1 * 0.5, z1)]


def reset_scene():
    scene = bpy.context.scene
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for datablocks in (bpy.data.meshes, bpy.data.curves, bpy.data.cameras, bpy.data.materials):
        for block in list(datablocks):
            datablocks.remove(block)
    scene.camera = None
    scene.world.color = (0.0, 0.0, 0.0)
    scene.use_nodes = False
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
    try:
        mat.surface_render_method = "BLENDED"
    except Exception:
        pass
    return mat


def make_materials(intensity=1.0):
    mats = {}
    for name, rgba in STYLE["biomech_palette"].items():
        base_strength = 1.0
        if name in ("amber_glow", "green_glow", "ember", "neural_cyan"):
            base_strength = 2.2
        elif name in ("bone_rim", "chrome_rim", "wet_spec"):
            base_strength = 1.25
        alpha = STYLE["alpha_materials"].get(name)
        if alpha is None:
            mats[name] = emission_material("biomech_" + name, rgba, base_strength * intensity)
        else:
            mats[name] = alpha_emission_material("biomech_" + name, rgba, alpha, base_strength * intensity)
    return mats


class MeshBatcher:
    """Batches flat plates and beveled wire polylines into a small object count."""

    def __init__(self, mats):
        self.mats = mats
        self.plates = {}
        self.wires = {}

    def add_plate(self, poly, mat_key, y=0.0):
        if len(poly) < 3:
            return
        key = (mat_key, round(y, 3))
        verts, faces = self.plates.setdefault(key, ([], []))
        base = len(verts)
        for x, z in poly:
            verts.append((float(x), float(y), float(z)))
        # Fan triangulation is sufficient for the convex/ribbed silhouette plates used here.
        for i in range(1, len(poly) - 1):
            faces.append((base, base + i, base + i + 1))

    def add_wire(self, polylines, mat_key, radius=0.025, y=-0.05):
        key = (mat_key, round(radius, 4), round(y, 3))
        bucket = self.wires.setdefault(key, [])
        for poly in polylines:
            if len(poly) >= 2:
                bucket.append(poly)

    def flush(self):
        for idx, ((mat_key, _yy), (verts, faces)) in enumerate(self.plates.items()):
            mesh = bpy.data.meshes.new("l5c_plate_%s_%d" % (mat_key, idx))
            mesh.from_pydata(verts, [], faces)
            mesh.materials.append(self.mats[mat_key])
            obj = bpy.data.objects.new(mesh.name, mesh)
            bpy.context.collection.objects.link(obj)
        for idx, ((mat_key, rr, yy), polylines) in enumerate(self.wires.items()):
            curve = bpy.data.curves.new("l5c_wire_%s_%d" % (mat_key, idx), "CURVE")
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
            obj = bpy.data.objects.new(curve.name, curve)
            bpy.context.collection.objects.link(obj)


def setup_camera_and_render(render_w, render_h, ortho_scale_x, transparent=True):
    scene = bpy.context.scene
    scene.render.engine = STYLE["render"]["engine"]
    scene.eevee.taa_render_samples = STYLE["biomech_render"]["samples"]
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

    cam_data = bpy.data.cameras.new("TrackOrtho")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = float(ortho_scale_x)
    cam_data.clip_start = 0.1
    cam_data.clip_end = 100.0
    cam = bpy.data.objects.new("TrackOrtho", cam_data)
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
        glare.threshold = STYLE["biomech_render"]["glare_threshold"]
        glare.size = STYLE["biomech_render"]["glare_size"]
        glare.mix = STYLE["biomech_render"]["glare_mix"]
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
    img = bpy.data.images.new(os.path.basename(path), width=arr_f.shape[1], height=arr_f.shape[0], alpha=True)
    img.pixels.foreach_set(arr_f.reshape(-1))
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


# ---------------------------------------------------------------------------
# Seamless sky tiles
# ---------------------------------------------------------------------------
def add_sky_gradient(batcher, x0, x1):
    bands = [
        (-HALF_H - 0.5, -2.1, "sky_horizon"),
        (-2.1, -0.2, "sky_mid"),
        (-0.2, 2.1, "sky_upper"),
        (2.1, HALF_H + 0.5, "sky_zenith"),
    ]
    for z0, z1, mat_key in bands:
        batcher.add_plate(rect(x0, x1, z0, z1), mat_key, y=1.20)
    batcher.add_plate(rect(x0, x1, -2.7, -0.8), "sky_glow", y=1.10)


def populate_sky_tile(batcher, theme, seed_base):
    w = SKY_WIDTH_X
    add_sky_gradient(batcher, -w * 1.2, w * 2.2)
    for copy_off in (-w, 0.0, w):
        if theme == "hive_forge":
            # Hexagonal hive lattice receding into the furnace haze.
            for row in range(4):
                z = -1.0 + row * 1.15
                for i in range(8):
                    cx = copy_off + (i + 0.5 + (row % 2) * 0.5) * (w / 8.0)
                    hx = hex_poly(cx, z, 0.48, 0.34)
                    batcher.add_wire([closed(hx)], "green_dim", 0.018, 0.72)
            # Periodic steam plumes and furnace glow banks.
            for i in range(7):
                cx = copy_off + det_range(seed_base + 1, i, 0.8, w - 0.8)
                cz = det_range(seed_base + 2, i, -3.7, -1.0)
                rx = det_range(seed_base + 3, i, 1.4, 3.2)
                rz = det_range(seed_base + 4, i, 0.26, 0.55)
                batcher.add_plate(ellipse_poly(cx, cz, rx, rz, 20), "steam", y=0.84)
                if i % 2 == 0:
                    batcher.add_plate(ellipse_poly(cx, cz - 0.22, rx * 0.62, rz * 0.42, 16), "amber_dim", y=0.80)
            # Fine copper-green motes, periodic in x.
            for i in range(24):
                cx = copy_off + det_range(seed_base + 8, i, 0.25, w - 0.25)
                cz = det_range(seed_base + 9, i, -3.6, 4.5)
                r = det_range(seed_base + 10, i, 0.025, 0.070)
                mat = "amber_dim" if i % 3 else "green_dim"
                batcher.add_plate(ellipse_poly(cx, cz, r, r, 8), mat, y=0.55)
        else:
            # A neural storm membrane: long axon waves and periodically firing nodes.
            for row in range(5):
                pts = []
                z_base = -2.6 + row * 1.55
                for s in range(32):
                    t = s / 31.0
                    x = copy_off + t * w
                    z = z_base + math.sin(t * math.tau * (1.5 + row * 0.35) + row) * 0.30
                    pts.append((x, z))
                batcher.add_wire([pts], "oxide" if row % 2 else "green_dim", 0.018, 0.70)
            for i in range(15):
                cx = copy_off + det_range(seed_base + 20, i, 0.4, w - 0.4)
                cz = det_range(seed_base + 21, i, -3.3, 4.4)
                r = det_range(seed_base + 22, i, 0.07, 0.16)
                mat = "neural_cyan" if i % 4 == 0 else "green_dim"
                batcher.add_plate(ellipse_poly(cx, cz, r * 1.8, r, 12), mat, y=0.58)
            for i in range(5):
                cx = copy_off + (i + 0.5) * (w / 5.0)
                batcher.add_plate(ellipse_poly(cx, -1.6 + 0.3 * math.sin(i), 2.5, 0.50, 22), "steam", y=0.85)


def render_sky_layers():
    out = {}
    for seg_index, (seg_id, theme) in enumerate(SEGMENTS):
        reset_scene()
        mats = make_materials(0.82)
        batcher = MeshBatcher(mats)
        populate_sky_tile(batcher, theme, 100 + seg_index * 50)
        batcher.flush()
        setup_camera_and_render(SKY_WIDTH_ART, ART_HEIGHT, SKY_WIDTH_X, transparent=False)
        with tempfile.TemporaryDirectory(prefix="l5c-sky-") as tmpdir:
            path = os.path.join(tmpdir, "sky.png")
            bpy.context.scene.render.filepath = path
            print("[art_l5c] rendering sky %s" % seg_id, flush=True)
            bpy.ops.render.render(write_still=True)
            arr = load_image_array(path)
        arr[..., 3] = 1.0
        # Force exact loop closure at the outermost columns; interior detail is periodic.
        arr[:, -1, :] = arr[:, 0, :]
        out_path = os.path.join(TRACK_OUT_DIR, seg_id, "sky.png")
        save_image_array(out_path, arr)
        out[seg_id] = np.clip(np.round(arr * 255.0), 0, 255).astype(np.uint8)
        print("[art_l5c] wrote %s (%dx%d)" % (out_path, SKY_WIDTH_ART, ART_HEIGHT), flush=True)
    return out


# ---------------------------------------------------------------------------
# Continuous strip panoramas
# ---------------------------------------------------------------------------
def transition_weight(x, boundary):
    # Smooth 4-world-unit biomech blend across the s05/s06 boundary.
    return max(0.0, min(1.0, (x - (boundary - 2.0)) / 4.0))


def add_furnace(batcher, cx, zbase, scale, seed, detail):
    w = 0.72 * scale
    h = 1.55 * scale
    body = tapered_column(cx, zbase, zbase + h, w * 1.15, w * 0.82)
    batcher.add_plate(body, "chrome_dark", 0.24)
    batcher.add_wire([closed(body)], "copper_mid", 0.025 * scale, 0.10)
    mouth = hex_poly(cx, zbase + h * 0.42, w * 0.38, h * 0.20)
    batcher.add_plate(mouth, "amber_dim", 0.08)
    batcher.add_wire([closed(mouth)], "amber_glow" if detail != "far" else "copper_mid", 0.022 * scale, -0.02)
    # Pistons flanking the furnace.
    for side in (-1, 1):
        px = cx + side * w * 0.72
        batcher.add_wire([[(px, zbase), (px, zbase + h * 0.92)]], "chrome_mid", 0.055 * scale, 0.04)
        batcher.add_wire([[(px, zbase + h * 0.18), (px + side * 0.28 * scale, zbase + h * 0.64)]], "chrome_rim", 0.018 * scale, -0.04)


def add_hex_cell(batcher, cx, cz, rx, rz, lit, detail):
    outer = hex_poly(cx, cz, rx, rz)
    inner = hex_poly(cx, cz, rx * 0.70, rz * 0.68)
    batcher.add_plate(outer, "copper_dark", 0.18)
    batcher.add_plate(inner, "amber_dim" if lit else "sinew_dark", 0.12)
    batcher.add_wire([closed(outer)], "oxide", 0.018 if detail == "far" else 0.026, 0.02)
    if lit:
        batcher.add_wire([closed(inner)], "amber_glow", 0.012 if detail == "far" else 0.020, -0.03)


def add_drone_cradle(batcher, cx, cz, scale, seed):
    # A ribbed crescent-like cradle holding a dormant triangular drone silhouette.
    left = arc_points(cx, cz, 0.72 * scale, 0.58 * scale, math.pi * 0.25, math.pi * 1.35, 14)
    right = arc_points(cx, cz, 0.72 * scale, 0.58 * scale, -math.pi * 0.35, math.pi * 0.75, 14)
    batcher.add_wire([left, right], "bone_mid", 0.045 * scale, 0.02)
    drone = [(cx - 0.28 * scale, cz - 0.08 * scale), (cx + 0.34 * scale, cz),
             (cx - 0.28 * scale, cz + 0.10 * scale), (cx - 0.12 * scale, cz)]
    batcher.add_plate(drone, "chrome_dark", -0.02)
    batcher.add_wire([closed(drone)], "green_dim", 0.014 * scale, -0.07)


def add_rib_arch(batcher, cx, zbase, width, height, mat, radius, y):
    pts = arc_points(cx, zbase, width * 0.5, height, 0.0, math.pi, 22)
    batcher.add_wire([pts], mat, radius, y)
    # Cross ribs make the arch read as fused bone rather than a simple pipe.
    for t in (0.22, 0.38, 0.54, 0.70, 0.86):
        a = math.pi * t
        px = cx + math.cos(a) * width * 0.5
        pz = zbase + math.sin(a) * height
        batcher.add_wire([[(px - width * 0.07, pz - height * 0.04), (px + width * 0.07, pz + height * 0.04)]], mat, radius * 0.55, y)


def add_neural_spire(batcher, cx, zbase, height, width, seed, detail):
    # Central tapering bone-chrome mast with sinewy side ridges.
    spine = tapered_column(cx, zbase, zbase + height, width, width * 0.25)
    batcher.add_plate(spine, "bone_shadow", 0.20)
    batcher.add_wire([closed(spine)], "bone_mid", 0.030 if detail != "near" else 0.045, 0.04)
    for side in (-1, 1):
        pts = []
        for i in range(15):
            t = i / 14.0
            x = cx + side * (width * (0.42 - 0.22 * t) + 0.10 * math.sin(t * 12.0 + seed))
            z = zbase + height * t
            pts.append((x, z))
        batcher.add_wire([pts], "sinew_mid", 0.030 if detail != "near" else 0.046, -0.02)
    # Firing synapse nodes along the mast.
    count = 5 if detail == "far" else (7 if detail == "mid" else 9)
    for i in range(count):
        t = (i + 0.8) / (count + 1.2)
        z = zbase + height * t
        x = cx + math.sin(seed + i * 1.9) * width * 0.22
        r = width * (0.14 if detail == "far" else 0.18)
        mat = "neural_cyan" if (i + seed) % 3 == 0 else "green_glow"
        batcher.add_plate(ellipse_poly(x, z, r * 1.45, r, 12), mat, -0.06)
        # Branching axon wires.
        branch_len = width * det_range(seed, i, 0.8, 1.8)
        side = -1 if i % 2 else 1
        batcher.add_wire([[(x, z), (x + side * branch_len * 0.45, z + 0.18), (x + side * branch_len, z + 0.45)]], "green_dim", 0.015 if detail == "far" else 0.025, -0.01)


def add_vents_and_pipes(batcher, x0, x1, detail, seed):
    spacing = 4.8 if detail == "far" else (3.9 if detail == "mid" else 5.8)
    idx = 0
    x = x0 - (x0 % spacing)
    while x < x1:
        z0 = -4.85 + 0.20 * math.sin(x * 0.31)
        z1 = z0 + det_range(seed + 3, idx, 0.7, 1.35)
        r = 0.055 if detail == "far" else 0.085
        batcher.add_wire([[(x, z0), (x, z1)]], "copper_mid", r, 0.04)
        batcher.add_wire([[(x - 0.35, z1), (x + 0.35, z1)]], "oxide", r * 0.72, 0.01)
        puff_z = z1 + det_range(seed + 5, idx, 0.35, 0.85)
        batcher.add_plate(ellipse_poly(x, puff_z, 0.45, 0.22, 14), "steam", 0.10)
        idx += 1
        x += spacing


def build_far_panorama(batcher, pano_w_x, seg_step_x):
    x0, x1 = -1.0, pano_w_x + 1.0
    boundary = seg_step_x
    # Continuous ribbed horizon mass ties both biomes together.
    pts = []
    steps = 96
    for i in range(steps + 1):
        x = x0 + (x1 - x0) * i / steps
        z = -4.10 + 0.35 * math.sin(x * 0.34) + 0.16 * math.sin(x * 0.91)
        pts.append((x, z))
    ground = pts + [(x1, -HALF_H - 0.5), (x0, -HALF_H - 0.5)]
    batcher.add_plate(ground, "sinew_dark", 0.30)
    batcher.add_wire([pts], "copper_mid", 0.035, 0.08)

    # Distant forge-hive wall: furnace towers and orderly hex cells.
    for idx, cx in enumerate(np.arange(0.8, boundary + 2.4, 2.65)):
        scale = det_range(401, idx, 0.72, 1.05)
        add_furnace(batcher, cx, -4.05, scale, idx, "far")
    for row in range(3):
        z = -1.95 + row * 0.66
        for idx, cx in enumerate(np.arange(0.35 + (row % 2) * 0.42, boundary + 1.5, 0.86)):
            lit = (idx + row * 2) % 4 == 0
            add_hex_cell(batcher, cx, z, 0.33, 0.25, lit, "far")
    # Distant cradles suspended over the forge lane.
    for idx, cx in enumerate(np.arange(2.0, boundary + 1.0, 3.4)):
        add_drone_cradle(batcher, cx, 1.35 + 0.20 * math.sin(idx), 0.58, idx)

    # The neural spire forest rises past the transition, with one dominant mast.
    for idx, cx in enumerate(np.arange(boundary - 0.8, x1, 2.9)):
        dist = max(0.0, cx - boundary)
        height = det_range(421, idx, 3.4, 6.2) + min(1.8, dist * 0.08)
        width = det_range(422, idx, 0.48, 0.78)
        add_neural_spire(batcher, cx, -4.15, height, width, idx, "far")
    # Horizontal cable canopy crossing the transition.
    for row in range(4):
        pts = []
        z_base = 1.75 + row * 0.72
        for i in range(72):
            x = x0 + (x1 - x0) * i / 71
            z = z_base + math.sin(x * 0.45 + row * 1.7) * 0.18
            pts.append((x, z))
        batcher.add_wire([pts], "oxide" if row % 2 else "green_dim", 0.018, 0.10)
    add_vents_and_pipes(batcher, x0, x1, "far", 430)


def build_mid_panorama(batcher, pano_w_x, seg_step_x):
    x0, x1 = -1.0, pano_w_x + 1.0
    boundary = seg_step_x
    # Floor and ceiling sinew shelves frame but do not close the gameplay lane.
    floor_pts = []
    ceil_pts = []
    steps = 110
    for i in range(steps + 1):
        x = x0 + (x1 - x0) * i / steps
        floor_pts.append((x, -3.72 + 0.28 * math.sin(x * 0.27) + 0.12 * math.sin(x * 0.83)))
        ceil_pts.append((x, 4.12 + 0.25 * math.sin(x * 0.22 + 0.8)))
    batcher.add_plate(floor_pts + [(x1, -HALF_H - 0.5), (x0, -HALF_H - 0.5)], "sinew_dark", 0.34)
    batcher.add_plate(ceil_pts + [(x1, HALF_H + 0.5), (x0, HALF_H + 0.5)], "bone_shadow", 0.34)
    batcher.add_wire([floor_pts], "amber_dim", 0.030, 0.04)
    batcher.add_wire([ceil_pts], "oxide", 0.030, 0.04)

    # Large rib arches repeat through the hive, then transform into spire ribs.
    for idx, cx in enumerate(np.arange(1.0, x1, 3.8)):
        neural = transition_weight(cx, boundary)
        width = 2.5 + 0.7 * det_hash(501, idx)
        height = 5.0 if neural < 0.5 else 5.5
        mat = "bone_mid" if neural < 0.7 else "oxide"
        add_rib_arch(batcher, cx, -3.85, width, height, mat, 0.050, 0.06)

    # Hive forge machinery: bright furnace hearts, hex-cell vats and cradles.
    for idx, cx in enumerate(np.arange(1.3, boundary + 2.0, 3.1)):
        add_furnace(batcher, cx, -3.80, det_range(510, idx, 1.15, 1.55), idx, "mid")
    for row in range(4):
        z = -1.72 + row * 0.82
        for idx, cx in enumerate(np.arange(0.6 + (row % 2) * 0.54, boundary + 1.2, 1.08)):
            add_hex_cell(batcher, cx, z, 0.43, 0.32, (idx + row) % 3 == 0, "mid")
    for idx, cx in enumerate(np.arange(2.8, boundary + 1.5, 4.2)):
        add_drone_cradle(batcher, cx, 2.20 + 0.26 * math.sin(idx * 1.8), 0.90, idx)

    # Neural spire cluster. The central mast is tall and unmistakable.
    for idx, cx in enumerate(np.arange(boundary - 1.0, x1, 3.4)):
        height = det_range(520, idx, 5.7, 8.5)
        width = det_range(521, idx, 0.72, 1.10)
        add_neural_spire(batcher, cx, -3.85, height, width, idx + 20, "mid")
    # Dense wire bundles sag between ribs.
    for row in range(6):
        pts = []
        z0 = -0.4 + row * 0.73
        for i in range(92):
            x = x0 + (x1 - x0) * i / 91
            z = z0 + math.sin(x * 0.31 + row) * 0.24 + math.sin(x * 0.83 + row * 2.0) * 0.08
            pts.append((x, z))
        batcher.add_wire([pts], "green_dim" if row % 3 == 0 else "copper_mid", 0.018 + row * 0.001, 0.00)
    add_vents_and_pipes(batcher, x0, x1, "mid", 540)


def build_near_panorama(batcher, pano_w_x, seg_step_x):
    x0, x1 = -1.0, pano_w_x + 1.0
    boundary = seg_step_x
    # Near biomech ceiling/floor silhouettes are dark and frame the open lane.
    floor_pts = []
    ceil_pts = []
    steps = 120
    for i in range(steps + 1):
        x = x0 + (x1 - x0) * i / steps
        floor_pts.append((x, -4.15 + 0.32 * math.sin(x * 0.19) + 0.13 * math.sin(x * 0.61)))
        ceil_pts.append((x, 4.32 + 0.28 * math.sin(x * 0.17 + 1.4)))
    batcher.add_plate(floor_pts + [(x1, -HALF_H - 0.5), (x0, -HALF_H - 0.5)], "sinew_dark", 0.20)
    batcher.add_plate(ceil_pts + [(x1, HALF_H + 0.5), (x0, HALF_H + 0.5)], "bone_shadow", 0.20)
    batcher.add_wire([floor_pts], "amber_dim", 0.045, -0.10)
    batcher.add_wire([ceil_pts], "oxide", 0.050, -0.10)

    # Foreground bone ribs and chrome piston columns.
    for idx, cx in enumerate(np.arange(0.8, x1, 4.6)):
        neural = transition_weight(cx, boundary)
        width = 3.8 + det_hash(601, idx) * 1.2
        add_rib_arch(batcher, cx, -4.25, width, 6.4, "bone_mid" if neural < 0.5 else "chrome_mid", 0.085, -0.12)
        if idx % 2 == 0:
            px = cx + 1.45
            batcher.add_wire([[(px, -4.35), (px + 0.25, 2.8)]], "chrome_dark", 0.115, -0.18)
            batcher.add_wire([[(px, -3.6), (px + 0.25, 1.8)]], "chrome_rim", 0.038, -0.22)
            batcher.add_plate(hex_poly(px + 0.20, 2.95, 0.36, 0.28), "copper_mid", -0.16)

    # Close hex incubator wall in the hive half, kept below/above the central lane.
    for row, z in enumerate((-2.75, -2.05, 2.05, 2.78)):
        for idx, cx in enumerate(np.arange(1.0 + (row % 2) * 0.65, boundary + 2.6, 1.30)):
            add_hex_cell(batcher, cx, z, 0.52, 0.38, (idx + row) % 3 == 1, "near")
    # Large cradle hooks descending from the ceiling.
    for idx, cx in enumerate(np.arange(2.2, boundary + 2.0, 5.0)):
        z = 3.15 + 0.20 * math.sin(idx)
        batcher.add_wire([[(cx, 4.5), (cx - 0.18, z + 0.5)]], "copper_mid", 0.045, -0.16)
        add_drone_cradle(batcher, cx, z, 1.22, idx + 40)

    # Dominant foreground neural spires with bright synapse chains.
    for idx, cx in enumerate(np.arange(boundary - 1.5, x1, 4.0)):
        height = det_range(620, idx, 7.0, 9.2)
        width = det_range(621, idx, 1.0, 1.42)
        add_neural_spire(batcher, cx, -4.30, height, width, idx + 60, "near")
    # Loose neural cables hang down into the foreground, avoiding the central lane.
    for idx, cx in enumerate(np.arange(boundary, x1, 2.25)):
        ztop = 4.25
        zbot = det_range(630, idx, 1.6, 2.8)
        pts = []
        for j in range(9):
            t = j / 8.0
            pts.append((cx + math.sin(t * math.pi * 1.4 + idx) * 0.28, ztop + (zbot - ztop) * t))
        batcher.add_wire([pts], "green_dim" if idx % 3 else "oxide", 0.035, -0.20)
        if idx % 3 == 0:
            batcher.add_plate(ellipse_poly(pts[-1][0], pts[-1][1], 0.20, 0.15, 12), "neural_cyan", -0.24)
    add_vents_and_pipes(batcher, x0, x1, "near", 650)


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
    assert pano_w_art % tile_count == 0, "%s panorama width not divisible" % layer_name
    tile_core_w = pano_w_art // tile_count
    tile_render_w = tile_core_w + 2 * GLARE_BLEED_PX
    tile_core_x = tile_core_w / PX_PER_UNIT
    tile_render_x = tile_render_w / PX_PER_UNIT

    reset_scene()
    intensity = 0.72 if layer_name == "far" else (0.86 if layer_name == "mid" else 0.95)
    mats = make_materials(intensity)
    batcher = MeshBatcher(mats)
    STRIP_POPULATORS[layer_name](batcher, pano_w_x, seg_step_x)
    batcher.flush()
    cam = setup_camera_and_render(tile_render_w, ART_HEIGHT, tile_render_x, transparent=True)
    pano_u8 = np.zeros((ART_HEIGHT, pano_w_art, 4), dtype=np.uint8)

    with tempfile.TemporaryDirectory(prefix="l5c-%s-" % layer_name) as tmpdir:
        tile_path = os.path.join(tmpdir, "tile.png")
        bpy.context.scene.render.filepath = tile_path
        for t in range(tile_count):
            cx = (t + 0.5) * tile_core_x
            cam.location.x = cx
            print("[art_l5c] rendering %s tile %d/%d (cx=%.2f)" % (layer_name, t + 1, tile_count, cx), flush=True)
            bpy.ops.render.render(write_still=True)
            tile_f = load_image_array(tile_path)
            core_f = tile_f[:, GLARE_BLEED_PX:GLARE_BLEED_PX + tile_core_w, :]
            core_u8 = np.clip(np.round(core_f * 255.0), 0, 255).astype(np.uint8)
            x_dst = t * tile_core_w
            pano_u8[:, x_dst:x_dst + tile_core_w, :] = core_u8

    # Guarantee transparent sky at the PNG's top row (row -1 in Blender bottom-up memory).
    pano_u8[-1, :, 3] = 0
    chunks = {}
    for i, (seg_id, _theme) in enumerate(SEGMENTS):
        start_px = i * step_art
        width_px = last_chunk_w if i == len(SEGMENTS) - 1 else chunk_w
        chunk_u8 = pano_u8[:, start_px:start_px + width_px, :]
        chunks[seg_id] = chunk_u8
        out_path = os.path.join(TRACK_OUT_DIR, seg_id, layer_name + ".png")
        save_image_array(out_path, chunk_u8.astype(np.float32) / 255.0)
        print("[art_l5c] wrote %s (%dx%d)" % (out_path, width_px, ART_HEIGHT), flush=True)
    return chunks


# ---------------------------------------------------------------------------
# Contact sheet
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


def build_contact_sheet(all_layers):
    sh = STYLE["sheet"]
    width, height = sh["width"], sh["height"]
    canvas = np.zeros((height, width, 4), dtype=np.float32)
    top_col = np.array((0.012, 0.035, 0.025), dtype=np.float32)
    bot_col = np.array((0.004, 0.010, 0.008), dtype=np.float32)
    t = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    canvas[..., :3] = bot_col * (1.0 - t) + top_col * t
    canvas[..., 3] = 1.0
    for yy in range(0, height, 36):
        canvas[yy:yy + 1, :, :3] += np.array((0.018, 0.030, 0.020), dtype=np.float32)
    for xx in range(0, width, 48):
        canvas[:, xx:xx + 1, :3] += np.array((0.014, 0.024, 0.018), dtype=np.float32)

    margin, gap_x, gap_y = sh["margin"], sh["gap_x"], sh["gap_y"]
    cols = 5  # sky, far, mid, near, composite
    rows = len(SEGMENTS)
    cell_w = (width - 2 * margin - (cols - 1) * gap_x) // cols
    cell_h = (height - 2 * margin - (rows - 1) * gap_y) // rows
    accents = {
        "s05_hive_forge": bpal("amber_glow"),
        "s06_neural_spire": bpal("neural_cyan"),
    }

    for r_idx, (seg_id, _theme) in enumerate(SEGMENTS):
        ypos = height - margin - (r_idx + 1) * cell_h - r_idx * gap_y
        accent = accents[seg_id]
        comp_cell = np.zeros((cell_h, cell_w, 4), dtype=np.float32)
        comp_cell[..., 3] = 1.0
        for c_idx, layer_name in enumerate(LAYERS):
            xpos = margin + c_idx * (cell_w + gap_x)
            draw_rect(canvas, xpos - 3, ypos - 3, xpos + cell_w + 3, ypos + cell_h + 3, (0.008, 0.018, 0.014, 0.94))
            draw_rect(canvas, xpos - 2, ypos + cell_h + 1, xpos + cell_w + 2, ypos + cell_h + 3, accent)
            draw_rect(canvas, xpos - 2, ypos - 3, xpos + cell_w + 2, ypos - 1, accent)
            arr_f = all_layers[layer_name][seg_id].astype(np.float32) / 255.0
            thumb = resize_nearest(arr_f, cell_w, cell_h)
            composite(canvas, thumb, xpos, ypos)
            composite(comp_cell, thumb, 0, 0)
        xpos = margin + 4 * (cell_w + gap_x)
        draw_rect(canvas, xpos - 3, ypos - 3, xpos + cell_w + 3, ypos + cell_h + 3, (0.008, 0.018, 0.014, 0.94))
        draw_rect(canvas, xpos - 2, ypos + cell_h + 1, xpos + cell_w + 2, ypos + cell_h + 3, accent)
        draw_rect(canvas, xpos - 2, ypos - 3, xpos + cell_w + 2, ypos - 1, accent)
        composite(canvas, comp_cell, xpos, ypos)

    sheet_path = os.path.join(BUILD_OUT_DIR, "contact_sheet.png")
    save_image_array(sheet_path, canvas)
    print("[art_l5c] wrote %s (%dx%d)" % (sheet_path, width, height), flush=True)


def build_all():
    t0 = time.time()
    os.makedirs(TRACK_OUT_DIR, exist_ok=True)
    os.makedirs(BUILD_OUT_DIR, exist_ok=True)
    all_layers = {"sky": render_sky_layers()}
    for layer_name in ("far", "mid", "near"):
        all_layers[layer_name] = render_strip_layer(layer_name)
    build_contact_sheet(all_layers)
    print("[art_l5c] complete in %.1fs" % (time.time() - t0), flush=True)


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
