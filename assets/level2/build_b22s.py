"""Procedural Level 2 hard-surface pixel enemy_sentinel (96x72) and contact sheet.

Builds a heavy armored mini-gunship with thick layered side plating, dorsal and
ventral armor sponsons, dual rear thrusters, an armored forward sensor visor,
and a chunky triple-barrel turret facing right (+X) like enemy_sniper. Imports
helpers from assets/level2/build.py (and its hardsurface_pixel module) without
modifying them, and composites assets/level2/b22s_contact.png comparing Level 1
(neon synthwave) and Level 2 (hard-surface pixel) side by side at 1x and 3x.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level2/build_b22s.py
"""
import importlib.util
import os
import time

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
LEVEL1_SENTINEL_PATH = os.path.join(
    REPO_ROOT, "assets", "level1", "extras", "enemy_sentinel.png"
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

SEED = 2202
ASSET_NAME = "enemy_sentinel"
ASSET_SIZE = (96, 72)
CONTACT_NAME = "b22s_contact"
CONTACT_SIZE = (960, 480)
CONTACT_ZOOM = 3

# Geometry constants (no scattered magic numbers)
HULL_DEPTH = 1.05
SPONSON_DEPTH = 0.56
SIDE_PLATE_DEPTH = 0.36
BARREL_SPECS = (
    # (tag, z_offset, x_center, length, muzzle_x, tip_x)
    ("top", 0.72, 2.02, 1.32, 2.64, 2.82),
    ("mid", 0.00, 2.12, 1.52, 2.82, 3.02),
    ("bot", -0.72, 2.02, 1.32, 2.64, 2.82),
)
THRUSTER_ZS = (0.60, -0.60)


def load_png_rgba(path):
    """Load a PNG as a float32 (H, W, 4) array in [0, 1] via Blender."""
    img = bpy.data.images.load(path, check_existing=False)
    arr = np.empty(len(img.pixels), dtype=np.float32)
    img.pixels.foreach_get(arr)
    arr = arr.reshape((img.size[1], img.size[0], 4)).copy()
    bpy.data.images.remove(img)
    return arr


def build_enemy_sentinel():
    """96x72 hard-surface pixel heavy armored mini-gunship facing right (+X)."""
    hs.reset_scene()

    # 1. Heavy armored boxy-chamfered gunship hull
    hull = [
        (-2.24, 0.94),
        (-1.56, 1.40),
        (0.42, 1.40),
        (1.16, 0.88),
        (1.16, -0.88),
        (0.42, -1.40),
        (-1.56, -1.40),
        (-2.24, -0.94),
    ]
    hs.prism("sentinel_hull", hull, HULL_DEPTH, 0.0, "gunmetal", 0.08)

    # 2. Thick dorsal and ventral red enemy armor sponsons
    top_sponson = [
        (-1.86, 1.12),
        (-1.32, 1.78),
        (0.24, 1.78),
        (0.76, 1.24),
        (0.24, 1.00),
        (-1.54, 1.00),
    ]
    bot_sponson = [
        (-1.86, -1.12),
        (-1.54, -1.00),
        (0.24, -1.00),
        (0.76, -1.24),
        (0.24, -1.78),
        (-1.32, -1.78),
    ]
    hs.prism("sentinel_top_sponson", top_sponson, SPONSON_DEPTH, -0.34, "enemy", 0.05)
    hs.prism("sentinel_bot_sponson", bot_sponson, SPONSON_DEPTH, -0.34, "enemy", 0.05)

    # Sponson bright beveled trim caps
    hs.box("sentinel_sponson_trim_t", (-0.54, -0.56, 1.54), (1.36, 0.16, 0.22), "light", bevel=0.02)
    hs.box("sentinel_sponson_trim_b", (-0.54, -0.56, -1.54), (1.36, 0.16, 0.22), "light", bevel=0.02)

    # 3. Thick layered side armor plating slab protruding toward the camera (-Y)
    side_plate = [
        (-1.74, 0.72),
        (-1.32, 1.00),
        (0.26, 1.00),
        (0.68, 0.66),
        (0.68, -0.66),
        (0.26, -1.00),
        (-1.32, -1.00),
        (-1.74, -0.72),
    ]
    hs.prism("sentinel_side_plate", side_plate, SIDE_PLATE_DEPTH, -0.58, "steel", 0.05)

    # Recessed dark armor border + thick steel ribs + glowing side core vent
    hs.box("sentinel_plate_border", (-0.52, -0.74, 0.0), (1.76, 0.14, 1.24), "outline", bevel=0.02)
    hs.box("sentinel_plate_inner", (-0.52, -0.78, 0.0), (1.44, 0.14, 0.92), "gunmetal", bevel=0.02)
    hs.box("sentinel_plate_rib_t", (-0.52, -0.84, 0.34), (1.28, 0.12, 0.20), "light", bevel=0.015)
    hs.box("sentinel_plate_rib_b", (-0.52, -0.84, -0.34), (1.28, 0.12, 0.20), "light", bevel=0.015)
    hs.box("sentinel_core_vent", (-0.52, -0.86, 0.0), (0.86, 0.10, 0.28), "accent", bevel=0.01)

    # 4. Forward armored sensor visor on upper brow
    hs.box("sentinel_visor_frame", (0.64, -0.58, 0.96), (0.76, 0.24, 0.36), "outline", bevel=0.02)
    hs.box("sentinel_visor_glow", (0.70, -0.68, 0.96), (0.54, 0.14, 0.20), "enemy_hot", bevel=0.01)
    hs.box("sentinel_visor_core", (0.78, -0.74, 0.96), (0.26, 0.10, 0.12), "hot", bevel=0.008)

    # 5. Forward triple-barrel turret mantlet and three well-spaced parallel barrels (+X)
    hs.box("sentinel_turret_mantlet", (1.16, -0.18, 0.0), (0.76, 0.86, 1.72), "steel", bevel=0.04)
    hs.box("sentinel_turret_collar", (1.50, -0.34, 0.0), (0.26, 0.60, 1.66), "light", bevel=0.02)

    for tag, bz, bx, blen, mx, tx in BARREL_SPECS:
        hs.box(
            f"sentinel_barrel_{tag}",
            (bx, -0.22, bz),
            (blen, 0.30, 0.38 if tag == "mid" else 0.30),
            "dark",
            bevel=0.018,
        )
        hs.box(
            f"sentinel_muzzle_{tag}",
            (mx, -0.22, bz),
            (0.30, 0.36, 0.42 if tag == "mid" else 0.34),
            "enemy",
            bevel=0.018,
        )
        hs.box(
            f"sentinel_tip_{tag}",
            (tx, -0.24, bz),
            (0.28, 0.28, 0.36 if tag == "mid" else 0.30),
            "hot",
            bevel=0.012,
        )

    # 6. Dual heavy rear thruster nozzles (-X)
    for idx, tz in enumerate(THRUSTER_ZS):
        hs.cylinder(f"sentinel_thruster_{idx}", (-2.38, 0.0, tz), 0.38, 0.50, "dark", "X", 10, 0.025)
        hs.cylinder(f"sentinel_thruster_core_{idx}", (-2.64, -0.02, tz), 0.24, 0.16, "accent", "X", 10, 0.01)
        hs.cylinder(f"sentinel_thruster_hot_{idx}", (-2.72, -0.04, tz), 0.14, 0.10, "hot", "X", 8, 0.008)

    width, height = ASSET_SIZE
    bpy.context.view_layer.update()
    hs.ortho_side_camera(width, height)
    hs.add_lights(hs.object_bounds_center())
    arr = hs.render_scene(width, height)
    level2_build.finish_asset(ASSET_NAME, arr)
    return arr


def build_b22s_contact(level2_arr):
    """Side-by-side contact sheet comparing Level 1 neon and Level 2 pixel sentinels at 1x and 3x."""
    if not os.path.isfile(LEVEL1_SENTINEL_PATH):
        raise FileNotFoundError(
            "missing Level 1 sentinel PNG for contact sheet: " + LEVEL1_SENTINEL_PATH
        )
    level1_arr = load_png_rgba(LEVEL1_SENTINEL_PATH)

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
    panel_w, panel_h = 444, 424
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
    hs.paste(canvas, hs.resize_nearest(level1_arr, zw, zh), left_x + (panel_w - zw) // 2, 196)
    hs.paste(canvas, level1_arr, left_x + (panel_w - sw) // 2, 68)

    # Right panel: Level 2 hard-surface pixel (3x zoomed on top, 1x below)
    hs.paste(canvas, hs.resize_nearest(level2_arr, zw, zh), right_x + (panel_w - zw) // 2, 196)
    hs.paste(canvas, level2_arr, right_x + (panel_w - sw) // 2, 68)

    level2_build.finish_asset(CONTACT_NAME, canvas)
    return canvas


def main():
    t0 = time.monotonic()
    os.makedirs(OUT_DIR, exist_ok=True)
    print("level2 building", ASSET_NAME, flush=True)
    level2_arr = build_enemy_sentinel()
    print("level2 building", CONTACT_NAME, flush=True)
    build_b22s_contact(level2_arr)
    elapsed = time.monotonic() - t0
    print(f"level2 sentinel complete in {elapsed:.2f}s", flush=True)


if __name__ == "__main__":
    main()
