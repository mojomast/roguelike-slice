"""Procedural Neon Reef branch scenery for the rear-camera route choice.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/rearview/neon_reef_branch/build.py

The build is deterministic and uses no external assets. Set REARVIEW_OUT to
redirect the generated PNGs; the main Neon Reef PNGs are read only from their
committed source folder for the comparison contact sheet.
"""
import copy
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "..", ".."))
SHARED_DIR = os.path.join(REPO_ROOT, "assets", "level1", "_shared")
MAIN_REEF_DIR = os.path.join(REPO_ROOT, "assets", "rearview", "neon_reef")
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
    "storm_blue": (0.02, 0.34, 1.00, 1.0),
    "hot_white": (0.96, 0.99, 1.00, 1.0),
    "sky_high": (0.115, 0.035, 0.34, 1.0),
    "sky_low": (0.010, 0.003, 0.050, 1.0),
    "cloud_core": (0.10, 0.12, 0.38, 1.0),
})
STYLE["branch"] = {
    "sprite_camera_width": 8.65,
    "fork_camera_width": 9.10,
    "cloud_camera_width": 9.40,
    "samples": 4,
    "sprite_glow_threshold": 0.85,
    "sprite_glow_size": 6,
    "vista_depth": 52.0,
    "vista_ring_step": 4.0,
    "vista_ring_count": 13,
    "vista_camera_y": -9.5,
    "vista_camera_lens": 52.0,
    "sheet_size": (1600, 900),
    "conduit_ring_outer": 3.92,
    "conduit_ring_inner": 3.06,
    "clear_centre_fraction": 0.55,
}

PNG_SIZE = (1024, 1024)
SCENERY_FILES = (
    "conduit_ring_a.png",
    "conduit_ring_b.png",
    "conduit_far.png",
    "upper_sky_far.png",
    "upper_cloud_layer.png",
    "fork_gate.png",
)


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
        scene.world = bpy.data.worlds.new("rearview_branch_world")
    scene.world.color = rgba("void")[:3]
    return scene


def emission_material(name, color_name, strength):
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


def alpha_emission_material(name, color_name, alpha, strength):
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
        "cyan": emission_material("branch_cyan_wire", "cyan", strengths["cyan"] * 1.18),
        "magenta": emission_material("branch_magenta_wire", "magenta", strengths["magenta"] * 1.10),
        "violet": emission_material("branch_violet_wire", "violet", strengths["violet"] * 1.18),
        "orange": emission_material("branch_orange_wire", "orange", strengths["orange"] * 1.30),
        "white": emission_material("branch_white_wire", "white", strengths["white"] * 1.55),
        "hot_white": emission_material("branch_hot_white_wire", "hot_white", strengths["white"] * 1.75),
        "storm_blue": emission_material("branch_storm_blue_wire", "storm_blue", 6.4),
        "dim_cyan": emission_material("branch_dim_cyan_wire", "dim_cyan", 1.55),
        "dim_magenta": emission_material("branch_dim_magenta_wire", "dim_magenta", 1.55),
        "panel": alpha_emission_material("branch_panel_fill", "panel", 0.76, 0.82),
        "deep_panel": alpha_emission_material("branch_deep_panel_fill", "deep_panel", 0.82, 0.62),
        "haze_cyan": alpha_emission_material("branch_haze_cyan", "dim_cyan", 0.24, 0.68),
        "haze_magenta": alpha_emission_material("branch_haze_magenta", "dim_magenta", 0.21, 0.68),
        "haze_orange": alpha_emission_material("branch_haze_orange", "orange", 0.16, 0.52),
        "cloud": alpha_emission_material("branch_cloud_fill", "cloud_core", 0.34, 0.82),
        "cloud_light": alpha_emission_material("branch_cloud_light", "dim_violet", 0.27, 0.94),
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


def polygon_points(cx, cz, radius, sides, phase=0.0, xscale=1.0, zscale=1.0):
    return [
        (cx + math.cos(phase + math.tau * i / sides) * radius * xscale,
         cz + math.sin(phase + math.tau * i / sides) * radius * zscale)
        for i in range(sides)
    ]


def rounded_rect_points(cx, cz, half_w, half_h, corner, corner_steps=4):
    points = []
    centres = (
        (cx + half_w - corner, cz + half_h - corner, 0.0),
        (cx - half_w + corner, cz + half_h - corner, math.pi * 0.5),
        (cx - half_w + corner, cz - half_h + corner, math.pi),
        (cx + half_w - corner, cz - half_h + corner, math.pi * 1.5),
    )
    for ccx, ccz, start in centres:
        for i in range(corner_steps):
            angle = start + (math.pi * 0.5) * i / corner_steps
            points.append((ccx + math.cos(angle) * corner, ccz + math.sin(angle) * corner))
    return points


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


def polygon_annulus_mesh(name, outer, inner, material, y=0.0):
    if len(outer) != len(inner):
        raise ValueError("outer and inner polygon point counts differ")
    verts = [(x, y, z) for x, z in outer] + [(x, y, z) for x, z in inner]
    count = len(outer)
    faces = []
    for i in range(count):
        j = (i + 1) % count
        faces.append((i, j, count + j, count + i))
    mesh = bpy.data.meshes.new(name + "_mesh")
    mesh.from_pydata(verts, [], faces)
    mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def annulus_mesh(name, outer_radius, inner_radius, segments, material, y=0.0, phase=0.0):
    outer = polygon_points(0.0, 0.0, outer_radius, segments, phase)
    inner = polygon_points(0.0, 0.0, inner_radius, segments, phase)
    return polygon_annulus_mesh(name, outer, inner, material, y)


def aim_camera(cam, target):
    direction = Vector(target) - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()


def ortho_camera(width, y=-18.0):
    scene = bpy.context.scene
    data = bpy.data.cameras.new("rearview_branch_ortho")
    data.type = "ORTHO"
    data.ortho_scale = width
    data.clip_start = 0.01
    data.clip_end = 120.0
    cam = bpy.data.objects.new("rearview_branch_ortho", data)
    bpy.context.collection.objects.link(cam)
    cam.location = (0.0, y, 0.0)
    aim_camera(cam, (0.0, 0.0, 0.0))
    scene.camera = cam
    return cam


def perspective_camera(y, lens, target=(0.0, 28.0, 0.0)):
    scene = bpy.context.scene
    data = bpy.data.cameras.new("rearview_branch_depth_camera")
    data.type = "PERSP"
    data.lens = lens
    data.clip_start = 0.05
    data.clip_end = 170.0
    cam = bpy.data.objects.new("rearview_branch_depth_camera", data)
    bpy.context.collection.objects.link(cam)
    cam.location = (0.0, y, 0.0)
    aim_camera(cam, target)
    scene.camera = cam
    return cam


def configure_render(filename, width, height, transparent=True, glow_threshold=0.85, glow_size=6):
    scene = bpy.context.scene
    scene.render.engine = STYLE["render"]["engine"]
    scene.eevee.taa_render_samples = STYLE["branch"]["samples"]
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


def render_png(filename, width=1024, height=1024, transparent=True, glow_threshold=0.85, glow_size=6):
    configure_render(filename, width, height, transparent, glow_threshold, glow_size)
    print("[rearview_branch] rendering " + filename, flush=True)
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


def clear_circle(filename, fraction):
    path = output_path(filename)
    arr = image_array(path)
    height, width = arr.shape[:2]
    yy, xx = np.mgrid[0:height, 0:width]
    nx = (xx + 0.5 - width * 0.5) / (width * 0.5)
    nz = (yy + 0.5 - height * 0.5) / (height * 0.5)
    mask = (nx * nx + nz * nz) < fraction * fraction
    arr[mask, :] = 0.0
    write_image(path, arr)


def lightning_points(p0, p1, steps, amplitude, phase=0.0):
    x0, z0 = p0
    x1, z1 = p1
    dx, dz = x1 - x0, z1 - z0
    length = max(0.001, math.hypot(dx, dz))
    px, pz = -dz / length, dx / length
    points = []
    for i in range(steps):
        t = i / float(steps - 1)
        envelope = math.sin(math.pi * t)
        zig = math.sin(phase + t * math.tau * 2.35) * amplitude * envelope
        points.append((x0 + dx * t + px * zig, z0 + dz * t + pz * zig))
    return points


def cable_wave_points(angle, radius, y0, y1, waves, amplitude, phase, steps=34):
    points = []
    ca, sa = math.cos(angle), math.sin(angle)
    tx, tz = -sa, ca
    for i in range(steps):
        t = i / float(steps - 1)
        offset = math.sin(phase + t * math.tau * waves) * amplitude * math.sin(math.pi * t)
        x = ca * radius + tx * offset
        z = sa * radius + tz * offset
        points.append((x, y0 + (y1 - y0) * t, z))
    return points


def add_cable_arc(name, p0, p1, material, radius, amplitude, phase, y=-0.08):
    wire(name, [lightning_points(p0, p1, 8, amplitude, phase)], material, radius, y)


def add_conduit_ring_a(mats, yoff=0.0, scale=1.0):
    outer_r = STYLE["branch"]["conduit_ring_outer"] * scale
    inner_r = STYLE["branch"]["conduit_ring_inner"] * scale
    outer = polygon_points(0.0, 0.0, outer_r, 12, math.pi / 12.0, 1.0, 0.94)
    inner = polygon_points(0.0, 0.0, inner_r, 12, math.pi / 12.0, 1.0, 0.94)
    polygon_annulus_mesh("conduit_a_dark_coil", outer, inner, mats["deep_panel"], yoff + 0.04)
    wire("conduit_a_outer_bus", [closed(outer)], mats["orange"], 0.092 * scale, yoff - 0.02)
    wire("conduit_a_inner_bus", [closed(inner)], mats["storm_blue"], 0.050 * scale, yoff - 0.04)
    middle = polygon_points(0.0, 0.0, (outer_r + inner_r) * 0.5, 12, math.pi / 12.0, 1.0, 0.94)
    wire("conduit_a_middle_cable", [closed(middle)], mats["violet"], 0.035 * scale, yoff - 0.055)
    anchors = []
    for i in range(12):
        a = math.pi / 12.0 + math.tau * i / 12.0
        ox, oz = outer[i]
        ix, iz = inner[i]
        anchors.append([(ox * 1.01, oz * 1.01), ((ox + ix) * 0.5, (oz + iz) * 0.5)])
    wire("conduit_a_radial_clamps", anchors, mats["dim_cyan"], 0.046 * scale, yoff - 0.035)
    arcs = []
    for i in (1, 4, 7, 10):
        a0 = math.pi / 12.0 + math.tau * i / 12.0
        a1 = math.pi / 12.0 + math.tau * (i + 1) / 12.0
        p0 = (math.cos(a0) * (inner_r + 0.10), math.sin(a0) * (inner_r + 0.10) * 0.94)
        p1 = (math.cos(a1) * (outer_r - 0.12), math.sin(a1) * (outer_r - 0.12) * 0.94)
        arcs.append(lightning_points(p0, p1, 8, 0.17 * scale, i * 0.71))
    wire("conduit_a_lightning_hot", arcs, mats["hot_white"], 0.032 * scale, yoff - 0.095)
    cable_paths = []
    for i in range(8):
        a = math.tau * i / 8.0 + math.pi / 8.0
        ca, sa = math.cos(a), math.sin(a)
        base_r = (inner_r + outer_r) * 0.5
        cable_paths.append(closed(circle_points(0.0, 0.0, base_r + 0.08 * math.sin(i), 49,
                                                xradius=(base_r + 0.08 * math.sin(i)) * (1.0 + 0.02 * math.cos(i)))))
        cable_paths.append([(ca * (outer_r - 0.08), sa * (outer_r - 0.08) * 0.94),
                            (ca * (outer_r + 0.32), sa * (outer_r + 0.32) * 0.94)])
    wire("conduit_a_cable_bundles", cable_paths, mats["dim_magenta"], 0.024 * scale, yoff - 0.07)
    nodes = []
    for i in range(6):
        a = math.tau * i / 6.0
        nodes.append(closed(circle_points(math.cos(a) * outer_r, math.sin(a) * outer_r * 0.94,
                                          0.13 * scale, 12, xradius=0.13 * scale)))
    wire("conduit_a_insulator_nodes", nodes, mats["white"], 0.030 * scale, yoff - 0.10)


def add_conduit_ring_b(mats, yoff=0.0, scale=1.0):
    outer = polygon_points(0.0, 0.0, 4.00 * scale, 6, 0.0, 1.08, 0.88)
    inner = polygon_points(0.0, 0.0, 3.02 * scale, 6, 0.0, 1.08, 0.88)
    polygon_annulus_mesh("conduit_b_dark_hex", outer, inner, mats["panel"], yoff + 0.04)
    wire("conduit_b_outer_hex", [closed(outer)], mats["storm_blue"], 0.080 * scale, yoff - 0.025)
    wire("conduit_b_inner_hex", [closed(inner)], mats["orange"], 0.048 * scale, yoff - 0.045)
    rails = []
    for x in (-2.66, -2.30, 2.30, 2.66):
        rails.append([(x * scale, -2.62 * scale), (x * scale, 2.62 * scale)])
    wire("conduit_b_vertical_busbars", rails, mats["violet"], 0.040 * scale, yoff - 0.065)
    cross_clamps = []
    for z in (-2.30, 0.0, 2.30):
        cross_clamps.append([(-3.42 * scale, z * scale), (-2.88 * scale, z * scale)])
        cross_clamps.append([(2.88 * scale, z * scale), (3.42 * scale, z * scale)])
    wire("conduit_b_clamps", cross_clamps, mats["magenta"], 0.043 * scale, yoff - 0.07)
    arcs = []
    for index, (x0, z0, x1, z1) in enumerate(((-2.60, 2.35, -3.18, 0.88),
                                              (2.60, 2.35, 3.18, 0.88),
                                              (-2.60, -2.35, -3.18, -0.88),
                                              (2.60, -2.35, 3.18, -0.88))):
        arcs.append(lightning_points((x0 * scale, z0 * scale), (x1 * scale, z1 * scale),
                                     8, 0.16 * scale, index * 1.37))
    wire("conduit_b_arc_cascades", arcs, mats["hot_white"], 0.029 * scale, yoff - 0.105)
    diagonal_cables = []
    for sx in (-1.0, 1.0):
        diagonal_cables.append([(sx * 3.72 * scale, -2.05 * scale), (sx * 2.92 * scale, 0.0),
                                (sx * 3.72 * scale, 2.05 * scale)])
    wire("conduit_b_slack_cables", diagonal_cables, mats["dim_cyan"], 0.032 * scale, yoff - 0.075)
    warning_tabs = []
    for x in (-3.52, 3.52):
        warning_tabs.append([(x * scale, -0.38 * scale), ((x + 0.32 * (1 if x < 0 else -1)) * scale, 0.0),
                             (x * scale, 0.38 * scale)])
    wire("conduit_b_warning_chevrons", warning_tabs, mats["orange"], 0.050 * scale, yoff - 0.11)


def build_conduit_ring_a():
    reset_scene()
    mats = make_materials()
    add_conduit_ring_a(mats)
    ortho_camera(STYLE["branch"]["sprite_camera_width"])
    render_png("conduit_ring_a.png", *PNG_SIZE, transparent=True,
               glow_threshold=STYLE["branch"]["sprite_glow_threshold"],
               glow_size=STYLE["branch"]["sprite_glow_size"])
    clear_circle("conduit_ring_a.png", STYLE["branch"]["clear_centre_fraction"])


def build_conduit_ring_b():
    reset_scene()
    mats = make_materials()
    add_conduit_ring_b(mats)
    ortho_camera(STYLE["branch"]["sprite_camera_width"])
    render_png("conduit_ring_b.png", *PNG_SIZE, transparent=True,
               glow_threshold=STYLE["branch"]["sprite_glow_threshold"],
               glow_size=STYLE["branch"]["sprite_glow_size"])
    clear_circle("conduit_ring_b.png", STYLE["branch"]["clear_centre_fraction"])


def add_vista_conduit_ring(mats, y, index):
    if index % 2 == 0:
        add_conduit_ring_a(mats, y, 1.0)
    else:
        add_conduit_ring_b(mats, y, 1.0)


def build_conduit_far():
    reset_scene()
    mats = make_materials()
    cfg = STYLE["branch"]
    depth = cfg["vista_depth"]
    step = cfg["vista_ring_step"]
    count = cfg["vista_ring_count"]
    scene = bpy.context.scene
    scene.world.color = (0.006, 0.001, 0.020)
    for i in range(count):
        add_vista_conduit_ring(mats, i * step, i)
    radius = 3.75
    rails_cyan = []
    rails_orange = []
    rails_violet = []
    for i in range(8):
        a = math.tau * i / 8.0 + math.pi / 8.0
        ca, sa = math.cos(a), math.sin(a)
        line = [(ca * radius, -0.2, sa * radius * 0.90),
                (ca * radius, depth, sa * radius * 0.90)]
        if i in (0, 4):
            rails_orange.append(line)
        elif i % 2 == 0:
            rails_cyan.append(line)
        else:
            rails_violet.append(line)
    wire("conduit_vista_heavy_orange_rails", rails_orange, mats["orange"], 0.052)
    wire("conduit_vista_cyan_rails", rails_cyan, mats["storm_blue"], 0.038)
    wire("conduit_vista_violet_rails", rails_violet, mats["violet"], 0.030)
    slack = []
    for i in range(6):
        angle = math.tau * i / 6.0 + math.pi / 6.0
        slack.append(cable_wave_points(angle, 3.36, 0.0, depth, 5.0 + i * 0.2, 0.22, i * 1.3))
    wire("conduit_vista_slack_cable_bundles", slack, mats["dim_cyan"], 0.020)
    hot_arcs = []
    for i in range(9):
        y0 = 3.5 + i * 5.0
        a = math.tau * (i % 6) / 6.0 + math.pi / 6.0
        ca, sa = math.cos(a), math.sin(a)
        hot_arcs.append([(ca * 3.05, y0, sa * 2.78),
                         (ca * 2.80 + 0.24 * math.sin(i), y0 + 1.10, sa * 2.50),
                         (ca * 3.05, y0 + 2.15, sa * 2.78)])
    wire("conduit_vista_jump_arcs", hot_arcs, mats["hot_white"], 0.028)
    plate("conduit_vista_far_core", circle_points(0.0, 0.0, 0.42, 40), mats["hot_white"], depth + 1.4)
    wire("conduit_vista_far_corona", [
        closed(circle_points(0.0, 0.0, 0.68, 41)),
        closed(circle_points(0.0, 0.0, 1.02, 41)),
    ], mats["orange"], 0.048, depth + 1.2)
    perspective_camera(cfg["vista_camera_y"], cfg["vista_camera_lens"])
    render_png("conduit_far.png", *PNG_SIZE, transparent=False, glow_threshold=0.75, glow_size=7)
    path = output_path("conduit_far.png")
    arr = image_array(path)
    arr[..., :3] *= 0.76
    write_image(path, arr)


def ellipse_points(cx, cz, rx, rz, count=40, phase=0.0):
    return [
        (cx + math.cos(phase + math.tau * i / count) * rx,
         cz + math.sin(phase + math.tau * i / count) * rz)
        for i in range(count)
    ]


def add_sky_buoy(mats, x, y, z, scale, index):
    diamond = [(x, z + 0.54 * scale), (x + 0.34 * scale, z),
               (x, z - 0.54 * scale), (x - 0.34 * scale, z)]
    wire("sky_buoy_%02d" % index, [closed(diamond)], mats["cyan"] if index % 2 else mats["magenta"],
         0.030 * scale, y)
    wire("sky_buoy_spark_%02d" % index, [[(x, z - 0.26 * scale), (x, z + 0.26 * scale)]],
         mats["white"], 0.018 * scale, y - 0.02)


def build_upper_sky_far():
    reset_scene()
    mats = make_materials()
    cfg = STYLE["branch"]
    depth = cfg["vista_depth"] + 8.0
    sun_y = depth + 2.0
    sun_z = 3.1
    plate("upper_sky_sun_core", ellipse_points(0.0, sun_z, 1.52, 1.52, 64), mats["haze_magenta"], sun_y + 0.03)
    wire("upper_sky_sun_rings", [
        closed(ellipse_points(0.0, sun_z, 1.72, 1.72, 65)),
        closed(ellipse_points(0.0, sun_z, 2.18, 2.18, 65)),
        closed(ellipse_points(0.0, sun_z, 2.78, 2.78, 65)),
    ], mats["magenta"], 0.040, sun_y)
    for band in range(6):
        z = sun_z - 1.10 + band * 0.45
        half = 2.85 - band * 0.20
        wire("upper_sky_sun_band_%02d" % band, [[(-half, z), (half, z)]],
             mats["orange"] if band % 2 else mats["cyan"], 0.024, sun_y - 0.04)
    for layer in range(7):
        y = 8.0 + layer * 7.0
        z = -2.8 + layer * 0.56
        half = 5.8 + layer * 0.55
        plate("upper_sky_cloud_bank_%02d" % layer,
              ellipse_points(0.0, z, half, 0.34 + layer * 0.025, 48),
              mats["cloud_light"] if layer % 2 else mats["cloud"], y + 0.05)
    cloud_lines = []
    for layer in range(7):
        y = 8.0 + layer * 7.0
        z = -2.8 + layer * 0.56
        half = 7.5 + layer * 0.7
        points = []
        for i in range(18):
            t = i / 17.0
            x = -half + half * 2.0 * t
            points.append((x, y, z + math.sin(t * math.tau * (1.0 + layer * 0.13) + layer) * 0.18))
        cloud_lines.append(points)
    wire("upper_sky_horizon_cloud_strata", cloud_lines, mats["dim_cyan"], 0.034)
    high_lines = []
    for layer in range(5):
        y = 11.0 + layer * 9.0
        z = 4.8 + layer * 0.32
        half = 6.0 + layer
        high_lines.append([(-half, y, z), (-half * 0.30, y + 1.2, z + 0.22),
                           (half * 0.18, y + 0.3, z - 0.08), (half, y + 1.4, z + 0.12)])
    wire("upper_sky_high_cirrus", high_lines, mats["violet"], 0.026)
    lanes = []
    for x in (-5.8, -3.6, 3.6, 5.8):
        lanes.append([(x, 0.0, -3.4), (x * 0.20, depth, -1.0)])
    wire("upper_sky_open_flight_lanes", lanes, mats["cyan"], 0.024)
    for index in range(14):
        side = -1.0 if index % 2 == 0 else 1.0
        depth_t = (index % 7 + 1) / 8.0
        add_sky_buoy(mats, side * (5.5 - depth_t * 4.4), 5.0 + depth_t * 38.0,
                     -2.4 + depth_t * 3.8 + 0.25 * math.sin(index), 0.60 + depth_t * 0.55, index)
    perspective_camera(cfg["vista_camera_y"], cfg["vista_camera_lens"], target=(0.0, 28.0, 1.0))
    render_png("upper_sky_far.png", *PNG_SIZE, transparent=True, glow_threshold=0.75, glow_size=7)
    path = output_path("upper_sky_far.png")
    arr = image_array(path)
    height, width = arr.shape[:2]
    yy = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    xx = np.linspace(0.0, 1.0, width, dtype=np.float32)[None, :, None]
    top = np.array(rgba("sky_high")[:3], dtype=np.float32)
    bottom = np.array(rgba("sky_low")[:3], dtype=np.float32)
    gradient = bottom * (1.0 - yy) + top * yy
    horizon = np.exp(-((yy - 0.58) ** 2) / 0.018) * np.array(rgba("dim_violet")[:3], dtype=np.float32) * 0.32
    vignette = (0.88 + 0.12 * np.cos((xx - 0.5) * math.pi))
    background = (gradient + horizon) * vignette
    alpha = arr[..., 3:4]
    arr[..., :3] = arr[..., :3] * alpha + background * (1.0 - alpha)
    arr[..., 3:4] = 1.0
    write_image(path, arr)


def cloud_lobe(name, cx, cz, rx, rz, material, y, outline_material=None):
    plate(name, ellipse_points(cx, cz, rx, rz, 42), material, y)
    if outline_material is not None:
        wire(name + "_rim", [closed(ellipse_points(cx, cz, rx, rz, 42))], outline_material,
             0.028, y - 0.025)


def build_upper_cloud_layer():
    reset_scene()
    mats = make_materials()
    banks = (
        (-2.75, 1.70, 1.85, 0.48, 0.00),
        (-0.55, 1.36, 1.45, 0.42, 0.20),
        (2.42, 1.52, 1.95, 0.52, 0.05),
        (-3.20, -0.35, 1.72, 0.42, -0.02),
        (-0.82, -0.55, 2.10, 0.55, 0.02),
        (2.45, -0.30, 1.72, 0.45, -0.03),
        (-1.75, -2.10, 1.65, 0.40, 0.01),
        (1.35, -2.00, 2.05, 0.50, 0.00),
    )
    for index, (cx, cz, rx, rz, y) in enumerate(banks):
        material = mats["cloud"] if index % 3 else mats["cloud_light"]
        cloud_lobe("cloud_lobe_%02d" % index, cx, cz, rx, rz, material, 0.08 + y,
                   mats["cyan"] if index % 2 == 0 else mats["violet"])
    streaks = []
    for row, z in enumerate((1.92, 1.42, -0.10, -0.70, -1.72, -2.28)):
        x0 = -4.05 + 0.18 * (row % 2)
        x1 = 4.05 - 0.24 * ((row + 1) % 2)
        points = []
        for i in range(12):
            t = i / 11.0
            points.append((x0 + (x1 - x0) * t,
                           z + math.sin(t * math.tau * 1.5 + row * 0.8) * 0.11))
        streaks.append(points)
    wire("cloud_layer_wind_streaks", streaks, mats["dim_cyan"], 0.027, -0.05)
    sparkle_lines = []
    for index in range(13):
        x = -3.8 + index * 0.64
        z = 0.72 * math.sin(index * 1.8) - 0.36
        sparkle_lines.append([(x - 0.12, z), (x + 0.12, z)])
        sparkle_lines.append([(x, z - 0.09), (x, z + 0.09)])
    wire("cloud_layer_ion_sparks", sparkle_lines, mats["white"], 0.013, -0.09)
    ortho_camera(STYLE["branch"]["cloud_camera_width"])
    render_png("upper_cloud_layer.png", *PNG_SIZE, transparent=True,
               glow_threshold=0.92, glow_size=5)


def add_fork_gate_geometry(mats):
    outer_wall = [(-4.28, -2.88), (4.28, -2.88), (4.48, -2.22), (4.48, 2.10),
                  (4.06, 2.86), (-4.06, 2.86), (-4.48, 2.10), (-4.48, -2.22)]
    plate("fork_wall_mass", outer_wall, mats["deep_panel"], 0.08)
    wire("fork_wall_outer_rim", [closed(outer_wall)], mats["violet"], 0.076, -0.02)
    centre_spine = [(-0.52, -2.88), (0.52, -2.88), (0.40, 2.70), (0.0, 2.98), (-0.40, 2.70)]
    plate("fork_centre_spine", centre_spine, mats["panel"], 0.02)
    wire("fork_centre_spine_wire", [closed(centre_spine)], mats["white"], 0.052, -0.10)
    left_frame = rounded_rect_points(-2.10, 0.0, 1.52, 1.48, 0.34, 5)
    left_inner = rounded_rect_points(-2.10, 0.0, 1.20, 1.13, 0.25, 5)
    wire("fork_left_conduit_frame_outer", [closed(left_frame)], mats["orange"], 0.084, -0.08)
    wire("fork_left_conduit_frame_inner", [closed(left_inner)], mats["storm_blue"], 0.050, -0.11)
    right_outer = ellipse_points(2.10, 0.0, 1.58, 1.56, 56)
    right_inner = ellipse_points(2.10, 0.0, 1.22, 1.18, 56)
    wire("fork_right_sky_frame_outer", [closed(right_outer)], mats["cyan"], 0.078, -0.08)
    wire("fork_right_sky_frame_inner", [closed(right_inner)], mats["magenta"], 0.046, -0.11)
    braces = []
    for x in (-3.60, -0.72, 0.72, 3.60):
        braces.append([(x, -2.52), (x * 0.88, -1.55)])
        braces.append([(x, 2.52), (x * 0.88, 1.55)])
    wire("fork_wall_braces", braces, mats["dim_cyan"], 0.040, -0.07)
    arcs = []
    for index, z in enumerate((-0.80, 0.0, 0.80)):
        arcs.append(lightning_points((-3.24, z), (-1.02, z * 0.78), 7, 0.10, index * 0.9))
    wire("fork_left_route_arcs", arcs, mats["hot_white"], 0.026, -0.15)
    cloud_cues = []
    for z in (-0.72, 0.10, 0.82):
        cloud_cues.append([(1.18, z), (1.76, z + 0.12), (2.42, z - 0.05), (3.05, z + 0.11)])
    wire("fork_right_cloud_cues", cloud_cues, mats["violet"], 0.031, -0.14)
    chevrons = []
    for offset in (-0.22, 0.18):
        chevrons.append([(-0.66 + offset, -2.20), (-1.70 + offset, -1.42), (-0.82 + offset, -1.55)])
        chevrons.append([(0.66 - offset, -2.20), (1.70 - offset, -1.42), (0.82 - offset, -1.55)])
    wire("fork_split_direction_chevrons", chevrons, mats["magenta"], 0.046, -0.16)
    glyphs = []
    for x in (-3.92, 3.92):
        glyphs.append(closed(circle_points(x, 2.34, 0.18, 14)))
        glyphs.append([(x - 0.20, 2.02), (x, 2.22), (x + 0.20, 2.02)])
    wire("fork_abstract_route_glyphs", glyphs, mats["orange"], 0.024, -0.17)


def clear_fork_openings():
    path = output_path("fork_gate.png")
    arr = image_array(path)
    height, width = arr.shape[:2]
    yy, xx = np.mgrid[0:height, 0:width]
    world_x = (xx + 0.5 - width * 0.5) / width * STYLE["branch"]["fork_camera_width"]
    # Blender image rows run bottom-to-top; this formula intentionally matches
    # the model's +Z-up plane as it appeared to the orthographic camera.
    world_z = (height * 0.5 - yy - 0.5) / height * STYLE["branch"]["fork_camera_width"]
    lx = (world_x + 2.10) / 1.02
    lz = world_z / 0.92
    left_mask = (np.abs(lx) < 1.0) & (np.abs(lz) < 1.0) & ((np.abs(lx) + np.abs(lz) * 0.28) < 1.12)
    rx = (world_x - 2.10) / 1.04
    rz = world_z / 0.98
    right_mask = (rx * rx + rz * rz) < 1.0
    arr[left_mask | right_mask, :] = 0.0
    write_image(path, arr)


def build_fork_gate():
    reset_scene()
    mats = make_materials()
    add_fork_gate_geometry(mats)
    ortho_camera(STYLE["branch"]["fork_camera_width"])
    render_png("fork_gate.png", *PNG_SIZE, transparent=True,
               glow_threshold=0.82, glow_size=6)
    clear_fork_openings()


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


def framed_panel(canvas, x, y, width, height, accent="cyan"):
    draw_rect(canvas, x - 5, y - 5, x + width + 5, y + height + 5, (0.004, 0.001, 0.014, 0.94))
    draw_rect(canvas, x - 3, y - 4, x + width + 3, y - 2, tuple(rgba(accent)[:3]) + (0.88,))
    draw_rect(canvas, x - 3, y + height + 2, x + width + 3, y + height + 4,
              tuple(rgba("magenta" if accent == "cyan" else "cyan")[:3]) + (0.88,))


def branch_thumbnail(filename, width, height):
    arr = resize_nearest(image_array(output_path(filename)), width, height)
    return arr[::-1].copy()


def main_thumbnail(filename, width, height):
    arr = resize_nearest(image_array(os.path.join(MAIN_REEF_DIR, filename)), width, height)
    return arr[::-1].copy()


def build_contact_sheet():
    width, height = STYLE["branch"]["sheet_size"]
    canvas = np.zeros((height, width, 4), dtype=np.float32)
    top = np.array((0.016, 0.002, 0.052), dtype=np.float32)
    bottom = np.array((0.002, 0.0005, 0.010), dtype=np.float32)
    t = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    canvas[..., :3] = top * (1.0 - t) + bottom * t
    canvas[..., 3] = 1.0
    for yy in range(0, height, 54):
        canvas[yy:yy + 1, :, :3] += np.array(rgba("cyan")[:3], dtype=np.float32) * 0.016
    for xx in range(0, width, 96):
        canvas[:, xx:xx + 1, :3] += np.array(rgba("magenta")[:3], dtype=np.float32) * 0.012

    # Top comparison: main enclosed tunnel, storm conduit, open upper sky.
    framed_panel(canvas, 38, 38, 480, 270, "violet")
    composite(canvas, main_thumbnail("tunnel_far.png", 480, 270), 38, 38)
    framed_panel(canvas, 560, 22, 320, 320, "orange")
    composite(canvas, branch_thumbnail("conduit_far.png", 320, 320), 560, 22)
    framed_panel(canvas, 922, 38, 480, 270, "cyan")
    composite(canvas, branch_thumbnail("upper_sky_far.png", 480, 270), 922, 38)
    draw_rect(canvas, 526, 168, 552, 184, tuple(rgba("orange")[:3]) + (0.70,))
    draw_rect(canvas, 888, 168, 914, 184, tuple(rgba("cyan")[:3]) + (0.70,))

    # Billboard comparison row.
    framed_panel(canvas, 42, 404, 205, 205, "violet")
    composite(canvas, main_thumbnail("tunnel_ring_a.png", 205, 205), 42, 404)
    framed_panel(canvas, 267, 404, 205, 205, "violet")
    composite(canvas, main_thumbnail("tunnel_ring_b.png", 205, 205), 267, 404)
    framed_panel(canvas, 522, 384, 250, 250, "orange")
    composite(canvas, branch_thumbnail("conduit_ring_a.png", 250, 250), 522, 384)
    framed_panel(canvas, 792, 384, 250, 250, "orange")
    composite(canvas, branch_thumbnail("conduit_ring_b.png", 250, 250), 792, 384)
    framed_panel(canvas, 1092, 404, 205, 205, "cyan")
    composite(canvas, branch_thumbnail("upper_cloud_layer.png", 205, 205), 1092, 404)
    framed_panel(canvas, 1317, 384, 250, 250, "magenta")
    composite(canvas, branch_thumbnail("fork_gate.png", 250, 250), 1317, 384)

    # Bottom strip isolates the fork beside its two intended destination moods.
    framed_panel(canvas, 72, 682, 360, 180, "orange")
    composite(canvas, branch_thumbnail("conduit_far.png", 360, 180), 72, 682)
    framed_panel(canvas, 470, 650, 225, 225, "magenta")
    composite(canvas, branch_thumbnail("fork_gate.png", 225, 225), 470, 650)
    framed_panel(canvas, 733, 682, 360, 180, "cyan")
    composite(canvas, branch_thumbnail("upper_sky_far.png", 360, 180), 733, 682)
    framed_panel(canvas, 1131, 682, 360, 180, "cyan")
    composite(canvas, branch_thumbnail("upper_cloud_layer.png", 360, 180), 1131, 682)

    canvas[height - 20:height - 17, :, :3] = np.array(rgba("cyan")[:3], dtype=np.float32) * 0.60
    canvas[17:20, :, :3] = np.array(rgba("magenta")[:3], dtype=np.float32) * 0.55
    write_image(output_path("contact_sheet.png"), canvas[::-1].copy())
    print("[rearview_branch] wrote contact_sheet.png", flush=True)


BUILDERS = {
    "conduit_ring_a.png": build_conduit_ring_a,
    "conduit_ring_b.png": build_conduit_ring_b,
    "conduit_far.png": build_conduit_far,
    "upper_sky_far.png": build_upper_sky_far,
    "upper_cloud_layer.png": build_upper_cloud_layer,
    "fork_gate.png": build_fork_gate,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    for filename in BUILDERS:
        BUILDERS[filename]()
    build_contact_sheet()
    print("[rearview_branch] complete", flush=True)


if __name__ == "__main__":
    main()
