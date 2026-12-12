"""Procedural Level 2 hard-surface pixel B24 end-boss (boss_seraph_engine 384x288) and contact sheet.

Builds:
  - assets/level2/boss_seraph_engine.png (384x288, facing +X): hard-surface
    pixel radiant angelic war machine with a central reactor eye ringed by a
    segmented golden halo and two large symmetric segmented mechanical wings.
  - assets/level2/b24_contact.png (1640x960): review contact sheet comparing
    Level 1 neon and Level 2 hard-surface pixel boss_seraph_engine at 2x and 1x.

Imports helpers from assets/level2/build.py (and its hardsurface_pixel module)
without modifying them.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level2/build_b24.py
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

SEED = 2024
ASSETS = {
    "boss_seraph_engine": (384, 288),
}
CONTACT_NAME = "b24_contact"
CONTACT_SIZE = (1640, 960)
CONTACT_ZOOM = 2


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


def _build_wing(side):
    """Build one symmetric segmented mechanical wing (side = +1 upper, -1 lower)."""
    s = float(side)
    tag = "top" if side > 0 else "bot"

    # Heavy shoulder pauldron anchored to the central armored reactor hub
    pauldron = [
        (-2.20, s * 2.10),
        (1.30, s * 2.25),
        (2.15, s * 3.30),
        (0.75, s * 4.00),
        (-1.75, s * 3.90),
        (-2.65, s * 2.95),
    ]
    hs.prism(f"seraph_pauldron_{tag}", pauldron, 1.35, 0.05, "gunmetal", 0.07)
    hs.prism(
        f"seraph_pauldron_armor_{tag}",
        [
            (-1.80, s * 2.45),
            (1.05, s * 2.55),
            (1.55, s * 3.25),
            (0.45, s * 3.70),
            (-1.45, s * 3.60),
        ],
        0.55,
        -0.55,
        "enemy",
        0.05,
    )

    # Articulated inner and outer wing spars
    spar_in = [
        (-0.80, s * 3.55),
        (1.10, s * 3.65),
        (0.40, s * 5.45),
        (-1.45, s * 5.60),
        (-2.20, s * 4.70),
    ]
    hs.prism(f"seraph_spar_in_{tag}", spar_in, 1.05, -0.05, "steel", 0.06)

    spar_out = [
        (-1.25, s * 5.20),
        (0.55, s * 5.25),
        (3.85, s * 6.35),
        (2.80, s * 6.60),
        (-1.60, s * 6.10),
        (-3.45, s * 5.75),
    ]
    hs.prism(f"seraph_spar_out_{tag}", spar_out, 0.86, -0.10, "light", 0.05)

    # Glowing amber mechanical pivot joints at shoulder, elbow, and wrist
    for j_idx, (jx, jz, jr) in enumerate((
        (-0.20, s * 3.10, 0.48),
        (-0.55, s * 5.40, 0.44),
        (2.25, s * 6.05, 0.34),
    )):
        hs.cylinder(f"seraph_joint_housing_{tag}_{j_idx}", (jx, -0.58, jz), jr, 0.42, "dark", "Y", 12, 0.03)
        hs.cylinder(f"seraph_joint_glow_{tag}_{j_idx}", (jx, -0.78, jz), jr * 0.62, 0.18, "accent", "Y", 10, 0.015)
        hs.cylinder(f"seraph_joint_hot_{tag}_{j_idx}", (jx, -0.86, jz), jr * 0.32, 0.10, "hot", "Y", 8, 0.01)

    # 7 large segmented mechanical feather blades fanning symmetrically
    # (root_x, root_z, tip_x, tip_z, half_width, armor_mat, vane_mat)
    feathers = (
        # Forward-swept lance pinions (+X)
        (1.65, s * 3.50, 6.20, s * 5.15, 0.56, "light", "hot"),
        (0.75, s * 4.50, 6.85, s * 6.30, 0.52, "steel", "accent"),
        # High apex pinion
        (-0.65, s * 5.35, -3.20, s * 6.60, 0.58, "light", "accent"),
        # Swept-back primary mechanical wing feathers (-X)
        (-1.60, s * 5.05, -6.20, s * 6.15, 0.62, "steel", "hot"),
        (-2.05, s * 4.10, -7.75, s * 4.75, 0.64, "light", "accent"),
        (-2.15, s * 2.95, -8.15, s * 2.90, 0.58, "steel", "hot"),
        (-1.95, s * 1.90, -6.85, s * 1.30, 0.50, "gunmetal", "glass"),
    )

    for idx, (rx, rz, tx, tz, hw, armor_mat, vane_mat) in enumerate(feathers):
        dx = tx - rx
        dz = tz - rz
        length = math.hypot(dx, dz)
        ux, uz = dx / length, dz / length
        nx, nz = -uz, ux
        mx1, mz1 = rx + dx * 0.28, rz + dz * 0.28
        mx2, mz2 = rx + dx * 0.72, rz + dz * 0.72

        blade = [
            (rx + nx * (hw * 0.46), rz + nz * (hw * 0.46)),
            (mx1 + nx * hw, mz1 + nz * hw),
            (mx2 + nx * (hw * 0.74), mz2 + nz * (hw * 0.74)),
            (tx, tz),
            (mx2 - nx * (hw * 0.62), mz2 - nz * (hw * 0.62)),
            (mx1 - nx * (hw * 0.84), mz1 - nz * (hw * 0.84)),
            (rx - nx * (hw * 0.42), rz - nz * (hw * 0.42)),
        ]
        hs.prism(
            f"seraph_feather_{tag}_{idx}",
            blade,
            0.92 - idx * 0.04,
            0.12 - idx * 0.02,
            armor_mat,
            0.05,
        )

        # Crimson mechanical segment plate over the inner half of alternating feathers
        seg_plate = [
            (rx + nx * (hw * 0.40), rz + nz * (hw * 0.40)),
            (mx1 + nx * (hw * 0.80), mz1 + nz * (hw * 0.80)),
            (rx + dx * 0.52 + nx * (hw * 0.62), rz + dz * 0.52 + nz * (hw * 0.62)),
            (rx + dx * 0.52 - nx * (hw * 0.54), rz + dz * 0.52 - nz * (hw * 0.54)),
            (mx1 - nx * (hw * 0.68), mz1 - nz * (hw * 0.68)),
            (rx - nx * (hw * 0.36), rz - nz * (hw * 0.36)),
        ]
        hs.prism(
            f"seraph_feather_seg_{tag}_{idx}",
            seg_plate,
            0.34,
            -0.36,
            "enemy" if idx % 2 == 0 else "dark",
            0.03,
        )

        # Radiant plasma energy vein running down the center of each mechanical pinion
        ang = math.atan2(dz, dx)
        cx = rx + dx * 0.54
        cz = rz + dz * 0.54
        hs.box(
            f"seraph_feather_vein_{tag}_{idx}",
            (cx, -0.52, cz),
            (length * 0.64, 0.24, hw * 0.34),
            vane_mat,
            rot=(0.0, -ang, 0.0),
            bevel=0.02,
        )
        # Bright emitter tip on each wing pinion
        hs.sphere(
            f"seraph_feather_tip_{tag}_{idx}",
            (tx - ux * 0.24, -0.46, tz - uz * 0.24),
            (0.24, 0.20, 0.24),
            "hot",
            8,
            6,
        )


def build_boss_seraph_engine():
    """384x288 hard-surface pixel radiant angelic war machine facing +X."""
    hs.reset_scene()

    # 1. Two large symmetric segmented mechanical wings
    for side in (1, -1):
        _build_wing(side)

    # 2. Central armored cathedral chassis & reactor hub
    hs.sphere("seraph_core_body", (0.0, 0.20, 0.0), (2.95, 1.45, 2.95), "gunmetal", 16, 10)
    hs.cylinder("seraph_core_ring", (0.0, -0.18, 0.0), 3.15, 0.92, "dark", "Y", 16, 0.07)

    # 3. Forward (+X) twin angelic prow mandibles & nose emitter spire
    for side in (1, -1):
        s = float(side)
        tag = "top" if side > 0 else "bot"
        prow = [
            (2.70, s * 1.45),
            (6.20, s * 0.85),
            (7.85, s * 0.40),
            (6.60, s * 0.18),
            (3.25, s * 0.60),
        ]
        hs.prism(f"seraph_prow_{tag}", prow, 1.05, -0.10, "steel", 0.06)
        hs.box(
            f"seraph_prow_armor_{tag}",
            (4.95, -0.56, s * 0.72),
            (2.85, 0.32, 0.46),
            "enemy",
            rot=(0.0, s * 0.16, 0.0),
            bevel=0.03,
        )
        hs.cylinder(
            f"seraph_prow_tip_{tag}",
            (7.75, -0.34, s * 0.38),
            0.22,
            0.48,
            "hot",
            "X",
            10,
            0.015,
        )

    # Central forward targeting lance on +X nose
    hs.box("seraph_nose_spire", (4.85, -0.22, 0.0), (3.10, 0.62, 0.46), "light", bevel=0.04)
    hs.cylinder("seraph_nose_muzzle", (6.52, -0.24, 0.0), 0.20, 0.36, "glass", "X", 10, 0.015)

    # 4. Rear (-X) triple cathedral thruster bank (unmistakable +X facing)
    rear_keel = [
        (-3.20, 1.10),
        (-5.25, 0.62),
        (-6.05, 0.00),
        (-5.25, -0.62),
        (-3.20, -1.10),
    ]
    hs.prism("seraph_rear_keel", rear_keel, 1.15, 0.05, "dark", 0.06)
    for idx, (tz, rad, xoff) in enumerate((
        (0.00, 0.56, -5.85),
        (0.88, 0.38, -5.20),
        (-0.88, 0.38, -5.20),
    )):
        hs.cylinder(f"seraph_thruster_{idx}", (xoff, -0.04, tz), rad, 0.84, "gunmetal", "X", 12, 0.03)
        hs.cylinder(f"seraph_thruster_glow_{idx}", (xoff - 0.44, -0.06, tz), rad * 0.68, 0.22, "accent", "X", 10, 0.012)
        hs.cylinder(f"seraph_thruster_hot_{idx}", (xoff - 0.56, -0.08, tz), rad * 0.36, 0.14, "hot", "X", 8, 0.01)

    # 5. Radiant Segmented Sacred Halo encircling the central reactor eye
    halo_count = 12
    halo_r = 3.75
    for i in range(halo_count):
        ang = i * math.tau / halo_count
        dx, dz = math.cos(ang), math.sin(ang)
        px, pz = dx * halo_r, dz * halo_r
        # Mounting strut connecting reactor hub to halo ring
        hs.box(
            f"seraph_halo_strut_{i}",
            (dx * 3.15, -0.04, dz * 3.15),
            (0.90, 0.52, 0.34),
            "dark",
            rot=(0.0, -ang, 0.0),
            bevel=0.025,
        )
        # Interlocking halo armor segment
        is_cardinal = (i % 3 == 0)
        seg_thick = 0.72 if is_cardinal else 0.58
        seg_arc = 1.48 if is_cardinal else 1.28
        hs.box(
            f"seraph_halo_base_{i}",
            (px, -0.24, pz),
            (seg_thick, 0.78, seg_arc),
            "light" if is_cardinal else "steel",
            rot=(0.0, -ang, 0.0),
            bevel=0.045,
        )
        # Radiant golden-amber halo emitter strip on the front face
        hs.box(
            f"seraph_halo_glow_{i}",
            (dx * (halo_r + 0.04), -0.66, dz * (halo_r + 0.04)),
            (seg_thick * 0.56, 0.24, seg_arc * 0.82),
            "hot" if is_cardinal else "accent",
            rot=(0.0, -ang, 0.0),
            bevel=0.02,
        )
        # Outward-projecting halo crown spoke ray
        ray_len = 0.92 if is_cardinal else 0.54
        hs.box(
            f"seraph_halo_ray_{i}",
            (dx * (halo_r + 0.44 + ray_len * 0.35), -0.58, dz * (halo_r + 0.44 + ray_len * 0.35)),
            (ray_len, 0.24, 0.26 if is_cardinal else 0.18),
            "hot" if is_cardinal else "accent",
            rot=(0.0, -ang, 0.0),
            bevel=0.015,
        )

    # 6. Central Reactor Eye (gazing right +X, ringed by the halo)
    hs.cylinder("seraph_eye_socket", (0.12, -0.66, 0.0), 2.52, 0.58, "outline", "Y", 18, 0.05)
    hs.cylinder("seraph_eye_collar", (0.12, -0.88, 0.0), 2.24, 0.34, "light", "Y", 18, 0.04)

    # Radial iris shutter teeth
    for i in range(8):
        ang = i * math.tau / 8.0 + math.tau / 16.0
        dx, dz = math.cos(ang), math.sin(ang)
        hs.box(
            f"seraph_eye_tooth_{i}",
            (0.12 + dx * 2.08, -1.04, dz * 2.08),
            (0.46, 0.24, 0.28),
            "enemy",
            rot=(0.0, -ang, 0.0),
            bevel=0.02,
        )

    # Blazing multi-layered reactor iris shifted slightly toward +X
    hs.sphere("seraph_iris_outer", (0.22, -0.96, 0.0), (1.84, 0.38, 1.84), "enemy_hot", 18, 8)
    hs.cylinder("seraph_iris_mid", (0.28, -1.18, 0.0), 1.40, 0.20, "accent", "Y", 16, 0.02)
    hs.sphere("seraph_iris_inner", (0.34, -1.26, 0.0), (0.98, 0.24, 0.98), "hot", 16, 8)
    # Dark vertical angelic slit pupil & bright glint
    hs.box("seraph_iris_pupil", (0.44, -1.42, 0.0), (0.32, 0.14, 1.30), "outline", bevel=0.02)
    hs.box("seraph_iris_glint", (0.68, -1.44, 0.42), (0.24, 0.10, 0.24), "hot", bevel=0.01)

    return _render_asset("boss_seraph_engine")


def build_b24_contact(l2_sprites):
    """Contact sheet comparing Level 1 neon and Level 2 pixel boss_seraph_engine at 2x and 1x."""
    l1_path = os.path.join(L1_EXTRAS_DIR, "boss_seraph_engine.png")
    if not os.path.isfile(l1_path):
        raise FileNotFoundError("missing Level 1 PNG for contact sheet: " + l1_path)
    l1_arr = load_png_rgba(l1_path)
    l2_arr = l2_sprites["boss_seraph_engine"]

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
    panel_w, panel_h = 784, 912
    left_x, right_x, panel_y = 24, 832, 24
    hs.fill_rect(canvas, left_x, panel_y, panel_w, panel_h, (0.04, 0.03, 0.08, 0.92))
    hs.fill_rect(canvas, right_x, panel_y, panel_w, panel_h, (0.07, 0.08, 0.11, 0.92))

    # Top accent stripes identifying each style panel
    hs.fill_rect(canvas, left_x, panel_y + panel_h - 6, panel_w, 6, (0.0, 0.92, 1.0, 1.0))
    hs.fill_rect(canvas, right_x, panel_y + panel_h - 6, panel_w, 6, (0.85, 0.22, 0.18, 1.0))

    # Center vertical divider & horizontal divider between 2x (top) and 1x (bottom)
    hs.fill_rect(canvas, cw // 2 - 2, panel_y, 4, panel_h, (0.25, 0.28, 0.36, 0.90))
    hs.fill_rect(canvas, left_x + 16, 336, panel_w - 32, 2, (0.20, 0.22, 0.32, 0.85))
    hs.fill_rect(canvas, right_x + 16, 336, panel_w - 32, 2, (0.24, 0.26, 0.34, 0.85))

    sw, sh = ASSETS["boss_seraph_engine"]
    zw, zh = sw * CONTACT_ZOOM, sh * CONTACT_ZOOM

    for px, arr in ((left_x, l1_arr), (right_x, l2_arr)):
        # Upper section: 2x nearest-neighbor zoom (768x576)
        x_2x = px + (panel_w - zw) // 2
        y_2x = 348
        hs.paste(canvas, hs.resize_nearest(arr, zw, zh), x_2x, y_2x)
        # Lower section: native 1x (384x288)
        x_1x = px + (panel_w - sw) // 2
        y_1x = 36
        hs.paste(canvas, arr, x_1x, y_1x)

    level2_build.finish_asset(CONTACT_NAME, canvas)
    return canvas


def main():
    t0 = time.monotonic()
    os.makedirs(OUT_DIR, exist_ok=True)
    l2_sprites = {}
    print("level2 building boss_seraph_engine", flush=True)
    l2_sprites["boss_seraph_engine"] = build_boss_seraph_engine()
    print("level2 building", CONTACT_NAME, flush=True)
    build_b24_contact(l2_sprites)
    elapsed = time.monotonic() - t0
    print(f"level2 b24 complete in {elapsed:.2f}s", flush=True)


if __name__ == "__main__":
    main()
