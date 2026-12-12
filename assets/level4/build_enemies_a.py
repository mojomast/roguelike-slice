"""Procedural Blender flat-shaded TOON enemy sprites for Level 4 batch A (ART-L4E1).

Imports shared PNG I/O, supersample downsampling, and contact-sheet helpers from
assets/level3/build_enemies.py and colour/camera helpers from
assets/auditions/toon_cel/build.py (both read-only).

Renders three bouncy cartoon cel-shaded enemies (side view facing +X, matching
enemy_sniper and Level 3 enemies so SkinnedSprite flip_h faces them left
in-game; transparent RGBA 8-bit PNGs with heavy black ink outlines, saturated
hot pink / sunny yellow / cyan / violet fills, and comic halftone dot shading):
  - enemy_rubber_drone.png  (48x44) -> assets/level4/ and assets/level1/extras/
  - enemy_ink_blot.png      (48x44) -> assets/level4/ and assets/level1/extras/
  - enemy_windup_toy.png    (48x44) -> assets/level4/ and assets/level1/extras/
  - enemies_a_contact.png   (all three at 1x and 3x) -> assets/level4/

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level4/build_enemies_a.py
"""
import importlib.util
import math
import os
import sys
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
toon_aud = _load_helper("toon_cel_build", os.path.join("auditions", "toon_cel", "build.py"))

if os.environ.get("LEVEL4_OUT"):
    OUT_DIR = os.environ["LEVEL4_OUT"]
    EXTRAS_DIR = os.environ.get("LEVEL1_EXTRAS_OUT") or os.path.join(OUT_DIR, "extras")
else:
    OUT_DIR = SCRIPT_DIR
    EXTRAS_DIR = os.environ.get("LEVEL1_EXTRAS_OUT") or os.path.abspath(
        os.path.join(ASSETS_DIR, "level1", "extras")
    )

SEED = 4101

ASSETS = {
    "enemy_rubber_drone": {"kind": "sprite", "size": (48, 44)},
    "enemy_ink_blot": {"kind": "sprite", "size": (48, 44)},
    "enemy_windup_toy": {"kind": "sprite", "size": (48, 44)},
}

CONTACT_SHEET_NAME = "enemies_a_contact"

STYLE = {
    "seed": SEED,
    "palette": {
        "ink": "#0c0a16",
        "hot_pink": "#ff2a8a",
        "hot_pink_deep": "#c41068",
        "sunny_yellow": "#ffe02e",
        "yellow_warm": "#ffae19",
        "cyan": "#16e2ff",
        "cyan_deep": "#0b8bd6",
        "violet": "#8c3dff",
        "violet_deep": "#361868",
        "violet_ink": "#241145",
        "white": "#ffffff",
        "cream": "#fff9d6",
        "sky_light": "#7ee0ff",
    },
    "tones": {
        "shadow_pos": 0.26,
        "mid_pos": 0.48,
        "high_pos": 0.72,
        "shadow_mul": 0.44,
        "mid_mul": 1.00,
        "high_mul": 1.30,
    },
    "materials": {
        "roughness": 0.72,
        "metallic": 0.0,
        "specular": 0.22,
    },
    "outline": {
        "mesh_thickness": 0.055,
        "post_enabled": True,
        "post_rgba": (12, 10, 22, 255),
        "alpha_threshold": 56,
    },
    "halftone": {
        "enabled": True,
        "cell_px": 4,
        "luma_min": 0.14,
        "luma_max": 0.62,
        "darken": 0.62,
        "dot_radius_max": 1.45,
    },
    "lighting": {
        "world_strength": 0.24,
        "key_energy": 820.0,
        "key_loc": (2.8, -6.5, 5.2),
        "fill_energy": 240.0,
        "fill_loc": (-4.0, -3.5, -2.6),
    },
    "render": {
        "engine": "BLENDER_EEVEE_NEXT",
        "samples": 8,
        "supersample": 2,
    },
    "camera": {
        "distance": 24.0,
        "margin": 1.15,
        "clip_end": 120.0,
    },
    "contact_sheet": {
        "width": 840,
        "height": 400,
        "bg_dark": (18, 15, 34, 255),
        "bg_panel_top": (122, 224, 255, 255),
        "bg_panel_dot": (96, 198, 240, 255),
        "bg_neon_dark": (14, 8, 28, 255),
        "frame_border": (12, 10, 22, 255),
        "label_color": (255, 224, 46, 255),
        "panel_label_color": (12, 10, 22, 255),
        "sub_label_color": (255, 255, 255, 255),
        "scale_large": 3,
    },
}

MATS = {}
RENDER_CACHE = {}


# ---------------------------------------------------------------------------
# Colour, scene, cel-shader & primitive helpers
# ---------------------------------------------------------------------------

def color_hex(key_or_hex):
    value = STYLE["palette"].get(key_or_hex, key_or_hex).lstrip("#")
    return tuple(toon_aud.srgb_channel(int(value[i:i + 2], 16)) for i in (0, 2, 4)) + (1.0,)


def reset_scene():
    MATS.clear()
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
    scene.render.engine = STYLE["render"]["engine"]
    if hasattr(scene, "eevee"):
        scene.eevee.taa_render_samples = STYLE["render"]["samples"]
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    scene.render.film_transparent = True
    try:
        scene.view_settings.view_transform = "Standard"
        scene.view_settings.look = "None"
        scene.view_settings.exposure = 0.0
        scene.view_settings.gamma = 1.0
    except TypeError:
        pass
    world = bpy.data.worlds.new("ToonL4World") if not bpy.data.worlds else bpy.data.worlds[0]
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = color_hex("sky_light")
        bg.inputs["Strength"].default_value = STYLE["lighting"]["world_strength"]
    return scene


def make_cel_material(color_key, emission=False, strength=1.0):
    cache_key = ("emit" if emission else "cel", color_key, strength)
    if cache_key in MATS:
        return MATS[cache_key]
    base = color_hex(color_key)
    mat = bpy.data.materials.new(f"l4_{cache_key[0]}_{color_key}")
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


def apply_scale(obj):
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.select_set(False)


def finish_toon_mesh(obj, color_key, outline=True, thickness=None, emission=False, smooth=True):
    if obj.type == "MESH":
        for poly in obj.data.polygons:
            poly.use_smooth = smooth
        mat = make_cel_material(color_key, emission=emission)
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


def sphere(name, loc, scale, color_key, rot=(0.0, 0.0, 0.0), outline=True, thickness=None, emission=False, segs=24, rings=14):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, location=loc)
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    obj.rotation_euler = rot
    apply_scale(obj)
    return finish_toon_mesh(obj, color_key, outline=outline, thickness=thickness, emission=emission, smooth=True)


def box(name, loc, dims, color_key, rot=(0.0, 0.0, 0.0), outline=True, thickness=None, emission=False, bevel=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc)
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = dims
    obj.rotation_euler = rot
    apply_scale(obj)
    if bevel > 0.0:
        bmod = obj.modifiers.new("Bevel", "BEVEL")
        bmod.width = bevel
        bmod.segments = 2
    return finish_toon_mesh(obj, color_key, outline=outline, thickness=thickness, emission=emission, smooth=bevel > 0.0)


def cyl(name, loc, radius, depth, color_key, axis="Y", rot=None, vertices=24, outline=True, thickness=None, emission=False):
    if rot is None:
        rot = (
            (math.pi * 0.5, 0.0, 0.0) if axis == "Y"
            else ((0.0, math.pi * 0.5, 0.0) if axis == "X" else (0.0, 0.0, 0.0))
        )
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.object
    obj.name = name
    return finish_toon_mesh(obj, color_key, outline=outline, thickness=thickness, emission=emission, smooth=True)


def torus(name, loc, major_r, minor_r, color_key, rot=(0.0, 0.0, 0.0), major_seg=24, minor_seg=12, outline=True, thickness=None, emission=False):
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
    return finish_toon_mesh(obj, color_key, outline=outline, thickness=thickness, emission=emission, smooth=True)


def cone(name, loc, r1, r2, depth, direction, color_key, vertices=16, outline=True, thickness=None, emission=False):
    bpy.ops.mesh.primitive_cone_add(vertices=vertices, radius1=r1, radius2=r2, depth=depth, location=loc)
    obj = bpy.context.object
    obj.name = name
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = Vector(direction).normalized().to_track_quat("Z", "Y")
    return finish_toon_mesh(obj, color_key, outline=outline, thickness=thickness, emission=emission, smooth=True)


def tube(name, points, radius, color_key, cyclic=False, bevel_res=3, emission=False):
    curve = bpy.data.curves.new(name, "CURVE")
    curve.dimensions = "3D"
    curve.resolution_u = 6
    curve.bevel_depth = radius
    curve.bevel_resolution = bevel_res
    spline = curve.splines.new("BEZIER")
    spline.bezier_points.add(len(points) - 1)
    for bp, co in zip(spline.bezier_points, points):
        bp.co = co
        bp.handle_left_type = "AUTO"
        bp.handle_right_type = "AUTO"
    spline.use_cyclic_u = cyclic
    obj = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(make_cel_material(color_key, emission=emission))
    return obj


def add_lights():
    lt = STYLE["lighting"]
    for name, loc, energy, col_key, size in (
        ("Key", lt["key_loc"], lt["key_energy"], "cream", 1.8),
        ("Fill", lt["fill_loc"], lt["fill_energy"], "sky_light", 3.0),
    ):
        data = bpy.data.lights.new(name, "POINT")
        data.energy = energy
        data.color = color_hex(col_key)[:3]
        data.shadow_soft_size = size
        obj = bpy.data.objects.new(name, data)
        obj.location = loc
        bpy.context.collection.objects.link(obj)


def geometry_objects():
    return [o for o in bpy.context.scene.objects if o.type in {"MESH", "CURVE"}]


def xz_bounds(objects):
    bpy.context.view_layer.update()
    minx = minz = 1e9
    maxx = maxz = -1e9
    for obj in objects:
        for corner in obj.bound_box:
            p = obj.matrix_world @ Vector(corner)
            minx = min(minx, p.x)
            maxx = max(maxx, p.x)
            minz = min(minz, p.z)
            maxz = max(maxz, p.z)
    return minx, maxx, minz, maxz


# ---------------------------------------------------------------------------
# Post-processing: halftone Ben-Day shadow dots + 1px heavy ink outline
# ---------------------------------------------------------------------------

def apply_halftone_dots(arr):
    """Apply deterministic comic Ben-Day halftone dots to shaded mid/shadow zones."""
    ht = STYLE["halftone"]
    if not ht["enabled"]:
        return arr
    h, w, _ = arr.shape
    out = arr.copy()
    rgb = arr[:, :, :3].astype(np.float32) / 255.0
    alpha = arr[:, :, 3]
    luma = 0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]

    # Mask: inside opaque subject, in the shaded luminance band (avoid pure ink & pure highlights)
    in_band = (alpha >= 200) & (luma >= ht["luma_min"]) & (luma <= ht["luma_max"])
    if not np.any(in_band):
        return out

    cell = ht["cell_px"]
    yy, xx = np.mgrid[0:h, 0:w]
    # 45-degree staggered comic halftone grid
    row_idx = yy // cell
    sx = (xx + (row_idx % 2) * (cell // 2)) % cell - (cell - 1) * 0.5
    sy = (yy % cell) - (cell - 1) * 0.5
    dist = np.sqrt(sx * sx + sy * sy)

    # Darker shaded pixels get slightly larger halftone dots
    t = np.clip((ht["luma_max"] - luma) / max(ht["luma_max"] - ht["luma_min"], 1e-4), 0.0, 1.0)
    dot_r = 0.45 + t * (ht["dot_radius_max"] - 0.45)
    hit = in_band & (dist <= dot_r)

    darkened = np.round(rgb * ht["darken"] * 255.0).astype(np.uint8)
    out[:, :, :3] = np.where(hit[:, :, None], darkened, out[:, :, :3])
    return out


def apply_heavy_ink_outline(arr):
    """Apply a crisp 1px heavy black ink silhouette outline around the sprite."""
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
    # Snap interior subject alpha to crisp cel solidity while preserving clean ink silhouette
    out[mask, 3] = np.maximum(out[mask, 3], 240)
    out[border] = ink_rgba
    out[~dilated] = 0
    return out


def render_sprite(name):
    width, height = ASSETS[name]["size"]
    ss = STYLE["render"]["supersample"]
    scene = bpy.context.scene
    scene.render.resolution_x = width * ss
    scene.render.resolution_y = height * ss
    scene.render.resolution_percentage = 100

    minx, maxx, minz, maxz = xz_bounds(geometry_objects())
    cx = (minx + maxx) * 0.5
    cz = (minz + maxz) * 0.5
    aspect = width / float(height)
    margin = STYLE["camera"]["margin"]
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

    hi = apply_halftone_dots(hi)
    arr = l3.downsample_premultiplied(hi, ss)
    arr = apply_heavy_ink_outline(arr)

    out_path = os.path.join(OUT_DIR, name + ".png")
    extras_path = os.path.join(EXTRAS_DIR, name + ".png")
    l3.write_png(out_path, arr)
    l3.write_png(extras_path, arr)
    RENDER_CACHE[name] = arr
    print(f"level4 rendered {name} ({arr.shape[1]}x{arr.shape[0]}) -> {out_path} & {extras_path}", flush=True)
    return arr


# ---------------------------------------------------------------------------
# Enemy Builders (all side view facing +X)
# ---------------------------------------------------------------------------

def build_enemy_rubber_drone():
    """48x44 bouncy hot-pink rubber drone with twin cyan blasters & spring pad."""
    reset_scene()

    # Main squash-and-stretch bouncy rubber body (hot pink, slightly pear-shaped toward +X)
    sphere("rd_body", (-0.08, 0.0, 0.06), (1.16, 0.86, 1.02), "hot_pink", thickness=0.06)

    # Sunny yellow bouncy equatorial bumper belt
    torus("rd_bumper", (-0.08, 0.0, 0.02), 1.08, 0.17, "sunny_yellow", rot=(math.radians(90.0), 0.0, 0.0), thickness=0.045)

    # Glossy cartoon rubber specular highlight pill on upper-left dome
    sphere("rd_shine_big", (-0.42, -0.74, 0.56), (0.30, 0.12, 0.16), "white", rot=(0.0, math.radians(-24.0), 0.0), outline=False, emission=True)
    sphere("rd_shine_dot", (-0.72, -0.68, 0.34), (0.10, 0.08, 0.10), "white", outline=False, emission=True)

    # Bouncy coiled antenna bobble on top
    tube(
        "rd_antenna_wire",
        [(-0.22, 0.0, 0.96), (-0.42, 0.0, 1.24), (-0.12, 0.0, 1.46)],
        0.075,
        "ink",
        emission=True,
    )
    sphere("rd_antenna_ball", (-0.06, 0.0, 1.54), (0.26, 0.24, 0.26), "sunny_yellow", thickness=0.05)

    # Bouncy rubber spring & suction-cup pogo pad underneath
    torus("rd_spring_1", (-0.08, 0.0, -0.96), 0.36, 0.085, "violet", rot=(math.radians(82.0), 0.0, 0.0), thickness=0.04)
    torus("rd_spring_2", (-0.08, 0.0, -1.16), 0.32, 0.085, "cyan", rot=(math.radians(98.0), 0.0, 0.0), thickness=0.04)
    sphere("rd_suction_pad", (-0.08, 0.0, -1.36), (0.56, 0.42, 0.18), "sunny_yellow", thickness=0.05)

    # Big expressive cartoon goggle-eye on the front (+X) side
    cyl("rd_eye_rim", (0.52, -0.66, 0.30), 0.46, 0.22, "ink", axis="Y", outline=False, emission=True)
    cyl("rd_eye_white", (0.54, -0.76, 0.30), 0.35, 0.16, "white", axis="Y", outline=False, emission=True)
    cyl("rd_eye_iris", (0.64, -0.82, 0.28), 0.21, 0.12, "cyan", axis="Y", outline=False, emission=True)
    cyl("rd_eye_pupil", (0.68, -0.86, 0.28), 0.11, 0.10, "ink", axis="Y", outline=False, emission=True)
    sphere("rd_eye_glint", (0.56, -0.92, 0.39), (0.08, 0.05, 0.08), "white", outline=False, emission=True)
    # Mischievous angled cartoon eyebrow
    box("rd_brow", (0.54, -0.84, 0.72), (0.74, 0.14, 0.15), "ink", rot=(0.0, math.radians(-18.0), 0.0), outline=False, emission=True)

    # Twin cyan forward blasters (+X) signaling the aimed pair attack
    for idx, bz in enumerate((-0.02, -0.46)):
        cyl(f"rd_gun_base_{idx}", (0.98, -0.26, bz), 0.17, 0.62, "cyan", axis="X", thickness=0.045)
        cyl(f"rd_gun_ring_{idx}", (1.28, -0.26, bz), 0.21, 0.16, "sunny_yellow", axis="X", thickness=0.04)
        cyl(f"rd_gun_bore_{idx}", (1.36, -0.26, bz), 0.12, 0.08, "ink", axis="X", outline=False, emission=True)

    # Rear rubber stabilizer fin (-X) for directional silhouette
    cone("rd_tail_fin", (-1.34, 0.0, 0.12), 0.32, 0.08, 0.56, (-1.0, 0.0, 0.18), "violet", vertices=14, thickness=0.045)

    return render_sprite("enemy_rubber_drone")


def build_enemy_ink_blot():
    """48x44 gloopy cel-shaded violet/black ink blot spitting a 3-bullet spread (+X)."""
    reset_scene()

    # Main blobby cartoon ink-blot silhouette (rich cel-shaded violet-ink body)
    sphere("ib_head", (0.02, 0.0, 0.16), (1.06, 0.78, 0.96), "violet", thickness=0.065)
    sphere("ib_cheek", (0.56, -0.06, -0.14), (0.74, 0.64, 0.68), "violet", thickness=0.055)
    sphere("ib_crown", (-0.28, 0.04, 0.88), (0.62, 0.54, 0.52), "violet_deep", thickness=0.055)
    sphere("ib_rear_lobe", (-0.86, 0.06, 0.06), (0.64, 0.56, 0.58), "violet_deep", thickness=0.055)

    # Glossy wet-ink cel highlights (cyan & white cartoon sheen pills)
    sphere("ib_gloss_1", (-0.34, -0.68, 0.72), (0.34, 0.12, 0.18), "cyan", rot=(0.0, math.radians(-28.0), 0.0), outline=False, emission=True)
    sphere("ib_gloss_2", (-0.66, -0.58, 0.42), (0.14, 0.10, 0.12), "white", outline=False, emission=True)

    # Trailing dripping ink tendrils (-X) and dangling lower drips
    drip_specs = [
        ((-1.26, 0.0, 0.52), (0.28, 0.22, 0.24), "violet"),
        ((-1.42, 0.0, -0.10), (0.32, 0.24, 0.22), "violet_deep"),
        ((-0.62, 0.0, -0.96), (0.24, 0.22, 0.36), "violet_deep"),
        ((0.08, 0.0, -1.04), (0.28, 0.24, 0.40), "violet"),
        ((0.62, 0.0, -0.92), (0.22, 0.20, 0.30), "violet_deep"),
    ]
    for idx, (loc, sc, col) in enumerate(drip_specs):
        sphere(f"ib_drip_{idx}", loc, sc, col, thickness=0.05)

    # Floating detached ink droplets orbiting rear/top (reinforces drifting ink blot)
    sphere("ib_drop_top", (-1.18, 0.0, 1.14), (0.20, 0.18, 0.20), "violet", thickness=0.045)
    sphere("ib_drop_back", (-1.62, 0.0, 0.24), (0.17, 0.16, 0.17), "cyan", thickness=0.045)
    sphere("ib_drop_bot", (-1.12, 0.0, -0.98), (0.18, 0.16, 0.18), "hot_pink", thickness=0.045)

    # Mismatched googly cartoon eyes peering forward (+X)
    # Large front eye
    cyl("ib_eye1_rim", (0.48, -0.68, 0.48), 0.40, 0.20, "ink", axis="Y", outline=False, emission=True)
    cyl("ib_eye1_white", (0.49, -0.78, 0.48), 0.30, 0.14, "white", axis="Y", outline=False, emission=True)
    cyl("ib_eye1_pupil", (0.58, -0.84, 0.46), 0.13, 0.10, "ink", axis="Y", outline=False, emission=True)
    sphere("ib_eye1_glint", (0.46, -0.88, 0.56), (0.06, 0.04, 0.06), "white", outline=False, emission=True)
    # Smaller quirky upper-rear eye
    cyl("ib_eye2_rim", (-0.12, -0.68, 0.62), 0.28, 0.20, "ink", axis="Y", outline=False, emission=True)
    cyl("ib_eye2_white", (-0.11, -0.78, 0.62), 0.20, 0.14, "sunny_yellow", axis="Y", outline=False, emission=True)
    cyl("ib_eye2_pupil", (-0.04, -0.84, 0.60), 0.09, 0.10, "ink", axis="Y", outline=False, emission=True)

    # Wide spitting cartoon mouth (+X) with dark cavity and hot-pink tongue/lips
    sphere("ib_mouth_cav", (0.94, -0.34, -0.20), (0.42, 0.38, 0.44), "ink", outline=False, emission=True)
    torus("ib_mouth_lip", (0.98, -0.30, -0.20), 0.42, 0.10, "hot_pink", rot=(0.0, math.radians(78.0), 0.0), thickness=0.04)

    # Three poised glowing spit-globs in a fan (+X) signaling the 3-bullet spread!
    spread_globs = [
        ((1.42, -0.36, 0.14), 0.17, "sunny_yellow"),
        ((1.56, -0.38, -0.20), 0.20, "hot_pink"),
        ((1.40, -0.36, -0.54), 0.17, "cyan"),
    ]
    for idx, (loc, rad, col) in enumerate(spread_globs):
        sphere(f"ib_spit_{idx}", loc, (rad, rad * 0.85, rad), col, thickness=0.045, emission=True)

    return render_sprite("enemy_ink_blot")


def build_enemy_windup_toy():
    """48x44 chunky cyan/yellow/pink marching windup toy robot with oversized rear key."""
    reset_scene()

    # Chunky rounded cyan toy torso facing +X
    box("wt_torso", (0.04, 0.0, -0.06), (1.36, 1.04, 1.24), "cyan", bevel=0.18, thickness=0.055)

    # Sunny yellow front chest plate & violet bolt rivets
    box("wt_chest", (0.46, -0.44, -0.06), (0.64, 0.26, 0.76), "sunny_yellow", bevel=0.08, thickness=0.04)
    sphere("wt_chest_gem", (0.48, -0.60, -0.04), (0.20, 0.10, 0.20), "hot_pink", thickness=0.035)

    # Hot pink domed toy soldier helmet / cap + forward visor brim (+X)
    sphere("wt_helmet", (0.06, 0.0, 0.68), (0.86, 0.72, 0.64), "hot_pink", thickness=0.055)
    box("wt_visor", (0.76, -0.04, 0.56), (0.72, 0.78, 0.20), "violet", rot=(0.0, math.radians(-10.0), 0.0), bevel=0.05, thickness=0.045)
    # Yellow helmet finial button on top
    sphere("wt_finial", (0.04, 0.0, 1.34), (0.22, 0.20, 0.22), "sunny_yellow", thickness=0.045)

    # Determined cartoon visor-eyes peeking under brim (+X)
    box("wt_face_band", (0.56, -0.46, 0.36), (0.58, 0.24, 0.32), "ink", bevel=0.04, outline=False, emission=True)
    cyl("wt_eye_main", (0.68, -0.58, 0.36), 0.14, 0.10, "sunny_yellow", axis="Y", outline=False, emission=True)
    cyl("wt_eye_pupil", (0.73, -0.62, 0.36), 0.06, 0.08, "ink", axis="Y", outline=False, emission=True)

    # Forward-thrusting bumper arm (+X) ready to march & dash!
    cyl("wt_shoulder", (0.12, -0.58, -0.10), 0.22, 0.24, "violet", axis="Y", thickness=0.04)
    box("wt_arm", (0.72, -0.58, -0.14), (0.96, 0.28, 0.30), "sunny_yellow", bevel=0.06, thickness=0.045)
    sphere("wt_fist", (1.26, -0.58, -0.14), (0.30, 0.26, 0.30), "hot_pink", thickness=0.05)

    # Iconic oversized sunny-yellow windup key sticking out of the back (-X)
    cyl("wt_key_stem", (-0.94, 0.0, 0.08), 0.12, 0.74, "sunny_yellow", axis="X", thickness=0.045)
    torus("wt_key_loop_top", (-1.42, 0.0, 0.42), 0.36, 0.12, "sunny_yellow", rot=(math.radians(90.0), 0.0, 0.0), thickness=0.045)
    torus("wt_key_loop_bot", (-1.42, 0.0, -0.26), 0.36, 0.12, "sunny_yellow", rot=(math.radians(90.0), 0.0, 0.0), thickness=0.045)

    # Chunky cartoon marching boots in mid-stride (front +X, back -X)
    # Front striding leg & boot
    cyl("wt_leg_f", (0.36, -0.28, -0.84), 0.17, 0.48, "violet", axis="Z", rot=(0.0, math.radians(-22.0), 0.0), thickness=0.04)
    box("wt_boot_f", (0.64, -0.28, -1.16), (0.76, 0.46, 0.38), "hot_pink", rot=(0.0, math.radians(-8.0), 0.0), bevel=0.10, thickness=0.05)
    # Rear striding leg & boot
    cyl("wt_leg_b", (-0.34, 0.26, -0.82), 0.16, 0.48, "violet_deep", axis="Z", rot=(0.0, math.radians(24.0), 0.0), thickness=0.04)
    box("wt_boot_b", (-0.42, 0.26, -1.14), (0.72, 0.44, 0.36), "violet", rot=(0.0, math.radians(10.0), 0.0), bevel=0.10, thickness=0.05)

    return render_sprite("enemy_windup_toy")


# ---------------------------------------------------------------------------
# Contact sheet (all three at 1x and 3x over busy toon & dark neon swatches)
# ---------------------------------------------------------------------------

def _fill_halftone_panel(canvas, x0, y0, x1, y1, base_rgba, dot_rgba, spacing=10, radius=3):
    canvas[y0:y1, x0:x1] = base_rgba
    yy, xx = np.mgrid[y0:y1, x0:x1]
    row = (yy - y0) // spacing
    dx = ((xx - x0) + (row % 2) * (spacing // 2)) % spacing - spacing * 0.5
    dy = (yy - y0) % spacing - spacing * 0.5
    mask = (dx * dx + dy * dy) <= (radius * radius)
    panel = canvas[y0:y1, x0:x1]
    panel[mask] = dot_rgba


def build_contact_sheet():
    cs = STYLE["contact_sheet"]
    w, h = cs["width"], cs["height"]
    canvas = np.zeros((h, w, 4), dtype=np.uint8)
    canvas[:, :] = cs["bg_dark"]

    l3.draw_text(canvas, 24, 18, "LEVEL 4 TOON ENEMIES A - 1X AND 3X", cs["label_color"], scale=2)

    order = ("enemy_rubber_drone", "enemy_ink_blot", "enemy_windup_toy")
    col_w = (w - 48) // 3
    scale_big = cs["scale_large"]

    for idx, key in enumerate(order):
        sprite = RENDER_CACHE[key]
        sh, sw = sprite.shape[:2]
        x0 = 24 + idx * col_w
        panel_w = col_w - 14
        py0, py1 = 52, h - 20

        # Busy comic halftone sky panel to verify crisp readability over busy toon backgrounds
        _fill_halftone_panel(canvas, x0, py0, x0 + panel_w, py1, cs["bg_panel_top"], cs["bg_panel_dot"])

        # Heavy black comic panel border
        b = 3
        canvas[py0:py0 + b, x0:x0 + panel_w] = cs["frame_border"]
        canvas[py1 - b:py1, x0:x0 + panel_w] = cs["frame_border"]
        canvas[py0:py1, x0:x0 + b] = cs["frame_border"]
        canvas[py0:py1, x0 + panel_w - b:x0 + panel_w] = cs["frame_border"]

        short_name = key.replace("enemy_", "").replace("_", " ").upper()
        l3.draw_text(canvas, x0 + 12, py0 + 10, f"{short_name} {sw}X{sh}", cs["panel_label_color"], scale=1)

        # 3x centered in upper area
        bw, bh = sw * scale_big, sh * scale_big
        bx = x0 + (panel_w - bw) // 2
        by = py0 + 34 + (190 - bh) // 2
        l3.alpha_blit(canvas, sprite, bx, by, scale=scale_big)
        l3.draw_text(canvas, x0 + 12, py0 + 224, "3X", cs["panel_label_color"], scale=1)

        # 1x centered in lower swatch (half dark neon, half busy comic sky)
        sx0 = x0 + 12
        sx1 = x0 + panel_w - 12
        sy0 = py0 + 240
        sy1 = py1 - 12
        mid_x = (sx0 + sx1) // 2
        canvas[sy0:sy1, sx0:mid_x] = cs["bg_neon_dark"]
        _fill_halftone_panel(canvas, mid_x, sy0, sx1, sy1, cs["bg_panel_top"], cs["bg_panel_dot"], spacing=8, radius=2)
        canvas[sy0:sy0 + 2, sx0:sx1] = cs["frame_border"]
        canvas[sy1 - 2:sy1, sx0:sx1] = cs["frame_border"]
        canvas[sy0:sy1, sx0:sx0 + 2] = cs["frame_border"]
        canvas[sy0:sy1, sx1 - 2:sx1] = cs["frame_border"]

        ox = x0 + (panel_w - sw) // 2
        oy = sy0 + ((sy1 - sy0) - sh) // 2
        l3.alpha_blit(canvas, sprite, ox, oy, scale=1)
        l3.draw_text(canvas, sx0 + 6, sy0 + 6, "1X", cs["sub_label_color"], scale=1)

    out_path = os.path.join(OUT_DIR, CONTACT_SHEET_NAME + ".png")
    l3.write_png(out_path, canvas)
    print(f"level4 rendered {CONTACT_SHEET_NAME} ({w}x{h}) -> {out_path}", flush=True)
    return canvas


BUILDERS = {
    "enemy_rubber_drone": build_enemy_rubber_drone,
    "enemy_ink_blot": build_enemy_ink_blot,
    "enemy_windup_toy": build_enemy_windup_toy,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    os.makedirs(EXTRAS_DIR, exist_ok=True)
    for _, fn in BUILDERS.items():
        fn()
    build_contact_sheet()


if __name__ == "__main__":
    main()
