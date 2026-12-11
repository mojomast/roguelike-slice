"""Procedural level 1 parallax backgrounds in the shared neon synthwave style.

Run from the repository root:
    blender -b -P assets/level1/backgrounds/build.py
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
STYLE.update({
    "area_palette": {
        "sky_a_top": (0.006, 0.001, 0.030, 1.0),
        "sky_a_mid": (0.055, 0.006, 0.190, 1.0),
        "sky_a_bottom": (0.210, 0.012, 0.255, 1.0),
        "sky_b_top": (0.006, 0.001, 0.012, 1.0),
        "sky_b_mid": (0.105, 0.002, 0.055, 1.0),
        "sky_b_bottom": (0.310, 0.008, 0.095, 1.0),
        "deep_red": (0.55, 0.005, 0.035, 1.0),
        "dim_cyan": (0.00, 0.20, 0.27, 1.0),
        "dim_magenta": (0.25, 0.004, 0.16, 1.0),
        "silhouette": (0.006, 0.002, 0.018, 1.0),
        "storm_shadow": (0.018, 0.001, 0.020, 1.0),
    },
    "layers": {
        "width": 20.0,
        "height": 11.25,
        "backing_padding": 0.30,
        "backing_y": 1.60,
        "fill_y": 0.24,
        "wire_y": -0.08,
        "detail_y": -0.14,
        "foreground_y": -0.22,
        "thin_line_scale": 0.42,
        "detail_line_scale": 0.68,
        "bold_line_scale": 1.28,
        "sun_line_scale": 1.05,
        "sun_band_strength": 2.8,
        "dim_wire_strength_scale": 0.24,
        "data_grid_strength": 0.48,
        "storm_cloud_strength": 1.20,
        "far_fill_alpha": 0.52,
        "broken_fill_alpha": 0.66,
        "ridge_steps": 128,
        "star_count": 72,
    },
    "stage_a": {
        "ridge_back": {"phase": 0.30, "amplitude": 1.22, "lift": 0.20},
        "ridge_front": {"phase": 2.10, "amplitude": 0.88, "lift": -0.14},
        "ridge_bottom": -5.65,
        "sun_gap_ratio": 0.060,
        "sun_band_thickness": 0.070,
        "city_bridge_step": 4,
        "city_base": -4.72,
        "city_towers": (
            (-9.15, 0.55, 1.80, 0.46), (-8.25, 0.72, 2.62, 0.78),
            (-7.25, 0.48, 1.65, 0.38), (-6.45, 0.66, 3.05, 0.92),
            (-5.35, 0.85, 2.15, 0.54), (-4.25, 0.52, 2.75, 0.70),
            (-3.30, 0.70, 1.90, 0.44), (-2.25, 0.60, 3.35, 0.96),
            (-1.20, 0.88, 2.25, 0.58), (-0.10, 0.54, 1.70, 0.36),
            (0.85, 0.68, 2.90, 0.82), (1.95, 0.82, 2.05, 0.50),
            (3.05, 0.58, 3.15, 0.88), (4.05, 0.72, 1.85, 0.42),
            (5.10, 0.60, 2.55, 0.66), (6.10, 0.90, 2.20, 0.54),
            (7.25, 0.55, 3.00, 0.84), (8.20, 0.70, 1.95, 0.46),
            (9.05, 0.48, 2.65, 0.72),
        ),
        "city_window_rows": 4,
        "near_cell": 4.0,
        "near_rail_zs": (-5.18, -4.72, -4.22),
        "pylon_base": -5.35,
        "pylon_top": -2.72,
        "floor_line_count": 5,
    },
    "stage_b": {
        "grid_step_x": 1.25,
        "grid_step_z": 0.75,
        "storm_lines": 7,
        "cloud_steps": 128,
        "mega_cell": 5.0,
        "mega_base": -4.85,
        "mega_arch_center": 2.50,
        "mega_arch_radius": 2.20,
        "tower_base": -4.86,
        "warning_radius": 0.105,
        "industrial_towers": (
            (-9.20, 0.58, 2.70, 0.92), (-8.28, 0.76, 3.55, 1.18),
            (-7.12, 0.52, 2.20, 0.66), (-6.22, 0.84, 3.95, 1.26),
            (-5.02, 0.62, 2.85, 0.84), (-4.05, 0.72, 3.35, 1.02),
            (-2.92, 0.90, 2.35, 0.70), (-1.85, 0.56, 3.75, 1.22),
            (-0.72, 0.78, 2.60, 0.80), (0.42, 0.62, 3.30, 1.08),
            (1.55, 0.88, 2.15, 0.62), (2.72, 0.58, 3.85, 1.24),
            (3.88, 0.74, 2.75, 0.88), (5.02, 0.64, 3.45, 1.10),
            (6.18, 0.92, 2.40, 0.72), (7.35, 0.60, 3.65, 1.18),
            (8.42, 0.78, 2.90, 0.94), (9.22, 0.48, 3.25, 1.02),
        ),
        "near_cell": 4.0,
        "girder_zs": (-5.18, -4.42),
        "cable_cycles": (2, 3, 4),
        "hanger_top": 5.65,
    },
    "sheet": {
        "margin": 28,
        "gap": 18,
        "panel_pad": 6,
        "thumb_width": 372,
        "thumb_height": 209,
        "top_y": 646,
        "second_y": 404,
        "composite_y": 20,
    },
})


def rgba(name):
    return STYLE["palette"][name]


def area_rgba(name):
    return STYLE["area_palette"][name]


def mix_rgba(a, b, t):
    return tuple(a[i] * (1.0 - t) + b[i] * t for i in range(4))


def reset_scene():
    scene = bpy.context.scene
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for datablocks in (bpy.data.meshes, bpy.data.curves, bpy.data.cameras, bpy.data.materials):
        for block in list(datablocks):
            datablocks.remove(block)
    scene.camera = None
    if scene.world:
        scene.world.color = rgba("void")[:3]
    return scene


def emission_material(name, rgba_color, strength=None):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    emit = nodes.new("ShaderNodeEmission")
    emit.inputs["Color"].default_value = rgba_color
    emit.inputs["Strength"].default_value = strength or STYLE["materials"]["wire_strength"]
    mat.node_tree.links.new(emit.outputs["Emission"], out.inputs["Surface"])
    return mat


def alpha_emission_material(name, rgba_color, alpha, strength=None):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    transparent = nodes.new("ShaderNodeBsdfTransparent")
    emit = nodes.new("ShaderNodeEmission")
    emit.inputs["Color"].default_value = rgba_color
    emit.inputs["Strength"].default_value = strength or STYLE["materials"]["fill_strength"]
    mix = nodes.new("ShaderNodeMixShader")
    mix.inputs[0].default_value = alpha
    mat.node_tree.links.new(transparent.outputs[0], mix.inputs[1])
    mat.node_tree.links.new(emit.outputs["Emission"], mix.inputs[2])
    mat.node_tree.links.new(mix.outputs[0], out.inputs["Surface"])
    mat.surface_render_method = "BLENDED"
    return mat


def gradient_material(name, bottom, middle, top, strength=1.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    emit = nodes.new("ShaderNodeEmission")
    emit.inputs["Strength"].default_value = strength
    tex = nodes.new("ShaderNodeTexCoord")
    separate = nodes.new("ShaderNodeSeparateXYZ")
    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.0
    ramp.color_ramp.elements[0].color = bottom
    ramp.color_ramp.elements[1].position = 1.0
    ramp.color_ramp.elements[1].color = top
    mid = ramp.color_ramp.elements.new(0.52)
    mid.color = middle
    mat.node_tree.links.new(tex.outputs["Generated"], separate.inputs["Vector"])
    mat.node_tree.links.new(separate.outputs["Z"], ramp.inputs["Fac"])
    mat.node_tree.links.new(ramp.outputs["Color"], emit.inputs["Color"])
    mat.node_tree.links.new(emit.outputs["Emission"], out.inputs["Surface"])
    return mat


def make_materials():
    strengths = STYLE["materials"]["background_strengths"]
    return {
        "cyan": emission_material("cyan_wire", rgba("cyan"), strengths["cyan"]),
        "magenta": emission_material("magenta_wire", rgba("magenta"), strengths["magenta"]),
        "violet": emission_material("violet_wire", rgba("violet"), strengths["violet"]),
        "orange": emission_material("orange_wire", rgba("orange"), strengths["orange"]),
        "white": emission_material("white_wire", rgba("white"), strengths["white"]),
        "red": emission_material("red_wire", area_rgba("deep_red"), strengths["orange"]),
        "dim_cyan": emission_material(
            "dim_cyan_wire", area_rgba("dim_cyan"),
            strengths["cyan"] * STYLE["layers"]["dim_wire_strength_scale"]),
        "dim_magenta": emission_material(
            "dim_magenta_wire", area_rgba("dim_magenta"),
            strengths["magenta"] * STYLE["layers"]["dim_wire_strength_scale"] * 1.6),
        "data_grid": emission_material(
            "data_grid_wire", area_rgba("dim_cyan"), STYLE["layers"]["data_grid_strength"]),
        "storm_cloud": emission_material(
            "storm_cloud_wire", area_rgba("dim_magenta"), STYLE["layers"]["storm_cloud_strength"]),
        "silhouette": emission_material("silhouette_fill", area_rgba("silhouette"), 0.75),
        "storm_fill": emission_material("storm_fill", area_rgba("storm_shadow"), 0.70),
        "far_fill": alpha_emission_material(
            "far_fill", area_rgba("silhouette"), STYLE["layers"]["far_fill_alpha"], 0.60),
        "broken_fill": alpha_emission_material(
            "broken_fill", area_rgba("storm_shadow"), STYLE["layers"]["broken_fill_alpha"], 0.65),
    }


def closed(poly):
    return list(poly) + [poly[0]]


def circle(cx, cz, radius, count=48, xradius=None, start=0.0, end=math.tau):
    xr = xradius if xradius is not None else radius
    return [(cx + math.cos(start + (end - start) * i / (count - 1)) * xr,
             cz + math.sin(start + (end - start) * i / (count - 1)) * radius)
            for i in range(count)]


def rect(x0, x1, z0, z1):
    return [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]


def plate(name, outline, material, y=0.0):
    mesh = bpy.data.meshes.new(name + "_mesh")
    mesh.from_pydata([(x, y, z) for x, z in outline], [], [tuple(range(len(outline)))])
    mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def wire(name, polylines, material, radius=None, y=None):
    curve = bpy.data.curves.new(name + "_curve", "CURVE")
    curve.dimensions = "3D"
    curve.resolution_u = 1
    curve.bevel_depth = radius if radius is not None else STYLE["materials"]["background_wire_radius"]
    curve.bevel_resolution = STYLE["materials"]["bevel_resolution"]
    yy = STYLE["layers"]["wire_y"] if y is None else y
    for poly in polylines:
        if len(poly) < 2:
            continue
        spline = curve.splines.new("POLY")
        spline.points.add(len(poly) - 1)
        for point, co in zip(spline.points, poly):
            x, z = co
            point.co = (x, yy, z, 1.0)
    curve.materials.append(material)
    obj = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(obj)
    return obj


def side_camera(width, height):
    scene = bpy.context.scene
    data = bpy.data.cameras.new("side_camera")
    data.type = "ORTHO"
    data.ortho_scale = width
    data.clip_start = 0.01
    data.clip_end = 100.0
    cam = bpy.data.objects.new("side_camera", data)
    bpy.context.collection.objects.link(cam)
    cam.location = (0.0, -STYLE["camera"]["distance"], 0.0)
    direction = Vector((0.0, 0.0, 0.0)) - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam
    return cam


def add_background_camera():
    side_camera(STYLE["layers"]["width"], STYLE["layers"]["height"])


def scene_path(name):
    return os.path.join(OUT_DIR, level1_assets.filename(name))


def configure_render(name):
    scene = bpy.context.scene
    width, height = level1_assets.AREAS["backgrounds"][name]["size"]
    scene.render.engine = STYLE["render"]["engine"]
    scene.eevee.taa_render_samples = min(8, STYLE["render"]["samples"])
    scene.render.resolution_x = width
    scene.render.resolution_y = height
    scene.render.resolution_percentage = int(
        STYLE["render"]["resolution_percentage"] * STYLE["render_scale"])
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
    print("[level1_backgrounds] rendering " + name, flush=True)
    bpy.ops.render.render(write_still=True)
    force_tile_edges(scene_path(name))


def periodic_lines(lines, width):
    result = []
    for line in lines:
        for shift in (-width, 0.0, width):
            result.append([(x + shift, z) for x, z in line])
    return result


def add_periodic_wire(name, lines, material, radius, y=None):
    return wire(name, periodic_lines(lines, STYLE["layers"]["width"]), material, radius, y)


def backing_plane(stage):
    cfg = STYLE["layers"]
    width = cfg["width"] + cfg["backing_padding"]
    height = cfg["height"] + cfg["backing_padding"]
    if stage == "a":
        mat = gradient_material(
            "stage_a_sky_gradient", area_rgba("sky_a_bottom"), area_rgba("sky_a_mid"), area_rgba("sky_a_top"), 1.15)
    else:
        mat = gradient_material(
            "stage_b_sky_gradient", area_rgba("sky_b_bottom"), area_rgba("sky_b_mid"), area_rgba("sky_b_top"), 1.10)
    plate("sky_backing", rect(-width / 2, width / 2, -height / 2, height / 2), mat, cfg["backing_y"])


def ridge_hash(index, seed):
    value = math.sin(index * 12.9898 + seed * 78.233) * 43758.5453
    return value - math.floor(value)


def mountain_line(width, horizon, phase, amplitude, steps):
    xs = np.linspace(-width * 0.5, width * 0.5, steps + 1)
    control_count = max(12, steps // 4)
    pts = []
    for x in xs:
        u = math.tau * x / width
        position = (x + width * 0.5) / width * control_count
        cell = int(math.floor(position))
        fraction = position - cell
        h0 = ridge_hash(cell % control_count, phase)
        h1 = ridge_hash((cell + 1) % control_count, phase)
        peak = h0 * (1.0 - fraction) + h1 * fraction
        detail = 0.045 * math.sin(u * 23.0 + phase)
        z = horizon + amplitude * (0.10 + peak * 1.18 + detail)
        pts.append((float(x), z))
    return pts


def sun_band(cx, cz, radius, zcenter, halfheight):
    zlo = max(cz - radius, zcenter - halfheight)
    zhi = min(cz + radius, zcenter + halfheight)
    if zlo >= zhi:
        return None
    xlo = math.sqrt(max(0.0, radius * radius - (zlo - cz) ** 2))
    xhi = math.sqrt(max(0.0, radius * radius - (zhi - cz) ** 2))
    return [(cx - xlo, zlo), (cx + xlo, zlo), (cx + xhi, zhi), (cx - xhi, zhi)]


def build_bg_l1a_sky():
    reset_scene()
    mats = make_materials()
    cfg = STYLE["layers"]
    bg = STYLE["background"]
    width = cfg["width"]
    backing_plane("a")
    stars = []
    for i in range(cfg["star_count"]):
        x = -width * 0.5 + ((i * 7.137) % width)
        z = 0.55 + ((i * 3.719) % 4.65)
        size = 0.018 + (i % 4) * 0.009
        stars.append([(x - size, z), (x + size, z)])
        if i % 3 == 0:
            stars.append([(x, z - size), (x, z + size)])
    add_periodic_wire("a_stars", stars, mats["white"],
                      STYLE["materials"]["background_wire_radius"] * cfg["thin_line_scale"], cfg["detail_y"])
    sun_x, sun_z = bg["sun_center"]
    sun_r = bg["sun_radius"]
    count = bg["sun_band_count"]
    for i in range(count):
        fraction = i / max(1, count - 1)
        zrel = -sun_r * 0.82 + fraction * sun_r * 1.64
        halfheight = sun_r * (STYLE["stage_a"]["sun_band_thickness"] + fraction * 0.022)
        band = sun_band(sun_x, sun_z, sun_r, sun_z + zrel, halfheight)
        if band:
            color = mix_rgba(rgba("orange"), rgba("magenta"), fraction)
            mat = emission_material("sun_band_%02d" % i, color, cfg["sun_band_strength"])
            plate("sun_band", band, mat, 0.12)
    wire("sun_rim", [circle(sun_x, sun_z, sun_r, 96)], mats["magenta"],
         STYLE["materials"]["background_wire_radius"] * cfg["sun_line_scale"], cfg["wire_y"])
    horizon = bg["horizon_z"]
    glow_lines = [[(-width / 2, horizon + dz), (width / 2, horizon + dz)] for dz in (0.0, 0.16, 0.34)]
    add_periodic_wire("a_horizon_glow", glow_lines, mats["violet"],
                      STYLE["materials"]["background_wire_radius"] * cfg["detail_line_scale"], cfg["wire_y"])
    add_background_camera()
    render_asset("bg_l1a_sky")


def build_bg_l1a_far():
    reset_scene()
    mats = make_materials()
    cfg = STYLE["layers"]
    bg = STYLE["background"]
    width = cfg["width"]
    horizon = bg["horizon_z"]
    spec = STYLE["stage_a"]
    back = mountain_line(width, horizon + spec["ridge_back"]["lift"], spec["ridge_back"]["phase"],
                         spec["ridge_back"]["amplitude"], cfg["ridge_steps"])
    front = mountain_line(width, horizon + spec["ridge_front"]["lift"], spec["ridge_front"]["phase"],
                          spec["ridge_front"]["amplitude"], cfg["ridge_steps"])
    bottom = spec["ridge_bottom"]
    plate("back_ridge_fill", back + [(width / 2, bottom), (-width / 2, bottom)], mats["far_fill"], cfg["fill_y"])
    plate("front_ridge_fill", front + [(width / 2, bottom), (-width / 2, bottom)], mats["far_fill"], cfg["fill_y"] - 0.03)
    radius = STYLE["materials"]["background_wire_radius"]
    add_periodic_wire("back_ridge_wire", [back], mats["violet"], radius * 0.86, cfg["wire_y"])
    add_periodic_wire("front_ridge_wire", [front], mats["cyan"], radius * cfg["bold_line_scale"], cfg["detail_y"])
    echo = [[(x, z - 0.16 - 0.08 * math.sin(math.tau * 5.0 * x / width)) for x, z in front]]
    add_periodic_wire("ridge_echo", echo, mats["dim_magenta"], radius * cfg["thin_line_scale"], cfg["wire_y"] + 0.02)
    add_periodic_wire("far_horizon", [[(-width / 2, horizon), (width / 2, horizon)]], mats["magenta"],
                      radius * cfg["detail_line_scale"], cfg["detail_y"])
    add_background_camera()
    render_asset("bg_l1a_far")


def add_city_tower(x, width_tower, base, height, spire, mats, index):
    top = base + height
    cfg = STYLE["layers"]
    silhouette = rect(x - width_tower / 2, x + width_tower / 2, base, top)
    plate("city_tower_fill", silhouette, mats["silhouette"], cfg["fill_y"])
    outline_mat = mats["violet"] if index % 2 else mats["cyan"]
    radius = STYLE["materials"]["background_wire_radius"]
    lines = [closed(silhouette)]
    rows = STYLE["stage_a"]["city_window_rows"]
    for row in range(1, rows + 1):
        z = base + height * row / (rows + 1)
        inset = width_tower * 0.18
        lines.append([(x - width_tower / 2 + inset, z), (x + width_tower / 2 - inset, z)])
    wire("city_tower_wire", lines, outline_mat, radius * 0.82, cfg["wire_y"])
    crown = [(x - width_tower / 2, top), (x, top + spire * 0.48), (x + width_tower / 2, top)]
    antenna = [(x, top + spire * 0.48), (x, top + spire)]
    wire("city_crown", [crown, antenna], mats["magenta"], radius * cfg["detail_line_scale"], cfg["detail_y"])


def build_bg_l1a_mid():
    reset_scene()
    mats = make_materials()
    width = STYLE["layers"]["width"]
    spec = STYLE["stage_a"]
    base = spec["city_base"]
    radius = STYLE["materials"]["background_wire_radius"]
    wire("city_base_lines", [[(-width / 2, base), (width / 2, base)],
                             [(-width / 2, base + 0.22), (width / 2, base + 0.22)]],
         mats["cyan"], radius * STYLE["layers"]["detail_line_scale"], STYLE["layers"]["wire_y"])
    towers = spec["city_towers"]
    for tower_index, (x, tower_width, height, spire) in enumerate(towers):
        add_city_tower(x, tower_width, base, height, spire, mats, tower_index)
    step = spec["city_bridge_step"]
    for tower_index in range(0, len(towers) - 1, step):
        x1, w1, h1, _ = towers[tower_index]
        x2, w2, h2, _ = towers[tower_index + 1]
        left = x1 + w1 * 0.5
        right = x2 - w2 * 0.5
        bridge_z = base + min(h1, h2) * 0.62
        mid_x = (left + right) * 0.5
        wire("city_bridge", [[(left, bridge_z), (right, bridge_z)],
                             [(left, bridge_z), (mid_x, bridge_z + 0.24), (right, bridge_z)]],
             mats["dim_magenta"], radius * STYLE["layers"]["thin_line_scale"], STYLE["layers"]["detail_y"])
    add_background_camera()
    render_asset("bg_l1a_mid")


def build_bg_l1a_near():
    reset_scene()
    mats = make_materials()
    width = STYLE["layers"]["width"]
    spec = STYLE["stage_a"]
    cfg = STYLE["layers"]
    radius = STYLE["materials"]["near_wire_radius"]
    rails = [[(-width / 2, z), (width / 2, z)] for z in spec["near_rail_zs"]]
    add_periodic_wire("near_floor_rails", rails, mats["cyan"], radius * 0.82, cfg["wire_y"])
    bottom = STYLE["background"]["floor_bottom"]
    floor_lines = []
    for row in range(spec["floor_line_count"]):
        z = bottom + row * 0.42
        floor_lines.append([(-width / 2, z), (width / 2, z)])
    add_periodic_wire("near_floor_grid", floor_lines, mats["dim_cyan"], radius * cfg["thin_line_scale"], cfg["detail_y"])
    braces = []
    pylons = []
    pylon_details = []
    cell = spec["near_cell"]
    for x0 in np.arange(-width / 2, width / 2, cell):
        braces.append([(x0, spec["near_rail_zs"][0]), (x0 + cell * 0.5, spec["near_rail_zs"][2]),
                       (x0 + cell, spec["near_rail_zs"][0])])
        braces.append([(x0, spec["near_rail_zs"][2]), (x0 + cell * 0.5, spec["near_rail_zs"][0]),
                       (x0 + cell, spec["near_rail_zs"][2])])
        px = x0 + 0.52
        half_base = 0.34
        half_top = 0.18
        pylon = [(px - half_base, spec["pylon_base"]), (px + half_base, spec["pylon_base"]),
                 (px + half_top, spec["pylon_top"]), (px - half_top, spec["pylon_top"])]
        pylons.append(closed(pylon))
        pylon_details.append([(px - half_base, spec["pylon_base"] + 0.42), (px + half_top, spec["pylon_top"] - 0.28)])
        pylon_details.append([(px + half_base, spec["pylon_base"] + 0.42), (px - half_top, spec["pylon_top"] - 0.28)])
        pylon_details.append([(px, spec["pylon_top"]), (px, spec["pylon_top"] + 0.52)])
    add_periodic_wire("near_braces", braces, mats["magenta"], radius * 0.72, cfg["detail_y"])
    add_periodic_wire("near_pylons", pylons, mats["violet"], radius * 0.76, cfg["foreground_y"])
    add_periodic_wire("near_pylon_details", pylon_details, mats["orange"], radius * 0.44, cfg["foreground_y"] - 0.02)
    cables = []
    for phase, amp, zbase in ((0.0, 0.18, -2.70), (math.pi, 0.13, -2.35)):
        pts = []
        for i in range(129):
            x = -width / 2 + width * i / 128.0
            z = zbase + amp * math.sin(math.tau * 2.0 * x / width + phase)
            pts.append((x, z))
        cables.append(pts)
    add_periodic_wire("near_energy_cables", cables, mats["orange"], radius * cfg["thin_line_scale"], cfg["foreground_y"])
    add_background_camera()
    render_asset("bg_l1a_near")


def storm_curve(width, zbase, amplitude, phase, steps):
    pts = []
    for i in range(steps + 1):
        x = -width / 2 + width * i / steps
        u = math.tau * x / width
        z = zbase + amplitude * (0.56 * math.sin(u * 2.0 + phase) +
                                 0.30 * math.sin(u * 5.0 - phase * 0.7) +
                                 0.14 * math.sin(u * 11.0 + phase * 1.3))
        pts.append((x, z))
    return pts


def build_bg_l1b_sky():
    reset_scene()
    mats = make_materials()
    cfg = STYLE["layers"]
    spec = STYLE["stage_b"]
    width = cfg["width"]
    height = cfg["height"]
    backing_plane("b")
    radius = STYLE["materials"]["background_wire_radius"]
    grid = []
    x = -width / 2
    while x <= width / 2 + 0.001:
        grid.append([(x, -height / 2), (x, height / 2)])
        x += spec["grid_step_x"]
    z = -height / 2
    while z <= height / 2 + 0.001:
        grid.append([(-width / 2, z), (width / 2, z)])
        z += spec["grid_step_z"]
    add_periodic_wire("b_data_grid", grid, mats["data_grid"], radius * 0.30, 0.10)
    clouds = []
    for i in range(spec["storm_lines"]):
        clouds.append(storm_curve(width, 1.20 + i * 0.58, 0.24 + i * 0.025, i * 1.37, spec["cloud_steps"]))
    add_periodic_wire("b_storm_clouds", clouds, mats["storm_cloud"], radius * cfg["detail_line_scale"], cfg["wire_y"])
    lightning = []
    cell = 5.0
    for x0 in np.arange(-width / 2, width / 2, cell):
        lightning.append([(x0 + 0.8, 4.9), (x0 + 1.35, 3.75), (x0 + 1.05, 3.70),
                          (x0 + 1.72, 2.35), (x0 + 1.46, 2.32)])
        lightning.append([(x0 + 3.8, 5.0), (x0 + 3.30, 4.05), (x0 + 3.62, 4.00), (x0 + 3.05, 2.90)])
    add_periodic_wire("b_lightning", lightning, mats["red"], radius * 0.78, cfg["detail_y"])
    data_streams = []
    for lane in range(8):
        x0 = -width / 2 + lane * 2.5
        data_streams.append([(x0, -4.9 + 0.28 * lane), (x0 + 2.5, -4.35 + 0.28 * lane)])
    add_periodic_wire("b_data_streams", data_streams, mats["storm_cloud"], radius * cfg["thin_line_scale"], cfg["detail_y"])
    add_background_camera()
    render_asset("bg_l1b_sky")


def build_bg_l1b_far():
    reset_scene()
    mats = make_materials()
    cfg = STYLE["layers"]
    spec = STYLE["stage_b"]
    width = cfg["width"]
    cell = spec["mega_cell"]
    base = spec["mega_base"]
    radius = STYLE["materials"]["background_wire_radius"]
    fills = []
    broken_wires = []
    accents = []
    for cell_index, x0 in enumerate(np.arange(-width / 2, width / 2, cell)):
        center = x0 + spec["mega_arch_center"]
        arch_scale = 0.90 + 0.05 * (cell_index % 4)
        column_lift = 0.12 * (cell_index % 2)
        for side in (-1, 1):
            px = center + side * 1.78 * arch_scale
            column = [(px - 0.25, base), (px + 0.25, base),
                      (px + 0.18, base + column_lift + 1.58 + 0.22 * side),
                      (px - 0.18, base + column_lift + 1.76 - 0.12 * side)]
            plate("mega_column_fill", column, mats["broken_fill"], cfg["fill_y"])
            broken_wires.append(closed(column))
            accents.append([(px, base + column_lift + 1.70), (px + side * 0.62, base + column_lift + 2.16)])
        arch_radius = spec["mega_arch_radius"] * arch_scale
        arcs = [
            circle(center, base + 0.42, arch_radius, 22,
                   start=0.10 + 0.02 * (cell_index % 4), end=(0.46 + 0.02 * (cell_index % 2)) * math.pi),
            circle(center, base + 0.42, arch_radius, 20,
                   start=(0.58 - 0.015 * (cell_index % 4)) * math.pi, end=0.88 * math.pi),
            circle(center, base + 0.30, arch_radius * 0.72, 18,
                   start=0.18, end=(0.66 + 0.02 * (cell_index % 4)) * math.pi),
        ]
        broken_wires.extend(arcs)
        accents.append([(center - 0.85, base + 2.30), (center - 0.20, base + 1.65), (center + 0.48, base + 2.10)])
        accents.append([(center + 0.62, base + 2.48), (center + 1.15, base + 1.82)])
    wire("mega_broken_wire", broken_wires, mats["violet"], radius * cfg["bold_line_scale"], cfg["wire_y"])
    wire("mega_fractures", accents, mats["magenta"], radius * cfg["detail_line_scale"], cfg["detail_y"])
    base_lines = [[(-width / 2, base), (width / 2, base)], [(-width / 2, base + 0.36), (width / 2, base + 0.36)]]
    add_periodic_wire("mega_base_lines", base_lines, mats["dim_cyan"], radius * cfg["thin_line_scale"], cfg["detail_y"])
    add_background_camera()
    render_asset("bg_l1b_far")


def add_warning_light(x, z, radius, mats):
    plate("warning_light", circle(x, z, radius, 16), mats["orange"], STYLE["layers"]["foreground_y"])
    wire("warning_light_rim", [circle(x, z, radius * 1.55, 20)], mats["red"],
         STYLE["materials"]["background_wire_radius"] * 0.45, STYLE["layers"]["foreground_y"] - 0.02)


def build_bg_l1b_mid():
    reset_scene()
    mats = make_materials()
    cfg = STYLE["layers"]
    spec = STYLE["stage_b"]
    width = cfg["width"]
    base = spec["tower_base"]
    radius = STYLE["materials"]["background_wire_radius"]
    wire("industrial_base", [[(-width / 2, base), (width / 2, base)],
                             [(-width / 2, base + 0.28), (width / 2, base + 0.28)]],
         mats["red"], radius * cfg["detail_line_scale"], cfg["wire_y"])
    for index, (x, tower_width, height, mast) in enumerate(spec["industrial_towers"]):
        top = base + height
        body = rect(x - tower_width / 2, x + tower_width / 2, base, top)
        plate("industrial_tower_fill", body, mats["storm_fill"], cfg["fill_y"])
        outline = [closed(body)]
        for row in (0.28, 0.52, 0.76):
            z = base + height * row
            outline.append([(x - tower_width / 2, z), (x + tower_width / 2, z)])
        outline.append([(x - tower_width / 2, base + height * 0.22),
                        (x + tower_width / 2, base + height * 0.62)])
        wire("industrial_tower_wire", outline, mats["violet"] if index % 2 else mats["cyan"],
             radius * 0.82, cfg["wire_y"])
        wire("industrial_mast", [[(x, top), (x, top + mast)],
                                 [(x - tower_width * 0.35, top), (x, top + mast * 0.55),
                                  (x + tower_width * 0.35, top)]],
             mats["magenta"], radius * cfg["detail_line_scale"], cfg["detail_y"])
        add_warning_light(x, top + mast * 0.55, spec["warning_radius"], mats)
        add_warning_light(x + tower_width * 0.26, base + height * 0.68, spec["warning_radius"] * 0.72, mats)
    cable = []
    for i in range(129):
        x = -width / 2 + width * i / 128.0
        cable.append((x, -0.92 + 0.18 * math.sin(math.tau * 3.0 * x / width)))
    add_periodic_wire("industrial_cable", [cable], mats["orange"], radius * cfg["thin_line_scale"], cfg["detail_y"])
    add_background_camera()
    render_asset("bg_l1b_mid")


def build_bg_l1b_near():
    reset_scene()
    mats = make_materials()
    cfg = STYLE["layers"]
    spec = STYLE["stage_b"]
    width = cfg["width"]
    radius = STYLE["materials"]["near_wire_radius"]
    rails = [[(-width / 2, z), (width / 2, z)] for z in spec["girder_zs"]]
    add_periodic_wire("b_girder_rails", rails, mats["red"], radius * 0.90, cfg["wire_y"])
    braces = []
    hangers = []
    cell = spec["near_cell"]
    for x0 in np.arange(-width / 2, width / 2, cell):
        braces.append([(x0, spec["girder_zs"][0]), (x0 + cell * 0.5, spec["girder_zs"][1]),
                       (x0 + cell, spec["girder_zs"][0])])
        braces.append([(x0, spec["girder_zs"][1]), (x0 + cell * 0.5, spec["girder_zs"][0]),
                       (x0 + cell, spec["girder_zs"][1])])
        for local in (0.65, 2.15, 3.45):
            x = x0 + local
            length = 1.40 + 0.42 * math.sin(local * 2.1)
            hangers.append([(x, spec["hanger_top"]), (x + 0.20, spec["hanger_top"] - length * 0.52),
                            (x - 0.08, spec["hanger_top"] - length)])
            hangers.append([(x - 0.16, spec["hanger_top"] - length), (x + 0.16, spec["hanger_top"] - length)])
    add_periodic_wire("b_girder_braces", braces, mats["magenta"], radius * 0.72, cfg["detail_y"])
    add_periodic_wire("b_hanging_cables", hangers, mats["violet"], radius * 0.50, cfg["foreground_y"])
    cables = []
    for cycles, phase, amp, zbase in ((2, 0.0, 0.28, -3.55), (3, math.pi * 0.4, 0.20, -2.95),
                                      (4, math.pi, 0.13, -2.38)):
        pts = []
        for i in range(129):
            x = -width / 2 + width * i / 128.0
            pts.append((x, zbase + amp * math.sin(math.tau * cycles * x / width + phase)))
        cables.append(pts)
    add_periodic_wire("b_slung_cables", cables, mats["orange"], radius * 0.48, cfg["foreground_y"] - 0.02)
    junctions = []
    for x0 in np.arange(-width / 2, width / 2, cell):
        x = x0 + 3.05
        junctions.append(closed(circle(x, -3.55, 0.20, 6, xradius=0.26)))
        junctions.append([(x, -3.75), (x, -4.42)])
    add_periodic_wire("b_cable_junctions", junctions, mats["cyan"], radius * 0.48, cfg["foreground_y"])
    add_background_camera()
    render_asset("bg_l1b_near")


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


def draw_rect(dst, x0, y0, x1, y1, rgba_color):
    x0, x1 = sorted((int(x0), int(x1)))
    y0, y1 = sorted((int(y0), int(y1)))
    x0, y0 = max(0, x0), max(0, y0)
    x1, y1 = min(dst.shape[1], x1), min(dst.shape[0], y1)
    if x0 >= x1 or y0 >= y1:
        return
    src = np.zeros((y1 - y0, x1 - x0, 4), dtype=np.float32)
    src[:, :] = rgba_color
    composite(dst, src, x0, y0)


def framed_panel(canvas, x, y, width, height):
    draw_rect(canvas, x - 5, y - 5, x + width + 5, y + height + 5, (0.006, 0.001, 0.018, 0.92))
    cyan = np.array(rgba("cyan"), dtype=np.float32)
    magenta = np.array(rgba("magenta"), dtype=np.float32)
    draw_rect(canvas, x - 3, y + height + 2, x + width + 3, y + height + 4, cyan)
    draw_rect(canvas, x - 3, y - 4, x + width + 3, y - 2, magenta)


def asset_thumbnail(name, width, height):
    return resize_nearest(image_array(scene_path(name)), width, height)


def build_contact_sheet():
    min_width, min_height = level1_assets.CONTACT_SHEET["size"]
    width = int(min_width * STYLE["contact_sheet_scale"])
    height = int(min_height * STYLE["contact_sheet_scale"])
    canvas = np.zeros((height, width, 4), dtype=np.float32)
    top = np.array((0.015, 0.001, 0.045), dtype=np.float32)
    bottom = np.array((0.002, 0.0005, 0.010), dtype=np.float32)
    t = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    canvas[..., :3] = bottom * (1.0 - t) + top * t
    canvas[..., 3] = 1.0
    cyan = np.array(rgba("cyan"), dtype=np.float32)
    magenta = np.array(rgba("magenta"), dtype=np.float32)
    for yy in range(0, height, 54):
        canvas[yy:yy + 1, :, :3] += cyan[:3] * 0.025
    for xx in range(0, width, 96):
        canvas[:, xx:xx + 1, :3] += magenta[:3] * 0.018
    sheet = STYLE["sheet"]
    thumb_w = sheet["thumb_width"]
    thumb_h = sheet["thumb_height"]
    margin = sheet["margin"]
    gap = sheet["gap"]
    names_a = ("bg_l1a_sky", "bg_l1a_far", "bg_l1a_mid", "bg_l1a_near")
    names_b = ("bg_l1b_sky", "bg_l1b_far", "bg_l1b_mid", "bg_l1b_near")
    rows = ((names_a, sheet["top_y"]), (names_b, sheet["second_y"]))
    for names, ypos in rows:
        for col, name in enumerate(names):
            xpos = margin + col * (thumb_w + gap)
            framed_panel(canvas, xpos, ypos, thumb_w, thumb_h)
            composite(canvas, asset_thumbnail(name, thumb_w, thumb_h), xpos, ypos)
    composite_width = int(thumb_w * 1.72)
    composite_height = int(composite_width * 9 / 16)
    composite_total = composite_width * 2 + gap
    composite_x0 = (width - composite_total) // 2
    for col, names in enumerate((names_a, names_b)):
        merged = np.zeros((thumb_h, thumb_w, 4), dtype=np.float32)
        for name in names:
            composite(merged, asset_thumbnail(name, thumb_w, thumb_h), 0, 0)
        merged_large = resize_nearest(merged, composite_width, composite_height)
        xpos = composite_x0 + col * (composite_width + gap)
        ypos = sheet["composite_y"]
        framed_panel(canvas, xpos, ypos, composite_width, composite_height)
        composite(canvas, merged_large, xpos, ypos)
    canvas[height - 24:height - 21, :, :3] = cyan[:3] * 0.55
    canvas[20:23, :, :3] = magenta[:3] * 0.50
    write_image(scene_path("contact_sheet"), canvas)
    print("[level1_backgrounds] wrote contact_sheet", flush=True)


BUILDERS = {
    "bg_l1a_sky": build_bg_l1a_sky,
    "bg_l1a_far": build_bg_l1a_far,
    "bg_l1a_mid": build_bg_l1a_mid,
    "bg_l1a_near": build_bg_l1a_near,
    "bg_l1b_sky": build_bg_l1b_sky,
    "bg_l1b_far": build_bg_l1b_far,
    "bg_l1b_mid": build_bg_l1b_mid,
    "bg_l1b_near": build_bg_l1b_near,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    expected = list(level1_assets.AREAS["backgrounds"])
    missing = [name for name in expected if name not in BUILDERS]
    if missing:
        raise RuntimeError("missing builders: " + ", ".join(missing))
    for name in expected:
        BUILDERS[name]()
    build_contact_sheet()
    print("[level1_backgrounds] complete", flush=True)


if __name__ == "__main__":
    main()
