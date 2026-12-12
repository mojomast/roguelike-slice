"""Procedural Level 2 hard-surface pixel B17 asset (enemy_swarmling, 32x32) and contact sheet.

Builds:
  - assets/level2/enemy_swarmling.png (32x32, facing +X): tiny hard-surface
    pixel insect-like dart drone with buzzing wing streaks, readable at small
    size, matching enemy_sniper's facing.
  - assets/level2/b17_contact.png: review contact sheet showing both Level 1
    (neon synthwave) and Level 2 (hard-surface pixel) enemy_swarmling sprites
    at 1x and 4x scales.

Imports helpers from assets/level2/build.py (and its hardsurface_pixel module)
without modifying them.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level2/build_b17.py
"""
import importlib.util
import os
import time

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
L1_EXTRAS_DIR = os.path.join(REPO_ROOT, "assets", "level1", "extras")
L1_SWARMLING_PATH = os.path.join(L1_EXTRAS_DIR, "enemy_swarmling.png")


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

SEED = 2017
ASSET_NAME = "enemy_swarmling"
ASSET_SIZE = (32, 32)
SWARMLING_PIXEL_SCALE = 0.5  # 16x16 logical pixels upscaled 2x to 32x32

CONTACT_NAME = "b17_contact"
CONTACT_SIZE = (640, 360)
CONTACT_ZOOM = 4


def load_png_rgba(path):
    """Load a PNG as a float32 (H, W, 4) array in [0, 1] via Blender."""
    img = bpy.data.images.load(path, check_existing=False)
    arr = np.empty(len(img.pixels), dtype=np.float32)
    img.pixels.foreach_get(arr)
    arr = arr.reshape((img.size[1], img.size[0], 4)).copy()
    bpy.data.images.remove(img)
    return arr


def build_enemy_swarmling():
    """32x32 hard-surface pixel insect-like dart drone facing +X with buzzing wing streaks."""
    hs.reset_scene()

    # Upper buzzing wing streak blades (double-exposure swept arcs above thorax)
    upper_wing_main = [
        (0.22, 0.36),
        (0.08, 1.05),
        (-0.56, 1.48),
        (-1.26, 1.12),
        (-1.05, 0.62),
        (-0.36, 0.34),
    ]
    hs.prism("swm_upper_wing_main", upper_wing_main, 0.16, 0.16, "accent", 0.02)

    upper_wing_streak = [
        (0.06, 0.52),
        (-0.34, 1.16),
        (-1.04, 0.94),
        (-0.82, 0.66),
        (-0.32, 0.80),
    ]
    hs.prism("swm_upper_wing_streak", upper_wing_streak, 0.14, 0.02, "hot", 0.015)

    # Lower buzzing wing streak blade (swept down-back, balancing vertical silhouette)
    lower_wing_main = [
        (0.16, -0.36),
        (0.00, -1.00),
        (-0.58, -1.40),
        (-1.22, -1.02),
        (-1.00, -0.56),
        (-0.34, -0.34),
    ]
    hs.prism("swm_lower_wing_main", list(reversed(lower_wing_main)), 0.16, 0.16, "accent", 0.02)

    lower_wing_streak = [
        (0.00, -0.50),
        (-0.38, -1.08),
        (-0.98, -0.84),
        (-0.76, -0.60),
        (-0.34, -0.74),
    ]
    hs.prism(
        "swm_lower_wing_streak", list(reversed(lower_wing_streak)), 0.14, 0.02, "light", 0.015
    )

    # Segmented armored insect body (tapered abdomen -> bulky thorax -> dart head)
    abdomen = [
        (-1.44, 0.00),
        (-1.02, 0.38),
        (-0.22, 0.48),
        (-0.18, -0.46),
        (-1.02, -0.36),
    ]
    hs.prism("swm_abdomen", abdomen, 0.72, 0.0, "gunmetal", 0.05)

    thorax = [
        (-0.34, 0.54),
        (0.46, 0.50),
        (0.74, 0.24),
        (0.74, -0.24),
        (0.46, -0.48),
        (-0.34, -0.52),
    ]
    hs.prism("swm_thorax", thorax, 0.88, -0.04, "steel", 0.06)

    # Red enemy carapace armor plate on thorax/head
    carapace = [
        (-0.24, 0.48),
        (0.48, 0.46),
        (1.06, 0.16),
        (1.06, -0.14),
        (0.46, -0.34),
        (-0.22, -0.28),
    ]
    hs.prism("swm_carapace", carapace, 0.44, -0.34, "enemy", 0.04)

    # Sharp dart nose cone pointing right (+X)
    hs.cone("swm_dart_nose", (1.32, -0.06, 0.00), 0.34, 0.06, 0.78, "light", "X", 8)

    # Bright optic eye near the front-upper head (+X) for clear facing
    hs.sphere("swm_eye_outer", (0.74, -0.52, 0.12), (0.26, 0.14, 0.22), "enemy_hot", 10, 6)
    hs.sphere("swm_eye_core", (0.82, -0.60, 0.14), (0.14, 0.08, 0.12), "hot", 8, 6)

    # Armored dark thorax waist band separating abdomen and thorax
    hs.box("swm_waist_band", (-0.28, -0.32, 0.00), (0.26, 0.42, 0.96), "outline", bevel=0.03)

    # Rear stinger thruster (-X)
    hs.cylinder("swm_stinger_nozzle", (-1.48, 0.00, 0.00), 0.24, 0.32, "dark", "X", 10, 0.02)
    hs.cylinder("swm_stinger_glow", (-1.66, -0.02, 0.00), 0.16, 0.14, "accent", "X", 10, 0.01)

    width, height = ASSET_SIZE
    bpy.context.view_layer.update()
    hs.ortho_side_camera(width, height)
    hs.add_lights(hs.object_bounds_center())

    prev_scale = hs.STYLE["render"]["pixel_scale"]
    hs.STYLE["render"]["pixel_scale"] = SWARMLING_PIXEL_SCALE
    try:
        arr = hs.render_scene(width, height)
    finally:
        hs.STYLE["render"]["pixel_scale"] = prev_scale

    level2_build.finish_asset(ASSET_NAME, arr)
    return arr


def build_b17_contact(level2_arr):
    """Side-by-side contact sheet comparing Level 1 neon and Level 2 pixel swarmlings at 1x and 4x."""
    if not os.path.isfile(L1_SWARMLING_PATH):
        raise FileNotFoundError(
            "missing Level 1 swarmling PNG for contact sheet: " + L1_SWARMLING_PATH
        )
    level1_arr = load_png_rgba(L1_SWARMLING_PATH)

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
    panel_w, panel_h = 288, 312
    left_x, right_x, panel_y = 20, 332, 24
    hs.fill_rect(canvas, left_x, panel_y, panel_w, panel_h, (0.04, 0.03, 0.08, 0.92))
    hs.fill_rect(canvas, right_x, panel_y, panel_w, panel_h, (0.07, 0.08, 0.11, 0.92))

    # Top accent stripes identifying each style panel
    hs.fill_rect(canvas, left_x, panel_y + panel_h - 6, panel_w, 6, (0.0, 0.92, 1.0, 1.0))
    hs.fill_rect(canvas, right_x, panel_y + panel_h - 6, panel_w, 6, (0.85, 0.22, 0.18, 1.0))

    # Center vertical divider
    hs.fill_rect(canvas, cw // 2 - 2, panel_y, 4, panel_h, (0.25, 0.28, 0.36, 0.90))

    sw, sh = ASSET_SIZE
    zw, zh = sw * CONTACT_ZOOM, sh * CONTACT_ZOOM

    for px, sprite_arr in ((left_x, level1_arr), (right_x, level2_arr)):
        # 4x zoomed sprite on upper half, 1x native sprite below
        hs.paste(canvas, hs.resize_nearest(sprite_arr, zw, zh), px + (panel_w - zw) // 2, 152)
        hs.paste(canvas, sprite_arr, px + (panel_w - sw) // 2, 66)

    level2_build.finish_asset(CONTACT_NAME, canvas)
    return canvas


def main():
    t0 = time.monotonic()
    os.makedirs(OUT_DIR, exist_ok=True)
    print("level2 building", ASSET_NAME, flush=True)
    level2_arr = build_enemy_swarmling()
    print("level2 building", CONTACT_NAME, flush=True)
    build_b17_contact(level2_arr)
    elapsed = time.monotonic() - t0
    print(f"level2 b17 complete in {elapsed:.2f}s", flush=True)


if __name__ == "__main__":
    main()
