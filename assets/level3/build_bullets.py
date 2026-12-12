"""Procedural Blender blood-level enemy bullet sprites for Level 3 (ART-L3BUL).

Imports shared blood-level palette, geometry, lighting, PNG I/O, downsampling,
outline, and contact-sheet helpers from assets/level3/build_enemies.py (read-only).

Renders five high-readability enemy bullet sprites (side view facing +X,
transparent 8-bit RGBA PNGs with bright hot cores, wet highlights, and dark
outline rings so they stay unmistakable against red Level 3 backgrounds):
  - bullet_enemy_round.png   (18x18) glossy blood droplet orb with hot pale core
  - bullet_enemy_violet.png  (16x16) smaller bile-amber droplet
  - bullet_enemy_needle.png  (28x9)  bone-white shard pointing right
  - bullet_enemy_big.png     (34x34) slow pulsing clot orb
  - bullet_enemy_curve.png   (14x14) small plasma droplet
  - bullets_contact.png      (all five at 1x and 3x on a Level 3 background crop)

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level3/build_bullets.py
"""
import copy
import math
import os
import sys
import tempfile

import bpy
import numpy as np
from mathutils import Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

import build_enemies as l3  # noqa: E402

OUT_DIR = os.environ.get("LEVEL3_OUT") or SCRIPT_DIR

SEED = 3307

ASSETS = {
    "bullet_enemy_round": {"kind": "sprite", "size": (18, 18), "margin": 1.24},
    "bullet_enemy_violet": {"kind": "sprite", "size": (16, 16), "margin": 1.36},
    "bullet_enemy_needle": {"kind": "sprite", "size": (28, 9), "margin": 1.32},
    "bullet_enemy_big": {"kind": "sprite", "size": (34, 34), "margin": 1.18},
    "bullet_enemy_curve": {"kind": "sprite", "size": (14, 14), "margin": 1.44},
}

CONTACT_SHEET_NAME = "bullets_contact"

STYLE = copy.deepcopy(l3.STYLE)
STYLE["seed"] = SEED
STYLE["palette"].update({
    # Glossy arterial blood-droplet tones (brighter/warmer than red backgrounds)
    "drop_rim": (0.44, 0.020, 0.075, 1.0),
    "drop_mid": (1.00, 0.24, 0.30, 1.0),
    "drop_hot": (1.00, 0.72, 0.68, 1.0),
    "core_pale": (1.00, 0.97, 0.90, 1.0),
    # Bile-amber droplet highlights
    "bile_rim": (0.64, 0.30, 0.012, 1.0),
    "bile_core": (1.00, 0.98, 0.62, 1.0),
    # Bone-white shard tones
    "bone_white": (0.98, 0.96, 0.88, 1.0),
    "bone_hot": (1.00, 1.00, 0.96, 1.0),
    "bone_shade": (0.72, 0.62, 0.50, 1.0),
    "marrow_dark": (0.34, 0.09, 0.11, 1.0),
    # Pulsing clot orb hot core tones
    "clot_pulse": (1.00, 0.44, 0.16, 1.0),
    "clot_core": (1.00, 0.94, 0.72, 1.0),
    # Small plasma droplet tones (high-contrast pale magenta/lavender-white)
    "plasma_rim": (0.72, 0.14, 0.58, 1.0),
    "plasma_mid": (1.00, 0.52, 0.86, 1.0),
    "plasma_hot": (1.00, 0.94, 1.00, 1.0),
})
STYLE["materials"].update({
    "drop_gloss": {
        "color": "drop_mid",
        "accent": "drop_rim",
        "roughness": 0.07,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.02,
        "subsurface": 0.24,
        "noise_scale": 6.5,
        "emission": 0.85,
        "emission_color": "drop_mid",
    },
    "drop_halo": {
        "color": "drop_hot",
        "accent": "drop_mid",
        "roughness": 0.06,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.02,
        "subsurface": 0.20,
        "noise_scale": 5.5,
        "emission": 2.4,
        "emission_color": "drop_hot",
    },
    "core_pale": {
        "color": "core_pale",
        "accent": "drop_hot",
        "roughness": 0.04,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.02,
        "subsurface": 0.05,
        "noise_scale": 4.0,
        "emission": 5.5,
        "emission_color": "core_pale",
    },
    "bile_body": {
        "color": "bile_amber",
        "accent": "bile_rim",
        "roughness": 0.08,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.03,
        "subsurface": 0.20,
        "noise_scale": 6.0,
        "emission": 1.9,
        "emission_color": "bile_amber",
    },
    "bile_core": {
        "color": "bile_core",
        "accent": "bile_hot",
        "roughness": 0.05,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.02,
        "subsurface": 0.08,
        "noise_scale": 4.5,
        "emission": 5.2,
        "emission_color": "bile_core",
    },
    "bone_body": {
        "color": "bone_white",
        "accent": "bone_shade",
        "roughness": 0.16,
        "metallic": 0.04,
        "coat": 0.85,
        "coat_roughness": 0.06,
        "subsurface": 0.06,
        "noise_scale": 9.0,
        "emission": 1.8,
        "emission_color": "bone_white",
    },
    "bone_edge": {
        "color": "bone_hot",
        "accent": "bone_white",
        "roughness": 0.08,
        "metallic": 0.05,
        "coat": 1.0,
        "coat_roughness": 0.03,
        "subsurface": 0.04,
        "noise_scale": 7.0,
        "emission": 4.4,
        "emission_color": "bone_hot",
    },
    "marrow_base": {
        "color": "marrow_dark",
        "accent": "vein_dark",
        "roughness": 0.22,
        "metallic": 0.0,
        "coat": 0.80,
        "coat_roughness": 0.08,
        "subsurface": 0.10,
        "noise_scale": 7.5,
        "emission": 0.25,
        "emission_color": "crimson_bright",
    },
    "clot_outer": {
        "color": "crimson_bright",
        "accent": "crimson_deep",
        "roughness": 0.10,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.04,
        "subsurface": 0.22,
        "noise_scale": 7.5,
        "emission": 0.55,
        "emission_color": "crimson_bright",
    },
    "clot_pulse": {
        "color": "clot_pulse",
        "accent": "crimson_bright",
        "roughness": 0.07,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.03,
        "subsurface": 0.16,
        "noise_scale": 5.5,
        "emission": 2.8,
        "emission_color": "clot_pulse",
    },
    "clot_core": {
        "color": "clot_core",
        "accent": "clot_pulse",
        "roughness": 0.04,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.02,
        "subsurface": 0.06,
        "noise_scale": 4.0,
        "emission": 5.4,
        "emission_color": "clot_core",
    },
    "plasma_body": {
        "color": "plasma_mid",
        "accent": "plasma_rim",
        "roughness": 0.07,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.02,
        "subsurface": 0.22,
        "noise_scale": 6.5,
        "emission": 2.2,
        "emission_color": "plasma_mid",
    },
    "plasma_core": {
        "color": "plasma_hot",
        "accent": "plasma_mid",
        "roughness": 0.04,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.02,
        "subsurface": 0.05,
        "noise_scale": 4.0,
        "emission": 5.4,
        "emission_color": "plasma_hot",
    },
})
STYLE["render"].update({
    "engine": "BLENDER_EEVEE_NEXT",
    "samples": 8,
    "supersample": 4,
})
STYLE["outline"].update({
    "enabled": True,
    "rgba": (12, 2, 6, 255),
    "alpha_threshold": 56,
    "interior_alpha_floor": 220,
})
STYLE["contact_sheet"].update({
    "width": 860,
    "height": 360,
    "scale_large": 3,
    "bg_crop_dir": os.path.join("track", "s01_vein_gate"),
    "bg_crop_offset": (420, 320),
})

MATS = {}
RENDER_CACHE = {}


def reset_scene():
    MATS.clear()
    scene = l3.reset_scene()
    if hasattr(scene, "eevee"):
        scene.eevee.taa_render_samples = STYLE["render"]["samples"]
    return scene


def mat(key):
    if key in MATS:
        return MATS[key]
    spec = STYLE["materials"][key]
    pal = STYLE["palette"]
    m = bpy.data.materials.new("l3bul_" + key)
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
        "wet_crimson",
        seed=seed + SEED * 0.01,
        wobble=wobble,
        subdivisions=subdivisions,
        rot=rot,
    )
    return _set_mat(obj, material)


def spike(name, loc, r1, r2, length, direction, material, vertices=12):
    obj = l3.spike(name, loc, r1, r2, length, direction, "wet_crimson", vertices=vertices)
    return _set_mat(obj, material)


def torus_ring(name, loc, major_r, minor_r, direction, material, major_seg=24, minor_seg=10):
    obj = l3.torus_ring(
        name, loc, major_r, minor_r, direction, "wet_crimson", major_seg=major_seg, minor_seg=minor_seg
    )
    return _set_mat(obj, material)


def tube(name, points, radius, material, cyclic=False, bevel_res=3):
    obj = l3.tube(name, points, radius, "wet_crimson", cyclic=cyclic, bevel_res=bevel_res)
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
    print(f"level3 bullets rendered {name} ({arr.shape[1]}x{arr.shape[0]}) -> {out_path}", flush=True)
    return arr


# ---------------------------------------------------------------------------
# Bullet Builders (all side view facing +X)
# ---------------------------------------------------------------------------

def build_bullet_enemy_round():
    """18x18 glossy blood droplet orb with a hot pale core and dark outline ring."""
    reset_scene()

    # Dark fleshy outline torus hugging the outer rim for rich depth inside the 1px border
    torus_ring(
        "round_dark_rim",
        (0.0, 0.12, 0.0),
        0.92,
        0.14,
        (0.0, -1.0, 0.0),
        "vein",
        major_seg=28,
        minor_seg=10,
    )
    # Glossy arterial blood droplet orb (slightly fuller toward +X)
    blob(
        "round_body",
        (0.02, 0.0, 0.0),
        (0.98, 0.88, 0.96),
        "drop_gloss",
        seed=1.1,
        wobble=0.03,
        subdivisions=4,
    )
    # Bright rose-warm inner halo ring facing the camera (-Y)
    blob(
        "round_halo",
        (0.04, -0.46, 0.0),
        (0.64, 0.44, 0.64),
        "drop_halo",
        seed=2.2,
        wobble=0.02,
        subdivisions=3,
    )
    # Hot pale incandescent core right at the center for maximum readability
    blob(
        "round_core",
        (0.05, -0.72, 0.02),
        (0.42, 0.28, 0.42),
        "core_pale",
        seed=3.3,
        wobble=0.01,
        subdivisions=3,
    )
    # Crisp upper-left wet specular bead
    blob(
        "round_glint",
        (-0.28, -0.82, 0.34),
        (0.14, 0.10, 0.12),
        "core_pale",
        seed=4.4,
        wobble=0.0,
        subdivisions=2,
    )

    return render_sprite("bullet_enemy_round")


def build_bullet_enemy_violet():
    """16x16 smaller bile-amber droplet facing +X."""
    reset_scene()

    # Dark chitinous/vein rim behind the amber bead for crisp separation
    torus_ring(
        "violet_rim",
        (0.02, 0.14, 0.0),
        0.84,
        0.13,
        (0.0, -1.0, 0.0),
        "vein",
        major_seg=24,
        minor_seg=10,
    )
    # Plump bulbous bile-amber droplet head (+X)
    blob(
        "violet_head",
        (0.12, 0.0, 0.0),
        (0.88, 0.82, 0.86),
        "bile_body",
        seed=11.1,
        wobble=0.04,
        subdivisions=4,
    )
    # Subtle viscous droplet tail trailing -X so it reads as a directional droplet
    spike(
        "violet_tail",
        (-0.62, 0.02, 0.0),
        0.48,
        0.12,
        0.72,
        (-1.0, 0.0, 0.0),
        "bile_body",
        vertices=14,
    )
    # Hot lemon-white bile core facing the camera
    blob(
        "violet_core",
        (0.16, -0.60, 0.02),
        (0.46, 0.32, 0.44),
        "bile_core",
        seed=12.2,
        wobble=0.02,
        subdivisions=3,
    )
    # Wet upper-left droplet specular dot
    blob(
        "violet_glint",
        (-0.14, -0.74, 0.28),
        (0.13, 0.09, 0.11),
        "bile_core",
        seed=13.3,
        wobble=0.0,
        subdivisions=2,
    )

    return render_sprite("bullet_enemy_violet")


def build_bullet_enemy_needle():
    """28x9 bone-white shard pointing right (+X)."""
    reset_scene()

    # Dark marrow root socket at -X tail (gives directionality & contrast)
    blob(
        "needle_marrow_root",
        (-1.06, 0.02, 0.0),
        (0.38, 0.26, 0.26),
        "marrow_base",
        seed=21.1,
        wobble=0.04,
        subdivisions=3,
    )
    # Rear notched bone spur flares at -X
    spike(
        "needle_barb_top",
        (-0.78, 0.0, 0.16),
        0.16,
        0.02,
        0.46,
        (-0.88, 0.0, 0.48),
        "bone_body",
        vertices=8,
    )
    spike(
        "needle_barb_bot",
        (-0.78, 0.0, -0.16),
        0.16,
        0.02,
        0.46,
        (-0.88, 0.0, -0.48),
        "bone_body",
        vertices=8,
    )
    # Main faceted bone-white shard body tapering sharply to +X tip
    spike(
        "needle_shaft",
        (0.16, 0.0, 0.0),
        0.30,
        0.025,
        2.36,
        (1.0, 0.0, 0.0),
        "bone_body",
        vertices=8,
    )
    # Hot bleached-white dorsal/central bone ridge running toward the +X point
    spike(
        "needle_ridge",
        (0.28, -0.22, 0.02),
        0.15,
        0.015,
        2.00,
        (1.0, 0.0, 0.0),
        "bone_edge",
        vertices=6,
    )
    # Razor-bright tip glinting at +X
    blob(
        "needle_tip",
        (1.06, -0.14, 0.0),
        (0.24, 0.06, 0.055),
        "bone_edge",
        seed=22.2,
        wobble=0.0,
        subdivisions=2,
    )

    return render_sprite("bullet_enemy_needle")


def build_bullet_enemy_big():
    """34x34 slow pulsing clot orb with dark veins and incandescent core."""
    reset_scene()

    # Swollen dark-rimmed outer clot sphere
    blob(
        "big_clot_base",
        (0.0, 0.06, 0.0),
        (1.22, 1.04, 1.22),
        "clot_outer",
        seed=31.1,
        wobble=0.07,
        subdivisions=4,
    )
    # 6 organic peripheral clot lobes for a heavy pulsing silhouette
    for idx in range(6):
        ang = idx * math.tau / 6.0 + 0.25
        lx = math.cos(ang) * 0.72
        lz = math.sin(ang) * 0.72
        blob(
            f"big_clot_lobe_{idx}",
            (lx, 0.04 if idx % 2 == 0 else -0.04, lz),
            (0.56, 0.48, 0.56),
            "clot_outer" if idx % 2 == 0 else "deep_flesh",
            seed=32.0 + idx * 2.3,
            wobble=0.08,
            subdivisions=3,
        )

    # Dark pulsing vein bands hugging the outer rim of the clot
    vein_paths = [
        [(-1.02, -0.44, 0.42), (-0.44, -0.96, 0.68), (0.38, -0.92, 0.70), (0.96, -0.46, 0.42)],
        [(-1.00, -0.44, -0.42), (-0.40, -0.96, -0.68), (0.42, -0.92, -0.68), (0.98, -0.44, -0.38)],
        [(-0.76, -0.78, -0.72), (-0.98, -0.68, 0.0), (-0.74, -0.76, 0.72)],
        [(0.78, -0.76, -0.70), (1.00, -0.66, 0.0), (0.76, -0.76, 0.70)],
    ]
    for idx, pts in enumerate(vein_paths):
        tube(f"big_clot_vein_{idx}", pts, 0.095, "vein", cyclic=False)

    # Recessed dark socket around the pulsing heart so the core pops sharply
    torus_ring(
        "big_core_collar",
        (0.0, -0.72, 0.0),
        0.74,
        0.13,
        (0.0, -1.0, 0.0),
        "vein",
        major_seg=28,
        minor_seg=10,
    )
    # Pressurized hot orange-rose pulsing mid-core
    blob(
        "big_core_pulse",
        (0.0, -0.64, 0.0),
        (0.68, 0.48, 0.68),
        "clot_pulse",
        seed=38.1,
        wobble=0.05,
        subdivisions=3,
    )
    # Incandescent pale cream-gold nucleus
    blob(
        "big_core_hot",
        (0.04, -0.92, 0.04),
        (0.42, 0.28, 0.42),
        "clot_core",
        seed=39.2,
        wobble=0.03,
        subdivisions=3,
    )
    # 4 small glowing bile-amber pressure nodules orbiting the clot
    for idx, deg in enumerate((38, 132, 224, 316)):
        ang = math.radians(deg)
        nx = math.cos(ang) * 0.86
        nz = math.sin(ang) * 0.86
        blob(
            f"big_nodule_{idx}",
            (nx, -0.66, nz),
            (0.16, 0.14, 0.16),
            "bile_hot",
            seed=41.0 + idx * 1.7,
            wobble=0.02,
            subdivisions=2,
        )

    return render_sprite("bullet_enemy_big")


def build_bullet_enemy_curve():
    """14x14 small plasma droplet with luminous magenta-white core."""
    reset_scene()

    # Compact dark-rimmed plasma droplet orb facing +X
    torus_ring(
        "curve_rim",
        (0.0, 0.12, 0.0),
        0.82,
        0.13,
        (0.0, -1.0, 0.0),
        "vein",
        major_seg=24,
        minor_seg=10,
    )
    blob(
        "curve_body",
        (0.04, 0.0, 0.0),
        (0.92, 0.82, 0.86),
        "plasma_body",
        seed=51.1,
        wobble=0.03,
        subdivisions=4,
    )
    # Short aerodynamic plasma tail on -X
    spike(
        "curve_tail",
        (-0.56, 0.02, 0.0),
        0.44,
        0.12,
        0.56,
        (-1.0, 0.0, 0.0),
        "plasma_body",
        vertices=12,
    )
    # Bright lavender-white plasma nucleus
    blob(
        "curve_core",
        (0.08, -0.62, 0.02),
        (0.48, 0.30, 0.46),
        "plasma_core",
        seed=52.2,
        wobble=0.01,
        subdivisions=3,
    )

    return render_sprite("bullet_enemy_curve")


# ---------------------------------------------------------------------------
# Contact sheet (1x and 3x on a Level 3 background crop)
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


def _load_level3_bg_crop(width, height):
    """Load and composite a real Level 3 background crop (s01_vein_gate)."""
    cs = STYLE["contact_sheet"]
    track_dir = os.path.join(SCRIPT_DIR, cs["bg_crop_dir"])
    sky_path = os.path.join(track_dir, "sky.png")
    if not os.path.isfile(sky_path):
        bg = np.zeros((height, width, 4), dtype=np.uint8)
        bg[:, :] = cs["bg_red"]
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

    l3.draw_text(canvas, 24, 16, "LEVEL 3 BLOOD BULLETS - 1X AND 3X ON L3 BG", cs["label_color"], scale=2)

    panel_x0, panel_y0 = 20, 48
    panel_w, panel_h = w - 40, h - 66
    bg_crop = _load_level3_bg_crop(panel_w, panel_h)
    canvas[panel_y0:panel_y0 + panel_h, panel_x0:panel_x0 + panel_w] = bg_crop

    # Outer frame border
    canvas[panel_y0:panel_y0 + 2, panel_x0:panel_x0 + panel_w] = cs["frame_border"]
    canvas[panel_y0 + panel_h - 2:panel_y0 + panel_h, panel_x0:panel_x0 + panel_w] = cs["frame_border"]
    canvas[panel_y0:panel_y0 + panel_h, panel_x0:panel_x0 + 2] = cs["frame_border"]
    canvas[panel_y0:panel_y0 + panel_h, panel_x0 + panel_w - 2:panel_x0 + panel_w] = cs["frame_border"]

    order = (
        "bullet_enemy_round",
        "bullet_enemy_violet",
        "bullet_enemy_needle",
        "bullet_enemy_big",
        "bullet_enemy_curve",
    )
    col_w = panel_w // len(order)
    scale_big = cs["scale_large"]

    # Semi-transparent dark header strip inside panel for crisp column labels
    header_strip = np.zeros((28, panel_w - 4, 4), dtype=np.uint8)
    header_strip[:, :] = (16, 4, 8, 185)
    canvas[panel_y0 + 2:panel_y0 + 30, panel_x0 + 2:panel_x0 + panel_w - 2] = _composite_over(
        canvas[panel_y0 + 2:panel_y0 + 30, panel_x0 + 2:panel_x0 + panel_w - 2],
        header_strip,
    )

    for idx, key in enumerate(order):
        sprite = RENDER_CACHE[key]
        sh, sw = sprite.shape[:2]
        cx0 = panel_x0 + idx * col_w
        if idx > 0:
            canvas[panel_y0 + 2:panel_y0 + panel_h - 2, cx0:cx0 + 1] = cs["frame_border"]

        short_name = key.replace("bullet_enemy_", "").upper()
        l3.draw_text(canvas, cx0 + 10, panel_y0 + 11, f"{short_name} {sw}X{sh}", cs["label_color"], scale=1)

        # 3x preview centered in upper zone over the Level 3 background crop
        bw, bh = sw * scale_big, sh * scale_big
        bx = cx0 + (col_w - bw) // 2
        by = panel_y0 + 44 + (136 - bh) // 2
        l3.alpha_blit(canvas, sprite, bx, by, scale=scale_big)
        l3.draw_text(canvas, cx0 + 10, panel_y0 + 186, "3X", cs["sub_label_color"], scale=1)

        # 1x preview centered in lower zone directly over the Level 3 background crop
        ox = cx0 + (col_w - sw) // 2
        oy = panel_y0 + 210 + (68 - sh) // 2
        l3.alpha_blit(canvas, sprite, ox, oy, scale=1)
        l3.draw_text(canvas, cx0 + 10, panel_y0 + 270, "1X", cs["sub_label_color"], scale=1)

    out_path = os.path.join(OUT_DIR, CONTACT_SHEET_NAME + ".png")
    l3.write_png(out_path, canvas)
    print(f"level3 bullets rendered {CONTACT_SHEET_NAME} ({w}x{h}) -> {out_path}", flush=True)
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
    for name, fn in BUILDERS.items():
        fn()
    build_contact_sheet()


if __name__ == "__main__":
    main()
