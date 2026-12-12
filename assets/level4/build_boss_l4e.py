"""Procedural Level 4 toon boss 'Ink Tyrant' (ART-BOS-L4E).

Builds:
  - assets/level4/boss_ink_tyrant.png (360x320, RGBA 8-bit, facing +X):
      Towering flat-shaded toon ink-blot tyrant with a crown of brush strokes,
      expressive cartoon face, twin paint-cannon arms, heavy black ink outlines,
      cel shading, saturated fills (hot pink, sunny yellow, cyan, violet), and
      comic halftone dot accents.
  - assets/level1/extras/boss_ink_tyrant.png (360x320, RGBA 8-bit, facing +X):
      Identical copy of the rendered boss sprite so the key resolves cleanly in
      neon_synthwave extras as well.
  - assets/level4/boss_l4e_contact.png (1280x760, RGBA 8-bit):
      Contact sheet displaying boss_ink_tyrant at 1x (360x320) and 2x (720x640).

Imports shared helpers from `assets/level1/_shared/neon_style.py` and
`assets/level1/extras/build.py` without modifying them.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level4/build_boss_l4e.py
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
for _path in (L1_SHARED_DIR, L1_EXTRAS_DIR):
    if _path not in sys.path:
        sys.path.insert(0, _path)

import build as extras_build  # noqa: E402
import neon_style  # noqa: E402

SEED = 4401
AREA = "level4_boss_l4e"

LEVEL4_OUT = os.environ.get("LEVEL4_OUT") or SCRIPT_DIR
LEVEL1_EXTRAS_OUT = os.environ.get("LEVEL1_EXTRAS_OUT") or L1_EXTRAS_DIR

ASSETS = {
    "boss_ink_tyrant": {"kind": "sprite", "size": (360, 320)},
}

# Data-driven style, palette, shading, outline, halftone, and geometry config.
STYLE = {
    "palette": {
        "ink": "#0c0816",
        "ink_body": "#24163d",
        "ink_body_deep": "#160d29",
        "violet": "#8c3dff",
        "violet_deep": "#5b1ec9",
        "hot_pink": "#ff2988",
        "sunny_yellow": "#ffd926",
        "yellow_bright": "#fff275",
        "cyan": "#00e5ff",
        "cyan_deep": "#00a6d6",
        "white": "#fffdf7",
        "sheet_bg_bot": "#1a1430",
        "sheet_bg_top": "#2c2254",
        "sheet_panel": "#130f24",
    },
    "neon_ref": copy.deepcopy(neon_style.STYLE),
    "tones": {
        "shadow": 0.52,
        "midtone": 1.00,
        "highlight": 1.26,
        "shadow_stop": 0.14,
        "mid_stop": 0.28,
        "high_stop": 0.62,
    },
    "materials": {
        "roughness": 0.82,
        "metallic": 0.0,
        "specular": 0.14,
    },
    "outline": {
        "mesh_thickness": 0.055,
        "detail_thickness": 0.040,
        "outer_radius_px": 3,
        "alpha_floor": 0.12,
        "alpha_ceil": 0.50,
    },
    "halftone": {
        "enabled": True,
        "pitch_px": 6.5,
        "angle_deg": 45.0,
        "dot_radius_min": 0.16,
        "dot_radius_max": 0.34,
        "luma_low": 0.08,
        "luma_high": 0.62,
        "darken_factor": 0.70,
        "sat_min": 0.18,
    },
    "lighting": {
        "world_strength": 0.24,
        "key_location": (-3.6, -7.5, 5.2),
        "key_energy": 880.0,
        "key_size": 1.8,
        "fill_location": (4.2, -5.0, -3.2),
        "fill_energy": 210.0,
        "fill_size": 3.0,
    },
    "render": {
        "engine": "BLENDER_EEVEE_NEXT",
        "samples": 8,
        "resolution_percentage": 100,
        "view_transform": "Standard",
        "look": "None",
        "exposure": 0.0,
    },
    "camera": {
        "distance": 24.0,
        "clip_start": 0.1,
        "clip_end": 120.0,
        "padding": 1.13,
    },
    "geometry": {
        # Main bouncy ink-blot torso & lower drip lobes: (name, loc, scale, color, wobble, seed_off)
        "body_blobs": (
            ("InkTorsoCore", (-0.12, 0.12, -0.04), (1.34, 0.76, 1.38), "ink_body", 0.08, 1.1),
            ("InkTorsoBelly", (0.16, 0.06, -0.46), (1.06, 0.70, 0.92), "ink_body", 0.07, 2.2),
            ("InkHeadDome", (0.14, 0.06, 0.82), (1.02, 0.68, 0.86), "ink_body", 0.06, 3.3),
            ("InkRearHump", (-0.98, 0.18, 0.24), (0.86, 0.60, 0.96), "ink_body", 0.09, 4.4),
            # Chunky bottom ink-blot drips with clear negative space between them
            ("InkDripRear", (-1.12, 0.12, -1.26), (0.44, 0.42, 0.64), "ink_body", 0.05, 5.5),
            ("InkDripMid", (-0.20, 0.08, -1.56), (0.48, 0.44, 0.70), "ink_body", 0.05, 6.6),
            ("InkDripFront", (0.76, 0.08, -1.28), (0.40, 0.40, 0.56), "ink_body", 0.05, 7.7),
        ),
        # Saturated violet cartoon mantle / shoulder armor & rear ink-cape splash
        "mantle_blobs": (
            ("MantleShoulderTop", (-0.42, -0.02, 0.72), (0.94, 0.58, 0.58), "violet", 0.06, 11.1),
            ("MantleBack", (-1.18, 0.06, -0.18), (0.72, 0.52, 0.82), "violet", 0.08, 12.2),
            ("MantleHip", (-0.42, -0.02, -0.82), (0.88, 0.54, 0.50), "violet_deep", 0.06, 13.3),
        ),
        # Crown of 5 bold cartoon brush-stroke plumes: (name, base_xz, tip_xz, width, depth, color)
        "crown_strokes": (
            ("CrownStroke0", (-0.72, 1.48), (-1.22, 2.34), 0.34, 0.50, "cyan"),
            ("CrownStroke1", (-0.34, 1.56), (-0.52, 2.66), 0.38, 0.56, "hot_pink"),
            ("CrownStroke2", (0.12, 1.58), (0.24, 2.86), 0.44, 0.62, "sunny_yellow"),
            ("CrownStroke3", (0.56, 1.52), (0.98, 2.64), 0.38, 0.56, "hot_pink"),
            ("CrownStroke4", (0.92, 1.38), (1.58, 2.26), 0.34, 0.50, "cyan"),
        ),
        # Floating cartoon ink & paint droplets trailing rear (-X) for playful negative space
        "splatter_drops": (
            ("DropRearTop", (-2.12, 0.04, 0.96), (0.28, 0.24, 0.26), "hot_pink"),
            ("DropRearMid", (-2.28, 0.04, 0.06), (0.34, 0.26, 0.30), "cyan"),
            ("DropRearBot", (-1.94, 0.04, -0.88), (0.26, 0.22, 0.28), "sunny_yellow"),
            ("DropCrownTip", (0.28, 0.00, 3.16), (0.18, 0.16, 0.20), "sunny_yellow"),
        ),
        # Twin paint cannons reaching forward (+X): upper cyan cannon, lower hot-pink cannon
        "upper_cannon": {
            "mount_loc": (0.24, -0.34, 0.96),
            "barrel_loc": (1.28, -0.38, 0.98),
            "barrel_radius": 0.34,
            "barrel_length": 1.38,
            "nozzle_loc": (1.96, -0.38, 0.98),
            "nozzle_radius": 0.46,
            "nozzle_length": 0.34,
            "tank_loc": (0.86, -0.36, 1.48),
            "tank_scale": (0.48, 0.34, 0.36),
            "muzzle_blob_loc": (2.26, -0.38, 0.98),
            "muzzle_blob_scale": (0.24, 0.22, 0.28),
            "barrel_color": "cyan",
            "nozzle_color": "sunny_yellow",
            "tank_color": "hot_pink",
            "muzzle_color": "hot_pink",
        },
        "lower_cannon": {
            "mount_loc": (0.18, -0.34, -0.92),
            "barrel_loc": (1.24, -0.38, -0.96),
            "barrel_radius": 0.36,
            "barrel_length": 1.44,
            "nozzle_loc": (1.96, -0.38, -0.96),
            "nozzle_radius": 0.48,
            "nozzle_length": 0.36,
            "tank_loc": (0.82, -0.36, -1.48),
            "tank_scale": (0.50, 0.34, 0.36),
            "muzzle_blob_loc": (2.28, -0.38, -0.96),
            "muzzle_blob_scale": (0.24, 0.22, 0.28),
            "barrel_color": "hot_pink",
            "nozzle_color": "cyan",
            "tank_color": "sunny_yellow",
            "muzzle_color": "cyan",
        },
    },
    "contact_sheet": {
        "size": (1280, 760),
        "margin": 44,
        "panel_gap": 32,
        "scales": (1, 2),
    },
}


def srgb_channel(byte_val):
    v = byte_val / 255.0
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
    t = min(1.0, (factor - 1.0) / 0.38)
    return tuple(c + (1.0 - c) * t for c in color[:3]) + (1.0,)


def level4_path():
    return os.path.join(LEVEL4_OUT, "boss_ink_tyrant.png")


def extras_path():
    return os.path.join(LEVEL1_EXTRAS_OUT, "boss_ink_tyrant.png")


def contact_path():
    return os.path.join(LEVEL4_OUT, "boss_l4e_contact.png")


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

    rcfg = STYLE["render"]
    scene.render.engine = rcfg["engine"]
    if hasattr(scene, "eevee") and hasattr(scene.eevee, "taa_render_samples"):
        scene.eevee.taa_render_samples = rcfg["samples"]
    scene.render.resolution_percentage = rcfg["resolution_percentage"]
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    scene.render.film_transparent = True
    try:
        scene.view_settings.view_transform = rcfg["view_transform"]
        scene.view_settings.look = rcfg["look"]
        scene.view_settings.exposure = rcfg["exposure"]
        scene.view_settings.gamma = 1.0
    except (TypeError, ValueError):
        pass

    world = bpy.data.worlds.new("ToonBossWorld") if not bpy.data.worlds else bpy.data.worlds[0]
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = hex_to_linear_rgba("white")
        bg.inputs["Strength"].default_value = STYLE["lighting"]["world_strength"]
    return scene


def _outline_material():
    name = "InkOutlineMat"
    existing = bpy.data.materials.get(name)
    if existing:
        return existing
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    emit = nodes.new("ShaderNodeEmission")
    emit.inputs["Color"].default_value = hex_to_linear_rgba("ink")
    emit.inputs["Strength"].default_value = 1.0
    links.new(emit.outputs["Emission"], out.inputs["Surface"])
    if hasattr(mat, "use_backface_culling"):
        mat.use_backface_culling = True
    return mat


def make_toon_material(color_key):
    name = f"Toon_{color_key}"
    existing = bpy.data.materials.get(name)
    if existing:
        return existing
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
    shader_rgb = nodes.new("ShaderNodeShaderToRGB")
    ramp = nodes.new("ShaderNodeValToRGB")

    bsdf.inputs["Base Color"].default_value = base
    bsdf.inputs["Roughness"].default_value = mcfg["roughness"]
    bsdf.inputs["Metallic"].default_value = mcfg["metallic"]
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = mcfg["specular"]

    cr = ramp.color_ramp
    cr.interpolation = "CONSTANT"
    cr.elements.remove(cr.elements[1])
    first = cr.elements[0]
    first.position = tones["shadow_stop"]
    first.color = shade_rgba(base, tones["shadow"])
    mid = cr.elements.new(tones["mid_stop"])
    mid.color = shade_rgba(base, tones["midtone"])
    high = cr.elements.new(tones["high_stop"])
    high.color = shade_rgba(base, tones["highlight"])

    links.new(bsdf.outputs["BSDF"], shader_rgb.inputs["Shader"])
    links.new(shader_rgb.outputs["Color"], ramp.inputs["Fac"])
    links.new(ramp.outputs["Color"], out.inputs["Surface"])
    return mat


def make_flat_material(color_key, strength=1.0):
    name = f"Flat_{color_key}_{strength:.2f}"
    existing = bpy.data.materials.get(name)
    if existing:
        return existing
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


def _finish_toon(obj, mat, outline=True, thickness=None, smooth=True):
    if obj.type == "MESH":
        for poly in obj.data.polygons:
            poly.use_smooth = smooth
        if obj.data.materials:
            obj.data.materials[0] = mat
        else:
            obj.data.materials.append(mat)
        if outline:
            obj.data.materials.append(_outline_material())
            mod = obj.modifiers.new("InkOutline", "SOLIDIFY")
            thick = thickness if thickness is not None else STYLE["outline"]["mesh_thickness"]
            mod.thickness = -abs(thick)
            mod.offset = 0.0
            mod.use_flip_normals = True
            mod.material_offset = 1
            mod.use_even_offset = True
    return obj


def _apply_scale(obj):
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.select_set(False)


def _wobble_mesh(obj, seed_offset, amount):
    seed_val = SEED * 0.01 + seed_offset
    for v in obj.data.vertices:
        p = v.co
        n = (
            math.sin(p.x * 2.4 + seed_val)
            + math.sin(p.y * 2.8 + seed_val * 1.4)
            + math.sin(p.z * 2.9 + seed_val * 0.8)
        ) / 3.0
        v.co = p * (1.0 + amount * n)
    obj.data.update()


def _toon_blob(
    name,
    loc,
    scale,
    color_key,
    wobble=0.0,
    seed_offset=0.0,
    outline=True,
    thickness=None,
    flat=False,
    subdivisions=3,
):
    bpy.ops.mesh.primitive_ico_sphere_add(
        subdivisions=subdivisions, radius=1.0, location=loc
    )
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    _apply_scale(obj)
    if wobble > 0.0:
        _wobble_mesh(obj, seed_offset, wobble)
    mat = make_flat_material(color_key) if flat else make_toon_material(color_key)
    return _finish_toon(obj, mat, outline=outline, thickness=thickness, smooth=True)


def _toon_cylinder(
    name,
    loc,
    radius,
    depth,
    color_key,
    axis="X",
    vertices=24,
    outline=True,
    thickness=None,
    flat=False,
):
    rot = (
        (0.0, math.pi * 0.5, 0.0)
        if axis == "X"
        else ((math.pi * 0.5, 0.0, 0.0) if axis == "Y" else (0.0, 0.0, 0.0))
    )
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=vertices, radius=radius, depth=depth, location=loc, rotation=rot
    )
    obj = bpy.context.object
    obj.name = name
    mat = make_flat_material(color_key) if flat else make_toon_material(color_key)
    return _finish_toon(obj, mat, outline=outline, thickness=thickness, smooth=True)


def _toon_prism(
    name,
    points_xz,
    depth,
    color_key,
    yoff=0.0,
    outline=True,
    thickness=None,
    flat=False,
):
    pts = [(float(x), float(z)) for x, z in points_xz]
    area = (
        sum(
            pts[i][0] * pts[(i + 1) % len(pts)][1]
            - pts[(i + 1) % len(pts)][0] * pts[i][1]
            for i in range(len(pts))
        )
        * 0.5
    )
    if area < 0.0:
        pts.reverse()
    n = len(pts)
    yf = yoff - depth * 0.5
    yb = yoff + depth * 0.5
    verts = [(x, yf, z) for x, z in pts] + [(x, yb, z) for x, z in pts]
    faces = [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))]
    for i in range(n):
        j = (i + 1) % n
        faces.append((i, j, n + j, n + i))
    mesh = bpy.data.meshes.new(name + "Mesh")
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mat = make_flat_material(color_key) if flat else make_toon_material(color_key)
    return _finish_toon(obj, mat, outline=outline, thickness=thickness, smooth=False)


def _brush_stroke_points(base_xz, tip_xz, width):
    """Build a bold curved cartoon brushstroke polygon in the XZ plane."""
    bx, bz = base_xz
    tx, tz = tip_xz
    dx, dz = tx - bx, tz - bz
    length = max(math.hypot(dx, dz), 1e-6)
    ux, uz = dx / length, dz / length
    # Perpendicular normal
    nx, nz = -uz, ux
    # Slight forward (+X) comic flick near the tip
    flick_x = 0.16 * length
    mid1_x = bx + dx * 0.36 + nx * (width * 0.12)
    mid1_z = bz + dz * 0.36 + nz * (width * 0.12)
    mid2_x = bx + dx * 0.72 + flick_x * 0.45
    mid2_z = bz + dz * 0.72

    left_base = (bx + nx * width * 0.55, bz + nz * width * 0.55)
    left_mid1 = (mid1_x + nx * width * 0.62, mid1_z + nz * width * 0.62)
    left_mid2 = (mid2_x + nx * width * 0.34, mid2_z + nz * width * 0.34)
    tip = (tx + flick_x, tz)
    right_mid2 = (mid2_x - nx * width * 0.24, mid2_z - nz * width * 0.24)
    right_mid1 = (mid1_x - nx * width * 0.50, mid1_z - nz * width * 0.50)
    right_base = (bx - nx * width * 0.55, bz - nz * width * 0.55)
    return [
        left_base,
        left_mid1,
        left_mid2,
        tip,
        right_mid2,
        right_mid1,
        right_base,
    ]


def _build_paint_cannon(tag, cfg):
    objects = []
    # Shoulder / flank socket collar
    objects.append(
        _toon_blob(
            f"{tag}Socket",
            cfg["mount_loc"],
            (0.50, 0.46, 0.48),
            "violet",
            wobble=0.04,
            seed_offset=20.0 if tag == "Upper" else 30.0,
        )
    )
    # Chunky cartoon cannon barrel facing +X
    objects.append(
        _toon_cylinder(
            f"{tag}Barrel",
            cfg["barrel_loc"],
            cfg["barrel_radius"],
            cfg["barrel_length"],
            cfg["barrel_color"],
            axis="X",
            vertices=24,
        )
    )
    # Bold cartoon barrel band in ink
    bx, by, bz = cfg["barrel_loc"]
    objects.append(
        _toon_cylinder(
            f"{tag}Band",
            (bx - 0.16, by, bz),
            cfg["barrel_radius"] * 1.12,
            0.18,
            "ink",
            axis="X",
            vertices=24,
            outline=False,
            flat=True,
        )
    )
    # Flared cartoon nozzle rim at +X
    objects.append(
        _toon_cylinder(
            f"{tag}Nozzle",
            cfg["nozzle_loc"],
            cfg["nozzle_radius"],
            cfg["nozzle_length"],
            cfg["nozzle_color"],
            axis="X",
            vertices=24,
        )
    )
    # Recessed dark ink muzzle bore
    nx, ny, nz = cfg["nozzle_loc"]
    objects.append(
        _toon_cylinder(
            f"{tag}Bore",
            (nx + 0.12, ny, nz),
            cfg["nozzle_radius"] * 0.64,
            0.16,
            "ink",
            axis="X",
            vertices=20,
            outline=False,
            flat=True,
        )
    )
    # Bouncy cartoon paint-reservoir bulb mounted on the cannon
    objects.append(
        _toon_blob(
            f"{tag}Tank",
            cfg["tank_loc"],
            cfg["tank_scale"],
            cfg["tank_color"],
            wobble=0.03,
            seed_offset=25.0 if tag == "Upper" else 35.0,
        )
    )
    # Specular cartoon highlight dot on the paint tank
    tx, ty, tz = cfg["tank_loc"]
    objects.append(
        _toon_blob(
            f"{tag}TankHighlight",
            (tx - 0.10, ty - 0.30, tz + 0.10),
            (0.12, 0.08, 0.09),
            "white",
            outline=False,
            flat=True,
            subdivisions=2,
        )
    )
    # Chunky ready-to-fire paint globule peeking out of the muzzle
    objects.append(
        _toon_blob(
            f"{tag}MuzzleBlob",
            cfg["muzzle_blob_loc"],
            cfg["muzzle_blob_scale"],
            cfg["muzzle_color"],
            wobble=0.05,
            seed_offset=28.0 if tag == "Upper" else 38.0,
            thickness=STYLE["outline"]["detail_thickness"],
        )
    )
    return objects


def build_ink_tyrant_geometry():
    """Construct the towering cartoon Ink Tyrant facing right (+X)."""
    geo = STYLE["geometry"]
    objects = []

    # 1. Towering bouncy ink-blot body & chunky bottom drips
    for name, loc, scale, col, wobble, seed_off in geo["body_blobs"]:
        objects.append(
            _toon_blob(name, loc, scale, col, wobble=wobble, seed_offset=seed_off)
        )

    # 2. Saturated violet cartoon shoulder mantle / ink cape
    for name, loc, scale, col, wobble, seed_off in geo["mantle_blobs"]:
        objects.append(
            _toon_blob(name, loc, scale, col, wobble=wobble, seed_offset=seed_off)
        )

    # 3. Crown of brush strokes (golden crown band + 5 bold curved brush-stroke plumes)
    for name, base_xz, tip_xz, width, depth, col in geo["crown_strokes"]:
        pts = _brush_stroke_points(base_xz, tip_xz, width)
        objects.append(
            _toon_prism(
                name,
                pts,
                depth,
                col,
                yoff=0.04,
                outline=True,
                thickness=STYLE["outline"]["detail_thickness"],
            )
        )
    crown_band_pts = [
        (-0.92, 1.30),
        (-0.82, 1.66),
        (0.18, 1.74),
        (1.06, 1.54),
        (1.02, 1.18),
        (0.14, 1.34),
    ]
    objects.append(
        _toon_prism(
            "CrownBand",
            crown_band_pts,
            0.78,
            "sunny_yellow",
            yoff=-0.04,
            outline=True,
        )
    )
    # Three chunky paint-gem studs on the crown band
    for idx, (gx, gz, gcol) in enumerate(
        ((-0.44, 1.48, "cyan"), (0.16, 1.54, "hot_pink"), (0.72, 1.42, "cyan"))
    ):
        objects.append(
            _toon_blob(
                f"CrownGem_{idx}",
                (gx, -0.44, gz),
                (0.14, 0.10, 0.14),
                gcol,
                outline=True,
                thickness=0.032,
                subdivisions=2,
            )
        )

    # 4. Expressive cartoon tyrant face / glowing weak-point eye facing +X
    # Recessed dark ink eye socket
    objects.append(
        _toon_blob(
            "FaceEyeSocket",
            (0.76, -0.58, 0.24),
            (0.62, 0.22, 0.56),
            "ink",
            outline=False,
            flat=True,
            subdivisions=2,
        )
    )
    # Huge bright sunny-yellow cel-shaded glowing eye (classic boss core read)
    objects.append(
        _toon_blob(
            "FaceEyeCore",
            (0.84, -0.72, 0.24),
            (0.48, 0.16, 0.44),
            "sunny_yellow",
            outline=False,
            flat=True,
            subdivisions=2,
        )
    )
    # Bright inner eye ring
    objects.append(
        _toon_blob(
            "FaceEyeInner",
            (0.88, -0.82, 0.28),
            (0.30, 0.10, 0.28),
            "yellow_bright",
            outline=False,
            flat=True,
            subdivisions=2,
        )
    )
    # Sharp cartoon dark-ink pupil looking forward (+X)
    objects.append(
        _toon_blob(
            "FacePupil",
            (1.00, -0.92, 0.22),
            (0.16, 0.08, 0.24),
            "ink",
            outline=False,
            flat=True,
            subdivisions=2,
        )
    )
    # Crisp white cartoon eye highlight dot
    objects.append(
        _toon_blob(
            "FaceEyeGlint",
            (0.74, -0.98, 0.40),
            (0.11, 0.06, 0.11),
            "white",
            outline=False,
            flat=True,
            subdivisions=2,
        )
    )
    # Fierce angled hot-pink cartoon brow ridge overhanging the eye
    brow_pts = [
        (0.18, 0.72),
        (1.36, 0.54),
        (1.28, 0.30),
        (0.24, 0.46),
    ]
    objects.append(
        _toon_prism(
            "FaceBrow",
            brow_pts,
            0.34,
            "hot_pink",
            yoff=-0.84,
            outline=True,
            thickness=STYLE["outline"]["detail_thickness"],
        )
    )
    # Wide mischievous cartoon grin / glowing hot-pink mouth below the eye
    mouth_pts = [
        (0.26, -0.26),
        (1.26, -0.20),
        (1.16, -0.58),
        (0.64, -0.66),
        (0.20, -0.46),
    ]
    objects.append(
        _toon_prism(
            "FaceMouth",
            mouth_pts,
            0.24,
            "hot_pink",
            yoff=-0.76,
            outline=True,
            thickness=STYLE["outline"]["detail_thickness"],
            flat=True,
        )
    )
    # Three chunky cartoon white teeth in the grin
    for idx, (tx, tz) in enumerate(((0.46, -0.34), (0.78, -0.32), (1.06, -0.30))):
        tooth_pts = [
            (tx - 0.10, tz + 0.10),
            (tx + 0.10, tz + 0.10),
            (tx + 0.02, tz - 0.14),
        ]
        objects.append(
            _toon_prism(
                f"FaceTooth_{idx}",
                tooth_pts,
                0.18,
                "white",
                yoff=-0.92,
                outline=True,
                thickness=0.025,
                flat=True,
            )
        )

    # 5. Twin paint-cannon arms reaching right (+X) above and below the face lane
    objects.extend(_build_paint_cannon("Upper", geo["upper_cannon"]))
    objects.extend(_build_paint_cannon("Lower", geo["lower_cannon"]))

    # 6. Bold bouncy floating cartoon paint/ink droplets trailing left (-X)
    for name, loc, scale, col in geo["splatter_drops"]:
        objects.append(
            _toon_blob(
                name,
                loc,
                scale,
                col,
                wobble=0.04,
                seed_offset=45.0,
                thickness=STYLE["outline"]["detail_thickness"],
                subdivisions=2,
            )
        )

    return objects


def add_lights():
    lcfg = STYLE["lighting"]

    def _point(name, loc, energy, size, col_key):
        data = bpy.data.lights.new(name, "POINT")
        data.energy = energy
        data.shadow_soft_size = size
        data.color = hex_to_linear_rgba(col_key)[:3]
        obj = bpy.data.objects.new(name, data)
        obj.location = loc
        bpy.context.collection.objects.link(obj)

    _point("ToonKey", lcfg["key_location"], lcfg["key_energy"], lcfg["key_size"], "white")
    _point("ToonFill", lcfg["fill_location"], lcfg["fill_energy"], lcfg["fill_size"], "cyan")


def _scene_bounds_xz(objects):
    bpy.context.view_layer.update()
    depsgraph = bpy.context.evaluated_depsgraph_get()
    min_x, max_x = 1e9, -1e9
    min_z, max_z = 1e9, -1e9
    for obj in objects:
        if obj.type != "MESH":
            continue
        eval_obj = obj.evaluated_get(depsgraph)
        for corner in eval_obj.bound_box:
            wco = eval_obj.matrix_world @ Vector(corner)
            min_x = min(min_x, wco.x)
            max_x = max(max_x, wco.x)
            min_z = min(min_z, wco.z)
            max_z = max(max_z, wco.z)
    return min_x, max_x, min_z, max_z


def add_ortho_camera(objects, width, height):
    ccfg = STYLE["camera"]
    min_x, max_x, min_z, max_z = _scene_bounds_xz(objects)
    cx = (min_x + max_x) * 0.5
    cz = (min_z + max_z) * 0.5
    subj_w = max_x - min_x
    subj_h = max_z - min_z
    aspect = float(width) / float(height)
    ortho_scale = max(subj_w, subj_h * aspect) * ccfg["padding"]

    cam_data = bpy.data.cameras.new("SideOrtho")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = ortho_scale
    cam_data.clip_start = ccfg["clip_start"]
    cam_data.clip_end = ccfg["clip_end"]
    cam = bpy.data.objects.new("SideOrtho", cam_data)
    bpy.context.collection.objects.link(cam)
    cam.location = (cx, -ccfg["distance"], cz)
    direction = Vector((cx, 0.0, cz)) - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = cam
    return cam


def _dilate_mask(mask, radius):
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


def postprocess_toon_sprite(path):
    """Apply comic halftone dots in shadow bands + heavy black ink outer silhouette outline."""
    arr = extras_build.image_array(path)
    h, w, _ = arr.shape
    rgb = arr[..., :3].copy()
    alpha = arr[..., 3].copy()

    # 1. Crisp comic halftone dots in mid-shadow saturated cel regions
    hcfg = STYLE["halftone"]
    if hcfg["enabled"]:
        yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
        theta = math.radians(hcfg["angle_deg"])
        ct, st = math.cos(theta), math.sin(theta)
        u = (xx * ct - yy * st) / hcfg["pitch_px"]
        v = (xx * st + yy * ct) / hcfg["pitch_px"]
        fu = u - np.floor(u) - 0.5
        fv = v - np.floor(v) - 0.5
        dist = np.sqrt(fu * fu + fv * fv)

        luma = 0.2126 * rgb[..., 0] + 0.7152 * rgb[..., 1] + 0.0722 * rgb[..., 2]
        cmax = np.max(rgb, axis=2)
        cmin = np.min(rgb, axis=2)
        sat = np.where(cmax > 1e-4, (cmax - cmin) / np.maximum(cmax, 1e-4), 0.0)

        # Target only colored cel mid-shadow fills (skip ink outlines and bright eye/highlights)
        in_band = (
            (alpha > 0.85)
            & (luma >= hcfg["luma_low"])
            & (luma <= hcfg["luma_high"])
            & (sat >= hcfg["sat_min"])
        )
        # Larger halftone dots in deeper shadow, smaller toward midtone
        t = np.clip(
            (hcfg["luma_high"] - luma) / max(hcfg["luma_high"] - hcfg["luma_low"], 1e-4),
            0.0,
            1.0,
        )
        rad = hcfg["dot_radius_min"] + t * (hcfg["dot_radius_max"] - hcfg["dot_radius_min"])
        dot_mask = in_band & (dist <= rad)
        rgb = np.where(dot_mask[..., None], rgb * hcfg["darken_factor"], rgb)

    # 2. Heavy black ink outer silhouette outline (3 px)
    ocfg = STYLE["outline"]
    solid = np.clip(
        (alpha - ocfg["alpha_floor"]) / max(ocfg["alpha_ceil"] - ocfg["alpha_floor"], 1e-4),
        0.0,
        1.0,
    )
    dilated = _dilate_mask(solid, ocfg["outer_radius_px"])
    ink_col = np.array(hex_to_srgb_rgb("ink"), dtype=np.float32)

    fg_a = alpha[..., None]
    bg_a = dilated[..., None]
    combined_a = np.clip(fg_a + bg_a * (1.0 - fg_a), 0.0, 1.0)
    safe_a = np.where(combined_a > 1e-5, combined_a, 1.0)

    out = np.zeros_like(arr)
    out[..., :3] = (rgb * fg_a + ink_col[None, None, :] * bg_a * (1.0 - fg_a)) / safe_a
    out[..., 3:4] = combined_a
    extras_build.write_image(path, out)


def render_boss():
    reset_scene()
    objects = build_ink_tyrant_geometry()
    add_lights()
    w, h = ASSETS["boss_ink_tyrant"]["size"]
    add_ortho_camera(objects, w, h)

    out_l4 = level4_path()
    scene = bpy.context.scene
    scene.render.resolution_x = w
    scene.render.resolution_y = h
    scene.render.filepath = out_l4

    print(f"[level4-l4e] rendering boss_ink_tyrant ({w}x{h}) -> {out_l4}", flush=True)
    bpy.ops.render.render(write_still=True)
    postprocess_toon_sprite(out_l4)

    out_ex = extras_path()
    shutil.copyfile(out_l4, out_ex)
    print(f"[level4-l4e] copied identical sprite -> {out_ex}", flush=True)


def build_contact_sheet():
    """Build 1280x760 contact sheet showing boss_ink_tyrant at 1x (360x320) and 2x (720x640)."""
    cfg = STYLE["contact_sheet"]
    width, height = cfg["size"]
    margin = cfg["margin"]
    gap = cfg["panel_gap"]

    canvas = np.zeros((height, width, 4), dtype=np.float32)
    t = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    bot = np.array(hex_to_srgb_rgb("sheet_bg_bot"), dtype=np.float32)
    top = np.array(hex_to_srgb_rgb("sheet_bg_top"), dtype=np.float32)
    canvas[..., :3] = bot * (1.0 - t) + top * t
    canvas[..., 3] = 1.0

    # Subtle comic halftone background texture on the studio backdrop
    yy, xx = np.mgrid[0:height, 0:width].astype(np.float32)
    u = (xx * 0.7071 - yy * 0.7071) / 14.0
    v = (xx * 0.7071 + yy * 0.7071) / 14.0
    dist = np.sqrt((u - np.floor(u) - 0.5) ** 2 + (v - np.floor(v) - 0.5) ** 2)
    bg_dots = dist < 0.20
    canvas[..., :3] = np.where(bg_dots[..., None], canvas[..., :3] * 1.12, canvas[..., :3])

    sprite = extras_build.image_array(level4_path())
    sh, sw, _ = sprite.shape
    sprite_2x = extras_build.resize_nearest(sprite, sw * 2, sh * 2)

    # Left panel: 1x (420 px wide); Right panel: 2x (740 px wide)
    left_w = sw + 60
    left_x0 = margin
    left_x1 = left_x0 + left_w
    right_x0 = left_x1 + gap
    right_x1 = width - margin
    panel_y0 = margin
    panel_y1 = height - margin

    panel_rgb = hex_to_srgb_rgb("sheet_panel")
    extras_build.draw_rect(
        canvas, left_x0, panel_y0, left_x1, panel_y1, (*panel_rgb, 0.78)
    )
    extras_build.draw_rect(
        canvas, right_x0, panel_y0, right_x1, panel_y1, (*panel_rgb, 0.78)
    )

    # Bold toon color accent bars (hot pink, sunny yellow, cyan, violet)
    pink = np.array(hex_to_srgb_rgb("hot_pink"), dtype=np.float32)
    yellow = np.array(hex_to_srgb_rgb("sunny_yellow"), dtype=np.float32)
    cyan = np.array(hex_to_srgb_rgb("cyan"), dtype=np.float32)
    violet = np.array(hex_to_srgb_rgb("violet"), dtype=np.float32)

    canvas[panel_y1 - 4 : panel_y1, left_x0:left_x1, :3] = cyan
    canvas[panel_y0 : panel_y0 + 4, left_x0:left_x1, :3] = pink
    canvas[panel_y1 - 4 : panel_y1, right_x0:right_x1, :3] = yellow
    canvas[panel_y0 : panel_y0 + 4, right_x0:right_x1, :3] = violet

    # Composite 1x centered in left panel, 2x centered in right panel
    x_1x = left_x0 + (left_w - sw) // 2
    y_1x = (height - sh) // 2
    extras_build.composite(canvas, sprite, x_1x, y_1x)

    x_2x = right_x0 + ((right_x1 - right_x0) - sw * 2) // 2
    y_2x = (height - sh * 2) // 2
    extras_build.composite(canvas, sprite_2x, x_2x, y_2x)

    out_contact = contact_path()
    extras_build.write_image(out_contact, canvas)
    print(f"[level4-l4e] wrote contact sheet ({width}x{height}) -> {out_contact}", flush=True)


def main():
    t0 = time.monotonic()
    os.makedirs(LEVEL4_OUT, exist_ok=True)
    os.makedirs(LEVEL1_EXTRAS_OUT, exist_ok=True)
    render_boss()
    build_contact_sheet()
    elapsed = time.monotonic() - t0
    print(f"[level4-l4e] complete in {elapsed:.2f}s", flush=True)


if __name__ == "__main__":
    main()
