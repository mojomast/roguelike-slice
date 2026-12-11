"""Procedural low-poly flat-shaded audition assets for the side-scrolling shooter.

Run from the repository root:
    blender -b -P assets/auditions/lowpoly_flat/build.py
"""

import binascii
import math
import os
import struct
import sys
import zlib

import bpy
import numpy as np
from mathutils import Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
SHARED_DIR = os.path.normpath(os.path.join(SCRIPT_DIR, "..", "_shared"))
if SHARED_DIR not in sys.path:
    sys.path.insert(0, SHARED_DIR)
import asset_list  # noqa: E402

OUT_DIR = SCRIPT_DIR

STYLE = {
    "palette": {
        "ink": "#111827",
        "sky": "#23375f",
        "hull": "#2f80ed",
        "hull_light": "#56ccf2",
        "hull_dark": "#1c4f91",
        "enemy": "#eb5757",
        "enemy_dark": "#8f2d46",
        "accent": "#f2994a",
        "flame": "#f2c94c",
        "core": "#9b51e0",
    },
    "materials": {
        "roughness": 0.92,
        "metallic": 0.0,
    },
    "shading": {
        "smooth": False,
        "cavity": True,
    },
    "outline": {
        "enabled": False,
        "width": 0.03,
        "color": "ink",
    },
    "render": {
        "engine": "BLENDER_WORKBENCH",
        "lighting": "STUDIO",
        "samples": 5,
        "resolution_scale": 100,
        "film_transparent": True,
    },
    "camera": {
        "margin": 1.08,
        "distance": 30.0,
        "background_period": 32.0,
    },
    "background": {
        "far_colors": ("hull_dark", "ink"),
        "mid_colors": ("hull_dark", "ink", "core"),
        "near_colors": ("ink", "hull_dark", "accent"),
    },
}

_MATERIALS = {}


def rgb01(key):
    """Return the STYLE palette color as Blender floating-point RGB."""
    value = STYLE["palette"][key].lstrip("#")
    return tuple(int(value[i:i + 2], 16) / 255.0 for i in (0, 2, 4))


def rgb255(key):
    value = STYLE["palette"][key].lstrip("#")
    return tuple(int(value[i:i + 2], 16) for i in (0, 2, 4))


def reset_scene():
    """Remove all scene data so every asset starts from a clean, modular build."""
    global _MATERIALS
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for collection in (bpy.data.meshes, bpy.data.curves, bpy.data.cameras,
                       bpy.data.lights, bpy.data.materials):
        for datablock in list(collection):
            if datablock.users == 0:
                collection.remove(datablock)
    _MATERIALS = {}


def make_material(color_key):
    """Make or reuse a simple emission-free diffuse material from STYLE."""
    if color_key in _MATERIALS:
        return _MATERIALS[color_key]
    mat = bpy.data.materials.new("LP_" + color_key)
    color = rgb01(color_key)
    mat.diffuse_color = (*color, 1.0)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (*color, 1.0)
        bsdf.inputs["Roughness"].default_value = STYLE["materials"]["roughness"]
        bsdf.inputs["Metallic"].default_value = STYLE["materials"]["metallic"]
    _MATERIALS[color_key] = mat
    return mat


def configure_render(width, height, engine=None):
    scene = bpy.context.scene
    render_style = STYLE["render"]
    scene.render.engine = engine or render_style["engine"]
    if scene.render.engine == "BLENDER_EEVEE_NEXT":
        scene.eevee.taa_render_samples = min(16, int(render_style["samples"]))
    elif scene.render.engine == "BLENDER_WORKBENCH":
        scene.display.render_aa = str(min(16, int(render_style["samples"])))
        scene.display.shading.light = render_style["lighting"]
        scene.display.shading.color_type = "MATERIAL"
        scene.display.shading.show_shadows = True
        scene.display.shading.show_cavity = STYLE["shading"]["cavity"]
        scene.display.shading.cavity_type = "WORLD"
    scene.render.resolution_x = width
    scene.render.resolution_y = height
    scene.render.resolution_percentage = int(render_style["resolution_scale"])
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    scene.render.film_transparent = bool(render_style["film_transparent"])
    scene.view_settings.view_transform = "Standard"


def add_soft_lights():
    """Add a large key and weak fill for Eevee; Workbench uses its studio light."""
    key_data = bpy.data.lights.new("SoftKey", type="AREA")
    key_data.energy = 450.0
    key_data.shape = "DISK"
    key_data.size = 5.0
    key = bpy.data.objects.new("SoftKey", key_data)
    bpy.context.collection.objects.link(key)
    key.location = (-4.0, -7.0, 7.0)
    key.rotation_euler = (Vector((0.0, 0.0, 0.0)) - key.location).to_track_quat("-Z", "Y").to_euler()

    fill_data = bpy.data.lights.new("SoftFill", type="AREA")
    fill_data.energy = 120.0
    fill_data.size = 6.0
    fill = bpy.data.objects.new("SoftFill", fill_data)
    bpy.context.collection.objects.link(fill)
    fill.location = (5.0, -5.0, -3.0)
    fill.rotation_euler = (Vector((0.0, 0.0, 0.0)) - fill.location).to_track_quat("-Z", "Y").to_euler()


def mesh_object(name, verts, faces, material_keys, face_materials=None):
    mesh = bpy.data.meshes.new(name + "_mesh")
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    for key in material_keys:
        mesh.materials.append(make_material(key))
    for index, poly in enumerate(mesh.polygons):
        poly.use_smooth = bool(STYLE["shading"]["smooth"])
        if face_materials and index < len(face_materials):
            poly.material_index = face_materials[index]
    return obj


def add_plate(name, points_xz, depth, material_key, y=0.0, xoff=0.0, zoff=0.0,
              side_key=None):
    """Add an extruded screen-space polygon; points are (x, z), ordered CCW."""
    n = len(points_xz)
    front_y = y - depth * 0.5
    back_y = y + depth * 0.5
    verts = [(x + xoff, front_y, z + zoff) for x, z in points_xz]
    verts += [(x + xoff, back_y, z + zoff) for x, z in points_xz]
    faces = [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))]
    for i in range(n):
        j = (i + 1) % n
        faces.append((i, j, n + j, n + i))
    keys = [material_key]
    face_mats = [0, 0]
    if side_key:
        keys.append(side_key)
        face_mats += [1] * n
    else:
        face_mats += [0] * n
    return mesh_object(name, verts, faces, keys, face_mats)


def add_triangles(name, triangles, material_keys):
    """Add independent flat triangles. Vertices are full (x, y, z) triples."""
    verts = []
    faces = []
    face_mats = []
    for tri_index, tri in enumerate(triangles):
        pts = [Vector(p) for p in tri]
        normal = (pts[1] - pts[0]).cross(pts[2] - pts[0])
        if normal.y > 0.0:
            pts = [pts[0], pts[2], pts[1]]
        base = len(verts)
        verts.extend(tuple(p) for p in pts)
        faces.append((base, base + 1, base + 2))
        face_mats.append(tri_index % len(material_keys))
    return mesh_object(name, verts, faces, list(material_keys), face_mats)


def add_octahedron(name, center, scale, material_keys, rotation=0.0):
    cx, cy, cz = center
    sx, sy, sz = scale
    verts = [
        (cx + sx, cy, cz), (cx - sx, cy, cz),
        (cx, cy - sy, cz), (cx, cy + sy, cz),
        (cx, cy, cz + sz), (cx, cy, cz - sz),
    ]
    faces = [
        (0, 2, 4), (2, 1, 4), (1, 3, 4), (3, 0, 4),
        (2, 0, 5), (1, 2, 5), (3, 1, 5), (0, 3, 5),
    ]
    center_vec = Vector(center)
    oriented = []
    for face in faces:
        pts = [Vector(verts[i]) for i in face]
        normal = (pts[1] - pts[0]).cross(pts[2] - pts[0])
        midpoint = (pts[0] + pts[1] + pts[2]) / 3.0
        if normal.dot(midpoint - center_vec) < 0.0:
            face = (face[0], face[2], face[1])
        oriented.append(face)
    obj = mesh_object(name, verts, oriented, list(material_keys),
                      [i % len(material_keys) for i in range(len(faces))])
    obj.rotation_euler[1] = rotation
    return obj


def regular_points(cx, cz, radius, count, phase=0.0, squash_x=1.0, squash_z=1.0):
    return [
        (cx + math.cos(phase + math.tau * i / count) * radius * squash_x,
         cz + math.sin(phase + math.tau * i / count) * radius * squash_z)
        for i in range(count)
    ]


def shifted(points, xoff):
    return [(x + xoff, z) for x, z in points]


def scene_bounds(objects):
    min_x = min_z = float("inf")
    max_x = max_z = float("-inf")
    for obj in objects:
        if obj.type != "MESH":
            continue
        for vert in obj.data.vertices:
            co = obj.matrix_world @ vert.co
            min_x = min(min_x, co.x)
            max_x = max(max_x, co.x)
            min_z = min(min_z, co.z)
            max_z = max(max_z, co.z)
    return min_x, max_x, min_z, max_z


def add_side_camera(center_x, center_z, ortho_scale):
    cam_data = bpy.data.cameras.new("SideCamera")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = ortho_scale
    cam_data.clip_start = 0.01
    cam_data.clip_end = 120.0
    cam = bpy.data.objects.new("SideCamera", cam_data)
    bpy.context.collection.objects.link(cam)
    cam.location = (center_x, -STYLE["camera"]["distance"], center_z)
    cam.rotation_euler = (math.pi * 0.5, 0.0, 0.0)
    bpy.context.scene.camera = cam
    return cam


def frame_objects(objects, width, height):
    aspect = width / float(height)
    min_x, max_x, min_z, max_z = scene_bounds(objects)
    span_x = max_x - min_x
    span_z = max_z - min_z
    margin = STYLE["camera"]["margin"]
    # Blender's ortho_scale is the horizontal width; height follows the aspect.
    ortho = max(span_x, span_z * aspect) * margin
    return add_side_camera((min_x + max_x) * 0.5, (min_z + max_z) * 0.5, ortho)


def render_png(name):
    width, height = asset_list.size(name)
    configure_render(width, height)
    scene = bpy.context.scene
    scene.render.filepath = os.path.join(OUT_DIR, asset_list.filename(name))
    bpy.ops.render.render(write_still=True)
    print("[lowpoly_flat] wrote " + asset_list.filename(name), flush=True)


def render_sprite(name, objects):
    width, height = asset_list.size(name)
    frame_objects(objects, width, height)
    render_png(name)


def add_ship_geometry(xoff=0.0, flame_variant=None):
    """Build the chunky player ship, optionally with one flame shape variant."""
    objects = []
    upper_wing = [(-1.95, 0.04), (-0.30, 0.20), (-1.22, 1.02)]
    lower_wing = [(-1.95, -0.04), (-1.18, -0.92), (-0.25, -0.20)]
    body = [
        (-2.25, -0.27), (-0.72, -0.52), (1.22, -0.32),
        (2.28, 0.0), (1.20, 0.30), (-0.55, 0.52), (-2.25, 0.27),
    ]
    nose_panel = [(0.82, -0.24), (2.16, 0.0), (0.82, 0.24), (1.18, 0.0)]
    canopy = [(-0.15, 0.23), (0.34, 0.19), (0.93, 0.06), (0.35, 0.47)]
    tail_panel = [(-2.18, -0.22), (-1.36, -0.36), (-1.52, 0.34), (-2.18, 0.22)]
    fin = [(-1.92, 0.22), (-1.42, 0.78), (-1.10, 0.28)]
    nozzle = [(-2.46, -0.22), (-2.16, -0.28), (-2.16, 0.28), (-2.46, 0.22)]

    objects.append(add_plate("ShipWingTop", shifted(upper_wing, xoff), 0.30,
                             "hull_dark", y=0.12, side_key="ink"))
    objects.append(add_plate("ShipWingBottom", shifted(lower_wing, xoff), 0.30,
                             "hull_dark", y=0.12, side_key="ink"))
    objects.append(add_plate("ShipBody", shifted(body, xoff), 0.42,
                             "hull", y=-0.06, side_key="hull_dark"))
    objects.append(add_plate("ShipTailPanel", shifted(tail_panel, xoff), 0.10,
                             "hull_dark", y=-0.31))
    objects.append(add_plate("ShipFin", shifted(fin, xoff), 0.10,
                             "hull_light", y=-0.34))

    stations = [
        (-1.85, 0.20, -0.22), (-1.05, 0.43, -0.42),
        (-0.15, 0.43, -0.43), (0.75, 0.28, -0.30), (1.55, 0.05, -0.05),
    ]
    center_y = (-0.28, -0.38, -0.28, -0.38, -0.28)
    top_y = (-0.36, -0.28, -0.38, -0.29, -0.36)
    bottom_y = (-0.29, -0.38, -0.28, -0.38, -0.29)
    hull_facets = []
    for i in range(len(stations) - 1):
        x0, top0, bottom0 = stations[i]
        x1, top1, bottom1 = stations[i + 1]
        c0 = (x0 + xoff, center_y[i], 0.0)
        c1 = (x1 + xoff, center_y[i + 1], 0.0)
        t0 = (x0 + xoff, top_y[i], top0)
        t1 = (x1 + xoff, top_y[i + 1], top1)
        b0 = (x0 + xoff, bottom_y[i], bottom0)
        b1 = (x1 + xoff, bottom_y[i + 1], bottom1)
        hull_facets.extend((
            (c0, t1, t0), (c0, c1, t1),
            (c0, b0, b1), (c0, b1, c1),
        ))
    objects.append(add_triangles("ShipHullFacets", hull_facets,
                                 ("hull_light", "hull", "hull_dark")))

    objects.append(add_plate("ShipNosePanel", shifted(nose_panel, xoff), 0.10,
                             "accent", y=-0.34))
    objects.append(add_plate("ShipCanopy", shifted(canopy, xoff), 0.12,
                             "flame", y=-0.39))
    objects.append(add_plate("ShipNozzle", shifted(nozzle, xoff), 0.22,
                             "ink", y=-0.12))

    if flame_variant is not None:
        lengths = (0.38, 0.60, 0.48, 0.70)
        widths = (0.40, 0.30, 0.46, 0.34)
        length = lengths[flame_variant % len(lengths)]
        width = widths[flame_variant % len(widths)]
        outer = [(-2.43, width), (-2.43 - length, 0.0), (-2.43, -width)]
        inner_width = width * 0.52
        inner_len = length * 0.62
        inner = [(-2.44, inner_width), (-2.44 - inner_len, 0.0), (-2.44, -inner_width)]
        objects.append(add_plate("FlameOuter", shifted(outer, xoff), 0.08,
                                 "accent", y=0.02))
        objects.append(add_plate("FlameInner", shifted(inner, xoff), 0.08,
                                 "flame", y=-0.04))
    return objects


def build_player_ship():
    reset_scene()
    add_soft_lights()
    objects = add_ship_geometry()
    render_sprite("player_ship", objects)


def write_four_frame_strip(name, frame_width, frame_builder):
    objects = []
    for frame in range(4):
        objects.extend(frame_builder(frame * frame_width + 0.25, frame))
    center_x = frame_width * 1.5
    add_side_camera(center_x, 0.0, frame_width * 4.0)
    render_png(name)


def build_player_ship_thruster():
    reset_scene()
    add_soft_lights()
    write_four_frame_strip("player_ship_thruster", 6.0, add_ship_geometry)


def build_enemy_drone():
    reset_scene()
    add_soft_lights()
    objects = []
    hull = regular_points(0.0, 0.0, 1.35, 8, phase=math.pi / 8.0,
                          squash_x=1.10, squash_z=0.88)
    nose = [(0.72, 0.52), (1.95, 0.0), (0.72, -0.52)]
    left_horn = [(-0.68, 0.48), (-1.80, 1.05), (-1.18, 0.12)]
    right_horn = [(-0.68, -0.48), (-1.18, -0.12), (-1.80, -1.05)]
    eye = regular_points(0.63, 0.0, 0.34, 6, phase=math.pi / 6.0,
                         squash_x=1.25, squash_z=0.70)
    objects.append(add_plate("DroneHornTop", left_horn, 0.26, "enemy_dark",
                             y=0.10, side_key="ink"))
    objects.append(add_plate("DroneHornBottom", right_horn, 0.26, "enemy_dark",
                             y=0.10, side_key="ink"))
    objects.append(add_plate("DroneHull", hull, 0.48, "enemy",
                             y=-0.05, side_key="enemy_dark"))
    objects.append(add_plate("DroneNose", nose, 0.14, "enemy_dark", y=-0.36))
    objects.append(add_plate("DroneEye", eye, 0.10, "flame", y=-0.43))
    objects.append(add_octahedron("DroneCoreGem", (-0.25, -0.46, 0.0),
                                  (0.34, 0.13, 0.48), ("core", "enemy_dark"), 0.25))
    render_sprite("enemy_drone", objects)


def build_enemy_gunship():
    reset_scene()
    add_soft_lights()
    objects = []
    hull = [
        (-2.35, -0.36), (-0.85, -0.62), (0.72, -0.43),
        (2.20, -0.12), (2.45, 0.0), (2.20, 0.12), (0.72, 0.43),
        (-0.85, 0.62), (-2.35, 0.36),
    ]
    upper_prong = [(0.52, 0.18), (2.35, 0.62), (1.62, 0.05)]
    lower_prong = [(0.52, -0.18), (1.62, -0.05), (2.35, -0.62)]
    tail_top = [(-1.65, 0.30), (-1.00, 1.00), (-0.65, 0.36)]
    tail_bottom = [(-1.65, -0.30), (-0.65, -0.36), (-1.00, -1.00)]
    canopy = [(-0.52, 0.20), (0.18, 0.16), (0.70, 0.02), (-0.02, 0.48)]
    gun = [(1.20, -0.07), (2.60, -0.07), (2.60, 0.07), (1.20, 0.07)]
    objects.append(add_plate("GunshipProngTop", upper_prong, 0.28, "enemy_dark",
                             y=0.10, side_key="ink"))
    objects.append(add_plate("GunshipProngBottom", lower_prong, 0.28, "enemy_dark",
                             y=0.10, side_key="ink"))
    objects.append(add_plate("GunshipTailTop", tail_top, 0.28, "enemy_dark",
                             y=0.08, side_key="ink"))
    objects.append(add_plate("GunshipTailBottom", tail_bottom, 0.28, "enemy_dark",
                             y=0.08, side_key="ink"))
    objects.append(add_plate("GunshipHull", hull, 0.48, "enemy",
                             y=-0.08, side_key="enemy_dark"))
    objects.append(add_plate("GunshipGun", gun, 0.12, "ink", y=-0.39))
    objects.append(add_plate("GunshipCanopy", canopy, 0.12, "flame", y=-0.42))
    objects.append(add_octahedron("GunshipGem", (-1.02, -0.43, 0.0),
                                  (0.42, 0.14, 0.32), ("core", "enemy_dark"), -0.2))
    render_sprite("enemy_gunship", objects)


def build_boss_core():
    reset_scene()
    add_soft_lights()
    objects = []
    outer = []
    for i in range(16):
        radius = 2.78 if i % 2 == 0 else 2.28
        angle = math.tau * i / 16.0
        outer.append((math.cos(angle) * radius * 1.10,
                      math.sin(angle) * radius * 0.82))
    mid = regular_points(0.0, 0.0, 2.05, 10, phase=math.pi / 10.0,
                         squash_x=1.08, squash_z=0.82)
    inner = regular_points(0.0, 0.0, 1.30, 8, phase=math.pi / 8.0,
                           squash_x=1.10, squash_z=0.88)
    core = regular_points(0.22, 0.0, 0.72, 6, phase=math.pi / 6.0,
                          squash_x=1.20, squash_z=0.76)
    objects.append(add_plate("BossOuterSpikes", outer, 0.70, "enemy_dark",
                             y=0.12, side_key="ink"))
    objects.append(add_plate("BossArmor", mid, 0.52, "ink",
                             y=-0.16, side_key="ink"))
    objects.append(add_plate("BossInnerArmor", inner, 0.34, "core",
                             y=-0.42, side_key="enemy_dark"))
    objects.append(add_plate("BossCore", core, 0.18, "flame", y=-0.66))

    facet_tris = []
    for i in range(10):
        a0 = math.tau * i / 10.0
        a1 = math.tau * (i + 0.48) / 10.0
        r0 = 1.12
        r1 = 1.92
        pts = [
            (math.cos(a0) * r0, -0.64, math.sin(a0) * r0 * 0.82),
            (math.cos(a1) * r1, -0.64, math.sin(a1) * r1 * 0.82),
            (math.cos((a0 + a1) * 0.5) * 0.62, -0.70,
             math.sin((a0 + a1) * 0.5) * 0.62 * 0.82),
        ]
        facet_tris.append(pts)
    objects.append(add_triangles("BossArmorFacets", facet_tris,
                                 ("hull_dark", "enemy_dark")))
    for i, angle in enumerate((0.25, 1.45, 2.75, 3.85, 5.05)):
        x = math.cos(angle) * 2.18
        z = math.sin(angle) * 1.68
        objects.append(add_octahedron("BossSpikeGem%02d" % i, (x, -0.54, z),
                                      (0.34, 0.20, 0.52),
                                      ("accent", "enemy_dark"), angle))
    render_sprite("boss_core", objects)


def build_bullet_player():
    reset_scene()
    add_soft_lights()
    bolt = [(-1.35, -0.28), (0.52, -0.34), (1.48, 0.0),
            (0.52, 0.34), (-1.35, 0.28), (-0.90, 0.0)]
    core = [(-0.52, -0.16), (0.62, -0.17), (1.12, 0.0),
            (0.62, 0.17), (-0.52, 0.16)]
    objects = [
        add_plate("PlayerBulletOuter", bolt, 0.14, "hull_light", y=0.0),
        add_plate("PlayerBulletCore", core, 0.10, "flame", y=-0.13),
    ]
    render_sprite("bullet_player", objects)


def build_bullet_enemy():
    reset_scene()
    add_soft_lights()
    diamond = [(0.0, 0.78), (0.78, 0.0), (0.0, -0.78), (-0.78, 0.0)]
    core = regular_points(0.0, 0.0, 0.36, 6, phase=math.pi / 6.0)
    objects = [
        add_plate("EnemyBulletDiamond", diamond, 0.16, "enemy", y=0.0,
                  side_key="enemy_dark"),
        add_plate("EnemyBulletCore", core, 0.10, "flame", y=-0.14),
    ]
    render_sprite("bullet_enemy", objects)


def ridge_height(x, period, base, harmonics, steps):
    amplitude = sum(abs(h[0]) for h in harmonics)
    seed = sum((index + 1) * (harmonic * 19.17 + phase * 7.31)
               for index, (_, harmonic, phase) in enumerate(harmonics))
    values = []
    for i in range(steps):
        noise = math.sin(seed + (i + 1) * 12.9898) * 43758.5453
        fraction = noise - math.floor(noise)
        values.append(base + (fraction * 2.0 - 1.0) * amplitude)
    u = x / period * steps
    u = u % steps
    index = int(math.floor(u))
    blend = u - index
    nxt = (index + 1) % steps
    return values[index] * (1.0 - blend) + values[nxt] * blend


def add_ridge(name, material_key, base, harmonics, y, steps=15, bottom=-9.0):
    period = STYLE["camera"]["background_period"]
    verts = []
    heights = []
    for i in range(steps + 1):
        x = period * i / steps
        top = bottom + ridge_height(x, period, base, harmonics, steps)
        heights.append(top)
        verts.append((x, y, bottom))
        verts.append((x, y, top))
    faces = []
    for i in range(steps):
        b0 = i * 2
        faces.append((b0, b0 + 2, b0 + 3, b0 + 1))
    ridge = mesh_object(name, verts, faces, [material_key])

    tris = []
    shade_keys = ("hull_dark", "ink", material_key)
    for i in range(3, steps - 3):
        if i % 3 != 1:
            continue
        x0 = period * i / steps
        x1 = period * (i + 1) / steps
        xm = (x0 + x1) * 0.5
        top = min(heights[i], heights[i + 1]) + 0.25
        tris.append([
            (x0, y - 0.04, bottom + 0.05),
            (x1, y - 0.04, bottom + 0.05),
            (xm, y - 0.04, top),
        ])
    if tris:
        add_triangles(name + "_facets", tris, shade_keys)
    return ridge


def add_background_camera():
    period = STYLE["camera"]["background_period"]
    ortho = period
    return add_side_camera(period * 0.5, 0.0, ortho)


def add_sky_plane():
    period = STYLE["camera"]["background_period"]
    return add_plate("FarSky", [(0.0, -9.0), (period, -9.0),
                                (period, 9.0), (0.0, 9.0)],
                     0.10, "sky", y=4.0)


def add_asteroid_field(objects, specs, y, colors):
    for index, (x, z, sx, sz, rot) in enumerate(specs):
        objects.append(add_octahedron("Asteroid%02d" % index, (x, y, z),
                                      (sx, 0.45, sz), colors, rot))


def build_bg_layer_far():
    reset_scene()
    add_soft_lights()
    objects = [add_sky_plane()]
    far_colors = STYLE["background"]["far_colors"]
    objects.append(add_ridge("FarRidgeBack", far_colors[0], 4.9,
                             ((0.55, 2, 0.2), (0.30, 5, 1.4), (0.16, 9, 0.1)),
                             y=2.2, steps=18))
    objects.append(add_ridge("FarRidgeFront", far_colors[1], 3.55,
                             ((0.70, 3, 1.1), (0.34, 7, 0.3), (0.14, 13, 2.0)),
                             y=1.1, steps=18))
    moon = regular_points(25.2, 5.6, 1.55, 9, phase=0.12, squash_z=0.92)
    objects.append(add_plate("FarMoon", moon, 0.08, "hull_dark", y=1.8))
    clouds = [
        (5.0, 5.6, 1.25, 0.34, 0.2), (9.4, 3.8, 1.7, 0.42, -0.4),
        (17.6, 6.6, 1.35, 0.36, 0.7), (28.2, 3.1, 1.55, 0.38, 0.1),
    ]
    add_asteroid_field(objects, clouds, y=0.7, colors=(far_colors[0], far_colors[1]))
    add_background_camera()
    render_png("bg_layer_far")


def build_bg_layer_mid():
    reset_scene()
    add_soft_lights()
    objects = []
    mid_colors = STYLE["background"]["mid_colors"]
    objects.append(add_ridge("MidRidgeBack", mid_colors[0], 3.35,
                             ((0.50, 2, 0.9), (0.36, 6, 2.0), (0.15, 11, 0.5)),
                             y=1.4, steps=16))
    objects.append(add_ridge("MidRidgeFront", mid_colors[1], 2.35,
                             ((0.60, 4, 0.4), (0.30, 8, 1.7), (0.12, 15, 0.8)),
                             y=0.5, steps=16))
    spires = [
        (6.2, -4.8, 1.0, 3.3), (12.5, -4.5, 0.8, 2.6),
        (21.8, -4.7, 1.1, 3.8), (27.5, -4.9, 0.75, 2.8),
    ]
    for index, (x, z, width, height) in enumerate(spires):
        pts = [(x - width, z), (x + width, z), (x + width * 0.22, z + height),
               (x - width * 0.30, z + height * 0.72)]
        objects.append(add_plate("MidSpire%02d" % index, pts, 0.36,
                                 "ink", y=0.15, side_key="ink"))
    rocks = [
        (4.3, 2.2, 0.75, 0.55, 0.3), (10.5, 4.8, 1.05, 0.72, -0.5),
        (18.4, 1.0, 0.82, 0.64, 0.9), (25.5, 5.2, 1.18, 0.72, 0.1),
        (30.1, 2.9, 0.68, 0.50, -0.8),
    ]
    add_asteroid_field(objects, rocks, y=-0.1, colors=(mid_colors[0], mid_colors[2]))
    add_background_camera()
    render_png("bg_layer_mid")


def build_bg_layer_near():
    reset_scene()
    add_soft_lights()
    objects = []
    near_colors = STYLE["background"]["near_colors"]
    objects.append(add_ridge("NearRidge", near_colors[0], 1.90,
                             ((0.52, 3, 0.2), (0.36, 7, 1.3), (0.18, 13, 2.2)),
                             y=0.6, steps=15))
    crags = [
        (3.7, -8.8, 1.1, 3.0, "ink"), (8.8, -8.8, 0.8, 2.2, "ink"),
        (15.2, -8.8, 1.3, 3.6, "ink"), (23.5, -8.8, 0.9, 2.5, "ink"),
        (29.0, -8.8, 1.2, 3.2, "ink"),
    ]
    for index, (x, z, width, height, key) in enumerate(crags):
        pts = [(x - width, z), (x + width, z), (x + width * 0.16, z + height),
               (x - width * 0.34, z + height * 0.62)]
        objects.append(add_plate("NearCrag%02d" % index, pts, 0.48,
                                 key, y=0.0, side_key="ink"))
    rocks = [
        (5.4, 0.4, 0.95, 0.66, 0.4), (13.0, 3.0, 0.72, 0.54, -0.8),
        (20.0, 1.2, 1.10, 0.78, 0.2), (27.0, 4.4, 0.82, 0.60, 0.8),
    ]
    add_asteroid_field(objects, rocks, y=-0.35, colors=(near_colors[0], near_colors[1]))
    add_background_camera()
    render_png("bg_layer_near")


def make_normal_material():
    """Object-space-style normal visualization: X/Z tangent, -Y forward."""
    mat = bpy.data.materials.new("ShipObjectNormal")
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    emission = nodes.new("ShaderNodeEmission")
    geometry = nodes.new("ShaderNodeNewGeometry")
    separate = nodes.new("ShaderNodeSeparateXYZ")
    combine = nodes.new("ShaderNodeCombineXYZ")

    def scaled(source, scale, offset):
        mul = nodes.new("ShaderNodeMath")
        mul.operation = "MULTIPLY"
        mul.inputs[1].default_value = scale
        add = nodes.new("ShaderNodeMath")
        add.operation = "ADD"
        add.inputs[1].default_value = offset
        links.new(source, mul.inputs[0])
        links.new(mul.outputs[0], add.inputs[0])
        return add.outputs[0]

    links.new(geometry.outputs["Normal"], separate.inputs[0])
    links.new(scaled(separate.outputs["X"], 0.5, 0.5), combine.inputs["X"])
    links.new(scaled(separate.outputs["Z"], 0.5, 0.5), combine.inputs["Y"])
    links.new(scaled(separate.outputs["Y"], -0.5, 0.5), combine.inputs["Z"])
    links.new(combine.outputs[0], emission.inputs["Color"])
    links.new(emission.outputs[0], out.inputs["Surface"])
    return mat


def build_player_ship_n():
    reset_scene()
    objects = add_ship_geometry()
    normal_mat = make_normal_material()
    for obj in objects:
        if obj.type != "MESH":
            continue
        if not obj.data.materials:
            obj.data.materials.append(normal_mat)
        else:
            for slot in obj.material_slots:
                slot.material = normal_mat
    width, height = asset_list.size("player_ship_n")
    frame_objects(objects, width, height)
    configure_render(width, height, engine="BLENDER_EEVEE_NEXT")
    bpy.context.scene.render.filepath = os.path.join(OUT_DIR, asset_list.filename("player_ship_n"))
    bpy.ops.render.render(write_still=True)
    print("[lowpoly_flat] wrote player_ship_n.png", flush=True)


def read_png_rgba(path):
    """Read an 8-bit non-interlaced RGBA PNG into a numpy array."""
    with open(path, "rb") as handle:
        data = handle.read()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError("not a PNG: " + path)
    pos = 8
    idat = []
    width = height = None
    while pos < len(data):
        length = struct.unpack(">I", data[pos:pos + 4])[0]
        chunk_type = data[pos + 4:pos + 8]
        body = data[pos + 8:pos + 8 + length]
        pos += 12 + length
        if chunk_type == b"IHDR":
            width, height, depth, ctype, _, _, interlace = struct.unpack(">IIBBBBB", body)
            if depth != 8 or ctype != 6 or interlace != 0:
                raise ValueError("expected 8-bit RGBA PNG: " + path)
        elif chunk_type == b"IDAT":
            idat.append(body)
        elif chunk_type == b"IEND":
            break
    raw = zlib.decompress(b"".join(idat))
    stride = width * 4
    rows = np.empty((height, width, 4), dtype=np.uint8)
    prev = bytearray(stride)
    offset = 0
    for y in range(height):
        filter_type = raw[offset]
        encoded = bytearray(raw[offset + 1:offset + 1 + stride])
        offset += 1 + stride
        if filter_type == 0:
            recon = encoded
        elif filter_type == 1:
            arr = np.frombuffer(bytes(encoded), dtype=np.uint8).reshape(width, 4).astype(np.uint16)
            recon = bytearray((np.cumsum(arr, axis=0) & 255).astype(np.uint8).tobytes())
        elif filter_type == 2:
            recon = bytearray(((np.frombuffer(bytes(encoded), dtype=np.uint8).astype(np.uint16) +
                                np.frombuffer(bytes(prev), dtype=np.uint8).astype(np.uint16)) & 255
                               ).astype(np.uint8).tobytes())
        elif filter_type == 3:
            recon = encoded
            for x in range(stride):
                left = recon[x - 4] if x >= 4 else 0
                recon[x] = (recon[x] + ((left + prev[x]) >> 1)) & 255
        elif filter_type == 4:
            recon = encoded
            for x in range(stride):
                a = recon[x - 4] if x >= 4 else 0
                b = prev[x]
                c = prev[x - 4] if x >= 4 else 0
                p = a + b - c
                pa = abs(p - a)
                pb = abs(p - b)
                pc = abs(p - c)
                predictor = a if (pa <= pb and pa <= pc) else (b if pb <= pc else c)
                recon[x] = (recon[x] + predictor) & 255
        else:
            raise ValueError("unknown PNG filter")
        rows[y] = np.frombuffer(bytes(recon), dtype=np.uint8).reshape(width, 4)
        prev = recon
    return rows


def write_png_rgba(path, image):
    """Write a uint8 RGBA numpy image using filter type 0."""
    height, width, _ = image.shape
    raw = b"".join(b"\x00" + image[y].astype(np.uint8).tobytes() for y in range(height))

    def chunk(kind, body):
        return (struct.pack(">I", len(body)) + kind + body +
                struct.pack(">I", binascii.crc32(kind + body) & 0xffffffff))

    payload = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    png = (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", payload) +
           chunk(b"IDAT", zlib.compress(raw, 6)) + chunk(b"IEND", b""))
    with open(path, "wb") as handle:
        handle.write(png)


def scale_image(image, out_w, out_h):
    in_h, in_w, _ = image.shape
    xs = np.minimum((np.arange(out_w) * in_w / out_w).astype(np.int32), in_w - 1)
    ys = np.minimum((np.arange(out_h) * in_h / out_h).astype(np.int32), in_h - 1)
    return image[ys[:, None], xs[None, :]].copy()


def alpha_over(dst, src, x0, y0):
    src_h, src_w, _ = src.shape
    x1 = min(dst.shape[1], x0 + src_w)
    y1 = min(dst.shape[0], y0 + src_h)
    if x0 < 0 or y0 < 0 or x1 <= x0 or y1 <= y0:
        raise ValueError("contact sheet placement outside canvas")
    src = src[:y1 - y0, :x1 - x0]
    region = dst[y0:y1, x0:x1].astype(np.float32)
    srcf = src.astype(np.float32)
    sa = srcf[:, :, 3:4] / 255.0
    da = region[:, :, 3:4] / 255.0
    out_a = sa + da * (1.0 - sa)
    rgb = (srcf[:, :, :3] * sa + region[:, :, :3] * da * (1.0 - sa))
    rgb = rgb / np.maximum(out_a, 1.0 / 255.0)
    combined = np.concatenate((rgb, out_a * 255.0), axis=2)
    dst[y0:y1, x0:x1] = np.clip(combined + 0.5, 0, 255).astype(np.uint8)


def draw_rect(dst, x, y, w, h, color_key, alpha):
    patch = np.zeros((h, w, 4), dtype=np.uint8)
    patch[:, :, :3] = rgb255(color_key)
    patch[:, :, 3] = alpha
    alpha_over(dst, patch, x, y)


def contact_place(sheet, name, scale, x, y):
    image = read_png_rgba(os.path.join(OUT_DIR, asset_list.filename(name)))
    w = int(round(image.shape[1] * scale))
    h = int(round(image.shape[0] * scale))
    alpha_over(sheet, scale_image(image, w, h), x, y)


def build_contact_sheet():
    width, height = asset_list.size("contact_sheet")
    far = scale_image(read_png_rgba(os.path.join(OUT_DIR, asset_list.filename("bg_layer_far"))), width, height)
    sheet = far.copy()
    alpha_over(sheet, scale_image(read_png_rgba(os.path.join(OUT_DIR, asset_list.filename("bg_layer_mid"))), width, height), 0, 0)
    alpha_over(sheet, scale_image(read_png_rgba(os.path.join(OUT_DIR, asset_list.filename("bg_layer_near"))), width, height), 0, 0)

    panels = [
        (25, 25, 425, 220), (450, 40, 445, 165), (30, 250, 550, 100),
        (35, 365, 380, 265), (820, 315, 430, 290),
    ]
    for x, y, w, h in panels:
        draw_rect(sheet, x, y, w, h, "ink", 170)
        draw_rect(sheet, x, y, w, 5, "accent", 210)

    contact_place(sheet, "player_ship", 3.0, 35, 45)
    contact_place(sheet, "enemy_drone", 2.0, 470, 60)
    contact_place(sheet, "enemy_gunship", 2.0, 625, 60)
    contact_place(sheet, "player_ship_thruster", 1.0, 40, 270)
    contact_place(sheet, "bullet_player", 6.0, 65, 390)
    contact_place(sheet, "bullet_enemy", 6.0, 300, 390)
    contact_place(sheet, "player_ship_n", 2.0, 65, 500)
    contact_place(sheet, "boss_core", 1.0, 845, 325)

    path = os.path.join(OUT_DIR, asset_list.filename("contact_sheet"))
    write_png_rgba(path, sheet)
    print("[lowpoly_flat] wrote contact_sheet.png", flush=True)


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
    global OUT_DIR
    OUT_DIR = os.environ.get("AUDITION_OUT") or SCRIPT_DIR
    os.makedirs(OUT_DIR, exist_ok=True)
    print("[lowpoly_flat] rendering %d assets" % len(BUILDERS), flush=True)
    for name, builder in BUILDERS.items():
        print("[lowpoly_flat] building " + name, flush=True)
        builder()
    print("[lowpoly_flat] assembling contact sheet", flush=True)
    build_contact_sheet()
    print("[lowpoly_flat] done", flush=True)


if __name__ == "__main__":
    main()
