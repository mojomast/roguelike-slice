"""Procedural Level 2 hard-surface pixel B20 assets (enemy_sower 80x56, enemy_brood_pod 96x96) and contact sheet.

Builds:
  - assets/level2/enemy_sower.png (80x56, facing +X): sleek hard-surface pixel
    seeder craft with a glowing seed hopper at its tail.
  - assets/level2/enemy_brood_pod.png (96x96, facing +X): bulbous hard-surface
    pixel organic-mechanical egg pod with visible small swarmlings inside
    translucent incubator panels.
  - assets/level2/b20_contact.png (1200x640): review contact sheet showing all
    four B20 sprites (Level 1 neon + Level 2 pixel) at 1x and 3x scales.

Imports helpers from assets/level2/build.py (and its hardsurface_pixel module)
without modifying them.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level2/build_b20.py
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

SEED = 2020
ASSETS = {
    "enemy_sower": (80, 56),
    "enemy_brood_pod": (96, 96),
}
CONTACT_NAME = "b20_contact"
CONTACT_SIZE = (1200, 640)
CONTACT_ZOOM = 3


def load_png_rgba(path):
    """Load a PNG as a float32 (H, W, 4) array in [0, 1] via Blender."""
    img = bpy.data.images.load(path, check_existing=False)
    arr = np.empty(len(img.pixels), dtype=np.float32)
    img.pixels.foreach_get(arr)
    arr = arr.reshape((img.size[1], img.size[0], 4)).copy()
    bpy.data.images.remove(img)
    return arr


def _render_asset(name):
    width, height = ASSETS[name]
    bpy.context.view_layer.update()
    hs.ortho_side_camera(width, height)
    hs.add_lights(hs.object_bounds_center())
    arr = hs.render_scene(width, height)
    level2_build.finish_asset(name, arr)
    return arr


def build_enemy_sower():
    """80x56 hard-surface pixel sleek seeder craft facing +X with glowing tail seed hopper."""
    hs.reset_scene()

    # 1. Swept-back red stabilizer fins (dorsal & ventral)
    top_fin = [
        (0.75, 0.36),
        (-0.22, 1.38),
        (-1.12, 1.24),
        (-0.68, 0.44),
    ]
    bot_fin = [
        (0.70, -0.36),
        (-0.68, -0.44),
        (-1.12, -1.20),
        (-0.22, -1.34),
    ]
    hs.prism("sow_top_fin", top_fin, 0.34, -0.26, "enemy", 0.04)
    hs.prism("sow_bot_fin", bot_fin, 0.34, -0.26, "enemy", 0.04)

    # 2. Sleek tapered fuselage pointing right (+X)
    fuselage = [
        (-0.85, 0.62),
        (0.35, 0.60),
        (1.55, 0.34),
        (2.30, 0.00),
        (1.55, -0.34),
        (0.35, -0.58),
        (-0.85, -0.60),
    ]
    hs.prism("sow_fuselage", fuselage, 0.86, 0.0, "gunmetal", 0.06)

    # Upper sleek steel cowl plate & sharp light-steel nose tip (+X)
    cowl = [
        (-0.65, 0.56),
        (0.45, 0.54),
        (1.65, 0.24),
        (1.65, -0.10),
        (0.35, -0.20),
        (-0.65, -0.18),
    ]
    hs.prism("sow_cowl", cowl, 0.46, -0.36, "steel", 0.04)
    hs.cone("sow_nose_cone", (2.34, -0.04, 0.00), 0.34, 0.07, 0.88, "light", "X", 8)

    # Forward glowing cyan cockpit visor (+X) for clear right-facing read
    hs.box("sow_cockpit_frame", (0.82, -0.46, 0.22), (0.86, 0.24, 0.30), "dark", bevel=0.025)
    hs.sphere("sow_cockpit_glass", (0.92, -0.58, 0.22), (0.40, 0.16, 0.18), "glass", 10, 6)

    # Heavy dark waist collar coupling fuselage to the tail seed hopper
    hs.box("sow_collar", (-0.88, -0.14, 0.00), (0.34, 0.96, 1.32), "outline", bevel=0.03)

    # 3. Prominent glowing seed hopper at the tail (-X)
    # Armored outer cradle & glowing amber/hot seed core chamber
    hs.sphere("sow_hopper_core", (-1.68, -0.10, 0.00), (0.86, 0.68, 0.82), "accent", 14, 8)
    # Distinct bright hot seed pods visible inside the hopper
    seed_positions = (
        (-1.42, -0.52, 0.28),
        (-1.90, -0.52, 0.26),
        (-1.66, -0.58, 0.00),
        (-1.44, -0.52, -0.28),
        (-1.90, -0.52, -0.26),
    )
    for idx, (sx, sy, sz) in enumerate(seed_positions):
        hs.sphere(f"sow_seed_{idx}", (sx, sy, sz), (0.20, 0.16, 0.20), "hot", 10, 6)

    # Armored cage ribs strapping over the glowing hopper
    hs.box("sow_hopper_cap_top", (-1.66, -0.18, 0.80), (1.18, 0.72, 0.24), "dark", bevel=0.03)
    hs.box("sow_hopper_cap_bot", (-1.66, -0.18, -0.80), (1.18, 0.72, 0.24), "dark", bevel=0.03)
    hs.box("sow_hopper_band_mid", (-1.66, -0.64, 0.00), (0.20, 0.22, 1.56), "steel", bevel=0.02)

    # Rear seed-ejection chute nozzle at the tail tip (-X)
    hs.cylinder("sow_chute_nozzle", (-2.56, -0.06, 0.00), 0.34, 0.44, "dark", "X", 10, 0.025)
    hs.cylinder("sow_chute_glow", (-2.76, -0.08, 0.00), 0.20, 0.14, "hot", "X", 10, 0.01)

    return _render_asset("enemy_sower")


def _add_mini_swarmling(prefix, cx, cz, scale=1.0):
    """Add a chunky, high-contrast miniature swarmling visible inside a brood pod panel."""
    # Mini swept wing streaks
    up_wing = [
        (cx + 0.08 * scale, cz + 0.12 * scale),
        (cx - 0.14 * scale, cz + 0.42 * scale),
        (cx - 0.42 * scale, cz + 0.26 * scale),
        (cx - 0.20 * scale, cz + 0.10 * scale),
    ]
    lo_wing = [
        (cx + 0.08 * scale, cz - 0.12 * scale),
        (cx - 0.20 * scale, cz - 0.10 * scale),
        (cx - 0.42 * scale, cz - 0.26 * scale),
        (cx - 0.14 * scale, cz - 0.42 * scale),
    ]
    hs.prism(f"{prefix}_up_wing", up_wing, 0.12, -0.58, "light", 0.01)
    hs.prism(f"{prefix}_lo_wing", lo_wing, 0.12, -0.58, "light", 0.01)

    # Mini dart body facing +X
    body = [
        (cx - 0.40 * scale, cz),
        (cx - 0.12 * scale, cz + 0.18 * scale),
        (cx + 0.24 * scale, cz + 0.15 * scale),
        (cx + 0.46 * scale, cz),
        (cx + 0.24 * scale, cz - 0.15 * scale),
        (cx - 0.12 * scale, cz - 0.18 * scale),
    ]
    hs.prism(f"{prefix}_body", body, 0.18, -0.62, "enemy_hot", 0.02)
    # Bright forward eye (+X)
    hs.sphere(
        f"{prefix}_eye",
        (cx + 0.24 * scale, -0.74, cz + 0.03 * scale),
        (0.11 * scale, 0.08, 0.10 * scale),
        "hot",
        8,
        6,
    )


def build_enemy_brood_pod():
    """96x96 hard-surface pixel bulbous organic-mechanical egg pod with visible swarmlings."""
    hs.reset_scene()

    # 1. Bulbous ovoid organic-mechanical egg pod hull (slightly fuller at rear-mid, prow at +X)
    hs.sphere("brp_hull_main", (-0.06, 0.06, 0.00), (1.96, 0.92, 1.82), "gunmetal", 18, 10)

    # Dorsal & ventral heavy mechanical carapace ribs/clamps
    top_clamp = [
        (-1.10, 1.50),
        (-0.46, 2.02),
        (0.62, 1.94),
        (1.16, 1.46),
        (0.48, 1.42),
        (-0.56, 1.46),
    ]
    bot_clamp = [
        (-1.10, -1.50),
        (-0.56, -1.46),
        (0.48, -1.42),
        (1.16, -1.46),
        (0.62, -1.94),
        (-0.46, -2.02),
    ]
    hs.prism("brp_top_clamp", top_clamp, 0.74, -0.06, "enemy", 0.05)
    hs.prism("brp_bot_clamp", bot_clamp, 0.74, -0.06, "enemy", 0.05)

    # 2. Translucent glowing cyan bio-incubator window panels (upper & lower)
    upper_window = [
        (-1.18, 0.26),
        (-0.88, 1.18),
        (-0.08, 1.42),
        (0.84, 1.16),
        (1.04, 0.32),
        (0.08, 0.20),
    ]
    lower_window = [
        (-1.18, -0.26),
        (0.08, -0.20),
        (1.04, -0.32),
        (0.84, -1.16),
        (-0.08, -1.42),
        (-0.88, -1.18),
    ]
    # Dark recessed window bezels
    hs.prism("brp_upper_bezel", upper_window, 0.34, -0.30, "outline", 0.03)
    hs.prism("brp_lower_bezel", lower_window, 0.34, -0.30, "outline", 0.03)
    # Glowing translucent cyan incubator panels
    hs.prism("brp_upper_glass", upper_window, 0.22, -0.44, "glass", 0.02)
    hs.prism("brp_lower_glass", lower_window, 0.22, -0.44, "glass", 0.02)

    # Central horizontal armored spine rib & vertical structural rib framing the panels
    hs.box("brp_center_spine", (-0.06, -0.48, 0.00), (2.70, 0.42, 0.34), "steel", bevel=0.03)
    hs.box("brp_vert_rib", (-0.34, -0.42, 0.00), (0.28, 0.36, 3.20), "dark", bevel=0.03)

    # 3. Visible small swarmlings suspended inside the translucent panels (facing +X)
    _add_mini_swarmling("brp_swm_top", 0.14, 0.80, scale=1.08)
    _add_mini_swarmling("brp_swm_bot", 0.14, -0.80, scale=1.08)
    _add_mini_swarmling("brp_swm_rear", -0.80, 0.62, scale=0.80)

    # 4. Forward (+X) armored hatching prow & glowing sensor optic for clear right-facing read
    prow = [
        (1.36, 0.72),
        (2.04, 0.44),
        (2.26, 0.00),
        (2.04, -0.44),
        (1.36, -0.72),
        (1.18, 0.00),
    ]
    hs.prism("brp_prow", prow, 0.80, -0.14, "enemy", 0.05)
    hs.sphere("brp_prow_optic", (1.84, -0.62, 0.00), (0.30, 0.18, 0.28), "enemy_hot", 10, 6)
    hs.sphere("brp_prow_eye_core", (1.92, -0.74, 0.00), (0.15, 0.10, 0.14), "hot", 8, 6)

    # 5. Rear (-X) bio-thruster vents
    for idx, zoff in enumerate((-0.56, 0.00, 0.56)):
        x_pos = -2.02 if zoff == 0.0 else -1.88
        hs.cylinder(f"brp_vent_{idx}", (x_pos, -0.06, zoff), 0.24, 0.34, "dark", "X", 10, 0.02)
        hs.cylinder(
            f"brp_vent_glow_{idx}",
            (x_pos - 0.16, -0.08, zoff),
            0.14,
            0.10,
            "accent",
            "X",
            8,
            0.01,
        )

    return _render_asset("enemy_brood_pod")


def build_b20_contact(l2_sprites):
    """Contact sheet comparing all four B20 sprites (Level 1 neon + Level 2 pixel) at 1x and 3x."""
    l1_sprites = {}
    for name in ASSETS:
        path = os.path.join(L1_EXTRAS_DIR, name + ".png")
        if not os.path.isfile(path):
            raise FileNotFoundError("missing Level 1 PNG for contact sheet: " + path)
        l1_sprites[name] = load_png_rgba(path)

    cw, ch = CONTACT_SIZE
    canvas = np.zeros((ch, cw, 4), dtype=np.float32)
    bg_rgb = hs.color("sheet")
    canvas[:, :, 0] = bg_rgb[0]
    canvas[:, :, 1] = bg_rgb[1]
    canvas[:, :, 2] = bg_rgb[2]
    canvas[:, :, 3] = 1.0
    for y in range(0, ch, 16):
        canvas[y : y + 1, :, :3] *= 0.80

    # Two side-by-side dark review panels (Left = Level 1 neon, Right = Level 2 pixel)
    panel_w, panel_h = 564, 592
    left_x, right_x, panel_y = 24, 612, 24
    hs.fill_rect(canvas, left_x, panel_y, panel_w, panel_h, (0.04, 0.03, 0.08, 0.92))
    hs.fill_rect(canvas, right_x, panel_y, panel_w, panel_h, (0.07, 0.08, 0.11, 0.92))

    # Top accent stripes identifying each style panel
    hs.fill_rect(canvas, left_x, panel_y + panel_h - 6, panel_w, 6, (0.0, 0.92, 1.0, 1.0))
    hs.fill_rect(canvas, right_x, panel_y + panel_h - 6, panel_w, 6, (0.85, 0.22, 0.18, 1.0))

    # Center vertical divider & horizontal row divider
    hs.fill_rect(canvas, cw // 2 - 2, panel_y, 4, panel_h, (0.25, 0.28, 0.36, 0.90))
    hs.fill_rect(canvas, left_x + 16, 368, panel_w - 32, 2, (0.20, 0.22, 0.32, 0.85))
    hs.fill_rect(canvas, right_x + 16, 368, panel_w - 32, 2, (0.24, 0.26, 0.34, 0.85))

    # Row layout: top = enemy_sower (80x56), bottom = enemy_brood_pod (96x96)
    row_layouts = (
        ("enemy_sower", 396, 52),
        ("enemy_brood_pod", 52, 48),
    )

    for px, sprite_map in ((left_x, l1_sprites), (right_x, l2_sprites)):
        for name, row_y, gap in row_layouts:
            arr = sprite_map[name]
            sw, sh = ASSETS[name]
            zw, zh = sw * CONTACT_ZOOM, sh * CONTACT_ZOOM
            total_w = zw + gap + sw
            x_3x = px + (panel_w - total_w) // 2
            x_1x = x_3x + zw + gap
            y_1x = row_y + (zh - sh) // 2
            hs.paste(canvas, hs.resize_nearest(arr, zw, zh), x_3x, row_y)
            hs.paste(canvas, arr, x_1x, y_1x)

    level2_build.finish_asset(CONTACT_NAME, canvas)
    return canvas


def main():
    t0 = time.monotonic()
    os.makedirs(OUT_DIR, exist_ok=True)
    l2_sprites = {}
    print("level2 building enemy_sower", flush=True)
    l2_sprites["enemy_sower"] = build_enemy_sower()
    print("level2 building enemy_brood_pod", flush=True)
    l2_sprites["enemy_brood_pod"] = build_enemy_brood_pod()
    print("level2 building", CONTACT_NAME, flush=True)
    build_b20_contact(l2_sprites)
    elapsed = time.monotonic() - t0
    print(f"level2 b20 complete in {elapsed:.2f}s", flush=True)


if __name__ == "__main__":
    main()
