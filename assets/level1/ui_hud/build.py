"""Procedural level 1 neon HUD assets.

Run from the repository root:
    blender -b -P assets/level1/ui_hud/build.py
"""
import copy
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
SHARED_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "_shared"))
if SHARED_DIR not in sys.path:
    sys.path.insert(0, SHARED_DIR)
import level1_assets  # noqa: E402
import neon_style  # noqa: E402

AREA = "ui_hud"
OUT_DIR = os.environ.get("LEVEL1_OUT") or SCRIPT_DIR
STYLE = copy.deepcopy(neon_style.STYLE)
STYLE.update({
    "camera": dict(STYLE["camera"], margin=1.0, frames={
        "hud_frame": (20.0, 11.25),
        "hud_power_bar": (12.0, 1.0),
        "hud_power_slot_lit": (2.0, 1.0),
        "hud_life_icon": (1.0, 1.0),
        "hud_boss_bar_frame": (21.333333, 1.0),
        "hud_boss_bar_fill": (2.0, 1.0),
    }),
    "hud": {
        "panel_alpha": 0.44,
        "inset_alpha": 1.0,
        "panel_emission": 0.10,
        "frame_radius": 0.030,
        "detail_radius": 0.014,
        "slot_radius": 0.022,
        "boss_radius": 0.026,
        "life_rim_radius": 0.014,
        "life_detail_radius": 0.012,
        "beam_pulse_radius": 0.018,
        "beam_edge_radius": 0.014,
        "boss_tick_radius_scale": 0.75,
        "lit_inner_scale": 0.68,
        "core_white_strength": 0.8,
        "power_slots": 6,
        "sheet_width_scale": 1.25,
        "sheet_bg_top": (0.018, 0.006, 0.055, 1.0),
        "sheet_bg_bottom": (0.002, 0.001, 0.012, 1.0),
        "sheet_panel": (0.025, 0.008, 0.085, 0.72),
        "sheet_grid_strength": 0.025,
        "sheet_edge_cyan": 0.55,
        "sheet_edge_magenta": 0.45,
    },
})


def color(name):
    return STYLE["palette"][name]


def reset_scene():
    scene = bpy.context.scene
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for datablocks in (bpy.data.meshes, bpy.data.curves, bpy.data.cameras, bpy.data.materials):
        for block in list(datablocks):
            datablocks.remove(block)
    scene.camera = None
    if scene.world:
        scene.world.color = color("void")[:3]
    return scene


def emission_material(name, color_name, strength=None):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    emit = nodes.new("ShaderNodeEmission")
    emit.inputs["Color"].default_value = color(color_name)
    emit.inputs["Strength"].default_value = strength or STYLE["materials"]["wire_strength"]
    mat.node_tree.links.new(emit.outputs["Emission"], out.inputs["Surface"])
    return mat


def panel_material(name="hud_panel", color_name="hull", alpha=None):
    if alpha is None:
        alpha = STYLE["hud"]["panel_alpha"]
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = color(color_name)
    bsdf.inputs["Metallic"].default_value = STYLE["materials"]["hull_metallic"]
    bsdf.inputs["Roughness"].default_value = STYLE["materials"]["hull_roughness"]
    bsdf.inputs["Emission Color"].default_value = color("hull_glow")
    bsdf.inputs["Emission Strength"].default_value = STYLE["hud"]["panel_emission"]
    bsdf.inputs["Alpha"].default_value = alpha
    mat.surface_render_method = "BLENDED"
    return mat


def hud_materials():
    return {
        "panel": panel_material(),
        "inset": panel_material("hud_inset", "hull", STYLE["hud"]["inset_alpha"]),
        "cyan": emission_material("hud_cyan", "cyan"),
        "magenta": emission_material("hud_magenta", "magenta", STYLE["materials"]["accent_strength"]),
        "violet": emission_material("hud_violet", "violet"),
        "orange": emission_material("hud_orange", "orange", STYLE["materials"]["accent_strength"]),
        "white": emission_material("hud_white", "white", STYLE["materials"]["accent_strength"]),
        "soft_magenta": emission_material("hud_soft_magenta", "magenta", STYLE["materials"]["fill_strength"]),
        "soft_orange": emission_material("hud_soft_orange", "orange", STYLE["materials"]["fill_strength"]),
        "core_white": emission_material("hud_core_white", "white", STYLE["hud"]["core_white_strength"]),
    }


def plate(name, outline, material, y=0.0):
    mesh = bpy.data.meshes.new(name + "_mesh")
    mesh.from_pydata([(x, y, z) for x, z in outline], [], [tuple(range(len(outline)))])
    mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def closed(poly):
    return list(poly) + [poly[0]]


def wire(name, polylines, material, radius, y=-0.10):
    curve = bpy.data.curves.new(name + "_curve", "CURVE")
    curve.dimensions = "3D"
    curve.resolution_u = 1
    curve.bevel_depth = radius
    curve.bevel_resolution = STYLE["materials"]["bevel_resolution"]
    for poly in polylines:
        if len(poly) >= 2:
            spline = curve.splines.new("POLY")
            spline.points.add(len(poly) - 1)
            for point, (x, z) in zip(spline.points, poly):
                point.co = (x, y, z, 1.0)
    curve.materials.append(material)
    obj = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(obj)
    return obj


def scaled(poly, scale, xoff=0.0, zoff=0.0):
    return [(x * scale + xoff, z * scale + zoff) for x, z in poly]


def scaled_xy(poly, xscale, zscale, xoff=0.0, zoff=0.0):
    return [(x * xscale + xoff, z * zscale + zoff) for x, z in poly]


def rect(x0, z0, x1, z1):
    return [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]


def slot_outline(cx, width, height, slant, zc=0.0):
    hw, hh = width * 0.5, height * 0.5
    return [(cx - hw + slant, zc - hh), (cx + hw, zc - hh),
            (cx + hw - slant, zc + hh), (cx - hw, zc + hh)]


def side_camera(width, height, margin=None):
    scene = bpy.context.scene
    data = bpy.data.cameras.new("side_camera")
    data.type = "ORTHO"
    data.ortho_scale = width * (STYLE["camera"]["margin"] if margin is None else margin)
    data.clip_start = 0.01
    data.clip_end = 100.0
    cam = bpy.data.objects.new("side_camera", data)
    bpy.context.collection.objects.link(cam)
    cam.location = (0.0, -STYLE["camera"]["distance"], 0.0)
    cam.rotation_euler = (Vector((0.0, 0.0, 0.0)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam
    return cam


def configure_render(name):
    scene = bpy.context.scene
    width, height = level1_assets.assets(AREA)[name]["size"]
    scene.render.engine = STYLE["render"]["engine"]
    scene.eevee.taa_render_samples = STYLE["render"]["samples"]
    scene.render.resolution_x = width
    scene.render.resolution_y = height
    scene.render.resolution_percentage = STYLE["render"]["resolution_percentage"]
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    scene.render.film_transparent = True
    scene.render.filepath = scene_path(name)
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
        layers = nodes.new("CompositorNodeRLayers")
        glare = nodes.new("CompositorNodeGlare")
        glare.glare_type = STYLE["render"]["glare_type"]
        glare.quality = STYLE["render"]["glare_quality"]
        if "Threshold" in glare.inputs:
            glare.inputs["Threshold"].default_value = STYLE["render"]["glare_threshold"]
        else:
            glare.threshold = STYLE["render"]["glare_threshold"]
        glare.size = STYLE["render"]["glare_size"]
        glare.mix = STYLE["render"]["glare_mix"]
        comp = nodes.new("CompositorNodeComposite")
        scene.node_tree.links.new(layers.outputs["Image"], glare.inputs["Image"])
        scene.node_tree.links.new(glare.outputs["Image"], comp.inputs["Image"])


def scene_path(name):
    return os.path.join(OUT_DIR, level1_assets.filename(name))


def force_tile_edges(path):
    img = bpy.data.images.load(path, check_existing=False)
    arr = np.empty(len(img.pixels), dtype=np.float32)
    img.pixels.foreach_get(arr)
    arr = arr.reshape((img.size[1], img.size[0], 4))
    arr[:, -1, :] = arr[:, 0, :]
    img.pixels.foreach_set(arr.reshape(-1))
    img.save()
    bpy.data.images.remove(img)


def render_asset(name, tile=False):
    configure_render(name)
    print("[level1_ui_hud] rendering " + name, flush=True)
    bpy.ops.render.render(write_still=True)
    if tile:
        force_tile_edges(scene_path(name))


def strip_offsets(width, frames):
    cell = width / frames
    return [(i - (frames - 1) * 0.5) * cell for i in range(frames)]


def render_strip(name, frames, populate=None):
    if frames != level1_assets.assets(AREA)[name].get("frames"):
        raise RuntimeError(name + " frame count does not match the asset table")
    if populate:
        width, _ = STYLE["camera"]["frames"][name]
        for frame, xoff in enumerate(strip_offsets(width, frames)):
            populate(frame, xoff)
    render_asset(name)


def image_array(path):
    img = bpy.data.images.load(path, check_existing=False)
    arr = np.empty(len(img.pixels), dtype=np.float32)
    img.pixels.foreach_get(arr)
    arr = arr.reshape((img.size[1], img.size[0], 4)).copy()
    bpy.data.images.remove(img)
    return arr


def write_image(path, arr):
    arr = np.clip(arr, 0.0, 1.0).astype(np.float32)
    img = bpy.data.images.new(os.path.basename(path), width=arr.shape[1], height=arr.shape[0], alpha=True)
    img.pixels.foreach_set(arr.reshape(-1))
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


def resize_bilinear(arr, width, height):
    ys = np.linspace(0.0, arr.shape[0] - 1.0, height)
    xs = np.linspace(0.0, arr.shape[1] - 1.0, width)
    y0 = np.floor(ys).astype(np.int32)
    x0 = np.floor(xs).astype(np.int32)
    y1 = np.minimum(y0 + 1, arr.shape[0] - 1)
    x1 = np.minimum(x0 + 1, arr.shape[1] - 1)
    wy = (ys - y0)[:, None, None]
    wx = (xs - x0)[None, :, None]
    top = arr[y0][:, x0] * (1.0 - wx) + arr[y0][:, x1] * wx
    bottom = arr[y1][:, x0] * (1.0 - wx) + arr[y1][:, x1] * wx
    return top * (1.0 - wy) + bottom * wy


def composite(dst, src, xpos, ypos):
    x0, y0 = int(xpos), int(ypos)
    x1, y1 = x0 + src.shape[1], y0 + src.shape[0]
    dx0, dy0 = max(0, x0), max(0, y0)
    dx1, dy1 = min(dst.shape[1], x1), min(dst.shape[0], y1)
    if dx0 >= dx1 or dy0 >= dy1:
        return
    src = src[dy0 - y0:dy0 - y0 + dy1 - dy0, dx0 - x0:dx0 - x0 + dx1 - dx0]
    region = dst[dy0:dy1, dx0:dx1]
    alpha = src[..., 3:4]
    region[..., :3] = src[..., :3] * alpha + region[..., :3] * (1.0 - alpha)
    region[..., 3:4] = alpha + region[..., 3:4] * (1.0 - alpha)


def draw_rect(dst, x0, y0, x1, y1, rgba):
    src = np.zeros((int(y1 - y0), int(x1 - x0), 4), dtype=np.float32)
    src[:, :] = rgba
    composite(dst, src, x0, y0)


def build_hud_frame():
    reset_scene()
    mats = hud_materials()
    plate("top_panel", [(-9.62, 4.55), (9.62, 4.55), (9.86, 5.30), (-9.86, 5.30)], mats["panel"], 0.10)
    plate("bottom_panel", [(-9.86, -5.30), (9.86, -5.30), (9.62, -4.50), (-9.62, -4.50)], mats["panel"], 0.10)
    plate("score_inset", [(2.90, 4.70), (9.22, 4.70), (9.34, 5.15), (2.90, 5.15)], mats["inset"], 0.05)
    plate("power_inset", [(-2.18, -5.13), (2.18, -5.13), (2.05, -4.66), (-2.05, -4.66)], mats["inset"], 0.05)
    plate("lives_inset", [(-9.25, -5.12), (-7.20, -5.12), (-7.32, -4.68), (-9.12, -4.68)], mats["inset"], 0.05)
    r = STYLE["hud"]["frame_radius"]
    lines = [[(-9.58, 4.55), (9.58, 4.55)], [(-9.58, -4.50), (9.58, -4.50)]]
    for sx in (-1, 1):
        for sz in (-1, 1):
            x0, x1 = sx * 9.70, sx * 8.55
            z0, z1 = sz * 5.28, sz * 4.45
            lines.append([(x0, sz * 4.88), (x0, z0), (x1, z0)])
            lines.append([(sx * 9.38, z1), (sx * 8.72, z1)])
    wire("hud_frame_lines", lines, mats["cyan"], r, -0.08)
    accents = [[(-9.20, 4.82), (-6.40, 4.82)], [(6.40, -4.78), (9.20, -4.78)],
               closed([(2.90, 4.70), (9.22, 4.70), (9.34, 5.15), (2.90, 5.15)]),
               closed([(-2.18, -5.13), (2.18, -5.13), (2.05, -4.66), (-2.05, -4.66)]),
               closed([(-9.25, -5.12), (-7.20, -5.12), (-7.32, -4.68), (-9.12, -4.68)])]
    for i in range(8):
        x = 3.75 + i * 0.42
        accents.append([(x, 4.78), (x + 0.22, 4.78)])
    for i in range(3):
        x = -8.95 + i * 0.62
        accents.append([(x, -4.78), (x + 0.34, -4.78)])
    wire("hud_frame_accents", accents, mats["magenta"], STYLE["hud"]["detail_radius"], -0.11)
    slots = []
    for i in range(6):
        cx = -1.20 + i * 0.72
        slots.append(closed(slot_outline(cx, 0.56, 0.28, 0.06, -4.88)))
    wire("hud_power_hints", slots, mats["violet"], STYLE["hud"]["detail_radius"], -0.12)
    side_camera(*STYLE["camera"]["frames"]["hud_frame"])
    render_asset("hud_frame")


def build_hud_power_bar():
    reset_scene()
    mats = hud_materials()
    count = STYLE["hud"]["power_slots"]
    slot_w, gap, height, slant = 1.66, 0.18, 0.64, 0.14
    total = count * slot_w + (count - 1) * gap
    outlines = []
    ticks = []
    for i in range(count):
        cx = -total * 0.5 + slot_w * 0.5 + i * (slot_w + gap)
        poly = slot_outline(cx, slot_w, height, slant)
        plate("power_slot_dark", poly, mats["panel"], 0.06)
        outlines.append(closed(poly))
        ticks.append([(cx - 0.40, -0.43), (cx + 0.24, -0.43)])
    wire("power_slot_frames", outlines, mats["cyan"], STYLE["hud"]["slot_radius"], -0.08)
    wire("power_slot_ticks", ticks, mats["magenta"], STYLE["hud"]["detail_radius"], -0.10)
    rails = [[(-5.72, 0.43), (5.72, 0.43)], [(-5.58, -0.48), (5.58, -0.48)]]
    wire("power_outer_rails", rails, mats["violet"], STYLE["hud"]["detail_radius"], -0.11)
    side_camera(*STYLE["camera"]["frames"]["hud_power_bar"])
    render_asset("hud_power_bar")


def build_hud_power_slot_lit():
    reset_scene()
    mats = hud_materials()
    outer = slot_outline(0.0, 1.70, 0.76, 0.15)
    inner = scaled_xy(slot_outline(0.0, 1.70, 0.76, 0.15), STYLE["hud"]["lit_inner_scale"],
                      STYLE["hud"]["lit_inner_scale"])
    core = slot_outline(0.03, 1.02, 0.18, 0.05)
    plate("lit_slot_magenta", outer, mats["soft_magenta"], 0.06)
    plate("lit_slot_orange", inner, mats["soft_orange"], -0.01)
    plate("lit_slot_core", core, mats["core_white"], -0.05)
    wire("lit_slot_cyan_rim", [closed(outer)], mats["cyan"], STYLE["hud"]["slot_radius"], -0.10)
    wire("lit_slot_hot_rim", [closed(scaled_xy(outer, 0.83, 0.83))], mats["white"], STYLE["hud"]["detail_radius"], -0.12)
    side_camera(*STYLE["camera"]["frames"]["hud_power_slot_lit"])
    render_asset("hud_power_slot_lit")


def build_hud_life_icon():
    reset_scene()
    mats = hud_materials()
    ship = [(1.35, 0.00), (0.82, 0.24), (0.16, 0.21), (-0.42, 0.55),
            (-0.82, 0.20), (-1.10, 0.12), (-0.98, 0.00), (-1.10, -0.12),
            (-0.82, -0.20), (-0.42, -0.55), (0.16, -0.21), (0.82, -0.24)]
    hull = scaled_xy(ship, 0.35, 0.43, -0.02)
    cockpit = scaled_xy([(0.55, 0.03), (0.18, 0.17), (-0.18, 0.12), (-0.05, -0.04)], 0.35, 0.43, -0.02)
    plate("life_ship_hull", hull, mats["inset"], 0.02)
    plate("life_ship_cockpit", cockpit, mats["soft_magenta"], -0.04)
    wire("life_ship_rim", [closed(hull)], mats["cyan"], STYLE["hud"]["life_rim_radius"], -0.08)
    wire("life_ship_detail", [[(-0.38, 0.0), (0.30, 0.0)]], mats["violet"], STYLE["hud"]["life_detail_radius"], -0.09)
    side_camera(*STYLE["camera"]["frames"]["hud_life_icon"])
    render_asset("hud_life_icon")


def build_hud_boss_bar_frame():
    reset_scene()
    mats = hud_materials()
    outer = [(-10.12, -0.34), (9.88, -0.34), (10.20, -0.12), (10.20, 0.12),
             (9.88, 0.34), (-10.12, 0.34), (-10.32, 0.14), (-10.32, -0.14)]
    track = rect(-9.62, -0.20, 9.62, 0.20)
    plate("boss_bar_track", track, mats["panel"], 0.07)
    wire("boss_bar_outer", [closed(outer)], mats["cyan"], STYLE["hud"]["boss_radius"], -0.08)
    wire("boss_bar_inner", [closed(track)], mats["violet"], STYLE["hud"]["detail_radius"], -0.10)
    ends = [[(-10.30, 0.0), (-9.88, 0.29)], [(-10.30, 0.0), (-9.88, -0.29)],
            [(10.20, 0.0), (9.78, 0.29)], [(10.20, 0.0), (9.78, -0.29)]]
    ticks = [[(-8.4 + i * 1.2, -0.29), (-8.4 + i * 1.2, -0.20)] for i in range(15)]
    wire("boss_bar_caps", ends, mats["magenta"], STYLE["hud"]["boss_radius"], -0.11)
    wire("boss_bar_ticks", ticks, mats["orange"],
         STYLE["hud"]["detail_radius"] * STYLE["hud"]["boss_tick_radius_scale"], -0.12)
    side_camera(*STYLE["camera"]["frames"]["hud_boss_bar_frame"])
    render_asset("hud_boss_bar_frame")


def build_hud_boss_bar_fill():
    reset_scene()
    mats = hud_materials()
    plate("boss_fill_magenta", rect(-1.0, -0.32, 1.0, 0.32), mats["soft_magenta"], 0.08)
    plate("boss_fill_orange", rect(-1.0, -0.16, 1.0, 0.16), mats["soft_orange"], 0.01)
    plate("boss_fill_core", rect(-1.0, -0.035, 1.0, 0.035), mats["core_white"], -0.03)
    pulses = []
    for cx in (-0.5, 0.5):
        pulses.append(closed([(cx - 0.20, 0.0), (cx, 0.27), (cx + 0.20, 0.0), (cx, -0.27)]))
    wire("boss_fill_pulses", pulses, mats["violet"], STYLE["hud"]["beam_pulse_radius"], -0.08)
    wire("boss_fill_edge_lines", [[(-1.0, 0.31), (1.0, 0.31)], [(-1.0, -0.31), (1.0, -0.31)]],
         mats["cyan"], STYLE["hud"]["beam_edge_radius"], -0.09)
    side_camera(*STYLE["camera"]["frames"]["hud_boss_bar_fill"])
    render_asset("hud_boss_bar_fill", tile=True)


def build_contact_sheet():
    min_width, min_height = level1_assets.CONTACT_SHEET["size"]
    width = int(min_width * STYLE["hud"]["sheet_width_scale"])
    height = int(min_height * STYLE["hud"]["sheet_width_scale"])
    canvas = np.zeros((height, width, 4), dtype=np.float32)
    top = np.array(STYLE["hud"]["sheet_bg_top"][:3], dtype=np.float32)
    bottom = np.array(STYLE["hud"]["sheet_bg_bottom"][:3], dtype=np.float32)
    t = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    canvas[..., :3] = bottom * (1.0 - t) + top * t
    canvas[..., 3] = 1.0
    cyan = np.array(color("cyan")[:3], dtype=np.float32)
    magenta = np.array(color("magenta")[:3], dtype=np.float32)
    for x in range(0, width, 80):
        canvas[:, x:x + 1, :3] += cyan * STYLE["hud"]["sheet_grid_strength"]
    for y in range(0, height, 80):
        canvas[y:y + 1, :, :3] += magenta * STYLE["hud"]["sheet_grid_strength"]
    placements = [
        ("hud_frame", 0.40, 40, 420),
        ("hud_power_bar", 1.0, 792, 742),
        ("hud_power_slot_lit", 1.8, 805, 565),
        ("hud_life_icon", 3.0, 1130, 578),
        ("hud_boss_bar_frame", 0.82, 70, 285),
        ("hud_boss_bar_fill", 4.0, 95, 105),
    ]
    for name, scale, xpos, ypos in placements:
        img = image_array(scene_path(name))
        w = max(1, int(round(img.shape[1] * scale)))
        h = max(1, int(round(img.shape[0] * scale)))
        pad = 14
        draw_rect(canvas, xpos - pad, ypos - pad, xpos + w + pad, ypos + h + pad,
                  STYLE["hud"]["sheet_panel"])
        composite(canvas, resize_bilinear(img, w, h), xpos, ypos)
        canvas[ypos - pad:ypos - pad + 2, xpos - pad:xpos + w + pad, :3] = cyan * STYLE["hud"]["sheet_edge_cyan"]
        canvas[ypos + h + pad - 2:ypos + h + pad, xpos - pad:xpos + w + pad, :3] = magenta * STYLE["hud"]["sheet_edge_magenta"]
    write_image(scene_path("contact_sheet"), canvas)
    print("[level1_ui_hud] wrote contact_sheet", flush=True)


BUILDERS = {
    "hud_frame": build_hud_frame,
    "hud_power_bar": build_hud_power_bar,
    "hud_power_slot_lit": build_hud_power_slot_lit,
    "hud_life_icon": build_hud_life_icon,
    "hud_boss_bar_frame": build_hud_boss_bar_frame,
    "hud_boss_bar_fill": build_hud_boss_bar_fill,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    expected = [name for name in level1_assets.assets(AREA) if name != "contact_sheet"]
    missing = [name for name in expected if name not in BUILDERS]
    if missing:
        raise RuntimeError("missing builders: " + ", ".join(missing))
    for name in expected:
        BUILDERS[name]()
    build_contact_sheet()
    print("[level1_ui_hud] complete", flush=True)


if __name__ == "__main__":
    main()
