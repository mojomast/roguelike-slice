"""Procedural Blender Hive Forge (biomech) enemy bullet sprites for Level 5 (ART-L5BUL).

Imports shared geometry, lighting, PNG I/O, downsampling, and contact-sheet
drawing helpers from assets/level3/build_enemies.py and palette accents from
assets/level1/_shared/neon_style.py (both read-only).

Renders five high-readability enemy bullet sprites (side view facing +X,
transparent 8-bit RGBA PNGs with bright hot cores, glossy highlights, and dark
outline rings so they stay unmistakable against saturated Level 5 backgrounds):
  - bullet_enemy_round.png   (18x18) glossy green-amber plasma orb with hot pale core
  - bullet_enemy_violet.png  (16x16) smaller copper-orange spark
  - bullet_enemy_needle.png  (28x9)  chrome rivet-shard pointing right
  - bullet_enemy_big.png     (34x34) slow pulsing coolant-green orb
  - bullet_enemy_curve.png   (14x14) small steam-white droplet
  - bullets_contact.png      (all five at 1x and 3x on a Level 5 background crop)

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level5/build_bullets.py
"""
import copy
import importlib.util
import math
import os
import tempfile

import bpy
import numpy as np

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, "..", ".."))
LEVEL3_SCRIPT = os.path.join(REPO_ROOT, "assets", "level3", "build_enemies.py")
NEON_STYLE_SCRIPT = os.path.join(REPO_ROOT, "assets", "level1", "_shared", "neon_style.py")
OUT_DIR = os.environ.get("LEVEL5_OUT") or SCRIPT_DIR


def _load_module(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


l3 = _load_module("level3_enemy_helpers", LEVEL3_SCRIPT)
neon_style = _load_module("level1_neon_style", NEON_STYLE_SCRIPT)

SEED = 5307

ASSETS = {
    "bullet_enemy_round": {"kind": "sprite", "size": (18, 18), "margin": 1.24},
    "bullet_enemy_violet": {"kind": "sprite", "size": (16, 16), "margin": 1.36},
    "bullet_enemy_needle": {"kind": "sprite", "size": (28, 9), "margin": 1.30},
    "bullet_enemy_big": {"kind": "sprite", "size": (34, 34), "margin": 1.18},
    "bullet_enemy_curve": {"kind": "sprite", "size": (14, 14), "margin": 1.42},
}

BULLET_ORDER = (
    "bullet_enemy_round",
    "bullet_enemy_violet",
    "bullet_enemy_needle",
    "bullet_enemy_big",
    "bullet_enemy_curve",
)

CONTACT_SHEET_NAME = "bullets_contact"

NEON_PALETTE = copy.deepcopy(neon_style.STYLE["palette"])

STYLE = {
    "seed": SEED,
    "palette": {
        # Shared Hive Forge biomech darks & metals
        "socket": (0.012, 0.018, 0.016, 1.0),
        "chrome_dark": (0.065, 0.085, 0.095, 1.0),
        "chrome_mid": (0.38, 0.45, 0.48, 1.0),
        "chrome_light": (0.86, 0.92, 0.95, 1.0),
        "chrome_hot": (0.98, 1.00, 1.00, 1.0),
        "copper_dark": (0.28, 0.09, 0.03, 1.0),
        "copper_mid": (0.78, 0.30, 0.08, 1.0),
        "patina_dark": (0.03, 0.14, 0.10, 1.0),
        "patina_mid": (0.14, 0.48, 0.36, 1.0),
        # Glossy green-amber plasma orb (bullet_enemy_round)
        "ga_rim": (0.26, 0.52, 0.04, 1.0),
        "ga_mid": (0.48, 0.96, 0.12, 1.0),
        "ga_amber": (1.00, 0.80, 0.22, 1.0),
        "ga_core": (1.00, 0.99, 0.86, 1.0),
        # Copper-orange spark (bullet_enemy_violet)
        "spark_rim": (0.62, 0.12, 0.01, 1.0),
        "spark_mid": (1.00, 0.22, 0.02, 1.0),
        "spark_hot": (1.00, 0.72, 0.34, 1.0),
        # Pulsing coolant-green orb (bullet_enemy_big)
        "coolant_outer": (0.12, 0.58, 0.30, 1.0),
        "coolant_pulse": (0.38, 1.00, 0.42, 1.0),
        "coolant_core": (0.90, 1.00, 0.88, 1.0),
        "amber_stud": (1.00, 0.72, 0.16, 1.0),
        # Small steam-white droplet (bullet_enemy_curve)
        "steam_rim": (0.56, 0.70, 0.68, 1.0),
        "steam_mid": (0.90, 0.97, 0.95, 1.0),
        "steam_core": (1.00, 1.00, 0.99, 1.0),
        # Compatibility accent from Level 1 neon palette
        "neon_white": NEON_PALETTE["white"],
    },
    "materials": {
        "socket": {
            "color": "socket", "accent": "chrome_dark", "roughness": 0.36,
            "metallic": 0.25, "coat": 0.25, "coat_roughness": 0.16,
            "subsurface": 0.0, "noise_scale": 5.0, "emission": 0.0,
            "emission_color": "socket",
        },
        "ga_body": {
            "color": "ga_mid", "accent": "ga_rim", "roughness": 0.06,
            "metallic": 0.0, "coat": 1.0, "coat_roughness": 0.02,
            "subsurface": 0.22, "noise_scale": 6.0, "emission": 1.5,
            "emission_color": "ga_mid",
        },
        "ga_halo": {
            "color": "ga_amber", "accent": "ga_mid", "roughness": 0.05,
            "metallic": 0.0, "coat": 1.0, "coat_roughness": 0.02,
            "subsurface": 0.16, "noise_scale": 5.0, "emission": 2.9,
            "emission_color": "ga_amber",
        },
        "ga_core": {
            "color": "ga_core", "accent": "ga_amber", "roughness": 0.03,
            "metallic": 0.0, "coat": 1.0, "coat_roughness": 0.02,
            "subsurface": 0.05, "noise_scale": 4.0, "emission": 5.6,
            "emission_color": "ga_core",
        },
        "spark_body": {
            "color": "spark_mid", "accent": "spark_rim", "roughness": 0.08,
            "metallic": 0.12, "coat": 1.0, "coat_roughness": 0.03,
            "subsurface": 0.14, "noise_scale": 6.5, "emission": 2.2,
            "emission_color": "spark_mid",
        },
        "spark_core": {
            "color": "spark_hot", "accent": "spark_mid", "roughness": 0.04,
            "metallic": 0.0, "coat": 1.0, "coat_roughness": 0.02,
            "subsurface": 0.05, "noise_scale": 4.5, "emission": 5.5,
            "emission_color": "spark_hot",
        },
        "chrome_shard": {
            "color": "chrome_light", "accent": "chrome_mid", "roughness": 0.12,
            "metallic": 0.85, "coat": 1.0, "coat_roughness": 0.03,
            "subsurface": 0.0, "noise_scale": 8.0, "emission": 1.9,
            "emission_color": "chrome_light",
        },
        "chrome_hot": {
            "color": "chrome_hot", "accent": "chrome_light", "roughness": 0.06,
            "metallic": 0.45, "coat": 1.0, "coat_roughness": 0.02,
            "subsurface": 0.0, "noise_scale": 6.0, "emission": 4.6,
            "emission_color": "chrome_hot",
        },
        "rivet_head": {
            "color": "copper_mid", "accent": "copper_dark", "roughness": 0.22,
            "metallic": 0.78, "coat": 0.65, "coat_roughness": 0.08,
            "subsurface": 0.0, "noise_scale": 7.0, "emission": 0.55,
            "emission_color": "copper_mid",
        },
        "coolant_shell": {
            "color": "coolant_outer", "accent": "patina_dark", "roughness": 0.10,
            "metallic": 0.08, "coat": 1.0, "coat_roughness": 0.03,
            "subsurface": 0.22, "noise_scale": 6.5, "emission": 0.95,
            "emission_color": "coolant_outer",
        },
        "coolant_cage": {
            "color": "chrome_mid", "accent": "chrome_dark", "roughness": 0.24,
            "metallic": 0.82, "coat": 0.60, "coat_roughness": 0.08,
            "subsurface": 0.0, "noise_scale": 6.0, "emission": 0.08,
            "emission_color": "patina_mid",
        },
        "coolant_pulse": {
            "color": "coolant_pulse", "accent": "coolant_outer", "roughness": 0.06,
            "metallic": 0.0, "coat": 1.0, "coat_roughness": 0.02,
            "subsurface": 0.18, "noise_scale": 5.0, "emission": 3.0,
            "emission_color": "coolant_pulse",
        },
        "coolant_core": {
            "color": "coolant_core", "accent": "coolant_pulse", "roughness": 0.04,
            "metallic": 0.0, "coat": 1.0, "coat_roughness": 0.02,
            "subsurface": 0.05, "noise_scale": 4.0, "emission": 5.6,
            "emission_color": "coolant_core",
        },
        "amber_stud": {
            "color": "amber_stud", "accent": "copper_mid", "roughness": 0.08,
            "metallic": 0.20, "coat": 0.95, "coat_roughness": 0.03,
            "subsurface": 0.05, "noise_scale": 4.5, "emission": 3.2,
            "emission_color": "amber_stud",
        },
        "steam_body": {
            "color": "steam_mid", "accent": "steam_rim", "roughness": 0.07,
            "metallic": 0.0, "coat": 1.0, "coat_roughness": 0.02,
            "subsurface": 0.22, "noise_scale": 5.5, "emission": 2.4,
            "emission_color": "steam_mid",
        },
        "steam_core": {
            "color": "steam_core", "accent": "neon_white", "roughness": 0.03,
            "metallic": 0.0, "coat": 1.0, "coat_roughness": 0.02,
            "subsurface": 0.04, "noise_scale": 4.0, "emission": 5.5,
            "emission_color": "steam_core",
        },
    },
    "shading": {
        "world_color": (0.012, 0.018, 0.014, 1.0),
        "world_strength": 0.38,
        "key_energy": 4.8,
        "key_color": (1.0, 0.92, 0.80),
        "fill_energy": 1.8,
        "fill_color": (0.48, 0.88, 0.74),
        "rim_energy": 3.2,
        "rim_color": (0.76, 1.0, 0.62),
        "glint_energy": 160.0,
        "glint_color": (0.94, 1.0, 0.92),
    },
    "render": {
        "engine": "BLENDER_EEVEE_NEXT",
        "samples": 8,
        "supersample": 4,
    },
    "camera": {
        "distance": 18.0,
    },
    "outline": {
        "enabled": True,
        "rgba": (5, 11, 10, 255),
        "alpha_threshold": 54,
        "interior_alpha_floor": 220,
    },
    "contact_sheet": {
        "width": 860,
        "height": 360,
        "scale_large": 3,
        "bg_crop_dir": os.path.join("track", "s05_hive_forge"),
        "bg_crop_offset": (420, 320),
        "bg_dark": (9, 18, 17, 255),
        "bg_fallback": (18, 42, 34, 255),
        "frame_border": (116, 72, 28, 255),
        "header_strip": (8, 16, 14, 195),
        "label_color": (228, 242, 182, 255),
        "sub_label_color": (122, 232, 154, 255),
    },
}

l3.STYLE = STYLE
l3.ASSETS = ASSETS
l3.OUT_DIR = OUT_DIR

MATS = {}
RENDER_CACHE = {}


def reset_scene():
    MATS.clear()
    l3.STYLE = STYLE
    scene = l3.reset_scene()
    if hasattr(scene, "eevee"):
        scene.eevee.taa_render_samples = STYLE["render"]["samples"]
    return scene


def mat(key):
    if key in MATS:
        return MATS[key]
    spec = STYLE["materials"][key]
    pal = STYLE["palette"]
    m = bpy.data.materials.new("l5bul_" + key)
    m.use_nodes = True
    nodes = m.node_tree.nodes
    links = m.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    bsdf.inputs["Metallic"].default_value = spec["metallic"]
    bsdf.inputs["Roughness"].default_value = spec["roughness"]
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = spec["coat"]
    if "Coat Roughness" in bsdf.inputs:
        bsdf.inputs["Coat Roughness"].default_value = spec["coat_roughness"]
    if "Subsurface Weight" in bsdf.inputs:
        bsdf.inputs["Subsurface Weight"].default_value = spec["subsurface"]
    if "Emission Color" in bsdf.inputs:
        bsdf.inputs["Emission Color"].default_value = pal[spec["emission_color"]]
    if "Emission Strength" in bsdf.inputs:
        bsdf.inputs["Emission Strength"].default_value = spec["emission"]

    coord = nodes.new("ShaderNodeTexCoord")
    noise = nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = spec["noise_scale"]
    noise.inputs["Detail"].default_value = 3.5
    noise.inputs["Roughness"].default_value = 0.65

    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.28
    ramp.color_ramp.elements[0].color = pal[spec["accent"]]
    ramp.color_ramp.elements[1].position = 0.74
    ramp.color_ramp.elements[1].color = pal[spec["color"]]

    links.new(coord.outputs["Object"], noise.inputs["Vector"])
    links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
    links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])

    MATS[key] = m
    return m


def _set_mat(obj, key):
    obj.data.materials.clear()
    obj.data.materials.append(mat(key))
    return obj


def blob(name, loc, scale, material, seed=0.0, wobble=0.05, subdivisions=3, rot=(0.0, 0.0, 0.0)):
    obj = l3.blob(
        name,
        loc,
        scale,
        "socket",
        seed=seed + SEED * 0.01,
        wobble=wobble,
        subdivisions=subdivisions,
        rot=rot,
    )
    return _set_mat(obj, material)


def spike(name, loc, r1, r2, length, direction, material, vertices=12):
    obj = l3.spike(name, loc, r1, r2, length, direction, "socket", vertices=vertices)
    return _set_mat(obj, material)


def torus_ring(name, loc, major_r, minor_r, direction, material, major_seg=24, minor_seg=10):
    obj = l3.torus_ring(
        name, loc, major_r, minor_r, direction, "socket", major_seg=major_seg, minor_seg=minor_seg
    )
    return _set_mat(obj, material)


def tube(name, points, radius, material, cyclic=False, bevel_res=3):
    obj = l3.tube(name, points, radius, "socket", cyclic=cyclic, bevel_res=bevel_res)
    return _set_mat(obj, material)


def apply_bullet_outline(arr):
    """Add a crisp 1px dark outline ring around the bullet silhouette."""
    if not STYLE["outline"]["enabled"]:
        return arr
    h, w, _ = arr.shape
    thresh = STYLE["outline"]["alpha_threshold"]
    outline_rgba = np.array(STYLE["outline"]["rgba"], dtype=np.uint8)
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
    out[border] = outline_rgba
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

    minx, maxx, minz, maxz = l3.xz_bounds(l3.geometry_objects())
    cx = (minx + maxx) * 0.5
    cz = (minz + maxz) * 0.5
    aspect = width / float(height)
    margin = spec["margin"]
    ortho = max((maxx - minx) * margin, (maxz - minz) * margin * aspect)

    cam_data = bpy.data.cameras.new(name + "_cam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = ortho
    cam_data.clip_start = 0.1
    cam_data.clip_end = 100.0
    cam_obj = bpy.data.objects.new(name + "_cam", cam_data)
    cam_obj.location = (cx, -STYLE["camera"]["distance"], cz)
    cam_obj.rotation_euler = (math.radians(90.0), 0.0, 0.0)
    bpy.context.collection.objects.link(cam_obj)
    scene.camera = cam_obj

    l3.add_lights()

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
    arr = apply_bullet_outline(arr)

    out_path = os.path.join(OUT_DIR, name + ".png")
    l3.write_png(out_path, arr)
    RENDER_CACHE[name] = arr
    print(f"level5 bullets rendered {name} ({arr.shape[1]}x{arr.shape[0]}) -> {out_path}", flush=True)
    return arr


# ---------------------------------------------------------------------------
# Bullet Builders (all side view facing +X)
# ---------------------------------------------------------------------------

def build_bullet_enemy_round():
    """18x18 glossy green-amber plasma orb with a hot pale core and dark outline ring."""
    reset_scene()

    # Dark biomech socket ring hugging the outer rim for crisp contrast
    torus_ring(
        "round_dark_rim",
        (0.0, 0.12, 0.0),
        0.92,
        0.14,
        (0.0, -1.0, 0.0),
        "socket",
        major_seg=28,
        minor_seg=10,
    )
    # Glossy green-amber plasma orb
    blob(
        "round_body",
        (0.02, 0.0, 0.0),
        (0.98, 0.88, 0.96),
        "ga_body",
        seed=1.1,
        wobble=0.025,
        subdivisions=4,
    )
    # Warm amber-chartreuse inner halo facing camera (-Y)
    blob(
        "round_halo",
        (0.04, -0.46, 0.0),
        (0.66, 0.44, 0.66),
        "ga_halo",
        seed=2.2,
        wobble=0.02,
        subdivisions=3,
    )
    # Hot pale incandescent core at center for maximum readability
    blob(
        "round_core",
        (0.05, -0.72, 0.02),
        (0.44, 0.28, 0.44),
        "ga_core",
        seed=3.3,
        wobble=0.01,
        subdivisions=3,
    )
    # Crisp upper-left glossy specular glint
    blob(
        "round_glint",
        (-0.28, -0.82, 0.34),
        (0.14, 0.10, 0.12),
        "ga_core",
        seed=4.4,
        wobble=0.0,
        subdivisions=2,
    )

    return render_sprite("bullet_enemy_round")


def build_bullet_enemy_violet():
    """16x16 smaller copper-orange spark facing +X."""
    reset_scene()

    # Dark metallic rim behind the spark for crisp separation
    torus_ring(
        "violet_rim",
        (0.04, 0.14, 0.0),
        0.80,
        0.12,
        (0.0, -1.0, 0.0),
        "socket",
        major_seg=24,
        minor_seg=10,
    )
    # Energetic copper-orange spark head (+X)
    blob(
        "violet_head",
        (0.10, 0.0, 0.0),
        (0.84, 0.78, 0.82),
        "spark_body",
        seed=11.1,
        wobble=0.04,
        subdivisions=4,
    )
    # Directional copper-orange spark tail trailing -X
    spike(
        "violet_tail",
        (-0.56, 0.02, 0.0),
        0.46,
        0.10,
        0.74,
        (-1.0, 0.0, 0.0),
        "spark_body",
        vertices=12,
    )
    # Two small angled spark flares upper/lower rear so it reads unmistakably as a spark
    spike(
        "violet_flare_top",
        (-0.18, -0.06, 0.42),
        0.22,
        0.04,
        0.48,
        (-0.65, 0.0, 0.76),
        "spark_body",
        vertices=8,
    )
    spike(
        "violet_flare_bot",
        (-0.18, -0.06, -0.42),
        0.22,
        0.04,
        0.48,
        (-0.65, 0.0, -0.76),
        "spark_body",
        vertices=8,
    )
    # Hot incandescent yellow-white spark nucleus
    blob(
        "violet_core",
        (0.14, -0.60, 0.02),
        (0.46, 0.30, 0.44),
        "spark_core",
        seed=12.2,
        wobble=0.02,
        subdivisions=3,
    )
    # Upper-left specular spark bead
    blob(
        "violet_glint",
        (-0.12, -0.74, 0.26),
        (0.12, 0.08, 0.10),
        "spark_core",
        seed=13.3,
        wobble=0.0,
        subdivisions=2,
    )

    return render_sprite("bullet_enemy_violet")


def build_bullet_enemy_needle():
    """28x9 chrome rivet-shard pointing right (+X)."""
    reset_scene()

    # Copper-bronze rivet head cap at -X tail (gives unmistakable rivet silhouette)
    blob(
        "needle_rivet_cap",
        (-1.08, 0.0, 0.0),
        (0.28, 0.30, 0.34),
        "rivet_head",
        seed=21.1,
        wobble=0.02,
        subdivisions=3,
    )
    # Rivet collar flange separating head from chrome shard
    torus_ring(
        "needle_rivet_collar",
        (-0.82, 0.0, 0.0),
        0.26,
        0.08,
        (1.0, 0.0, 0.0),
        "coolant_cage",
        major_seg=18,
        minor_seg=8,
    )
    # Subtle rear rivet-fin lugs at -X
    spike(
        "needle_lug_top",
        (-0.70, 0.0, 0.16),
        0.14,
        0.025,
        0.42,
        (-0.85, 0.0, 0.52),
        "chrome_shard",
        vertices=8,
    )
    spike(
        "needle_lug_bot",
        (-0.70, 0.0, -0.16),
        0.14,
        0.025,
        0.42,
        (-0.85, 0.0, -0.52),
        "chrome_shard",
        vertices=8,
    )
    # Main faceted chrome-silver shard body tapering sharply to +X point
    spike(
        "needle_shaft",
        (0.18, 0.0, 0.0),
        0.29,
        0.022,
        2.36,
        (1.0, 0.0, 0.0),
        "chrome_shard",
        vertices=8,
    )
    # Bright white-silver specular central ridge running toward +X point
    spike(
        "needle_ridge",
        (0.28, -0.22, 0.02),
        0.15,
        0.015,
        2.02,
        (1.0, 0.0, 0.0),
        "chrome_hot",
        vertices=6,
    )
    # Razor-bright chrome tip glinting at +X
    blob(
        "needle_tip",
        (1.08, -0.14, 0.0),
        (0.24, 0.06, 0.055),
        "chrome_hot",
        seed=22.2,
        wobble=0.0,
        subdivisions=2,
    )

    return render_sprite("bullet_enemy_needle")


def build_bullet_enemy_big():
    """34x34 slow pulsing coolant-green orb with dark biomech ribs and bright core."""
    reset_scene()

    # Outer coolant-green containment sphere
    blob(
        "big_coolant_base",
        (0.0, 0.06, 0.0),
        (1.20, 1.04, 1.20),
        "coolant_shell",
        seed=31.1,
        wobble=0.05,
        subdivisions=4,
    )
    # 6 pulsing peripheral coolant blisters around the orb
    for idx in range(6):
        ang = idx * math.tau / 6.0 + 0.26
        lx = math.cos(ang) * 0.74
        lz = math.sin(ang) * 0.74
        blob(
            f"big_coolant_lobe_{idx}",
            (lx, 0.04 if idx % 2 == 0 else -0.04, lz),
            (0.54, 0.46, 0.54),
            "coolant_shell" if idx % 2 == 0 else "coolant_cage",
            seed=32.0 + idx * 2.1,
            wobble=0.05,
            subdivisions=3,
        )

    # Dark chrome containment bands hugging the outer rim
    cage_paths = [
        [(-1.02, -0.44, 0.42), (-0.44, -0.96, 0.68), (0.38, -0.92, 0.70), (0.96, -0.46, 0.42)],
        [(-1.00, -0.44, -0.42), (-0.40, -0.96, -0.68), (0.42, -0.92, -0.68), (0.98, -0.44, -0.38)],
        [(-0.76, -0.78, -0.72), (-0.98, -0.68, 0.0), (-0.74, -0.76, 0.72)],
        [(0.78, -0.76, -0.70), (1.00, -0.66, 0.0), (0.76, -0.76, 0.70)],
    ]
    for idx, pts in enumerate(cage_paths):
        tube(f"big_coolant_band_{idx}", pts, 0.09, "socket", cyclic=False)

    # Recessed dark socket collar around the pulsing coolant core
    torus_ring(
        "big_core_collar",
        (0.0, -0.72, 0.0),
        0.74,
        0.13,
        (0.0, -1.0, 0.0),
        "socket",
        major_seg=28,
        minor_seg=10,
    )
    # Pressurized pulsing coolant-green mid-core
    blob(
        "big_core_pulse",
        (0.0, -0.64, 0.0),
        (0.68, 0.48, 0.68),
        "coolant_pulse",
        seed=38.1,
        wobble=0.04,
        subdivisions=3,
    )
    # Incandescent pale mint-white nucleus
    blob(
        "big_core_hot",
        (0.04, -0.92, 0.04),
        (0.42, 0.28, 0.42),
        "coolant_core",
        seed=39.2,
        wobble=0.02,
        subdivisions=3,
    )
    # 4 glowing amber-gold pressure rivet studs orbiting the containment ring
    for idx, deg in enumerate((40, 130, 220, 310)):
        ang = math.radians(deg)
        nx = math.cos(ang) * 0.86
        nz = math.sin(ang) * 0.86
        blob(
            f"big_stud_{idx}",
            (nx, -0.66, nz),
            (0.15, 0.13, 0.15),
            "amber_stud",
            seed=41.0 + idx * 1.7,
            wobble=0.01,
            subdivisions=2,
        )

    return render_sprite("bullet_enemy_big")


def build_bullet_enemy_curve():
    """14x14 small steam-white droplet facing +X."""
    reset_scene()

    # Dark outer rim torus for crisp contrast on saturated backgrounds
    torus_ring(
        "curve_rim",
        (0.0, 0.12, 0.0),
        0.82,
        0.13,
        (0.0, -1.0, 0.0),
        "socket",
        major_seg=24,
        minor_seg=10,
    )
    # Compact glossy steam-white droplet body
    blob(
        "curve_body",
        (0.04, 0.0, 0.0),
        (0.92, 0.82, 0.86),
        "steam_body",
        seed=51.1,
        wobble=0.03,
        subdivisions=4,
    )
    # Short aerodynamic steam droplet tail on -X
    spike(
        "curve_tail",
        (-0.56, 0.02, 0.0),
        0.44,
        0.11,
        0.56,
        (-1.0, 0.0, 0.0),
        "steam_body",
        vertices=12,
    )
    # Bright pure-white steam nucleus
    blob(
        "curve_core",
        (0.08, -0.62, 0.02),
        (0.50, 0.30, 0.48),
        "steam_core",
        seed=52.2,
        wobble=0.01,
        subdivisions=3,
    )

    return render_sprite("bullet_enemy_curve")


# ---------------------------------------------------------------------------
# Contact sheet (1x and 3x on a Level 5 background crop)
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


def _load_level5_bg_crop(width, height):
    """Load and composite a real Level 5 background crop (assets/level5/track/s05_hive_forge)."""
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

    l3.draw_text(canvas, 24, 16, "LEVEL 5 HIVE FORGE BULLETS - 1X AND 3X ON L5 BG", cs["label_color"], scale=2)

    panel_x0, panel_y0 = 20, 48
    panel_w, panel_h = w - 40, h - 66
    bg_crop = _load_level5_bg_crop(panel_w, panel_h)
    canvas[panel_y0:panel_y0 + panel_h, panel_x0:panel_x0 + panel_w] = bg_crop

    # Outer frame border
    canvas[panel_y0:panel_y0 + 2, panel_x0:panel_x0 + panel_w] = cs["frame_border"]
    canvas[panel_y0 + panel_h - 2:panel_y0 + panel_h, panel_x0:panel_x0 + panel_w] = cs["frame_border"]
    canvas[panel_y0:panel_y0 + panel_h, panel_x0:panel_x0 + 2] = cs["frame_border"]
    canvas[panel_y0:panel_y0 + panel_h, panel_x0 + panel_w - 2:panel_x0 + panel_w] = cs["frame_border"]

    col_w = panel_w // len(BULLET_ORDER)
    scale_big = cs["scale_large"]

    # Semi-transparent dark header strip inside panel for crisp column labels
    header_strip = np.zeros((28, panel_w - 4, 4), dtype=np.uint8)
    header_strip[:, :] = cs["header_strip"]
    canvas[panel_y0 + 2:panel_y0 + 30, panel_x0 + 2:panel_x0 + panel_w - 2] = _composite_over(
        canvas[panel_y0 + 2:panel_y0 + 30, panel_x0 + 2:panel_x0 + panel_w - 2],
        header_strip,
    )

    for idx, key in enumerate(BULLET_ORDER):
        sprite = RENDER_CACHE[key]
        sh, sw = sprite.shape[:2]
        cx0 = panel_x0 + idx * col_w
        if idx > 0:
            canvas[panel_y0 + 2:panel_y0 + panel_h - 2, cx0:cx0 + 1] = cs["frame_border"]

        short_name = key.replace("bullet_enemy_", "").upper()
        l3.draw_text(canvas, cx0 + 10, panel_y0 + 11, f"{short_name} {sw}X{sh}", cs["label_color"], scale=1)

        # 3x preview centered in upper zone over the Level 5 background crop
        bw, bh = sw * scale_big, sh * scale_big
        bx = cx0 + (col_w - bw) // 2
        by = panel_y0 + 44 + (136 - bh) // 2
        l3.alpha_blit(canvas, sprite, bx, by, scale=scale_big)
        l3.draw_text(canvas, cx0 + 10, panel_y0 + 186, "3X", cs["sub_label_color"], scale=1)

        # 1x preview centered in lower zone directly over the Level 5 background crop
        ox = cx0 + (col_w - sw) // 2
        oy = panel_y0 + 210 + (68 - sh) // 2
        l3.alpha_blit(canvas, sprite, ox, oy, scale=1)
        l3.draw_text(canvas, cx0 + 10, panel_y0 + 270, "1X", cs["sub_label_color"], scale=1)

    out_path = os.path.join(OUT_DIR, CONTACT_SHEET_NAME + ".png")
    l3.write_png(out_path, canvas)
    print(f"level5 bullets rendered {CONTACT_SHEET_NAME} ({w}x{h}) -> {out_path}", flush=True)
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
    for fn in BUILDERS.values():
        fn()
    build_contact_sheet()


if __name__ == "__main__":
    main()
