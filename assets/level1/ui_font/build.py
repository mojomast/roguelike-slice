"""Procedural neon glyph sheets for the level 1 HUD.

Run from the repository root:
    blender -b -P assets/level1/ui_font/build.py
"""
import copy
import json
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

OUT_DIR = os.environ.get("LEVEL1_OUT") or SCRIPT_DIR
AREA = "ui_font"

STYLE = copy.deepcopy(neon_style.STYLE)
STYLE.update({
    "font": {
        "score_front": "cyan",
        "score_back": "magenta",
        "multiplier_front": "orange",
        "multiplier_back": "magenta",
        "front_strength": 8.5,
        "back_strength": 6.0,
        "width_fill": 0.76,
        "height_fill": 0.68,
        "bottom_margin": 0.16,
        "vertical_stretch": 1.75,
        "shadow_x": 1.35,
        "shadow_z": -1.15,
        "extrude": 0.035,
        "bevel": 0.018,
        "bevel_resolution": 2,
        "multiplier_size_boost": 1.08,
    },
    "sheet": {
        "grid_alpha": 0.11,
        "panel_alpha": 0.28,
        "scanline_step": 6,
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


def emission_material(name, color_name, strength):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    emit = nodes.new("ShaderNodeEmission")
    emit.inputs["Color"].default_value = color(color_name)
    emit.inputs["Strength"].default_value = strength
    mat.node_tree.links.new(emit.outputs["Emission"], out.inputs["Surface"])
    return mat


def side_camera(width, height, zcenter=0.0, margin=1.0):
    scene = bpy.context.scene
    data = bpy.data.cameras.new("side_camera")
    data.type = "ORTHO"
    data.ortho_scale = width * margin
    data.clip_start = 0.01
    data.clip_end = 100.0
    cam = bpy.data.objects.new("side_camera", data)
    bpy.context.collection.objects.link(cam)
    cam.location = (0.0, -STYLE["camera"]["distance"], zcenter)
    direction = Vector((0.0, 0.0, zcenter)) - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam
    return cam


def configure_render(name):
    scene = bpy.context.scene
    width, height = level1_assets.assets(AREA)[name]["size"]
    scene.render.engine = STYLE["render"]["engine"]
    if hasattr(scene, "eevee"):
        scene.eevee.taa_render_samples = STYLE["render"]["samples"]
    scene.render.resolution_x = width
    scene.render.resolution_y = height
    scene.render.resolution_percentage = int(STYLE["render"]["resolution_percentage"] * STYLE["render_scale"])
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
        glare.threshold = STYLE["render"]["glare_threshold"]
        glare.size = STYLE["render"]["glare_size"]
        glare.mix = STYLE["render"]["glare_mix"]
        comp = nodes.new("CompositorNodeComposite")
        scene.node_tree.links.new(layers.outputs["Image"], glare.inputs["Image"])
        scene.node_tree.links.new(glare.outputs["Image"], comp.inputs["Image"])


def scene_path(name):
    return os.path.join(OUT_DIR, level1_assets.filename(name))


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


def force_tile_edges(path):
    img = bpy.data.images.load(path, check_existing=False)
    arr = np.empty(len(img.pixels), dtype=np.float32)
    img.pixels.foreach_get(arr)
    arr = arr.reshape((img.size[1], img.size[0], 4))
    arr[:, -1, :] = arr[:, 0, :]
    img.pixels.foreach_set(arr.reshape(-1))
    img.save()
    bpy.data.images.remove(img)


def render_asset(name):
    configure_render(name)
    print("[ui_font] rendering " + name, flush=True)
    bpy.ops.render.render(write_still=True)


def make_text_object(name, body, material, loc, scale):
    curve = bpy.data.curves.new(name + "_curve", "FONT")
    curve.body = body
    curve.align_x = "CENTER"
    curve.align_y = "BOTTOM_BASELINE"
    curve.size = 1.0
    curve.extrude = STYLE["font"]["extrude"]
    curve.bevel_depth = STYLE["font"]["bevel"]
    curve.bevel_resolution = STYLE["font"]["bevel_resolution"]
    curve.resolution_u = 4
    curve.materials.append(material)
    obj = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(obj)
    obj.location = loc
    obj.rotation_euler = (math.radians(90.0), 0.0, 0.0)
    obj.scale = (scale[0], scale[1], scale[0])
    return obj


def text_metrics(body):
    curve = bpy.data.curves.new("measure_curve", "FONT")
    curve.body = body
    curve.align_x = "CENTER"
    curve.align_y = "BOTTOM_BASELINE"
    curve.size = 1.0
    obj = bpy.data.objects.new("measure", curve)
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.update()
    width = obj.dimensions.x
    ys = [corner[1] for corner in obj.bound_box]
    metrics = (width, max(ys), max(0.0, -min(ys)))
    bpy.data.objects.remove(obj, do_unlink=True)
    bpy.data.curves.remove(curve)
    return metrics


def build_font_sheet(name, front_key, back_key, size_boost=1.0):
    spec = level1_assets.assets(AREA)[name]
    width, height = spec["size"]
    cell_w, cell_h = spec["cell"]
    chars = spec["chars"]
    cols = width // cell_w
    reset_scene()
    front = emission_material(name + "_front", front_key, STYLE["font"]["front_strength"])
    back = emission_material(name + "_back", back_key, STYLE["font"]["back_strength"])

    widest = 0.001
    ascent = 0.001
    descent = 0.0
    for char in chars:
        glyph_width, glyph_ascent, glyph_descent = text_metrics(char)
        widest = max(widest, glyph_width)
        ascent = max(ascent, glyph_ascent)
        descent = max(descent, glyph_descent)
    scale_x = cell_w * STYLE["font"]["width_fill"] / widest * size_boost
    fit_y = cell_h * STYLE["font"]["height_fill"] / (ascent + descent)
    scale_y = min(fit_y, scale_x * STYLE["font"]["vertical_stretch"]) * size_boost
    scale = (scale_x, scale_y)

    for index, char in enumerate(chars):
        col = index % cols
        row = index // cols
        x = -width * 0.5 + (col + 0.5) * cell_w
        row_bottom = height * 0.5 - (row + 1) * cell_h
        baseline = row_bottom + cell_h * STYLE["font"]["bottom_margin"] + descent * scale_y
        stem = "glyph_%02d" % index
        make_text_object(stem + "_back", char, back,
                         (x + STYLE["font"]["shadow_x"], 0.10, baseline + STYLE["font"]["shadow_z"]), scale)
        make_text_object(stem + "_front", char, front, (x, -0.12, baseline), scale)

    side_camera(float(width), float(height), margin=1.0)
    render_asset(name)
    data = {"cell": [cell_w, cell_h], "cols": cols, "chars": chars}
    with open(os.path.join(OUT_DIR, name + "_map.json"), "w", encoding="utf-8") as handle:
        json.dump(data, handle, separators=(",", ":"))
        handle.write("\n")
    print("[ui_font] wrote " + name + "_map.json", flush=True)


def build_font_score():
    build_font_sheet("font_score", STYLE["font"]["score_front"], STYLE["font"]["score_back"])


def build_font_multiplier():
    build_font_sheet("font_multiplier", STYLE["font"]["multiplier_front"], STYLE["font"]["multiplier_back"],
                     STYLE["font"]["multiplier_size_boost"])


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
    min_width, min_height = level1_assets.CONTACT_SHEET["size"]
    width = int(min_width * STYLE["contact_sheet_scale"])
    height = int(min_height * STYLE["contact_sheet_scale"])
    canvas = np.zeros((height, width, 4), dtype=np.float32)
    top = np.array(color("hull")[:3], dtype=np.float32) * 1.25
    bottom = np.array(color("void")[:3], dtype=np.float32) + np.array((0.008, 0.0, 0.025), dtype=np.float32)
    t = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    canvas[..., :3] = bottom * (1.0 - t) + top * t
    canvas[..., 3] = 1.0

    cyan = np.array(color("cyan"), dtype=np.float32)
    magenta = np.array(color("magenta"), dtype=np.float32)
    orange = np.array(color("orange"), dtype=np.float32)
    for y in range(0, height, STYLE["sheet"]["scanline_step"]):
        canvas[y:y + 1, :, :3] += cyan[:3] * 0.018
    for x in range(0, width, 80):
        canvas[:, x:x + 1, :3] += magenta[:3] * 0.012

    score = image_array(scene_path("font_score"))
    mult = image_array(scene_path("font_multiplier"))
    score_w = 1050
    score_h = max(1, int(score.shape[0] * score_w / score.shape[1]))
    mult_w = 860
    mult_h = max(1, int(mult.shape[0] * mult_w / mult.shape[1]))
    score = resize_nearest(score, score_w, score_h)
    mult = resize_nearest(mult, mult_w, mult_h)

    sx, sy = 90, 430
    mx, my = 170, 155
    pad = 24
    draw_rect(canvas, sx - pad, sy - pad, sx + score_w + pad, sy + score_h + pad,
              (0.02, 0.0, 0.055, STYLE["sheet"]["panel_alpha"]))
    draw_rect(canvas, mx - pad, my - pad, mx + mult_w + pad, my + mult_h + pad,
              (0.055, 0.0, 0.035, STYLE["sheet"]["panel_alpha"]))
    composite(canvas, score, sx, sy)
    composite(canvas, mult, mx, my)

    for x0, y0, x1, y1, col in (
            (sx - pad, sy + score_h + pad - 2, sx + score_w + pad, sy + score_h + pad, cyan),
            (sx - pad, sy - pad, sx + score_w + pad, sy - pad + 2, magenta),
            (mx - pad, my + mult_h + pad - 2, mx + mult_w + pad, my + mult_h + pad, orange),
            (mx - pad, my - pad, mx + mult_w + pad, my - pad + 2, magenta)):
        canvas[y0:y1, x0:x1, :3] = col[:3]

    write_image(scene_path("contact_sheet"), canvas)
    print("[ui_font] wrote contact_sheet", flush=True)


BUILDERS = {
    "font_score": build_font_score,
    "font_multiplier": build_font_multiplier,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    expected = [name for name, spec in level1_assets.assets(AREA).items() if spec["kind"] == "font"]
    missing = [name for name in expected if name not in BUILDERS]
    if missing:
        raise RuntimeError("missing builders: " + ", ".join(missing))
    for name in expected:
        BUILDERS[name]()
    build_contact_sheet()
    print("[ui_font] complete", flush=True)


if __name__ == "__main__":
    main()
