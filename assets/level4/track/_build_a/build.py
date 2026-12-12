"""Procedural Level 4 (CEL SHOCK) track parallax builder for segments 1-2 (ART-L4A).

Renders full-length horizontal parallax layers matching the assets/level3/track
format and docs/art/LEVEL_TRACK_SPEC.md:
  - sky  (factor 0.10, LOOP):  1920x1080 opaque seamless tile per segment
  - far  (factor 0.25, STRIP): 960x1080 transparent RGBA, 192px overlap
  - mid  (factor 0.50, STRIP): 1728x1080 transparent RGBA, 192px overlap
  - near (factor 0.75, STRIP): 2496x1080 transparent RGBA, 192px overlap
  - contact_sheet.png:         1920x1080 overview of all layers + composites

Segments:
  s01_ink_gate      - a giant inked gateway of black brush strokes opening onto a pink sky
  s02_cel_boulevard - a bouncy cartoon boulevard with rubber-hose lamp posts and checkerboard road

Style: flat-shaded TOON world with heavy black ink outlines, cel shading,
saturated fills (hot pink, sunny yellow, cyan, violet), halftone dots, and
bouncy cartoon shapes built to sit with the NEON protagonist ship.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level4/track/_build_a/build.py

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
LANE_VAL_CAP = 0.66  # keeps bullet lane readable for cyan/magenta neon shots

SEGMENTS = (
    ("s01_ink_gate", "ink_gate"),
    ("s02_cel_boulevard", "cel_boulevard"),
)

LAYER_SPECS = {
    "far": {"factor": 0.25, "step_art": 768, "chunk_w": 960, "tiles": 1},
    "mid": {"factor": 0.50, "step_art": 1536, "chunk_w": 1728, "tiles": 2},
    "near": {"factor": 0.75, "step_art": 2304, "chunk_w": 2496, "tiles": 3},
}


def srgb_hex(hex_str):
    """Convert #RRGGBB sRGB hex into linear RGBA tuple for Blender shaders."""
    h = hex_str.lstrip("#")
    r, g, b = (int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))

    def to_lin(c):
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    return (to_lin(r), to_lin(g), to_lin(b), 1.0)


STYLE = copy.deepcopy(neon_style.STYLE)
STYLE.update({
    "toon_palette": {
        # Crisp near-black comic ink & warm off-white paper
        "ink_black": srgb_hex("#0b0712"),
        "ink_charcoal": srgb_hex("#1d142b"),
        "paper_cream": srgb_hex("#fff5d6"),
        "paper_white": srgb_hex("#fff8fc"),
        # Saturated hot pink / magenta cel ramps
        "pink_hi": srgb_hex("#ff7bc8"),
        "pink_mid": srgb_hex("#ff2e97"),
        "pink_shadow": srgb_hex("#a81263"),
        "pink_deep": srgb_hex("#590a3c"),
        # Sunny yellow cel ramps
        "yellow_hi": srgb_hex("#fff066"),
        "yellow_mid": srgb_hex("#ffd01a"),
        "yellow_shadow": srgb_hex("#d97e00"),
        # Electric cartoon cyan cel ramps
        "cyan_hi": srgb_hex("#7ef5ff"),
        "cyan_mid": srgb_hex("#00d4f0"),
        "cyan_shadow": srgb_hex("#007ca3"),
        # Bouncy violet cel ramps
        "violet_hi": srgb_hex("#b27bff"),
        "violet_mid": srgb_hex("#7234e0"),
        "violet_shadow": srgb_hex("#3a157a"),
        "violet_deep": srgb_hex("#220b4a"),
        # Comic road & sky cloud tones
        "cloud_fill": srgb_hex("#ffd4ec"),
        "cloud_shade": srgb_hex("#d67cb5"),
        "road_light": srgb_hex("#ffe99c"),
        "road_shade": srgb_hex("#d8a64e"),
    },
    "sky_biomes": {
        "s01_ink_gate": {
            "bottom": srgb_hex("#962364"),
            "horizon": srgb_hex("#ad2e78"),
            "mid": srgb_hex("#6c1b62"),
            "top": srgb_hex("#2a0b46"),
        },
        "s02_cel_boulevard": {
            "bottom": srgb_hex("#9b286b"),
            "horizon": srgb_hex("#b3337e"),
            "mid": srgb_hex("#701e6a"),
            "top": srgb_hex("#2e0d4d"),
        },
    },
    "toon_render": {
        "samples": 4,
        "use_glare": False,
        "view_transform": "Standard",
        "look": "None",
        "exposure": 0.0,
        "back_y": 0.56,
        "fill_y": 0.40,
        "shade_y": 0.30,
        "hi_y": 0.22,
        "mid_y": 0.12,
        "ink_y": -0.02,
        "fg_fill_y": -0.10,
        "fg_shade_y": -0.16,
        "fg_hi_y": -0.22,
        "fg_ink_y": -0.30,
        "halftone_pitch_sky": 16,
        "halftone_pitch_strip": 12,
    },
    "sheet": {
        "width": 1920,
        "height": 1080,
        "margin": 20,
        "gap_x": 18,
        "gap_y": 10,
    },
})


def tpal(name):
    return STYLE["toon_palette"][name]


def det_hash(n, seed=41):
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


def star_pts(cx, cz, r_outer, r_inner, points=4, rot=0.0):
    pts = []
    total = points * 2
    for i in range(total):
        ang = rot + math.tau * i / total
        r = r_outer if i % 2 == 0 else r_inner
        pts.append((cx + math.cos(ang) * r, cz + math.sin(ang) * r))
    return pts


def brush_stroke_poly(spine_pts, half_widths):
    """Build a tapered calligraphic brush-stroke polygon along a 2D spine."""
    n = len(spine_pts)
    if n < 2:
        return []
    left_side = []
    right_side = []
    for i in range(n):
        x, z = spine_pts[i]
        if i == 0:
            dx = spine_pts[1][0] - x
            dz = spine_pts[1][1] - z
        elif i == n - 1:
            dx = x - spine_pts[i - 1][0]
            dz = z - spine_pts[i - 1][1]
        else:
            dx = spine_pts[i + 1][0] - spine_pts[i - 1][0]
            dz = spine_pts[i + 1][1] - spine_pts[i - 1][1]
        length = math.hypot(dx, dz) or 1.0
        nx = -dz / length
        nz = dx / length
        hw = half_widths[i]
        left_side.append((x + nx * hw, z + nz * hw))
        right_side.append((x - nx * hw, z - nz * hw))
    return left_side + list(reversed(right_side))


def bouncy_building_poly(x0, x1, z_bot, z_top, lean=0.18, bulge=0.16, roof_arch=0.22):
    """Cartoon squash-and-stretch building silhouette with curved sides and roof."""
    pts = []
    steps = 6
    # Left wall rising with outward cartoon bulge and playful lean
    for i in range(steps + 1):
        t = i / steps
        x = x0 + lean * t - bulge * math.sin(t * math.pi)
        z = z_bot + (z_top - z_bot) * t
        pts.append((x, z))
    # Bouncy arched roofline
    for i in range(1, steps):
        t = i / steps
        x = (x0 + lean) + ((x1 + lean) - (x0 + lean)) * t
        z = z_top + roof_arch * math.sin(t * math.pi)
        pts.append((x, z))
    # Right wall descending with outward bulge
    for i in range(steps, -1, -1):
        t = i / steps
        x = x1 + lean * t + bulge * math.sin(t * math.pi)
        z = z_bot + (z_top - z_bot) * t
        pts.append((x, z))
    return pts


def cloud_puffs(cx, cz, width, height, puffs=5, seed=11):
    """Return list of (px, pz, rx, rz) discs forming a bouncy cartoon cloud."""
    discs = []
    for i in range(puffs):
        t = i / max(1, puffs - 1)
        px = cx + (t - 0.5) * width
        arch = math.sin(t * math.pi)
        pz = cz + arch * height * 0.42 + (det_hash(i, seed) - 0.5) * height * 0.12
        rx = width * (0.18 + 0.14 * arch)
        rz = height * (0.34 + 0.24 * arch)
        discs.append((px, pz, rx, rz))
    return discs


# ---------------------------------------------------------------------------
# Blender scene, flat cel materials, batching, and image I/O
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
    mat.node_tree.links.new(mix.outputs[0], out.inputs[0])
    mat.surface_render_method = "BLENDED"
    return mat


def sky_gradient_material(name, stops):
    """Vertical cel-stepped-blend sky gradient across [-HALF_H, +HALF_H]."""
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
    """Flat-shaded cel palette + heavy black ink + translucent halftone glow cones."""
    s = intensity_scale
    mats = {}
    for k in STYLE["toon_palette"]:
        strength = 1.0 if k.startswith("ink_") else s
        mats[k] = emission_material(k, tpal(k), strength)
    mats["cone_yellow"] = alpha_emission_material("cone_yellow", tpal("yellow_mid"), 0.24, 1.0 * s)
    mats["cone_cyan"] = alpha_emission_material("cone_cyan", tpal("cyan_mid"), 0.22, 1.0 * s)
    mats["ray_pink"] = alpha_emission_material("ray_pink", tpal("pink_hi"), 0.22, 1.0 * s)
    mats["ray_yellow"] = alpha_emission_material("ray_yellow", tpal("yellow_hi"), 0.18, 1.0 * s)
    return mats


class MeshBatcher:
    """Batches 2D flat cel plates and heavy beveled ink outlines into Blender objects."""

    def __init__(self, mats):
        self.mats = mats
        self.plates = {}
        self.wires = {}

    def add_plate(self, outline, mat_key, y=None):
        if len(outline) < 3:
            return
        yy = STYLE["toon_render"]["fill_y"] if y is None else y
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
        yy = STYLE["toon_render"]["fill_y"] if y is None else y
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

    def add_wire(self, polylines, mat_key, radius=0.055, y=None):
        yy = STYLE["toon_render"]["ink_y"] if y is None else y
        key = (mat_key, round(radius, 4), round(yy, 3))
        bucket = self.wires.setdefault(key, [])
        for poly in polylines:
            if len(poly) >= 2:
                bucket.append(poly)

    def add_inked_plate(self, outline, fill_key, ink_radius=0.055, fill_y=None, ink_y=None):
        """Draw a cel-filled polygon with a bold black ink contour."""
        self.add_plate(outline, fill_key, y=fill_y)
        self.add_wire([closed(outline)], "ink_black", radius=ink_radius, y=ink_y)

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
            curve.bevel_resolution = 2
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
    cam_data = bpy.data.cameras.new("toon_ortho_cam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = ortho_width
    cam_data.clip_start = 0.01
    cam_data.clip_end = 100.0
    cam = bpy.data.objects.new("toon_ortho_cam", cam_data)
    bpy.context.collection.objects.link(cam)
    cam.location = (0.0, -STYLE["camera"]["distance"], 0.0)
    direction = Vector((0.0, 0.0, 0.0)) - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam

    cfg = STYLE["toon_render"]
    scene.render.engine = STYLE["render"]["engine"]
    scene.eevee.taa_render_samples = cfg["samples"]
    scene.render.resolution_x = render_w
    scene.render.resolution_y = render_h
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    scene.render.film_transparent = transparent

    try:
        scene.view_settings.view_transform = cfg["view_transform"]
        scene.view_settings.look = cfg["look"]
        scene.view_settings.exposure = cfg["exposure"]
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


def apply_comic_halftone_sky(arr, pitch=16):
    """Apply crisp Ben-Day halftone dots to the upper sky and lower horizon bands.

    Pitch divides 1920 cleanly (1920 / 16 = 120) so horizontal tiling stays seamless.
    """
    h, w, _ = arr.shape
    ys = np.arange(h, dtype=np.float32)[:, None]
    xs = np.arange(w, dtype=np.float32)[None, :]

    # Staggered 45-degree comic halftone lattice (exact integer period = pitch)
    row_idx = np.floor(ys / pitch)
    x_shift = (row_idx % 2) * (pitch * 0.5)
    gx = ((xs + x_shift) % pitch) - pitch * 0.5
    gy = (ys % pitch) - pitch * 0.5
    dist = np.sqrt(gx * gx + gy * gy)

    # Top sky halftone band (Blender bottom-up: top is high y)
    top_t = np.clip((ys - h * 0.62) / (h * 0.38), 0.0, 1.0)
    top_r = top_t * (pitch * 0.34)
    top_dots = (dist < top_r) & (top_t > 0.08)

    # Lower horizon halftone band (warm hot-pink comic dots near bottom)
    bot_t = np.clip((h * 0.28 - ys) / (h * 0.28), 0.0, 1.0)
    bot_r = bot_t * (pitch * 0.30)
    bot_dots = (dist < bot_r) & (bot_t > 0.08)

    out = arr.copy()
    # Darken upper dots slightly toward deep violet ink; brighten lower dots toward sunny coral
    dot_violet = np.array((0.14, 0.03, 0.28), dtype=np.float32)
    dot_coral = np.array((0.88, 0.34, 0.62), dtype=np.float32)
    out[..., :3] = np.where(top_dots[..., None], out[..., :3] * 0.68 + dot_violet * 0.32, out[..., :3])
    out[..., :3] = np.where(bot_dots[..., None], out[..., :3] * 0.78 + dot_coral * 0.22, out[..., :3])
    return np.clip(out, 0.0, 1.0)


def apply_comic_halftone_strip(arr, pitch=12):
    """Apply subtle comic halftone dots onto non-ink cel-filled regions of a panorama."""
    h, w, _ = arr.shape
    ys = np.arange(h, dtype=np.float32)[:, None]
    xs = np.arange(w, dtype=np.float32)[None, :]
    row_idx = np.floor(ys / pitch)
    x_shift = (row_idx % 2) * (pitch * 0.5)
    gx = ((xs + x_shift) % pitch) - pitch * 0.5
    gy = (ys % pitch) - pitch * 0.5
    dist = np.sqrt(gx * gx + gy * gy)

    # Only dot opaque, non-black-ink pixels in the lower-mid and upper-mid cel bands
    lum = np.max(arr[..., :3], axis=2)
    opaque_color = (arr[..., 3] > 0.85) & (lum > 0.18)
    band_weight = np.clip(np.abs((ys / float(h)) - 0.5) * 2.2 - 0.15, 0.0, 1.0)
    dot_mask = opaque_color & (dist < band_weight * (pitch * 0.26))

    out = arr.copy()
    out[..., :3] = np.where(dot_mask[..., None], out[..., :3] * 0.84, out[..., :3])
    return np.clip(out, 0.0, 1.0)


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
    """Build one periodic 20-unit wide pink toon sky tile with clouds & comic accents."""
    reset_scene()
    add_sky_backing(seg_id)
    mats = make_materials(intensity_scale=0.58)
    b = MeshBatcher(mats)
    w = SKY_WIDTH_WU
    hw = w * 0.5

    def add_periodic_plate(pts, mat_key, y):
        for shift in (-w, 0.0, w):
            shifted = [(x + shift, z) for x, z in pts]
            if max(p[0] for p in shifted) >= -hw - 1.8 and min(p[0] for p in shifted) <= hw + 1.8:
                b.add_plate(shifted, mat_key, y)

    def add_periodic_wire(pts, mat_key, radius, y):
        for shift in (-w, 0.0, w):
            shifted = [(x + shift, z) for x, z in pts]
            if max(p[0] for p in shifted) >= -hw - 1.8 and min(p[0] for p in shifted) <= hw + 1.8:
                b.add_wire([shifted], mat_key, radius, y)

    def add_cartoon_cloud(cx, cz, cw, ch, puffs, seed):
        discs = cloud_puffs(cx, cz, cw, ch, puffs=puffs, seed=seed)
        # Flat bottom bar connects puffs cleanly
        bar_l = cx - cw * 0.50
        bar_r = cx + cw * 0.50
        bar_b = cz - ch * 0.24
        bar_t = cz + ch * 0.14
        # Thick black ink silhouette behind the cloud
        for px, pz, rx, rz in discs:
            add_periodic_plate(ellipse_pts(px, pz, rx + 0.09, rz + 0.09, 20), "ink_black", 1.10)
        add_periodic_plate(rect(bar_l - 0.09, bar_r + 0.09, bar_b - 0.09, bar_t + 0.05), "ink_black", 1.10)
        # Main warm pink-white cloud fill
        for px, pz, rx, rz in discs:
            add_periodic_plate(ellipse_pts(px, pz, rx, rz, 20), "cloud_fill", 0.96)
        add_periodic_plate(rect(bar_l, bar_r, bar_b, bar_t), "cloud_fill", 0.96)
        # Cel shadow along the underside
        for px, pz, rx, rz in discs:
            add_periodic_plate(ellipse_pts(px + 0.04, pz - rz * 0.28, rx * 0.86, rz * 0.56, 16), "cloud_shade", 0.88)
        add_periodic_plate(rect(bar_l + 0.04, bar_r - 0.04, bar_b, bar_b + ch * 0.16), "cloud_shade", 0.88)

    # Radiant comic speed-burst rays fanning softly from the pink horizon
    ray_origins = (-5.0, 5.0) if seg_id == "s01_ink_gate" else (-3.5, 6.5)
    for r_idx, rx0 in enumerate(ray_origins):
        for k in range(7):
            ang = 0.22 + k * 0.44 + r_idx * 0.15
            da = 0.11
            ray = [
                (rx0, -2.6),
                (rx0 + math.cos(ang - da) * 9.5, -2.6 + math.sin(ang - da) * 9.5),
                (rx0 + math.cos(ang + da) * 9.5, -2.6 + math.sin(ang + da) * 9.5),
            ]
            add_periodic_plate(ray, "ray_pink" if k % 2 == 0 else "ray_yellow", 1.55)

    # Bouncy cel-shaded cartoon cloud bank across upper and horizon skies
    if seg_id == "s01_ink_gate":
        cloud_specs = [
            (-7.0, 2.75, 4.4, 1.35, 5, 11),
            (-1.2, 3.55, 3.6, 1.10, 4, 17),
            (4.8, 2.55, 4.8, 1.45, 5, 23),
            (-4.2, -2.15, 5.0, 1.25, 5, 29),
            (3.2, -2.45, 4.6, 1.15, 5, 31),
        ]
    else:
        cloud_specs = [
            (-6.4, 3.15, 4.2, 1.28, 5, 41),
            (0.4, 2.65, 4.9, 1.40, 5, 47),
            (6.8, 3.45, 3.7, 1.12, 4, 53),
            (-3.2, -2.30, 4.8, 1.20, 5, 59),
            (4.8, -2.10, 5.1, 1.30, 5, 61),
        ]
    for spec in cloud_specs:
        add_cartoon_cloud(*spec)

    # Playful cartoon 4-point sparkle stars & halftone sun/moon emblem
    if seg_id == "s01_ink_gate":
        # Stylized cel sun disc peeking high on the pink sky
        sx, sz = 0.0, 0.85
        add_periodic_plate(ellipse_pts(sx, sz, 1.62, 1.62, 32), "ink_black", 1.26)
        add_periodic_plate(ellipse_pts(sx, sz, 1.50, 1.50, 32), "yellow_mid", 1.18)
        add_periodic_plate(ellipse_pts(sx + 0.16, sz - 0.18, 1.32, 1.32, 28), "yellow_shadow", 1.14)
        add_periodic_plate(ellipse_pts(sx - 0.36, sz + 0.36, 0.42, 0.24, 16), "yellow_hi", 1.08)
    else:
        # Cartoon crescent/cel emblem + distant bouncy blimp silhouette for the boulevard
        bx, bz = 2.6, 1.45
        add_periodic_plate(ellipse_pts(bx, bz, 1.55, 0.68, 24), "ink_black", 1.24)
        add_periodic_plate(ellipse_pts(bx, bz, 1.44, 0.58, 24), "cyan_mid", 1.16)
        add_periodic_plate(ellipse_pts(bx, bz - 0.16, 1.34, 0.32, 20), "cyan_shadow", 1.12)
        add_periodic_plate(rect(bx - 0.48, bx + 0.48, bz - 0.82, bz - 0.54), "ink_black", 1.24)
        add_periodic_plate(rect(bx - 0.40, bx + 0.40, bz - 0.76, bz - 0.58), "yellow_mid", 1.14)

    for k in range(14):
        mx = -hw + w * det_hash(k, 71 + len(seg_id))
        mz = -3.4 + 7.6 * det_hash(k, 79 + len(seg_id))
        rad = 0.14 + 0.14 * det_hash(k, 83)
        outer = star_pts(mx, mz, rad + 0.05, rad * 0.42 + 0.04, points=4)
        inner = star_pts(mx, mz, rad, rad * 0.35, points=4)
        fill_k = "yellow_hi" if k % 3 == 0 else ("cyan_hi" if k % 3 == 1 else "paper_white")
        add_periodic_plate(outer, "ink_black", 0.66)
        add_periodic_plate(inner, fill_k, 0.58)

    b.flush()
    cam = setup_camera_and_render(SKY_WIDTH_ART, ART_HEIGHT, SKY_WIDTH_WU, transparent=False)
    cam.location.x = 0.0

    with tempfile.TemporaryDirectory(prefix="l4-sky-") as tmpdir:
        raw_path = os.path.join(tmpdir, f"{seg_id}_sky.png")
        bpy.context.scene.render.filepath = raw_path
        bpy.ops.render.render(write_still=True)
        arr = load_image_array(raw_path)

    arr = apply_comic_halftone_sky(arr, pitch=STYLE["toon_render"]["halftone_pitch_sky"])
    arr = finalize_seamless_opaque(arr)
    out_path = os.path.join(TRACK_OUT_DIR, seg_id, "sky.png")
    save_image_array(out_path, arr)
    print(f"[l4_track_a] wrote {out_path} ({arr.shape[1]}x{arr.shape[0]})", flush=True)
    return arr


# ---------------------------------------------------------------------------
# Continuous STRIP builders (far, mid, near) spanning s01_ink_gate -> s02_cel_boulevard
# ---------------------------------------------------------------------------
def build_far_panorama_geometry(b, x0, x1):
    """Far layer (factor 0.25): total span 1728 art px = 18.0 world units.
    s01_ink_gate: [0..8], s02_cel_boulevard: [8..16] (with 1.0 wu overlap margins).
    """
    cfg = STYLE["toon_render"]
    top_edge = HALF_H + 0.15
    bot_edge = -HALF_H - 0.15

    # Continuous bouncy cartoon hills along the horizon (smooth s01 -> s02)
    steps = 100
    xs = [x0 + (x1 - x0) * i / steps for i in range(steps + 1)]
    hill_back = []
    hill_front = []
    for x in xs:
        blvd_t = smoothstep(6.2, 9.8, x)
        zb = -2.35 + 0.65 * abs(math.sin(x * 0.58)) + 0.18 * math.cos(x * 1.4) - 0.25 * blvd_t
        zf = -3.10 + 0.52 * abs(math.cos(x * 0.72 + 0.4)) + 0.14 * math.sin(x * 1.8)
        hill_back.append((x, zb))
        hill_front.append((x, zf))

    b.add_ribbon(hill_back, [(x, bot_edge) for x in xs], "violet_mid", cfg["back_y"])
    b.add_wire([hill_back], "ink_black", 0.075, cfg["fill_y"] + 0.04)
    b.add_ribbon(hill_front, [(x, bot_edge) for x in xs], "violet_shadow", cfg["fill_y"])
    b.add_wire([hill_front], "ink_black", 0.085, cfg["ink_y"])

    # Upper comic ink-wash cloud/canopy garlands spanning top so far layer is vertically balanced
    for idx, cx in enumerate(np.arange(0.0, 17.5, 3.2)):
        cz = 4.65 + 0.28 * math.sin(idx * 1.3)
        discs = cloud_puffs(cx, cz, 3.2, 1.15, puffs=4, seed=101 + idx)
        for px, pz, rx, rz in discs:
            b.add_plate(ellipse_pts(px, pz, rx + 0.09, rz + 0.09, 16), "ink_black", cfg["fill_y"])
            b.add_plate(ellipse_pts(px, pz, rx, rz, 16), "violet_hi" if idx % 2 == 0 else "pink_hi", cfg["shade_y"])
            b.add_plate(ellipse_pts(px, pz - rz * 0.25, rx * 0.82, rz * 0.50, 14), "violet_mid", cfg["hi_y"])

    # --- s01_ink_gate [-1..9]: distant monumental inked torii/brush-arch silhouettes ---
    for idx, gx in enumerate((1.6, 5.2)):
        # Distant sweeping top brush beam
        beam_spine = [
            (gx - 2.3, 2.35),
            (gx - 1.1, 1.95),
            (gx, 1.85),
            (gx + 1.1, 1.95),
            (gx + 2.3, 2.40),
        ]
        beam_w = [0.16, 0.28, 0.34, 0.28, 0.14]
        beam_poly = brush_stroke_poly(beam_spine, beam_w)
        b.add_plate(beam_poly, "ink_black", cfg["mid_y"])
        # Inner cel highlight strip on the distant arch
        b.add_wire([[(x, z + 0.06) for x, z in beam_spine[1:4]]], "pink_mid", 0.045, cfg["ink_y"])

        # Twin distant inked gate pillars
        for sign in (-1.0, 1.0):
            px = gx + sign * 1.25
            pillar_spine = [(px, -3.5), (px - sign * 0.10, -0.8), (px, 2.15)]
            pillar_poly = brush_stroke_poly(pillar_spine, [0.30, 0.22, 0.24])
            b.add_plate(pillar_poly, "ink_black", cfg["mid_y"])
            # Cel cyan/yellow trim band near pillar cap
            b.add_inked_plate(
                rect(px - 0.24, px + 0.24, 1.15, 1.48),
                "cyan_mid" if idx == 0 else "yellow_mid",
                ink_radius=0.045,
                fill_y=cfg["hi_y"],
                ink_y=cfg["ink_y"],
            )

    # --- s02_cel_boulevard [7.5..17.5]: bouncy cartoon skyline with curved leaning towers ---
    bldg_colors = (
        ("pink_mid", "pink_shadow", "yellow_mid"),
        ("cyan_mid", "cyan_shadow", "paper_cream"),
        ("violet_hi", "violet_mid", "cyan_hi"),
        ("yellow_mid", "yellow_shadow", "pink_mid"),
    )
    bx = 7.8
    idx = 0
    while bx < 17.2:
        bw = 1.15 + 0.65 * det_hash(idx, 131)
        bh = 2.6 + 2.4 * det_hash(idx, 137)
        lean = (det_hash(idx, 143) - 0.5) * 0.55
        fill_k, shade_k, win_k = bldg_colors[idx % len(bldg_colors)]
        z_bot = -3.4
        z_top = z_bot + bh
        poly = bouncy_building_poly(bx, bx + bw, z_bot, z_top, lean=lean, bulge=0.14, roof_arch=0.22)
        b.add_inked_plate(poly, fill_k, ink_radius=0.068, fill_y=cfg["mid_y"], ink_y=cfg["ink_y"])
        # Hard cel shadow band on the right third of each building
        shade_poly = bouncy_building_poly(
            bx + bw * 0.62, bx + bw, z_bot, z_top, lean=lean, bulge=0.08, roof_arch=0.12
        )
        b.add_plate(shade_poly, shade_k, cfg["mid_y"] - 0.03)
        # Bouncy cartoon windows
        n_rows = max(2, int(bh / 0.85))
        for r in range(n_rows):
            wz = z_bot + 0.65 + r * 0.72
            if wz + 0.35 > z_top - 0.25:
                break
            t_h = (wz - z_bot) / max(0.1, bh)
            wx_c = bx + bw * 0.42 + lean * t_h
            w_rect = rect(wx_c - bw * 0.22, wx_c + bw * 0.22, wz, wz + 0.34)
            b.add_inked_plate(w_rect, win_k, ink_radius=0.030, fill_y=cfg["hi_y"], ink_y=cfg["ink_y"])
        bx += bw * 0.88 + 0.22
        idx += 1


def build_mid_panorama_geometry(b, x0, x1):
    """Mid layer (factor 0.50): total span 3264 art px = 34.0 world units.
    s01_ink_gate: [0..16], s02_cel_boulevard: [16..32] (with 1.0 wu overlap margins).
    """
    cfg = STYLE["toon_render"]
    top_edge = HALF_H + 0.15
    bot_edge = -HALF_H - 0.15

    # Continuous bouncy cartoon baseboard/sidewalk hedge transitioning s01 -> s02
    steps = 140
    xs = [x0 + (x1 - x0) * i / steps for i in range(steps + 1)]
    low_wall = []
    for x in xs:
        blvd_t = smoothstep(14.0, 17.5, x)
        z = -3.65 + 0.28 * abs(math.sin(x * 1.15)) * (1.0 - 0.35 * blvd_t) + 0.15 * blvd_t
        low_wall.append((x, z))
    b.add_ribbon(low_wall, [(x, bot_edge) for x in xs], "violet_deep", cfg["back_y"])
    b.add_wire([low_wall], "ink_black", 0.085, cfg["ink_y"])

    # --- s01_ink_gate [-1..16.5]: GIANT INKED GATEWAY OF BLACK BRUSH STROKES ---
    # Grand sweeping overhead calligraphy lintels opening onto the pink sky
    gate_centers = (4.2, 11.4)
    for g_idx, gx in enumerate(gate_centers):
        span = 4.6 if g_idx == 0 else 4.2
        # Primary massive brush-stroke crossbeam (kasagi) with dramatic upturned tips
        top_spine = []
        top_w = []
        for i in range(19):
            t = -1.0 + 2.0 * i / 18.0
            sx = gx + t * span
            sz = 2.95 + 1.15 * (t * t) + 0.14 * math.sin(t * math.pi * 2.0)
            w_t = 0.46 * (1.0 - 0.55 * abs(t)) + 0.14 * (t * t)
            top_spine.append((sx, sz))
            top_w.append(w_t)
        b.add_plate(brush_stroke_poly(top_spine, top_w), "ink_black", cfg["mid_y"])
        # Bold cel highlight stroke tucked along the top edge of the brush lintel
        hi_spine = [(x, z + 0.22) for x, z in top_spine[3:-3]]
        b.add_wire([hi_spine], "pink_mid" if g_idx == 0 else "cyan_mid", 0.065, cfg["ink_y"] - 0.02)

        # Secondary lower brush crossbar (nuki) with tapered calligraphy stroke
        sub_spine = [(gx - span * 0.85, 2.05), (gx, 1.88), (gx + span * 0.85, 2.10)]
        b.add_plate(brush_stroke_poly(sub_spine, [0.16, 0.26, 0.14]), "ink_black", cfg["mid_y"] - 0.02)

        # Twin towering tapered brush-stroke gate pillars
        for sign in (-1.0, 1.0):
            px = gx + sign * (span * 0.58)
            p_spine = [
                (px + sign * 0.28, -4.4),
                (px + sign * 0.08, -1.6),
                (px - sign * 0.06, 1.2),
                (px + sign * 0.04, 3.35),
            ]
            p_w = [0.58, 0.42, 0.36, 0.46]
            b.add_plate(brush_stroke_poly(p_spine, p_w), "ink_black", cfg["mid_y"])
            # Vibrant cel-shaded pillar sash & collar
            collar = rect(px - 0.46, px + 0.46, 1.55, 2.15)
            b.add_inked_plate(
                collar,
                "yellow_mid" if sign < 0 else "cyan_mid",
                ink_radius=0.060,
                fill_y=cfg["hi_y"],
                ink_y=cfg["ink_y"],
            )
            # Cel shadow half on collar
            b.add_plate(
                rect(px + 0.05, px + 0.44, 1.57, 2.13),
                "yellow_shadow" if sign < 0 else "cyan_shadow",
                cfg["hi_y"] - 0.02,
            )
            # Pillar plinth stone at base
            plinth = bouncy_building_poly(px - 0.72, px + 0.72, -4.6, -3.15, lean=0.0, bulge=0.10, roof_arch=0.10)
            b.add_inked_plate(plinth, "violet_mid", ink_radius=0.070, fill_y=cfg["fill_y"], ink_y=cfg["ink_y"])

        # Center hanging comic nameplate plaque on the giant ink gate
        plaque = rect(gx - 0.62, gx + 0.62, 1.72, 2.92)
        b.add_inked_plate(plaque, "pink_mid", ink_radius=0.065, fill_y=cfg["hi_y"], ink_y=cfg["ink_y"])
        b.add_plate(rect(gx - 0.42, gx + 0.42, 1.94, 2.70), "yellow_mid", cfg["hi_y"] - 0.03)
        b.add_plate(star_pts(gx, 2.32, 0.28, 0.12, points=4), "ink_black", cfg["ink_y"] - 0.02)

        # Expressive flying black ink splatters & brush flicks around the gate tips
        for s_idx in range(8):
            ang = det_hash(g_idx * 17 + s_idx, 203) * math.tau
            dist = 0.75 + 1.35 * det_hash(g_idx * 17 + s_idx, 209)
            sx = gx + (span * 0.85 if s_idx % 2 == 0 else -span * 0.85) + math.cos(ang) * dist
            sz = 3.25 + math.sin(ang) * dist * 0.75
            sr = 0.10 + 0.18 * det_hash(g_idx * 17 + s_idx, 211)
            b.add_plate(ellipse_pts(sx, sz, sr * 1.3, sr, 12), "ink_black", cfg["ink_y"])

    # --- s02_cel_boulevard [15.8..33.5]: bouncy cartoon storefronts, striped awnings & overhead wires ---
    shop_styles = (
        ("pink_mid", "pink_shadow", "yellow_mid", "paper_cream"),
        ("cyan_mid", "cyan_shadow", "pink_mid", "paper_cream"),
        ("yellow_mid", "yellow_shadow", "violet_mid", "cyan_hi"),
        ("violet_hi", "violet_mid", "cyan_mid", "yellow_mid"),
    )
    sx = 16.4
    s_idx = 0
    while sx < 32.8:
        sw = 2.45 + 0.95 * det_hash(s_idx, 241)
        sh = 2.65 + 1.35 * det_hash(s_idx, 247)
        lean = (det_hash(s_idx, 251) - 0.5) * 0.45
        fill_k, shade_k, awn_a, awn_b = shop_styles[s_idx % len(shop_styles)]
        z_bot = -3.85
        z_top = z_bot + sh
        poly = bouncy_building_poly(sx, sx + sw, z_bot, z_top, lean=lean, bulge=0.18, roof_arch=0.26)
        b.add_inked_plate(poly, fill_k, ink_radius=0.075, fill_y=cfg["fill_y"], ink_y=cfg["ink_y"])
        # Hard cel shadow band
        b.add_plate(
            bouncy_building_poly(sx + sw * 0.66, sx + sw, z_bot, z_top, lean=lean, bulge=0.10, roof_arch=0.12),
            shade_k,
            cfg["shade_y"],
        )

        # Scalloped striped cartoon storefront awning
        awn_z = z_bot + 1.45
        stripes = 4
        stripe_w = (sw + 0.20) / stripes
        for k in range(stripes):
            ax0 = sx - 0.10 + k * stripe_w + lean * 0.42
            ax1 = ax0 + stripe_w
            st_poly = [
                (ax0 + 0.08, awn_z + 0.48),
                (ax1 - 0.04, awn_z + 0.48),
                (ax1, awn_z),
                ((ax0 + ax1) * 0.5, awn_z - 0.18),
                (ax0, awn_z),
            ]
            b.add_inked_plate(
                st_poly,
                awn_a if k % 2 == 0 else awn_b,
                ink_radius=0.042,
                fill_y=cfg["hi_y"],
                ink_y=cfg["ink_y"],
            )

        # Arched cartoon display window below the awning
        wx0 = sx + sw * 0.18 + lean * 0.22
        wx1 = sx + sw * 0.82 + lean * 0.22
        win = rect(wx0, wx1, z_bot + 0.30, awn_z - 0.15)
        b.add_inked_plate(win, "ink_charcoal", ink_radius=0.048, fill_y=cfg["mid_y"], ink_y=cfg["ink_y"])
        # Diagonal cel specular slash across the glass
        b.add_plate(
            [(wx0 + 0.12, z_bot + 0.42), (wx0 + 0.36, z_bot + 0.42), (wx0 + 0.66, awn_z - 0.24), (wx0 + 0.42, awn_z - 0.24)],
            "cyan_hi",
            cfg["hi_y"] - 0.02,
        )

        # Bouncy rooftop cartoon signboards / pennants framing the upper mid layer
        if s_idx % 2 == 0:
            sign_cx = sx + sw * 0.5 + lean
            sign_cz = min(4.35, z_top + 1.05)
            b.add_wire([[(sign_cx - 0.45, z_top), (sign_cx - 0.45, sign_cz - 0.35)],
                        [(sign_cx + 0.45, z_top), (sign_cx + 0.45, sign_cz - 0.35)]], "ink_black", 0.060, cfg["ink_y"])
            sign_box = rect(sign_cx - 0.95, sign_cx + 0.95, sign_cz - 0.48, sign_cz + 0.48)
            b.add_inked_plate(sign_box, "yellow_mid" if s_idx % 4 == 0 else "pink_mid", ink_radius=0.065, fill_y=cfg["hi_y"], ink_y=cfg["ink_y"])
            b.add_plate(star_pts(sign_cx, sign_cz, 0.30, 0.13, points=5), "cyan_hi", cfg["hi_y"] - 0.03)

        sx += sw + 0.52
        s_idx += 1

    # Bouncy overhead telephone/festoon wires with comic pennants spanning s02 upper sky
    for idx, wx0 in enumerate(np.arange(15.5, 32.0, 4.2)):
        wx1 = wx0 + 4.2
        wire_pts = []
        for i in range(15):
            t = i / 14.0
            wx = wx0 + (wx1 - wx0) * t
            wz = 4.35 - 0.85 * math.sin(t * math.pi)
            wire_pts.append((wx, wz))
        b.add_wire([wire_pts], "ink_black", 0.052, cfg["ink_y"])
        # Colorful triangular cartoon festival pennants hanging off the wire
        for p in (3, 7, 11):
            px, pz = wire_pts[p]
            pennant = [(px - 0.24, pz), (px + 0.24, pz), (px, pz - 0.55)]
            col = ("pink_mid", "yellow_mid", "cyan_mid")[(idx + p) % 3]
            b.add_inked_plate(pennant, col, ink_radius=0.038, fill_y=cfg["hi_y"], ink_y=cfg["ink_y"])


def build_near_panorama_geometry(b, x0, x1):
    """Near layer (factor 0.75): total span 4800 art px = 50.0 world units.
    s01_ink_gate: [0..24], s02_cel_boulevard: [24..48] (with 1.0 wu overlap margins).
    Heavy comic ink-brush gateway framing in s01 transitioning smoothly into
    s02's checkerboard road, rubber-hose lamp posts, and bouncy overhead festoons.
    """
    cfg = STYLE["toon_render"]
    top_edge = HALF_H + 0.20
    bot_edge = -HALF_H - 0.20

    # --- Continuous foreground roadbed / threshold plinth along bottom (smooth s01->s02) ---
    road_top_z = -4.05
    curb_top_z = -3.82
    b.add_plate(rect(x0, x1, bot_edge, curb_top_z), "ink_black", cfg["fg_fill_y"] + 0.04)

    # s01 inked gateway stone threshold along [-1..24.2]
    b.add_plate(rect(x0, 24.4, bot_edge, road_top_z), "violet_deep", cfg["fg_fill_y"])
    b.add_plate(rect(x0, 24.4, road_top_z, curb_top_z), "pink_mid", cfg["fg_shade_y"])
    b.add_wire([[(x0, curb_top_z), (x1, curb_top_z)], [(x0, road_top_z), (x1, road_top_z)]], "ink_black", 0.085, cfg["fg_ink_y"])

    # --- s01_ink_gate [-1..24.5]: dramatic foreground black brush-stroke frame & ink drips ---
    # Sweeping overhead black ink brush strokes framing the top of the gateway
    for idx, bx in enumerate(np.arange(0.5, 24.0, 4.6)):
        arch_spine = []
        arch_w = []
        for i in range(15):
            t = -1.0 + 2.0 * i / 14.0
            ax = bx + t * 2.55
            az = 4.35 + 0.72 * (t * t) + 0.16 * math.sin(idx + t * 2.0)
            arch_spine.append((ax, az))
            arch_w.append(0.42 + 0.26 * (1.0 - t * t))
        b.add_plate(brush_stroke_poly(arch_spine, arch_w), "ink_black", cfg["fg_fill_y"])
        # Bold cel accent stroke nestled inside the brush overhang
        b.add_wire([[(x, z - 0.20) for x, z in arch_spine[3:-3]]], ("pink_hi" if idx % 2 == 0 else "cyan_hi"), 0.052, cfg["fg_ink_y"])

        # Hanging cartoon ink droplets dripping off the brush arch
        drip_x = bx + (det_hash(idx, 307) - 0.5) * 1.4
        drip_len = 0.75 + 0.55 * det_hash(idx, 311)
        drip_spine = [(drip_x, 4.35), (drip_x, 4.35 - drip_len * 0.65), (drip_x, 4.35 - drip_len)]
        b.add_plate(brush_stroke_poly(drip_spine, [0.16, 0.07, 0.18]), "ink_black", cfg["fg_fill_y"])
        b.add_plate(ellipse_pts(drip_x - 0.05, 4.35 - drip_len + 0.06, 0.05, 0.08, 10), "paper_white", cfg["fg_ink_y"])

        # Foreground inked gateway bollards & diagonal comic speed stripes along bottom curb
        bol_x = bx + 1.2
        bol = bouncy_building_poly(bol_x - 0.42, bol_x + 0.42, road_top_z, -2.95, lean=0.06, bulge=0.08, roof_arch=0.14)
        b.add_inked_plate(bol, "yellow_mid" if idx % 2 == 0 else "cyan_mid", ink_radius=0.068, fill_y=cfg["fg_fill_y"], ink_y=cfg["fg_ink_y"])
        b.add_plate(rect(bol_x - 0.34, bol_x + 0.34, -3.55, -3.32), "ink_black", cfg["fg_hi_y"])

    # Heavy black brush-stroke ceiling border across s01 top edge
    b.add_plate(rect(x0, 24.8, 4.65, top_edge), "ink_black", cfg["fg_fill_y"] + 0.02)

    # --- s02_cel_boulevard [23.8..49.5]: CHECKERBOARD ROAD + RUBBER-HOSE LAMP POSTS ---
    # 1) Bold cartoon perspective-slanted CHECKERBOARD ROAD along bottom (2 rows of tiles)
    b.add_plate(rect(23.8, x1, road_top_z, curb_top_z), "cyan_mid", cfg["fg_shade_y"])
    b.add_plate(rect(23.8, x1, bot_edge, road_top_z), "ink_black", cfg["fg_fill_y"] + 0.01)

    tile_w = 1.25
    row_zs = [
        (road_top_z, -4.82, 0.38, "road_light"),
        (-4.82, bot_edge, 0.56, "paper_cream"),
    ]
    for r_idx, (z_top, z_bot, slant, light_key) in enumerate(row_zs):
        tx = 23.6
        c_idx = 0
        while tx < x1 + tile_w:
            if (c_idx + r_idx) % 2 == 0:
                quad = [
                    (tx, z_top),
                    (tx + tile_w, z_top),
                    (tx + tile_w - slant, z_bot),
                    (tx - slant, z_bot),
                ]
                b.add_plate(quad, light_key, cfg["fg_shade_y"])
            tx += tile_w
            c_idx += 1
    # Crisp horizontal road lane line separating the checkerboard rows
    b.add_wire([[(23.8, -4.82), (x1, -4.82)]], "ink_black", 0.060, cfg["fg_ink_y"])

    # 2) Iconic RUBBER-HOSE LAMP POSTS bending playfully over the boulevard!
    for idx, lx in enumerate(np.arange(25.4, 48.2, 4.4)):
        sway = 1.0 if idx % 2 == 0 else -1.0
        # Cartoon flared pedestal base on the curb
        base = bouncy_building_poly(lx - 0.38, lx + 0.38, curb_top_z - 0.05, -2.95, lean=0.0, bulge=0.10, roof_arch=0.12)
        b.add_inked_plate(base, "violet_mid", ink_radius=0.062, fill_y=cfg["fg_fill_y"], ink_y=cfg["fg_ink_y"])

        # Rubber-hose S-curved lamp pole rising high and curling over into a hook
        pole_pts = []
        for i in range(21):
            t = i / 20.0
            # S-bend up to z = 2.85, then curl playfully rightward
            if t <= 0.78:
                u = t / 0.78
                px = lx + sway * 0.42 * math.sin(u * math.pi * 1.35) + 0.35 * (u * u)
                pz = -3.05 + 6.20 * u
            else:
                u = (t - 0.78) / 0.22
                ang = math.pi - u * math.pi * 1.05
                hook_cx = lx + 0.35 + sway * 0.42 * math.sin(1.35 * math.pi) + 0.58
                hook_cz = 3.15
                px = hook_cx + math.cos(ang) * 0.58
                pz = hook_cz + math.sin(ang) * 0.52
            pole_pts.append((px, pz))

        # Thick black ink rubber-hose pole + crisp cel highlight streak
        b.add_wire([pole_pts], "ink_black", 0.145, cfg["fg_fill_y"])
        b.add_wire([[(x - 0.04, z) for x, z in pole_pts[:-3]]], "violet_hi", 0.040, cfg["fg_hi_y"])

        # Oversized cartoon bell lamp hood & glowing sunny-yellow / cyan globe at hook tip
        gx, gz = pole_pts[-1]
        bulb_col = "yellow_mid" if idx % 2 == 0 else "cyan_mid"
        bulb_hi = "yellow_hi" if idx % 2 == 0 else "cyan_hi"
        cone_col = "cone_yellow" if idx % 2 == 0 else "cone_cyan"

        # Soft translucent cel light cone downward
        cone = [(gx - 0.25, gz - 0.20), (gx + 0.25, gz - 0.20), (gx + 1.25, -3.75), (gx - 1.25, -3.75)]
        b.add_plate(cone, cone_col, cfg["fg_fill_y"] + 0.14)

        # Glowing cartoon globe with heavy black ink outline & crescent highlight
        b.add_inked_plate(ellipse_pts(gx, gz - 0.34, 0.38, 0.42, 18), bulb_col, ink_radius=0.058, fill_y=cfg["fg_shade_y"], ink_y=cfg["fg_ink_y"])
        b.add_plate(ellipse_pts(gx - 0.12, gz - 0.22, 0.14, 0.18, 12), bulb_hi, cfg["fg_hi_y"])

        # Bouncy scalloped lamp hood cap
        hood = [
            (gx - 0.18, gz + 0.10),
            (gx + 0.18, gz + 0.10),
            (gx + 0.52, gz - 0.24),
            (gx, gz - 0.14),
            (gx - 0.52, gz - 0.24),
        ]
        b.add_inked_plate(hood, "pink_mid" if idx % 2 == 0 else "violet_mid", ink_radius=0.055, fill_y=cfg["fg_hi_y"], ink_y=cfg["fg_ink_y"])

    # 3) Bouncy overhead cartoon boulevard arches & bunting garlands framing s02 top edge
    b.add_plate(rect(23.8, x1, 4.88, top_edge), "ink_black", cfg["fg_fill_y"] + 0.02)
    for idx, ax in enumerate(np.arange(24.8, 49.0, 3.6)):
        scallop = ellipse_pts(ax, 4.92, 1.95, 0.72, 20)
        col = ("pink_mid", "yellow_mid", "cyan_mid")[idx % 3]
        b.add_inked_plate(scallop, col, ink_radius=0.072, fill_y=cfg["fg_fill_y"], ink_y=cfg["fg_ink_y"])
        b.add_plate(ellipse_pts(ax, 5.10, 1.40, 0.36, 16), "paper_cream", cfg["fg_hi_y"])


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
    intensity = 0.78 if layer_name == "far" else (0.90 if layer_name == "mid" else 1.0)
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

    with tempfile.TemporaryDirectory(prefix=f"l4-{layer_name}-") as tmpdir:
        tile_path = os.path.join(tmpdir, "tile.png")
        bpy.context.scene.render.filepath = tile_path
        for t in range(tile_count):
            cx = pano_start_x + (t + 0.5) * tile_core_x
            cam.location.x = cx
            print(f"[l4_track_a] rendering {layer_name} tile {t + 1}/{tile_count} (cx={cx:.2f})", flush=True)
            bpy.ops.render.render(write_still=True)
            tile_arr = load_image_array(tile_path)
            core = tile_arr[:, TILE_BLEED_PX:TILE_BLEED_PX + tile_core_w, :]
            x_dst = t * tile_core_w
            pano_f[:, x_dst:x_dst + tile_core_w, :] = core

    # Apply subtle comic halftone dots across the continuous panorama before slicing
    pano_f = apply_comic_halftone_strip(pano_f, pitch=STYLE["toon_render"]["halftone_pitch_strip"])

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
        print(f"[l4_track_a] wrote {out_path} ({chunk_w}x{ART_HEIGHT})", flush=True)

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
    """1920x1080 sheet: 2 columns (s01, s02) x 5 rows (sky, far, mid, near, composite)."""
    sh = STYLE["sheet"]
    width, height = sh["width"], sh["height"]
    margin = sh["margin"]
    gap_x = sh["gap_x"]
    gap_y = sh["gap_y"]

    canvas = np.zeros((height, width, 4), dtype=np.float32)
    top_col = np.array((0.10, 0.04, 0.16), dtype=np.float32)
    bot_col = np.array((0.04, 0.02, 0.08), dtype=np.float32)
    t = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    canvas[..., :3] = bot_col * (1.0 - t) + top_col * t
    canvas[..., 3] = 1.0

    # Subtle comic checker grid so transparent layer regions read clearly
    for yy in range(0, height, 32):
        canvas[yy:yy + 1, :, :3] += np.array((0.04, 0.02, 0.06), dtype=np.float32)
    for xx in range(0, width, 32):
        canvas[:, xx:xx + 1, :3] += np.array((0.04, 0.02, 0.06), dtype=np.float32)

    cols = len(SEGMENTS)
    rows = 5  # sky, far, mid, near, stacked composite
    cell_w = (width - 2 * margin - (cols - 1) * gap_x) // cols
    cell_h = (height - 2 * margin - (rows - 1) * gap_y) // rows

    row_order = ("sky", "far", "mid", "near", "composite")
    row_accents = {
        "sky": (1.00, 0.24, 0.62, 1.0),
        "far": (0.58, 0.30, 0.94, 1.0),
        "mid": (0.00, 0.84, 0.96, 1.0),
        "near": (1.00, 0.84, 0.12, 1.0),
        "composite": (1.00, 0.96, 0.86, 1.0),
    }

    for r_idx, row_key in enumerate(row_order):
        y_pos = height - margin - (r_idx + 1) * cell_h - r_idx * gap_y
        accent = row_accents[row_key]
        for c_idx, (seg_id, _biome) in enumerate(SEGMENTS):
            x_pos = margin + c_idx * (cell_w + gap_x)
            draw_rect(canvas, x_pos - 3, y_pos - 3, x_pos + cell_w + 3, y_pos + cell_h + 3, (0.03, 0.02, 0.05, 0.96))
            draw_rect(canvas, x_pos - 3, y_pos + cell_h, x_pos + cell_w + 3, y_pos + cell_h + 3, accent)
            draw_rect(canvas, x_pos - 3, y_pos - 3, x_pos + cell_w + 3, y_pos, accent)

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
    print(f"[l4_track_a] wrote {sheet_path} ({width}x{height})", flush=True)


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
    print(f"[l4_track_a] complete in {time.time() - t0:.1f}s", flush=True)


BUILDERS = {
    "all": build_all,
}


def main():
    BUILDERS["all"]()


if __name__ == "__main__":
    main()
