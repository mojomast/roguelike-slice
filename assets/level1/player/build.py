"""Procedural level 1 player ship sprites in the neon synthwave style.

Run from the repository root:
    blender -b -P assets/level1/player/build.py
"""
import copy
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Vector

AREA = "player"
SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
SHARED_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "_shared"))
if SHARED_DIR not in sys.path:
    sys.path.insert(0, SHARED_DIR)
import level1_assets  # noqa: E402
import neon_style  # noqa: E402

OUT_DIR = os.environ.get("LEVEL1_OUT") or SCRIPT_DIR
STYLE = copy.deepcopy(neon_style.STYLE)
# Player-area tuning lives in this one block so builders stay free of magic numbers.
STYLE["palette"].update({
    "panel": (0.018, 0.012, 0.065, 1.0),
    "panel_light": (0.035, 0.025, 0.12, 1.0),
    "canopy": (0.018, 0.12, 0.22, 1.0),
    "smoke": (0.16, 0.10, 0.22, 1.0),
})
STYLE["materials"].update({
    "panel_alpha": 0.78,
    "panel_emission": 0.18,
    "panel_light_emission": 0.16,
    "bank_surface_alpha": 0.46,
    "bank_surface_emission": 0.85,
    "canopy_alpha": 0.78,
    "canopy_emission": 0.45,
    "smoke_alpha": 0.42,
    "nozzle_strength": 2.2,
    "running_light_strength": 4.0,
    "radius_scale": 0.78,
    "hero_radius_scale": 0.48,
    "flame_outer_strength": 1.7,
    "flame_inner_strength": 2.3,
    "flame_core_strength": 3.0,
})
STYLE["camera"]["frames"].update({
    "player_ship_hero": (3.15, 1.575),
    "player_ship_bank_up": (6.10, 1.525),
    "player_ship_bank_down": (6.10, 1.525),
    "player_ship_thrust": (12.20, 1.525),
    "player_ship_damage": (9.15, 1.525),
})
STYLE["player"] = {
    "ship_scale": 1.13,
    "strip_scale": 0.98,
    "strip_x_shift": 0.08,
    "cell_world": 3.05,
    "roll_slight": math.radians(14.0),
    "roll_full": math.radians(47.0),
    "hull_depth": 0.30,
    "wire_y": -0.185,
    "plate_y": -0.205,
    "detail_y": -0.232,
    "flame_lengths": (0.28, 0.48, 0.34, 0.44),
    "flame_widths": (0.075, 0.110, 0.065, 0.120),
    "running_light_radius": 0.034,
    "wire_strengths": {"cyan": 1.6, "magenta": 2.0, "violet": 1.25, "orange": 2.4, "white": 3.2},
    "sprite_glow_threshold": 0.62,
    "sprite_glow_size": 4,
    "hero_glow_threshold": 0.30,
    "hero_glow_size": 7,
    "hero_halo_radius": 0.018,
    "contact_scale": 1.0,
    "contact_placements": {
        "player_ship_hero": (0.88, 30, 470),
        "player_ship": (1.55, 520, 535),
        "player_ship_bank_up": (1.28, 735, 535),
        "player_ship_bank_down": (1.28, 735, 420),
        "player_ship_n": (1.35, 520, 410),
        "player_ship_thrust": (1.25, 45, 105),
        "player_ship_damage": (1.45, 690, 105),
    },
}


def spec(name):
    return level1_assets.assets(AREA)[name]


def color(name):
    return STYLE["palette"][name]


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


def panel_material(name, base_name, alpha, emission_name, emission_strength, metallic=None):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = color(base_name)
    bsdf.inputs["Metallic"].default_value = STYLE["materials"]["hull_metallic"] if metallic is None else metallic
    bsdf.inputs["Roughness"].default_value = STYLE["materials"]["hull_roughness"]
    bsdf.inputs["Emission Color"].default_value = color(emission_name)
    bsdf.inputs["Emission Strength"].default_value = emission_strength
    bsdf.inputs["Alpha"].default_value = alpha
    if alpha < 1.0:
        mat.surface_render_method = "BLENDED"
    return mat


def ship_materials():
    mats = {
        "hull": panel_material("hull", "hull", STYLE["materials"]["hull_alpha"], "hull_glow", STYLE["materials"]["hull_emission"]),
        "panel": panel_material("panel", "panel", STYLE["materials"]["panel_alpha"], "hull_glow", STYLE["materials"]["panel_emission"]),
        "panel_light": panel_material("panel_light", "panel_light", 0.90, "violet", STYLE["materials"]["panel_light_emission"]),
        "bank_top": panel_material("bank_top", "panel_light", STYLE["materials"]["bank_surface_alpha"], "cyan", STYLE["materials"]["bank_surface_emission"]),
        "bank_belly": panel_material("bank_belly", "panel_light", STYLE["materials"]["bank_surface_alpha"], "magenta", STYLE["materials"]["bank_surface_emission"]),
        "canopy": panel_material("canopy", "canopy", STYLE["materials"]["canopy_alpha"], "cyan", STYLE["materials"]["canopy_emission"], 0.08),
        "smoke": panel_material("smoke", "smoke", STYLE["materials"]["smoke_alpha"], "smoke", 0.02, 0.0),
    }
    wire_strengths = STYLE["player"].get("wire_strengths") or STYLE["materials"]["wire_strengths"]
    for key in ("cyan", "magenta", "violet", "orange", "white"):
        mats[key] = emission_material(key + "_wire", key, wire_strengths[key])
    mats["running"] = emission_material("running_lights", "violet", STYLE["materials"]["running_light_strength"])
    mats["nozzle"] = emission_material("nozzle_glow", "cyan", STYLE["materials"]["nozzle_strength"])
    mats["flame_outer"] = emission_material("flame_outer", "magenta", STYLE["materials"]["flame_outer_strength"])
    mats["flame_inner"] = emission_material("flame_inner", "orange", STYLE["materials"]["flame_inner_strength"])
    mats["flame_core"] = emission_material("flame_core", "white", STYLE["materials"]["flame_core_strength"])
    return mats


def scaled(points, scale=1.0, xoff=0.0, zoff=0.0):
    return [(x * scale + xoff, z * scale + zoff) for x, z in points]


def shifted(points, xoff=0.0, zoff=0.0):
    return [(x + xoff, z + zoff) for x, z in points]


def mirror_z(points):
    return [(x, -z) for x, z in points]


def prism(name, outline, depth, material, scale=1.0, zoff=0.0):
    pts = scaled(outline, scale, zoff=zoff)
    n = len(pts)
    verts = [(x, -depth * scale * 0.5, z) for x, z in pts]
    verts += [(x, depth * scale * 0.5, z) for x, z in pts]
    faces = [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))]
    faces += [(i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)]
    mesh = bpy.data.meshes.new(name + "_mesh")
    mesh.from_pydata(verts, [], faces)
    mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def plate(name, outline, material, y, scale=1.0, zoff=0.0):
    pts = scaled(outline, scale, zoff=zoff)
    mesh = bpy.data.meshes.new(name + "_mesh")
    mesh.from_pydata([(x, y * scale, z) for x, z in pts], [], [tuple(range(len(pts)))])
    mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def closed(poly):
    return list(poly) + [poly[0]]


def circle(cx, cz, radius, count=24, xradius=None):
    xr = radius if xradius is None else xradius
    return [(cx + math.cos(math.tau * i / count) * xr,
             cz + math.sin(math.tau * i / count) * radius) for i in range(count)]


def wire(name, polylines, material, radius=None, y=None):
    curve = bpy.data.curves.new(name + "_curve", "CURVE")
    curve.dimensions = "3D"
    curve.resolution_u = 1
    curve.bevel_depth = radius if radius is not None else STYLE["materials"]["wire_radius"]
    curve.bevel_resolution = STYLE["materials"]["bevel_resolution"]
    yy = STYLE["player"]["wire_y"] if y is None else y
    for poly in polylines:
        if len(poly) < 2:
            continue
        spline = curve.splines.new("POLY")
        spline.points.add(len(poly) - 1)
        for point, co in zip(spline.points, poly):
            if len(co) == 2:
                x, z = co
                py = yy
            else:
                x, py, z = co
            point.co = (x, py, z, 1.0)
    curve.materials.append(material)
    obj = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(obj)
    return obj


def scale_lines(lines, scale):
    return [[(x * scale, z * scale) for x, z in line] for line in lines]


def transform_objects(objects, xoff=0.0, roll=0.0):
    # Bank frames are game sprites, not turntable renders: compress the side silhouette
    # instead of separating the shallow layered plates into unreadable parallel slabs.
    compression = math.cos(abs(roll))
    for obj in objects:
        if obj.type == "MESH":
            for vert in obj.data.vertices:
                x, y, z = vert.co
                vert.co = (x + xoff, y, z * compression)
        elif obj.type == "CURVE":
            for spline in obj.data.splines:
                for point in spline.points:
                    x, y, z, w = point.co
                    point.co = (x + xoff, y, z * compression, w)


def side_camera(width, zcenter=0.0, margin=None):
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


def configure_render(name, hero=False):
    scene = bpy.context.scene
    width, height = spec(name)["size"]
    scene.render.engine = STYLE["render"]["engine"]
    scene.eevee.taa_render_samples = STYLE["render"]["samples"]
    scene.render.resolution_x = width
    scene.render.resolution_y = height
    scene.render.resolution_percentage = STYLE["render"]["resolution_percentage"]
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
        glare.threshold = STYLE["player"]["hero_glow_threshold"] if hero else STYLE["player"]["sprite_glow_threshold"]
        glare.size = STYLE["player"]["hero_glow_size"] if hero else STYLE["player"]["sprite_glow_size"]
        glare.mix = STYLE["render"]["glare_mix"]
        comp = nodes.new("CompositorNodeComposite")
        scene.node_tree.links.new(layers.outputs["Image"], glare.inputs["Image"])
        scene.node_tree.links.new(glare.outputs["Image"], comp.inputs["Image"])


def force_tile_edges(path):
    img = bpy.data.images.load(path, check_existing=False)
    arr = np.empty(len(img.pixels), dtype=np.float32)
    img.pixels.foreach_get(arr)
    arr = arr.reshape((img.size[1], img.size[0], 4))
    arr[:, -1, :] = arr[:, 0, :]
    img.pixels.foreach_set(arr.reshape(-1))
    img.save()
    bpy.data.images.remove(img)


def render_asset(name, hero=False, tile=False):
    configure_render(name, hero)
    print("[level1_player] rendering " + name, flush=True)
    bpy.ops.render.render(write_still=True)
    if tile:
        force_tile_edges(scene_path(name))


SHIP_OUTLINE = [
    (1.35, 0.00), (0.86, 0.24), (0.18, 0.22), (-0.42, 0.56),
    (-0.80, 0.20), (-1.12, 0.13), (-1.00, 0.00), (-1.12, -0.13),
    (-0.80, -0.20), (-0.42, -0.56), (0.18, -0.22), (0.86, -0.24),
]
NOSE_PLATE = [(1.29, 0.0), (0.94, 0.15), (0.52, 0.11), (0.66, 0.0), (0.52, -0.11), (0.94, -0.15)]
SPINE_PLATE = [(0.88, 0.035), (0.36, 0.13), (-0.42, 0.12), (-0.91, 0.055),
               (-0.91, -0.055), (-0.42, -0.12), (0.36, -0.13), (0.88, -0.035)]
WING_TOP_PLATE = [(0.16, 0.19), (-0.34, 0.50), (-0.72, 0.17), (-0.30, 0.15)]
TAIL_PLATE = [(-0.72, 0.16), (-1.06, 0.10), (-0.98, 0.0), (-1.06, -0.10), (-0.72, -0.16), (-0.82, 0.0)]
CANOPY = [(0.53, 0.035), (0.26, 0.18), (-0.15, 0.15), (-0.29, 0.045), (-0.04, -0.015), (0.34, -0.015)]
CANOPY_HIGHLIGHT = [(0.42, 0.035), (0.24, 0.125), (-0.06, 0.105), (0.08, 0.035)]
NACELLE = [(0.08, 0.09), (-0.28, 0.14), (-0.72, 0.10), (-0.89, 0.035),
           (-0.89, -0.035), (-0.72, -0.10), (-0.28, -0.14), (0.08, -0.09)]
NACELLE_Z = 0.30
NOZZLE = [(-0.91, 0.045), (-0.985, 0.024), (-0.985, -0.024), (-0.91, -0.045)]
DORSAL_FIN = [(-0.43, 0.15), (-0.69, 0.47), (-0.91, 0.14)]
VENTRAL_KEEL = [(-0.36, -0.14), (-0.61, -0.34), (-0.84, -0.13)]


def add_flame(prefix, scale, mats, length, width, flicker=False):
    objects = []
    rear = -0.96 * scale
    flen = length * scale
    fw = width * scale
    for sign in (1.0, -1.0):
        zc = sign * NACELLE_Z * scale
        if flicker:
            outer = [(rear, zc + fw), (rear - flen * 0.30, zc + fw * 0.35),
                     (rear - flen * 0.52, zc + fw * 0.70), (rear - flen, zc),
                     (rear - flen * 0.50, zc - fw * 0.62), (rear - flen * 0.28, zc - fw * 0.28),
                     (rear, zc - fw)]
        else:
            outer = [(rear, zc + fw), (rear - flen, zc), (rear, zc - fw)]
        inner = [(rear - 0.015 * scale, zc + fw * 0.55),
                 (rear - flen * 0.68, zc),
                 (rear - 0.015 * scale, zc - fw * 0.55)]
        core = [(rear - 0.010 * scale, zc + fw * 0.28),
                (rear - flen * 0.43, zc),
                (rear - 0.010 * scale, zc - fw * 0.28)]
        objects.append(plate(prefix + "flame_outer", outer, mats["flame_outer"], -0.06, 1.0))
        objects.append(plate(prefix + "flame_inner", inner, mats["flame_inner"], -0.09, 1.0))
        objects.append(plate(prefix + "flame_core", core, mats["flame_core"], -0.11, 1.0))
        objects.append(wire(prefix + "flame_edge", [closed(outer)], mats["orange"],
                            STYLE["materials"]["wire_radius"] * scale * 0.62, -0.13 * scale))
    return objects


def add_running_light(prefix, x, z, scale, mats):
    r = STYLE["player"]["running_light_radius"] * scale
    return plate(prefix + "running_light", circle(x * scale, z * scale, r, 16), mats["running"], -0.255, 1.0)


def add_ship(prefix, xoff, scale, mats, flame_len=0.0, flame_width=0.0, roll=0.0,
             flicker=False, hero=False, flash=False):
    p = STYLE["player"]
    objects = []
    hull = scaled(SHIP_OUTLINE, scale)
    objects.append(prism(prefix + "hull", SHIP_OUTLINE, p["hull_depth"], mats["hull"], scale))
    objects.append(plate(prefix + "spine", SPINE_PLATE, mats["panel"], -0.168, scale))
    objects.append(plate(prefix + "nose_plate", NOSE_PLATE, mats["panel_light"], -0.190, scale))
    objects.append(plate(prefix + "wing_top", WING_TOP_PLATE, mats["panel"], -0.178, scale))
    objects.append(plate(prefix + "wing_bottom", mirror_z(WING_TOP_PLATE), mats["panel"], -0.178, scale))
    objects.append(plate(prefix + "tail", TAIL_PLATE, mats["panel"], -0.184, scale))
    objects.append(plate(prefix + "dorsal_fin", DORSAL_FIN, mats["panel_light"], -0.198, scale))
    objects.append(plate(prefix + "ventral_keel", VENTRAL_KEEL, mats["panel"], -0.198, scale))
    for sign in (1.0, -1.0):
        objects.append(prism(prefix + "nacelle", NACELLE, 0.18, mats["panel_light"], scale, sign * NACELLE_Z * scale))
        objects.append(plate(prefix + "nozzle", shifted(NOZZLE, 0.0, sign * NACELLE_Z), mats["nozzle"], -0.215, scale))
    objects.append(plate(prefix + "canopy", CANOPY, mats["canopy"], -0.225, scale))

    radius_scale = STYLE["materials"]["hero_radius_scale"] if hero else STYLE["materials"]["radius_scale"]
    rim_radius = STYLE["materials"]["wire_radius"] * scale * STYLE["outline"]["rim_scale"] * radius_scale
    detail_radius = STYLE["materials"]["wire_radius"] * scale * STYLE["outline"]["detail_scale"] * radius_scale
    ywire = p["wire_y"] * scale
    objects.append(wire(prefix + "cyan_rim", [closed(hull)], mats["cyan"], rim_radius, ywire))
    if hero:
        objects.append(wire(prefix + "hero_halo", [closed(hull)], mats["violet"],
                            rim_radius + p["hero_halo_radius"] * scale, ywire + 0.035 * scale))
    wing_accents = [
        [(0.80, 0.22), (0.18, 0.20), (-0.38, 0.52)],
        [(0.80, -0.22), (0.18, -0.20), (-0.38, -0.52)],
        [(1.25, 0.0), (0.58, 0.0), (-0.76, 0.0)],
    ]
    objects.append(wire(prefix + "magenta_accents", scale_lines(wing_accents, scale), mats["magenta"],
                        detail_radius * 0.82, ywire - 0.020 * scale))
    panel_lines = [
        [(0.72, 0.14), (0.30, 0.05), (-0.42, 0.07), (-0.82, 0.035)],
        [(0.72, -0.14), (0.30, -0.05), (-0.42, -0.07), (-0.82, -0.035)],
        [(-0.20, 0.18), (-0.46, 0.42), (-0.67, 0.18)],
        [(-0.20, -0.18), (-0.46, -0.42), (-0.67, -0.18)],
        [(-0.90, 0.24), (-0.90, -0.24)],
    ]
    objects.append(wire(prefix + "panel_lines", scale_lines(panel_lines, scale), mats["violet"],
                        detail_radius * 0.62, ywire - 0.032 * scale))
    objects.append(wire(prefix + "canopy_rim", [closed(scaled(CANOPY, scale))], mats["cyan"],
                        detail_radius * 0.72, ywire - 0.052 * scale))
    objects.append(wire(prefix + "canopy_glint", [scaled(CANOPY_HIGHLIGHT, scale)], mats["white"],
                        detail_radius * 0.52, ywire - 0.066 * scale))
    objects.append(wire(prefix + "fin_edges", [closed(scaled(DORSAL_FIN, scale)), closed(scaled(VENTRAL_KEEL, scale))],
                        mats["violet"], detail_radius * 0.62, ywire - 0.038 * scale))
    if abs(roll) > 0.001:
        bank_factor = min(abs(roll) / STYLE["player"]["roll_full"], 1.0)
        side = 1.0 if roll > 0.0 else -1.0
        lip = (0.045 + 0.125 * bank_factor) * side
        surface = [(1.02, 0.0), (0.38, lip), (-0.55, lip * 0.82), (-0.91, 0.015 * side),
                   (-0.55, lip * 0.22), (0.38, lip * 0.28)]
        surface_mat = mats["bank_top"] if roll > 0.0 else mats["bank_belly"]
        edge_mat = mats["cyan"] if roll > 0.0 else mats["magenta"]
        objects.append(plate(prefix + "bank_surface", surface, surface_mat, -0.246, scale))
        objects.append(wire(prefix + "bank_surface_edge", [closed(scaled(surface, scale))], edge_mat,
                            detail_radius * 1.10, ywire - 0.070 * scale))
    objects.append(wire(prefix + "nacelle_strips", [
        [(0.02 * scale, sign * (NACELLE_Z + 0.105) * scale),
         (-0.72 * scale, sign * (NACELLE_Z + 0.075) * scale)]
        for sign in (1.0, -1.0)
    ], mats["cyan"], detail_radius * 0.72, ywire - 0.043 * scale))
    for idx, (x, z) in enumerate(((1.16, 0.0), (-0.40, 0.49), (-0.40, -0.49), (-1.00, 0.0))):
        objects.append(add_running_light(prefix + str(idx), x, z, scale, mats))
    if flame_len > 0.0:
        objects.extend(add_flame(prefix, scale, mats, flame_len, flame_width, flicker))
    if flash:
        objects.append(plate(prefix + "hit_flash", SHIP_OUTLINE, mats["white"], -0.285, scale))
        flash_lines = [
            [(1.12, 0.20), (1.34, 0.34)], [(0.10, 0.54), (0.02, 0.72)],
            [(-0.72, -0.28), (-0.92, -0.43)], [(-1.02, 0.13), (-1.24, 0.22)],
        ]
        objects.append(wire(prefix + "flash_sparks", scale_lines(flash_lines, scale), mats["white"],
                            detail_radius * 1.2, ywire - 0.10 * scale))
    transform_objects(objects, xoff, roll)
    return objects


def add_sparks_and_crack(prefix, xoff, scale, mats, critical=False):
    detail = STYLE["materials"]["wire_radius"] * scale * STYLE["outline"]["detail_scale"]
    y = STYLE["player"]["detail_y"] * scale
    crack = [[(0.30, 0.12), (0.12, 0.04), (-0.02, 0.10), (-0.22, -0.02), (-0.43, 0.04)]]
    sparks = [
        [(-0.04, 0.06), (0.18, 0.31)], [(-0.08, 0.04), (-0.34, 0.27)],
        [(-0.05, 0.03), (0.06, -0.25)], [(-0.11, 0.05), (-0.40, -0.16)],
        [(-0.02, 0.08), (0.32, 0.12)],
    ]
    objects = [wire(prefix + "crack", scale_lines(crack, scale), mats["white"], detail * 1.1, y)]
    objects.append(wire(prefix + "sparks", scale_lines(sparks, scale), mats["orange"], detail * 1.15, y - 0.02 * scale))
    for i, (x, z) in enumerate(((0.18, 0.31), (-0.34, 0.27), (0.06, -0.25))):
        objects.append(plate(prefix + "spark" + str(i), circle(x * scale, z * scale, 0.035 * scale, 12),
                             mats["orange"], -0.28, 1.0))
    if critical:
        hot_panels = [
            [(0.42, 0.10), (0.10, 0.08), (-0.20, 0.12), (0.08, -0.06)],
            [(-0.46, 0.34), (-0.34, 0.49), (-0.60, 0.24)],
        ]
        for i, poly in enumerate(hot_panels):
            objects.append(plate(prefix + "hot" + str(i), poly, mats["orange"], -0.275, scale))
        smoke_lines = [
            [(-0.78, 0.13), (-1.02, 0.26), (-1.24, 0.22), (-1.39, 0.35)],
            [(-0.84, -0.08), (-1.07, -0.02), (-1.28, -0.13), (-1.43, -0.07)],
            [(-0.63, 0.29), (-0.83, 0.45), (-1.03, 0.42)],
        ]
        objects.append(wire(prefix + "smoke", scale_lines(smoke_lines, scale), mats["smoke"],
                            detail * 3.4, y + 0.08 * scale))
        flicker = [[(0.72, -0.16), (0.50, -0.05), (0.20, -0.12), (-0.12, -0.02)]]
        objects.append(wire(prefix + "critical_flicker", scale_lines(flicker, scale), mats["orange"],
                            detail * 1.7, y - 0.045 * scale))
    transform_objects(objects, xoff, 0.0)
    return objects


def build_player_ship():
    reset_scene()
    mats = ship_materials()
    add_ship("player_", 0.0, STYLE["player"]["ship_scale"], mats)
    side_camera(STYLE["camera"]["frames"]["player_ship"][0])
    render_asset("player_ship")


def build_player_ship_hero():
    reset_scene()
    mats = ship_materials()
    add_ship("hero_", 0.0, STYLE["player"]["ship_scale"], mats, hero=True)
    side_camera(STYLE["camera"]["frames"]["player_ship_hero"][0])
    render_asset("player_ship_hero", hero=True)


def strip_centers(frames):
    cell = STYLE["player"]["cell_world"]
    return [(i - (frames - 1) * 0.5) * cell for i in range(frames)]


def build_bank_strip(name, direction):
    reset_scene()
    mats = ship_materials()
    frames = spec(name)["frames"]
    rolls = (STYLE["player"]["roll_slight"], STYLE["player"]["roll_full"])
    for i, center in enumerate(strip_centers(frames)):
        add_ship(name + str(i) + "_", center + STYLE["player"]["strip_x_shift"],
                 STYLE["player"]["strip_scale"], mats, roll=direction * rolls[i])
    side_camera(STYLE["camera"]["frames"][name][0], margin=1.0)
    render_asset(name)


def build_player_ship_bank_up():
    build_bank_strip("player_ship_bank_up", 1.0)


def build_player_ship_bank_down():
    build_bank_strip("player_ship_bank_down", -1.0)


def build_player_ship_thrust():
    reset_scene()
    mats = ship_materials()
    name = "player_ship_thrust"
    for i, center in enumerate(strip_centers(spec(name)["frames"])):
        add_ship(name + str(i) + "_", center + STYLE["player"]["strip_x_shift"],
                 STYLE["player"]["strip_scale"], mats,
                 STYLE["player"]["flame_lengths"][i], STYLE["player"]["flame_widths"][i], flicker=(i == 2))
    side_camera(STYLE["camera"]["frames"][name][0], margin=1.0)
    render_asset(name)


def build_player_ship_damage():
    reset_scene()
    mats = ship_materials()
    name = "player_ship_damage"
    centers = strip_centers(spec(name)["frames"])
    scale = STYLE["player"]["strip_scale"]
    shift = STYLE["player"]["strip_x_shift"]
    add_ship(name + "0_", centers[0] + shift, scale, mats, flash=True)
    add_ship(name + "1_", centers[1] + shift, scale, mats)
    add_sparks_and_crack(name + "hit_", centers[1] + shift, scale, mats)
    add_ship(name + "2_", centers[2] + shift, scale, mats)
    add_sparks_and_crack(name + "critical_", centers[2] + shift, scale, mats, critical=True)
    side_camera(STYLE["camera"]["frames"][name][0], margin=1.0)
    render_asset(name)


def polygon_mask(width, height, poly, x_range, z_range):
    xs = (np.arange(width) + 0.5) / width * (x_range[1] - x_range[0]) + x_range[0]
    zs = (np.arange(height) + 0.5) / height * (z_range[1] - z_range[0]) + z_range[0]
    xg, zg = np.meshgrid(xs, zs)
    inside = np.zeros((height, width), dtype=bool)
    for i in range(len(poly)):
        x1, z1 = poly[i]
        x2, z2 = poly[(i + 1) % len(poly)]
        crosses = ((z1 > zg) != (z2 > zg))
        xint = (x2 - x1) * (zg - z1) / ((z2 - z1) + 1e-9) + x1
        inside ^= crosses & (xg < xint)
    return inside, xg, zg


def edge_distance(mask, xg, zg, poly):
    dist = np.full(mask.shape, 99.0, dtype=np.float32)
    for i in range(len(poly)):
        x1, z1 = poly[i]
        x2, z2 = poly[(i + 1) % len(poly)]
        vx, vz = x2 - x1, z2 - z1
        denom = vx * vx + vz * vz + 1e-9
        t = np.clip(((xg - x1) * vx + (zg - z1) * vz) / denom, 0.0, 1.0)
        px, pz = x1 + t * vx, z1 + t * vz
        dist = np.minimum(dist, np.sqrt((xg - px) ** 2 + (zg - pz) ** 2))
    return dist


def build_player_ship_n():
    name = "player_ship_n"
    width, height = spec(name)["size"]
    scale = STYLE["player"]["ship_scale"]
    cam_width = STYLE["camera"]["frames"]["player_ship"][0] * STYLE["camera"]["margin"]
    cam_height = cam_width * height / width
    hull = scaled(SHIP_OUTLINE, scale)
    mask, xg, zg = polygon_mask(width, height, hull, (-cam_width / 2, cam_width / 2), (-cam_height / 2, cam_height / 2))
    dist = edge_distance(mask, xg, zg, hull)
    dome = np.sqrt(np.clip(dist / (0.34 * scale), 0.0, 1.0)) * mask.astype(np.float32)
    canopy_mask, _, _ = polygon_mask(width, height, scaled(CANOPY, scale), (-cam_width / 2, cam_width / 2), (-cam_height / 2, cam_height / 2))
    canopy_dist = edge_distance(canopy_mask, xg, zg, scaled(CANOPY, scale))
    canopy = np.sqrt(np.clip(canopy_dist / (0.11 * scale), 0.0, 1.0)) * canopy_mask.astype(np.float32)
    ridge = np.exp(-np.abs(zg) / (0.055 * scale)) * np.exp(-np.maximum(0.75 * scale - xg, 0.0) / (0.8 * scale))
    heightfield = dome * 0.72 + canopy * 0.48 + ridge * 0.10 * mask.astype(np.float32)
    dzx, dxx = np.gradient(heightfield)
    nx = -dxx * 1.25
    nz = -dzx * 1.25
    ny = np.ones_like(nx)
    length = np.sqrt(nx * nx + ny * ny + nz * nz)
    arr = np.zeros((height, width, 4), dtype=np.float32)
    arr[..., 0] = nx / length * 0.5 + 0.5
    arr[..., 1] = nz / length * 0.5 + 0.5
    arr[..., 2] = ny / length * 0.5 + 0.5
    arr[..., 3] = mask.astype(np.float32)
    write_image(scene_path(name), arr)
    print("[level1_player] wrote player_ship_n", flush=True)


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
    width = int(min_width * STYLE["player"]["contact_scale"])
    height = int(min_height * STYLE["player"]["contact_scale"])
    canvas = np.zeros((height, width, 4), dtype=np.float32)
    top = np.array(color("panel_light")[:3], dtype=np.float32) * 0.48
    bottom = np.array(color("void")[:3], dtype=np.float32)
    t = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    canvas[..., :3] = bottom * (1.0 - t) + top * t
    canvas[..., 3] = 1.0
    cyan = np.array(color("cyan"), dtype=np.float32)
    magenta = np.array(color("magenta"), dtype=np.float32)
    violet = np.array(color("violet"), dtype=np.float32)
    for y in range(50, height - 35, 54):
        canvas[y:y + 1, :, :3] += cyan[:3] * 0.045
    for x in range(0, width, 80):
        canvas[:, x:x + 1, :3] += violet[:3] * 0.025
    draw_rect(canvas, 18, 205, width - 18, height - 18, (0.0, 0.0, 0.0, 0.24))
    for name, (scale, xpos, ypos) in STYLE["player"]["contact_placements"].items():
        img = image_array(scene_path(name))
        img = resize_nearest(img, max(1, int(img.shape[1] * scale)), max(1, int(img.shape[0] * scale)))
        composite(canvas, img, xpos, ypos)
    canvas[height - 20:height - 17, :, :3] = magenta[:3] * 0.65
    canvas[17:20, :, :3] = cyan[:3] * 0.45
    write_image(scene_path("contact_sheet"), canvas)
    print("[level1_player] wrote contact_sheet", flush=True)


BUILDERS = {
    "player_ship": build_player_ship,
    "player_ship_hero": build_player_ship_hero,
    "player_ship_bank_up": build_player_ship_bank_up,
    "player_ship_bank_down": build_player_ship_bank_down,
    "player_ship_thrust": build_player_ship_thrust,
    "player_ship_damage": build_player_ship_damage,
    "player_ship_n": build_player_ship_n,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    rows = level1_assets.AREAS[AREA]
    missing = [name for name in rows if name not in BUILDERS]
    if missing:
        raise RuntimeError("missing builders: " + ", ".join(missing))
    for name in rows:
        BUILDERS[name]()
    build_contact_sheet()
    print("[level1_player] complete", flush=True)


if __name__ == "__main__":
    main()
