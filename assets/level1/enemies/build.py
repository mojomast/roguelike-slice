"""Procedural level 1 enemy sprites in the neon synthwave style.

Run from the repository root:
    blender -b -P assets/level1/enemies/build.py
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

AREA = "enemies"
OUT_DIR = os.environ.get("LEVEL1_OUT") or SCRIPT_DIR

STYLE = copy.deepcopy(neon_style.STYLE)
# Area-only additions: enemy strip framing, contact-sheet layout and hit-flash tuning.
STYLE["camera"]["frames"].update({
    "enemy_drone": (2.00, 2.00),
    "enemy_gunship": (3.20, 1.60),
    "enemy_dart": (2.20, 1.10),
    "enemy_turret": (2.00, 2.00),
    "enemy_mine": (1.85, 1.85),
    "enemy_carrier": (4.80, 2.40),
})
STYLE["enemy"] = {
    "cell_margin": 1.025,
    "hit_wire_strength": 12.0,
    "hit_hull_alpha": 0.88,
    "hit_hull_emission": 1.1,
    "sheet_padding": 52,
    "sheet_placements": {
        "enemy_carrier": (1.80, 80, 40),
        "enemy_gunship": (2.20, 90, 240),
        "enemy_drone": (2.80, 90, 430),
        "enemy_turret": (2.80, 850, 430),
        "enemy_dart": (3.20, 100, 665),
        "enemy_mine": (3.20, 950, 640),
    },
}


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


def hull_material(name="hull", alpha=None, hit=False):
    if alpha is None:
        alpha = STYLE["materials"]["hull_alpha"]
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = color("white" if hit else "hull")
    bsdf.inputs["Metallic"].default_value = STYLE["materials"]["hull_metallic"]
    bsdf.inputs["Roughness"].default_value = STYLE["materials"]["hull_roughness"]
    bsdf.inputs["Emission Color"].default_value = color("white" if hit else "hull_glow")
    emission = STYLE["enemy"]["hit_hull_emission"] if hit else STYLE["materials"]["hull_emission"]
    bsdf.inputs["Emission Strength"].default_value = emission
    bsdf.inputs["Alpha"].default_value = alpha
    if alpha < 1.0:
        mat.surface_render_method = "BLENDED"
    return mat


def enemy_materials(hit=False, tag=""):
    if hit:
        white = emission_material("hit_white" + tag, "white", STYLE["enemy"]["hit_wire_strength"])
        return {"hull": hull_material("hit_hull" + tag, STYLE["enemy"]["hit_hull_alpha"], True),
                "main": white, "accent": white, "detail": white, "core": white, "white": white}
    return {
        "hull": hull_material("enemy_hull" + tag),
        "main": emission_material("magenta_wire" + tag, "magenta", STYLE["materials"]["accent_strength"]),
        "accent": emission_material("orange_wire" + tag, "orange", STYLE["materials"]["accent_strength"]),
        "detail": emission_material("violet_wire" + tag, "violet"),
        "core": emission_material("hot_core" + tag, "orange", STYLE["materials"]["accent_strength"] * 1.2),
        "white": emission_material("white_core" + tag, "white", STYLE["materials"]["accent_strength"]),
    }


def scaled(points, xoff=0.0, scale=1.0, zoff=0.0):
    return [(x * scale + xoff, z * scale + zoff) for x, z in points]


def rotate_points(points, angle):
    ca, sa = math.cos(angle), math.sin(angle)
    return [(x * ca - z * sa, x * sa + z * ca) for x, z in points]


def moved(points, xoff, zoff=0.0):
    return [(x + xoff, z + zoff) for x, z in points]


def closed(poly):
    return list(poly) + [poly[0]]


def circle(cx, cz, radius, count=48, xradius=None, start=0.0, end=math.tau):
    xr = xradius if xradius is not None else radius
    return [(cx + math.cos(start + (end - start) * i / (count - 1)) * xr,
             cz + math.sin(start + (end - start) * i / (count - 1)) * radius)
            for i in range(count)]


def rect(cx, cz, length, width, angle=0.0):
    base = [(length * 0.5, width * 0.5), (length * 0.5, -width * 0.5),
            (-length * 0.5, -width * 0.5), (-length * 0.5, width * 0.5)]
    return moved(rotate_points(base, angle), cx, cz)


def star(cx, cz, inner, outer, points, phase=0.0):
    result = []
    for i in range(points * 2):
        radius = outer if i % 2 == 0 else inner
        angle = phase + math.tau * i / (points * 2)
        result.append((cx + math.cos(angle) * outer if i % 2 == 0 else cx + math.cos(angle) * inner,
                       cz + math.sin(angle) * radius))
    return result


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


def plate(name, outline, material, y=0.0, xoff=0.0, scale=1.0, zoff=0.0):
    pts = scaled(outline, xoff, scale, zoff)
    mesh = bpy.data.meshes.new(name + "_mesh")
    mesh.from_pydata([(x, y, z) for x, z in pts], [], [tuple(range(len(pts)))])
    mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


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
            x, z = co[:2]
            yy = co[1] if len(co) == 3 else y
            point.co = (x, yy, z, 1.0)
    curve.materials.append(material)
    obj = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(obj)
    return obj


def side_camera(width, height, zcenter=0.0, margin=None):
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


def spec(name):
    return level1_assets.assets(AREA)[name]


def configure_render(name):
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
    scene.render.filepath = os.path.join(OUT_DIR, level1_assets.filename(name))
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
    print("[level1-enemies] rendering " + name, flush=True)
    bpy.ops.render.render(write_still=True)



def scale_new_geometry(before_names, xoff, zcenter, xscale, zscale):
    for obj in bpy.data.objects:
        if obj.name in before_names:
            continue
        if obj.type == "MESH":
            for vertex in obj.data.vertices:
                vertex.co.x = xoff + (vertex.co.x - xoff) * xscale
                vertex.co.z = zcenter + (vertex.co.z - zcenter) * zscale
        elif obj.type == "CURVE":
            for spline in obj.data.splines:
                for point in spline.points:
                    point.co.x = xoff + (point.co.x - xoff) * xscale
                    point.co.z = zcenter + (point.co.z - zcenter) * zscale

def strip_layout(name):
    s = spec(name)
    frames = s["frames"]
    frame_w, height = STYLE["camera"]["frames"][name]
    offsets = [(i - (frames - 1) * 0.5) * frame_w for i in range(frames)]
    return frames, frame_w, height, offsets


def render_strip_frames(name):
    _, frame_w, height, _ = strip_layout(name)
    side_camera(frame_w * spec(name)["frames"], height, margin=STYLE["enemy"]["cell_margin"])
    render_asset(name)


def add_drone(xoff, pose, mats):
    spin = pose * 0.42
    body = circle(xoff, 0.0, 0.59, 8)
    prism("drone_body", body, 0.30, mats["hull"])
    plate("drone_eye", circle(xoff + 0.12, 0.0, 0.17 + pose * 0.025, 24, xradius=0.25), mats["main"], -0.205)
    r = STYLE["materials"]["wire_radius"]
    wire("drone_rim", [circle(xoff, 0.0, 0.78, 48)], mats["accent"], r * 1.45, -0.23)
    wire("drone_inner", [closed(body), circle(xoff + 0.10, 0.0, 0.30, 32, xradius=0.38)], mats["detail"], r, -0.24)
    spokes = []
    for i in range(8):
        a = spin + math.tau * i / 8.0
        spokes.append([(xoff + math.cos(a) * 0.28, math.sin(a) * 0.28),
                       (xoff + math.cos(a) * 0.78, math.sin(a) * 0.78)])
    wire("drone_rotor", spokes, mats["main"], r * 0.82, -0.25)
    lamps = []
    for i in range(4):
        a = -spin + math.tau * i / 4.0 + math.pi / 4.0
        lamps.append(circle(xoff + math.cos(a) * 0.78, math.sin(a) * 0.78, 0.045, 10))
    wire("drone_lamps", lamps, mats["white"], r * 0.55, -0.26)


def build_enemy_drone():
    reset_scene()
    _, _, _, offsets = strip_layout("enemy_drone")
    for pose, xoff in enumerate(offsets):
        add_drone(xoff, pose, enemy_materials(pose == 2, "_d" + str(pose)))
    render_strip_frames("enemy_drone")


def add_gunship(xoff, pose, mats):
    flap = 0.08 * pose
    outline = [(1.43, 0.02), (1.03, 0.24), (0.30, 0.32), (-0.35, 0.59 + flap),
               (-0.82, 0.28), (-1.32, 0.22), (-1.15, 0.0), (-1.32, -0.22),
               (-0.82, -0.28), (-0.35, -0.59 - flap), (0.30, -0.32), (1.03, -0.24)]
    outline = moved(outline, xoff)
    prism("gunship_hull", outline, 0.35, mats["hull"])
    r = STYLE["materials"]["wire_radius"]
    wire("gunship_rim", [closed(outline)], mats["main"], r * 1.38, -0.255)
    details = [
        [(xoff + 1.34, 0.02), (xoff - 0.72, 0.0)],
        [(xoff + 0.85, 0.22), (xoff - 0.30, 0.49 + flap), (xoff - 0.75, 0.22)],
        [(xoff + 0.85, -0.22), (xoff - 0.30, -0.49 - flap), (xoff - 0.75, -0.22)],
        [(xoff - 1.12, 0.15), (xoff - 1.12, -0.15)],
    ]
    wire("gunship_details", details, mats["detail"], r, -0.27)
    plate("gunship_canopy", [(xoff + 0.54, 0.05), (xoff + 0.20, 0.22),
                             (xoff - 0.24, 0.16), (xoff - 0.39, 0.02)], mats["detail"], -0.28)
    for side in (-1, 1):
        z = side * 0.115
        recoil = 0.05 * pose
        plate("gunship_barrel", rect(xoff + 1.21 - recoil, z, 0.78, 0.075), mats["hull"], -0.22)
        wire("gunship_barrel_line", [[(xoff + 0.82 - recoil, z), (xoff + 1.62 - recoil, z)]],
             mats["accent"], r * 0.95, -0.30)
        plate("gunship_muzzle", circle(xoff + 1.62 - recoil, z, 0.055, 12, xradius=0.08), mats["core"], -0.31)
    engine = 0.13 + 0.05 * pose
    plate("gunship_engine", [(xoff - 1.15, engine), (xoff - 1.48 - 0.08 * pose, 0.0),
                             (xoff - 1.15, -engine)], mats["core"], -0.24)


def build_enemy_gunship():
    reset_scene()
    _, _, _, offsets = strip_layout("enemy_gunship")
    for pose, xoff in enumerate(offsets):
        add_gunship(xoff, pose, enemy_materials(pose == 2, "_g" + str(pose)))
    render_strip_frames("enemy_gunship")


def add_dart(xoff, pose, mats):
    flex = 0.075 * pose
    body = [(xoff + 1.00, 0.0), (xoff + 0.30, 0.16), (xoff - 0.45, 0.10),
            (xoff - 0.88, 0.27 + flex), (xoff - 0.67, 0.0),
            (xoff - 0.88, -0.27 - flex), (xoff - 0.45, -0.10), (xoff + 0.30, -0.16)]
    prism("dart_body", body, 0.16, mats["hull"])
    r = STYLE["materials"]["wire_radius"]
    wire("dart_rim", [closed(body)], mats["main"], r * 1.15, -0.16)
    wire("dart_spine", [[(xoff + 0.93, 0.0), (xoff - 0.72, 0.0)],
                        [(xoff + 0.22, 0.12), (xoff - 0.56, 0.0), (xoff + 0.22, -0.12)]],
         mats["detail"], r * 0.72, -0.18)
    plate("dart_eye", circle(xoff + 0.54, 0.0, 0.055 + pose * 0.018, 14, xradius=0.10), mats["core"], -0.19)
    trail_len = 0.20 + pose * 0.10
    wire("dart_trail", [[(xoff - 0.70, 0.08), (xoff - 0.70 - trail_len, 0.03)],
                        [(xoff - 0.70, -0.08), (xoff - 0.70 - trail_len, -0.03)]],
         mats["accent"], r * 0.9, -0.17)


def build_enemy_dart():
    reset_scene()
    _, _, _, offsets = strip_layout("enemy_dart")
    for pose, xoff in enumerate(offsets):
        add_dart(xoff, pose, enemy_materials(pose == 2, "_a" + str(pose)))
    render_strip_frames("enemy_dart")


def add_turret(xoff, pose, mats):
    before_names = set(obj.name for obj in bpy.data.objects)
    angle = math.radians(-10 + pose * 28)
    base = [(xoff - 0.65, -0.76), (xoff + 0.65, -0.76), (xoff + 0.46, -0.43),
            (xoff + 0.25, -0.31), (xoff - 0.25, -0.31), (xoff - 0.46, -0.43)]
    dome = circle(xoff, -0.22, 0.52, 24, xradius=0.58, start=0.0, end=math.pi)
    dome += [(xoff - 0.58, -0.25)]
    prism("turret_base", base, 0.32, mats["hull"])
    prism("turret_dome", dome, 0.28, mats["hull"])
    r = STYLE["materials"]["wire_radius"]
    wire("turret_rims", [closed(base), closed(dome), circle(xoff, -0.20, 0.37, 32, xradius=0.43)],
         mats["main"], r * 1.15, -0.23)
    direction = (math.cos(angle), math.sin(angle))
    bx = xoff + direction[0] * 0.55
    bz = -0.15 + direction[1] * 0.55
    barrel = rect((xoff + bx) * 0.5, (-0.15 + bz) * 0.5, 0.88, 0.16, angle)
    plate("turret_barrel", barrel, mats["hull"], -0.26)
    wire("turret_barrel_wire", [[(xoff, -0.15), (bx, bz)], closed(barrel)], mats["accent"], r * 1.08, -0.30)
    plate("turret_muzzle", circle(bx, bz, 0.085 + pose * 0.018, 14, xradius=0.11), mats["core"], -0.315)
    for side in (-1, 1):
        wire("turret_mount_light", [[(xoff + side * 0.48, -0.63), (xoff + side * 0.28, -0.63)]],
             mats["accent"], r * 1.25, -0.24)
    scale_new_geometry(before_names, xoff, -0.12, 1.30, 1.30)


def build_enemy_turret():
    reset_scene()
    _, _, _, offsets = strip_layout("enemy_turret")
    for pose, xoff in enumerate(offsets):
        add_turret(xoff, pose, enemy_materials(pose == 2, "_t" + str(pose)))
    render_strip_frames("enemy_turret")


def add_mine(xoff, pose, mats):
    phase = pose * 0.18
    shell = star(xoff, 0.0, 0.47, 0.78, 8, phase)
    prism("mine_spikes", shell, 0.22, mats["hull"])
    core_r = 0.23 + pose * 0.055
    plate("mine_core", circle(xoff, 0.0, core_r, 28), mats["core"], -0.18)
    r = STYLE["materials"]["wire_radius"]
    wire("mine_shell", [closed(shell), circle(xoff, 0.0, 0.49, 36)], mats["main"], r * 1.08, -0.20)
    spokes = []
    for i in range(8):
        a = phase + math.tau * i / 8.0
        spokes.append([(xoff + math.cos(a) * 0.38, math.sin(a) * 0.38),
                       (xoff + math.cos(a) * 0.78, math.sin(a) * 0.78)])
    wire("mine_spoke_lines", spokes, mats["accent"], r * 0.72, -0.22)
    wire("mine_core_cross", [[(xoff - core_r * 0.72, 0.0), (xoff + core_r * 0.72, 0.0)],
                             [(xoff, -core_r * 0.72), (xoff, core_r * 0.72)]],
         mats["white"], r * 0.62, -0.23)


def build_enemy_mine():
    reset_scene()
    _, _, _, offsets = strip_layout("enemy_mine")
    for pose, xoff in enumerate(offsets):
        add_mine(xoff, pose, enemy_materials(pose == 2, "_m" + str(pose)))
    render_strip_frames("enemy_mine")


def add_carrier(xoff, pose, mats):
    before_names = set(obj.name for obj in bpy.data.objects)
    lift = 0.035 * pose
    outline = [(xoff + 2.12, 0.04), (xoff + 1.72, 0.37), (xoff + 0.85, 0.53),
               (xoff - 0.30, 0.72 + lift), (xoff - 1.32, 0.58), (xoff - 2.02, 0.25),
               (xoff - 2.22, 0.0), (xoff - 2.02, -0.25), (xoff - 1.32, -0.58),
               (xoff - 0.30, -0.72 - lift), (xoff + 0.85, -0.53), (xoff + 1.72, -0.37)]
    prism("carrier_hull", outline, 0.48, mats["hull"])
    r = STYLE["materials"]["wire_radius"]
    wire("carrier_rim", [closed(outline)], mats["main"], r * 1.55, -0.34)
    details = [
        [(xoff + 1.95, 0.03), (xoff - 1.45, 0.0)],
        [(xoff + 1.50, 0.32), (xoff + 0.40, 0.48), (xoff - 1.30, 0.48)],
        [(xoff + 1.50, -0.32), (xoff + 0.40, -0.48), (xoff - 1.30, -0.48)],
        [(xoff - 1.85, 0.18), (xoff - 1.85, -0.18)],
    ]
    wire("carrier_details", details, mats["detail"], r * 0.95, -0.36)
    bay_open = 0.24 + pose * 0.07
    bay = rect(xoff + 0.38, 0.0, 1.15, bay_open * 2.0)
    plate("carrier_hangar", bay, mats["hull"], -0.37)
    wire("carrier_hangar_rim", [closed(bay)], mats["accent"], r * 1.18, -0.39)
    for i in range(4):
        z = -bay_open + (i + 0.5) * bay_open * 0.5
        wire("carrier_bay_lights", [[(xoff - 0.10, z), (xoff + 0.86, z)]],
             mats["core" if (i + pose) % 2 == 0 else "white"], r * 0.42, -0.405)
    for z in (-0.43, 0.43):
        plate("carrier_engine", [(xoff - 1.88, z + 0.12), (xoff - 2.28 - pose * 0.10, z),
                                 (xoff - 1.88, z - 0.12)], mats["core"], -0.33)
    for z in (-0.25, 0.25):
        wire("carrier_forward_gun", [[(xoff + 1.42, z), (xoff + 2.18, z)]], mats["accent"], r * 0.9, -0.38)
    scale_new_geometry(before_names, xoff, 0.0, 1.0, 1.22)


def build_enemy_carrier():
    reset_scene()
    _, _, _, offsets = strip_layout("enemy_carrier")
    for pose, xoff in enumerate(offsets):
        add_carrier(xoff, pose, enemy_materials(pose == 2, "_c" + str(pose)))
    render_strip_frames("enemy_carrier")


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


def build_contact_sheet():
    min_width, min_height = level1_assets.CONTACT_SHEET["size"]
    width = int(min_width * STYLE["contact_sheet_scale"])
    height = int(min_height * STYLE["contact_sheet_scale"])
    canvas = np.zeros((height, width, 4), dtype=np.float32)
    top = np.array(color("hull")[:3], dtype=np.float32)
    bottom = np.array(color("void")[:3] + np.array((0.012, 0.0, 0.025)), dtype=np.float32)
    t = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    canvas[..., :3] = bottom * (1.0 - t) + top * t
    canvas[..., 3] = 1.0
    cyan = np.array(color("cyan"), dtype=np.float32)
    magenta = np.array(color("magenta"), dtype=np.float32)
    orange = np.array(color("orange"), dtype=np.float32)
    for y in range(38, height, 72):
        canvas[y:y + 1, :, :3] += cyan[:3] * 0.07
    for x in range(24, width, 96):
        canvas[:, x:x + 1, :3] += magenta[:3] * 0.035
    for name, (scale, xpos, ypos) in STYLE["enemy"]["sheet_placements"].items():
        img = image_array(os.path.join(OUT_DIR, level1_assets.filename(name)))
        img = resize_nearest(img, max(1, int(img.shape[1] * scale)), max(1, int(img.shape[0] * scale)))
        composite(canvas, img, xpos, ypos)
        canvas[max(0, ypos - 10):max(0, ypos - 8), xpos:min(width, xpos + img.shape[1]), :3] = orange[:3] * 0.48
    canvas[height - 24:height - 22, :, :3] = magenta[:3] * 0.60
    canvas[22:24, :, :3] = cyan[:3] * 0.48
    write_image(os.path.join(OUT_DIR, level1_assets.filename("contact_sheet")), canvas)
    print("[level1-enemies] wrote contact_sheet", flush=True)


BUILDERS = {
    "enemy_drone": build_enemy_drone,
    "enemy_gunship": build_enemy_gunship,
    "enemy_dart": build_enemy_dart,
    "enemy_turret": build_enemy_turret,
    "enemy_mine": build_enemy_mine,
    "enemy_carrier": build_enemy_carrier,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    rows = [name for name, row in level1_assets.assets(AREA).items() if row["kind"] != "sheet"]
    missing = [name for name in rows if name not in BUILDERS]
    if missing:
        raise RuntimeError("missing builders: " + ", ".join(missing))
    for name in rows:
        BUILDERS[name]()
    build_contact_sheet()
    print("[level1-enemies] complete", flush=True)


if __name__ == "__main__":
    main()
