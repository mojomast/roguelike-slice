"""Procedural front-view Neon Reef miniboss sprites.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/rearview/miniboss/build.py

The reef guardian is original procedural art for this project's rear-camera
mode.  It uses deterministic geometry, no external assets and no network.
Set REARVIEW_OUT to redirect the generated PNGs.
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
if SHARED_DIR not in sys.path:
    sys.path.insert(0, SHARED_DIR)
import neon_style  # noqa: E402

OUT_DIR = os.environ.get("REARVIEW_OUT") or SCRIPT_DIR
SHIP_REAR_SOURCE = os.path.join(REPO_ROOT, "assets", "rearview", "ship", "ship_rear.png")

STYLE = copy.deepcopy(neon_style.STYLE)
STYLE["palette"].update({
    "panel": (0.012, 0.006, 0.040, 1.0),
    "deep_panel": (0.004, 0.002, 0.016, 1.0),
    "dim_cyan": (0.00, 0.20, 0.28, 1.0),
    "dim_magenta": (0.24, 0.003, 0.15, 1.0),
    "dim_violet": (0.10, 0.012, 0.26, 1.0),
    "hot_orange": (1.0, 0.36, 0.035, 1.0),
})
STYLE["miniboss"] = {
    "sprite_size": (1024, 1024),
    "weakpoint_size": (256, 256),
    "sheet_size": (1600, 900),
    "camera_width": 7.15,
    "camera_y": -18.0,
    "camera_target": (0.0, 0.0, 0.0),
    "samples": 4,
    "glow_threshold": 0.42,
    "glow_size": 6,
    "plate_count": 8,
    "halo_segments": 8,
    "halo_inner": 2.48,
    "halo_outer": 3.06,
    "halo_half_width": 0.335,
    "petal_mid_fraction": 0.56,
    "plate_depth": 0.12,
    "rim_radius": 0.040,
    "detail_radius": 0.021,
    "spoke_radius": 0.026,
    "node_radius": 0.060,
    "wire_y": -0.18,
    "fill_y": 0.02,
    "core_y": -0.28,
    "contact_grid_x": 96,
    "contact_grid_y": 54,
}

POSES = {
    "idle": {
        "petal_inner": 0.66,
        "petal_outer": 2.34,
        "petal_half_inner": 0.225,
        "petal_half_mid": 0.305,
        "petal_half_outer": 0.185,
        "halo_scale": 1.0,
        "halo_strength": 0.82,
        "core_radius": 0.54,
        "iris_radius": 0.29,
        "core_strength": 1.0,
        "charge_spokes": 0,
        "jaw_outer": 2.82,
        "jaw_open": 0.0,
    },
    "windup": {
        "petal_inner": 1.02,
        "petal_outer": 2.74,
        "petal_half_inner": 0.180,
        "petal_half_mid": 0.285,
        "petal_half_outer": 0.165,
        "halo_scale": 1.055,
        "halo_strength": 1.45,
        "core_radius": 0.82,
        "iris_radius": 0.47,
        "core_strength": 2.8,
        "charge_spokes": 8,
        "jaw_outer": 3.13,
        "jaw_open": 0.075,
    },
    "damaged": {
        "petal_inner": 0.76,
        "petal_outer": 2.40,
        "petal_half_inner": 0.215,
        "petal_half_mid": 0.295,
        "petal_half_outer": 0.175,
        "halo_scale": 0.985,
        "halo_strength": 0.62,
        "core_radius": 0.61,
        "iris_radius": 0.31,
        "core_strength": 0.74,
        "charge_spokes": 0,
        "jaw_outer": 2.78,
        "jaw_open": -0.025,
    },
}

DAMAGE_CRACKS = (
    ((-1.42, 1.05), (-1.18, 0.76), (-1.34, 0.43), (-1.02, 0.18)),
    ((-0.58, 1.76), (-0.42, 1.38), (-0.56, 1.08), (-0.28, 0.84)),
    ((0.76, -1.02), (0.54, -1.22), (0.74, -1.48), (0.42, -1.72)),
    ((-1.86, -0.28), (-1.52, -0.42), (-1.64, -0.72), (-1.26, -0.90)),
)


def rgba(name):
    return STYLE["palette"][name]


def output_path(filename):
    return os.path.join(OUT_DIR, filename)


def reset_scene():
    scene = bpy.context.scene
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for datablocks in (bpy.data.meshes, bpy.data.curves, bpy.data.cameras, bpy.data.lights, bpy.data.materials):
        for block in list(datablocks):
            datablocks.remove(block)
    scene.camera = None
    if scene.world is None:
        scene.world = bpy.data.worlds.new("reef_guardian_world")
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


def hull_material(name, base_name, glow_name, emission_strength, alpha, metallic=0.26):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = rgba(base_name)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = STYLE["materials"]["hull_roughness"]
    bsdf.inputs["Emission Color"].default_value = rgba(glow_name)
    bsdf.inputs["Emission Strength"].default_value = emission_strength
    bsdf.inputs["Alpha"].default_value = alpha
    if alpha < 1.0:
        mat.surface_render_method = "BLENDED"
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


def make_materials(pose_cfg, damaged=False):
    strength = pose_cfg["halo_strength"]
    core = pose_cfg["core_strength"]
    scar_strength = 5.5 if damaged else 2.0
    return {
        "plate": hull_material("guardian_plate", "panel", "hull_glow", 0.30, 0.93, 0.34),
        "plate_light": hull_material("guardian_plate_light", "hull", "violet", 0.34, 0.95, 0.28),
        "deep": hull_material("guardian_deep_core", "deep_panel", "dim_violet", 0.25, 0.98, 0.18),
        "haze_cyan": alpha_emission_material("haze_cyan", "dim_cyan", 0.24, 1.15 * strength),
        "haze_magenta": alpha_emission_material("haze_magenta", "dim_magenta", 0.22, 1.20 * strength),
        "cyan": emission_material("cyan_rim", "cyan", 6.4 * strength),
        "magenta": emission_material("magenta_rim", "magenta", 7.0 * strength),
        "violet": emission_material("violet_detail", "violet", 5.2 * strength),
        "orange": emission_material("orange_alarm", "orange", 7.0 * max(1.0, core)),
        "hot": emission_material("hot_core", "white", 9.5 * core),
        "hot_orange": emission_material("hot_orange_core", "hot_orange", 8.0 * core),
        "dim_cyan": emission_material("dim_cyan_detail", "dim_cyan", 2.2 * strength),
        "dim_magenta": emission_material("dim_magenta_detail", "dim_magenta", 2.4 * strength),
        "scar": emission_material("damage_scar", "hot_orange", scar_strength),
    }


def polar(angle, radius):
    return (math.cos(angle) * radius, math.sin(angle) * radius)


def closed(poly):
    return list(poly) + [poly[0]]


def circle(cx, cz, radius, count=64, xradius=None, start=0.0, end=math.tau):
    xr = radius if xradius is None else xradius
    steps = max(2, count)
    return [
        (cx + math.cos(start + (end - start) * i / (steps - 1)) * xr,
         cz + math.sin(start + (end - start) * i / (steps - 1)) * radius)
        for i in range(steps)
    ]


def radial_point(angle, radius, offset=0.0):
    return polar(angle + offset, radius)


def petal_points(angle, inner, outer, half_inner, half_mid, half_outer):
    mid = inner + (outer - inner) * STYLE["miniboss"]["petal_mid_fraction"]
    coords = [
        radial_point(angle, inner, -half_inner),
        radial_point(angle, mid, -half_mid),
        radial_point(angle, outer * 0.91, -half_outer),
        radial_point(angle, outer, -half_outer * 0.32),
        radial_point(angle, outer * 1.025, 0.0),
        radial_point(angle, outer, half_outer * 0.32),
        radial_point(angle, outer * 0.91, half_outer),
        radial_point(angle, mid, half_mid),
        radial_point(angle, inner, half_inner),
    ]
    return coords


def sector_points(angle, inner, outer, half_width, steps=9):
    outer_arc = [polar(angle - half_width + (2.0 * half_width) * i / (steps - 1), outer)
                 for i in range(steps)]
    inner_arc = [polar(angle + half_width - (2.0 * half_width) * i / (steps - 1), inner)
                 for i in range(steps)]
    return outer_arc + inner_arc


def tusk_points(angle, inner, outer, open_angle):
    a = angle + open_angle
    mid = (inner + outer) * 0.54
    return [
        radial_point(a, inner, -0.18),
        radial_point(a, mid, -0.16),
        radial_point(a, outer * 0.91, -0.065),
        radial_point(a, outer, 0.02),
        radial_point(a, outer * 0.84, 0.095),
        radial_point(a, mid, 0.13),
        radial_point(a, inner, 0.18),
    ]


def mesh_object(name, verts, faces, material):
    mesh = bpy.data.meshes.new(name + "_mesh")
    mesh.from_pydata(verts, [], faces)
    mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def plate(name, outline, material, y=0.0):
    return mesh_object(name, [(x, y, z) for x, z in outline], [tuple(range(len(outline)))], material)


def prism_xz(name, outline, ycentre, depth, material):
    n = len(outline)
    verts = [(x, ycentre - depth * 0.5, z) for x, z in outline]
    verts += [(x, ycentre + depth * 0.5, z) for x, z in outline]
    faces = [tuple(range(n - 1, -1, -1)), tuple(range(n, 2 * n))]
    faces += [(i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)]
    return mesh_object(name, verts, faces, material)


def wire(name, polylines, material, radius, y=None):
    if y is None:
        y = STYLE["miniboss"]["wire_y"]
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
                yy = y
            else:
                x, yy, z = co
            point.co = (x, yy, z, 1.0)
    curve.materials.append(material)
    obj = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(obj)
    return obj


def add_uv_sphere(name, location, scale, material, segments=20, rings=10):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=rings, location=location)
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(material)
    return obj


def add_halo(mats, cfg, damaged=False):
    mini = STYLE["miniboss"]
    scale = cfg["halo_scale"]
    inner = mini["halo_inner"] * scale
    outer = mini["halo_outer"] * scale
    segments = mini["halo_segments"]
    half = mini["halo_half_width"]
    for i in range(segments):
        angle = math.tau * i / segments
        if damaged and i == 2:
            angle += 0.08
            inner_i = inner + 0.11
            outer_i = outer - 0.18
        else:
            inner_i = inner
            outer_i = outer
        outline = sector_points(angle, inner_i, outer_i, half, 9)
        plate("halo_scale_plate_%02d" % i, outline,
              mats["haze_cyan"] if i % 2 == 0 else mats["haze_magenta"], 0.15)
        edge_mat = mats["cyan"] if i % 2 == 0 else mats["magenta"]
        wire("halo_scale_edge_%02d" % i, [closed(outline)], edge_mat, mini["rim_radius"] * 0.86, 0.08)
        node_x, node_z = polar(angle, outer_i + 0.02)
        node_mat = mats["orange"] if i in (1, 5) else mats["violet"]
        add_uv_sphere("halo_node_%02d" % i, (node_x, -0.12, node_z),
                      (mini["node_radius"], mini["node_radius"], mini["node_radius"]), node_mat, 16, 8)
    arcs_cyan = []
    arcs_magenta = []
    for i in range(segments):
        angle = math.tau * i / segments
        start = angle - half * 0.72
        end = angle + half * 0.72
        target = arcs_cyan if i % 2 == 0 else arcs_magenta
        target.append(circle(0.0, 0.0, inner - 0.10, 13, start=start, end=end))
    wire("halo_inner_arcs_cyan", arcs_cyan, mats["cyan"], mini["detail_radius"] * 1.2, -0.03)
    wire("halo_inner_arcs_magenta", arcs_magenta, mats["magenta"], mini["detail_radius"] * 1.2, -0.03)


def add_jaws(mats, cfg):
    for index, angle in enumerate((0.0, math.pi * 0.5, math.pi, math.pi * 1.5)):
        side_open = cfg["jaw_open"] if index % 2 == 0 else -cfg["jaw_open"]
        outline = tusk_points(angle, 1.42, cfg["jaw_outer"], side_open)
        prism_xz("reef_jaw_%d" % index, outline, 0.15, 0.13,
                 mats["plate_light"] if index % 2 == 0 else mats["plate"])
        wire("reef_jaw_edge_%d" % index, [closed(outline)],
             mats["orange"] if index % 2 == 0 else mats["violet"],
             STYLE["miniboss"]["rim_radius"] * 0.95, -0.01)
        spine = [radial_point(angle, 1.55), radial_point(angle + side_open * 0.5, cfg["jaw_outer"] * 0.82)]
        wire("reef_jaw_spine_%d" % index, [spine], mats["cyan"], STYLE["miniboss"]["detail_radius"], -0.08)


def add_petals(mats, cfg, pose):
    mini = STYLE["miniboss"]
    count = mini["plate_count"]
    for i in range(count):
        angle = math.tau * i / count
        inner = cfg["petal_inner"]
        outer = cfg["petal_outer"]
        half_inner = cfg["petal_half_inner"]
        half_mid = cfg["petal_half_mid"]
        half_outer = cfg["petal_half_outer"]
        if pose == "windup":
            angle += (0.025 if i % 2 == 0 else -0.025)
        if pose == "damaged":
            if i == 1:
                angle += 0.115
                inner += 0.20
                outer -= 0.26
                half_mid *= 0.72
            elif i == 5:
                angle -= 0.065
                outer -= 0.13
        outline = petal_points(angle, inner, outer, half_inner, half_mid, half_outer)
        prism_xz("armour_petal_%02d" % i, outline, mini["fill_y"], mini["plate_depth"],
                 mats["plate"] if i % 2 == 0 else mats["plate_light"])
        edge_mat = mats["cyan"] if i % 2 == 0 else mats["magenta"]
        if pose == "damaged" and i == 1:
            edge_mat = mats["dim_magenta"]
        wire("armour_petal_edge_%02d" % i, [closed(outline)], edge_mat, mini["rim_radius"], -0.12)
        mid = inner + (outer - inner) * mini["petal_mid_fraction"]
        veins = [
            [radial_point(angle, inner + 0.06), radial_point(angle, outer * 0.88)],
            [radial_point(angle, mid, -half_mid * 0.60), radial_point(angle, outer * 0.88, -half_outer * 0.25)],
            [radial_point(angle, mid, half_mid * 0.60), radial_point(angle, outer * 0.88, half_outer * 0.25)],
        ]
        vein_mat = mats["dim_cyan"] if i % 2 == 0 else mats["dim_magenta"]
        wire("armour_petal_veins_%02d" % i, veins, vein_mat, mini["detail_radius"], -0.16)
        if pose == "windup":
            hot_line = [radial_point(angle, inner - 0.06), radial_point(angle, inner + 0.34)]
            wire("windup_open_edge_%02d" % i, [hot_line], mats["hot_orange"], mini["detail_radius"] * 1.35, -0.23)


def add_core(mats, cfg, pose):
    mini = STYLE["miniboss"]
    core_r = cfg["core_radius"]
    iris_r = cfg["iris_radius"]
    plate("core_shadow", circle(0.0, 0.0, core_r * 1.08, 64), mats["deep"], mini["core_y"] + 0.10)
    if pose == "windup":
        plate("windup_core_fire", circle(0.0, 0.0, iris_r, 64), mats["hot_orange"], mini["core_y"])
        plate("windup_core_heart", circle(0.0, 0.0, iris_r * 0.52, 48), mats["hot"], mini["core_y"] - 0.04)
        wire("windup_iris_rings", [
            closed(circle(0.0, 0.0, core_r, 64)),
            closed(circle(0.0, 0.0, core_r * 0.75, 56)),
        ], mats["orange"], mini["rim_radius"] * 1.2, mini["core_y"] - 0.08)
        spokes = []
        for i in range(cfg["charge_spokes"]):
            a = math.tau * i / cfg["charge_spokes"] + math.pi / 8.0
            spokes.append([radial_point(a, iris_r * 0.55), radial_point(a, cfg["petal_inner"] + 0.24)])
        wire("windup_charge_spokes", spokes, mats["hot"], mini["spoke_radius"] * 1.55, mini["core_y"] - 0.12)
        outer_ticks = []
        for i in range(16):
            a = math.tau * i / 16.0
            outer_ticks.append([radial_point(a, core_r * 1.08), radial_point(a, core_r * 1.30)])
        wire("windup_warning_ticks", outer_ticks, mats["orange"], mini["detail_radius"] * 1.4, mini["core_y"] - 0.13)
    elif pose == "damaged":
        plate("damaged_core_ember", circle(0.0, 0.0, iris_r * 0.92, 48), mats["hot_orange"], mini["core_y"])
        plate("damaged_core_eye", circle(0.0, 0.0, iris_r * 0.44, 40), mats["hot"], mini["core_y"] - 0.04)
        broken_arcs = [
            circle(0.0, 0.0, core_r, 25, start=math.radians(-160), end=math.radians(36)),
            circle(0.0, 0.0, core_r, 18, start=math.radians(58), end=math.radians(142)),
            circle(0.0, 0.0, core_r * 0.72, 22, start=math.radians(172), end=math.radians(344)),
        ]
        wire("damaged_broken_iris", broken_arcs, mats["orange"], mini["rim_radius"] * 1.05, mini["core_y"] - 0.08)
    else:
        plate("idle_core_lens", circle(0.0, 0.0, iris_r, 56), mats["cyan"], mini["core_y"])
        plate("idle_core_eye", circle(0.0, 0.0, iris_r * 0.48, 40), mats["hot"], mini["core_y"] - 0.04)
        wire("idle_iris_rings", [
            closed(circle(0.0, 0.0, core_r, 64)),
            closed(circle(0.0, 0.0, core_r * 0.73, 56)),
        ], mats["magenta"], mini["rim_radius"], mini["core_y"] - 0.08)
    cross = [
        [(-core_r * 1.35, 0.0), (-core_r * 1.10, 0.0)],
        [(core_r * 1.10, 0.0), (core_r * 1.35, 0.0)],
        [(0.0, -core_r * 1.35), (0.0, -core_r * 1.10)],
        [(0.0, core_r * 1.10), (0.0, core_r * 1.35)],
    ]
    wire("core_registration_ticks", cross, mats["violet"], mini["detail_radius"], mini["core_y"] - 0.10)


def add_damage_details(mats):
    mini = STYLE["miniboss"]
    dark_lines = []
    hot_lines = []
    for crack in DAMAGE_CRACKS:
        dark_lines.append([(x * 1.015, z * 1.015) for x, z in crack])
        hot_lines.append(list(crack))
    wire("damage_dark_fractures", dark_lines, mats["deep"], mini["rim_radius"] * 1.45, -0.31)
    wire("damage_hot_fractures", hot_lines, mats["scar"], mini["detail_radius"] * 0.88, -0.36)
    shards = [
        [(1.63, 1.16), (1.93, 1.28), (1.79, 1.55), (1.51, 1.39)],
        [(1.98, 0.78), (2.24, 0.92), (2.10, 1.12), (1.86, 1.01)],
        [(-0.20, -2.20), (0.08, -2.42), (0.26, -2.18), (0.03, -2.02)],
    ]
    for index, shard in enumerate(shards):
        plate("broken_plate_shard_%d" % index, shard, mats["plate_light"], -0.05)
        wire("broken_plate_shard_edge_%d" % index, [closed(shard)], mats["dim_magenta"],
             mini["detail_radius"] * 1.2, -0.15)


def add_lights():
    for index, (x, z, energy) in enumerate(((-3.4, 3.8, 390.0), (3.4, 2.6, 330.0), (0.0, -3.8, 210.0))):
        data = bpy.data.lights.new("front_softbox_%d" % index, "AREA")
        data.energy = energy
        data.shape = "DISK"
        data.size = 4.2
        obj = bpy.data.objects.new("front_softbox_%d" % index, data)
        bpy.context.collection.objects.link(obj)
        obj.location = (x, -5.8, z)
        direction = Vector((0.0, 0.0, 0.0)) - obj.location
        obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()


def ortho_camera():
    scene = bpy.context.scene
    mini = STYLE["miniboss"]
    data = bpy.data.cameras.new("reef_guardian_camera")
    data.type = "ORTHO"
    data.ortho_scale = mini["camera_width"]
    data.clip_start = 0.01
    data.clip_end = 100.0
    cam = bpy.data.objects.new("reef_guardian_camera", data)
    bpy.context.collection.objects.link(cam)
    cam.location = (0.0, mini["camera_y"], 0.0)
    direction = Vector(mini["camera_target"]) - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam
    return cam


def configure_render(filename, width, height):
    scene = bpy.context.scene
    mini = STYLE["miniboss"]
    scene.render.engine = STYLE["render"]["engine"]
    if hasattr(scene, "eevee") and hasattr(scene.eevee, "taa_render_samples"):
        scene.eevee.taa_render_samples = mini["samples"]
    scene.render.resolution_x = width
    scene.render.resolution_y = height
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    scene.render.film_transparent = True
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
    glare.inputs["Threshold"].default_value = mini["glow_threshold"]
    glare.size = mini["glow_size"]
    glare.mix = -0.16
    comp = nodes.new("CompositorNodeComposite")
    scene.node_tree.links.new(layers.outputs["Image"], glare.inputs["Image"])
    scene.node_tree.links.new(glare.outputs["Image"], comp.inputs["Image"])


def render_pose(pose):
    reset_scene()
    cfg = POSES[pose]
    mats = make_materials(cfg, pose == "damaged")
    add_halo(mats, cfg, pose == "damaged")
    add_jaws(mats, cfg)
    add_petals(mats, cfg, pose)
    add_core(mats, cfg, pose)
    if pose == "damaged":
        add_damage_details(mats)
    add_lights()
    ortho_camera()
    width, height = STYLE["miniboss"]["sprite_size"]
    filename = "miniboss_" + pose + ".png"
    configure_render(filename, width, height)
    print("[rearview_miniboss] rendering " + filename, flush=True)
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


def build_weakpoint_overlay():
    width, height = STYLE["miniboss"]["weakpoint_size"]
    yy, xx = np.mgrid[0:height, 0:width].astype(np.float32)
    nx = (xx - (width - 1) * 0.5) / (width * 0.5)
    ny = (yy - (height - 1) * 0.5) / (height * 0.5)
    radius = np.sqrt(nx * nx + ny * ny)
    angle = np.arctan2(ny, nx)
    core = np.clip(1.0 - radius / 0.16, 0.0, 1.0) ** 1.3
    inner_ring = np.exp(-((radius - 0.34) / 0.045) ** 2)
    outer_ring = np.exp(-((radius - 0.66) / 0.035) ** 2)
    cardinal = np.maximum(np.exp(-(np.abs(nx) / 0.035) ** 2), np.exp(-(np.abs(ny) / 0.035) ** 2))
    tick_band = np.logical_and(radius > 0.50, radius < 0.84).astype(np.float32)
    diagonal_gap = (np.abs(np.mod(angle + math.pi * 0.25, math.pi * 0.5) - math.pi * 0.25) > 0.13).astype(np.float32)
    ticks = cardinal * tick_band * diagonal_gap
    alpha = np.clip(core + inner_ring * 0.92 + outer_ring * 0.88 + ticks * 0.70, 0.0, 1.0)
    arr = np.zeros((height, width, 4), dtype=np.float32)
    cyan = np.array(rgba("cyan")[:3], dtype=np.float32)
    magenta = np.array(rgba("magenta")[:3], dtype=np.float32)
    orange = np.array(rgba("hot_orange")[:3], dtype=np.float32)
    white = np.array(rgba("white")[:3], dtype=np.float32)
    arr[..., :3] = (cyan * inner_ring[..., None] + magenta * outer_ring[..., None] +
                    orange * ticks[..., None] + white * core[..., None])
    arr[..., 3] = alpha
    write_image(output_path("miniboss_weakpoint.png"), arr)
    print("[rearview_miniboss] wrote miniboss_weakpoint.png", flush=True)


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
    draw_rect(canvas, x - 3, y - 4, x + width + 3, y - 2, tuple(rgba("magenta")[:3]) + (0.88,))
    draw_rect(canvas, x - 3, y + height + 2, x + width + 3, y + height + 4, tuple(rgba("cyan")[:3]) + (0.88,))


def thumbnail_from_output(filename, width, height):
    return resize_nearest(image_array(output_path(filename)), width, height)


def thumbnail_from_path(path, width, height):
    return resize_nearest(image_array(path), width, height)


def build_contact_sheet():
    width, height = STYLE["miniboss"]["sheet_size"]
    canvas = np.zeros((height, width, 4), dtype=np.float32)
    top = np.array((0.015, 0.001, 0.046), dtype=np.float32)
    bottom = np.array((0.002, 0.0005, 0.010), dtype=np.float32)
    t = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    canvas[..., :3] = bottom * (1.0 - t) + top * t
    canvas[..., 3] = 1.0
    grid_x = STYLE["miniboss"]["contact_grid_x"]
    grid_y = STYLE["miniboss"]["contact_grid_y"]
    for yy in range(0, height, grid_y):
        canvas[yy:yy + 1, :, :3] += np.array(rgba("cyan")[:3], dtype=np.float32) * 0.018
    for xx in range(0, width, grid_x):
        canvas[:, xx:xx + 1, :3] += np.array(rgba("magenta")[:3], dtype=np.float32) * 0.014

    positions = ((34, 42), (414, 42), (794, 42))
    filenames = ("miniboss_idle.png", "miniboss_windup.png", "miniboss_damaged.png")
    ship_thumb = thumbnail_from_path(SHIP_REAR_SOURCE, 96, 96) if os.path.isfile(SHIP_REAR_SOURCE) else None
    for index, (filename, (x, y)) in enumerate(zip(filenames, positions)):
        framed_panel(canvas, x, y, 340, 340)
        composite(canvas, thumbnail_from_output(filename, 340, 340), x, y)
        if ship_thumb is not None:
            draw_rect(canvas, x + 244, y + 248, x + 330, y + 334, (0.002, 0.0005, 0.012, 0.72))
            composite(canvas, ship_thumb, x + 239, y + 243)
            draw_rect(canvas, x + 250, y + 322, x + 326, y + 324, tuple(rgba("orange")[:3]) + (0.85,))

    framed_panel(canvas, 1174, 42, 340, 340)
    idle_small = thumbnail_from_output("miniboss_idle.png", 292, 292)
    wind_small = thumbnail_from_output("miniboss_windup.png", 292, 292)
    composite(canvas, idle_small, 1198, 66)
    composite(canvas, wind_small, 1198, 66)
    if ship_thumb is not None:
        ship_large = resize_nearest(image_array(SHIP_REAR_SOURCE), 138, 138)
        composite(canvas, ship_large, 1294, 230)
    draw_rect(canvas, 1174, 382, 1514, 384, tuple(rgba("orange")[:3]) + (0.85,))

    framed_panel(canvas, 34, 500, 250, 250)
    composite(canvas, thumbnail_from_output("miniboss_weakpoint.png", 250, 250), 34, 500)
    framed_panel(canvas, 324, 500, 1190, 310)
    comparison = np.zeros((310, 1190, 4), dtype=np.float32)
    comparison[..., 3] = 0.0
    scale_positions = (20, 330, 640)
    for xpos, filename in zip(scale_positions, filenames):
        thumb = thumbnail_from_output(filename, 280, 280)
        composite(comparison, thumb, xpos + 5, 15)
    if ship_thumb is not None:
        ship_scale = resize_nearest(image_array(SHIP_REAR_SOURCE), 150, 150)
        composite(comparison, ship_scale, 985, 82)
        draw_rect(comparison, 940, 232, 1165, 236, tuple(rgba("cyan")[:3]) + (0.75,))
    composite(canvas, comparison, 324, 500)
    canvas[height - 20:height - 17, :, :3] = np.array(rgba("cyan")[:3], dtype=np.float32) * 0.60
    canvas[17:20, :, :3] = np.array(rgba("magenta")[:3], dtype=np.float32) * 0.55
    write_image(output_path("contact_sheet.png"), canvas)
    print("[rearview_miniboss] wrote contact_sheet.png", flush=True)


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    for pose in ("idle", "windup", "damaged"):
        render_pose(pose)
    build_weakpoint_overlay()
    build_contact_sheet()
    print("[rearview_miniboss] complete", flush=True)


if __name__ == "__main__":
    main()
