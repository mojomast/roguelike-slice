"""Procedural Level 3 gore texture kit (ART-GORE).

Run from the repository root:
    blender -b -P assets/level3/gore/build.py

Generates 12 RGBA 8-bit gore textures plus a dark/light contact sheet:
  - splat_1..4     (128x128) irregular blood splatter decals with streaks & droplets
  - drip_1..2      (32x96)   elongated blood drips with a heavy bottom bulb
  - gib_1..4       (32x32)   fleshy chunks: dark red meat with pale bone/sinew bits
  - blood_pool     (256x96)  glossy blood pool seen from the side
  - vignette_edge  (512x512) screen-edge blood vignette mask with clear centre & top drips
  - contact_sheet  (1600x960) all 12 assets on dark and light backgrounds
"""
import math
import os
import random

import bpy
import numpy as np
from mathutils import Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
OUT_DIR = os.environ.get("LEVEL3_GORE_OUT") or SCRIPT_DIR

# Asset contract table (exact pixel dimensions and kinds).
ASSETS = {
    "splat_1": {"kind": "sprite", "size": (128, 128)},
    "splat_2": {"kind": "sprite", "size": (128, 128)},
    "splat_3": {"kind": "sprite", "size": (128, 128)},
    "splat_4": {"kind": "sprite", "size": (128, 128)},
    "drip_1": {"kind": "sprite", "size": (32, 96)},
    "drip_2": {"kind": "sprite", "size": (32, 96)},
    "gib_1": {"kind": "sprite", "size": (32, 32)},
    "gib_2": {"kind": "sprite", "size": (32, 32)},
    "gib_3": {"kind": "sprite", "size": (32, 32)},
    "gib_4": {"kind": "sprite", "size": (32, 32)},
    "blood_pool": {"kind": "sprite", "size": (256, 96)},
    "vignette_edge": {"kind": "overlay", "size": (512, 512)},
}

CONTACT_SHEET_SIZE = (1600, 960)

# Deterministic per-asset seeds.
SEEDS = {
    "splat_1": 3101,
    "splat_2": 3209,
    "splat_3": 3317,
    "splat_4": 3423,
    "drip_1": 3505,
    "drip_2": 3611,
    "gib_1": 3703,
    "gib_2": 3819,
    "gib_3": 3927,
    "gib_4": 4031,
    "blood_pool": 4147,
    "vignette_edge": 4253,
}

# Data-driven palette, material, lighting, camera, and contact-sheet configuration.
STYLE = {
    "palette": {
        "void": (0.008, 0.002, 0.004, 1.0),
        "maroon_black": (0.045, 0.003, 0.006, 1.0),
        "maroon_deep": (0.120, 0.006, 0.010, 1.0),
        "crimson_dark": (0.240, 0.010, 0.014, 1.0),
        "crimson_rich": (0.440, 0.016, 0.020, 1.0),
        "blood_bright": (0.720, 0.032, 0.030, 1.0),
        "wet_glint": (0.980, 0.680, 0.650, 1.0),
        "flesh_dark": (0.160, 0.012, 0.018, 1.0),
        "flesh_mid": (0.310, 0.028, 0.032, 1.0),
        "bone_pale": (0.840, 0.770, 0.640, 1.0),
        "sinew_pale": (0.700, 0.460, 0.440, 1.0),
    },
    "materials": {
        "blood_roughness": 0.09,
        "blood_coat": 1.0,
        "blood_coat_roughness": 0.035,
        "flesh_roughness": 0.24,
        "flesh_coat": 0.70,
        "bone_roughness": 0.34,
        "sinew_roughness": 0.20,
        "glint_strength": 1.75,
    },
    "shading": {
        "view_transform": "Standard",
        "look": "Medium High Contrast",
        "exposure": 0.15,
    },
    "render": {
        "engine": "BLENDER_EEVEE_NEXT",
        "samples": 4,
        "resolution_percentage": 100,
    },
    "camera": {
        "distance": 14.0,
        "frames": {
            "splat": 2.40,
            "drip": 3.00,
            "gib": 2.00,
            "blood_pool": 5.60,
            "vignette_edge": 4.00,
        },
    },
    "lights": {
        "key_loc": (-3.2, -5.5, 4.2),
        "key_energy": 280.0,
        "key_size": 2.2,
        "fill_loc": (3.4, -4.8, -2.2),
        "fill_energy": 65.0,
        "fill_color": (1.0, 0.18, 0.18),
        "rim_loc": (0.0, -3.0, 5.0),
        "rim_energy": 110.0,
        "rim_color": (1.0, 0.52, 0.48),
    },
    "contact_sheet": {
        "dark_bg": (0.065, 0.035, 0.048, 1.0),
        "dark_grid": (0.140, 0.070, 0.095, 1.0),
        "dark_panel": (0.035, 0.018, 0.026, 0.55),
        "light_bg": (0.870, 0.855, 0.835, 1.0),
        "light_grid": (0.770, 0.745, 0.720, 1.0),
        "light_panel": (0.940, 0.930, 0.915, 0.65),
        "divider": (0.480, 0.060, 0.075, 1.0),
    },
}


def color(name):
    return STYLE["palette"][name]


def asset_path(name):
    return os.path.join(OUT_DIR, name + ".png")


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
    if scene.world:
        scene.world.use_nodes = False
        scene.world.color = color("void")[:3]
    return scene


def _set_bsdf_input(bsdf, name, value):
    if name in bsdf.inputs:
        bsdf.inputs[name].default_value = value


def glossy_material(
    name,
    base_color,
    roughness=0.10,
    coat=1.0,
    coat_roughness=0.04,
    emission_color=None,
    emission_strength=0.0,
    metallic=0.0,
):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    _set_bsdf_input(bsdf, "Base Color", base_color)
    _set_bsdf_input(bsdf, "Metallic", metallic)
    _set_bsdf_input(bsdf, "Roughness", roughness)
    _set_bsdf_input(bsdf, "Specular IOR Level", 0.92)
    _set_bsdf_input(bsdf, "Coat Weight", coat)
    _set_bsdf_input(bsdf, "Coat Roughness", coat_roughness)
    if emission_color is not None and emission_strength > 0.0:
        _set_bsdf_input(bsdf, "Emission Color", emission_color)
        _set_bsdf_input(bsdf, "Emission Strength", emission_strength)
    return mat


def emission_material(name, rgba, strength):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    emit = nodes.new("ShaderNodeEmission")
    emit.inputs["Color"].default_value = rgba
    emit.inputs["Strength"].default_value = strength
    mat.node_tree.links.new(emit.outputs["Emission"], out.inputs["Surface"])
    return mat


def gore_materials(tag=""):
    m = STYLE["materials"]
    return {
        "maroon_black": glossy_material(
            "maroon_black" + tag,
            color("maroon_black"),
            roughness=m["blood_roughness"] * 1.1,
            coat=m["blood_coat"],
            coat_roughness=m["blood_coat_roughness"],
            emission_color=color("maroon_deep"),
            emission_strength=0.14,
        ),
        "maroon_deep": glossy_material(
            "maroon_deep" + tag,
            color("maroon_deep"),
            roughness=m["blood_roughness"],
            coat=m["blood_coat"],
            coat_roughness=m["blood_coat_roughness"],
            emission_color=color("crimson_dark"),
            emission_strength=0.22,
        ),
        "crimson_dark": glossy_material(
            "crimson_dark" + tag,
            color("crimson_dark"),
            roughness=m["blood_roughness"],
            coat=m["blood_coat"],
            coat_roughness=m["blood_coat_roughness"],
            emission_color=color("crimson_dark"),
            emission_strength=0.30,
        ),
        "crimson_rich": glossy_material(
            "crimson_rich" + tag,
            color("crimson_rich"),
            roughness=m["blood_roughness"] * 0.85,
            coat=m["blood_coat"],
            coat_roughness=m["blood_coat_roughness"] * 0.8,
            emission_color=color("crimson_rich"),
            emission_strength=0.38,
        ),
        "blood_bright": glossy_material(
            "blood_bright" + tag,
            color("blood_bright"),
            roughness=0.06,
            coat=1.0,
            coat_roughness=0.02,
            emission_color=color("blood_bright"),
            emission_strength=0.55,
        ),
        "wet_glint": emission_material(
            "wet_glint" + tag,
            color("wet_glint"),
            m["glint_strength"],
        ),
        "flesh_dark": glossy_material(
            "flesh_dark" + tag,
            color("flesh_dark"),
            roughness=m["flesh_roughness"],
            coat=m["flesh_coat"],
            coat_roughness=0.10,
            emission_color=color("maroon_deep"),
            emission_strength=0.20,
        ),
        "flesh_mid": glossy_material(
            "flesh_mid" + tag,
            color("flesh_mid"),
            roughness=m["flesh_roughness"] * 0.9,
            coat=m["flesh_coat"],
            coat_roughness=0.08,
            emission_color=color("crimson_dark"),
            emission_strength=0.28,
        ),
        "bone_pale": glossy_material(
            "bone_pale" + tag,
            color("bone_pale"),
            roughness=m["bone_roughness"],
            coat=0.25,
            coat_roughness=0.18,
            emission_color=color("bone_pale"),
            emission_strength=0.24,
        ),
        "sinew_pale": glossy_material(
            "sinew_pale" + tag,
            color("sinew_pale"),
            roughness=m["sinew_roughness"],
            coat=0.60,
            coat_roughness=0.10,
            emission_color=color("sinew_pale"),
            emission_strength=0.20,
        ),
    }


def add_area_light(name, location, target, energy, size, rgb=(1.0, 1.0, 1.0)):
    data = bpy.data.lights.new(name + "_data", type="AREA")
    data.energy = energy
    data.size = size
    data.color = rgb
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    obj.location = location
    direction = Vector(target) - obj.location
    obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    return obj


def setup_studio_lights():
    lt = STYLE["lights"]
    add_area_light("key_light", lt["key_loc"], (0.0, 0.0, 0.0), lt["key_energy"], lt["key_size"])
    add_area_light(
        "fill_light",
        lt["fill_loc"],
        (0.0, 0.0, 0.0),
        lt["fill_energy"],
        3.0,
        lt["fill_color"],
    )
    add_area_light(
        "rim_light",
        lt["rim_loc"],
        (0.0, 0.0, 0.0),
        lt["rim_energy"],
        2.5,
        lt["rim_color"],
    )


def side_camera(ortho_scale, xcenter=0.0, zcenter=0.0):
    scene = bpy.context.scene
    data = bpy.data.cameras.new("side_camera")
    data.type = "ORTHO"
    data.ortho_scale = ortho_scale
    data.clip_start = 0.05
    data.clip_end = 100.0
    cam = bpy.data.objects.new("side_camera", data)
    bpy.context.collection.objects.link(cam)
    cam.location = (xcenter, -STYLE["camera"]["distance"], zcenter)
    direction = Vector((xcenter, 0.0, zcenter)) - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam
    return cam


def configure_render(name):
    scene = bpy.context.scene
    width, height = ASSETS[name]["size"]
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
    scene.use_nodes = False
    try:
        scene.view_settings.view_transform = STYLE["shading"]["view_transform"]
        scene.view_settings.look = STYLE["shading"]["look"]
        scene.view_settings.exposure = STYLE["shading"]["exposure"]
    except (TypeError, ValueError):
        pass


def render_asset(name):
    configure_render(name)
    print("[level3-gore] rendering " + name, flush=True)
    bpy.ops.render.render(write_still=True)


def _link_smooth_mesh(name, verts, faces, material):
    mesh = bpy.data.meshes.new(name + "_mesh")
    mesh.from_pydata(verts, [], faces)
    if mesh.polygons:
        mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def organic_dome(
    name,
    cx,
    cz,
    rx,
    rz,
    depth,
    rng,
    material,
    y_offset=0.0,
    lobes=5,
    amp=0.22,
    seg_u=32,
    seg_v=10,
    rot=0.0,
):
    """Smooth 3D domed organic blob facing the -Y camera with harmonic silhouette perturbation."""
    harmonics = [
        (rng.randint(2, max(3, lobes)), rng.uniform(0.0, math.tau), rng.uniform(0.35, 1.0) * amp),
        (rng.randint(3, max(4, lobes + 2)), rng.uniform(0.0, math.tau), rng.uniform(0.20, 0.65) * amp),
        (rng.randint(5, max(6, lobes + 4)), rng.uniform(0.0, math.tau), rng.uniform(0.10, 0.35) * amp),
    ]
    cos_r, sin_r = math.cos(rot), math.sin(rot)
    verts = []
    # Apex vertex at front (-Y)
    verts.append((cx, y_offset - depth, cz))
    for iv in range(1, seg_v + 1):
        phi = (math.pi * 0.5) * (iv / float(seg_v))
        ring_r = math.sin(phi)
        yy = y_offset - depth * math.cos(phi)
        for iu in range(seg_u):
            theta = math.tau * (iu / float(seg_u))
            perturb = 1.0
            for freq, phase, weight in harmonics:
                perturb += weight * math.sin(freq * theta + phase)
            perturb = max(0.38, perturb)
            lx = math.cos(theta) * rx * ring_r * perturb
            lz = math.sin(theta) * rz * ring_r * perturb
            wx = cx + lx * cos_r - lz * sin_r
            wz = cz + lx * sin_r + lz * cos_r
            verts.append((wx, yy, wz))
    # Back center vertex to close the volume cleanly
    back_idx = len(verts)
    verts.append((cx, y_offset + depth * 0.15, cz))

    faces = []
    for iu in range(seg_u):
        iu_next = (iu + 1) % seg_u
        faces.append((0, 1 + iu, 1 + iu_next))
    for iv in range(1, seg_v):
        row0 = 1 + (iv - 1) * seg_u
        row1 = 1 + iv * seg_u
        for iu in range(seg_u):
            iu_next = (iu + 1) % seg_u
            faces.append((row0 + iu, row1 + iu, row1 + iu_next, row0 + iu_next))
    last_row = 1 + (seg_v - 1) * seg_u
    for iu in range(seg_u):
        iu_next = (iu + 1) % seg_u
        faces.append((last_row + iu, back_idx, last_row + iu_next))

    return _link_smooth_mesh(name, verts, faces, material)


def tapered_tube(name, points, radii, material, seg_c=14, y_offset=0.0, y_scale=0.65):
    """Build a smooth closed 3D tube following 2D (x, z) centerline points with varying radii."""
    n = len(points)
    verts = []
    # Start cap center
    sx, sz = points[0]
    verts.append((sx, y_offset, sz))

    for i in range(n):
        px, pz = points[i]
        if i == 0:
            tx, tz = points[1][0] - px, points[1][1] - pz
        elif i == n - 1:
            tx, tz = px - points[i - 1][0], pz - points[i - 1][1]
        else:
            tx, tz = points[i + 1][0] - points[i - 1][0], points[i + 1][1] - points[i - 1][1]
        tlen = math.hypot(tx, tz) or 1.0
        nx, nz = -tz / tlen, tx / tlen
        r = radii[i]
        for ic in range(seg_c):
            ang = math.tau * (ic / float(seg_c))
            ca, sa = math.cos(ang), math.sin(ang)
            wx = px + nx * ca * r
            wy = y_offset + sa * r * y_scale
            wz = pz + nz * ca * r
            verts.append((wx, wy, wz))

    ex, ez = points[-1]
    end_idx = len(verts)
    verts.append((ex, y_offset, ez))

    faces = []
    for ic in range(seg_c):
        ic_next = (ic + 1) % seg_c
        faces.append((0, 1 + ic_next, 1 + ic))
    for i in range(n - 1):
        row0 = 1 + i * seg_c
        row1 = 1 + (i + 1) * seg_c
        for ic in range(seg_c):
            ic_next = (ic + 1) % seg_c
            faces.append((row0 + ic, row0 + ic_next, row1 + ic_next, row1 + ic))
    last_row = 1 + (n - 1) * seg_c
    for ic in range(seg_c):
        ic_next = (ic + 1) % seg_c
        faces.append((last_row + ic, last_row + ic_next, end_idx))

    return _link_smooth_mesh(name, verts, faces, material)


def add_glint_arc(name, cx, cz, rx, rz, angle, material, y_offset=-0.26, thickness=0.022):
    """Sparse bright wet specular glint arc placed on the upper-left curve of a liquid dome."""
    pts = []
    rads = []
    steps = 7
    cos_a, sin_a = math.cos(angle), math.sin(angle)
    for i in range(steps):
        u = i / float(steps - 1)
        th = math.radians(110.0 + u * 65.0)
        lx = math.cos(th) * rx
        lz = math.sin(th) * rz
        wx = cx + lx * cos_a - lz * sin_a
        wz = cz + lx * sin_a + lz * cos_a
        pts.append((wx, wz))
        rads.append(thickness * (0.35 + 0.65 * math.sin(u * math.pi)))
    return tapered_tube(name, pts, rads, material, seg_c=8, y_offset=y_offset, y_scale=0.35)


# ---------------------------------------------------------------------------
# Builders: splat_1..4 (128x128)
# ---------------------------------------------------------------------------

SPLAT_CONFIGS = {
    "splat_1": {
        "core_rx": 0.42, "core_rz": 0.38, "core_rot": 0.20,
        "lobes": 6, "amp": 0.26, "streaks": 9, "droplets": 14,
        "bias_angle": 0.35, "bias_strength": 0.18,
    },
    "splat_2": {
        "core_rx": 0.48, "core_rz": 0.30, "core_rot": -0.45,
        "lobes": 5, "amp": 0.30, "streaks": 8, "droplets": 13,
        "bias_angle": -0.45, "bias_strength": 0.42,
    },
    "splat_3": {
        "core_rx": 0.36, "core_rz": 0.44, "core_rot": 0.65,
        "lobes": 7, "amp": 0.28, "streaks": 11, "droplets": 16,
        "bias_angle": 1.15, "bias_strength": 0.22,
    },
    "splat_4": {
        "core_rx": 0.44, "core_rz": 0.36, "core_rot": -0.15,
        "lobes": 5, "amp": 0.32, "streaks": 7, "droplets": 15,
        "bias_angle": 2.40, "bias_strength": 0.32,
    },
}


def build_splat(name):
    reset_scene()
    setup_studio_lights()
    mats = gore_materials("_" + name)
    rng = random.Random(SEEDS[name])
    cfg = SPLAT_CONFIGS[name]

    # Irregular dark maroon base core + slightly offset crimson inner mass
    organic_dome(
        name + "_core_base",
        0.0, 0.0,
        cfg["core_rx"], cfg["core_rz"],
        0.22, rng, mats["maroon_deep"],
        y_offset=0.0, lobes=cfg["lobes"], amp=cfg["amp"], rot=cfg["core_rot"],
    )
    organic_dome(
        name + "_core_mid",
        rng.uniform(-0.07, 0.07), rng.uniform(-0.07, 0.07),
        cfg["core_rx"] * 0.78, cfg["core_rz"] * 0.76,
        0.25, rng, mats["crimson_dark"],
        y_offset=-0.02, lobes=cfg["lobes"] + 1, amp=cfg["amp"] * 0.85,
        rot=cfg["core_rot"] + 0.5,
    )
    organic_dome(
        name + "_core_wet",
        rng.uniform(-0.05, 0.04), rng.uniform(0.01, 0.06),
        cfg["core_rx"] * 0.48, cfg["core_rz"] * 0.46,
        0.27, rng, mats["crimson_rich"],
        y_offset=-0.04, lobes=4, amp=0.18,
    )

    # Secondary core lobe for splat_4 / splat_2 asymmetry (still centered overall)
    if name in ("splat_2", "splat_4"):
        ang = cfg["bias_angle"]
        organic_dome(
            name + "_sublobe",
            math.cos(ang) * 0.24, math.sin(ang) * 0.22,
            0.22, 0.18, 0.20, rng, mats["maroon_black"],
            y_offset=0.01, lobes=5, amp=0.22,
        )

    # Radial streaks shooting out from the core
    n_streaks = cfg["streaks"]
    for i in range(n_streaks):
        base_ang = (math.tau * i / float(n_streaks)) + rng.uniform(-0.22, 0.22)
        bias = 1.0 + cfg["bias_strength"] * math.cos(base_ang - cfg["bias_angle"])
        length = rng.uniform(0.48, 0.86) * bias
        length = min(length, 0.92)
        r_start = rng.uniform(0.055, 0.095)
        r_mid = r_start * rng.uniform(0.28, 0.48)
        r_tip = rng.uniform(0.032, 0.068)
        bend = rng.uniform(-0.07, 0.07)

        pts = []
        rads = []
        steps = 8
        for s in range(steps):
            u = s / float(steps - 1)
            dist = 0.14 + u * (length - 0.14)
            perp = math.sin(u * math.pi) * bend
            px = math.cos(base_ang) * dist - math.sin(base_ang) * perp
            pz = math.sin(base_ang) * dist + math.cos(base_ang) * perp
            pts.append((px, pz))
            if u < 0.72:
                rr = r_start * (1.0 - u / 0.72) + r_mid * (u / 0.72)
            else:
                v = (u - 0.72) / 0.28
                rr = r_mid * (1.0 - v) + r_tip * math.sin(v * math.pi * 0.85)
            rads.append(max(0.014, rr))

        mat = mats["maroon_deep"] if i % 2 == 0 else mats["crimson_dark"]
        tapered_tube(f"{name}_streak_{i}", pts, rads, mat, seg_c=10, y_offset=0.02)
        # Rounded droplet head at streak tip
        tx, tz = pts[-1]
        organic_dome(
            f"{name}_streak_tip_{i}",
            tx, tz, r_tip * 1.25, r_tip * 1.15, 0.12, rng,
            mats["crimson_rich"] if i % 3 == 0 else mats["maroon_black"],
            y_offset=0.0, lobes=4, amp=0.14, seg_u=18, seg_v=6,
        )

    # Satellite droplets scattered around the splatter (kept strictly inside safe margin)
    for i in range(cfg["droplets"]):
        ang = rng.uniform(0.0, math.tau)
        dist = rng.uniform(0.56, 0.96)
        dx = math.cos(ang) * dist
        dz = math.sin(ang) * dist
        # Keep away from the four corners so corners stay completely transparent
        if abs(dx) > 0.78 and abs(dz) > 0.78:
            dx *= 0.80
            dz *= 0.80
        dr = rng.uniform(0.028, 0.072)
        stretch = rng.uniform(1.0, 1.55)
        mat = mats["crimson_rich"] if i % 3 == 0 else mats["maroon_black"]
        organic_dome(
            f"{name}_drop_{i}",
            dx, dz, dr * stretch, dr, 0.10, rng, mat,
            y_offset=0.01, lobes=3, amp=0.12, seg_u=16, seg_v=6, rot=ang,
        )

    # Sparse bright wet highlights on the main splatter dome
    add_glint_arc(
        name + "_glint_main",
        -0.04, 0.04,
        cfg["core_rx"] * 0.56, cfg["core_rz"] * 0.52,
        0.0, mats["wet_glint"], y_offset=-0.28, thickness=0.024,
    )
    add_glint_arc(
        name + "_glint_small",
        0.10, -0.06,
        cfg["core_rx"] * 0.28, cfg["core_rz"] * 0.25,
        -0.4, mats["wet_glint"], y_offset=-0.27, thickness=0.016,
    )

    side_camera(STYLE["camera"]["frames"]["splat"])
    render_asset(name)


# ---------------------------------------------------------------------------
# Builders: drip_1..2 (32x96)
# ---------------------------------------------------------------------------

def build_drip(name):
    reset_scene()
    setup_studio_lights()
    mats = gore_materials("_" + name)
    rng = random.Random(SEEDS[name])

    # Frame is 32x96 -> ortho_scale 3.0 covers Z in [-1.5, +1.5], X in [-0.5, +0.5].
    # Keep geometry well within X in [-0.36, +0.36], Z in [-1.26, +1.26] for centered framing.
    steps = 26
    pts = []
    rads = []

    if name == "drip_1":
        # Sleek elongated drip: small top anchor meniscus -> thin neck -> plump heavy bulb at bottom
        for i in range(steps):
            u = i / float(steps - 1)  # 0 at top, 1 at bottom
            z = 1.18 - u * 2.30
            x = math.sin(u * math.pi * 1.4) * 0.022
            if u < 0.14:
                r = 0.135 * (1.0 - u / 0.14) + 0.062 * (u / 0.14)
            elif u < 0.68:
                v = (u - 0.14) / 0.54
                r = 0.062 - 0.018 * math.sin(v * math.pi)
            else:
                v = (u - 0.68) / 0.32
                r = 0.052 + 0.225 * math.sin(v * math.pi * 0.88) ** 0.78
            pts.append((x, z))
            rads.append(max(0.025, r))

        tapered_tube(name + "_stem", pts, rads, mats["maroon_deep"], seg_c=16, y_offset=0.0)
        # Heavy glossy bottom bulb
        organic_dome(
            name + "_bulb_outer",
            0.0, -0.88, 0.285, 0.34, 0.24, rng, mats["crimson_dark"],
            y_offset=-0.02, lobes=3, amp=0.06, seg_u=28, seg_v=10,
        )
        organic_dome(
            name + "_bulb_inner",
            -0.02, -0.84, 0.19, 0.23, 0.27, rng, mats["crimson_rich"],
            y_offset=-0.04, lobes=3, amp=0.05, seg_u=24, seg_v=8,
        )
        # Top meniscus bead
        organic_dome(
            name + "_top_cap",
            0.0, 1.14, 0.15, 0.10, 0.14, rng, mats["maroon_black"],
            y_offset=-0.01, lobes=3, amp=0.08, seg_u=20, seg_v=6,
        )
        add_glint_arc(
            name + "_glint_bulb",
            -0.02, -0.84, 0.18, 0.22, 0.12,
            mats["wet_glint"], y_offset=-0.29, thickness=0.022,
        )
        add_glint_arc(
            name + "_glint_neck",
            -0.01, 0.35, 0.045, 0.18, 0.05,
            mats["wet_glint"], y_offset=-0.16, thickness=0.012,
        )
    else:
        # drip_2: sinuous double-beaded drip with mid-swelling and heavy teardrop bulb
        for i in range(steps):
            u = i / float(steps - 1)
            z = 1.20 - u * 2.32
            x = math.sin(u * math.tau * 0.85 + 0.4) * 0.048
            if u < 0.16:
                r = 0.155 * (1.0 - u / 0.16) + 0.068 * (u / 0.16)
            elif u < 0.46:
                v = (u - 0.16) / 0.30
                r = 0.062 + 0.072 * math.sin(v * math.pi)
            elif u < 0.70:
                v = (u - 0.46) / 0.24
                r = 0.056 - 0.016 * math.sin(v * math.pi)
            else:
                v = (u - 0.70) / 0.30
                r = 0.048 + 0.235 * math.sin(v * math.pi * 0.86) ** 0.75
            pts.append((x, z))
            rads.append(max(0.026, r))

        tapered_tube(name + "_stem", pts, rads, mats["maroon_black"], seg_c=16, y_offset=0.0)
        # Mid-neck bead
        organic_dome(
            name + "_mid_bead",
            0.035, 0.28, 0.135, 0.175, 0.18, rng, mats["crimson_dark"],
            y_offset=-0.02, lobes=3, amp=0.06, seg_u=22, seg_v=8,
        )
        # Bottom heavy bulb
        organic_dome(
            name + "_bulb_outer",
            -0.015, -0.90, 0.295, 0.33, 0.25, rng, mats["maroon_deep"],
            y_offset=-0.02, lobes=3, amp=0.07, seg_u=28, seg_v=10,
        )
        organic_dome(
            name + "_bulb_inner",
            -0.03, -0.86, 0.20, 0.22, 0.28, rng, mats["crimson_rich"],
            y_offset=-0.04, lobes=3, amp=0.05, seg_u=24, seg_v=8,
        )
        add_glint_arc(
            name + "_glint_bulb",
            -0.03, -0.86, 0.19, 0.21, 0.18,
            mats["wet_glint"], y_offset=-0.30, thickness=0.022,
        )
        add_glint_arc(
            name + "_glint_mid",
            0.025, 0.30, 0.085, 0.11, 0.10,
            mats["wet_glint"], y_offset=-0.21, thickness=0.014,
        )

    side_camera(STYLE["camera"]["frames"]["drip"])
    render_asset(name)


# ---------------------------------------------------------------------------
# Builders: gib_1..4 (32x32)
# ---------------------------------------------------------------------------

def build_gib(name):
    reset_scene()
    setup_studio_lights()
    mats = gore_materials("_" + name)
    rng = random.Random(SEEDS[name])

    # Frame is 32x32 -> ortho_scale 2.0 covers [-1.0, +1.0] on both axes.
    # Subject spans roughly [-0.72, +0.72] so it reads crisply at 32x32 with clear corners.
    if name == "gib_1":
        # Jagged dark red meat slab with pale protruding bone shard
        organic_dome(
            "gib1_meat_base", -0.06, -0.02, 0.62, 0.50, 0.32, rng,
            mats["maroon_black"], y_offset=0.0, lobes=6, amp=0.22, rot=0.25,
        )
        organic_dome(
            "gib1_meat_top", -0.08, 0.04, 0.48, 0.38, 0.36, rng,
            mats["flesh_mid"], y_offset=-0.03, lobes=5, amp=0.18, rot=-0.20,
        )
        # Pale bone shard sticking out upper-right
        bone_pts = [(0.06, 0.04), (0.34, 0.18), (0.60, 0.28)]
        tapered_tube("gib1_bone", bone_pts, [0.14, 0.11, 0.075], mats["bone_pale"], seg_c=12, y_offset=-0.16)
        organic_dome(
            "gib1_bone_knuckle", 0.56, 0.28, 0.13, 0.11, 0.14, rng,
            mats["bone_pale"], y_offset=-0.16, lobes=3, amp=0.10, seg_u=16, seg_v=6,
        )
        add_glint_arc("gib1_glint", -0.10, 0.08, 0.30, 0.24, 0.1, mats["wet_glint"], y_offset=-0.38, thickness=0.032)

    elif name == "gib_2":
        # Torn fibrous muscle chunk with pale sinew strands wrapping across
        organic_dome(
            "gib2_meat_base", 0.0, 0.0, 0.56, 0.58, 0.34, rng,
            mats["flesh_dark"], y_offset=0.0, lobes=7, amp=0.24, rot=-0.35,
        )
        organic_dome(
            "gib2_meat_core", 0.04, -0.04, 0.42, 0.44, 0.38, rng,
            mats["crimson_dark"], y_offset=-0.04, lobes=5, amp=0.16, rot=0.40,
        )
        # Two pale sinew ribbons
        tapered_tube(
            "gib2_sinew_a",
            [(-0.46, 0.22), (-0.10, 0.06), (0.36, -0.26)],
            [0.055, 0.095, 0.050],
            mats["sinew_pale"], seg_c=10, y_offset=-0.28,
        )
        tapered_tube(
            "gib2_sinew_b",
            [(-0.34, -0.30), (0.04, -0.04), (0.42, 0.20)],
            [0.048, 0.078, 0.045],
            mats["bone_pale"], seg_c=10, y_offset=-0.30,
        )
        add_glint_arc("gib2_glint", -0.04, 0.10, 0.28, 0.28, 0.2, mats["wet_glint"], y_offset=-0.42, thickness=0.030)

    elif name == "gib_3":
        # Chunky rib-like meat fragment with pale curved bone core
        organic_dome(
            "gib3_meat_a", -0.14, 0.02, 0.50, 0.56, 0.30, rng,
            mats["maroon_deep"], y_offset=0.0, lobes=6, amp=0.22, rot=0.15,
        )
        organic_dome(
            "gib3_meat_b", 0.20, -0.04, 0.44, 0.46, 0.30, rng,
            mats["flesh_mid"], y_offset=-0.02, lobes=5, amp=0.20, rot=-0.30,
        )
        # Curved pale bone rib across the center
        rib_pts = [(-0.48, -0.28), (-0.12, -0.04), (0.18, 0.14), (0.48, 0.24)]
        tapered_tube("gib3_rib", rib_pts, [0.11, 0.135, 0.13, 0.095], mats["bone_pale"], seg_c=12, y_offset=-0.24)
        # Glossy blood stain over one side
        organic_dome(
            "gib3_clot", -0.18, 0.14, 0.26, 0.22, 0.24, rng,
            mats["crimson_rich"], y_offset=-0.16, lobes=4, amp=0.14, seg_u=18, seg_v=6,
        )
        add_glint_arc("gib3_glint", -0.16, 0.16, 0.18, 0.16, 0.0, mats["wet_glint"], y_offset=-0.40, thickness=0.028)

    else:
        # gib_4: ragged fleshy organ lump with pale tendon nubs and bright wet highlights
        organic_dome(
            "gib4_meat_base", 0.02, 0.0, 0.60, 0.48, 0.34, rng,
            mats["maroon_black"], y_offset=0.0, lobes=6, amp=0.26, rot=-0.12,
        )
        organic_dome(
            "gib4_meat_swell", -0.06, 0.04, 0.46, 0.36, 0.38, rng,
            mats["crimson_rich"], y_offset=-0.04, lobes=4, amp=0.15, rot=0.20,
        )
        # Pale tendon nubs on left and bottom-right
        organic_dome(
            "gib4_tendon_l", -0.50, -0.10, 0.16, 0.13, 0.18, rng,
            mats["sinew_pale"], y_offset=-0.14, lobes=3, amp=0.12, seg_u=16, seg_v=6,
        )
        organic_dome(
            "gib4_bone_r", 0.46, -0.18, 0.15, 0.12, 0.18, rng,
            mats["bone_pale"], y_offset=-0.14, lobes=3, amp=0.12, seg_u=16, seg_v=6,
        )
        add_glint_arc("gib4_glint", -0.08, 0.08, 0.30, 0.22, -0.1, mats["wet_glint"], y_offset=-0.42, thickness=0.032)

    side_camera(STYLE["camera"]["frames"]["gib"])
    render_asset(name)


# ---------------------------------------------------------------------------
# Builder: blood_pool (256x96)
# ---------------------------------------------------------------------------

def build_blood_pool():
    name = "blood_pool"
    reset_scene()
    setup_studio_lights()
    mats = gore_materials("_" + name)
    rng = random.Random(SEEDS[name])

    # Frame is 256x96 (aspect 8:3). ortho_scale 5.6 -> X in [-2.8, +2.8], Z in [-1.05, +1.05].
    # Side/3-4 view of a wide glossy viscous blood puddle with organic rim & wet highlights.

    # Wide dark maroon outer pool base
    organic_dome(
        "pool_outer",
        0.0, -0.06, 2.22, 0.46, 0.22, rng,
        mats["maroon_black"], y_offset=0.0, lobes=7, amp=0.12, seg_u=48, seg_v=12,
    )
    # Secondary side lobes so the puddle silhouette undulates organically along the floor
    lobe_specs = [
        (-1.45, -0.12, 0.72, 0.28, "maroon_deep"),
        (-0.55, -0.04, 0.96, 0.38, "maroon_deep"),
        (0.62, -0.06, 0.92, 0.36, "maroon_deep"),
        (1.52, -0.14, 0.68, 0.26, "maroon_black"),
    ]
    for idx, (lx, lz, lrx, lrz, mat_key) in enumerate(lobe_specs):
        organic_dome(
            f"pool_lobe_{idx}",
            lx, lz, lrx, lrz, 0.24, rng,
            mats[mat_key], y_offset=-0.02, lobes=5, amp=0.14, seg_u=32, seg_v=10,
        )

    # Raised glossy crimson liquid body / meniscus dome
    organic_dome(
        "pool_crimson_body",
        -0.06, 0.02, 1.78, 0.33, 0.28, rng,
        mats["crimson_dark"], y_offset=-0.05, lobes=6, amp=0.10, seg_u=44, seg_v=12,
    )
    organic_dome(
        "pool_fresh_center",
        -0.18, 0.06, 1.18, 0.22, 0.31, rng,
        mats["crimson_rich"], y_offset=-0.08, lobes=5, amp=0.08, seg_u=36, seg_v=10,
    )

    # Crisp horizontal glossy surface highlights along the wet meniscus
    tapered_tube(
        "pool_glint_main",
        [(-1.15, 0.14), (-0.55, 0.20), (0.05, 0.21), (0.58, 0.17)],
        [0.016, 0.034, 0.032, 0.015],
        mats["wet_glint"], seg_c=10, y_offset=-0.38, y_scale=0.30,
    )
    tapered_tube(
        "pool_glint_right",
        [(0.95, 0.10), (1.28, 0.12), (1.56, 0.08)],
        [0.012, 0.024, 0.010],
        mats["wet_glint"], seg_c=8, y_offset=-0.34, y_scale=0.30,
    )
    tapered_tube(
        "pool_glint_left",
        [(-1.82, 0.02), (-1.56, 0.06), (-1.34, 0.04)],
        [0.010, 0.020, 0.010],
        mats["wet_glint"], seg_c=8, y_offset=-0.32, y_scale=0.30,
    )

    # Small satellite droplets flanking the pool (kept strictly inside safe margins)
    sat_drops = [
        (-2.34, -0.18, 0.12, 0.055),
        (-2.08, 0.22, 0.09, 0.045),
        (2.32, -0.16, 0.11, 0.050),
        (2.04, 0.20, 0.085, 0.042),
        (0.35, -0.52, 0.11, 0.048),
        (-0.82, -0.50, 0.095, 0.044),
    ]
    for idx, (dx, dz, drx, drz) in enumerate(sat_drops):
        organic_dome(
            f"pool_drop_{idx}",
            dx, dz, drx, drz, 0.10, rng,
            mats["crimson_dark"] if idx % 2 == 0 else mats["maroon_black"],
            y_offset=-0.02, lobes=3, amp=0.10, seg_u=16, seg_v=6,
        )

    side_camera(STYLE["camera"]["frames"]["blood_pool"])
    render_asset(name)


# ---------------------------------------------------------------------------
# Builder: vignette_edge (512x512)
# ---------------------------------------------------------------------------

def build_vignette_edge():
    """512x512 screen-edge blood vignette: clear centre, thick edge blood + top drips."""
    name = "vignette_edge"
    reset_scene()
    setup_studio_lights()
    mats = gore_materials("_" + name)
    rng = random.Random(SEEDS[name])

    # Ortho 4.0 x 4.0 -> X, Z in [-2.0, +2.0].
    # Keep the inner centre (r < 1.05) completely clear so gameplay stays unobstructed.

    # 1. Thick organic blood masses lining all 4 borders and corners
    border_blobs = []
    # Top, bottom, left, right strips of overlapping blobs
    for i in range(11):
        u = -2.0 + 4.0 * (i / 10.0)
        # Top border (thickest, feeds drips)
        border_blobs.append((u + rng.uniform(-0.08, 0.08), 1.98, rng.uniform(0.36, 0.56), rng.uniform(0.34, 0.54)))
        # Bottom border
        border_blobs.append((u + rng.uniform(-0.08, 0.08), -1.98, rng.uniform(0.36, 0.54), rng.uniform(0.30, 0.48)))
        # Left border
        border_blobs.append((-1.98, u + rng.uniform(-0.08, 0.08), rng.uniform(0.30, 0.48), rng.uniform(0.36, 0.54)))
        # Right border
        border_blobs.append((1.98, u + rng.uniform(-0.08, 0.08), rng.uniform(0.30, 0.48), rng.uniform(0.36, 0.54)))

    # Heavy corner clusters
    for sx in (-1.0, 1.0):
        for sz in (-1.0, 1.0):
            border_blobs.append((sx * 1.82, sz * 1.82, 0.72, 0.72))
            border_blobs.append((sx * 1.56, sz * 1.72, 0.46, 0.42))
            border_blobs.append((sx * 1.72, sz * 1.56, 0.42, 0.46))

    for idx, (bx, bz, brx, brz) in enumerate(border_blobs):
        mat = mats["maroon_black"] if idx % 3 == 0 else (mats["maroon_deep"] if idx % 3 == 1 else mats["crimson_dark"])
        organic_dome(
            f"vig_border_{idx}",
            bx, bz, brx, brz, 0.24, rng, mat,
            y_offset=0.04 if idx % 2 == 0 else -0.02,
            lobes=5, amp=0.20, seg_u=24, seg_v=8,
        )

    # 2. Creeping crimson veins/tendrils reaching slightly inward from all 4 edges
    tendril_specs = [
        # (start_x, start_z, end_x, end_z, r_start, r_end)
        (-2.0, 0.85, -1.32, 0.62, 0.14, 0.03),
        (-2.0, -0.35, -1.36, -0.22, 0.13, 0.03),
        (-2.0, -1.15, -1.28, -0.94, 0.15, 0.035),
        (2.0, 0.92, 1.34, 0.70, 0.14, 0.03),
        (2.0, -0.18, 1.38, -0.10, 0.12, 0.028),
        (2.0, -1.08, 1.28, -0.88, 0.15, 0.035),
        (-1.10, -2.0, -0.86, -1.36, 0.14, 0.03),
        (0.15, -2.0, 0.06, -1.42, 0.13, 0.028),
        (1.08, -2.0, 0.88, -1.34, 0.14, 0.03),
    ]
    for idx, (x0, z0, x1, z1, r0, r1) in enumerate(tendril_specs):
        pts = []
        rads = []
        for s in range(7):
            u = s / 6.0
            wobble = math.sin(u * math.pi) * rng.uniform(-0.08, 0.08)
            pts.append((x0 + (x1 - x0) * u + wobble, z0 + (z1 - z0) * u + wobble * 0.5))
            rads.append(r0 * (1.0 - u) + r1 * u)
        tapered_tube(f"vig_tendril_{idx}", pts, rads, mats["crimson_dark"], seg_c=10, y_offset=-0.04)

    # 3. Hanging blood drips descending from the top edge
    drip_xs = [-1.62, -1.24, -0.86, -0.44, -0.05, 0.34, 0.74, 1.16, 1.56]
    drip_lens = [0.82, 1.04, 0.68, 0.92, 0.62, 0.98, 0.72, 1.08, 0.78]
    for idx, (dx, dlen) in enumerate(zip(drip_xs, drip_lens)):
        pts = []
        rads = []
        steps = 12
        for s in range(steps):
            u = s / float(steps - 1)
            z = 1.96 - u * dlen
            x = dx + math.sin(u * math.pi * 1.5 + idx) * 0.022
            if u < 0.72:
                r = 0.095 * (1.0 - u) + 0.032 * u
            else:
                v = (u - 0.72) / 0.28
                r = 0.034 + 0.072 * math.sin(v * math.pi * 0.88)
            pts.append((x, z))
            rads.append(max(0.022, r))
        mat = mats["crimson_rich"] if idx % 2 == 0 else mats["maroon_deep"]
        tapered_tube(f"vig_drip_{idx}", pts, rads, mat, seg_c=12, y_offset=-0.08)
        tip_x, tip_z = pts[-1]
        organic_dome(
            f"vig_drip_bulb_{idx}",
            tip_x, tip_z + 0.02, 0.088, 0.115, 0.14, rng,
            mats["crimson_rich"], y_offset=-0.10, lobes=3, amp=0.06, seg_u=18, seg_v=6,
        )
        add_glint_arc(
            f"vig_drip_glint_{idx}",
            tip_x - 0.01, tip_z + 0.03, 0.055, 0.070, 0.10,
            mats["wet_glint"], y_offset=-0.26, thickness=0.012,
        )

    # Sparse glossy glints near the four corners
    for idx, (gx, gz) in enumerate([(-1.62, 1.58), (1.58, 1.60), (-1.60, -1.62), (1.62, -1.58)]):
        add_glint_arc(
            f"vig_corner_glint_{idx}",
            gx, gz, 0.16, 0.14, 0.25 * idx,
            mats["wet_glint"], y_offset=-0.28, thickness=0.018,
        )

    side_camera(STYLE["camera"]["frames"]["vignette_edge"])
    render_asset(name)

    # Post-pass: guarantee a clean, soft radial-feathered transparent centre while preserving
    # the crisp 3D-rendered border blood and top drips.
    arr = image_array(asset_path(name))
    h, w, _ = arr.shape
    ys = np.linspace(-1.0, 1.0, h, dtype=np.float32)[:, None]
    xs = np.linspace(-1.0, 1.0, w, dtype=np.float32)[None, :]
    # Clear elliptical center safe zone (inner ~44% radius guaranteed 0 alpha)
    r_center = np.sqrt((xs / 0.46) ** 2 + (ys / 0.44) ** 2)
    center_mask = np.clip((r_center - 0.85) / 0.25, 0.0, 1.0)
    # Soft atmospheric blood vignette halo creeping inward from the edges
    edge_dist = np.maximum(np.abs(xs), np.abs(ys))
    radial_dist = np.sqrt(xs * xs + ys * ys) / 1.4142135
    halo = np.clip((np.maximum(edge_dist, radial_dist * 1.08) - 0.62) / 0.38, 0.0, 1.0) ** 1.85
    halo_alpha = halo * 0.58 * center_mask
    halo_rgb = np.array([0.14, 0.005, 0.009], dtype=np.float32)

    fg_a = arr[..., 3:4] * center_mask[..., None]
    fg_rgb = arr[..., :3]
    bg_a = halo_alpha[..., None]
    out_a = fg_a + bg_a * (1.0 - fg_a)
    safe_a = np.maximum(out_a, 1e-6)
    out_rgb = (fg_rgb * fg_a + halo_rgb * bg_a * (1.0 - fg_a)) / safe_a
    out_rgb = np.where(out_a > 1e-5, out_rgb, 0.0)

    out = np.concatenate([out_rgb, out_a], axis=-1)
    write_image(asset_path(name), out)


# ---------------------------------------------------------------------------
# Image & contact sheet helpers (numpy + bpy.data.images, no external deps)
# ---------------------------------------------------------------------------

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
    patch = src[sy0:sy0 + (dy1 - dy0), sx0:sx0 + (dx1 - dx0)]
    region = dst[dy0:dy1, dx0:dx1]
    alpha = patch[..., 3:4]
    region[..., :3] = patch[..., :3] * alpha + region[..., :3] * (1.0 - alpha)
    region[..., 3:4] = alpha + region[..., 3:4] * (1.0 - alpha)


def draw_rect(dst, x0, y0, x1, y1, rgba):
    x0, x1 = sorted((int(x0), int(x1)))
    y0, y1 = sorted((int(y0), int(y1)))
    src = np.zeros((max(1, y1 - y0), max(1, x1 - x0), 4), dtype=np.float32)
    src[:, :] = rgba
    composite(dst, src, x0, y0)


def _populate_contact_half(canvas, x_offset, half_w, height, bg_rgba, grid_rgba, panel_rgba, loaded):
    """Lay out all 12 gore textures cleanly on one half (dark or light) of the contact sheet."""
    canvas[:, x_offset:x_offset + half_w] = bg_rgba
    # Subtle grid
    for y in range(32, height, 48):
        canvas[y:y + 1, x_offset:x_offset + half_w, :3] = grid_rgba[:3]
    for x in range(x_offset + 32, x_offset + half_w, 48):
        canvas[:, x:x + 1, :3] = grid_rgba[:3]

    # Note: numpy row 0 is bottom in Blender's image layout, row height-1 is top.
    # Top band (y: 720..920): splat_1..4 (128x128 each at 1.25x -> 160x160)
    draw_rect(canvas, x_offset + 24, 710, x_offset + half_w - 24, 926, panel_rgba)
    for idx, key in enumerate(("splat_1", "splat_2", "splat_3", "splat_4")):
        img = resize_nearest(loaded[key], 160, 160)
        composite(canvas, img, x_offset + 44 + idx * 184, 738)

    # Middle band (y: 440..690): drip_1..2 (32x96 -> 64x192) and gib_1..4 (32x32 -> 96x96)
    draw_rect(canvas, x_offset + 24, 444, x_offset + 250, 686, panel_rgba)
    for idx, key in enumerate(("drip_1", "drip_2")):
        img = resize_nearest(loaded[key], 64, 192)
        composite(canvas, img, x_offset + 58 + idx * 96, 468)

    draw_rect(canvas, x_offset + 270, 444, x_offset + half_w - 24, 686, panel_rgba)
    for idx, key in enumerate(("gib_1", "gib_2", "gib_3", "gib_4")):
        img = resize_nearest(loaded[key], 96, 96)
        composite(canvas, img, x_offset + 298 + idx * 118, 518)

    # Bottom band (y: 44..420): blood_pool (256x96 -> 384x144) and vignette_edge (512x512 -> 320x320)
    draw_rect(canvas, x_offset + 24, 44, x_offset + 436, 420, panel_rgba)
    pool_img = resize_nearest(loaded["blood_pool"], 384, 144)
    composite(canvas, pool_img, x_offset + 38, 160)

    draw_rect(canvas, x_offset + 454, 44, x_offset + half_w - 24, 420, panel_rgba)
    vig_img = resize_nearest(loaded["vignette_edge"], 300, 300)
    composite(canvas, vig_img, x_offset + 465, 82)


def build_contact_sheet():
    width, height = CONTACT_SHEET_SIZE
    half_w = width // 2
    canvas = np.zeros((height, width, 4), dtype=np.float32)
    cs = STYLE["contact_sheet"]

    loaded = {name: image_array(asset_path(name)) for name in ASSETS}

    # Left half: dark background; Right half: light background
    _populate_contact_half(
        canvas, 0, half_w, height,
        cs["dark_bg"], cs["dark_grid"], cs["dark_panel"], loaded,
    )
    _populate_contact_half(
        canvas, half_w, half_w, height,
        cs["light_bg"], cs["light_grid"], cs["light_panel"], loaded,
    )

    # Crisp crimson divider down the center
    canvas[:, half_w - 2:half_w + 2] = cs["divider"]

    write_image(asset_path("contact_sheet"), canvas)
    print("[level3-gore] wrote contact_sheet", flush=True)


BUILDERS = {
    "splat_1": lambda: build_splat("splat_1"),
    "splat_2": lambda: build_splat("splat_2"),
    "splat_3": lambda: build_splat("splat_3"),
    "splat_4": lambda: build_splat("splat_4"),
    "drip_1": lambda: build_drip("drip_1"),
    "drip_2": lambda: build_drip("drip_2"),
    "gib_1": lambda: build_gib("gib_1"),
    "gib_2": lambda: build_gib("gib_2"),
    "gib_3": lambda: build_gib("gib_3"),
    "gib_4": lambda: build_gib("gib_4"),
    "blood_pool": build_blood_pool,
    "vignette_edge": build_vignette_edge,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    for name in ASSETS:
        if name not in BUILDERS:
            raise RuntimeError("missing builder: " + name)
    for name in ASSETS:
        BUILDERS[name]()
    build_contact_sheet()
    print("[level3-gore] complete", flush=True)


if __name__ == "__main__":
    main()
