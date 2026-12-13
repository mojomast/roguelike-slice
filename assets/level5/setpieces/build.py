"""Procedural Level 5 Hive Forge set-piece sprites (ART-L5FX).

Generates 5 biomechanical Hive Forge set-piece sprites and a contact sheet using
headless Blender 4.5 (Eevee Next, orthographic side camera facing +X,
transparent RGBA 8-bit PNGs, deterministic fixed seeds, numpy compositing).

Style: ribbed bone, wet sinew, and chrome with copper, oxidised patina, and
green-amber glow, dark outlines, with fewer and thicker lines and clear
silhouettes so they read over Level 5 backgrounds and sit with the neon
protagonist.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level5/setpieces/build.py
"""
import copy
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Euler, Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
L1_SHARED_DIR = os.path.abspath(
    os.path.join(SCRIPT_DIR, "..", "..", "level1", "_shared")
)
if L1_SHARED_DIR not in sys.path:
    sys.path.insert(0, L1_SHARED_DIR)
import neon_style  # noqa: E402

OUT_DIR = os.environ.get("LEVEL5_OUT") or SCRIPT_DIR

# Exact deliverable pixel specifications.
ASSETS = {
    "steam_plume": {"kind": "sprite", "size": (192, 480)},
    "piston_column": {"kind": "sprite", "size": (256, 192)},
    "hive_cell_cluster": {"kind": "sprite", "size": (240, 160)},
    "cable_loop": {"kind": "sprite", "size": (128, 128)},
    "rib_arch": {"kind": "sprite", "size": (320, 240)},
}

CONTACT_SHEET_SIZE = (1600, 900)

# Data-driven style block derived from neon_style for cohesive glow & render settings.
STYLE = copy.deepcopy(neon_style.STYLE)
STYLE["seed"] = 507
STYLE["palette"].update({
    "forge_void": (0.010, 0.016, 0.014, 1.0),
    "outline_dark": (0.014, 0.022, 0.020, 1.0),
    "bone_dark": (0.24, 0.18, 0.12, 1.0),
    "bone_mid": (0.64, 0.55, 0.40, 1.0),
    "bone_light": (0.88, 0.82, 0.64, 1.0),
    "sinew_dark": (0.14, 0.014, 0.022, 1.0),
    "sinew_wet": (0.58, 0.055, 0.075, 1.0),
    "sinew_bright": (0.86, 0.16, 0.17, 1.0),
    "chrome_dark": (0.07, 0.09, 0.10, 1.0),
    "chrome_mid": (0.34, 0.42, 0.44, 1.0),
    "chrome_light": (0.76, 0.84, 0.86, 1.0),
    "oil_dark": (0.035, 0.045, 0.065, 1.0),
    "oil_sheen": (0.16, 0.28, 0.34, 1.0),
    "copper_dark": (0.22, 0.08, 0.032, 1.0),
    "copper_mid": (0.62, 0.25, 0.085, 1.0),
    "copper_bright": (0.88, 0.48, 0.18, 1.0),
    "patina_dark": (0.03, 0.14, 0.11, 1.0),
    "patina_mid": (0.14, 0.46, 0.36, 1.0),
    "cable_black": (0.022, 0.026, 0.032, 1.0),
    "cable_gloss": (0.12, 0.16, 0.19, 1.0),
    "amber_dark": (0.42, 0.18, 0.02, 1.0),
    "amber_glow": (1.00, 0.62, 0.06, 1.0),
    "amber_hot": (1.00, 0.90, 0.32, 1.0),
    "green_dark": (0.06, 0.24, 0.05, 1.0),
    "green_glow": (0.48, 1.00, 0.20, 1.0),
    "steam_shadow": (0.46, 0.54, 0.52, 1.0),
    "steam_mid": (0.80, 0.86, 0.84, 1.0),
    "steam_bright": (0.98, 0.99, 0.97, 1.0),
    "sheet_bg_top": (0.028, 0.052, 0.044, 1.0),
    "sheet_bg_bot": (0.010, 0.018, 0.016, 1.0),
})
STYLE["render"].update({
    "engine": "BLENDER_EEVEE_NEXT",
    "samples": 6,
    "resolution_percentage": 100,
    "use_glare": True,
    "glare_type": "FOG_GLOW",
    "glare_quality": "LOW",
    "glare_threshold": 1.05,
    "glare_size": 6,
    "glare_mix": -0.52,
})
STYLE["shading"].update({
    "view_transform": "Standard",
    "look": "Medium High Contrast",
    "exposure": -0.10,
    "world_color": (0.016, 0.026, 0.022, 1.0),
    "world_strength": 0.32,
    "key_energy": 3.4,
    "fill_energy": 1.25,
    "rim_energy": 2.2,
    "glint_energy": 95.0,
})
STYLE["outline"] = {
    "radius_px": 2,
    "alpha_threshold": 0.18,
    "color": (0.014, 0.022, 0.020),
    "strength": 0.98,
}
STYLE["camera"].update({
    "distance": 18.0,
    "margin": 1.10,
})
STYLE["material_specs"] = {
    "bone": {
        "color": "bone_mid",
        "accent": "bone_dark",
        "roughness": 0.30,
        "metallic": 0.03,
        "coat": 0.38,
        "coat_roughness": 0.14,
        "subsurface": 0.05,
        "noise_scale": 5.0,
        "emission_color": "bone_dark",
        "emission_strength": 0.04,
    },
    "bone_light": {
        "color": "bone_light",
        "accent": "bone_mid",
        "roughness": 0.24,
        "metallic": 0.03,
        "coat": 0.50,
        "coat_roughness": 0.10,
        "subsurface": 0.06,
        "noise_scale": 5.5,
        "emission_color": "bone_mid",
        "emission_strength": 0.08,
    },
    "sinew": {
        "color": "sinew_wet",
        "accent": "sinew_dark",
        "roughness": 0.14,
        "metallic": 0.0,
        "coat": 0.95,
        "coat_roughness": 0.05,
        "subsurface": 0.18,
        "noise_scale": 5.5,
        "emission_color": "sinew_wet",
        "emission_strength": 0.12,
    },
    "sinew_hot": {
        "color": "sinew_bright",
        "accent": "sinew_wet",
        "roughness": 0.11,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.04,
        "subsurface": 0.22,
        "noise_scale": 6.0,
        "emission_color": "sinew_bright",
        "emission_strength": 0.24,
    },
    "chrome": {
        "color": "chrome_light",
        "accent": "chrome_mid",
        "roughness": 0.13,
        "metallic": 0.92,
        "coat": 0.85,
        "coat_roughness": 0.04,
        "subsurface": 0.0,
        "noise_scale": 6.5,
        "emission_color": "chrome_light",
        "emission_strength": 0.06,
    },
    "dark_chrome": {
        "color": "chrome_mid",
        "accent": "chrome_dark",
        "roughness": 0.20,
        "metallic": 0.86,
        "coat": 0.60,
        "coat_roughness": 0.07,
        "subsurface": 0.0,
        "noise_scale": 5.5,
        "emission_color": "chrome_dark",
        "emission_strength": 0.02,
    },
    "oil_sheen": {
        "color": "oil_sheen",
        "accent": "oil_dark",
        "roughness": 0.06,
        "metallic": 0.55,
        "coat": 1.0,
        "coat_roughness": 0.02,
        "subsurface": 0.0,
        "noise_scale": 7.5,
        "emission_color": "patina_mid",
        "emission_strength": 0.12,
    },
    "copper": {
        "color": "copper_mid",
        "accent": "copper_dark",
        "roughness": 0.24,
        "metallic": 0.78,
        "coat": 0.45,
        "coat_roughness": 0.10,
        "subsurface": 0.0,
        "noise_scale": 5.0,
        "emission_color": "copper_dark",
        "emission_strength": 0.04,
    },
    "copper_bright": {
        "color": "copper_bright",
        "accent": "copper_mid",
        "roughness": 0.18,
        "metallic": 0.84,
        "coat": 0.65,
        "coat_roughness": 0.07,
        "subsurface": 0.0,
        "noise_scale": 5.5,
        "emission_color": "copper_bright",
        "emission_strength": 0.14,
    },
    "patina": {
        "color": "patina_mid",
        "accent": "patina_dark",
        "roughness": 0.36,
        "metallic": 0.40,
        "coat": 0.25,
        "coat_roughness": 0.16,
        "subsurface": 0.0,
        "noise_scale": 4.5,
        "emission_color": "patina_mid",
        "emission_strength": 0.06,
    },
    "cable_gloss": {
        "color": "cable_gloss",
        "accent": "cable_black",
        "roughness": 0.08,
        "metallic": 0.28,
        "coat": 1.0,
        "coat_roughness": 0.03,
        "subsurface": 0.0,
        "noise_scale": 6.0,
        "emission_color": "chrome_mid",
        "emission_strength": 0.05,
    },
    "amber_glow": {
        "color": "amber_glow",
        "accent": "amber_dark",
        "roughness": 0.10,
        "metallic": 0.0,
        "coat": 0.85,
        "coat_roughness": 0.04,
        "subsurface": 0.12,
        "noise_scale": 4.5,
        "emission_color": "amber_glow",
        "emission_strength": 2.8,
    },
    "amber_hot": {
        "color": "amber_hot",
        "accent": "amber_glow",
        "roughness": 0.08,
        "metallic": 0.0,
        "coat": 0.90,
        "coat_roughness": 0.03,
        "subsurface": 0.08,
        "noise_scale": 4.0,
        "emission_color": "amber_hot",
        "emission_strength": 4.2,
    },
    "green_glow": {
        "color": "green_glow",
        "accent": "green_dark",
        "roughness": 0.10,
        "metallic": 0.0,
        "coat": 0.85,
        "coat_roughness": 0.04,
        "subsurface": 0.08,
        "noise_scale": 4.5,
        "emission_color": "green_glow",
        "emission_strength": 3.2,
    },
    "steam_bright": {
        "color": "steam_bright",
        "accent": "steam_mid",
        "roughness": 0.42,
        "metallic": 0.0,
        "coat": 0.12,
        "coat_roughness": 0.25,
        "subsurface": 0.35,
        "noise_scale": 4.2,
        "emission_color": "steam_bright",
        "emission_strength": 0.68,
    },
    "steam_mid": {
        "color": "steam_mid",
        "accent": "steam_shadow",
        "roughness": 0.50,
        "metallic": 0.0,
        "coat": 0.08,
        "coat_roughness": 0.30,
        "subsurface": 0.28,
        "noise_scale": 4.8,
        "emission_color": "steam_mid",
        "emission_strength": 0.42,
    },
    "steam_wisp": {
        "color": "steam_bright",
        "accent": "steam_mid",
        "roughness": 0.45,
        "metallic": 0.0,
        "coat": 0.05,
        "coat_roughness": 0.30,
        "subsurface": 0.20,
        "noise_scale": 5.5,
        "emission_color": "steam_bright",
        "emission_strength": 0.55,
        "alpha": 0.78,
    },
    "socket": {
        "color": "forge_void",
        "accent": "chrome_dark",
        "roughness": 0.40,
        "metallic": 0.22,
        "coat": 0.15,
        "coat_roughness": 0.20,
        "subsurface": 0.0,
        "noise_scale": 4.0,
        "emission_color": "forge_void",
        "emission_strength": 0.0,
    },
}

MATS = {}


def pal(name):
    return STYLE["palette"][name]


def asset_path(name):
    return os.path.join(OUT_DIR, name + ".png")


def reset_scene():
    global MATS
    MATS = {}
    scene = bpy.context.scene
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for blocks in (
        bpy.data.meshes,
        bpy.data.curves,
        bpy.data.cameras,
        bpy.data.lights,
        bpy.data.materials,
    ):
        for block in list(blocks):
            blocks.remove(block)
    scene.camera = None
    if scene.world:
        scene.world.use_nodes = True
        bg = scene.world.node_tree.nodes.get("Background")
        if bg:
            bg.inputs["Color"].default_value = STYLE["shading"]["world_color"]
            bg.inputs["Strength"].default_value = STYLE["shading"]["world_strength"]
    return scene


def get_mat(key):
    if key in MATS:
        return MATS[key]
    spec = STYLE["material_specs"][key]
    m = bpy.data.materials.new("l5fx_" + key)
    m.use_nodes = True
    nodes = m.node_tree.nodes
    links = m.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    bsdf.inputs["Roughness"].default_value = spec["roughness"]
    bsdf.inputs["Metallic"].default_value = spec.get("metallic", 0.0)
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = spec.get("coat", 0.0)
        bsdf.inputs["Coat Roughness"].default_value = spec.get("coat_roughness", 0.1)
    if "Subsurface Weight" in bsdf.inputs:
        bsdf.inputs["Subsurface Weight"].default_value = spec.get("subsurface", 0.0)
    bsdf.inputs["Emission Color"].default_value = pal(spec["emission_color"])
    bsdf.inputs["Emission Strength"].default_value = spec.get("emission_strength", 0.0)

    alpha = spec.get("alpha", 1.0)
    bsdf.inputs["Alpha"].default_value = alpha
    if alpha < 1.0:
        m.surface_render_method = "BLENDED"

    coord = nodes.new("ShaderNodeTexCoord")
    tex = nodes.new("ShaderNodeTexNoise")
    tex.inputs["Scale"].default_value = spec.get("noise_scale", 5.0)
    tex.inputs["Detail"].default_value = 3.0
    tex.inputs["Roughness"].default_value = 0.60
    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.26
    ramp.color_ramp.elements[0].color = pal(spec["accent"])
    ramp.color_ramp.elements[1].position = 0.78
    ramp.color_ramp.elements[1].color = pal(spec["color"])
    links.new(coord.outputs["Object"], tex.inputs["Vector"])
    links.new(tex.outputs["Fac"], ramp.inputs["Fac"])
    links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])

    MATS[key] = m
    return m


def assign_mat(obj, key):
    obj.data.materials.append(get_mat(key))


def smooth_mesh(obj):
    if obj.type == "MESH":
        for poly in obj.data.polygons:
            poly.use_smooth = True


def organicize(obj, seed, amount):
    for v in obj.data.vertices:
        p = v.co
        n = (
            math.sin(p.x * 3.1 + seed)
            + math.sin(p.y * 4.3 + seed * 1.7)
            + math.sin(p.z * 5.1 + seed * 0.6)
            + math.sin((p.x + p.y - p.z) * 4.0 + seed * 2.2)
        ) * 0.25
        v.co = p * (1.0 + amount * n)
    obj.data.update()


def blob(name, loc, scale, mat_key, seed=0.0, wobble=0.08, subdivisions=3, rot=(0.0, 0.0, 0.0)):
    bpy.ops.mesh.primitive_ico_sphere_add(
        subdivisions=subdivisions, radius=1.0, location=loc
    )
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    obj.rotation_euler = Euler(rot, "XYZ")
    if wobble:
        organicize(obj, seed, wobble)
    assign_mat(obj, mat_key)
    smooth_mesh(obj)
    return obj


def box(name, loc, scale, mat_key, rot=(0.0, 0.0, 0.0), bevel=0.04):
    bpy.ops.mesh.primitive_cube_add(size=2.0, location=loc)
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    obj.rotation_euler = Euler(rot, "XYZ")
    assign_mat(obj, mat_key)
    if bevel > 0.0:
        mod = obj.modifiers.new("Bevel", "BEVEL")
        mod.width = bevel
        mod.segments = 2
    return obj


def cylinder(name, loc, radius, length, direction, mat_key, vertices=20, smooth=True):
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=vertices, radius=radius, depth=length, location=loc
    )
    obj = bpy.context.object
    obj.name = name
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = Vector(direction).normalized().to_track_quat("Z", "Y")
    assign_mat(obj, mat_key)
    if smooth:
        smooth_mesh(obj)
    return obj


def cylinder_between(name, start, end, radius, mat_key, vertices=20):
    a = Vector(start)
    b = Vector(end)
    vec = b - a
    return cylinder(name, (a + b) * 0.5, radius, vec.length, vec, mat_key, vertices)


def torus_ring(name, loc, major_r, minor_r, axis, mat_key, major_seg=24, minor_seg=10):
    bpy.ops.mesh.primitive_torus_add(
        major_radius=major_r,
        minor_radius=minor_r,
        major_segments=major_seg,
        minor_segments=minor_seg,
        location=loc,
    )
    obj = bpy.context.object
    obj.name = name
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = Vector(axis).normalized().to_track_quat("Z", "Y")
    assign_mat(obj, mat_key)
    smooth_mesh(obj)
    return obj


def hex_prism(name, loc, radius, depth, mat_key, rot_y=0.0):
    """Create a 6-sided prism whose hexagonal face faces the -Y orthographic camera."""
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=6, radius=radius, depth=depth, location=loc
    )
    obj = bpy.context.object
    obj.name = name
    obj.rotation_euler = Euler((math.pi * 0.5, rot_y, 0.0), "XYZ")
    assign_mat(obj, mat_key)
    return obj


def spike(name, loc, r1, r2, length, direction, mat_key, vertices=12):
    bpy.ops.mesh.primitive_cone_add(
        vertices=vertices, radius1=r1, radius2=r2, depth=length, location=loc
    )
    obj = bpy.context.object
    obj.name = name
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = Vector(direction).normalized().to_track_quat("Z", "Y")
    assign_mat(obj, mat_key)
    smooth_mesh(obj)
    return obj


def tube(name, points, radius, mat_key, cyclic=False, radii=None, resolution=8):
    curve = bpy.data.curves.new(name + "_curve", "CURVE")
    curve.dimensions = "3D"
    curve.resolution_u = resolution
    curve.bevel_depth = radius
    curve.bevel_resolution = 3
    curve.use_fill_caps = not cyclic
    spline = curve.splines.new("BEZIER")
    spline.bezier_points.add(len(points) - 1)
    for idx, (bp, co) in enumerate(zip(spline.bezier_points, points)):
        bp.co = co
        bp.handle_left_type = "AUTO"
        bp.handle_right_type = "AUTO"
        if radii is not None:
            bp.radius = radii[idx]
    spline.use_cyclic_u = cyclic
    obj = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(obj)
    assign_mat(obj, mat_key)
    return obj


def add_lights():
    def sun(name, energy, col, rot_deg):
        data = bpy.data.lights.new(name, "SUN")
        data.energy = energy
        data.color = col
        obj = bpy.data.objects.new(name, data)
        obj.rotation_euler = tuple(math.radians(a) for a in rot_deg)
        bpy.context.collection.objects.link(obj)

    sun("KeySun", STYLE["shading"]["key_energy"], (1.0, 0.92, 0.80), (34, -22, -20))
    sun("FillSun", STYLE["shading"]["fill_energy"], (0.46, 0.88, 0.72), (-18, 36, 26))
    sun("RimSun", STYLE["shading"]["rim_energy"], (0.82, 1.0, 0.56), (-42, -16, 152))

    glint = bpy.data.lights.new("ChromeGlint", "POINT")
    glint.energy = STYLE["shading"]["glint_energy"]
    glint.color = (0.94, 1.0, 0.90)
    glint_obj = bpy.data.objects.new("ChromeGlint", glint)
    glint_obj.location = (-1.8, -4.5, 2.8)
    bpy.context.collection.objects.link(glint_obj)


def _set_glare_param(glare, attr_name, input_name, value):
    if input_name in glare.inputs:
        glare.inputs[input_name].default_value = value
    elif hasattr(glare, attr_name):
        setattr(glare, attr_name, value)


def setup_camera_and_render(name, bounds, margin=None):
    scene = bpy.context.scene
    width, height = ASSETS[name]["size"]
    minx, maxx, minz, maxz = bounds
    m = STYLE["camera"]["margin"] if margin is None else margin
    aspect = float(width) / float(height)
    ortho_w = max((maxx - minx) * m, (maxz - minz) * m * aspect)

    cam_data = bpy.data.cameras.new(name + "_cam")
    cam_data.type = "ORTHO"
    cam_data.sensor_fit = "HORIZONTAL"
    cam_data.ortho_scale = ortho_w
    cam_data.clip_start = 0.1
    cam_data.clip_end = 100.0
    cam = bpy.data.objects.new(name + "_cam", cam_data)
    cam.location = ((minx + maxx) * 0.5, -STYLE["camera"]["distance"], (minz + maxz) * 0.5)
    cam.rotation_euler = (math.pi * 0.5, 0.0, 0.0)
    bpy.context.collection.objects.link(cam)
    scene.camera = cam

    scene.render.engine = STYLE["render"]["engine"]
    if hasattr(scene, "eevee") and hasattr(scene.eevee, "taa_render_samples"):
        scene.eevee.taa_render_samples = STYLE["render"]["samples"]
    scene.render.resolution_x = width
    scene.render.resolution_y = height
    scene.render.resolution_percentage = STYLE["render"]["resolution_percentage"]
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

    print("[level5-setpieces] rendering " + name, flush=True)
    bpy.ops.render.render(write_still=True)
    apply_dark_outline(asset_path(name))


def image_array(path):
    img = bpy.data.images.load(path, check_existing=False)
    arr = np.empty(len(img.pixels), dtype=np.float32)
    img.pixels.foreach_get(arr)
    arr = arr.reshape((img.size[1], img.size[0], 4)).copy()
    bpy.data.images.remove(img)
    return arr


def write_image(path, arr):
    arr = np.clip(arr, 0.0, 1.0).astype(np.float32)
    img = bpy.data.images.new(
        os.path.basename(path),
        width=arr.shape[1],
        height=arr.shape[0],
        alpha=True,
    )
    img.pixels.foreach_set(arr.reshape(-1))
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


def apply_dark_outline(path):
    """Add a crisp dark outline so set-pieces read clearly over Level 5 backgrounds."""
    arr = image_array(path)
    h, w, _ = arr.shape
    rad = STYLE["outline"]["radius_px"]
    thresh = STYLE["outline"]["alpha_threshold"]
    col = np.array(STYLE["outline"]["color"], dtype=np.float32)
    strength = STYLE["outline"]["strength"]

    alpha = arr[..., 3]
    mask = alpha >= thresh
    dilated = mask.copy()
    for dy in range(-rad, rad + 1):
        for dx in range(-rad, rad + 1):
            if dx * dx + dy * dy > rad * rad + 1:
                continue
            y0_dst = max(0, dy)
            y1_dst = min(h, h + dy)
            x0_dst = max(0, dx)
            x1_dst = min(w, w + dx)
            y0_src = max(0, -dy)
            y1_src = min(h, h - dy)
            x0_src = max(0, -dx)
            x1_src = min(w, w - dx)
            dilated[y0_dst:y1_dst, x0_dst:x1_dst] |= mask[y0_src:y1_src, x0_src:x1_src]

    # Never paint into the 2px corner margin so corners remain strictly transparent.
    dilated[:2, :2] = False
    dilated[:2, -2:] = False
    dilated[-2:, :2] = False
    dilated[-2:, -2:] = False

    outline_alpha = np.where(dilated, strength, 0.0).astype(np.float32)
    sa = alpha[..., None]
    da = outline_alpha[..., None]
    out_a = sa + da * (1.0 - sa)
    safe_a = np.where(out_a > 1e-5, out_a, 1.0)
    out_rgb = (arr[..., :3] * sa + col[None, None, :] * da * (1.0 - sa)) / safe_a
    out = np.concatenate([out_rgb, out_a], axis=-1)
    out = np.where(out_a > 1e-4, out, 0.0)
    write_image(path, out)


def build_steam_plume():
    """192x480 tall billowing column of white steam venting from a heavy floor grate."""
    reset_scene()
    seed = STYLE["seed"] + 11

    # Heavy biomech floor grate base at bottom: dark chrome frame + copper collar + amber vent glow.
    box("GrateBaseFrame", (0.0, 0.05, -2.86), (1.16, 0.56, 0.24), "dark_chrome", bevel=0.05)
    box("GrateCopperRim", (0.0, -0.06, -2.62), (1.06, 0.48, 0.12), "copper", bevel=0.04)
    box("GrateHeatCore", (0.0, 0.02, -2.78), (0.86, 0.24, 0.14), "amber_glow", bevel=0.02)

    # Thick vertical grate bars (fewer, bolder bars for crisp silhouette).
    for idx, gx in enumerate((-0.72, -0.36, 0.0, 0.36, 0.72)):
        box(f"GrateBar_{idx}", (gx, -0.28, -2.82), (0.085, 0.14, 0.22), "chrome", bevel=0.02)

    # Corner copper bolts & patina flange ears anchoring the floor grate.
    for side in (-1.0, 1.0):
        cylinder(
            f"GrateBolt_{int(side)}",
            (side * 1.02, -0.32, -2.86),
            0.10,
            0.22,
            (0.0, 1.0, 0.0),
            "copper_bright",
            vertices=8,
            smooth=False,
        )
        box(f"GrateLug_{int(side)}", (side * 1.18, 0.08, -2.96), (0.14, 0.36, 0.14), "patina", bevel=0.03)

    # Pressurised core jet column rising from the grate (broad, clean billowing spine).
    jet_pts = [
        (0.0, 0.0, -2.52),
        (-0.08, -0.02, -1.65),
        (0.10, 0.0, -0.65),
        (-0.06, -0.02, 0.45),
        (0.08, 0.0, 1.55),
        (0.02, 0.02, 2.55),
    ]
    jet_radii = [0.62, 0.76, 0.88, 1.00, 1.10, 0.82]
    tube("SteamCoreJet", jet_pts, 0.56, "steam_mid", radii=jet_radii, resolution=8)

    # Layered billowing white steam puffs widening cleanly toward the top.
    # Fewer, bolder spheres give strong readable cloud silhouettes.
    puffs = [
        # (x, y, z, sx, sy, sz, mat)
        (-0.34, -0.18, -2.26, 0.44, 0.36, 0.40, "steam_bright"),
        (0.32, -0.14, -2.14, 0.42, 0.34, 0.38, "steam_mid"),
        (0.02, -0.28, -1.86, 0.52, 0.38, 0.48, "steam_bright"),
        (-0.44, -0.10, -1.36, 0.54, 0.42, 0.50, "steam_mid"),
        (0.42, -0.22, -1.04, 0.56, 0.44, 0.52, "steam_bright"),
        (-0.10, -0.32, -0.66, 0.62, 0.44, 0.56, "steam_bright"),
        (-0.56, -0.14, -0.18, 0.58, 0.44, 0.56, "steam_mid"),
        (0.50, -0.18, 0.16, 0.64, 0.48, 0.60, "steam_bright"),
        (-0.08, -0.34, 0.56, 0.68, 0.48, 0.62, "steam_bright"),
        (-0.58, -0.16, 1.02, 0.66, 0.50, 0.62, "steam_mid"),
        (0.52, -0.20, 1.38, 0.68, 0.50, 0.64, "steam_bright"),
        (-0.16, -0.30, 1.82, 0.72, 0.52, 0.66, "steam_bright"),
        (0.46, -0.14, 2.26, 0.62, 0.46, 0.56, "steam_mid"),
        (-0.38, -0.20, 2.52, 0.56, 0.44, 0.52, "steam_bright"),
        (0.06, -0.24, 2.86, 0.52, 0.42, 0.44, "steam_bright"),
    ]
    for i, (px, py, pz, sx, sy, sz, mk) in enumerate(puffs):
        blob(f"SteamPuff_{i}", (px, py, pz), (sx, sy, sz), mk, seed + i * 3.1, 0.09, 3)

    # Detached rising wisps flanking the upper plume for dynamic venting motion.
    wisps = [
        (-0.92, -0.10, 0.84, 0.24, 0.20, 0.28),
        (0.94, -0.10, 1.82, 0.26, 0.22, 0.30),
        (-0.84, -0.10, 2.42, 0.22, 0.18, 0.24),
        (0.68, -0.12, 2.94, 0.24, 0.20, 0.22),
    ]
    for i, (wx, wy, wz, sx, sy, sz) in enumerate(wisps):
        blob(f"SteamWisp_{i}", (wx, wy, wz), (sx, sy, sz), "steam_wisp", seed + 40 + i, 0.10, 2)

    add_lights()
    setup_camera_and_render("steam_plume", (-1.36, 1.36, -3.30, 3.45), margin=1.06)


def build_piston_column():
    """256x192 chrome piston and hydraulic cylinder assembly with dark oil sheen."""
    reset_scene()
    seed = STYLE["seed"] + 23

    # Heavy horizontal-biased side-view hydraulic assembly facing +X.
    # Left end: heavy dark-chrome cylinder barrel with copper flange collars & structural ribs.
    cylinder_between("MainCylinder", (-1.92, 0.0, 0.0), (0.18, 0.0, 0.0), 0.72, "dark_chrome", vertices=24)

    # Three bold external copper/patina reinforcement rings on the cylinder barrel.
    for idx, rx in enumerate((-1.62, -0.88, -0.12)):
        mat_k = "copper" if idx != 1 else "patina"
        cylinder(f"CylinderBand_{idx}", (rx, 0.0, 0.0), 0.84, 0.22, (1.0, 0.0, 0.0), mat_k, vertices=24)

    # Heavy rear end-cap & ribbed bone-metal mounting bracket on -X.
    cylinder("RearCap", (-1.98, 0.0, 0.0), 0.86, 0.24, (1.0, 0.0, 0.0), "copper", vertices=20)
    box("RearMount", (-2.14, 0.04, 0.0), (0.18, 0.56, 0.96), "bone", bevel=0.05)

    # Gleaming chrome piston shaft extending +X out of the cylinder gland.
    cylinder("GlandSeal", (0.28, 0.0, 0.0), 0.56, 0.28, (1.0, 0.0, 0.0), "copper_bright", vertices=20)
    cylinder_between("PistonRod", (0.34, 0.0, 0.0), (1.76, 0.0, 0.0), 0.34, "chrome", vertices=24)

    # Glossy dark iridescent oil-sheen sleeve bands & wet oil drips clinging to the chrome rod.
    cylinder("OilBandA", (0.72, 0.0, 0.0), 0.365, 0.34, (1.0, 0.0, 0.0), "oil_sheen", vertices=24)
    cylinder("OilBandB", (1.28, 0.0, 0.0), 0.362, 0.24, (1.0, 0.0, 0.0), "oil_sheen", vertices=24)
    oil_drips = [
        (0.68, -0.20, -0.44, 0.11, 0.10, 0.20),
        (1.24, -0.22, -0.42, 0.10, 0.09, 0.18),
        (0.28, -0.32, -0.62, 0.12, 0.10, 0.16),
    ]
    for i, (ox, oy, oz, sx, sy, sz) in enumerate(oil_drips):
        blob(f"OilDrip_{i}", (ox, oy, oz), (sx, sy, sz), "oil_sheen", seed + i * 2, 0.06, 2)

    # Heavy chrome & dark-chrome hammer ram head on the +X piston tip.
    box("RamHeadBase", (1.84, 0.0, 0.0), (0.24, 0.62, 0.88), "chrome", bevel=0.06)
    box("RamHeadFace", (2.06, -0.02, 0.0), (0.12, 0.52, 0.72), "copper_bright", bevel=0.04)

    # Upper copper bypass conduit pipe arching over the cylinder + glowing amber pressure core.
    pipe_pts = [
        (-1.46, -0.28, 0.72),
        (-1.12, -0.32, 1.18),
        (0.08, -0.32, 1.18),
        (0.32, -0.28, 0.54),
    ]
    tube("BypassPipe", pipe_pts, 0.14, "copper", resolution=8)
    torus_ring("PipeJointA", (-1.12, -0.32, 1.16), 0.16, 0.06, (1.0, 0.0, 0.2), "chrome")
    torus_ring("PipeJointB", (0.08, -0.32, 1.16), 0.16, 0.06, (1.0, 0.0, -0.2), "chrome")

    # Lower wet sinew-wrapped hydraulic hose & glowing green-amber pressure gauge window.
    hose_pts = [
        (-1.48, -0.24, -0.74),
        (-0.84, -0.30, -1.16),
        (0.10, -0.30, -1.10),
        (0.42, -0.24, -0.52),
    ]
    tube("LowerHose", hose_pts, 0.13, "sinew", resolution=8)
    box("GaugeHousing", (-0.88, -0.68, 0.02), (0.38, 0.24, 0.30), "dark_chrome", bevel=0.04)
    box("GaugeGlow", (-0.88, -0.82, 0.02), (0.26, 0.12, 0.16), "amber_glow", bevel=0.02)
    blob("GaugeIndicator", (-0.54, -0.82, 0.02), (0.10, 0.08, 0.10), "green_glow", seed + 12, 0.02, 2)

    add_lights()
    setup_camera_and_render("piston_column", (-2.42, 2.42, -1.62, 1.62), margin=1.08)


def build_hive_cell_cluster():
    """240x160 cluster of glowing amber hexagonal hive cells fused with ribbed bone."""
    reset_scene()
    seed = STYLE["seed"] + 37

    # Dark organic bone-and-sinew backing mass fusing the cluster together.
    blob("ClusterMassA", (-0.10, 0.42, 0.02), (1.58, 0.42, 0.92), "bone", seed, 0.12, 3)
    blob("ClusterMassB", (0.28, 0.46, -0.06), (1.28, 0.38, 0.84), "sinew", seed + 2, 0.14, 3)

    # 7 large bold hexagonal hive cells (fewer, thicker cells so each hex reads crisply).
    # Flat-top hex lattice spacing: r = 0.54.
    r_outer = 0.56
    r_inner = 0.39
    dx = r_outer * 1.54
    dz = r_outer * math.sqrt(3.0) * 0.92
    cell_coords = [
        (0.0, 0.0, "amber_hot"),
        (-dx, dz * 0.5, "amber_glow"),
        (-dx, -dz * 0.5, "amber_glow"),
        (dx, dz * 0.5, "amber_glow"),
        (dx, -dz * 0.5, "green_glow"),
        (0.0, dz, "amber_glow"),
        (0.0, -dz, "amber_glow"),
    ]
    for i, (cx, cz, glow_mat) in enumerate(cell_coords):
        # Thick outer chitin/bone-copper hex wall.
        wall_mat = "bone_light" if i % 2 == 0 else "copper"
        hex_prism(f"HexWall_{i}", (cx, 0.06, cz), r_outer, 0.72, wall_mat, rot_y=math.pi / 6.0)
        # Recessed dark bevel collar framing the glowing core.
        hex_prism(f"HexRim_{i}", (cx, -0.22, cz), r_inner * 1.12, 0.24, "socket", rot_y=math.pi / 6.0)
        # Glowing luminescent amber/green-amber cell core.
        hex_prism(f"HexCore_{i}", (cx, -0.32, cz), r_inner, 0.16, glow_mat, rot_y=math.pi / 6.0)
        # Central hot drop inside each cell for rich depth.
        blob(
            f"HexNode_{i}",
            (cx, -0.44, cz),
            (0.14, 0.08, 0.14),
            "amber_hot" if glow_mat != "green_glow" else "green_glow",
            seed + 10 + i,
            0.05,
            2,
        )

    # Bold fused bone ribs & chrome/copper clamps gripping the upper & lower edges of the hive.
    upper_rib = [
        (-1.72, -0.10, 0.22),
        (-1.12, -0.24, 1.02),
        (0.04, -0.20, 1.26),
        (1.18, -0.24, 0.98),
        (1.76, -0.10, 0.20),
    ]
    lower_rib = [
        (-1.68, -0.12, -0.32),
        (-1.02, -0.26, -1.04),
        (0.08, -0.20, -1.24),
        (1.16, -0.26, -0.96),
        (1.72, -0.12, -0.28),
    ]
    tube("UpperBoneRib", upper_rib, 0.16, "bone_light", radii=[0.55, 1.1, 1.2, 1.05, 0.55])
    tube("LowerBoneRib", lower_rib, 0.15, "bone", radii=[0.55, 1.05, 1.15, 1.0, 0.55])

    # Thick wet sinew tendrils weaving across the bone-to-hex seams.
    sinew_a = [
        (-1.62, -0.24, 0.56),
        (-0.56, -0.42, 0.44),
        (0.46, -0.44, -0.42),
        (1.58, -0.24, -0.52),
    ]
    sinew_b = [
        (-1.54, -0.24, -0.62),
        (-0.42, -0.42, -0.46),
        (0.54, -0.42, 0.46),
        (1.56, -0.24, 0.54),
    ]
    tube("HiveSinewA", sinew_a, 0.085, "sinew_hot", radii=[0.5, 1.1, 1.0, 0.5])
    tube("HiveSinewB", sinew_b, 0.080, "sinew", radii=[0.5, 1.0, 1.1, 0.5])

    # Four bold bone spurs framing the left & right flanks for unmistakable silhouette.
    for idx, (sx, sz, dx_v, dz_v) in enumerate((
        (-1.76, 0.42, -1.0, 0.35),
        (-1.74, -0.46, -1.0, -0.35),
        (1.78, 0.38, 1.0, 0.35),
        (1.76, -0.44, 1.0, -0.35),
    )):
        spike(f"BoneSpur_{idx}", (sx, -0.04, sz), 0.16, 0.02, 0.52, (dx_v, 0.0, dz_v), "bone_light", vertices=10)

    add_lights()
    setup_camera_and_render("hive_cell_cluster", (-2.18, 2.18, -1.48, 1.48), margin=1.08)


def build_cable_loop():
    """128x128 looped bundle of glossy black cables with heavy copper ends."""
    reset_scene()
    seed = STYLE["seed"] + 53

    # Thick U-loop bundle of three glossy black cables with clear negative space in the center.
    # Left & right terminals point upward (+Z) with heavy copper ferrules.
    loop_main = [
        (-0.82, 0.0, 0.72),
        (-0.96, 0.0, -0.18),
        (-0.54, 0.0, -0.88),
        (0.0, 0.0, -1.04),
        (0.54, 0.0, -0.88),
        (0.96, 0.0, -0.18),
        (0.82, 0.0, 0.72),
    ]
    loop_front = [
        (-0.66, -0.22, 0.66),
        (-0.76, -0.24, -0.10),
        (-0.40, -0.24, -0.72),
        (0.0, -0.22, -0.86),
        (0.40, -0.24, -0.72),
        (0.76, -0.24, -0.10),
        (0.66, -0.22, 0.66),
    ]
    loop_outer = [
        (-0.96, 0.16, 0.64),
        (-1.12, 0.16, -0.24),
        (-0.64, 0.16, -1.02),
        (0.0, 0.16, -1.18),
        (0.64, 0.16, -1.02),
        (1.12, 0.16, -0.24),
        (0.96, 0.16, 0.64),
    ]
    tube("CableMain", loop_main, 0.19, "cable_gloss", resolution=10)
    tube("CableFront", loop_front, 0.13, "cable_gloss", resolution=10)
    tube("CableOuter", loop_outer, 0.12, "dark_chrome", resolution=10)

    # Three bold chrome/patina cable clamps binding the bundle at bottom and sides.
    torus_ring("ClampBottom", (0.0, -0.02, -1.02), 0.30, 0.085, (1.0, 0.0, 0.0), "chrome")
    torus_ring("ClampLeft", (-0.94, -0.02, -0.16), 0.28, 0.075, (0.12, 0.0, 1.0), "patina")
    torus_ring("ClampRight", (0.94, -0.02, -0.16), 0.28, 0.075, (-0.12, 0.0, 1.0), "patina")

    # Heavy copper ferrule collars and exposed copper connector plugs on both ends.
    for side in (-1.0, 1.0):
        ex = side * 0.82
        # Main copper ferrule sleeve.
        cylinder(f"CopperSleeve_{int(side)}", (ex, -0.04, 0.78), 0.28, 0.36, (0.0, 0.0, 1.0), "copper", vertices=18)
        # Bright copper flange ring.
        cylinder(f"CopperFlange_{int(side)}", (ex, -0.04, 0.98), 0.32, 0.12, (0.0, 0.0, 1.0), "copper_bright", vertices=18)
        # Exposed copper terminal pin / contact lug.
        cylinder(f"CopperPin_{int(side)}", (ex, -0.04, 1.16), 0.14, 0.26, (0.0, 0.0, 1.0), "copper_bright", vertices=14)
        # Subtle green-amber charge spark dot at the copper terminal tip.
        glow_k = "amber_hot" if side < 0 else "green_glow"
        blob(f"TerminalGlow_{int(side)}", (ex, -0.18, 1.24), (0.10, 0.08, 0.10), glow_k, seed + int(side), 0.02, 2)

    add_lights()
    setup_camera_and_render("cable_loop", (-1.42, 1.42, -1.42, 1.42), margin=1.08)


def build_rib_arch():
    """320x240 bone-and-chrome ribcage arch with wet sinew cables."""
    reset_scene()
    seed = STYLE["seed"] + 71

    # Main horseshoe structural chrome arch spine (thick and bold).
    n_arch = 13
    arch_pts = []
    arch_r = []
    for i in range(n_arch):
        t = i / (n_arch - 1)
        ang = math.pi * (1.0 - t)
        x = math.cos(ang) * 2.02
        z = -1.16 + math.sin(ang) * 2.26
        arch_pts.append((x, 0.08, z))
        arch_r.append(1.18 if (i <= 1 or i >= n_arch - 2) else 0.96 + 0.12 * math.sin(t * math.pi))
    tube("ChromeArchSpine", arch_pts, 0.27, "dark_chrome", radii=arch_r, resolution=10)

    # Secondary gleaming chrome hydraulic rail tracing the outer crest.
    crest_pts = [
        (math.cos(math.pi * (1.0 - i / 10.0)) * 2.26, -0.06, -1.16 + math.sin(math.pi * (1.0 - i / 10.0)) * 2.48)
        for i in range(11)
    ]
    tube("ChromeCrestRail", crest_pts, 0.11, "chrome", resolution=10)

    # Heavy copper & dark-chrome base plinths anchoring both ends of the arch.
    for side in (-1.0, 1.0):
        box(f"ArchPlinth_{int(side)}", (side * 2.04, 0.02, -1.32), (0.56, 0.44, 0.28), "copper", bevel=0.05)
        box(f"ArchFoot_{int(side)}", (side * 2.06, -0.06, -1.52), (0.64, 0.48, 0.14), "dark_chrome", bevel=0.04)

    # 7 large, thick ribbed-bone ribs & dorsal spurs (fewer and bolder for crisp silhouette).
    n_ribs = 7
    for i in range(n_ribs):
        t = (i + 0.5) / n_ribs
        ang = math.pi * (1.0 - t)
        nx, nz = math.cos(ang), math.sin(ang)
        bx = nx * 2.00
        bz = -1.16 + nz * 2.24

        # Thick curved bone rib sweeping inward & slightly forward (+X).
        rib_len = 0.78 + 0.16 * math.sin(t * math.pi)
        rib_pts = [
            (bx - nx * 0.02, -0.18, bz - nz * 0.02),
            (bx - nx * rib_len * 0.50 + 0.12, -0.34, bz - nz * rib_len * 0.50),
            (bx - nx * rib_len + 0.18, -0.22, bz - nz * rib_len),
        ]
        tube(
            f"BoneRib_{i}",
            rib_pts,
            0.145,
            "bone_light" if i % 2 == 0 else "bone",
            radii=[1.22, 0.92, 0.34],
            resolution=6,
        )

        # Copper clamping collar where each bone rib meets the chrome spine.
        torus_ring(
            f"RibClamp_{i}",
            (bx, -0.04, bz),
            0.29,
            0.075,
            (-nz, 0.0, nx),
            "copper" if i % 2 == 0 else "patina",
            major_seg=18,
            minor_seg=8,
        )

        # Bold outer bone-and-chrome dorsal spur.
        spur_len = 0.48 + 0.18 * math.sin(t * math.pi)
        sx = bx + nx * (0.24 + spur_len * 0.46)
        sz = bz + nz * (0.24 + spur_len * 0.46)
        spike(
            f"ArchSpur_{i}",
            (sx, -0.04, sz),
            0.15,
            0.025,
            spur_len,
            (nx + 0.16, 0.0, nz),
            "bone_light" if i % 2 == 1 else "chrome",
            vertices=10,
        )

        # Glowing green-amber hive junction node at each rib root.
        glow_k = "green_glow" if i in (1, 3, 5) else "amber_glow"
        blob(f"ArchNode_{i}", (bx - nx * 0.14, -0.28, bz - nz * 0.14), (0.14, 0.10, 0.14), glow_k, seed + 20 + i, 0.06, 2)

    # Thick wet sinew cables & glossy black power cable slung cleanly along the inner arch.
    sinew_outer = []
    sinew_inner = []
    for i in range(n_ribs):
        t = (i + 0.5) / n_ribs
        ang = math.pi * (1.0 - t)
        nx, nz = math.cos(ang), math.sin(ang)
        sinew_outer.append((nx * 1.84, -0.26, -1.16 + nz * 2.08))
        sinew_inner.append((nx * 1.46, -0.32, -1.16 + nz * 1.66))
    tube("ArchSinewCable", sinew_outer, 0.105, "sinew_hot", resolution=8)
    tube("ArchBlackCable", sinew_inner, 0.078, "cable_gloss", resolution=8)

    # Two bold hanging sinew-cable festoons under the keystone (leaving the archway open).
    for idx, (x0, x1, sag) in enumerate(((-0.92, -0.06, 0.48), (0.06, 0.92, 0.52))):
        festoon = [
            (x0, -0.30, 0.58),
            ((x0 + x1) * 0.5, -0.34, sag - 0.24),
            (x1, -0.30, 0.58),
        ]
        tube(f"KeystoneCable_{idx}", festoon, 0.068, "sinew", resolution=8)

    add_lights()
    setup_camera_and_render("rib_arch", (-2.80, 2.80, -1.96, 2.24), margin=1.08)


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
    """Assemble 1600x900 RGBA contact sheet displaying all 5 Hive Forge set-pieces."""
    width, height = CONTACT_SHEET_SIZE
    canvas = np.zeros((height, width, 4), dtype=np.float32)
    top = np.array(pal("sheet_bg_top")[:3], dtype=np.float32)
    bot = np.array(pal("sheet_bg_bot")[:3], dtype=np.float32)
    t = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    canvas[..., :3] = bot * (1.0 - t) + top * t
    canvas[..., 3] = 1.0

    copper = np.array(pal("copper_mid")[:3], dtype=np.float32)
    amber = np.array(pal("amber_glow")[:3], dtype=np.float32)
    green = np.array(pal("green_glow")[:3], dtype=np.float32)

    # Subtle biomech copper/green grid lines for scale readability.
    for y in range(48, height - 32, 64):
        canvas[y:y + 1, :, :3] += copper * 0.09
    for x in range(48, width - 32, 80):
        canvas[:, x:x + 1, :3] += green * 0.04

    # Framed preview boxes (Blender image coordinates: y=0 is bottom).
    panels = [
        ("steam_plume", 48, 84, 340, 816, 1.42),
        ("piston_column", 376, 468, 920, 816, 1.65),
        ("hive_cell_cluster", 956, 468, 1552, 816, 1.95),
        ("cable_loop", 376, 84, 780, 432, 2.25),
        ("rib_arch", 816, 84, 1552, 432, 1.38),
    ]
    for name, x0, y0, x1, y1, scale in panels:
        draw_rect(canvas, x0, y0, x1, y1, (0.022, 0.036, 0.032, 0.68))
        canvas[y1 - 2:y1, x0:x1, :3] = amber * 0.72
        canvas[y0:y0 + 2, x0:x1, :3] = copper * 0.78
        img = image_array(asset_path(name))
        sw = max(1, int(img.shape[1] * scale))
        sh = max(1, int(img.shape[0] * scale))
        max_w, max_h = (x1 - x0) - 24, (y1 - y0) - 24
        if sw > max_w or sh > max_h:
            fit = min(max_w / float(sw), max_h / float(sh))
            sw = max(1, int(sw * fit))
            sh = max(1, int(sh * fit))
        img = resize_nearest(img, sw, sh)
        px = x0 + ((x1 - x0) - sw) // 2
        py = y0 + ((y1 - y0) - sh) // 2
        composite(canvas, img, px, py)

    # Outer top & bottom framing bars.
    canvas[height - 40:height - 38, 48:width - 48, :3] = amber * 0.80
    canvas[40:42, 48:width - 48, :3] = green * 0.55

    write_image(asset_path("contact_sheet"), canvas)
    print("[level5-setpieces] wrote contact_sheet", flush=True)


BUILDERS = {
    "steam_plume": build_steam_plume,
    "piston_column": build_piston_column,
    "hive_cell_cluster": build_hive_cell_cluster,
    "cable_loop": build_cable_loop,
    "rib_arch": build_rib_arch,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    for name in ASSETS:
        if name not in BUILDERS:
            raise RuntimeError("missing builder: " + name)
    for name in ASSETS:
        BUILDERS[name]()
    build_contact_sheet()
    print("[level5-setpieces] complete", flush=True)


if __name__ == "__main__":
    main()
