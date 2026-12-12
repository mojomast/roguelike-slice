"""Procedural Level 5 (HIVE FORGE) track parallax builder for segments 1-2 (ART-L5A).

Renders full-length horizontal parallax layers in the same format as
assets/level3/track:
  - sky  (factor 0.10, LOOP):  1920x1080 opaque seamless tile per segment
  - far  (factor 0.25, STRIP): 960x1080 transparent RGBA, 192px overlap
  - mid  (factor 0.50, STRIP): 1728x1080 transparent RGBA, 192px overlap
  - near (factor 0.75, STRIP): 2496x1080 transparent RGBA, 192px overlap
  - contact_sheet.png:         1920x1080 overview of all layers + composites

Segments:
  s01_bone_gate      - giant ribs and vertebrae bound by wet sinew cables
  s02_sinew_corridor - taut sinew cables, pulsing muscle bundles, pistons and steam

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level5/track/_build_a/build.py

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
from mathutils import Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
TRACK_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, ".."))
SHARED_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "..", "..", "level1", "_shared"))
if SHARED_DIR not in sys.path:
    sys.path.insert(0, SHARED_DIR)
import neon_style  # noqa: E402

ENV_OUT = os.environ.get("LEVEL5_OUT")
TRACK_OUT_DIR = os.path.abspath(ENV_OUT) if ENV_OUT else TRACK_DIR
BUILD_OUT_DIR = os.path.join(TRACK_OUT_DIR, "_build_a") if ENV_OUT else SCRIPT_DIR

# ---------------------------------------------------------------------------
# Data-driven track geometry and render constants
# ---------------------------------------------------------------------------
ART_SCALE = 1.5
OVERLAP_LOGICAL = 64
OVERLAP_ART = int(round(ART_SCALE * OVERLAP_LOGICAL))  # 96 px/side; 192 px shared
ART_HEIGHT = 1080
PX_PER_UNIT = 96.0
WORLD_HEIGHT = ART_HEIGHT / PX_PER_UNIT
HALF_H = WORLD_HEIGHT * 0.5

SKY_WIDTH_ART = 1920
SKY_WIDTH_WU = SKY_WIDTH_ART / PX_PER_UNIT
SEAM_BLEND_PX = 24
TILE_BLEED_PX = 128

LANE_Y_TOP = 180
LANE_Y_BOT = 900
LANE_VAL_CAP = 0.66

SEGMENTS = (
    ("s01_bone_gate", "bone_gate"),
    ("s02_sinew_corridor", "sinew_corridor"),
)

LAYER_SPECS = {
    "far": {"factor": 0.25, "step_art": 768, "chunk_w": 960, "tiles": 1, "transition_x": 8.0},
    "mid": {"factor": 0.50, "step_art": 1536, "chunk_w": 1728, "tiles": 2, "transition_x": 16.0},
    "near": {"factor": 0.75, "step_art": 2304, "chunk_w": 2496, "tiles": 3, "transition_x": 24.0},
}

STYLE = copy.deepcopy(neon_style.STYLE)
STYLE.update({
    "hive_palette": {
        "void_green": (0.004, 0.010, 0.008, 1.0),
        "forge_dark": (0.018, 0.030, 0.024, 1.0),
        "forge_mid": (0.045, 0.070, 0.056, 1.0),
        "bone_shadow": (0.135, 0.115, 0.082, 1.0),
        "bone_mid": (0.355, 0.305, 0.215, 1.0),
        "bone_ivory": (0.690, 0.625, 0.455, 1.0),
        "bone_edge": (0.910, 0.820, 0.590, 1.0),
        "sinew_dark": (0.105, 0.018, 0.020, 1.0),
        "sinew_mid": (0.300, 0.045, 0.038, 1.0),
        "sinew_wet": (0.560, 0.095, 0.070, 1.0),
        "muscle_deep": (0.090, 0.014, 0.020, 1.0),
        "muscle_band": (0.270, 0.032, 0.034, 1.0),
        "muscle_hi": (0.520, 0.075, 0.060, 1.0),
        "chrome_dark": (0.045, 0.075, 0.074, 1.0),
        "chrome_mid": (0.170, 0.270, 0.255, 1.0),
        "chrome_hi": (0.560, 0.760, 0.690, 1.0),
        "copper_dark": (0.115, 0.048, 0.016, 1.0),
        "copper": (0.390, 0.155, 0.030, 1.0),
        "copper_hi": (0.760, 0.335, 0.055, 1.0),
        "patina": (0.035, 0.320, 0.220, 1.0),
        "green_dim": (0.070, 0.360, 0.145, 1.0),
        "green_glow": (0.230, 1.000, 0.250, 1.0),
        "amber_dim": (0.430, 0.190, 0.012, 1.0),
        "amber_glow": (1.000, 0.560, 0.030, 1.0),
        "steam": (0.310, 0.520, 0.410, 1.0),
        "cyan_glint": (0.000, 0.760, 0.920, 1.0),
    },
    "sky_biomes": {
        "s01_bone_gate": {
            "bottom": (0.050, 0.055, 0.034, 1.0),
            "horizon": (0.105, 0.105, 0.058, 1.0),
            "mid": (0.026, 0.050, 0.037, 1.0),
            "top": (0.006, 0.014, 0.012, 1.0),
        },
        "s02_sinew_corridor": {
            "bottom": (0.058, 0.050, 0.034, 1.0),
            "horizon": (0.112, 0.092, 0.052, 1.0),
            "mid": (0.030, 0.047, 0.034, 1.0),
            "top": (0.007, 0.013, 0.011, 1.0),
        },
    },
    "hive_render": {
        "samples": 2,
        "glare_threshold": 0.50,
        "glare_mix": -0.22,
        "fill_y": 0.34,
        "mid_y": 0.20,
        "sub_y": 0.08,
        "wire_y": -0.06,
        "spec_y": -0.16,
        "fg_y": -0.24,
    },
    "sheet": {
        "width": 1920,
        "height": 1080,
        "margin": 24,
        "gap_x": 24,
        "gap_y": 10,
    },
})


def hp(name):
    return STYLE["hive_palette"][name]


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


def catenary_pts(x0, z0, x1, z1, sag, count=17):
    pts = []
    for i in range(count):
        t = i / max(1, count - 1)
        x = x0 + (x1 - x0) * t
        z = z0 + (z1 - z0) * t - sag * math.sin(math.pi * t)
        pts.append((x, z))
    return pts


def tapered_streak(x0, z0, x1, z1, width0, width1):
    dx = x1 - x0
    dz = z1 - z0
    length = max(0.001, math.hypot(dx, dz))
    nx = -dz / length
    nz = dx / length
    return [
        (x0 + nx * width0, z0 + nz * width0),
        (x1 + nx * width1, z1 + nz * width1),
        (x1 - nx * width1, z1 - nz * width1),
        (x0 - nx * width0, z0 - nz * width0),
    ]


def piston_poly(cx, zc, width, height, jaw=0.16):
    z0 = zc - height * 0.5
    z1 = zc + height * 0.5
    return [
        (cx - width * 0.5, z0),
        (cx + width * 0.5, z0),
        (cx + width * 0.5, z1 - jaw),
        (cx + width * 0.32, z1),
        (cx - width * 0.32, z1),
        (cx - width * 0.5, z1 - jaw),
    ]


def steam_plume(cx, z_base, height, width, lean=0.0, count=15):
    left = []
    right = []
    for i in range(count):
        t = i / (count - 1)
        z = z_base + height * t
        sway = lean * t + 0.12 * math.sin(t * math.tau * 1.4)
        half = width * (0.18 + 0.82 * math.sin(math.pi * min(1.0, t * 1.08))) * (1.0 - 0.25 * t)
        left.append((cx + sway - half, z))
        right.append((cx + sway + half, z))
    return left + list(reversed(right))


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
    elems[0].color = stops["bottom"]
    elems[1].position = 1.0
    elems[1].color = stops["top"]
    e_hor = elems.new(0.38)
    e_hor.color = stops["horizon"]
    e_mid = elems.new(0.66)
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
        "void_green": emission_material("void_green", hp("void_green"), 0.90),
        "forge_dark": emission_material("forge_dark", hp("forge_dark"), 0.95),
        "forge_mid": emission_material("forge_mid", hp("forge_mid"), 0.95),
        "bone_shadow": emission_material("bone_shadow", hp("bone_shadow"), 0.95),
        "bone_mid": emission_material("bone_mid", hp("bone_mid"), 1.05 * s),
        "bone_ivory": emission_material("bone_ivory", hp("bone_ivory"), 1.15 * s),
        "bone_edge": emission_material("bone_edge", hp("bone_edge"), 1.40 * s),
        "sinew_dark": emission_material("sinew_dark", hp("sinew_dark"), 0.95),
        "sinew_mid": emission_material("sinew_mid", hp("sinew_mid"), 1.05 * s),
        "sinew_wet": emission_material("sinew_wet", hp("sinew_wet"), 1.35 * s),
        "muscle_deep": emission_material("muscle_deep", hp("muscle_deep"), 0.95),
        "muscle_band": emission_material("muscle_band", hp("muscle_band"), 1.10 * s),
        "muscle_hi": emission_material("muscle_hi", hp("muscle_hi"), 1.35 * s),
        "chrome_dark": emission_material("chrome_dark", hp("chrome_dark"), 0.95),
        "chrome_mid": emission_material("chrome_mid", hp("chrome_mid"), 1.10 * s),
        "chrome_hi": emission_material("chrome_hi", hp("chrome_hi"), 1.45 * s),
        "copper_dark": emission_material("copper_dark", hp("copper_dark"), 0.95),
        "copper": emission_material("copper", hp("copper"), 1.10 * s),
        "copper_hi": emission_material("copper_hi", hp("copper_hi"), 1.45 * s),
        "patina": emission_material("patina", hp("patina"), 1.10 * s),
        "green_dim": emission_material("green_dim", hp("green_dim"), 1.10 * s),
        "green_glow": emission_material("green_glow", hp("green_glow"), 2.35 * s),
        "amber_dim": emission_material("amber_dim", hp("amber_dim"), 1.10 * s),
        "amber_glow": emission_material("amber_glow", hp("amber_glow"), 2.30 * s),
        "cyan_glint": emission_material("cyan_glint", hp("cyan_glint"), 1.75 * s),
        "steam_soft": alpha_emission_material("steam_soft", hp("steam"), 0.30, 0.85 * s),
        "steam_thin": alpha_emission_material("steam_thin", hp("steam"), 0.18, 0.70 * s),
        "haze_green": alpha_emission_material("haze_green", hp("green_dim"), 0.22, 0.90 * s),
        "haze_amber": alpha_emission_material("haze_amber", hp("amber_dim"), 0.20, 0.85 * s),
    }


class MeshBatcher:
    """Batches 2D plates and beveled polylines into minimal Blender objects."""

    def __init__(self, mats):
        self.mats = mats
        self.plates = {}
        self.wires = {}

    def add_plate(self, outline, mat_key, y=None):
        yy = STYLE["hive_render"]["fill_y"] if y is None else y
        key = (mat_key, round(yy, 3))
        verts, faces = self.plates.setdefault(key, ([], []))
        base = len(verts)
        for x, z in outline:
            verts.append((float(x), float(yy), float(z)))
        faces.append(tuple(range(base, base + len(outline))))

    def add_ribbon(self, top_pts, bot_pts, mat_key, y=None):
        if len(top_pts) < 2 or len(top_pts) != len(bot_pts):
            return
        yy = STYLE["hive_render"]["fill_y"] if y is None else y
        key = (mat_key, round(yy, 3))
        verts, faces = self.plates.setdefault(key, ([], []))
        for i in range(len(top_pts) - 1):
            base = len(verts)
            x0, z0 = top_pts[i]
            x1, z1 = top_pts[i + 1]
            xb1, zb1 = bot_pts[i + 1]
            xb0, zb0 = bot_pts[i]
            verts.append((float(x0), float(yy), float(z0)))
            verts.append((float(x1), float(yy), float(z1)))
            verts.append((float(xb1), float(yy), float(zb1)))
            verts.append((float(xb0), float(yy), float(zb0)))
            faces.append((base, base + 1, base + 2, base + 3))

    def add_wire(self, polylines, mat_key, radius=0.04, y=None):
        yy = STYLE["hive_render"]["wire_y"] if y is None else y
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
            curve.bevel_resolution = STYLE["materials"]["bevel_resolution"]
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
    cam_data = bpy.data.cameras.new("hive_ortho_cam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = ortho_width
    cam_data.clip_start = 0.01
    cam_data.clip_end = 100.0
    cam = bpy.data.objects.new("hive_ortho_cam", cam_data)
    bpy.context.collection.objects.link(cam)
    cam.location = (0.0, -STYLE["camera"]["distance"], 0.0)
    direction = Vector((0.0, 0.0, 0.0)) - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam

    scene.render.engine = STYLE["render"]["engine"]
    scene.eevee.taa_render_samples = STYLE["hive_render"]["samples"]
    scene.render.resolution_x = render_w
    scene.render.resolution_y = render_h
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    scene.render.film_transparent = transparent

    try:
        scene.view_settings.view_transform = STYLE["shading"]["view_transform"]
        scene.view_settings.look = STYLE["shading"]["look"]
        scene.view_settings.exposure = STYLE["shading"]["exposure"]
    except (TypeError, ValueError):
        pass

    scene.use_nodes = False
    if STYLE["render"]["use_glare"]:
        scene.use_nodes = True
        nodes = scene.node_tree.nodes
        nodes.clear()
        rl = nodes.new("CompositorNodeRLayers")
        glare = nodes.new("CompositorNodeGlare")
        glare.glare_type = STYLE["render"]["glare_type"]
        glare.quality = STYLE["render"]["glare_quality"]
        glare.threshold = STYLE["hive_render"]["glare_threshold"]
        glare.size = STYLE["render"]["glare_size"]
        glare.mix = STYLE["hive_render"]["glare_mix"]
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
# SKY layer builders (1920x1080 opaque seamless LOOP tiles)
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


def build_sky_tile(seg_id):
    reset_scene()
    add_sky_backing(seg_id)
    mats = make_materials(intensity_scale=0.60)
    b = MeshBatcher(mats)
    w = SKY_WIDTH_WU
    hw = w * 0.5

    def add_periodic_wire(pts, mat_key, radius, y):
        for shift in (-w, 0.0, w):
            shifted = [(x + shift, z) for x, z in pts]
            if max(p[0] for p in shifted) >= -hw - 1.5 and min(p[0] for p in shifted) <= hw + 1.5:
                b.add_wire([shifted], mat_key, radius, y)

    def add_periodic_plate(pts, mat_key, y):
        for shift in (-w, 0.0, w):
            shifted = [(x + shift, z) for x, z in pts]
            if max(p[0] for p in shifted) >= -hw - 1.5 and min(p[0] for p in shifted) <= hw + 1.5:
                b.add_plate(shifted, mat_key, y)

    # Continuous forge haze and oxidised copper heat bands.
    for band_idx, (z0, z1, mat_k) in enumerate((
        (-2.2, -0.55, "haze_green"),
        (-1.30, -0.72, "haze_amber"),
        (2.75, 4.35, "haze_green"),
    )):
        pts_top, pts_bot = [], []
        for i in range(65):
            x = -hw - 1.0 + (w + 2.0) * i / 64.0
            wave = 0.20 * math.sin(math.tau * 2.0 * x / w + band_idx * 1.3)
            pts_top.append((x, z1 + wave))
            pts_bot.append((x, z0 + wave * 0.7))
        b.add_ribbon(pts_top, pts_bot, mat_k, 1.25 - band_idx * 0.1)

    if seg_id == "s01_bone_gate":
        # A distant horizontal vertebral spine, repeated enough to make the loop seamless.
        spine_pts = []
        for i in range(65):
            x = -hw + w * i / 64.0
            spine_pts.append((x, -0.92 + 0.18 * math.sin(math.tau * 2.0 * x / w)))
        add_periodic_wire(spine_pts, "bone_shadow", 0.16, 0.82)
        add_periodic_wire([(x, z + 0.10) for x, z in spine_pts], "copper", 0.035, 0.58)
        for k in range(10):
            cx = -hw + (k + 0.5) * (w / 10.0)
            cz = -0.92 + 0.18 * math.sin(math.tau * 2.0 * cx / w)
            disc = ellipse_pts(cx, cz, 0.34, 0.50, 18)
            core = ellipse_pts(cx, cz, 0.15, 0.23, 14)
            add_periodic_plate(disc, "bone_mid", 0.78)
            add_periodic_plate(core, "void_green", 0.54)
            add_periodic_wire(closed(disc), "bone_edge", 0.022, 0.46)
            if k % 2 == 0:
                node = ellipse_pts(cx, cz, 0.07, 0.10, 10)
                add_periodic_plate(node, "green_glow", 0.34)

        # Colossal rib vaults rising and falling away from the spine.
        for k in range(5):
            cx = -hw + (k + 0.5) * (w / 5.0)
            for sign in (-1.0, 1.0):
                arc = []
                for i in range(23):
                    t = -1.0 + 2.0 * i / 22.0
                    ax = cx + t * 2.15
                    az = sign * (3.15 + 1.60 * (1.0 - t * t) + 0.26 * math.cos(t * math.pi))
                    arc.append((ax, az))
                add_periodic_wire(arc, "bone_mid", 0.070, 0.76)
                add_periodic_wire([(x, z - sign * 0.08) for x, z in arc], "bone_edge", 0.018, 0.48)

        # Slack wet sinew cables catenated between distant ribs.
        for k in range(6):
            x0 = -hw + w * k / 6.0
            x1 = x0 + w / 6.0
            z0 = 1.20 + 0.45 * math.sin(k * 1.7)
            z1 = 1.10 + 0.45 * math.sin((k + 1) * 1.7)
            cable = catenary_pts(x0, z0, x1, z1, 0.52 + 0.16 * det_hash(k, 12), 17)
            add_periodic_wire(cable, "sinew_mid", 0.032, 0.50)
            add_periodic_wire([(x, z + 0.035) for x, z in cable], "amber_dim" if k % 2 else "green_dim", 0.010, 0.36)

    else:
        # s02_sinew_corridor: long taut cable runs, repeating muscle bundles and machine ribs.
        for k in range(13):
            z_base = -3.65 + 7.3 * k / 12.0
            pts = []
            for i in range(65):
                x = -hw + w * i / 64.0
                z = z_base + 0.11 * math.sin(math.tau * 2.0 * x / w + k * 0.71)
                pts.append((x, z))
            mat_k = "sinew_mid" if k % 3 else "copper"
            add_periodic_wire(pts, mat_k, 0.026 if k % 3 else 0.020, 0.66)
            if k % 4 == 1:
                add_periodic_wire([(x, z + 0.035) for x, z in pts], "green_dim", 0.010, 0.42)

        # Deep corridor rib ovals recede across the sky.
        for k in range(4):
            cx = -hw + (k + 0.5) * (w / 4.0)
            cz = -0.10 + 0.55 * math.sin(k * 1.9)
            outer = ellipse_pts(cx, cz, 1.10, 2.65, 30)
            inner = ellipse_pts(cx, cz, 0.72, 1.86, 24)
            add_periodic_wire(outer, "copper_dark", 0.070, 0.72)
            add_periodic_wire(outer, "patina", 0.026, 0.50)
            add_periodic_wire(inner, "green_dim", 0.018, 0.40)

        # Pulsing muscle bundles in the distant walls.
        for k in range(8):
            cx = -hw + (k + 0.5) * (w / 8.0)
            sign = 1.0 if k % 2 == 0 else -1.0
            cz = sign * (3.15 + 0.35 * det_hash(k, 55))
            bundle = ellipse_pts(cx, cz, 0.72, 0.34, 18)
            add_periodic_plate(bundle, "muscle_band", 0.76)
            add_periodic_wire(closed(bundle), "sinew_wet", 0.022, 0.48)
            add_periodic_wire(
                [(cx - 0.52, cz), (cx - 0.12, cz + sign * 0.08), (cx + 0.48, cz - sign * 0.04)],
                "amber_dim",
                0.014,
                0.36,
            )

    # Green-amber furnace motes and tiny cyan sparks shared by both skies.
    for k in range(28):
        mx = -hw + w * det_hash(k, 71 + len(seg_id))
        mz = -4.15 + 8.3 * det_hash(k, 79 + len(seg_id))
        rad = 0.035 + 0.050 * det_hash(k, 83)
        disc = ellipse_pts(mx, mz, rad * 1.25, rad, 10)
        mat_k = "amber_glow" if k % 5 == 0 else ("cyan_glint" if k % 11 == 0 else "green_glow")
        add_periodic_plate(disc, mat_k, 0.32)

    b.flush()
    cam = setup_camera_and_render(SKY_WIDTH_ART, ART_HEIGHT, SKY_WIDTH_WU, transparent=False)
    cam.location.x = 0.0

    with tempfile.TemporaryDirectory(prefix="l5-sky-") as tmpdir:
        raw_path = os.path.join(tmpdir, f"{seg_id}_sky.png")
        bpy.context.scene.render.filepath = raw_path
        bpy.ops.render.render(write_still=True)
        arr = load_image_array(raw_path)

    arr = finalize_seamless_opaque(arr)
    out_path = os.path.join(TRACK_OUT_DIR, seg_id, "sky.png")
    save_image_array(out_path, arr)
    print(f"[l5_track_a] wrote {out_path} ({arr.shape[1]}x{arr.shape[0]})", flush=True)
    return arr


# ---------------------------------------------------------------------------
# Continuous STRIP builders (far, mid, near) spanning s01 -> s02
# ---------------------------------------------------------------------------
def transition_amount(x, center):
    return smoothstep(center - 1.35, center + 1.35, x)


def add_wall_shell(b, x0, x1, transition_x, intensity_key="far"):
    """Continuous biomechanical wall silhouette with copper rails."""
    cfg = STYLE["hive_render"]
    top_edge = HALF_H + 0.15
    bot_edge = -HALF_H - 0.15
    steps = 150 if intensity_key == "far" else 220
    xs = [x0 + (x1 - x0) * i / steps for i in range(steps + 1)]
    ceil_pts, floor_pts = [], []
    for x in xs:
        tr = transition_amount(x, transition_x)
        rib = 0.20 * math.sin(x * 2.05) + 0.09 * math.cos(x * 4.3)
        machine = 0.10 * math.sin(x * 5.8 + 0.7)
        c_z = 3.28 + 0.34 * tr + rib * (1.0 - 0.30 * tr) + machine * tr
        f_z = -3.20 - 0.30 * tr + rib * 0.75 - machine * tr + 0.20 * math.cos(x * 0.61)
        ceil_pts.append((x, c_z))
        floor_pts.append((x, f_z))

    b.add_ribbon([(x, top_edge) for x in xs], ceil_pts, "forge_dark", cfg["fill_y"])
    b.add_ribbon(floor_pts, [(x, bot_edge) for x in xs], "forge_dark", cfg["fill_y"])
    b.add_wire([ceil_pts, floor_pts], "copper", 0.045, cfg["wire_y"])
    b.add_wire(
        [[(x, z + 0.075) for x, z in ceil_pts], [(x, z - 0.075) for x, z in floor_pts]],
        "patina",
        0.018,
        cfg["spec_y"],
    )
    return xs, ceil_pts, floor_pts


def build_far_panorama_geometry(b, x0, x1):
    """Far layer: total span 1728 art px = 18.0 world units for two segments."""
    cfg = STYLE["hive_render"]
    transition_x = LAYER_SPECS["far"]["transition_x"]
    top_edge = HALF_H + 0.15
    bot_edge = -HALF_H - 0.15
    add_wall_shell(b, x0, x1, transition_x, "far")

    # s01_bone_gate: receding vertebra column and rib-vault silhouettes.
    for idx, rx in enumerate(np.arange(-0.4, 9.2, 1.30)):
        bend = 0.16 * math.sin(idx * 1.2)
        upper = [
            (rx - 0.32 + bend, top_edge),
            (rx + 0.30 + bend, top_edge),
            (rx + 0.15, 2.15),
            (rx - 0.10, 1.82),
        ]
        lower = [
            (rx - 0.34 - bend, bot_edge),
            (rx + 0.31 - bend, bot_edge),
            (rx + 0.13, -2.05),
            (rx - 0.12, -1.76),
        ]
        b.add_plate(upper, "bone_shadow", cfg["mid_y"])
        b.add_plate(lower, "bone_shadow", cfg["mid_y"])
        b.add_wire([closed(upper), closed(lower)], "bone_mid", 0.025, cfg["wire_y"])
        vertebra = ellipse_pts(rx + 0.03, 0.18 * math.sin(idx), 0.30, 0.46, 16)
        b.add_plate(vertebra, "bone_shadow", cfg["sub_y"])
        b.add_wire([closed(vertebra)], "patina", 0.016, cfg["wire_y"])
        if idx % 2 == 0:
            node = ellipse_pts(rx + 0.03, 0.18 * math.sin(idx), 0.075, 0.11, 10)
            b.add_plate(node, "green_dim", cfg["spec_y"])

    # Wet catenary cables tying the gate ribs together.
    for idx in range(5):
        xa = 0.2 + idx * 1.65
        xb = xa + 1.55
        for sign in (-1.0, 1.0):
            cable = catenary_pts(xa, sign * 2.35, xb, sign * (2.15 + 0.18 * math.sin(idx)), sign * -0.34, 13)
            b.add_wire([cable], "sinew_mid", 0.028, cfg["sub_y"])
            if idx % 2 == 0:
                b.add_wire([[cable[4], cable[8], cable[12]]], "amber_dim", 0.010, cfg["spec_y"])

    # s02_sinew_corridor: distant circular conduit ribs and long taut lines.
    for idx, ax in enumerate(np.arange(8.6, 17.2, 1.85)):
        fade = smoothstep(8.0, 9.8, ax)
        rx = 0.48 + 0.10 * (idx % 2)
        rz = 2.55 + 0.24 * math.sin(idx * 0.9)
        ring = ellipse_pts(ax, 0.0, rx, rz, 28)
        b.add_wire([ring], "copper_dark", 0.070, cfg["mid_y"])
        b.add_wire([ring], "patina" if idx % 2 else "copper", 0.024, cfg["wire_y"])
        if idx % 2 == 0:
            port = ellipse_pts(ax, -1.45, 0.18, 0.30, 12)
            b.add_plate(port, "void_green", cfg["sub_y"])
            b.add_wire([closed(port)], "green_dim", 0.018, cfg["spec_y"])
        # small chrome piston caps on the conduit rings
        cap_top = piston_poly(ax, 2.95, 0.42, 0.68)
        cap_bot = piston_poly(ax, -2.95, 0.42, 0.68)
        b.add_plate(cap_top, "chrome_dark", cfg["mid_y"])
        b.add_plate(cap_bot, "chrome_dark", cfg["mid_y"])
        b.add_wire([closed(cap_top), closed(cap_bot)], "chrome_mid", 0.018, cfg["wire_y"] + fade * 0.0)

    for k in range(8):
        z_base = -2.25 + 4.5 * k / 7.0
        pts = []
        for i in range(32):
            t = i / 31.0
            x = 7.6 + 9.5 * t
            z = z_base + 0.14 * math.sin(t * math.tau + k * 0.7) * smoothstep(7.6, 9.2, x)
            pts.append((x, z))
        b.add_wire([pts], "sinew_mid" if k % 2 else "copper", 0.022, cfg["sub_y"])

    # Furnace slits and rivets along both walls.
    for k in range(18):
        x = x0 + (x1 - x0) * det_hash(k, 91)
        side = 1.0 if k % 2 else -1.0
        z = side * (3.30 + 0.28 * det_hash(k, 97))
        rivet = ellipse_pts(x, z, 0.055, 0.075, 8)
        b.add_plate(rivet, "amber_dim" if k % 3 else "green_dim", cfg["spec_y"])


def add_muscle_bundle(b, cx, cz, length, height, vertical=False, idx=0):
    cfg = STYLE["hive_render"]
    if vertical:
        body = ellipse_pts(cx, cz, height * 0.48, length * 0.5, 20)
        stripe_a = [(cx - height * 0.20, cz - length * 0.36), (cx + height * 0.08, cz), (cx - height * 0.16, cz + length * 0.36)]
        stripe_b = [(cx + height * 0.20, cz - length * 0.36), (cx - height * 0.08, cz), (cx + height * 0.16, cz + length * 0.36)]
    else:
        body = ellipse_pts(cx, cz, length * 0.5, height * 0.48, 20)
        stripe_a = [(cx - length * 0.36, cz - height * 0.18), (cx, cz + height * 0.08), (cx + length * 0.36, cz - height * 0.14)]
        stripe_b = [(cx - length * 0.36, cz + height * 0.18), (cx, cz - height * 0.08), (cx + length * 0.36, cz + height * 0.14)]
    b.add_plate(body, "muscle_band", cfg["mid_y"])
    b.add_wire([closed(body)], "sinew_wet", 0.030, cfg["wire_y"])
    b.add_wire([stripe_a, stripe_b], "muscle_hi" if idx % 2 else "amber_dim", 0.015, cfg["spec_y"])
    node = ellipse_pts(cx, cz, height * 0.12, height * 0.12, 9)
    b.add_plate(node, "green_dim" if idx % 3 else "amber_dim", cfg["fg_y"])


def build_mid_panorama_geometry(b, x0, x1):
    """Mid layer: total span 3264 art px = 34.0 world units for two segments."""
    cfg = STYLE["hive_render"]
    transition_x = LAYER_SPECS["mid"]["transition_x"]
    top_edge = HALF_H + 0.15
    bot_edge = -HALF_H - 0.15
    add_wall_shell(b, x0, x1, transition_x, "mid")

    # Continuous paired copper conduits make the scroll read as one world.
    for rail_idx, zoff in enumerate((0.36, 0.62)):
        top_rail = []
        bot_rail = []
        for i in range(150):
            x = x0 + (x1 - x0) * i / 149.0
            wave = 0.09 * math.sin(x * 1.8 + rail_idx)
            top_rail.append((x, 3.18 + zoff + wave))
            bot_rail.append((x, -3.18 - zoff - wave))
        b.add_wire([top_rail, bot_rail], "copper_dark", 0.070, cfg["mid_y"])
        b.add_wire([top_rail, bot_rail], "copper", 0.025, cfg["wire_y"])
        b.add_wire([[(x, z + 0.045) for x, z in top_rail], [(x, z - 0.045) for x, z in bot_rail]], "patina", 0.010, cfg["spec_y"])

    # s01_bone_gate: repeated giant rib pairs and vertebra keystones.
    for idx, rx in enumerate(np.arange(0.0, 16.4, 2.35)):
        inward = 1.55 + 0.28 * math.sin(idx * 0.8)
        c_rib = [
            (rx - 0.72, top_edge),
            (rx + 0.72, top_edge),
            (rx + 0.40, 2.55),
            (rx + 0.08, inward),
            (rx - 0.26, 2.48),
        ]
        f_rib = [
            (rx - 0.75, bot_edge),
            (rx + 0.75, bot_edge),
            (rx + 0.42, -2.52),
            (rx + 0.07, -inward),
            (rx - 0.28, -2.48),
        ]
        b.add_plate(c_rib, "bone_mid", cfg["mid_y"])
        b.add_plate(f_rib, "bone_mid", cfg["mid_y"])
        b.add_wire([closed(c_rib), closed(f_rib)], "bone_edge", 0.032, cfg["wire_y"])
        b.add_wire([[c_rib[2], c_rib[3], c_rib[4]], [f_rib[2], f_rib[3], f_rib[4]]], "copper_hi" if idx % 3 == 0 else "bone_ivory", 0.014, cfg["spec_y"])

        # Chrome-copper piston braces mounted behind each rib.
        for sign in (-1.0, 1.0):
            px = rx + 0.78
            pz = sign * 3.18
            piston = piston_poly(px, pz, 0.36, 0.92)
            b.add_plate(piston, "chrome_dark", cfg["sub_y"])
            b.add_wire([closed(piston)], "chrome_mid", 0.018, cfg["wire_y"])
            shaft = [(px, sign * 2.70), (px + 0.25, sign * 2.12)]
            b.add_wire([shaft], "chrome_hi", 0.035, cfg["spec_y"])
            collar = ellipse_pts(px + 0.25, sign * 2.10, 0.14, 0.10, 10)
            b.add_plate(collar, "copper", cfg["mid_y"])

        # Vertebra keystone floating in the gate throat.
        vz = 0.28 * math.sin(idx * 0.65)
        vertebra = ellipse_pts(rx + 0.18, vz, 0.38, 0.58, 18)
        core = ellipse_pts(rx + 0.18, vz, 0.17, 0.27, 14)
        b.add_plate(vertebra, "bone_shadow", cfg["sub_y"])
        b.add_plate(core, "void_green", cfg["sub_y"] - 0.02)
        b.add_wire([closed(vertebra)], "bone_mid", 0.028, cfg["wire_y"])
        if idx % 2 == 0:
            b.add_plate(ellipse_pts(rx + 0.18, vz, 0.07, 0.10, 9), "green_dim", cfg["fg_y"])

        # Sinew lashings between adjacent ribs.
        if idx < 6:
            cable_top = catenary_pts(rx + 0.18, 2.10, rx + 2.25, 2.00, -0.32, 15)
            cable_bot = catenary_pts(rx + 0.18, -2.05, rx + 2.25, -2.12, 0.32, 15)
            b.add_wire([cable_top, cable_bot], "sinew_mid", 0.042, cfg["sub_y"])
            b.add_wire([[(x, z + 0.04) for x, z in cable_top], [(x, z - 0.04) for x, z in cable_bot]], "amber_dim", 0.012, cfg["spec_y"])

    # s02_sinew_corridor: pulsing muscle bundles and tight cable lattice.
    for idx, mx in enumerate(np.arange(15.6, 33.4, 2.05)):
        side = 1.0 if idx % 2 == 0 else -1.0
        zc = side * (2.92 + 0.22 * math.sin(idx))
        add_muscle_bundle(b, mx, zc, 1.35, 0.62, vertical=False, idx=idx)
        opposite_z = -side * (3.30 + 0.15 * math.cos(idx))
        add_muscle_bundle(b, mx + 0.85, opposite_z, 0.95, 0.46, vertical=True, idx=idx + 3)

        # Chrome piston pair squeezing the corridor.
        px = mx + 0.42
        for sign in (-1.0, 1.0):
            housing = piston_poly(px, sign * 3.58, 0.46, 1.05)
            b.add_plate(housing, "chrome_dark", cfg["mid_y"])
            b.add_wire([closed(housing)], "chrome_mid", 0.022, cfg["wire_y"])
            shaft = [(px, sign * 3.00), (px + 0.32 * math.sin(idx), sign * 2.28)]
            b.add_wire([shaft], "chrome_hi", 0.042, cfg["spec_y"])
            gland = ellipse_pts(px + 0.32 * math.sin(idx), sign * 2.24, 0.15, 0.11, 10)
            b.add_plate(gland, "patina" if idx % 2 else "copper", cfg["mid_y"])

    # Taut long sinew lines crossing the corridor; they are thin enough not to fill the combat lane.
    for k in range(11):
        z0 = -2.65 + 5.3 * k / 10.0
        z1 = z0 + (0.55 if k % 2 else -0.55)
        pts = []
        for i in range(48):
            t = i / 47.0
            x = 14.8 + 18.2 * t
            z = z0 + (z1 - z0) * t + 0.08 * math.sin(t * math.tau * 2.0 + k)
            pts.append((x, z))
        b.add_wire([pts], "sinew_mid", 0.026, cfg["sub_y"])
        if k % 3 == 0:
            b.add_wire([[pts[8], pts[24], pts[40]]], "green_dim", 0.010, cfg["spec_y"])

    # Steam vents at the biomechanical handoff and inside the corridor.
    for idx, sx in enumerate((14.6, 17.2, 22.4, 28.8)):
        sign = 1.0 if idx % 2 == 0 else -1.0
        plume = steam_plume(sx, sign * 3.55, -sign * (0.90 + 0.22 * idx), 0.30, lean=0.18 * sign)
        b.add_plate(plume, "steam_soft", cfg["sub_y"] - 0.04)
        vent = piston_poly(sx, sign * 3.82, 0.42, 0.48)
        b.add_plate(vent, "copper_dark", cfg["mid_y"])
        b.add_wire([closed(vent)], "copper_hi", 0.018, cfg["wire_y"])


def build_near_panorama_geometry(b, x0, x1):
    """Near layer: total span 4800 art px = 50.0 world units for two segments."""
    cfg = STYLE["hive_render"]
    transition_x = LAYER_SPECS["near"]["transition_x"]
    top_edge = HALF_H + 0.20
    bot_edge = -HALF_H - 0.20

    # Continuous heavy ceiling and floor forge-flesh walls keep a broad open centre lane.
    steps = 260
    xs = [x0 + (x1 - x0) * i / steps for i in range(steps + 1)]
    ceil_pts, floor_pts = [], []
    for x in xs:
        tr = transition_amount(x, transition_x)
        c_z = 4.02 + 0.18 * tr + 0.20 * math.sin(x * 1.15) + 0.08 * math.cos(x * 3.0)
        f_z = -4.00 - 0.12 * tr + 0.18 * math.cos(x * 1.02) + 0.07 * math.sin(x * 2.7)
        ceil_pts.append((x, c_z))
        floor_pts.append((x, f_z))
    b.add_ribbon([(x, top_edge) for x in xs], ceil_pts, "forge_dark", cfg["fill_y"])
    b.add_ribbon(floor_pts, [(x, bot_edge) for x in xs], "forge_dark", cfg["fill_y"])
    b.add_wire([ceil_pts, floor_pts], "copper", 0.070, cfg["wire_y"])
    b.add_wire(
        [[(x, z + 0.10) for x, z in ceil_pts], [(x, z - 0.10) for x, z in floor_pts]],
        "patina",
        0.025,
        cfg["spec_y"],
    )

    # s01_bone_gate: huge foreground rib gates. Each pair is a bone arch clamped by metal.
    for idx, rx in enumerate(np.arange(0.2, 24.4, 3.15)):
        wobble = 0.18 * math.sin(idx * 1.4)
        top_arch = []
        bot_arch = []
        for i in range(17):
            t = i / 16.0
            # inward-hooking crescent profile
            xt = rx - 0.95 + 1.90 * t + wobble * math.sin(math.pi * t)
            zt = top_edge - (2.15 + 0.28 * math.sin(idx)) * math.sin(math.pi * t)
            zb = bot_edge + (2.05 + 0.24 * math.cos(idx)) * math.sin(math.pi * t)
            top_arch.append((xt, zt))
            bot_arch.append((xt, zb))
        b.add_wire([top_arch, bot_arch], "bone_mid", 0.175, cfg["mid_y"])
        b.add_wire([[(x, z - 0.10) for x, z in top_arch], [(x, z + 0.10) for x, z in bot_arch]], "bone_edge", 0.040, cfg["fg_y"])
        b.add_wire([[top_arch[5], top_arch[8], top_arch[11]], [bot_arch[5], bot_arch[8], bot_arch[11]]], "copper_hi" if idx % 3 == 0 else "green_dim", 0.018, cfg["spec_y"])

        # Vertebral knuckle at the deepest point of each arch.
        tx, tz = top_arch[8]
        bx, bz = bot_arch[8]
        for vx, vz, sign in ((tx, tz, 1.0), (bx, bz, -1.0)):
            disc = ellipse_pts(vx, vz, 0.34, 0.48, 16)
            core = ellipse_pts(vx, vz, 0.15, 0.23, 12)
            b.add_plate(disc, "bone_ivory", cfg["sub_y"])
            b.add_plate(core, "void_green", cfg["sub_y"] - 0.02)
            b.add_wire([closed(disc)], "bone_edge", 0.026, cfg["fg_y"])
            if idx % 2 == 0:
                b.add_plate(ellipse_pts(vx, vz, 0.07, 0.09, 9), "amber_glow" if sign > 0 else "green_glow", cfg["fg_y"])

        # Copper clamps bolting bone into the forge wall.
        for sign in (-1.0, 1.0):
            clamp = piston_poly(rx - 0.15, sign * 4.35, 0.82, 0.55)
            b.add_plate(clamp, "copper_dark", cfg["mid_y"])
            b.add_wire([closed(clamp)], "copper_hi", 0.026, cfg["wire_y"])
            for bolt in (-0.25, 0.25):
                b.add_plate(ellipse_pts(rx - 0.15 + bolt, sign * 4.34, 0.055, 0.055, 8), "chrome_hi", cfg["fg_y"])

        # Wet sinew cables hanging between gate ribs.
        if idx < 7:
            x_next = rx + 3.15
            cable = catenary_pts(rx + 0.10, 2.58, x_next - 0.05, 2.48, -0.58 - 0.12 * det_hash(idx, 140), 19)
            cable2 = catenary_pts(rx + 0.15, -2.52, x_next, -2.44, 0.52 + 0.10 * det_hash(idx, 141), 19)
            b.add_wire([cable, cable2], "sinew_wet", 0.065, cfg["sub_y"])
            b.add_wire([[(x, z + 0.045) for x, z in cable], [(x, z - 0.045) for x, z in cable2]], "amber_glow" if idx % 2 else "green_glow", 0.014, cfg["fg_y"])

    # s02_sinew_corridor: dense taut foreground cables, muscle bundles, pistons and steam.
    for idx, mx in enumerate(np.arange(23.4, 49.4, 3.0)):
        # Large pulsing muscle bundles above and below the lane.
        upper_z = 4.02 + 0.18 * math.sin(idx)
        lower_z = -4.00 - 0.15 * math.cos(idx)
        add_muscle_bundle(b, mx, upper_z, 1.80, 0.82, vertical=False, idx=idx)
        add_muscle_bundle(b, mx + 1.35, lower_z, 1.55, 0.70, vertical=False, idx=idx + 5)

        # Vertical piston towers bite into the muscle at both walls.
        px = mx + 0.72
        for sign in (-1.0, 1.0):
            housing = piston_poly(px, sign * 4.45, 0.58, 1.18)
            b.add_plate(housing, "chrome_dark", cfg["mid_y"])
            b.add_wire([closed(housing)], "chrome_hi", 0.032, cfg["wire_y"])
            shaft = [(px, sign * 3.92), (px + 0.28 * math.sin(idx), sign * 3.08)]
            b.add_wire([shaft], "chrome_mid", 0.080, cfg["sub_y"])
            b.add_wire([shaft], "cyan_glint" if idx % 4 == 0 else "patina", 0.022, cfg["fg_y"])
            nozzle = ellipse_pts(px + 0.28 * math.sin(idx), sign * 3.02, 0.20, 0.14, 12)
            b.add_plate(nozzle, "copper", cfg["mid_y"])
            b.add_wire([closed(nozzle)], "copper_hi", 0.020, cfg["wire_y"])

        # Steam plume from alternating pistons.
        if idx % 2 == 0:
            sign = 1.0 if idx % 4 == 0 else -1.0
            plume = steam_plume(px + 0.25, sign * 3.45, -sign * (1.10 + 0.18 * det_hash(idx, 171)), 0.38, lean=0.20)
            b.add_plate(plume, "steam_thin", cfg["sub_y"] - 0.05)

    # Corridor-long taut sinew cable bundles: strong diagonal weave but mostly thin lines.
    cable_rows = (
        (-3.25, -2.70, "sinew_wet", 0.070),
        (-2.82, -3.15, "sinew_mid", 0.052),
        (2.72, 3.20, "sinew_wet", 0.068),
        (3.20, 2.76, "sinew_mid", 0.052),
        (-1.95, 1.82, "sinew_mid", 0.035),
        (1.92, -1.86, "sinew_mid", 0.035),
    )
    for row, (za, zb, mat_key, radius) in enumerate(cable_rows):
        pts = []
        for i in range(90):
            t = i / 89.0
            x = 22.6 + 26.2 * t
            z = za + (zb - za) * t + 0.09 * math.sin(t * math.tau * 2.0 + row)
            pts.append((x, z))
        b.add_wire([pts], mat_key, radius, cfg["sub_y"])
        b.add_wire([[pts[12], pts[45], pts[78]]], "green_glow" if row % 2 else "amber_glow", 0.012, cfg["fg_y"])

    # Cross-bracing cables and wet knots at their intersections.
    for idx, cx in enumerate(np.arange(24.2, 48.8, 2.4)):
        cable_a = [(cx - 0.75, 3.35), (cx + 0.10, 1.60), (cx + 0.80, -3.25)]
        cable_b = [(cx + 0.80, 3.20), (cx - 0.05, 1.45), (cx - 0.78, -3.35)]
        b.add_wire([cable_a, cable_b], "sinew_mid", 0.042, cfg["sub_y"])
        if idx % 2 == 0:
            knot = ellipse_pts(cx, 1.48, 0.13, 0.18, 10)
            b.add_plate(knot, "muscle_hi", cfg["mid_y"])
            b.add_wire([closed(knot)], "amber_glow" if idx % 4 == 0 else "green_glow", 0.014, cfg["fg_y"])


# ---------------------------------------------------------------------------
# Tiled panorama renderer & slicer
# ---------------------------------------------------------------------------
def render_strip_layer(layer_name):
    spec = LAYER_SPECS[layer_name]
    step_art = spec["step_art"]
    chunk_w = spec["chunk_w"]
    tile_count = spec["tiles"]

    pano_w_art = (len(SEGMENTS) - 1) * step_art + chunk_w
    pano_start_x = -OVERLAP_ART / PX_PER_UNIT
    pano_w_x = pano_w_art / PX_PER_UNIT

    tile_core_w = pano_w_art // tile_count
    tile_render_w = tile_core_w + 2 * TILE_BLEED_PX
    tile_core_x = tile_core_w / PX_PER_UNIT
    tile_render_x = tile_render_w / PX_PER_UNIT

    reset_scene()
    intensity = 0.72 if layer_name == "far" else (0.86 if layer_name == "mid" else 1.0)
    mats = make_materials(intensity_scale=intensity)
    batcher = MeshBatcher(mats)

    x_lo = pano_start_x - 1.5
    x_hi = pano_start_x + pano_w_x + 1.5
    if layer_name == "far":
        build_far_panorama_geometry(batcher, x_lo, x_hi)
    elif layer_name == "mid":
        build_mid_panorama_geometry(batcher, x_lo, x_hi)
    else:
        build_near_panorama_geometry(batcher, x_lo, x_hi)
    batcher.flush()

    cam = setup_camera_and_render(tile_render_w, ART_HEIGHT, tile_render_x, transparent=True)
    pano_f = np.zeros((ART_HEIGHT, pano_w_art, 4), dtype=np.float32)

    with tempfile.TemporaryDirectory(prefix=f"l5-{layer_name}-") as tmpdir:
        tile_path = os.path.join(tmpdir, "tile.png")
        bpy.context.scene.render.filepath = tile_path
        for t in range(tile_count):
            cx = pano_start_x + (t + 0.5) * tile_core_x
            cam.location.x = cx
            print(f"[l5_track_a] rendering {layer_name} tile {t + 1}/{tile_count} (cx={cx:.2f})", flush=True)
            bpy.ops.render.render(write_still=True)
            tile_arr = load_image_array(tile_path)
            core = tile_arr[:, TILE_BLEED_PX:TILE_BLEED_PX + tile_core_w, :]
            x_dst = t * tile_core_w
            pano_f[:, x_dst:x_dst + tile_core_w, :] = core

    if layer_name in ("far", "mid"):
        cap_bullet_lane_value(pano_f, LANE_VAL_CAP)

    # Quantize panorama once so overlapping 192px seams are byte-for-byte identical.
    pano_u8 = np.clip(np.round(pano_f * 255.0), 0, 255).astype(np.uint8)
    chunks = {}
    for i, (seg_id, _biome) in enumerate(SEGMENTS):
        sx = i * step_art
        chunk_u8 = pano_u8[:, sx:sx + chunk_w, :]
        chunk_f = chunk_u8.astype(np.float32) / 255.0
        out_path = os.path.join(TRACK_OUT_DIR, seg_id, f"{layer_name}.png")
        save_image_array(out_path, chunk_f)
        chunks[seg_id] = chunk_f
        print(f"[l5_track_a] wrote {out_path} ({chunk_w}x{ART_HEIGHT})", flush=True)

    return chunks


# ---------------------------------------------------------------------------
# Contact sheet compositing (all 4 layers + stacked composite per segment)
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
    """1920x1080 sheet: 2 columns (s01..s02) x 5 rows (sky, far, mid, near, composite)."""
    sh = STYLE["sheet"]
    width, height = sh["width"], sh["height"]
    margin = sh["margin"]
    gap_x = sh["gap_x"]
    gap_y = sh["gap_y"]

    canvas = np.zeros((height, width, 4), dtype=np.float32)
    top_col = np.array((0.022, 0.040, 0.030), dtype=np.float32)
    bot_col = np.array((0.006, 0.012, 0.009), dtype=np.float32)
    t = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    canvas[..., :3] = bot_col * (1.0 - t) + top_col * t
    canvas[..., 3] = 1.0

    # Subtle checker grid so transparent layer regions read clearly.
    for yy in range(0, height, 32):
        canvas[yy:yy + 1, :, :3] += np.array((0.012, 0.026, 0.018), dtype=np.float32)
    for xx in range(0, width, 32):
        canvas[:, xx:xx + 1, :3] += np.array((0.012, 0.026, 0.018), dtype=np.float32)

    cols = len(SEGMENTS)
    rows = 5
    cell_w = (width - 2 * margin - (cols - 1) * gap_x) // cols
    cell_h = (height - 2 * margin - (rows - 1) * gap_y) // rows

    row_order = ("sky", "far", "mid", "near", "composite")
    row_accents = {
        "sky": (0.18, 0.70, 0.22, 1.0),
        "far": (0.38, 0.58, 0.30, 1.0),
        "mid": (0.72, 0.42, 0.10, 1.0),
        "near": (1.00, 0.56, 0.05, 1.0),
        "composite": (0.78, 0.92, 0.62, 1.0),
    }

    for r_idx, row_key in enumerate(row_order):
        y_pos = height - margin - (r_idx + 1) * cell_h - r_idx * gap_y
        accent = row_accents[row_key]
        for c_idx, (seg_id, _biome) in enumerate(SEGMENTS):
            x_pos = margin + c_idx * (cell_w + gap_x)
            draw_rect(canvas, x_pos - 2, y_pos - 2, x_pos + cell_w + 2, y_pos + cell_h + 2, (0.008, 0.015, 0.011, 0.94))
            draw_rect(canvas, x_pos - 2, y_pos + cell_h, x_pos + cell_w + 2, y_pos + cell_h + 2, accent)
            draw_rect(canvas, x_pos - 2, y_pos - 2, x_pos + cell_w + 2, y_pos, accent)

            if row_key == "composite":
                stacked = resize_nearest(all_layers["sky"][seg_id], cell_w, cell_h).copy()
                for lk in ("far", "mid", "near"):
                    layer_thumb = resize_nearest(all_layers[lk][seg_id], cell_w, cell_h)
                    composite(stacked, layer_thumb, 0, 0)
                composite(canvas, stacked, x_pos, y_pos)
            else:
                thumb = resize_nearest(all_layers[row_key][seg_id], cell_w, cell_h)
                composite(canvas, thumb, x_pos, y_pos)

    sheet_path = os.path.join(BUILD_OUT_DIR, "contact_sheet.png")
    save_image_array(sheet_path, canvas)
    print(f"[l5_track_a] wrote {sheet_path} ({width}x{height})", flush=True)


def build_all():
    t0 = time.time()
    os.makedirs(TRACK_OUT_DIR, exist_ok=True)
    os.makedirs(BUILD_OUT_DIR, exist_ok=True)

    all_layers = {"sky": {}, "far": {}, "mid": {}, "near": {}}
    for seg_id, _biome in SEGMENTS:
        all_layers["sky"][seg_id] = build_sky_tile(seg_id)

    for layer_name in ("far", "mid", "near"):
        all_layers[layer_name] = render_strip_layer(layer_name)

    build_contact_sheet(all_layers)
    print(f"[l5_track_a] complete in {time.time() - t0:.1f}s", flush=True)


BUILDERS = {
    "all": build_all,
}


def main():
    BUILDERS["all"]()


if __name__ == "__main__":
    main()
