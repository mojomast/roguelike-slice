"""Procedural level 1 ui_cards assets: mutation card frames and icons.

Run from the repository root:
    blender -b -P assets/level1/ui_cards/build.py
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

OUT_DIR = os.environ.get("LEVEL1_OUT") or SCRIPT_DIR

STYLE = copy.deepcopy(neon_style.STYLE)
# Area-only style keys for ui_cards: everything tunable lives in this block.
STYLE["palette"]["gold"] = (1.00, 0.62, 0.10, 1.0)
STYLE["cards"] = {
    "world_width": 2.0,          # ortho width; height follows the 256x384 aspect
    "half_width": 0.92,
    "half_height": 1.42,
    "corner_radius": 0.30,
    "frame_wire_radius": 0.030,
    "inner_wire_radius": 0.018,
    "title_band": {"zcenter": 1.02, "half_width": 0.68, "half_height": 0.20},
    "art_window": {"zcenter": 0.10, "half_width": 0.72, "half_height": 0.78},
    "bottom_band": {"zcenter": -1.08, "half_width": 0.68, "half_height": 0.16},
    "legendary_ornament_size": 0.16,
    "back_emblem_radius": 0.42,
}
STYLE["icons"] = {
    "world_width": 2.0,          # square cells: ortho width == ortho height
    "wire_radius": 0.055,
    "detail_radius": 0.032,
    "fill_margin": 0.82,         # glyphs reach about +-this in world units
}

SIZES = level1_assets.assets("ui_cards")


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


def hull_material(name="hull", alpha=None):
    if alpha is None:
        alpha = STYLE["materials"]["hull_alpha"]
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = color("hull")
    bsdf.inputs["Metallic"].default_value = STYLE["materials"]["hull_metallic"]
    bsdf.inputs["Roughness"].default_value = STYLE["materials"]["hull_roughness"]
    bsdf.inputs["Emission Color"].default_value = color("hull_glow")
    bsdf.inputs["Emission Strength"].default_value = STYLE["materials"]["hull_emission"]
    bsdf.inputs["Alpha"].default_value = alpha
    if alpha < 1.0:
        mat.surface_render_method = "BLENDED"
    return mat


def ui_materials():
    return {
        "hull": hull_material(),
        "cyan": emission_material("cyan_wire", "cyan"),
        "magenta": emission_material("magenta_wire", "magenta", STYLE["materials"]["accent_strength"]),
        "violet": emission_material("violet_wire", "violet"),
        "orange": emission_material("orange_wire", "orange", STYLE["materials"]["accent_strength"]),
        "gold": emission_material("gold_wire", "gold", STYLE["materials"]["accent_strength"]),
        "white": emission_material("white_core", "white", STYLE["materials"]["accent_strength"]),
    }


def closed(poly):
    return list(poly) + [poly[0]]


def circle(cx, cz, radius, count=48, xradius=None, start=0.0, end=math.tau):
    xr = xradius if xradius is not None else radius
    return [(cx + math.cos(start + (end - start) * i / (count - 1)) * xr,
             cz + math.sin(start + (end - start) * i / (count - 1)) * radius)
            for i in range(count)]


def rounded_rect(cx, cz, half_w, half_h, radius, per_corner=6):
    """Closed rounded-rectangle outline centred at (cx, cz) in the XZ plane."""
    pts = []
    corners = [
        (cx + half_w - radius, cz + half_h - radius, 0.0),
        (cx - half_w + radius, cz + half_h - radius, math.pi * 0.5),
        (cx - half_w + radius, cz - half_h + radius, math.pi),
        (cx + half_w - radius, cz - half_h + radius, math.pi * 1.5),
    ]
    for ccx, ccz, start in corners:
        for i in range(per_corner):
            a = start + (math.pi * 0.5) * i / (per_corner - 1)
            pts.append((ccx + math.cos(a) * radius, ccz + math.sin(a) * radius))
    return pts


def plate(name, outline, material, y=0.0):
    mesh = bpy.data.meshes.new(name + "_mesh")
    mesh.from_pydata([(x, y, z) for x, z in outline], [], [tuple(range(len(outline)))])
    mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def wire(name, polylines, material, radius=None, y=-0.18):
    curve = bpy.data.curves.new(name + "_curve", "CURVE")
    curve.dimensions = "3D"
    curve.resolution_u = 1
    curve.bevel_depth = radius if radius is not None else STYLE["materials"]["wire_radius"]
    curve.bevel_resolution = STYLE["materials"]["bevel_resolution"]
    for poly in polylines:
        if len(poly) < 2:
            continue
        spline = curve.splines.new("POLY")
        spline.points.add(len(poly) - 1)
        for point, co in zip(spline.points, poly):
            if len(co) == 2:
                x, z = co
                yy = y
            else:
                x, yy, z = co
            point.co = (x, yy, z, 1.0)
    curve.materials.append(material)
    obj = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(obj)
    return obj


def side_camera(width, height, zcenter=0.0, margin=None):
    scene = bpy.context.scene
    data = bpy.data.cameras.new("side_camera")
    data.type = "ORTHO"
    data.sensor_fit = "HORIZONTAL"
    data.ortho_scale = width * (STYLE["camera"]["margin"] if margin is None else margin)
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
    width, height = SIZES[name]["size"]
    scene.render.engine = STYLE["render"]["engine"]
    scene.eevee.taa_render_samples = STYLE["render"]["samples"]
    scene.render.resolution_x = width
    scene.render.resolution_y = height
    scene.render.resolution_percentage = int(STYLE["render"]["resolution_percentage"] * STYLE["render_scale"])
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    scene.render.film_transparent = True
    scene.render.filepath = os.path.join(OUT_DIR, level1_assets.filename(name))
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


def render_asset(name, tile=False):
    configure_render(name)
    print("[ui_cards] rendering " + name, flush=True)
    bpy.ops.render.render(write_still=True)
    if tile:
        force_tile_edges(scene_path(name))


def strip_xoff(index, frames, spacing):
    """World X offset of strip cell `index` so `frames` equal cells sit left to right."""
    return (index - (frames - 1) * 0.5) * spacing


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
    src = np.zeros((y1 - y0, x1 - x0, 4), dtype=np.float32)
    src[:, :] = rgba
    composite(dst, src, x0, y0)


# ---------------------------------------------------------------------------
# Card frames
# ---------------------------------------------------------------------------

def card_frame(color_name, legendary=False):
    reset_scene()
    mats = ui_materials()
    spec = STYLE["cards"]
    hw, hh, cr = spec["half_width"], spec["half_height"], spec["corner_radius"]
    rframe = spec["frame_wire_radius"]
    rinner = spec["inner_wire_radius"]
    mat = mats[color_name]
    outer = rounded_rect(0.0, 0.0, hw, hh, cr)
    wire("card_outer", [closed(outer)], mat, rframe, -0.20)
    wire("card_outer2", [closed(rounded_rect(0.0, 0.0, hw - 0.055, hh - 0.055, cr - 0.05))],
         mats["white"], rinner * 0.8, -0.21)
    tb = spec["title_band"]
    wire("title_band", [closed(rounded_rect(0.0, tb["zcenter"], tb["half_width"], tb["half_height"], 0.09))],
         mat, rinner, -0.22)
    aw = spec["art_window"]
    wire("art_window", [closed(rounded_rect(0.0, aw["zcenter"], aw["half_width"], aw["half_height"], 0.14))],
         mat, rinner * 1.15, -0.22)
    # faint dark fill inside the art window so the frame reads as a card
    plate("art_fill", rounded_rect(0.0, aw["zcenter"], aw["half_width"] - 0.02,
                                   aw["half_height"] - 0.02, 0.12, 4), mats["hull"], 0.04)
    bb = spec["bottom_band"]
    wire("bottom_band", [closed(rounded_rect(0.0, bb["zcenter"], bb["half_width"], bb["half_height"], 0.08))],
         mats["violet"], rinner * 0.9, -0.22)
    # corner accents just inside the frame
    accents = []
    for sx in (-1, 1):
        for sz in (-1, 1):
            ax, az = sx * (hw - 0.16), sz * (hh - 0.16)
            accents.append([(ax - sx * 0.14, az), (ax, az)])
            accents.append([(ax, az - sz * 0.14), (ax, az)])
    wire("corner_accents", accents, mat, rinner, -0.23)
    if legendary:
        size = spec["legendary_ornament_size"]
        # diamond ornaments at the midpoints of each side plus a crown chevron
        ornaments = []
        for mx, mz in ((0.0, hh - 0.02), (0.0, -(hh - 0.02)), (hw - 0.02, 0.0), (-(hw - 0.02), 0.0)):
            ornaments.append(closed([(mx, mz + size), (mx + size * 0.62, mz),
                                     (mx, mz - size), (mx - size * 0.62, mz)]))
        ornaments.append([(-0.30, hh - 0.30), (0.0, hh - 0.16), (0.30, hh - 0.30)])
        wire("legendary_ornaments", ornaments, mats["white"], rinner, -0.24)
        wire("legendary_ring", [closed(rounded_rect(0.0, 0.0, hw + 0.035, hh + 0.035, cr + 0.03))],
             mats["gold"], rinner * 0.85, -0.19)
    side_camera(spec["world_width"], spec["world_width"] * 1.5)
    return mats


def build_card_frame_common():
    card_frame("cyan")
    render_asset("card_frame_common")


def build_card_frame_rare():
    card_frame("violet")
    render_asset("card_frame_rare")


def build_card_frame_epic():
    card_frame("magenta")
    render_asset("card_frame_epic")


def build_card_frame_legendary():
    card_frame("gold", legendary=True)
    render_asset("card_frame_legendary")


def build_card_back():
    reset_scene()
    mats = ui_materials()
    spec = STYLE["cards"]
    hw, hh, cr = spec["half_width"], spec["half_height"], spec["corner_radius"]
    rframe = spec["frame_wire_radius"]
    rinner = spec["inner_wire_radius"]
    # filled dark body: the back is opaque card stock
    plate("back_body", rounded_rect(0.0, 0.0, hw, hh, cr), mats["hull"], 0.05)
    wire("back_rim", [closed(rounded_rect(0.0, 0.0, hw, hh, cr))], mats["magenta"], rframe, -0.20)
    wire("back_inner", [closed(rounded_rect(0.0, 0.0, hw - 0.10, hh - 0.10, cr - 0.08))],
         mats["violet"], rinner, -0.21)
    # central emblem: diamond inside a circle inside a diamond
    er = spec["back_emblem_radius"]
    emblem = [circle(0.0, 0.0, er, 48),
              closed([(0.0, er * 1.45), (er * 0.9, 0.0), (0.0, -er * 1.45), (-er * 0.9, 0.0)]),
              closed([(0.0, er * 0.72), (er * 0.45, 0.0), (0.0, -er * 0.72), (-er * 0.45, 0.0)])]
    wire("back_emblem", emblem, mats["cyan"], rinner * 1.2, -0.22)
    # circuit traces radiating from the emblem to the edges
    traces = []
    for sx in (-1, 1):
        for sz in (-1, 1):
            traces.append([(sx * er * 0.95, sz * er * 0.55),
                           (sx * (hw - 0.42), sz * er * 0.55),
                           (sx * (hw - 0.24), sz * (er * 0.55 + 0.18 * sz))])
            traces.append([(sx * er * 0.55, sz * er * 1.05),
                           (sx * er * 0.55, sz * (hh - 0.40)),
                           (sx * (er * 0.55 + 0.18 * sx), sz * (hh - 0.22))])
    wire("back_traces", traces, mats["violet"], rinner * 0.8, -0.23)
    # small node dots at the trace ends
    nodes = []
    for sx in (-1, 1):
        for sz in (-1, 1):
            nodes.append(circle(sx * (hw - 0.24), sz * (er * 0.55 + 0.18 * sz), 0.035, 10))
            nodes.append(circle(sx * (er * 0.55 + 0.18 * sx), sz * (hh - 0.22), 0.035, 10))
    wire("back_nodes", nodes, mats["cyan"], rinner * 0.7, -0.24)
    side_camera(spec["world_width"], spec["world_width"] * 1.5)
    render_asset("card_back")


# ---------------------------------------------------------------------------
# Mutation icons (96x96)
# ---------------------------------------------------------------------------

def icon_scene():
    reset_scene()
    return ui_materials(), STYLE["icons"]["wire_radius"], STYLE["icons"]["detail_radius"]


def render_icon(name):
    side_camera(STYLE["icons"]["world_width"], STYLE["icons"]["world_width"])
    render_asset(name)


def arrow_polys(start, end, head):
    sx, sz = start
    ex, ez = end
    dx, dz = ex - sx, ez - sz
    length = math.hypot(dx, dz) or 1.0
    ux, uz = dx / length, dz / length
    px, pz = -uz, ux
    bx, bz = ex - ux * head, ez - uz * head
    return [
        [(sx, sz), (ex - ux * head * 0.4, ez - uz * head * 0.4)],
        [(ex, ez), (bx + px * head * 0.55, bz + pz * head * 0.55)],
        [(ex, ez), (bx - px * head * 0.55, bz - pz * head * 0.55)],
    ]


def star_polys(cx, cz, radius, count=4, ratio=0.45):
    polys = []
    for i in range(count):
        a = math.tau * i / count
        x1 = cx + math.cos(a) * radius * ratio
        z1 = cz + math.sin(a) * radius * ratio
        x2 = cx + math.cos(a) * radius
        z2 = cz + math.sin(a) * radius
        polys.append([(x1, z1), (x2, z2)])
    return polys


def plus_polys(cx, cz, size):
    return [[(cx - size, cz), (cx + size, cz)], [(cx, cz - size), (cx, cz + size)]]


def build_mut_spread_shot():
    mats, rw, rd = icon_scene()
    origin = (0.0, -0.62)
    polys = []
    for deg in (-32.0, 0.0, 32.0):
        a = math.radians(90.0 + deg)
        end = (origin[0] + math.cos(a) * 1.35, origin[1] + math.sin(a) * 1.35)
        polys += arrow_polys(origin, end, 0.22)
    wire("spread_arrows", polys, mats["cyan"], rw, -0.20)
    plate("spread_origin", circle(origin[0], origin[1], 0.10, 16), mats["white"], -0.24)
    render_icon("mut_spread_shot")


def build_mut_pierce():
    mats, rw, rd = icon_scene()
    block = closed([(-0.42, 0.42), (0.10, 0.42), (0.10, -0.42), (-0.42, -0.42)])
    wire("pierce_block", [block], mats["violet"], rw, -0.20)
    wire("pierce_arrow", arrow_polys((-0.85, 0.0), (0.88, 0.0), 0.26), mats["orange"], rw, -0.24)
    wire("pierce_core", [[(-0.80, 0.0), (0.55, 0.0)]], mats["white"], rd, -0.26)
    render_icon("mut_pierce")


def build_mut_ricochet():
    mats, rw, rd = icon_scene()
    pts = [(-0.78, -0.62), (-0.34, 0.52), (0.16, -0.28), (0.66, 0.58)]
    zig = arrow_polys(pts[0], pts[1], 0.0)[:1]
    poly = [pts[0], pts[1], pts[2], pts[3]]
    wire("ricochet_path", [poly], mats["cyan"], rw, -0.20)
    head = arrow_polys(pts[2], pts[3], 0.24)[1:]
    wire("ricochet_head", head, mats["cyan"], rw, -0.21)
    sparks = star_polys(pts[1][0], pts[1][1], 0.20, 4) + star_polys(pts[2][0], pts[2][1], 0.18, 4)
    wire("ricochet_sparks", sparks, mats["orange"], rd, -0.22)
    render_icon("mut_ricochet")


def build_mut_homing():
    mats, rw, rd = icon_scene()
    tx, tz = 0.42, 0.34
    wire("homing_target", [circle(tx, tz, 0.26, 32), circle(tx, tz, 0.11, 20)], mats["magenta"], rd * 1.2, -0.20)
    plate("homing_dot", circle(tx, tz, 0.05, 12), mats["white"], -0.25)
    # curved arrow: quadratic bezier from lower left up to the target
    p0 = (-0.72, -0.58)
    p1 = (-0.55, 0.55)
    p2 = (tx - 0.22, tz - 0.24)
    curve_pts = []
    for i in range(17):
        t = i / 16.0
        x = (1 - t) ** 2 * p0[0] + 2 * (1 - t) * t * p1[0] + t * t * p2[0]
        z = (1 - t) ** 2 * p0[1] + 2 * (1 - t) * t * p1[1] + t * t * p2[1]
        curve_pts.append((x, z))
    wire("homing_path", [curve_pts], mats["cyan"], rw, -0.22)
    wire("homing_head", arrow_polys(curve_pts[-4], curve_pts[-1], 0.20)[1:], mats["cyan"], rw, -0.23)
    render_icon("mut_homing")


def build_mut_chain_lightning():
    mats, rw, rd = icon_scene()
    bolt = [(0.12, 0.84), (-0.26, 0.10), (-0.03, 0.10), (-0.14, -0.84),
            (0.30, -0.04), (0.06, -0.04)]
    plate("chain_bolt_fill", bolt, mats["orange"], -0.18)
    wire("chain_bolt_rim", [closed(bolt)], mats["white"], rd, -0.24)
    fork_r = [(0.10, -0.02), (0.44, -0.22), (0.34, -0.30), (0.62, -0.58)]
    fork_l = [(-0.12, 0.08), (-0.50, -0.10), (-0.40, -0.20), (-0.68, -0.46)]
    wire("chain_forks", [fork_r, fork_l], mats["cyan"], rw * 0.8, -0.22)
    wire("chain_fork_tips", star_polys(0.62, -0.58, 0.13, 4) + star_polys(-0.68, -0.46, 0.13, 4),
         mats["cyan"], rd * 0.9, -0.25)
    render_icon("mut_chain_lightning")


def build_mut_overcharge():
    mats, rw, rd = icon_scene()
    body = closed(rounded_rect(-0.05, -0.05, 0.36, 0.56, 0.10))
    nub = closed(rounded_rect(-0.05, 0.58, 0.14, 0.09, 0.04))
    wire("oc_battery", [body, nub], mats["cyan"], rw * 0.9, -0.20)
    bolt = [(0.10, 0.38), (-0.16, -0.02), (0.02, -0.04), (-0.12, -0.42)]
    wire("oc_bolt", [bolt], mats["orange"], rw, -0.24)
    sparks = star_polys(0.52, 0.55, 0.20, 4) + star_polys(-0.58, -0.55, 0.16, 4)
    wire("oc_sparks", sparks, mats["white"], rd, -0.22)
    render_icon("mut_overcharge")


def build_mut_time_slow():
    mats, rw, rd = icon_scene()
    top_cap = [(-0.48, 0.66), (0.48, 0.66)]
    bot_cap = [(-0.48, -0.66), (0.48, -0.66)]
    glass = [(-0.38, 0.58), (0.38, 0.58), (0.0, 0.02), (0.38, -0.58), (-0.38, -0.58), (0.0, -0.02), (-0.38, 0.58)]
    wire("time_glass", [top_cap, bot_cap, glass], mats["cyan"], rw, -0.20)
    sand = [(-0.16, -0.52), (0.16, -0.52), (0.0, -0.16)]
    plate("time_sand", sand, mats["magenta"], -0.24)
    wire("time_stream", [[(0.0, 0.42), (0.0, -0.10)]], mats["magenta"], rd, -0.25)
    render_icon("mut_time_slow")


def build_mut_magnet():
    mats, rw, rd = icon_scene()
    arc = circle(0.0, 0.05, 0.42, 24, start=0.0, end=math.pi)
    body = [(0.42, -0.30)] + list(reversed(arc)) + [(-0.42, -0.30)]
    # build the horseshoe as two parallel wires: outer arc + legs
    outer = circle(0.0, 0.10, 0.52, 24, start=0.0, end=math.pi)
    legs_outer = [[(0.52, 0.10), (0.52, -0.44)], [(-0.52, 0.10), (-0.52, -0.44)]]
    inner = circle(0.0, 0.10, 0.22, 16, start=0.0, end=math.pi)
    legs_inner = [[(0.22, 0.10), (0.22, -0.44)], [(-0.22, 0.10), (-0.22, -0.44)]]
    wire("magnet_body", [outer, inner] + legs_outer + legs_inner, mats["magenta"], rw * 0.85, -0.20)
    # pole caps
    cap_r = closed([(0.22, -0.44), (0.52, -0.44), (0.52, -0.62), (0.22, -0.62)])
    cap_l = closed([(-0.52, -0.44), (-0.22, -0.44), (-0.22, -0.62), (-0.52, -0.62)])
    wire("magnet_caps", [cap_r, cap_l], mats["white"], rd * 1.2, -0.22)
    plate("magnet_cap_r", [(0.22, -0.44), (0.52, -0.44), (0.52, -0.62), (0.22, -0.62)], mats["cyan"], -0.19)
    plate("magnet_cap_l", [(-0.52, -0.44), (-0.22, -0.44), (-0.22, -0.62), (-0.52, -0.62)], mats["cyan"], -0.19)
    # field lines pulling inward toward the poles
    field = [[(0.72, -0.85), (0.44, -0.72)], [(-0.72, -0.85), (-0.44, -0.72)], [(0.0, -0.92), (0.0, -0.72)]]
    wire("magnet_field", field, mats["cyan"], rd, -0.23)
    render_icon("mut_magnet")


def build_mut_shield_regen():
    mats, rw, rd = icon_scene()
    shield = closed([(0.0, 0.72), (0.52, 0.50), (0.52, -0.08), (0.0, -0.70), (-0.52, -0.08), (-0.52, 0.50)])
    wire("shield_outline", [shield], mats["cyan"], rw, -0.20)
    inner = closed([(0.0, 0.56), (0.38, 0.40), (0.38, -0.06), (0.0, -0.54), (-0.38, -0.06), (-0.38, 0.40)])
    wire("shield_inner", [inner], mats["violet"], rd, -0.21)
    wire("shield_plus", plus_polys(0.0, 0.04, 0.22), mats["white"], rw, -0.24)
    render_icon("mut_shield_regen")


def build_mut_extra_option():
    mats, rw, rd = icon_scene()
    for cx, cz in ((-0.34, 0.16), (0.34, -0.16)):
        wire("option_orb", [circle(cx, cz, 0.30, 32)], mats["cyan"], rw * 0.9, -0.20)
        wire("option_core", [circle(cx, cz, 0.15, 20)], mats["violet"], rd, -0.21)
        plate("option_dot", circle(cx, cz, 0.07, 14), mats["white"], -0.24)
    link = circle(0.0, 0.0, 0.62, 24, xradius=0.68, start=math.radians(200), end=math.radians(340))
    wire("option_link", [link], mats["magenta"], rd, -0.22)
    render_icon("mut_extra_option")


def build_mut_crit():
    mats, rw, rd = icon_scene()
    wire("crit_ring", [circle(0.0, 0.0, 0.46, 40)], mats["magenta"], rw * 0.85, -0.20)
    ticks = []
    for a in (0.0, math.pi * 0.5, math.pi, math.pi * 1.5):
        ticks.append([(math.cos(a) * 0.58, math.sin(a) * 0.58), (math.cos(a) * 0.78, math.sin(a) * 0.78)])
    wire("crit_ticks", ticks, mats["magenta"], rw * 0.8, -0.21)
    wire("crit_burst", star_polys(0.0, 0.0, 0.40, 8, 0.12), mats["white"], rd * 1.1, -0.24)
    plate("crit_dot", circle(0.0, 0.0, 0.07, 14), mats["orange"], -0.25)
    render_icon("mut_crit")


def build_mut_bomb_plus():
    mats, rw, rd = icon_scene()
    bx, bz = -0.18, -0.16
    wire("bomb_body", [circle(bx, bz, 0.42, 36)], mats["violet"], rw, -0.20)
    plate("bomb_fill", circle(bx, bz, 0.30, 28), mats["hull"], -0.19)
    wire("bomb_cap", [closed(rounded_rect(bx + 0.28, bz + 0.36, 0.10, 0.07, 0.03, 3))], mats["violet"], rd, -0.21)
    fuse = circle(bx + 0.38, bz + 0.52, 0.16, 12, start=math.radians(180), end=math.radians(330))
    wire("bomb_fuse", [fuse], mats["cyan"], rd, -0.22)
    wire("bomb_spark", star_polys(bx + 0.52, bz + 0.60, 0.16, 5), mats["orange"], rd, -0.23)
    wire("bomb_plus", plus_polys(0.44, -0.36, 0.22), mats["white"], rw * 1.1, -0.26)
    wire("bomb_plus_ring", [circle(0.44, -0.36, 0.30, 28)], mats["cyan"], rd, -0.24)
    render_icon("mut_bomb_plus")


def build_mut_wide_laser():
    mats, rw, rd = icon_scene()
    plate("laser_beam", [(-0.82, 0.20), (0.82, 0.20), (0.82, -0.20), (-0.82, -0.20)], mats["magenta"], -0.16)
    plate("laser_core", [(-0.82, 0.08), (0.82, 0.08), (0.82, -0.08), (-0.82, -0.08)], mats["white"], -0.20)
    edges = [[(-0.82, 0.20), (0.82, 0.20)], [(-0.82, -0.20), (0.82, -0.20)]]
    wire("laser_edges", edges, mats["cyan"], rd * 1.2, -0.24)
    flare = star_polys(0.82, 0.0, 0.22, 4) + star_polys(-0.82, 0.0, 0.22, 4)
    wire("laser_flare", flare, mats["cyan"], rd, -0.25)
    render_icon("mut_wide_laser")


def build_mut_rapid_fire():
    mats, rw, rd = icon_scene()
    chevrons = []
    for i, xoff in enumerate((-0.52, -0.06, 0.40)):
        chevrons.append([(xoff - 0.20, 0.52), (xoff + 0.22, 0.0), (xoff - 0.20, -0.52)])
    wire("rapid_chevrons", chevrons, mats["cyan"], rw, -0.20)
    wire("rapid_echo", [[(x - 0.20, 0.52 * 0.6), (x + 0.22, 0.0), (x - 0.20, -0.52 * 0.6)]
                        for x in (-0.52, -0.06, 0.40)], mats["white"], rd, -0.24)
    render_icon("mut_rapid_fire")


def build_mut_score_mult():
    mats, rw, rd = icon_scene()
    wire("mult_ring", [circle(0.0, 0.0, 0.66, 48)], mats["violet"], rd * 1.2, -0.20)
    cross = [[(-0.38, 0.38), (0.38, -0.38)], [(-0.38, -0.38), (0.38, 0.38)]]
    wire("mult_x", cross, mats["gold"], rw * 1.25, -0.24)
    wire("mult_x_core", cross, mats["white"], rd, -0.26)
    render_icon("mut_score_mult")


def build_mut_glass_cannon():
    mats, rw, rd = icon_scene()
    # cannon silhouette pointing right: wide body, tapering barrel, muzzle ring
    body = closed([(-0.72, 0.34), (0.05, 0.34), (0.05, -0.34), (-0.72, -0.34), (-0.80, 0.0)])
    barrel = closed([(0.05, 0.22), (0.78, 0.10), (0.78, -0.10), (0.05, -0.22)])
    wire("cannon_body", [body, barrel], mats["cyan"], rw * 0.9, -0.20)
    wire("cannon_muzzle", [closed(rounded_rect(0.72, 0.0, 0.08, 0.15, 0.03, 3))], mats["white"], rd * 1.1, -0.22)
    wire("cannon_grip", [[(-0.55, -0.34), (-0.45, -0.62), (-0.28, -0.62), (-0.30, -0.34)]], mats["cyan"], rd * 1.2, -0.21)
    # crack zigzag splitting the body
    crack = [(-0.45, 0.34), (-0.30, 0.10), (-0.44, -0.02), (-0.22, -0.34)]
    crack2 = [(-0.30, 0.10), (-0.08, 0.0)]
    wire("cannon_crack", [crack, crack2], mats["orange"], rd * 1.3, -0.25)
    wire("cannon_shards", star_polys(-0.32, 0.05, 0.14, 4), mats["orange"], rd * 0.8, -0.26)
    render_icon("mut_glass_cannon")


# ---------------------------------------------------------------------------
# Contact sheet
# ---------------------------------------------------------------------------

def build_contact_sheet():
    min_width, min_height = SIZES["contact_sheet"]["size"]
    width = int(min_width * STYLE["contact_sheet_scale"])
    height = int(min_height * STYLE["contact_sheet_scale"])
    canvas = np.zeros((height, width, 4), dtype=np.float32)
    top = np.array(color("hull")[:3], dtype=np.float32)
    bottom = np.array((0.015, 0.001, 0.045), dtype=np.float32)
    t = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    canvas[..., :3] = bottom * (1.0 - t) + top * t
    canvas[..., 3] = 1.0
    cyan = np.array(color("cyan"), dtype=np.float32)
    magenta = np.array(color("magenta"), dtype=np.float32)
    # faint neon grid backdrop
    for x in range(0, width, 80):
        canvas[:, x:x + 1, :3] += cyan[:3] * 0.045
    for y in range(0, height, 80):
        canvas[y:y + 1, :, :3] += magenta[:3] * 0.04
    card_names = ["card_frame_common", "card_frame_rare", "card_frame_epic",
                  "card_frame_legendary", "card_back"]
    icon_names = sorted(n for n in SIZES if n.startswith("mut_"))
    # top row: the five cards, in pixel space y measured from the bottom
    card_scale = 0.62
    cw, chh = SIZES["card_frame_common"]["size"]
    tw, th = int(cw * card_scale), int(chh * card_scale)
    gap = 26
    total = len(card_names) * tw + (len(card_names) - 1) * gap
    x = (width - total) // 2
    y = height - th - 40
    for name in card_names:
        img = resize_nearest(image_array(scene_path(name)), tw, th)
        composite(canvas, img, x, y)
        x += tw + gap
    # below: the 16 mutation icons in two rows of eight
    icon_scale = 1.15
    iw, ih = SIZES["mut_crit"]["size"]
    sw, sh = int(iw * icon_scale), int(ih * icon_scale)
    igap = 30
    row_total = 8 * sw + 7 * igap
    for row in range(2):
        x = (width - row_total) // 2
        yy = y - 60 - sh - row * (sh + 34)
        for col in range(8):
            idx = row * 8 + col
            if idx >= len(icon_names):
                break
            img = resize_nearest(image_array(scene_path(icon_names[idx])), sw, sh)
            composite(canvas, img, x, yy)
            x += sw + igap
    # neon divider lines
    canvas[y + th + 18:y + th + 20, :, :3] = cyan[:3] * 0.55
    canvas[y - 24:y - 22, :, :3] = magenta[:3] * 0.55
    write_image(scene_path("contact_sheet"), canvas)
    print("[ui_cards] wrote contact_sheet", flush=True)


BUILDERS = {
    "card_frame_common": build_card_frame_common,
    "card_frame_rare": build_card_frame_rare,
    "card_frame_epic": build_card_frame_epic,
    "card_frame_legendary": build_card_frame_legendary,
    "card_back": build_card_back,
    "mut_spread_shot": build_mut_spread_shot,
    "mut_pierce": build_mut_pierce,
    "mut_ricochet": build_mut_ricochet,
    "mut_homing": build_mut_homing,
    "mut_chain_lightning": build_mut_chain_lightning,
    "mut_overcharge": build_mut_overcharge,
    "mut_time_slow": build_mut_time_slow,
    "mut_magnet": build_mut_magnet,
    "mut_shield_regen": build_mut_shield_regen,
    "mut_extra_option": build_mut_extra_option,
    "mut_crit": build_mut_crit,
    "mut_bomb_plus": build_mut_bomb_plus,
    "mut_wide_laser": build_mut_wide_laser,
    "mut_rapid_fire": build_mut_rapid_fire,
    "mut_score_mult": build_mut_score_mult,
    "mut_glass_cannon": build_mut_glass_cannon,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    expected = [name for name in level1_assets.AREAS["ui_cards"]]
    missing = [name for name in expected if name not in BUILDERS]
    if missing:
        raise RuntimeError("missing builders: " + ", ".join(missing))
    for name in expected:
        BUILDERS[name]()
    build_contact_sheet()
    print("[ui_cards] complete", flush=True)


if __name__ == "__main__":
    main()
