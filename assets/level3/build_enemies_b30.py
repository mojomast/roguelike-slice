"""Procedural Level 3 blood-level enemy sprites (ART-L3E2).

Builds two blood-level enemy sprites in Blender (Eevee, ortho side view facing +X,
transparent background) with the wet crimson / bile-amber / calcified bone look
and dark silhouette outlines:
  - enemy_marrow_turret (64x56): bony mound turret with a marrow-filled barrel and sinew base
  - enemy_plasma_cell (32x32): glossy biconcave red blood cell with a bright rim

Writes each PNG to assets/level3/ and the identical image to assets/level1/extras/
so the keys resolve under both blood_flesh and neon_synthwave, plus a 1x/3x contact
sheet at assets/level3/enemies_b30_contact.png.

Imports organic mesh, scene, and PNG helpers from assets/auditions/biomech/build.py
without modifying any existing build scripts or shared asset lists.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level3/build_enemies_b30.py
"""
import importlib.util
import math
import os
import shutil
import tempfile
import time

import bpy
import numpy as np
from mathutils import Euler, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
BIOMECH_BUILD_PATH = os.path.join(REPO_ROOT, "assets", "auditions", "biomech", "build.py")
L3_OUT_DIR = os.environ.get("LEVEL3_OUT", HERE)
L1_EXTRAS_DIR = os.environ.get(
    "LEVEL1_EXTRAS_OUT", os.path.join(REPO_ROOT, "assets", "level1", "extras")
)


def _load_biomech_build():
    """Load assets/auditions/biomech/build.py under a unique module name."""
    spec = importlib.util.spec_from_file_location("biomech_build", BIOMECH_BUILD_PATH)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


biomech = _load_biomech_build()

SEED = 3002

ASSETS = {
    "enemy_marrow_turret": (64, 56),
    "enemy_plasma_cell": (32, 32),
}

CONTACT_NAME = "enemies_b30_contact"
CONTACT_SIZE = (720, 360)
CONTACT_ZOOM = 3

STYLE = {
    "palette": {
        "crimson": (0.76, 0.035, 0.065, 1.0),
        "crimson_bright": (0.98, 0.24, 0.28, 1.0),
        "crimson_deep": (0.24, 0.010, 0.026, 1.0),
        "sinew": (0.48, 0.055, 0.085, 1.0),
        "sinew_dark": (0.16, 0.012, 0.024, 1.0),
        "bone": (0.86, 0.77, 0.58, 1.0),
        "bone_dark": (0.36, 0.25, 0.17, 1.0),
        "bile": (0.96, 0.74, 0.16, 1.0),
        "bile_hot": (1.00, 0.90, 0.44, 1.0),
        "outline": (0.045, 0.006, 0.014, 1.0),
        "sheet_bg": (0.055, 0.014, 0.022, 1.0),
        "sheet_panel": (0.115, 0.024, 0.036, 1.0),
        "sheet_border": (0.42, 0.075, 0.105, 1.0),
    },
    "materials": {
        "crimson_wet": {
            "color": "crimson",
            "accent": "crimson_deep",
            "roughness": 0.14,
            "metallic": 0.0,
            "noise_scale": 6.0,
            "subsurface": 0.22,
            "emission": 0.12,
            "coat": 0.85,
        },
        "sinew": {
            "color": "sinew",
            "accent": "sinew_dark",
            "roughness": 0.22,
            "metallic": 0.0,
            "noise_scale": 8.0,
            "subsurface": 0.14,
            "emission": 0.04,
            "coat": 0.55,
        },
        "bone": {
            "color": "bone",
            "accent": "bone_dark",
            "roughness": 0.34,
            "metallic": 0.04,
            "noise_scale": 6.5,
            "subsurface": 0.05,
            "emission": 0.0,
            "coat": 0.20,
        },
        "bone_dark": {
            "color": "bone_dark",
            "accent": "sinew_dark",
            "roughness": 0.42,
            "metallic": 0.02,
            "noise_scale": 5.5,
            "subsurface": 0.02,
            "emission": 0.0,
            "coat": 0.12,
        },
        "bile_marrow": {
            "color": "bile",
            "accent": "bile_hot",
            "roughness": 0.12,
            "metallic": 0.0,
            "noise_scale": 5.0,
            "subsurface": 0.15,
            "emission": 1.65,
            "coat": 0.65,
        },
        "bile_hot": {
            "color": "bile_hot",
            "accent": "bile",
            "roughness": 0.10,
            "metallic": 0.0,
            "noise_scale": 4.0,
            "subsurface": 0.10,
            "emission": 2.60,
            "coat": 0.70,
        },
        "outline_3d": {
            "color": "outline",
            "accent": "sinew_dark",
            "roughness": 0.50,
            "metallic": 0.0,
            "noise_scale": 4.0,
            "subsurface": 0.0,
            "emission": 0.0,
            "coat": 0.0,
        },
    },
    "shading": {
        "world_color": (0.018, 0.004, 0.007, 1.0),
        "world_strength": 0.35,
        "key_energy": 3.4,
        "key_color": (1.0, 0.84, 0.76),
        "fill_energy": 1.35,
        "fill_color": (0.95, 0.32, 0.36),
        "rim_energy": 2.2,
        "rim_color": (1.0, 0.78, 0.34),
        "glint_energy": 110.0,
        "glint_color": (1.0, 0.88, 0.82),
    },
    "render": {
        "engine": "BLENDER_EEVEE_NEXT",
        "samples": 8,
        "supersample": 2,
    },
    "camera": {
        "distance": 18.0,
        "margin": 1.22,
    },
    "outline_2d": {
        "alpha_threshold": 48,
        "rgba": (20, 4, 9, 255),
    },
    "turret": {
        "base_pads": (
            # (tag, loc, scale, mat, seed, wobble)
            ("base_main", (-0.15, 0.04, -0.78), (1.30, 0.78, 0.34), "sinew", 1.1, 0.12),
            ("base_front", (0.58, -0.04, -0.74), (0.64, 0.62, 0.28), "crimson_wet", 2.3, 0.14),
            ("base_rear", (-0.86, -0.02, -0.72), (0.62, 0.58, 0.28), "crimson_wet", 3.5, 0.14),
            ("base_core", (-0.12, -0.26, -0.62), (0.86, 0.50, 0.28), "crimson_wet", 4.7, 0.10),
        ),
        "tendrils": (
            # (tag, points, radius, mat)
            ("tendril_rear_l", [(-0.85, -0.10, -0.62), (-1.22, -0.04, -0.82), (-1.46, 0.04, -0.96)], 0.12, "sinew"),
            ("tendril_front_r", [(0.62, -0.10, -0.60), (1.02, -0.04, -0.78), (1.28, 0.04, -0.94)], 0.11, "sinew"),
            ("tendril_mid_1", [(-0.48, -0.42, -0.40), (-0.54, -0.46, -0.68), (-0.72, -0.30, -0.92)], 0.09, "crimson_wet"),
            ("tendril_mid_2", [(0.16, -0.44, -0.36), (0.28, -0.48, -0.66), (0.48, -0.32, -0.90)], 0.09, "crimson_wet"),
            ("tendril_brace", [(0.42, -0.24, -0.44), (0.82, -0.20, -0.24), (1.16, -0.10, 0.02)], 0.085, "crimson_wet"),
        ),
        "ribs": (
            # Curved calcified ribs arching over the bony dome
            ("rib_0", [(-1.05, -0.20, -0.52), (-0.98, -0.34, 0.24), (-0.42, -0.26, 0.86), (0.14, -0.12, 0.72)], 0.11),
            ("rib_1", [(-0.56, -0.36, -0.50), (-0.46, -0.48, 0.26), (-0.02, -0.36, 0.90), (0.44, -0.16, 0.62)], 0.12),
            ("rib_2", [(0.02, -0.38, -0.46), (0.18, -0.48, 0.18), (0.44, -0.34, 0.74), (0.68, -0.14, 0.44)], 0.10),
        ),
        "barrel_collars_x": (0.76, 1.18, 1.54),
    },
    "plasma_cell": {
        "u_steps": 48,
        "v_steps": 28,
        "radius": 1.05,
        # Evans-Fung biconcave erythrocyte profile coefficients (exaggerated slightly for 32x32 read)
        "c0": 0.16,
        "c1": 1.12,
        "c2": -0.54,
        "yaw_deg": 24.0,
        "pitch_deg": -12.0,
        "rim_emission": 1.25,
        "dimple_darkness": 0.22,
    },
}

MATS = {}


def reset_blood_scene():
    """Reset Blender scene via biomech helper and apply blood-level render settings."""
    MATS.clear()
    biomech.MATS.clear()
    biomech.reset_scene()
    scene = bpy.context.scene
    scene.render.engine = STYLE["render"]["engine"]
    scene.eevee.taa_render_samples = STYLE["render"]["samples"]
    bg = scene.world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = STYLE["shading"]["world_color"]
    bg.inputs["Strength"].default_value = STYLE["shading"]["world_strength"]


def blood_mat(key):
    """Build or retrieve a blood-level PBR material."""
    if key in MATS:
        return MATS[key]
    spec = STYLE["materials"][key]
    pal = STYLE["palette"]
    m = bpy.data.materials.new("blood_" + key)
    m.use_nodes = True
    m.diffuse_color = pal[spec["color"]]
    nodes = m.node_tree.nodes
    links = m.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    bsdf.inputs["Metallic"].default_value = spec["metallic"]
    bsdf.inputs["Roughness"].default_value = spec["roughness"]
    bsdf.inputs["Subsurface Weight"].default_value = spec["subsurface"]
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = spec.get("coat", 0.0)
        bsdf.inputs["Coat Roughness"].default_value = 0.08
    bsdf.inputs["Emission Color"].default_value = pal[spec["color"]]
    bsdf.inputs["Emission Strength"].default_value = spec["emission"]

    tex = nodes.new("ShaderNodeTexNoise")
    tex.inputs["Scale"].default_value = spec["noise_scale"]
    tex.inputs["Detail"].default_value = 3.0
    tex.inputs["Roughness"].default_value = 0.68
    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].color = pal[spec["accent"]]
    ramp.color_ramp.elements[1].color = pal[spec["color"]]
    ramp.color_ramp.elements[0].position = 0.22
    ramp.color_ramp.elements[1].position = 0.78
    coord = nodes.new("ShaderNodeTexCoord")
    links.new(coord.outputs["Generated"], tex.inputs["Vector"])
    links.new(tex.outputs["Fac"], ramp.inputs["Fac"])
    links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    MATS[key] = m
    return m


def plasma_cell_mat():
    """Glossy crimson biconcave erythrocyte material with bright Fresnel rim."""
    if "plasma_cell" in MATS:
        return MATS["plasma_cell"]
    pal = STYLE["palette"]
    cfg = STYLE["plasma_cell"]
    m = bpy.data.materials.new("blood_plasma_cell")
    m.use_nodes = True
    m.diffuse_color = pal["crimson"]
    nodes = m.node_tree.nodes
    links = m.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    bsdf.inputs["Metallic"].default_value = 0.0
    bsdf.inputs["Roughness"].default_value = 0.11
    bsdf.inputs["Subsurface Weight"].default_value = 0.25
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = 1.0
        bsdf.inputs["Coat Roughness"].default_value = 0.05

    # LayerWeight Facing drives the bright glossy rim vs deep biconcave center
    lw = nodes.new("ShaderNodeLayerWeight")
    lw.inputs["Blend"].default_value = 0.42
    rim_ramp = nodes.new("ShaderNodeValToRGB")
    rim_ramp.color_ramp.elements[0].position = 0.12
    rim_ramp.color_ramp.elements[0].color = pal["crimson_deep"]
    e_mid = rim_ramp.color_ramp.elements.new(0.48)
    e_mid.color = pal["crimson"]
    rim_ramp.color_ramp.elements[2].position = 0.82
    rim_ramp.color_ramp.elements[2].color = pal["crimson_bright"]
    links.new(lw.outputs["Facing"], rim_ramp.inputs["Fac"])
    links.new(rim_ramp.outputs["Color"], bsdf.inputs["Base Color"])

    # Subtle emissive rim so the bright rim reads crisply at 32x32
    em_ramp = nodes.new("ShaderNodeValToRGB")
    em_ramp.color_ramp.elements[0].position = 0.34
    em_ramp.color_ramp.elements[0].color = (0.04, 0.002, 0.006, 1.0)
    em_ramp.color_ramp.elements[1].position = 0.88
    em_ramp.color_ramp.elements[1].color = pal["crimson_bright"]
    links.new(lw.outputs["Facing"], em_ramp.inputs["Fac"])
    links.new(em_ramp.outputs["Color"], bsdf.inputs["Emission Color"])
    bsdf.inputs["Emission Strength"].default_value = cfg["rim_emission"]

    MATS["plasma_cell"] = m
    return m


def assign_mat(obj, mat_obj):
    """Replace an object's material slot with mat_obj."""
    obj.data.materials.clear()
    obj.data.materials.append(mat_obj)


def add_blood_lights():
    """Three-point wet-specular lighting tuned for crimson flesh, ivory bone, and bile amber."""
    sh = STYLE["shading"]

    def sun(name, energy, color, rot_deg):
        data = bpy.data.lights.new(name, "SUN")
        data.energy = energy
        data.color = color
        obj = bpy.data.objects.new(name, data)
        obj.rotation_euler = tuple(math.radians(a) for a in rot_deg)
        bpy.context.collection.objects.link(obj)

    sun("KeySun", sh["key_energy"], sh["key_color"], (36, -26, -18))
    sun("FillSun", sh["fill_energy"], sh["fill_color"], (-26, 34, 24))
    sun("RimSun", sh["rim_energy"], sh["rim_color"], (14, 150, 22))

    pt = bpy.data.lights.new("WetGlint", "POINT")
    pt.energy = sh["glint_energy"]
    pt.color = sh["glint_color"]
    pt_obj = bpy.data.objects.new("WetGlint", pt)
    pt_obj.location = (0.6, -4.2, 2.4)
    bpy.context.collection.objects.link(pt_obj)


def _make_blob(name, loc, scale, mat_key, seed=0.0, wobble=0.10, subdivisions=2):
    obj = biomech.blob(name, loc, scale, "flesh", seed=seed + SEED * 0.01, wobble=wobble, subdivisions=subdivisions)
    assign_mat(obj, blood_mat(mat_key))
    return obj


def _make_tube(name, points, radius, mat_key, cyclic=False):
    obj = biomech.tube(name, points, radius, "flesh", cyclic=cyclic)
    assign_mat(obj, blood_mat(mat_key))
    return obj


def _make_cylinder(name, loc, radius, length, direction, mat_key, vertices=18):
    obj = biomech.cylinder(name, loc, radius, length, direction, "bone", vertices=vertices)
    assign_mat(obj, blood_mat(mat_key))
    return obj


def _make_spike(name, loc, radius, length, direction, mat_key, vertices=12):
    obj = biomech.spike(name, loc, radius, length, direction, "bone", vertices=vertices)
    assign_mat(obj, blood_mat(mat_key))
    return obj


def _downsample_and_outline(src_path, target_w, target_h):
    """Area-downsample supersampled PNG to exact target size and add a crisp 1px dark outline."""
    sw, sh, srows = biomech.read_png(src_path)
    arr = np.array([list(r) for r in srows], dtype=np.float32).reshape((sh, sw, 4))

    # Premultiplied-alpha box downsample so semi-transparent edges stay clean without dark fringes
    if sw != target_w or sh != target_h:
        fy = sh // target_h
        fx = sw // target_w
        alpha = arr[:, :, 3:4] / 255.0
        premult = np.concatenate([arr[:, :, :3] * alpha, arr[:, :, 3:4]], axis=2)
        binned = premult.reshape((target_h, fy, target_w, fx, 4)).mean(axis=(1, 3))
        out_a = binned[:, :, 3:4]
        safe_a = np.where(out_a > 1e-3, out_a / 255.0, 1.0)
        out_rgb = np.where(out_a > 1e-3, binned[:, :, :3] / safe_a, 0.0)
        out = np.concatenate([out_rgb, out_a], axis=2)
    else:
        out = arr

    out_u8 = np.clip(np.rint(out), 0, 255).astype(np.uint8)

    # 1px dark crimson-black outline on transparent pixels bordering the solid subject
    thresh = STYLE["outline_2d"]["alpha_threshold"]
    solid = out_u8[:, :, 3] >= thresh
    dilated = np.zeros_like(solid)
    dilated[1:, :] |= solid[:-1, :]
    dilated[:-1, :] |= solid[1:, :]
    dilated[:, 1:] |= solid[:, :-1]
    dilated[:, :-1] |= solid[:, 1:]
    outline_mask = dilated & (~solid)

    o_rgba = np.array(STYLE["outline_2d"]["rgba"], dtype=np.uint8)
    out_u8[outline_mask] = o_rgba

    rows = [bytearray(out_u8[y].tobytes()) for y in range(target_h)]
    return rows


def render_sprite(name, out_l3_path, out_l1_path, margin=None):
    """Render the active scene with an ortho side camera (+X right) and save to both paths."""
    target_w, target_h = ASSETS[name]
    ss = STYLE["render"]["supersample"]
    scene = bpy.context.scene
    scene.render.resolution_x = target_w * ss
    scene.render.resolution_y = target_h * ss
    scene.render.resolution_percentage = 100

    minx, maxx, minz, maxz = biomech.xz_bounds(biomech.geometry_objects())
    aspect = target_w / float(target_h)
    m = margin if margin is not None else STYLE["camera"]["margin"]
    ortho = max((maxx - minx) * m, (maxz - minz) * m * aspect)

    cam_data = bpy.data.cameras.new(name + "_camera")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = ortho
    cam_data.clip_start = 0.1
    cam_data.clip_end = 100.0
    cam = bpy.data.objects.new(name + "_camera", cam_data)
    cam.location = ((minx + maxx) * 0.5, -STYLE["camera"]["distance"], (minz + maxz) * 0.5)
    cam.rotation_euler = (math.pi * 0.5, 0.0, 0.0)
    bpy.context.collection.objects.link(cam)
    scene.camera = cam

    with tempfile.NamedTemporaryFile(suffix=".png", delete=False) as tf:
        tmp_path = tf.name
    try:
        scene.render.filepath = tmp_path
        bpy.ops.render.render(write_still=True)
        rows = _downsample_and_outline(tmp_path, target_w, target_h)
    finally:
        if os.path.exists(tmp_path):
            os.remove(tmp_path)

    os.makedirs(os.path.dirname(out_l3_path), exist_ok=True)
    biomech.write_png(out_l3_path, target_w, target_h, rows)
    os.makedirs(os.path.dirname(out_l1_path), exist_ok=True)
    shutil.copyfile(out_l3_path, out_l1_path)
    print(f"[level3-b30] wrote {name} ({target_w}x{target_h}) -> level3 & level1/extras", flush=True)
    return rows


def build_enemy_marrow_turret():
    """64x56 bony mound turret with a marrow-filled barrel and sinew base, facing +X."""
    reset_blood_scene()
    add_blood_lights()
    cfg = STYLE["turret"]

    # 1. Wet crimson & fibrous sinew base
    for tag, loc, scale, mat_key, seed, wobble in cfg["base_pads"]:
        _make_blob("mt_" + tag, loc, scale, mat_key, seed=seed, wobble=wobble, subdivisions=3)
    for tag, pts, rad, mat_key in cfg["tendrils"]:
        _make_tube("mt_" + tag, pts, rad, mat_key)

    # 2. Inner dark-flesh turret core & calcified bony mound dome
    _make_blob("mt_inner_flesh", (-0.18, 0.06, -0.02), (0.86, 0.72, 0.76), "crimson_wet", seed=5.1, wobble=0.10, subdivisions=3)
    _make_blob("mt_bone_dome", (-0.22, -0.04, 0.14), (0.94, 0.76, 0.78), "bone", seed=6.4, wobble=0.08, subdivisions=3)
    _make_blob("mt_bone_crown", (-0.12, -0.06, 0.68), (0.64, 0.56, 0.34), "bone", seed=7.2, wobble=0.07, subdivisions=2)

    # Curved rib ridges gripping the bony dome
    for tag, pts, rad in cfg["ribs"]:
        _make_tube("mt_" + tag, pts, rad, "bone_dark")

    # Rear calcified counter-spur to balance silhouette horizontally
    _make_spike("mt_rear_spur_top", (-1.18, -0.04, 0.38), 0.24, 0.68, (-1.0, 0.0, 0.32), "bone")
    _make_spike("mt_rear_spur_low", (-1.12, 0.02, -0.14), 0.20, 0.56, (-1.0, 0.0, -0.16), "bone_dark")

    # Glowing bile-amber marrow blister / dorsal gland on the mound flank
    _make_blob("mt_marrow_socket", (-0.30, -0.58, 0.20), (0.34, 0.18, 0.28), "outline_3d", seed=8.1, wobble=0.05, subdivisions=2)
    _make_blob("mt_marrow_cyst", (-0.28, -0.66, 0.20), (0.26, 0.18, 0.21), "bile_marrow", seed=8.5, wobble=0.08, subdivisions=2)
    _make_blob("mt_marrow_glint", (-0.22, -0.74, 0.24), (0.11, 0.10, 0.09), "bile_hot", seed=8.9, wobble=0.04, subdivisions=2)

    # 3. Heavy marrow-filled organic bone barrel pointing right (+X)
    # Dark socket collar where barrel exits the bony mound
    _make_cylinder("mt_barrel_socket", (0.48, -0.04, 0.16), 0.42, 0.28, (1.0, 0.0, 0.0), "sinew", vertices=18)
    # Outer bone barrel sheath
    _make_cylinder("mt_barrel_outer", (1.06, -0.02, 0.16), 0.30, 1.18, (1.0, 0.0, 0.0), "bone", vertices=18)
    # Flared bone muzzle ring
    _make_cylinder("mt_muzzle_flare", (1.62, -0.02, 0.16), 0.36, 0.20, (1.0, 0.0, 0.0), "bone_dark", vertices=18)
    # Ribbed bony collars along barrel
    for i, cx in enumerate(cfg["barrel_collars_x"]):
        _make_cylinder(f"mt_collar_{i}", (cx, -0.02, 0.16), 0.34, 0.11, (1.0, 0.0, 0.0), "bone_dark", vertices=16)

    # Glowing bile-amber marrow conduit visible along the near side of the barrel and inside the muzzle
    _make_cylinder("mt_marrow_slit_bg", (1.04, -0.25, 0.18), 0.13, 0.96, (1.0, 0.0, 0.0), "outline_3d", vertices=14)
    _make_cylinder("mt_marrow_conduit", (1.06, -0.28, 0.18), 0.10, 0.94, (1.0, 0.0, 0.0), "bile_marrow", vertices=14)
    _make_blob("mt_muzzle_marrow", (1.72, -0.02, 0.16), (0.18, 0.22, 0.22), "bile_hot", seed=9.4, wobble=0.06, subdivisions=2)

    return render_sprite(
        "enemy_marrow_turret",
        os.path.join(L3_OUT_DIR, "enemy_marrow_turret.png"),
        os.path.join(L1_EXTRAS_DIR, "enemy_marrow_turret.png"),
        margin=1.18,
    )


def _create_biconcave_disc(name, u_steps, v_steps, radius, c0, c1, c2):
    """Build a smooth parametric biconcave red blood cell mesh centered at origin."""
    verts = []
    faces = []

    # Poles at the center of the front (-Y) and back (+Y) dimples
    half_center = 0.5 * radius * c0
    verts.append((0.0, -half_center, 0.0))  # index 0: near dimple center
    verts.append((0.0, half_center, 0.0))   # index 1: far dimple center

    # Latitude rings from near dimple -> equator -> far dimple (angle theta in (-pi/2, +pi/2))
    ring_count = v_steps - 1
    for iv in range(1, v_steps):
        t = iv / float(v_steps)  # 0..1 from near pole to far pole
        phi = (t - 0.5) * math.pi  # -pi/2 .. +pi/2
        r_norm = math.cos(phi)     # 0 at poles, 1 at equator
        r2 = r_norm * r_norm
        y_half = 0.5 * radius * math.sin(phi) * (c0 + c1 * r2 + c2 * r2 * r2)
        rad = radius * r_norm
        for iu in range(u_steps):
            ang = 2.0 * math.pi * iu / float(u_steps)
            x = rad * math.cos(ang)
            z = rad * math.sin(ang)
            verts.append((x, y_half, z))

    def ring_idx(ir, iu):
        return 2 + ir * u_steps + (iu % u_steps)

    # Near-pole fan
    for iu in range(u_steps):
        faces.append((0, ring_idx(0, iu + 1), ring_idx(0, iu)))

    # Middle quads
    for ir in range(ring_count - 1):
        for iu in range(u_steps):
            a = ring_idx(ir, iu)
            b = ring_idx(ir, iu + 1)
            c = ring_idx(ir + 1, iu + 1)
            d = ring_idx(ir + 1, iu)
            faces.append((a, b, c, d))

    # Far-pole fan
    last_r = ring_count - 1
    for iu in range(u_steps):
        faces.append((1, ring_idx(last_r, iu), ring_idx(last_r, iu + 1)))

    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    biomech.smooth(obj)
    return obj


def build_enemy_plasma_cell():
    """32x32 glossy biconcave red blood cell with a bright rim, facing right (+X)."""
    reset_blood_scene()
    add_blood_lights()
    cfg = STYLE["plasma_cell"]

    # Main parametric biconcave erythrocyte disc
    cell = _create_biconcave_disc(
        "pc_biconcave_body",
        cfg["u_steps"],
        cfg["v_steps"],
        cfg["radius"],
        cfg["c0"],
        cfg["c1"],
        cfg["c2"],
    )
    cell.rotation_euler = Euler(
        (math.radians(cfg["pitch_deg"]), 0.0, math.radians(cfg["yaw_deg"])), "XYZ"
    )
    assign_mat(cell, plasma_cell_mat())

    # Subtle bright specular plasma-rim highlight torus hugging the outer equatorial rim
    # tilted to match the cell so the bright rim pops clearly at 32x32
    rim_pts = []
    rim_steps = 20
    rim_r = cfg["radius"] * 0.96
    for i in range(rim_steps):
        ang = 2.0 * math.pi * i / float(rim_steps)
        rim_pts.append((rim_r * math.cos(ang), -0.05, rim_r * math.sin(ang)))
    rim_tube = _make_tube("pc_bright_rim", rim_pts, 0.055, "crimson_wet", cyclic=True)
    rim_tube.rotation_euler = cell.rotation_euler
    assign_mat(rim_tube, plasma_cell_mat())

    # Tiny warm bile-amber plasma glint on the leading (+X) rim edge for forward read
    glint_local = Vector((cfg["radius"] * 0.84, -0.18, 0.24))
    glint_world = cell.rotation_euler.to_matrix() @ glint_local
    _make_blob("pc_leading_glint", glint_world, (0.13, 0.10, 0.11), "bile_hot", seed=3.3, wobble=0.04, subdivisions=2)

    return render_sprite(
        "enemy_plasma_cell",
        os.path.join(L3_OUT_DIR, "enemy_plasma_cell.png"),
        os.path.join(L1_EXTRAS_DIR, "enemy_plasma_cell.png"),
        margin=1.24,
    )


def _fill_rect(rows, x0, y0, w, h, rgba):
    """Fill an opaque RGBA rectangle into a list of bytearray rows."""
    r, g, b, a = (int(round(c * 255)) for c in rgba)
    px = bytes((r, g, b, a)) * w
    for y in range(max(0, y0), min(len(rows), y0 + h)):
        rows[y][x0 * 4:(x0 + w) * 4] = px


def _draw_border(rows, x0, y0, w, h, thickness, rgba):
    _fill_rect(rows, x0, y0, w, thickness, rgba)
    _fill_rect(rows, x0, y0 + h - thickness, w, thickness, rgba)
    _fill_rect(rows, x0, y0, thickness, h, rgba)
    _fill_rect(rows, x0 + w - thickness, y0, thickness, h, rgba)


def build_contact_sheet(rendered):
    """Assemble assets/level3/enemies_b30_contact.png showing both sprites at 1x and 3x."""
    cw, ch = CONTACT_SIZE
    pal = STYLE["palette"]
    bg_px = bytes(int(round(c * 255)) for c in pal["sheet_bg"])
    canvas = [bytearray(bg_px * cw) for _ in range(ch)]

    # Two framed panels side by side
    pad = 24
    gap = 20
    panel_w = (cw - pad * 2 - gap) // 2
    panel_h = ch - pad * 2
    left_x = pad
    right_x = pad + panel_w + gap

    for px in (left_x, right_x):
        _fill_rect(canvas, px, pad, panel_w, panel_h, pal["sheet_panel"])
        _draw_border(canvas, px, pad, panel_w, panel_h, 2, pal["sheet_border"])

    # Left panel: enemy_marrow_turret at 1x (64x56) and 3x (192x168)
    mt_w, mt_h = ASSETS["enemy_marrow_turret"]
    mt_rows = rendered["enemy_marrow_turret"]
    mt_3x = biomech.resize_rows(mt_rows, mt_w, mt_h, mt_w * CONTACT_ZOOM, mt_h * CONTACT_ZOOM)
    biomech.composite(canvas, mt_rows, mt_w, mt_h, left_x + 28, pad + (panel_h - mt_h) // 2)
    biomech.composite(
        canvas,
        mt_3x,
        mt_w * CONTACT_ZOOM,
        mt_h * CONTACT_ZOOM,
        left_x + 114,
        pad + (panel_h - mt_h * CONTACT_ZOOM) // 2,
    )

    # Right panel: enemy_plasma_cell at 1x (32x32) and 3x (96x96)
    pc_w, pc_h = ASSETS["enemy_plasma_cell"]
    pc_rows = rendered["enemy_plasma_cell"]
    pc_3x = biomech.resize_rows(pc_rows, pc_w, pc_h, pc_w * CONTACT_ZOOM, pc_h * CONTACT_ZOOM)
    biomech.composite(canvas, pc_rows, pc_w, pc_h, right_x + 76, pad + (panel_h - pc_h) // 2)
    biomech.composite(
        canvas,
        pc_3x,
        pc_w * CONTACT_ZOOM,
        pc_h * CONTACT_ZOOM,
        right_x + 156,
        pad + (panel_h - pc_h * CONTACT_ZOOM) // 2,
    )

    out_path = os.path.join(L3_OUT_DIR, CONTACT_NAME + ".png")
    biomech.write_png(out_path, cw, ch, canvas)
    print(f"[level3-b30] wrote {CONTACT_NAME}.png ({cw}x{ch})", flush=True)


def main():
    t0 = time.time()
    rendered = {
        "enemy_marrow_turret": build_enemy_marrow_turret(),
        "enemy_plasma_cell": build_enemy_plasma_cell(),
    }
    build_contact_sheet(rendered)
    print(f"[level3-b30] done in {time.time() - t0:.1f}s", flush=True)


if __name__ == "__main__":
    main()
