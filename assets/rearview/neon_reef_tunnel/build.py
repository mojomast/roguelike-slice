"""Procedural rear-camera Neon Reef maintenance tunnel art.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/rearview/neon_reef_tunnel/build.py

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
REPO_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "..", ".."))
MAIN_TUNNEL_DIR = os.path.join(REPO_ROOT, "assets", "rearview", "neon_reef")
SHARED_DIR = os.path.join(REPO_ROOT, "assets", "level1", "_shared")
if SHARED_DIR not in sys.path:
    sys.path.insert(0, SHARED_DIR)
import neon_style  # noqa: E402

OUT_DIR = os.environ.get("REARVIEW_OUT") or SCRIPT_DIR

STYLE = copy.deepcopy(neon_style.STYLE)
STYLE["palette"].update({
    "panel": (0.012, 0.006, 0.040, 1.0),
    "deep_panel": (0.004, 0.002, 0.014, 1.0),
    "pipe_dark": (0.008, 0.012, 0.024, 1.0),
    "dim_cyan": (0.00, 0.18, 0.24, 1.0),
    "dim_magenta": (0.22, 0.003, 0.13, 1.0),
    "dim_violet": (0.09, 0.010, 0.22, 1.0),
    "dim_orange": (0.28, 0.035, 0.004, 1.0),
    "steam": (0.36, 0.62, 0.70, 1.0),
})
STYLE["maintenance"] = {
    # These two camera values intentionally match assets/rearview/neon_reef/build.py.
    "ring_camera_width": 8.35,
    "vista_camera_y": -9.5,
    "vista_camera_lens": 52.0,
    "sprite_camera_width": 5.30,
    "ring_outer_radius": 3.42,
    "ring_inner_radius": 1.92,
    "ring_center_clear_fraction": 0.40,
    "pipe_radius": 2.72,
    "vista_depth": 46.0,
    "vista_ring_step": 3.2,
    "vista_ring_count": 15,
    "samples": 4,
    "ring_glow_threshold": 1.25,
    "ring_glow_size": 5,
    "sprite_glow_threshold": 1.05,
    "sprite_glow_size": 5,
    "sheet_size": (1600, 900),
}

PNG_SPECS = {
    "maint_ring_a": (1024, 1024),
    "maint_ring_b": (1024, 1024),
    "maint_far": (1024, 1024),
    "maint_hazard_vent": (512, 512),
    "maint_hazard_laser_grid": (512, 512),
}


def rgba(name):
    return STYLE["palette"][name]


def output_path(filename):
    return os.path.join(OUT_DIR, filename + ".png")


def reset_scene():
    scene = bpy.context.scene
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for datablocks in (bpy.data.meshes, bpy.data.curves, bpy.data.cameras, bpy.data.materials):
        for block in list(datablocks):
            datablocks.remove(block)
    scene.camera = None
    if scene.world is None:
        scene.world = bpy.data.worlds.new("maintenance_world")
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
    return {
        "cyan": emission_material("maint_cyan_wire", "cyan", 3.15),
        "magenta": emission_material("maint_magenta_wire", "magenta", 3.45),
        "violet": emission_material("maint_violet_wire", "violet", 2.75),
        "orange": emission_material("maint_orange_wire", "orange", 4.35),
        "white": emission_material("maint_white_wire", "white", 4.0),
        "dim_cyan": emission_material("maint_dim_cyan_wire", "dim_cyan", 1.15),
        "dim_magenta": emission_material("maint_dim_magenta_wire", "dim_magenta", 1.25),
        "dim_violet": emission_material("maint_dim_violet_wire", "dim_violet", 1.05),
        "dim_orange": emission_material("maint_dim_orange_wire", "dim_orange", 1.65),
        "panel": alpha_emission_material("maint_panel_fill", "panel", 0.82, 0.26),
        "deep_panel": alpha_emission_material("maint_deep_panel_fill", "deep_panel", 0.88, 0.18),
        "pipe_dark": alpha_emission_material("maint_pipe_fill", "pipe_dark", 0.90, 0.22),
        "haze_cyan": alpha_emission_material("maint_haze_cyan", "dim_cyan", 0.17, 0.42),
        "haze_magenta": alpha_emission_material("maint_haze_magenta", "dim_magenta", 0.15, 0.42),
        "steam": alpha_emission_material("maint_steam_fill", "steam", 0.48, 0.82),
        "steam_soft": alpha_emission_material("maint_steam_soft_fill", "dim_cyan", 0.28, 0.62),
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


def radial_rect(angle, radius, tangent_half, radial_half):
    ca, sa = math.cos(angle), math.sin(angle)
    center = (ca * radius, sa * radius)
    radial = (ca, sa)
    tangent = (-sa, ca)
    points = []
    for tsign, rsign in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        points.append((
            center[0] + tangent[0] * tangent_half * tsign + radial[0] * radial_half * rsign,
            center[1] + tangent[1] * tangent_half * tsign + radial[1] * radial_half * rsign,
        ))
    return points


def aim_camera(cam, target):
    direction = Vector(target) - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()


def ortho_camera(width, y=-18.0):
    scene = bpy.context.scene
    data = bpy.data.cameras.new("maintenance_ortho")
    data.type = "ORTHO"
    data.ortho_scale = width
    data.clip_start = 0.01
    data.clip_end = 120.0
    cam = bpy.data.objects.new("maintenance_ortho", data)
    bpy.context.collection.objects.link(cam)
    cam.location = (0.0, y, 0.0)
    aim_camera(cam, (0.0, 0.0, 0.0))
    scene.camera = cam
    return cam


def perspective_camera(y, lens):
    scene = bpy.context.scene
    data = bpy.data.cameras.new("maintenance_depth_camera")
    data.type = "PERSP"
    data.lens = lens
    data.clip_start = 0.05
    data.clip_end = 160.0
    cam = bpy.data.objects.new("maintenance_depth_camera", data)
    bpy.context.collection.objects.link(cam)
    cam.location = (0.0, y, 0.0)
    aim_camera(cam, (0.0, 28.0, 0.0))
    scene.camera = cam
    return cam


def configure_render(filename, width, height, transparent=True, glow_threshold=1.0, glow_size=5):
    scene = bpy.context.scene
    scene.render.engine = STYLE["render"]["engine"]
    scene.eevee.taa_render_samples = STYLE["maintenance"]["samples"]
    scene.render.resolution_x = width
    scene.render.resolution_y = height
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    scene.render.image_settings.compression = 55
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


def render_png(filename, width, height, transparent=True, glow_threshold=1.0, glow_size=5):
    configure_render(filename, width, height, transparent, glow_threshold, glow_size)
    print("[rearview_maint_tunnel] rendering " + filename + ".png", flush=True)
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
    cfg = STYLE["maintenance"]
    outer = cfg["ring_outer_radius"] * scale
    inner = cfg["ring_inner_radius"] * scale
    mid = (outer + inner) * 0.5
    annulus_mesh("maint_a_deep_annulus", outer, inner, 96, mats["deep_panel"], y + 0.05)
    annulus_mesh("maint_a_pipe_shadow", outer * 0.965, inner * 1.08, 96, mats["pipe_dark"], y + 0.03)
    wire("maint_a_outer_pipe", [closed(circle_points(0.0, 0.0, outer, 97))], mats["dim_cyan"], 0.070 * scale, y)
    wire("maint_a_inner_pipe", [closed(circle_points(0.0, 0.0, inner, 97))], mats["dim_violet"], 0.060 * scale, y - 0.01)
    pipe_arcs_cyan = []
    pipe_arcs_magenta = []
    for i in range(12):
        start = math.tau * i / 12.0 + 0.018
        end = start + math.tau / 18.0
        target = pipe_arcs_cyan if i % 3 else pipe_arcs_magenta
        target.append(circle_points(0.0, 0.0, mid, 8, start=start, end=end))
    wire("maint_a_pipe_arcs_cyan", pipe_arcs_cyan, mats["dim_cyan"], 0.050 * scale, y - 0.02)
    wire("maint_a_pipe_arcs_magenta", pipe_arcs_magenta, mats["dim_magenta"], 0.044 * scale, y - 0.025)

    grates_cyan = []
    grates_orange = []
    for i in range(32):
        a = math.tau * i / 32.0
        ca, sa = math.cos(a), math.sin(a)
        target = grates_orange if i % 2 else grates_cyan
        target.append([(ca * (inner + 0.08 * scale), sa * (inner + 0.08 * scale)),
                       (ca * (inner + 0.48 * scale), sa * (inner + 0.48 * scale))])
    wire("maint_a_inner_grates_cyan", grates_cyan, mats["dim_cyan"], 0.020 * scale, y - 0.04)
    wire("maint_a_inner_grates_orange", grates_orange, mats["dim_orange"], 0.020 * scale, y - 0.04)

    for i, angle in enumerate((0.0, math.pi * 0.5, math.pi, math.pi * 1.5)):
        block = radial_rect(angle, mid, 0.36 * scale, 0.43 * scale)
        plate("maint_a_flange_fill_%d" % i, block, mats["panel"], y + 0.01)
        wire("maint_a_flange_wire_%d" % i, [closed(block)], mats["orange"] if i in (1, 3) else mats["cyan"], 0.042 * scale, y - 0.05)
        ca, sa = math.cos(angle), math.sin(angle)
        wire("maint_a_flange_bolt_%d" % i,
             [closed(circle_points(ca * mid, sa * mid, 0.13 * scale, 14))],
             mats["dim_orange"], 0.022 * scale, y - 0.06)

    chevrons = []
    for base_angle in (math.radians(214), math.radians(326)):
        for step in range(3):
            a = base_angle + step * 0.072
            r0 = inner + 0.62 * scale
            r1 = inner + 1.02 * scale
            ca, sa = math.cos(a), math.sin(a)
            ta = (-sa, ca)
            center = (ca * (r0 + r1) * 0.5, sa * (r0 + r1) * 0.5)
            chevrons.append([
                (center[0] - ta[0] * 0.26 * scale + ca * 0.14 * scale,
                 center[1] - ta[1] * 0.26 * scale + sa * 0.14 * scale),
                (center[0], center[1]),
                (center[0] + ta[0] * 0.26 * scale + ca * 0.14 * scale,
                 center[1] + ta[1] * 0.26 * scale + sa * 0.14 * scale),
            ])
    wire("maint_a_warning_chevrons", chevrons, mats["orange"], 0.037 * scale, y - 0.07)


def add_ring_b(mats, y=0.0, scale=1.0):
    cfg = STYLE["maintenance"]
    outer = cfg["ring_outer_radius"] * scale
    inner = (cfg["ring_inner_radius"] - 0.08) * scale
    phase = math.pi / 8.0
    outer_poly = octagon_points(0.0, 0.0, outer, phase)
    inner_poly = octagon_points(0.0, 0.0, inner, phase)
    annulus_mesh("maint_b_deep_annulus", outer, inner, 8, mats["deep_panel"], y + 0.05, phase)
    wire("maint_b_outer_bulkhead", [closed(outer_poly)], mats["dim_magenta"], 0.082 * scale, y)
    wire("maint_b_inner_bulkhead", [closed(inner_poly)], mats["dim_cyan"], 0.060 * scale, y - 0.01)

    panel_seams = []
    pipe_runs = []
    valve_spokes = []
    for i in range(8):
        a = phase + math.tau * i / 8.0
        ca, sa = math.cos(a), math.sin(a)
        panel_seams.append([(ca * (inner + 0.10 * scale), sa * (inner + 0.10 * scale)),
                            (ca * (outer - 0.12 * scale), sa * (outer - 0.12 * scale))])
        if i in (1, 2, 5, 6):
            offset = (-sa * 0.18 * scale, ca * 0.18 * scale)
            pipe_runs.append([
                (ca * (inner + 0.28 * scale) + offset[0], sa * (inner + 0.28 * scale) + offset[1]),
                (ca * (outer - 0.24 * scale) + offset[0], sa * (outer - 0.24 * scale) + offset[1]),
            ])
    wire("maint_b_panel_seams", panel_seams, mats["dim_violet"], 0.026 * scale, y - 0.025)
    wire("maint_b_radial_pipes", pipe_runs, mats["dim_cyan"], 0.052 * scale, y - 0.035)

    slats = []
    for side in range(8):
        p0 = outer_poly[side]
        p1 = outer_poly[(side + 1) % 8]
        for t in (0.28, 0.50, 0.72):
            x = p0[0] * (1.0 - t) + p1[0] * t
            z = p0[1] * (1.0 - t) + p1[1] * t
            slats.append([(x * 0.975, z * 0.975), (x * 0.855, z * 0.855)])
    wire("maint_b_grate_slats", slats, mats["dim_orange"], 0.023 * scale, y - 0.045)

    for i, angle in enumerate((math.radians(45), math.radians(225))):
        block = radial_rect(angle, (outer + inner) * 0.5, 0.42 * scale, 0.40 * scale)
        plate("maint_b_service_panel_%d" % i, block, mats["panel"], y + 0.01)
        wire("maint_b_service_panel_wire_%d" % i, [closed(block)], mats["cyan"], 0.037 * scale, y - 0.05)

    valve_angle = math.radians(315)
    vc = (math.cos(valve_angle) * (outer + inner) * 0.5,
          math.sin(valve_angle) * (outer + inner) * 0.5)
    wire("maint_b_valve_wheel", [closed(circle_points(vc[0], vc[1], 0.34 * scale, 28))],
         mats["orange"], 0.035 * scale, y - 0.065)
    for spoke in range(4):
        a = math.tau * spoke / 4.0
        valve_spokes.append([
            (vc[0] - math.cos(a) * 0.30 * scale, vc[1] - math.sin(a) * 0.30 * scale),
            (vc[0] + math.cos(a) * 0.30 * scale, vc[1] + math.sin(a) * 0.30 * scale),
        ])
    wire("maint_b_valve_spokes", valve_spokes, mats["dim_orange"], 0.025 * scale, y - 0.07)

    chevrons = []
    for x0 in (-0.72, -0.24, 0.24, 0.72):
        z0 = -math.sin(phase) * inner - 0.58 * scale
        chevrons.append([(x0 - 0.19 * scale, z0 + 0.18 * scale),
                         (x0, z0), (x0 + 0.19 * scale, z0 + 0.18 * scale)])
    wire("maint_b_warning_chevrons", chevrons, mats["orange"], 0.038 * scale, y - 0.075)


def build_maint_ring_a():
    reset_scene()
    mats = make_materials()
    add_ring_a(mats)
    ortho_camera(STYLE["maintenance"]["ring_camera_width"])
    render_png("maint_ring_a", 1024, 1024, True,
               STYLE["maintenance"]["ring_glow_threshold"], STYLE["maintenance"]["ring_glow_size"])
    clear_ring_centre("maint_ring_a", STYLE["maintenance"]["ring_center_clear_fraction"])


def build_maint_ring_b():
    reset_scene()
    mats = make_materials()
    add_ring_b(mats)
    ortho_camera(STYLE["maintenance"]["ring_camera_width"])
    render_png("maint_ring_b", 1024, 1024, True,
               STYLE["maintenance"]["ring_glow_threshold"], STYLE["maintenance"]["ring_glow_size"])
    clear_ring_centre("maint_ring_b", STYLE["maintenance"]["ring_center_clear_fraction"])


def build_maint_far():
    reset_scene()
    mats = make_materials()
    cfg = STYLE["maintenance"]
    radius = cfg["ring_outer_radius"]
    inner = cfg["ring_inner_radius"]
    depth = cfg["vista_depth"]
    step = cfg["vista_ring_step"]
    count = cfg["vista_ring_count"]
    scene = bpy.context.scene
    scene.world.color = (0.002, 0.001, 0.010)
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
        rail_radius = inner + 0.32 if i % 2 else radius - 0.20
        line = [(ca * rail_radius, -0.2, sa * rail_radius),
                (ca * rail_radius, depth, sa * rail_radius)]
        if i in (2, 3, 5, 6):
            rails_orange.append(line)
        elif i % 2 == 0:
            rails_cyan.append(line)
        else:
            rails_magenta.append(line)
    wire("maint_vista_pipes_cyan", rails_cyan, mats["dim_cyan"], 0.040)
    wire("maint_vista_pipes_magenta", rails_magenta, mats["dim_magenta"], 0.038)
    wire("maint_vista_pipe_clamps", rails_orange, mats["dim_orange"], 0.028)

    grate_rungs = []
    for segment in range(count - 1):
        y0 = segment * step + 0.34
        for lane in (0, 2, 4, 6):
            a0 = angles[lane]
            a1 = angles[(lane + 1) % 8]
            grate_rungs.append([
                (math.cos(a0) * (inner + 0.34), y0, math.sin(a0) * (inner + 0.34)),
                (math.cos(a1) * (inner + 0.34), y0 + 0.34, math.sin(a1) * (inner + 0.34)),
            ])
    wire("maint_vista_grate_rungs", grate_rungs, mats["dim_violet"], 0.016)

    junctions = []
    for segment in range(2, count, 3):
        y0 = segment * step + 0.15
        for angle in (math.radians(40), math.radians(220), math.radians(320)):
            ca, sa = math.cos(angle), math.sin(angle)
            junctions.append([
                (ca * (inner + 0.18), y0, sa * (inner + 0.18)),
                (ca * (radius - 0.12), y0 + 0.18, sa * (radius - 0.12)),
            ])
    wire("maint_vista_pipe_junctions", junctions, mats["dim_orange"], 0.023)

    plate("maint_vanishing_core", circle_points(0.0, 0.0, 0.28, 40), mats["deep_panel"], depth + 1.6)
    wire("maint_vanishing_slit", [
        [(-0.52, 0.0), (0.52, 0.0)],
        [(0.0, -0.52), (0.0, 0.52)],
    ], mats["dim_orange"], 0.044, depth + 1.4)
    perspective_camera(cfg["vista_camera_y"], cfg["vista_camera_lens"])
    render_png("maint_far", 1024, 1024, False, 1.25, 5)


def build_hazard_vent():
    reset_scene()
    mats = make_materials()
    base = [(-1.36, -2.18), (1.36, -2.18), (0.92, -1.66), (-0.92, -1.66)]
    throat = [(-0.48, -1.78), (0.48, -1.78), (0.28, -1.18), (-0.28, -1.18)]
    plume_right = []
    plume_left = []
    for step in range(29):
        t = step / 28.0
        z = -1.42 + 3.56 * t
        width = 0.24 + 0.54 * t - 0.18 * t * t
        width += 0.09 * math.sin(4.7 * z) + 0.055 * math.sin(8.4 * z)
        width *= 1.0 - 0.28 * max(0.0, (t - 0.76) / 0.24)
        sway = 0.10 * math.sin(2.1 * z + 0.4)
        plume_right.append((sway + width, z))
        plume_left.append((sway - width * (0.92 + 0.08 * math.sin(3.0 * z)), z))
    plume = plume_right + list(reversed(plume_left))
    left_wisp = [(-0.30, -0.82), (-0.92, -0.30), (-1.24, 0.28), (-0.82, 0.58), (-0.48, -0.10)]
    right_wisp = [(0.30, -0.74), (0.96, -0.18), (1.18, 0.48), (0.76, 0.66), (0.44, -0.08)]
    plate("vent_base_fill", base, mats["deep_panel"], 0.06)
    plate("vent_throat_fill", throat, mats["pipe_dark"], 0.04)
    plate("vent_plume_core", plume, mats["steam"], 0.02)
    for i, (cx, cz, xr, zr) in enumerate(((-0.28, -0.34, 0.64, 0.72),
                                          (0.28, 0.30, 0.76, 0.78),
                                          (-0.20, 1.02, 0.62, 0.72))):
        plate("vent_steam_lobe_%d" % i, circle_points(cx, cz, zr, 32, xradius=xr), mats["steam_soft"], 0.025)
    plate("vent_plume_left", left_wisp, mats["steam_soft"], 0.03)
    plate("vent_plume_right", right_wisp, mats["steam_soft"], 0.03)
    wire("vent_base_outline", [closed(base)], mats["cyan"], 0.065, -0.02)
    wire("vent_plume_outline", [closed(plume)], mats["white"], 0.047, -0.04)
    wire("vent_wisp_edges", [closed(left_wisp), closed(right_wisp)], mats["dim_cyan"], 0.035, -0.045)
    grate_lines = []
    for x in (-0.88, -0.44, 0.0, 0.44, 0.88):
        grate_lines.append([(x, -2.08), (x * 0.66, -1.70)])
    wire("vent_grate_bars", grate_lines, mats["orange"], 0.043, -0.055)
    steam_lines = [
        [(-0.18, -1.28), (-0.34, -0.52), (-0.18, 0.20), (-0.36, 0.92), (-0.10, 1.62)],
        [(0.22, -1.22), (0.34, -0.48), (0.18, 0.26), (0.44, 0.92), (0.18, 1.48)],
        [(0.0, -1.18), (-0.06, -0.32), (0.08, 0.52), (0.02, 1.88)],
    ]
    wire("vent_steam_currents", steam_lines, mats["cyan"], 0.032, -0.06)
    ortho_camera(STYLE["maintenance"]["sprite_camera_width"])
    render_png("maint_hazard_vent", 512, 512, True,
               STYLE["maintenance"]["sprite_glow_threshold"], STYLE["maintenance"]["sprite_glow_size"])


def build_hazard_laser_grid():
    reset_scene()
    mats = make_materials()
    frame = [(-2.02, -1.72), (2.02, -1.72), (2.02, 1.72), (-2.02, 1.72)]
    inner = [(-1.72, -1.42), (1.72, -1.42), (1.72, 1.42), (-1.72, 1.42)]
    frame_bars = [
        [(-2.02, 1.42), (2.02, 1.42), (2.02, 1.72), (-2.02, 1.72)],
        [(-2.02, -1.72), (2.02, -1.72), (2.02, -1.42), (-2.02, -1.42)],
        [(-2.02, -1.42), (-1.72, -1.42), (-1.72, 1.42), (-2.02, 1.42)],
        [(1.72, -1.42), (2.02, -1.42), (2.02, 1.42), (1.72, 1.42)],
    ]
    for i, bar in enumerate(frame_bars):
        plate("laser_frame_bar_%d" % i, bar, mats["deep_panel"], 0.06)
    wire("laser_outer_frame", [closed(frame)], mats["dim_cyan"], 0.065, -0.01)
    wire("laser_inner_frame", [closed(inner)], mats["dim_violet"], 0.035, -0.025)

    verticals = []
    horizontals = []
    for x in (-1.05, 0.0, 1.05):
        verticals.append([(x, -1.52), (x, 1.52)])
    for z in (-0.82, 0.0, 0.82):
        horizontals.append([(-1.78, z), (1.78, z)])
    wire("laser_vertical_beams_glow", verticals, mats["magenta"], 0.072, -0.05)
    wire("laser_horizontal_beams_glow", horizontals, mats["orange"], 0.068, -0.055)
    wire("laser_vertical_beams_core", verticals, mats["white"], 0.022, -0.07)
    wire("laser_horizontal_beams_core", horizontals, mats["white"], 0.020, -0.075)

    nodes = []
    for x in (-1.05, 0.0, 1.05):
        for z in (-0.82, 0.0, 0.82):
            nodes.append(closed(circle_points(x, z, 0.105, 14)))
    wire("laser_crossing_nodes", nodes, mats["cyan"], 0.025, -0.085)

    emitter_blocks = []
    for x, z, sx, sz in ((-2.02, 0.0, 0.25, 0.46), (2.02, 0.0, 0.25, 0.46),
                         (0.0, -1.72, 0.46, 0.25), (0.0, 1.72, 0.46, 0.25)):
        block = [(x - sx, z - sz), (x + sx, z - sz), (x + sx, z + sz), (x - sx, z + sz)]
        emitter_blocks.append(block)
    for i, block in enumerate(emitter_blocks):
        plate("laser_emitter_fill_%d" % i, block, mats["panel"], 0.02)
        wire("laser_emitter_wire_%d" % i, [closed(block)], mats["orange"], 0.045, -0.09)
    ortho_camera(STYLE["maintenance"]["sprite_camera_width"])
    render_png("maint_hazard_laser_grid", 512, 512, True,
               STYLE["maintenance"]["sprite_glow_threshold"], STYLE["maintenance"]["sprite_glow_size"])


def resize_nearest(arr, width, height):
    ys = np.linspace(0, arr.shape[0] - 1, height).astype(np.int32)
    xs = np.linspace(0, arr.shape[1] - 1, width).astype(np.int32)
    return arr[ys][:, xs]


def resize_crop_nearest(arr, width, height):
    target_aspect = width / height
    source_aspect = arr.shape[1] / arr.shape[0]
    if source_aspect > target_aspect:
        crop_width = int(arr.shape[0] * target_aspect)
        x0 = (arr.shape[1] - crop_width) // 2
        arr = arr[:, x0:x0 + crop_width]
    elif source_aspect < target_aspect:
        crop_height = int(arr.shape[1] / target_aspect)
        y0 = (arr.shape[0] - crop_height) // 2
        arr = arr[y0:y0 + crop_height, :]
    return resize_nearest(arr, width, height)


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
    draw_rect(canvas, x - 5, y - 5, x + width + 5, y + height + 5, (0.003, 0.001, 0.012, 0.95))
    draw_rect(canvas, x - 3, y - 4, x + width + 3, y - 2, tuple(rgba(accent)[:3]) + (0.85,))
    draw_rect(canvas, x - 3, y + height + 2, x + width + 3, y + height + 4, tuple(rgba("magenta")[:3]) + (0.80,))


def thumbnail_from_path(path, width, height):
    return resize_nearest(image_array(path), width, height)


def thumbnail(filename, width, height):
    return thumbnail_from_path(output_path(filename), width, height)


def main_thumbnail(filename, width, height):
    return thumbnail_from_path(os.path.join(MAIN_TUNNEL_DIR, filename), width, height)


def maintenance_stack_mock(width, height):
    arr = np.zeros((height, width, 4), dtype=np.float32)
    top = np.array((0.012, 0.001, 0.034), dtype=np.float32)
    bottom = np.array((0.001, 0.0004, 0.007), dtype=np.float32)
    t = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    arr[..., :3] = bottom * (1.0 - t) + top * t
    arr[..., 3] = 1.0
    cx = width // 2
    cy = height // 2
    for index, scale in enumerate((0.20, 0.31, 0.46, 0.68, 0.94)):
        filename = "maint_ring_a" if index % 2 == 0 else "maint_ring_b"
        size = int(height * 1.34 * scale)
        composite(arr, resize_nearest(image_array(output_path(filename)), size, size),
                  cx - size // 2, cy - size // 2)
    return arr


def build_contact_sheet():
    width, height = STYLE["maintenance"]["sheet_size"]
    canvas = np.zeros((height, width, 4), dtype=np.float32)
    top = np.array((0.010, 0.001, 0.032), dtype=np.float32)
    bottom = np.array((0.001, 0.0004, 0.007), dtype=np.float32)
    t = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    canvas[..., :3] = bottom * (1.0 - t) + top * t
    canvas[..., 3] = 1.0
    for yy in range(0, height, 60):
        canvas[yy:yy + 1, :, :3] += np.array(rgba("cyan")[:3], dtype=np.float32) * 0.012
    for xx in range(0, width, 100):
        canvas[:, xx:xx + 1, :3] += np.array(rgba("magenta")[:3], dtype=np.float32) * 0.010

    # Main tunnel on the left, maintenance tunnel on the right: same framing, darker read.
    framed_panel(canvas, 34, 34, 730, 410, "cyan")
    composite(canvas, main_thumbnail("tunnel_far.png", 730, 410), 34, 34)
    framed_panel(canvas, 836, 34, 730, 410, "orange")
    composite(canvas, resize_crop_nearest(image_array(output_path("maint_far")), 730, 410), 836, 34)

    framed_panel(canvas, 34, 494, 350, 350, "cyan")
    composite(canvas, main_thumbnail("tunnel_ring_a.png", 350, 350), 34, 494)
    framed_panel(canvas, 414, 494, 350, 350, "cyan")
    composite(canvas, main_thumbnail("tunnel_ring_b.png", 350, 350), 414, 494)

    framed_panel(canvas, 836, 494, 238, 238, "orange")
    composite(canvas, thumbnail("maint_ring_a", 238, 238), 836, 494)
    framed_panel(canvas, 1104, 494, 238, 238, "orange")
    composite(canvas, thumbnail("maint_ring_b", 238, 238), 1104, 494)
    framed_panel(canvas, 1372, 494, 194, 194, "orange")
    composite(canvas, thumbnail("maint_hazard_vent", 194, 194), 1372, 494)
    framed_panel(canvas, 1372, 714, 194, 194, "orange")
    composite(canvas, thumbnail("maint_hazard_laser_grid", 194, 194), 1372, 714)

    framed_panel(canvas, 836, 762, 506, 146, "orange")
    composite(canvas, resize_nearest(maintenance_stack_mock(506, 292), 506, 146), 836, 762)
    canvas[height - 20:height - 17, :, :3] = np.array(rgba("cyan")[:3], dtype=np.float32) * 0.55
    canvas[17:20, :, :3] = np.array(rgba("magenta")[:3], dtype=np.float32) * 0.50
    write_image(os.path.join(OUT_DIR, "contact_sheet.png"), canvas)
    print("[rearview_maint_tunnel] wrote contact_sheet.png", flush=True)


BUILDERS = (
    build_maint_ring_a,
    build_maint_ring_b,
    build_maint_far,
    build_hazard_vent,
    build_hazard_laser_grid,
)


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    for builder in BUILDERS:
        builder()
    build_contact_sheet()
    print("[rearview_maint_tunnel] complete", flush=True)


if __name__ == "__main__":
    main()
