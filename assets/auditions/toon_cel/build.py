"""Procedural toon/cel audition assets. Run from the repository root:
    blender -b -P assets/auditions/toon_cel/build.py
"""
import math
import os
import sys
import time
from array import array
from pathlib import Path

import bpy
from mathutils import Vector

SHARED = Path(__file__).resolve().parents[1] / "_shared"
sys.path.insert(0, str(SHARED))
import asset_list  # noqa: E402

OUT_DIR = Path(os.environ.get("AUDITION_OUT", str(Path(__file__).resolve().parent)))
OUT_DIR.mkdir(parents=True, exist_ok=True)
START_TIME = time.time()

STYLE = {
    "palette": {
        "ink": "#171427",
        "hull": "#39c7f4",
        "hull_deep": "#2274c9",
        "canopy": "#ffd35a",
        "trim": "#ff5f6d",
        "flame_outer": "#ff7b2f",
        "flame_inner": "#fff06a",
        "drone": "#8fe36f",
        "drone_dark": "#3b9a67",
        "gunship": "#b889ff",
        "gunship_dark": "#6b4bc7",
        "boss_shell": "#e24e78",
        "boss_dark": "#742b67",
        "boss_eye": "#ffe45c",
        "bullet_player": "#6ffff2",
        "bullet_player_core": "#ffffff",
        "bullet_enemy": "#ff4fa3",
        "bullet_enemy_core": "#ffd2ef",
        "sky_top": "#69c9ff",
        "sky_mid": "#8ee6ff",
        "sky_low": "#c7f6d8",
        "cloud": "#fff8d9",
        "cloud_shade": "#a9d9ff",
        "hill_far": "#62c784",
        "hill_dark": "#328d70",
        "mid_structure": "#5b62c9",
        "mid_roof": "#f7b64f",
        "near": "#27244f",
        "near_edge": "#54e0c7",
        "sheet_bg": "#202139",
        "sheet_panel": "#34365c",
        "sheet_card": "#45486f",
    },
    "tones": {"shadow": 0.38, "midtone": 0.98, "highlight": 1.32},
    "materials": {"roughness": 0.78, "metallic": 0.0, "specular": 0.18},
    "outline": {"thickness": 0.055, "background_thickness": 0.035, "color": "ink"},
    "lighting": {"key_energy": 720.0, "fill_energy": 240.0, "world_strength": 0.22},
    "render": {
        "engine": "BLENDER_EEVEE_NEXT",
        "samples": 8,
        "resolution_percentage": 100,
        "image_depth": "8",
        "view_transform": "Standard",
        "look": "None",
    },
    "camera": {"padding": 1.14, "distance": 30.0, "clip_end": 160.0},
    "background": {
        "period": 16.0,
        "terrain_samples": 96,
        "cloud_row": ((-6.2, 2.65, 1.0), (-1.0, 3.25, 0.78), (4.4, 2.35, 1.12)),
        "mid_towers": (-6.7, -2.4, 2.0, 6.2),
        "near_crystals": (-7.0, -3.4, 0.8, 4.9),
    },
}


def progress(message):
    print("[toon_cel %5.1fs] %s" % (time.time() - START_TIME, message), flush=True)


def srgb_channel(value):
    value /= 255.0
    return value / 12.92 if value <= 0.04045 else ((value + 0.055) / 1.055) ** 2.4


def color_hex(key_or_hex):
    value = STYLE["palette"].get(key_or_hex, key_or_hex)
    value = value.lstrip("#")
    return tuple(srgb_channel(int(value[i:i + 2], 16)) for i in (0, 2, 4)) + (1.0,)


def shade_rgba(color, factor):
    if factor <= 1.0:
        return tuple(c * factor for c in color[:3]) + (1.0,)
    return tuple(c + (1.0 - c) * min(1.0, (factor - 1.0) / 0.35) for c in color[:3]) + (1.0,)


def reset_scene():
    bpy.ops.object.mode_set(mode="OBJECT") if bpy.context.object and bpy.context.object.mode != "OBJECT" else None
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for datablocks in (bpy.data.cameras, bpy.data.lights):
        for block in list(datablocks):
            if block.users == 0:
                datablocks.remove(block)
    scene = bpy.context.scene
    scene.render.engine = STYLE["render"]["engine"]
    scene.eevee.taa_render_samples = STYLE["render"]["samples"]
    scene.render.resolution_percentage = STYLE["render"]["resolution_percentage"]
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = STYLE["render"]["image_depth"]
    scene.render.film_transparent = True
    scene.view_settings.view_transform = STYLE["render"]["view_transform"]
    scene.view_settings.look = STYLE["render"]["look"]
    scene.view_settings.exposure = 0.0
    scene.view_settings.gamma = 1.0
    world = bpy.data.worlds.new("ToonWorld") if not bpy.data.worlds else bpy.data.worlds[0]
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = color_hex("sky_mid")
    bg.inputs["Strength"].default_value = STYLE["lighting"]["world_strength"]


def make_toon_material(name, color_key):
    base = color_hex(color_key)
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    shader_rgb = nodes.new("ShaderNodeShaderToRGB")
    ramp = nodes.new("ShaderNodeValToRGB")
    bsdf.inputs["Base Color"].default_value = base
    bsdf.inputs["Roughness"].default_value = STYLE["materials"]["roughness"]
    bsdf.inputs["Metallic"].default_value = STYLE["materials"]["metallic"]
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = STYLE["materials"]["specular"]
    cr = ramp.color_ramp
    cr.interpolation = "CONSTANT"
    cr.elements.remove(cr.elements[1])
    first = cr.elements[0]
    first.position = 0.28
    first.color = shade_rgba(base, STYLE["tones"]["shadow"])
    mid = cr.elements.new(0.48)
    mid.color = shade_rgba(base, STYLE["tones"]["midtone"])
    high = cr.elements.new(0.70)
    high.color = shade_rgba(base, STYLE["tones"]["highlight"])
    links.new(bsdf.outputs["BSDF"], shader_rgb.inputs["Shader"])
    links.new(shader_rgb.outputs["Color"], ramp.inputs["Fac"])
    links.new(ramp.outputs["Color"], out.inputs["Surface"])
    return mat


def make_emission_material(name, color_key, strength=1.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    emission = nodes.new("ShaderNodeEmission")
    emission.inputs["Color"].default_value = color_hex(color_key)
    emission.inputs["Strength"].default_value = strength
    links.new(emission.outputs["Emission"], out.inputs["Surface"])
    return mat


def make_normal_material():
    mat = bpy.data.materials.new("Object-space normal preview")
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    emission = nodes.new("ShaderNodeEmission")
    geom = nodes.new("ShaderNodeNewGeometry")
    sep = nodes.new("ShaderNodeSeparateXYZ")
    comb = nodes.new("ShaderNodeCombineXYZ")
    invy = nodes.new("ShaderNodeMath")
    invy.operation = "MULTIPLY"
    invy.inputs[1].default_value = -1.0
    scales = []
    adds = []
    for axis in "XYZ":
        mult = nodes.new("ShaderNodeMath")
        mult.operation = "MULTIPLY"
        mult.inputs[1].default_value = 0.5
        add = nodes.new("ShaderNodeMath")
        add.operation = "ADD"
        add.inputs[1].default_value = 0.5
        scales.append(mult)
        adds.append(add)
    links.new(geom.outputs["Normal"], sep.inputs["Vector"])
    links.new(sep.outputs["X"], scales[0].inputs[0])
    links.new(sep.outputs["Z"], scales[1].inputs[0])
    links.new(sep.outputs["Y"], invy.inputs[0])
    links.new(invy.outputs[0], scales[2].inputs[0])
    for i, axis in enumerate("XYZ"):
        links.new(scales[i].outputs[0], adds[i].inputs[0])
        links.new(adds[i].outputs[0], comb.inputs[axis])
    links.new(comb.outputs["Vector"], emission.inputs["Color"])
    emission.inputs["Strength"].default_value = 1.0
    links.new(emission.outputs["Emission"], out.inputs["Surface"])
    return mat


def outline_material():
    mat = bpy.data.materials.get("Toon ink outline")
    if mat:
        return mat
    mat = make_emission_material("Toon ink outline", STYLE["outline"]["color"])
    if hasattr(mat, "use_backface_culling"):
        mat.use_backface_culling = True
    return mat


def material(name, color_key, emission=False):
    key = ("emit" if emission else "toon", color_key)
    existing = bpy.data.materials.get(str(key))
    if existing:
        return existing
    mat = make_emission_material(str(key), color_key) if emission else make_toon_material(str(key), color_key)
    mat.name = str(key)
    return mat


def finish_mesh(obj, mat, outline=True, thickness=None):
    if obj.type == "MESH":
        for poly in obj.data.polygons:
            poly.use_smooth = False
        if obj.data.materials:
            obj.data.materials[0] = mat
        else:
            obj.data.materials.append(mat)
        if outline:
            obj.data.materials.append(outline_material())
            mod = obj.modifiers.new("Inked silhouette", "SOLIDIFY")
            mod.thickness = -abs(thickness if thickness is not None else STYLE["outline"]["thickness"])
            mod.offset = 0.0
            mod.use_flip_normals = True
            mod.material_offset = 1
            mod.use_even_offset = True
    return obj


def apply_scale(obj):
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.select_set(False)


def cube(name, location, dimensions, mat, outline=True, rotation_y=0.0, emission=False):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=location)
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = dimensions
    obj.rotation_euler[1] = rotation_y
    apply_scale(obj)
    return finish_mesh(obj, material(name + "Mat", mat, emission), outline)


def uv_sphere(name, location, scale, mat, outline=True, segments=24, rings=12, emission=False):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=rings, location=location)
    obj = bpy.context.object
    obj.name = name
    obj.scale = (scale[0], scale[1], scale[2])
    apply_scale(obj)
    return finish_mesh(obj, material(name + "Mat", mat, emission), outline)


def cylinder(name, location, radius, depth, mat, axis="Y", vertices=24, outline=True, emission=False):
    rotation = (math.pi / 2.0, 0.0, 0.0) if axis == "Y" else ((0.0, math.pi / 2.0, 0.0) if axis == "X" else (0.0, 0.0, 0.0))
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth, location=location, rotation=rotation)
    obj = bpy.context.object
    obj.name = name
    return finish_mesh(obj, material(name + "Mat", mat, emission), outline)


def expanded_points(points, amount):
    def cross(ax, az, bx, bz):
        return ax * bz - az * bx

    count = len(points)
    expanded = []
    for i in range(count):
        prev = points[(i - 1) % count]
        cur = points[i]
        nxt = points[(i + 1) % count]
        lines = []
        for a, b in ((prev, cur), (cur, nxt)):
            dx, dz = b[0] - a[0], b[1] - a[1]
            length = max(math.hypot(dx, dz), 1e-6)
            nx, nz = dz / length, -dx / length
            lines.append(((a[0] + nx * amount, a[1] + nz * amount), (dx, dz)))
        (p1, d1), (p2, d2) = lines
        denom = cross(d1[0], d1[1], d2[0], d2[1])
        if abs(denom) < 1e-6:
            expanded.append((cur[0] + (lines[0][0][0] - prev[0] + lines[1][0][0] - cur[0]) * 0.5, cur[1] + (lines[0][0][1] - prev[1] + lines[1][0][1] - cur[1]) * 0.5))
        else:
            qx, qz = p2[0] - p1[0], p2[1] - p1[1]
            t = cross(qx, qz, d2[0], d2[1]) / denom
            expanded.append((p1[0] + d1[0] * t, p1[1] + d1[1] * t))
    return expanded


def prism(name, points_xz, depth, mat, xoff=0.0, yoff=0.0, zoff=0.0, outline=True, rotation_y=0.0, thickness=None):
    pts = [(float(x), float(z)) for x, z in points_xz]
    area = sum(pts[i][0] * pts[(i + 1) % len(pts)][1] - pts[(i + 1) % len(pts)][0] * pts[i][1] for i in range(len(pts))) * 0.5
    if area < 0.0:
        pts.reverse()
    line_width = abs(thickness if thickness is not None else STYLE["outline"]["thickness"])
    if outline and line_width > 0.0:
        backing = prism(name + " ink backing", expanded_points(pts, line_width), depth * 0.86, STYLE["outline"]["color"], xoff, yoff + depth * 0.46, zoff, False, rotation_y, thickness)
        backing.data.materials[0] = outline_material()
    n = len(pts)
    yf, yb = -depth * 0.5 + yoff, depth * 0.5 + yoff
    verts = [(x + xoff, yf, z + zoff) for x, z in pts] + [(x + xoff, yb, z + zoff) for x, z in pts]
    faces = [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))]
    for i in range(n):
        j = (i + 1) % n
        faces.append((i, j, n + j, n + i))
    mesh = bpy.data.meshes.new(name + "Mesh")
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.rotation_euler[1] = rotation_y
    return finish_mesh(obj, material(name + "Mat", mat), outline, thickness)


def diamond(name, center, width, height, depth, mat, angle=0.0, outline=True):
    x, z = center
    points = [(width * 0.5, 0.0), (0.0, height * 0.5), (-width * 0.5, 0.0), (0.0, -height * 0.5)]
    return prism(name, points, depth, mat, xoff=x, zoff=z, outline=outline, rotation_y=angle)


def point_camera(camera, target):
    direction = Vector(target) - camera.location
    camera.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()


def scene_bounds_xz(objects):
    mins = Vector((1e9, 1e9))
    maxs = Vector((-1e9, -1e9))
    for obj in objects:
        if obj.type != "MESH":
            continue
        for corner in obj.bound_box:
            world = obj.matrix_world @ Vector(corner)
            mins.x = min(mins.x, world.x)
            mins.y = min(mins.y, world.z)
            maxs.x = max(maxs.x, world.x)
            maxs.y = max(maxs.y, world.z)
    if mins.x > maxs.x:
        mins = Vector((-1.0, -1.0))
        maxs = Vector((1.0, 1.0))
    return mins, maxs


def add_camera(objects, width, height, explicit_width=None, center=None):
    aspect = width / height
    mins, maxs = scene_bounds_xz(objects)
    if center is None:
        cx = (mins.x + maxs.x) * 0.5
        cz = (mins.y + maxs.y) * 0.5
    else:
        cx, cz = center
    subject_w = maxs.x - mins.x
    subject_h = maxs.y - mins.y
    if explicit_width:
        ortho = explicit_width
    else:
        ortho = max(subject_w, subject_h * aspect) * STYLE["camera"]["padding"]
    data = bpy.data.cameras.new("SideOrtho")
    data.type = "ORTHO"
    data.ortho_scale = ortho
    data.clip_end = STYLE["camera"]["clip_end"]
    cam = bpy.data.objects.new("SideOrtho", data)
    bpy.context.collection.objects.link(cam)
    cam.location = (cx, -STYLE["camera"]["distance"], cz)
    point_camera(cam, (cx, 0.0, cz))
    bpy.context.scene.camera = cam
    return cam


def add_lights():
    def point(name, location, energy, color_key, size):
        data = bpy.data.lights.new(name, "POINT")
        data.energy = energy
        data.color = color_hex(color_key)[:3]
        data.shadow_soft_size = size
        obj = bpy.data.objects.new(name, data)
        obj.location = location
        bpy.context.collection.objects.link(obj)
    point("Key", (2.5, -6.0, 5.0), STYLE["lighting"]["key_energy"], "cloud", 2.0)
    point("Fill", (-4.0, -3.0, -2.5), STYLE["lighting"]["fill_energy"], "sky_top", 3.0)


def configure_output(name, transparent=True):
    w, h = asset_list.size(name)
    scene = bpy.context.scene
    scene.render.resolution_x = w
    scene.render.resolution_y = h
    scene.render.film_transparent = transparent
    path = OUT_DIR / asset_list.filename(name)
    scene.render.filepath = str(path)
    return path


def render_scene(name, objects, transparent=True, explicit_width=None, center=None, lights=True):
    configure_output(name, transparent)
    add_camera(objects, asset_list.size(name)[0], asset_list.size(name)[1], explicit_width, center)
    if lights:
        add_lights()
    bpy.ops.render.render(write_still=True)
    progress("rendered " + asset_list.filename(name))
    return OUT_DIR / asset_list.filename(name)


def create_ship_model(xoff=0.0, flame_variant=0, include_flame=True, normal_mode=False):
    objects = []
    hull = [
        (2.18, 0.04), (1.25, 0.38), (0.28, 0.48), (-1.32, 0.40),
        (-1.72, 0.18), (-1.58, -0.26), (-0.58, -0.45), (0.72, -0.34),
    ]
    wing = [(0.08, -0.20), (-0.88, -0.98), (-1.50, -0.90), (-0.70, -0.12)]
    tail = [(-1.18, 0.24), (-1.78, 0.90), (-2.02, 0.78), (-1.62, 0.10)]
    canopy = [(1.18, 0.34), (0.65, 0.72), (-0.02, 0.58), (0.25, 0.36)]
    nose = [(2.30, 0.03), (2.04, 0.15), (2.03, -0.08)]
    nozzle = [(-1.52, 0.22), (-1.92, 0.15), (-1.92, -0.20), (-1.47, -0.25)]
    parts = [
        ("Ship hull", hull, "hull", 0.72),
        ("Ship lower wing", wing, "hull_deep", 0.55),
        ("Ship tail fin", tail, "trim", 0.55),
        ("Ship canopy", canopy, "canopy", 0.78),
        ("Ship nose", nose, "trim", 0.74),
        ("Ship engine nozzle", nozzle, "ink", 0.78),
    ]
    for part_name, pts, col, depth in parts:
        objects.append(prism(part_name, pts, depth, col, xoff=xoff, outline=not normal_mode))
    if include_flame:
        lengths = (0.72, 0.95, 1.18, 0.88)
        waists = (0.36, 0.43, 0.34, 0.48)
        length = lengths[flame_variant % len(lengths)]
        waist = waists[flame_variant % len(waists)]
        outer = [(-1.82, 0.28), (-1.98 - length, 0.0), (-1.82, -0.28), (-1.67, 0.0)]
        inner_len = length * (0.66 + 0.08 * (flame_variant % 2))
        inner = [(-1.83, 0.15), (-1.91 - inner_len, 0.0), (-1.83, -0.15), (-1.72, 0.0)]
        objects.append(prism("Flame outer", outer, 0.45, "flame_outer", xoff=xoff, outline=not normal_mode))
        objects.append(prism("Flame inner", [(-1.83, waist * 0.42), (-1.91 - inner_len, 0.0), (-1.83, -waist * 0.42), (-1.72, 0.0)], 0.47, "flame_inner", xoff=xoff, outline=False))
    stripe = [(-0.45, 0.12), (0.60, 0.16), (0.52, 0.02), (-0.56, -0.03)]
    objects.append(prism("Ship speed stripe", stripe, 0.76, "cloud", xoff=xoff, outline=False))
    if normal_mode:
        normal_mat = make_normal_material()
        for obj in objects:
            obj.data.materials.clear()
            obj.data.materials.append(normal_mat)
            for mod in list(obj.modifiers):
                obj.modifiers.remove(mod)
    return objects


def build_player_ship():
    reset_scene()
    objects = create_ship_model(flame_variant=1)
    render_scene("player_ship", objects)


def write_four_frame_strip(name, cell_width, frame_builder):
    objects = []
    for frame in range(4):
        xoff = (frame - 1.5) * cell_width
        objects.extend(frame_builder(frame, xoff))
    return render_scene(name, objects, explicit_width=cell_width * 4.0, center=(0.0, 0.0))


def build_player_ship_thruster():
    reset_scene()
    write_four_frame_strip(
        "player_ship_thruster",
        5.8,
        lambda frame, xoff: create_ship_model(xoff=xoff, flame_variant=frame, include_flame=True),
    )


def build_player_ship_n():
    reset_scene()
    objects = create_ship_model(flame_variant=1, normal_mode=True)
    render_scene("player_ship_n", objects, lights=False)


def build_enemy_drone():
    reset_scene()
    objects = []
    objects.append(uv_sphere("Drone shell", (0.0, 0.0, 0.0), (1.25, 0.55, 1.0), "drone"))
    objects.append(cylinder("Drone eye rim", (0.58, -0.48, 0.08), 0.42, 0.20, "ink", axis="Y"))
    objects.append(uv_sphere("Drone eye", (0.62, -0.62, 0.08), (0.25, 0.12, 0.25), "flame_inner", outline=False, emission=True))
    objects.append(prism("Drone top horn", [(-0.15, 0.72), (0.18, 1.38), (0.48, 0.68)], 0.48, "trim"))
    objects.append(prism("Drone rear fin", [(-1.02, 0.28), (-1.72, 0.58), (-1.40, -0.02)], 0.48, "drone_dark"))
    objects.append(prism("Drone lower fin", [(-0.28, -0.76), (-0.88, -1.30), (-0.95, -0.54)], 0.48, "drone_dark"))
    objects.append(uv_sphere("Drone belly bolt", (-0.15, -0.50, -0.25), (0.23, 0.12, 0.23), "cloud", outline=False))
    render_scene("enemy_drone", objects)


def build_enemy_gunship():
    reset_scene()
    hull = [(2.10, 0.05), (1.24, 0.48), (-0.72, 0.58), (-1.72, 0.24), (-1.50, -0.38), (0.18, -0.54), (1.25, -0.30)]
    objects = [prism("Gunship hull", hull, 0.86, "gunship")]
    objects.append(prism("Gunship canopy", [(0.76, 0.42), (0.10, 0.76), (-0.48, 0.48)], 0.91, "canopy"))
    objects.append(prism("Gunship upper fin", [(-0.95, 0.35), (-1.58, 1.02), (-1.82, 0.85), (-1.40, 0.12)], 0.62, "gunship_dark"))
    objects.append(prism("Gunship lower wing", [(0.15, -0.26), (-0.92, -1.05), (-1.40, -0.92), (-0.48, -0.10)], 0.64, "gunship_dark"))
    objects.append(cylinder("Gunship cannon", (1.92, -0.65, -0.13), 0.13, 1.15, "ink", axis="X", vertices=16))
    objects.append(cylinder("Gunship muzzle", (2.43, -0.65, -0.13), 0.20, 0.24, "trim", axis="X", vertices=16))
    objects.append(cylinder("Gunship engine", (-1.48, -0.02, -0.02), 0.34, 0.28, "ink", axis="X", vertices=20))
    objects.append(uv_sphere("Gunship engine glow", (-1.68, -0.02, -0.02), (0.12, 0.27, 0.27), "flame_outer", outline=False, emission=True))
    render_scene("enemy_gunship", objects)


def radial_spike(name, angle, inner_r, outer_r, width, mat):
    direction = Vector((math.cos(angle), math.sin(angle)))
    side = Vector((-direction.y, direction.x)) * width
    base = direction * inner_r
    tip = direction * outer_r
    points = [(base.x + side.x, base.y + side.y), (tip.x, tip.y), (base.x - side.x, base.y - side.y)]
    return prism(name, points, 0.68, mat)


def build_boss_core():
    reset_scene()
    objects = []
    for i, angle in enumerate((0.0, math.pi * 0.25, math.pi * 0.5, math.pi * 0.75, math.pi, math.pi * 1.25, math.pi * 1.5, math.pi * 1.75)):
        objects.append(radial_spike("Boss spike %02d" % i, angle, 1.82, 2.72 if i % 2 == 0 else 2.42, 0.30, "boss_dark"))
    objects.append(cylinder("Boss outer shell", (0.0, 0.0, 0.0), 2.02, 0.82, "boss_shell", axis="Y", vertices=32))
    objects.append(cylinder("Boss armor ring", (0.0, -0.47, 0.0), 1.48, 0.24, "boss_dark", axis="Y", vertices=32))
    objects.append(cylinder("Boss inner core", (0.0, -0.64, 0.0), 1.02, 0.18, "boss_eye", axis="Y", vertices=24, emission=True))
    objects.append(cylinder("Boss pupil", (0.34, -0.76, 0.0), 0.36, 0.12, "ink", axis="Y", vertices=20))
    objects.append(prism("Boss jaw upper", [(-1.18, 0.40), (1.05, 0.56), (1.42, 0.24), (-0.82, 0.10)], 0.94, "boss_shell"))
    objects.append(prism("Boss jaw lower", [(-1.10, -0.42), (1.28, -0.28), (0.92, -0.66), (-0.72, -0.78)], 0.94, "boss_shell"))
    objects.append(uv_sphere("Boss left bolt", (-1.18, -0.53, 0.98), (0.20, 0.10, 0.20), "canopy", outline=False))
    objects.append(uv_sphere("Boss right bolt", (1.18, -0.53, 0.98), (0.20, 0.10, 0.20), "canopy", outline=False))
    objects.append(uv_sphere("Boss lower bolt", (0.0, -0.53, -1.28), (0.20, 0.10, 0.20), "canopy", outline=False))
    render_scene("boss_core", objects)


def build_bullet_player():
    reset_scene()
    objects = []
    objects.append(uv_sphere("Player bullet ink rim", (0.0, 0.16, 0.0), (1.38, 0.18, 0.59), "ink", outline=False, emission=True))
    objects.append(uv_sphere("Player bullet aura", (0.0, 0.0, 0.0), (1.30, 0.20, 0.52), "bullet_player", emission=True))
    objects.append(uv_sphere("Player bullet core", (0.20, -0.08, 0.0), (0.88, 0.16, 0.28), "bullet_player_core", outline=False, emission=True))
    objects.append(prism("Player bullet nose", [(1.24, 0.0), (0.72, 0.28), (0.72, -0.28)], 0.25, "bullet_player", outline=False))
    render_scene("bullet_player", objects)


def build_bullet_enemy():
    reset_scene()
    objects = []
    objects.append(uv_sphere("Enemy bullet ink rim", (0.0, 0.16, 0.0), (0.64, 0.20, 0.64), "ink", outline=False, emission=True))
    objects.append(uv_sphere("Enemy bullet aura", (0.0, 0.0, 0.0), (0.56, 0.24, 0.56), "bullet_enemy", emission=True))
    objects.append(uv_sphere("Enemy bullet core", (0.08, -0.12, 0.05), (0.31, 0.13, 0.31), "bullet_enemy_core", outline=False, emission=True))
    objects.append(prism("Enemy bullet barb", [(-0.24, 0.34), (-0.62, 0.0), (-0.24, -0.34)], 0.28, "trim"))
    render_scene("bullet_enemy", objects)


def add_background_lights():
    add_lights()


def periodic_terrain(name, bottom, base, amp1, amp2, phase, color, yoff, thickness=None):
    period = STYLE["background"]["period"]
    n = STYLE["background"]["terrain_samples"]
    xs = [-period * 0.5 + period * i / n for i in range(n + 1)]

    def height(x):
        u = 2.0 * math.pi * x / period
        return base + amp1 * math.sin(u + phase) + amp2 * math.sin(2.0 * u + phase * 0.37)

    verts = []
    for x in xs:
        z = height(x)
        verts.extend(((x, yoff - 0.08, z), (x, yoff - 0.08, bottom), (x, yoff + 0.08, z), (x, yoff + 0.08, bottom)))
    faces = []
    for i in range(n):
        a, b = i * 4, (i + 1) * 4
        faces.append((a, b, b + 1, a + 1))
        faces.append((a + 2, a + 3, b + 3, b + 2))
        faces.append((a, a + 2, b + 2, b))
        faces.append((a + 1, b + 1, b + 3, a + 3))
    faces.append((0, 1, 3, 2))
    last = n * 4
    faces.append((last, last + 2, last + 3, last + 1))
    mesh = bpy.data.meshes.new(name + "Mesh")
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return finish_mesh(obj, material(name + "Mat", color, emission=True), True, thickness if thickness is not None else STYLE["outline"]["background_thickness"])


def cloud_cluster(name, cx, cz, scale, yoff=0.5):
    objects = []
    blobs = ((-0.72, -0.04, 0.62), (-0.25, 0.20, 0.76), (0.34, 0.12, 0.68), (0.82, -0.08, 0.48), (0.0, -0.16, 0.72))
    for i, (ox, oz, radius) in enumerate(blobs):
        objects.append(uv_sphere(name + " blob %d" % i, (cx + ox * scale, yoff, cz + oz * scale), (radius * scale, 0.14, radius * 0.72 * scale), "cloud", True, 20, 10, emission=True))
    objects.append(cube(name + " shade", (cx + 0.10 * scale, yoff - 0.03, cz - 0.34 * scale), (1.45 * scale, 0.10, 0.18 * scale), "cloud_shade", False, emission=True))
    return objects


def duplicate_periodic(objects):
    period = STYLE["background"]["period"]
    originals = list(objects)
    for obj in originals:
        if abs(obj.location.x) > period * 0.31:
            for shift in (-period, period):
                dup = obj.copy()
                dup.data = obj.data.copy()
                dup.location.x = obj.location.x + shift
                bpy.context.collection.objects.link(dup)
                objects.append(dup)
    return objects


def setup_background_scene(name, opaque):
    reset_scene()
    configure_output(name, transparent=not opaque)
    period = STYLE["background"]["period"]
    data = bpy.data.cameras.new("BackgroundOrtho")
    data.type = "ORTHO"
    data.ortho_scale = period
    data.clip_end = STYLE["camera"]["clip_end"]
    cam = bpy.data.objects.new("BackgroundOrtho", data)
    bpy.context.collection.objects.link(cam)
    cam.location = (0.0, -STYLE["camera"]["distance"], 0.0)
    point_camera(cam, (0.0, 0.0, 0.0))
    bpy.context.scene.camera = cam
    return period


def force_tile_edges(path):
    img = bpy.data.images.load(str(path), check_existing=False)
    w, h = img.size
    stride = w * 4
    pixels = array("f", [0.0]) * (w * h * 4)
    img.pixels.foreach_get(pixels)
    for y in range(h):
        row = y * stride
        pixels[row + stride - 4:row + stride] = pixels[row:row + 4]
    img.pixels.foreach_set(pixels)
    img.update()
    img.save()
    bpy.data.images.remove(img)


def render_background(name, objects, opaque=False):
    setup_background_scene(name, opaque)
    add_background_lights()
    bpy.ops.render.render(write_still=True)
    path = OUT_DIR / asset_list.filename(name)
    force_tile_edges(path)
    progress("rendered " + asset_list.filename(name))
    return path


def build_bg_layer_far():
    objects = []
    period = setup_background_scene("bg_layer_far", opaque=True)
    cube("Sky top band", (0.0, 2.8, 3.35), (period + 0.2, 0.12, 2.5), "sky_top", False, emission=True)
    cube("Sky middle band", (0.0, 2.9, 1.25), (period + 0.2, 0.12, 1.8), "sky_mid", False, emission=True)
    cube("Sky low band", (0.0, 3.0, -1.75), (period + 0.2, 0.12, 4.4), "sky_low", False, emission=True)
    objects.append(uv_sphere("Toon sun", (-4.9, 1.8, 2.2), (0.92, 0.10, 0.92), "flame_inner", True, 24, 12, emission=True))
    for i, (cx, cz, sc) in enumerate(STYLE["background"]["cloud_row"]):
        objects.extend(cloud_cluster("Far cloud %d" % i, cx, cz, sc, yoff=1.2))
    objects = duplicate_periodic(objects)
    objects.append(periodic_terrain("Far rounded hills", -4.6, -1.85, 0.55, 0.24, 0.2, "hill_far", 0.8))
    objects.append(periodic_terrain("Far dark hills", -4.6, -2.65, 0.48, 0.18, 2.1, "hill_dark", 0.45))
    add_background_lights()
    bpy.ops.render.render(write_still=True)
    path = OUT_DIR / asset_list.filename("bg_layer_far")
    force_tile_edges(path)
    progress("rendered " + asset_list.filename("bg_layer_far"))


def tower(name, x, zbase, width, height, color):
    objects = []
    objects.append(cube(name + " shaft", (x, 0.7, zbase + height * 0.5), (width, 0.45, height), color, True, emission=True))
    roof = [(width * 0.68, 0.0), (0.0, width * 0.72), (-width * 0.68, 0.0)]
    objects.append(prism(name + " roof", roof, 0.50, "mid_roof", xoff=x, yoff=0.68, zoff=zbase + height, outline=True))
    for row in range(2):
        for col in range(2):
            wx = x + (col - 0.5) * width * 0.34
            wz = zbase + height * (0.30 + row * 0.25)
            objects.append(cube(name + " window", (wx, 0.42, wz), (width * 0.15, 0.08, height * 0.09), "flame_inner", False, emission=True))
    return objects


def build_bg_layer_mid():
    objects = []
    period = setup_background_scene("bg_layer_mid", opaque=False)
    for i, x in enumerate(STYLE["background"]["mid_towers"]):
        height = 2.0 + (i % 2) * 0.75
        width = 0.76 + (i % 3) * 0.12
        objects.extend(tower("Mid tower %d" % i, x, -3.75, width, height, "mid_structure"))
    objects.append(periodic_terrain("Mid floating ridge", -4.7, -3.30, 0.34, 0.14, 1.0, "mid_structure", 0.25))
    for i, (cx, cz, sc) in enumerate(((-5.3, -0.9, 0.62), (1.2, -1.15, 0.50), (6.1, -0.65, 0.56))):
        objects.extend(cloud_cluster("Mid cloud %d" % i, cx, cz, sc, yoff=0.0))
    objects = duplicate_periodic(objects)
    add_background_lights()
    bpy.ops.render.render(write_still=True)
    path = OUT_DIR / asset_list.filename("bg_layer_mid")
    force_tile_edges(path)
    progress("rendered " + asset_list.filename("bg_layer_mid"))


def crystal(name, x, zbase, height, width):
    points = [(width * 0.5, 0.0), (width * 0.26, height * 0.78), (0.0, height), (-width * 0.34, height * 0.66), (-width * 0.5, 0.0)]
    obj = prism(name, points, 0.72, "near", xoff=x, yoff=-0.2, zoff=zbase, outline=True, thickness=0.045)
    stripe = prism(name + " glow", [(width * 0.12, height * 0.12), (width * 0.04, height * 0.70), (-width * 0.08, height * 0.55), (-width * 0.02, height * 0.12)], 0.76, "near_edge", xoff=x, yoff=-0.24, zoff=zbase, outline=False)
    return [obj, stripe]


def build_bg_layer_near():
    objects = []
    period = setup_background_scene("bg_layer_near", opaque=False)
    objects.append(periodic_terrain("Near foreground", -4.7, -3.92, 0.34, 0.16, 2.6, "near", -0.35, 0.055))
    for i, x in enumerate(STYLE["background"]["near_crystals"]):
        objects.extend(crystal("Near crystal %d" % i, x, -4.12, 1.55 + (i % 2) * 0.65, 0.80 + (i % 3) * 0.16))
    for i, x in enumerate((-5.7, -0.9, 3.6)):
        objects.append(cube("Near pipe %d" % i, (x, -0.45, -3.88), (1.1, 0.55, 0.32), "near", True, rotation_y=(-0.16 + i * 0.14), emission=True))
    objects = duplicate_periodic(objects)
    add_background_lights()
    bpy.ops.render.render(write_still=True)
    path = OUT_DIR / asset_list.filename("bg_layer_near")
    force_tile_edges(path)
    progress("rendered " + asset_list.filename("bg_layer_near"))


def texture_material(img):
    mat = bpy.data.materials.new("Sheet texture " + img.name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    mix = nodes.new("ShaderNodeMixShader")
    transparent = nodes.new("ShaderNodeBsdfTransparent")
    emission = nodes.new("ShaderNodeEmission")
    tex = nodes.new("ShaderNodeTexImage")
    tex.image = img
    tex.interpolation = "Linear"
    links.new(tex.outputs["Color"], emission.inputs["Color"])
    links.new(tex.outputs["Alpha"], mix.inputs[0])
    links.new(transparent.outputs[0], mix.inputs[1])
    links.new(emission.outputs[0], mix.inputs[2])
    links.new(mix.outputs[0], out.inputs["Surface"])
    emission.inputs["Strength"].default_value = 1.0
    return mat


def textured_quad(name, image_path, center, width, height, y):
    img = bpy.data.images.load(str(image_path), check_existing=False)
    cx, cz = center
    verts = [
        (cx - width / 2, y, cz - height / 2),
        (cx + width / 2, y, cz - height / 2),
        (cx + width / 2, y, cz + height / 2),
        (cx - width / 2, y, cz + height / 2),
    ]
    mesh = bpy.data.meshes.new(name + "Mesh")
    mesh.from_pydata(verts, [], [(0, 1, 2, 3)])
    mesh.update()
    uv = mesh.uv_layers.new(name="UVMap")
    for poly in mesh.polygons:
        for li in poly.loop_indices:
            vi = mesh.loops[li].vertex_index
            uv.data[li].uv = ((vi in (1, 2)), (vi in (2, 3)))
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(texture_material(img))
    return obj


def panel(name, center, width, height, color, y):
    return cube(name, (center[0], y, center[1]), (width, 0.10, height), color, True, emission=True)


def fit_size(asset_name, max_w, max_h):
    w, h = asset_list.size(asset_name)
    scale = min(max_w / w, max_h / h)
    return w * scale, h * scale


def build_contact_sheet():
    reset_scene()
    name = "contact_sheet"
    configure_output(name, transparent=False)
    bpy.context.scene.render.resolution_x = 1600
    bpy.context.scene.render.resolution_y = 900
    period = 16.0
    data = bpy.data.cameras.new("SheetOrtho")
    data.type = "ORTHO"
    data.ortho_scale = period
    cam = bpy.data.objects.new("SheetOrtho", data)
    bpy.context.collection.objects.link(cam)
    cam.location = (0.0, -30.0, 0.0)
    point_camera(cam, (0.0, 0.0, 0.0))
    bpy.context.scene.camera = cam
    panel("Sheet backdrop", (0.0, 0.0), 17.0, 10.0, "sheet_bg", 2.8)
    panel("Background panel", (-4.0, 1.72), 7.35, 4.20, "sheet_panel", 1.7)
    panel("Boss panel", (4.0, 1.72), 7.35, 4.20, "sheet_panel", 1.7)
    textured_quad("Sheet far", OUT_DIR / asset_list.filename("bg_layer_far"), (-4.0, 1.72), 7.05, 3.97, 1.25)
    textured_quad("Sheet mid", OUT_DIR / asset_list.filename("bg_layer_mid"), (-4.0, 1.72), 7.05, 3.97, 1.05)
    textured_quad("Sheet near", OUT_DIR / asset_list.filename("bg_layer_near"), (-4.0, 1.72), 7.05, 3.97, 0.85)
    bw, bh = fit_size("boss_core", 5.0, 3.45)
    textured_quad("Sheet boss", OUT_DIR / asset_list.filename("boss_core"), (4.0, 1.72), bw, bh, 0.75)
    cards = (
        ("player_ship", -6.75, 1.75, 0.92),
        ("player_ship_thruster", -4.45, 2.05, 0.72),
        ("enemy_drone", -2.15, 1.35, 1.35),
        ("enemy_gunship", 0.15, 1.85, 0.95),
        ("bullet_player", 2.45, 1.35, 0.78),
        ("bullet_enemy", 4.65, 0.95, 0.95),
        ("player_ship_n", 6.75, 1.75, 0.92),
    )
    for asset, x, maxw, maxh in cards:
        panel("Card " + asset, (x, -2.35), 2.12, 3.05, "sheet_card", 1.15)
        fw, fh = fit_size(asset, maxw, maxh)
        textured_quad("Sheet " + asset, OUT_DIR / asset_list.filename(asset), (x, -2.20), fw, fh, 0.55)
    bpy.ops.render.render(write_still=True)
    progress("rendered " + asset_list.filename("contact_sheet"))


BUILDERS = {
    "player_ship": build_player_ship,
    "player_ship_thruster": build_player_ship_thruster,
    "enemy_drone": build_enemy_drone,
    "enemy_gunship": build_enemy_gunship,
    "boss_core": build_boss_core,
    "bullet_player": build_bullet_player,
    "bullet_enemy": build_bullet_enemy,
    "bg_layer_far": build_bg_layer_far,
    "bg_layer_mid": build_bg_layer_mid,
    "bg_layer_near": build_bg_layer_near,
    "player_ship_n": build_player_ship_n,
}


def main():
    progress("starting procedural toon/cel audition")
    for asset_name, builder in BUILDERS.items():
        progress("building " + asset_name)
        builder()
    progress("building contact_sheet")
    build_contact_sheet()
    progress("finished all assets")


if __name__ == "__main__":
    main()
