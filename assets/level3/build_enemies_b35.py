"""Procedural Blender blood-level enemy sprites for Level 3 batch b35 (ART-L3E5).

Imports shared palette, geometry, lighting, PNG I/O, downsampling, outline,
and contact-sheet helpers from assets/level3/build_enemies.py (read-only).

Renders two organic/biomech blood-level enemies (side view facing +X, matching
enemy_sniper and existing Level 3 enemies so SkinnedSprite flip_h faces them
left in-game; transparent RGBA 8-bit PNGs with wet crimson/bile-amber look
and dark outlines for readability over red backgrounds):
  - enemy_sickle_cell.png    (48x40) -> assets/level3/ and assets/level1/extras/
  - enemy_parasite.png       (24x20) -> assets/level3/ and assets/level1/extras/
  - enemies_b35_contact.png  (both at 1x and 3x) -> assets/level3/

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level3/build_enemies_b35.py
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

SEED = 3535

ASSETS = {
    "enemy_sickle_cell": {"kind": "sprite", "size": (48, 40)},
    "enemy_parasite": {"kind": "sprite", "size": (24, 20)},
}

CONTACT_SHEET_NAME = "enemies_b35_contact"

STYLE = copy.deepcopy(l3.STYLE)
STYLE["seed"] = SEED
STYLE["palette"].update({
    "sickle_deep": (0.34, 0.015, 0.032, 1.0),
    "sickle_rich": (0.56, 0.032, 0.055, 1.0),
    "sickle_rim": (0.98, 0.24, 0.30, 1.0),
    "sickle_rim_hot": (1.00, 0.58, 0.62, 1.0),
    "sickle_core": (0.045, 0.005, 0.018, 1.0),
    "sickle_core_edge": (0.14, 0.012, 0.045, 1.0),
    "parasite_pale": (0.96, 0.88, 0.80, 1.0),
    "parasite_mid": (0.82, 0.66, 0.62, 1.0),
    "parasite_belly": (0.64, 0.42, 0.44, 1.0),
    "parasite_hook": (0.98, 0.92, 0.76, 1.0),
})
STYLE["materials"].update({
    "sickle_body": {
        "color": "sickle_rich",
        "accent": "sickle_deep",
        "roughness": 0.10,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.03,
        "subsurface": 0.22,
        "noise_scale": 7.0,
        "emission": 0.06,
        "emission_color": "sickle_rich",
    },
    "sickle_rim": {
        "color": "sickle_rim",
        "accent": "sickle_rim_hot",
        "roughness": 0.06,
        "metallic": 0.02,
        "coat": 1.0,
        "coat_roughness": 0.02,
        "subsurface": 0.25,
        "noise_scale": 6.0,
        "emission": 0.42,
        "emission_color": "sickle_rim",
    },
    "sickle_core": {
        "color": "sickle_core",
        "accent": "sickle_core_edge",
        "roughness": 0.14,
        "metallic": 0.05,
        "coat": 0.90,
        "coat_roughness": 0.06,
        "subsurface": 0.02,
        "noise_scale": 8.0,
        "emission": 0.0,
        "emission_color": "sickle_core",
    },
    "parasite_pale": {
        "color": "parasite_pale",
        "accent": "parasite_mid",
        "roughness": 0.11,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.04,
        "subsurface": 0.28,
        "noise_scale": 8.5,
        "emission": 0.14,
        "emission_color": "parasite_pale",
    },
    "parasite_ridge": {
        "color": "parasite_mid",
        "accent": "parasite_belly",
        "roughness": 0.15,
        "metallic": 0.0,
        "coat": 0.95,
        "coat_roughness": 0.05,
        "subsurface": 0.18,
        "noise_scale": 7.5,
        "emission": 0.05,
        "emission_color": "parasite_mid",
    },
    "parasite_hook": {
        "color": "parasite_hook",
        "accent": "tooth_root",
        "roughness": 0.16,
        "metallic": 0.08,
        "coat": 0.95,
        "coat_roughness": 0.05,
        "subsurface": 0.08,
        "noise_scale": 9.0,
        "emission": 0.16,
        "emission_color": "parasite_hook",
    },
})
STYLE["camera"]["margin"] = 1.16
STYLE["contact_sheet"].update({
    "width": 720,
    "height": 380,
    "scale_large": 3,
})

# Data-driven geometry parameters
SICKLE_ARC_POINTS = [
    # (x, y, z, radius) — crescent blade sweeping from upper horn (-X, +Z)
    # around convex leading arc (+X) to lower horn (-X, -Z)
    (-0.78, 0.02, 0.98, 0.09),
    (-0.22, -0.02, 0.92, 0.28),
    (0.38, -0.04, 0.56, 0.44),
    (0.62, -0.05, 0.00, 0.50),
    (0.38, -0.04, -0.56, 0.44),
    (-0.22, -0.02, -0.92, 0.28),
    (-0.78, 0.02, -0.98, 0.09),
]

SICKLE_RIM_POINTS = [
    # Glossy bright-crimson outer rim hugging the convex leading edge (-Y front)
    (-0.64, -0.18, 0.96, 0.06),
    (-0.04, -0.30, 0.98, 0.12),
    (0.58, -0.36, 0.64, 0.155),
    (0.86, -0.38, 0.00, 0.165),
    (0.58, -0.36, -0.64, 0.155),
    (-0.04, -0.30, -0.98, 0.12),
    (-0.64, -0.18, -0.96, 0.06),
]

SICKLE_VEIN_PATHS = [
    [(0.24, -0.38, 0.18), (0.32, -0.36, 0.48), (0.04, -0.26, 0.78), (-0.42, -0.14, 0.90)],
    [(0.24, -0.38, -0.18), (0.32, -0.36, -0.48), (0.04, -0.26, -0.78), (-0.42, -0.14, -0.90)],
]

PARASITE_SPINE_POINTS = [
    # (x, y, z, radius) — wriggling S-curve from tail (-X) to hooked head (+X)
    (-1.05, 0.04, -0.36, 0.08),
    (-0.74, 0.02, -0.56, 0.17),
    (-0.34, -0.02, -0.20, 0.26),
    (0.06, -0.04, 0.34, 0.31),
    (0.50, -0.04, 0.48, 0.34),
    (0.86, -0.02, 0.22, 0.32),
    (0.96, -0.02, -0.18, 0.22),
]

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
    m = bpy.data.materials.new("l3b35_" + key)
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


def tapered_tube(name, points_with_radius, material, bevel_res=5, resolution_u=8):
    """Build a smooth Bezier curve with per-control-point radius and rounded caps."""
    curve = bpy.data.curves.new(name, "CURVE")
    curve.dimensions = "3D"
    curve.resolution_u = resolution_u
    curve.bevel_depth = 1.0
    curve.bevel_resolution = bevel_res
    curve.use_fill_caps = True
    spline = curve.splines.new("BEZIER")
    spline.bezier_points.add(len(points_with_radius) - 1)
    for bp, (x, y, z, r) in zip(spline.bezier_points, points_with_radius):
        bp.co = (x, y, z)
        bp.radius = r
        bp.handle_left_type = "AUTO"
        bp.handle_right_type = "AUTO"
    obj = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(obj)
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
        f"level3 b35 rendered {name} ({arr.shape[1]}x{arr.shape[0]}) -> {out_path} & {extras_path}",
        flush=True,
    )
    return arr


# ---------------------------------------------------------------------------
# Enemy Builders (side view facing +X, matching enemy_sniper & Level 3 enemies)
# ---------------------------------------------------------------------------

def build_enemy_sickle_cell():
    """48x40 deep-red crescent-shaped cell with a glossy rim and a dark core."""
    reset_scene()

    # Main deep-red crescent body
    tapered_tube("sickle_body_arc", SICKLE_ARC_POINTS, "sickle_body", bevel_res=6, resolution_u=10)

    # Sharp tapered sickle horn tips at upper and lower -X extremes
    spike(
        "sickle_horn_top",
        (-0.88, 0.01, 0.99),
        0.10,
        0.015,
        0.34,
        (-0.88, 0.0, 0.24),
        "sickle_body",
        vertices=10,
    )
    spike(
        "sickle_horn_bot",
        (-0.88, 0.01, -0.99),
        0.10,
        0.015,
        0.34,
        (-0.88, 0.0, -0.24),
        "sickle_body",
        vertices=10,
    )

    # Glossy bright-crimson outer rim tracing the convex leading arc
    tapered_tube("sickle_glossy_rim", SICKLE_RIM_POINTS, "sickle_rim", bevel_res=5, resolution_u=10)

    # Inner concave fleshy lip framing the dark core recess
    torus_ring(
        "sickle_core_socket",
        (0.28, -0.34, 0.0),
        0.34,
        0.095,
        (-0.18, -0.98, 0.0),
        "deep_flesh",
        major_seg=28,
        minor_seg=10,
    )

    # Dark recessed core nestled in the thick central curve of the crescent
    blob(
        "sickle_dark_core",
        (0.26, -0.44, 0.0),
        (0.32, 0.24, 0.38),
        "sickle_core",
        seed=11.0,
        wobble=0.05,
        subdivisions=3,
    )

    # Subtle pulsing bile-amber organelle speck at the rim of the dark core
    blob(
        "sickle_core_spark",
        (0.36, -0.56, 0.06),
        (0.065, 0.05, 0.065),
        "bile_glow",
        seed=14.2,
        wobble=0.02,
        subdivisions=2,
    )

    # Dark organic veins branching from the core socket toward both sickle horns
    for idx, pts in enumerate(SICKLE_VEIN_PATHS):
        tube(f"sickle_vein_{idx}", pts, 0.048, "vein")

    # Subtle organic fleshy ridges along the upper and lower crescent shoulders
    blob("sickle_shoulder_top", (0.28, -0.20, 0.56), (0.24, 0.20, 0.22), "wet_crimson", seed=17.0, wobble=0.06, subdivisions=2)
    blob("sickle_shoulder_bot", (0.28, -0.20, -0.56), (0.24, 0.20, 0.22), "wet_crimson", seed=19.0, wobble=0.06, subdivisions=2)

    return render_sprite("enemy_sickle_cell")


def build_enemy_parasite():
    """24x20 tiny pale wriggling parasite with a hooked head."""
    reset_scene()

    # Main wriggling pale S-curved body tapering from tail (-X) to hooked head (+X)
    tapered_tube("parasite_body", PARASITE_SPINE_POINTS, "parasite_pale", bevel_res=5, resolution_u=10)

    # Subtle segmented fleshy rings along the wriggling body for read at 1x and 3x
    ring_specs = [
        ((-0.56, -0.02, -0.44), 0.19, (0.78, 0.0, 0.62)),
        ((-0.14, -0.04, 0.08), 0.27, (0.62, 0.0, 0.78)),
        ((0.28, -0.05, 0.44), 0.31, (0.94, 0.0, 0.34)),
    ]
    for idx, (pos, rad, direction) in enumerate(ring_specs):
        torus_ring(
            f"parasite_seg_{idx}",
            pos,
            rad,
            0.055,
            direction,
            "parasite_ridge",
            major_seg=20,
            minor_seg=8,
        )

    # Plump hooked head bulb at +X curving downward into the hook
    blob(
        "parasite_head_bulb",
        (0.76, -0.04, 0.28),
        (0.36, 0.30, 0.32),
        "parasite_pale",
        seed=23.0,
        wobble=0.05,
        subdivisions=3,
    )

    # Crimson sucker collar where the hooked mouth curves downward
    torus_ring(
        "parasite_collar",
        (0.92, -0.04, -0.04),
        0.22,
        0.065,
        (0.24, -0.15, -0.96),
        "wet_crimson",
        major_seg=20,
        minor_seg=8,
    )

    # Prominent curved chitin/ivory hook extending forward-downward from the head
    spike(
        "parasite_hook_main",
        (0.96, -0.04, -0.34),
        0.18,
        0.022,
        0.58,
        (-0.28, -0.05, -0.96),
        "parasite_hook",
        vertices=10,
    )
    # Secondary small upper barb on the head crest
    spike(
        "parasite_hook_barb",
        (0.94, -0.04, 0.46),
        0.10,
        0.018,
        0.34,
        (0.84, -0.05, 0.54),
        "parasite_hook",
        vertices=8,
    )

    # Glowing bile-amber eye-spot on the head so it pops at 24x20
    blob(
        "parasite_eye",
        (0.72, -0.32, 0.36),
        (0.12, 0.10, 0.12),
        "bile_hot",
        seed=29.0,
        wobble=0.02,
        subdivisions=2,
    )

    # Fine dark dorsal vein running along the pale spine
    tube(
        "parasite_dorsal_vein",
        [(-0.70, -0.18, -0.46), (-0.28, -0.26, -0.10), (0.14, -0.30, 0.36), (0.56, -0.28, 0.42)],
        0.048,
        "vein",
    )

    # Whip tail tip at -X
    spike(
        "parasite_tail_tip",
        (-1.14, 0.04, -0.26),
        0.085,
        0.015,
        0.28,
        (-0.82, 0.0, 0.57),
        "parasite_pale",
        vertices=8,
    )

    return render_sprite("enemy_parasite")


# ---------------------------------------------------------------------------
# Contact sheet (both enemies at 1x and 3x over blood-red and dark swatches)
# ---------------------------------------------------------------------------

def build_contact_sheet():
    cs = STYLE["contact_sheet"]
    w, h = cs["width"], cs["height"]
    canvas = np.zeros((h, w, 4), dtype=np.uint8)
    canvas[:, :] = cs["bg_dark"]

    l3.draw_text(canvas, 28, 18, "LEVEL 3 BLOOD ENEMIES B35 - 1X AND 3X", cs["label_color"], scale=2)

    order = ("enemy_sickle_cell", "enemy_parasite")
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
    print(f"level3 b35 rendered {CONTACT_SHEET_NAME} ({w}x{h}) -> {out_path}", flush=True)
    return canvas


BUILDERS = {
    "enemy_sickle_cell": build_enemy_sickle_cell,
    "enemy_parasite": build_enemy_parasite,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    os.makedirs(EXTRAS_DIR, exist_ok=True)
    for name, fn in BUILDERS.items():
        fn()
    build_contact_sheet()


if __name__ == "__main__":
    main()
