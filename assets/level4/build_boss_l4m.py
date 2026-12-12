"""Procedural Level 4 toon boss 'Windup Giant' (ART-BOS-L4M).

Builds:
  - assets/level4/boss_windup_giant.png (280x250, RGBA 8-bit, facing +X):
      Giant cartoon windup robot in flat-shaded TOON cel style with heavy
      black ink outlines, saturated hot pink / sunny yellow / cyan / violet
      fills, subtle comic halftone dots in shadow bands, a giant spinning
      windup key on its back (-X) with clear loop holes, an exposed
      interlocking clockwork gear on its torso, and a forward-facing (+X)
      cartoon cannon arm and expressive visor head.
  - assets/level1/extras/boss_windup_giant.png (280x250, RGBA 8-bit, facing +X):
      Exact copy of the Windup Giant sprite so the `boss_windup_giant` key
      resolves cleanly in `neon_synthwave` as well as Level 4.
  - assets/level4/boss_l4m_contact.png (1152x620, RGBA 8-bit):
      Contact sheet showing `boss_windup_giant.png` at 1x (280x250) and
      2x (560x500) scale.

Imports shared palette and image helpers from
`assets/level1/_shared/neon_style.py` and `assets/level1/extras/build.py`
without modifying them.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level4/build_boss_l4m.py
"""
import copy
import math
import os
import shutil
import sys
import time

import bpy
import numpy as np
from mathutils import Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, "..", ".."))
L1_SHARED_DIR = os.path.join(REPO_ROOT, "assets", "level1", "_shared")
L1_EXTRAS_DIR = os.path.join(REPO_ROOT, "assets", "level1", "extras")
for path in (L1_SHARED_DIR, L1_EXTRAS_DIR):
    if path not in sys.path:
        sys.path.insert(0, path)

import build as extras_build  # noqa: E402
import neon_style  # noqa: E402

SEED = 4041
AREA = "level4_boss_l4m"

LEVEL4_OUT = os.environ.get("LEVEL4_OUT") or SCRIPT_DIR
LEVEL1_EXTRAS_OUT = os.environ.get("LEVEL1_EXTRAS_OUT") or L1_EXTRAS_DIR

ASSETS = {
    "boss_windup_giant": {"kind": "sprite", "size": (280, 250)},
}

# Data-driven style, palette, shading, outline, halftone, and geometry parameters.
STYLE = {
    "palette": {
        "ink": "#141022",
        "hot_pink": "#ff2e88",
        "hot_pink_deep": "#b0125c",
        "sunny_yellow": "#ffd92e",
        "sunny_gold": "#f59e0b",
        "cyan": "#00e5ff",
        "cyan_deep": "#0088cc",
        "violet": "#7c3aed",
        "violet_deep": "#4c1d95",
        "visor_dark": "#1b1433",
        "eye_glow": "#7ef9ff",
        "white": "#fffdf2",
        "flame_outer": "#ff4d94",
        "flame_inner": "#fff066",
        "sheet_bg_bot": "#1c1538",
        "sheet_bg_top": "#312463",
        "sheet_grid": "#43347d",
    },
    "neon": copy.deepcopy(neon_style.STYLE),
    "tones": {
        "shadow_pos": 0.00,
        "mid_pos": 0.34,
        "high_pos": 0.86,
        "shadow_factor": 0.50,
        "mid_factor": 1.00,
        "high_factor": 1.12,
    },
    "materials": {
        "roughness": 0.80,
        "metallic": 0.0,
        "specular": 0.14,
    },
    "outline": {
        "mesh_thickness": 0.052,
        "outer_radius_px": 4,
        "alpha_low": 0.12,
        "alpha_high": 0.48,
    },
    "halftone": {
        "pitch_px": 5.5,
        "dot_radius": 0.34,
        "luma_min": 0.08,
        "luma_max": 0.44,
        "strength": 0.32,
        "angle_deg": 35.0,
    },
    "lighting": {
        "key_loc": (-4.8, -7.2, 6.2),
        "key_energy": 880.0,
        "fill_loc": (4.2, -5.0, -3.2),
        "fill_energy": 210.0,
        "world_strength": 0.22,
    },
    "render": {
        "engine": "BLENDER_EEVEE_NEXT",
        "samples": 8,
        "resolution_percentage": 100,
        "view_transform": "Standard",
        "look": "None",
    },
    "camera": {
        "distance": 22.0,
        "frame_width": 5.75,
        "margin": 1.05,
        "xcenter": -0.16,
        "zcenter": -0.04,
    },
    "geometry": {
        # Torso & chest proportions
        "torso_loc": (0.14, 0.08, -0.14),
        "torso_scale": (0.98, 0.78, 1.08),
        "chest_plate_loc": (0.18, -0.04, 0.34),
        "chest_plate_scale": (1.06, 0.82, 0.56),
        "waist_loc": (0.12, 0.04, -0.92),
        "waist_radius": 0.88,
        "waist_depth": 0.30,
        # Head & visor facing +X
        "head_loc": (0.34, -0.02, 1.18),
        "head_scale": (0.76, 0.68, 0.62),
        "antenna_base": (0.16, 0.00, 1.72),
        "antenna_ball": (0.04, 0.00, 2.02),
        # Main exposed 8-tooth clockwork gear on torso side (-Y camera side)
        "main_gear_loc": (0.04, -0.86, -0.16),
        "main_gear_teeth": 8,
        "main_gear_r_inner": 0.50,
        "main_gear_r_outer": 0.74,
        "main_gear_depth": 0.24,
        "main_gear_phase": 0.22,
        # Secondary interlocking 6-tooth cyan gear on upper shoulder
        "sub_gear_loc": (-0.64, -0.76, 0.52),
        "sub_gear_teeth": 6,
        "sub_gear_r_inner": 0.30,
        "sub_gear_r_outer": 0.46,
        "sub_gear_depth": 0.20,
        "sub_gear_phase": 0.48,
        # Giant spinning windup key on back (-X)
        "key_socket_x": -0.84,
        "key_shaft_x": -1.30,
        "key_shaft_len": 0.96,
        "key_shaft_rad": 0.135,
        "key_z": 0.04,
        "key_loop_x": -1.86,
        "key_loop_z_offset": 0.50,
        "key_loop_major": 0.46,
        "key_loop_minor": 0.135,
        "key_tilt_x_deg": 14.0,
        # Forward-facing (+X) cartoon cannon arm
        "shoulder_loc": (0.82, -0.34, 0.38),
        "shoulder_scale": (0.44, 0.42, 0.44),
        "arm_seg_locs": (
            (1.16, -0.38, 0.16),
            (1.44, -0.38, 0.12),
        ),
        "cannon_loc": (1.84, -0.38, 0.12),
        "cannon_len": 0.76,
        "cannon_r_back": 0.27,
        "cannon_r_front": 0.38,
        # Lower bouncy hover-boots
        "boot_rear_loc": (-0.34, 0.08, -1.48),
        "boot_front_loc": (0.64, -0.08, -1.46),
    },
    "contact_sheet": {
        "size": (1152, 620),
        "margin": 44,
        "panel_gap": 28,
        "left_panel_width": 368,
    },
}


def srgb_channel(val_255):
    v = val_255 / 255.0
    return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4


def hex_to_linear_rgba(key_or_hex):
    raw = STYLE["palette"].get(key_or_hex, key_or_hex).lstrip("#")
    return tuple(srgb_channel(int(raw[i : i + 2], 16)) for i in (0, 2, 4)) + (1.0,)


def hex_to_srgb_rgb(key_or_hex):
    raw = STYLE["palette"].get(key_or_hex, key_or_hex).lstrip("#")
    return tuple(int(raw[i : i + 2], 16) / 255.0 for i in (0, 2, 4))


def shade_rgba(color, factor):
    if factor <= 1.0:
        return tuple(c * factor for c in color[:3]) + (1.0,)
    t = min(1.0, (factor - 1.0) / 0.35)
    return tuple(c + (1.0 - c) * t for c in color[:3]) + (1.0,)


def level4_path():
    return os.path.join(LEVEL4_OUT, "boss_windup_giant.png")


def extras_path():
    return os.path.join(LEVEL1_EXTRAS_OUT, "boss_windup_giant.png")


def contact_path():
    return os.path.join(LEVEL4_OUT, "boss_l4m_contact.png")


def reset_scene():
    scene = bpy.context.scene
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for datablocks in (
        bpy.data.meshes,
        bpy.data.curves,
        bpy.data.cameras,
        bpy.data.lights,
        bpy.data.materials,
    ):
        for block in list(datablocks):
            datablocks.remove(block)
    scene.camera = None
    world = bpy.data.worlds.new("ToonWorld") if not bpy.data.worlds else bpy.data.worlds[0]
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = hex_to_linear_rgba("white")
        bg.inputs["Strength"].default_value = STYLE["lighting"]["world_strength"]
    return scene


def make_toon_material(name, color_key):
    """3-band flat cel-shaded material using Eevee Shader-to-RGB + CONSTANT ramp."""
    base = hex_to_linear_rgba(color_key)
    tones = STYLE["tones"]
    mcfg = STYLE["materials"]

    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()

    out = nodes.new("ShaderNodeOutputMaterial")
    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    s2rgb = nodes.new("ShaderNodeShaderToRGB")
    ramp = nodes.new("ShaderNodeValToRGB")

    bsdf.inputs["Base Color"].default_value = (1.0, 1.0, 1.0, 1.0)
    bsdf.inputs["Roughness"].default_value = mcfg["roughness"]
    bsdf.inputs["Metallic"].default_value = mcfg["metallic"]
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = mcfg["specular"]

    cr = ramp.color_ramp
    cr.interpolation = "CONSTANT"
    cr.elements.remove(cr.elements[1])
    e0 = cr.elements[0]
    e0.position = tones["shadow_pos"]
    e0.color = shade_rgba(base, tones["shadow_factor"])
    e1 = cr.elements.new(tones["mid_pos"])
    e1.color = shade_rgba(base, tones["mid_factor"])
    e2 = cr.elements.new(tones["high_pos"])
    e2.color = shade_rgba(base, tones["high_factor"])

    links.new(bsdf.outputs["BSDF"], s2rgb.inputs["Shader"])
    links.new(s2rgb.outputs["Color"], ramp.inputs["Fac"])
    links.new(ramp.outputs["Color"], out.inputs["Surface"])
    return mat


def make_emission_material(name, color_key, strength=1.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    emit = nodes.new("ShaderNodeEmission")
    emit.inputs["Color"].default_value = hex_to_linear_rgba(color_key)
    emit.inputs["Strength"].default_value = strength
    links.new(emit.outputs["Emission"], out.inputs["Surface"])
    return mat


def build_materials():
    ink = make_emission_material("toon_ink", "ink", 1.0)
    if hasattr(ink, "use_backface_culling"):
        ink.use_backface_culling = True
    return {
        "ink": ink,
        "ink_solid": make_emission_material("toon_ink_solid", "ink", 1.0),
        "hot_pink": make_toon_material("toon_hot_pink", "hot_pink"),
        "hot_pink_deep": make_toon_material("toon_hot_pink_deep", "hot_pink_deep"),
        "sunny_yellow": make_toon_material("toon_sunny_yellow", "sunny_yellow"),
        "sunny_gold": make_toon_material("toon_sunny_gold", "sunny_gold"),
        "cyan": make_toon_material("toon_cyan", "cyan"),
        "cyan_deep": make_toon_material("toon_cyan_deep", "cyan_deep"),
        "violet": make_toon_material("toon_violet", "violet"),
        "violet_deep": make_toon_material("toon_violet_deep", "violet_deep"),
        "visor_dark": make_emission_material("toon_visor_dark", "visor_dark", 1.0),
        "eye_glow": make_emission_material("toon_eye_glow", "eye_glow", 1.35),
        "white": make_emission_material("toon_white", "white", 1.15),
        "flame_outer": make_emission_material("toon_flame_outer", "flame_outer", 1.25),
        "flame_inner": make_emission_material("toon_flame_inner", "flame_inner", 1.35),
    }


def _apply_scale(obj):
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.select_set(False)


def _finish(obj, mat, ink_mat, outline=True, thickness=None, smooth=True):
    if obj.type == "MESH":
        for poly in obj.data.polygons:
            poly.use_smooth = smooth
        obj.data.materials.clear()
        obj.data.materials.append(mat)
        if outline:
            obj.data.materials.append(ink_mat)
            mod = obj.modifiers.new("InkHull", "SOLIDIFY")
            mod.thickness = -abs(
                thickness if thickness is not None else STYLE["outline"]["mesh_thickness"]
            )
            mod.offset = 0.0
            mod.use_flip_normals = True
            mod.material_offset = 1
            mod.use_even_offset = True
    return obj


def _sphere(name, loc, scale, mat, ink_mat, outline=True, thickness=None, segments=28, rings=16):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=rings, location=loc)
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    _apply_scale(obj)
    return _finish(obj, mat, ink_mat, outline=outline, thickness=thickness, smooth=True)


def _cylinder(
    name,
    loc,
    radius,
    depth,
    mat,
    ink_mat,
    axis="Y",
    vertices=28,
    outline=True,
    thickness=None,
    rotation=None,
):
    if rotation is None:
        if axis == "Y":
            rotation = (math.pi * 0.5, 0.0, 0.0)
        elif axis == "X":
            rotation = (0.0, math.pi * 0.5, 0.0)
        else:
            rotation = (0.0, 0.0, 0.0)
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=vertices, radius=radius, depth=depth, location=loc, rotation=rotation
    )
    obj = bpy.context.object
    obj.name = name
    return _finish(obj, mat, ink_mat, outline=outline, thickness=thickness, smooth=True)


def _cone(
    name,
    loc,
    r1,
    r2,
    depth,
    mat,
    ink_mat,
    rotation=(0.0, math.pi * 0.5, 0.0),
    vertices=28,
    outline=True,
    thickness=None,
):
    bpy.ops.mesh.primitive_cone_add(
        vertices=vertices, radius1=r1, radius2=r2, depth=depth, location=loc, rotation=rotation
    )
    obj = bpy.context.object
    obj.name = name
    return _finish(obj, mat, ink_mat, outline=outline, thickness=thickness, smooth=True)


def _torus(
    name,
    loc,
    major_r,
    minor_r,
    mat,
    ink_mat,
    rotation=(math.pi * 0.5, 0.0, 0.0),
    major_seg=32,
    minor_seg=14,
    outline=True,
    thickness=None,
):
    bpy.ops.mesh.primitive_torus_add(
        location=loc,
        rotation=rotation,
        major_radius=major_r,
        minor_radius=minor_r,
        major_segments=major_seg,
        minor_segments=minor_seg,
    )
    obj = bpy.context.object
    obj.name = name
    return _finish(obj, mat, ink_mat, outline=outline, thickness=thickness, smooth=True)


def _prism_xz(name, pts_xz, depth, mat, ink_mat, loc=(0.0, 0.0, 0.0), outline=True, thickness=None):
    """Build an extruded polygon in the XZ plane centered at `loc`."""
    pts = [(float(x), float(z)) for x, z in pts_xz]
    area = (
        sum(
            pts[i][0] * pts[(i + 1) % len(pts)][1] - pts[(i + 1) % len(pts)][0] * pts[i][1]
            for i in range(len(pts))
        )
        * 0.5
    )
    if area < 0.0:
        pts.reverse()
    n = len(pts)
    yf, yb = -depth * 0.5, depth * 0.5
    verts = [(x, yf, z) for x, z in pts] + [(x, yb, z) for x, z in pts]
    faces = [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))]
    for i in range(n):
        j = (i + 1) % n
        faces.append((i, j, n + j, n + i))
    mesh = bpy.data.meshes.new(name + "Mesh")
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = loc
    bpy.context.collection.objects.link(obj)
    return _finish(obj, mat, ink_mat, outline=outline, thickness=thickness, smooth=False)


def _build_gear(
    name,
    loc,
    num_teeth,
    r_inner,
    r_outer,
    depth,
    phase,
    body_mat,
    hub_mat,
    bolt_mat,
    ink_mat,
):
    """Build a chunky cartoon toothed clockwork gear facing the camera (-Y)."""
    pts = []
    step = (2.0 * math.pi) / float(num_teeth)
    for i in range(num_teeth):
        a0 = phase + i * step
        a1 = a0 + step * 0.16
        a2 = a0 + step * 0.24
        a3 = a0 + step * 0.58
        a4 = a0 + step * 0.66
        pts.append((r_inner * math.cos(a1), r_inner * math.sin(a1)))
        pts.append((r_outer * math.cos(a2), r_outer * math.sin(a2)))
        pts.append((r_outer * math.cos(a3), r_outer * math.sin(a3)))
        pts.append((r_inner * math.cos(a4), r_inner * math.sin(a4)))

    _prism_xz(name + "_Body", pts, depth, body_mat, ink_mat, loc=loc, outline=True, thickness=0.048)

    # Recessed dark ink ring + contrasting hub + bright center axle bolt
    cx, cy, cz = loc
    _cylinder(
        name + "_InnerRing",
        (cx, cy - depth * 0.42, cz),
        r_inner * 0.68,
        0.08,
        ink_mat,
        ink_mat,
        axis="Y",
        vertices=24,
        outline=False,
    )
    _cylinder(
        name + "_Hub",
        (cx, cy - depth * 0.54, cz),
        r_inner * 0.48,
        0.12,
        hub_mat,
        ink_mat,
        axis="Y",
        vertices=24,
        outline=True,
        thickness=0.036,
    )
    _sphere(
        name + "_AxleBolt",
        (cx, cy - depth * 0.66, cz),
        (r_inner * 0.22, 0.10, r_inner * 0.22),
        bolt_mat,
        ink_mat,
        outline=True,
        thickness=0.028,
        segments=20,
        rings=12,
    )


def _arc_swoosh(name, center, radius, thickness, a_start, a_end, mat, ink_mat, y_pos=-0.10, steps=10):
    """Build a crisp tapered comic motion-arc swoosh in XZ plane."""
    cx, cz = center
    outer_pts = []
    inner_pts = []
    for i in range(steps + 1):
        t = i / float(steps)
        ang = a_start + (a_end - a_start) * t
        taper = math.sin(math.pi * t)
        w = thickness * (0.15 + 0.85 * taper)
        ca, sa = math.cos(ang), math.sin(ang)
        outer_pts.append((cx + (radius + w) * ca, cz + (radius + w) * sa))
        inner_pts.append((cx + (radius - w) * ca, cz + (radius - w) * sa))
    pts = outer_pts + list(reversed(inner_pts))
    return _prism_xz(name, pts, 0.10, mat, ink_mat, loc=(0.0, y_pos, 0.0), outline=True, thickness=0.036)


def build_windup_giant_geometry(mats):
    """Construct the Windup Giant toon boss facing right (+X)."""
    geo = STYLE["geometry"]
    ink = mats["ink"]

    # 1. Chunky bouncy robot torso (hot pink barrel + violet upper chest armor + cyan waist)
    _sphere(
        "TorsoCore",
        geo["torso_loc"],
        geo["torso_scale"],
        mats["hot_pink"],
        ink,
        outline=True,
        thickness=0.060,
    )
    _sphere(
        "ChestArmor",
        geo["chest_plate_loc"],
        geo["chest_plate_scale"],
        mats["violet"],
        ink,
        outline=True,
        thickness=0.056,
    )
    # Chunky collar ring connecting chest to head
    _cylinder(
        "NeckCollar",
        (0.28, 0.02, 0.78),
        0.54,
        0.22,
        mats["sunny_yellow"],
        ink,
        axis="Z",
        vertices=24,
        outline=True,
        thickness=0.044,
    )
    # Cyan waist belt & lower pelvis dome
    _cylinder(
        "WaistBelt",
        geo["waist_loc"],
        geo["waist_radius"],
        geo["waist_depth"],
        mats["cyan"],
        ink,
        axis="Z",
        vertices=28,
        outline=True,
        thickness=0.052,
    )
    # Yellow belt buckle on front-right (+X)
    _sphere(
        "BeltBuckle",
        (0.72, -0.58, -0.92),
        (0.22, 0.16, 0.18),
        mats["sunny_yellow"],
        ink,
        outline=True,
        thickness=0.036,
    )

    # 2. Expressive cartoon robot head facing right (+X)
    hx, hy, hz = geo["head_loc"]
    _sphere(
        "HeadDome",
        (hx, hy, hz),
        geo["head_scale"],
        mats["violet"],
        ink,
        outline=True,
        thickness=0.056,
    )
    # Hot-pink Mohawk / crown crest fin sweeping back
    crest_pts = [
        (hx + 0.50, hz + 0.48),
        (hx + 0.08, hz + 0.80),
        (hx - 0.56, hz + 0.62),
        (hx - 0.32, hz + 0.30),
        (hx + 0.36, hz + 0.30),
    ]
    _prism_xz("HeadCrest", crest_pts, 0.28, mats["hot_pink"], ink, loc=(0.0, 0.0, 0.0), thickness=0.048)

    # Bouncy spring antenna + sunny yellow antenna orb on top
    ax, ay, az = geo["antenna_base"]
    bx, by, bz = geo["antenna_ball"]
    _cylinder(
        "AntennaStem",
        ((ax + bx) * 0.5, 0.0, (az + bz) * 0.5),
        0.075,
        0.40,
        mats["cyan"],
        ink,
        axis="Z",
        vertices=16,
        outline=True,
        thickness=0.034,
        rotation=(0.0, -0.28, 0.0),
    )
    _sphere(
        "AntennaBall",
        (bx, by, bz),
        (0.22, 0.22, 0.22),
        mats["sunny_yellow"],
        ink,
        outline=True,
        thickness=0.046,
    )

    # Dark ink visor plate facing +X with bright glowing cartoon eye & highlight
    _sphere(
        "VisorPlate",
        (hx + 0.42, -0.34, hz + 0.04),
        (0.46, 0.38, 0.30),
        mats["visor_dark"],
        ink,
        outline=True,
        thickness=0.042,
    )
    _sphere(
        "EyeOuter",
        (hx + 0.60, -0.58, hz + 0.08),
        (0.22, 0.14, 0.20),
        mats["eye_glow"],
        ink,
        outline=False,
    )
    _sphere(
        "EyeSpec",
        (hx + 0.66, -0.68, hz + 0.15),
        (0.085, 0.07, 0.085),
        mats["white"],
        ink,
        outline=False,
    )
    # Chunky cyan jaw / bumper jutting +X
    _sphere(
        "JawGuard",
        (hx + 0.44, -0.14, hz - 0.32),
        (0.46, 0.42, 0.22),
        mats["cyan"],
        ink,
        outline=True,
        thickness=0.046,
    )
    # Ear dial bolt on side of head
    _cylinder(
        "HeadEarDial",
        (hx - 0.18, -0.64, hz - 0.04),
        0.22,
        0.16,
        mats["sunny_yellow"],
        ink,
        axis="Y",
        vertices=20,
        outline=True,
        thickness=0.038,
    )

    # 3. Exposed interlocking clockwork gears on the robot's torso & upper shoulder
    _build_gear(
        "MainChestGear",
        geo["main_gear_loc"],
        geo["main_gear_teeth"],
        geo["main_gear_r_inner"],
        geo["main_gear_r_outer"],
        geo["main_gear_depth"],
        geo["main_gear_phase"],
        mats["sunny_yellow"],
        mats["violet"],
        mats["cyan"],
        ink,
    )
    _build_gear(
        "UpperSubGear",
        geo["sub_gear_loc"],
        geo["sub_gear_teeth"],
        geo["sub_gear_r_inner"],
        geo["sub_gear_r_outer"],
        geo["sub_gear_depth"],
        geo["sub_gear_phase"],
        mats["cyan"],
        mats["hot_pink"],
        mats["sunny_yellow"],
        ink,
    )

    # 4. Giant spinning windup key on its back (-X) with big clear loop holes
    kx_sock = geo["key_socket_x"]
    kz = geo["key_z"]
    # Socket collar on back of torso
    _cylinder(
        "KeySocket",
        (kx_sock, 0.02, kz),
        0.34,
        0.28,
        mats["violet"],
        ink,
        axis="X",
        vertices=24,
        outline=True,
        thickness=0.048,
    )
    # Thick golden windup key shaft protruding -X
    _cylinder(
        "KeyShaft",
        (geo["key_shaft_x"], 0.0, kz),
        geo["key_shaft_rad"],
        geo["key_shaft_len"],
        mats["sunny_yellow"],
        ink,
        axis="X",
        vertices=22,
        outline=True,
        thickness=0.046,
    )
    # Central hub knob connecting shaft to the twin bow loops
    _sphere(
        "KeyBowHub",
        (geo["key_loop_x"] + 0.22, 0.0, kz),
        (0.24, 0.22, 0.28),
        mats["sunny_gold"],
        ink,
        outline=True,
        thickness=0.046,
    )
    # Classic twin bow loops (upper and lower) with big clear negative-space holes
    tilt = math.radians(geo["key_tilt_x_deg"])
    for side, tag in ((1.0, "Top"), (-1.0, "Bot")):
        _torus(
            f"KeyLoop_{tag}",
            (geo["key_loop_x"], 0.0, kz + side * geo["key_loop_z_offset"]),
            geo["key_loop_major"],
            geo["key_loop_minor"],
            mats["sunny_yellow"],
            ink,
            rotation=(math.pi * 0.5 + tilt, 0.0, 0.0),
            major_seg=32,
            minor_seg=14,
            outline=True,
            thickness=0.048,
        )
    # Crisp cartoon spin-swoosh arcs above and below the windup key so it reads as SPINNING
    _arc_swoosh(
        "KeySpinArcTop",
        (geo["key_loop_x"] + 0.08, kz + 0.10),
        1.14,
        0.075,
        math.radians(108),
        math.radians(156),
        mats["cyan"],
        ink,
        y_pos=-0.18,
    )
    _arc_swoosh(
        "KeySpinArcBot",
        (geo["key_loop_x"] + 0.08, kz - 0.10),
        1.14,
        0.075,
        math.radians(204),
        math.radians(252),
        mats["white"],
        ink,
        y_pos=-0.18,
    )

    # 5. Forward-reaching (+X) cartoon cannon arm
    _sphere(
        "ShoulderPauldron",
        geo["shoulder_loc"],
        geo["shoulder_scale"],
        mats["violet"],
        ink,
        outline=True,
        thickness=0.052,
    )
    # Bouncy segmented hot-pink forearm spheres
    for idx, sloc in enumerate(geo["arm_seg_locs"]):
        _sphere(
            f"ArmSegment_{idx}",
            sloc,
            (0.24, 0.24, 0.24),
            mats["hot_pink"],
            ink,
            outline=True,
            thickness=0.044,
        )
    # Flared cartoon blunderbuss / cannon barrel pointing right (+X)
    cx, cy, cz = geo["cannon_loc"]
    _cone(
        "CannonBarrel",
        (cx, cy, cz),
        geo["cannon_r_back"],
        geo["cannon_r_front"],
        geo["cannon_len"],
        mats["cyan"],
        ink,
        rotation=(0.0, math.pi * 0.5, 0.0),
        vertices=26,
        outline=True,
        thickness=0.052,
    )
    # Sunny yellow flared muzzle collar ring at the front (+X)
    _torus(
        "CannonMuzzleRing",
        (cx + geo["cannon_len"] * 0.48, cy, cz),
        geo["cannon_r_front"] * 0.98,
        0.105,
        mats["sunny_yellow"],
        ink,
        rotation=(0.0, math.pi * 0.5, 0.0),
        major_seg=28,
        minor_seg=12,
        outline=True,
        thickness=0.042,
    )
    # Dark bore & glowing hot-pink energy charge peeking out the muzzle (+X)
    _cylinder(
        "CannonBore",
        (cx + geo["cannon_len"] * 0.46, cy, cz),
        geo["cannon_r_front"] * 0.72,
        0.12,
        mats["visor_dark"],
        ink,
        axis="X",
        vertices=20,
        outline=False,
    )
    _sphere(
        "CannonCoreGlow",
        (cx + geo["cannon_len"] * 0.56, cy - 0.04, cz),
        (0.18, 0.18, 0.18),
        mats["flame_inner"],
        ink,
        outline=False,
    )

    # 6. Chunky cartoon hover-boots & bouncy jet puffs at the bottom
    for tag, bloc, bcol in (
        ("Rear", geo["boot_rear_loc"], mats["violet"]),
        ("Front", geo["boot_front_loc"], mats["violet"]),
    ):
        bx, by, bz = bloc
        # Ankle joint
        _cylinder(
            f"Ankle_{tag}",
            (bx - 0.04, by, bz + 0.34),
            0.22,
            0.28,
            mats["hot_pink"],
            ink,
            axis="Z",
            vertices=18,
            outline=True,
            thickness=0.042,
        )
        # Bouncy rounded cartoon boot pointing +X
        _sphere(
            f"Boot_{tag}",
            (bx + 0.06, by, bz),
            (0.48, 0.36, 0.28),
            bcol,
            ink,
            outline=True,
            thickness=0.050,
        )
        # Cyan toe cap pointing +X
        _sphere(
            f"BootToe_{tag}",
            (bx + 0.38, by - 0.04, bz - 0.02),
            (0.24, 0.28, 0.22),
            mats["cyan"],
            ink,
            outline=True,
            thickness=0.042,
        )
        # Sunny yellow sole trim
        _cylinder(
            f"BootSole_{tag}",
            (bx + 0.06, by, bz - 0.22),
            0.34,
            0.12,
            mats["sunny_yellow"],
            ink,
            axis="Z",
            vertices=20,
            outline=True,
            thickness=0.038,
        )
        # Bouncy cartoon hover jet flame underneath
        _cone(
            f"BootFlameOuter_{tag}",
            (bx + 0.02, by, bz - 0.44),
            0.22,
            0.03,
            0.34,
            mats["flame_outer"],
            ink,
            rotation=(math.pi, 0.0, 0.0),
            vertices=18,
            outline=True,
            thickness=0.036,
        )
        _sphere(
            f"BootFlameInner_{tag}",
            (bx + 0.02, by - 0.14, bz - 0.36),
            (0.11, 0.09, 0.14),
            mats["flame_inner"],
            ink,
            outline=False,
        )


def add_lights():
    def _sun(name, rot_deg, energy, color_key):
        data = bpy.data.lights.new(name, "SUN")
        data.energy = energy
        data.color = hex_to_linear_rgba(color_key)[:3]
        data.use_shadow = False
        obj = bpy.data.objects.new(name, data)
        obj.rotation_euler = tuple(math.radians(a) for a in rot_deg)
        bpy.context.collection.objects.link(obj)

    # Upper-left key light for crisp cel shading + gentle cool fill
    _sun("KeySun", (32.0, 24.0, 22.0), 3.4, "white")
    _sun("FillSun", (-24.0, -30.0, -18.0), 0.75, "cyan")


def add_ortho_camera():
    cam_cfg = STYLE["camera"]
    scene = bpy.context.scene
    cam_data = bpy.data.cameras.new("SideOrtho")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = cam_cfg["frame_width"] * cam_cfg["margin"]
    cam_data.clip_start = 0.05
    cam_data.clip_end = 100.0
    cam = bpy.data.objects.new("SideOrtho", cam_data)
    bpy.context.collection.objects.link(cam)
    cam.location = (cam_cfg["xcenter"], -cam_cfg["distance"], cam_cfg["zcenter"])
    direction = Vector((cam_cfg["xcenter"], 0.0, cam_cfg["zcenter"])) - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam
    return cam


def configure_render(out_path):
    scene = bpy.context.scene
    w, h = ASSETS["boss_windup_giant"]["size"]
    rcfg = STYLE["render"]
    scene.render.engine = rcfg["engine"]
    if hasattr(scene, "eevee") and hasattr(scene.eevee, "taa_render_samples"):
        scene.eevee.taa_render_samples = rcfg["samples"]
    scene.render.resolution_x = w
    scene.render.resolution_y = h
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
        scene.view_settings.exposure = 0.0
        scene.view_settings.gamma = 1.0
    except (TypeError, ValueError):
        pass


def _dilate_mask(mask, radius):
    """Exact circular morphological dilation in pure numpy."""
    h, w = mask.shape
    out = np.zeros_like(mask, dtype=np.float32)
    r2 = radius * radius
    for dy in range(-radius, radius + 1):
        for dx in range(-radius, radius + 1):
            if dx * dx + dy * dy > r2:
                continue
            y0_dst = max(0, dy)
            y1_dst = min(h, h + dy)
            x0_dst = max(0, dx)
            x1_dst = min(w, w + dx)
            y0_src = max(0, -dy)
            y1_src = min(h, h - dy)
            x0_src = max(0, -dx)
            x1_src = min(w, w - dx)
            np.maximum(
                out[y0_dst:y1_dst, x0_dst:x1_dst],
                mask[y0_src:y1_src, x0_src:x1_src],
                out=out[y0_dst:y1_dst, x0_dst:x1_dst],
            )
    return out


def apply_toon_ink_and_halftone(path):
    """Composite crisp comic halftone dots in shadow zones and a heavy outer black ink outline."""
    arr = extras_build.image_array(path)
    h, w, _ = arr.shape
    ocfg = STYLE["outline"]
    hcfg = STYLE["halftone"]
    ink_col = np.array(hex_to_srgb_rgb("ink"), dtype=np.float32)

    # 1. Subtle comic halftone dots inside darker cel-shaded shadow regions (away from ink & highlights)
    rgb = arr[..., :3].copy()
    alpha = arr[..., 3]
    luma = 0.2126 * rgb[..., 0] + 0.7152 * rgb[..., 1] + 0.0722 * rgb[..., 2]
    shadow_mask = (
        (alpha > 0.85)
        & (luma >= hcfg["luma_min"])
        & (luma <= hcfg["luma_max"])
    )

    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    ang = math.radians(hcfg["angle_deg"])
    ca, sa = math.cos(ang), math.sin(ang)
    u = (xx * ca - yy * sa) / hcfg["pitch_px"]
    v = (xx * sa + yy * ca) / hcfg["pitch_px"]
    du = u - np.floor(u) - 0.5
    dv = v - np.floor(v) - 0.5
    dist = np.sqrt(du * du + dv * dv)
    dot_mask = (dist < hcfg["dot_radius"]) & shadow_mask

    blend = (dot_mask.astype(np.float32) * hcfg["strength"])[..., None]
    rgb = rgb * (1.0 - blend) + ink_col[None, None, :] * blend
    arr[..., :3] = np.clip(rgb, 0.0, 1.0)

    # 2. Heavy black ink outer contour around the silhouette (preserving internal negative-space holes)
    solid = np.clip(
        (alpha - ocfg["alpha_low"]) / max(1e-4, ocfg["alpha_high"] - ocfg["alpha_low"]),
        0.0,
        1.0,
    )
    dilated = _dilate_mask(solid, ocfg["outer_radius_px"])

    fg_a = arr[..., 3:4]
    bg_a = dilated[..., None]
    combined_a = np.clip(fg_a + bg_a * (1.0 - fg_a), 0.0, 1.0)
    safe_a = np.where(combined_a > 1e-5, combined_a, 1.0)

    out = np.zeros_like(arr)
    out[..., :3] = (
        arr[..., :3] * fg_a + ink_col[None, None, :] * bg_a * (1.0 - fg_a)
    ) / safe_a
    out[..., 3:4] = combined_a
    extras_build.write_image(path, out)


def render_toon_boss(out_path):
    reset_scene()
    mats = build_materials()
    build_windup_giant_geometry(mats)
    add_lights()
    add_ortho_camera()
    configure_render(out_path)
    print(f"[level4-l4m] rendering Windup Giant -> {out_path}", flush=True)
    bpy.ops.render.render(write_still=True)
    apply_toon_ink_and_halftone(out_path)


def build_contact_sheet():
    """Assemble 1152x620 contact sheet showing boss_windup_giant at 1x (280x250) and 2x (560x500)."""
    cfg = STYLE["contact_sheet"]
    width, height = cfg["size"]
    margin = cfg["margin"]
    gap = cfg["panel_gap"]
    left_w = cfg["left_panel_width"]

    canvas = np.zeros((height, width, 4), dtype=np.float32)

    # Rich toon-violet vertical gradient backdrop with subtle halftone-inspired grid
    t = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    bg_bot = np.array(hex_to_srgb_rgb("sheet_bg_bot"), dtype=np.float32)
    bg_top = np.array(hex_to_srgb_rgb("sheet_bg_top"), dtype=np.float32)
    canvas[..., :3] = bg_bot * (1.0 - t) + bg_top * t
    canvas[..., 3] = 1.0

    grid_col = np.array(hex_to_srgb_rgb("sheet_grid"), dtype=np.float32) * 0.25
    for y in range(44, height - 32, 64):
        canvas[y : y + 1, :, :3] = np.clip(canvas[y : y + 1, :, :3] + grid_col, 0.0, 1.0)

    left_x0 = margin
    left_x1 = margin + left_w
    right_x0 = left_x1 + gap
    right_x1 = width - margin
    panel_y0 = 44
    panel_y1 = height - 44

    extras_build.draw_rect(canvas, left_x0, panel_y0, left_x1, panel_y1, (0.05, 0.03, 0.12, 0.42))
    extras_build.draw_rect(canvas, right_x0, panel_y0, right_x1, panel_y1, (0.05, 0.03, 0.12, 0.42))

    sprite_1x = extras_build.image_array(level4_path())
    h1, w1, _ = sprite_1x.shape
    sprite_2x = extras_build.resize_nearest(sprite_1x, w1 * 2, h1 * 2)
    h2, w2, _ = sprite_2x.shape

    x1 = left_x0 + (left_w - w1) // 2
    y1 = panel_y0 + ((panel_y1 - panel_y0) - h1) // 2
    x2 = right_x0 + ((right_x1 - right_x0) - w2) // 2
    y2 = panel_y0 + ((panel_y1 - panel_y0) - h2) // 2

    extras_build.composite(canvas, sprite_1x, x1, y1)
    extras_build.composite(canvas, sprite_2x, x2, y2)

    # Saturated hot-pink top trim and sunny-yellow bottom trim on both panels
    pink_bar = np.array(hex_to_srgb_rgb("hot_pink"), dtype=np.float32)
    yellow_bar = np.array(hex_to_srgb_rgb("sunny_yellow"), dtype=np.float32)
    cyan_bar = np.array(hex_to_srgb_rgb("cyan"), dtype=np.float32)
    canvas[panel_y0 - 3 : panel_y0, left_x0:left_x1, :3] = pink_bar
    canvas[panel_y1 : panel_y1 + 3, left_x0:left_x1, :3] = yellow_bar
    canvas[panel_y0 - 3 : panel_y0, right_x0:right_x1, :3] = cyan_bar
    canvas[panel_y1 : panel_y1 + 3, right_x0:right_x1, :3] = yellow_bar

    extras_build.write_image(contact_path(), canvas)
    print(f"[level4-l4m] wrote contact sheet -> {contact_path()}", flush=True)


def main():
    t0 = time.monotonic()
    os.makedirs(LEVEL4_OUT, exist_ok=True)
    os.makedirs(LEVEL1_EXTRAS_OUT, exist_ok=True)
    out_l4 = level4_path()
    out_l1 = extras_path()
    render_toon_boss(out_l4)
    shutil.copy2(out_l4, out_l1)
    print(f"[level4-l4m] copied identical sprite -> {out_l1}", flush=True)
    build_contact_sheet()
    elapsed = time.monotonic() - t0
    print(f"[level4-l4m] complete in {elapsed:.2f}s", flush=True)


if __name__ == "__main__":
    main()
