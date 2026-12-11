"""Procedural neon synthwave level-1 boss assets.

Run from the repository root:
    blender -b -P assets/level1/bosses/build.py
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
AREA = "bosses"

STYLE = copy.deepcopy(neon_style.STYLE)
# Area-only look and framing controls. Geometry dimensions stay with the
# builders; every reusable colour, glow and line weight is tuned here.
STYLE.update({
    "boss_mid_spacing": 4.8,
    "boss_final_spacing": 5.7,
    "boss_line_scale": 1.45,
    "boss_detail_scale": 0.78,
    "boss_leg_scale": 1.15,
    "boss_red_strength": 10.5,
    "boss_hot_strength": 13.0,
    "boss_shield_alpha": 0.42,
    "core_camera_width": 3.25,
    "cannon_camera_width": 4.35,
    "cannon_camera_x": -0.235,
    "sheet_margin": 42,
})
STYLE["palette"].update({
    "red": (1.0, 0.025, 0.055, 1.0),
    "deep_orange": (0.72, 0.055, 0.012, 1.0),
})


def color(name):
    return STYLE["palette"][name]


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
    if alpha < 1.0:
        mat.surface_render_method = "BLENDED"
    return mat


def boss_materials():
    return {
        "hull": hull_material(),
        "shield": hull_material("shield_hull", STYLE["boss_shield_alpha"]),
        "cyan": emission_material("boss_cyan", "cyan"),
        "magenta": emission_material("boss_magenta", "magenta", STYLE["materials"]["accent_strength"]),
        "violet": emission_material("boss_violet", "violet"),
        "orange": emission_material("boss_orange", "orange", STYLE["materials"]["accent_strength"]),
        "red": emission_material("boss_red", "red", STYLE["boss_red_strength"]),
        "white": emission_material("boss_white", "white", STYLE["boss_hot_strength"]),
    }


def scaled(points, xoff=0.0, scale=1.0, zoff=0.0):
    return [(x * scale + xoff, z * scale + zoff) for x, z in points]


def transformed(points, xoff=0.0, zoff=0.0, scale=1.0, angle=0.0):
    ca, sa = math.cos(angle), math.sin(angle)
    return [((x * ca - z * sa) * scale + xoff, (x * sa + z * ca) * scale + zoff)
            for x, z in points]


def prism(name, outline, depth, material, xoff=0.0, scale=1.0, zoff=0.0):
    pts = scaled(outline, xoff, scale, zoff)
    n = len(pts)
    verts = [(x, -depth * 0.5, z) for x, z in pts]
    verts += [(x, depth * 0.5, z) for x, z in pts]
    faces = [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))]
    faces += [(i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)]
    mesh = bpy.data.meshes.new(name + "_mesh")
    mesh.from_pydata(verts, [], faces)
    mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def plate(name, outline, material, y=0.0):
    mesh = bpy.data.meshes.new(name + "_mesh")
    mesh.from_pydata([(x, y, z) for x, z in outline], [], [tuple(range(len(outline)))])
    mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def closed(poly):
    return list(poly) + [poly[0]]


def circle(cx, cz, radius, count=48, xradius=None, start=0.0, end=math.tau):
    xr = xradius if xradius is not None else radius
    return [(cx + math.cos(start + (end - start) * i / (count - 1)) * xr,
             cz + math.sin(start + (end - start) * i / (count - 1)) * radius)
            for i in range(count)]


def sector(cx, cz, inner, outer, start, end, count=10):
    outer_arc = circle(cx, cz, outer, count, start=start, end=end)
    inner_arc = circle(cx, cz, inner, count, start=end, end=start)
    return outer_arc + inner_arc


def wire(name, polylines, material, radius=None, y=-0.18):
    curve = bpy.data.curves.new(name + "_curve", "CURVE")
    curve.dimensions = "3D"
    curve.resolution_u = 1
    curve.bevel_depth = radius if radius is not None else STYLE["materials"]["wire_radius"]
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


def side_camera(width, height=0.0, zcenter=0.0, margin=None, xcenter=0.0):
    scene = bpy.context.scene
    data = bpy.data.cameras.new("side_camera")
    data.type = "ORTHO"
    data.ortho_scale = width * (STYLE["camera"]["margin"] if margin is None else margin)
    data.clip_start = 0.01
    data.clip_end = 100.0
    cam = bpy.data.objects.new("side_camera", data)
    bpy.context.collection.objects.link(cam)
    cam.location = (xcenter, -STYLE["camera"]["distance"], zcenter)
    direction = Vector((xcenter, 0.0, zcenter)) - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam
    return cam


def asset_spec(name):
    return level1_assets.AREAS[AREA][name]


def asset_path(name):
    return os.path.join(OUT_DIR, level1_assets.filename(name))


def configure_render(name):
    scene = bpy.context.scene
    width, height = asset_spec(name)["size"]
    scene.render.engine = STYLE["render"]["engine"]
    if hasattr(scene, "eevee") and hasattr(scene.eevee, "taa_render_samples"):
        scene.eevee.taa_render_samples = STYLE["render"]["samples"]
    scene.render.resolution_x = width
    scene.render.resolution_y = height
    scene.render.resolution_percentage = int(STYLE["render"]["resolution_percentage"] * STYLE["render_scale"])
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    scene.render.film_transparent = True
    scene.render.filepath = asset_path(name)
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
        glare.inputs["Threshold"].default_value = STYLE["render"]["glare_threshold"]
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


def render_asset(name, tile=False):
    configure_render(name)
    print("[level1_bosses] rendering " + name, flush=True)
    bpy.ops.render.render(write_still=True)
    if tile:
        force_tile_edges(asset_path(name))


def render_strip(name, spacing, frames):
    side_camera(spacing * frames, margin=1.0)
    render_asset(name)


def mid_shell_outline():
    return [(1.05, 0.0), (0.78, 0.65), (0.15, 0.98), (-0.85, 0.86),
            (-1.45, 0.42), (-1.62, 0.0), (-1.45, -0.42), (-0.85, -0.86),
            (0.15, -0.98), (0.78, -0.65)]


def add_mid_legs(cx, mats, damaged=False):
    r = STYLE["materials"]["wire_radius"] * STYLE["boss_leg_scale"]
    legs = []
    claws = []
    for side in (-1, 1):
        for i, xroot in enumerate((-1.12, -0.35, 0.48)):
            reach = 1.42 + 0.12 * i + (0.10 if damaged else 0.0)
            zroot = side * (0.54 + 0.10 * i)
            zmid = side * (1.03 + 0.10 * i)
            zend = side * (1.35 + 0.08 * i)
            xend = xroot + (-0.34 + 0.34 * i) - (0.06 if damaged else 0.0)
            legs.append([(cx + xroot, zroot), (cx + xroot - 0.34, zmid), (cx + xend, zend)])
            claw = [(cx + xend - 0.16 * reach / 1.6, zend),
                    (cx + xend + 0.20, zend + side * 0.10),
                    (cx + xend + 0.07, zend - side * 0.13)]
            claws.append(closed(claw))
    wire("mid_legs", legs, mats["magenta"], r, -0.34)
    wire("mid_claws", claws, mats["cyan"], r * 0.74, -0.36)


def add_mid_cannon(cx, mats, overheated=False):
    r = STYLE["materials"]["wire_radius"]
    glow = mats["orange" if overheated else "cyan"]
    barrel = [(cx + 0.64, 0.24), (cx + 2.03, 0.18), (cx + 2.20, 0.08),
              (cx + 2.20, -0.08), (cx + 2.03, -0.18), (cx + 0.64, -0.24)]
    prism("mid_cannon_hull", barrel, 0.30, mats["hull"])
    wire("mid_cannon_rim", [closed(barrel)], mats["violet"], r * 1.15, -0.30)
    wire("mid_cannon_bore", [
        [(cx + 0.84, 0.09), (cx + 2.18, 0.09)],
        [(cx + 0.84, -0.09), (cx + 2.18, -0.09)],
        [(cx + 1.04, 0.0), (cx + 2.22, 0.0)],
    ], glow, r * 0.86, -0.34)
    muzzle = [(cx + 2.12, 0.22), (cx + 2.34, 0.13), (cx + 2.34, -0.13), (cx + 2.12, -0.22)]
    wire("mid_muzzle", [closed(muzzle), [(cx + 2.23, 0.17), (cx + 2.23, -0.17)]],
         mats["orange" if overheated else "magenta"], r * 1.05, -0.37)


def add_mid_intact(cx, mats):
    shell = scaled(mid_shell_outline(), cx)
    prism("mid_shell", mid_shell_outline(), 0.62, mats["hull"], cx)
    r = STYLE["materials"]["wire_radius"] * STYLE["boss_line_scale"]
    wire("mid_shell_rim", [closed(shell)], mats["cyan"], r, -0.38)
    seams = [
        [(cx - 1.42, 0.38), (cx - 0.60, 0.18), (cx + 0.73, 0.58)],
        [(cx - 1.42, -0.38), (cx - 0.60, -0.18), (cx + 0.73, -0.58)],
        [(cx - 0.60, 0.18), (cx - 0.38, 0.0), (cx - 0.60, -0.18)],
        [(cx + 0.15, 0.92), (cx + 0.02, 0.34), (cx + 0.44, 0.12)],
        [(cx + 0.15, -0.92), (cx + 0.02, -0.34), (cx + 0.44, -0.12)],
    ]
    wire("mid_armour_seams", seams, mats["violet"], r * STYLE["boss_detail_scale"], -0.40)
    eye = circle(cx + 0.28, 0.0, 0.25, 28, xradius=0.42)
    plate("mid_eye_shutter", eye, mats["magenta"], -0.43)
    wire("mid_eye_shutter_rim", [circle(cx + 0.28, 0.0, 0.31, 32, xradius=0.50)],
         mats["orange"], r * 0.78, -0.45)


def add_mid_broken(cx, mats):
    r = STYLE["materials"]["wire_radius"] * STYLE["boss_line_scale"]
    top = [(-1.45, 0.16), (-1.28, 0.72), (-0.66, 1.00), (0.18, 0.98),
           (0.70, 0.61), (0.35, 0.20), (-0.42, 0.04)]
    bottom = [(x, -z) for x, z in top]
    rear = [(-1.66, 0.34), (-1.45, 0.68), (-1.15, 0.40), (-1.22, 0.0),
            (-1.15, -0.40), (-1.45, -0.68), (-1.66, -0.34)]
    pieces = [
        transformed(top, cx - 0.08, 0.28, angle=0.10),
        transformed(bottom, cx - 0.08, -0.28, angle=-0.10),
        transformed(rear, cx - 0.20, 0.0, angle=-0.05),
    ]
    for i, piece in enumerate(pieces):
        plate("mid_armour_shard", piece, mats["hull"], 0.0)
        wire("mid_shard_rim", [closed(piece)], mats["cyan" if i == 2 else "violet"], r * 0.92, -0.39)
    core = circle(cx + 0.08, 0.0, 0.55, 36, xradius=0.66)
    plate("mid_exposed_core", core, mats["red"], -0.47)
    plate("mid_core_hotspot", circle(cx + 0.17, 0.0, 0.29, 28, xradius=0.39), mats["orange"], -0.49)
    wire("mid_core_rings", [circle(cx + 0.08, 0.0, 0.66, 44, xradius=0.77),
                            circle(cx + 0.08, 0.0, 0.41, 36, xradius=0.52)],
         mats["white"], r * 0.72, -0.51)
    cracks = [
        [(cx - 0.95, 0.62), (cx - 0.58, 0.36), (cx - 0.66, 0.12)],
        [(cx + 0.30, 0.72), (cx + 0.15, 0.39), (cx + 0.45, 0.20)],
        [(cx - 1.00, -0.60), (cx - 0.57, -0.35), (cx - 0.69, -0.10)],
        [(cx + 0.36, -0.70), (cx + 0.17, -0.38), (cx + 0.50, -0.18)],
    ]
    wire("mid_cracks", cracks, mats["orange"], r * 0.66, -0.53)
    sparks = []
    for x, z in ((-0.72, 0.13), (-0.20, -0.08), (0.64, 0.06)):
        sparks.append([(cx + x - 0.10, z), (cx + x + 0.10, z)])
        sparks.append([(cx + x, z - 0.10), (cx + x, z + 0.10)])
    wire("mid_sparks", sparks, mats["white"], r * 0.48, -0.55)


def build_boss_mid():
    reset_scene()
    mats = boss_materials()
    spacing = STYLE["boss_mid_spacing"]
    for index, cx in enumerate((-spacing * 0.5, spacing * 0.5)):
        damaged = index == 1
        add_mid_legs(cx, mats, damaged)
        add_mid_cannon(cx, mats, damaged)
        if damaged:
            add_mid_broken(cx, mats)
        else:
            add_mid_intact(cx, mats)
    render_strip("boss_mid", spacing, 2)


def add_cannon_shape(x0, zc, length, mats, scale=1.0, hot=False):
    body = [(0.0, 0.30), (0.26, 0.43), (0.80, 0.43), (1.18, 0.31),
            (1.00, 0.16), (1.00, -0.16), (1.18, -0.31), (0.80, -0.43),
            (0.26, -0.43), (0.0, -0.30)]
    body = [(x / 1.18 * length, z) for x, z in body]
    body = scaled(body, x0, scale, zc)
    plate("cannon_body", body, mats["hull"], 0.02)
    r = STYLE["materials"]["wire_radius"] * scale
    wire("cannon_rim", [closed(body)], mats["cyan"], r * 1.25, -0.31)
    xend = x0 + length * scale
    rails = [
        [(x0 + 0.22 * scale, zc + 0.17 * scale), (xend - 0.18 * scale, zc + 0.17 * scale)],
        [(x0 + 0.22 * scale, zc - 0.17 * scale), (xend - 0.18 * scale, zc - 0.17 * scale)],
        [(x0 + 0.45 * scale, zc), (xend, zc)],
    ]
    wire("cannon_rails", rails, mats["violet"], r * 0.80, -0.34)
    mz = 0.28 * scale
    muzzle = [(xend - 0.08 * scale, zc + mz), (xend + 0.20 * scale, zc + 0.16 * scale),
              (xend + 0.20 * scale, zc - 0.16 * scale), (xend - 0.08 * scale, zc - mz)]
    wire("cannon_muzzle", [closed(muzzle), [(xend + 0.08 * scale, zc + 0.18 * scale),
                                            (xend + 0.08 * scale, zc - 0.18 * scale)]],
         mats["orange" if hot else "magenta"], r * 1.05, -0.37)
    plate("cannon_charge", circle(xend - 0.01 * scale, zc, 0.09 * scale, 18, xradius=0.16 * scale),
          mats["orange" if hot else "white"], -0.39)


def shield_transform(points, cx, cz, angle, radial_shift=0.0, twist=0.0):
    # Shield sectors are authored around the origin, rotated about their own
    # centroid, then pushed radially so broken frames keep the same framing.
    center_x = sum(p[0] for p in points) / len(points)
    center_z = sum(p[1] for p in points) / len(points)
    ca, sa = math.cos(twist), math.sin(twist)
    nx, nz = math.cos(angle) * radial_shift, math.sin(angle) * radial_shift
    result = []
    for x, z in points:
        lx, lz = x - center_x, z - center_z
        result.append((cx + center_x + nx + lx * ca - lz * sa,
                       cz + center_z + nz + lx * sa + lz * ca))
    return result


def add_final_shields(corex, mats, phase):
    r = STYLE["materials"]["wire_radius"] * STYLE["boss_line_scale"]
    count = 6
    for i in range(count):
        a0 = math.tau * i / count + 0.055
        a1 = math.tau * (i + 1) / count - 0.055
        mid = (a0 + a1) * 0.5
        if phase == 1:
            pts = sector(0.0, 0.0, 1.43, 1.76, a0, a1, 9)
            pts = [(x + corex, z) for x, z in pts]
            plate("final_shield", pts, mats["shield"], 0.06)
            wire("final_shield_wire", [closed(pts)], mats["cyan"], r * 0.83, -0.36)
            continue
        shift = 0.20 + 0.045 * (i % 3)
        twist = (-0.09 if i % 2 else 0.11) + (0.03 if phase == 3 else 0.0)
        half = sector(0.0, 0.0, 1.43, 1.72, a0, mid - 0.025, 6)
        half = shield_transform(half, corex, 0.0, mid, shift, twist)
        wire("final_shield_fragment", [closed(half)], mats["violet"], r * 0.74, -0.35)
        if phase == 2 or i % 2 == 0:
            plate("final_shield_fragment_fill", half, mats["shield"], 0.05)
        if phase == 2:
            a0b, a1b = mid + 0.04, a1 - 0.02
        else:
            a0b, a1b = mid + 0.09, a1 - 0.08
        second = sector(0.0, 0.0, 1.46, 1.67, a0b, a1b, 5)
        second = shield_transform(second, corex, 0.0, (a0b + a1b) * 0.5, shift + 0.08, -twist)
        wire("final_shield_chip", [closed(second)], mats["magenta" if phase == 2 else "orange"],
             r * 0.62, -0.37)


def add_final_core_body(corex, mats, phase):
    hot = phase == 3
    hull = circle(corex, 0.0, 0.72, 10, xradius=0.82)
    prism("final_core_hull", hull, 0.68, mats["hull"])
    r = STYLE["materials"]["wire_radius"] * STYLE["boss_line_scale"]
    rings = [closed(hull), circle(corex, 0.0, 0.98, 56), circle(corex, 0.0, 1.30, 64)]
    ring_mat = mats["orange"] if hot else mats["cyan"]
    wire("final_core_rings", rings, ring_mat, r * (1.03 if hot else 0.93), -0.36)
    spokes = []
    for a in np.linspace(0.0, math.tau, 12, endpoint=False):
        spokes.append([(corex + math.cos(a) * 0.76, math.sin(a) * 0.76),
                       (corex + math.cos(a) * 1.39, math.sin(a) * 1.39)])
    wire("final_spokes", spokes, mats["magenta"] if phase == 1 else mats["violet"],
         r * 0.70, -0.38)
    eye_outer = circle(corex, 0.0, 0.42, 34, xradius=0.54)
    plate("final_eye_outer", eye_outer, mats["white" if hot else "red"], -0.50)
    plate("final_eye_inner", circle(corex + 0.04, 0.0, 0.22, 26, xradius=0.32),
          mats["white" if hot else "orange"], -0.53)
    wire("final_eye_rim", [circle(corex, 0.0, 0.52, 40, xradius=0.66)],
         mats["white" if hot else "orange"], r * 0.84, -0.55)
    if hot:
        cracks = [
            [(corex - 0.14, 0.18), (corex - 0.52, 0.55), (corex - 0.70, 0.92)],
            [(corex + 0.10, 0.20), (corex + 0.42, 0.61), (corex + 0.54, 1.07)],
            [(corex + 0.20, -0.08), (corex + 0.60, -0.38), (corex + 0.82, -0.72)],
            [(corex - 0.08, -0.22), (corex - 0.42, -0.55), (corex - 0.52, -0.98)],
            [(corex - 0.35, 0.0), (corex - 0.90, 0.06), (corex - 1.26, 0.18)],
        ]
        wire("final_overload_cracks", cracks, mats["white"], r * 0.64, -0.58)
        flares = []
        for a in np.linspace(0.0, math.tau, 8, endpoint=False):
            flares.append([(corex + math.cos(a) * 1.08, math.sin(a) * 1.08),
                           (corex + math.cos(a) * 1.52, math.sin(a) * 1.52)])
        wire("final_overload_flares", flares, mats["orange"], r * 0.72, -0.57)


def add_final_boss(cx, mats, phase):
    corex = cx - 0.65
    r = STYLE["materials"]["wire_radius"] * STYLE["boss_line_scale"]
    extended = phase >= 2
    hot = phase == 3
    length = 2.55 if extended else 1.82
    for zc in (-0.76, 0.76):
        joint = circle(cx - 0.12, zc, 0.31, 8, xradius=0.38)
        prism("final_arm_joint", joint, 0.36, mats["hull"])
        wire("final_joint_wire", [closed(joint)], mats["magenta"], r * 0.76, -0.33)
        add_cannon_shape(cx + 0.02, zc, length, mats, 0.88, hot or extended and phase == 2)
    braces = [
        [(corex + 0.48, 0.43), (cx + 0.35, 0.76)],
        [(corex + 0.48, -0.43), (cx + 0.35, -0.76)],
        [(corex + 0.55, 0.0), (cx + 0.28, 0.0)],
    ]
    wire("final_arm_braces", braces, mats["violet"], r * 0.82, -0.31)
    rear_fins = []
    for zc in (-0.62, 0.0, 0.62):
        fin = [(corex - 0.50, zc), (corex - 1.42, zc + 0.24 if zc >= 0 else zc - 0.24),
               (corex - 1.10, zc * 0.45)]
        rear_fins.append(closed(fin))
    wire("final_rear_fins", rear_fins, mats["magenta"], r * 0.78, -0.30)
    add_final_core_body(corex, mats, phase)
    add_final_shields(corex, mats, phase)


def build_boss_final():
    reset_scene()
    mats = boss_materials()
    spacing = STYLE["boss_final_spacing"]
    for phase, cx in enumerate((-spacing, 0.0, spacing), 1):
        add_final_boss(cx, mats, phase)
    render_strip("boss_final", spacing, 3)


def build_boss_final_core():
    reset_scene()
    mats = boss_materials()
    r = STYLE["materials"]["wire_radius"] * STYLE["boss_line_scale"]
    hull = circle(0.0, 0.0, 0.72, 10, xradius=0.82)
    prism("weak_core_hull", hull, 0.68, mats["hull"])
    wire("weak_core_rings", [closed(hull), circle(0.0, 0.0, 1.02, 56),
                             circle(0.0, 0.0, 1.30, 64)], mats["cyan"], r, -0.36)
    spokes = []
    for a in np.linspace(0.0, math.tau, 8, endpoint=False):
        spokes.append([(math.cos(a) * 0.62, math.sin(a) * 0.62),
                       (math.cos(a) * 1.38, math.sin(a) * 1.38)])
    wire("weak_core_spokes", spokes, mats["violet"], r * 0.72, -0.39)
    plate("weak_core_eye", circle(0.0, 0.0, 0.46, 36, xradius=0.60), mats["red"], -0.50)
    plate("weak_core_pupil", circle(0.05, 0.0, 0.23, 28, xradius=0.34), mats["white"], -0.54)
    wire("weak_core_eye_rim", [circle(0.0, 0.0, 0.57, 40, xradius=0.73)],
         mats["orange"], r * 0.88, -0.57)
    side_camera(STYLE["core_camera_width"], margin=1.0)
    render_asset("boss_final_core")


def build_boss_final_cannon():
    reset_scene()
    mats = boss_materials()
    joint = circle(-1.55, 0.0, 0.43, 8, xradius=0.52)
    prism("loose_cannon_joint", joint, 0.40, mats["hull"])
    r = STYLE["materials"]["wire_radius"] * 1.15
    wire("loose_joint_wire", [closed(joint), circle(-1.55, 0.0, 0.28, 24, xradius=0.35)],
         mats["magenta"], r, -0.34)
    add_cannon_shape(-1.38, 0.0, 2.78, mats, 1.0, True)
    wire("loose_power_lines", [
        [(-1.20, 0.30), (-0.55, 0.48), (0.18, 0.35)],
        [(-1.20, -0.30), (-0.55, -0.48), (0.18, -0.35)],
    ], mats["orange"], r * 0.68, -0.40)
    side_camera(STYLE["cannon_camera_width"], margin=1.0, xcenter=STYLE["cannon_camera_x"])
    render_asset("boss_final_cannon")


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
    min_width, min_height = level1_assets.CONTACT_SHEET["size"]
    width = int(min_width * STYLE["contact_sheet_scale"])
    height = int(min_height * STYLE["contact_sheet_scale"])
    canvas = np.zeros((height, width, 4), dtype=np.float32)
    top = np.array(color("hull")[:3], dtype=np.float32) * 1.6
    bottom = np.array((0.006, 0.001, 0.025), dtype=np.float32)
    t = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    canvas[..., :3] = bottom * (1.0 - t) + top * t
    canvas[..., 3] = 1.0
    cyan = np.array(color("cyan"), dtype=np.float32)
    magenta = np.array(color("magenta"), dtype=np.float32)
    violet = np.array(color("violet"), dtype=np.float32)
    for y in range(45, height - 35, 52):
        canvas[y:y + 1, :, :3] += cyan[:3] * 0.08
    for x in range(0, width, 80):
        canvas[:, x:x + 1, :3] += violet[:3] * 0.045
    margin = STYLE["sheet_margin"]
    draw_rect(canvas, margin, 485, width - margin, 850, (0.0, 0.0, 0.0, 0.24))
    draw_rect(canvas, margin, 125, width - margin, 425, (0.0, 0.0, 0.0, 0.18))
    placements = [
        ("boss_final", 0.80, 186, 515),
        ("boss_mid", 1.12, 135, 170),
        ("boss_final_core", 1.80, 818, 170),
        ("boss_final_cannon", 2.40, 1158, 210),
    ]
    for name, scale, xpos, ypos in placements:
        img = image_array(asset_path(name))
        img = resize_nearest(img, max(1, int(img.shape[1] * scale)), max(1, int(img.shape[0] * scale)))
        composite(canvas, img, xpos, ypos)
    canvas[482:484, margin:width - margin, :3] = magenta[:3] * 0.72
    canvas[426:428, margin:width - margin, :3] = cyan[:3] * 0.62
    write_image(asset_path("contact_sheet"), canvas)
    print("[level1_bosses] wrote contact_sheet", flush=True)


BUILDERS = {
    "boss_mid": build_boss_mid,
    "boss_final": build_boss_final,
    "boss_final_core": build_boss_final_core,
    "boss_final_cannon": build_boss_final_cannon,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    expected = list(level1_assets.AREAS[AREA])
    missing = [name for name in expected if name not in BUILDERS]
    if missing:
        raise RuntimeError("missing builders: " + ", ".join(missing))
    for name in expected:
        BUILDERS[name]()
    build_contact_sheet()
    print("[level1_bosses] complete", flush=True)


if __name__ == "__main__":
    main()
