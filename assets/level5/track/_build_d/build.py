"""Procedural Level 5 (HIVE FORGE) track parallax builder — segments 7 to 8 (ART-L5D).

Renders full-length horizontal parallax layers (sky, far, mid, near) for:
  - s07_chrome_gullet (a chrome gullet of ribbed throat plates and steam)
  - s08_core_arena    (boss arena: open forge-heart chamber with a giant core socket)

Biomechanical world: ribbed bone and wet sinew fused with chrome pistons,
steam vents, oxidised copper, and green-amber glow, built to sit cleanly
behind the neon protagonist ship and cyan/magenta projectiles.

Same sizes, scroll factors, and layer roles as assets/level3/track/:
  - sky  (0.10, LOOP)  : 1920x1080 opaque seamless horizontal loop tile
  - far  (0.25, STRIP) : 960x1080  (s08_core_arena: 2400x1080) RGBA transparent
  - mid  (0.50, STRIP) : 1728x1080 (s08_core_arena: 2688x1080) RGBA transparent
  - near (0.75, STRIP) : 2496x1080 (s08_core_arena: 2976x1080) RGBA transparent

Each STRIP layer is rendered as one continuous panorama across s07 -> s08
and sliced with 192 art px (2 * 96 px) pixel-identical overlap between
consecutive segments.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level5/track/_build_d/build.py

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
BUILD_OUT_DIR = os.path.join(TRACK_OUT_DIR, "_build_d") if ENV_OUT else SCRIPT_DIR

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
SKY_WIDTH_WU = SKY_WIDTH_ART / PX_PER_UNIT  # 20.0 world units
GLARE_BLEED_PX = 192  # 2.0 world units per side for seamless Fog Glow
SEAM_BLEND_PX = 24

LANE_Y_TOP = 180   # 120 logical * 1.5
LANE_Y_BOT = 900   # 600 logical * 1.5
LANE_VAL_CAP = 0.62  # keeps combat lane readable for neon ship & shots

# Top-row clearance so STRIP layers remain transparent at y=0 (rows[0])
CEIL_TOP_Z = HALF_H - 0.34  # 5.285 wu -> ~32 art px clear sky margin at top
BOT_EDGE_Z = -HALF_H - 0.15

SEGMENTS = (
    ("s07_chrome_gullet", "chrome_gullet"),
    ("s08_core_arena", "core_arena"),
)

LAYERS = ("sky", "far", "mid", "near")

LAYER_SPECS = {
    "far": {"factor": 0.25, "tiles": 2},
    "mid": {"factor": 0.50, "tiles": 3},
    "near": {"factor": 0.75, "tiles": 3},
}


def strip_geometry(factor):
    """Return (step_art, chunk_w, last_chunk_w, pano_w) for 2 segments ending in boss arena."""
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
    for i, (seg_id, _biome) in enumerate(SEGMENTS)
}

STYLE = copy.deepcopy(neon_style.STYLE)
STYLE.update({
    "forge_palette": {
        # Dark biomechanical shadow, sinew, and bone
        "void_iron": (0.014, 0.017, 0.019, 1.0),
        "sinew_dark": (0.052, 0.022, 0.026, 1.0),
        "sinew_wet": (0.115, 0.044, 0.046, 1.0),
        "sinew_spec": (0.420, 0.195, 0.190, 1.0),
        "bone_shadow": (0.095, 0.088, 0.070, 1.0),
        "bone_ivory": (0.215, 0.198, 0.152, 1.0),
        "bone_rim": (0.440, 0.400, 0.305, 1.0),
        # Chrome throat plates & pistons
        "chrome_dark": (0.068, 0.082, 0.092, 1.0),
        "chrome_mid": (0.155, 0.182, 0.205, 1.0),
        "chrome_spec": (0.560, 0.650, 0.700, 1.0),
        # Oxidised copper & tarnished bronze
        "copper_dark": (0.088, 0.048, 0.028, 1.0),
        "copper_ox": (0.048, 0.140, 0.120, 1.0),
        "copper_bright": (0.245, 0.128, 0.062, 1.0),
        # Green-amber biomechanical glow
        "bio_green_dim": (0.090, 0.340, 0.135, 1.0),
        "bio_green_glow": (0.260, 0.880, 0.320, 1.0),
        "amber_dim": (0.340, 0.200, 0.028, 1.0),
        "amber_glow": (0.940, 0.560, 0.075, 1.0),
        # Steam & atmospheric haze
        "steam_cool": (0.280, 0.380, 0.350, 1.0),
        "steam_warm": (0.400, 0.310, 0.180, 1.0),
    },
    "sky_biomes": {
        "s07_chrome_gullet": {
            "bottom": (0.030, 0.024, 0.015, 1.0),
            "horizon": (0.090, 0.070, 0.028, 1.0),
            "mid": (0.022, 0.042, 0.036, 1.0),
            "top": (0.008, 0.014, 0.013, 1.0),
        },
        "s08_core_arena": {
            "bottom": (0.038, 0.026, 0.015, 1.0),
            "horizon": (0.115, 0.084, 0.026, 1.0),
            "mid": (0.026, 0.046, 0.034, 1.0),
            "top": (0.009, 0.015, 0.012, 1.0),
        },
    },
    "forge_render": {
        "samples": 2,
        "glare_threshold": 0.54,
        "glare_mix": -0.26,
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
        "gap_x": 20,
        "gap_y": 10,
    },
})


def fpal(name):
    return STYLE["forge_palette"][name]


def det_hash(n, seed=53):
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


def steam_plume_poly(x0, z0, dx, dz, w0, w1):
    """Tapered expanding steam plume polygon from nozzle (x0, z0) along (dx, dz)."""
    length = math.hypot(dx, dz)
    if length < 1e-4:
        return rect(x0 - w0, x0 + w0, z0, z0 + w1)
    nx, nz = -dz / length, dx / length
    xm, zm = x0 + dx * 0.55, z0 + dz * 0.55
    x1, z1 = x0 + dx, z0 + dz
    wm = 0.5 * (w0 + w1) * 1.15
    return [
        (x0 - nx * w0, z0 - nz * w0),
        (xm - nx * wm, zm - nz * wm),
        (x1 - nx * w1, z1 - nz * w1),
        (x1 + nx * w1, z1 + nz * w1),
        (xm + nx * wm, zm + nz * wm),
        (x0 + nx * w0, z0 + nz * w0),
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
    """Vertical linear gradient material in world Z across [-HALF_H, +HALF_H]."""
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
    """Biomechanical Hive Forge material library: chrome, bone, wet sinew, copper, glow."""
    s = intensity_scale
    return {
        "void_iron": emission_material("void_iron", fpal("void_iron"), 0.95),
        "sinew_dark": emission_material("sinew_dark", fpal("sinew_dark"), 0.95),
        "sinew_wet": emission_material("sinew_wet", fpal("sinew_wet"), 1.05 * s),
        "sinew_spec": emission_material("sinew_spec", fpal("sinew_spec"), 1.25 * s),
        "bone_shadow": emission_material("bone_shadow", fpal("bone_shadow"), 0.95),
        "bone_ivory": emission_material("bone_ivory", fpal("bone_ivory"), 1.05 * s),
        "bone_rim": emission_material("bone_rim", fpal("bone_rim"), 1.30 * s),
        "chrome_dark": emission_material("chrome_dark", fpal("chrome_dark"), 0.95),
        "chrome_mid": emission_material("chrome_mid", fpal("chrome_mid"), 1.05 * s),
        "chrome_spec": emission_material("chrome_spec", fpal("chrome_spec"), 1.65 * s),
        "copper_dark": emission_material("copper_dark", fpal("copper_dark"), 0.95),
        "copper_ox": emission_material("copper_ox", fpal("copper_ox"), 1.05 * s),
        "copper_bright": emission_material("copper_bright", fpal("copper_bright"), 1.25 * s),
        "bio_green_dim": emission_material("bio_green_dim", fpal("bio_green_dim"), 1.15 * s),
        "bio_green_glow": emission_material("bio_green_glow", fpal("bio_green_glow"), 2.15 * s),
        "amber_dim": emission_material("amber_dim", fpal("amber_dim"), 1.15 * s),
        "amber_glow": emission_material("amber_glow", fpal("amber_glow"), 2.25 * s),
        "steam_soft": alpha_emission_material("steam_soft", fpal("steam_cool"), 0.22, 0.95 * s),
        "steam_dense": alpha_emission_material("steam_dense", fpal("steam_cool"), 0.34, 1.05 * s),
        "steam_warm": alpha_emission_material("steam_warm", fpal("steam_warm"), 0.24, 1.00 * s),
        "haze_green": alpha_emission_material("haze_green", fpal("bio_green_dim"), 0.18, 0.90 * s),
        "haze_amber": alpha_emission_material("haze_amber", fpal("amber_dim"), 0.20, 0.95 * s),
    }


class MeshBatcher:
    """Batches 2D plates, ribbons, and beveled polylines into minimal Blender objects."""

    def __init__(self, mats):
        self.mats = mats
        self.plates = {}
        self.wires = {}

    def add_plate(self, outline, mat_key, y=None):
        yy = STYLE["forge_render"]["fill_y"] if y is None else y
        key = (mat_key, round(yy, 3))
        verts, faces = self.plates.setdefault(key, ([], []))
        base = len(verts)
        for x, z in outline:
            verts.append((float(x), float(yy), float(z)))
        faces.append(tuple(range(base, base + len(outline))))

    def add_ribbon(self, top_pts, bot_pts, mat_key, y=None):
        """Fill a quad strip between two polylines of equal length."""
        if len(top_pts) < 2 or len(top_pts) != len(bot_pts):
            return
        yy = STYLE["forge_render"]["fill_y"] if y is None else y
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
        yy = STYLE["forge_render"]["wire_y"] if y is None else y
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
    cam_data = bpy.data.cameras.new("forge_ortho_cam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = ortho_width
    cam_data.clip_start = 0.01
    cam_data.clip_end = 100.0
    cam = bpy.data.objects.new("forge_ortho_cam", cam_data)
    bpy.context.collection.objects.link(cam)
    cam.location = (0.0, -STYLE["camera"]["distance"], 0.0)
    direction = Vector((0.0, 0.0, 0.0)) - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam

    scene.render.engine = STYLE["render"]["engine"]
    scene.eevee.taa_render_samples = STYLE["forge_render"]["samples"]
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
        glare.threshold = STYLE["forge_render"]["glare_threshold"]
        glare.size = STYLE["render"]["glare_size"]
        glare.mix = STYLE["forge_render"]["glare_mix"]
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
# Reusable biomechanical motif helpers
# ---------------------------------------------------------------------------
def add_piston_assembly(b, x, z_base, z_head, radius, mat_body, mat_rod, mat_collar, y_base):
    """Draw a vertical chrome hydraulic piston with oxidised-copper collar and specular edge."""
    z_lo, z_hi = (z_base, z_head) if z_base < z_head else (z_head, z_base)
    z_mid = z_base + (z_head - z_base) * 0.56
    # Outer cylinder barrel from z_base to z_mid
    barrel_lo, barrel_hi = min(z_base, z_mid), max(z_base, z_mid)
    b.add_plate(rect(x - radius, x + radius, barrel_lo, barrel_hi), mat_body, y_base)
    # Inner chrome piston rod from z_mid to z_head
    rod_r = radius * 0.48
    rod_lo, rod_hi = min(z_mid, z_head), max(z_mid, z_head)
    b.add_plate(rect(x - rod_r, x + rod_r, rod_lo, rod_hi), mat_rod, y_base - 0.04)
    # Oxidised copper gland collar at seal junction
    collar_h = max(0.14, radius * 0.55)
    b.add_plate(
        rect(x - radius * 1.24, x + radius * 1.24, z_mid - collar_h * 0.5, z_mid + collar_h * 0.5),
        mat_collar,
        y_base - 0.08,
    )
    # Crisp chrome specular highlight along left flank
    b.add_wire([[(x - rod_r * 0.55, rod_lo), (x - rod_r * 0.55, rod_hi)]], "chrome_spec", radius * 0.10, y_base - 0.14)
    b.add_wire([[(x - radius * 0.72, barrel_lo), (x - radius * 0.72, barrel_hi)]], "chrome_spec", radius * 0.12, y_base - 0.12)
    # Cap plate at piston head
    b.add_plate(rect(x - radius * 1.05, x + radius * 1.05, z_lo, z_lo + 0.16), mat_collar, y_base - 0.08)
    b.add_plate(rect(x - radius * 1.05, x + radius * 1.05, z_hi - 0.16, z_hi), mat_collar, y_base - 0.08)


def add_throat_plate(b, cx, z_root, z_tip, half_w, is_top, y_base):
    """Curved overlapping chrome throat plate backed by ribbed bone and wet sinew."""
    s = -1.0 if is_top else 1.0
    # Outer chrome chevron armor plate
    plate = [
        (cx - half_w, z_root),
        (cx + half_w, z_root),
        (cx + half_w * 0.78, z_root + s * abs(z_tip - z_root) * 0.62),
        (cx + half_w * 0.22, z_tip),
        (cx - half_w * 0.55, z_tip + s * -0.18),
        (cx - half_w * 0.92, z_root + s * abs(z_tip - z_root) * 0.55),
    ]
    b.add_plate(plate, "chrome_mid", y_base)
    # Recessed wet sinew muscle band nestled beneath the throat plate
    sinew = [
        (cx - half_w * 0.85, z_root),
        (cx + half_w * 0.85, z_root),
        (cx + half_w * 0.55, z_root + s * abs(z_tip - z_root) * 0.36),
        (cx - half_w * 0.55, z_root + s * abs(z_tip - z_root) * 0.36),
    ]
    b.add_plate(sinew, "sinew_wet", y_base - 0.03)
    # Ribbed bone flange along leading edge
    bone_rib = [
        (cx - half_w * 0.92, z_root + s * abs(z_tip - z_root) * 0.55),
        (cx - half_w * 0.55, z_tip + s * -0.18),
        (cx + half_w * 0.22, z_tip),
    ]
    b.add_wire([bone_rib], "bone_ivory", 0.065, y_base - 0.07)
    b.add_wire([closed(plate)], "chrome_dark", 0.036, y_base - 0.09)
    # Specular bevel along leading throat edge
    b.add_wire([[plate[3], plate[4], plate[5]]], "chrome_spec", 0.022, y_base - 0.14)


# ---------------------------------------------------------------------------
# SKY layer builders (1920x1080 opaque seamless LOOP tiles)
# ---------------------------------------------------------------------------
def add_sky_backing(seg_id):
    mat = sky_gradient_material(f"sky_grad_{seg_id}", STYLE["sky_biomes"][seg_id])
    mesh = bpy.data.meshes.new(f"sky_plane_{seg_id}")
    w = SKY_WIDTH_WU * 0.5 + 2.5
    h = HALF_H + 0.4
    verts = [(-w, 2.0, -h), (w, 2.0, -h), (w, 2.0, h), (-w, 2.0, h)]
    mesh.from_pydata(verts, [], [(0, 1, 2, 3)])
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(f"sky_plane_{seg_id}", mesh)
    bpy.context.collection.objects.link(obj)


def build_sky_tile(seg_id):
    """Build one periodic 20-unit wide sky scene for a Hive Forge segment."""
    reset_scene()
    add_sky_backing(seg_id)
    mats = make_materials(intensity_scale=0.60)
    b = MeshBatcher(mats)
    w = SKY_WIDTH_WU
    hw = w * 0.5

    def add_periodic_wire(pts, mat_key, radius, y):
        for shift in (-w, 0.0, w):
            shifted = [(x + shift, z) for x, z in pts]
            if max(p[0] for p in shifted) >= -hw - 2.5 and min(p[0] for p in shifted) <= hw + 2.5:
                b.add_wire([shifted], mat_key, radius, y)

    def add_periodic_plate(pts, mat_key, y):
        for shift in (-w, 0.0, w):
            shifted = [(x + shift, z) for x, z in pts]
            if max(p[0] for p in shifted) >= -hw - 2.5 and min(p[0] for p in shifted) <= hw + 2.5:
                b.add_plate(shifted, mat_key, y)

    # Continuous forge-horizon green-amber haze bands (consistent horizon_z = -1.1)
    for band_idx, (z0, z1, mat_k) in enumerate((
        (-2.2, -0.5, "haze_amber"),
        (-1.2, 0.6, "haze_green"),
        (2.4, 4.3, "steam_soft"),
    )):
        pts_top, pts_bot = [], []
        for i in range(65):
            x = -hw - 2.2 + (w + 4.4) * i / 64.0
            wave = 0.20 * math.sin(math.tau * 2.0 * x / w + band_idx * 1.4)
            pts_top.append((x, z1 + wave))
            pts_bot.append((x, z0 + wave * 0.75))
        b.add_ribbon(pts_top, pts_bot, mat_k, 1.30 - band_idx * 0.12)

    if seg_id == "s07_chrome_gullet":
        # Distant concentric chrome-and-bone throat arches receding into steam
        for k in range(5):
            cx = -hw + (k + 0.5) * (w / 5.0)
            for sign in (-1.0, 1.0):
                arc = []
                for i in range(19):
                    t = -1.0 + 2.0 * i / 18.0
                    ax = cx + t * 2.05
                    az = sign * (3.0 + 1.65 * (1.0 - t * t))
                    arc.append((ax, az))
                add_periodic_wire(arc, "chrome_dark", 0.075, 0.90)
                add_periodic_wire([(x, z - sign * 0.08) for x, z in arc], "copper_ox", 0.028, 0.72)

        # Horizontal green-amber biomechanical conduit lines + steam streaks
        for k in range(6):
            z_base = -2.8 + k * 1.12
            pts = []
            for i in range(65):
                x = -hw + w * i / 64.0
                z = z_base + 0.22 * math.sin(math.tau * 2.0 * x / w + k * 1.1)
                pts.append((x, z))
            mk = "bio_green_dim" if k % 2 == 0 else "amber_dim"
            add_periodic_wire(pts, mk, 0.022, 0.60)

        # Soft angled steam vents in deep background
        for k in range(4):
            sx = -hw + (k + 0.35) * (w / 4.0)
            plume = steam_plume_poly(sx, -3.4, 1.8, 3.6, 0.25, 1.15)
            add_periodic_plate(plume, "steam_soft", 0.95)

    else:
        # s08_core_arena: vast forge-heart vaulted dome rings + radial socket halo
        for k in range(2):
            cx = -hw + (k + 0.5) * (w * 0.5)
            cz = -0.35
            for r_idx, (rx, rz, mk) in enumerate((
                (4.6, 3.7, "copper_ox"),
                (3.3, 2.6, "bio_green_dim"),
                (2.1, 1.65, "amber_dim"),
            )):
                ring = ellipse_pts(cx, cz, rx, rz, 36)
                add_periodic_wire(ring, mk, 0.036 - r_idx * 0.006, 0.85 - r_idx * 0.1)

        # Sweeping forge cathedral vault struts
        for k in range(4):
            cx = -hw + (k + 0.25) * (w * 0.25)
            arc = []
            for i in range(23):
                t = -1.0 + 2.0 * i / 22.0
                ax = cx + t * 2.75
                az = 4.75 - 2.15 * (1.0 - t * t) * (0.75 + 0.25 * (k % 2))
                arc.append((ax, az))
            add_periodic_wire(arc, "copper_dark", 0.055, 0.72)
            add_periodic_wire([(x, z - 0.07) for x, z in arc], "amber_dim", 0.018, 0.60)

    # Floating furnace embers & green-amber bioluminescent spores
    for k in range(28):
        mx = -hw + w * det_hash(k, 89 + len(seg_id))
        mz = -4.0 + 8.0 * det_hash(k, 97 + len(seg_id))
        rad = 0.040 + 0.048 * det_hash(k, 103)
        disc = ellipse_pts(mx, mz, rad * 1.25, rad, 12)
        mat_k = "amber_glow" if k % 3 != 0 else "bio_green_glow"
        add_periodic_plate(disc, mat_k, 0.35)

    b.flush()
    render_w = SKY_WIDTH_ART + 2 * GLARE_BLEED_PX
    render_wu = render_w / PX_PER_UNIT
    cam = setup_camera_and_render(render_w, ART_HEIGHT, render_wu, transparent=False)
    cam.location.x = 0.0

    with tempfile.TemporaryDirectory(prefix="l5-sky-") as tmpdir:
        raw_path = os.path.join(tmpdir, f"{seg_id}_sky.png")
        bpy.context.scene.render.filepath = raw_path
        bpy.ops.render.render(write_still=True)
        arr = load_image_array(raw_path)

    arr = arr[:, GLARE_BLEED_PX:GLARE_BLEED_PX + SKY_WIDTH_ART, :]
    arr = finalize_seamless_opaque(arr)
    out_path = os.path.join(TRACK_OUT_DIR, seg_id, "sky.png")
    save_image_array(out_path, arr)
    print(f"[l5_track_d] wrote {out_path} ({arr.shape[1]}x{arr.shape[0]})", flush=True)
    return arr


# ---------------------------------------------------------------------------
# Continuous STRIP builders (far, mid, near) spanning s07 -> s08
# ---------------------------------------------------------------------------
def build_far_panorama_geometry(b, x0, x1):
    """Far layer (factor 0.25): total span 3168 art px = 33.0 world units.
    s07_chrome_gullet: [0..8], s08_core_arena: [8..31] (parked arena view ~[11..31]).
    """
    cfg = STYLE["forge_render"]

    # Continuous biomechanical cavern floor & upper vault smoothly opening s07 -> s08
    steps = 140
    xs = [x0 + (x1 - x0) * i / steps for i in range(steps + 1)]
    ceil_pts, floor_pts = [], []
    for x in xs:
        arena_t = smoothstep(7.0, 11.5, x)
        rib = 0.18 * math.sin(x * 2.1) + 0.08 * math.cos(x * 4.5)
        c_z = 3.15 + 1.05 * arena_t + rib * (1.0 - 0.55 * arena_t)
        f_z = -3.05 - 0.70 * arena_t + rib * 0.7 + 0.22 * math.cos(x * 0.55)
        ceil_pts.append((x, min(c_z, CEIL_TOP_Z - 0.25)))
        floor_pts.append((x, f_z))

    b.add_ribbon([(x, CEIL_TOP_Z) for x in xs], ceil_pts, "void_iron", cfg["fill_y"])
    b.add_ribbon(floor_pts, [(x, BOT_EDGE_Z) for x in xs], "void_iron", cfg["fill_y"])
    b.add_wire([ceil_pts, floor_pts], "copper_ox", 0.052, cfg["wire_y"])
    b.add_wire(
        [[(x, z - 0.08) for x, z in ceil_pts], [(x, z + 0.08) for x, z in floor_pts]],
        "chrome_spec",
        0.018,
        cfg["spec_y"],
    )

    # --- s07_chrome_gullet [-1..9.5]: ribbed chrome throat rings, pistons, steam ---
    for idx, rx in enumerate(np.arange(-0.6, 9.6, 1.35)):
        # Distant ribbed bone + chrome throat arch
        arch_u = [(rx - 0.42, CEIL_TOP_Z), (rx + 0.42, CEIL_TOP_Z), (rx + 0.26, 2.35), (rx - 0.22, 2.55)]
        arch_d = [(rx - 0.46, BOT_EDGE_Z), (rx + 0.46, BOT_EDGE_Z), (rx + 0.28, -2.30), (rx - 0.24, -2.50)]
        b.add_plate(arch_u, "chrome_dark", cfg["mid_y"])
        b.add_plate(arch_d, "chrome_dark", cfg["mid_y"])
        b.add_wire([closed(arch_u), closed(arch_d)], "bone_ivory", 0.036, cfg["wire_y"])
        # Vertical hydraulic piston strut behind every other throat ring
        if idx % 2 == 0:
            add_piston_assembly(b, rx + 0.62, -3.5, 3.4, 0.16, "chrome_dark", "chrome_mid", "copper_ox", cfg["mid_y"] + 0.04)
        else:
            # Diagonal steam plume rising from lower gullet vent
            plume = steam_plume_poly(rx + 0.4, -3.2, 0.85, 2.8, 0.14, 0.72)
            b.add_plate(plume, "steam_soft", cfg["sub_y"])
        # Green-amber conduit node
        node = ellipse_pts(rx, 2.65 if idx % 2 == 0 else -2.60, 0.12, 0.15, 12)
        b.add_plate(node, "bio_green_dim" if idx % 2 == 0 else "amber_dim", cfg["spec_y"])

    # --- s08_core_arena [9..32]: vast forge-heart dome + GIANT CORE SOCKET ---
    # Centered around socket_x = 20.5 (inside parked boss view [11..31] and centered in s08 [8..31])
    socket_x = 20.5
    socket_z = 0.05

    # Vaulted cathedral forge buttresses flanking the core socket
    for bx in (11.5, 14.5, 26.5, 29.5):
        # Upper and lower oxidised copper & bone rib piers
        pier_u = [(bx - 0.65, CEIL_TOP_Z), (bx + 0.65, CEIL_TOP_Z), (bx + 0.32, 1.75), (bx - 0.32, 1.75)]
        pier_d = [(bx - 0.68, BOT_EDGE_Z), (bx + 0.68, BOT_EDGE_Z), (bx + 0.34, -1.85), (bx - 0.34, -1.85)]
        b.add_plate(pier_u, "copper_dark", cfg["mid_y"])
        b.add_plate(pier_d, "copper_dark", cfg["mid_y"])
        b.add_wire([closed(pier_u), closed(pier_d)], "copper_ox", 0.042, cfg["wire_y"])
        # Wet sinew tension tendons angled toward the central socket
        dir_s = 1.0 if bx < socket_x else -1.0
        tendon_u = [(bx, 3.6), (bx + dir_s * 1.4, 2.1), (bx + dir_s * 2.8, 1.2)]
        tendon_d = [(bx, -3.5), (bx + dir_s * 1.4, -2.0), (bx + dir_s * 2.8, -1.1)]
        b.add_wire([tendon_u, tendon_d], "sinew_wet", 0.075, cfg["sub_y"])
        b.add_wire([tendon_u], "bio_green_dim", 0.022, cfg["wire_y"])
        b.add_wire([tendon_d], "amber_dim", 0.022, cfg["wire_y"])

    # Giant Forge-Heart Core Socket (concentric biomechanical socket rings + locking jaws)
    outer_ring = ellipse_pts(socket_x, socket_z, 4.10, 3.55, 44)
    copper_ring = ellipse_pts(socket_x, socket_z, 3.45, 2.98, 40)
    chrome_ring = ellipse_pts(socket_x, socket_z, 2.75, 2.38, 36)
    socket_well = ellipse_pts(socket_x, socket_z, 2.05, 1.78, 32)
    inner_glow = ellipse_pts(socket_x, socket_z, 1.15, 1.00, 28)

    b.add_plate(outer_ring, "sinew_dark", cfg["mid_y"] + 0.04)
    b.add_plate(copper_ring, "copper_dark", cfg["mid_y"])
    b.add_plate(chrome_ring, "chrome_dark", cfg["sub_y"] + 0.03)
    b.add_plate(socket_well, "void_iron", cfg["sub_y"])
    b.add_plate(inner_glow, "amber_dim", cfg["sub_y"] - 0.02)

    b.add_wire([closed(outer_ring)], "bone_ivory", 0.068, cfg["wire_y"])
    b.add_wire([closed(copper_ring)], "copper_ox", 0.055, cfg["wire_y"])
    b.add_wire([closed(chrome_ring)], "chrome_spec", 0.042, cfg["spec_y"])
    b.add_wire([closed(socket_well)], "bio_green_glow", 0.048, cfg["spec_y"])
    b.add_wire([closed(inner_glow)], "amber_glow", 0.038, cfg["fg_y"])

    # 8 radial articulated bone-and-chrome socket clamps + power conduits
    for k in range(8):
        ang = k * (math.tau / 8.0) + math.pi / 8.0
        ca, sa = math.cos(ang), math.sin(ang)
        p_in = (socket_x + ca * 1.95, socket_z + sa * 1.70)
        p_mid = (socket_x + ca * 3.55, socket_z + sa * 3.08)
        p_out = (socket_x + ca * 4.95, socket_z + sa * 4.25)
        # Clamp tooth
        perp_x, perp_z = -sa * 0.28, ca * 0.24
        clamp = [
            (p_in[0] - perp_x * 0.5, p_in[1] - perp_z * 0.5),
            (p_mid[0] - perp_x, p_mid[1] - perp_z),
            (p_mid[0] + perp_x, p_mid[1] + perp_z),
            (p_in[0] + perp_x * 0.5, p_in[1] + perp_z * 0.5),
        ]
        b.add_plate(clamp, "bone_shadow" if k % 2 == 0 else "chrome_mid", cfg["sub_y"] - 0.01)
        b.add_wire([closed(clamp)], "chrome_spec" if k % 2 else "bone_rim", 0.024, cfg["spec_y"])
        # Radiating energy conduit
        mk = "bio_green_dim" if k % 2 == 0 else "amber_dim"
        b.add_wire([[p_mid, p_out]], mk, 0.036, cfg["wire_y"])

    # Rising forge steam vents from chamber floor
    for sx in (13.0, 16.5, 24.5, 28.0):
        b.add_plate(steam_plume_poly(sx, -3.7, 0.65, 3.1, 0.24, 1.05), "steam_warm", cfg["sub_y"] - 0.03)


def build_mid_panorama_geometry(b, x0, x1):
    """Mid layer (factor 0.50): total span 4224 art px = 44.0 world units.
    s07_chrome_gullet: [0..16], s08_core_arena: [16..42] (parked arena view ~[22..42]).
    """
    cfg = STYLE["forge_render"]

    # Continuous upper & lower structural walls smoothly opening from gullet into arena
    steps = 180
    xs = [x0 + (x1 - x0) * i / steps for i in range(steps + 1)]
    ceil_pts, floor_pts = [], []
    for x in xs:
        arena_t = smoothstep(14.0, 19.5, x)
        c_base = 3.55 + 0.85 * arena_t
        f_base = -3.45 - 0.65 * arena_t
        c_wave = (0.24 * math.sin(x * 1.4) + 0.10 * math.cos(x * 3.0)) * (1.0 - 0.45 * arena_t)
        f_wave = (0.20 * math.cos(x * 1.3) + 0.09 * math.sin(x * 2.8)) * (1.0 - 0.45 * arena_t)
        ceil_pts.append((x, min(c_base + c_wave, CEIL_TOP_Z - 0.22)))
        floor_pts.append((x, f_base + f_wave))

    b.add_ribbon([(x, CEIL_TOP_Z) for x in xs], ceil_pts, "sinew_dark", cfg["fill_y"])
    b.add_ribbon(floor_pts, [(x, BOT_EDGE_Z) for x in xs], "sinew_dark", cfg["fill_y"])
    b.add_wire([ceil_pts, floor_pts], "copper_ox", 0.060, cfg["wire_y"])
    b.add_wire(
        [[(x, z - 0.10) for x, z in ceil_pts], [(x, z + 0.10) for x, z in floor_pts]],
        "chrome_spec",
        0.022,
        cfg["spec_y"],
    )

    # --- s07_chrome_gullet [-1..17]: ribbed chrome throat plates, pistons, steam vents ---
    for idx, rx in enumerate(np.arange(-0.4, 17.0, 2.35)):
        # Overlapping curved chrome throat plates top & bottom
        tip_u = 2.35 + 0.22 * math.sin(idx * 1.4)
        tip_d = -2.30 - 0.20 * math.cos(idx * 1.3)
        add_throat_plate(b, rx, CEIL_TOP_Z - 0.08, tip_u, 1.05, True, cfg["mid_y"])
        add_throat_plate(b, rx + 0.35, BOT_EDGE_Z + 0.10, tip_d, 1.08, False, cfg["mid_y"])

        # Chrome hydraulic pistons bolted between gullet plates
        px = rx + 1.15
        add_piston_assembly(b, px, CEIL_TOP_Z - 0.10, 2.95, 0.20, "chrome_dark", "chrome_mid", "copper_bright", cfg["sub_y"])
        add_piston_assembly(b, px - 0.18, BOT_EDGE_Z + 0.15, -2.85, 0.20, "chrome_dark", "chrome_mid", "copper_ox", cfg["sub_y"])

        # Oxidised copper steam vent manifold + angled steam jet
        vent_z = -3.35 if idx % 2 == 0 else 3.35
        v_dir = 1.0 if idx % 2 == 0 else -1.0
        b.add_plate(rect(rx - 0.38, rx + 0.38, vent_z - 0.24, vent_z + 0.24), "copper_dark", cfg["sub_y"] - 0.02)
        b.add_wire([closed(rect(rx - 0.38, rx + 0.38, vent_z - 0.24, vent_z + 0.24))], "copper_bright", 0.026, cfg["wire_y"])
        plume = steam_plume_poly(rx + 0.15, vent_z + v_dir * 0.20, 1.45, v_dir * 1.95, 0.18, 0.88)
        b.add_plate(plume, "steam_soft", cfg["sub_y"] - 0.04)

        # Glowing green-amber pressure gauge / conduit node
        g_mat = "bio_green_glow" if idx % 2 == 0 else "amber_glow"
        b.add_plate(ellipse_pts(rx, tip_u + 0.32 if idx % 2 == 0 else tip_d - 0.32, 0.15, 0.15, 12), g_mat, cfg["spec_y"])

    # --- s08_core_arena [16.5..43.5]: open forge-heart chamber + socket cradle arms ---
    arena_cx = 30.0  # center of s08 mid span [16..42]

    # Towering biomechanical forge pylons flanking the open arena
    for idx, px in enumerate((18.2, 22.4, 37.6, 41.4)):
        # Upper bone-and-copper arch ribs
        pylon_u = [(px - 0.95, CEIL_TOP_Z), (px + 0.95, CEIL_TOP_Z), (px + 0.55, 2.55), (px - 0.55, 2.55)]
        pylon_d = [(px - 1.05, BOT_EDGE_Z), (px + 1.05, BOT_EDGE_Z), (px + 0.58, -2.55), (px - 0.58, -2.55)]
        b.add_plate(pylon_u, "copper_dark", cfg["mid_y"])
        b.add_plate(pylon_d, "copper_dark", cfg["mid_y"])
        b.add_wire([closed(pylon_u), closed(pylon_d)], "bone_ivory", 0.048, cfg["wire_y"])
        # Piston ram embedded inside each pylon
        add_piston_assembly(b, px, CEIL_TOP_Z - 0.08, 2.70, 0.24, "chrome_dark", "chrome_mid", "copper_ox", cfg["sub_y"])
        add_piston_assembly(b, px, BOT_EDGE_Z + 0.12, -2.70, 0.24, "chrome_dark", "chrome_mid", "copper_bright", cfg["sub_y"])
        # Rising amber-tinted forge steam
        b.add_plate(steam_plume_poly(px + 0.25, -3.1, 0.95, 2.45, 0.26, 1.05), "steam_warm", cfg["sub_y"] - 0.03)

    # Massive curved hydraulic socket-cradle arms framing the core socket (left & right of arena_cx)
    for side in (-1.0, 1.0):
        arm_x = arena_cx + side * 6.4
        # Upper curved bone-chrome clamp jaw
        jaw_u = [
            (arm_x + side * 1.4, CEIL_TOP_Z),
            (arm_x - side * 0.4, CEIL_TOP_Z),
            (arm_x - side * 2.1, 2.55),
            (arm_x - side * 1.4, 2.05),
            (arm_x + side * 0.5, 3.65),
        ]
        jaw_d = [
            (arm_x + side * 1.4, BOT_EDGE_Z),
            (arm_x - side * 0.4, BOT_EDGE_Z),
            (arm_x - side * 2.1, -2.55),
            (arm_x - side * 1.4, -2.05),
            (arm_x + side * 0.5, -3.65),
        ]
        b.add_plate(jaw_u, "chrome_mid", cfg["mid_y"])
        b.add_plate(jaw_d, "chrome_mid", cfg["mid_y"])
        b.add_wire([closed(jaw_u), closed(jaw_d)], "chrome_spec", 0.038, cfg["spec_y"])
        # Glowing green-amber energy collar on jaw tip
        b.add_plate(ellipse_pts(arm_x - side * 1.75, 2.30, 0.26, 0.22, 14), "bio_green_glow", cfg["fg_y"])
        b.add_plate(ellipse_pts(arm_x - side * 1.75, -2.30, 0.26, 0.22, 14), "amber_glow", cfg["fg_y"])

        # Heavy braided sinew + copper umbilical cables draping from arena walls to cradle
        for c_idx in range(2):
            off = c_idx * 0.55
            cable_u = [
                (arm_x + side * (2.6 + off), 4.4),
                (arm_x + side * (1.2 + off), 3.2),
                (arm_x - side * 0.8, 2.5 + off * 0.4),
            ]
            cable_d = [
                (arm_x + side * (2.6 + off), -4.4),
                (arm_x + side * (1.2 + off), -3.2),
                (arm_x - side * 0.8, -2.5 - off * 0.4),
            ]
            b.add_wire([cable_u, cable_d], "sinew_wet", 0.085, cfg["sub_y"])
            b.add_wire([cable_u], "copper_ox" if c_idx == 0 else "bio_green_dim", 0.026, cfg["wire_y"])
            b.add_wire([cable_d], "copper_bright" if c_idx == 0 else "amber_dim", 0.026, cfg["wire_y"])

    # Lower forge-heart core socket pedestal rim directly under arena_cx
    pedestal = [
        (arena_cx - 4.4, BOT_EDGE_Z),
        (arena_cx + 4.4, BOT_EDGE_Z),
        (arena_cx + 3.2, -3.15),
        (arena_cx + 1.8, -3.55),
        (arena_cx - 1.8, -3.55),
        (arena_cx - 3.2, -3.15),
    ]
    b.add_plate(pedestal, "copper_dark", cfg["mid_y"] - 0.02)
    b.add_wire([closed(pedestal)], "copper_bright", 0.048, cfg["wire_y"])
    b.add_wire([[(arena_cx - 2.0, -3.45), (arena_cx + 2.0, -3.45)]], "amber_glow", 0.044, cfg["fg_y"])
    b.add_wire([[(arena_cx - 3.0, -3.12), (arena_cx - 1.9, -3.45)], [(arena_cx + 1.9, -3.45), (arena_cx + 3.0, -3.12)]], "bio_green_glow", 0.032, cfg["fg_y"])


def build_near_panorama_geometry(b, x0, x1):
    """Near layer (factor 0.75): total span 5280 art px = 55.0 world units.
    s07_chrome_gullet: [0..24], s08_core_arena: [24..53].
    Heavy biomechanical framing at top & bottom; wide transparent combat lane in middle.
    """
    cfg = STYLE["forge_render"]

    # Continuous foreground ceiling & floor biomechanical hulls
    steps = 220
    xs = [x0 + (x1 - x0) * i / steps for i in range(steps + 1)]
    ceil_pts, floor_pts = [], []
    for x in xs:
        arena_t = smoothstep(21.5, 27.5, x)
        c_z = 4.12 + 0.36 * arena_t + 0.16 * math.sin(x * 1.15) * (1.0 - 0.4 * arena_t)
        f_z = -4.05 - 0.25 * arena_t + 0.16 * math.cos(x * 1.05) * (1.0 - 0.4 * arena_t)
        ceil_pts.append((x, min(c_z, CEIL_TOP_Z - 0.18)))
        floor_pts.append((x, f_z))

    b.add_ribbon([(x, CEIL_TOP_Z) for x in xs], ceil_pts, "void_iron", cfg["fill_y"])
    b.add_ribbon(floor_pts, [(x, BOT_EDGE_Z) for x in xs], "void_iron", cfg["fill_y"])
    b.add_wire([ceil_pts, floor_pts], "copper_ox", 0.072, cfg["wire_y"])
    b.add_wire(
        [[(x, z - 0.10) for x, z in ceil_pts], [(x, z + 0.10) for x, z in floor_pts]],
        "chrome_spec",
        0.026,
        cfg["spec_y"],
    )

    # --- s07_chrome_gullet [-1..25]: foreground ribbed throat plates, pistons, steam ---
    for idx, rx in enumerate(np.arange(0.0, 25.0, 3.1)):
        # Heavy foreground chrome-and-bone throat collar top & bottom
        tip_u = 3.25 + 0.20 * math.sin(idx * 1.3)
        tip_d = -3.22 - 0.18 * math.cos(idx * 1.2)
        add_throat_plate(b, rx, CEIL_TOP_Z - 0.06, tip_u, 1.22, True, cfg["mid_y"])
        add_throat_plate(b, rx + 0.45, BOT_EDGE_Z + 0.12, tip_d, 1.25, False, cfg["mid_y"])

        # Exposed sinew ligament cords stretched between consecutive throat plates
        lig_u = [(rx + 0.85, 4.35), (rx + 1.55, 3.88), (rx + 2.25, 4.35)]
        lig_d = [(rx + 1.15, -4.30), (rx + 1.85, -3.82), (rx + 2.55, -4.30)]
        b.add_wire([lig_u, lig_d], "sinew_wet", 0.088, cfg["sub_y"])
        b.add_wire([lig_u], "sinew_spec", 0.022, cfg["spec_y"])

        # Short foreground hydraulic piston rams
        add_piston_assembly(b, rx + 1.55, CEIL_TOP_Z - 0.06, 3.65, 0.22, "chrome_dark", "chrome_mid", "copper_bright", cfg["sub_y"])
        add_piston_assembly(b, rx + 1.85, BOT_EDGE_Z + 0.14, -3.58, 0.22, "chrome_dark", "chrome_mid", "copper_ox", cfg["sub_y"])

        # Foreground steam vent nozzle + mist puff along floor/ceiling edge
        if idx % 2 == 0:
            b.add_plate(steam_plume_poly(rx + 0.9, -3.85, 1.35, 1.45, 0.20, 0.82), "steam_dense", cfg["sub_y"] - 0.03)
            b.add_plate(ellipse_pts(rx, tip_u + 0.28, 0.16, 0.16, 12), "bio_green_glow", cfg["fg_y"])
        else:
            b.add_plate(steam_plume_poly(rx + 0.6, 3.85, 1.25, -1.35, 0.20, 0.78), "steam_soft", cfg["sub_y"] - 0.03)
            b.add_plate(ellipse_pts(rx + 0.45, tip_d - 0.28, 0.16, 0.16, 12), "amber_glow", cfg["fg_y"])

    # --- s08_core_arena [24.5..54]: foreground forge-heart framing & socket clamps ---
    for idx, hx in enumerate(np.arange(25.8, 53.5, 4.2)):
        # Oxidised copper & ribbed bone foreground buttress
        butt_u = [(hx - 1.15, CEIL_TOP_Z), (hx + 1.15, CEIL_TOP_Z), (hx + 0.65, 3.65), (hx - 0.65, 3.65)]
        butt_d = [(hx - 1.20, BOT_EDGE_Z), (hx + 1.20, BOT_EDGE_Z), (hx + 0.72, -3.55), (hx - 0.72, -3.55)]
        b.add_plate(butt_u, "copper_dark", cfg["mid_y"])
        b.add_plate(butt_d, "copper_dark", cfg["mid_y"])
        b.add_wire([closed(butt_u), closed(butt_d)], "bone_ivory", 0.052, cfg["wire_y"])
        b.add_wire([[(hx - 0.65, 3.65), (hx + 0.65, 3.65)], [(hx - 0.72, -3.55), (hx + 0.72, -3.55)]], "chrome_spec", 0.026, cfg["spec_y"])

        # Glowing green-amber forge conduit bar slung between arena buttresses
        gx0, gx1 = hx + 0.65, hx + 3.55
        b.add_wire([[(gx0, 4.18), (gx1, 4.18)]], "bio_green_glow" if idx % 2 == 0 else "amber_glow", 0.036, cfg["fg_y"])
        b.add_wire([[(gx0, -4.08), (gx1, -4.08)]], "amber_glow" if idx % 2 == 0 else "bio_green_glow", 0.038, cfg["fg_y"])

        # Foreground forge steam puff rising from floor grates
        b.add_plate(steam_plume_poly(hx + 2.1, -4.15, 0.75, 1.55, 0.24, 0.90), "steam_warm", cfg["sub_y"] - 0.02)


# ---------------------------------------------------------------------------
# Tiled panorama renderer & slicer
# ---------------------------------------------------------------------------
def render_strip_layer(layer_name):
    spec = LAYER_SPECS[layer_name]
    factor = spec["factor"]
    tile_count = spec["tiles"]
    step_art, chunk_w, last_chunk_w, pano_w_art = strip_geometry(factor)

    assert pano_w_art % tile_count == 0, f"{layer_name} pano_w {pano_w_art} not divisible by {tile_count}"
    pano_start_x = -OVERLAP_ART / PX_PER_UNIT
    pano_w_x = pano_w_art / PX_PER_UNIT

    tile_core_w = pano_w_art // tile_count
    tile_render_w = tile_core_w + 2 * GLARE_BLEED_PX
    tile_core_x = tile_core_w / PX_PER_UNIT
    tile_render_x = tile_render_w / PX_PER_UNIT

    reset_scene()
    intensity = 0.74 if layer_name == "far" else (0.86 if layer_name == "mid" else 1.0)
    mats = make_materials(intensity_scale=intensity)
    batcher = MeshBatcher(mats)

    x_lo = pano_start_x - 2.0
    x_hi = pano_start_x + pano_w_x + 2.0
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
            print(f"[l5_track_d] rendering {layer_name} tile {t + 1}/{tile_count} (cx={cx:.2f})", flush=True)
            bpy.ops.render.render(write_still=True)
            tile_arr = load_image_array(tile_path)
            core = tile_arr[:, GLARE_BLEED_PX:GLARE_BLEED_PX + tile_core_w, :]
            x_dst = t * tile_core_w
            pano_f[:, x_dst:x_dst + tile_core_w, :] = core

    cap_bullet_lane_value(pano_f, LANE_VAL_CAP)

    # Quantize panorama once so overlapping 192px seams are byte-for-byte identical
    pano_u8 = np.clip(np.round(pano_f * 255.0), 0, 255).astype(np.uint8)
    chunks = {}
    for i, (seg_id, _biome) in enumerate(SEGMENTS):
        sx = i * step_art
        w_out = last_chunk_w if i == len(SEGMENTS) - 1 else chunk_w
        chunk_u8 = pano_u8[:, sx:sx + w_out, :]
        chunk_f = chunk_u8.astype(np.float32) / 255.0
        out_path = os.path.join(TRACK_OUT_DIR, seg_id, f"{layer_name}.png")
        save_image_array(out_path, chunk_f)
        chunks[seg_id] = chunk_f
        print(f"[l5_track_d] wrote {out_path} ({w_out}x{ART_HEIGHT})", flush=True)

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
    """1920x1080 sheet: 2 columns (s07, s08) x 5 rows (sky, far, mid, near, composite)."""
    sh = STYLE["sheet"]
    width, height = sh["width"], sh["height"]
    margin = sh["margin"]
    gap_x = sh["gap_x"]
    gap_y = sh["gap_y"]

    canvas = np.zeros((height, width, 4), dtype=np.float32)
    top_col = np.array((0.015, 0.026, 0.024), dtype=np.float32)
    bot_col = np.array((0.008, 0.012, 0.010), dtype=np.float32)
    t = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    canvas[..., :3] = bot_col * (1.0 - t) + top_col * t
    canvas[..., 3] = 1.0

    # Subtle grid so transparent layer regions read clearly
    for yy in range(0, height, 32):
        canvas[yy:yy + 1, :, :3] += np.array((0.014, 0.024, 0.020), dtype=np.float32)
    for xx in range(0, width, 32):
        canvas[:, xx:xx + 1, :3] += np.array((0.014, 0.024, 0.020), dtype=np.float32)

    cols = len(SEGMENTS)
    rows = 5  # sky, far, mid, near, stacked composite
    cell_w = (width - 2 * margin - (cols - 1) * gap_x) // cols
    cell_h = (height - 2 * margin - (rows - 1) * gap_y) // rows

    row_order = ("sky", "far", "mid", "near", "composite")
    row_accents = {
        "sky": (0.16, 0.42, 0.34, 1.0),
        "far": (0.24, 0.62, 0.36, 1.0),
        "mid": (0.72, 0.44, 0.14, 1.0),
        "near": (0.94, 0.56, 0.08, 1.0),
        "composite": (0.58, 0.88, 0.64, 1.0),
    }

    for r_idx, row_key in enumerate(row_order):
        y_pos = height - margin - (r_idx + 1) * cell_h - r_idx * gap_y
        accent = row_accents[row_key]
        for c_idx, (seg_id, _biome) in enumerate(SEGMENTS):
            x_pos = margin + c_idx * (cell_w + gap_x)
            draw_rect(canvas, x_pos - 2, y_pos - 2, x_pos + cell_w + 2, y_pos + cell_h + 2, (0.010, 0.016, 0.014, 0.92))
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
    print(f"[l5_track_d] wrote {sheet_path} ({width}x{height})", flush=True)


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
    print(f"[l5_track_d] complete in {time.time() - t0:.1f}s", flush=True)


BUILDERS = {
    "all": build_all,
}


def main():
    BUILDERS["all"]()


if __name__ == "__main__":
    main()
