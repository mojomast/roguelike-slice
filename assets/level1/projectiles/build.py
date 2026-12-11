"""Procedural level 1 projectile sprites in the shared neon synthwave style.

Run from the repository root:
    blender -b -P assets/level1/projectiles/build.py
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
AREA = "projectiles"

STYLE = copy.deepcopy(neon_style.STYLE)
STYLE.update({
    "projectile": {
        "thin_wire": 0.018,
        "medium_wire": 0.028,
        "heavy_wire": 0.045,
        "fill_margin": 0.92,
        "beam_core_width": 0.14,
        "beam_glow_width": 0.42,
        "spark_count": 6,
    },
    "contact_layout": {
        "columns": 4,
        "cell_w": 330,
        "cell_h": 178,
        "margin_x": 42,
        "margin_y": 34,
    },
})


def spec(name):
    return level1_assets.AREAS[AREA][name]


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


def translucent_material(name, color_name, alpha, emission=0.8):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = color(color_name)
    bsdf.inputs["Roughness"].default_value = 0.22
    bsdf.inputs["Metallic"].default_value = 0.1
    bsdf.inputs["Emission Color"].default_value = color(color_name)
    bsdf.inputs["Emission Strength"].default_value = emission
    bsdf.inputs["Alpha"].default_value = alpha
    mat.surface_render_method = "BLENDED"
    return mat


def projectile_materials():
    accents = STYLE["materials"]["accent_strength"]
    return {
        "cyan": emission_material("shot_cyan", "cyan"),
        "cyan_hot": emission_material("shot_cyan_hot", "cyan", accents),
        "white": emission_material("shot_white", "white", accents),
        "magenta": emission_material("shot_magenta", "magenta", accents),
        "violet": emission_material("shot_violet", "violet"),
        "orange": emission_material("shot_orange", "orange", accents),
        "cyan_fill": emission_material("shot_cyan_fill", "cyan", 1.7),
        "violet_fill": emission_material("shot_violet_fill", "violet", 1.45),
        "magenta_fill": emission_material("shot_magenta_fill", "magenta", 1.65),
        "orange_fill": emission_material("shot_orange_fill", "orange", 1.65),
        "shell": translucent_material("projectile_shell", "hull_glow", 0.72, 0.4),
        "bubble": translucent_material("shield_bubble_fill", "cyan", 0.18, 1.2),
    }


def circle(cx, cz, radius, count=48, xradius=None, start=0.0, end=math.tau):
    xr = xradius if xradius is not None else radius
    return [(cx + math.cos(start + (end - start) * i / (count - 1)) * xr,
             cz + math.sin(start + (end - start) * i / (count - 1)) * radius)
            for i in range(count)]


def closed(poly):
    return list(poly) + [poly[0]]


def shift(poly, xoff=0.0, zoff=0.0, scale=1.0):
    return [(x * scale + xoff, z * scale + zoff) for x, z in poly]


def plate(name, outline, material, y=0.0, xoff=0.0, zoff=0.0, scale=1.0):
    pts = shift(outline, xoff, zoff, scale)
    mesh = bpy.data.meshes.new(name + "_mesh")
    mesh.from_pydata([(x, y, z) for x, z in pts], [], [tuple(range(len(pts)))])
    mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def prism(name, outline, depth, material, xoff=0.0, zoff=0.0, scale=1.0):
    pts = shift(outline, xoff, zoff, scale)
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


def wire(name, polylines, material, radius=None, y=-0.08):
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


def side_camera(width, height, margin=None):
    scene = bpy.context.scene
    data = bpy.data.cameras.new("side_camera")
    data.type = "ORTHO"
    data.ortho_scale = width * (STYLE["camera"]["margin"] if margin is None else margin)
    data.clip_start = 0.01
    data.clip_end = 100.0
    cam = bpy.data.objects.new("side_camera", data)
    bpy.context.collection.objects.link(cam)
    cam.location = (0.0, -STYLE["camera"]["distance"], 0.0)
    direction = Vector((0.0, 0.0, 0.0)) - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam
    return cam


def asset_camera(name, margin=1.04):
    w, h = spec(name)["size"]
    side_camera(float(w) / float(h), 1.0, margin)


def strip_layout(name):
    width, height = spec(name)["size"]
    frames = spec(name)["frames"]
    cell_aspect = (width // frames) / float(height)
    start = -cell_aspect * (frames - 1) * 0.5
    return [start + i * cell_aspect for i in range(frames)], cell_aspect * frames


def strip_camera(name, margin=1.04):
    _, total_width = strip_layout(name)
    side_camera(total_width, 1.0, margin)


def configure_render(name):
    scene = bpy.context.scene
    width, height = spec(name)["size"]
    scene.render.engine = STYLE["render"]["engine"]
    try:
        scene.eevee.taa_render_samples = STYLE["render"]["samples"]
    except AttributeError:
        pass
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


def scene_path(name):
    return os.path.join(OUT_DIR, level1_assets.filename(name))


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
    print("[level1_projectiles] rendering " + name, flush=True)
    bpy.ops.render.render(write_still=True)
    if tile:
        force_tile_edges(scene_path(name))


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


def dart_outline(length=0.92, width=0.34):
    return [(length * 0.5, 0.0), (length * 0.18, width * 0.5),
            (-length * 0.42, width * 0.34), (-length * 0.5, 0.0),
            (-length * 0.42, -width * 0.34), (length * 0.18, -width * 0.5)]


def add_bolt(mats, length=0.92, width=0.34, enemy=False, xoff=0.0):
    shellcol = mats["orange_fill" if enemy else "cyan_fill"]
    rimcol = mats["magenta" if enemy else "cyan_hot"]
    bolt = dart_outline(length, width)
    plate("bolt_fill", bolt, shellcol, 0.0, xoff)
    core = dart_outline(length * 0.60, width * 0.34)
    plate("bolt_core", core, mats["white" if not enemy else "orange"], -0.04, xoff + length * 0.06)
    wire("bolt_rim", [closed(shift(bolt, xoff))], rimcol, STYLE["projectile"]["thin_wire"], -0.08)
    wire("bolt_tail", [[(xoff - length * 0.43, width * 0.22), (xoff - length * 0.58, width * 0.05)],
                       [(xoff - length * 0.43, -width * 0.22), (xoff - length * 0.58, -width * 0.05)]],
         mats["magenta" if not enemy else "violet"], STYLE["projectile"]["thin_wire"] * 0.75, -0.07)


def build_bullet_vulcan():
    reset_scene()
    mats = projectile_materials()
    add_bolt(mats, 1.48, 0.58)
    asset_camera("bullet_vulcan")
    render_asset("bullet_vulcan")


def build_laser_pulse():
    reset_scene()
    mats = projectile_materials()
    beam = [(-1.65, 0.24), (-1.35, 0.40), (1.35, 0.40), (1.65, 0.24),
            (1.35, -0.40), (-1.35, -0.40)]
    plate("pulse_glow", beam, mats["cyan_fill"], 0.0)
    core = [(-1.38, 0.10), (1.38, 0.10), (1.52, 0.0), (1.38, -0.10), (-1.38, -0.10), (-1.52, 0.0)]
    plate("pulse_core", core, mats["white"], -0.05)
    wire("pulse_rim", [closed(beam)], mats["cyan_hot"], STYLE["projectile"]["medium_wire"], -0.09)
    for z in (-0.24, 0.24):
        wire("pulse_chevron", [[(-0.55, z), (-0.20, 0.0), (0.15, z)]], mats["violet"],
             STYLE["projectile"]["thin_wire"], -0.10)
    asset_camera("laser_pulse")
    render_asset("laser_pulse")


def horizontal_beam(mats, width, halfwidth, color_key="cyan", wavy=False, rail=False):
    steps = 32
    upper, lower, coreu, corel = [], [], [], []
    glow_half = halfwidth
    core_half = halfwidth * 0.22
    for i in range(steps + 1):
        x = -width * 0.5 + width * i / steps
        wave = math.sin(math.tau * 2.0 * i / steps) * halfwidth * 0.48 if wavy else 0.0
        pinch = 0.72 + 0.28 * math.cos(math.tau * i / steps) if rail else 1.0
        upper.append((x, wave + glow_half * pinch))
        lower.append((x, wave - glow_half * pinch))
        coreu.append((x, wave + core_half * pinch))
        corel.append((x, wave - core_half * pinch))
    plate("beam_glow", upper + list(reversed(lower)), mats[color_key + "_fill"], 0.0)
    plate("beam_core", coreu + list(reversed(corel)), mats["white"], -0.05)
    wire("beam_edge", [upper, lower], mats["cyan_hot" if color_key == "cyan" else color_key],
         STYLE["projectile"]["thin_wire"], -0.08)


def build_laser_beam_segment():
    reset_scene()
    mats = projectile_materials()
    horizontal_beam(mats, 2.0, 0.28, "cyan")
    asset_camera("laser_beam_segment")
    render_asset("laser_beam_segment", tile=True)


def build_wavy_beam_segment():
    reset_scene()
    mats = projectile_materials()
    horizontal_beam(mats, 2.0, 0.22, "violet", wavy=True)
    wire("wavy_spine", [[(-1.0 + 2.0 * i / 32, math.sin(math.tau * 2.0 * i / 32) * 0.105)
                         for i in range(33)]], mats["cyan_hot"], STYLE["projectile"]["thin_wire"], -0.1)
    asset_camera("wavy_beam_segment")
    render_asset("wavy_beam_segment", tile=True)


def build_railgun_beam_segment():
    reset_scene()
    mats = projectile_materials()
    horizontal_beam(mats, 2.0, 0.24, "orange", rail=True)
    wire("rail_effects", [[(-1.0, 0.31), (1.0, 0.31)], [(-1.0, -0.31), (1.0, -0.31)]],
         mats["cyan_hot"], STYLE["projectile"]["thin_wire"] * 0.75, -0.1)
    asset_camera("railgun_beam_segment")
    render_asset("railgun_beam_segment", tile=True)


def build_lightning_segment():
    reset_scene()
    mats = projectile_materials()
    width = 4.0
    main = []
    for i in range(15):
        x = -width * 0.5 + width * i / 14.0
        jitter = math.sin(i * 2.73) * 0.20 + math.sin(i * 5.1) * 0.065
        if i in (0, 14):
            jitter = 0.0
        main.append((x, jitter))
    wire("lightning_glow", [main], mats["violet"], STYLE["projectile"]["heavy_wire"] * 1.15, 0.0)
    wire("lightning_color", [main], mats["cyan_hot"], STYLE["projectile"]["medium_wire"], -0.04)
    wire("lightning_core", [main], mats["white"], STYLE["projectile"]["thin_wire"] * 0.62, -0.08)
    branches = [
        [main[4], (main[4][0] + 0.20, main[4][1] + 0.28), (main[4][0] + 0.38, main[4][1] + 0.18)],
        [main[8], (main[8][0] + 0.16, main[8][1] - 0.27), (main[8][0] + 0.34, main[8][1] - 0.20)],
        [main[10], (main[10][0] - 0.13, main[10][1] + 0.20), (main[10][0] - 0.26, main[10][1] + 0.12)],
    ]
    wire("lightning_branches", branches, mats["white"], STYLE["projectile"]["thin_wire"] * 0.55, -0.1)
    asset_camera("lightning_segment")
    render_asset("lightning_segment", tile=True)


def build_charge_orb():
    reset_scene()
    mats = projectile_materials()
    offsets, _ = strip_layout("charge_orb")
    for i, xoff in enumerate(offsets):
        radius = 0.12 + i * 0.055
        plate("charge_fill", circle(xoff, 0.0, radius, 40), mats["cyan_fill"], 0.0)
        plate("charge_core", circle(xoff, 0.0, radius * 0.30, 28), mats["white"], -0.04)
        ringradius = radius + 0.055 + 0.012 * i
        wire("charge_ring", [circle(xoff, 0.0, ringradius, 48)], mats["cyan_hot"],
             STYLE["projectile"]["thin_wire"], -0.08)
        sparks = []
        count = 3 + i
        for j in range(count):
            a = math.tau * j / count + i * 0.32
            sparks.append([(xoff + math.cos(a) * (ringradius + 0.05), math.sin(a) * (ringradius + 0.05)),
                           (xoff + math.cos(a) * (ringradius + 0.12), math.sin(a) * (ringradius + 0.12))])
        wire("charge_sparks", sparks, mats["magenta"], STYLE["projectile"]["thin_wire"] * 0.72, -0.1)
    strip_camera("charge_orb")
    render_asset("charge_orb")


def build_plasma_ball():
    reset_scene()
    mats = projectile_materials()
    offsets, _ = strip_layout("plasma_ball")
    for i, xoff in enumerate(offsets):
        wobble = 0.025 * math.sin(i * 1.7)
        plate("plasma_fill", circle(xoff, wobble, 0.34, 48), mats["violet_fill"], 0.0)
        plate("plasma_core", circle(xoff + 0.02, wobble, 0.065, 32), mats["white"], -0.05)
        arcs = []
        for arm in range(3):
            pts = []
            for k in range(13):
                t = k / 12.0
                a = math.tau * (t * 0.72 + arm / 3.0 + i * 0.11)
                r = 0.08 + 0.27 * t
                pts.append((xoff + math.cos(a) * r, wobble + math.sin(a) * r))
            arcs.append(pts)
        wire("plasma_swirl", arcs, mats["cyan_hot"], STYLE["projectile"]["medium_wire"], -0.08)
        wire("plasma_rim", [circle(xoff, wobble, 0.405, 52)], mats["magenta"],
             STYLE["projectile"]["thin_wire"], -0.1)
    strip_camera("plasma_ball")
    render_asset("plasma_ball")


def build_missile_homing():
    reset_scene()
    mats = projectile_materials()
    body = [(0.82, 0.0), (0.54, 0.22), (-0.34, 0.25), (-0.68, 0.14),
            (-0.68, -0.14), (-0.34, -0.25), (0.54, -0.22)]
    prism("missile_body", body, 0.12, mats["shell"])
    plate("missile_nose", [(0.82, 0.0), (0.53, 0.14), (0.53, -0.14)], mats["white"], -0.08)
    fins = [[(0.05, 0.20), (-0.38, 0.42), (-0.30, 0.18)],
            [(0.05, -0.20), (-0.38, -0.42), (-0.30, -0.18)]]
    for idx, fin in enumerate(fins):
        plate("missile_fin", fin, mats["cyan"], -0.05)
    flame = [(-0.67, 0.12), (-1.02, 0.0), (-0.67, -0.12)]
    plate("missile_flame", flame, mats["orange"], -0.07)
    wire("missile_rim", [closed(body), closed(flame)], mats["cyan_hot"], STYLE["projectile"]["thin_wire"], -0.11)
    wire("missile_panel", [[(0.48, 0.0), (-0.48, 0.0)], [(-0.18, 0.20), (-0.18, -0.20)]],
         mats["magenta"], STYLE["projectile"]["thin_wire"] * 0.7, -0.12)
    asset_camera("missile_homing")
    render_asset("missile_homing")


def add_lens_orb(mats, xoff=0.0, radius=0.34, hot=False, hexrim=False):
    if hexrim:
        plate("bubble_fill", circle(xoff, 0.0, radius, 64), mats["bubble"], 0.02)
    else:
        plate("orb_fill", circle(xoff, 0.0, radius, 48), mats["orange_fill" if hot else "cyan_fill"], 0.0)
    plate("orb_core", circle(xoff, 0.0, radius * 0.22, 32), mats["white"], -0.04)
    rimmat = mats["cyan_hot"] if not hot else mats["orange"]
    wire("orb_rim", [circle(xoff, 0.0, radius * 1.16, 56)], rimmat,
         STYLE["projectile"]["medium_wire"], -0.08)


def build_torpedo_photon():
    reset_scene()
    mats = projectile_materials()
    add_lens_orb(mats, radius=0.30)
    spikes = [
        [(0.0, 0.10), (0.0, 0.43)], [(0.0, -0.10), (0.0, -0.43)],
        [(0.10, 0.0), (0.47, 0.0)], [(-0.10, 0.0), (-0.47, 0.0)],
        [(0.08, 0.08), (0.34, 0.34)], [(-0.08, 0.08), (-0.34, 0.34)],
        [(0.08, -0.08), (0.34, -0.34)], [(-0.08, -0.08), (-0.34, -0.34)],
    ]
    wire("torpedo_spikes", spikes, mats["white"], STYLE["projectile"]["thin_wire"], -0.1)
    wire("torpedo_halo", [circle(0.0, 0.0, 0.39, 56, xradius=0.45)], mats["violet"],
         STYLE["projectile"]["thin_wire"], -0.06)
    asset_camera("torpedo_photon")
    render_asset("torpedo_photon")


def build_option_orb():
    reset_scene()
    mats = projectile_materials()
    add_lens_orb(mats, radius=0.31)
    wire("option_outer", [circle(0.0, 0.0, 0.42, 6)], mats["magenta"], STYLE["projectile"]["thin_wire"], -0.1)
    wire("option_orbit", [circle(0.0, 0.0, 0.38, 64, xradius=0.45)], mats["cyan_hot"],
         STYLE["projectile"]["thin_wire"] * 0.8, -0.11)
    asset_camera("option_orb")
    render_asset("option_orb")


def build_shield_bubble():
    reset_scene()
    mats = projectile_materials()
    plate("shield_fill", circle(0.0, 0.0, 0.39, 72), mats["bubble"], 0.02)
    wire("shield_rim", [circle(0.0, 0.0, 0.43, 72)], mats["cyan_hot"], STYLE["projectile"]["heavy_wire"], -0.08)
    hexes = []
    for centerx, centerz, rad in ((0.0, 0.0, 0.28), (-0.24, 0.14, 0.12), (0.24, -0.14, 0.12),
                                  (-0.23, -0.18, 0.10), (0.23, 0.18, 0.10)):
        hexes.append(closed(circle(centerx, centerz, rad, 6)))
    wire("shield_hexes", hexes, mats["cyan"], STYLE["projectile"]["thin_wire"] * 0.85, -0.1)
    arcs = [circle(0.0, 0.0, 0.32, 18, xradius=0.36, start=0.45, end=1.65),
            circle(0.0, 0.0, 0.32, 18, xradius=0.36, start=math.pi + 0.45, end=math.pi + 1.65)]
    wire("shield_highlights", arcs, mats["white"], STYLE["projectile"]["thin_wire"], -0.12)
    asset_camera("shield_bubble")
    render_asset("shield_bubble")


def build_muzzle_flash():
    reset_scene()
    mats = projectile_materials()
    offsets, _ = strip_layout("muzzle_flash")
    lengths = (0.46, 0.78, 0.55)
    widths = (0.26, 0.43, 0.20)
    for i, xoff in enumerate(offsets):
        length, width = lengths[i], widths[i]
        star = []
        points = 10
        for j in range(points):
            a = math.tau * j / points
            rr = length if j % 2 == 0 else width
            xr = rr * (1.15 if j in (0, 5) else 0.72)
            star.append((math.cos(a) * xr, math.sin(a) * rr))
        plate("flash_star", shift(star, xoff), mats["orange_fill" if i != 1 else "magenta_fill"], 0.0)
        plate("flash_core", circle(xoff + 0.05, 0.0, width * 0.30, 24, xradius=length * 0.28), mats["white"], -0.05)
        wire("flash_rays", [closed(shift(star, xoff))], mats["cyan_hot" if i == 2 else "white"],
             STYLE["projectile"]["thin_wire"], -0.09)
    strip_camera("muzzle_flash")
    render_asset("muzzle_flash")


def build_enemy_bullet_small():
    reset_scene()
    mats = projectile_materials()
    add_lens_orb(mats, radius=0.27, hot=True)
    wire("enemy_small_cross", [[(-0.36, 0.0), (0.36, 0.0)], [(0.0, -0.34), (0.0, 0.34)]],
         mats["magenta"], STYLE["projectile"]["thin_wire"] * 0.85, -0.1)
    asset_camera("enemy_bullet_small")
    render_asset("enemy_bullet_small")


def build_enemy_bullet_large():
    reset_scene()
    mats = projectile_materials()
    plate("enemy_large_fill", circle(0.0, 0.0, 0.31, 8), mats["magenta_fill"], 0.0)
    plate("enemy_large_core", circle(0.0, 0.0, 0.085, 24), mats["white"], -0.05)
    wire("enemy_large_rim", [circle(0.0, 0.0, 0.35, 8), circle(0.0, 0.0, 0.42, 32)],
         mats["orange"], STYLE["projectile"]["medium_wire"], -0.08)
    for a in np.linspace(0.0, math.tau, 8, endpoint=False):
        wire("enemy_large_spike", [[(math.cos(a) * 0.36, math.sin(a) * 0.36),
                                    (math.cos(a) * 0.44, math.sin(a) * 0.44)]],
             mats["violet"], STYLE["projectile"]["thin_wire"] * 0.8, -0.1)
    asset_camera("enemy_bullet_large")
    render_asset("enemy_bullet_large")


def build_enemy_needle():
    reset_scene()
    mats = projectile_materials()
    needle = [(1.55, 0.0), (0.72, 0.22), (-1.38, 0.11), (-1.58, 0.0),
              (-1.38, -0.11), (0.72, -0.22)]
    plate("needle_fill", needle, mats["magenta_fill"], 0.0)
    plate("needle_core", [(1.15, 0.0), (0.30, 0.07), (-1.15, 0.0), (0.30, -0.07)], mats["orange"], -0.05)
    wire("needle_rim", [closed(needle)], mats["violet"], STYLE["projectile"]["thin_wire"] * 0.8, -0.08)
    asset_camera("enemy_needle")
    render_asset("enemy_needle")


def build_contact_sheet():
    min_width, min_height = level1_assets.CONTACT_SHEET["size"]
    width = max(min_width, 1320)
    names = [name for name in level1_assets.AREAS[AREA]]
    layout = STYLE["contact_layout"]
    cols = layout["columns"]
    rows = int(math.ceil(len(names) / float(cols)))
    height = max(min_height, layout["margin_y"] * 2 + rows * layout["cell_h"])
    canvas = np.zeros((height, width, 4), dtype=np.float32)
    top = np.array(color("hull")[:3], dtype=np.float32)
    bottom = np.array((0.012, 0.001, 0.035), dtype=np.float32)
    t = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    canvas[..., :3] = bottom * (1.0 - t) + top * t
    canvas[..., 3] = 1.0
    cyan = np.array(color("cyan"), dtype=np.float32)
    magenta = np.array(color("magenta"), dtype=np.float32)
    for x in range(0, width, 80):
        canvas[:, x:x + 1, :3] += cyan[:3] * 0.025
    for y in range(0, height, 80):
        canvas[y:y + 1, :, :3] += magenta[:3] * 0.025
    for index, name in enumerate(names):
        col = index % cols
        row = index // cols
        cx = layout["margin_x"] + col * layout["cell_w"] + layout["cell_w"] // 2
        cy = layout["margin_y"] + row * layout["cell_h"] + layout["cell_h"] // 2
        img = image_array(scene_path(name))
        fit = min((layout["cell_w"] - 28) / float(img.shape[1]),
                  (layout["cell_h"] - 26) / float(img.shape[0]), 2.6)
        nw = max(1, int(img.shape[1] * fit))
        nh = max(1, int(img.shape[0] * fit))
        img = resize_nearest(img, nw, nh)
        composite(canvas, img, cx - nw // 2, cy - nh // 2)
    canvas[2:5, :, :3] = cyan[:3] * 0.65
    canvas[-5:-2, :, :3] = magenta[:3] * 0.65
    write_image(scene_path("contact_sheet"), canvas)
    print("[level1_projectiles] wrote contact_sheet", flush=True)


BUILDERS = {
    "bullet_vulcan": build_bullet_vulcan,
    "laser_pulse": build_laser_pulse,
    "laser_beam_segment": build_laser_beam_segment,
    "wavy_beam_segment": build_wavy_beam_segment,
    "railgun_beam_segment": build_railgun_beam_segment,
    "lightning_segment": build_lightning_segment,
    "charge_orb": build_charge_orb,
    "plasma_ball": build_plasma_ball,
    "missile_homing": build_missile_homing,
    "torpedo_photon": build_torpedo_photon,
    "option_orb": build_option_orb,
    "shield_bubble": build_shield_bubble,
    "muzzle_flash": build_muzzle_flash,
    "enemy_bullet_small": build_enemy_bullet_small,
    "enemy_bullet_large": build_enemy_bullet_large,
    "enemy_needle": build_enemy_needle,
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
    print("[level1_projectiles] complete", flush=True)


if __name__ == "__main__":
    main()
