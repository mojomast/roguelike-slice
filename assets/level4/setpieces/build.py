"""Procedural Level 4 (Cel Shock) set-piece sprites (ART-L4FX).

Generates 5 Cel Shock cartoon set-piece sprites and a contact sheet using
headless Blender 4.5 (Eevee Next, orthographic side camera facing +X,
transparent RGBA 8-bit PNGs, deterministic fixed seeds, numpy compositing).

Style: thick black ink outlines, flat cel shading, saturated hot pink,
sunny yellow, electric cyan, and bright violet fills with fewer, thicker
lines and clear silhouettes so they read over the Level 4 backgrounds and
sit cleanly with the neon protagonist.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level4/setpieces/build.py
"""
import copy
import importlib.util
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Euler, Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "..", ".."))
L1_SHARED_DIR = os.path.join(REPO_ROOT, "assets", "level1", "_shared")
TOON_BUILD_PATH = os.path.join(REPO_ROOT, "assets", "auditions", "toon_cel", "build.py")

if L1_SHARED_DIR not in sys.path:
    sys.path.insert(0, L1_SHARED_DIR)
import neon_style  # noqa: E402


def _load_module(module_name, path):
    spec = importlib.util.spec_from_file_location(module_name, path)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


toon = _load_module("toon_cel_helpers", TOON_BUILD_PATH)

OUT_DIR = os.environ.get("LEVEL4_OUT") or SCRIPT_DIR

# Exact deliverable pixel specifications.
ASSETS = {
    "ink_fall": {"kind": "sprite", "size": (192, 480)},
    "stage_curtain": {"kind": "sprite", "size": (256, 192)},
    "paint_drip_cluster": {"kind": "sprite", "size": (240, 160)},
    "balloon_bunch": {"kind": "sprite", "size": (128, 128)},
    "candy_arch": {"kind": "sprite", "size": (320, 240)},
}

CONTACT_SHEET_SIZE = (1600, 900)

# Data-driven style block derived from neon_style + toon_cel palette.
STYLE = copy.deepcopy(neon_style.STYLE)
STYLE["seed"] = 407
STYLE["palette_hex"] = {
    "ink": "#141022",
    "ink_gloss": "#2b254a",
    "ink_sheen": "#62ecff",
    "hot_pink": "#ff3d9a",
    "pink_deep": "#c81d73",
    "sunny_yellow": "#ffd84f",
    "yellow_deep": "#e3961e",
    "cyan": "#2ce0ff",
    "cyan_deep": "#1285b8",
    "violet": "#9554ff",
    "violet_deep": "#562ba8",
    "cream": "#fff9e8",
    "white_gloss": "#ffffff",
    "ledge_body": "#3c2f70",
    "ledge_top": "#5d4cb0",
    "sheet_bg_top": "#231d42",
    "sheet_bg_bot": "#120f24",
    "sheet_panel": "#1b1636",
}
STYLE["render"].update({
    "engine": "BLENDER_EEVEE_NEXT",
    "samples": 8,
    "resolution_percentage": 100,
    "use_glare": False,
})
STYLE["shading"].update({
    "view_transform": "Standard",
    "look": "None",
    "exposure": 0.0,
    "world_color": (0.28, 0.24, 0.42, 1.0),
    "world_strength": 0.25,
    "key_energy": 820.0,
    "fill_energy": 340.0,
})
STYLE["outline"] = {
    "mesh_thickness": 0.065,
    "radius_px_default": 3,
    "radius_px_small": 2,
    "alpha_threshold": 0.25,
    "color_hex": "#141022",
    "strength": 1.0,
}
STYLE["camera"].update({
    "distance": 22.0,
    "margin": 1.12,
})

# Extend imported toon_cel helper palette without modifying its source file.
toon.STYLE["palette"].update(STYLE["palette_hex"])
toon.STYLE["outline"]["color"] = "ink"
toon.STYLE["outline"]["thickness"] = STYLE["outline"]["mesh_thickness"]
toon.STYLE["render"]["samples"] = STYLE["render"]["samples"]


def hex_to_srgb_rgb(hex_str):
    s = hex_str.lstrip("#")
    return tuple(int(s[i:i + 2], 16) / 255.0 for i in (0, 2, 4))


def asset_path(name):
    return os.path.join(OUT_DIR, name + ".png")


def reset_scene():
    scene = bpy.context.scene
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for blocks in (
        bpy.data.meshes,
        bpy.data.curves,
        bpy.data.cameras,
        bpy.data.lights,
        bpy.data.materials,
    ):
        for block in list(blocks):
            blocks.remove(block)
    scene.camera = None
    if scene.world is None:
        scene.world = bpy.data.worlds.new("CelShockWorld")
    scene.world.use_nodes = True
    bg = scene.world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = STYLE["shading"]["world_color"]
        bg.inputs["Strength"].default_value = STYLE["shading"]["world_strength"]
    return scene


def get_cel_mat(color_key, emission=False, strength=1.0):
    tag = f"cel_{'emit' if emission else 'toon'}_{color_key}_{strength:.2f}"
    existing = bpy.data.materials.get(tag)
    if existing:
        return existing
    if emission:
        mat = toon.make_emission_material(tag, color_key, strength=strength)
    else:
        mat = toon.make_toon_material(tag, color_key)
    mat.name = tag
    return mat


def get_ink_outline_mat():
    existing = bpy.data.materials.get("CelShockInkOutline")
    if existing:
        return existing
    mat = toon.make_emission_material("CelShockInkOutline", "ink", strength=1.0)
    if hasattr(mat, "use_backface_culling"):
        mat.use_backface_culling = True
    return mat


def apply_scale(obj):
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.select_set(False)


def style_mesh(obj, color_key, outline=True, thickness=None, emission=False, strength=1.0, smooth=True):
    mat = get_cel_mat(color_key, emission=emission, strength=strength)
    if obj.type == "MESH":
        for poly in obj.data.polygons:
            poly.use_smooth = smooth
        if obj.data.materials:
            obj.data.materials[0] = mat
        else:
            obj.data.materials.append(mat)
        if outline:
            obj.data.materials.append(get_ink_outline_mat())
            mod = obj.modifiers.new("InkOutline", "SOLIDIFY")
            thick = STYLE["outline"]["mesh_thickness"] if thickness is None else thickness
            mod.thickness = -abs(thick)
            mod.offset = 0.0
            mod.use_flip_normals = True
            mod.material_offset = 1
            mod.use_even_offset = True
    else:
        obj.data.materials.append(mat)
    return obj


def add_sphere(name, loc, scale, color_key, outline=True, thickness=None, emission=False, segments=24, rings=14, rot=(0.0, 0.0, 0.0)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=rings, radius=1.0, location=loc)
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    obj.rotation_euler = Euler(rot, "XYZ")
    apply_scale(obj)
    return style_mesh(obj, color_key, outline=outline, thickness=thickness, emission=emission)


def add_cylinder(name, loc, radius, depth, color_key, rot=(0.0, 0.0, 0.0), outline=True, thickness=None, emission=False, vertices=24):
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth, location=loc, rotation=Euler(rot, "XYZ"))
    obj = bpy.context.object
    obj.name = name
    return style_mesh(obj, color_key, outline=outline, thickness=thickness, emission=emission)


def add_cone(name, loc, r1, r2, depth, color_key, rot=(0.0, 0.0, 0.0), outline=True, thickness=None, emission=False, vertices=20):
    bpy.ops.mesh.primitive_cone_add(vertices=vertices, radius1=r1, radius2=r2, depth=depth, location=loc, rotation=Euler(rot, "XYZ"))
    obj = bpy.context.object
    obj.name = name
    return style_mesh(obj, color_key, outline=outline, thickness=thickness, emission=emission)


def add_box(name, loc, dims, color_key, rot=(0.0, 0.0, 0.0), outline=True, thickness=None, emission=False, bevel=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=Euler(rot, "XYZ"))
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = dims
    apply_scale(obj)
    if bevel > 0.0:
        mod = obj.modifiers.new("Bevel", "BEVEL")
        mod.width = bevel
        mod.segments = 2
    return style_mesh(obj, color_key, outline=outline, thickness=thickness, emission=emission, smooth=False)


def add_tube(name, points, radius, color_key, radii=None, cyclic=False, resolution=8, outline=True, thickness=None, emission=False):
    curve = bpy.data.curves.new(name + "_curve", "CURVE")
    curve.dimensions = "3D"
    curve.resolution_u = resolution
    curve.bevel_depth = radius
    curve.bevel_resolution = 4
    curve.use_fill_caps = not cyclic
    spline = curve.splines.new("BEZIER")
    spline.bezier_points.add(len(points) - 1)
    for idx, (bp, co) in enumerate(zip(spline.bezier_points, points)):
        bp.co = co
        bp.handle_left_type = "AUTO"
        bp.handle_right_type = "AUTO"
        if radii is not None:
            bp.radius = radii[idx]
    spline.use_cyclic_u = cyclic
    obj = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(obj)
    if outline:
        # Convert curve to mesh so inverted-hull outline works cleanly.
        bpy.context.view_layer.objects.active = obj
        obj.select_set(True)
        bpy.ops.object.convert(target="MESH")
        obj = bpy.context.object
        obj.select_set(False)
    return style_mesh(obj, color_key, outline=outline, thickness=thickness, emission=emission)


def add_lights():
    def point(name, location, energy, color_key, size):
        data = bpy.data.lights.new(name, "POINT")
        data.energy = energy
        data.color = toon.color_hex(color_key)[:3]
        data.shadow_soft_size = size
        obj = bpy.data.objects.new(name, data)
        obj.location = location
        bpy.context.collection.objects.link(obj)

    point("CelKey", (3.2, -6.5, 5.2), STYLE["shading"]["key_energy"], "white_gloss", 1.2)
    point("CelFill", (-3.8, -4.5, -2.5), STYLE["shading"]["fill_energy"], "cyan", 2.4)


def image_array(path):
    img = bpy.data.images.load(path, check_existing=False)
    arr = np.empty(len(img.pixels), dtype=np.float32)
    img.pixels.foreach_get(arr)
    arr = arr.reshape((img.size[1], img.size[0], 4)).copy()
    bpy.data.images.remove(img)
    return arr


def write_image(path, arr):
    arr = np.clip(arr, 0.0, 1.0).astype(np.float32)
    img = bpy.data.images.new(
        os.path.basename(path),
        width=arr.shape[1],
        height=arr.shape[0],
        alpha=True,
    )
    img.pixels.foreach_set(arr.reshape(-1))
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


def apply_ink_outline(path, radius_px):
    """Apply a bold, uniform cartoon black ink outline around the alpha silhouette."""
    arr = image_array(path)
    h, w, _ = arr.shape
    thresh = STYLE["outline"]["alpha_threshold"]
    col = np.array(hex_to_srgb_rgb(STYLE["outline"]["color_hex"]), dtype=np.float32)

    alpha = arr[..., 3]
    mask = alpha >= thresh
    dilated = mask.copy()
    r2 = radius_px * radius_px + 0.5
    for dy in range(-radius_px, radius_px + 1):
        for dx in range(-radius_px, radius_px + 1):
            if dx * dx + dy * dy > r2:
                continue
            ys0 = max(0, -dy)
            ys1 = min(h, h - dy)
            xs0 = max(0, -dx)
            xs1 = min(w, w - dx)
            yd0 = max(0, dy)
            yd1 = min(h, h + dy)
            xd0 = max(0, dx)
            xd1 = min(w, w + dx)
            dilated[yd0:yd1, xd0:xd1] |= mask[ys0:ys1, xs0:xs1]

    border = dilated & (~mask)
    arr[border, 0] = col[0]
    arr[border, 1] = col[1]
    arr[border, 2] = col[2]
    arr[border, 3] = 1.0
    # Clean faint fringe alpha outside the ink border for crisp edges.
    arr[~dilated, :] = 0.0
    write_image(path, arr)


def setup_camera_and_render(name, bounds, margin=None, outline_px=None):
    scene = bpy.context.scene
    width, height = ASSETS[name]["size"]
    minx, maxx, minz, maxz = bounds
    m = STYLE["camera"]["margin"] if margin is None else margin
    aspect = float(width) / float(height)
    ortho_w = max((maxx - minx) * m, (maxz - minz) * m * aspect)

    cam_data = bpy.data.cameras.new(name + "_cam")
    cam_data.type = "ORTHO"
    cam_data.sensor_fit = "HORIZONTAL"
    cam_data.ortho_scale = ortho_w
    cam_data.clip_start = 0.1
    cam_data.clip_end = 100.0
    cam = bpy.data.objects.new(name + "_cam", cam_data)
    cam.location = ((minx + maxx) * 0.5, -STYLE["camera"]["distance"], (minz + maxz) * 0.5)
    cam.rotation_euler = (math.pi * 0.5, 0.0, 0.0)
    bpy.context.collection.objects.link(cam)
    scene.camera = cam

    scene.render.engine = STYLE["render"]["engine"]
    if hasattr(scene, "eevee") and hasattr(scene.eevee, "taa_render_samples"):
        scene.eevee.taa_render_samples = STYLE["render"]["samples"]
    scene.render.resolution_x = width
    scene.render.resolution_y = height
    scene.render.resolution_percentage = STYLE["render"]["resolution_percentage"]
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    scene.render.film_transparent = True
    scene.render.filepath = asset_path(name)
    scene.view_settings.view_transform = STYLE["shading"]["view_transform"]
    scene.view_settings.look = STYLE["shading"]["look"]
    scene.view_settings.exposure = STYLE["shading"]["exposure"]
    scene.view_settings.gamma = 1.0
    scene.use_nodes = False

    print("[level4-setpieces] rendering " + name, flush=True)
    bpy.ops.render.render(write_still=True)

    rad = outline_px
    if rad is None:
        rad = STYLE["outline"]["radius_px_small"] if min(width, height) <= 128 else STYLE["outline"]["radius_px_default"]
    apply_ink_outline(asset_path(name), rad)


# ---------------------------------------------------------------------------
# 1. ink_fall (192x480): pouring column of glossy black ink + splash at bottom
# ---------------------------------------------------------------------------
def build_ink_fall():
    reset_scene()

    # Top spout lip / inkwell rim in violet & cyan so the pour starts cleanly
    add_cylinder("InkSpoutBody", (0.0, 0.1, 3.25), 0.72, 0.52, "violet", rot=(0.0, 0.0, 0.0), thickness=0.07)
    add_cylinder("InkSpoutRim", (0.0, 0.05, 2.98), 0.84, 0.24, "cyan", rot=(0.0, 0.0, 0.0), thickness=0.07)
    add_sphere("InkSpoutHighlight", (-0.36, -0.78, 3.28), (0.14, 0.06, 0.18), "white_gloss", outline=False, emission=True)

    # Main undulating glossy black ink column (deep ink core + slightly lighter glossy cel body)
    col_pts = [
        (0.00, 0.00, 2.95),
        (-0.08, 0.00, 2.05),
        (0.07, 0.00, 1.00),
        (-0.06, 0.00, -0.05),
        (0.06, 0.00, -1.15),
        (-0.03, 0.00, -2.25),
        (0.00, 0.00, -2.85),
    ]
    col_radii = [1.08, 0.92, 0.98, 0.86, 0.96, 1.12, 1.40]
    add_tube("InkColumnCore", col_pts, 0.44, "ink_gloss", radii=col_radii, resolution=10, outline=True, thickness=0.07)

    # Bold cartoon vertical sheen strips running down the pouring column (reads glossy!)
    sheen_main = [
        (-0.20, -0.52, 2.55),
        (-0.25, -0.52, 1.50),
        (-0.14, -0.52, 0.45),
        (-0.22, -0.52, -0.65),
        (-0.15, -0.52, -1.85),
    ]
    add_tube("InkSheenCyan", sheen_main, 0.095, "ink_sheen", radii=[0.9, 1.1, 0.85, 1.1, 0.7], outline=False, emission=True)

    sheen_white_top = [
        (-0.18, -0.60, 2.40),
        (-0.22, -0.60, 1.35),
        (-0.14, -0.60, 0.60),
    ]
    add_tube("InkSheenWhiteTop", sheen_white_top, 0.055, "white_gloss", radii=[0.9, 1.0, 0.6], outline=False, emission=True)

    sheen_white_bot = [
        (-0.20, -0.60, -0.35),
        (-0.16, -0.60, -1.50),
    ]
    add_tube("InkSheenWhiteBot", sheen_white_bot, 0.052, "white_gloss", radii=[1.0, 0.65], outline=False, emission=True)

    # Secondary pink rim sheen on the right side for Cel Shock vibrancy
    sheen_pink = [
        (0.24, -0.45, 1.85),
        (0.28, -0.45, 0.80),
        (0.22, -0.45, -0.40),
    ]
    add_tube("InkSheenPink", sheen_pink, 0.052, "hot_pink", radii=[0.7, 1.0, 0.65], outline=False, emission=True)

    # Chunky ink bulge blobs along column for comic liquid energy
    add_sphere("InkBulgeA", (-0.34, -0.10, 1.15), (0.28, 0.24, 0.40), "ink_gloss", thickness=0.06)
    add_sphere("InkBulgeB", (0.36, -0.10, -0.65), (0.30, 0.24, 0.42), "ink_gloss", thickness=0.06)
    add_sphere("InkBulgeB_Glint", (0.40, -0.36, -0.55), (0.07, 0.05, 0.14), "white_gloss", outline=False, emission=True)

    # Dramatic bottom ink splash puddle & curled cartoon splash waves
    add_sphere("SplashPool", (0.0, 0.05, -3.12), (1.28, 0.55, 0.44), "ink_gloss", thickness=0.07)
    add_sphere("SplashPoolSheen", (-0.42, -0.52, -3.02), (0.42, 0.08, 0.11), "ink_sheen", outline=False, emission=True)
    add_sphere("SplashPoolGlint", (0.46, -0.52, -3.08), (0.24, 0.08, 0.08), "white_gloss", outline=False, emission=True)

    # Left and right sweeping splash waves curling upward
    wave_left = [
        (-0.35, -0.05, -2.95),
        (-0.85, -0.08, -2.70),
        (-1.18, -0.10, -2.25),
        (-1.05, -0.10, -1.85),
    ]
    add_tube("SplashWaveLeft", wave_left, 0.24, "ink_gloss", radii=[1.35, 1.05, 0.72, 0.35], outline=True, thickness=0.06)
    add_sphere("SplashTipLeft", (-1.04, -0.10, -1.82), (0.16, 0.16, 0.16), "ink_gloss", thickness=0.05)

    wave_right = [
        (0.35, -0.05, -2.95),
        (0.88, -0.08, -2.68),
        (1.20, -0.10, -2.18),
        (1.06, -0.10, -1.78),
    ]
    add_tube("SplashWaveRight", wave_right, 0.24, "ink_gloss", radii=[1.35, 1.05, 0.72, 0.35], outline=True, thickness=0.06)
    add_sphere("SplashTipRight", (1.05, -0.10, -1.74), (0.16, 0.16, 0.16), "ink_gloss", thickness=0.05)

    # Glossy highlights on splash crests
    add_sphere("WaveGlintL", (-0.98, -0.34, -2.35), (0.09, 0.06, 0.16), "white_gloss", outline=False, emission=True, rot=(0.0, 0.4, 0.0))
    add_sphere("WaveGlintR", (0.98, -0.34, -2.30), (0.09, 0.06, 0.16), "ink_sheen", outline=False, emission=True, rot=(0.0, -0.4, 0.0))

    # Airborne bouncing cartoon ink droplets around the splash and column
    droplets = [
        ("DropL1", (-1.12, -0.15, -1.32), (0.16, 0.14, 0.20), "ink_gloss", "white_gloss"),
        ("DropR1", (1.14, -0.15, -1.25), (0.17, 0.14, 0.22), "ink_gloss", "ink_sheen"),
        ("DropL2", (-0.84, -0.15, -1.62), (0.13, 0.12, 0.16), "ink_gloss", "white_gloss"),
        ("DropR2", (0.86, -0.15, 0.35), (0.14, 0.12, 0.20), "ink_gloss", "hot_pink"),
        ("DropL3", (-0.82, -0.15, 1.65), (0.13, 0.12, 0.18), "ink_gloss", "ink_sheen"),
    ]
    for dname, dloc, dscale, dmat, glint_mat in droplets:
        add_sphere(dname, dloc, dscale, dmat, thickness=0.055)
        add_sphere(
            dname + "_Glint",
            (dloc[0] - dscale[0] * 0.25, dloc[1] - dscale[1] - 0.04, dloc[2] + dscale[2] * 0.25),
            (dscale[0] * 0.34, 0.04, dscale[2] * 0.34),
            glint_mat,
            outline=False,
            emission=True,
        )

    add_lights()
    setup_camera_and_render("ink_fall", (-1.45, 1.45, -3.65, 3.65), margin=1.08)


# ---------------------------------------------------------------------------
# 2. stage_curtain (256x192): draped cartoon theatre curtain with tassels
# ---------------------------------------------------------------------------
def build_stage_curtain():
    reset_scene()

    # Top curtain rod with chunky sunny-yellow finials
    add_cylinder("CurtainRod", (0.0, 0.12, 1.56), 0.12, 4.55, "sunny_yellow", rot=(0.0, math.pi * 0.5, 0.0), thickness=0.06)
    add_sphere("RodFinialL", (-2.34, 0.12, 1.56), (0.22, 0.22, 0.22), "sunny_yellow", thickness=0.06)
    add_sphere("RodFinialR", (2.34, 0.12, 1.56), (0.22, 0.22, 0.22), "sunny_yellow", thickness=0.06)

    # Dark violet inner backing drapes behind the main hot-pink folds for bold contrast
    for side in (-1.0, 1.0):
        back_pts = [
            (side * 1.15, 0.38, 1.25),
            (side * 1.45, 0.38, 0.20),
            (side * 1.88, 0.38, -0.45),
            (side * 1.72, 0.38, -1.52),
        ]
        add_tube(
            f"BackDrape_{'L' if side < 0 else 'R'}",
            back_pts,
            0.34,
            "violet",
            radii=[1.1, 1.0, 0.85, 1.15],
            outline=True,
            thickness=0.065,
        )

    # Left & right draped hot-pink curtain panels (4 chunky folds each)
    for side in (-1.0, 1.0):
        tag = "L" if side < 0 else "R"
        for idx in range(4):
            u = idx / 3.0  # 0 = inner edge, 1 = outer edge
            x_top = side * (0.82 + u * 1.32)
            x_waist = side * (1.72 + u * 0.42)
            x_bot = side * (1.52 + u * 0.68)
            y_off = -0.10 - (idx % 2) * 0.12
            fold_pts = [
                (x_top, y_off, 1.32),
                (x_top * 0.65 + x_waist * 0.35, y_off - 0.05, 0.45),
                (x_waist, y_off - 0.08, -0.24),
                (x_bot, y_off, -1.58),
            ]
            fold_r = [0.24, 0.28, 0.20, 0.29]
            col = "hot_pink" if idx % 2 == 0 else "pink_deep"
            add_tube(f"CurtainFold_{tag}_{idx}", fold_pts, 1.0, col, radii=fold_r, resolution=8, outline=True, thickness=0.06)

        # Gold/yellow tie-back sash cinching the curtain at the waist
        tie_pts = [
            (side * 1.48, -0.42, -0.18),
            (side * 1.82, -0.48, -0.32),
            (side * 2.28, -0.36, -0.22),
        ]
        add_tube(f"TieBack_{tag}", tie_pts, 0.13, "sunny_yellow", radii=[1.0, 1.15, 0.95], outline=True, thickness=0.06)

        # Oversized chunky cartoon tassel hanging from the tie-back
        tx = side * 1.56
        add_sphere(f"TasselKnot_{tag}", (tx, -0.52, -0.32), (0.17, 0.15, 0.17), "sunny_yellow", thickness=0.055)
        add_cone(f"TasselSkirt_{tag}", (tx, -0.52, -0.76), 0.24, 0.09, 0.68, "sunny_yellow", thickness=0.06)
        add_cylinder(f"TasselBand_{tag}", (tx, -0.54, -0.46), 0.13, 0.11, "cyan", thickness=0.05)

    # Top scalloped valance (pelmet) spanning across the top
    valance_xs = (-1.75, -1.05, -0.35, 0.35, 1.05, 1.75)
    for idx, vx in enumerate(valance_xs):
        add_sphere(f"ValanceScallop_{idx}", (vx, -0.34, 1.16), (0.48, 0.26, 0.42), "hot_pink", thickness=0.06)
        # Yellow trim bobble at bottom of each scallop
        add_sphere(f"ValanceBobble_{idx}", (vx, -0.50, 0.74), (0.11, 0.10, 0.11), "sunny_yellow", thickness=0.045)

    # Top valance header bar + sunny yellow trim stripe
    add_box("ValanceHeader", (0.0, -0.28, 1.42), (4.40, 0.42, 0.34), "hot_pink", bevel=0.08, thickness=0.06)
    add_box("ValanceTrimBar", (0.0, -0.50, 1.24), (4.36, 0.12, 0.12), "sunny_yellow", bevel=0.03, thickness=0.045)

    # Glossy cel sheen accents on the outer curtain folds
    add_sphere("CurtainHighlightL", (-1.88, -0.54, 0.45), (0.10, 0.06, 0.36), "white_gloss", outline=False, emission=True, rot=(0.0, 0.18, 0.0))
    add_sphere("CurtainHighlightR", (1.88, -0.54, 0.45), (0.10, 0.06, 0.36), "white_gloss", outline=False, emission=True, rot=(0.0, -0.18, 0.0))

    add_lights()
    setup_camera_and_render("stage_curtain", (-2.60, 2.60, -1.85, 1.85), margin=1.08)


# ---------------------------------------------------------------------------
# 3. paint_drip_cluster (240x160): bright dripping paint blobs hanging from a ledge
# ---------------------------------------------------------------------------
def build_paint_drip_cluster():
    reset_scene()

    # Chunky cartoon floating ledge (deep violet body + bright cyan top trim)
    add_box("LedgeBody", (0.0, 0.18, 0.88), (4.35, 0.80, 0.56), "ledge_body", bevel=0.10, thickness=0.07)
    add_box("LedgeTopTrim", (0.0, 0.10, 1.16), (4.48, 0.88, 0.18), "ledge_top", bevel=0.06, thickness=0.06)
    add_box("LedgeUnderShadow", (0.0, 0.24, 0.58), (3.85, 0.66, 0.14), "ink_gloss", bevel=0.04, thickness=0.05)

    # Thick glossy paint blanket pooling across the top of the ledge
    pools = [
        ("PoolPink", (-1.45, -0.15, 1.22), (0.95, 0.42, 0.28), "hot_pink"),
        ("PoolCyan", (-0.30, -0.18, 1.25), (0.98, 0.44, 0.30), "cyan"),
        ("PoolYellow", (0.85, -0.16, 1.23), (0.92, 0.42, 0.28), "sunny_yellow"),
        ("PoolViolet", (1.72, -0.14, 1.20), (0.68, 0.38, 0.26), "violet"),
    ]
    for pname, ploc, pscale, pcol in pools:
        add_sphere(pname, ploc, pscale, pcol, thickness=0.065)

    # 7 chunky dripping paint tongues hanging over the ledge edge
    drips = [
        ("Drip0", -1.78, -0.18, 0.20, "hot_pink"),
        ("Drip1", -1.16, -0.92, 0.26, "hot_pink"),
        ("Drip2", -0.52, -0.42, 0.22, "cyan"),
        ("Drip3", 0.08, -1.08, 0.28, "cyan"),
        ("Drip4", 0.72, -0.68, 0.25, "sunny_yellow"),
        ("Drip5", 1.30, -0.30, 0.21, "sunny_yellow"),
        ("Drip6", 1.78, -0.78, 0.24, "violet"),
    ]
    for dname, dx, z_bot, rad, col in drips:
        z_top = 1.15
        z_mid = (z_top + z_bot) * 0.5
        pts = [
            (dx, -0.34, z_top),
            (dx, -0.38, z_mid + 0.18),
            (dx, -0.38, z_bot + rad * 1.15),
        ]
        add_tube(dname + "_Stem", pts, rad * 0.74, col, radii=[1.15, 0.80, 0.85], outline=True, thickness=0.06)
        # Plump bulbous paint droplet at the tip
        add_sphere(dname + "_Bulb", (dx, -0.38, z_bot + rad * 0.45), (rad * 1.12, rad * 0.85, rad * 1.24), col, thickness=0.06)
        # Crisp glossy white pill highlight on every paint bulb
        add_sphere(
            dname + "_Glint",
            (dx - rad * 0.35, -0.38 - rad * 0.88, z_bot + rad * 0.62),
            (rad * 0.28, 0.05, rad * 0.44),
            "white_gloss",
            outline=False,
            emission=True,
        )

    # 3 detached falling paint teardrops below the longest drips
    falling = [
        ("FallDropA", (-1.16, -0.36, -1.36), (0.17, 0.15, 0.22), "hot_pink"),
        ("FallDropB", (0.08, -0.36, -1.48), (0.19, 0.16, 0.24), "cyan"),
        ("FallDropC", (0.72, -0.36, -1.24), (0.16, 0.14, 0.20), "sunny_yellow"),
    ]
    for fname, floc, fscale, fcol in falling:
        add_sphere(fname, floc, fscale, fcol, thickness=0.055)
        add_sphere(
            fname + "_Glint",
            (floc[0] - fscale[0] * 0.30, floc[1] - fscale[1] - 0.04, floc[2] + fscale[2] * 0.22),
            (fscale[0] * 0.32, 0.04, fscale[2] * 0.36),
            "white_gloss",
            outline=False,
            emission=True,
        )

    add_lights()
    setup_camera_and_render("paint_drip_cluster", (-2.48, 2.48, -1.84, 1.62), margin=1.12)


# ---------------------------------------------------------------------------
# 4. balloon_bunch (128x128): bunch of glossy cartoon balloons on strings
# ---------------------------------------------------------------------------
def build_balloon_bunch():
    reset_scene()

    # 5 glossy cartoon balloons arranged in a tight, balanced bouquet
    # (name, (x, y, z), (sx, sy, sz), color, tilt_y)
    balloons = [
        ("BalloonPinkTop", (0.02, -0.32, 0.78), (0.56, 0.48, 0.66), "hot_pink", 0.04),
        ("BalloonYellowL", (-0.72, -0.10, 0.56), (0.50, 0.44, 0.60), "sunny_yellow", -0.22),
        ("BalloonCyanR", (0.76, -0.12, 0.52), (0.52, 0.44, 0.61), "cyan", 0.24),
        ("BalloonVioletL", (-0.52, -0.44, 0.02), (0.47, 0.42, 0.55), "violet", -0.15),
        ("BalloonYellowR", (0.48, -0.46, -0.02), (0.46, 0.42, 0.54), "hot_pink", 0.16),
    ]

    knot_anchor = (0.0, -0.35, -1.16)

    for bname, bloc, bscale, bcol, tilt in balloons:
        bx, by, bz = bloc
        sx, sy, sz = bscale
        add_sphere(bname, bloc, bscale, bcol, thickness=0.065, rot=(0.0, tilt, 0.0))

        # Tied balloon neck cone at bottom of each balloon
        neck_z = bz - sz * 0.96
        add_cone(
            bname + "_Neck",
            (bx - math.sin(tilt) * 0.08, by, neck_z),
            0.13,
            0.05,
            0.18,
            bcol,
            rot=(0.0, tilt, 0.0),
            thickness=0.045,
        )

        # Bold curved white glossy highlight bean on upper-left face
        gx = bx - sx * 0.34
        gz = bz + sz * 0.28
        gy = by - sy * 0.92 - 0.04
        add_sphere(
            bname + "_Glint",
            (gx, gy, gz),
            (sx * 0.22, 0.05, sz * 0.32),
            "white_gloss",
            outline=False,
            emission=True,
            rot=(0.0, 0.35, 0.0),
        )

        # Wavy thick ink string converging to the bow knot
        mid_x = (bx + knot_anchor[0]) * 0.5 + (0.08 if bx < 0 else -0.08)
        mid_z = (neck_z + knot_anchor[2]) * 0.5
        s_pts = [
            (bx, by + 0.08, neck_z - 0.04),
            (mid_x, -0.18, mid_z),
            (knot_anchor[0], knot_anchor[1] + 0.08, knot_anchor[2]),
        ]
        add_tube(bname + "_String", s_pts, 0.048, "ink", outline=False, emission=True)

    # Cute cartoon sunny-yellow bow tying the strings together at bottom
    add_sphere("BowKnot", knot_anchor, (0.14, 0.12, 0.14), "sunny_yellow", thickness=0.05)
    add_sphere("BowLoopL", (-0.26, -0.34, -1.14), (0.22, 0.10, 0.14), "sunny_yellow", rot=(0.0, 0.25, 0.0), thickness=0.05)
    add_sphere("BowLoopR", (0.26, -0.34, -1.14), (0.22, 0.10, 0.14), "sunny_yellow", rot=(0.0, -0.25, 0.0), thickness=0.05)
    # Two dangling ribbon tails
    tail_l = [(-0.06, -0.36, -1.20), (-0.22, -0.36, -1.44), (-0.34, -0.36, -1.62)]
    tail_r = [(0.06, -0.36, -1.20), (0.20, -0.36, -1.44), (0.34, -0.36, -1.60)]
    add_tube("BowTailL", tail_l, 0.062, "cyan", radii=[1.0, 0.85, 0.5], outline=True, thickness=0.04)
    add_tube("BowTailR", tail_r, 0.062, "cyan", radii=[1.0, 0.85, 0.5], outline=True, thickness=0.04)

    add_lights()
    setup_camera_and_render("balloon_bunch", (-1.55, 1.55, -1.72, 1.58), margin=1.08, outline_px=2)


# ---------------------------------------------------------------------------
# 5. candy_arch (320x240): striped candy-cane archway
# ---------------------------------------------------------------------------
def build_candy_arch():
    reset_scene()

    # Candy-cane arch spine: vertical legs + bold semicircular arch over open center
    # Build as discrete alternating colored cylindrical/toroidal segments for crisp cel stripes!
    stripe_colors = ("hot_pink", "cream", "cyan", "cream", "sunny_yellow", "cream")
    arch_radius = 1.82
    leg_bottom = -1.62
    leg_top = -0.15
    tube_r = 0.38

    def add_stripe_segment(name, p0, p1, col):
        v0 = Vector(p0)
        v1 = Vector(p1)
        mid = (v0 + v1) * 0.5
        diff = v1 - v0
        length = diff.length + 0.06  # slight overlap so segments fuse seamlessly
        quat = diff.normalized().to_track_quat("Z", "Y")
        bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=tube_r, depth=length, location=mid)
        obj = bpy.context.object
        obj.name = name
        obj.rotation_mode = "QUATERNION"
        obj.rotation_quaternion = quat
        style_mesh(obj, col, outline=True, thickness=0.065)

        # Glossy white sheen bead on the front face of each stripe
        glint_loc = mid + Vector((0.0, -tube_r - 0.03, 0.0))
        add_sphere(name + "_Glint", glint_loc, (0.09, 0.04, 0.09), "white_gloss", outline=False, emission=True)

    # Sample path points: left leg up -> arch from pi to 0 -> right leg down
    path_pts = []
    n_leg = 4
    for i in range(n_leg):
        t = i / float(n_leg)
        z = leg_bottom + (leg_top - leg_bottom) * t
        path_pts.append((-arch_radius, 0.0, z))

    n_arc = 14
    for i in range(n_arc + 1):
        ang = math.pi * (1.0 - i / float(n_arc))
        x = math.cos(ang) * arch_radius
        z = leg_top + math.sin(ang) * arch_radius
        path_pts.append((x, 0.0, z))

    for i in range(1, n_leg + 1):
        t = i / float(n_leg)
        z = leg_top - (leg_top - leg_bottom) * t
        path_pts.append((arch_radius, 0.0, z))

    for idx in range(len(path_pts) - 1):
        col = stripe_colors[idx % len(stripe_colors)]
        add_stripe_segment(f"CandySeg_{idx}", path_pts[idx], path_pts[idx + 1], col)

    # Smooth joint spheres at every vertex along the arch so curves have zero kinks
    for idx, pt in enumerate(path_pts):
        col = stripe_colors[idx % len(stripe_colors)]
        add_sphere(f"CandyJoint_{idx}", pt, (tube_r * 0.99, tube_r * 0.99, tube_r * 0.99), col, outline=True, thickness=0.06)

    # Chunky violet & sunny-yellow gumdrop base pedestals on left and right feet
    for side in (-1.0, 1.0):
        tag = "L" if side < 0 else "R"
        bx = side * arch_radius
        add_cylinder(f"PedestalBase_{tag}", (bx, 0.0, -1.68), 0.62, 0.34, "violet", thickness=0.07)
        add_cylinder(f"PedestalRing_{tag}", (bx, 0.0, -1.46), 0.50, 0.18, "sunny_yellow", thickness=0.06)
        add_sphere(f"PedestalGlint_{tag}", (bx - 0.24, -0.58, -1.66), (0.14, 0.05, 0.10), "white_gloss", outline=False, emission=True)

    # Peppermint medallion / cartoon bow keystone crowning the apex of the arch
    apex_z = leg_top + arch_radius
    add_cylinder("ApexMedallion", (0.0, -0.34, apex_z + 0.05), 0.44, 0.22, "violet", rot=(math.pi * 0.5, 0.0, 0.0), thickness=0.065)
    add_cylinder("ApexInner", (0.0, -0.44, apex_z + 0.05), 0.28, 0.12, "sunny_yellow", rot=(math.pi * 0.5, 0.0, 0.0), thickness=0.05)
    add_sphere("ApexCore", (0.0, -0.52, apex_z + 0.05), (0.13, 0.08, 0.13), "hot_pink", thickness=0.04)
    # Two candy wrapper wings flanking the keystone
    add_cone("ApexWingL", (-0.54, -0.34, apex_z + 0.05), 0.24, 0.08, 0.44, "cyan", rot=(0.0, math.pi * 0.5, 0.0), thickness=0.055)
    add_cone("ApexWingR", (0.54, -0.34, apex_z + 0.05), 0.24, 0.08, 0.44, "cyan", rot=(0.0, -math.pi * 0.5, 0.0), thickness=0.055)

    add_lights()
    setup_camera_and_render("candy_arch", (-2.68, 2.68, -1.96, 2.16), margin=1.08)


# ---------------------------------------------------------------------------
# Contact sheet compositing (pure numpy + bpy.data.images)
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
    src = src[sy0:sy0 + (dy1 - dy0), sx0:sx0 + (dx1 - dx0)]
    region = dst[dy0:dy1, dx0:dx1]
    alpha = src[..., 3:4]
    region[..., :3] = src[..., :3] * alpha + region[..., :3] * (1.0 - alpha)
    region[..., 3:4] = alpha + region[..., 3:4] * (1.0 - alpha)


def draw_rect(dst, x0, y0, x1, y1, rgba):
    x0, x1 = sorted((int(x0), int(x1)))
    y0, y1 = sorted((int(y0), int(y1)))
    src = np.zeros((max(1, y1 - y0), max(1, x1 - x0), 4), dtype=np.float32)
    src[:, :] = rgba
    composite(dst, src, x0, y0)


def build_contact_sheet():
    """Assemble 1600x900 RGBA contact sheet displaying all 5 Cel Shock set-pieces."""
    width, height = CONTACT_SHEET_SIZE
    canvas = np.zeros((height, width, 4), dtype=np.float32)
    top = np.array(hex_to_srgb_rgb(STYLE["palette_hex"]["sheet_bg_top"]), dtype=np.float32)
    bot = np.array(hex_to_srgb_rgb(STYLE["palette_hex"]["sheet_bg_bot"]), dtype=np.float32)
    t = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    canvas[..., :3] = bot * (1.0 - t) + top * t
    canvas[..., 3] = 1.0

    pink = np.array(hex_to_srgb_rgb(STYLE["palette_hex"]["hot_pink"]), dtype=np.float32)
    cyan = np.array(hex_to_srgb_rgb(STYLE["palette_hex"]["cyan"]), dtype=np.float32)
    yellow = np.array(hex_to_srgb_rgb(STYLE["palette_hex"]["sunny_yellow"]), dtype=np.float32)
    panel_col = hex_to_srgb_rgb(STYLE["palette_hex"]["sheet_panel"])

    # Comic studio background grid lines
    for y in range(48, height - 32, 64):
        canvas[y:y + 1, :, :3] += cyan * 0.08
    for x in range(48, width - 32, 80):
        canvas[:, x:x + 1, :3] += pink * 0.06

    # Framed preview panels (y=0 is bottom in Blender image coordinates)
    panels = [
        ("ink_fall", 48, 84, 340, 816, 1.42, pink),
        ("stage_curtain", 376, 468, 920, 816, 1.65, yellow),
        ("paint_drip_cluster", 956, 468, 1552, 816, 1.95, cyan),
        ("balloon_bunch", 376, 84, 780, 432, 2.25, pink),
        ("candy_arch", 816, 84, 1552, 432, 1.38, yellow),
    ]
    for name, x0, y0, x1, y1, scale, accent in panels:
        draw_rect(canvas, x0, y0, x1, y1, (panel_col[0], panel_col[1], panel_col[2], 0.78))
        canvas[y1 - 3:y1, x0:x1, :3] = accent * 0.90
        canvas[y0:y0 + 3, x0:x1, :3] = cyan * 0.75
        img = image_array(asset_path(name))
        sw = max(1, int(img.shape[1] * scale))
        sh = max(1, int(img.shape[0] * scale))
        max_w, max_h = (x1 - x0) - 24, (y1 - y0) - 24
        if sw > max_w or sh > max_h:
            fit = min(max_w / float(sw), max_h / float(sh))
            sw = max(1, int(sw * fit))
            sh = max(1, int(sh * fit))
        img = resize_nearest(img, sw, sh)
        px = x0 + ((x1 - x0) - sw) // 2
        py = y0 + ((y1 - y0) - sh) // 2
        composite(canvas, img, px, py)

    # Top and bottom framing bars
    canvas[height - 40:height - 36, 48:width - 48, :3] = pink * 0.90
    canvas[40:44, 48:width - 48, :3] = yellow * 0.85

    write_image(asset_path("contact_sheet"), canvas)
    print("[level4-setpieces] wrote contact_sheet", flush=True)


BUILDERS = {
    "ink_fall": build_ink_fall,
    "stage_curtain": build_stage_curtain,
    "paint_drip_cluster": build_paint_drip_cluster,
    "balloon_bunch": build_balloon_bunch,
    "candy_arch": build_candy_arch,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    for name in ASSETS:
        if name not in BUILDERS:
            raise RuntimeError("missing builder: " + name)
    for name in ASSETS:
        BUILDERS[name]()
    build_contact_sheet()
    print("[level4-setpieces] complete", flush=True)


if __name__ == "__main__":
    main()
