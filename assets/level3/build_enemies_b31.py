"""Procedural Blender blood-level enemy sprites for Level 3 batch b31 (ART-L3E3).

Imports shared palette, geometry, lighting, PNG I/O, downsampling, outline,
and contact-sheet helpers from assets/level3/build_enemies.py (read-only).

Renders two organic/biomech blood-level enemies (side view facing +X, matching
enemy_sniper and existing Level 3 enemies so SkinnedSprite flip_h faces them
left in-game; transparent RGBA 8-bit PNGs with wet highlights, crimson/bile-amber
accents, and dark outlines for readability over red backgrounds):
  - enemy_bile_spitter.png   (56x48) -> assets/level3/ and assets/level1/extras/
  - enemy_platelet_mine.png  (40x40) -> assets/level3/ and assets/level1/extras/
  - enemies_b31_contact.png  (both at 1x and 3x) -> assets/level3/

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level3/build_enemies_b31.py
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

if os.environ.get("LEVEL3_OUT"):
    OUT_DIR = os.environ["LEVEL3_OUT"]
    EXTRAS_DIR = os.environ.get("LEVEL1_EXTRAS_OUT") or os.path.join(OUT_DIR, "extras")
else:
    OUT_DIR = SCRIPT_DIR
    EXTRAS_DIR = os.environ.get("LEVEL1_EXTRAS_OUT") or os.path.abspath(
        os.path.join(SCRIPT_DIR, "..", "level1", "extras")
    )

SEED = 3131

ASSETS = {
    "enemy_bile_spitter": {"kind": "sprite", "size": (56, 48)},
    "enemy_platelet_mine": {"kind": "sprite", "size": (40, 40)},
}

CONTACT_SHEET_NAME = "enemies_b31_contact"

STYLE = copy.deepcopy(l3.STYLE)
STYLE["seed"] = SEED
STYLE["palette"].update({
    "bile_sac_outer": (0.86, 0.44, 0.08, 1.0),
    "bile_sac_rim": (0.62, 0.14, 0.09, 1.0),
    "platelet_pale": (0.96, 0.72, 0.77, 1.0),
    "platelet_mid": (0.84, 0.44, 0.53, 1.0),
    "platelet_deep": (0.48, 0.12, 0.20, 1.0),
    "platelet_spike": (0.98, 0.80, 0.84, 1.0),
    "core_pulse": (0.96, 0.012, 0.020, 1.0),
    "core_hot": (1.00, 0.14, 0.05, 1.0),
})
STYLE["materials"].update({
    "bile_membrane": {
        "color": "bile_sac_outer",
        "accent": "bile_sac_rim",
        "roughness": 0.07,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.03,
        "subsurface": 0.28,
        "noise_scale": 6.5,
        "emission": 0.32,
        "emission_color": "bile_amber",
        "alpha": 0.56,
        "transmission": 0.35,
    },
    "platelet_wet": {
        "color": "platelet_pale",
        "accent": "platelet_mid",
        "roughness": 0.11,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.04,
        "subsurface": 0.24,
        "noise_scale": 7.0,
        "emission": 0.08,
        "emission_color": "platelet_pale",
    },
    "platelet_rose": {
        "color": "platelet_mid",
        "accent": "platelet_deep",
        "roughness": 0.14,
        "metallic": 0.0,
        "coat": 0.95,
        "coat_roughness": 0.05,
        "subsurface": 0.18,
        "noise_scale": 6.0,
        "emission": 0.04,
        "emission_color": "platelet_mid",
    },
    "platelet_spike": {
        "color": "platelet_spike",
        "accent": "platelet_mid",
        "roughness": 0.16,
        "metallic": 0.04,
        "coat": 0.90,
        "coat_roughness": 0.06,
        "subsurface": 0.12,
        "noise_scale": 8.5,
        "emission": 0.14,
        "emission_color": "platelet_spike",
    },
    "core_pulse": {
        "color": "core_pulse",
        "accent": "crimson_bright",
        "roughness": 0.08,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.03,
        "subsurface": 0.20,
        "noise_scale": 5.5,
        "emission": 1.65,
        "emission_color": "core_pulse",
    },
    "core_hot": {
        "color": "core_hot",
        "accent": "core_pulse",
        "roughness": 0.06,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.02,
        "subsurface": 0.10,
        "noise_scale": 4.5,
        "emission": 2.2,
        "emission_color": "core_hot",
    },
})
STYLE["camera"]["margin"] = 1.16
STYLE["contact_sheet"].update({
    "width": 720,
    "height": 380,
    "scale_large": 3,
})

MATS = {}
RENDER_CACHE = {}


def reset_scene():
    MATS.clear()
    return l3.reset_scene()


def mat(key):
    if key in MATS:
        return MATS[key]
    spec = STYLE["materials"][key]
    pal = STYLE["palette"]
    m = bpy.data.materials.new("l3b31_" + key)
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
    if "alpha" in spec and "Alpha" in bsdf.inputs:
        bsdf.inputs["Alpha"].default_value = spec["alpha"]
    if "transmission" in spec and "Transmission Weight" in bsdf.inputs:
        bsdf.inputs["Transmission Weight"].default_value = spec["transmission"]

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


def blob(name, loc, scale, material, seed=0.0, wobble=0.08, subdivisions=3, rot=(0.0, 0.0, 0.0)):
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
    arr = l3.apply_dark_outline(arr)

    out_path = os.path.join(OUT_DIR, name + ".png")
    l3.write_png(out_path, arr)
    extras_path = os.path.join(EXTRAS_DIR, name + ".png")
    l3.write_png(extras_path, arr)
    RENDER_CACHE[name] = arr
    print(
        f"level3 b31 rendered {name} ({arr.shape[1]}x{arr.shape[0]}) -> {out_path} & {extras_path}",
        flush=True,
    )
    return arr


# ---------------------------------------------------------------------------
# Enemy Builders (side view facing +X, matching enemy_sniper & Level 3 enemies)
# ---------------------------------------------------------------------------

def build_enemy_bile_spitter():
    """56x48 swollen translucent bile sac with amber inner glow and puckered mouth (+X)."""
    reset_scene()

    # Rear opaque flesh backing behind the translucent sac so silhouette stays solid
    blob(
        "spitter_backing",
        (-0.26, 0.42, 0.04),
        (0.92, 0.48, 0.86),
        "deep_flesh",
        seed=1.4,
        wobble=0.06,
        subdivisions=3,
    )

    # Glowing amber bile reservoir suspended inside the sac
    blob(
        "spitter_bile_core",
        (-0.24, -0.02, 0.04),
        (0.62, 0.50, 0.58),
        "bile_glow",
        seed=2.8,
        wobble=0.05,
        subdivisions=3,
    )
    blob(
        "spitter_bile_hotspot",
        (-0.20, -0.22, 0.12),
        (0.36, 0.32, 0.34),
        "bile_hot",
        seed=3.9,
        wobble=0.04,
        subdivisions=3,
    )
    # Smaller internal glowing bile bubbles visible through the translucent membrane
    for idx, (bx, by, bz, br) in enumerate([
        (-0.62, -0.30, 0.30, 0.16),
        (-0.54, -0.32, -0.34, 0.18),
        (0.14, -0.36, -0.26, 0.17),
        (0.08, -0.34, 0.38, 0.15),
    ]):
        blob(
            f"spitter_bubble_{idx}",
            (bx, by, bz),
            (br, br * 0.85, br),
            "bile_hot" if idx % 2 == 0 else "bile_glow",
            seed=10.0 + idx * 1.7,
            wobble=0.04,
            subdivisions=2,
        )

    # Swollen translucent outer bile sac wrapping the glowing interior
    blob(
        "spitter_sac",
        (-0.22, -0.04, 0.04),
        (1.04, 0.82, 0.96),
        "bile_membrane",
        seed=5.2,
        wobble=0.07,
        subdivisions=4,
    )

    # Wet crimson muscular dorsal/ventral tissue bands framing the swollen sac
    blob(
        "spitter_dorsal_crest",
        (-0.14, 0.02, 0.82),
        (0.76, 0.56, 0.34),
        "wet_crimson",
        seed=7.1,
        wobble=0.07,
        subdivisions=3,
        rot=(0.0, -0.18, 0.0),
    )
    blob(
        "spitter_ventral_keel",
        (-0.18, 0.04, -0.78),
        (0.72, 0.52, 0.32),
        "deep_flesh",
        seed=8.4,
        wobble=0.07,
        subdivisions=3,
        rot=(0.0, 0.16, 0.0),
    )
    # Forward muscular collar narrowing into the puckered spitting mouth
    blob(
        "spitter_collar",
        (0.68, -0.02, 0.02),
        (0.46, 0.50, 0.54),
        "glossy_crimson",
        seed=9.3,
        wobble=0.06,
        subdivisions=3,
    )

    # Trailing organic tendrils at -X (reinforces +X orientation)
    tendrils = [
        [(-0.98, 0.04, 0.38), (-1.28, 0.02, 0.48), (-1.48, 0.0, 0.34)],
        [(-1.04, -0.02, 0.02), (-1.34, -0.04, -0.04), (-1.54, -0.02, -0.14)],
        [(-0.94, 0.04, -0.36), (-1.22, 0.02, -0.50), (-1.42, 0.0, -0.40)],
    ]
    for idx, pts in enumerate(tendrils):
        tube(f"spitter_tendril_{idx}", pts, 0.08 - idx * 0.008, "deep_flesh")

    # Dark branching veins hugging the front (-Y) surface of the translucent sac
    vein_paths = [
        [(-0.96, -0.52, 0.24), (-0.36, -0.84, 0.44), (0.34, -0.72, 0.40), (0.82, -0.46, 0.22)],
        [(-0.92, -0.58, -0.18), (-0.28, -0.86, -0.08), (0.36, -0.76, -0.04), (0.86, -0.46, -0.04)],
        [(-0.82, -0.58, -0.54), (-0.18, -0.80, -0.52), (0.42, -0.66, -0.38), (0.80, -0.44, -0.24)],
        [(-0.28, -0.84, -0.08), (-0.06, -0.80, 0.48), (0.14, -0.58, 0.84)],
    ]
    for idx, pts in enumerate(vein_paths):
        tube(f"spitter_vein_{idx}", pts, 0.056 if idx < 3 else 0.044, "vein")

    # Puckered sphincter mouth at +X (angled slightly toward -Y so orifice reads clearly)
    mouth_dir = Vector((0.76, -0.65, -0.02)).normalized()
    mouth_center = Vector((1.16, -0.10, 0.02))
    torus_ring(
        "spitter_mouth_outer",
        mouth_center,
        0.34,
        0.13,
        mouth_dir,
        "glossy_crimson",
        major_seg=28,
        minor_seg=12,
    )
    torus_ring(
        "spitter_mouth_crease",
        mouth_center + mouth_dir * 0.05,
        0.24,
        0.07,
        mouth_dir,
        "vein",
        major_seg=24,
        minor_seg=10,
    )
    # Dark recessed throat behind the puckered lip
    blob(
        "spitter_gullet",
        mouth_center - mouth_dir * 0.05,
        (0.24, 0.26, 0.28),
        "gullet",
        wobble=0.0,
        subdivisions=2,
    )

    # 7 radial puckered fleshy folds around the mouth lip
    up_ref = Vector((0.0, 0.0, 1.0))
    u_axis = mouth_dir.cross(up_ref).normalized()
    v_axis = u_axis.cross(mouth_dir).normalized()
    num_folds = 7
    for i in range(num_folds):
        ang = i * math.tau / num_folds + 0.18
        radial = u_axis * math.cos(ang) + v_axis * math.sin(ang)
        f_pos = mouth_center + radial * 0.30 + mouth_dir * 0.12
        blob(
            f"spitter_pucker_{i}",
            f_pos,
            (0.14, 0.13, 0.14),
            "wet_crimson" if i % 2 == 0 else "deep_flesh",
            seed=20.0 + i * 2.1,
            wobble=0.05,
            subdivisions=2,
        )

    # Poised glowing bile droplet glistening at the puckered mouth
    blob(
        "spitter_droplet",
        mouth_center + mouth_dir * 0.18,
        (0.14, 0.13, 0.14),
        "bile_hot",
        seed=33.0,
        wobble=0.03,
        subdivisions=3,
    )

    # Sensory bile-amber eye-spot cluster above the collar
    blob("spitter_eye_main", (0.58, -0.44, 0.42), (0.11, 0.09, 0.10), "bile_hot", wobble=0.02, subdivisions=2)
    blob("spitter_eye_sub", (0.38, -0.48, 0.50), (0.075, 0.06, 0.07), "bile_glow", wobble=0.02, subdivisions=2)

    return render_sprite("enemy_bile_spitter")


def build_enemy_platelet_mine():
    """40x40 spiky pale-pink platelet cluster with a pulsing red core."""
    reset_scene()

    # Dark fleshy backing sphere so the mine has a solid dense heart
    blob(
        "platelet_backing",
        (0.0, 0.22, 0.0),
        (0.84, 0.52, 0.84),
        "deep_flesh",
        seed=41.0,
        wobble=0.06,
        subdivisions=3,
    )

    # Pulsing red core visible right at the center (-Y face)
    torus_ring(
        "platelet_core_socket",
        (0.0, -0.44, 0.0),
        0.46,
        0.11,
        (0.0, -1.0, 0.0),
        "vein",
        major_seg=24,
        minor_seg=10,
    )
    blob(
        "platelet_core_outer",
        (0.0, -0.34, 0.0),
        (0.42, 0.36, 0.42),
        "core_pulse",
        seed=42.5,
        wobble=0.05,
        subdivisions=3,
    )
    blob(
        "platelet_core_inner",
        (0.04, -0.60, 0.05),
        (0.15, 0.13, 0.15),
        "core_hot",
        seed=43.8,
        wobble=0.03,
        subdivisions=3,
    )

    # 6 clustered pale-pink organic platelet lobes framing the pulsing core
    lobe_specs = [
        # (angle_deg, dist, rx, ry, rz, mat_key)
        (18, 0.72, 0.46, 0.42, 0.42, "platelet_wet"),
        (78, 0.70, 0.44, 0.40, 0.46, "platelet_rose"),
        (138, 0.74, 0.48, 0.42, 0.44, "platelet_wet"),
        (198, 0.70, 0.45, 0.40, 0.42, "platelet_rose"),
        (258, 0.72, 0.46, 0.42, 0.45, "platelet_wet"),
        (318, 0.70, 0.44, 0.40, 0.43, "platelet_rose"),
    ]
    for idx, (deg, dist, rx, ry, rz, mk) in enumerate(lobe_specs):
        ang = math.radians(deg)
        lx = math.cos(ang) * dist
        lz = math.sin(ang) * dist
        ly = -0.10 if idx % 2 == 0 else 0.04
        blob(
            f"platelet_lobe_{idx}",
            (lx, ly, lz),
            (rx, ry, rz),
            mk,
            seed=50.0 + idx * 3.1,
            wobble=0.09,
            subdivisions=3,
        )
        # Dark vein tether linking each platelet lobe into the central socket
        tube(
            f"platelet_vein_{idx}",
            [
                (math.cos(ang) * 0.42, -0.44, math.sin(ang) * 0.42),
                (math.cos(ang) * 0.68, -0.40, math.sin(ang) * 0.68),
                (math.cos(ang) * 0.92, -0.22, math.sin(ang) * 0.92),
            ],
            0.052,
            "vein",
        )

    # 8 primary radial pale-pink mine spikes around the perimeter for unmistakable spiky silhouette
    primary_angles = [10, 56, 102, 148, 192, 238, 284, 330]
    for idx, deg in enumerate(primary_angles):
        ang = math.radians(deg)
        dx, dz = math.cos(ang), math.sin(ang)
        length = 0.78 if idx % 2 == 0 else 0.68
        base_r = 0.20 if idx % 2 == 0 else 0.17
        center_dist = 1.00 + length * 0.24
        pos = (dx * center_dist, -0.04 if idx % 2 == 0 else 0.04, dz * center_dist)
        spike(
            f"platelet_spike_{idx}",
            pos,
            base_r,
            0.018,
            length,
            (dx, -0.08 if idx % 2 == 0 else 0.06, dz),
            "platelet_spike",
            vertices=10,
        )
        # Small dark crimson collar at each spike base for blood-level contrast
        torus_ring(
            f"platelet_spike_collar_{idx}",
            (dx * 0.96, -0.04 if idx % 2 == 0 else 0.04, dz * 0.96),
            base_r * 0.92,
            0.048,
            (dx, 0.0, dz),
            "deep_flesh",
            major_seg=16,
            minor_seg=8,
        )

    # 4 secondary diagonal barbs angled slightly toward camera for depth
    for idx, deg in enumerate([34, 124, 214, 304]):
        ang = math.radians(deg)
        dx, dz = math.cos(ang), math.sin(ang)
        spike(
            f"platelet_barb_{idx}",
            (dx * 0.92, -0.34, dz * 0.92),
            0.13,
            0.015,
            0.48,
            (dx * 0.88, -0.45, dz * 0.88),
            "platelet_wet",
            vertices=8,
        )

    # Tiny glowing crimson-amber warning nodules nestled between lobes
    for idx, deg in enumerate([48, 168, 288]):
        ang = math.radians(deg)
        blob(
            f"platelet_nodule_{idx}",
            (math.cos(ang) * 0.64, -0.42, math.sin(ang) * 0.64),
            (0.11, 0.10, 0.11),
            "bile_glow",
            seed=70.0 + idx * 1.9,
            wobble=0.03,
            subdivisions=2,
        )

    return render_sprite("enemy_platelet_mine")


# ---------------------------------------------------------------------------
# Contact sheet (both enemies at 1x and 3x over blood-red and dark swatches)
# ---------------------------------------------------------------------------

def build_contact_sheet():
    cs = STYLE["contact_sheet"]
    w, h = cs["width"], cs["height"]
    canvas = np.zeros((h, w, 4), dtype=np.uint8)
    canvas[:, :] = cs["bg_dark"]

    l3.draw_text(canvas, 28, 18, "LEVEL 3 BLOOD ENEMIES B31 - 1X AND 3X", cs["label_color"], scale=2)

    order = ("enemy_bile_spitter", "enemy_platelet_mine")
    col_w = (w - 56) // 2
    scale_big = cs["scale_large"]

    for idx, key in enumerate(order):
        sprite = RENDER_CACHE[key]
        sh, sw = sprite.shape[:2]
        x0 = 28 + idx * col_w
        panel_w = col_w - 16
        panel_y0, panel_y1 = 52, h - 22
        canvas[panel_y0:panel_y1, x0:x0 + panel_w] = cs["bg_red"]
        canvas[panel_y0:panel_y0 + 2, x0:x0 + panel_w] = cs["frame_border"]
        canvas[panel_y1 - 2:panel_y1, x0:x0 + panel_w] = cs["frame_border"]
        canvas[panel_y0:panel_y1, x0:x0 + 2] = cs["frame_border"]
        canvas[panel_y0:panel_y1, x0 + panel_w - 2:x0 + panel_w] = cs["frame_border"]

        short_name = key.replace("enemy_", "").replace("_", " ").upper()
        l3.draw_text(canvas, x0 + 12, panel_y0 + 12, f"{short_name} {sw}X{sh}", cs["label_color"], scale=1)

        bw, bh = sw * scale_big, sh * scale_big
        bx = x0 + (panel_w - bw) // 2
        by = panel_y0 + 34 + (186 - bh) // 2
        l3.alpha_blit(canvas, sprite, bx, by, scale=scale_big)
        l3.draw_text(canvas, x0 + 12, panel_y0 + 210, "3X", cs["sub_label_color"], scale=1)

        sx0 = x0 + 12
        sx1 = x0 + panel_w - 12
        sy0 = panel_y0 + 226
        sy1 = panel_y1 - 12
        mid_x = (sx0 + sx1) // 2
        canvas[sy0:sy1, sx0:mid_x] = cs["bg_dark"]
        canvas[sy0:sy1, mid_x:sx1] = cs["bg_red"]
        ox = x0 + (panel_w - sw) // 2
        oy = sy0 + ((sy1 - sy0) - sh) // 2
        l3.alpha_blit(canvas, sprite, ox, oy, scale=1)
        l3.draw_text(canvas, sx0 + 4, sy0 + 4, "1X", cs["sub_label_color"], scale=1)

    out_path = os.path.join(OUT_DIR, CONTACT_SHEET_NAME + ".png")
    l3.write_png(out_path, canvas)
    print(f"level3 b31 rendered {CONTACT_SHEET_NAME} ({w}x{h}) -> {out_path}", flush=True)
    return canvas


BUILDERS = {
    "enemy_bile_spitter": build_enemy_bile_spitter,
    "enemy_platelet_mine": build_enemy_platelet_mine,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    os.makedirs(EXTRAS_DIR, exist_ok=True)
    for name, fn in BUILDERS.items():
        fn()
    build_contact_sheet()


if __name__ == "__main__":
    main()
