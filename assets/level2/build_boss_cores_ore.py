"""Procedural hard-surface boss weak-point CORE pulse strips (ART-BOS-L12CORE).

Builds four 318x53 RGBA strips (six 53x53 frames each) in assets/level1/extras/:
  - boss_gatekeeper_core.png: cyan keyhole/lock iris with magenta gate clamps.
  - boss_dreadnought_core.png: amber-orange armored reactor with rotating vents.
  - boss_seraph_engine_core.png: blue-white celestial star inside a golden halo.
  - boss_hive_mother_core.png: chartreuse organic egg-cell in a magenta membrane.
Also writes assets/level2/boss_cores_ore_contact.png, showing every frame at 1x
and 3x over a crop of the matching boss sprite.

The geometry is procedural Blender only: orthographic side camera, extruded XZ
plates, torus rings and flattened emissive spheres. No external textures or
network resources are used. Shared image/palette helpers are imported, not edited.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level2/build_boss_cores_ore.py
"""
import copy
import math
import os
import sys
import tempfile
import time

import bpy
import numpy as np
from mathutils import Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, "..", ".."))
L1_SHARED_DIR = os.path.join(REPO_ROOT, "assets", "level1", "_shared")
L1_EXTRAS_DIR = os.path.join(REPO_ROOT, "assets", "level1", "extras")
for _path in (L1_SHARED_DIR, L1_EXTRAS_DIR):
    if _path not in sys.path:
        sys.path.insert(0, _path)

import build as extras_build  # noqa: E402
import neon_style  # noqa: E402

SEED = 12053
AREA = "level2_boss_cores_ore"
LEVEL1_EXTRAS_OUT = os.environ.get("LEVEL1_EXTRAS_OUT") or L1_EXTRAS_DIR
LEVEL2_OUT = os.environ.get("LEVEL2_OUT") or SCRIPT_DIR

FRAME_WIDTH = 53
FRAME_HEIGHT = 53
FRAME_COUNT = 6
STRIP_SIZE = (FRAME_WIDTH * FRAME_COUNT, FRAME_HEIGHT)

ASSETS = {
    "boss_gatekeeper_core": {
        "boss_sprite": "boss_gatekeeper.png",
        "boss_frame_width": 384,
        "boss_eye_px": (210, 128),
    },
    "boss_dreadnought_core": {
        "boss_sprite": "boss_dreadnought.png",
        "boss_frame_width": 512,
        "boss_eye_px": (267, 136),
    },
    "boss_seraph_engine_core": {
        "boss_sprite": "boss_seraph_engine.png",
        "boss_frame_width": 384,
        "boss_eye_px": (198, 144),
    },
    "boss_hive_mother_core": {
        "boss_sprite": "boss_hive_mother.png",
        "boss_frame_width": 288,
        "boss_eye_px": (166, 112),
    },
}

# Data-driven palette, render, pulse and contact-sheet controls.
STYLE = {
    "palette": {
        "outline": "#060a13",
        "steel_dark": "#182432",
        "steel": "#3c5062",
        "steel_light": "#8fa8ba",
        "red_armor": "#8e1f31",
        "magenta": "#ff2f86",
        "violet": "#743dff",
        "cyan": "#00d9ff",
        "cyan_hot": "#9dfaff",
        "amber": "#ff8a12",
        "amber_hot": "#ffd33d",
        "gold": "#ffe66a",
        "seraph_blue": "#9fd8ff",
        "hive_dark": "#4a1024",
        "hive_membrane": "#c22b64",
        "lime": "#8dff22",
        "lime_hot": "#e8ff74",
        "white": "#ffffff",
        "sheet_top": "#182333",
        "sheet_bottom": "#080b12",
        "sheet_grid": "#253247",
    },
    "neon_reference": copy.deepcopy(neon_style.STYLE),
    "render": {
        "engine": "BLENDER_WORKBENCH",
        "samples": 1,
        "resolution_percentage": 100,
        "view_transform": "Standard",
        "look": "Medium High Contrast",
    },
    "camera": {
        "distance": 12.0,
        "ortho_scale": 2.78,
        "xcenter": 0.0,
        "zcenter": 0.0,
    },
    "pulse": {
        "gatekeeper": {
            "shell_scale": 0.96,
            "shell_amp": 0.045,
            "iris_min": 0.74,
            "iris_amp": 0.26,
            "emission_min": 2.4,
            "emission_amp": 3.8,
        },
        "dreadnought": {
            "shell_scale": 0.96,
            "shell_amp": 0.040,
            "reactor_min": 0.82,
            "reactor_amp": 0.22,
            "emission_min": 2.5,
            "emission_amp": 4.0,
        },
        "seraph_engine": {
            "shell_scale": 0.94,
            "shell_amp": 0.055,
            "star_min": 0.80,
            "star_amp": 0.26,
            "emission_min": 2.7,
            "emission_amp": 4.2,
        },
        "hive_mother": {
            "shell_scale": 0.96,
            "shell_amp": 0.045,
            "cell_min": 0.80,
            "cell_amp": 0.24,
            "emission_min": 2.5,
            "emission_amp": 4.1,
        },
    },
    "contact_sheet": {
        "size": (1248, 1120),
        "margin_x": 38,
        "margin_y": 28,
        "section_gap": 20,
        "tile_1x_size": 66,
        "tile_1x_gap": 10,
        "tile_3x_size": 172,
        "tile_3x_gap": 12,
        "scale_3x": 3,
    },
}


def srgb_channel(byte_val):
    c = byte_val / 255.0
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def hex_to_linear_rgba(key_or_hex):
    hx = STYLE["palette"].get(key_or_hex, key_or_hex).lstrip("#")
    return tuple(srgb_channel(int(hx[i:i + 2], 16)) for i in (0, 2, 4)) + (1.0,)


def hex_to_srgb_rgb(key_or_hex):
    hx = STYLE["palette"].get(key_or_hex, key_or_hex).lstrip("#")
    return tuple(int(hx[i:i + 2], 16) / 255.0 for i in (0, 2, 4))


def output_path(key):
    return os.path.join(LEVEL1_EXTRAS_OUT, key + ".png")


def contact_path():
    return os.path.join(LEVEL2_OUT, "boss_cores_ore_contact.png")


def pulse_frame(frame_idx):
    phase = math.tau * float(frame_idx) / float(FRAME_COUNT)
    return phase, 0.5 - 0.5 * math.cos(phase)


def reset_scene():
    scene = bpy.context.scene
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for datablocks in (
        bpy.data.meshes,
        bpy.data.curves,
        bpy.data.materials,
        bpy.data.lights,
        bpy.data.cameras,
    ):
        for block in list(datablocks):
            datablocks.remove(block)
    scene.camera = None
    if scene.world is None:
        scene.world = bpy.data.worlds.new("CoreWorld")
    scene.world.use_nodes = True
    bg = scene.world.node_tree.nodes.get("Background")
    if bg is not None:
        bg.inputs["Color"].default_value = (0.005, 0.007, 0.012, 1.0)
        bg.inputs["Strength"].default_value = 0.12
    return scene


def emission_material(name, color_key, strength=1.0):
    mat = bpy.data.materials.new(name)
    # Workbench reads diffuse_color; the emission node remains meaningful if
    # the file is inspected or re-rendered in Eevee.
    mat.diffuse_color = hex_to_linear_rgba(color_key)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    emit = nodes.new("ShaderNodeEmission")
    emit.inputs["Color"].default_value = hex_to_linear_rgba(color_key)
    emit.inputs["Strength"].default_value = strength
    mat.node_tree.links.new(emit.outputs["Emission"], out.inputs["Surface"])
    return mat


def _finish_mesh(obj, mat, smooth=False):
    obj.data.materials.append(mat)
    if smooth and hasattr(obj.data, "polygons"):
        for poly in obj.data.polygons:
            poly.use_smooth = True
    return obj


def prism_xz(name, pts_xz, depth, mat, loc=(0.0, 0.0, 0.0)):
    """Extrude a polygon in the XZ plane; the side camera looks along +Y."""
    n = len(pts_xz)
    half_y = depth * 0.5
    verts = [(x, -half_y, z) for x, z in pts_xz]
    verts += [(x, half_y, z) for x, z in pts_xz]
    faces = [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))]
    for i in range(n):
        j = (i + 1) % n
        faces.append((i, j, n + j, n + i))
    mesh = bpy.data.meshes.new(name + "_mesh")
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = loc
    return _finish_mesh(obj, mat, smooth=False)


def disk_xz(name, radius, depth, mat, loc=(0.0, 0.0, 0.0), segments=40, x_scale=1.0, z_scale=1.0, rot=0.0):
    pts = []
    cr, sr = math.cos(rot), math.sin(rot)
    for i in range(segments):
        a = math.tau * float(i) / float(segments)
        x = math.cos(a) * radius * x_scale
        z = math.sin(a) * radius * z_scale
        pts.append((x * cr - z * sr, x * sr + z * cr))
    return prism_xz(name, pts, depth, mat, loc)


def star_xz(name, r_outer, r_inner, points, rot, depth, mat, loc=(0.0, 0.0, 0.0), x_scale=1.0, z_scale=1.0):
    pts = []
    total = points * 2
    for i in range(total):
        a = rot + math.tau * float(i) / float(total)
        r = r_outer if i % 2 == 0 else r_inner
        pts.append((math.cos(a) * r * x_scale, math.sin(a) * r * z_scale))
    return prism_xz(name, pts, depth, mat, loc)


def gear_xz(name, r_outer, r_root, teeth, rot, depth, mat, loc=(0.0, 0.0, 0.0)):
    pts = []
    step = math.tau / float(teeth)
    for i in range(teeth):
        a0 = rot + i * step
        for a, r in (
            (a0, r_root),
            (a0 + step * 0.15, r_outer),
            (a0 + step * 0.46, r_outer),
            (a0 + step * 0.61, r_root),
        ):
            pts.append((math.cos(a) * r, math.sin(a) * r))
    return prism_xz(name, pts, depth, mat, loc)


def torus_xz(name, major_radius, minor_radius, mat, loc=(0.0, 0.0, 0.0), x_scale=1.0, z_scale=1.0, major_segments=40, minor_segments=8):
    bpy.ops.mesh.primitive_torus_add(
        major_radius=major_radius,
        minor_radius=minor_radius,
        major_segments=major_segments,
        minor_segments=minor_segments,
        location=loc,
        rotation=(math.pi * 0.5, 0.0, 0.0),
    )
    obj = bpy.context.object
    obj.name = name
    obj.scale = (x_scale, 1.0, z_scale)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return _finish_mesh(obj, mat, smooth=True)


def sphere_xz(name, loc, scale, mat, segments=24, rings=12):
    bpy.ops.mesh.primitive_uv_sphere_add(
        segments=segments,
        ring_count=rings,
        radius=1.0,
        location=loc,
    )
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return _finish_mesh(obj, mat, smooth=True)


def radial_bolts(prefix, count, radius, bolt_radius, mat, y, rot=0.0, x_scale=1.0, z_scale=1.0):
    for i in range(count):
        a = rot + math.tau * float(i) / float(count)
        sphere_xz(
            f"{prefix}_{i}",
            (math.cos(a) * radius * x_scale, y, math.sin(a) * radius * z_scale),
            (bolt_radius, 0.055, bolt_radius),
            mat,
            segments=12,
            rings=6,
        )


def add_ortho_camera(scale_multiplier=1.0):
    ccfg = STYLE["camera"]
    cam_data = bpy.data.cameras.new("SideOrthoPlusX")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = ccfg["ortho_scale"] * scale_multiplier
    cam_data.clip_start = 0.05
    cam_data.clip_end = 100.0
    cam = bpy.data.objects.new("SideOrthoPlusX", cam_data)
    bpy.context.collection.objects.link(cam)
    cam.location = (ccfg["xcenter"], -ccfg["distance"], ccfg["zcenter"])
    direction = Vector((ccfg["xcenter"], 0.0, ccfg["zcenter"])) - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = cam
    return cam


def configure_render(out_path, width=FRAME_WIDTH, height=FRAME_HEIGHT):
    scene = bpy.context.scene
    rcfg = STYLE["render"]
    scene.render.engine = rcfg["engine"]
    if rcfg["engine"] == "BLENDER_WORKBENCH":
        scene.display.shading.light = "FLAT"
        scene.display.shading.color_type = "MATERIAL"
        scene.display.shading.show_shadows = False
        scene.display.shading.show_cavity = False
        scene.display.render_aa = "5"
    elif hasattr(scene, "eevee") and hasattr(scene.eevee, "taa_render_samples"):
        scene.eevee.taa_render_samples = rcfg["samples"]
    scene.render.resolution_x = width
    scene.render.resolution_y = height
    scene.render.resolution_percentage = rcfg["resolution_percentage"]
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    scene.render.film_transparent = True
    scene.render.filepath = out_path
    scene.use_nodes = False
    try:
        scene.view_settings.view_transform = rcfg["view_transform"]
        scene.view_settings.look = rcfg["look"]
        scene.view_settings.exposure = 0.15
        scene.view_settings.gamma = 1.0
    except (TypeError, ValueError):
        pass


def build_gatekeeper_core_frame(frame_idx):
    """Cyan vertical keyhole iris clamped by magenta gate armor."""
    cfg = STYLE["pulse"]["gatekeeper"]
    phase, pulse = pulse_frame(frame_idx)
    shell = cfg["shell_scale"] + cfg["shell_amp"] * pulse
    iris = cfg["iris_min"] + cfg["iris_amp"] * pulse
    glow = cfg["emission_min"] + cfg["emission_amp"] * pulse

    dark = emission_material("GkDark", "outline", 0.8)
    steel = emission_material("GkSteel", "steel_dark", 1.0)
    steel_hi = emission_material("GkSteelHi", "steel_light", 1.1)
    magenta = emission_material("GkMagenta", "magenta", 1.8)
    cyan = emission_material("GkCyan", "cyan", glow)
    cyan_hot = emission_material("GkCyanHot", "cyan_hot", glow * 1.15)
    white = emission_material("GkWhite", "white", 2.8 + 2.2 * pulse)

    # Armored octagonal lock housing and inset face plate.
    disk_xz("GkOuterHousing", 1.00 * shell, 0.22, dark, (0.0, 0.16, 0.0), segments=8, x_scale=0.86, z_scale=0.96, rot=math.pi / 8.0)
    disk_xz("GkSteelFace", 0.86 * shell, 0.18, steel, (0.0, 0.02, 0.0), segments=8, x_scale=0.82, z_scale=0.92, rot=math.pi / 8.0)

    # Magenta gate clamps at the cardinal points; their tiny rotation implies machinery.
    clamp_rot = math.pi / 4.0 + 0.05 * math.sin(phase)
    for i, (x, z, sx, sz) in enumerate((
        (0.0, 0.76, 0.34, 0.16),
        (0.0, -0.76, 0.34, 0.16),
        (-0.67, 0.0, 0.16, 0.32),
        (0.67, 0.0, 0.16, 0.32),
    )):
        disk_xz(f"GkGateClamp_{i}", 0.24, 0.14, magenta, (x * shell, -0.10, z * shell), segments=4, x_scale=sx / 0.24, z_scale=sz / 0.24, rot=clamp_rot)

    # Electric cyan keyhole iris: tall, narrow, and unmistakably a lock.
    disk_xz("GkCyanIris", 0.69 * iris, 0.13, cyan, (0.0, -0.22, 0.0), segments=36, x_scale=0.40, z_scale=0.94)
    disk_xz("GkIrisHotRim", 0.53 * iris, 0.11, cyan_hot, (0.0, -0.31, 0.0), segments=32, x_scale=0.34, z_scale=0.92)
    disk_xz("GkWhiteKeyhole", 0.47 * iris, 0.09, white, (0.0, -0.40, 0.0), segments=28, x_scale=0.19 + 0.08 * pulse, z_scale=0.84)

    # Dark shutter lips make the opening visibly widen as the pulse peaks.
    shutter_dx = 0.095 + 0.10 * pulse
    prism_xz("GkShutterL", [(-0.22, 0.26), (-0.04, 0.13), (-0.04, -0.13), (-0.22, -0.26)], 0.07, dark, (-shutter_dx, -0.49, 0.0))
    prism_xz("GkShutterR", [(0.22, 0.26), (0.04, 0.13), (0.04, -0.13), (0.22, -0.26)], 0.07, dark, (shutter_dx, -0.49, 0.0))

    radial_bolts("GkBolt", 4, 0.72, 0.060, steel_hi, -0.20, rot=math.pi / 4.0, x_scale=0.86, z_scale=0.96)


def build_dreadnought_core_frame(frame_idx):
    """Amber circular reactor in a red armored gear housing."""
    cfg = STYLE["pulse"]["dreadnought"]
    phase, pulse = pulse_frame(frame_idx)
    shell = cfg["shell_scale"] + cfg["shell_amp"] * pulse
    reactor = cfg["reactor_min"] + cfg["reactor_amp"] * pulse
    glow = cfg["emission_min"] + cfg["emission_amp"] * pulse
    vent_rot = math.tau * frame_idx / (FRAME_COUNT * 3.0)

    dark = emission_material("DnDark", "outline", 0.8)
    steel = emission_material("DnSteel", "steel", 1.0)
    steel_hi = emission_material("DnSteelHi", "steel_light", 1.15)
    red = emission_material("DnRedArmor", "red_armor", 1.0)
    amber = emission_material("DnAmber", "amber", glow)
    amber_hot = emission_material("DnAmberHot", "amber_hot", glow * 1.15)
    white = emission_material("DnWhite", "white", 2.8 + 2.3 * pulse)

    gear_xz("DnArmoredGear", 1.00 * shell, 0.83 * shell, 8, vent_rot * 0.35, 0.23, red, (0.0, 0.16, 0.0))
    torus_xz("DnOuterSteelRing", 0.77 * shell, 0.095, steel_hi, (0.0, -0.01, 0.0))
    disk_xz("DnSocket", 0.71 * shell, 0.16, dark, (0.0, 0.03, 0.0), segments=40)
    disk_xz("DnAmberReactor", 0.63 * reactor, 0.13, amber, (0.0, -0.18, 0.0), segments=40)

    # Rotating three-arm pressure fan, kept behind the incandescent center.
    star_xz("DnPressureFan", 0.49 * reactor, 0.18 * reactor, 3, vent_rot, 0.10, dark, (0.0, -0.30, 0.0), x_scale=1.0, z_scale=1.0)
    disk_xz("DnHotReactor", 0.37 * reactor, 0.10, amber_hot, (0.0, -0.40, 0.0), segments=32)
    sphere_xz("DnWhiteHotCenter", (0.0, -0.51, 0.0), (0.20 + 0.06 * pulse, 0.07, 0.20 + 0.06 * pulse), white)

    radial_bolts("DnRivet", 8, 0.84, 0.048, steel, -0.13, rot=math.pi / 8.0)


def build_seraph_engine_core_frame(frame_idx):
    """Blue-white celestial star inside a fine golden seraph halo."""
    cfg = STYLE["pulse"]["seraph_engine"]
    phase, pulse = pulse_frame(frame_idx)
    shell = cfg["shell_scale"] + cfg["shell_amp"] * pulse
    star_scale = cfg["star_min"] + cfg["star_amp"] * pulse
    glow = cfg["emission_min"] + cfg["emission_amp"] * pulse
    halo_rot = math.pi / 8.0 + 0.04 * math.sin(phase)

    dark = emission_material("SeDark", "outline", 0.8)
    steel = emission_material("SeSteel", "steel_dark", 1.0)
    gold = emission_material("SeGold", "gold", 1.8 + 0.8 * pulse)
    blue = emission_material("SeSeraphBlue", "seraph_blue", glow)
    cyan_hot = emission_material("SeCyanHot", "cyan_hot", glow * 1.12)
    white = emission_material("SeWhite", "white", 3.0 + 2.4 * pulse)

    # Thin celestial halo and a small armored backing disk.
    disk_xz("SeBacking", 0.86 * shell, 0.16, dark, (0.0, 0.13, 0.0), segments=12, rot=math.pi / 12.0)
    torus_xz("SeGoldenHalo", 0.82 * shell, 0.065, gold, (0.0, -0.02, 0.0), major_segments=48, minor_segments=8)
    torus_xz("SeInnerHalo", 0.61 * shell, 0.035, gold, (0.0, -0.11, 0.0), major_segments=40, minor_segments=6)

    # Eight-point radiant star: long cardinal rays and shorter diagonal rays.
    star_xz("SeRadiantStar", 0.92 * star_scale, 0.34 * star_scale, 8, halo_rot, 0.12, blue, (0.0, -0.24, 0.0))
    star_xz("SeInnerStar", 0.53 * star_scale, 0.25 * star_scale, 4, math.pi / 4.0, 0.10, cyan_hot, (0.0, -0.34, 0.0))

    # Incandescent vertical seraph pupil, brighter than every surrounding part.
    disk_xz("SeWhitePupil", 0.43 * star_scale, 0.09, white, (0.0, -0.46, 0.0), segments=32, x_scale=0.40, z_scale=0.88)
    sphere_xz("SePupilHeart", (0.0, -0.56, 0.0), (0.12 + 0.04 * pulse, 0.055, 0.22 + 0.06 * pulse), white)

    # Small lower steel keel evokes the engine casing without hiding the star.
    prism_xz("SeEngineKeel", [(-0.24, -0.52), (0.24, -0.52), (0.13, -0.84), (-0.13, -0.84)], 0.10, steel, (0.0, -0.08, 0.0))


def build_hive_mother_core_frame(frame_idx):
    """Chartreuse organic egg-cell nucleus in a magenta brood membrane."""
    cfg = STYLE["pulse"]["hive_mother"]
    phase, pulse = pulse_frame(frame_idx)
    shell = cfg["shell_scale"] + cfg["shell_amp"] * pulse
    cell = cfg["cell_min"] + cfg["cell_amp"] * pulse
    glow = cfg["emission_min"] + cfg["emission_amp"] * pulse
    squirm = 0.035 * math.sin(phase)

    dark = emission_material("HmDark", "outline", 0.8)
    membrane_dark = emission_material("HmMembraneDark", "hive_dark", 1.0)
    membrane = emission_material("HmMembrane", "hive_membrane", 1.25)
    lime = emission_material("HmLime", "lime", glow)
    lime_hot = emission_material("HmLimeHot", "lime_hot", glow * 1.15)
    white = emission_material("HmWhite", "white", 2.7 + 2.1 * pulse)

    # Brood-sac membrane is tall and irregular, unlike the mechanical round cores.
    disk_xz("HmOuterSac", 0.94 * shell, 0.22, membrane_dark, (0.0, 0.14, 0.0), segments=18, x_scale=0.80, z_scale=0.98, rot=squirm)
    star_xz("HmMembraneClaws", 0.91 * shell, 0.72 * shell, 6, math.pi / 6.0 + squirm, 0.16, membrane, (0.0, 0.02, 0.0), x_scale=0.82, z_scale=0.98)
    torus_xz("HmMembraneLip", 0.68 * shell, 0.085, membrane, (0.0, -0.12, 0.0), x_scale=0.78, z_scale=0.96)

    # Egg-cell body and nested hot nucleus.
    disk_xz("HmEggCell", 0.62 * cell, 0.13, lime, (0.0, -0.25, 0.0), segments=36, x_scale=0.76, z_scale=0.94, rot=squirm)
    disk_xz("HmCellHot", 0.42 * cell, 0.11, lime_hot, (0.0, -0.36, 0.0), segments=32, x_scale=0.72, z_scale=0.90, rot=-squirm)

    # Three small embryo nuclei orbit subtly but deterministically around the hot center.
    for i in range(3):
        a = phase * 0.45 + math.tau * i / 3.0
        x = math.cos(a) * 0.16
        z = math.sin(a) * 0.20
        sphere_xz(f"HmEmbryo_{i}", (x, -0.46, z), (0.075, 0.045, 0.075), white if i == 0 else lime_hot, segments=12, rings=6)

    # Central white-hot yolk makes the weak point read at gameplay distance.
    sphere_xz("HmYolk", (0.0, -0.56, 0.0), (0.13 + 0.045 * pulse, 0.055, 0.19 + 0.055 * pulse), white)

    # Six tiny membrane pores reinforce the organic brood theme.
    radial_bolts("HmPore", 6, 0.73, 0.045, dark, -0.22, rot=math.pi / 6.0, x_scale=0.78, z_scale=0.96)


BUILDERS = {
    "boss_gatekeeper_core": build_gatekeeper_core_frame,
    "boss_dreadnought_core": build_dreadnought_core_frame,
    "boss_seraph_engine_core": build_seraph_engine_core_frame,
    "boss_hive_mother_core": build_hive_mother_core_frame,
}


def render_core_strip(key):
    """Build all six pulse cells side by side and render the 318x53 strip once.

    Batch-rendering the strip avoids paying Blender's fixed render-setup cost for
    every frame while keeping each 53x53 cell deterministic and exactly aligned.
    """
    builder = BUILDERS[key]
    cell_width = STYLE["camera"]["ortho_scale"]
    reset_scene()
    for frame_idx in range(FRAME_COUNT):
        before = set(bpy.context.scene.objects)
        builder(frame_idx)
        x_offset = (float(frame_idx) - (FRAME_COUNT - 1) * 0.5) * cell_width
        for obj in bpy.context.scene.objects:
            if obj not in before and obj.type in {"MESH", "CURVE"}:
                obj.location.x += x_offset

    with tempfile.TemporaryDirectory(prefix=key + "_") as tmp_dir:
        strip_path = os.path.join(tmp_dir, "strip.png")
        add_ortho_camera(scale_multiplier=float(FRAME_COUNT))
        configure_render(strip_path, width=STRIP_SIZE[0], height=STRIP_SIZE[1])
        bpy.ops.render.render(write_still=True)
        strip = extras_build.image_array(strip_path)

    path = output_path(key)
    extras_build.write_image(path, strip)
    print(f"[boss-cores-ore] rendered {key} ({STRIP_SIZE[0]}x{STRIP_SIZE[1]}) -> {path}", flush=True)
    return strip


def crop_boss_eye(boss_arr, eye_xy, crop_size):
    """Square crop centered on eye_xy, using bottom-up Blender image rows."""
    bh, bw, _ = boss_arr.shape
    cx, cy = eye_xy
    half = crop_size // 2
    out = np.zeros((crop_size, crop_size, 4), dtype=np.float32)
    src_x0 = cx - half
    src_y0 = cy - half
    dst_x0 = max(0, -src_x0)
    dst_y0 = max(0, -src_y0)
    sx0 = max(0, src_x0)
    sy0 = max(0, src_y0)
    copy_w = min(crop_size - dst_x0, bw - sx0)
    copy_h = min(crop_size - dst_y0, bh - sy0)
    if copy_w > 0 and copy_h > 0:
        out[dst_y0:dst_y0 + copy_h, dst_x0:dst_x0 + copy_w, :] = boss_arr[
            sy0:sy0 + copy_h,
            sx0:sx0 + copy_w,
            :,
        ]
    return out


def build_contact_sheet(strips):
    """Assemble the four-section contact sheet at 1x and 3x over boss crops."""
    cfg = STYLE["contact_sheet"]
    width, height = cfg["size"]
    mx = cfg["margin_x"]
    my = cfg["margin_y"]
    sec_gap = cfg["section_gap"]
    t1 = cfg["tile_1x_size"]
    g1 = cfg["tile_1x_gap"]
    t3 = cfg["tile_3x_size"]
    g3 = cfg["tile_3x_gap"]
    s3 = cfg["scale_3x"]

    canvas = np.zeros((height, width, 4), dtype=np.float32)
    t = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    bottom = np.array(hex_to_srgb_rgb("sheet_bottom"), dtype=np.float32)
    top = np.array(hex_to_srgb_rgb("sheet_top"), dtype=np.float32)
    canvas[..., :3] = bottom * (1.0 - t) + top * t
    canvas[..., 3] = 1.0
    grid = np.array(hex_to_srgb_rgb("sheet_grid"), dtype=np.float32) * 0.35
    for y in range(28, height - 16, 42):
        canvas[y:y + 1, :, :3] = np.clip(canvas[y:y + 1, :, :3] + grid, 0.0, 1.0)

    trim_keys = ("cyan", "amber", "seraph_blue", "lime")
    keys_order = tuple(ASSETS.keys())
    section_h = (height - 2 * my - sec_gap * (len(keys_order) - 1)) // len(keys_order)

    # Bottom-up canvas coordinates: first key receives the top section.
    for sec_idx, key in enumerate(keys_order):
        meta = ASSETS[key]
        strip = strips[key]
        boss_path = os.path.join(SCRIPT_DIR, meta["boss_sprite"])
        boss_arr = extras_build.image_array(boss_path)
        bh = boss_arr.shape[0]
        eye_x, eye_y_top = meta["boss_eye_px"]
        eye_xy_bu = (eye_x, bh - 1 - eye_y_top)

        crop_1x = crop_boss_eye(boss_arr, eye_xy_bu, t1)
        crop_src_size = int(round(t3 / float(s3)))
        crop_3x_src = crop_boss_eye(boss_arr, eye_xy_bu, crop_src_size)
        crop_3x = extras_build.resize_nearest(crop_3x_src, t3, t3)

        sec_y0 = height - my - (sec_idx + 1) * section_h - sec_idx * sec_gap
        sec_y1 = sec_y0 + section_h
        trim = np.array(hex_to_srgb_rgb(trim_keys[sec_idx]), dtype=np.float32)
        extras_build.draw_rect(canvas, mx - 8, sec_y0, width - mx + 8, sec_y1, (0.015, 0.022, 0.038, 0.72))
        canvas[sec_y1 - 3:sec_y1, mx - 8:width - mx + 8, :3] = trim
        canvas[sec_y0:sec_y0 + 2, mx - 8:width - mx + 8, :3] = trim * 0.55

        # Top row: each 53x53 frame at 1x over a crop of the matching boss.
        row1_y = sec_y1 - 12 - t1
        for frame_idx in range(FRAME_COUNT):
            frame = strip[:, frame_idx * FRAME_WIDTH:(frame_idx + 1) * FRAME_WIDTH, :]
            tx = mx + frame_idx * (t1 + g1)
            extras_build.draw_rect(canvas, tx - 2, row1_y - 2, tx + t1 + 2, row1_y + t1 + 2, (0.0, 0.0, 0.0, 0.55))
            extras_build.composite(canvas, crop_1x, tx, row1_y)
            ox = tx + (t1 - FRAME_WIDTH) // 2
            oy = row1_y + (t1 - FRAME_HEIGHT) // 2
            extras_build.composite(canvas, frame, ox, oy)

        # Raw strip preview at 1x to the right of the per-frame 1x tiles.
        raw_x = width - mx - STRIP_SIZE[0] - 4
        raw_y = row1_y + (t1 - FRAME_HEIGHT) // 2
        extras_build.draw_rect(canvas, raw_x - 4, raw_y - 4, raw_x + STRIP_SIZE[0] + 4, raw_y + STRIP_SIZE[1] + 4, (0.0, 0.0, 0.0, 0.62))
        extras_build.composite(canvas, strip, raw_x, raw_y)

        # Bottom row: every frame at 3x over a 3x crop of the matching boss.
        row3_y = sec_y0 + 12
        total_w = FRAME_COUNT * t3 + (FRAME_COUNT - 1) * g3
        start_x = (width - total_w) // 2
        f3_w = FRAME_WIDTH * s3
        f3_h = FRAME_HEIGHT * s3
        for frame_idx in range(FRAME_COUNT):
            frame = strip[:, frame_idx * FRAME_WIDTH:(frame_idx + 1) * FRAME_WIDTH, :]
            frame_3x = extras_build.resize_nearest(frame, f3_w, f3_h)
            tx = start_x + frame_idx * (t3 + g3)
            extras_build.draw_rect(canvas, tx - 2, row3_y - 2, tx + t3 + 2, row3_y + t3 + 2, (0.0, 0.0, 0.0, 0.62))
            extras_build.composite(canvas, crop_3x, tx, row3_y)
            ox = tx + (t3 - f3_w) // 2
            oy = row3_y + (t3 - f3_h) // 2
            extras_build.composite(canvas, frame_3x, ox, oy)

    extras_build.write_image(contact_path(), canvas)
    print(f"[boss-cores-ore] wrote contact sheet -> {contact_path()}", flush=True)


def main():
    started = time.monotonic()
    os.makedirs(LEVEL1_EXTRAS_OUT, exist_ok=True)
    os.makedirs(LEVEL2_OUT, exist_ok=True)
    strips = {}
    for key in ASSETS:
        strips[key] = render_core_strip(key)
    build_contact_sheet(strips)
    print(f"[boss-cores-ore] complete in {time.monotonic() - started:.2f}s", flush=True)


if __name__ == "__main__":
    main()
