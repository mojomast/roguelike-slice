"""Procedural neon synthwave wireframe audition assets.

Run from the repository root:
    blender -b -P assets/auditions/neon_synthwave/build.py
"""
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
import asset_list  # noqa: E402

OUT_DIR = os.environ.get("AUDITION_OUT") or SCRIPT_DIR

STYLE = {
    "palette": {
        "void": (0.004, 0.002, 0.012, 1.0),
        "hull": (0.012, 0.006, 0.032, 1.0),
        "hull_glow": (0.10, 0.015, 0.22, 1.0),
        "cyan": (0.00, 0.92, 1.00, 1.0),
        "magenta": (1.00, 0.015, 0.72, 1.0),
        "violet": (0.46, 0.06, 1.00, 1.0),
        "orange": (1.00, 0.20, 0.025, 1.0),
        "white": (0.82, 0.96, 1.00, 1.0),
    },
    "materials": {
        "wire_radius": 0.022,
        "background_wire_radius": 0.032,
        "near_wire_radius": 0.060,
        "bevel_resolution": 1,
        "hull_metallic": 0.25,
        "hull_roughness": 0.34,
        "hull_emission": 0.22,
        "hull_alpha": 0.68,
        "wire_strength": 6.5,
        "accent_strength": 9.0,
        "fill_strength": 2.4,
        "background_strengths": {"cyan": 4.5, "magenta": 5.5, "violet": 4.0, "orange": 5.0, "white": 4.0},
        "boss_radius_scale": 1.4,
        "bullet_rim_radius": 0.028,
        "bullet_detail_radius": 0.022,
        "orb_rim_radius": 0.045,
        "orb_detail_radius": 0.025,
    },
    "shading": {
        "view_transform": "Standard",
        "look": "Medium High Contrast",
        "exposure": 0.25,
    },
    "outline": {
        "rim_scale": 1.35,
        "detail_scale": 0.72,
    },
    "render": {
        "engine": "BLENDER_EEVEE_NEXT",
        "samples": 4,
        "resolution_percentage": 100,
        "use_glare": True,
        "glare_type": "FOG_GLOW",
        "glare_quality": "LOW",
        "glare_threshold": 0.45,
        "glare_size": 6,
        "glare_mix": -0.18,
    },
    "render_scale": 1.0,
    "contact_sheet_scale": 1.25,
    "camera": {
        "distance": 18.0,
        "margin": 1.04,
        "background_width": 20.0,
        "background_height": 11.25,
        "frames": {
            "player_ship": (3.15, 1.575),
            "player_ship_thruster": (12.8, 1.6),
            "enemy_drone": (2.05, 2.05),
            "enemy_gunship": (3.35, 1.675),
            "boss_core": (4.35, 2.90),
            "bullet_player": (2.25, 1.125),
            "bullet_enemy": (1.25, 1.25),
        },
    },
    "background": {
        "horizon_z": -0.85,
        "floor_bottom": -5.35,
        "grid_step_x": 1.0,
        "sun_center": (0.0, 1.20),
        "sun_radius": 2.20,
        "sun_band_count": 8,
        "mountain_steps": 96,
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


def scaled(points, xoff=0.0, scale=1.0, zoff=0.0):
    return [(x * scale + xoff, z * scale + zoff) for x, z in points]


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


def closed(poly):
    return list(poly) + [poly[0]]


def circle(cx, cz, radius, count=48, xradius=None, start=0.0, end=math.tau):
    xr = xradius if xradius is not None else radius
    return [(cx + math.cos(start + (end - start) * i / (count - 1)) * xr,
             cz + math.sin(start + (end - start) * i / (count - 1)) * radius)
            for i in range(count)]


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


def configure_render(name):
    scene = bpy.context.scene
    width, height = asset_list.size(name)
    scale = STYLE["render_scale"]
    scene.render.engine = STYLE["render"]["engine"]
    scene.eevee.taa_render_samples = STYLE["render"]["samples"]
    scene.render.resolution_x = width
    scene.render.resolution_y = height
    scene.render.resolution_percentage = int(STYLE["render"]["resolution_percentage"] * scale)
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    scene.render.film_transparent = True
    scene.render.filepath = os.path.join(OUT_DIR, asset_list.filename(name))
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


def render_asset(name, tile=False):
    configure_render(name)
    print("[neon_synthwave] rendering " + name, flush=True)
    bpy.ops.render.render(write_still=True)
    if tile:
        force_tile_edges(scene_path(name))


def scene_path(name):
    return os.path.join(OUT_DIR, asset_list.filename(name))


def ship_materials():
    return {
        "hull": hull_material(),
        "cyan": emission_material("cyan_wire", "cyan"),
        "magenta": emission_material("magenta_wire", "magenta", STYLE["materials"]["accent_strength"]),
        "violet": emission_material("violet_wire", "violet"),
        "orange": emission_material("orange_wire", "orange", STYLE["materials"]["accent_strength"]),
        "white": emission_material("white_core", "white", STYLE["materials"]["accent_strength"]),
    }


SHIP_OUTLINE = [
    (1.35, 0.00), (0.86, 0.24), (0.18, 0.22), (-0.42, 0.56),
    (-0.80, 0.20), (-1.12, 0.13), (-1.00, 0.00), (-1.12, -0.13),
    (-0.80, -0.20), (-0.42, -0.56), (0.18, -0.22), (0.86, -0.24),
]
COCKPIT = [(0.48, 0.04), (0.18, 0.18), (-0.18, 0.15), (-0.32, 0.03), (0.02, -0.02)]


def add_ship(xoff, scale, mats, flame_len=0.0, flame_width=0.0):
    hull = scaled(SHIP_OUTLINE, xoff, scale)
    prism("player_hull", SHIP_OUTLINE, 0.25 * scale, mats["hull"], xoff, scale)
    ywire = -0.16 * scale
    radius = STYLE["materials"]["wire_radius"] * scale
    wire("ship_rim", [closed(hull)], mats["cyan"], radius * STYLE["outline"]["rim_scale"], ywire)
    details = [
        scaled([(1.22, 0.0), (-0.52, 0.0)], xoff, scale),
        scaled([(0.74, 0.20), (-0.30, 0.46), (-0.74, 0.16)], xoff, scale),
        scaled([(0.74, -0.20), (-0.30, -0.46), (-0.74, -0.16)], xoff, scale),
        scaled([(-0.86, 0.11), (-0.86, -0.11)], xoff, scale),
    ]
    wire("ship_details", details, mats["violet"], radius * STYLE["outline"]["detail_scale"], ywire - 0.01)
    plate("cockpit", COCKPIT, mats["magenta"], ywire - 0.018, xoff, scale)
    wire("cockpit_rim", [closed(scaled(COCKPIT, xoff, scale))], mats["white"], radius * 0.58, ywire - 0.03)
    if flame_len > 0.0:
        rear = xoff - 1.08 * scale
        outer = [(rear, 0.18 * scale), (rear - flame_len * scale, 0.0),
                 (rear, -0.18 * scale)]
        inner = [(rear - 0.02 * scale, flame_width * scale),
                 (rear - flame_len * 0.68 * scale, 0.0),
                 (rear - 0.02 * scale, -flame_width * scale)]
        plate("flame_outer", outer, mats["magenta"], ywire + 0.01)
        plate("flame_inner", inner, mats["orange"], ywire - 0.02)
        wire("flame_edge", [closed(outer)], mats["orange"], radius * 0.8, ywire - 0.04)


def build_player_ship():
    reset_scene()
    mats = ship_materials()
    add_ship(0.0, 1.13, mats)
    side_camera(*STYLE["camera"]["frames"]["player_ship"])
    render_asset("player_ship")


def build_player_ship_thruster():
    reset_scene()
    mats = ship_materials()
    lengths = (0.34, 0.57, 0.42, 0.66)
    widths = (0.10, 0.15, 0.08, 0.17)
    for i, xoff in enumerate((-4.8, -1.6, 1.6, 4.8)):
        add_ship(xoff, 1.0, mats, lengths[i], widths[i])
    side_camera(*STYLE["camera"]["frames"]["player_ship_thruster"])
    render_asset("player_ship_thruster")


def build_enemy_drone():
    reset_scene()
    mats = ship_materials()
    body = circle(0.0, 0.0, 0.70, 8)
    prism("drone_body", body, 0.28, mats["hull"])
    eye = circle(0.12, 0.0, 0.20, 24, xradius=0.28)
    plate("drone_eye", eye, mats["magenta"], -0.19)
    r = STYLE["materials"]["wire_radius"]
    wire("drone_outer", [circle(0.0, 0.0, 0.82, 48)], mats["cyan"], r * 1.55, -0.20)
    wire("drone_inner", [closed(body), circle(0.12, 0.0, 0.30, 32, xradius=0.38)], mats["violet"], r, -0.21)
    spokes = [[(math.cos(a) * 0.32, math.sin(a) * 0.32), (math.cos(a) * 0.82, math.sin(a) * 0.82)]
              for a in np.linspace(0.0, math.tau, 8, endpoint=False)]
    wire("drone_spokes", spokes, mats["magenta"], r * 0.72, -0.22)
    side_camera(*STYLE["camera"]["frames"]["enemy_drone"])
    render_asset("enemy_drone")


def build_enemy_gunship():
    reset_scene()
    mats = ship_materials()
    outline = [(1.48, 0.02), (1.05, 0.28), (0.25, 0.34), (-0.38, 0.63),
               (-0.85, 0.30), (-1.40, 0.22), (-1.18, 0.0), (-1.40, -0.22),
               (-0.85, -0.30), (-0.38, -0.63), (0.25, -0.34), (1.05, -0.28)]
    prism("gunship_hull", outline, 0.32, mats["hull"])
    r = STYLE["materials"]["wire_radius"]
    wire("gunship_rim", [closed(outline)], mats["magenta"], r * 1.45, -0.23)
    details = [
        [(1.38, 0.02), (-0.72, 0.0)], [(0.92, 0.25), (-0.30, 0.52), (-0.78, 0.24)],
        [(0.92, -0.25), (-0.30, -0.52), (-0.78, -0.24)], [(-1.20, 0.16), (-1.20, -0.16)],
        [(0.65, 0.09), (1.58, 0.09)], [(0.65, -0.09), (1.58, -0.09)],
    ]
    wire("gunship_details", details, mats["cyan"], r, -0.25)
    plate("gunship_canopy", [(0.55, 0.05), (0.20, 0.22), (-0.25, 0.17), (-0.40, 0.02)], mats["violet"], -0.26)
    side_camera(*STYLE["camera"]["frames"]["enemy_gunship"])
    render_asset("enemy_gunship")


def build_boss_core():
    reset_scene()
    mats = ship_materials()
    core = circle(0.0, 0.0, 1.03, 8)
    prism("boss_hull", core, 0.48, mats["hull"])
    for side in (-1, 1):
        pod = [(side * 1.12, 0.48), (side * 1.78, 0.28), (side * 1.96, 0.0),
               (side * 1.78, -0.28), (side * 1.12, -0.48)]
        prism("boss_pod", pod, 0.30, mats["hull"])
    r = STYLE["materials"]["wire_radius"] * STYLE["materials"]["boss_radius_scale"]
    polys = [closed(core), circle(0.0, 0.0, 1.24, 64), circle(0.0, 0.0, 1.48, 64)]
    for a in np.linspace(0.0, math.tau, 12, endpoint=False):
        polys.append([(math.cos(a) * 1.10, math.sin(a) * 1.10),
                      (math.cos(a) * 1.58, math.sin(a) * 1.58)])
    for side in (-1, 1):
        pod = [(side * 1.12, 0.48), (side * 1.78, 0.28), (side * 1.96, 0.0),
               (side * 1.78, -0.28), (side * 1.12, -0.48)]
        polys.append(closed(pod))
    wire("boss_wire", polys, mats["violet"], r, -0.31)
    wire("boss_cross", [[(-1.88, 0.0), (1.88, 0.0)], [(0.0, -1.20), (0.0, 1.20)]],
         mats["cyan"], r * 0.72, -0.33)
    eye = circle(0.0, 0.0, 0.43, 32, xradius=0.55)
    plate("boss_eye", eye, mats["magenta"], -0.35)
    wire("boss_eye_rim", [circle(0.0, 0.0, 0.53, 40, xradius=0.67)], mats["orange"], r, -0.37)
    side_camera(*STYLE["camera"]["frames"]["boss_core"])
    render_asset("boss_core")


def build_bullet_player():
    reset_scene()
    mats = ship_materials()
    bolt = [(1.02, 0.0), (0.52, 0.20), (-0.72, 0.16), (-1.02, 0.0),
            (-0.72, -0.16), (0.52, -0.20)]
    plate("player_bolt", bolt, mats["cyan"], -0.06)
    core = [(0.72, 0.0), (0.18, 0.08), (-0.62, 0.0), (0.18, -0.08)]
    plate("player_bolt_core", core, mats["white"], -0.08)
    wire("player_bolt_rim", [closed(bolt)], mats["white"], STYLE["materials"]["bullet_rim_radius"], -0.10)
    wire("player_bolt_trail", [[(-0.92, 0.11), (-1.18, 0.04)], [(-0.92, -0.11), (-1.18, -0.04)]],
         mats["magenta"], STYLE["materials"]["bullet_detail_radius"], -0.09)
    side_camera(*STYLE["camera"]["frames"]["bullet_player"])
    render_asset("bullet_player")


def build_bullet_enemy():
    reset_scene()
    mats = ship_materials()
    orb = circle(0.0, 0.0, 0.40, 24, xradius=0.48)
    plate("enemy_orb", orb, mats["magenta"], -0.06)
    wire("enemy_orb_rim", [circle(0.0, 0.0, 0.49, 32, xradius=0.56)], mats["violet"], STYLE["materials"]["orb_rim_radius"], -0.09)
    wire("enemy_orb_core", [[(-0.26, 0.0), (0.26, 0.0)], [(0.0, -0.24), (0.0, 0.24)]],
         mats["orange"], STYLE["materials"]["orb_detail_radius"], -0.10)
    side_camera(*STYLE["camera"]["frames"]["bullet_enemy"])
    render_asset("bullet_enemy")


def background_materials():
    return {
        "sky": hull_material("sky", 1.0),
        "hull": hull_material("bg_hull"),
        "cyan": emission_material("bg_cyan", "cyan", STYLE["materials"]["background_strengths"]["cyan"]),
        "magenta": emission_material("bg_magenta", "magenta", STYLE["materials"]["background_strengths"]["magenta"]),
        "violet": emission_material("bg_violet", "violet", STYLE["materials"]["background_strengths"]["violet"]),
        "orange": emission_material("bg_orange", "orange", STYLE["materials"]["background_strengths"]["orange"]),
        "white": emission_material("bg_white", "white", STYLE["materials"]["background_strengths"]["white"]),
    }


def add_background_camera():
    cam = STYLE["camera"]
    side_camera(cam["background_width"], cam["background_height"], margin=1.0)


def mountain_line(width, horizon, phase, amplitude, steps):
    xs = np.linspace(-width * 0.5, width * 0.5, steps + 1)
    pts = []
    for x in xs:
        u = math.tau * x / width
        z = horizon + amplitude * (0.54 * math.sin(u * 3.0 + phase) +
                                   0.30 * math.sin(u * 7.0 + phase * 1.7) +
                                   0.16 * math.sin(u * 13.0 - phase))
        pts.append((float(x), z))
    return pts


def build_bg_layer_far():
    reset_scene()
    mats = background_materials()
    width = STYLE["camera"]["background_width"]
    height = STYLE["camera"]["background_height"]
    bg = STYLE["background"]
    plate("far_sky", [(-width * 0.56, -height * 0.56), (width * 0.56, -height * 0.56),
                      (width * 0.56, height * 0.56), (-width * 0.56, height * 0.56)], mats["sky"], 1.2)
    radius = STYLE["materials"]["background_wire_radius"]
    horizon = bg["horizon_z"]
    sun_x, sun_z = bg["sun_center"]
    sun_r = bg["sun_radius"]
    lines = [circle(sun_x, sun_z, sun_r, 72)]
    for i in range(bg["sun_band_count"]):
        z = sun_z - sun_r * 0.78 + i * sun_r * 0.20
        half = math.sqrt(max(0.0, sun_r * sun_r - (z - sun_z) ** 2)) * 0.88
        lines.append([(sun_x - half, z), (sun_x + half, z)])
    wire("sun_bands", lines, mats["magenta"], radius * 0.95, -0.02)
    wire("mountains_back", [mountain_line(width, horizon + 0.18, 0.3, 1.25, bg["mountain_steps"])],
         mats["violet"], radius * 0.82, -0.04)
    wire("mountains_front", [mountain_line(width, horizon - 0.12, 2.1, 0.88, bg["mountain_steps"])],
         mats["cyan"], radius, -0.06)
    grid = [[(-width / 2, horizon), (width / 2, horizon)]]
    for row in range(1, 8):
        z = horizon - 0.22 * row * row * 0.34
        if z < bg["floor_bottom"]:
            break
        grid.append([(-width / 2, z), (width / 2, z)])
    x = -width / 2 + bg["grid_step_x"] * 0.5
    while x < width / 2:
        grid.append([(x, horizon), (x, bg["floor_bottom"])])
        x += bg["grid_step_x"]
    wire("floor_grid", grid, mats["cyan"], radius * 0.62, -0.08)
    stars = []
    for i in range(42):
        x = -width * 0.47 + (i * 2.717 % (width * 0.94))
        z = 1.15 + (i * 1.379 % 3.75)
        s = 0.025 + (i % 3) * 0.012
        stars.append([(x - s, z), (x + s, z)])
    wire("stars", stars, mats["white" if "white" in mats else "cyan"], radius * 0.35, -0.10)
    add_background_camera()
    render_asset("bg_layer_far", tile=True)


def tower_fill(x0, x1, base, top):
    return [(x0, base), (x1, base), (x1, top), (x0, top)]


def build_bg_layer_mid():
    reset_scene()
    mats = background_materials()
    width = STYLE["camera"]["background_width"]
    r = STYLE["materials"]["background_wire_radius"] * 1.15
    base, top = -4.25, -1.55
    truss = [[(-width / 2, base), (width / 2, base)], [(-width / 2, top), (width / 2, top)]]
    x = -width / 2
    while x < width / 2:
        truss.append([(x, base), (x + 1.0, top), (x + 2.0, base)])
        x += 2.0
    wire("mid_truss", truss, mats["cyan"], r, -0.02)
    towers = []
    accents = []
    for i, x in enumerate(np.arange(-9.0, 9.1, 3.0)):
        h = 1.2 + 0.55 * math.sin(i * 1.71) + 0.25 * math.sin(i * 4.2)
        ztop = base + h
        w = 0.42 + 0.08 * (i % 2)
        plate("mid_tower", tower_fill(x - w, x + w, base, ztop), mats["hull"], 0.05)
        towers.append(closed(tower_fill(x - w, x + w, base, ztop)))
        accents.append([(x - w, ztop), (x, ztop + 0.34), (x + w, ztop)])
        accents.append([(x, ztop + 0.34), (x, ztop + 0.72)])
    wire("mid_towers", towers, mats["violet"], r * 0.9, -0.04)
    wire("mid_spires", accents, mats["magenta"], r * 0.82, -0.06)
    arcs = []
    for cx in (-5.0, 5.0):
        arcs.append(circle(cx, base, 2.20, 40, xradius=2.2, start=0.0, end=math.pi))
        arcs.append([(cx - 2.2, base), (cx - 2.2, base + 0.8), (cx + 2.2, base + 0.8), (cx + 2.2, base)])
    wire("mid_arcs", arcs, mats["magenta"], r * 0.86, -0.08)
    add_background_camera()
    render_asset("bg_layer_mid", tile=True)


def build_bg_layer_near():
    reset_scene()
    mats = background_materials()
    width = STYLE["camera"]["background_width"]
    r = STYLE["materials"]["near_wire_radius"]
    rails = [[(-width / 2, -4.85), (width / 2, -4.85)],
             [(-width / 2, -4.25), (width / 2, -4.25)]]
    braces = []
    x = -width / 2
    while x < width / 2:
        braces.append([(x, -4.85), (x + 1.0, -4.25), (x + 2.0, -4.85)])
        braces.append([(x + 0.25, -5.35), (x + 0.25, -3.85)])
        x += 2.0
    wire("near_rails", rails, mats["cyan"], r, -0.02)
    wire("near_braces", braces, mats["magenta"], r * 0.82, -0.04)
    frames = []
    for cx in (-7.5, -2.5, 2.5, 7.5):
        hexagon = circle(cx, -3.25, 0.82, 6, xradius=0.95)
        frames.append(closed(hexagon))
        frames.append([(cx - 0.95, -3.25), (cx + 0.95, -3.25)])
        frames.append([(cx, -4.07), (cx, -2.43)])
    wire("near_hexframes", frames, mats["violet"], r * 0.72, -0.06)
    cables = []
    for phase in (0.0, math.pi):
        pts = []
        for i in range(97):
            x = -width / 2 + width * i / 96.0
            z = -2.55 + 0.20 * math.sin(math.tau * 2.0 * x / width + phase)
            pts.append((x, z))
        cables.append(pts)
    wire("near_cables", cables, mats["orange" if "orange" in mats else "magenta"], r * 0.42, -0.08)
    add_background_camera()
    render_asset("bg_layer_near", tile=True)


def polygon_mask(width, height, poly):
    xs = (np.arange(width) + 0.5) / width * 2.9 - 1.45
    zs = (np.arange(height) + 0.5) / height * 1.45 - 0.725
    xg, zg = np.meshgrid(xs, zs)
    inside = np.zeros((height, width), dtype=bool)
    for i in range(len(poly)):
        x1, z1 = poly[i]
        x2, z2 = poly[(i + 1) % len(poly)]
        crosses = ((z1 > zg) != (z2 > zg))
        xint = (x2 - x1) * (zg - z1) / ((z2 - z1) + 1e-9) + x1
        inside ^= crosses & (xg < xint)
    return inside


def build_player_ship_n():
    width, height = asset_list.size("player_ship_n")
    mask = polygon_mask(width, height, SHIP_OUTLINE)
    dx = np.roll(mask.astype(np.float32), -1, axis=1) - np.roll(mask.astype(np.float32), 1, axis=1)
    dz = np.roll(mask.astype(np.float32), -1, axis=0) - np.roll(mask.astype(np.float32), 1, axis=0)
    nx = -dx * 0.85
    nz = -dz * 0.85
    ny = np.ones_like(nx)
    length = np.sqrt(nx * nx + ny * ny + nz * nz)
    arr = np.zeros((height, width, 4), dtype=np.float32)
    arr[..., 0] = np.clip(nx / length * 0.5 + 0.5, 0.0, 1.0)
    arr[..., 1] = np.clip(nz / length * 0.5 + 0.5, 0.0, 1.0)
    arr[..., 2] = np.clip(ny / length * 0.5 + 0.5, 0.0, 1.0)
    arr[..., 3] = mask.astype(np.float32)
    write_image(scene_path("player_ship_n"), arr)
    print("[neon_synthwave] wrote player_ship_n", flush=True)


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
    src = np.zeros((y1 - y0, x1 - x0, 4), dtype=np.float32)
    src[:, :] = rgba
    composite(dst, src, x0, y0)


def build_contact_sheet():
    min_width, min_height = asset_list.size("contact_sheet")
    width = int(min_width * STYLE["contact_sheet_scale"])
    height = int(min_height * STYLE["contact_sheet_scale"])
    canvas = np.zeros((height, width, 4), dtype=np.float32)
    top = np.array(color("hull")[:3], dtype=np.float32)
    bottom = np.array((0.015, 0.001, 0.045), dtype=np.float32)
    t = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    canvas[..., :3] = bottom * (1.0 - t) + top * t
    canvas[..., 3] = 1.0
    cyan = np.array(color("cyan"), dtype=np.float32)
    magenta = np.array(color("magenta"), dtype=np.float32)
    for y in range(55, 330, 45):
        canvas[y:y + 2, :, :3] = cyan[:3] * 0.16
    for x in range(0, width, 100):
        canvas[:330, x:x + 1, :3] += cyan[:3] * 0.05
    draw_rect(canvas, 28, 278, 1032, 844, (0.0, 0.0, 0.0, 0.20))
    for name in asset_list.BACKGROUND_ORDER:
        img = resize_nearest(image_array(scene_path(name)), 1004, 565)
        composite(canvas, img, 28, 278)
    for x0, y0, x1, y1, col in ((28, 278, 1032, 280, cyan), (28, 842, 1032, 844, cyan),
                                (28, 278, 30, 844, magenta), (1030, 278, 1032, 844, magenta)):
        canvas[y0:y1, x0:x1, :3] = col[:3]
    placements = [
        ("player_ship", 2.0, 1085, 690),
        ("player_ship_thruster", 0.84, 1058, 615),
        ("enemy_gunship", 1.45, 1080, 505),
        ("boss_core", 0.76, 1190, 290),
        ("enemy_drone", 1.55, 1085, 355),
        ("bullet_player", 3.4, 1085, 235),
        ("bullet_enemy", 4.0, 1225, 235),
        ("player_ship_n", 1.45, 1330, 205),
    ]
    for name, scale, xpos, ypos in placements:
        img = image_array(scene_path(name))
        img = resize_nearest(img, max(1, int(img.shape[1] * scale)), max(1, int(img.shape[0] * scale)))
        composite(canvas, img, xpos, ypos)
    canvas[892:894, :, :3] = magenta[:3] * 0.55
    write_image(scene_path("contact_sheet"), canvas)
    print("[neon_synthwave] wrote contact_sheet", flush=True)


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
    os.makedirs(OUT_DIR, exist_ok=True)
    expected = [name for name in asset_list.ASSETS if name != "contact_sheet"]
    missing = [name for name in expected if name not in BUILDERS]
    if missing:
        raise RuntimeError("missing builders: " + ", ".join(missing))
    for name in expected + ["player_ship_n"]:
        BUILDERS[name]()
    build_contact_sheet()
    print("[neon_synthwave] complete", flush=True)


if __name__ == "__main__":
    main()
