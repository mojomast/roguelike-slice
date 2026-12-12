"""Procedural Level 2 hard-surface pixel enemy_splitter (96x64) and side-by-side contact sheet.

Builds a chunky armored pod visibly made of three smaller dart-like segments
clamped together (bursts into three darts when killed), facing right (+X).
Imports helpers from assets/level2/build.py (and its hardsurface_pixel module)
without modifying them, and composites assets/level2/splitter_contact.png
comparing Level 1 (neon synthwave) and Level 2 (hard-surface pixel) side by side.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level2/build_splitter.py
"""
import importlib.util
import os
import time

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
LEVEL1_SPLITTER_PATH = os.path.join(
    REPO_ROOT, "assets", "level1", "extras", "enemy_splitter.png"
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

SEED = 2043
ASSET_NAME = "enemy_splitter"
ASSET_SIZE = (96, 64)
CONTACT_NAME = "splitter_contact"
CONTACT_SIZE = (960, 480)
CONTACT_ZOOM = 3

# Geometry constants (no scattered magic numbers)
DART_OUTER_Z = 1.16
DART_DEPTH = 0.86
CENTER_DART_DEPTH = 0.96
CLAMP_X = -0.62
SEAM_Z = 0.58


def load_png_rgba(path):
    """Load a PNG as a float32 (H, W, 4) array in [0, 1] via Blender."""
    img = bpy.data.images.load(path, check_existing=False)
    arr = np.empty(len(img.pixels), dtype=np.float32)
    img.pixels.foreach_get(arr)
    arr = arr.reshape((img.size[1], img.size[0], 4)).copy()
    bpy.data.images.remove(img)
    return arr


def build_enemy_splitter():
    """96x64 hard-surface pixel splitter pod facing +X: 3 clamped armored darts."""
    hs.reset_scene()

    # Rear backing core connecting the three clamped darts
    hs.box("splitter_spine", (-0.75, 0.14, 0.0), (1.75, 0.56, 2.25), "dark", bevel=0.05)

    # Upper and lower dart segments (angled forward, pointing +X)
    for sign, tag in ((1.0, "top"), (-1.0, "bot")):
        z0 = sign * DART_OUTER_Z
        dart_hull = [
            (-2.15, z0 - sign * 0.24),
            (-1.90, z0 + sign * 0.42),
            (0.45, z0 + sign * 0.48),
            (2.05, z0 - sign * 0.08),
            (0.65, z0 - sign * 0.36),
            (-1.55, z0 - sign * 0.38),
        ]
        if sign < 0:
            dart_hull = list(reversed(dart_hull))
        hs.prism(f"splitter_dart_{tag}_hull", dart_hull, DART_DEPTH, 0.0, "gunmetal", 0.065)

        # Red outer armor fin/plate along each outer dart
        armor = [
            (-1.65, z0 + sign * 0.12),
            (-1.25, z0 + sign * 0.58),
            (0.55, z0 + sign * 0.54),
            (1.35, z0 + sign * 0.14),
            (-0.85, z0 + sign * 0.02),
        ]
        if sign < 0:
            armor = list(reversed(armor))
        hs.prism(f"splitter_dart_{tag}_armor", armor, 0.34, -0.36, "enemy", 0.045)

        # Bright steel dart nose tip
        hs.cone(
            f"splitter_dart_{tag}_tip",
            (2.12, -0.06, z0 - sign * 0.08),
            0.26,
            0.05,
            0.65,
            "light",
            "X",
            8,
        )

        # Individual rear thruster on each outer dart
        hs.cylinder(
            f"splitter_thruster_{tag}",
            (-2.22, 0.0, z0),
            0.26,
            0.38,
            "outline",
            "X",
            10,
            0.025,
        )
        hs.cylinder(
            f"splitter_thruster_{tag}_glow",
            (-2.42, -0.02, z0),
            0.16,
            0.10,
            "accent",
            "X",
            10,
            0.01,
        )

    # Central dart segment (protrudes furthest right as the pod's prow)
    center_hull = [
        (-2.20, 0.36),
        (-1.45, 0.48),
        (1.05, 0.44),
        (2.65, 0.0),
        (1.05, -0.44),
        (-1.45, -0.48),
        (-2.20, -0.36),
    ]
    hs.prism("splitter_dart_center_hull", center_hull, CENTER_DART_DEPTH, 0.0, "steel", 0.065)

    # Red nose cowling and bright tip on the central dart
    center_nose = [
        (0.55, 0.36),
        (1.55, 0.28),
        (2.55, 0.0),
        (1.55, -0.28),
        (0.55, -0.36),
    ]
    hs.prism("splitter_dart_center_nose", center_nose, 0.42, -0.38, "enemy", 0.04)
    hs.cone("splitter_dart_center_tip", (2.68, -0.06, 0.0), 0.24, 0.05, 0.62, "light", "X", 8)

    # Central dart rear thruster
    hs.cylinder("splitter_thruster_center", (-2.28, 0.0, 0.0), 0.30, 0.42, "dark", "X", 10, 0.025)
    hs.cylinder("splitter_thruster_center_glow", (-2.50, -0.02, 0.0), 0.18, 0.10, "accent", "X", 10, 0.01)

    # Heavy vertical clamp harness visibly binding all three darts together
    hs.box("splitter_clamp_bar", (CLAMP_X, -0.34, 0.0), (0.86, 0.56, 3.25), "outline", bevel=0.05)
    hs.box("splitter_clamp_rib", (CLAMP_X, -0.58, 0.0), (0.48, 0.22, 2.85), "light", bevel=0.03)

    # Upper & lower clamp jaws gripping the outer darts
    for sign, tag in ((1.0, "top"), (-1.0, "bot")):
        hs.box(
            f"splitter_clamp_jaw_{tag}",
            (CLAMP_X, -0.52, sign * 1.62),
            (1.12, 0.36, 0.36),
            "enemy",
            bevel=0.035,
        )
        # Glowing pressurized split-seam between center dart and outer dart
        hs.box(
            f"splitter_seam_{tag}",
            (0.28, -0.52, sign * SEAM_Z),
            (1.95, 0.14, 0.18),
            "accent",
            bevel=0.012,
        )

    # Central unstable release core right on the clamp junction
    hs.sphere("splitter_core_outer", (CLAMP_X, -0.68, 0.0), (0.42, 0.18, 0.42), "enemy_hot", 12, 6)
    hs.sphere("splitter_core_inner", (CLAMP_X, -0.80, 0.0), (0.22, 0.10, 0.22), "hot", 10, 6)

    width, height = ASSET_SIZE
    bpy.context.view_layer.update()
    hs.ortho_side_camera(width, height)
    hs.add_lights(hs.object_bounds_center())
    arr = hs.render_scene(width, height)
    level2_build.finish_asset(ASSET_NAME, arr)
    return arr


def build_splitter_contact(level2_arr):
    """Side-by-side contact sheet comparing Level 1 neon and Level 2 hard-surface splitters."""
    if not os.path.isfile(LEVEL1_SPLITTER_PATH):
        raise FileNotFoundError(
            "missing Level 1 splitter PNG for contact sheet: " + LEVEL1_SPLITTER_PATH
        )
    level1_arr = load_png_rgba(LEVEL1_SPLITTER_PATH)

    cw, ch = CONTACT_SIZE
    canvas = np.zeros((ch, cw, 4), dtype=np.float32)
    bg_rgb = hs.color("sheet")
    canvas[:, :, 0] = bg_rgb[0]
    canvas[:, :, 1] = bg_rgb[1]
    canvas[:, :, 2] = bg_rgb[2]
    canvas[:, :, 3] = 1.0
    for y in range(0, ch, 16):
        canvas[y:y + 1, :, :3] *= 0.80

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
    hs.paste(canvas, hs.resize_nearest(level1_arr, zw, zh), left_x + (panel_w - zw) // 2, 188)
    hs.paste(canvas, level1_arr, left_x + (panel_w - sw) // 2, 74)

    # Right panel: Level 2 hard-surface pixel (3x zoomed on top, 1x below)
    hs.paste(canvas, hs.resize_nearest(level2_arr, zw, zh), right_x + (panel_w - zw) // 2, 188)
    hs.paste(canvas, level2_arr, right_x + (panel_w - sw) // 2, 74)

    level2_build.finish_asset(CONTACT_NAME, canvas)
    return canvas


def main():
    t0 = time.monotonic()
    os.makedirs(OUT_DIR, exist_ok=True)
    print("level2 building", ASSET_NAME, flush=True)
    level2_arr = build_enemy_splitter()
    print("level2 building", CONTACT_NAME, flush=True)
    build_splitter_contact(level2_arr)
    elapsed = time.monotonic() - t0
    print(f"level2 splitter complete in {elapsed:.2f}s", flush=True)


if __name__ == "__main__":
    main()
