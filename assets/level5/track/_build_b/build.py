"""Procedural Level 5 (Hive Forge) track parallax builder for segments 3-4 (ART-L5B).

Biomechanical world: ribbed bone and wet sinew fused with chrome pistons,
steam vents, oxidised copper, and green-amber glow, designed to sit cleanly
behind the neon protagonist ship.

Renders full-length horizontal parallax layers matching assets/level3/track
and docs/art/LEVEL_TRACK_SPEC.md:
  - sky  (factor 0.10, LOOP):  1920x1080 opaque seamless tile per segment
  - far  (factor 0.25, STRIP): 960x1080 transparent RGBA, 192px overlap
  - mid  (factor 0.50, STRIP): 1728x1080 transparent RGBA, 192px overlap
  - near (factor 0.75, STRIP): 2496x1080 transparent RGBA, 192px overlap
  - contact_sheet.png:         1920x1080 overview of all layers + composites

Segments:
  s03_piston_heart  - chamber of huge pistons and a slow mechanical heart
  s04_coolant_veins - transparent coolant veins with glowing green fluid and valves

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level5/track/_build_b/build.py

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
BUILD_OUT_DIR = os.path.join(TRACK_OUT_DIR, "_build_b") if ENV_OUT else SCRIPT_DIR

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
LANE_VAL_CAP = 0.64  # keeps bullet lane readable for neon player & enemy shots
TOP_CLEAR_Z = HALF_H - 0.55  # keeps top row transparent for STRIP layers

SEGMENTS = (
    ("s03_piston_heart", "piston_heart"),
    ("s04_coolant_veins", "coolant_veins"),
)

LAYER_SPECS = {
    "far": {"factor": 0.25, "step_art": 768, "chunk_w": 960, "tiles": 1},
    "mid": {"factor": 0.50, "step_art": 1536, "chunk_w": 1728, "tiles": 2},
    "near": {"factor": 0.75, "step_art": 2304, "chunk_w": 2496, "tiles": 3},
}

STYLE = copy.deepcopy(neon_style.STYLE)
STYLE.update({
    "biomech_palette": {
        # Dark forge shadows & hull metal
        "void_forge": (0.008, 0.012, 0.010, 1.0),
        "iron_dark": (0.028, 0.036, 0.034, 1.0),
        "iron_mid": (0.068, 0.078, 0.074, 1.0),
        # Oxidised copper & verdigris patina
        "copper_dark": (0.052, 0.095, 0.082, 1.0),
        "copper_patina": (0.110, 0.225, 0.185, 1.0),
        "copper_verdigris": (0.185, 0.375, 0.305, 1.0),
        "bronze_trim": (0.310, 0.175, 0.085, 1.0),
        # Ribbed bone & wet sinew
        "bone_dark": (0.115, 0.098, 0.074, 1.0),
        "bone_mid": (0.245, 0.205, 0.150, 1.0),
        "bone_ridge": (0.410, 0.355, 0.260, 1.0),
        "sinew_dark": (0.088, 0.022, 0.026, 1.0),
        "sinew_wet": (0.185, 0.044, 0.052, 1.0),
        "sinew_spec": (0.580, 0.410, 0.420, 1.0),
        # Chrome pistons & machined steel
        "chrome_dark": (0.125, 0.145, 0.160, 1.0),
        "chrome_mid": (0.295, 0.335, 0.370, 1.0),
        "chrome_glint": (0.680, 0.770, 0.810, 1.0),
        # Green-amber coolant & reactor glow
        "coolant_deep": (0.035, 0.260, 0.130, 1.0),
        "coolant_glow": (0.150, 0.860, 0.360, 1.0),
        "coolant_core": (0.460, 1.000, 0.400, 1.0),
        "amber_dim": (0.420, 0.225, 0.028, 1.0),
        "amber_glow": (0.980, 0.580, 0.075, 1.0),
        # Translucent steam & glass vein casings
        "steam_veil": (0.260, 0.360, 0.310, 1.0),
        "glass_wall": (0.280, 0.540, 0.440, 1.0),
    },
    "sky_biomes": {
        "s03_piston_heart": {
            "bottom": (0.036, 0.042, 0.024, 1.0),
            "horizon": (0.088, 0.082, 0.038, 1.0),
            "mid": (0.024, 0.038, 0.032, 1.0),
            "top": (0.007, 0.012, 0.011, 1.0),
        },
        "s04_coolant_veins": {
            "bottom": (0.024, 0.055, 0.036, 1.0),
            "horizon": (0.048, 0.108, 0.068, 1.0),
            "mid": (0.018, 0.044, 0.038, 1.0),
            "top": (0.006, 0.014, 0.013, 1.0),
        },
    },
    "forge_render": {
        "samples": 2,
        "glare_threshold": 0.54,
        "glare_mix": -0.22,
        "back_y": 0.42,
        "fill_y": 0.32,
        "mid_y": 0.20,
        "sub_y": 0.08,
        "wire_y": -0.06,
        "spec_y": -0.16,
        "fg_y": -0.26,
    },
    "sheet": {
        "width": 1920,
        "height": 1080,
        "margin": 20,
        "gap_x": 18,
        "gap_y": 10,
    },
})


def bpal(name):
    return STYLE["biomech_palette"][name]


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


def droplet_poly(cx, top_z, length, width):
    """Hanging biomechanical coolant/oil droplet polygon."""
    bot_z = top_z - length
    bulb_z = bot_z + width * 0.65
    return [
        (cx - width * 0.20, top_z),
        (cx + width * 0.20, top_z),
        (cx + width * 0.28, top_z - length * 0.45),
        (cx + width * 0.52, bulb_z),
        (cx + width * 0.34, bot_z + width * 0.18),
        (cx, bot_z),
        (cx - width * 0.34, bot_z + width * 0.18),
        (cx - width * 0.52, bulb_z),
        (cx - width * 0.28, top_z - length * 0.45),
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
    """Biomechanical Hive Forge material palette."""
    s = intensity_scale
    return {
        "void_forge": emission_material("void_forge", bpal("void_forge"), 0.90),
        "iron_dark": emission_material("iron_dark", bpal("iron_dark"), 0.95),
        "iron_mid": emission_material("iron_mid", bpal("iron_mid"), 1.00),
        "copper_dark": emission_material("copper_dark", bpal("copper_dark"), 0.95),
        "copper_patina": emission_material("copper_patina", bpal("copper_patina"), 1.05 * s),
        "copper_verdigris": emission_material("copper_verdigris", bpal("copper_verdigris"), 1.15 * s),
        "bronze_trim": emission_material("bronze_trim", bpal("bronze_trim"), 1.10 * s),
        "bone_dark": emission_material("bone_dark", bpal("bone_dark"), 0.95),
        "bone_mid": emission_material("bone_mid", bpal("bone_mid"), 1.05 * s),
        "bone_ridge": emission_material("bone_ridge", bpal("bone_ridge"), 1.15 * s),
        "sinew_dark": emission_material("sinew_dark", bpal("sinew_dark"), 0.95),
        "sinew_wet": emission_material("sinew_wet", bpal("sinew_wet"), 1.08 * s),
        "sinew_spec": emission_material("sinew_spec", bpal("sinew_spec"), 1.45 * s),
        "chrome_dark": emission_material("chrome_dark", bpal("chrome_dark"), 1.00 * s),
        "chrome_mid": emission_material("chrome_mid", bpal("chrome_mid"), 1.15 * s),
        "chrome_glint": emission_material("chrome_glint", bpal("chrome_glint"), 1.85 * s),
        "coolant_deep": emission_material("coolant_deep", bpal("coolant_deep"), 1.15 * s),
        "coolant_glow": emission_material("coolant_glow", bpal("coolant_glow"), 2.15 * s),
        "coolant_core": emission_material("coolant_core", bpal("coolant_core"), 2.45 * s),
        "amber_dim": emission_material("amber_dim", bpal("amber_dim"), 1.25 * s),
        "amber_glow": emission_material("amber_glow", bpal("amber_glow"), 2.25 * s),
        "steam_soft": alpha_emission_material("steam_soft", bpal("steam_veil"), 0.22, 1.00 * s),
        "steam_wisp": alpha_emission_material("steam_wisp", bpal("steam_veil"), 0.14, 0.95 * s),
        "glass_vein": alpha_emission_material("glass_vein", bpal("glass_wall"), 0.36, 1.10 * s),
        "coolant_veil": alpha_emission_material("coolant_veil", bpal("coolant_glow"), 0.42, 1.35 * s),
        "haze_green": alpha_emission_material("haze_green", bpal("coolant_deep"), 0.24, 1.10 * s),
        "haze_amber": alpha_emission_material("haze_amber", bpal("amber_dim"), 0.20, 1.05 * s),
    }


class MeshBatcher:
    """Batches 2D plates and beveled polylines into minimal Blender objects."""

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
# Biomechanical architectural primitives
# ---------------------------------------------------------------------------
def add_piston_assembly(b, cx, z_bot, z_top, width, stroke_t=0.5, scale=1.0, y_base=0.20):
    """Vertical chrome + oxidised-copper + bone-rib hydraulic piston."""
    hw = width * 0.5
    rod_hw = width * 0.22
    housing_h = (z_top - z_bot) * (0.42 + 0.14 * stroke_t)
    cyl_top = z_bot + housing_h

    # Chrome inner piston rod spanning full height
    b.add_plate(rect(cx - rod_hw, cx + rod_hw, z_bot, z_top), "chrome_dark", y_base + 0.04)
    b.add_plate(rect(cx - rod_hw * 0.55, cx + rod_hw * 0.12, z_bot, z_top), "chrome_mid", y_base + 0.02)
    b.add_wire([[(cx - rod_hw * 0.35, z_bot), (cx - rod_hw * 0.35, z_top)]], "chrome_glint", 0.022 * scale, y_base - 0.14)

    # Outer oxidised-copper hydraulic cylinder housing
    b.add_plate(rect(cx - hw, cx + hw, z_bot, cyl_top), "copper_dark", y_base)
    b.add_plate(rect(cx - hw * 0.72, cx - hw * 0.20, z_bot, cyl_top), "copper_patina", y_base - 0.02)
    b.add_wire([closed(rect(cx - hw, cx + hw, z_bot, cyl_top))], "copper_verdigris", 0.032 * scale, y_base - 0.10)

    # Bone-ribbed collar rings clasping the cylinder
    ring_count = 3
    for i in range(ring_count):
        rz = z_bot + (cyl_top - z_bot) * (0.22 + 0.30 * i)
        rh = 0.14 * scale
        collar = [
            (cx - hw * 1.18, rz - rh),
            (cx + hw * 1.18, rz - rh),
            (cx + hw * 1.06, rz + rh),
            (cx - hw * 1.06, rz + rh),
        ]
        b.add_plate(collar, "bone_mid", y_base - 0.04)
        b.add_wire([[(cx - hw * 1.12, rz + rh * 0.4), (cx + hw * 1.12, rz + rh * 0.4)]], "bone_ridge", 0.020 * scale, y_base - 0.12)

    # Glowing amber/green pressure slit on cylinder face
    slit_z0 = z_bot + (cyl_top - z_bot) * 0.18
    slit_z1 = cyl_top - (cyl_top - z_bot) * 0.16
    b.add_plate(rect(cx - width * 0.07, cx + width * 0.07, slit_z0, slit_z1), "coolant_deep", y_base - 0.05)
    b.add_wire([[(cx, slit_z0 + 0.08), (cx, slit_z1 - 0.08)]], "amber_glow", 0.026 * scale, y_base - 0.14)

    # Top piston head flange + steam vent plume
    flange = rect(cx - hw * 1.12, cx + hw * 1.12, cyl_top - 0.12 * scale, cyl_top + 0.14 * scale)
    b.add_plate(flange, "bronze_trim", y_base - 0.06)
    b.add_wire([closed(flange)], "chrome_glint", 0.018 * scale, y_base - 0.15)


def add_steam_plume(b, cx, cz, height, width, y_base=0.14):
    """Soft translucent steam vent plume rising from a forge nozzle."""
    for i in range(3):
        frac = (i + 1) / 3.0
        px = cx + math.sin(i * 1.8) * width * 0.25
        pz = cz + height * frac * 0.85
        rx = width * (0.45 + 0.45 * frac)
        rz = height * (0.28 + 0.20 * frac)
        puff = ellipse_pts(px, pz, rx, rz, 14)
        b.add_plate(puff, "steam_soft" if i == 0 else "steam_wisp", y_base + i * 0.02)


def add_mechanical_heart(b, cx, cz, scale=1.0, y_base=0.18):
    """Slow biomechanical heart: ribbed bone cage, wet sinew ventricles, copper manifolds, green-amber core."""
    # Main organic-mechanical ventricular shell
    shell = [
        (cx - 1.35 * scale, cz + 0.85 * scale),
        (cx - 0.55 * scale, cz + 1.70 * scale),
        (cx + 0.65 * scale, cz + 1.65 * scale),
        (cx + 1.45 * scale, cz + 0.70 * scale),
        (cx + 1.20 * scale, cz - 0.85 * scale),
        (cx + 0.20 * scale, cz - 1.95 * scale),
        (cx - 0.75 * scale, cz - 1.50 * scale),
        (cx - 1.45 * scale, cz - 0.40 * scale),
    ]
    b.add_plate(shell, "sinew_dark", y_base + 0.04)

    # Wet sinew inner muscle lobes
    lobe_l = ellipse_pts(cx - 0.45 * scale, cz + 0.25 * scale, 0.75 * scale, 1.05 * scale, 20)
    lobe_r = ellipse_pts(cx + 0.48 * scale, cz + 0.10 * scale, 0.78 * scale, 1.15 * scale, 20)
    b.add_plate(lobe_l, "sinew_wet", y_base + 0.01)
    b.add_plate(lobe_r, "sinew_wet", y_base + 0.01)
    b.add_wire([closed(shell)], "copper_verdigris", 0.050 * scale, y_base - 0.12)

    # Oxidised copper armored plates bolted over the heart
    armor_top = [
        (cx - 1.10 * scale, cz + 1.05 * scale),
        (cx + 1.15 * scale, cz + 1.00 * scale),
        (cx + 0.90 * scale, cz + 0.35 * scale),
        (cx - 0.95 * scale, cz + 0.40 * scale),
    ]
    b.add_plate(armor_top, "copper_patina", y_base - 0.02)
    b.add_wire([closed(armor_top)], "bronze_trim", 0.036 * scale, y_base - 0.12)

    # Ribbed bone exoskeleton straps wrapping around the ventricles
    for idx in range(4):
        rz = cz + (0.95 - idx * 0.62) * scale
        span = (1.35 - 0.18 * abs(idx - 1.2)) * scale
        rib = [
            (cx - span, rz + 0.18 * scale),
            (cx - span * 0.35, rz - 0.14 * scale),
            (cx + span * 0.35, rz - 0.14 * scale),
            (cx + span, rz + 0.18 * scale),
        ]
        b.add_wire([rib], "bone_mid", 0.095 * scale, y_base - 0.04)
        b.add_wire([[(x, z + 0.05 * scale) for x, z in rib]], "bone_ridge", 0.026 * scale, y_base - 0.14)

    # Central slow-beating green-amber reactor core & concentric turbine rings
    core_outer = ellipse_pts(cx, cz - 0.10 * scale, 0.72 * scale, 0.72 * scale, 24)
    core_mid = ellipse_pts(cx, cz - 0.10 * scale, 0.46 * scale, 0.46 * scale, 20)
    core_inner = ellipse_pts(cx, cz - 0.10 * scale, 0.24 * scale, 0.24 * scale, 16)
    b.add_plate(core_outer, "iron_dark", y_base - 0.05)
    b.add_plate(core_mid, "coolant_deep", y_base - 0.07)
    b.add_plate(core_inner, "amber_glow", y_base - 0.09)
    b.add_wire([closed(core_outer)], "chrome_mid", 0.048 * scale, y_base - 0.13)
    b.add_wire([closed(core_mid)], "coolant_glow", 0.032 * scale, y_base - 0.15)

    # Top aortic chrome & copper exhaust manifolds
    for ox in (-0.55, 0.0, 0.55):
        mx = cx + ox * scale
        pipe = rect(mx - 0.16 * scale, mx + 0.16 * scale, cz + 1.35 * scale, cz + 2.30 * scale)
        b.add_plate(pipe, "chrome_dark", y_base + 0.02)
        b.add_wire([[(mx - 0.06 * scale, cz + 1.35 * scale), (mx - 0.06 * scale, cz + 2.30 * scale)]], "chrome_glint", 0.020 * scale, y_base - 0.14)
        collar = rect(mx - 0.24 * scale, mx + 0.24 * scale, cz + 1.65 * scale, cz + 1.88 * scale)
        b.add_plate(collar, "bronze_trim", y_base - 0.03)


def add_coolant_vein(b, centerline, radius, y_base=0.18, scale=1.0, glow_key="coolant_glow"):
    """Transparent biomechanical coolant vein: glass/membrane walls, glowing green fluid, bone clamps."""
    if len(centerline) < 2:
        return
    outer_top, outer_bot = [], []
    fluid_top, fluid_bot = [], []
    spec_line = []
    for i, (x, z) in enumerate(centerline):
        # Compute local perpendicular normal
        if i == 0:
            dx = centerline[1][0] - x
            dz = centerline[1][1] - z
        elif i == len(centerline) - 1:
            dx = x - centerline[i - 1][0]
            dz = z - centerline[i - 1][1]
        else:
            dx = centerline[i + 1][0] - centerline[i - 1][0]
            dz = centerline[i + 1][1] - centerline[i - 1][1]
        mag = max(1e-5, math.hypot(dx, dz))
        nx, nz = -dz / mag, dx / mag
        outer_top.append((x + nx * radius, z + nz * radius))
        outer_bot.append((x - nx * radius, z - nz * radius))
        fluid_top.append((x + nx * radius * 0.66, z + nz * radius * 0.66))
        fluid_bot.append((x - nx * radius * 0.66, z - nz * radius * 0.66))
        spec_line.append((x + nx * radius * 0.78, z + nz * radius * 0.78))

    # Translucent outer glass-membrane tube
    b.add_ribbon(outer_top, outer_bot, "glass_vein", y_base + 0.02)
    # Glowing green coolant fluid core
    b.add_ribbon(fluid_top, fluid_bot, "coolant_veil", y_base - 0.01)
    # Bright central fluid filament + glass wall rims + specular glint
    b.add_wire([centerline], glow_key, radius * 0.24, y_base - 0.06)
    b.add_wire([outer_top, outer_bot], "copper_verdigris", 0.030 * scale, y_base - 0.10)
    b.add_wire([spec_line], "chrome_glint", 0.018 * scale, y_base - 0.14)

    # Periodic oxidised-copper & ribbed-bone clamp rings along the vein
    step = max(2, len(centerline) // 4)
    for idx in range(step, len(centerline) - 1, step):
        x, z = centerline[idx]
        dx = centerline[min(len(centerline) - 1, idx + 1)][0] - centerline[max(0, idx - 1)][0]
        dz = centerline[min(len(centerline) - 1, idx + 1)][1] - centerline[max(0, idx - 1)][1]
        mag = max(1e-5, math.hypot(dx, dz))
        tx, tz = dx / mag, dz / mag
        nx, nz = -tz, tx
        cw = 0.14 * scale
        ch = radius * 1.18
        clamp = [
            (x - tx * cw + nx * ch, z - tz * cw + nz * ch),
            (x + tx * cw + nx * ch, z + tz * cw + nz * ch),
            (x + tx * cw - nx * ch, z + tz * cw - nz * ch),
            (x - tx * cw - nx * ch, z - tz * cw - nz * ch),
        ]
        b.add_plate(clamp, "bronze_trim", y_base - 0.05)
        b.add_wire([closed(clamp)], "bone_ridge", 0.018 * scale, y_base - 0.14)


def add_valve_wheel(b, cx, cz, radius, y_base=0.10, scale=1.0):
    """Spoked oxidised-copper & chrome industrial pressure valve wheel."""
    outer = ellipse_pts(cx, cz, radius, radius, 20)
    hub = ellipse_pts(cx, cz, radius * 0.30, radius * 0.30, 14)
    b.add_plate(ellipse_pts(cx, cz, radius * 0.88, radius * 0.88, 18), "void_forge", y_base + 0.02)
    b.add_wire([closed(outer)], "bronze_trim", 0.068 * scale, y_base - 0.04)
    b.add_wire([closed(ellipse_pts(cx, cz, radius * 0.94, radius * 0.94, 18))], "copper_verdigris", 0.024 * scale, y_base - 0.10)
    # 4 spokes
    for k in range(4):
        ang = k * math.pi * 0.25 + 0.2
        dx = math.cos(ang) * radius * 0.92
        dz = math.sin(ang) * radius * 0.92
        b.add_wire([[(cx - dx, cz - dz), (cx + dx, cz + dz)]], "chrome_mid", 0.036 * scale, y_base - 0.05)
    b.add_plate(hub, "copper_patina", y_base - 0.06)
    b.add_plate(ellipse_pts(cx, cz, radius * 0.14, radius * 0.14, 10), "amber_glow", y_base - 0.12)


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
    """Build one periodic 20-unit wide sky scene for a Level 5 Hive Forge segment."""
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

    # Continuous forge steam & green-amber haze bands (consistent horizon z = -1.2)
    for band_idx, (z0, z1, mat_k) in enumerate((
        (-2.2, -0.5, "haze_green"),
        (-1.5, -0.6, "haze_amber"),
        (2.4, 4.1, "steam_wisp"),
    )):
        pts_top, pts_bot = [], []
        for i in range(65):
            x = -hw - 1.0 + (w + 2.0) * i / 64.0
            wave = 0.24 * math.sin(math.tau * 2.0 * x / w + band_idx * 1.4)
            pts_top.append((x, z1 + wave))
            pts_bot.append((x, z0 + wave * 0.7))
        b.add_ribbon(pts_top, pts_bot, mat_k, 1.30 - band_idx * 0.1)

    if seg_id == "s03_piston_heart":
        # Distant colossal hydraulic shafts & cathedral rib vaults
        for k in range(5):
            cx = -hw + (k + 0.5) * (w / 5.0)
            shaft = rect(cx - 0.34, cx + 0.34, -HALF_H, HALF_H)
            add_periodic_plate(shaft, "iron_dark", 1.15)
            add_periodic_wire([(cx - 0.18, -HALF_H), (cx - 0.18, HALF_H)], "copper_patina", 0.026, 0.90)
            # Distant glowing amber furnace slits along shafts
            for sz in (-2.2, 0.4, 2.8):
                slit = rect(cx - 0.09, cx + 0.09, sz - 0.38, sz + 0.38)
                add_periodic_plate(slit, "amber_dim" if k % 2 == 0 else "coolant_deep", 0.85)

        # Distant concentric mechanical heart pulse rings
        for k in range(2):
            cx = -hw + (k + 0.5) * (w * 0.5)
            cz = -0.20
            for r_idx, (rx, rz, mk) in enumerate((
                (4.1, 3.3, "copper_patina"),
                (2.8, 2.2, "amber_dim"),
                (1.7, 1.35, "coolant_deep"),
            )):
                ring = ellipse_pts(cx, cz, rx, rz, 32)
                add_periodic_wire(ring, mk, 0.032 - r_idx * 0.005, 0.80 - r_idx * 0.10)

        # Distant overhead bone-ribbed cavern vault arches
        for k in range(4):
            cx = -hw + (k + 0.25) * (w * 0.25)
            arc = []
            for i in range(21):
                t = -1.0 + 2.0 * i / 20.0
                ax = cx + t * 2.6
                az = 4.6 - 1.9 * (1.0 - t * t)
                arc.append((ax, az))
            add_periodic_wire(arc, "bone_dark", 0.055, 0.70)

    else:
        # s04_coolant_veins: distant glowing emerald coolant conduits & pressure halos
        for k in range(4):
            z_base = -2.6 + k * 1.75
            pts = []
            for i in range(65):
                x = -hw + w * i / 64.0
                z = z_base + 0.42 * math.sin(math.tau * 2.0 * x / w + k * 1.2) + 0.16 * math.cos(math.tau * 4.0 * x / w)
                pts.append((x, z))
            add_periodic_wire(pts, "coolant_deep", 0.075, 0.95)
            add_periodic_wire(pts, "coolant_glow" if k % 2 == 0 else "amber_dim", 0.022, 0.70)

        # Distant recessed valve port rings in deep cavern wall
        for k in range(3):
            cx = -hw + (k + 0.5) * (w / 3.0)
            cz = 0.2 + 1.1 * math.sin(k * 2.0)
            outer = ellipse_pts(cx, cz, 1.45, 1.65, 28)
            inner = ellipse_pts(cx, cz, 0.92, 1.08, 22)
            add_periodic_plate(outer, "copper_dark", 1.10)
            add_periodic_wire(outer, "copper_verdigris", 0.034, 0.75)
            add_periodic_wire(inner, "coolant_glow", 0.020, 0.60)

    # Suspended bioluminescent green-amber forge sparks / coolant motes
    for k in range(28):
        mx = -hw + w * det_hash(k, 91 + len(seg_id))
        mz = -4.3 + 8.6 * det_hash(k, 97 + len(seg_id))
        rad = 0.042 + 0.050 * det_hash(k, 103)
        disc = ellipse_pts(mx, mz, rad * 1.2, rad, 12)
        mat_k = "amber_glow" if k % 3 == 0 else "coolant_glow"
        add_periodic_plate(disc, mat_k, 0.35)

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
    print(f"[l5_track_b] wrote {out_path} ({arr.shape[1]}x{arr.shape[0]})", flush=True)
    return arr


# ---------------------------------------------------------------------------
# Continuous STRIP builders (far, mid, near) spanning s03 -> s04
# ---------------------------------------------------------------------------
def build_far_panorama_geometry(b, x0, x1):
    """Far layer (factor 0.25): total span 1728 art px = 18.0 world units.
    s03_piston_heart: [-1..9] (core [0..8]), s04_coolant_veins: [7..17] (core [8..16]).
    All geometry stays below TOP_CLEAR_Z so sky shows cleanly at top row.
    """
    cfg = STYLE["forge_render"]
    bot_edge = -HALF_H - 0.15

    # Continuous distant biomechanical floor silhouette & ribbed bone ridge
    steps = 96
    xs = [x0 + (x1 - x0) * i / steps for i in range(steps + 1)]
    floor_pts = []
    for x in xs:
        vein_t = smoothstep(6.2, 9.8, x)
        f_z = -2.45 - 0.30 * vein_t + 0.36 * math.sin(x * 1.25) + 0.16 * math.cos(x * 2.9)
        floor_pts.append((x, f_z))

    b.add_ribbon(floor_pts, [(x, bot_edge) for x in xs], "iron_dark", cfg["fill_y"])
    b.add_wire([floor_pts], "copper_patina", 0.052, cfg["wire_y"])
    b.add_wire([[(x, z + 0.08) for x, z in floor_pts]], "bone_ridge", 0.020, cfg["spec_y"])

    # Distant bone-ribbed overhead girder spine (stays strictly below TOP_CLEAR_Z)
    beam_top = [(x, 4.45 + 0.22 * math.sin(x * 0.85)) for x in xs]
    beam_bot = [(x, 3.65 + 0.28 * math.sin(x * 0.85 + 0.4)) for x in xs]
    b.add_ribbon(beam_top, beam_bot, "copper_dark", cfg["back_y"])
    b.add_wire([beam_bot], "copper_verdigris", 0.040, cfg["wire_y"])

    # --- s03_piston_heart [-1..9]: towering pistons & distant mechanical heart ---
    piston_xs = (-0.2, 1.35, 2.75, 5.55, 6.95)
    for idx, px in enumerate(piston_xs):
        stroke = 0.25 + 0.55 * det_hash(idx, 131)
        z_top = 3.95 + 0.25 * math.sin(idx * 1.4)
        add_piston_assembly(b, px, bot_edge, z_top, 0.82, stroke_t=stroke, scale=0.82, y_base=cfg["mid_y"])
        add_steam_plume(b, px + 0.38, -0.5 + 1.2 * stroke, 1.45, 0.55, y_base=cfg["sub_y"])

    # Colossal distant slow mechanical heart centered in s03 (x = 4.15)
    add_mechanical_heart(b, 4.15, 0.25, scale=1.22, y_base=cfg["mid_y"] - 0.02)
    # Sinew suspension cables mooring the heart to upper girder & floor
    for sx, tx, tz in ((3.1, 1.9, 3.85), (5.2, 6.4, 3.85), (3.4, 2.5, -2.5), (4.9, 5.8, -2.5)):
        cable = [(sx, 0.6 if tz > 0 else -0.8), (0.5 * (sx + tx), 0.5 * ((0.6 if tz > 0 else -0.8) + tz) - 0.25), (tx, tz)]
        b.add_wire([cable], "sinew_wet", 0.062, cfg["sub_y"])
        b.add_wire([cable], "sinew_spec", 0.018, cfg["spec_y"])

    # --- Transition & s04_coolant_veins [7.2..17.5]: arching glowing coolant veins & valves ---
    # Upper sweeping coolant artery rising from piston manifold across s04
    vein_hi = [
        (7.2 + 10.4 * i / 36.0, 1.85 + 1.15 * math.sin(i * 0.42) + 0.28 * math.cos(i * 0.9))
        for i in range(37)
    ]
    vein_lo = [
        (7.2 + 10.4 * i / 36.0, -1.65 + 0.95 * math.cos(i * 0.38) - 0.22 * math.sin(i * 0.85))
        for i in range(37)
    ]
    add_coolant_vein(b, vein_hi, 0.30, y_base=cfg["mid_y"], scale=0.85, glow_key="coolant_glow")
    add_coolant_vein(b, vein_lo, 0.34, y_base=cfg["mid_y"] - 0.02, scale=0.90, glow_key="coolant_core")

    # Distant bone-ribbed vertical conduit cradles & rotary valves in s04
    for idx, vx in enumerate((8.6, 10.8, 13.0, 15.2, 16.8)):
        pillar = rect(vx - 0.32, vx + 0.32, bot_edge, 3.75)
        b.add_plate(pillar, "bone_dark", cfg["back_y"])
        b.add_wire([[(vx - 0.32, bot_edge), (vx - 0.32, 3.75)], [(vx + 0.32, bot_edge), (vx + 0.32, 3.75)]], "bone_mid", 0.028, cfg["sub_y"])
        vz = 0.20 + 1.15 * math.sin(idx * 1.6)
        add_valve_wheel(b, vx, vz, 0.62, y_base=cfg["sub_y"], scale=0.82)


def build_mid_panorama_geometry(b, x0, x1):
    """Mid layer (factor 0.50): total span 3264 art px = 34.0 world units.
    s03_piston_heart: [-1..17] (core [0..16]), s04_coolant_veins: [15..33] (core [16..32]).
    """
    cfg = STYLE["forge_render"]
    bot_edge = -HALF_H - 0.15

    # Continuous lower forge deck / biomechanical foundation
    steps = 160
    xs = [x0 + (x1 - x0) * i / steps for i in range(steps + 1)]
    floor_pts = []
    for x in xs:
        vein_t = smoothstep(13.5, 17.5, x)
        f_z = -3.15 - 0.20 * vein_t + 0.28 * math.sin(x * 0.95) + 0.14 * math.cos(x * 2.4)
        floor_pts.append((x, f_z))

    b.add_ribbon(floor_pts, [(x, bot_edge) for x in xs], "iron_dark", cfg["fill_y"])
    b.add_wire([floor_pts], "copper_verdigris", 0.060, cfg["wire_y"])
    b.add_wire([[(x, z + 0.10) for x, z in floor_pts]], "bone_ridge", 0.024, cfg["spec_y"])

    # Overhead ribbed-bone & oxidised-copper forge gantry (strictly below TOP_CLEAR_Z)
    gantry_top = [(x, 4.68 + 0.16 * math.sin(x * 0.65)) for x in xs]
    gantry_bot = [(x, 3.85 + 0.22 * math.cos(x * 0.72)) for x in xs]
    b.add_ribbon(gantry_top, gantry_bot, "copper_dark", cfg["fill_y"])
    b.add_wire([gantry_top, gantry_bot], "bronze_trim", 0.044, cfg["wire_y"])

    # --- s03_piston_heart [-1..17]: huge hydraulic pistons + centerpiece mechanical heart ---
    # Heavy pistons flanking the central heart chamber
    for idx, px in enumerate((0.4, 2.6, 4.8, 11.4, 13.6, 15.4)):
        stroke = 0.20 + 0.65 * det_hash(idx, 211)
        z_top = 4.15 + 0.15 * math.sin(idx)
        add_piston_assembly(b, px, bot_edge, z_top, 1.18, stroke_t=stroke, scale=1.0, y_base=cfg["mid_y"])
        # Wet sinew hydraulic hoses looping between cylinder and floor
        hose = [
            (px + 0.55, -1.2 + 0.8 * stroke),
            (px + 1.05, -2.1),
            (px + 0.85, -3.2),
        ]
        b.add_wire([hose], "sinew_wet", 0.085, cfg["sub_y"])
        b.add_wire([hose], "sinew_spec", 0.020, cfg["spec_y"])
        add_steam_plume(b, px - 0.52, -0.6 + 1.4 * stroke, 1.85, 0.72, y_base=cfg["sub_y"])

    # Centerpiece mechanical heart at x = 8.10 (center of s03_piston_heart)
    add_mechanical_heart(b, 8.10, 0.15, scale=1.55, y_base=cfg["mid_y"] - 0.04)

    # Ribbed bone cathedral arches cradling the mechanical heart
    for sign in (-1.0, 1.0):
        arch = [
            (8.10 + sign * 3.4, -3.2),
            (8.10 + sign * 2.8, -0.4),
            (8.10 + sign * 2.3, 2.3),
            (8.10 + sign * 1.2, 4.05),
        ]
        b.add_wire([arch], "bone_mid", 0.18, cfg["mid_y"] + 0.04)
        b.add_wire([[(x - sign * 0.08, z) for x, z in arch]], "bone_ridge", 0.036, cfg["spec_y"])

    # Horizontal cross-pistons feeding the heart's left & right chambers
    for sign in (-1.0, 1.0):
        x_a = 8.10 + sign * 1.85
        x_b = 8.10 + sign * 3.45
        b.add_plate(rect(min(x_a, x_b), max(x_a, x_b), -0.35, 0.35), "chrome_mid", cfg["sub_y"])
        b.add_wire([[(x_a, 0.12), (x_b, 0.12)]], "chrome_glint", 0.028, cfg["spec_y"])
        b.add_plate(rect(min(x_a, x_b) + 0.25, max(x_a, x_b) - 0.25, -0.55, 0.55), "copper_patina", cfg["sub_y"] - 0.02)

    # --- Transition manifold [14.5..18.5] & s04_coolant_veins [15..33] ---
    # Thick main upper & lower transparent coolant veins with glowing green fluid
    upper_vein = []
    lower_vein = []
    cross_vein = []
    for i in range(61):
        x = 14.4 + 19.8 * i / 60.0
        upper_vein.append((x, 2.45 + 0.85 * math.sin(x * 0.48) + 0.22 * math.cos(x * 1.15)))
        lower_vein.append((x, -2.35 + 0.78 * math.cos(x * 0.44) - 0.20 * math.sin(x * 1.05)))
        cross_vein.append((x, 0.15 + 1.65 * math.sin(x * 0.36 + 0.7)))

    add_coolant_vein(b, cross_vein, 0.34, y_base=cfg["mid_y"] + 0.04, scale=0.92, glow_key="coolant_glow")
    add_coolant_vein(b, upper_vein, 0.46, y_base=cfg["mid_y"] - 0.02, scale=1.05, glow_key="coolant_core")
    add_coolant_vein(b, lower_vein, 0.48, y_base=cfg["mid_y"] - 0.04, scale=1.05, glow_key="coolant_core")

    # Glowing coolant bubbles suspended inside the mid veins
    for k in range(28):
        bx = 16.0 + 16.5 * det_hash(k, 311)
        bz = (2.45 + 0.85 * math.sin(bx * 0.48)) if k % 2 == 0 else (-2.35 + 0.78 * math.cos(bx * 0.44))
        br = 0.09 + 0.09 * det_hash(k, 317)
        b.add_plate(ellipse_pts(bx, bz, br * 1.3, br, 12), "coolant_core", cfg["spec_y"])

    # Heavy rotary pressure valves + ribbed bone & copper junctions across s04
    for idx, vx in enumerate((17.0, 20.4, 23.8, 27.2, 30.6)):
        # Vertical bone-ribbed manifold strut connecting upper and lower veins
        strut = rect(vx - 0.42, vx + 0.42, -3.5, 4.1)
        b.add_plate(strut, "bone_dark", cfg["fill_y"] - 0.02)
        b.add_wire([[(vx - 0.42, -3.5), (vx - 0.42, 4.1)], [(vx + 0.42, -3.5), (vx + 0.42, 4.1)]], "bone_mid", 0.036, cfg["sub_y"])
        # Copper valve housing + spoked wheel at upper/lower alternating junctions
        vz = 2.45 + 0.85 * math.sin(vx * 0.48) if idx % 2 == 0 else -2.35 + 0.78 * math.cos(vx * 0.44)
        add_valve_wheel(b, vx, vz, 0.86, y_base=cfg["sub_y"] - 0.04, scale=1.0)
        # Smaller secondary bypass valve
        vz2 = -2.35 + 0.78 * math.cos(vx * 0.44) if idx % 2 == 0 else 2.45 + 0.85 * math.sin(vx * 0.48)
        add_valve_wheel(b, vx + 0.65, vz2, 0.48, y_base=cfg["sub_y"] - 0.02, scale=0.72)
        # Steam puff near valve bleed nozzle
        add_steam_plume(b, vx - 0.55, vz + 0.55, 1.35, 0.52, y_base=cfg["sub_y"])


def build_near_panorama_geometry(b, x0, x1):
    """Near layer (factor 0.75): total span 4800 art px = 50.0 world units.
    s03_piston_heart: [-1..25] (core [0..24]), s04_coolant_veins: [23..49] (core [24..48]).
    Bold foreground framing at bottom & upper ribs (strictly below TOP_CLEAR_Z),
    keeping the central bullet lane wide open and transparent.
    """
    cfg = STYLE["forge_render"]
    bot_edge = -HALF_H - 0.20

    # Continuous foreground floor silhouette across s03 -> s04
    steps = 220
    xs = [x0 + (x1 - x0) * i / steps for i in range(steps + 1)]
    floor_pts = []
    for x in xs:
        vein_t = smoothstep(21.5, 25.5, x)
        f_z = -3.95 + 0.14 * vein_t + 0.22 * math.sin(x * 0.82) + 0.10 * math.cos(x * 2.1)
        floor_pts.append((x, f_z))

    b.add_ribbon(floor_pts, [(x, bot_edge) for x in xs], "iron_dark", cfg["fill_y"])
    b.add_wire([floor_pts], "copper_verdigris", 0.078, cfg["wire_y"])
    b.add_wire([[(x, z + 0.12) for x, z in floor_pts]], "chrome_glint", 0.026, cfg["spec_y"])

    # --- s03_piston_heart [-1..25]: foreground piston heads, ribbed bone arches, sinew, steam ---
    for idx, px in enumerate(np.arange(0.5, 24.5, 3.6)):
        # Heavy foreground lower piston anvil & chrome hydraulic ram
        stroke = 0.20 + 0.65 * det_hash(idx, 401)
        head_z = -2.85 + 0.55 * stroke
        anvil = [
            (px - 1.05, bot_edge),
            (px + 1.05, bot_edge),
            (px + 0.82, head_z),
            (px - 0.82, head_z),
        ]
        b.add_plate(anvil, "copper_dark", cfg["mid_y"])
        b.add_plate(rect(px - 0.45, px + 0.45, head_z - 0.55, head_z + 0.35), "chrome_mid", cfg["sub_y"])
        b.add_wire([closed(anvil)], "bronze_trim", 0.052, cfg["wire_y"])
        b.add_wire([[(px - 0.22, head_z - 0.50), (px - 0.22, head_z + 0.32)]], "chrome_glint", 0.026, cfg["fg_y"])
        # Glowing amber pressure vent on piston side
        b.add_plate(rect(px - 0.58, px + 0.58, head_z - 0.92, head_z - 0.72), "amber_glow", cfg["spec_y"])
        # Rising steam wisp from piston collar
        add_steam_plume(b, px + 0.65, head_z + 0.15, 1.40, 0.58, y_base=cfg["sub_y"])

        # Upper ribbed-bone & sinew overhang bracket (stays strictly below TOP_CLEAR_Z = 5.075)
        u_top = 4.78
        u_bot = 3.55 + 0.25 * math.sin(idx * 1.3)
        bracket = [
            (px - 1.15, u_top),
            (px + 1.15, u_top),
            (px + 0.68, u_bot),
            (px, u_bot - 0.38),
            (px - 0.68, u_bot),
        ]
        b.add_plate(bracket, "bone_dark", cfg["mid_y"])
        b.add_wire([closed(bracket)], "bone_mid", 0.048, cfg["wire_y"])
        b.add_wire([bracket[2:5]], "bone_ridge", 0.022, cfg["fg_y"])
        # Wet sinew tendon sling between overhead brackets
        sling = [
            (px + 0.85, u_top - 0.15),
            (px + 1.80, u_bot - 0.25),
            (px + 2.75, u_top - 0.15),
        ]
        b.add_wire([sling], "sinew_wet", 0.072, cfg["sub_y"])
        b.add_wire([sling], "sinew_spec", 0.020, cfg["fg_y"])
        # Hanging amber-tinted oil droplet
        dlen = 0.62 + 0.45 * det_hash(idx, 419)
        b.add_plate(droplet_poly(px, u_bot - 0.35, dlen, 0.20), "amber_dim", cfg["sub_y"])
        b.add_wire([[(px - 0.04, u_bot - 0.42), (px - 0.04, u_bot - 0.35 - dlen * 0.65)]], "amber_glow", 0.014, cfg["fg_y"])

    # --- s04_coolant_veins [23..49]: close-up transparent coolant pipes, spoked valves, drips ---
    # Bold foreground lower & upper coolant conduits curving along the frame edges
    fg_lo = []
    fg_hi = []
    for i in range(95):
        x = 22.6 + 27.6 * i / 94.0
        fg_lo.append((x, -3.55 + 0.42 * math.sin(x * 0.55) + 0.14 * math.cos(x * 1.4)))
        fg_hi.append((x, 4.15 + 0.32 * math.cos(x * 0.50) + 0.10 * math.sin(x * 1.3)))

    add_coolant_vein(b, fg_lo, 0.52, y_base=cfg["mid_y"] - 0.02, scale=1.18, glow_key="coolant_core")
    add_coolant_vein(b, fg_hi, 0.42, y_base=cfg["mid_y"] - 0.02, scale=1.08, glow_key="coolant_glow")

    # Foreground valves, bone-ribbed pipe cradles & glowing green coolant drips
    for idx, vx in enumerate(np.arange(24.6, 48.2, 4.2)):
        lz = -3.55 + 0.42 * math.sin(vx * 0.55)
        hz = 4.15 + 0.32 * math.cos(vx * 0.50)

        # Heavy foreground spoked valve wheel mounted on lower coolant vein
        add_valve_wheel(b, vx, lz + 0.15, 0.92, y_base=cfg["sub_y"] - 0.05, scale=1.12)

        # Upper copper flange & bone cradle holding overhead coolant vein
        cradle = [
            (vx - 0.85, 4.78),
            (vx + 0.85, 4.78),
            (vx + 0.58, hz - 0.52),
            (vx - 0.58, hz - 0.52),
        ]
        b.add_plate(cradle, "copper_dark", cfg["mid_y"] + 0.04)
        b.add_wire([closed(cradle)], "copper_verdigris", 0.044, cfg["wire_y"])

        # Hanging glowing green coolant droplets dripping from upper valves
        for d in range(2):
            dx = vx - 0.25 + d * 0.55
            dlen = 0.65 + 0.48 * det_hash(idx * 3 + d, 461)
            b.add_plate(droplet_poly(dx, hz - 0.48, dlen, 0.22), "coolant_glow", cfg["sub_y"])
            b.add_wire([[(dx - 0.04, hz - 0.56), (dx - 0.04, hz - 0.48 - dlen * 0.65)]], "coolant_core", 0.015, cfg["fg_y"])

        # Glowing green coolant puddle in foreground floor trough
        pool = ellipse_pts(vx + 2.0, -4.45, 1.25, 0.28, 16)
        b.add_plate(pool, "coolant_deep", cfg["sub_y"])
        b.add_wire([[(vx + 1.1, -4.36), (vx + 2.9, -4.36)]], "coolant_glow", 0.024, cfg["fg_y"])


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
    intensity = 0.74 if layer_name == "far" else (0.88 if layer_name == "mid" else 1.0)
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
            print(f"[l5_track_b] rendering {layer_name} tile {t + 1}/{tile_count} (cx={cx:.2f})", flush=True)
            bpy.ops.render.render(write_still=True)
            tile_arr = load_image_array(tile_path)
            core = tile_arr[:, TILE_BLEED_PX:TILE_BLEED_PX + tile_core_w, :]
            x_dst = t * tile_core_w
            pano_f[:, x_dst:x_dst + tile_core_w, :] = core

    cap_bullet_lane_value(pano_f, LANE_VAL_CAP)

    # Guarantee top 2 rows are fully transparent for STRIP layers (clean sky clearance)
    pano_f[-2:, :, :] = 0.0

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
        print(f"[l5_track_b] wrote {out_path} ({chunk_w}x{ART_HEIGHT})", flush=True)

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
    """1920x1080 sheet: 2 columns (s03, s04) x 5 rows (sky, far, mid, near, composite)."""
    sh = STYLE["sheet"]
    width, height = sh["width"], sh["height"]
    margin = sh["margin"]
    gap_x = sh["gap_x"]
    gap_y = sh["gap_y"]

    canvas = np.zeros((height, width, 4), dtype=np.float32)
    top_col = np.array((0.012, 0.024, 0.020), dtype=np.float32)
    bot_col = np.array((0.004, 0.008, 0.007), dtype=np.float32)
    t = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    canvas[..., :3] = bot_col * (1.0 - t) + top_col * t
    canvas[..., 3] = 1.0

    # Subtle checker grid so transparent layer regions read clearly
    for yy in range(0, height, 32):
        canvas[yy:yy + 1, :, :3] += np.array((0.012, 0.022, 0.018), dtype=np.float32)
    for xx in range(0, width, 32):
        canvas[:, xx:xx + 1, :3] += np.array((0.012, 0.022, 0.018), dtype=np.float32)

    cols = len(SEGMENTS)
    rows = 5  # sky, far, mid, near, stacked composite
    cell_w = (width - 2 * margin - (cols - 1) * gap_x) // cols
    cell_h = (height - 2 * margin - (rows - 1) * gap_y) // rows

    row_order = ("sky", "far", "mid", "near", "composite")
    row_accents = {
        "sky": (0.16, 0.42, 0.34, 1.0),
        "far": (0.22, 0.64, 0.42, 1.0),
        "mid": (0.28, 0.88, 0.44, 1.0),
        "near": (0.96, 0.58, 0.10, 1.0),
        "composite": (0.68, 0.96, 0.72, 1.0),
    }

    for r_idx, row_key in enumerate(row_order):
        y_pos = height - margin - (r_idx + 1) * cell_h - r_idx * gap_y
        accent = row_accents[row_key]
        for c_idx, (seg_id, _biome) in enumerate(SEGMENTS):
            x_pos = margin + c_idx * (cell_w + gap_x)
            draw_rect(canvas, x_pos - 2, y_pos - 2, x_pos + cell_w + 2, y_pos + cell_h + 2, (0.008, 0.014, 0.012, 0.92))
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
    print(f"[l5_track_b] wrote {sheet_path} ({width}x{height})", flush=True)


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
    print(f"[l5_track_b] complete in {time.time() - t0:.1f}s", flush=True)


BUILDERS = {
    "all": build_all,
}


def main():
    BUILDERS["all"]()


if __name__ == "__main__":
    main()
