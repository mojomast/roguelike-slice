"""Procedural front-view enemy sprites for the rear-camera Neon Reef section.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/rearview/enemies/build.py

Set REARVIEW_OUT to redirect the PNGs.  The models are deterministic and use no
random numbers, external assets or network access.
"""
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

# Art-direction constants are deliberately concentrated here.  One Blender unit
# is one rear-view world unit; X is the tunnel depth axis, Y is lateral and Z is
# vertical.  The camera sits down-tunnel on negative X, so the visible faces are
# the enemies' front faces as they approach the player.
CONFIG = {
    "enemy_size": (512, 512),
    "shot_size": (128, 128),
    "contact_size": (1280, 720),
    "camera_distance": 7.0,
    "camera_height": 0.34,
    "camera_target_z": 0.02,
    "ortho_scale": 3.15,
    "render_samples": 8,
    "glare_threshold": 0.42,
    "glare_size": 6,
    "glare_mix": -0.20,
    "hull_depth": 0.24,
    "front_x": -0.22,
    "wire_radius": 0.027,
    "detail_wire_radius": 0.016,
    "contact_placements": {
        "drone_a": (0.46, 92, 58),
        "drone_b": (0.46, 384, 58),
        "interceptor": (0.46, 676, 58),
        "turret_pod": (0.46, 968, 58),
        "shot_reflectable": (1.35, 430, 484),
        "shot_unreflectable": (1.35, 682, 484),
    },
}

PALETTE = dict(neon_style.STYLE["palette"])
PALETTE.update({
    "panel": (0.018, 0.012, 0.065, 1.0),
    "panel_light": (0.035, 0.025, 0.12, 1.0),
    "dark_glass": (0.008, 0.018, 0.055, 1.0),
})

ENEMY_FILES = ("drone_a", "drone_b", "interceptor", "turret_pod")


def colour(name):
    return PALETTE[name]


def reset_scene():
    scene = bpy.context.scene
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for datablocks in (bpy.data.meshes, bpy.data.curves, bpy.data.cameras, bpy.data.lights, bpy.data.materials):
        for block in list(datablocks):
            datablocks.remove(block)
    scene.camera = None
    scene.world.color = colour("void")[:3]
    return scene


def emission_material(name, colour_name, strength):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    emit = nodes.new("ShaderNodeEmission")
    emit.inputs["Color"].default_value = colour(colour_name)
    emit.inputs["Strength"].default_value = strength
    mat.node_tree.links.new(emit.outputs["Emission"], out.inputs["Surface"])
    return mat


def panel_material(name, base_name, emission_name, emission_strength, alpha=1.0, metallic=0.28):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = colour(base_name)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = neon_style.STYLE["materials"]["hull_roughness"]
    bsdf.inputs["Emission Color"].default_value = colour(emission_name)
    bsdf.inputs["Emission Strength"].default_value = emission_strength
    bsdf.inputs["Alpha"].default_value = alpha
    if alpha < 1.0:
        mat.surface_render_method = "BLENDED"
    return mat


def make_materials():
    return {
        "hull": panel_material("enemy_front_hull", "hull", "hull_glow", 0.32, 0.96, 0.35),
        "panel": panel_material("enemy_front_panel", "panel", "violet", 0.22, 0.94, 0.30),
        "panel_light": panel_material("enemy_front_panel_light", "panel_light", "cyan", 0.25, 0.96, 0.24),
        "glass": panel_material("enemy_front_glass", "dark_glass", "cyan", 0.65, 0.88, 0.08),
        "cyan": emission_material("cyan_rim", "cyan", 7.5),
        "magenta": emission_material("magenta_trim", "magenta", 8.0),
        "violet": emission_material("violet_detail", "violet", 5.2),
        "orange": emission_material("orange_warning", "orange", 6.2),
        "white": emission_material("white_hot_core", "white", 6.0),
    }


def mesh_object(name, verts, faces, material):
    mesh = bpy.data.meshes.new(name + "_mesh")
    mesh.from_pydata(verts, [], faces)
    mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def prism_yz(name, points, xcentre, depth, material):
    """Extrude a y/z silhouette along the tunnel-depth X axis."""
    n = len(points)
    verts = [(xcentre - depth * 0.5, y, z) for y, z in points]
    verts += [(xcentre + depth * 0.5, y, z) for y, z in points]
    faces = [tuple(range(n - 1, -1, -1)), tuple(range(n, 2 * n))]
    faces += [(i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)]
    return mesh_object(name, verts, faces, material)


def wire(name, polylines, material, radius, cyclic=False):
    curve = bpy.data.curves.new(name + "_curve", "CURVE")
    curve.dimensions = "3D"
    curve.resolution_u = 1
    curve.bevel_depth = radius
    curve.bevel_resolution = 1
    for poly in polylines:
        if len(poly) < 2:
            continue
        spline = curve.splines.new("POLY")
        spline.points.add(len(poly) - 1)
        for point, co in zip(spline.points, poly):
            point.co = (co[0], co[1], co[2], 1.0)
        spline.use_cyclic_u = cyclic
    curve.materials.append(material)
    obj = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(obj)
    return obj


def yz_poly(points, x):
    return [(x, y, z) for y, z in points]


def closed3(points):
    return list(points) + [points[0]]


def regular_yz(radius, sides, phase=0.0, cy=0.0, cz=0.0, yscale=1.0):
    return [(cy + math.cos(phase + math.tau * i / sides) * radius * yscale,
             cz + math.sin(phase + math.tau * i / sides) * radius)
            for i in range(sides)]


def circle3(radius, count=48, x=0.0, cy=0.0, cz=0.0, yscale=1.0, phase=0.0):
    return [(x, cy + math.cos(phase + math.tau * i / count) * radius * yscale,
             cz + math.sin(phase + math.tau * i / count) * radius)
            for i in range(count)]


def star_yz(inner, outer, points, phase=0.0):
    result = []
    for i in range(points * 2):
        radius = outer if i % 2 == 0 else inner
        angle = phase + math.tau * i / (points * 2)
        result.append((math.cos(angle) * radius, math.sin(angle) * radius))
    return result


def add_uv_sphere(name, location, scale, material, segments=20, rings=10):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=rings, location=location)
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(material)
    return obj


def add_cylinder_x(name, radius, depth, location, material, vertices=20):
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=vertices,
        radius=radius,
        depth=depth,
        location=location,
        rotation=(0.0, math.pi * 0.5, 0.0),
    )
    obj = bpy.context.object
    obj.name = name
    obj.data.materials.append(material)
    return obj


def add_torus_x(name, major_radius, minor_radius, location, material):
    bpy.ops.mesh.primitive_torus_add(
        major_radius=major_radius,
        minor_radius=minor_radius,
        major_segments=28,
        minor_segments=6,
        location=location,
        rotation=(0.0, math.pi * 0.5, 0.0),
    )
    obj = bpy.context.object
    obj.name = name
    obj.data.materials.append(material)
    return obj


def build_drone_a(mats):
    # A ringed rotor drone: the level 1 enemy_drone's round silhouette and
    # central eye translated into a head-on swarm attacker.
    xfront = CONFIG["front_x"]
    body = regular_yz(0.58, 8, math.pi / 8.0)
    prism_yz("drone_a_octagonal_core", body, 0.0, 0.30, mats["hull"])
    prism_yz("drone_a_face_plate", regular_yz(0.42, 8, math.pi / 8.0), xfront - 0.02, 0.08, mats["panel"])
    wire("drone_a_outer_cyan_ring", [circle3(0.92, 64, xfront - 0.10)], mats["cyan"], CONFIG["wire_radius"] * 1.45, True)
    wire("drone_a_inner_violet_ring", [circle3(0.49, 48, xfront - 0.13)], mats["violet"], CONFIG["detail_wire_radius"] * 1.15, True)
    spokes = []
    for i in range(8):
        angle = math.tau * i / 8.0
        spokes.append(((xfront - 0.15, math.cos(angle) * 0.30, math.sin(angle) * 0.30),
                       (xfront - 0.15, math.cos(angle) * 0.87, math.sin(angle) * 0.87)))
    wire("drone_a_magenta_rotor_spokes", spokes, mats["magenta"], CONFIG["detail_wire_radius"])
    for i in range(4):
        angle = math.pi / 4.0 + math.tau * i / 4.0
        fin = regular_yz(0.13, 3, angle, math.cos(angle) * 0.94, math.sin(angle) * 0.94)
        prism_yz("drone_a_fin", fin, 0.08, 0.18, mats["panel_light"])
    add_uv_sphere("drone_a_magenta_eye", (xfront - 0.23, 0.0, 0.0), (0.11, 0.25, 0.25), mats["magenta"], 24, 12)
    add_uv_sphere("drone_a_white_pupil", (xfront - 0.32, 0.0, 0.0), (0.045, 0.095, 0.095), mats["white"], 16, 8)


def build_drone_b(mats):
    # A three-bladed scarab drone: same swarm scale as drone A, but a triangular
    # rotor plan and violet nucleus make the two small variants distinct at range.
    xfront = CONFIG["front_x"]
    body = regular_yz(0.55, 3, math.pi * 0.5, yscale=0.92)
    prism_yz("drone_b_tri_core", body, 0.0, 0.28, mats["hull"])
    prism_yz("drone_b_face_plate", regular_yz(0.34, 3, math.pi * 0.5, yscale=0.92), xfront - 0.02, 0.08, mats["panel"])
    triangle = yz_poly(regular_yz(0.92, 3, math.pi * 0.5, yscale=0.98), xfront - 0.12)
    wire("drone_b_cyan_triangle_rim", [closed3(triangle)], mats["cyan"], CONFIG["wire_radius"] * 1.25)
    blades = []
    for i in range(3):
        base = math.pi * 0.5 + math.tau * i / 3.0
        p0 = (xfront - 0.15, math.cos(base) * 0.22, math.sin(base) * 0.22)
        p1 = (xfront - 0.15, math.cos(base + 0.27) * 0.56, math.sin(base + 0.27) * 0.56)
        p2 = (xfront - 0.15, math.cos(base + 0.52) * 0.82, math.sin(base + 0.52) * 0.82)
        blades.append((p0, p1, p2))
    wire("drone_b_swept_rotor_blades", blades, mats["magenta"], CONFIG["wire_radius"] * 0.92)
    for i in range(3):
        angle = math.pi * 0.5 + math.tau * i / 3.0
        y = math.cos(angle) * 0.77
        z = math.sin(angle) * 0.77
        add_uv_sphere("drone_b_tip_light", (xfront - 0.18, y, z), (0.055, 0.075, 0.075), mats["orange"], 12, 6)
    add_uv_sphere("drone_b_violet_eye", (xfront - 0.24, 0.0, 0.0), (0.10, 0.22, 0.22), mats["violet"], 22, 10)
    add_uv_sphere("drone_b_white_pupil", (xfront - 0.32, 0.0, 0.0), (0.04, 0.075, 0.075), mats["white"], 14, 7)


def build_interceptor(mats):
    # A faceted front-view dart: narrow nose-on hull, wide rearward canards and
    # vertical fins echo the level 1 dart/gunship family without copying either.
    xfront = CONFIG["front_x"]
    hull = [(0.0, 0.82), (0.34, 0.42), (0.47, 0.05), (0.34, -0.42), (0.0, -0.82),
            (-0.34, -0.42), (-0.47, 0.05), (-0.34, 0.42)]
    prism_yz("interceptor_faceted_front", hull, 0.0, 0.38, mats["hull"])
    left_wing = [(-0.28, 0.28), (-1.08, 0.66), (-1.27, 0.49), (-0.62, 0.08), (-1.02, -0.10), (-0.30, -0.12)]
    right_wing = [(-y, z) for y, z in left_wing]
    prism_yz("interceptor_left_wing", left_wing, 0.08, 0.20, mats["panel"])
    prism_yz("interceptor_right_wing", right_wing, 0.08, 0.20, mats["panel"])
    top_fin = [(-0.20, 0.47), (0.0, 1.02), (0.20, 0.47), (0.11, 0.30), (-0.11, 0.30)]
    bottom_fin = [(y, -z) for y, z in top_fin]
    prism_yz("interceptor_top_fin", top_fin, 0.10, 0.18, mats["panel_light"])
    prism_yz("interceptor_bottom_fin", bottom_fin, 0.10, 0.18, mats["panel"])
    rim_lines = [closed3(yz_poly(hull, xfront - 0.18)), closed3(yz_poly(left_wing, xfront - 0.11)),
                 closed3(yz_poly(right_wing, xfront - 0.11)), closed3(yz_poly(top_fin, xfront - 0.10)),
                 closed3(yz_poly(bottom_fin, xfront - 0.10))]
    wire("interceptor_cyan_silhouette", rim_lines, mats["cyan"], CONFIG["wire_radius"])
    details = [
        ((xfront - 0.22, 0.0, 0.68), (xfront - 0.22, 0.0, -0.68)),
        ((xfront - 0.22, -0.28, 0.32), (xfront - 0.22, 0.0, 0.05), (xfront - 0.22, 0.28, 0.32)),
        ((xfront - 0.22, -0.28, -0.32), (xfront - 0.22, 0.0, -0.05), (xfront - 0.22, 0.28, -0.32)),
        ((xfront - 0.19, -0.92, 0.48), (xfront - 0.19, -0.43, 0.12)),
        ((xfront - 0.19, 0.92, 0.48), (xfront - 0.19, 0.43, 0.12)),
    ]
    wire("interceptor_magenta_panel_lines", details, mats["magenta"], CONFIG["detail_wire_radius"])
    canopy = [(0.0, 0.48), (0.16, 0.22), (0.11, -0.12), (0.0, -0.26), (-0.11, -0.12), (-0.16, 0.22)]
    prism_yz("interceptor_cyan_canopy_slit", canopy, xfront - 0.20, 0.055, mats["glass"])
    add_uv_sphere("interceptor_nose_light", (xfront - 0.30, 0.0, 0.0), (0.055, 0.09, 0.09), mats["orange"], 14, 7)
    for side in (-1.0, 1.0):
        add_uv_sphere("interceptor_wingtip_light", (xfront - 0.18, side * 1.20, 0.50),
                      (0.045, 0.065, 0.065), mats["violet"], 12, 6)


def build_turret_pod(mats):
    # A slow armoured weapons pod: heavy octagonal shell, layered shield rings,
    # warning tabs and a central cannon bore facing directly down the tunnel.
    xfront = CONFIG["front_x"]
    shell = regular_yz(1.00, 8, math.pi / 8.0)
    prism_yz("turret_pod_octagonal_shell", shell, 0.02, 0.48, mats["hull"])
    face = regular_yz(0.78, 8, math.pi / 8.0)
    prism_yz("turret_pod_armoured_face", face, xfront - 0.03, 0.15, mats["panel"])
    wire("turret_pod_outer_cyan_ring", [circle3(1.02, 8, xfront - 0.19, phase=math.pi / 8.0)],
         mats["cyan"], CONFIG["wire_radius"] * 1.55, True)
    wire("turret_pod_inner_magenta_ring", [circle3(0.67, 8, xfront - 0.22, phase=math.pi / 8.0)],
         mats["magenta"], CONFIG["wire_radius"] * 1.15, True)
    braces = []
    for i in range(8):
        angle = math.pi / 8.0 + math.tau * i / 8.0
        braces.append(((xfront - 0.23, math.cos(angle) * 0.48, math.sin(angle) * 0.48),
                       (xfront - 0.23, math.cos(angle) * 0.93, math.sin(angle) * 0.93)))
    wire("turret_pod_violet_armour_braces", braces, mats["violet"], CONFIG["detail_wire_radius"] * 1.25)
    for i in range(4):
        angle = math.pi / 4.0 + math.tau * i / 4.0
        y = math.cos(angle) * 0.88
        z = math.sin(angle) * 0.88
        tab = regular_yz(0.11, 3, angle, y, z)
        prism_yz("turret_pod_orange_warning_tab", tab, xfront - 0.12, 0.08, mats["orange"])
    add_cylinder_x("turret_pod_cannon_barrel", 0.31, 0.56, (xfront - 0.18, 0.0, 0.0), mats["panel_light"], 24)
    add_torus_x("turret_pod_cannon_cyan_collar", 0.31, 0.045, (xfront - 0.48, 0.0, 0.0), mats["cyan"])
    add_torus_x("turret_pod_cannon_orange_collar", 0.21, 0.034, (xfront - 0.51, 0.0, 0.0), mats["orange"])
    add_cylinder_x("turret_pod_dark_bore", 0.15, 0.035, (xfront - 0.54, 0.0, 0.0), mats["hull"], 20)
    add_uv_sphere("turret_pod_bore_hot_pin", (xfront - 0.57, 0.0, 0.0), (0.025, 0.052, 0.052), mats["white"], 12, 6)


ENEMY_BUILDERS = {
    "drone_a": build_drone_a,
    "drone_b": build_drone_b,
    "interceptor": build_interceptor,
    "turret_pod": build_turret_pod,
}


def add_lights():
    for index, (y, z) in enumerate(((-2.8, 2.8), (2.8, 2.3))):
        data = bpy.data.lights.new("front_softbox_" + str(index), "AREA")
        data.energy = 300.0
        data.shape = "DISK"
        data.size = 3.4
        obj = bpy.data.objects.new("front_softbox_" + str(index), data)
        bpy.context.collection.objects.link(obj)
        obj.location = (-3.8, y, z)
        direction = Vector((0.0, 0.0, 0.0)) - obj.location
        obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    data = bpy.data.lights.new("low_tunnel_fill", "AREA")
    data.energy = 120.0
    data.size = 3.0
    obj = bpy.data.objects.new("low_tunnel_fill", data)
    bpy.context.collection.objects.link(obj)
    obj.location = (-3.2, 0.0, -2.5)
    obj.rotation_euler = (Vector((0.0, 0.0, 0.0)) - obj.location).to_track_quat("-Z", "Y").to_euler()


def add_camera():
    scene = bpy.context.scene
    data = bpy.data.cameras.new("rearview_enemy_camera")
    data.type = "ORTHO"
    data.ortho_scale = CONFIG["ortho_scale"]
    data.clip_start = 0.01
    data.clip_end = 100.0
    cam = bpy.data.objects.new("rearview_enemy_camera", data)
    bpy.context.collection.objects.link(cam)
    cam.location = (-CONFIG["camera_distance"], 0.0, CONFIG["camera_height"])
    target = Vector((0.0, 0.0, CONFIG["camera_target_z"]))
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam
    return cam


def configure_render(path, size):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE_NEXT"
    if hasattr(scene, "eevee") and hasattr(scene.eevee, "taa_render_samples"):
        scene.eevee.taa_render_samples = CONFIG["render_samples"]
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    scene.render.resolution_x = size[0]
    scene.render.resolution_y = size[1]
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = True
    scene.render.filepath = path
    try:
        scene.view_settings.view_transform = neon_style.STYLE["shading"]["view_transform"]
        scene.view_settings.look = neon_style.STYLE["shading"]["look"]
        scene.view_settings.exposure = neon_style.STYLE["shading"]["exposure"]
    except (TypeError, ValueError):
        pass
    scene.use_nodes = True
    nodes = scene.node_tree.nodes
    nodes.clear()
    layers = nodes.new("CompositorNodeRLayers")
    glare = nodes.new("CompositorNodeGlare")
    glare.glare_type = "FOG_GLOW"
    glare.quality = "LOW"
    glare.threshold = CONFIG["glare_threshold"]
    glare.size = CONFIG["glare_size"]
    glare.mix = CONFIG["glare_mix"]
    comp = nodes.new("CompositorNodeComposite")
    scene.node_tree.links.new(layers.outputs["Image"], glare.inputs["Image"])
    scene.node_tree.links.new(glare.outputs["Image"], comp.inputs["Image"])


def render_enemy(name):
    reset_scene()
    mats = make_materials()
    ENEMY_BUILDERS[name](mats)
    add_lights()
    add_camera()
    path = os.path.join(OUT_DIR, name + ".png")
    configure_render(path, CONFIG["enemy_size"])
    print("[rearview_enemies] rendering " + name, flush=True)
    bpy.ops.render.render(write_still=True)


def write_image(path, arr):
    arr = np.clip(arr, 0.0, 1.0).astype(np.float32)
    img = bpy.data.images.new(os.path.basename(path), width=arr.shape[1], height=arr.shape[0], alpha=True)
    img.pixels.foreach_set(arr.reshape(-1))
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


def smoothstep(edge0, edge1, values):
    t = np.clip((values - edge0) / (edge1 - edge0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def sprite_grid(size):
    width, height = size
    yy, xx = np.mgrid[0:height, 0:width].astype(np.float32)
    cx = (width - 1) * 0.5
    cy = (height - 1) * 0.5
    nx = (xx - cx) / (width * 0.5)
    ny = (yy - cy) / (height * 0.5)
    radius = np.sqrt(nx * nx + ny * ny)
    angle = np.arctan2(ny, nx)
    return nx, ny, radius, angle


def build_shot_reflectable():
    # REFLECTABLE reads first as a soft round target: solid round core plus a
    # complete bright circular return ring.  Colour is only a secondary cue.
    width, height = CONFIG["shot_size"]
    _, _, radius, _ = sprite_grid(CONFIG["shot_size"])
    core = 1.0 - smoothstep(0.18, 0.23, radius)
    ring = smoothstep(0.36, 0.41, radius) * (1.0 - smoothstep(0.53, 0.58, radius))
    halo = (1.0 - smoothstep(0.50, 0.72, radius)) * 0.20
    arr = np.zeros((height, width, 4), dtype=np.float32)
    cyan = np.array(colour("cyan")[:3], dtype=np.float32)
    magenta = np.array(colour("magenta")[:3], dtype=np.float32)
    white = np.array(colour("white")[:3], dtype=np.float32)
    arr[..., :3] = (core[..., None] * white + ring[..., None] * cyan + halo[..., None] * magenta)
    arr[..., 3] = np.clip(core + ring + halo * 0.55, 0.0, 1.0)
    arr[radius > 0.74, 3] = 0.0
    write_image(os.path.join(OUT_DIR, "shot_reflectable.png"), arr)
    print("[rearview_enemies] wrote shot_reflectable", flush=True)


def build_shot_unreflectable():
    # UNREFLECTABLE reads first as a jagged hazard: a sharp eight-point angular
    # silhouette with a hot warning outline, not a round ball of another colour.
    width, height = CONFIG["shot_size"]
    _, _, radius, angle = sprite_grid(CONFIG["shot_size"])
    spikes = 8.0
    unit = (angle / math.tau * spikes) % 1.0
    triangular = 1.0 - np.abs(2.0 * unit - 1.0)
    boundary = 0.34 + 0.28 * triangular
    fill = 1.0 - smoothstep(-0.012, 0.012, radius - boundary)
    outline = 1.0 - smoothstep(0.035, 0.065, np.abs(radius - boundary))
    inner = 1.0 - smoothstep(0.15, 0.22, radius)
    arr = np.zeros((height, width, 4), dtype=np.float32)
    orange = np.array(colour("orange")[:3], dtype=np.float32)
    magenta = np.array(colour("magenta")[:3], dtype=np.float32)
    hull = np.array(colour("hull_glow")[:3], dtype=np.float32)
    white = np.array(colour("white")[:3], dtype=np.float32)
    arr[..., :3] = (fill[..., None] * (hull * 0.55 + magenta * 0.18) +
                    outline[..., None] * orange + inner[..., None] * white * 0.55)
    arr[..., 3] = np.clip(fill * 0.72 + outline * 0.72 + inner * 0.30, 0.0, 1.0)
    arr[radius > 0.72, 3] = 0.0
    write_image(os.path.join(OUT_DIR, "shot_unreflectable.png"), arr)
    print("[rearview_enemies] wrote shot_unreflectable", flush=True)


def image_array(path):
    img = bpy.data.images.load(path, check_existing=False)
    arr = np.empty(len(img.pixels), dtype=np.float32)
    img.pixels.foreach_get(arr)
    arr = arr.reshape((img.size[1], img.size[0], 4)).copy()
    bpy.data.images.remove(img)
    return arr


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


def build_tunnel_background(width, height):
    canvas = np.zeros((height, width, 4), dtype=np.float32)
    yy, xx = np.mgrid[0:height, 0:width].astype(np.float32)
    nx = (xx - width * 0.5) / (width * 0.5)
    ny = (yy - height * 0.50) / (height * 0.5)
    radius = np.sqrt(nx * nx + ny * ny)
    angle = np.arctan2(ny, nx)
    void = np.array(colour("void")[:3], dtype=np.float32)
    panel = np.array(colour("panel_light")[:3], dtype=np.float32)
    cyan = np.array(colour("cyan")[:3], dtype=np.float32)
    magenta = np.array(colour("magenta")[:3], dtype=np.float32)
    violet = np.array(colour("violet")[:3], dtype=np.float32)
    depth_shade = np.clip(1.15 - radius * 0.75, 0.0, 1.0)[..., None]
    canvas[..., :3] = void + panel * depth_shade * 0.24
    for index in range(7):
        ring_r = 0.20 + index * 0.16
        ring = np.exp(-((radius - ring_r) / 0.010) ** 2)
        ring_colour = cyan if index % 2 == 0 else magenta
        canvas[..., :3] += ring[..., None] * ring_colour * (0.10 + index * 0.012)
    spokes = (np.abs(np.sin(angle * 8.0)) < 0.018).astype(np.float32)
    spokes *= np.clip((radius - 0.18) / 0.12, 0.0, 1.0) * np.clip(1.0 - radius, 0.0, 1.0)
    canvas[..., :3] += spokes[..., None] * violet * 0.055
    canvas[..., 3] = 1.0
    return canvas


def draw_line(dst, y, rgba, thickness=2):
    y0 = max(0, int(y))
    y1 = min(dst.shape[0], y0 + thickness)
    dst[y0:y1, :, :3] = np.array(rgba[:3], dtype=np.float32)
    dst[y0:y1, :, 3] = 1.0


def build_contact_sheet():
    width, height = CONFIG["contact_size"]
    canvas = build_tunnel_background(width, height)
    # Subtle review cells keep each sprite readable without adding language-
    # dependent labels to the art sheet.
    for x in (320, 640, 960):
        canvas[30:430, x:x + 1, :3] += np.array(colour("cyan")[:3], dtype=np.float32) * 0.10
    for x in (560, 800):
        canvas[455:670, x:x + 1, :3] += np.array(colour("magenta")[:3], dtype=np.float32) * 0.11
    for key, (scale, xpos, ypos) in CONFIG["contact_placements"].items():
        img = image_array(os.path.join(OUT_DIR, key + ".png"))
        img = resize_nearest(img, max(1, int(img.shape[1] * scale)), max(1, int(img.shape[0] * scale)))
        composite(canvas, img, xpos, ypos)
    draw_line(canvas, 18, colour("cyan"), 3)
    draw_line(canvas, height - 22, colour("magenta"), 3)
    write_image(os.path.join(OUT_DIR, "contact_sheet.png"), canvas)
    print("[rearview_enemies] wrote contact_sheet", flush=True)


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    for name in ENEMY_FILES:
        render_enemy(name)
    build_shot_reflectable()
    build_shot_unreflectable()
    build_contact_sheet()
    print("[rearview_enemies] complete", flush=True)


if __name__ == "__main__":
    main()
