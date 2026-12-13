"""Procedural Blender Cel Shock (toon) enemy bullet sprites for Level 4 (ART-L4BUL).

Imports shared cel-shading, primitive, and scene helpers from
assets/level4/build_enemies_a.py and PNG I/O, downsampling, and contact-sheet
helpers from assets/level3/build_enemies.py (both read-only).

Renders five high-readability cel-shaded cartoon enemy bullet sprites (side view
facing +X, transparent 8-bit RGBA PNGs with flat cel shading, bright hot cores,
and heavy black ink outlines so they stay unmistakable against saturated Level 4
backgrounds):
  - bullet_enemy_round.png   (18x18) glossy cartoon ink ball with hot white core
  - bullet_enemy_violet.png  (16x16) smaller violet paint drop
  - bullet_enemy_needle.png  (28x9)  sharpened pencil-tip shard pointing right
  - bullet_enemy_big.png     (34x34) slow wobbly paint-splat orb
  - bullet_enemy_curve.png   (14x14) small star-shaped spark
  - bullets_contact.png      (all five at 1x and 3x on a Level 4 background crop)

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level4/build_bullets.py
"""
import copy
import importlib.util
import math
import os
import tempfile

import bpy
import numpy as np
from mathutils import Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
ASSETS_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, ".."))


def _load_helper(module_name, rel_path):
    full_path = os.path.join(ASSETS_DIR, rel_path)
    spec = importlib.util.spec_from_file_location(module_name, full_path)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


l3 = _load_helper("level3_build_enemies", os.path.join("level3", "build_enemies.py"))
l4a = _load_helper("level4_build_enemies_a", os.path.join("level4", "build_enemies_a.py"))
toon_aud = l4a.toon_aud

OUT_DIR = os.environ.get("LEVEL4_OUT") or SCRIPT_DIR

SEED = 4407

ASSETS = {
    "bullet_enemy_round": {"kind": "sprite", "size": (18, 18), "margin": 1.34},
    "bullet_enemy_violet": {"kind": "sprite", "size": (16, 16), "margin": 1.28},
    "bullet_enemy_needle": {"kind": "sprite", "size": (28, 9), "margin": 1.26},
    "bullet_enemy_big": {"kind": "sprite", "size": (34, 34), "margin": 1.18},
    "bullet_enemy_curve": {"kind": "sprite", "size": (14, 14), "margin": 1.32},
}

CONTACT_SHEET_NAME = "bullets_contact"

STYLE = copy.deepcopy(l4a.STYLE)
STYLE["seed"] = SEED
STYLE["palette"].update({
    # Deep comic ink + glossy highlight tones for bullet_enemy_round
    "ink_gloss": "#1f1838",
    "ink_mid": "#342860",
    "ink_rim_pop": "#ff2e88",
    # Bright luminous violet paint tones (higher luminance than L4 purple skies)
    "violet_paint": "#b84dff",
    "violet_bright": "#df96ff",
    "violet_core": "#fff4ff",
    # Sharpened cartoon pencil shard tones (warm yellow/wood/eraser vs cool skies)
    "pencil_yellow": "#ffe024",
    "pencil_amber": "#ff9e14",
    "pencil_wood": "#ffd9a0",
    "pencil_eraser": "#ff5c93",
    "pencil_ferrule": "#dce6f5",
    "pencil_lead": "#181426",
    # Wobbly paint-splat orb tones (vivid pop coral-orange + lemon core)
    "splat_orange": "#ff4824",
    "splat_coral": "#ff7a29",
    "splat_yellow": "#ffe838",
    "splat_core": "#fffce8",
    # Star-shaped spark tones (electric gold-yellow + pure white core)
    "spark_gold": "#ffe62e",
    "spark_orange": "#ff9c14",
    "spark_core": "#ffffff",
})
STYLE["render"].update({
    "engine": "BLENDER_EEVEE_NEXT",
    "samples": 8,
    "supersample": 4,
})
STYLE["outline"].update({
    "mesh_thickness": 0.065,
    "post_enabled": True,
    "post_rgba": (10, 8, 18, 255),
    "alpha_threshold": 52,
    "interior_alpha_floor": 244,
})
STYLE["halftone"]["enabled"] = False
STYLE["contact_sheet"].update({
    "width": 860,
    "height": 360,
    "scale_large": 3,
    "bg_crop_dir": os.path.join("track", "s01_ink_gate"),
    "bg_crop_offset": (380, 260),
    "bg_fallback": (118, 52, 102, 255),
    "header_bg": (14, 10, 24, 210),
    "frame_border": (10, 8, 18, 255),
    "label_color": (255, 224, 46, 255),
    "sub_label_color": (255, 255, 255, 255),
})

MATS = {}
RENDER_CACHE = {}


def color_hex(key_or_hex):
    value = STYLE["palette"].get(key_or_hex, key_or_hex).lstrip("#")
    return tuple(toon_aud.srgb_channel(int(value[i:i + 2], 16)) for i in (0, 2, 4)) + (1.0,)


def reset_scene():
    MATS.clear()
    scene = l4a.reset_scene()
    if hasattr(scene, "eevee"):
        scene.eevee.taa_render_samples = STYLE["render"]["samples"]
    return scene


def make_cel_material(color_key, emission=False, strength=1.0):
    cache_key = ("emit" if emission else "cel", color_key, strength)
    if cache_key in MATS:
        return MATS[cache_key]
    base = color_hex(color_key)
    mat = bpy.data.materials.new(f"l4bul_{cache_key[0]}_{color_key}")
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")

    if emission:
        em = nodes.new("ShaderNodeEmission")
        em.inputs["Color"].default_value = base
        em.inputs["Strength"].default_value = strength
        links.new(em.outputs["Emission"], out.inputs["Surface"])
    else:
        bsdf = nodes.new("ShaderNodeBsdfPrincipled")
        shader_rgb = nodes.new("ShaderNodeShaderToRGB")
        ramp = nodes.new("ShaderNodeValToRGB")
        bsdf.inputs["Base Color"].default_value = base
        bsdf.inputs["Roughness"].default_value = STYLE["materials"]["roughness"]
        bsdf.inputs["Metallic"].default_value = STYLE["materials"]["metallic"]
        if "Specular IOR Level" in bsdf.inputs:
            bsdf.inputs["Specular IOR Level"].default_value = STYLE["materials"]["specular"]

        t = STYLE["tones"]
        cr = ramp.color_ramp
        cr.interpolation = "CONSTANT"
        cr.elements.remove(cr.elements[1])
        first = cr.elements[0]
        first.position = t["shadow_pos"]
        first.color = toon_aud.shade_rgba(base, t["shadow_mul"])
        mid = cr.elements.new(t["mid_pos"])
        mid.color = toon_aud.shade_rgba(base, t["mid_mul"])
        high = cr.elements.new(t["high_pos"])
        high.color = toon_aud.shade_rgba(base, t["high_mul"])

        links.new(bsdf.outputs["BSDF"], shader_rgb.inputs["Shader"])
        links.new(shader_rgb.outputs["Color"], ramp.inputs["Fac"])
        links.new(ramp.outputs["Color"], out.inputs["Surface"])

    MATS[cache_key] = mat
    return mat


def ink_outline_material():
    if "ink_outline" in MATS:
        return MATS["ink_outline"]
    mat = make_cel_material("ink", emission=True, strength=1.0)
    if hasattr(mat, "use_backface_culling"):
        mat.use_backface_culling = True
    MATS["ink_outline"] = mat
    return mat


def finish_mesh(obj, color_key, outline=True, thickness=None, emission=False, strength=1.0, smooth=True):
    if obj.type == "MESH":
        for poly in obj.data.polygons:
            poly.use_smooth = smooth
        mat = make_cel_material(color_key, emission=emission, strength=strength)
        if obj.data.materials:
            obj.data.materials[0] = mat
        else:
            obj.data.materials.append(mat)
        if outline:
            obj.data.materials.append(ink_outline_material())
            mod = obj.modifiers.new("InkOutline", "SOLIDIFY")
            thick = thickness if thickness is not None else STYLE["outline"]["mesh_thickness"]
            mod.thickness = -abs(thick)
            mod.offset = 0.0
            mod.use_flip_normals = True
            mod.material_offset = 1
            mod.use_even_offset = True
    return obj


def sphere(name, loc, scale, color_key, rot=(0.0, 0.0, 0.0), outline=True, thickness=None, emission=False, strength=1.0, segs=28, rings=16):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, location=loc)
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    obj.rotation_euler = rot
    l4a.apply_scale(obj)
    return finish_mesh(obj, color_key, outline=outline, thickness=thickness, emission=emission, strength=strength, smooth=True)


def cyl(name, loc, radius, depth, color_key, axis="X", rot=None, vertices=24, outline=True, thickness=None, emission=False, strength=1.0):
    if rot is None:
        rot = (
            (math.pi * 0.5, 0.0, 0.0) if axis == "Y"
            else ((0.0, math.pi * 0.5, 0.0) if axis == "X" else (0.0, 0.0, 0.0))
        )
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.object
    obj.name = name
    return finish_mesh(obj, color_key, outline=outline, thickness=thickness, emission=emission, strength=strength, smooth=True)


def cone(name, loc, r1, r2, depth, direction, color_key, vertices=16, outline=True, thickness=None, emission=False, strength=1.0):
    bpy.ops.mesh.primitive_cone_add(vertices=vertices, radius1=r1, radius2=r2, depth=depth, location=loc)
    obj = bpy.context.object
    obj.name = name
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = Vector(direction).normalized().to_track_quat("Z", "Y")
    return finish_mesh(obj, color_key, outline=outline, thickness=thickness, emission=emission, strength=strength, smooth=True)


def torus(name, loc, major_r, minor_r, color_key, rot=(0.0, 0.0, 0.0), major_seg=28, minor_seg=12, outline=True, thickness=None, emission=False, strength=1.0):
    bpy.ops.mesh.primitive_torus_add(
        major_segments=major_seg,
        minor_segments=minor_seg,
        major_radius=major_r,
        minor_radius=minor_r,
        location=loc,
        rotation=rot,
    )
    obj = bpy.context.object
    obj.name = name
    return finish_mesh(obj, color_key, outline=outline, thickness=thickness, emission=emission, strength=strength, smooth=True)


def apply_heavy_bullet_outline(arr):
    """Apply a crisp 1px heavy black ink outline around the bullet silhouette."""
    ol = STYLE["outline"]
    if not ol["post_enabled"]:
        return arr
    h, w, _ = arr.shape
    thresh = ol["alpha_threshold"]
    ink_rgba = np.array(ol["post_rgba"], dtype=np.uint8)
    mask = arr[:, :, 3] >= thresh

    dilated = mask.copy()
    for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
        shifted = np.zeros_like(mask)
        sy0 = max(0, dy)
        sy1 = h + min(0, dy)
        sx0 = max(0, dx)
        sx1 = w + min(0, dx)
        shifted[sy0:sy1, sx0:sx1] = mask[sy0 - dy:sy1 - dy, sx0 - dx:sx1 - dx]
        dilated |= shifted

    border = dilated & (~mask)
    out = arr.copy()
    out[mask, 3] = np.maximum(out[mask, 3], ol["interior_alpha_floor"])
    out[border] = ink_rgba
    out[~dilated] = 0
    return out


def render_sprite(name):
    spec = ASSETS[name]
    width, height = spec["size"]
    ss = STYLE["render"]["supersample"]
    scene = bpy.context.scene
    scene.render.resolution_x = width * ss
    scene.render.resolution_y = height * ss
    scene.render.resolution_percentage = 100

    minx, maxx, minz, maxz = l4a.xz_bounds(l4a.geometry_objects())
    cx = (minx + maxx) * 0.5
    cz = (minz + maxz) * 0.5
    aspect = width / float(height)
    margin = spec["margin"]
    ortho = max((maxx - minx) * margin, (maxz - minz) * margin * aspect)

    cam_data = bpy.data.cameras.new(name + "_cam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = ortho
    cam_data.clip_start = 0.1
    cam_data.clip_end = STYLE["camera"]["clip_end"]
    cam_obj = bpy.data.objects.new(name + "_cam", cam_data)
    cam_obj.location = (cx, -STYLE["camera"]["distance"], cz)
    toon_aud.point_camera(cam_obj, (cx, 0.0, cz))
    bpy.context.collection.objects.link(cam_obj)
    scene.camera = cam_obj

    l4a.add_lights()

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
    arr = apply_heavy_bullet_outline(arr)

    out_path = os.path.join(OUT_DIR, name + ".png")
    l3.write_png(out_path, arr)
    RENDER_CACHE[name] = arr
    print(f"level4 bullets rendered {name} ({arr.shape[1]}x{arr.shape[0]}) -> {out_path}", flush=True)
    return arr


# ---------------------------------------------------------------------------
# Bullet Builders (all side view facing +X, Cel Shock flat toon shading)
# ---------------------------------------------------------------------------

def build_bullet_enemy_round():
    """18x18 glossy cartoon ink ball with a hot white core and thick black outline."""
    reset_scene()

    # Thick heavy black comic outline collar around the glossy ink ball
    torus(
        "round_ink_collar",
        (0.0, 0.10, 0.0),
        0.96,
        0.18,
        "ink",
        rot=(math.radians(90.0), 0.0, 0.0),
        outline=False,
        emission=True,
    )
    # Glossy cartoon ink-indigo main ball
    sphere(
        "round_body",
        (0.0, 0.0, 0.0),
        (0.94, 0.86, 0.94),
        "ink_mid",
        outline=True,
        thickness=0.10,
    )
    # Pop comic hot-pink inner energy ring separating dark ink rim from hot core
    torus(
        "round_pop_ring",
        (0.02, -0.54, 0.0),
        0.58,
        0.13,
        "ink_rim_pop",
        rot=(math.radians(90.0), 0.0, 0.0),
        outline=False,
        emission=True,
        strength=1.15,
    )
    # Blazing hot pure-white cartoon core centered for instant readability
    sphere(
        "round_core",
        (0.02, -0.72, 0.0),
        (0.46, 0.28, 0.46),
        "white",
        outline=False,
        emission=True,
        strength=1.25,
    )
    # Crisp upper-left cartoon glossy highlight pill
    sphere(
        "round_gloss",
        (-0.38, -0.84, 0.42),
        (0.20, 0.10, 0.13),
        "white",
        rot=(0.0, math.radians(-32.0), 0.0),
        outline=False,
        emission=True,
        strength=1.2,
    )

    return render_sprite("bullet_enemy_round")


def build_bullet_enemy_violet():
    """16x16 smaller violet paint drop facing +X."""
    reset_scene()

    # Plump bulbous violet paint-drop head (+X)
    sphere(
        "violet_head",
        (0.14, 0.0, 0.0),
        (0.84, 0.78, 0.82),
        "violet_paint",
        outline=True,
        thickness=0.10,
    )
    # Tapered cartoon paint-drop tail trailing -X so it reads as a directional drop
    cone(
        "violet_tail",
        (-0.56, 0.0, 0.0),
        0.54,
        0.08,
        0.84,
        (-1.0, 0.0, 0.0),
        "violet_paint",
        vertices=18,
        outline=True,
        thickness=0.09,
    )
    # Luminous lavender mid-glow dome facing camera (-Y)
    sphere(
        "violet_mid_glow",
        (0.14, -0.52, 0.0),
        (0.56, 0.32, 0.54),
        "violet_bright",
        outline=False,
        emission=True,
        strength=1.15,
    )
    # Hot pale-white paint core
    sphere(
        "violet_core",
        (0.18, -0.74, 0.02),
        (0.34, 0.20, 0.32),
        "violet_core",
        outline=False,
        emission=True,
        strength=1.25,
    )
    # Glossy cartoon paint highlight dot on upper-left cheek
    sphere(
        "violet_glint",
        (-0.18, -0.78, 0.34),
        (0.15, 0.09, 0.11),
        "white",
        rot=(0.0, math.radians(-24.0), 0.0),
        outline=False,
        emission=True,
        strength=1.2,
    )

    return render_sprite("bullet_enemy_violet")


def build_bullet_enemy_needle():
    """28x9 sharpened pencil-tip shard pointing right (+X)."""
    reset_scene()

    # Pink cartoon eraser stub at the left tail (-X)
    cyl(
        "pencil_eraser",
        (-1.26, 0.0, 0.0),
        0.30,
        0.36,
        "pencil_eraser",
        axis="X",
        vertices=14,
        outline=True,
        thickness=0.075,
    )
    # Bright silver metal ferrule band between eraser and shaft
    cyl(
        "pencil_ferrule",
        (-0.96, 0.0, 0.0),
        0.32,
        0.26,
        "pencil_ferrule",
        axis="X",
        vertices=14,
        outline=True,
        thickness=0.065,
        emission=True,
        strength=1.05,
    )
    # Iconic hexagonal sunny-yellow pencil shaft body
    cyl(
        "pencil_shaft",
        (-0.22, 0.0, 0.0),
        0.31,
        1.24,
        "pencil_yellow",
        axis="X",
        vertices=6,
        outline=True,
        thickness=0.075,
    )
    # Bright white cartoon specular stripe along upper pencil facet
    cyl(
        "pencil_stripe",
        (-0.22, -0.27, 0.12),
        0.075,
        1.14,
        "white",
        axis="X",
        vertices=8,
        outline=False,
        emission=True,
        strength=1.2,
    )
    # Sharpened pale-wood cone tapering toward +X
    cone(
        "pencil_wood",
        (0.74, 0.0, 0.0),
        0.31,
        0.10,
        0.74,
        (1.0, 0.0, 0.0),
        "pencil_wood",
        vertices=14,
        outline=True,
        thickness=0.065,
        emission=True,
        strength=1.05,
    )
    # Sharp graphite lead point facing +X
    cone(
        "pencil_lead",
        (1.26, 0.0, 0.0),
        0.11,
        0.015,
        0.36,
        (1.0, 0.0, 0.0),
        "pencil_lead",
        vertices=12,
        outline=False,
        emission=True,
        strength=1.0,
    )
    # Razor-bright white glint right near the sharpened tip for crisp +X read
    sphere(
        "pencil_tip_glint",
        (0.96, -0.24, 0.06),
        (0.18, 0.06, 0.06),
        "white",
        outline=False,
        emission=True,
        strength=1.25,
    )

    return render_sprite("bullet_enemy_needle")


def build_bullet_enemy_big():
    """34x34 slow wobbly paint-splat orb with hot core and heavy comic ink outline."""
    reset_scene()

    # Central plump wobbly paint-splat body (warm coral-orange contrasts with L4 skies)
    sphere(
        "splat_main",
        (0.0, 0.02, 0.0),
        (1.10, 0.88, 1.08),
        "splat_orange",
        outline=True,
        thickness=0.095,
    )
    # 7 asymmetric wobbly paint-splat lobes around the rim for unmistakable splat silhouette
    lobe_specs = [
        (0.0, 0.88, 0.44, 0.40, "splat_orange"),
        (52.0, 0.94, 0.36, 0.34, "splat_coral"),
        (106.0, 0.84, 0.42, 0.38, "splat_orange"),
        (158.0, 0.96, 0.38, 0.32, "splat_coral"),
        (210.0, 0.86, 0.44, 0.38, "splat_orange"),
        (264.0, 0.92, 0.36, 0.34, "splat_coral"),
        (316.0, 0.88, 0.40, 0.36, "splat_orange"),
    ]
    for idx, (deg, dist, rx, rz, col) in enumerate(lobe_specs):
        ang = math.radians(deg)
        lx = math.cos(ang) * dist
        lz = math.sin(ang) * dist
        sphere(
            f"splat_lobe_{idx}",
            (lx, 0.04, lz),
            (rx, 0.42, rz),
            col,
            rot=(0.0, -ang, 0.0),
            outline=True,
            thickness=0.085,
        )

    # 3 small peripheral cartoon paint droplets clinging near the splat edge
    drop_specs = [
        (26.0, 1.32, 0.18, "splat_yellow"),
        (134.0, 1.30, 0.17, "hot_pink"),
        (242.0, 1.30, 0.18, "splat_yellow"),
    ]
    for idx, (deg, dist, rad, col) in enumerate(drop_specs):
        ang = math.radians(deg)
        dx = math.cos(ang) * dist
        dz = math.sin(ang) * dist
        sphere(
            f"splat_drop_{idx}",
            (dx, -0.02, dz),
            (rad, rad * 0.85, rad),
            col,
            outline=True,
            thickness=0.065,
            emission=True,
            strength=1.1,
        )

    # Heavy black comic inner ring framing the hot core
    torus(
        "splat_core_ink_ring",
        (0.0, -0.66, 0.0),
        0.74,
        0.11,
        "ink",
        rot=(math.radians(90.0), 0.0, 0.0),
        outline=False,
        emission=True,
    )
    # Bright sunny-yellow inner paint ring
    sphere(
        "splat_inner_yellow",
        (0.0, -0.64, 0.0),
        (0.68, 0.34, 0.68),
        "splat_yellow",
        outline=False,
        emission=True,
        strength=1.15,
    )
    # Blazing pure-white cartoon core
    sphere(
        "splat_core_white",
        (0.02, -0.88, 0.02),
        (0.42, 0.24, 0.42),
        "splat_core",
        outline=False,
        emission=True,
        strength=1.25,
    )
    # Glossy cartoon paint sheen pill on upper-left lobe
    sphere(
        "splat_gloss",
        (-0.52, -0.82, 0.56),
        (0.24, 0.10, 0.13),
        "white",
        rot=(0.0, math.radians(-35.0), 0.0),
        outline=False,
        emission=True,
        strength=1.2,
    )

    return render_sprite("bullet_enemy_big")


def build_bullet_enemy_curve():
    """14x14 small star-shaped spark with blazing white core and heavy black outline."""
    reset_scene()

    # Crisp 4-point cartoon star spark (cardinal spikes, slightly elongated along +X)
    cardinal_spikes = [
        ("spark_right", (0.54, 0.0, 0.0), (1.0, 0.0, 0.0), 0.44, 0.05, 1.12, "spark_gold"),
        ("spark_left", (-0.48, 0.0, 0.0), (-1.0, 0.0, 0.0), 0.42, 0.05, 0.98, "spark_gold"),
        ("spark_up", (0.0, 0.0, 0.50), (0.0, 0.0, 1.0), 0.42, 0.05, 1.02, "spark_gold"),
        ("spark_down", (0.0, 0.0, -0.50), (0.0, 0.0, -1.0), 0.42, 0.05, 1.02, "spark_gold"),
    ]
    for sname, loc, direction, r1, r2, depth, col in cardinal_spikes:
        cone(
            sname,
            loc,
            r1,
            r2,
            depth,
            direction,
            col,
            vertices=8,
            outline=True,
            thickness=0.09,
            emission=True,
            strength=1.15,
        )

    # 4 smaller warm-orange diagonal flare points for rich comic spark silhouette
    for idx, deg in enumerate((45, 135, 225, 315)):
        ang = math.radians(deg)
        dx = math.cos(ang)
        dz = math.sin(ang)
        cone(
            f"spark_diag_{idx}",
            (dx * 0.34, 0.04, dz * 0.34),
            0.26,
            0.04,
            0.66,
            (dx, 0.0, dz),
            "spark_orange",
            vertices=8,
            outline=True,
            thickness=0.075,
            emission=True,
            strength=1.1,
        )

    # Blazing hot pure-white spark center
    sphere(
        "spark_core",
        (0.02, -0.46, 0.0),
        (0.46, 0.28, 0.46),
        "spark_core",
        outline=False,
        emission=True,
        strength=1.3,
    )

    return render_sprite("bullet_enemy_curve")


# ---------------------------------------------------------------------------
# Contact sheet (1x and 3x on a real Level 4 background crop)
# ---------------------------------------------------------------------------

def _composite_over(dst, src):
    """Alpha-composite src (H, W, 4) uint8 over dst (H, W, 4) uint8."""
    d = dst.astype(np.float32) / 255.0
    s = src.astype(np.float32) / 255.0
    sa = s[:, :, 3:4]
    out_rgb = s[:, :, :3] * sa + d[:, :, :3] * (1.0 - sa)
    out_a = sa + d[:, :, 3:4] * (1.0 - sa)
    out = np.concatenate([np.clip(out_rgb, 0.0, 1.0), np.clip(out_a, 0.0, 1.0)], axis=2)
    return np.round(out * 255.0).astype(np.uint8)


def _load_level4_bg_crop(width, height):
    """Load and composite a real Level 4 background crop from assets/level4/track/."""
    cs = STYLE["contact_sheet"]
    track_dir = os.path.join(SCRIPT_DIR, cs["bg_crop_dir"])
    sky_path = os.path.join(track_dir, "sky.png")
    if not os.path.isfile(sky_path):
        bg = np.zeros((height, width, 4), dtype=np.uint8)
        bg[:, :] = cs["bg_fallback"]
        return bg

    ox, oy = cs["bg_crop_offset"]
    sky = l3.read_png_rgba(sky_path)
    sh, sw = sky.shape[:2]
    y0 = min(oy, max(0, sh - height))
    x0 = min(ox, max(0, sw - width))
    crop = sky[y0:y0 + height, x0:x0 + width].copy()

    for layer_name in ("far.png", "mid.png", "near.png"):
        lp = os.path.join(track_dir, layer_name)
        if not os.path.isfile(lp):
            continue
        layer = l3.read_png_rgba(lp)
        lh, lw = layer.shape[:2]
        ly0 = min(oy, max(0, lh - height))
        lx0 = min(ox % lw, max(0, lw - width))
        if lx0 + width <= lw:
            lcrop = layer[ly0:ly0 + height, lx0:lx0 + width]
        else:
            part1 = layer[ly0:ly0 + height, lx0:lw]
            part2 = layer[ly0:ly0 + height, 0:width - part1.shape[1]]
            lcrop = np.concatenate([part1, part2], axis=1)
        crop = _composite_over(crop, lcrop)

    crop[:, :, 3] = 255
    return crop


def build_contact_sheet():
    cs = STYLE["contact_sheet"]
    w, h = cs["width"], cs["height"]
    canvas = np.zeros((h, w, 4), dtype=np.uint8)
    canvas[:, :] = cs["bg_dark"]

    l3.draw_text(canvas, 24, 16, "LEVEL 4 CEL SHOCK BULLETS - 1X AND 3X ON L4 BG", cs["label_color"], scale=2)

    panel_x0, panel_y0 = 20, 48
    panel_w, panel_h = w - 40, h - 66
    bg_crop = _load_level4_bg_crop(panel_w, panel_h)
    canvas[panel_y0:panel_y0 + panel_h, panel_x0:panel_x0 + panel_w] = bg_crop

    # Heavy black comic panel border
    b = 3
    canvas[panel_y0:panel_y0 + b, panel_x0:panel_x0 + panel_w] = cs["frame_border"]
    canvas[panel_y0 + panel_h - b:panel_y0 + panel_h, panel_x0:panel_x0 + panel_w] = cs["frame_border"]
    canvas[panel_y0:panel_y0 + panel_h, panel_x0:panel_x0 + b] = cs["frame_border"]
    canvas[panel_y0:panel_y0 + panel_h, panel_x0 + panel_w - b:panel_x0 + panel_w] = cs["frame_border"]

    order = (
        "bullet_enemy_round",
        "bullet_enemy_violet",
        "bullet_enemy_needle",
        "bullet_enemy_big",
        "bullet_enemy_curve",
    )
    col_w = panel_w // len(order)
    scale_big = cs["scale_large"]

    # Dark header strip inside panel for crisp column labels
    header_strip = np.zeros((28, panel_w - 2 * b, 4), dtype=np.uint8)
    header_strip[:, :] = cs["header_bg"]
    canvas[panel_y0 + b:panel_y0 + b + 28, panel_x0 + b:panel_x0 + panel_w - b] = _composite_over(
        canvas[panel_y0 + b:panel_y0 + b + 28, panel_x0 + b:panel_x0 + panel_w - b],
        header_strip,
    )

    for idx, key in enumerate(order):
        sprite = RENDER_CACHE[key]
        sh, sw = sprite.shape[:2]
        cx0 = panel_x0 + idx * col_w
        if idx > 0:
            canvas[panel_y0 + b:panel_y0 + panel_h - b, cx0:cx0 + 2] = cs["frame_border"]

        short_name = key.replace("bullet_enemy_", "").upper()
        l3.draw_text(canvas, cx0 + 10, panel_y0 + 12, f"{short_name} {sw}X{sh}", cs["label_color"], scale=1)

        # 3x preview centered in upper zone over the Level 4 background crop
        bw, bh = sw * scale_big, sh * scale_big
        bx = cx0 + (col_w - bw) // 2
        by = panel_y0 + 44 + (136 - bh) // 2
        l3.alpha_blit(canvas, sprite, bx, by, scale=scale_big)
        l3.draw_text(canvas, cx0 + 10, panel_y0 + 186, "3X", cs["sub_label_color"], scale=1)

        # 1x preview centered in lower zone directly over the Level 4 background crop
        ox = cx0 + (col_w - sw) // 2
        oy = panel_y0 + 210 + (68 - sh) // 2
        l3.alpha_blit(canvas, sprite, ox, oy, scale=1)
        l3.draw_text(canvas, cx0 + 10, panel_y0 + 270, "1X", cs["sub_label_color"], scale=1)

    out_path = os.path.join(OUT_DIR, CONTACT_SHEET_NAME + ".png")
    l3.write_png(out_path, canvas)
    print(f"level4 bullets rendered {CONTACT_SHEET_NAME} ({w}x{h}) -> {out_path}", flush=True)
    return canvas


BUILDERS = {
    "bullet_enemy_round": build_bullet_enemy_round,
    "bullet_enemy_violet": build_bullet_enemy_violet,
    "bullet_enemy_needle": build_bullet_enemy_needle,
    "bullet_enemy_big": build_bullet_enemy_big,
    "bullet_enemy_curve": build_bullet_enemy_curve,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    for _, fn in BUILDERS.items():
        fn()
    build_contact_sheet()


if __name__ == "__main__":
    main()
