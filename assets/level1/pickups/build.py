"""Procedural level 1 pickup sprites in the neon synthwave style.

Run from the repository root:
    blender -b -P assets/level1/pickups/build.py
"""
import copy
import math
import os
import sys
import time

import bpy
import numpy as np
from mathutils import Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
SHARED_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "_shared"))
if SHARED_DIR not in sys.path:
    sys.path.insert(0, SHARED_DIR)
import level1_assets  # noqa: E402
import neon_style  # noqa: E402

AREA = "pickups"
OUT_DIR = os.environ.get("LEVEL1_OUT") or SCRIPT_DIR
STYLE = copy.deepcopy(neon_style.STYLE)
STYLE["pickups"] = {
    "badge_rx": 2.05,
    "badge_rz": 1.72,
    "badge_inner_scale": 0.84,
    "badge_outer_radius": 0.070,
    "badge_inner_radius": 0.035,
    "symbol_wire_radius": 0.095,
    "symbol_detail_radius": 0.050,
    "capsule_radius": 0.72,
    "capsule_half_length": 0.75,
    "capsule_wire_radius": 0.060,
    "capsule_flash_radius": 0.082,
    "small_wire_radius": 0.050,
    "small_detail_radius": 0.032,
}
STYLE["camera"]["frames"].update({
    "icon": (5.05, 5.05),
    "powerup_capsule": (6.40, 2.14),
    "pickup_score_gem": (2.30, 2.30),
    "pickup_extra_life": (3.35, 3.35),
    "pickup_chip": (2.30, 2.30),
})


def color(name):
    return STYLE["palette"][name]


def spec(name):
    return level1_assets.assets(AREA)[name]


def scene_path(name):
    return os.path.join(OUT_DIR, level1_assets.filename(name))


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
    if alpha < 1.0 and hasattr(mat, "surface_render_method"):
        mat.surface_render_method = "BLENDED"
    return mat


def pickup_materials():
    fill = STYLE["materials"]["fill_strength"]
    return {
        "hull": hull_material(),
        "cyan": emission_material("cyan_wire", "cyan"),
        "magenta": emission_material("magenta_wire", "magenta", STYLE["materials"]["accent_strength"]),
        "violet": emission_material("violet_wire", "violet"),
        "orange": emission_material("orange_wire", "orange", STYLE["materials"]["accent_strength"]),
        "white": emission_material("white_core", "white", STYLE["materials"]["accent_strength"]),
        "cyan_fill": emission_material("cyan_fill", "cyan", fill),
        "cyan_dim": emission_material("cyan_dim", "cyan", fill * 0.45),
        "magenta_fill": emission_material("magenta_fill", "magenta", fill),
        "violet_fill": emission_material("violet_fill", "violet", fill),
        "orange_fill": emission_material("orange_fill", "orange", fill),
        "orange_dim": emission_material("orange_dim", "orange", fill * 0.45),
        "white_fill": emission_material("white_fill", "white", fill * 0.55),
    }


def scaled(points, xoff=0.0, scale=1.0, zoff=0.0):
    return [(x * scale + xoff, z * scale + zoff) for x, z in points]


def plate(name, outline, material, y=0.0, xoff=0.0, scale=1.0, zoff=0.0):
    pts = scaled(outline, xoff, scale, zoff)
    mesh = bpy.data.meshes.new(name + "_mesh")
    mesh.from_pydata([(x, y, z) for x, z in pts], [], [tuple(range(len(pts)))])
    mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def wire(name, polylines, material, radius=None, y=-0.12):
    curve = bpy.data.curves.new(name + "_curve", "CURVE")
    curve.dimensions = "3D"
    curve.resolution_u = 1
    curve.bevel_depth = radius if radius is not None else STYLE["materials"]["wire_radius"]
    curve.bevel_resolution = STYLE["materials"]["bevel_resolution"]
    if hasattr(curve, "use_fill_caps"):
        curve.use_fill_caps = True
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


def closed(poly):
    return list(poly) + [poly[0]]


def circle(cx, cz, radius, count=48, xradius=None, start=0.0, end=math.tau):
    xr = xradius if xradius is not None else radius
    return [(cx + math.cos(start + (end - start) * i / (count - 1)) * xr,
             cz + math.sin(start + (end - start) * i / (count - 1)) * radius)
            for i in range(count)]


def hexagon(cx, cz, rx, rz):
    return [(cx + rx, cz), (cx + rx * 0.50, cz + rz), (cx - rx * 0.50, cz + rz),
            (cx - rx, cz), (cx - rx * 0.50, cz - rz), (cx + rx * 0.50, cz - rz)]


def capsule_outline(cx, cz, half_len, radius, segments=12):
    pts = []
    for i in range(segments + 1):
        a = -math.pi * 0.5 + math.pi * i / segments
        pts.append((cx + half_len + math.cos(a) * radius, cz + math.sin(a) * radius))
    for i in range(segments + 1):
        a = math.pi * 0.5 + math.pi * i / segments
        pts.append((cx - half_len + math.cos(a) * radius, cz + math.sin(a) * radius))
    return pts


def side_camera(width, height, zcenter=0.0, margin=None):
    scene = bpy.context.scene
    data = bpy.data.cameras.new("side_camera")
    data.type = "ORTHO"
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
    width, height = spec(name)["size"]
    scene.render.engine = STYLE["render"]["engine"]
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


def render_asset(name, tile=False):
    configure_render(name)
    print("[level1_pickups] rendering " + name, flush=True)
    bpy.ops.render.render(write_still=True)
    if tile:
        force_tile_edges(scene_path(name))


def strip_frame_centers(name):
    frames = spec(name).get("frames", 1)
    cell_width = STYLE["camera"]["frames"][name][0] / frames
    return [(i - (frames - 1) * 0.5) * cell_width for i in range(frames)]


def render_strip(name):
    side_camera(*STYLE["camera"]["frames"][name], margin=1.0)
    render_asset(name)


def force_tile_edges(path):
    img = bpy.data.images.load(path, check_existing=False)
    arr = np.empty(len(img.pixels), dtype=np.float32)
    img.pixels.foreach_get(arr)
    arr = arr.reshape((img.size[1], img.size[0], 4))
    arr[:, -1, :] = arr[:, 0, :]
    img.pixels.foreach_set(arr.reshape(-1))
    img.save()
    bpy.data.images.remove(img)


def add_badge(mats, accent):
    p = STYLE["pickups"]
    outer = hexagon(0.0, 0.0, p["badge_rx"], p["badge_rz"])
    plate("badge_back", outer, mats["hull"], 0.09)
    wire("badge_outer", [closed(outer)], mats[accent], p["badge_outer_radius"], -0.02)
    inner = scaled(outer, scale=p["badge_inner_scale"])
    wire("badge_inner", [closed(inner)], mats["violet"], p["badge_inner_radius"], -0.04)
    ticks = [[(-p["badge_rx"] * 0.62, p["badge_rz"] * 0.62), (-p["badge_rx"] * 0.34, p["badge_rz"] * 0.62)],
             [(p["badge_rx"] * 0.34, -p["badge_rz"] * 0.62), (p["badge_rx"] * 0.62, -p["badge_rz"] * 0.62)]]
    wire("badge_ticks", ticks, mats["orange"], p["badge_inner_radius"], -0.05)


def start_icon(accent):
    reset_scene()
    mats = pickup_materials()
    add_badge(mats, accent)
    return mats


def finish_icon(name):
    side_camera(*STYLE["camera"]["frames"]["icon"], margin=1.0)
    render_asset(name)


def build_icon_speed():
    mats = start_icon("cyan")
    r = STYLE["pickups"]["symbol_wire_radius"]
    wire("speed_chevrons", [[(-1.02, -0.78), (-0.42, 0.0), (-1.02, 0.78)],
                            [(-0.24, -0.88), (0.48, 0.0), (-0.24, 0.88)]],
         mats["cyan"], r, -0.11)
    wire("speed_chevron_hot", [[(0.20, -0.68), (0.78, 0.0), (0.20, 0.68)]],
         mats["orange"], r * 0.82, -0.12)
    plate("speed_arrowhead", [(0.98, 0.0), (0.30, 0.48), (0.30, -0.48)], mats["orange_fill"], -0.13)
    wire("speed_lines", [[(-1.55, 0.58), (-1.02, 0.58)], [(-1.68, 0.0), (-1.06, 0.0)],
                         [(-1.55, -0.58), (-1.02, -0.58)]],
         mats["magenta"], STYLE["pickups"]["symbol_detail_radius"], -0.13)
    finish_icon("icon_speed")


def build_icon_missile():
    mats = start_icon("orange")
    body = [(1.42, 0.0), (0.92, 0.34), (-0.62, 0.34), (-1.06, 0.16),
            (-1.06, -0.16), (-0.62, -0.34), (0.92, -0.34)]
    plate("missile_body", body, mats["orange_dim"], -0.08)
    plate("missile_core", [(0.52, 0.0), (0.10, 0.045), (-0.72, 0.04), (-0.72, -0.04), (0.10, -0.045)], mats["white_fill"], -0.11)
    fins = [[(-0.48, 0.28), (-1.38, 1.00), (-1.00, 0.14)],
            [(-0.48, -0.28), (-1.38, -1.00), (-1.00, -0.14)]]
    for i, fin in enumerate(fins):
        plate("missile_fin_" + str(i), fin, mats["magenta_fill"], -0.09)
    wire("missile_rim", [closed(body)], mats["cyan"], STYLE["pickups"]["symbol_detail_radius"], -0.13)
    wire("missile_exhaust", [[(-1.10, 0.12), (-1.52, 0.24)], [(-1.10, -0.12), (-1.52, -0.24)]],
         mats["violet"], STYLE["pickups"]["symbol_detail_radius"], -0.12)
    finish_icon("icon_missile")


def build_icon_double():
    mats = start_icon("violet")
    r = STYLE["pickups"]["symbol_wire_radius"]
    wire("double_fork", [[(-1.35, 0.0), (-0.20, 0.0), (1.12, 0.76)],
                         [(-0.20, 0.0), (1.12, -0.76)]], mats["cyan"], r, -0.10)
    plate("double_origin", [(0.14, 0.0), (-0.20, 0.34), (-0.54, 0.0), (-0.20, -0.34)],
          mats["orange_fill"], -0.12)
    for i, (x, z, flip) in enumerate(((1.12, 0.76, 1), (1.12, -0.76, -1))):
        head = [(x + 0.48, z), (x - 0.20, z + flip * 0.34), (x - 0.04, z)]
        plate("double_head_" + str(i), head, mats["orange_fill"], -0.12)
    wire("double_spine", [[(-1.48, 0.0), (-0.88, 0.0)]], mats["white"], r * 0.80, -0.12)
    finish_icon("icon_double")


def build_icon_laser():
    mats = start_icon("cyan")
    outer = [(-1.45, 0.26), (1.30, 0.26), (1.58, 0.0), (1.30, -0.26), (-1.45, -0.26), (-1.66, 0.0)]
    inner = [(-1.34, 0.10), (1.28, 0.10), (1.43, 0.0), (1.28, -0.10), (-1.34, -0.10), (-1.48, 0.0)]
    plate("laser_halo", outer, mats["cyan_fill"], -0.08)
    plate("laser_core", inner, mats["white_fill"], -0.12)
    wire("laser_brackets", [[(-1.18, 0.72), (-1.18, -0.72)], [(1.02, 0.72), (1.02, -0.72)]],
         mats["magenta"], STYLE["pickups"]["symbol_detail_radius"], -0.10)
    wire("laser_glints", [[(-0.62, 0.44), (-0.20, 0.44)], [(0.20, -0.44), (0.62, -0.44)]],
         mats["orange"], STYLE["pickups"]["symbol_detail_radius"], -0.11)
    finish_icon("icon_laser")


def build_icon_option():
    mats = start_icon("magenta")
    orb = circle(0.0, 0.0, 0.72, 36)
    plate("option_orb", orb, mats["magenta_fill"], -0.08)
    plate("option_core", circle(0.10, 0.08, 0.22, 24, xradius=0.28), mats["white_fill"], -0.11)
    wire("option_rim", [circle(0.0, 0.0, 0.84, 44)], mats["cyan"], STYLE["pickups"]["symbol_wire_radius"], -0.12)
    wire("option_orbit", [circle(0.0, 0.0, 1.20, 56, xradius=1.46)], mats["violet"],
         STYLE["pickups"]["symbol_detail_radius"], -0.10)
    plate("option_satellite", circle(1.18, 0.38, 0.18, 18), mats["orange_fill"], -0.13)
    finish_icon("icon_option")


def build_icon_shield():
    mats = start_icon("cyan")
    crest = [(-0.92, 0.92), (0.92, 0.92), (1.08, 0.22), (0.58, -0.66),
             (0.0, -1.16), (-0.58, -0.66), (-1.08, 0.22)]
    plate("shield_fill", crest, mats["violet_fill"], -0.06)
    wire("shield_rim", [closed(crest)], mats["cyan"], STYLE["pickups"]["symbol_wire_radius"], -0.12)
    inner = scaled(crest, scale=0.66, zoff=-0.08)
    wire("shield_inner", [closed(inner)], mats["magenta"], STYLE["pickups"]["symbol_detail_radius"], -0.13)
    wire("shield_spine", [[(0.0, 0.70), (0.0, -0.78)]], mats["orange"], STYLE["pickups"]["symbol_detail_radius"], -0.14)
    finish_icon("icon_shield")


def build_icon_bomb():
    mats = start_icon("orange")
    body = circle(-0.12, -0.18, 0.82, 40)
    plate("bomb_body", body, mats["violet_fill"], -0.04)
    wire("bomb_rim", [body], mats["magenta"], STYLE["pickups"]["symbol_wire_radius"], -0.12)
    plate("bomb_cap", [(-0.32, 0.56), (0.14, 0.56), (0.22, 0.84), (-0.40, 0.84)], mats["violet"], -0.10)
    wire("bomb_fuse", [[(0.08, 0.80), (0.45, 1.02), (0.78, 1.00)]], mats["cyan"],
         STYLE["pickups"]["symbol_detail_radius"], -0.12)
    spark = [[(0.78, 1.00), (1.10, 1.20)], [(0.78, 1.00), (1.13, 0.91)],
             [(0.78, 1.00), (0.88, 1.34)], [(0.78, 1.00), (0.49, 1.22)]]
    wire("bomb_spark", spark, mats["orange"], STYLE["pickups"]["symbol_detail_radius"], -0.14)
    wire("bomb_highlight", [circle(-0.36, 0.06, 0.30, 18, start=math.pi * 0.35, end=math.pi * 0.90)],
         mats["white"], STYLE["pickups"]["symbol_detail_radius"], -0.14)
    finish_icon("icon_bomb")


def add_capsule(cx, mats, flash):
    p = STYLE["pickups"]
    shell = capsule_outline(cx, 0.0, p["capsule_half_length"], p["capsule_radius"])
    plate("capsule_shell", shell, mats["hull"], 0.04)
    inset = capsule_outline(cx, 0.0, p["capsule_half_length"] * 0.72, p["capsule_radius"] * 0.66, 10)
    plate("capsule_inset", inset, mats["orange_fill" if flash else "magenta_fill"], -0.05)
    core = capsule_outline(cx, 0.0, p["capsule_half_length"] * 0.24, p["capsule_radius"] * 0.25, 10)
    plate("capsule_core", core, mats["white_fill" if flash else "cyan_fill"], -0.09)
    rim_mat = mats["white"] if flash else mats["cyan"]
    rim_radius = p["capsule_flash_radius"] if flash else p["capsule_wire_radius"]
    wire("capsule_rim", [closed(shell)], rim_mat, rim_radius, -0.12)
    seams = []
    for sx in (cx - p["capsule_half_length"], cx + p["capsule_half_length"]):
        seams.append([(sx, -p["capsule_radius"] * 0.68), (sx, p["capsule_radius"] * 0.68)])
    wire("capsule_seams", seams, mats["violet"], p["capsule_wire_radius"] * 0.62, -0.11)
    if flash:
        bursts = [[(cx - 1.30, 0.46), (cx - 1.02, 0.30)], [(cx + 1.02, 0.30), (cx + 1.30, 0.46)],
                  [(cx - 1.30, -0.46), (cx - 1.02, -0.30)], [(cx + 1.02, -0.30), (cx + 1.30, -0.46)]]
        wire("capsule_flash", bursts, mats["orange"], p["capsule_wire_radius"] * 0.72, -0.13)


def build_powerup_capsule():
    reset_scene()
    mats = pickup_materials()
    for center, flash in zip(strip_frame_centers("powerup_capsule"), (False, True)):
        add_capsule(center, mats, flash)
    render_strip("powerup_capsule")


def build_pickup_score_gem():
    reset_scene()
    mats = pickup_materials()
    gem = [(0.0, 0.94), (0.72, 0.28), (0.42, -0.78), (0.0, -0.98), (-0.42, -0.78), (-0.72, 0.28)]
    plate("gem_body", gem, mats["cyan_fill"], -0.05)
    plate("gem_facet", [(0.0, 0.94), (0.72, 0.28), (0.0, 0.06)], mats["magenta_fill"], -0.08)
    plate("gem_core", [(0.0, 0.42), (0.20, 0.10), (0.0, -0.38), (-0.20, 0.10)], mats["white_fill"], -0.10)
    r = STYLE["pickups"]["small_wire_radius"]
    wire("gem_rim", [closed(gem)], mats["violet"], r, -0.12)
    wire("gem_facets", [[(0.0, 0.94), (0.0, -0.98)], [(-0.72, 0.28), (0.72, 0.28)]],
         mats["orange"], STYLE["pickups"]["small_detail_radius"], -0.13)
    side_camera(*STYLE["camera"]["frames"]["pickup_score_gem"], margin=1.0)
    render_asset("pickup_score_gem")


def build_pickup_extra_life():
    reset_scene()
    mats = pickup_materials()
    ship = [(1.32, 0.0), (0.84, 0.23), (0.18, 0.21), (-0.42, 0.54),
            (-0.80, 0.19), (-1.10, 0.12), (-0.98, 0.0), (-1.10, -0.12),
            (-0.80, -0.19), (-0.42, -0.54), (0.18, -0.21), (0.84, -0.23)]
    halo = hexagon(0.0, 0.0, 1.38, 1.20)
    plate("life_halo_fill", halo, mats["hull"], 0.08)
    wire("life_halo", [closed(halo)], mats["cyan"], STYLE["pickups"]["small_wire_radius"], -0.02)
    plate("life_ship", ship, mats["cyan_dim"], -0.07)
    plate("life_cockpit", [(0.48, 0.02), (0.10, 0.18), (-0.20, 0.10), (-0.08, -0.02)], mats["magenta_fill"], -0.10)
    wire("life_ship_rim", [closed(ship)], mats["magenta"], STYLE["pickups"]["small_detail_radius"], -0.12)
    wire("life_wing_lines", [[(0.54, 0.20), (-0.40, 0.48)], [(0.54, -0.20), (-0.40, -0.48)]],
         mats["orange"], STYLE["pickups"]["small_detail_radius"], -0.13)
    side_camera(*STYLE["camera"]["frames"]["pickup_extra_life"], margin=1.0)
    render_asset("pickup_extra_life")


def build_pickup_chip():
    reset_scene()
    mats = pickup_materials()
    coin = circle(0.0, 0.0, 0.88, 8)
    plate("chip_coin", coin, mats["orange_dim"], -0.05)
    plate("chip_center", circle(0.0, 0.0, 0.46, 8), mats["hull"], -0.08)
    wire("chip_rim", [closed(coin)], mats["orange"], STYLE["pickups"]["small_wire_radius"], -0.11)
    wire("chip_inner_rim", [circle(0.0, 0.0, 0.62, 24)], mats["cyan"], STYLE["pickups"]["small_detail_radius"], -0.12)
    traces = [[(0.0, 0.44), (0.0, 0.76)], [(0.0, -0.44), (0.0, -0.76)],
              [(0.44, 0.0), (0.76, 0.0)], [(-0.44, 0.0), (-0.76, 0.0)],
              [(-0.24, 0.24), (0.24, 0.24), (0.24, -0.24), (-0.24, -0.24), (-0.24, 0.24)]]
    wire("chip_traces", traces, mats["cyan"], STYLE["pickups"]["small_detail_radius"], -0.13)
    plate("chip_core", circle(0.0, 0.0, 0.18, 16), mats["magenta_fill"], -0.14)
    side_camera(*STYLE["camera"]["frames"]["pickup_chip"], margin=1.0)
    render_asset("pickup_chip")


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
    min_width, min_height = spec("contact_sheet")["size"]
    width = int(min_width * STYLE["contact_sheet_scale"])
    height = int(min_height * STYLE["contact_sheet_scale"])
    canvas = np.zeros((height, width, 4), dtype=np.float32)
    top = np.array(color("hull")[:3], dtype=np.float32)
    bottom = np.array((0.012, 0.001, 0.038), dtype=np.float32)
    t = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    canvas[..., :3] = bottom * (1.0 - t) + top * t
    canvas[..., 3] = 1.0
    cyan = np.array(color("cyan"), dtype=np.float32)
    magenta = np.array(color("magenta"), dtype=np.float32)
    for y in range(0, height, 48):
        canvas[y:y + 1, :, :3] += cyan[:3] * 0.035
    for x in range(0, width, 64):
        canvas[:, x:x + 1, :3] += magenta[:3] * 0.025
    names = [name for name in level1_assets.assets(AREA) if name != "contact_sheet"]
    cols = 4
    rows = int(math.ceil(len(names) / cols))
    margin_x, margin_y = 42, 34
    cell_w = (width - margin_x * 2) / cols
    cell_h = (height - margin_y * 2) / rows
    for i, name in enumerate(names):
        col, row = i % cols, i // cols
        x0 = margin_x + col * cell_w
        ytop = height - margin_y - row * cell_h
        panel_x0, panel_x1 = x0 + 8, x0 + cell_w - 8
        panel_y1, panel_y0 = ytop - 8, ytop - cell_h + 8
        draw_rect(canvas, panel_x0, panel_y0, panel_x1, panel_y1, (0.0, 0.0, 0.0, 0.24))
        frame_color = cyan if i % 2 == 0 else magenta
        canvas[int(panel_y1) - 2:int(panel_y1), int(panel_x0):int(panel_x1), :3] = frame_color[:3] * 0.55
        img = image_array(scene_path(name))
        scale = min((cell_w - 48) / img.shape[1], (cell_h - 52) / img.shape[0], 4.0)
        tw = max(1, int(round(img.shape[1] * scale)))
        th = max(1, int(round(img.shape[0] * scale)))
        thumb = resize_nearest(img, tw, th)
        xpos = x0 + (cell_w - tw) * 0.5
        ypos = ytop - cell_h + (cell_h - th) * 0.5
        composite(canvas, thumb, xpos, ypos)
    canvas[:4, :, :3] = magenta[:3] * 0.65
    canvas[-4:, :, :3] = cyan[:3] * 0.65
    write_image(scene_path("contact_sheet"), canvas)
    print("[level1_pickups] wrote contact_sheet", flush=True)


BUILDERS = {
    "powerup_capsule": build_powerup_capsule,
    "icon_speed": build_icon_speed,
    "icon_missile": build_icon_missile,
    "icon_double": build_icon_double,
    "icon_laser": build_icon_laser,
    "icon_option": build_icon_option,
    "icon_shield": build_icon_shield,
    "icon_bomb": build_icon_bomb,
    "pickup_score_gem": build_pickup_score_gem,
    "pickup_extra_life": build_pickup_extra_life,
    "pickup_chip": build_pickup_chip,
}


def main():
    started = time.time()
    os.makedirs(OUT_DIR, exist_ok=True)
    expected = [name for name in level1_assets.assets(AREA) if name != "contact_sheet"]
    missing = [name for name in expected if name not in BUILDERS]
    if missing:
        raise RuntimeError("missing builders: " + ", ".join(missing))
    for name in expected:
        BUILDERS[name]()
    build_contact_sheet()
    print("[level1_pickups] complete in %.1fs" % (time.time() - started), flush=True)


if __name__ == "__main__":
    main()
