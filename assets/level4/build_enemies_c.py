"""Procedural Blender toon/cel enemy sprites for Level 4 batch C (ART-L4E3).

Imports shared PNG I/O, bounds, downsampling, and contact-sheet helpers from
assets/level3/build_enemies.py (read-only) without modifying any existing build
script.

Renders three flat-shaded TOON-world enemy sprites (side view facing +X,
matching enemy_sniper and existing enemy sprites so SkinnedSprite flip_h faces
them left in-game; transparent RGBA 8-bit PNGs with heavy black ink outlines,
3-tone cel shading, saturated fills, comic halftone dots, and bouncy cartoon
shapes):
  - enemy_jelly_blob.png       (48x44) -> assets/level4/ and assets/level1/extras/
  - enemy_crayon_sprinter.png  (48x44) -> assets/level4/ and assets/level1/extras/
  - enemy_stamp_press.png      (48x44) -> assets/level4/ and assets/level1/extras/
  - enemies_c_contact.png      (all three at 1x and 3x) -> assets/level4/

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level4/build_enemies_c.py
"""
import math
import os
import sys
import tempfile

import bpy
import numpy as np
from mathutils import Euler, Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
LEVEL3_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "level3"))
if LEVEL3_DIR not in sys.path:
    sys.path.insert(0, LEVEL3_DIR)

import build_enemies as l3  # noqa: E402

if os.environ.get("LEVEL4_OUT"):
    OUT_DIR = os.environ["LEVEL4_OUT"]
    EXTRAS_DIR = os.environ.get("LEVEL1_EXTRAS_OUT") or os.path.join(OUT_DIR, "extras")
else:
    OUT_DIR = SCRIPT_DIR
    EXTRAS_DIR = os.environ.get("LEVEL1_EXTRAS_OUT") or os.path.abspath(
        os.path.join(SCRIPT_DIR, "..", "level1", "extras")
    )

SEED = 4303

ASSETS = {
    "enemy_jelly_blob": {"kind": "sprite", "size": (48, 44)},
    "enemy_crayon_sprinter": {"kind": "sprite", "size": (48, 44)},
    "enemy_stamp_press": {"kind": "sprite", "size": (48, 44)},
}

CONTACT_SHEET_NAME = "enemies_c_contact"

STYLE = {
    "seed": SEED,
    "palette": {
        # Saturated TOON fills + heavy near-black ink
        "ink": "#100C1C",
        "hot_pink": "#FF2E93",
        "hot_pink_deep": "#C8146C",
        "sunny_yellow": "#FFD829",
        "sunny_yellow_deep": "#E59A00",
        "cyan": "#18E0FF",
        "cyan_deep": "#008EC4",
        "violet": "#8A3FFC",
        "violet_deep": "#4E1BA8",
        "mint": "#3BFFB8",
        "white": "#FFFFFF",
        "cream": "#FFF7D6",
    },
    "tones": {
        "shadow_pos": 0.34,
        "highlight_pos": 0.72,
        "shadow_mul": 0.48,
        "midtone_mul": 1.00,
        "highlight_boost": 0.36,
    },
    "halftone": {
        "enabled": True,
        "scale": 8.5,
        "dot_radius": 0.30,
        "shadow_cutoff": 0.46,
        "darken": 0.45,
    },
    "outline": {
        "solidify_thickness": 0.055,
        "pixel_outline_enabled": True,
        "alpha_threshold": 96,
        "rgba": (16, 12, 28, 255),
    },
    "lighting": {
        "key_energy": 820.0,
        "fill_energy": 260.0,
        "rim_energy": 320.0,
        "world_strength": 0.18,
    },
    "render": {
        "engine": "BLENDER_EEVEE_NEXT",
        "samples": 4,
        "supersample": 4,
        "view_transform": "Standard",
        "look": "None",
    },
    "camera": {
        "distance": 18.0,
        "margin": 1.18,
    },
    "contact_sheet": {
        "width": 840,
        "height": 380,
        "scale_large": 3,
        "bg_dark": (18, 16, 36, 255),
        "bg_toon": (255, 226, 92, 255),
        "bg_toon_dot": (255, 186, 56, 255),
        "bg_neon": (14, 12, 32, 255),
        "frame_border": (16, 12, 28, 255),
        "accent_border": (24, 224, 255, 255),
        "label_color": (255, 255, 255, 255),
        "ink_label_color": (16, 12, 28, 255),
    },
}

# ---------------------------------------------------------------------------
# Data-driven geometry parameters (all enemies face +X; flip_h faces left)
# ---------------------------------------------------------------------------

# 1) enemy_jelly_blob (48x44): wobbling hot-pink/violet jelly blob + cyan spout
JELLY_BODY_LOBES = [
    # (x, y, z, rx, ry, rz, color_key, seed, wobble, halftone)
    (0.04, 0.04, 0.08, 1.06, 0.88, 0.94, "hot_pink", 1.2, 0.06, True),
    (0.28, -0.02, -0.04, 0.78, 0.74, 0.72, "hot_pink", 2.7, 0.05, True),
    (-0.26, 0.02, 0.24, 0.68, 0.66, 0.66, "hot_pink", 4.1, 0.05, True),
]

JELLY_SKIRT_LOBES = [
    # Bouncy scalloped cartoon wobble skirt along the bottom (-Z)
    (-0.78, 0.00, -0.66, 0.36, 0.42, 0.38, "violet"),
    (-0.28, -0.04, -0.76, 0.42, 0.46, 0.40, "violet"),
    (0.28, -0.04, -0.74, 0.40, 0.44, 0.38, "violet"),
    (0.76, -0.02, -0.60, 0.34, 0.38, 0.34, "violet"),
]

JELLY_TRAILING_DRIPS = [
    # Trailing wobble blobs at -X reinforcing +X facing
    (-1.18, 0.00, 0.24, 0.24, 0.22, 0.22, "hot_pink"),
    (-1.32, 0.02, -0.22, 0.17, 0.16, 0.16, "violet"),
]

# 2) enemy_crayon_sprinter (48x44): chunky sprinting cyan/yellow wax crayon
CRAYON_WRAPPER_STRIPES = [
    # (x_center, width, color_key)
    (-0.50, 0.16, "ink"),
    (-0.22, 0.18, "hot_pink"),
    (0.32, 0.16, "ink"),
]

CRAYON_SPEED_FINS = [
    # Bouncy cartoon speed streaks / motion puffs behind tail (-X)
    # (points_xz, depth, color_key)
    ([(-0.96, 0.48), (-1.48, 0.78), (-1.20, 0.22)], 0.36, "sunny_yellow"),
    ([(-0.96, -0.48), (-1.48, -0.78), (-1.20, -0.22)], 0.36, "sunny_yellow"),
    ([(-1.02, 0.20), (-1.62, 0.00), (-1.02, -0.20)], 0.40, "hot_pink"),
]

# 3) enemy_stamp_press (48x44): rubber stamp with bulbous handle + 5-nozzle pad
STAMP_NOZZLE_Z = (-0.72, -0.36, 0.00, 0.36, 0.72)

MATS = {}
RENDER_CACHE = {}


def srgb_channel(value):
    value /= 255.0
    return value / 12.92 if value <= 0.04045 else ((value + 0.055) / 1.055) ** 2.4


def color_hex(key_or_hex):
    value = STYLE["palette"].get(key_or_hex, key_or_hex).lstrip("#")
    return tuple(srgb_channel(int(value[i:i + 2], 16)) for i in (0, 2, 4)) + (1.0,)


def shade_rgba(color, factor, boost=0.0):
    if boost > 0.0:
        return tuple(c + (1.0 - c) * boost for c in color[:3]) + (1.0,)
    return tuple(c * factor for c in color[:3]) + (1.0,)


def reset_scene():
    MATS.clear()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = STYLE["render"]["engine"]
    if hasattr(scene, "eevee"):
        scene.eevee.taa_render_samples = STYLE["render"]["samples"]
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    scene.render.film_transparent = True
    scene.view_settings.view_transform = STYLE["render"]["view_transform"]
    scene.view_settings.look = STYLE["render"]["look"]
    scene.view_settings.exposure = 0.0
    scene.view_settings.gamma = 1.0

    world = bpy.data.worlds.new("Level4ToonWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (1.0, 1.0, 1.0, 1.0)
        bg.inputs["Strength"].default_value = STYLE["lighting"]["world_strength"]
    return scene


def make_emission_material(name, color_key, strength=1.0, backface_cull=False):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    emit = nodes.new("ShaderNodeEmission")
    emit.inputs["Color"].default_value = color_hex(color_key)
    emit.inputs["Strength"].default_value = strength
    links.new(emit.outputs["Emission"], out.inputs["Surface"])
    if backface_cull and hasattr(mat, "use_backface_culling"):
        mat.use_backface_culling = True
    return mat


def make_toon_material(name, color_key, use_halftone=True):
    """3-tone constant cel-shaded material with optional comic halftone dots in shadows."""
    base = color_hex(color_key)
    tones = STYLE["tones"]
    ht = STYLE["halftone"]

    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()

    out = nodes.new("ShaderNodeOutputMaterial")
    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (1.0, 1.0, 1.0, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.82
    bsdf.inputs["Metallic"].default_value = 0.0
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.12

    s2rgb = nodes.new("ShaderNodeShaderToRGB")
    ramp = nodes.new("ShaderNodeValToRGB")
    cr = ramp.color_ramp
    cr.interpolation = "CONSTANT"
    cr.elements[0].position = 0.0
    cr.elements[0].color = shade_rgba(base, tones["shadow_mul"])
    cr.elements[1].position = tones["shadow_pos"]
    cr.elements[1].color = shade_rgba(base, tones["midtone_mul"])
    hi = cr.elements.new(tones["highlight_pos"])
    hi.color = shade_rgba(base, 1.0, boost=tones["highlight_boost"])

    links.new(bsdf.outputs["BSDF"], s2rgb.inputs["Shader"])
    links.new(s2rgb.outputs["Color"], ramp.inputs["Fac"])

    if use_halftone and ht["enabled"]:
        # Comic halftone dot grid in XZ object space, masked into the shadow band
        geom = nodes.new("ShaderNodeNewGeometry")
        sep = nodes.new("ShaderNodeSeparateXYZ")
        comb = nodes.new("ShaderNodeCombineXYZ")
        vor = nodes.new("ShaderNodeTexVoronoi")
        vor.feature = "F1"
        vor.inputs["Scale"].default_value = ht["scale"]
        vor.inputs["Randomness"].default_value = 0.0

        dot_lt = nodes.new("ShaderNodeMath")
        dot_lt.operation = "LESS_THAN"
        dot_lt.inputs[1].default_value = ht["dot_radius"]

        lum = nodes.new("ShaderNodeRGBToBW")
        sh_lt = nodes.new("ShaderNodeMath")
        sh_lt.operation = "LESS_THAN"
        sh_lt.inputs[1].default_value = ht["shadow_cutoff"]

        dot_mask = nodes.new("ShaderNodeMath")
        dot_mask.operation = "MULTIPLY"

        mix = nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.inputs["B"].default_value = shade_rgba(base, tones["shadow_mul"] * ht["darken"])

        links.new(geom.outputs["Position"], sep.inputs["Vector"])
        links.new(sep.outputs["X"], comb.inputs["X"])
        links.new(sep.outputs["Z"], comb.inputs["Y"])
        comb.inputs["Z"].default_value = 0.0
        links.new(comb.outputs["Vector"], vor.inputs["Vector"])
        links.new(vor.outputs["Distance"], dot_lt.inputs[0])
        links.new(s2rgb.outputs["Color"], lum.inputs["Color"])
        links.new(lum.outputs["Val"], sh_lt.inputs[0])
        links.new(dot_lt.outputs["Value"], dot_mask.inputs[0])
        links.new(sh_lt.outputs["Value"], dot_mask.inputs[1])
        links.new(dot_mask.outputs["Value"], mix.inputs["Factor"])
        links.new(ramp.outputs["Color"], mix.inputs["A"])
        links.new(mix.outputs["Result"], out.inputs["Surface"])
    else:
        links.new(ramp.outputs["Color"], out.inputs["Surface"])

    return mat


def get_ink_material():
    if "ink_outline" not in MATS:
        MATS["ink_outline"] = make_emission_material(
            "l4c_ink_outline", "ink", strength=1.0, backface_cull=True
        )
    return MATS["ink_outline"]


def get_material(color_key, emission=False, halftone=True, strength=1.0):
    cache_key = (color_key, emission, halftone, round(strength, 2))
    if cache_key in MATS:
        return MATS[cache_key]
    mat_name = f"l4c_{color_key}_{'emit' if emission else 'toon'}_{int(halftone)}"
    if emission:
        m = make_emission_material(mat_name, color_key, strength=strength)
    else:
        m = make_toon_material(mat_name, color_key, use_halftone=halftone)
    MATS[cache_key] = m
    return m


def apply_scale(obj):
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.select_set(False)


def finish_mesh(obj, color_key, outline=True, emission=False, halftone=True,
                smooth=True, thickness=None):
    if obj.type == "MESH":
        for poly in obj.data.polygons:
            poly.use_smooth = smooth
        mat = get_material(color_key, emission=emission, halftone=halftone)
        obj.data.materials.clear()
        obj.data.materials.append(mat)
        if outline:
            obj.data.materials.append(get_ink_material())
            mod = obj.modifiers.new("InkOutline", "SOLIDIFY")
            mod.thickness = -abs(
                thickness if thickness is not None else STYLE["outline"]["solidify_thickness"]
            )
            mod.offset = 0.0
            mod.use_flip_normals = True
            mod.material_offset = 1
            mod.use_even_offset = True
    return obj


def add_sphere(name, loc, scale, color_key, outline=True, emission=False,
               halftone=True, segments=24, rings=14, thickness=None):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=rings, location=loc)
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    apply_scale(obj)
    return finish_mesh(obj, color_key, outline=outline, emission=emission,
                       halftone=halftone, smooth=True, thickness=thickness)


def add_wobbly_blob(name, loc, scale, color_key, seed=1.0, wobble=0.05,
                    outline=True, halftone=True, subdivisions=3, thickness=None):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=subdivisions, radius=1.0, location=loc)
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    apply_scale(obj)
    s = seed + SEED * 0.01
    for v in obj.data.vertices:
        p = v.co
        n = (
            math.sin(p.x * 2.9 + s)
            * math.cos(p.z * 3.1 - s * 0.7)
            * math.sin(p.y * 2.3 + s * 1.1)
        )
        v.co = p * (1.0 + wobble * n)
    obj.data.update()
    return finish_mesh(obj, color_key, outline=outline, emission=False,
                       halftone=halftone, smooth=True, thickness=thickness)


def add_cylinder(name, loc, radius, depth, color_key, axis="X", vertices=24,
                 outline=True, emission=False, halftone=True, thickness=None, rot=(0.0, 0.0, 0.0)):
    if axis == "X":
        base_rot = (0.0, math.pi * 0.5, 0.0)
    elif axis == "Y":
        base_rot = (math.pi * 0.5, 0.0, 0.0)
    else:
        base_rot = (0.0, 0.0, 0.0)
    final_rot = (base_rot[0] + rot[0], base_rot[1] + rot[1], base_rot[2] + rot[2])
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=vertices, radius=radius, depth=depth, location=loc, rotation=final_rot
    )
    obj = bpy.context.object
    obj.name = name
    return finish_mesh(obj, color_key, outline=outline, emission=emission,
                       halftone=halftone, smooth=True, thickness=thickness)


def add_cone(name, loc, r1, r2, depth, color_key, axis="X", vertices=24,
             outline=True, halftone=True, thickness=None):
    if axis == "X":
        rot = (0.0, math.pi * 0.5, 0.0)
    elif axis == "Y":
        rot = (math.pi * 0.5, 0.0, 0.0)
    else:
        rot = (0.0, 0.0, 0.0)
    bpy.ops.mesh.primitive_cone_add(
        vertices=vertices, radius1=r1, radius2=r2, depth=depth, location=loc, rotation=rot
    )
    obj = bpy.context.object
    obj.name = name
    return finish_mesh(obj, color_key, outline=outline, emission=False,
                       halftone=halftone, smooth=True, thickness=thickness)


def add_box(name, loc, dims, color_key, outline=True, emission=False,
            halftone=True, bevel=0.08, rot=(0.0, 0.0, 0.0), thickness=None):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = dims
    apply_scale(obj)
    if bevel > 0.0:
        bmod = obj.modifiers.new("Bevel", "BEVEL")
        bmod.width = bevel
        bmod.segments = 2
    return finish_mesh(obj, color_key, outline=outline, emission=emission,
                       halftone=halftone, smooth=False, thickness=thickness)


def add_prism(name, points_xz, depth, color_key, yoff=0.0, outline=True,
              emission=False, halftone=False, thickness=None):
    pts = [(float(x), float(z)) for x, z in points_xz]
    area = sum(
        pts[i][0] * pts[(i + 1) % len(pts)][1] - pts[(i + 1) % len(pts)][0] * pts[i][1]
        for i in range(len(pts))
    ) * 0.5
    if area < 0.0:
        pts.reverse()
    n = len(pts)
    yf, yb = -depth * 0.5 + yoff, depth * 0.5 + yoff
    verts = [(x, yf, z) for x, z in pts] + [(x, yb, z) for x, z in pts]
    faces = [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))]
    for i in range(n):
        j = (i + 1) % n
        faces.append((i, j, n + j, n + i))
    mesh = bpy.data.meshes.new(name + "_mesh")
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return finish_mesh(obj, color_key, outline=outline, emission=emission,
                       halftone=halftone, smooth=False, thickness=thickness)


def add_torus(name, loc, major_r, minor_r, color_key, axis="X",
              outline=True, halftone=False, thickness=None):
    if axis == "X":
        rot = (0.0, math.pi * 0.5, 0.0)
    elif axis == "Y":
        rot = (math.pi * 0.5, 0.0, 0.0)
    else:
        rot = (0.0, 0.0, 0.0)
    bpy.ops.mesh.primitive_torus_add(
        major_radius=major_r,
        minor_radius=minor_r,
        major_segments=24,
        minor_segments=12,
        location=loc,
        rotation=rot,
    )
    obj = bpy.context.object
    obj.name = name
    return finish_mesh(obj, color_key, outline=outline, emission=False,
                       halftone=halftone, smooth=True, thickness=thickness)


def add_cartoon_eye(prefix, loc, radius=0.22, pupil_offset=(0.06, -0.10, 0.01),
                    brow_angle=None):
    """Bouncy cartoon eye: black ink rim, white sclera, black pupil + white glint."""
    x, y, z = loc
    add_sphere(f"{prefix}_rim", (x, y + 0.03, z),
               (radius * 1.24, radius * 0.45, radius * 1.24),
               "ink", outline=False, emission=True)
    add_sphere(f"{prefix}_white", (x, y, z),
               (radius, radius * 0.48, radius),
               "white", outline=False, emission=True)
    px, py, pz = x + pupil_offset[0], y + pupil_offset[1], z + pupil_offset[2]
    add_sphere(f"{prefix}_pupil", (px, py, pz),
               (radius * 0.48, radius * 0.30, radius * 0.52),
               "ink", outline=False, emission=True)
    add_sphere(f"{prefix}_glint", (px - radius * 0.16, py - 0.05, pz + radius * 0.22),
               (radius * 0.20, radius * 0.16, radius * 0.20),
               "white", outline=False, emission=True)
    if brow_angle is not None:
        add_box(
            f"{prefix}_brow",
            (x, y - 0.14, z + radius * 1.05),
            (radius * 2.1, 0.14, radius * 0.42),
            "ink",
            outline=False,
            emission=True,
            bevel=0.0,
            rot=(0.0, brow_angle, 0.0),
        )


def add_lights():
    """High-contrast toon lighting: strong upper-left key + cool lower-right fill."""
    lg = STYLE["lighting"]
    specs = (
        ("Key", (-2.6, -6.2, 5.2), lg["key_energy"], (1.0, 0.98, 0.94), 1.8),
        ("Fill", (4.2, -3.5, -3.0), lg["fill_energy"], (0.78, 0.92, 1.0), 3.0),
        ("Rim", (3.8, 3.5, 4.0), lg["rim_energy"], (1.0, 0.92, 1.0), 2.5),
    )
    for name, loc, energy, col, size in specs:
        data = bpy.data.lights.new(name, "POINT")
        data.energy = energy
        data.color = col
        data.shadow_soft_size = size
        obj = bpy.data.objects.new(name, data)
        obj.location = loc
        bpy.context.collection.objects.link(obj)


def apply_toon_ink_outline(arr):
    """Apply a crisp 8-connected heavy black ink silhouette outline."""
    ol = STYLE["outline"]
    if not ol["pixel_outline_enabled"]:
        return arr
    h, w, _ = arr.shape
    thresh = ol["alpha_threshold"]
    ink = np.array(ol["rgba"], dtype=np.uint8)
    mask = arr[:, :, 3] >= thresh

    dilated = mask.copy()
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            if dy == 0 and dx == 0:
                continue
            shifted = np.zeros_like(mask)
            sy0, sy1 = max(0, dy), h + min(0, dy)
            sx0, sx1 = max(0, dx), w + min(0, dx)
            shifted[sy0:sy1, sx0:sx1] = mask[sy0 - dy:sy1 - dy, sx0 - dx:sx1 - dx]
            dilated |= shifted

    border = dilated & (~mask)
    out = arr.copy()
    out[border] = ink
    out[~dilated] = 0
    return out


def render_sprite(name):
    width, height = ASSETS[name]["size"]
    ss = STYLE["render"]["supersample"]
    scene = bpy.context.scene
    scene.render.resolution_x = width * ss
    scene.render.resolution_y = height * ss
    scene.render.resolution_percentage = 100

    minx, maxx, minz, maxz = l3.xz_bounds(l3.geometry_objects())
    cx = (minx + maxx) * 0.5
    cz = (minz + maxz) * 0.5
    aspect = width / float(height)
    margin = STYLE["camera"]["margin"]
    ortho = max((maxx - minx) * margin, (maxz - minz) * margin * aspect)

    cam_data = bpy.data.cameras.new(name + "_cam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = ortho
    cam_data.clip_start = 0.1
    cam_data.clip_end = 100.0
    cam_obj = bpy.data.objects.new(name + "_cam", cam_data)
    cam_obj.location = (cx, -STYLE["camera"]["distance"], cz)
    cam_obj.rotation_euler = Euler((math.radians(90.0), 0.0, 0.0), "XYZ")
    bpy.context.collection.objects.link(cam_obj)
    scene.camera = cam_obj

    add_lights()

    with tempfile.NamedTemporaryFile(suffix=".png", delete=False) as tf:
        tmp_path = tf.name
    try:
        scene.render.filepath = tmp_path
        bpy.ops.render.render(write_still=True)
        hi = l3.read_png_rgba(tmp_path)
    finally:
        if os.path.exists(tmp_path):
            os.remove(tmp_path)

    arr = l3.downsample_premultiplied(hi, ss)
    arr = apply_toon_ink_outline(arr)

    out_path = os.path.join(OUT_DIR, name + ".png")
    l3.write_png(out_path, arr)
    extras_path = os.path.join(EXTRAS_DIR, name + ".png")
    l3.write_png(extras_path, arr)
    RENDER_CACHE[name] = arr
    print(
        f"level4 enemies_c rendered {name} ({arr.shape[1]}x{arr.shape[0]}) -> {out_path} & {extras_path}",
        flush=True,
    )
    return arr


# ---------------------------------------------------------------------------
# Enemy Builders (side view facing +X; SkinnedSprite flip_h faces left in-game)
# ---------------------------------------------------------------------------

def build_enemy_jelly_blob():
    """48x44 wobbling hot-pink/violet toon jelly blob with cyan shooter spout."""
    reset_scene()

    # Main bouncy gelatinous dome
    for idx, (x, y, z, rx, ry, rz, ck, sd, wb, ht) in enumerate(JELLY_BODY_LOBES):
        add_wobbly_blob(
            f"jelly_body_{idx}", (x, y, z), (rx, ry, rz), ck,
            seed=sd, wobble=wb, outline=True, halftone=ht, subdivisions=3,
        )

    # Scalloped violet wobble skirt along the bottom
    for idx, (x, y, z, rx, ry, rz, ck) in enumerate(JELLY_SKIRT_LOBES):
        add_sphere(f"jelly_skirt_{idx}", (x, y, z), (rx, ry, rz), ck,
                   outline=True, halftone=True, segments=20, rings=12)

    # Trailing jelly droplets at -X (reinforces +X facing)
    for idx, (x, y, z, rx, ry, rz, ck) in enumerate(JELLY_TRAILING_DRIPS):
        add_sphere(f"jelly_drip_{idx}", (x, y, z), (rx, ry, rz), ck,
                   outline=True, halftone=False, segments=16, rings=10)

    # Sunny-yellow bouncy crown jiggle bubble on top
    add_sphere("jelly_crest", (-0.12, -0.18, 0.96), (0.36, 0.30, 0.24),
               "sunny_yellow", outline=True, halftone=False)

    # Glossy white cartoon jelly highlight on upper-left dome
    add_sphere("jelly_shine_big", (-0.36, -0.78, 0.44), (0.28, 0.14, 0.16),
               "white", outline=False, emission=True)
    add_sphere("jelly_shine_dot", (-0.64, -0.70, 0.16), (0.11, 0.10, 0.11),
               "white", outline=False, emission=True)

    # Forward cyan shooter spout (+X) telegraphing aimed single shots
    add_torus("jelly_spout_ring", (0.98, -0.14, -0.18), 0.24, 0.09,
              "sunny_yellow", axis="X", outline=True, halftone=False)
    add_sphere("jelly_spout_orb", (1.08, -0.14, -0.18), (0.18, 0.18, 0.18),
               "cyan", outline=False, emission=True)

    # Expressive cartoon eyes facing +X
    add_cartoon_eye("jelly_eye_front", (0.48, -0.76, 0.24), radius=0.26,
                    pupil_offset=(0.08, -0.10, 0.00))
    add_cartoon_eye("jelly_eye_side", (0.04, -0.82, 0.20), radius=0.22,
                    pupil_offset=(0.07, -0.10, 0.00))

    return render_sprite("enemy_jelly_blob")


def build_enemy_crayon_sprinter():
    """48x44 chunky sprinting cyan wax crayon with yellow wrapper and speed fins."""
    reset_scene()

    # Main cyan wax crayon cylinder body (horizontal along X)
    add_cylinder("crayon_body", (0.06, 0.0, 0.0), 0.56, 1.85, "cyan",
                 axis="X", vertices=28, outline=True, halftone=True)

    # Sharp conical cyan wax tip pointing +X
    add_cone("crayon_tip", (1.30, 0.0, 0.0), 0.56, 0.08, 0.72, "cyan",
             axis="X", vertices=28, outline=True, halftone=True)
    add_sphere("crayon_tip_cap", (1.64, 0.0, 0.0), (0.11, 0.11, 0.11),
               "white", outline=False, emission=True)

    # Sunny-yellow paper wrapper sleeve around the middle
    add_cylinder("crayon_wrapper", (-0.06, 0.0, 0.0), 0.62, 1.18, "sunny_yellow",
                 axis="X", vertices=28, outline=True, halftone=True)

    # Classic crayon wrapper ink/hot-pink bands
    for idx, (xc, wd, ck) in enumerate(CRAYON_WRAPPER_STRIPES):
        add_cylinder(
            f"crayon_band_{idx}", (xc, 0.0, 0.0), 0.645, wd, ck,
            axis="X", vertices=28, outline=False,
            emission=(ck == "ink"), halftone=False,
        )

    # Violet wax tail cap at -X
    add_cylinder("crayon_tail_cap", (-0.92, 0.0, 0.0), 0.54, 0.24, "violet",
                 axis="X", vertices=24, outline=True, halftone=True)

    # Bouncy cartoon speed streaks / motion fins trailing behind (-X)
    for idx, (pts, depth, ck) in enumerate(CRAYON_SPEED_FINS):
        add_prism(f"crayon_fin_{idx}", pts, depth, ck, yoff=0.04,
                  outline=True, emission=False, halftone=False, thickness=0.05)

    # Glossy white wax highlight along top of crayon
    add_box("crayon_wax_shine", (0.45, -0.44, 0.36), (0.85, 0.14, 0.12),
            "white", outline=False, emission=True, bevel=0.04)

    # Determined cartoon sprinter eyes on the wrapper looking +X
    add_cartoon_eye("crayon_eye", (0.06, -0.60, 0.06), radius=0.25,
                    pupil_offset=(0.08, -0.10, -0.01), brow_angle=math.radians(16.0))

    return render_sprite("enemy_crayon_sprinter")


def build_enemy_stamp_press():
    """48x44 chunky cartoon rubber stamp facing +X with 5-nozzle fan die pad."""
    reset_scene()

    # Ergonomic bulbous violet handle knob at -X
    add_sphere("stamp_knob", (-1.02, 0.0, 0.0), (0.48, 0.48, 0.56), "violet",
               outline=True, halftone=True, segments=24, rings=14)
    add_sphere("stamp_knob_shine", (-1.12, -0.36, 0.26), (0.16, 0.10, 0.14),
               "white", outline=False, emission=True)

    # Tapered handle neck connecting knob to stamp base
    add_cylinder("stamp_neck", (-0.54, 0.0, 0.0), 0.30, 0.58, "violet",
                 axis="X", vertices=24, outline=True, halftone=True)

    # Sunny-yellow spring collar ring
    add_torus("stamp_collar", (-0.28, 0.0, 0.0), 0.38, 0.13, "sunny_yellow",
              axis="X", outline=True, halftone=False)

    # Chunky beveled cyan stamp body block
    add_box("stamp_block", (0.20, 0.0, 0.0), (0.76, 0.88, 1.56), "cyan",
            outline=True, halftone=True, bevel=0.10)

    # Top sunny-yellow accent cap stripe on the stamp block
    add_box("stamp_top_trim", (0.20, -0.02, 0.72), (0.72, 0.90, 0.20),
            "sunny_yellow", outline=True, halftone=False, bevel=0.05)

    # Thick hot-pink rubber die pad on the front (+X) stamping face
    add_box("stamp_rubber_pad", (0.76, 0.0, 0.0), (0.36, 0.94, 1.76), "hot_pink",
            outline=True, halftone=True, bevel=0.06)

    # 5 protruding ink-jet nozzle nubs along +X (foreshadowing the 5-bullet fan)
    for idx, nz in enumerate(STAMP_NOZZLE_Z):
        ck = "sunny_yellow" if idx % 2 == 0 else "cyan"
        add_cylinder(
            f"stamp_nozzle_{idx}", (1.04, 0.0, nz), 0.12, 0.26, ck,
            axis="X", vertices=16, outline=True, halftone=False, thickness=0.04,
        )
        add_sphere(
            f"stamp_nozzle_tip_{idx}", (1.16, 0.0, nz), (0.09, 0.09, 0.09),
            "white", outline=False, emission=True,
        )

    # Menacing cartoon eyes on the cyan stamp block looking +X
    add_cartoon_eye("stamp_eye_upper", (0.24, -0.46, 0.28), radius=0.22,
                    pupil_offset=(0.07, -0.09, 0.00), brow_angle=math.radians(14.0))
    add_cartoon_eye("stamp_eye_lower", (0.24, -0.46, -0.26), radius=0.18,
                    pupil_offset=(0.06, -0.09, 0.00))

    return render_sprite("enemy_stamp_press")


# ---------------------------------------------------------------------------
# Contact sheet (all three enemies at 1x and 3x on busy toon & dark neon swatches)
# ---------------------------------------------------------------------------

def _fill_halftone_panel(canvas, y0, y1, x0, x1, base_rgba, dot_rgba, step=10, radius=3):
    canvas[y0:y1, x0:x1] = base_rgba
    yy, xx = np.ogrid[y0:y1, x0:x1]
    dy = ((yy - y0) % step) - step * 0.5
    dx = ((xx - x0) % step) - step * 0.5
    dots = (dx * dx + dy * dy) <= (radius * radius)
    canvas[y0:y1, x0:x1][dots] = dot_rgba


def build_contact_sheet():
    cs = STYLE["contact_sheet"]
    w, h = cs["width"], cs["height"]
    canvas = np.zeros((h, w, 4), dtype=np.uint8)
    canvas[:, :] = cs["bg_dark"]

    l3.draw_text(canvas, 28, 18, "LEVEL 4 TOON ENEMIES C - 1X AND 3X", cs["label_color"], scale=2)

    order = ("enemy_jelly_blob", "enemy_crayon_sprinter", "enemy_stamp_press")
    col_w = (w - 56) // 3
    scale_big = cs["scale_large"]

    for idx, key in enumerate(order):
        sprite = RENDER_CACHE[key]
        sh, sw = sprite.shape[:2]
        x0 = 28 + idx * col_w
        panel_w = col_w - 16
        panel_y0, panel_y1 = 52, h - 22

        # Upper 3x preview over a busy comic halftone toon swatch
        split_y = panel_y0 + 216
        _fill_halftone_panel(
            canvas, panel_y0, split_y, x0, x0 + panel_w,
            cs["bg_toon"], cs["bg_toon_dot"], step=10, radius=3,
        )
        # Lower 1x preview split between dark neon swatch and bright toon swatch
        canvas[split_y:panel_y1, x0:x0 + panel_w] = cs["bg_neon"]
        mid_x = x0 + panel_w // 2
        _fill_halftone_panel(
            canvas, split_y, panel_y1, mid_x, x0 + panel_w,
            cs["bg_toon"], cs["bg_toon_dot"], step=8, radius=2,
        )

        # Heavy black ink frame + cyan neon accent
        canvas[panel_y0:panel_y0 + 3, x0:x0 + panel_w] = cs["frame_border"]
        canvas[panel_y1 - 3:panel_y1, x0:x0 + panel_w] = cs["frame_border"]
        canvas[panel_y0:panel_y1, x0:x0 + 3] = cs["frame_border"]
        canvas[panel_y0:panel_y1, x0 + panel_w - 3:x0 + panel_w] = cs["frame_border"]
        canvas[split_y - 1:split_y + 1, x0:x0 + panel_w] = cs["frame_border"]

        short_name = key.replace("enemy_", "").replace("_", " ").upper()
        l3.draw_text(canvas, x0 + 10, panel_y0 + 10, f"{short_name} {sw}X{sh}",
                     cs["ink_label_color"], scale=1)

        bw, bh = sw * scale_big, sh * scale_big
        bx = x0 + (panel_w - bw) // 2
        by = panel_y0 + 30 + ((split_y - panel_y0 - 38) - bh) // 2
        l3.alpha_blit(canvas, sprite, bx, by, scale=scale_big)
        l3.draw_text(canvas, x0 + 10, split_y - 14, "3X", cs["ink_label_color"], scale=1)

        # 1x on dark neon (left half) and 1x on busy toon (right half)
        oy = split_y + ((panel_y1 - split_y) - sh) // 2
        ox_left = x0 + ((mid_x - x0) - sw) // 2
        ox_right = mid_x + ((x0 + panel_w - mid_x) - sw) // 2
        l3.alpha_blit(canvas, sprite, ox_left, oy, scale=1)
        l3.alpha_blit(canvas, sprite, ox_right, oy, scale=1)
        l3.draw_text(canvas, x0 + 8, split_y + 6, "1X NEON", cs["accent_border"], scale=1)
        l3.draw_text(canvas, mid_x + 8, split_y + 6, "1X TOON", cs["ink_label_color"], scale=1)

    out_path = os.path.join(OUT_DIR, CONTACT_SHEET_NAME + ".png")
    l3.write_png(out_path, canvas)
    print(f"level4 enemies_c rendered {CONTACT_SHEET_NAME} ({w}x{h}) -> {out_path}", flush=True)
    return canvas


BUILDERS = {
    "enemy_jelly_blob": build_enemy_jelly_blob,
    "enemy_crayon_sprinter": build_enemy_crayon_sprinter,
    "enemy_stamp_press": build_enemy_stamp_press,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    os.makedirs(EXTRAS_DIR, exist_ok=True)
    for _, fn in BUILDERS.items():
        fn()
    build_contact_sheet()


if __name__ == "__main__":
    main()
