"""Procedural level 1 extra neon synthwave assets (enemy_sniper, boss_gatekeeper).

Run from the repository root:
    blender -b -P assets/level1/extras/build.py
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

AREA = "extras"
OUT_DIR = os.environ.get("LEVEL1_OUT") or SCRIPT_DIR

# Asset specifications for this extras folder (does not modify shared level1_assets).
ASSETS = {
    "enemy_sniper": {"kind": "sprite", "size": (96, 48)},
    "boss_gatekeeper": {"kind": "sprite", "size": (384, 256)},
}

STYLE = copy.deepcopy(neon_style.STYLE)
# Area-only framing, line weights, and contact-sheet placement controls.
STYLE["camera"]["frames"].update({
    "enemy_sniper": (3.20, 1.60),
    "boss_gatekeeper": (4.80, 3.20),
})
STYLE["extras"] = {
    "sniper_rim_scale": 1.48,
    "sniper_detail_scale": 0.96,
    "sniper_barrel_scale": 1.15,
    "boss_rim_scale": 1.50,
    "boss_detail_scale": 0.92,
    "boss_slit_scale": 1.10,
    "boss_hot_strength": 13.0,
    "sheet_margin": 48,
    "sheet_placements": {
        "enemy_sniper": (4.5, 110, 342),
        "boss_gatekeeper": (2.25, 650, 162),
    },
}


def color(name):
    return STYLE["palette"][name]


def asset_path(name):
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


def shared_materials(tag=""):
    return {
        "hull": hull_material("hull" + tag),
        "hull_dark": hull_material("hull_dark" + tag, alpha=0.84),
        "cyan": emission_material("cyan_wire" + tag, "cyan", STYLE["materials"]["accent_strength"]),
        "cyan_soft": emission_material("cyan_soft" + tag, "cyan", STYLE["materials"]["wire_strength"]),
        "magenta": emission_material("magenta_wire" + tag, "magenta", STYLE["materials"]["accent_strength"]),
        "violet": emission_material("violet_wire" + tag, "violet", STYLE["materials"]["wire_strength"]),
        "orange": emission_material("orange_wire" + tag, "orange", STYLE["materials"]["accent_strength"]),
        "white": emission_material("white_core" + tag, "white", STYLE["extras"]["boss_hot_strength"]),
    }


def closed(poly):
    return list(poly) + [poly[0]]


def circle(cx, cz, radius, count=36, xradius=None, start=0.0, end=math.tau):
    xr = xradius if xradius is not None else radius
    return [
        (
            cx + math.cos(start + (end - start) * i / (count - 1)) * xr,
            cz + math.sin(start + (end - start) * i / (count - 1)) * radius,
        )
        for i in range(count)
    ]


def rect(cx, cz, length, width):
    hx, hz = length * 0.5, width * 0.5
    return [(cx + hx, cz + hz), (cx + hx, cz - hz), (cx - hx, cz - hz), (cx - hx, cz + hz)]


def prism(name, outline, depth, material):
    n = len(outline)
    verts = [(x, -depth * 0.5, z) for x, z in outline]
    verts += [(x, depth * 0.5, z) for x, z in outline]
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


def wire(name, polylines, material, radius=None, y=-0.22):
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


def side_camera(width, zcenter=0.0, xcenter=0.0, margin=None):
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


def _set_glare_param(glare, attr_name, input_name, value):
    if input_name in glare.inputs:
        glare.inputs[input_name].default_value = value
    elif hasattr(glare, attr_name):
        setattr(glare, attr_name, value)


def configure_render(name):
    scene = bpy.context.scene
    width, height = ASSETS[name]["size"]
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
        _set_glare_param(glare, "threshold", "Threshold", STYLE["render"]["glare_threshold"])
        _set_glare_param(glare, "size", "Size", STYLE["render"]["glare_size"])
        _set_glare_param(glare, "mix", "Mix", STYLE["render"]["glare_mix"])
        comp = nodes.new("CompositorNodeComposite")
        scene.node_tree.links.new(layers.outputs["Image"], glare.inputs["Image"])
        scene.node_tree.links.new(glare.outputs["Image"], comp.inputs["Image"])


def render_asset(name):
    configure_render(name)
    print("[level1-extras] rendering " + name, flush=True)
    bpy.ops.render.render(write_still=True)


def build_enemy_sniper():
    """96x48 side-view sniper craft facing +X: dark indigo chassis, long glowing barrel, magenta/cyan trim."""
    reset_scene()
    mats = shared_materials("_sniper")
    r = STYLE["materials"]["wire_radius"]
    rim_r = r * STYLE["extras"]["sniper_rim_scale"]
    det_r = r * STYLE["extras"]["sniper_detail_scale"]
    bar_r = r * STYLE["extras"]["sniper_barrel_scale"]

    # Main sniper chassis (left-to-center, balanced with rear fins and long right barrel)
    chassis = [
        (0.24, 0.14),
        (-0.18, 0.28),
        (-0.62, 0.56),
        (-0.98, 0.52),
        (-0.84, 0.24),
        (-1.26, 0.20),
        (-1.14, 0.0),
        (-1.26, -0.20),
        (-0.84, -0.24),
        (-0.98, -0.52),
        (-0.62, -0.56),
        (-0.18, -0.28),
        (0.24, -0.14),
    ]
    prism("sniper_chassis", chassis, 0.36, mats["hull_dark"])
    wire("sniper_chassis_rim", [closed(chassis)], mats["magenta"], rim_r, -0.24)

    # Forward barrel shroud and twin accelerator rails extending to +X
    shroud = [
        (0.08, 0.14),
        (1.16, 0.11),
        (1.30, 0.06),
        (1.30, -0.06),
        (1.16, -0.11),
        (0.08, -0.14),
    ]
    prism("sniper_barrel_hull", shroud, 0.24, mats["hull"])
    wire("sniper_barrel_rails", [
        [(0.06, 0.13), (1.28, 0.085)],
        [(0.06, -0.13), (1.28, -0.085)],
    ], mats["cyan"], bar_r, -0.26)

    # Glowing central energy bore running down the long barrel
    plate("sniper_bore_glow", rect(0.70, 0.0, 1.32, 0.065), mats["cyan"], -0.27)
    wire("sniper_bore_core", [[(-0.08, 0.0), (1.38, 0.0)]], mats["white"], r * 0.78, -0.29)

    # Magnetic accelerator coils along the barrel
    coils = [
        [(0.34, 0.15), (0.34, -0.15)],
        [(0.66, 0.135), (0.66, -0.135)],
        [(0.98, 0.12), (0.98, -0.12)],
    ]
    wire("sniper_coils", coils, mats["magenta"], det_r * 1.15, -0.30)

    # Muzzle emitter tip
    plate("sniper_muzzle", circle(1.38, 0.0, 0.065, 16, xradius=0.095), mats["cyan"], -0.31)
    plate("sniper_muzzle_hot", circle(1.40, 0.0, 0.032, 12, xradius=0.05), mats["white"], -0.32)

    # Upper targeting scope pod with cyan optic lens
    scope = [(-0.56, 0.26), (-0.10, 0.26), (0.14, 0.34), (-0.04, 0.44), (-0.54, 0.42)]
    prism("sniper_scope", scope, 0.26, mats["hull_dark"])
    wire("sniper_scope_rim", [closed(scope)], mats["cyan"], det_r, -0.28)
    plate("sniper_lens", circle(0.06, 0.36, 0.055, 16, xradius=0.08), mats["cyan"], -0.30)

    # Cyan trim lines across wings and fuselage
    trim = [
        [(-0.24, 0.22), (-0.64, 0.46), (-0.90, 0.44)],
        [(-0.24, -0.22), (-0.64, -0.46), (-0.90, -0.44)],
        [(-0.96, 0.14), (-0.28, 0.12)],
        [(-0.96, -0.14), (-0.28, -0.12)],
    ]
    wire("sniper_cyan_trim", trim, mats["cyan"], det_r * 0.92, -0.27)

    # Rear engine vent glow
    plate("sniper_thruster", [(-1.14, 0.12), (-1.40, 0.0), (-1.14, -0.12)], mats["magenta"], -0.25)
    plate("sniper_thruster_core", [(-1.14, 0.055), (-1.30, 0.0), (-1.14, -0.055)], mats["white"], -0.26)

    frame_w, _ = STYLE["camera"]["frames"]["enemy_sniper"]
    side_camera(frame_w)
    render_asset("enemy_sniper")


def build_boss_gatekeeper():
    """384x256 gate-shaped mid-boss facing +X: two gate pods, central core slit, dark indigo + magenta/cyan edges."""
    reset_scene()
    mats = shared_materials("_gatekeeper")
    r = STYLE["materials"]["wire_radius"]
    rim_r = r * STYLE["extras"]["boss_rim_scale"]
    det_r = r * STYLE["extras"]["boss_detail_scale"]
    slit_r = r * STYLE["extras"]["boss_slit_scale"]

    # Central vertical gate spine connecting top and bottom pods
    spine = [
        (-1.42, 0.86),
        (-0.54, 0.92),
        (-0.34, 0.56),
        (-0.34, -0.56),
        (-0.54, -0.92),
        (-1.42, -0.86),
        (-1.68, -0.52),
        (-1.58, 0.0),
        (-1.68, 0.52),
    ]
    prism("gate_spine", spine, 0.68, mats["hull_dark"])
    wire("gate_spine_rim", [closed(spine)], mats["magenta"], rim_r, -0.38)

    # Rear counter-stabilizer fins on left (-X)
    for side in (-1, 1):
        fin = [
            (-1.44, side * 0.78),
            (-1.86, side * 0.62),
            (-1.76, side * 0.34),
            (-1.56, side * 0.42),
        ]
        prism("gate_rear_fin_" + str(side), fin, 0.38, mats["hull"])
        wire("gate_rear_fin_rim_" + str(side), [closed(fin)], mats["cyan"], det_r, -0.40)

    # Two massive Gate Pods (top and bottom pylons projecting forward toward +X)
    for side in (-1, 1):
        pod = [
            (-1.26, side * 0.76),
            (-0.62, side * 1.24),
            (0.68, side * 1.22),
            (1.48, side * 0.98),
            (1.76, side * 0.74),
            (1.42, side * 0.56),
            (0.46, side * 0.58),
            (-0.36, side * 0.66),
        ]
        prism("gate_pod_" + str(side), pod, 0.62, mats["hull_dark"])
        wire("gate_pod_rim_" + str(side), [closed(pod)], mats["cyan"], rim_r, -0.42)

        # Inner magenta armor bevel and energy channel along each pod
        pod_inner = [
            (-0.92, side * 0.86),
            (-0.48, side * 1.08),
            (0.60, side * 1.06),
            (1.30, side * 0.86),
            (1.20, side * 0.70),
            (0.42, side * 0.72),
            (-0.42, side * 0.78),
        ]
        wire("gate_pod_inner_" + str(side), [closed(pod_inner)], mats["magenta"], det_r, -0.44)

        # Forward gate emitter prong & glowing focus node
        prong = [
            (1.36, side * 0.86),
            (1.88, side * 0.76),
            (1.88, side * 0.68),
            (1.36, side * 0.62),
        ]
        prism("gate_prong_" + str(side), prong, 0.30, mats["hull"])
        wire("gate_prong_rim_" + str(side), [closed(prong)], mats["magenta"], det_r, -0.46)
        plate("gate_pod_node_" + str(side), circle(1.66, side * 0.74, 0.085, 20, xradius=0.12), mats["cyan"], -0.48)
        plate("gate_pod_node_hot_" + str(side), circle(1.68, side * 0.74, 0.042, 16, xradius=0.06), mats["white"], -0.49)

        # Inward-facing energy emitter teeth along the gate channel
        teeth = [
            [(0.18, side * 0.58), (0.34, side * 0.44), (0.50, side * 0.58)],
            [(0.84, side * 0.57), (0.98, side * 0.45), (1.12, side * 0.56)],
        ]
        wire("gate_pod_teeth_" + str(side), teeth, mats["magenta"], det_r * 0.95, -0.45)

    # Armored shutter housing framing the central core slit
    shutter_housing = [
        (-0.56, 0.62),
        (0.56, 0.54),
        (0.76, 0.32),
        (0.76, -0.32),
        (0.56, -0.54),
        (-0.56, -0.62),
        (-0.74, -0.38),
        (-0.74, 0.38),
    ]
    prism("gate_shutter_housing", shutter_housing, 0.54, mats["hull_dark"])
    wire("gate_shutter_rim", [closed(shutter_housing)], mats["violet"], det_r * 1.15, -0.44)

    # Recessed dark aperture behind the core slit
    aperture = [
        (-0.16, 0.48),
        (0.46, 0.40),
        (0.58, 0.22),
        (0.58, -0.22),
        (0.46, -0.40),
        (-0.16, -0.48),
        (-0.34, -0.24),
        (-0.34, 0.24),
    ]
    plate("gate_aperture", aperture, mats["hull"], -0.45)
    wire("gate_aperture_rim", [closed(aperture)], mats["cyan"], det_r, -0.47)

    # Central Core Slit (glowing magenta vertical slit with white-hot filament)
    slit_outer = [
        (0.14, 0.42),
        (0.32, 0.28),
        (0.34, 0.0),
        (0.32, -0.28),
        (0.14, -0.42),
        (0.02, -0.24),
        (0.00, 0.0),
        (0.02, 0.24),
    ]
    plate("gate_core_slit", slit_outer, mats["magenta"], -0.49)
    slit_inner = [
        (0.16, 0.30),
        (0.24, 0.14),
        (0.24, -0.14),
        (0.16, -0.30),
        (0.10, -0.14),
        (0.10, 0.14),
    ]
    plate("gate_core_filament", slit_inner, mats["white"], -0.51)
    wire("gate_slit_frame", [
        [(0.14, 0.45), (0.36, 0.28), (0.36, -0.28), (0.14, -0.45)],
        [(0.02, 0.40), (-0.12, 0.20), (-0.12, -0.20), (0.02, -0.40)],
    ], mats["cyan"], slit_r, -0.52)

    # Energy gate field lines spanning between the two pods across the forward aperture
    gate_field = [
        [(0.98, 0.46), (0.98, -0.46)],
        [(1.34, 0.56), (1.34, -0.56)],
        [(0.58, 0.14), (1.34, 0.14)],
        [(0.58, -0.14), (1.34, -0.14)],
    ]
    wire("gate_energy_field", gate_field, mats["cyan_soft"], r * 0.72, -0.46)

    # Structural panel seams on the dark indigo spine
    seams = [
        [(-1.42, 0.46), (-0.74, 0.38), (-0.56, 0.0), (-0.74, -0.38), (-1.42, -0.46)],
        [(-1.54, 0.0), (-0.56, 0.0)],
        [(-1.12, 0.78), (-1.12, -0.78)],
    ]
    wire("gate_spine_seams", seams, mats["violet"], det_r * 0.85, -0.43)

    frame_w, _ = STYLE["camera"]["frames"]["boss_gatekeeper"]
    side_camera(frame_w)
    render_asset("boss_gatekeeper")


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
    min_width, min_height = level1_assets.CONTACT_SHEET["size"]
    width = int(min_width * STYLE["contact_sheet_scale"])
    height = int(min_height * STYLE["contact_sheet_scale"])
    canvas = np.zeros((height, width, 4), dtype=np.float32)
    top = np.array(color("hull")[:3], dtype=np.float32) * 1.4
    bottom = np.array(color("void")[:3], dtype=np.float32) + np.array((0.010, 0.0, 0.022), dtype=np.float32)
    t = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    canvas[..., :3] = bottom * (1.0 - t) + top * t
    canvas[..., 3] = 1.0

    cyan = np.array(color("cyan"), dtype=np.float32)
    magenta = np.array(color("magenta"), dtype=np.float32)
    violet = np.array(color("violet"), dtype=np.float32)

    for y in range(44, height - 32, 60):
        canvas[y:y + 1, :, :3] += cyan[:3] * 0.075
    for x in range(28, width, 84):
        canvas[:, x:x + 1, :3] += violet[:3] * 0.045

    margin = STYLE["extras"]["sheet_margin"]
    draw_rect(canvas, margin, 110, 590, height - 110, (0.0, 0.0, 0.0, 0.24))
    draw_rect(canvas, 620, 110, width - margin, height - 110, (0.0, 0.0, 0.0, 0.24))

    for name, (scale, xpos, ypos) in STYLE["extras"]["sheet_placements"].items():
        img = image_array(asset_path(name))
        img = resize_nearest(img, max(1, int(img.shape[1] * scale)), max(1, int(img.shape[0] * scale)))
        composite(canvas, img, xpos, ypos)

    canvas[108:110, margin:width - margin, :3] = cyan[:3] * 0.62
    canvas[height - 110:height - 108, margin:width - margin, :3] = magenta[:3] * 0.72
    write_image(asset_path("contact_sheet"), canvas)
    print("[level1-extras] wrote contact_sheet", flush=True)


BUILDERS = {
    "enemy_sniper": build_enemy_sniper,
    "boss_gatekeeper": build_boss_gatekeeper,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    for name in ASSETS:
        if name not in BUILDERS:
            raise RuntimeError("missing builder: " + name)
    for name in ASSETS:
        BUILDERS[name]()
    build_contact_sheet()
    print("[level1-extras] complete", flush=True)


if __name__ == "__main__":
    main()
