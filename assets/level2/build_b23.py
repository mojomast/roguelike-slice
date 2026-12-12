"""Procedural Level 2 hard-surface pixel enemy_scatterling (56x48) and contact sheet.

Builds a small ribbed organic-mechanical seed-pod drone with eight glowing
vents around its rim, facing right (+X) like enemy_sniper. Imports helpers
from assets/level2/build.py (and its hardsurface_pixel module) without
modifying them, and composites assets/level2/b23_contact.png comparing
Level 1 (neon synthwave) and Level 2 (hard-surface pixel) side by side at
1x and 3x.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level2/build_b23.py
"""
import importlib.util
import math
import os
import time

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
LEVEL1_SCATTERLING_PATH = os.path.join(
    REPO_ROOT, "assets", "level1", "extras", "enemy_scatterling.png"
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

SEED = 2302
ASSET_NAME = "enemy_scatterling"
ASSET_SIZE = (56, 48)
CONTACT_NAME = "b23_contact"
CONTACT_SIZE = (960, 420)
CONTACT_ZOOM = 3

# Geometry constants (no scattered magic numbers)
POD_RX = 1.60
POD_RZ = 1.28
POD_SEGMENTS = 18
POD_DEPTH = 0.88
CARAPACE_DEPTH = 0.42
FIN_DEPTH = 0.30
VENT_COUNT = 8
VENT_RING_RX = 1.72
VENT_RING_RZ = 1.36
VENT_COLLAR_R = 0.30
VENT_GLOW_SIZE = 0.42
RIB_SPECS = (
    # (x_center, width, height, material_slot)
    (-0.96, 0.34, 1.78, "steel"),
    (-0.34, 0.36, 2.26, "light"),
    (0.32, 0.36, 2.26, "steel"),
    (0.96, 0.32, 1.72, "light"),
)
GROOVE_XS = (-0.65, 0.0, 0.64)


def load_png_rgba(path):
    """Load a PNG as a float32 (H, W, 4) array in [0, 1] via Blender."""
    img = bpy.data.images.load(path, check_existing=False)
    arr = np.empty(len(img.pixels), dtype=np.float32)
    img.pixels.foreach_get(arr)
    arr = arr.reshape((img.size[1], img.size[0], 4)).copy()
    bpy.data.images.remove(img)
    return arr


def _seed_pod_outline(rx, rz, count):
    """Build a slightly directional organic-mechanical seed-pod hull facing +X."""
    pts = []
    for i in range(count):
        theta = math.tau * i / count
        cos_t = math.cos(theta)
        sin_t = math.sin(theta)
        taper = 1.0 + 0.08 * cos_t - 0.05 * (sin_t * sin_t) * (1.0 - cos_t)
        pts.append((cos_t * rx, sin_t * rz * taper))
    return pts


def build_enemy_scatterling():
    """56x48 hard-surface pixel ribbed seed-pod drone with 8 glowing rim vents, facing +X."""
    hs.reset_scene()

    # 1. Core armored seed-pod body
    pod_outline = _seed_pod_outline(POD_RX, POD_RZ, POD_SEGMENTS)
    hs.prism("scatter_pod_body", pod_outline, POD_DEPTH, 0.0, "gunmetal", 0.07)

    # 2. Organic-mechanical armor ribs and recessed dark grooves across the pod
    for idx, (rx, rw, rh, slot) in enumerate(RIB_SPECS):
        hs.box(
            f"scatter_rib_{idx}",
            (rx, -0.34, 0.0),
            (rw, 0.56, rh),
            slot,
            bevel=0.03,
        )
    for idx, gx in enumerate(GROOVE_XS):
        hs.box(
            f"scatter_groove_{idx}",
            (gx, -0.38, 0.0),
            (0.20, 0.44, 1.96 if idx == 1 else 1.66),
            "outline",
            bevel=0.015,
        )

    # 3. Crimson enemy carapace plates on upper and lower flanks
    top_plate = [
        (-1.18, 0.48),
        (-0.56, 1.24),
        (0.56, 1.26),
        (1.22, 0.54),
        (0.70, 0.36),
        (-0.74, 0.36),
    ]
    bot_plate = [
        (-1.18, -0.48),
        (-0.74, -0.36),
        (0.70, -0.36),
        (1.22, -0.54),
        (0.56, -1.26),
        (-0.56, -1.24),
    ]
    hs.prism("scatter_carapace_top", top_plate, CARAPACE_DEPTH, -0.46, "enemy", 0.04)
    hs.prism("scatter_carapace_bot", bot_plate, CARAPACE_DEPTH, -0.46, "enemy", 0.04)

    # 4. Rear calyx stabilizer fins (-X) and forward prow petals (+X) for clear +X facing
    rear_top = [(-1.20, 0.52), (-1.94, 0.88), (-2.04, 0.46), (-1.48, 0.24)]
    rear_bot = [(-1.20, -0.52), (-1.48, -0.24), (-2.04, -0.46), (-1.94, -0.88)]
    hs.prism("scatter_rear_top", rear_top, FIN_DEPTH, -0.20, "steel", 0.03)
    hs.prism("scatter_rear_bot", rear_bot, FIN_DEPTH, -0.20, "steel", 0.03)

    prow_top = [(1.02, 0.66), (1.84, 0.56), (2.06, 0.24), (1.46, 0.20)]
    prow_bot = [(1.02, -0.66), (1.46, -0.20), (2.06, -0.24), (1.84, -0.56)]
    hs.prism("scatter_prow_top", prow_top, FIN_DEPTH, -0.26, "enemy", 0.03)
    hs.prism("scatter_prow_bot", prow_bot, FIN_DEPTH, -0.26, "enemy", 0.03)

    # 5. Central mechanical core hub + forward-facing optic visor (+X)
    hs.box("scatter_core_housing", (-0.18, -0.56, 0.0), (0.86, 0.26, 0.74), "outline", bevel=0.03)
    hs.box("scatter_core_orb", (-0.16, -0.68, 0.0), (0.52, 0.22, 0.46), "enemy_hot", bevel=0.02)

    hs.box("scatter_visor_frame", (0.82, -0.58, 0.0), (0.84, 0.24, 0.62), "outline", bevel=0.025)
    hs.box("scatter_visor_glass", (0.88, -0.70, 0.0), (0.62, 0.18, 0.44), "glass", bevel=0.015)
    hs.box("scatter_visor_core", (1.00, -0.78, 0.0), (0.34, 0.14, 0.24), "hot", bevel=0.01)

    # 6. Eight glowing rim vents evenly distributed around the seed-pod perimeter
    for idx in range(VENT_COUNT):
        angle = math.tau * idx / VENT_COUNT
        ca = math.cos(angle)
        sa = math.sin(angle)
        vx = ca * VENT_RING_RX
        vz = sa * VENT_RING_RZ
        # Rear-seated armored vent collar so the glowing port pops cleanly at pixel scale
        hs.cylinder(
            f"scatter_vent_collar_{idx}",
            (vx, -0.10, vz),
            VENT_COLLAR_R,
            0.44,
            "outline",
            "Y",
            10,
            0.02,
        )
        # Bold glowing emitter cube/port facing camera (-Y) and rim
        glow_slot = "hot" if idx % 2 == 0 else "enemy_hot"
        hs.box(
            f"scatter_vent_glow_{idx}",
            (vx, -0.66, vz),
            (VENT_GLOW_SIZE, 0.34, VENT_GLOW_SIZE),
            glow_slot,
            bevel=0.02,
        )

    width, height = ASSET_SIZE
    bpy.context.view_layer.update()
    hs.ortho_side_camera(width, height)
    hs.add_lights(hs.object_bounds_center())
    arr = hs.render_scene(width, height)
    level2_build.finish_asset(ASSET_NAME, arr)
    return arr


def build_b23_contact(level2_arr):
    """Side-by-side contact sheet comparing Level 1 neon and Level 2 pixel scatterlings at 1x and 3x."""
    if not os.path.isfile(LEVEL1_SCATTERLING_PATH):
        raise FileNotFoundError(
            "missing Level 1 scatterling PNG for contact sheet: " + LEVEL1_SCATTERLING_PATH
        )
    level1_arr = load_png_rgba(LEVEL1_SCATTERLING_PATH)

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
    level2_arr = build_enemy_scatterling()
    print("level2 building", CONTACT_NAME, flush=True)
    build_b23_contact(level2_arr)
    elapsed = time.monotonic() - t0
    print(f"level2 scatterling complete in {elapsed:.2f}s", flush=True)


if __name__ == "__main__":
    main()
