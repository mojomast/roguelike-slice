"""Procedural Level 2 hard-surface pixel enemy_pulsar (80x80) and side-by-side contact sheet.

Builds a symmetric round reactor-core drone surrounded by a chunky glowing
ring emitter, readable as about to emit a radial energy pulse, facing +X.
Imports helpers from assets/level2/build.py (and its hardsurface_pixel module)
without modifying them, and composites assets/level2/b15_contact.png comparing
Level 1 (neon synthwave) and Level 2 (hard-surface pixel) side by side.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level2/build_b15.py
"""
import importlib.util
import math
import os
import time

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
LEVEL1_PULSAR_PATH = os.path.join(
    REPO_ROOT, "assets", "level1", "extras", "enemy_pulsar.png"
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

SEED = 2501
ASSET_NAME = "enemy_pulsar"
ASSET_SIZE = (80, 80)
CONTACT_NAME = "b15_contact"
CONTACT_SIZE = (960, 480)
CONTACT_ZOOM = 3

# Geometry constants (no scattered magic numbers)
RING_OUTER_RADIUS = 1.62
RING_OUTER_MINOR = 0.22
RING_GLOW_RADIUS = 1.48
RING_GLOW_MINOR = 0.14
BODY_RADIUS = 0.86
BEZEL_RADIUS = 0.72
CORE_OUTER_RADIUS = 0.48
CORE_INNER_RADIUS = 0.26
NUM_CARDINAL = 4
NUM_DIAGONAL = 4


def load_png_rgba(path):
    """Load a PNG as a float32 (H, W, 4) array in [0, 1] via Blender."""
    img = bpy.data.images.load(path, check_existing=False)
    arr = np.empty(len(img.pixels), dtype=np.float32)
    img.pixels.foreach_get(arr)
    arr = arr.reshape((img.size[1], img.size[0], 4)).copy()
    bpy.data.images.remove(img)
    return arr


def _torus(name, loc, major_radius, minor_radius, slot, major_segments=24, minor_segments=10):
    """Add a torus lying in the XZ plane (facing the -Y orthographic side camera)."""
    bpy.ops.mesh.primitive_torus_add(
        align="WORLD",
        location=loc,
        rotation=(math.pi * 0.5, 0.0, 0.0),
        major_radius=major_radius,
        minor_radius=minor_radius,
        major_segments=major_segments,
        minor_segments=minor_segments,
    )
    obj = bpy.context.active_object
    obj.name = name
    return hs.finish_mesh(obj, slot, bevel=0.0)


def build_enemy_pulsar():
    """80x80 hard-surface pixel pulsar drone: round reactor core + glowing ring emitter."""
    hs.reset_scene()

    # 1. Outer armored emitter ring housing + bright glowing pulse emitter torus in front
    _torus(
        "pulsar_ring_armor",
        (0.0, 0.04, 0.0),
        RING_OUTER_RADIUS,
        RING_OUTER_MINOR,
        "dark",
        major_segments=24,
        minor_segments=10,
    )
    _torus(
        "pulsar_ring_glow",
        (0.0, -0.18, 0.0),
        RING_GLOW_RADIUS,
        RING_GLOW_MINOR,
        "accent",
        major_segments=24,
        minor_segments=10,
    )

    # 2. Four cardinal armored pylons, emitter clamps, and glowing pulse discharge nodes
    for i in range(NUM_CARDINAL):
        ang = i * (math.tau / NUM_CARDINAL)
        dx, dz = math.cos(ang), math.sin(ang)

        # Radial strut bridging the central reactor body to the outer emitter ring
        strut_r = (BODY_RADIUS + RING_OUTER_RADIUS) * 0.5
        strut_len = (RING_OUTER_RADIUS - BODY_RADIUS) + 0.22
        hs.box(
            f"pulsar_strut_{i}",
            (dx * strut_r, 0.0, dz * strut_r),
            (strut_len, 0.42, 0.34),
            "steel",
            rot=(0.0, -ang, 0.0),
            bevel=0.025,
        )
        # Glowing energy conduit running along the strut toward the ring
        hs.box(
            f"pulsar_conduit_{i}",
            (dx * strut_r, -0.22, dz * strut_r),
            (strut_len * 0.85, 0.14, 0.14),
            "enemy_hot",
            rot=(0.0, -ang, 0.0),
            bevel=0.01,
        )
        # Heavy red emitter clamp mounted on the outer ring at each cardinal point
        hs.box(
            f"pulsar_clamp_{i}",
            (dx * RING_OUTER_RADIUS, -0.12, dz * RING_OUTER_RADIUS),
            (0.46, 0.52, 0.52),
            "enemy",
            rot=(0.0, -ang, 0.0),
            bevel=0.03,
        )
        # Bright hot pulse discharge node on the outer face of each clamp
        node_r = RING_OUTER_RADIUS + 0.14
        hs.sphere(
            f"pulsar_node_{i}",
            (dx * node_r, -0.28, dz * node_r),
            (0.20, 0.16, 0.20),
            "hot",
            10,
            6,
        )

    # 3. Four diagonal stabilizer studs + warm charge nodes on the ring
    for i in range(NUM_DIAGONAL):
        ang = (i + 0.5) * (math.tau / NUM_DIAGONAL)
        dx, dz = math.cos(ang), math.sin(ang)
        hs.box(
            f"pulsar_diag_stud_{i}",
            (dx * RING_OUTER_RADIUS, -0.06, dz * RING_OUTER_RADIUS),
            (0.32, 0.44, 0.34),
            "outline",
            rot=(0.0, -ang, 0.0),
            bevel=0.02,
        )
        hs.sphere(
            f"pulsar_diag_glow_{i}",
            (dx * RING_GLOW_RADIUS, -0.28, dz * RING_GLOW_RADIUS),
            (0.15, 0.12, 0.15),
            "accent",
            8,
            6,
        )

    # 4. Central round armored reactor-core drone body
    hs.sphere(
        "pulsar_core_hull",
        (0.0, 0.0, 0.0),
        (BODY_RADIUS, 0.68, BODY_RADIUS),
        "gunmetal",
        16,
        8,
    )
    hs.cylinder(
        "pulsar_core_collar",
        (0.0, -0.10, 0.0),
        BODY_RADIUS + 0.08,
        0.38,
        "dark",
        "Y",
        16,
        0.04,
    )
    hs.cylinder(
        "pulsar_core_bezel",
        (0.0, -0.34, 0.0),
        BEZEL_RADIUS,
        0.24,
        "enemy",
        "Y",
        16,
        0.03,
    )

    # 5. Overcharged central reactor core facing the camera
    hs.sphere(
        "pulsar_core_outer",
        (0.0, -0.56, 0.0),
        (CORE_OUTER_RADIUS, 0.22, CORE_OUTER_RADIUS),
        "enemy_hot",
        14,
        8,
    )
    hs.sphere(
        "pulsar_core_inner",
        (0.0, -0.72, 0.0),
        (CORE_INNER_RADIUS, 0.12, CORE_INNER_RADIUS),
        "hot",
        12,
        6,
    )

    width, height = ASSET_SIZE
    bpy.context.view_layer.update()
    hs.ortho_side_camera(width, height)
    hs.add_lights(hs.object_bounds_center())
    arr = hs.render_scene(width, height)
    level2_build.finish_asset(ASSET_NAME, arr)
    return arr


def build_b15_contact(level2_arr):
    """Side-by-side contact sheet comparing Level 1 neon and Level 2 hard-surface pulsars."""
    if not os.path.isfile(LEVEL1_PULSAR_PATH):
        raise FileNotFoundError(
            "missing Level 1 pulsar PNG for contact sheet: " + LEVEL1_PULSAR_PATH
        )
    level1_arr = load_png_rgba(LEVEL1_PULSAR_PATH)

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
    hs.paste(canvas, hs.resize_nearest(level1_arr, zw, zh), left_x + (panel_w - zw) // 2, 172)
    hs.paste(canvas, level1_arr, left_x + (panel_w - sw) // 2, 62)

    # Right panel: Level 2 hard-surface pixel (3x zoomed on top, 1x below)
    hs.paste(canvas, hs.resize_nearest(level2_arr, zw, zh), right_x + (panel_w - zw) // 2, 172)
    hs.paste(canvas, level2_arr, right_x + (panel_w - sw) // 2, 62)

    level2_build.finish_asset(CONTACT_NAME, canvas)
    return canvas


def main():
    t0 = time.monotonic()
    os.makedirs(OUT_DIR, exist_ok=True)
    print("level2 building", ASSET_NAME, flush=True)
    level2_arr = build_enemy_pulsar()
    print("level2 building", CONTACT_NAME, flush=True)
    build_b15_contact(level2_arr)
    elapsed = time.monotonic() - t0
    print(f"level2 pulsar complete in {elapsed:.2f}s", flush=True)


if __name__ == "__main__":
    main()
