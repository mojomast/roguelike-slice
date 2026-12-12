"""Procedural Level 2 hard-surface pixel enemy_hornet (80x48) and side-by-side contact sheet.

Builds a wasp-like striker with a sharp forward stinger nose, swept-back
armored wings, glowing predator eye visor, and a segmented yellow-and-black
striped abdomen, facing right (+X) like enemy_lancer. Imports helpers from
assets/level2/build.py (and its hardsurface_pixel module) without modifying
them, and composites assets/level2/b19_contact.png comparing Level 1 (neon
synthwave) and Level 2 (hard-surface pixel) side by side at 1x and 3x.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level2/build_b19.py
"""
import importlib.util
import os
import time

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
LEVEL1_HORNET_PATH = os.path.join(
    REPO_ROOT, "assets", "level1", "extras", "enemy_hornet.png"
)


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

SEED = 2901
ASSET_NAME = "enemy_hornet"
ASSET_SIZE = (80, 48)
CONTACT_NAME = "b19_contact"
CONTACT_SIZE = (960, 420)
CONTACT_ZOOM = 3

# Geometry constants (no scattered magic numbers)
ABDOMEN_DEPTH = 0.80
THORAX_DEPTH = 0.86
WING_DEPTH = 0.28
STRIPE_SPECS = (
    # (x_center, width, height, material_slot)
    (-2.08, 0.34, 0.82, "hot"),
    (-1.46, 0.36, 1.12, "accent"),
    (-0.84, 0.34, 1.06, "hot"),
)
DARK_BAND_XS = (-1.78, -1.14, -0.54)


def load_png_rgba(path):
    """Load a PNG as a float32 (H, W, 4) array in [0, 1] via Blender."""
    img = bpy.data.images.load(path, check_existing=False)
    arr = np.empty(len(img.pixels), dtype=np.float32)
    img.pixels.foreach_get(arr)
    arr = arr.reshape((img.size[1], img.size[0], 4)).copy()
    bpy.data.images.remove(img)
    return arr


def build_enemy_hornet():
    """80x48 hard-surface pixel wasp-like striker facing right (+X)."""
    hs.reset_scene()

    # 1. Segmented, tapered wasp abdomen (aft, behind pinched waist)
    abdomen = [
        (-2.72, 0.0),
        (-2.32, 0.46),
        (-1.62, 0.66),
        (-0.86, 0.62),
        (-0.42, 0.34),
        (-0.42, -0.34),
        (-0.86, -0.62),
        (-1.62, -0.66),
        (-2.32, -0.46),
    ]
    hs.prism("hornet_abdomen", abdomen, ABDOMEN_DEPTH, 0.0, "dark", 0.05)

    # Bold alternating bright warning stripes and dark armor ribs on abdomen
    for idx, (sx, sw, sh, slot) in enumerate(STRIPE_SPECS):
        hs.box(
            f"hornet_stripe_{idx}",
            (sx, -0.16, 0.0),
            (sw, ABDOMEN_DEPTH + 0.16, sh),
            slot,
            bevel=0.025,
        )
    for idx, bx in enumerate(DARK_BAND_XS):
        hs.box(
            f"hornet_rib_{idx}",
            (bx, -0.20, 0.0),
            (0.24, ABDOMEN_DEPTH + 0.20, 1.02 if idx != 2 else 0.78),
            "outline",
            bevel=0.02,
        )

    # Rear micro-thruster vent at tail tip
    hs.cylinder("hornet_tail_nozzle", (-2.76, 0.0, 0.0), 0.24, 0.30, "gunmetal", "X", 10, 0.02)
    hs.cylinder("hornet_tail_core", (-2.90, -0.02, 0.0), 0.14, 0.10, "accent", "X", 8, 0.01)

    # 2. Compact armored thorax and pinched wasp waist
    thorax = [
        (-0.48, 0.34),
        (-0.10, 0.68),
        (0.72, 0.70),
        (1.28, 0.44),
        (1.28, -0.44),
        (0.72, -0.70),
        (-0.10, -0.68),
        (-0.48, -0.34),
    ]
    hs.prism("hornet_thorax", thorax, THORAX_DEPTH, 0.0, "gunmetal", 0.06)

    # Red enemy carapace armor over the thorax
    carapace = [
        (-0.28, 0.46),
        (0.08, 0.74),
        (0.86, 0.70),
        (1.18, 0.40),
        (0.84, 0.18),
        (-0.12, 0.18),
    ]
    hs.prism("hornet_carapace", carapace, 0.38, -0.34, "enemy", 0.04)

    # Ventral intake keel under thorax
    keel = [
        (-0.22, -0.34),
        (0.78, -0.34),
        (1.08, -0.52),
        (0.58, -0.74),
        (-0.12, -0.66),
    ]
    hs.prism("hornet_keel", keel, 0.36, -0.30, "steel", 0.03)

    # 3. Swept-back insectoid striker wings (upper and lower, balanced vertically)
    top_wing = [
        (0.46, 0.48),
        (-0.74, 1.54),
        (-1.82, 1.38),
        (-1.22, 0.80),
        (-0.34, 0.46),
    ]
    bot_wing = [
        (0.46, -0.48),
        (-0.34, -0.46),
        (-1.22, -0.80),
        (-1.82, -1.38),
        (-0.74, -1.54),
    ]
    hs.prism("hornet_top_wing", top_wing, WING_DEPTH, -0.24, "steel", 0.035)
    hs.prism("hornet_bot_wing", bot_wing, WING_DEPTH, -0.24, "steel", 0.035)

    # Wing leading-edge bright steel blades & enemy red root collars
    hs.box(
        "hornet_wing_edge_t",
        (-0.40, -0.38, 1.06),
        (1.42, 0.14, 0.20),
        "light",
        rot=(0.0, -0.56, 0.0),
        bevel=0.015,
    )
    hs.box(
        "hornet_wing_edge_b",
        (-0.40, -0.38, -1.06),
        (1.42, 0.14, 0.20),
        "light",
        rot=(0.0, 0.56, 0.0),
        bevel=0.015,
    )
    hs.box("hornet_wing_mount_t", (0.14, -0.42, 0.58), (0.60, 0.24, 0.26), "enemy", bevel=0.02)
    hs.box("hornet_wing_mount_b", (0.14, -0.42, -0.58), (0.60, 0.24, 0.26), "enemy", bevel=0.02)

    # 4. Armored hornet head, glowing compound eye visor, and mandible guards
    head = [
        (1.06, 0.50),
        (1.78, 0.38),
        (2.14, 0.18),
        (2.14, -0.18),
        (1.78, -0.38),
        (1.06, -0.50),
    ]
    hs.prism("hornet_head", head, 0.68, 0.0, "steel", 0.045)

    # Glowing predator compound eye visor
    hs.box("hornet_eye_frame", (1.42, -0.40, 0.18), (0.72, 0.18, 0.30), "outline", bevel=0.015)
    hs.box("hornet_eye_glow", (1.46, -0.46, 0.18), (0.54, 0.12, 0.18), "enemy_hot", bevel=0.01)
    hs.box("hornet_eye_core", (1.56, -0.50, 0.18), (0.26, 0.08, 0.10), "hot", bevel=0.006)

    # Mandible prongs flanking the stinger nose
    hs.box(
        "hornet_mandible_t",
        (2.08, -0.18, 0.24),
        (0.68, 0.22, 0.18),
        "enemy",
        rot=(0.0, 0.20, 0.0),
        bevel=0.015,
    )
    hs.box(
        "hornet_mandible_b",
        (2.08, -0.18, -0.24),
        (0.68, 0.22, 0.18),
        "enemy",
        rot=(0.0, -0.20, 0.0),
        bevel=0.015,
    )

    # 5. Chunky pixel-readable forward stinger nose (+X)
    hs.box("hornet_stinger_collar", (2.06, -0.14, 0.0), (0.38, 0.44, 0.48), "dark", bevel=0.02)
    hs.box("hornet_stinger_shaft", (2.56, -0.16, 0.0), (0.94, 0.32, 0.42), "light", bevel=0.015)
    hs.box("hornet_stinger_tip", (3.08, -0.14, 0.0), (0.62, 0.30, 0.40), "hot", bevel=0.015)

    width, height = ASSET_SIZE
    bpy.context.view_layer.update()
    hs.ortho_side_camera(width, height)
    hs.add_lights(hs.object_bounds_center())
    arr = hs.render_scene(width, height)
    level2_build.finish_asset(ASSET_NAME, arr)
    return arr


def build_b19_contact(level2_arr):
    """Side-by-side contact sheet comparing Level 1 neon and Level 2 hard-surface hornets at 1x and 3x."""
    if not os.path.isfile(LEVEL1_HORNET_PATH):
        raise FileNotFoundError(
            "missing Level 1 hornet PNG for contact sheet: " + LEVEL1_HORNET_PATH
        )
    level1_arr = load_png_rgba(LEVEL1_HORNET_PATH)

    cw, ch = CONTACT_SIZE
    canvas = np.zeros((ch, cw, 4), dtype=np.float32)
    bg_rgb = hs.color("sheet")
    canvas[:, :, 0] = bg_rgb[0]
    canvas[:, :, 1] = bg_rgb[1]
    canvas[:, :, 2] = bg_rgb[2]
    canvas[:, :, 3] = 1.0
    for y in range(0, ch, 16):
        canvas[y : y + 1, :, :3] *= 0.80

    # Two side-by-side dark review panels
    panel_w, panel_h = 444, 364
    left_x, right_x, panel_y = 24, 492, 28
    hs.fill_rect(canvas, left_x, panel_y, panel_w, panel_h, (0.04, 0.03, 0.08, 0.92))
    hs.fill_rect(canvas, right_x, panel_y, panel_w, panel_h, (0.07, 0.08, 0.11, 0.92))

    # Top accent stripes identifying each style panel
    hs.fill_rect(canvas, left_x, panel_y + panel_h - 6, panel_w, 6, (0.0, 0.92, 1.0, 1.0))
    hs.fill_rect(canvas, right_x, panel_y + panel_h - 6, panel_w, 6, (0.85, 0.22, 0.18, 1.0))

    # Center vertical divider
    hs.fill_rect(canvas, cw // 2 - 2, panel_y, 4, panel_h, (0.25, 0.28, 0.36, 0.90))

    sw, sh = ASSET_SIZE
    zw, zh = sw * CONTACT_ZOOM, sh * CONTACT_ZOOM

    # Left panel: Level 1 neon synthwave (3x zoomed on top, 1x below)
    hs.paste(canvas, hs.resize_nearest(level1_arr, zw, zh), left_x + (panel_w - zw) // 2, 184)
    hs.paste(canvas, level1_arr, left_x + (panel_w - sw) // 2, 68)

    # Right panel: Level 2 hard-surface pixel (3x zoomed on top, 1x below)
    hs.paste(canvas, hs.resize_nearest(level2_arr, zw, zh), right_x + (panel_w - zw) // 2, 184)
    hs.paste(canvas, level2_arr, right_x + (panel_w - sw) // 2, 68)

    level2_build.finish_asset(CONTACT_NAME, canvas)
    return canvas


def main():
    t0 = time.monotonic()
    os.makedirs(OUT_DIR, exist_ok=True)
    print("level2 building", ASSET_NAME, flush=True)
    level2_arr = build_enemy_hornet()
    print("level2 building", CONTACT_NAME, flush=True)
    build_b19_contact(level2_arr)
    elapsed = time.monotonic() - t0
    print(f"level2 hornet complete in {elapsed:.2f}s", flush=True)


if __name__ == "__main__":
    main()
