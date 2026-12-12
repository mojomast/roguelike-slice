"""Procedural Level 2 hard-surface pixel B14 assets and 4-sprite contact sheet.

Builds:
  - assets/level2/enemy_shieldbearer.png (96x64, facing +X): stubby armored
    gunship holding a big curved cyan energy shield across its front (+X),
    matching enemy_sniper's facing.
  - assets/level2/pickup_medal.png (32x32): shiny gold pixel-art medal/coin
    with a crisp 5-pointed star, readable at small size.
  - assets/level2/b14_contact.png: review contact sheet showing all four
    assets (Level 1 neon + Level 2 hard-surface pixel) at zoomed and 1x scales.

Imports helpers from assets/level2/build.py (and its hardsurface_pixel module)
without modifying them.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level2/build_b14.py
"""
import importlib.util
import math
import os
import time

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
L1_EXTRAS_DIR = os.path.join(REPO_ROOT, "assets", "level1", "extras")
L1_SHIELDBEARER_PATH = os.path.join(L1_EXTRAS_DIR, "enemy_shieldbearer.png")
L1_MEDAL_PATH = os.path.join(L1_EXTRAS_DIR, "pickup_medal.png")


def _load_level2_build():
    """Load assets/level2/build.py under a non-colliding module name."""
    path = os.path.join(HERE, "build.py")
    spec = importlib.util.spec_from_file_location("level2_build", path)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


level2_build = _load_level2_build()
hs = level2_build.hs

OUT_DIR = os.environ.get("LEVEL2_OUT", HERE)
level2_build.OUT_DIR = OUT_DIR
hs.OUT_DIR = OUT_DIR

SEED = 2014
SHIELDBEARER_NAME = "enemy_shieldbearer"
SHIELDBEARER_SIZE = (96, 64)
MEDAL_NAME = "pickup_medal"
MEDAL_SIZE = (32, 32)
MEDAL_PIXEL_SCALE = 0.5  # 16x16 upscaled 2x to 32x32 so the star reads cleanly

CONTACT_NAME = "b14_contact"
CONTACT_SIZE = (960, 560)
SHB_ZOOM = 3
MEDAL_ZOOM = 4

# Local gold and shield material specs (not mutating shared palette files)
EXTRA_MATERIALS = {
    "gold_outline": {"rgb": (0.28, 0.14, 0.02), "metallic": 0.72, "roughness": 0.36, "emission": 0.15},
    "gold_dark": {"rgb": (0.62, 0.38, 0.05), "metallic": 0.85, "roughness": 0.28, "emission": 0.45},
    "gold": {"rgb": (0.96, 0.72, 0.10), "metallic": 0.80, "roughness": 0.22, "emission": 1.15},
    "gold_bright": {"rgb": (1.00, 0.90, 0.34), "metallic": 0.35, "roughness": 0.18, "emission": 2.40},
    "gold_shine": {"rgb": (1.00, 0.98, 0.82), "metallic": 0.05, "roughness": 0.14, "emission": 4.20},
    "shield_cyan": {"rgb": (0.10, 0.82, 1.00), "metallic": 0.10, "roughness": 0.15, "emission": 2.80},
    "shield_hot": {"rgb": (0.76, 0.96, 1.00), "metallic": 0.05, "roughness": 0.12, "emission": 4.80},
}

# Geometry constants
SHIELD_ARC_CENTER_X = 0.78
SHIELD_OUTER_RX = 1.82
SHIELD_OUTER_RZ = 1.98
SHIELD_INNER_RX = 1.18
SHIELD_INNER_RZ = 1.56
SHIELD_ANGLE_SPAN = 1.24


def _extra_material(slot):
    name = "b14_" + slot
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    spec = EXTRA_MATERIALS[slot]
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    rgb = spec["rgb"]
    bsdf.inputs["Base Color"].default_value = (*rgb, 1.0)
    bsdf.inputs["Metallic"].default_value = spec["metallic"]
    bsdf.inputs["Roughness"].default_value = spec["roughness"]
    if spec["emission"]:
        bsdf.inputs["Emission Color"].default_value = (*rgb, 1.0)
        bsdf.inputs["Emission Strength"].default_value = spec["emission"]
    return mat


def _set_extra_mat(obj, slot):
    mat = _extra_material(slot)
    obj.data.materials.clear()
    obj.data.materials.append(mat)
    return obj


def _arc_points(cx, cz, rx, rz, ang_start, ang_end, steps=16):
    return [
        (
            cx + math.cos(ang_start + (ang_end - ang_start) * i / (steps - 1)) * rx,
            cz + math.sin(ang_start + (ang_end - ang_start) * i / (steps - 1)) * rz,
        )
        for i in range(steps)
    ]


def _star_points(cx, cz, outer_r, inner_r, points=5, start_angle=math.pi * 0.5):
    verts = []
    for i in range(points * 2):
        ang = start_angle + i * math.pi / points
        rad = outer_r if i % 2 == 0 else inner_r
        verts.append((cx + math.cos(ang) * rad, cz + math.sin(ang) * rad))
    return verts


def load_png_rgba(path):
    """Load a PNG as a float32 (H, W, 4) array in [0, 1] via Blender."""
    img = bpy.data.images.load(path, check_existing=False)
    arr = np.empty(len(img.pixels), dtype=np.float32)
    img.pixels.foreach_get(arr)
    arr = arr.reshape((img.size[1], img.size[0], 4)).copy()
    bpy.data.images.remove(img)
    return arr


def build_enemy_shieldbearer():
    """96x64 hard-surface pixel stubby gunship holding a big curved energy shield on +X."""
    hs.reset_scene()

    # Compact stubby armored gunship hull (left-of-center)
    hull = [
        (-2.30, 0.72),
        (-1.68, 1.24),
        (-0.18, 1.28),
        (0.68, 0.80),
        (0.88, 0.36),
        (0.88, -0.36),
        (0.68, -0.80),
        (-0.18, -1.28),
        (-1.68, -1.24),
        (-2.30, -0.72),
    ]
    hs.prism("shb_hull", hull, 1.04, 0.0, "gunmetal", 0.075)

    # Heavy red armor shoulder plates and forward emitter arms holding the shield
    for sign, tag in ((1.0, "top"), (-1.0, "bot")):
        shoulder = [
            (-1.82, sign * 0.78),
            (-1.10, sign * 1.48),
            (0.28, sign * 1.56),
            (0.95, sign * 1.24),
            (0.55, sign * 0.86),
            (-1.25, sign * 0.78),
        ]
        if sign < 0:
            shoulder = list(reversed(shoulder))
        hs.prism(f"shb_shoulder_{tag}", shoulder, 0.44, -0.44, "enemy", 0.05)

        # Emitter arm clamping the top/bottom tips of the energy shield
        hs.box(
            f"shb_arm_{tag}",
            (1.06, -0.26, sign * 1.48),
            (0.92, 0.46, 0.34),
            "steel",
            rot=(0.0, -sign * 0.16, 0.0),
            bevel=0.03,
        )
        # Glowing projector head at the shield anchor
        proj = hs.sphere(
            f"shb_emitter_{tag}",
            (1.42, -0.44, sign * 1.52),
            (0.28, 0.24, 0.28),
            "glass",
            10,
            6,
        )
        _set_extra_mat(proj, "shield_hot")

        # Stubby forward cannon tucked behind the shield
        hs.cylinder(
            f"shb_gun_{tag}",
            (0.96, -0.18, sign * 0.52),
            0.16,
            0.76,
            "outline",
            "X",
            10,
            0.02,
        )
        hs.cylinder(
            f"shb_gun_tip_{tag}",
            (1.30, -0.18, sign * 0.52),
            0.12,
            0.18,
            "enemy",
            "X",
            8,
            0.01,
        )

    # Central cockpit visor & armor rib on the stubby fuselage
    hs.box("shb_cockpit_frame", (-0.42, -0.54, 0.0), (1.42, 0.22, 0.92), "steel", bevel=0.04)
    hs.box("shb_cockpit_slit", (-0.18, -0.66, 0.0), (0.86, 0.12, 0.38), "enemy_hot", bevel=0.015)
    hs.box("shb_aft_rib", (-1.52, -0.54, 0.0), (0.34, 0.24, 1.65), "light", bevel=0.03)

    # Twin rear thrusters at -X
    for sign, tag in ((1.0, "top"), (-1.0, "bot")):
        z_t = sign * 0.48
        hs.cylinder(f"shb_thruster_{tag}", (-2.38, 0.0, z_t), 0.30, 0.46, "dark", "X", 10, 0.025)
        hs.cylinder(
            f"shb_thruster_glow_{tag}", (-2.60, -0.02, z_t), 0.18, 0.12, "accent", "X", 10, 0.01
        )

    # BIG curved energy shield arcing across the FRONT (+X)
    outer_arc = _arc_points(
        SHIELD_ARC_CENTER_X,
        0.0,
        SHIELD_OUTER_RX,
        SHIELD_OUTER_RZ,
        -SHIELD_ANGLE_SPAN,
        SHIELD_ANGLE_SPAN,
        steps=16,
    )
    inner_arc = _arc_points(
        SHIELD_ARC_CENTER_X - 0.06,
        0.0,
        SHIELD_INNER_RX,
        SHIELD_INNER_RZ,
        SHIELD_ANGLE_SPAN,
        -SHIELD_ANGLE_SPAN,
        steps=16,
    )
    shield_body = hs.prism("shb_shield_body", outer_arc + inner_arc, 0.56, -0.22, "glass", 0.04)
    _set_extra_mat(shield_body, "shield_cyan")

    # Bright leading-edge crest along the outer curve of the shield
    lead_outer = _arc_points(
        SHIELD_ARC_CENTER_X + 0.04,
        0.0,
        SHIELD_OUTER_RX + 0.04,
        SHIELD_OUTER_RZ + 0.02,
        -1.02,
        1.02,
        steps=14,
    )
    lead_inner = _arc_points(
        SHIELD_ARC_CENTER_X + 0.02,
        0.0,
        SHIELD_OUTER_RX - 0.26,
        SHIELD_OUTER_RZ - 0.20,
        1.02,
        -1.02,
        steps=14,
    )
    shield_crest = hs.prism("shb_shield_crest", lead_outer + lead_inner, 0.28, -0.52, "star", 0.02)
    _set_extra_mat(shield_crest, "shield_hot")

    # Subtle steel/energy reinforcement ribs along the curved shield
    for ang in (-0.62, 0.0, 0.62):
        rx = SHIELD_ARC_CENTER_X + math.cos(ang) * 1.48
        rz = math.sin(ang) * 1.72
        hs.box(
            f"shb_shield_rib_{ang:.2f}",
            (rx, -0.56, rz),
            (0.46, 0.14, 0.16),
            "light",
            rot=(0.0, -ang, 0.0),
            bevel=0.015,
        )

    width, height = SHIELDBEARER_SIZE
    bpy.context.view_layer.update()
    hs.ortho_side_camera(width, height)
    hs.add_lights(hs.object_bounds_center())
    arr = hs.render_scene(width, height)
    level2_build.finish_asset(SHIELDBEARER_NAME, arr)
    return arr


def build_pickup_medal():
    """32x32 hard-surface pixel shiny gold medal/coin with a crisp 5-pointed star."""
    hs.reset_scene()

    # Dark bronze-gold outer outline disc for crisp silhouette against space
    outer_disc = hs.cylinder("medal_outline", (0.0, 0.12, 0.0), 1.46, 0.34, "outline", "Y", 24, 0.03)
    _set_extra_mat(outer_disc, "gold_outline")

    # Raised metallic gold rim ring
    gold_rim = hs.cylinder("medal_rim", (0.0, -0.02, 0.0), 1.30, 0.36, "steel", "Y", 24, 0.04)
    _set_extra_mat(gold_rim, "gold")

    # Recessed warm amber-gold inner face so the star pops with high contrast
    inner_face = hs.cylinder("medal_face", (0.0, -0.18, 0.0), 1.00, 0.20, "dark", "Y", 20, 0.02)
    _set_extra_mat(inner_face, "gold_dark")

    # Bold raised 5-pointed gold star centered on the medal
    star_verts = _star_points(0.0, 0.0, 0.84, 0.38, points=5)
    star_obj = hs.prism("medal_star", star_verts, 0.26, -0.34, "hot", 0.02)
    _set_extra_mat(star_obj, "gold_bright")

    # Bright white-gold star center glint
    star_core = hs.prism("medal_star_core", _star_points(0.0, 0.0, 0.38, 0.19, points=5), 0.16, -0.46, "hot", 0.01)
    _set_extra_mat(star_core, "gold_shine")

    # Upper-left metallic rim shine glint
    gleam_outer = _arc_points(0.0, 0.0, 1.28, 1.28, 1.92, 2.74, steps=10)
    gleam_inner = _arc_points(0.0, 0.0, 1.04, 1.04, 2.74, 1.92, steps=10)
    gleam = hs.prism("medal_gleam", gleam_outer + gleam_inner, 0.18, -0.32, "hot", 0.01)
    _set_extra_mat(gleam, "gold_shine")

    width, height = MEDAL_SIZE
    bpy.context.view_layer.update()
    hs.ortho_side_camera(width, height)
    hs.add_lights(hs.object_bounds_center())

    prev_scale = hs.STYLE["render"]["pixel_scale"]
    hs.STYLE["render"]["pixel_scale"] = MEDAL_PIXEL_SCALE
    try:
        arr = hs.render_scene(width, height)
    finally:
        hs.STYLE["render"]["pixel_scale"] = prev_scale

    level2_build.finish_asset(MEDAL_NAME, arr)
    return arr


def build_b14_contact(l2_shb, l2_medal):
    """Contact sheet comparing all four B14 sprites (Level 1 neon vs Level 2 pixel)."""
    for label, path in (
        ("Level 1 shieldbearer", L1_SHIELDBEARER_PATH),
        ("Level 1 medal", L1_MEDAL_PATH),
    ):
        if not os.path.isfile(path):
            raise FileNotFoundError(f"missing {label} PNG for contact sheet: {path}")

    l1_shb = load_png_rgba(L1_SHIELDBEARER_PATH)
    l1_medal = load_png_rgba(L1_MEDAL_PATH)

    cw, ch = CONTACT_SIZE
    canvas = np.zeros((ch, cw, 4), dtype=np.float32)
    bg_rgb = hs.color("sheet")
    canvas[:, :, 0] = bg_rgb[0]
    canvas[:, :, 1] = bg_rgb[1]
    canvas[:, :, 2] = bg_rgb[2]
    canvas[:, :, 3] = 1.0
    for y in range(0, ch, 16):
        canvas[y:y + 1, :, :3] *= 0.80

    # Two side-by-side dark review panels (Left = Level 1 neon, Right = Level 2 pixel)
    panel_w, panel_h = 444, 508
    left_x, right_x, panel_y = 24, 492, 26
    hs.fill_rect(canvas, left_x, panel_y, panel_w, panel_h, (0.04, 0.03, 0.08, 0.92))
    hs.fill_rect(canvas, right_x, panel_y, panel_w, panel_h, (0.07, 0.08, 0.11, 0.92))

    # Top accent stripes identifying each style panel
    hs.fill_rect(canvas, left_x, panel_y + panel_h - 6, panel_w, 6, (0.0, 0.92, 1.0, 1.0))
    hs.fill_rect(canvas, right_x, panel_y + panel_h - 6, panel_w, 6, (0.85, 0.22, 0.18, 1.0))

    # Center vertical divider and horizontal row divider
    hs.fill_rect(canvas, cw // 2 - 2, panel_y, 4, panel_h, (0.25, 0.28, 0.36, 0.90))
    hs.fill_rect(canvas, left_x + 16, 224, panel_w - 32, 2, (0.20, 0.22, 0.30, 0.80))
    hs.fill_rect(canvas, right_x + 16, 224, panel_w - 32, 2, (0.20, 0.22, 0.30, 0.80))

    sw, sh = SHIELDBEARER_SIZE
    szw, szh = sw * SHB_ZOOM, sh * SHB_ZOOM
    mw, mh = MEDAL_SIZE
    mzw, mzh = mw * MEDAL_ZOOM, mh * MEDAL_ZOOM

    for px, shb_arr, medal_arr in ((left_x, l1_shb, l1_medal), (right_x, l2_shb, l2_medal)):
        # Top half: enemy_shieldbearer at 3x zoomed and 1x native
        hs.paste(canvas, hs.resize_nearest(shb_arr, szw, szh), px + (panel_w - szw) // 2, 316)
        hs.paste(canvas, shb_arr, px + (panel_w - sw) // 2, 240)
        # Bottom half: pickup_medal at 4x zoomed and 1x native side by side
        hs.paste(canvas, hs.resize_nearest(medal_arr, mzw, mzh), px + 116, 62)
        hs.paste(canvas, medal_arr, px + 292, 110)

    level2_build.finish_asset(CONTACT_NAME, canvas)
    return canvas


def main():
    t0 = time.monotonic()
    os.makedirs(OUT_DIR, exist_ok=True)
    print("level2 building", SHIELDBEARER_NAME, flush=True)
    l2_shb = build_enemy_shieldbearer()
    print("level2 building", MEDAL_NAME, flush=True)
    l2_medal = build_pickup_medal()
    print("level2 building", CONTACT_NAME, flush=True)
    build_b14_contact(l2_shb, l2_medal)
    elapsed = time.monotonic() - t0
    print(f"level2 b14 complete in {elapsed:.2f}s", flush=True)


if __name__ == "__main__":
    main()
