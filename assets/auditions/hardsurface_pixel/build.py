"""Procedural hard-surface pixel-art audition assets.

Run from the repository root:
    blender -b -P assets/auditions/hardsurface_pixel/build.py
"""
import math
import os
import random
import sys

import bpy
import numpy as np
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
SHARED = os.path.abspath(os.path.join(HERE, "..", "_shared"))
if SHARED not in sys.path:
    sys.path.insert(0, SHARED)
import asset_list  # noqa: E402

OUT_DIR = os.environ.get("AUDITION_OUT", HERE)

STYLE = {
    "palette": {
        "steel": (0.34, 0.42, 0.50),
        "steel_light": (0.62, 0.72, 0.80),
        "steel_dark": (0.10, 0.15, 0.20),
        "gunmetal": (0.18, 0.24, 0.30),
        "outline": (0.025, 0.035, 0.055),
        "warm": (1.00, 0.42, 0.08),
        "warm_hot": (1.00, 0.82, 0.24),
        "enemy": (0.72, 0.12, 0.16),
        "enemy_hot": (1.00, 0.20, 0.12),
        "glass": (0.12, 0.70, 0.92),
        "space": (0.012, 0.018, 0.045),
        "star": (0.72, 0.86, 1.00),
        "sheet": (0.055, 0.065, 0.085),
    },
    "materials": {
        "steel": {"color": "steel", "metallic": 0.86, "roughness": 0.30},
        "light": {"color": "steel_light", "metallic": 0.82, "roughness": 0.24},
        "dark": {"color": "steel_dark", "metallic": 0.90, "roughness": 0.34},
        "gunmetal": {"color": "gunmetal", "metallic": 0.88, "roughness": 0.32},
        "outline": {"color": "outline", "metallic": 0.55, "roughness": 0.48},
        "accent": {"color": "warm", "metallic": 0.35, "roughness": 0.30, "emission": 1.8},
        "hot": {"color": "warm_hot", "metallic": 0.05, "roughness": 0.24, "emission": 5.0},
        "enemy": {"color": "enemy", "metallic": 0.68, "roughness": 0.28},
        "enemy_hot": {"color": "enemy_hot", "metallic": 0.05, "roughness": 0.24, "emission": 4.5},
        "glass": {"color": "glass", "metallic": 0.20, "roughness": 0.16, "emission": 1.4},
        "space": {"color": "space", "metallic": 0.0, "roughness": 0.80, "emission": 0.25},
        "star": {"color": "star", "metallic": 0.0, "roughness": 0.40, "emission": 4.0},
    },
    "shading": {
        "bevel": 0.055,
        "bevel_segments": 1,
        "key_energy": 760.0,
        "fill_energy": 360.0,
        "rim_energy": 920.0,
        "world_strength": 0.18,
    },
    "outline": {"enabled": True, "material": "outline", "offset": 0.08},
    "render": {
        "engine": "BLENDER_EEVEE_NEXT",
        "samples": 1,
        "pixel_scale": 0.25,
        "film_transparent": True,
    },
    "camera": {"margin": 1.10, "distance": 42.0, "clip_end": 160.0},
    "ship_flame": {
        "lengths": (1.25, 1.75, 1.05, 1.55),
        "widths": (0.56, 0.42, 0.66, 0.48),
        "base_x": -3.35,
        "nose_x": 2.95,
    },
    "background": {
        "period": 24.0,
        "seed": 1789,
        "far_density": 95,
        "mid_density": 28,
        "near_density": 18,
    },
}

MATERIAL_CACHE = {}
IMAGE_CACHE = {}


def color(name):
    return STYLE["palette"][name]


def material(slot):
    if slot in MATERIAL_CACHE:
        return MATERIAL_CACHE[slot]
    spec = STYLE["materials"][slot]
    mat = bpy.data.materials.new("hs_" + slot)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    rgb = color(spec["color"])
    bsdf.inputs["Base Color"].default_value = (*rgb, 1.0)
    bsdf.inputs["Metallic"].default_value = spec.get("metallic", 0.0)
    bsdf.inputs["Roughness"].default_value = spec.get("roughness", 0.4)
    emission = spec.get("emission", 0.0)
    if emission:
        bsdf.inputs["Emission Color"].default_value = (*rgb, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission
    MATERIAL_CACHE[slot] = mat
    return mat


def reset_scene():
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    scene = bpy.context.scene
    scene.render.engine = STYLE["render"]["engine"]
    scene.eevee.taa_render_samples = STYLE["render"]["samples"]
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    scene.render.film_transparent = STYLE["render"]["film_transparent"]
    scene.render.resolution_percentage = 100
    scene.render.use_file_extension = True
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "Medium High Contrast"
    world = scene.world or bpy.data.worlds.new("World")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (*color("space"), 1.0)
    bg.inputs["Strength"].default_value = STYLE["shading"]["world_strength"]


def finish_mesh(obj, slot, bevel=0.0):
    obj.data.materials.append(material(slot))
    if bevel > 0.0:
        mod = obj.modifiers.new("pixel_edge_bevel", "BEVEL")
        mod.width = bevel
        mod.segments = STYLE["shading"]["bevel_segments"]
        mod.limit_method = "ANGLE"
    return obj


def box(name, loc, dims, slot="steel", rot=(0.0, 0.0, 0.0), bevel=None):
    bpy.ops.mesh.primitive_cube_add(location=loc, rotation=rot)
    obj = bpy.context.object
    obj.name = name
    obj.scale = (dims[0] * 0.5, dims[1] * 0.5, dims[2] * 0.5)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return finish_mesh(obj, slot, STYLE["shading"]["bevel"] if bevel is None else bevel)


def prism(name, points_xz, depth, y, slot="steel", bevel=None):
    n = len(points_xz)
    verts = [(x, y - depth * 0.5, z) for x, z in points_xz]
    verts += [(x, y + depth * 0.5, z) for x, z in points_xz]
    faces = [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))]
    for i in range(n):
        j = (i + 1) % n
        faces.append((i, j, n + j, n + i))
    mesh = bpy.data.meshes.new(name + "_mesh")
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return finish_mesh(obj, slot, STYLE["shading"]["bevel"] if bevel is None else bevel)


def cylinder(name, loc, radius, depth, slot="steel", axis="X", vertices=12, bevel=0.025):
    rot = (0.0, math.pi * 0.5, 0.0) if axis == "X" else ((math.pi * 0.5, 0.0, 0.0) if axis == "Y" else (0.0, 0.0, 0.0))
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.object
    obj.name = name
    return finish_mesh(obj, slot, bevel)


def cone(name, loc, radius1, radius2, depth, slot="steel", axis="X", vertices=12):
    rot = (0.0, math.pi * 0.5, 0.0) if axis == "X" else ((math.pi * 0.5, 0.0, 0.0) if axis == "Y" else (0.0, 0.0, 0.0))
    bpy.ops.mesh.primitive_cone_add(vertices=vertices, radius1=radius1, radius2=radius2, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.object
    obj.name = name
    return finish_mesh(obj, slot, 0.02)


def sphere(name, loc, scale, slot="steel", segments=12, rings=6):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=rings, location=loc)
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return finish_mesh(obj, slot, 0.0)


def point_at(obj, target):
    obj.rotation_euler = (Vector(target) - obj.location).to_track_quat("-Z", "Y").to_euler()


def light(name, kind, loc, energy, light_color, target, size=5.0):
    bpy.ops.object.light_add(type=kind, location=loc)
    obj = bpy.context.object
    obj.name = name
    obj.data.energy = energy
    obj.data.color = light_color
    obj.data.use_shadow = False
    if kind == "AREA":
        obj.data.shape = "DISK"
        obj.data.size = size
    point_at(obj, target)
    return obj


def add_lights(center):
    cx, cz = center
    light("key", "AREA", (cx - 4.5, -8.0, cz + 5.5), STYLE["shading"]["key_energy"], (0.72, 0.84, 1.0), (cx, 0.0, cz), 5.0)
    light("fill", "AREA", (cx - 2.0, -5.0, cz - 4.5), STYLE["shading"]["fill_energy"], (0.32, 0.48, 0.72), (cx, 0.0, cz), 4.0)
    light("rim", "AREA", (cx + 5.0, 3.5, cz + 3.5), STYLE["shading"]["rim_energy"], (1.0, 0.48, 0.20), (cx, 0.0, cz), 3.0)


def object_bounds():
    minx = minz = 1.0e9
    maxx = maxz = -1.0e9
    for obj in bpy.context.scene.objects:
        if obj.type != "MESH":
            continue
        for corner in obj.bound_box:
            p = obj.matrix_world @ Vector(corner)
            minx, maxx = min(minx, p.x), max(maxx, p.x)
            minz, maxz = min(minz, p.z), max(maxz, p.z)
    return minx, maxx, minz, maxz


def ortho_side_camera(width, height, center=None, ortho_width=None):
    aspect = width / height
    if center is None or ortho_width is None:
        minx, maxx, minz, maxz = object_bounds()
        cx, cz = (minx + maxx) * 0.5, (minz + maxz) * 0.5
        needed = max(maxx - minx, (maxz - minz) * aspect) * STYLE["camera"]["margin"]
    else:
        cx, cz = center
        needed = ortho_width
    bpy.ops.object.camera_add(location=(cx, -STYLE["camera"]["distance"], cz), rotation=(math.pi * 0.5, 0.0, 0.0))
    cam = bpy.context.object
    cam.name = "side_camera_plus_x"
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = needed
    cam.data.clip_start = 0.05
    cam.data.clip_end = STYLE["camera"]["clip_end"] + STYLE["camera"]["distance"]
    bpy.context.scene.camera = cam
    return cam, (cx, cz)


def render_scene(width, height):
    scale = STYLE["render"]["pixel_scale"]
    low_w = max(1, int(round(width * scale)))
    low_h = max(1, int(round(height * scale)))
    scene = bpy.context.scene
    scene.render.resolution_x = low_w
    scene.render.resolution_y = low_h
    os.makedirs(OUT_DIR, exist_ok=True)
    tmp_path = os.path.join(OUT_DIR, ".__audition_render_tmp.png")
    scene.render.filepath = tmp_path
    bpy.ops.render.render(write_still=True)
    result = bpy.data.images.load(tmp_path, check_existing=False)
    arr = np.empty(low_w * low_h * 4, dtype=np.float32)
    result.pixels.foreach_get(arr)
    bpy.data.images.remove(result)
    os.remove(tmp_path)
    arr = arr.reshape((low_h, low_w, 4))
    fx = width // low_w
    fy = height // low_h
    arr = np.repeat(np.repeat(arr, fy, axis=0), fx, axis=1)
    return arr[:height, :width, :].copy()


def write_png(path, arr):
    h, w = arr.shape[:2]
    img = bpy.data.images.new(os.path.basename(path) + "_out", w, h, alpha=True, float_buffer=False)
    img.pixels.foreach_set(np.ascontiguousarray(arr, dtype=np.float32).ravel())
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


def finish_asset(name, arr):
    os.makedirs(OUT_DIR, exist_ok=True)
    path = os.path.join(OUT_DIR, asset_list.filename(name))
    write_png(path, arr)
    IMAGE_CACHE[name] = arr
    print("audition rendered", name, arr.shape[1], arr.shape[0], flush=True)


def render_named(name):
    width, height = asset_list.size(name)
    ortho_side_camera(width, height)
    add_lights(object_bounds_center())
    arr = render_scene(width, height)
    finish_asset(name, arr)
    return arr


def object_bounds_center():
    minx, maxx, minz, maxz = object_bounds()
    return ((minx + maxx) * 0.5, (minz + maxz) * 0.5)


def make_ship(flame_phase=None):
    hull = [(-3.05, 0.38), (-2.25, 0.82), (-0.55, 0.76), (1.25, 0.46), (2.95, 0.0),
            (1.25, -0.46), (-0.55, -0.76), (-2.25, -0.82), (-3.05, -0.38)]
    prism("ship_hull", hull, 0.72, 0.0, "steel", 0.09)
    prism("ship_upper_wing", [(-1.95, 0.48), (-0.55, 1.24), (0.52, 0.58), (-0.40, 0.42)], 0.48, 0.03, "gunmetal", 0.06)
    prism("ship_lower_wing", [(-1.95, -0.48), (-0.55, -1.24), (0.52, -0.58), (-0.40, -0.42)], 0.48, 0.03, "gunmetal", 0.06)
    prism("ship_canopy", [(0.20, 0.64), (1.18, 0.39), (0.70, 0.12), (-0.10, 0.26)], 0.12, -0.42, "glass", 0.025)
    box("ship_spine", (-0.80, -0.43, 0.0), (2.70, 0.12, 0.18), "light", bevel=0.025)
    box("ship_panel_a", (-1.55, -0.46, 0.43), (0.72, 0.10, 0.12), "dark", bevel=0.018)
    box("ship_panel_b", (-1.55, -0.46, -0.43), (0.72, 0.10, 0.12), "dark", bevel=0.018)
    box("ship_accent", (0.78, -0.47, -0.20), (1.05, 0.09, 0.09), "accent", bevel=0.012)
    cylinder("engine_nozzle", (-3.05, 0.0, 0.0), 0.43, 0.52, "dark", "X", 12, 0.035)
    cylinder("engine_core", (-3.32, -0.02, 0.0), 0.27, 0.12, "hot", "X", 12, 0.01)
    if flame_phase is not None:
        flame = STYLE["ship_flame"]
        ln = flame["lengths"][flame_phase % 4]
        wd = flame["widths"][flame_phase % 4]
        prism("flame_outer", [(-3.25, wd), (-3.35 - ln, 0.0), (-3.25, -wd)], 0.40, 0.04, "accent", 0.0)
        prism("flame_inner", [(-3.25, wd * 0.48), (-3.18 - ln * 0.66, 0.0), (-3.25, -wd * 0.48)], 0.18, -0.20, "hot", 0.0)


def build_player_ship():
    reset_scene()
    make_ship()
    return render_named("player_ship")


def write_strip(name, pieces):
    arr = np.concatenate(pieces, axis=1)
    finish_asset(name, arr)
    return arr


def build_player_ship_thruster():
    width, height = asset_list.size("player_ship_thruster")
    frames = asset_list.ASSETS["player_ship_thruster"]["frames"]
    fw = width // frames
    pieces = []
    flame = STYLE["ship_flame"]
    min_x = flame["base_x"] - max(flame["lengths"])
    max_x = flame["nose_x"]
    fixed_width = (max_x - min_x) * STYLE["camera"]["margin"]
    fixed_center = ((min_x + max_x) * 0.5, 0.0)
    for phase in range(frames):
        reset_scene()
        make_ship(phase)
        ortho_side_camera(fw, height, fixed_center, fixed_width)
        add_lights(fixed_center)
        pieces.append(render_scene(fw, height))
    return write_strip("player_ship_thruster", pieces)


def build_enemy_drone():
    reset_scene()
    body = [(-1.35, 0.0), (-0.75, 0.78), (0.30, 0.96), (1.35, 0.34), (1.48, 0.0),
            (1.35, -0.34), (0.30, -0.96), (-0.75, -0.78)]
    prism("drone_body", body, 0.72, 0.0, "enemy", 0.08)
    cylinder("drone_ring", (0.0, -0.05, 0.0), 0.77, 0.38, "gunmetal", "Y", 12, 0.035)
    sphere("drone_eye", (0.44, -0.48, 0.0), (0.39, 0.16, 0.39), "enemy_hot", 12, 6)
    box("drone_fin_top", (-0.34, 0.0, 1.02), (0.72, 0.38, 0.24), "dark", rot=(0.0, -0.25, 0.0), bevel=0.035)
    box("drone_fin_bottom", (-0.34, 0.0, -1.02), (0.72, 0.38, 0.24), "dark", rot=(0.0, 0.25, 0.0), bevel=0.035)
    box("drone_gun", (1.40, -0.05, 0.0), (0.72, 0.24, 0.16), "outline", bevel=0.025)
    return render_named("enemy_drone")


def build_enemy_gunship():
    reset_scene()
    hull = [(-3.15, 0.52), (-2.30, 1.02), (-0.20, 0.92), (1.70, 0.52), (2.95, 0.0),
            (1.70, -0.52), (-0.20, -0.92), (-2.30, -1.02), (-3.15, -0.52)]
    prism("gunship_hull", hull, 0.86, 0.0, "gunmetal", 0.10)
    prism("gunship_armor", [(-2.25, 0.65), (-0.65, 1.22), (0.85, 0.64), (0.25, 0.36), (-1.40, 0.42)], 0.22, -0.48, "enemy", 0.055)
    prism("gunship_keel", [(-2.25, -0.65), (-0.65, -1.22), (0.85, -0.64), (0.25, -0.36), (-1.40, -0.42)], 0.22, -0.48, "dark", 0.055)
    sphere("gunship_eye", (1.05, -0.52, 0.0), (0.38, 0.15, 0.32), "enemy_hot", 12, 6)
    cylinder("gunship_cannon", (2.35, -0.02, 0.0), 0.18, 1.35, "outline", "X", 10, 0.02)
    cylinder("gunship_cannon_tip", (3.02, -0.02, 0.0), 0.23, 0.22, "enemy", "X", 10, 0.015)
    for z in (-0.68, 0.68):
        cylinder("gunship_engine", (-3.02, 0.02, z), 0.30, 0.46, "dark", "X", 10, 0.025)
        box("gunship_light", (-1.15, -0.51, z * 0.75), (0.55, 0.08, 0.10), "accent", bevel=0.01)
    return render_named("enemy_gunship")


def build_boss_core():
    reset_scene()
    cylinder("boss_outer_ring", (0.0, 0.0, 0.0), 3.05, 0.92, "gunmetal", "Y", 16, 0.09)
    cylinder("boss_inner_ring", (0.0, -0.50, 0.0), 2.18, 0.34, "steel", "Y", 16, 0.055)
    sphere("boss_eye", (0.0, -0.82, 0.0), (1.20, 0.30, 1.20), "enemy_hot", 16, 8)
    sphere("boss_eye_cap", (0.0, -1.00, 0.0), (0.62, 0.12, 0.62), "hot", 12, 6)
    for i in range(8):
        ang = i * math.tau / 8.0
        x, z = math.cos(ang) * 2.70, math.sin(ang) * 2.70
        box("boss_armor_plate", (x, -0.15, z), (1.30, 0.55, 0.62), "dark" if i % 2 else "steel", rot=(0.0, -ang, 0.0), bevel=0.07)
        bx, bz = math.cos(ang) * 3.52, math.sin(ang) * 3.52
        box("boss_spur", (bx, 0.02, bz), (1.00, 0.62, 0.38), "outline", rot=(0.0, -ang, 0.0), bevel=0.045)
    for i in range(4):
        ang = (i * math.tau / 4.0) + math.pi / 4.0
        x, z = math.cos(ang) * 1.60, math.sin(ang) * 1.60
        cylinder("boss_power_cell", (x, -0.75, z), 0.28, 0.28, "accent", "Y", 10, 0.02)
    box("boss_cannon", (3.65, -0.12, 0.0), (1.35, 0.52, 0.52), "outline", bevel=0.06)
    cylinder("boss_cannon_muzzle", (4.28, -0.14, 0.0), 0.36, 0.30, "enemy", "X", 12, 0.025)
    return render_named("boss_core")


def build_bullet_player():
    reset_scene()
    prism("player_bolt_outer", [(-1.45, 0.36), (0.70, 0.46), (1.45, 0.0), (0.70, -0.46), (-1.45, -0.36), (-1.12, 0.0)], 0.30, 0.0, "accent", 0.025)
    prism("player_bolt_core", [(-0.98, 0.18), (0.52, 0.25), (1.08, 0.0), (0.52, -0.25), (-0.98, -0.18)], 0.14, -0.18, "hot", 0.01)
    cylinder("player_bolt_tail", (-1.30, -0.02, 0.0), 0.25, 0.20, "enemy_hot", "X", 8, 0.01)
    return render_named("bullet_player")


def build_bullet_enemy():
    reset_scene()
    sphere("enemy_orb", (0.0, 0.0, 0.0), (0.62, 0.34, 0.62), "enemy_hot", 12, 6)
    cylinder("enemy_orb_ring", (0.0, 0.0, 0.0), 0.72, 0.24, "enemy", "Y", 10, 0.025)
    box("enemy_orb_bar", (0.0, -0.15, 0.0), (1.15, 0.12, 0.16), "outline", bevel=0.015)
    return render_named("bullet_enemy")


def periodic_box(name, x, y, z, dims, slot, period, rot=(0.0, 0.0, 0.0), bevel=0.02):
    for dx in (-period, 0.0, period):
        box(name, (x + dx, y, z), dims, slot, rot, bevel)


def periodic_cylinder(name, x, y, z, radius, depth, slot, axis, period, vertices=10):
    for dx in (-period, 0.0, period):
        cylinder(name, (x + dx, y, z), radius, depth, slot, axis, vertices, 0.015)


def setup_background(width, height):
    period = STYLE["background"]["period"]
    visible_h = period / (width / height)
    cam, center = ortho_side_camera(width, height, (0.0, 0.0), period)
    add_lights(center)
    return period, visible_h


def finalize_background(name, arr):
    arr = arr.copy()
    arr[:, -1, :] = arr[:, 0, :]
    finish_asset(name, arr)
    return arr


def build_bg_layer_far():
    reset_scene()
    width, height = asset_list.size("bg_layer_far")
    period, visible_h = setup_background(width, height)
    rng = random.Random(STYLE["background"]["seed"])
    box("far_space_backdrop", (0.0, 2.4, 0.0), (period + 0.4, 0.22, visible_h + 0.4), "space", bevel=0.0)
    for i in range(STYLE["background"]["far_density"]):
        x = rng.uniform(-period * 0.5, period * 0.5)
        z = rng.uniform(-visible_h * 0.48, visible_h * 0.48)
        s = rng.choice((0.045, 0.065, 0.09, 0.12))
        periodic_box("far_star", x, 1.0 + rng.uniform(-0.2, 0.2), z, (s, 0.05, s), "star", period, bevel=0.0)
    for z in (-4.8, -2.2, 1.6, 4.6):
        periodic_box("far_station_rail", 0.0, 1.65, z, (period * 0.72, 0.30, 0.16), "dark", period, bevel=0.015)
    for i in range(9):
        x = -period * 0.5 + (i + 0.5) * period / 9.0
        z = (-1) ** i * (1.2 + (i % 3) * 1.3)
        periodic_box("far_station_post", x, 1.55, z, (0.18, 0.32, visible_h * 0.52), "gunmetal", period, bevel=0.015)
        periodic_box("far_station_diag", x + 0.65, 1.50, z * 0.4, (2.8, 0.24, 0.13), "steel", period, rot=(0.0, 0.55 * (-1) ** i, 0.0), bevel=0.012)
    arr = render_scene(width, height)
    return finalize_background("bg_layer_far", arr)


def build_bg_layer_mid():
    reset_scene()
    width, height = asset_list.size("bg_layer_mid")
    period, visible_h = setup_background(width, height)
    rng = random.Random(STYLE["background"]["seed"] + 20)
    for z in (-5.2, -3.1, 2.8, 5.1):
        periodic_box("mid_main_girder", 0.0, 0.2, z, (period * 0.68, 0.52, 0.34), "gunmetal", period, bevel=0.035)
        periodic_box("mid_highlight", 0.0, -0.10, z + 0.20, (period * 0.62, 0.08, 0.07), "steel", period, bevel=0.01)
    for i in range(8):
        x = -period * 0.5 + (i + 0.35) * period / 8.0
        z = (-1) ** i * (2.0 + (i % 2) * 1.65)
        periodic_box("mid_vertical_truss", x, 0.0, z, (0.34, 0.56, visible_h * 0.44), "dark", period, bevel=0.035)
        periodic_box("mid_cross_brace", x + 0.9, -0.05, z * 0.55, (3.4, 0.36, 0.20), "steel", period, rot=(0.0, 0.68 * (-1) ** i, 0.0), bevel=0.02)
    for i in range(5):
        x = -period * 0.45 + i * period / 5.0
        z = -1.0 + (i % 3) * 1.15
        periodic_cylinder("mid_pipe", x, -0.15, z, 0.20 + 0.03 * (i % 2), period * 0.22, "gunmetal", "X", period, 10)
    for i in range(STYLE["background"]["mid_density"]):
        x = rng.uniform(-period * 0.5, period * 0.5)
        z = rng.choice((-5.2, -3.1, 2.8, 5.1)) + rng.uniform(-0.10, 0.10)
        periodic_box("mid_window", x, -0.28, z, (0.16, 0.05, 0.08), "accent", period, bevel=0.0)
    arr = render_scene(width, height)
    return finalize_background("bg_layer_mid", arr)


def build_bg_layer_near():
    reset_scene()
    width, height = asset_list.size("bg_layer_near")
    period, visible_h = setup_background(width, height)
    for z, radius in ((-5.7, 0.48), (5.65, 0.56), (-3.8, 0.28), (4.0, 0.26)):
        periodic_cylinder("near_large_pipe", 0.0, -0.60, z, radius, period * 0.80, "outline", "X", period, 12)
        periodic_box("near_pipe_clamp_a", -period * 0.20, -0.82, z, (0.42, 0.34, radius * 2.5), "gunmetal", period, bevel=0.035)
        periodic_box("near_pipe_clamp_b", period * 0.25, -0.82, z, (0.42, 0.34, radius * 2.5), "gunmetal", period, bevel=0.035)
    for i in range(6):
        x = -period * 0.5 + (i + 0.2) * period / 6.0
        z = (-1) ** i * 4.3
        periodic_box("near_hanging_column", x, -0.35, z, (0.62, 0.72, visible_h * 0.32), "dark", period, bevel=0.055)
        periodic_box("near_diagonal_brace", x + 0.9, -0.42, z * 0.72, (3.3, 0.50, 0.30), "outline", period, rot=(0.0, 0.62 * (-1) ** i, 0.0), bevel=0.04)
        periodic_box("near_hazard_light", x, -0.84, z * 0.72, (0.18, 0.06, 0.18), "hot", period, bevel=0.01)
    for i in range(5):
        x = -period * 0.42 + i * period / 5.0
        periodic_box("near_low_duct", x, -0.15, -2.15 + (i % 2) * 0.5, (period * 0.12, 0.45, 0.34), "gunmetal", period, bevel=0.04)
    arr = render_scene(width, height)
    return finalize_background("bg_layer_near", arr)


def resize_nearest(arr, width, height):
    h, w = arr.shape[:2]
    xi = (np.arange(width) * w // width).astype(np.int32)
    yi = (np.arange(height) * h // height).astype(np.int32)
    return arr[yi][:, xi]


def alpha_over(dst, src):
    sa = src[:, :, 3:4]
    da = dst[:, :, 3:4]
    out_a = sa + da * (1.0 - sa)
    rgb = src[:, :, :3] * sa + dst[:, :, :3] * (1.0 - sa)
    return np.concatenate((rgb, out_a), axis=2)


def paste(canvas, arr, x, y):
    h, w = arr.shape[:2]
    x0, y0 = max(0, x), max(0, y)
    x1, y1 = min(canvas.shape[1], x + w), min(canvas.shape[0], y + h)
    if x1 <= x0 or y1 <= y0:
        return
    sx, sy = x0 - x, y0 - y
    part = arr[sy:sy + (y1 - y0), sx:sx + (x1 - x0)]
    canvas[y0:y1, x0:x1] = alpha_over(canvas[y0:y1, x0:x1], part)


def fill_rect(canvas, x, y, w, h, rgba):
    x0, y0 = max(0, x), max(0, y)
    x1, y1 = min(canvas.shape[1], x + w), min(canvas.shape[0], y + h)
    if x1 <= x0 or y1 <= y0:
        return
    patch = np.zeros((y1 - y0, x1 - x0, 4), dtype=np.float32)
    patch[:, :] = rgba
    canvas[y0:y1, x0:x1] = alpha_over(canvas[y0:y1, x0:x1], patch)


def build_player_ship_n():
    src = IMAGE_CACHE.get("player_ship")
    if src is None:
        reset_scene()
        make_ship()
        width, height = asset_list.size("player_ship_n")
        ortho_side_camera(width, height)
        add_lights(object_bounds_center())
        src = render_scene(width, height)
    height = src[:, :, 3] * (0.45 + 0.55 * np.mean(src[:, :, :3], axis=2))
    dx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * 5.0
    dy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * 5.0
    nx = -dx
    ny = -dy
    nz = np.ones_like(height)
    length = np.sqrt(nx * nx + ny * ny + nz * nz)
    nrm = np.zeros_like(src)
    nrm[:, :, 0] = nx / length * 0.5 + 0.5
    nrm[:, :, 1] = ny / length * 0.5 + 0.5
    nrm[:, :, 2] = nz / length * 0.5 + 0.5
    nrm[:, :, 3] = src[:, :, 3]
    finish_asset("player_ship_n", nrm)
    return nrm


def build_contact_sheet():
    cw, ch = 1600, 1000
    canvas = np.zeros((ch, cw, 4), dtype=np.float32)
    canvas[:, :, 0] = color("sheet")[0]
    canvas[:, :, 1] = color("sheet")[1]
    canvas[:, :, 2] = color("sheet")[2]
    canvas[:, :, 3] = 1.0
    for y in range(0, ch, 16):
        canvas[y:y + 1, :, :3] *= 0.78
    fill_rect(canvas, 24, 420, 964, 544, (0.08, 0.10, 0.14, 0.95))
    fill_rect(canvas, 1004, 420, 568, 544, (0.07, 0.08, 0.11, 0.80))
    fill_rect(canvas, 24, 24, 1548, 372, (0.065, 0.075, 0.10, 0.88))
    bw, bh = 960, 540
    bg = resize_nearest(IMAGE_CACHE["bg_layer_far"], bw, bh)
    bg = alpha_over(bg, resize_nearest(IMAGE_CACHE["bg_layer_mid"], bw, bh))
    bg = alpha_over(bg, resize_nearest(IMAGE_CACHE["bg_layer_near"], bw, bh))
    paste(canvas, bg, 26, 422)
    paste(canvas, resize_nearest(IMAGE_CACHE["player_ship"], 256, 128), 1024, 820)
    paste(canvas, IMAGE_CACHE["player_ship_thruster"], 1024, 744)
    paste(canvas, resize_nearest(IMAGE_CACHE["enemy_gunship"], 256, 128), 1036, 600)
    paste(canvas, resize_nearest(IMAGE_CACHE["enemy_drone"], 128, 128), 1380, 606)
    paste(canvas, resize_nearest(IMAGE_CACHE["boss_core"], 288, 192), 1232, 430)
    paste(canvas, resize_nearest(IMAGE_CACHE["boss_core"], 384, 256), 88, 78)
    paste(canvas, resize_nearest(IMAGE_CACHE["bullet_player"], 128, 64), 548, 196)
    paste(canvas, resize_nearest(IMAGE_CACHE["bullet_enemy"], 64, 64), 720, 196)
    paste(canvas, resize_nearest(IMAGE_CACHE["enemy_drone"], 192, 192), 900, 92)
    paste(canvas, resize_nearest(IMAGE_CACHE["enemy_gunship"], 384, 192), 1130, 100)
    path = os.path.join(OUT_DIR, asset_list.filename("contact_sheet"))
    write_png(path, canvas)
    print("audition rendered contact_sheet", cw, ch, flush=True)


BUILDERS = {name: globals()["build_" + name] for name in asset_list.ASSETS if name != "contact_sheet"}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    for name, builder in BUILDERS.items():
        print("audition building", name, flush=True)
        builder()
    print("audition building player_ship_n", flush=True)
    build_player_ship_n()
    print("audition building contact_sheet", flush=True)
    build_contact_sheet()
    print("audition complete", flush=True)


if __name__ == "__main__":
    main()
