"""Procedural rear-camera Neon Reef tunnel art in the level 1 synthwave style.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/rearview/neon_reef/build.py

The script is deterministic, uses no external assets and writes to REARVIEW_OUT
when that environment variable is set.
"""
import copy
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
SHARED_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "..", "level1", "_shared"))
if SHARED_DIR not in sys.path:
    sys.path.insert(0, SHARED_DIR)
import neon_style  # noqa: E402

OUT_DIR = os.environ.get("REARVIEW_OUT") or SCRIPT_DIR

STYLE = copy.deepcopy(neon_style.STYLE)
STYLE["palette"].update({
    "panel": (0.012, 0.006, 0.040, 1.0),
    "deep_panel": (0.005, 0.002, 0.018, 1.0),
    "dim_cyan": (0.00, 0.22, 0.30, 1.0),
    "dim_magenta": (0.28, 0.004, 0.17, 1.0),
    "dim_violet": (0.12, 0.015, 0.30, 1.0),
})
STYLE["rearview"] = {
    "ring_camera_width": 8.35,
    "ring_radius": 3.48,
    "ring_inner_radius": 3.04,
    "ring_center_clear_fraction": 0.54,
    "sprite_camera_width": 5.30,
    "sign_camera_width": 5.70,
    "vista_depth": 54.0,
    "vista_ring_step": 4.0,
    "vista_ring_count": 14,
    "vista_camera_y": -9.5,
    "vista_camera_lens": 52.0,
    "tunnel_segment_length": 4.0,
    "tunnel_segment_radius": 3.35,
    "samples": 4,
    "ring_glow_threshold": 1.0,
    "ring_glow_size": 6,
    "sprite_glow_threshold": 1.0,
    "sprite_glow_size": 5,
    "sheet_size": (1600, 900),
}

PNG_SPECS = {
    "tunnel_ring_a": (1024, 1024),
    "tunnel_ring_b": (1024, 1024),
    "tunnel_far": (1920, 1080),
    "obstacle_pylon": (512, 512),
    "obstacle_gate": (512, 512),
    "route_sign_left": (512, 256),
    "route_sign_right": (512, 256),
}


def rgba(name):
    return STYLE["palette"][name]


def output_path(filename):
    return os.path.join(OUT_DIR, filename)


def reset_scene():
    scene = bpy.context.scene
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for datablocks in (bpy.data.meshes, bpy.data.curves, bpy.data.cameras, bpy.data.materials):
        for block in list(datablocks):
            datablocks.remove(block)
    scene.camera = None
    if scene.world is None:
        scene.world = bpy.data.worlds.new("rearview_world")
    scene.world.color = rgba("void")[:3]
    return scene


def emission_material(name, color_name, strength=None):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    emit = nodes.new("ShaderNodeEmission")
    emit.inputs["Color"].default_value = rgba(color_name)
    emit.inputs["Strength"].default_value = strength or STYLE["materials"]["wire_strength"]
    mat.node_tree.links.new(emit.outputs["Emission"], out.inputs["Surface"])
    return mat


def alpha_emission_material(name, color_name, alpha, strength=1.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    transparent = nodes.new("ShaderNodeBsdfTransparent")
    emit = nodes.new("ShaderNodeEmission")
    emit.inputs["Color"].default_value = rgba(color_name)
    emit.inputs["Strength"].default_value = strength
    mix = nodes.new("ShaderNodeMixShader")
    mix.inputs[0].default_value = alpha
    mat.node_tree.links.new(transparent.outputs[0], mix.inputs[1])
    mat.node_tree.links.new(emit.outputs["Emission"], mix.inputs[2])
    mat.node_tree.links.new(mix.outputs[0], out.inputs["Surface"])
    mat.surface_render_method = "BLENDED"
    return mat


def make_materials():
    strengths = STYLE["materials"]["background_strengths"]
    return {
        "cyan": emission_material("cyan_wire", "cyan", strengths["cyan"] * 1.20),
        "magenta": emission_material("magenta_wire", "magenta", strengths["magenta"] * 1.18),
        "violet": emission_material("violet_wire", "violet", strengths["violet"] * 1.12),
        "orange": emission_material("orange_wire", "orange", strengths["orange"] * 1.10),
        "white": emission_material("white_wire", "white", strengths["white"] * 1.40),
        "dim_cyan": emission_material("dim_cyan_wire", "dim_cyan", 1.35),
        "dim_magenta": emission_material("dim_magenta_wire", "dim_magenta", 1.45),
        "panel": alpha_emission_material("panel_fill", "panel", 0.68, 0.72),
        "deep_panel": alpha_emission_material("deep_panel_fill", "deep_panel", 0.74, 0.55),
        "haze_cyan": alpha_emission_material("haze_cyan_fill", "dim_cyan", 0.20, 0.55),
        "haze_magenta": alpha_emission_material("haze_magenta_fill", "dim_magenta", 0.18, 0.58),
    }


def closed(poly):
    return list(poly) + [poly[0]]


def circle_points(cx, cz, radius, count=64, xradius=None, start=0.0, end=math.tau):
    xr = radius if xradius is None else xradius
    return [
        (cx + math.cos(start + (end - start) * i / max(1, count - 1)) * xr,
         cz + math.sin(start + (end - start) * i / max(1, count - 1)) * radius)
        for i in range(count)
    ]


def octagon_points(cx, cz, radius, phase=math.pi / 8.0):
    return [
        (cx + math.cos(phase + math.tau * i / 8.0) * radius,
         cz + math.sin(phase + math.tau * i / 8.0) * radius)
        for i in range(8)
    ]


def wire(name, polylines, material, radius, default_y=0.0):
    curve = bpy.data.curves.new(name + "_curve", "CURVE")
    curve.dimensions = "3D"
    curve.resolution_u = 1
    curve.bevel_depth = radius
    curve.bevel_resolution = STYLE["materials"]["bevel_resolution"]
    for poly in polylines:
        if len(poly) < 2:
            continue
        spline = curve.splines.new("POLY")
        spline.points.add(len(poly) - 1)
        for point, co in zip(spline.points, poly):
            if len(co) == 2:
                x, z = co
                y = default_y
            else:
                x, y, z = co
            point.co = (x, y, z, 1.0)
    curve.materials.append(material)
    obj = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(obj)
    return obj


def plate(name, outline, material, y=0.0):
    mesh = bpy.data.meshes.new(name + "_mesh")
    mesh.from_pydata([(x, y, z) for x, z in outline], [], [tuple(range(len(outline)))])
    mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def annulus_mesh(name, outer_radius, inner_radius, segments, material, y=0.0, phase=0.0):
    verts = []
    for radius in (outer_radius, inner_radius):
        for i in range(segments):
            angle = phase + math.tau * i / segments
            verts.append((math.cos(angle) * radius, y, math.sin(angle) * radius))
    faces = []
    for i in range(segments):
        j = (i + 1) % segments
        faces.append((i, j, segments + j, segments + i))
    mesh = bpy.data.meshes.new(name + "_mesh")
    mesh.from_pydata(verts, [], faces)
    mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def aim_camera(cam, target):
    direction = Vector(target) - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()


def ortho_camera(width, y=-18.0):
    scene = bpy.context.scene
    data = bpy.data.cameras.new("rearview_ortho")
    data.type = "ORTHO"
    data.ortho_scale = width
    data.clip_start = 0.01
    data.clip_end = 120.0
    cam = bpy.data.objects.new("rearview_ortho", data)
    bpy.context.collection.objects.link(cam)
    cam.location = (0.0, y, 0.0)
    aim_camera(cam, (0.0, 0.0, 0.0))
    scene.camera = cam
    return cam


def perspective_camera(y, lens):
    scene = bpy.context.scene
    data = bpy.data.cameras.new("rearview_depth_camera")
    data.type = "PERSP"
    data.lens = lens
    data.clip_start = 0.05
    data.clip_end = 160.0
    cam = bpy.data.objects.new("rearview_depth_camera", data)
    bpy.context.collection.objects.link(cam)
    cam.location = (0.0, y, 0.0)
    aim_camera(cam, (0.0, 28.0, 0.0))
    scene.camera = cam
    return cam


def configure_render(filename, width, height, transparent=True, glow_threshold=1.0, glow_size=6):
    scene = bpy.context.scene
    scene.render.engine = STYLE["render"]["engine"]
    scene.eevee.taa_render_samples = STYLE["rearview"]["samples"]
    scene.render.resolution_x = width
    scene.render.resolution_y = height
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    scene.render.film_transparent = transparent
    scene.render.filepath = output_path(filename)
    try:
        scene.view_settings.view_transform = STYLE["shading"]["view_transform"]
        scene.view_settings.look = STYLE["shading"]["look"]
        scene.view_settings.exposure = STYLE["shading"]["exposure"]
    except (TypeError, ValueError):
        pass
    scene.use_nodes = True
    nodes = scene.node_tree.nodes
    nodes.clear()
    layers = nodes.new("CompositorNodeRLayers")
    glare = nodes.new("CompositorNodeGlare")
    glare.glare_type = "FOG_GLOW"
    glare.quality = "LOW"
    glare.inputs["Threshold"].default_value = glow_threshold
    glare.size = glow_size
    comp = nodes.new("CompositorNodeComposite")
    scene.node_tree.links.new(layers.outputs["Image"], glare.inputs["Image"])
    scene.node_tree.links.new(glare.outputs["Image"], comp.inputs["Image"])


def render_png(filename, width, height, transparent=True, glow_threshold=1.0, glow_size=6):
    configure_render(filename, width, height, transparent, glow_threshold, glow_size)
    print("[rearview_neon_reef] rendering " + filename, flush=True)
    bpy.ops.render.render(write_still=True)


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


def clear_ring_centre(filename, fraction):
    path = output_path(filename)
    arr = image_array(path)
    height, width = arr.shape[:2]
    yy, xx = np.mgrid[0:height, 0:width]
    nx = (xx + 0.5 - width * 0.5) / (width * 0.5)
    nz = (yy + 0.5 - height * 0.5) / (height * 0.5)
    mask = (nx * nx + nz * nz) < fraction * fraction
    arr[mask, :] = 0.0
    write_image(path, arr)


def add_ring_a(mats, y=0.0, scale=1.0):
    r = STYLE["rearview"]["ring_radius"] * scale
    ri = STYLE["rearview"]["ring_inner_radius"] * scale
    annulus_mesh("ring_a_haze", r, ri, 96, mats["haze_cyan"], y + 0.03)
    wire("ring_a_outer", [closed(circle_points(0.0, 0.0, r, 97))], mats["cyan"], 0.060 * scale, y)
    wire("ring_a_inner", [closed(circle_points(0.0, 0.0, ri, 97))], mats["violet"], 0.034 * scale, y - 0.01)
    arcs = []
    spokes_cyan = []
    spokes_orange = []
    for i in range(16):
        start = math.tau * i / 16.0 + 0.025
        end = start + math.tau / 30.0
        arcs.append(circle_points(0.0, 0.0, (r + ri) * 0.5, 9, start=start, end=end))
    for i in range(8):
        a = math.tau * i / 8.0
        ca, sa = math.cos(a), math.sin(a)
        target = spokes_cyan if i % 2 == 0 else spokes_orange
        target.append([(ca * (ri - 0.10 * scale), sa * (ri - 0.10 * scale)),
                       (ca * (r + 0.19 * scale), sa * (r + 0.19 * scale))])
    wire("ring_a_arcs", arcs, mats["magenta"], 0.050 * scale, y - 0.02)
    wire("ring_a_spokes_cyan", spokes_cyan, mats["cyan"], 0.034 * scale, y - 0.03)
    wire("ring_a_spokes_orange", spokes_orange, mats["orange"], 0.030 * scale, y - 0.03)
    inner_ticks = []
    for i in range(24):
        a = math.tau * i / 24.0
        ca, sa = math.cos(a), math.sin(a)
        inner_ticks.append([(ca * (ri - 0.04 * scale), sa * (ri - 0.04 * scale)),
                            (ca * (ri - 0.28 * scale), sa * (ri - 0.28 * scale))])
    wire("ring_a_inner_ticks", inner_ticks, mats["dim_cyan"], 0.018 * scale, y - 0.04)


def add_ring_b(mats, y=0.0, scale=1.0):
    r = STYLE["rearview"]["ring_radius"] * scale
    ri = (STYLE["rearview"]["ring_inner_radius"] - 0.04) * scale
    phase = math.pi / 8.0
    outer = octagon_points(0.0, 0.0, r, phase)
    inner = octagon_points(0.0, 0.0, ri, phase)
    annulus_mesh("ring_b_haze", r, ri, 8, mats["haze_magenta"], y + 0.03, phase)
    wire("ring_b_outer", [closed(outer)], mats["magenta"], 0.067 * scale, y)
    wire("ring_b_inner", [closed(inner)], mats["cyan"], 0.037 * scale, y - 0.01)
    braces = []
    nodes = []
    for i in range(8):
        a = phase + math.tau * i / 8.0
        ca, sa = math.cos(a), math.sin(a)
        braces.append([(ca * ri, sa * ri), (ca * (ri - 0.34 * scale), sa * (ri - 0.34 * scale))])
        nodes.append(circle_points(ca * r, sa * r, 0.11 * scale, 12, xradius=0.11 * scale))
    wire("ring_b_braces", braces, mats["orange"], 0.034 * scale, y - 0.02)
    wire("ring_b_nodes", [closed(n) for n in nodes], mats["white"], 0.025 * scale, y - 0.025)
    side_ticks = []
    for i in range(8):
        p0 = outer[i]
        p1 = outer[(i + 1) % 8]
        for t in (0.34, 0.66):
            x = p0[0] * (1.0 - t) + p1[0] * t
            z = p0[1] * (1.0 - t) + p1[1] * t
            side_ticks.append([(x * 0.985, z * 0.985), (x * 0.91, z * 0.91)])
    wire("ring_b_side_ticks", side_ticks, mats["dim_magenta"], 0.024 * scale, y - 0.035)


def build_tunnel_ring_a():
    reset_scene()
    mats = make_materials()
    add_ring_a(mats)
    ortho_camera(STYLE["rearview"]["ring_camera_width"])
    render_png("tunnel_ring_a.png", 1024, 1024, True,
               STYLE["rearview"]["ring_glow_threshold"], STYLE["rearview"]["ring_glow_size"])
    clear_ring_centre("tunnel_ring_a.png", STYLE["rearview"]["ring_center_clear_fraction"])


def build_tunnel_ring_b():
    reset_scene()
    mats = make_materials()
    add_ring_b(mats)
    ortho_camera(STYLE["rearview"]["ring_camera_width"])
    render_png("tunnel_ring_b.png", 1024, 1024, True,
               STYLE["rearview"]["ring_glow_threshold"], STYLE["rearview"]["ring_glow_size"])
    clear_ring_centre("tunnel_ring_b.png", STYLE["rearview"]["ring_center_clear_fraction"])


def build_tunnel_far():
    reset_scene()
    mats = make_materials()
    cfg = STYLE["rearview"]
    radius = cfg["ring_radius"]
    depth = cfg["vista_depth"]
    step = cfg["vista_ring_step"]
    count = cfg["vista_ring_count"]
    scene = bpy.context.scene
    scene.world.color = (0.003, 0.001, 0.014)
    for i in range(count):
        y = i * step
        if i % 2 == 0:
            add_ring_a(mats, y, 1.0)
        else:
            add_ring_b(mats, y, 1.0)
    angles = [math.tau * i / 8.0 + math.pi / 8.0 for i in range(8)]
    rails_cyan = []
    rails_magenta = []
    rails_orange = []
    for i, angle in enumerate(angles):
        ca, sa = math.cos(angle), math.sin(angle)
        line = [(ca * radius, -0.2, sa * radius), (ca * radius, depth, sa * radius)]
        if i % 4 == 0:
            rails_orange.append(line)
        elif i % 2 == 0:
            rails_cyan.append(line)
        else:
            rails_magenta.append(line)
    wire("vista_long_rails_cyan", rails_cyan, mats["cyan"], 0.032)
    wire("vista_long_rails_magenta", rails_magenta, mats["magenta"], 0.032)
    wire("vista_long_rails_orange", rails_orange, mats["orange"], 0.027)
    diagonals = []
    for segment in range(count - 1):
        y0 = segment * step
        y1 = y0 + step
        for j in range(0, 8, 2):
            a0 = angles[j]
            a1 = angles[(j + 1) % 8]
            diagonals.append([
                (math.cos(a0) * radius, y0 + 0.12, math.sin(a0) * radius),
                (math.cos(a1) * radius, y1 - 0.12, math.sin(a1) * radius),
            ])
    wire("vista_cross_lacing", diagonals, mats["dim_cyan"], 0.014)
    plate("vanishing_core", circle_points(0.0, 0.0, 0.46, 48), mats["white"], depth + 1.6)
    wire("vanishing_rings", [
        closed(circle_points(0.0, 0.0, 0.72, 49)),
        closed(circle_points(0.0, 0.0, 1.08, 49)),
    ], mats["cyan"], 0.055, depth + 1.4)
    perspective_camera(cfg["vista_camera_y"], cfg["vista_camera_lens"])
    render_png("tunnel_far.png", 1920, 1080, False, 1.0, 7)


def build_obstacle_pylon():
    reset_scene()
    mats = make_materials()
    body = [(-1.12, -2.20), (1.12, -2.20), (0.78, 0.88), (0.40, 2.10),
            (-0.40, 2.10), (-0.78, 0.88)]
    plate("pylon_body", body, mats["deep_panel"], 0.04)
    wire("pylon_outline", [closed(body)], mats["cyan"], 0.070, -0.01)
    inner = [(-0.80, -1.92), (0.80, -1.92), (0.54, 0.78), (0.27, 1.78),
             (-0.27, 1.78), (-0.54, 0.78)]
    wire("pylon_inner_outline", [closed(inner)], mats["magenta"], 0.038, -0.03)
    chevrons = []
    for z in (-1.52, -0.92, -0.32):
        chevrons.append([(-0.58, z), (0.0, z + 0.30), (0.58, z)])
    wire("pylon_warning_chevrons", chevrons, mats["orange"], 0.045, -0.05)
    wire("pylon_core", [closed(circle_points(0.0, 0.82, 0.30, 32))], mats["white"], 0.045, -0.06)
    wire("pylon_core_ring", [closed(circle_points(0.0, 0.82, 0.48, 32))], mats["violet"], 0.035, -0.055)
    fins = [
        [(-1.12, -1.86), (-1.62, -1.20), (-0.92, -0.82)],
        [(1.12, -1.86), (1.62, -1.20), (0.92, -0.82)],
        [(-0.48, 1.86), (0.0, 2.36), (0.48, 1.86)],
    ]
    wire("pylon_fins", fins, mats["magenta"], 0.060, -0.02)
    ortho_camera(STYLE["rearview"]["sprite_camera_width"])
    render_png("obstacle_pylon.png", 512, 512, True,
               STYLE["rearview"]["sprite_glow_threshold"], STYLE["rearview"]["sprite_glow_size"])


def build_obstacle_gate():
    reset_scene()
    mats = make_materials()
    panels = [
        [(-1.92, 1.04), (-1.52, 2.05), (1.52, 2.05), (1.92, 1.04), (1.05, 1.04), (1.05, 1.55), (-1.05, 1.55), (-1.05, 1.04)],
        [(-1.92, -1.04), (-1.05, -1.04), (-1.05, -1.55), (1.05, -1.55), (1.05, -1.04), (1.92, -1.04), (1.52, -2.05), (-1.52, -2.05)],
        [(-2.10, -1.00), (-1.05, -1.00), (-1.05, 1.00), (-2.10, 1.00)],
        [(1.05, -1.00), (2.10, -1.00), (2.10, 1.00), (1.05, 1.00)],
    ]
    for i, panel in enumerate(panels):
        plate("gate_panel_%d" % i, panel, mats["panel"], 0.05)
        wire("gate_panel_wire_%d" % i, [closed(panel)], mats["magenta"] if i % 2 else mats["cyan"], 0.055, -0.01)
    outer_corners = [(-1.92, 1.04), (-1.52, 2.05), (1.52, 2.05), (1.92, 1.04),
                     (1.92, -1.04), (1.52, -2.05), (-1.52, -2.05), (-1.92, -1.04)]
    inner_opening = [(-1.05, 1.04), (1.05, 1.04), (1.05, -1.04), (-1.05, -1.04)]
    wire("gate_outer_rim", [closed(outer_corners)], mats["cyan"], 0.070, -0.04)
    wire("gate_inner_rim", [closed(inner_opening)], mats["orange"], 0.052, -0.06)
    depth_lines = []
    for ox, oz in outer_corners:
        sx = 1.0 if ox >= 0 else -1.0
        sz = 1.0 if oz >= 0 else -1.0
        depth_lines.append([(ox, oz), (sx * 1.05, sz * 1.04)])
    wire("gate_depth_corners", depth_lines, mats["violet"], 0.035, -0.05)
    glyphs = []
    for x in (-1.58, 1.58):
        glyphs.append(circle_points(x, 0.0, 0.20, 16))
        glyphs.append([(x - 0.18, -0.34), (x + 0.18, 0.0), (x - 0.18, 0.34)])
    wire("gate_warning_glyphs", [closed(g) if len(g) > 3 else g for g in glyphs], mats["white"], 0.025, -0.07)
    ortho_camera(STYLE["rearview"]["sprite_camera_width"])
    render_png("obstacle_gate.png", 512, 512, True,
               STYLE["rearview"]["sprite_glow_threshold"], STYLE["rearview"]["sprite_glow_size"])


def mirror_x(points):
    return [(-x, z) for x, z in points]


def build_route_sign(filename, direction):
    reset_scene()
    mats = make_materials()
    panel = [(-2.46, -0.82), (1.92, -0.82), (2.46, -0.38), (2.46, 0.38),
             (1.92, 0.82), (-2.46, 0.82), (-2.72, 0.56), (-2.72, -0.56)]
    if direction < 0:
        arrow = [(-1.92, 0.0), (-0.92, 0.58), (-0.92, 0.28), (0.82, 0.28),
                 (0.82, -0.28), (-0.92, -0.28), (-0.92, -0.58)]
    else:
        arrow = mirror_x([(-1.92, 0.0), (-0.92, 0.58), (-0.92, 0.28), (0.82, 0.28),
                          (0.82, -0.28), (-0.92, -0.28), (-0.92, -0.58)])
    plate("sign_panel", panel, mats["deep_panel"], 0.05)
    plate("sign_arrow_fill", arrow, mats["haze_cyan"], 0.01)
    wire("sign_panel_outline", [closed(panel)], mats["violet"], 0.046, -0.01)
    wire("sign_arrow_outline", [closed(arrow)], mats["cyan"], 0.060, -0.04)
    chevrons = []
    for offset in (-0.24, 0.16):
        if direction < 0:
            chevrons.append([(-1.22 + offset, -0.34), (-1.64 + offset, 0.0), (-1.22 + offset, 0.34)])
        else:
            chevrons.append([(1.22 - offset, -0.34), (1.64 - offset, 0.0), (1.22 - offset, 0.34)])
    wire("sign_direction_chevrons", chevrons, mats["magenta"], 0.044, -0.055)
    gx = 1.48 * (-direction)
    glyph_lines = [
        closed(circle_points(gx, 0.34, 0.16, 14)),
        [(gx - 0.20, -0.36), (gx, -0.10), (gx + 0.20, -0.36), (gx, -0.52), (gx - 0.20, -0.36)],
        [(gx - 0.28, 0.02), (gx + 0.28, 0.02)],
    ]
    wire("sign_abstract_glyphs", glyph_lines, mats["orange"], 0.025, -0.06)
    wire("sign_glyph_spark", [closed(circle_points(gx + 0.34 * direction, -0.42, 0.09, 12))], mats["white"], 0.020, -0.065)
    ortho_camera(STYLE["rearview"]["sign_camera_width"])
    render_png(filename, 512, 256, True,
               STYLE["rearview"]["sprite_glow_threshold"], STYLE["rearview"]["sprite_glow_size"])


def beam_xz(name, p0, p1, y, thickness, depth, material):
    x0, z0 = p0
    x1, z1 = p1
    dx, dz = x1 - x0, z1 - z0
    length = math.hypot(dx, dz)
    if length <= 0.0:
        return None
    px, pz = -dz / length * thickness * 0.5, dx / length * thickness * 0.5
    quad = [(x0 + px, z0 + pz), (x0 - px, z0 - pz), (x1 - px, z1 - pz), (x1 + px, z1 + pz)]
    y0, y1 = y - depth * 0.5, y + depth * 0.5
    verts = [(x, y0, z) for x, z in quad] + [(x, y1, z) for x, z in quad]
    faces = [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1),
             (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)]
    mesh = bpy.data.meshes.new(name + "_mesh")
    mesh.from_pydata(verts, [], faces)
    mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def box_mesh(name, center, size, material):
    cx, cy, cz = center
    sx, sy, sz = (v * 0.5 for v in size)
    verts = [
        (cx - sx, cy - sy, cz - sz), (cx + sx, cy - sy, cz - sz),
        (cx + sx, cy + sy, cz - sz), (cx - sx, cy + sy, cz - sz),
        (cx - sx, cy - sy, cz + sz), (cx + sx, cy - sy, cz + sz),
        (cx + sx, cy + sy, cz + sz), (cx - sx, cy + sy, cz + sz),
    ]
    faces = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4),
             (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    mesh = bpy.data.meshes.new(name + "_mesh")
    mesh.from_pydata(verts, [], faces)
    mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def export_material(name, color_name, strength):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    emit = nodes.new("ShaderNodeEmission")
    emit.inputs["Color"].default_value = rgba(color_name)
    emit.inputs["Strength"].default_value = strength
    mat.node_tree.links.new(emit.outputs["Emission"], out.inputs["Surface"])
    return mat


def build_tunnel_segment_glb():
    reset_scene()
    length = STYLE["rearview"]["tunnel_segment_length"]
    radius = STYLE["rearview"]["tunnel_segment_radius"]
    mats = {
        "cyan": export_material("segment_cyan_emissive", "cyan", 5.0),
        "magenta": export_material("segment_magenta_emissive", "magenta", 5.5),
        "violet": export_material("segment_violet_emissive", "violet", 4.2),
        "orange": export_material("segment_orange_emissive", "orange", 4.8),
    }
    phase = math.pi / 8.0
    ring = [(math.cos(phase + math.tau * i / 8.0) * radius,
             math.sin(phase + math.tau * i / 8.0) * radius) for i in range(8)]
    inner = [(x * 0.88, z * 0.88) for x, z in ring]
    for i in range(8):
        beam_xz("segment_outer_edge_%02d" % i, ring[i], ring[(i + 1) % 8], 0.0, 0.16, 0.20,
                mats["cyan"] if i % 2 == 0 else mats["magenta"])
        beam_xz("segment_inner_edge_%02d" % i, inner[i], inner[(i + 1) % 8], 0.0, 0.09, 0.12,
                mats["violet"])
    for i, (x, z) in enumerate(ring):
        box_mesh("segment_rail_%02d" % i, (x, length * 0.5, z), (0.13, length, 0.13),
                 mats["orange"] if i % 4 == 0 else (mats["cyan"] if i % 2 == 0 else mats["magenta"]))
        beam_xz("segment_mid_brace_%02d" % i, (x * 0.88, z * 0.88), (x, z), length * 0.5,
                0.08, 0.11, mats["violet"])
    path = output_path("tunnel_segment.glb")
    if os.path.exists(path):
        os.remove(path)
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        export_apply=True,
        export_animations=False,
        export_cameras=False,
        export_lights=False,
        export_yup=True,
    )
    print("[rearview_neon_reef] wrote tunnel_segment.glb", flush=True)
    data = bpy.data.cameras.new("segment_preview_camera")
    data.type = "PERSP"
    data.lens = 52.0
    data.clip_start = 0.05
    data.clip_end = 100.0
    cam = bpy.data.objects.new("segment_preview_camera", data)
    bpy.context.collection.objects.link(cam)
    cam.location = (6.8, -7.2, 4.7)
    aim_camera(cam, (0.0, length * 0.48, 0.0))
    bpy.context.scene.camera = cam
    render_png("segment_preview_tmp.png", 512, 512, True, 1.0, 5)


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


def draw_rect(dst, x0, y0, x1, y1, color):
    x0, x1 = sorted((int(x0), int(x1)))
    y0, y1 = sorted((int(y0), int(y1)))
    x0, y0 = max(0, x0), max(0, y0)
    x1, y1 = min(dst.shape[1], x1), min(dst.shape[0], y1)
    if x0 >= x1 or y0 >= y1:
        return
    src = np.zeros((y1 - y0, x1 - x0, 4), dtype=np.float32)
    src[:, :] = color
    composite(dst, src, x0, y0)


def framed_panel(canvas, x, y, width, height):
    draw_rect(canvas, x - 5, y - 5, x + width + 5, y + height + 5, (0.004, 0.001, 0.014, 0.94))
    draw_rect(canvas, x - 3, y - 4, x + width + 3, y - 2, tuple(rgba("magenta")[:3]) + (0.90,))
    draw_rect(canvas, x - 3, y + height + 2, x + width + 3, y + height + 4, tuple(rgba("cyan")[:3]) + (0.90,))


def thumbnail(filename, width, height):
    return resize_nearest(image_array(output_path(filename)), width, height)


def ring_stack_mock(width, height):
    arr = np.zeros((height, width, 4), dtype=np.float32)
    top = np.array((0.020, 0.002, 0.065), dtype=np.float32)
    bottom = np.array((0.002, 0.0005, 0.010), dtype=np.float32)
    t = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    arr[..., :3] = bottom * (1.0 - t) + top * t
    arr[..., 3] = 1.0
    cx = width // 2
    cy = height // 2
    scales = (0.16, 0.23, 0.33, 0.46, 0.66, 0.92)
    for index, scale in enumerate(scales):
        filename = "tunnel_ring_a.png" if index % 2 == 0 else "tunnel_ring_b.png"
        source = image_array(output_path(filename))
        size = int(height * 1.42 * scale)
        thumb = resize_nearest(source, size, size)
        composite(arr, thumb, cx - size // 2, cy - size // 2)
    for yy in range(0, height, 34):
        arr[yy:yy + 1, :, :3] += np.array(rgba("cyan")[:3], dtype=np.float32) * 0.025
    draw_rect(arr, cx - 2, 0, cx + 2, height, (0.0, 0.35, 0.42, 0.16))
    return arr


def build_contact_sheet():
    width, height = STYLE["rearview"]["sheet_size"]
    canvas = np.zeros((height, width, 4), dtype=np.float32)
    top = np.array((0.014, 0.001, 0.045), dtype=np.float32)
    bottom = np.array((0.002, 0.0005, 0.010), dtype=np.float32)
    t = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    canvas[..., :3] = bottom * (1.0 - t) + top * t
    canvas[..., 3] = 1.0
    for yy in range(0, height, 54):
        canvas[yy:yy + 1, :, :3] += np.array(rgba("cyan")[:3], dtype=np.float32) * 0.018
    for xx in range(0, width, 96):
        canvas[:, xx:xx + 1, :3] += np.array(rgba("magenta")[:3], dtype=np.float32) * 0.014

    framed_panel(canvas, 34, 34, 716, 404)
    composite(canvas, ring_stack_mock(716, 404), 34, 34)
    framed_panel(canvas, 790, 34, 224, 224)
    composite(canvas, thumbnail("tunnel_ring_a.png", 224, 224), 790, 34)
    framed_panel(canvas, 1040, 34, 224, 224)
    composite(canvas, thumbnail("tunnel_ring_b.png", 224, 224), 1040, 34)
    framed_panel(canvas, 1290, 34, 270, 152)
    composite(canvas, thumbnail("tunnel_far.png", 270, 152), 1290, 34)

    framed_panel(canvas, 34, 486, 640, 360)
    composite(canvas, thumbnail("tunnel_far.png", 640, 360), 34, 486)
    framed_panel(canvas, 714, 486, 360, 180)
    composite(canvas, thumbnail("route_sign_left.png", 360, 180), 714, 486)
    framed_panel(canvas, 714, 692, 360, 180)
    composite(canvas, thumbnail("route_sign_right.png", 360, 180), 714, 692)
    framed_panel(canvas, 1114, 486, 190, 190)
    composite(canvas, thumbnail("obstacle_pylon.png", 190, 190), 1114, 486)
    framed_panel(canvas, 1334, 486, 190, 190)
    composite(canvas, thumbnail("obstacle_gate.png", 190, 190), 1334, 486)
    framed_panel(canvas, 1114, 704, 410, 142)
    segment_preview_path = output_path("segment_preview_tmp.png")
    if os.path.isfile(segment_preview_path):
        composite(canvas, thumbnail("segment_preview_tmp.png", 410, 142), 1114, 704)
    canvas[height - 20:height - 17, :, :3] = np.array(rgba("cyan")[:3], dtype=np.float32) * 0.60
    canvas[17:20, :, :3] = np.array(rgba("magenta")[:3], dtype=np.float32) * 0.55
    write_image(output_path("contact_sheet.png"), canvas)
    if os.path.isfile(segment_preview_path):
        os.remove(segment_preview_path)
    print("[rearview_neon_reef] wrote contact_sheet.png", flush=True)


BUILDERS = {
    "tunnel_ring_a.png": build_tunnel_ring_a,
    "tunnel_ring_b.png": build_tunnel_ring_b,
    "tunnel_far.png": build_tunnel_far,
    "obstacle_pylon.png": build_obstacle_pylon,
    "obstacle_gate.png": build_obstacle_gate,
    "route_sign_left.png": lambda: build_route_sign("route_sign_left.png", -1),
    "route_sign_right.png": lambda: build_route_sign("route_sign_right.png", 1),
    "tunnel_segment.glb": build_tunnel_segment_glb,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    for filename in BUILDERS:
        BUILDERS[filename]()
    build_contact_sheet()
    print("[rearview_neon_reef] complete", flush=True)


if __name__ == "__main__":
    main()
