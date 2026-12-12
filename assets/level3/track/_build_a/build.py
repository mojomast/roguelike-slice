"""Procedural Level 3 (BLOOD) track parallax builder for segments 1-3 (ART-L3A).

Renders full-length horizontal parallax layers matching the assets/level1/track
format and docs/art/LEVEL_TRACK_SPEC.md:
  - sky  (factor 0.10, LOOP):  1920x1080 opaque seamless tile per segment
  - far  (factor 0.25, STRIP): 960x1080 transparent RGBA, 192px overlap
  - mid  (factor 0.50, STRIP): 1728x1080 transparent RGBA, 192px overlap
  - near (factor 0.75, STRIP): 2496x1080 transparent RGBA, 192px overlap
  - contact_sheet.png:         1920x1080 overview of all layers + composites

Segments:
  s01_vein_gate     - entering a giant blood vessel: ribbed crimson walls, pulsing veins
  s02_artery_tunnel - fast-flowing blood river along bottom, branching arteries, valves
  s03_heart_chamber - cavernous heart: muscle fibres, huge rhythmic chambers, dripping membranes

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level3/track/_build_a/build.py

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
from mathutils import Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
TRACK_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, ".."))
SHARED_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "..", "..", "level1", "_shared"))
if SHARED_DIR not in sys.path:
    sys.path.insert(0, SHARED_DIR)
import neon_style  # noqa: E402

ENV_OUT = os.environ.get("LEVEL3_OUT")
TRACK_OUT_DIR = os.path.abspath(ENV_OUT) if ENV_OUT else TRACK_DIR
BUILD_OUT_DIR = os.path.join(TRACK_OUT_DIR, "_build_a") if ENV_OUT else SCRIPT_DIR

# ---------------------------------------------------------------------------
# Data-driven track geometry and render constants
# ---------------------------------------------------------------------------
ART_SCALE = 1.5
SEG_WIDTH_LOGICAL = 2048
OVERLAP_LOGICAL = 64
OVERLAP_ART = int(round(ART_SCALE * OVERLAP_LOGICAL))  # 96 px/side; 192 px shared
ART_HEIGHT = 1080
PX_PER_UNIT = 96.0  # 1080 art px = 11.25 world units
WORLD_HEIGHT = ART_HEIGHT / PX_PER_UNIT  # 11.25
HALF_H = WORLD_HEIGHT * 0.5  # 5.625

SKY_WIDTH_ART = 1920
SKY_WIDTH_WU = SKY_WIDTH_ART / PX_PER_UNIT  # 20.0 world units
SEAM_BLEND_PX = 24
TILE_BLEED_PX = 128

LANE_Y_TOP = 180   # 120 logical * 1.5
LANE_Y_BOT = 900   # 600 logical * 1.5
LANE_VAL_CAP = 0.66  # keeps bullet lane readable for cyan/magenta shots

SEGMENTS = (
    ("s01_vein_gate", "vein_gate"),
    ("s02_artery_tunnel", "artery_tunnel"),
    ("s03_heart_chamber", "heart_chamber"),
)

LAYER_SPECS = {
    "far": {"factor": 0.25, "step_art": 768, "chunk_w": 960, "tiles": 1},
    "mid": {"factor": 0.50, "step_art": 1536, "chunk_w": 1728, "tiles": 2},
    "near": {"factor": 0.75, "step_art": 2304, "chunk_w": 2496, "tiles": 3},
}

STYLE = copy.deepcopy(neon_style.STYLE)
STYLE.update({
    "blood_palette": {
        # Deep maroon/dried-blood dark silhouettes
        "void_maroon": (0.014, 0.002, 0.005, 1.0),
        "flesh_dark": (0.042, 0.004, 0.010, 1.0),
        "flesh_mid": (0.095, 0.009, 0.018, 1.0),
        "flesh_wet": (0.165, 0.014, 0.028, 1.0),
        "muscle_deep": (0.072, 0.006, 0.015, 1.0),
        "muscle_band": (0.145, 0.012, 0.026, 1.0),
        "membrane_veil": (0.180, 0.015, 0.032, 1.0),
        # Blood pools & river
        "blood_pool": (0.210, 0.008, 0.020, 1.0),
        "blood_river": (0.340, 0.012, 0.030, 1.0),
        # Bioluminescent crimson & arterial scarlet accents
        "crimson_dim": (0.48, 0.020, 0.055, 1.0),
        "crimson_glow": (1.00, 0.045, 0.140, 1.0),
        "scarlet_pulse": (1.00, 0.080, 0.200, 1.0),
        # Bile-amber accents
        "amber_dim": (0.52, 0.220, 0.015, 1.0),
        "amber_glow": (1.00, 0.540, 0.035, 1.0),
        # Glistening wet specular highlights
        "wet_spec": (1.00, 0.580, 0.640, 1.0),
        "wet_spec_soft": (0.78, 0.260, 0.340, 1.0),
    },
    "sky_biomes": {
        "s01_vein_gate": {
            "bottom": (0.055, 0.004, 0.012, 1.0),
            "horizon": (0.115, 0.009, 0.022, 1.0),
            "mid": (0.034, 0.003, 0.009, 1.0),
            "top": (0.009, 0.001, 0.003, 1.0),
        },
        "s02_artery_tunnel": {
            "bottom": (0.072, 0.005, 0.014, 1.0),
            "horizon": (0.128, 0.010, 0.024, 1.0),
            "mid": (0.038, 0.003, 0.010, 1.0),
            "top": (0.010, 0.001, 0.004, 1.0),
        },
        "s03_heart_chamber": {
            "bottom": (0.064, 0.005, 0.014, 1.0),
            "horizon": (0.132, 0.011, 0.026, 1.0),
            "mid": (0.042, 0.004, 0.012, 1.0),
            "top": (0.011, 0.001, 0.004, 1.0),
        },
    },
    "blood_render": {
        "samples": 2,
        "glare_threshold": 0.52,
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
        "margin": 20,
        "gap_x": 16,
        "gap_y": 10,
    },
})


def bpal(name):
    return STYLE["blood_palette"][name]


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


def droplet_poly(cx, top_z, length, width):
    """Organic hanging blood droplet polygon."""
    bot_z = top_z - length
    bulb_z = bot_z + width * 0.65
    return [
        (cx - width * 0.22, top_z),
        (cx + width * 0.22, top_z),
        (cx + width * 0.30, top_z - length * 0.45),
        (cx + width * 0.55, bulb_z),
        (cx + width * 0.35, bot_z + width * 0.18),
        (cx, bot_z),
        (cx - width * 0.35, bot_z + width * 0.18),
        (cx - width * 0.55, bulb_z),
        (cx - width * 0.30, top_z - length * 0.45),
    ]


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
    """Vertical linear gradient material in object Z across [-HALF_H, +HALF_H]."""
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
    """Shared visceral crimson + wet highlight + bile-amber material library."""
    s = intensity_scale
    return {
        "void_maroon": emission_material("void_maroon", bpal("void_maroon"), 0.90),
        "flesh_dark": emission_material("flesh_dark", bpal("flesh_dark"), 0.95),
        "flesh_mid": emission_material("flesh_mid", bpal("flesh_mid"), 0.95),
        "flesh_wet": emission_material("flesh_wet", bpal("flesh_wet"), 1.05 * s),
        "muscle_deep": emission_material("muscle_deep", bpal("muscle_deep"), 0.95),
        "muscle_band": emission_material("muscle_band", bpal("muscle_band"), 1.05 * s),
        "membrane_soft": alpha_emission_material("membrane_soft", bpal("membrane_veil"), 0.52, 0.95 * s),
        "membrane_thin": alpha_emission_material("membrane_thin", bpal("flesh_wet"), 0.34, 0.85 * s),
        "blood_pool": emission_material("blood_pool", bpal("blood_pool"), 1.15 * s),
        "blood_river": emission_material("blood_river", bpal("blood_river"), 1.25 * s),
        "crimson_dim": emission_material("crimson_dim", bpal("crimson_dim"), 1.15 * s),
        "crimson_glow": emission_material("crimson_glow", bpal("crimson_glow"), 2.15 * s),
        "scarlet_pulse": emission_material("scarlet_pulse", bpal("scarlet_pulse"), 2.55 * s),
        "amber_dim": emission_material("amber_dim", bpal("amber_dim"), 1.25 * s),
        "amber_glow": emission_material("amber_glow", bpal("amber_glow"), 2.35 * s),
        "wet_spec": emission_material("wet_spec", bpal("wet_spec"), 2.10 * s),
        "wet_spec_soft": emission_material("wet_spec_soft", bpal("wet_spec_soft"), 1.35 * s),
        "haze_crimson": alpha_emission_material("haze_crimson", bpal("crimson_dim"), 0.24, 1.05 * s),
        "haze_amber": alpha_emission_material("haze_amber", bpal("amber_dim"), 0.22, 1.00 * s),
    }


class MeshBatcher:
    """Batches 2D plates and beveled polylines into minimal Blender objects."""

    def __init__(self, mats):
        self.mats = mats
        self.plates = {}
        self.wires = {}

    def add_plate(self, outline, mat_key, y=None):
        yy = STYLE["blood_render"]["fill_y"] if y is None else y
        key = (mat_key, round(yy, 3))
        verts, faces = self.plates.setdefault(key, ([], []))
        base = len(verts)
        for x, z in outline:
            verts.append((float(x), float(yy), float(z)))
        faces.append(tuple(range(base, base + len(outline))))

    def add_ribbon(self, top_pts, bot_pts, mat_key, y=None):
        """Fill a strip between two polylines of equal length."""
        if len(top_pts) < 2 or len(top_pts) != len(bot_pts):
            return
        yy = STYLE["blood_render"]["fill_y"] if y is None else y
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
        yy = STYLE["blood_render"]["wire_y"] if y is None else y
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
    cam_data = bpy.data.cameras.new("blood_ortho_cam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = ortho_width
    cam_data.clip_start = 0.01
    cam_data.clip_end = 100.0
    cam = bpy.data.objects.new("blood_ortho_cam", cam_data)
    bpy.context.collection.objects.link(cam)
    cam.location = (0.0, -STYLE["camera"]["distance"], 0.0)
    direction = Vector((0.0, 0.0, 0.0)) - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam

    scene.render.engine = STYLE["render"]["engine"]
    scene.eevee.taa_render_samples = STYLE["blood_render"]["samples"]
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
        glare.threshold = STYLE["blood_render"]["glare_threshold"]
        glare.size = STYLE["render"]["glare_size"]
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


def cap_bullet_lane_value(arr, max_val=LANE_VAL_CAP):
    """Hue-preserving value cap in the combat lane (Blender bottom-up array)."""
    h = arr.shape[0]
    # Blender image row 0 is bottom of screen; art y=180..900 is rows (h-900)..(h-180)
    r0 = h - LANE_Y_BOT
    r1 = h - LANE_Y_TOP
    lane = arr[r0:r1, :, :3]
    mx = np.max(lane, axis=2, keepdims=True)
    scale = np.where(mx > max_val, max_val / np.maximum(mx, 1e-6), 1.0)
    arr[r0:r1, :, :3] = lane * scale
    return arr


def finalize_seamless_opaque(arr):
    """Apply cosine edge seam blend and force full opacity for sky LOOP tiles."""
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
    """Build one periodic 20-unit wide sky scene for a Blood level segment."""
    reset_scene()
    add_sky_backing(seg_id)
    mats = make_materials(intensity_scale=0.62)
    b = MeshBatcher(mats)
    w = SKY_WIDTH_WU
    hw = w * 0.5

    # Periodic helper: draw across x0 - w, x0, x0 + w so glare wraps cleanly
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

    # Continuous vascular horizon haze bands (consistent horizon_z = -1.2)
    for band_idx, (z0, z1, mat_k) in enumerate((
        (-2.1, -0.5, "haze_crimson"),
        (-1.4, -0.7, "haze_amber"),
        (2.8, 4.4, "haze_crimson"),
    )):
        pts_top, pts_bot = [], []
        for i in range(65):
            x = -hw - 1.0 + (w + 2.0) * i / 64.0
            wave = 0.22 * math.sin(math.tau * 2.0 * x / w + band_idx * 1.3)
            pts_top.append((x, z1 + wave))
            pts_bot.append((x, z0 + wave * 0.7))
        b.add_ribbon(pts_top, pts_bot, mat_k, 1.25 - band_idx * 0.1)

    if seg_id == "s01_vein_gate":
        # Distant concentric curved vessel ceiling/floor vault ribs
        for k in range(5):
            cx = -hw + (k + 0.5) * (w / 5.0)
            for sign in (-1.0, 1.0):
                arc = []
                for i in range(21):
                    t = -1.0 + 2.0 * i / 20.0
                    ax = cx + t * 2.1
                    az = sign * (3.2 + 1.6 * (1.0 - t * t) + 0.35 * math.cos(t * math.pi))
                    arc.append((ax, az))
                add_periodic_wire(arc, "crimson_dim", 0.055, 0.8)
                add_periodic_wire([(x, z - sign * 0.08) for x, z in arc], "wet_spec_soft", 0.018, 0.6)

        # Capillary lattice filaments across deep background
        for k in range(4):
            pts = []
            z_base = -2.4 + k * 1.65
            for i in range(65):
                x = -hw + w * i / 64.0
                z = z_base + 0.36 * math.sin(math.tau * 2.0 * x / w + k * 1.4) + 0.14 * math.cos(math.tau * 4.0 * x / w)
                pts.append((x, z))
            add_periodic_wire(pts, "crimson_dim" if k % 2 == 0 else "amber_dim", 0.022, 0.5)

    elif seg_id == "s02_artery_tunnel":
        # Fast horizontal arterial pressure streaks + subtle bile-amber flow lines
        for k in range(14):
            z_base = -3.8 + 7.6 * det_hash(k, 41)
            seg_len = 2.4 + 3.2 * det_hash(k, 43)
            x0 = -hw + w * det_hash(k, 47)
            pts = []
            for i in range(13):
                t = i / 12.0
                x = x0 + t * seg_len
                z = z_base + 0.18 * math.sin(t * math.pi)
                pts.append((x, z))
            mat_k = "amber_dim" if k % 4 == 0 else "crimson_dim"
            add_periodic_wire(pts, mat_k, 0.022 + 0.016 * (k % 3 == 0), 0.65)

        # Distant recessed artery port halos
        for k in range(3):
            cx = -hw + (k + 0.5) * (w / 3.0)
            cz = -0.3 + 1.2 * math.sin(k * 2.1)
            outer = ellipse_pts(cx, cz, 1.35, 1.85, 28)
            inner = ellipse_pts(cx, cz, 0.92, 1.28, 24)
            add_periodic_plate(outer, "flesh_dark", 1.1)
            add_periodic_wire(outer, "crimson_dim", 0.036, 0.7)
            add_periodic_wire(inner, "amber_dim", 0.020, 0.55)

    else:
        # s03_heart_chamber: cavernous rhythmic cardiac chamber rings + warm deep glow
        for k in range(2):
            cx = -hw + (k + 0.5) * (w * 0.5)
            cz = -0.25
            for r_idx, (rx, rz, mk) in enumerate((
                (4.4, 3.6, "crimson_dim"),
                (3.1, 2.5, "crimson_glow"),
                (1.9, 1.5, "amber_dim"),
            )):
                ring = ellipse_pts(cx, cz, rx, rz, 36)
                add_periodic_wire(ring, mk, 0.032 - r_idx * 0.005, 0.8 - r_idx * 0.1)

        # Sweeping deep cardiac septum arches
        for k in range(4):
            cx = -hw + (k + 0.25) * (w * 0.25)
            arc = []
            for i in range(25):
                t = -1.0 + 2.0 * i / 24.0
                ax = cx + t * 2.8
                az = 4.6 - 2.2 * (1.0 - t * t) * (0.7 + 0.3 * (k % 2))
                arc.append((ax, az))
            add_periodic_wire(arc, "crimson_dim", 0.045, 0.65)

    # Bioluminescent suspended blood-cell motes across all 3 skies
    for k in range(26):
        mx = -hw + w * det_hash(k, 71 + len(seg_id))
        mz = -4.2 + 8.4 * det_hash(k, 79 + len(seg_id))
        rad = 0.045 + 0.055 * det_hash(k, 83)
        disc = ellipse_pts(mx, mz, rad * 1.25, rad, 12)
        mat_k = "amber_glow" if k % 5 == 0 else "crimson_glow"
        add_periodic_plate(disc, mat_k, 0.35)

    b.flush()
    cam = setup_camera_and_render(SKY_WIDTH_ART, ART_HEIGHT, SKY_WIDTH_WU, transparent=False)
    cam.location.x = 0.0

    with tempfile.TemporaryDirectory(prefix="l3-sky-") as tmpdir:
        raw_path = os.path.join(tmpdir, f"{seg_id}_sky.png")
        bpy.context.scene.render.filepath = raw_path
        bpy.ops.render.render(write_still=True)
        arr = load_image_array(raw_path)

    arr = finalize_seamless_opaque(arr)
    out_path = os.path.join(TRACK_OUT_DIR, seg_id, "sky.png")
    save_image_array(out_path, arr)
    print(f"[l3_track_a] wrote {out_path} ({arr.shape[1]}x{arr.shape[0]})", flush=True)
    return arr


# ---------------------------------------------------------------------------
# Continuous STRIP builders (far, mid, near) spanning s01 -> s02 -> s03
# ---------------------------------------------------------------------------
def build_far_panorama_geometry(b, x0, x1):
    """Far layer (factor 0.25): total span 2496 art px = 26.0 world units.
    s01: [0..8], s02: [8..16], s03: [16..24] (with 1.0 wu overlap margins).
    """
    cfg = STYLE["blood_render"]
    top_edge = HALF_H + 0.15
    bot_edge = -HALF_H - 0.15

    # Continuous distant vessel wall silhouette (top & bottom) smoothly evolving s01->s02->s03
    steps = 120
    xs = [x0 + (x1 - x0) * i / steps for i in range(steps + 1)]
    ceil_pts, floor_pts = [], []
    for x in xs:
        # s01: tight ribbed vessel; s02: artery tunnel; s03: cavernous heart expands
        heart_t = smoothstep(14.5, 18.0, x)
        rib = 0.24 * math.sin(x * 2.2) + 0.10 * math.cos(x * 4.7)
        c_z = 3.25 + 0.85 * heart_t + rib * (1.0 - 0.4 * heart_t) + 0.35 * math.sin(x * 0.55)
        f_z = -3.15 - 0.55 * heart_t + rib * 0.8 + 0.28 * math.cos(x * 0.65)
        ceil_pts.append((x, c_z))
        floor_pts.append((x, f_z))

    b.add_ribbon([(x, top_edge) for x in xs], ceil_pts, "flesh_dark", cfg["fill_y"])
    b.add_ribbon(floor_pts, [(x, bot_edge) for x in xs], "flesh_dark", cfg["fill_y"])
    b.add_wire([ceil_pts, floor_pts], "crimson_dim", 0.055, cfg["wire_y"])
    b.add_wire(
        [[(x, z + 0.09) for x, z in ceil_pts], [(x, z - 0.09) for x, z in floor_pts]],
        "wet_spec_soft",
        0.020,
        cfg["spec_y"],
    )

    # s01_vein_gate [-1..9]: distant ribbed crimson tunnel rings & pulsing veins
    for rx in np.arange(-0.6, 9.2, 1.25):
        arch_top = []
        arch_bot = []
        for i in range(15):
            t = -1.0 + 2.0 * i / 14.0
            ax = rx + 0.28 * math.sin(t * math.pi * 0.5)
            az = 3.6 - 0.95 * (1.0 - t * t)
            arch_top.append((ax, az))
            arch_bot.append((ax, -3.5 + 0.85 * (1.0 - t * t)))
        b.add_wire([arch_top, arch_bot], "crimson_dim", 0.048, cfg["sub_y"])
        # Pulsing vertical vein rib connecting upper/lower wall softly
        rib_curve = [
            (rx + 0.22 * math.sin(i * 0.55), -3.2 + 6.4 * i / 12.0)
            for i in range(13)
        ]
        b.add_wire([rib_curve], "flesh_mid", 0.075, cfg["fill_y"] + 0.06)
        b.add_wire([rib_curve], "crimson_dim", 0.022, cfg["wire_y"])
        # Bile-amber pulse node at rib midpoint
        node = ellipse_pts(rx + 0.14, 2.45 * (1 if int(rx * 2) % 2 == 0 else -1), 0.14, 0.18, 12)
        b.add_plate(node, "amber_dim", cfg["sub_y"])

    # s02_artery_tunnel [8..17]: distant branching artery mouths & valve silhouettes
    for idx, ax in enumerate(np.arange(8.8, 16.8, 2.4)):
        az = -0.6 + 1.35 * math.sin(idx * 1.7)
        rx, rz = 0.85 + 0.25 * (idx % 2), 1.25 + 0.25 * ((idx + 1) % 2)
        outer = ellipse_pts(ax, az, rx, rz, 24)
        inner = ellipse_pts(ax + 0.08, az, rx * 0.62, rz * 0.62, 20)
        b.add_plate(outer, "flesh_mid", cfg["mid_y"])
        b.add_plate(inner, "void_maroon", cfg["sub_y"])
        b.add_wire([closed(outer)], "crimson_glow", 0.036, cfg["wire_y"])
        b.add_wire([closed(inner)], "amber_dim", 0.024, cfg["spec_y"])
        # Wet crescent highlight on upper-left lip
        crescent = ellipse_pts(ax, az, rx * 0.92, rz * 0.92, 12, start=1.2, end=2.6)
        b.add_wire([crescent], "wet_spec_soft", 0.020, cfg["spec_y"])

    # s03_heart_chamber [16..26]: huge sweeping chamber septa & interwoven muscle fibres
    for idx, hx in enumerate(np.arange(16.8, 25.6, 2.8)):
        # Sweeping muscular vault pillars
        pillar_l = [(hx - 0.55, top_edge), (hx + 0.55, top_edge), (hx + 0.28, 1.4), (hx - 0.22, 1.4)]
        pillar_b = [(hx - 0.25, -1.6), (hx + 0.30, -1.6), (hx + 0.62, bot_edge), (hx - 0.58, bot_edge)]
        b.add_plate(pillar_l, "muscle_deep", cfg["mid_y"])
        b.add_plate(pillar_b, "muscle_deep", cfg["mid_y"])
        b.add_wire([closed(pillar_l), closed(pillar_b)], "crimson_dim", 0.032, cfg["wire_y"])
        # Diagonal trabeculae muscle cords
        cord_a = [(hx - 1.1, 3.8), (hx - 0.2, 1.5), (hx + 0.8, -1.4), (hx + 1.3, -3.7)]
        cord_b = [(hx + 1.1, 3.7), (hx + 0.3, 1.2), (hx - 0.7, -1.7), (hx - 1.2, -3.8)]
        b.add_wire([cord_a, cord_b], "muscle_band", 0.055, cfg["sub_y"])
        b.add_wire([cord_a], "crimson_dim", 0.018, cfg["wire_y"])
        if idx % 2 == 0:
            b.add_wire([cord_b], "amber_dim", 0.016, cfg["spec_y"])


def build_mid_panorama_geometry(b, x0, x1):
    """Mid layer (factor 0.50): total span 4800 art px = 50.0 world units.
    s01: [0..16], s02: [16..32], s03: [32..48] (with 1.0 wu overlap margins).
    """
    cfg = STYLE["blood_render"]
    top_edge = HALF_H + 0.15
    bot_edge = -HALF_H - 0.15

    # Continuous organic upper and lower walls (smooth transitions across seams)
    steps = 180
    xs = [x0 + (x1 - x0) * i / steps for i in range(steps + 1)]
    ceil_pts, floor_pts = [], []
    for x in xs:
        artery_t = smoothstep(13.5, 17.5, x)
        heart_t = smoothstep(30.5, 34.5, x)
        # s01 has tighter ribbed ceiling; s02 opens slightly; s03 opens into huge vaulted chambers
        c_base = 3.55 + 0.20 * artery_t + 0.65 * heart_t
        f_base = -3.45 - 0.15 * artery_t - 0.45 * heart_t
        c_wave = 0.28 * math.sin(x * 1.45) + 0.14 * math.cos(x * 3.1)
        f_wave = 0.24 * math.cos(x * 1.35) + 0.12 * math.sin(x * 2.8)
        ceil_pts.append((x, c_base + c_wave))
        floor_pts.append((x, f_base + f_wave))

    b.add_ribbon([(x, top_edge) for x in xs], ceil_pts, "flesh_dark", cfg["fill_y"])
    b.add_ribbon(floor_pts, [(x, bot_edge) for x in xs], "flesh_dark", cfg["fill_y"])
    b.add_wire([ceil_pts, floor_pts], "crimson_glow", 0.062, cfg["wire_y"])
    b.add_wire(
        [[(x, z + 0.12) for x, z in ceil_pts], [(x, z - 0.12) for x, z in floor_pts]],
        "wet_spec",
        0.022,
        cfg["spec_y"],
    )

    # --- s01_vein_gate [-1..17]: ribbed crimson arches + pulsing branching veins ---
    for idx, rx in enumerate(np.arange(-0.5, 17.2, 2.2)):
        # Upper and lower organic rib arches with wet tissue bases
        rib_u = [
            (rx - 0.72, top_edge),
            (rx + 0.72, top_edge),
            (rx + 0.44, 2.65 + 0.25 * math.sin(idx)),
            (rx, 2.15 + 0.22 * math.cos(idx)),
            (rx - 0.44, 2.65 + 0.25 * math.sin(idx)),
        ]
        rib_d = [
            (rx - 0.76, bot_edge),
            (rx + 0.76, bot_edge),
            (rx + 0.46, -2.55 - 0.22 * math.cos(idx)),
            (rx, -2.05 - 0.20 * math.sin(idx)),
            (rx - 0.46, -2.55 - 0.22 * math.cos(idx)),
        ]
        b.add_plate(rib_u, "flesh_mid", cfg["mid_y"])
        b.add_plate(rib_d, "flesh_mid", cfg["mid_y"])
        b.add_wire([closed(rib_u), closed(rib_d)], "crimson_glow", 0.044, cfg["wire_y"])
        # Glistening wet rim highlight along left facing curve
        b.add_wire([rib_u[3:5], rib_d[3:5]], "wet_spec", 0.020, cfg["spec_y"])

        # Pulsing veins branching off each rib into the upper/lower wall
        vein_u = [(rx, 2.3), (rx + 0.45, 3.0), (rx + 1.05, 3.45), (rx + 1.55, 4.15)]
        vein_d = [(rx, -2.2), (rx - 0.40, -2.9), (rx - 0.95, -3.5), (rx - 1.45, -4.1)]
        b.add_wire([vein_u, vein_d], "scarlet_pulse", 0.036, cfg["wire_y"])
        # Bile-amber pulsing gland node at rib tip
        if idx % 2 == 0:
            b.add_plate(ellipse_pts(rx, 2.35, 0.16, 0.20, 12), "amber_glow", cfg["spec_y"])
        else:
            b.add_plate(ellipse_pts(rx, -2.25, 0.16, 0.20, 12), "amber_glow", cfg["spec_y"])

    # --- s02_artery_tunnel [16..33]: branching arteries + bicuspid valves ---
    for idx, vx in enumerate(np.arange(16.8, 32.8, 3.6)):
        # Large branching artery mouth embedded in tunnel wall
        az = 1.75 if idx % 2 == 0 else -1.65
        rx, rz = 1.25, 1.05
        outer = ellipse_pts(vx, az, rx, rz, 28)
        mid_ring = ellipse_pts(vx + 0.08, az, rx * 0.78, rz * 0.78, 24)
        bore = ellipse_pts(vx + 0.14, az, rx * 0.50, rz * 0.50, 20)
        b.add_plate(outer, "flesh_wet", cfg["mid_y"])
        b.add_plate(mid_ring, "flesh_dark", cfg["sub_y"])
        b.add_plate(bore, "void_maroon", cfg["sub_y"] - 0.02)
        b.add_wire([closed(outer)], "crimson_glow", 0.052, cfg["wire_y"])
        b.add_wire([closed(mid_ring)], "amber_glow", 0.028, cfg["spec_y"])
        b.add_wire([ellipse_pts(vx, az, rx * 0.90, rz * 0.90, 12, 0.9, 2.5)], "wet_spec", 0.024, cfg["spec_y"])

        # Angled venous valve leaflets sweeping rightward with the blood flow
        v_top = [
            (vx - 1.4, top_edge),
            (vx - 0.5, top_edge),
            (vx + 0.65, 2.05),
            (vx + 0.15, 1.85),
            (vx - 0.85, 3.15),
        ]
        v_bot = [
            (vx - 1.4, bot_edge),
            (vx - 0.5, bot_edge),
            (vx + 0.65, -2.05),
            (vx + 0.15, -1.85),
            (vx - 0.85, -3.15),
        ]
        b.add_plate(v_top, "flesh_mid", cfg["mid_y"] - 0.02)
        b.add_plate(v_bot, "flesh_mid", cfg["mid_y"] - 0.02)
        b.add_wire([closed(v_top), closed(v_bot)], "crimson_glow", 0.040, cfg["wire_y"])
        b.add_wire([[v_top[2], v_top[3], v_top[4]], [v_bot[2], v_bot[3], v_bot[4]]], "amber_dim", 0.026, cfg["spec_y"])

    # --- s03_heart_chamber [32..49]: huge rhythmic chamber arches + muscle fibre bundles ---
    for idx, hx in enumerate(np.arange(32.8, 48.5, 4.4)):
        # Sweeping cavernous chamber arch framing a rhythmic atrium bay
        arch_outer = []
        arch_inner = []
        for i in range(19):
            t = -1.0 + 2.0 * i / 18.0
            ax = hx + t * 2.35
            arch_outer.append((ax, top_edge))
            arch_inner.append((ax, 2.35 + 1.55 * (1.0 - t * t)))
        b.add_ribbon(arch_outer, arch_inner, "muscle_deep", cfg["mid_y"])
        b.add_wire([arch_inner], "crimson_glow", 0.056, cfg["wire_y"])
        b.add_wire([[(x, z + 0.10) for x, z in arch_inner]], "wet_spec", 0.022, cfg["spec_y"])

        # Lower papillary muscle mound
        mound_top = []
        mound_bot = []
        for i in range(15):
            t = -1.0 + 2.0 * i / 14.0
            ax = hx + t * 2.10
            mound_top.append((ax, -2.45 - 1.25 * (t * t)))
            mound_bot.append((ax, bot_edge))
        b.add_ribbon(mound_top, mound_bot, "muscle_deep", cfg["mid_y"])
        b.add_wire([mound_top], "crimson_glow", 0.052, cfg["wire_y"])

        # Striated cardiac muscle fibres (chordae tendineae) spanning upper/lower chambers
        for f_idx in range(3):
            fx0 = hx - 1.3 + f_idx * 1.15
            fx1 = hx - 0.8 + f_idx * 0.95
            cord = [
                (fx0, 3.6),
                (fx0 + 0.25, 1.6),
                (fx1 - 0.15, -1.4),
                (fx1, -3.5),
            ]
            b.add_wire([cord], "muscle_band", 0.068, cfg["sub_y"])
            b.add_wire([cord], "crimson_dim" if f_idx != 1 else "amber_dim", 0.022, cfg["wire_y"])

        # Translucent stretched membrane web hanging inside each chamber arch
        web = [
            (hx - 1.5, 3.8),
            (hx + 1.5, 3.8),
            (hx + 0.9, 2.2),
            (hx, 1.75),
            (hx - 0.9, 2.3),
        ]
        b.add_plate(web, "membrane_soft", cfg["sub_y"] - 0.02)
        b.add_wire([[web[2], web[3], web[4]]], "wet_spec_soft", 0.018, cfg["spec_y"])


def build_near_panorama_geometry(b, x0, x1):
    """Near layer (factor 0.75): total span 7104 art px = 74.0 world units.
    s01: [0..24], s02: [24..48], s03: [48..72] (with 1.0 wu overlap margins).
    Heavy visceral framing at top and bottom with open transparent bullet lane in middle.
    """
    cfg = STYLE["blood_render"]
    top_edge = HALF_H + 0.20
    bot_edge = -HALF_H - 0.20

    # Continuous foreground ceiling & floor vascular walls across all 3 segments
    steps = 260
    xs = [x0 + (x1 - x0) * i / steps for i in range(steps + 1)]
    ceil_pts, floor_pts = [], []
    for x in xs:
        artery_t = smoothstep(21.5, 25.5, x)
        heart_t = smoothstep(46.0, 50.0, x)
        # Keep center lane wide open (z in [-3.4..+3.5])
        c_z = 4.10 + 0.15 * artery_t + 0.25 * heart_t + 0.22 * math.sin(x * 1.1) + 0.09 * math.cos(x * 2.9)
        # s02 lowers the floor into a glistening fast-flowing blood river
        f_z = -4.05 + 0.22 * artery_t * (1.0 - heart_t) + 0.18 * math.cos(x * 1.0) + 0.08 * math.sin(x * 2.6)
        ceil_pts.append((x, c_z))
        floor_pts.append((x, f_z))

    b.add_ribbon([(x, top_edge) for x in xs], ceil_pts, "flesh_dark", cfg["fill_y"])
    b.add_ribbon(floor_pts, [(x, bot_edge) for x in xs], "flesh_dark", cfg["fill_y"])
    b.add_wire([ceil_pts, floor_pts], "crimson_glow", 0.075, cfg["wire_y"])
    b.add_wire(
        [[(x, z + 0.11) for x, z in ceil_pts], [(x, z - 0.11) for x, z in floor_pts]],
        "wet_spec",
        0.026,
        cfg["spec_y"],
    )

    # --- s01_vein_gate [-1..25]: foreground vein-gate ribs, pulsing veins, blood pools & drips ---
    for idx, rx in enumerate(np.arange(0.2, 24.6, 3.0)):
        # Heavy ribbed foreground vascular collar at top & bottom
        c_rib = [
            (rx - 0.85, top_edge),
            (rx + 0.85, top_edge),
            (rx + 0.52, 3.35 + 0.22 * math.sin(idx * 1.3)),
            (rx, 2.95 + 0.18 * math.cos(idx)),
            (rx - 0.52, 3.35 + 0.22 * math.sin(idx * 1.3)),
        ]
        f_rib = [
            (rx - 0.88, bot_edge),
            (rx + 0.88, bot_edge),
            (rx + 0.55, -3.30 - 0.20 * math.cos(idx * 1.1)),
            (rx, -2.90 - 0.18 * math.sin(idx)),
            (rx - 0.55, -3.30 - 0.20 * math.cos(idx * 1.1)),
        ]
        b.add_plate(c_rib, "flesh_mid", cfg["mid_y"])
        b.add_plate(f_rib, "flesh_mid", cfg["mid_y"])
        b.add_wire([closed(c_rib), closed(f_rib)], "scarlet_pulse", 0.052, cfg["wire_y"])
        b.add_wire([c_rib[2:5], f_rib[2:5]], "wet_spec", 0.024, cfg["spec_y"])

        # Pulsing bioluminescent crimson vein & bile-amber gland along each rib
        b.add_wire([[(rx - 0.3, 4.6), (rx - 0.08, 3.85), (rx + 0.12, 3.15)]], "amber_glow", 0.032, cfg["fg_y"])
        b.add_wire([[(rx + 0.25, -4.6), (rx + 0.05, -3.8), (rx - 0.10, -3.10)]], "amber_glow", 0.030, cfg["fg_y"])

        # Hanging blood drips from ceiling ribs
        drip_len = 0.65 + 0.55 * det_hash(idx, 101)
        b.add_plate(droplet_poly(rx + 0.15, 3.15, drip_len, 0.22), "blood_river", cfg["sub_y"])
        b.add_wire(
            [[(rx + 0.10, 3.05), (rx + 0.10, 3.15 - drip_len * 0.7)]],
            "wet_spec",
            0.014,
            cfg["fg_y"],
        )

        # Shallow glistening blood pool in troughs between floor ribs
        pool = ellipse_pts(rx + 1.5, -4.18, 1.05, 0.28, 16)
        b.add_plate(pool, "blood_pool", cfg["sub_y"])
        b.add_wire([[(rx + 0.75, -4.08), (rx + 2.25, -4.08)]], "wet_spec", 0.020, cfg["fg_y"])

    # --- s02_artery_tunnel [23..49]: fast-flowing blood river along bottom, valves, splashes ---
    river_xs = [22.8 + (49.2 - 22.8) * i / 140.0 for i in range(141)]
    river_top = []
    river_crest = []
    for x in river_xs:
        fade_in = smoothstep(22.8, 25.2, x)
        fade_out = 1.0 - smoothstep(46.8, 49.2, x)
        amp = fade_in * fade_out
        surge = (
            0.30 * math.sin(x * 1.9)
            + 0.16 * math.sin(x * 4.3 + 0.8)
            + 0.08 * math.cos(x * 7.1)
        )
        rz = -3.72 + amp * (0.48 + surge)
        river_top.append((x, rz))
        river_crest.append((x, rz + 0.06))

    b.add_ribbon(river_top, [(x, bot_edge) for x in river_xs], "blood_river", cfg["mid_y"])
    b.add_wire([river_top], "scarlet_pulse", 0.072, cfg["wire_y"])
    b.add_wire([river_crest], "wet_spec", 0.028, cfg["fg_y"])

    # Fast horizontal flow streaks & bile-amber foam bubbles inside the blood river
    for k in range(38):
        fx = 24.0 + 23.5 * det_hash(k, 211)
        fz = -5.25 + 1.35 * det_hash(k, 217)
        flen = 0.85 + 1.65 * det_hash(k, 223)
        mat_k = "amber_glow" if k % 4 == 0 else "wet_spec_soft"
        b.add_wire([[(fx, fz), (fx + flen, fz + 0.06)]], mat_k, 0.026, cfg["spec_y"])
        if k % 3 == 0:
            bub = ellipse_pts(fx + flen * 0.5, fz + 0.25, 0.14, 0.11, 10)
            b.add_plate(bub, "amber_glow" if k % 6 == 0 else "wet_spec", cfg["fg_y"])

    # Overhead arterial valve flaps & dripping ceiling curtains in s02
    for idx, vx in enumerate(np.arange(25.2, 47.5, 4.2)):
        flap = [
            (vx - 1.1, top_edge),
            (vx + 0.4, top_edge),
            (vx + 1.25, 2.95 + 0.22 * math.sin(idx)),
            (vx + 0.72, 2.75 + 0.22 * math.sin(idx)),
            (vx - 0.55, 3.85),
        ]
        b.add_plate(flap, "flesh_wet", cfg["mid_y"])
        b.add_wire([closed(flap)], "crimson_glow", 0.050, cfg["wire_y"])
        b.add_wire([[flap[2], flap[3], flap[4]]], "amber_glow", 0.026, cfg["fg_y"])
        # Hanging blood droplets off valve tips
        for d in range(2):
            dx = vx + 0.55 + d * 0.45
            dlen = 0.60 + 0.45 * det_hash(idx * 3 + d, 251)
            b.add_plate(droplet_poly(dx, 2.95, dlen, 0.19), "blood_river", cfg["sub_y"])
            b.add_wire([[(dx - 0.04, 2.85), (dx - 0.04, 2.95 - dlen * 0.65)]], "wet_spec", 0.014, cfg["fg_y"])

    # --- s03_heart_chamber [47..73]: dripping membranes, muscle corners, blood pools ---
    for idx, hx in enumerate(np.arange(48.5, 72.5, 3.8)):
        # Heavy foreground muscular buttress at ceiling & floor
        c_mus = [
            (hx - 1.15, top_edge),
            (hx + 1.15, top_edge),
            (hx + 0.65, 3.45),
            (hx - 0.65, 3.45),
        ]
        f_mus = [
            (hx - 1.20, bot_edge),
            (hx + 1.20, bot_edge),
            (hx + 0.70, -3.40),
            (hx - 0.70, -3.40),
        ]
        b.add_plate(c_mus, "muscle_deep", cfg["mid_y"])
        b.add_plate(f_mus, "muscle_deep", cfg["mid_y"])
        b.add_wire([closed(c_mus), closed(f_mus)], "crimson_glow", 0.052, cfg["wire_y"])

        # Translucent dripping membrane curtain slung between cardiac buttresses
        mx0 = hx + 0.55
        mx1 = hx + 3.25
        m_mid = 0.5 * (mx0 + mx1)
        sag_z = 2.65 + 0.35 * det_hash(idx, 307)
        membrane = [
            (mx0, 4.15),
            (mx1, 4.15),
            (mx1 - 0.25, 3.25),
            (m_mid + 0.45, sag_z + 0.18),
            (m_mid, sag_z),
            (m_mid - 0.45, sag_z + 0.18),
            (mx0 + 0.25, 3.25),
        ]
        b.add_plate(membrane, "membrane_soft", cfg["sub_y"])
        b.add_wire([membrane[2:]], "scarlet_pulse", 0.032, cfg["wire_y"])
        b.add_wire([membrane[3:6]], "wet_spec", 0.018, cfg["fg_y"])

        # Dripping blood beads falling from membrane sag point
        dlen = 0.75 + 0.50 * det_hash(idx, 313)
        b.add_plate(droplet_poly(m_mid, sag_z + 0.05, dlen, 0.22), "blood_river", cfg["sub_y"] - 0.02)
        b.add_plate(ellipse_pts(m_mid, sag_z - dlen - 0.45, 0.10, 0.15, 10), "amber_glow" if idx % 2 == 0 else "scarlet_pulse", cfg["fg_y"])

        # Deep glistening blood pool along bottom chamber floor
        pool = ellipse_pts(m_mid, -4.10, 1.35, 0.34, 18)
        b.add_plate(pool, "blood_pool", cfg["sub_y"])
        b.add_wire([[(m_mid - 0.95, -3.96), (m_mid + 0.95, -3.96)]], "wet_spec", 0.024, cfg["fg_y"])
        b.add_wire([[(m_mid - 0.55, -4.18), (m_mid + 0.55, -4.18)]], "amber_glow", 0.020, cfg["spec_y"])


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

    with tempfile.TemporaryDirectory(prefix=f"l3-{layer_name}-") as tmpdir:
        tile_path = os.path.join(tmpdir, "tile.png")
        bpy.context.scene.render.filepath = tile_path
        for t in range(tile_count):
            cx = pano_start_x + (t + 0.5) * tile_core_x
            cam.location.x = cx
            print(f"[l3_track_a] rendering {layer_name} tile {t + 1}/{tile_count} (cx={cx:.2f})", flush=True)
            bpy.ops.render.render(write_still=True)
            tile_arr = load_image_array(tile_path)
            core = tile_arr[:, TILE_BLEED_PX:TILE_BLEED_PX + tile_core_w, :]
            x_dst = t * tile_core_w
            pano_f[:, x_dst:x_dst + tile_core_w, :] = core

    if layer_name in ("far", "mid"):
        cap_bullet_lane_value(pano_f, LANE_VAL_CAP)

    # Quantize panorama once so overlapping 192px seams are byte-for-byte identical
    pano_u8 = np.clip(np.round(pano_f * 255.0), 0, 255).astype(np.uint8)
    chunks = {}
    for i, (seg_id, _biome) in enumerate(SEGMENTS):
        sx = i * step_art
        chunk_u8 = pano_u8[:, sx:sx + chunk_w, :]
        chunk_f = chunk_u8.astype(np.float32) / 255.0
        out_path = os.path.join(TRACK_OUT_DIR, seg_id, f"{layer_name}.png")
        save_image_array(out_path, chunk_f)
        chunks[seg_id] = chunk_f
        print(f"[l3_track_a] wrote {out_path} ({chunk_w}x{ART_HEIGHT})", flush=True)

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
    """1920x1080 sheet: 3 columns (s01..s03) x 5 rows (sky, far, mid, near, composite)."""
    sh = STYLE["sheet"]
    width, height = sh["width"], sh["height"]
    margin = sh["margin"]
    gap_x = sh["gap_x"]
    gap_y = sh["gap_y"]

    canvas = np.zeros((height, width, 4), dtype=np.float32)
    top_col = np.array((0.035, 0.005, 0.010), dtype=np.float32)
    bot_col = np.array((0.010, 0.002, 0.004), dtype=np.float32)
    t = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    canvas[..., :3] = bot_col * (1.0 - t) + top_col * t
    canvas[..., 3] = 1.0

    # Subtle checker grid so transparent layer regions read clearly
    for yy in range(0, height, 32):
        canvas[yy:yy + 1, :, :3] += np.array((0.025, 0.004, 0.008), dtype=np.float32)
    for xx in range(0, width, 32):
        canvas[:, xx:xx + 1, :3] += np.array((0.025, 0.004, 0.008), dtype=np.float32)

    cols = len(SEGMENTS)
    rows = 5  # sky, far, mid, near, stacked composite
    cell_w = (width - 2 * margin - (cols - 1) * gap_x) // cols
    cell_h = (height - 2 * margin - (rows - 1) * gap_y) // rows

    row_order = ("sky", "far", "mid", "near", "composite")
    row_accents = {
        "sky": (0.65, 0.05, 0.14, 1.0),
        "far": (0.80, 0.08, 0.18, 1.0),
        "mid": (0.95, 0.12, 0.22, 1.0),
        "near": (1.00, 0.54, 0.06, 1.0),
        "composite": (1.00, 0.72, 0.76, 1.0),
    }

    for r_idx, row_key in enumerate(row_order):
        # Row 0 at top of image (highest y in Blender bottom-up coordinates)
        y_pos = height - margin - (r_idx + 1) * cell_h - r_idx * gap_y
        accent = row_accents[row_key]
        for c_idx, (seg_id, _biome) in enumerate(SEGMENTS):
            x_pos = margin + c_idx * (cell_w + gap_x)
            draw_rect(canvas, x_pos - 2, y_pos - 2, x_pos + cell_w + 2, y_pos + cell_h + 2, (0.015, 0.003, 0.006, 0.92))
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
    print(f"[l3_track_a] wrote {sheet_path} ({width}x{height})", flush=True)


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
    print(f"[l3_track_a] complete in {time.time() - t0:.1f}s", flush=True)


BUILDERS = {
    "all": build_all,
}


def main():
    BUILDERS["all"]()


if __name__ == "__main__":
    main()
