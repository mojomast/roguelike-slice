"""Procedural Level 3 blood-level set-piece sprites (ART-L3FX).

Generates 5 visceral stylized set-piece sprites and a contact sheet using
headless Blender 4.5 (Eevee Next, orthographic side camera facing +X,
transparent RGBA 8-bit PNGs, deterministic fixed seeds, numpy compositing).

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level3/setpieces/build.py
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

OUT_DIR = os.environ.get("LEVEL3_OUT") or SCRIPT_DIR

# Exact deliverable pixel specifications.
ASSETS = {
    "blood_fall": {"kind": "sprite", "size": (192, 480)},
    "heart_valve": {"kind": "sprite", "size": (256, 192)},
    "vein_cluster": {"kind": "sprite", "size": (240, 160)},
    "pus_bubble": {"kind": "sprite", "size": (128, 128)},
    "bone_arch": {"kind": "sprite", "size": (320, 240)},
}

CONTACT_SHEET_SIZE = (1600, 900)

# Data-driven style block derived from neon_style for cohesive glow & render settings.
STYLE = copy.deepcopy(neon_style.STYLE)
STYLE["seed"] = 307
STYLE["palette"].update({
    "blood_void": (0.045, 0.005, 0.012, 1.0),
    "outline_dark": (0.04, 0.004, 0.010, 1.0),
    "blood_dark": (0.24, 0.012, 0.028, 1.0),
    "blood_mid": (0.58, 0.012, 0.028, 1.0),
    "blood_bright": (0.96, 0.09, 0.14, 1.0),
    "flesh_dark": (0.18, 0.022, 0.038, 1.0),
    "flesh_mid": (0.44, 0.045, 0.075, 1.0),
    "flesh_light": (0.76, 0.16, 0.22, 1.0),
    "foam_pink": (0.96, 0.68, 0.72, 1.0),
    "foam_hot": (1.00, 0.88, 0.84, 1.0),
    "bile_dark": (0.36, 0.22, 0.025, 1.0),
    "bile_amber": (0.94, 0.72, 0.12, 1.0),
    "bile_hot": (1.00, 0.92, 0.42, 1.0),
    "bone_dark": (0.30, 0.22, 0.17, 1.0),
    "bone_mid": (0.76, 0.68, 0.54, 1.0),
    "bone_light": (0.95, 0.90, 0.78, 1.0),
    "tendon": (0.86, 0.62, 0.56, 1.0),
    "sheet_bg_top": (0.12, 0.014, 0.028, 1.0),
    "sheet_bg_bot": (0.032, 0.004, 0.010, 1.0),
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
    "glare_mix": -0.55,
})
STYLE["shading"].update({
    "view_transform": "Standard",
    "look": "Medium High Contrast",
    "exposure": -0.25,
    "world_color": (0.03, 0.005, 0.012, 1.0),
    "world_strength": 0.22,
    "key_energy": 2.4,
    "fill_energy": 0.85,
    "rim_energy": 1.4,
    "glint_energy": 55.0,
})
STYLE["outline"] = {
    "radius_px": 2,
    "alpha_threshold": 0.18,
    "color": (0.045, 0.005, 0.012),
    "strength": 0.96,
}
STYLE["camera"].update({
    "distance": 18.0,
    "margin": 1.12,
})
STYLE["material_specs"] = {
    "wet_blood": {
        "color": "blood_mid",
        "accent": "blood_dark",
        "roughness": 0.09,
        "coat": 1.0,
        "coat_roughness": 0.04,
        "subsurface": 0.15,
        "noise_scale": 6.0,
        "emission_color": "blood_bright",
        "emission_strength": 0.25,
    },
    "blood_dark": {
        "color": "blood_dark",
        "accent": "blood_void",
        "roughness": 0.16,
        "coat": 0.9,
        "coat_roughness": 0.08,
        "subsurface": 0.06,
        "noise_scale": 5.0,
        "emission_color": "blood_dark",
        "emission_strength": 0.08,
    },
    "blood_glow": {
        "color": "blood_bright",
        "accent": "blood_mid",
        "roughness": 0.08,
        "coat": 1.0,
        "coat_roughness": 0.03,
        "subsurface": 0.20,
        "noise_scale": 7.0,
        "emission_color": "blood_bright",
        "emission_strength": 2.8,
    },
    "flesh": {
        "color": "flesh_mid",
        "accent": "flesh_dark",
        "roughness": 0.20,
        "coat": 0.85,
        "coat_roughness": 0.08,
        "subsurface": 0.22,
        "noise_scale": 5.5,
        "emission_color": "blood_mid",
        "emission_strength": 0.12,
    },
    "wet_flesh": {
        "color": "flesh_light",
        "accent": "flesh_mid",
        "roughness": 0.11,
        "coat": 1.0,
        "coat_roughness": 0.04,
        "subsurface": 0.28,
        "noise_scale": 7.5,
        "emission_color": "blood_bright",
        "emission_strength": 0.22,
    },
    "cavity_dark": {
        "color": "blood_void",
        "accent": "flesh_dark",
        "roughness": 0.35,
        "coat": 0.3,
        "coat_roughness": 0.20,
        "subsurface": 0.0,
        "noise_scale": 4.0,
        "emission_color": "blood_dark",
        "emission_strength": 0.04,
    },
    "foam": {
        "color": "foam_pink",
        "accent": "foam_hot",
        "roughness": 0.18,
        "coat": 0.9,
        "coat_roughness": 0.06,
        "subsurface": 0.30,
        "noise_scale": 9.0,
        "emission_color": "foam_hot",
        "emission_strength": 0.75,
    },
    "wet_specular": {
        "color": "foam_hot",
        "accent": "foam_pink",
        "roughness": 0.04,
        "coat": 1.0,
        "coat_roughness": 0.02,
        "subsurface": 0.0,
        "noise_scale": 4.0,
        "emission_color": "foam_hot",
        "emission_strength": 2.2,
    },
    "bile_translucent": {
        "color": "bile_amber",
        "accent": "bile_dark",
        "roughness": 0.07,
        "coat": 1.0,
        "coat_roughness": 0.03,
        "subsurface": 0.35,
        "noise_scale": 6.5,
        "emission_color": "bile_amber",
        "emission_strength": 1.05,
        "alpha": 0.64,
    },
    "bile_glow": {
        "color": "bile_amber",
        "accent": "bile_hot",
        "roughness": 0.12,
        "coat": 0.8,
        "coat_roughness": 0.05,
        "subsurface": 0.15,
        "noise_scale": 5.0,
        "emission_color": "bile_amber",
        "emission_strength": 3.4,
    },
    "bile_hot": {
        "color": "bile_hot",
        "accent": "bile_amber",
        "roughness": 0.08,
        "coat": 0.8,
        "coat_roughness": 0.04,
        "subsurface": 0.10,
        "noise_scale": 4.0,
        "emission_color": "bile_hot",
        "emission_strength": 5.0,
    },
    "bile_dark": {
        "color": "bile_dark",
        "accent": "blood_dark",
        "roughness": 0.24,
        "coat": 0.6,
        "coat_roughness": 0.10,
        "subsurface": 0.10,
        "noise_scale": 6.0,
        "emission_color": "bile_dark",
        "emission_strength": 0.35,
    },
    "bone": {
        "color": "bone_mid",
        "accent": "bone_dark",
        "roughness": 0.32,
        "coat": 0.45,
        "coat_roughness": 0.18,
        "subsurface": 0.06,
        "noise_scale": 6.0,
        "emission_color": "bone_dark",
        "emission_strength": 0.05,
    },
    "bone_light": {
        "color": "bone_light",
        "accent": "bone_mid",
        "roughness": 0.24,
        "coat": 0.60,
        "coat_roughness": 0.12,
        "subsurface": 0.08,
        "noise_scale": 7.0,
        "emission_color": "bone_mid",
        "emission_strength": 0.12,
    },
    "tendon": {
        "color": "tendon",
        "accent": "flesh_light",
        "roughness": 0.18,
        "coat": 0.90,
        "coat_roughness": 0.06,
        "subsurface": 0.25,
        "noise_scale": 8.0,
        "emission_color": "flesh_light",
        "emission_strength": 0.20,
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
    m = bpy.data.materials.new("l3fx_" + key)
    m.use_nodes = True
    nodes = m.node_tree.nodes
    links = m.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    bsdf.inputs["Roughness"].default_value = spec["roughness"]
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
    tex.inputs["Detail"].default_value = 3.5
    tex.inputs["Roughness"].default_value = 0.65
    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.25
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


def blob(name, loc, scale, mat_key, seed=0.0, wobble=0.10, subdivisions=3, rot=(0.0, 0.0, 0.0)):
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


def tube(name, points, radius, mat_key, cyclic=False, radii=None, resolution=6):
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

    sun("KeySun", STYLE["shading"]["key_energy"], (1.0, 0.86, 0.84), (36, -24, -22))
    sun("FillSun", STYLE["shading"]["fill_energy"], (0.95, 0.52, 0.32), (-20, 35, 28))
    sun("RimSun", STYLE["shading"]["rim_energy"], (1.0, 0.92, 0.65), (-45, -18, 155))

    glint = bpy.data.lights.new("WetGlint", "POINT")
    glint.energy = STYLE["shading"]["glint_energy"]
    glint.color = (1.0, 0.94, 0.86)
    glint_obj = bpy.data.objects.new("WetGlint", glint)
    glint_obj.location = (-1.6, -4.2, 2.6)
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
    # Explicitly use HORIZONTAL sensor fit so ortho_scale is always frame width.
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

    print("[level3-setpieces] rendering " + name, flush=True)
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
    """Add a crisp dark maroon-black outline so sprites read clearly over red backgrounds."""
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
    # Porter-Duff "over": subject over dark outline.
    sa = alpha[..., None]
    da = outline_alpha[..., None]
    out_a = sa + da * (1.0 - sa)
    safe_a = np.where(out_a > 1e-5, out_a, 1.0)
    out_rgb = (arr[..., :3] * sa + col[None, None, :] * da * (1.0 - sa)) / safe_a
    out = np.concatenate([out_rgb, out_a], axis=-1)
    out = np.where(out_a > 1e-4, out, 0.0)
    write_image(path, out)


def build_blood_fall():
    """192x480 pouring column of glossy blood with frothy splash foam at the bottom."""
    reset_scene()
    seed = STYLE["seed"] + 11

    # Upper fleshy arterial spout lip (top of column)
    blob("SpoutBack", (0.0, 0.25, 3.05), (0.98, 0.50, 0.44), "flesh", seed, 0.14, 3)
    blob("SpoutLip", (0.04, -0.18, 2.96), (0.84, 0.36, 0.30), "wet_flesh", seed + 1, 0.12, 3)
    tube(
        "SpoutRim",
        [(-0.78, -0.25, 3.10), (-0.32, -0.40, 2.86), (0.34, -0.40, 2.86), (0.80, -0.25, 3.08)],
        0.16,
        "blood_dark",
        radii=[0.7, 1.1, 1.1, 0.7],
    )

    # Central glossy pouring blood column (layered undulating streams)
    n_pts = 11
    zs = [2.95 - i * (5.25 / (n_pts - 1)) for i in range(n_pts)]
    core_pts = [
        (0.08 * math.sin(i * 0.75 + 0.4), 0.05 * math.cos(i * 0.6), z)
        for i, z in enumerate(zs)
    ]
    core_r = [0.58 + 0.12 * math.sin(i * 0.9) + (0.14 if i >= n_pts - 2 else 0.0) for i in range(n_pts)]
    tube("BloodCore", core_pts, 0.62, "wet_blood", radii=core_r, resolution=8)

    # Secondary dark arterial braids wrapping the main column for depth
    for side in (-1.0, 1.0):
        pts = [
            (
                side * (0.34 + 0.10 * math.sin(i * 1.1 + side)),
                -0.18 + 0.10 * math.cos(i * 0.8),
                z,
            )
            for i, z in enumerate(zs)
        ]
        radii = [0.72 + 0.24 * math.sin(i * 1.3 + side) for i in range(n_pts)]
        tube(f"BloodRibbon_{int(side)}", pts, 0.22, "blood_dark", radii=radii)

    # Bright glossy crimson highlight veins & wet streaks running down the front
    for idx, (x_off, phase) in enumerate(((-0.22, 0.0), (0.14, 1.4), (0.32, 2.7))):
        pts = [
            (
                x_off + 0.07 * math.sin(i * 1.2 + phase),
                -0.48 - 0.04 * math.cos(i * 0.9),
                2.75 - i * 0.52,
            )
            for i in range(10)
        ]
        mat_k = "blood_glow" if idx == 1 else "wet_specular"
        r = 0.085 if idx == 1 else 0.048
        tube(f"WetStreak_{idx}", pts, r, mat_k, radii=[0.6 + 0.4 * math.sin(i * 0.7) for i in range(10)])

    # Falling glossy blood & bile-amber droplets flanking the column
    droplets = [
        (-0.76, -0.22, 1.95, 0.11, "wet_blood"),
        (0.74, -0.20, 1.35, 0.12, "blood_glow"),
        (-0.82, -0.15, 0.45, 0.10, "bile_glow"),
        (0.78, -0.22, -0.35, 0.13, "wet_blood"),
        (-0.72, -0.25, -1.10, 0.11, "blood_glow"),
        (0.84, -0.18, -1.55, 0.10, "bile_glow"),
    ]
    for i, (dx, dy, dz, dr, mk) in enumerate(droplets):
        blob(f"Drop_{i}", (dx, dy, dz), (dr * 0.78, dr * 0.75, dr * 1.45), mk, seed + i * 3, 0.08, 2)

    # Bottom churning splash basin & frothy foam crown
    blob("SplashBase", (0.0, 0.12, -2.62), (1.12, 0.48, 0.56), "wet_blood", seed + 20, 0.16, 3)
    blob("SplashCoreGlow", (0.04, -0.26, -2.54), (0.72, 0.28, 0.34), "blood_glow", seed + 21, 0.12, 2)

    # Splash arcs spraying upward left & right
    for side in (-1.0, 1.0):
        arc = [
            (side * 0.24, -0.22, -2.68),
            (side * 0.74, -0.28, -2.28),
            (side * 1.04, -0.20, -1.85),
        ]
        tube(f"SplashArc_{int(side)}", arc, 0.12, "wet_blood", radii=[1.2, 0.85, 0.35])
        foam_arc = [
            (side * 0.30, -0.36, -2.74),
            (side * 0.78, -0.40, -2.36),
            (side * 1.08, -0.34, -2.02),
        ]
        tube(f"FoamArc_{int(side)}", foam_arc, 0.085, "foam", radii=[1.1, 0.85, 0.45])

    # Frothy foam clusters & glistening bubbles across the bottom splash
    foam_nodes = [
        (-0.88, -0.36, -2.72, 0.24, "foam"),
        (-0.56, -0.42, -2.84, 0.28, "foam"),
        (-0.18, -0.46, -2.90, 0.30, "foam"),
        (0.22, -0.45, -2.86, 0.29, "foam"),
        (0.60, -0.40, -2.78, 0.26, "foam"),
        (0.92, -0.34, -2.66, 0.22, "foam"),
        (-0.38, -0.52, -2.58, 0.18, "wet_specular"),
        (0.36, -0.52, -2.55, 0.19, "wet_specular"),
        (0.0, -0.54, -2.68, 0.16, "bile_glow"),
        (-0.78, -0.42, -2.35, 0.13, "foam"),
        (0.80, -0.42, -2.28, 0.14, "foam"),
    ]
    for i, (fx, fy, fz, fr, mk) in enumerate(foam_nodes):
        blob(f"Foam_{i}", (fx, fy, fz), (fr * 1.08, fr * 0.75, fr * 0.92), mk, seed + 30 + i, 0.15, 2)

    add_lights()
    setup_camera_and_render("blood_fall", (-1.38, 1.38, -3.45, 3.45), margin=1.06)


def build_heart_valve():
    """256x192 fleshy cardiac valve opening with taut fibrous tendons."""
    reset_scene()
    seed = STYLE["seed"] + 23

    # Outer muscular ring (lobed cardiac sphincter)
    n_ring = 14
    ring_pts = []
    ring_radii = []
    for i in range(n_ring):
        ang = math.tau * i / n_ring
        rx = 1.65 + 0.14 * math.sin(ang * 3.0 + 0.5)
        rz = 1.15 + 0.10 * math.cos(ang * 2.0)
        ring_pts.append((math.cos(ang) * rx, 0.10 * math.sin(ang * 2.0), math.sin(ang) * rz))
        ring_radii.append(0.95 + 0.20 * math.sin(ang * 4.0))
    tube("ValveCollar", ring_pts, 0.34, "flesh", cyclic=True, radii=ring_radii, resolution=8)

    # Organic muscular bulges around the collar rim
    for i in range(8):
        ang = math.tau * i / 8.0 + 0.2
        bx = math.cos(ang) * 1.62
        bz = math.sin(ang) * 1.14
        blob(
            f"CollarLobe_{i}",
            (bx, -0.12, bz),
            (0.46, 0.32, 0.36),
            "wet_flesh" if i % 2 == 0 else "flesh",
            seed + i * 2.1,
            0.16,
            2,
            rot=(0.0, ang, 0.0),
        )

    # Deep recessed arterial cavity behind the valve opening
    blob("ValveCavity", (0.05, 0.65, 0.0), (1.42, 0.45, 0.98), "cavity_dark", seed + 9, 0.06, 3)
    # Warm crimson & bile-amber pulse deep inside the opening
    blob("ValveInnerGlow", (0.14, 0.32, 0.02), (0.68, 0.18, 0.46), "blood_glow", seed + 10, 0.10, 2)
    blob("ValveBileHeart", (0.20, 0.18, 0.02), (0.30, 0.12, 0.22), "bile_glow", seed + 11, 0.08, 2)

    # Three fleshy valve cusps / leaflets curving inward around the opening
    cusp_angles = (0.35, 2.45, -1.75)
    for idx, ang in enumerate(cusp_angles):
        cx = math.cos(ang) * 0.96
        cz = math.sin(ang) * 0.68
        blob(
            f"ValveCusp_{idx}",
            (cx, -0.20, cz),
            (0.64, 0.22, 0.42),
            "wet_flesh",
            seed + 20 + idx * 3,
            0.14,
            3,
            rot=(0.0, ang + 0.3, 0.0),
        )
        # Glossy rim edge on each valve leaflet
        p0 = (math.cos(ang - 0.55) * 1.25, -0.32, math.sin(ang - 0.55) * 0.88)
        p1 = (math.cos(ang) * 0.58, -0.38, math.sin(ang) * 0.42)
        p2 = (math.cos(ang + 0.55) * 1.25, -0.32, math.sin(ang + 0.55) * 0.88)
        tube(f"CuspRim_{idx}", [p0, p1, p2], 0.085, "blood_glow", radii=[0.6, 1.1, 0.6])

    # Taut chordae tendineae (glistening fibrous tendons) anchoring leaflets to papillary nodes
    tendon_pairs = [
        ((-1.42, -0.22, 0.62), (-0.42, -0.34, 0.24)),
        ((-1.48, -0.18, -0.52), (-0.46, -0.34, -0.18)),
        ((1.38, -0.22, 0.72), (0.48, -0.34, 0.28)),
        ((1.44, -0.20, -0.68), (0.50, -0.34, -0.26)),
        ((0.08, -0.22, 1.06), (0.14, -0.34, 0.40)),
        ((-0.12, -0.22, -1.04), (0.04, -0.34, -0.38)),
        ((1.12, -0.24, 0.14), (0.44, -0.36, 0.04)),
        ((-1.18, -0.24, 0.04), (-0.42, -0.36, 0.02)),
    ]
    for i, (a, b) in enumerate(tendon_pairs):
        mid = (
            (a[0] + b[0]) * 0.5 + 0.05 * math.sin(i * 2.0),
            -0.38,
            (a[2] + b[2]) * 0.5 + 0.04 * math.cos(i * 1.7),
        )
        tube(f"Tendon_{i}", [a, mid, b], 0.042, "tendon", radii=[1.15, 0.65, 1.0])
        blob(f"Papillary_{i}", a, (0.14, 0.11, 0.12), "blood_dark", seed + 40 + i, 0.10, 2)

    # Outer glowing arterial veins hugging the valve perimeter
    for side in (-1.0, 1.0):
        vein_pts = [
            (-1.65, -0.36, side * 0.45),
            (-0.70, -0.44, side * 1.18),
            (0.65, -0.44, side * 1.12),
            (1.68, -0.36, side * 0.36),
        ]
        tube(f"ValveVein_{int(side)}", vein_pts, 0.065, "blood_glow", radii=[0.6, 1.1, 1.0, 0.5])

    add_lights()
    setup_camera_and_render("heart_valve", (-2.24, 2.24, -1.68, 1.68), margin=1.08)


def build_vein_cluster():
    """240x160 knotted glowing veins with pulsing crimson & bile-amber junctions."""
    reset_scene()
    seed = STYLE["seed"] + 37

    # Dark fleshy central core mass anchoring the knotted veins
    blob("KnotMassA", (-0.12, 0.22, 0.04), (1.05, 0.42, 0.68), "blood_dark", seed, 0.18, 3)
    blob("KnotMassB", (0.28, 0.16, -0.06), (0.86, 0.36, 0.58), "flesh", seed + 1, 0.16, 3)

    # Intertwined thick arterial figure-8 and knotted loops
    vessel_defs = [
        (
            "MainArteryA",
            [
                (-1.72, -0.05, 0.42),
                (-0.92, -0.34, 0.78),
                (-0.08, -0.18, 0.10),
                (0.76, -0.38, -0.68),
                (1.68, -0.10, -0.22),
            ],
            0.16,
            "wet_blood",
            [0.45, 1.05, 1.25, 1.00, 0.40],
        ),
        (
            "MainArteryB",
            [
                (-1.66, -0.12, -0.52),
                (-0.78, -0.22, -0.74),
                (0.06, -0.42, 0.04),
                (0.88, -0.16, 0.76),
                (1.74, -0.08, 0.38),
            ],
            0.15,
            "wet_flesh",
            [0.45, 1.00, 1.20, 1.00, 0.45],
        ),
        (
            "GlowVeinA",
            [
                (-1.55, -0.22, 0.08),
                (-0.62, -0.48, 0.46),
                (0.18, -0.34, -0.44),
                (1.05, -0.46, 0.24),
                (1.66, -0.20, 0.04),
            ],
            0.10,
            "blood_glow",
            [0.50, 1.15, 1.05, 1.15, 0.45],
        ),
        (
            "GlowVeinB",
            [
                (-1.24, -0.18, 0.88),
                (-0.34, -0.46, -0.52),
                (0.46, -0.50, 0.56),
                (1.36, -0.20, -0.78),
            ],
            0.09,
            "blood_glow",
            [0.45, 1.10, 1.10, 0.45],
        ),
        (
            "BileVeinA",
            [
                (-1.18, -0.30, -0.82),
                (-0.38, -0.52, 0.26),
                (0.48, -0.48, -0.22),
                (1.26, -0.26, 0.82),
            ],
            0.068,
            "bile_glow",
            [0.45, 1.05, 1.05, 0.40],
        ),
        (
            "BileVeinB",
            [
                (-0.85, -0.34, 0.68),
                (0.02, -0.56, 0.02),
                (0.92, -0.34, -0.58),
            ],
            0.058,
            "bile_hot",
            [0.55, 1.15, 0.50],
        ),
    ]
    for vname, pts, rad, mk, radii in vessel_defs:
        tube(vname, pts, rad, mk, radii=radii, resolution=8)

    # Swollen pulsing junction nodes & bioluminescent bile-amber blisters
    nodes = [
        (-0.56, -0.44, 0.42, 0.22, "wet_flesh"),
        (0.04, -0.52, 0.02, 0.26, "blood_glow"),
        (0.68, -0.42, -0.36, 0.22, "wet_flesh"),
        (-0.34, -0.50, -0.46, 0.16, "bile_glow"),
        (0.44, -0.50, 0.48, 0.17, "bile_glow"),
        (0.08, -0.58, 0.04, 0.13, "bile_hot"),
        (-0.98, -0.36, -0.14, 0.15, "blood_glow"),
        (1.06, -0.36, 0.20, 0.16, "bile_glow"),
    ]
    for i, (nx, ny, nz, nr, mk) in enumerate(nodes):
        blob(f"Node_{i}", (nx, ny, nz), (nr * 1.15, nr * 0.72, nr * 0.95), mk, seed + 20 + i, 0.12, 2)

    add_lights()
    setup_camera_and_render("vein_cluster", (-2.04, 2.04, -1.36, 1.36), margin=1.08)


def build_pus_bubble():
    """128x128 swollen translucent bile-amber bubble with fleshy basal rim and wet highlight."""
    reset_scene()
    seed = STYLE["seed"] + 53

    # Inflamed fleshy basal crater cradling the bubble
    crater_pts = []
    for i in range(10):
        ang = math.tau * i / 10.0
        crater_pts.append((math.cos(ang) * 0.78, math.sin(ang) * 0.30, -0.68 + 0.08 * math.sin(ang * 3.0)))
    tube("CraterRim", crater_pts, 0.24, "flesh", cyclic=True, resolution=6)
    blob("CraterBase", (0.0, 0.10, -0.78), (0.94, 0.46, 0.34), "blood_dark", seed, 0.15, 3)

    # Inner glowing bile-amber core & suspended dark sediment droplets (visible through sac)
    blob("BileCore", (0.04, 0.08, 0.02), (0.64, 0.42, 0.62), "bile_glow", seed + 2, 0.10, 3)
    blob("BileHotCenter", (0.08, -0.06, 0.12), (0.34, 0.22, 0.32), "bile_hot", seed + 3, 0.08, 2)
    sediment = [
        (-0.34, -0.14, -0.22, 0.14),
        (0.32, -0.10, -0.14, 0.12),
        (-0.18, -0.16, 0.28, 0.10),
        (0.24, -0.12, 0.34, 0.09),
    ]
    for i, (sx, sy, sz, sr) in enumerate(sediment):
        blob(f"Sediment_{i}", (sx, sy, sz), (sr, sr * 0.8, sr * 1.1), "bile_dark", seed + 10 + i, 0.12, 2)

    # Swollen translucent bile-amber outer membrane sac
    blob("PusSac", (0.0, 0.0, 0.08), (1.02, 0.82, 1.00), "bile_translucent", seed + 5, 0.055, 4)

    # Stretched crimson capillary veins creeping up the lower flanks
    for side in (-1.0, 1.0):
        cap = [
            (side * 0.72, -0.42, -0.68),
            (side * 0.84, -0.58, -0.18),
            (side * 0.60, -0.66, 0.34),
        ]
        tube(f"Capillary_{int(side)}", cap, 0.040, "blood_glow", radii=[1.2, 0.85, 0.35])

    # Sharp wet specular crescent glint on upper-left surface
    glint_pts = [
        (-0.56, -0.78, 0.32),
        (-0.38, -0.86, 0.62),
        (-0.12, -0.84, 0.74),
    ]
    tube("WetCrescent", glint_pts, 0.058, "wet_specular", radii=[0.5, 1.15, 0.55], resolution=8)
    blob("WetDot", (-0.58, -0.82, 0.12), (0.07, 0.04, 0.09), "wet_specular", seed + 20, 0.02, 2)

    add_lights()
    setup_camera_and_render("pus_bubble", (-1.34, 1.34, -1.34, 1.34), margin=1.08)


def build_bone_arch():
    """320x240 ribcage-like bone arch with curved ribs, vertebral spurs, and crimson sinew."""
    reset_scene()
    seed = STYLE["seed"] + 71

    # Main horseshoe ribcage arch spine
    n_arch = 13
    arch_pts = []
    arch_r = []
    for i in range(n_arch):
        t = i / (n_arch - 1)
        ang = math.pi * (1.0 - t)  # left base (pi) -> top (pi/2) -> right base (0)
        x = math.cos(ang) * 1.98
        z = -1.18 + math.sin(ang) * 2.28
        arch_pts.append((x, 0.08, z))
        arch_r.append(1.18 if (i <= 1 or i >= n_arch - 2) else 0.92 + 0.14 * math.sin(t * math.pi))
    tube("ArchSpine", arch_pts, 0.26, "bone", radii=arch_r, resolution=8)

    # Heavy fleshy & ossified base anchors on left and right
    for side in (-1.0, 1.0):
        blob(f"BaseFlesh_{int(side)}", (side * 2.02, 0.05, -1.24), (0.58, 0.42, 0.38), "flesh", seed + int(side), 0.16, 3)
        blob(f"BaseBone_{int(side)}", (side * 1.96, -0.14, -1.16), (0.44, 0.34, 0.32), "bone_light", seed + 5 + int(side), 0.12, 2)

    # Sculpted curved ribs & dorsal vertebral spurs along the arch
    n_ribs = 9
    for i in range(n_ribs):
        t = (i + 0.5) / n_ribs
        ang = math.pi * (1.0 - t)
        nx, nz = math.cos(ang), math.sin(ang)
        bx = nx * 1.96
        bz = -1.18 + nz * 2.26

        # Inner curving rib pointing inward & slightly forward (+X bias for side-view silhouette)
        rib_len = 0.72 + 0.18 * math.sin(t * math.pi)
        rib_pts = [
            (bx - nx * 0.04, -0.18, bz - nz * 0.04),
            (bx - nx * rib_len * 0.52 + 0.10, -0.34, bz - nz * rib_len * 0.52),
            (bx - nx * rib_len + 0.16, -0.22, bz - nz * rib_len),
        ]
        tube(
            f"InnerRib_{i}",
            rib_pts,
            0.115,
            "bone_light" if i % 2 == 0 else "bone",
            radii=[1.20, 0.88, 0.28],
            resolution=6,
        )

        # Outer vertebral spine spur projecting outward along the crest
        spur_len = 0.46 + 0.18 * math.sin(t * math.pi)
        sx = bx + nx * (0.20 + spur_len * 0.45)
        sz = bz + nz * (0.20 + spur_len * 0.45)
        spike(
            f"VertebralSpur_{i}",
            (sx, -0.05, sz),
            0.13,
            0.02,
            spur_len,
            (nx + 0.18, 0.0, nz),
            "bone_light" if i % 2 == 1 else "bone",
            vertices=10,
        )

        # Glowing crimson/bile marrow joints nestled at each rib root
        mk = "bile_glow" if i in (2, 4, 6) else "blood_glow"
        blob(f"MarrowNode_{i}", (bx - nx * 0.12, -0.26, bz - nz * 0.12), (0.13, 0.09, 0.13), mk, seed + 20 + i, 0.08, 2)

    # Stretched wet crimson sinew & ligaments webbing between the ribs
    sinew_pts_outer = []
    sinew_pts_inner = []
    for i in range(n_ribs):
        t = (i + 0.5) / n_ribs
        ang = math.pi * (1.0 - t)
        nx, nz = math.cos(ang), math.sin(ang)
        sinew_pts_outer.append((nx * 1.88, -0.24, -1.18 + nz * 2.18))
        sinew_pts_inner.append((nx * 1.48, -0.30, -1.18 + nz * 1.72))
    tube("ArchSinewOuter", sinew_pts_outer, 0.085, "wet_blood", resolution=8)
    tube("ArchSinewInner", sinew_pts_inner, 0.055, "blood_glow", resolution=8)

    # Hanging fleshy tendon strands under the keystone of the arch
    for idx, x0 in enumerate((-0.42, 0.05, 0.46)):
        strand = [
            (x0, -0.28, 0.62 - abs(x0) * 0.18),
            (x0 + 0.06, -0.32, 0.28 - abs(x0) * 0.14),
            (x0 + 0.10, -0.28, -0.02 - abs(x0) * 0.10),
        ]
        tube(f"KeystoneStrand_{idx}", strand, 0.042, "tendon", radii=[1.1, 0.7, 0.3])

    add_lights()
    setup_camera_and_render("bone_arch", (-2.76, 2.76, -1.92, 2.22), margin=1.08)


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
    """Assemble 1600x900 RGBA contact sheet displaying all 5 set-pieces on a dark blood backdrop."""
    width, height = CONTACT_SHEET_SIZE
    canvas = np.zeros((height, width, 4), dtype=np.float32)
    top = np.array(pal("sheet_bg_top")[:3], dtype=np.float32)
    bot = np.array(pal("sheet_bg_bot")[:3], dtype=np.float32)
    t = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    canvas[..., :3] = bot * (1.0 - t) + top * t
    canvas[..., 3] = 1.0

    crimson = np.array(pal("blood_bright")[:3], dtype=np.float32)
    bile = np.array(pal("bile_amber")[:3], dtype=np.float32)

    # Subtle crimson/amber grid lines for scale readability
    for y in range(48, height - 32, 64):
        canvas[y:y + 1, :, :3] += crimson * 0.08
    for x in range(48, width - 32, 80):
        canvas[:, x:x + 1, :3] += bile * 0.04

    # Framed preview boxes (Blender image coordinates: y=0 is bottom)
    # Left tall panel: blood_fall; Upper-mid: heart_valve, vein_cluster;
    # Lower-mid: pus_bubble; Right: bone_arch
    panels = [
        ("blood_fall", 48, 84, 340, 816, 1.42),
        ("heart_valve", 376, 468, 920, 816, 1.65),
        ("vein_cluster", 956, 468, 1552, 816, 1.95),
        ("pus_bubble", 376, 84, 780, 432, 2.25),
        ("bone_arch", 816, 84, 1552, 432, 1.38),
    ]
    for name, x0, y0, x1, y1, scale in panels:
        draw_rect(canvas, x0, y0, x1, y1, (0.06, 0.008, 0.016, 0.58))
        # Panel top/bottom accent borders
        canvas[y1 - 2:y1, x0:x1, :3] = crimson * 0.72
        canvas[y0:y0 + 2, x0:x1, :3] = bile * 0.58
        img = image_array(asset_path(name))
        sw = max(1, int(img.shape[1] * scale))
        sh = max(1, int(img.shape[0] * scale))
        # Clamp inside panel with padding
        max_w, max_h = (x1 - x0) - 24, (y1 - y0) - 24
        if sw > max_w or sh > max_h:
            fit = min(max_w / float(sw), max_h / float(sh))
            sw = max(1, int(sw * fit))
            sh = max(1, int(sh * fit))
        img = resize_nearest(img, sw, sh)
        px = x0 + ((x1 - x0) - sw) // 2
        py = y0 + ((y1 - y0) - sh) // 2
        composite(canvas, img, px, py)

    # Outer top & bottom framing bars
    canvas[height - 40:height - 38, 48:width - 48, :3] = crimson * 0.80
    canvas[40:42, 48:width - 48, :3] = bile * 0.70

    write_image(asset_path("contact_sheet"), canvas)
    print("[level3-setpieces] wrote contact_sheet", flush=True)


BUILDERS = {
    "blood_fall": build_blood_fall,
    "heart_valve": build_heart_valve,
    "vein_cluster": build_vein_cluster,
    "pus_bubble": build_pus_bubble,
    "bone_arch": build_bone_arch,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    for name in ASSETS:
        if name not in BUILDERS:
            raise RuntimeError("missing builder: " + name)
    for name in ASSETS:
        BUILDERS[name]()
    build_contact_sheet()
    print("[level3-setpieces] complete", flush=True)


if __name__ == "__main__":
    main()
