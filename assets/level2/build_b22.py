"""Procedural Level 2 hard-surface pixel-art B22 assets and contact sheet.

Builds:
  - assets/level2/boss_hive_mother.png (288x224, facing +X): bloated insectoid
    mothership with two glowing egg sacs on its flanks and a ribbed carapace.
  - assets/level2/enemy_orbiter.png (64x64, symmetric): compact four-armed
    emitter drone with a glowing hub.
  - assets/level2/b22_contact.png (1440x860): side-by-side contact sheet
    showing all four B22 sprites (Level 1 neon and Level 2 pixel) at zoomed
    and 1x native scales.

Imports STYLE and mesh/render helpers from assets/level2/build.py (which in
turn imports assets/auditions/hardsurface_pixel/build.py) without modifying
either file.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level2/build_b22.py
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
    spec = importlib.util.spec_from_file_location(
        "level2_build", os.path.join(HERE, "build.py")
    )
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


level2_build = _load_level2_build()
hs = level2_build.hs

OUT_DIR = os.environ.get("LEVEL2_OUT", HERE)
level2_build.OUT_DIR = OUT_DIR
hs.OUT_DIR = OUT_DIR

STYLE = level2_build.STYLE
SEED = 2202

ASSETS = {
    "boss_hive_mother": {"kind": "sprite", "size": (288, 224)},
    "enemy_orbiter": {"kind": "sprite", "size": (64, 64)},
    "b22_contact": {"kind": "sheet", "size": (1440, 860)},
}

IMAGE_CACHE = {}


def load_png_rgba(path):
    """Load a PNG as a float32 (H, W, 4) array in [0, 1] via Blender."""
    img = bpy.data.images.load(path, check_existing=False)
    arr = np.empty(len(img.pixels), dtype=np.float32)
    img.pixels.foreach_get(arr)
    arr = arr.reshape((img.size[1], img.size[0], 4)).copy()
    bpy.data.images.remove(img)
    return arr


def finish_asset(name, arr):
    os.makedirs(OUT_DIR, exist_ok=True)
    path = os.path.join(OUT_DIR, name + ".png")
    hs.write_png(path, arr)
    IMAGE_CACHE[name] = arr
    print("b22 rendered", name, arr.shape[1], arr.shape[0], flush=True)


def render_named(name):
    width, height = ASSETS[name]["size"]
    bpy.context.view_layer.update()
    hs.ortho_side_camera(width, height)
    hs.add_lights(hs.object_bounds_center())
    arr = hs.render_scene(width, height)
    finish_asset(name, arr)
    return arr


def build_boss_hive_mother():
    """288x224 bloated insectoid mothership with two glowing flank egg sacs and ribbed carapace, facing +X."""
    hs.reset_scene()

    # 1. Rear (-X) segmented ovipositor tail and brood thrusters
    tail_poly = [
        (-4.95, 0.00),
        (-4.35, 0.72),
        (-3.35, 1.25),
        (-3.35, -1.25),
        (-4.35, -0.72),
    ]
    hs.prism("hive_tail", tail_poly, 0.96, 0.0, "dark", 0.06)
    hs.cylinder("hive_tail_nozzle", (-4.95, 0.0, 0.0), 0.36, 0.62, "outline", "X", 10, 0.025)
    hs.cylinder("hive_tail_glow", (-5.26, -0.02, 0.0), 0.24, 0.14, "accent", "X", 10, 0.01)
    hs.cylinder("hive_tail_hot", (-5.32, -0.04, 0.0), 0.12, 0.08, "hot", "X", 8, 0.008)

    # 2. Bloated insectoid abdomen and thorax main hull
    hull_poly = [
        (-3.85, 0.95),
        (-2.95, 2.05),
        (-1.50, 2.52),
        (0.15, 2.42),
        (1.65, 1.98),
        (2.85, 1.32),
        (3.65, 0.56),
        (3.85, 0.00),
        (3.65, -0.56),
        (2.85, -1.32),
        (1.65, -1.98),
        (0.15, -2.42),
        (-1.50, -2.52),
        (-2.95, -2.05),
        (-3.85, -0.95),
    ]
    hs.prism("hive_hull", hull_poly, 1.72, 0.0, "gunmetal", 0.10)

    # Red chitinous dorsal/ventral carapace armor plates
    for sign, tag in ((1.0, "top"), (-1.0, "bot")):
        plate = [
            (-3.25, sign * 0.95),
            (-2.35, sign * 2.15),
            (0.05, sign * 2.38),
            (2.15, sign * 1.65),
            (2.75, sign * 0.88),
            (1.45, sign * 0.72),
            (-2.45, sign * 0.72),
        ]
        if sign < 0:
            plate = list(reversed(plate))
        hs.prism(f"hive_carapace_{tag}", plate, 0.52, -0.68, "enemy", 0.06)

    # 3. Ribbed carapace: 6 heavy arched armor ribs wrapping across the bloated body
    rib_xs = (-2.95, -2.05, -1.10, -0.15, 0.80, 1.72)
    for idx, rx in enumerate(rib_xs):
        norm = (rx + 0.45) / 3.85
        rib_h = 4.65 * math.sqrt(max(0.24, 1.0 - 0.68 * norm * norm))
        hs.box(
            f"hive_rib_base_{idx}",
            (rx, -0.82, 0.0),
            (0.46, 0.44, rib_h),
            "steel",
            bevel=0.04,
        )
        hs.box(
            f"hive_rib_ridge_{idx}",
            (rx + 0.06, -1.04, 0.0),
            (0.22, 0.20, rib_h * 0.92),
            "light",
            bevel=0.02,
        )
        # Dorsal & ventral chitinous ridge spikes on each rib
        for sign, tag in ((1.0, "top"), (-1.0, "bot")):
            hs.box(
                f"hive_rib_knob_{idx}_{tag}",
                (rx - 0.04, -0.78, sign * (rib_h * 0.48)),
                (0.32, 0.30, 0.28),
                "dark",
                bevel=0.025,
            )

    # Recessed central brood reactor vent along the thorax midline
    hs.box("hive_mid_recess", (0.75, -0.96, 0.0), (2.20, 0.24, 0.92), "outline", bevel=0.025)
    hs.sphere("hive_core_outer", (1.05, -1.06, 0.0), (0.82, 0.26, 0.62), "enemy_hot", 14, 8)
    hs.sphere("hive_core_inner", (1.12, -1.18, 0.0), (0.42, 0.16, 0.32), "hot", 12, 6)

    # 4. Two prominent glowing egg sacs on the upper (+Z) and lower (-Z) flanks
    for sign, tag in ((1.0, "top"), (-1.0, "bot")):
        sac_x = -0.75
        sac_z = sign * 2.75

        # Heavy dark-steel flank cradle holding each egg sac
        hs.box(
            f"hive_sac_cradle_{tag}",
            (sac_x, -0.15, sign * 2.18),
            (4.15, 1.05, 0.92),
            "dark",
            bevel=0.06,
        )
        hs.box(
            f"hive_sac_trim_{tag}",
            (sac_x, -0.68, sign * 2.02),
            (3.75, 0.26, 0.30),
            "light",
            bevel=0.025,
        )

        # Bulging glowing egg sac body
        hs.sphere(
            f"hive_sac_shell_{tag}",
            (sac_x, -0.35, sac_z),
            (2.25, 0.85, 1.22),
            "enemy_hot",
            18,
            10,
        )
        hs.sphere(
            f"hive_sac_glow_{tag}",
            (sac_x, -0.82, sac_z + sign * 0.08),
            (1.92, 0.42, 0.96),
            "accent",
            16,
            8,
        )

        # Individual glowing egg clusters visible inside each flank sac
        egg_offsets = (
            (-1.12, sign * 0.06, 0.36),
            (-0.24, sign * 0.22, 0.44),
            (0.68, sign * 0.12, 0.38),
            (1.38, -sign * 0.08, 0.28),
        )
        for e_idx, (dx, dz, rad) in enumerate(egg_offsets):
            hs.sphere(
                f"hive_egg_{tag}_{e_idx}",
                (sac_x + dx, -1.16, sac_z + dz),
                (rad * 1.12, 0.22, rad),
                "hot",
                12,
                6,
            )

        # Chitinous clamping ribs arching over the glowing sac
        for r_idx, sx in enumerate((sac_x - 1.15, sac_x + 0.02, sac_x + 1.12)):
            hs.box(
                f"hive_sac_strap_{tag}_{r_idx}",
                (sx, -1.10, sac_z - sign * 0.04),
                (0.28, 0.26, 2.20),
                "outline",
                bevel=0.02,
            )
            hs.box(
                f"hive_sac_strap_hi_{tag}_{r_idx}",
                (sx + 0.04, -1.24, sac_z - sign * 0.04),
                (0.14, 0.12, 1.98),
                "enemy",
                bevel=0.015,
            )

    # 5. Insectoid armored head, glowing compound eyes, and twin mandibles facing +X
    head_poly = [
        (2.45, 1.18),
        (3.75, 0.96),
        (4.35, 0.36),
        (4.35, -0.36),
        (3.75, -0.96),
        (2.45, -1.18),
    ]
    hs.prism("hive_head", head_poly, 1.24, -0.10, "steel", 0.07)
    hs.box("hive_head_crest", (3.35, -0.66, 0.0), (1.35, 0.34, 1.56), "enemy", bevel=0.04)

    # Compound eyes on the forward brow (+X)
    for sign, tag in ((1.0, "top"), (-1.0, "bot")):
        hs.sphere(
            f"hive_eye_outer_{tag}",
            (3.75, -0.82, sign * 0.48),
            (0.42, 0.22, 0.28),
            "enemy_hot",
            12,
            6,
        )
        hs.sphere(
            f"hive_eye_hot_{tag}",
            (3.86, -0.96, sign * 0.48),
            (0.20, 0.12, 0.14),
            "hot",
            10,
            6,
        )

    # Forward curved pincer mandibles pointing +X
    for sign, tag in ((1.0, "top"), (-1.0, "bot")):
        mandible = [
            (3.65, sign * 0.92),
            (4.92, sign * 1.08),
            (5.45, sign * 0.52),
            (4.65, sign * 0.58),
            (3.85, sign * 0.44),
        ]
        if sign < 0:
            mandible = list(reversed(mandible))
        hs.prism(f"hive_mandible_{tag}", mandible, 0.62, -0.22, "dark", 0.04)
        hs.box(
            f"hive_mandible_edge_{tag}",
            (4.78, -0.54, sign * 0.72),
            (0.95, 0.18, 0.22),
            "light",
            rot=(0.0, sign * 0.24, 0.0),
            bevel=0.02,
        )
        # Forward-swept sensor feeler
        hs.box(
            f"hive_antenna_{tag}",
            (3.82, -0.34, sign * 1.52),
            (1.38, 0.24, 0.22),
            "steel",
            rot=(0.0, -sign * 0.34, 0.0),
            bevel=0.02,
        )

    return render_named("boss_hive_mother")


def build_enemy_orbiter():
    """64x64 compact four-armed emitter drone with a glowing hub, symmetric."""
    hs.reset_scene()

    # 1. Central octagonal armored hub casing
    hs.cylinder("orbiter_hub_outer", (0.0, 0.0, 0.0), 1.06, 0.66, "gunmetal", "Y", 8, 0.05)
    hs.cylinder("orbiter_hub_ring", (0.0, -0.28, 0.0), 0.94, 0.32, "steel", "Y", 8, 0.035)
    hs.cylinder("orbiter_hub_socket", (0.0, -0.44, 0.0), 0.72, 0.20, "outline", "Y", 12, 0.02)

    # 2. Four symmetric emitter arms radiating along +X, +Z, -X, -Z
    for idx in range(4):
        ang = idx * math.tau / 4.0
        dx, dz = math.cos(ang), math.sin(ang)

        # Heavy armored arm strut
        hs.box(
            f"orbiter_arm_base_{idx}",
            (dx * 1.24, -0.06, dz * 1.24),
            (0.96, 0.56, 0.56),
            "dark",
            rot=(0.0, -ang, 0.0),
            bevel=0.035,
        )
        # Red armor plate along each arm
        hs.box(
            f"orbiter_arm_plate_{idx}",
            (dx * 1.22, -0.36, dz * 1.22),
            (0.74, 0.22, 0.42),
            "enemy",
            rot=(0.0, -ang, 0.0),
            bevel=0.025,
        )
        # Bright metallic emitter collar
        hs.box(
            f"orbiter_arm_collar_{idx}",
            (dx * 1.56, -0.32, dz * 1.56),
            (0.24, 0.34, 0.46),
            "light",
            rot=(0.0, -ang, 0.0),
            bevel=0.02,
        )
        # Glowing emitter tip on each arm
        hs.sphere(
            f"orbiter_tip_outer_{idx}",
            (dx * 1.82, -0.26, dz * 1.82),
            (0.26, 0.24, 0.26),
            "accent",
            10,
            6,
        )
        hs.sphere(
            f"orbiter_tip_hot_{idx}",
            (dx * 1.88, -0.42, dz * 1.88),
            (0.14, 0.14, 0.14),
            "hot",
            8,
            6,
        )

    # 3. Four symmetric diagonal stabilizer brackets around the central hub
    for idx in range(4):
        ang = idx * math.tau / 4.0 + math.pi / 4.0
        dx, dz = math.cos(ang), math.sin(ang)
        hs.box(
            f"orbiter_diag_brace_{idx}",
            (dx * 1.02, -0.18, dz * 1.02),
            (0.42, 0.34, 0.28),
            "light",
            rot=(0.0, -ang, 0.0),
            bevel=0.02,
        )

    # 4. Glowing central hub core
    hs.sphere("orbiter_core_outer", (0.0, -0.54, 0.0), (0.62, 0.26, 0.62), "enemy_hot", 14, 8)
    hs.cylinder("orbiter_core_mid", (0.0, -0.72, 0.0), 0.44, 0.14, "accent", "Y", 14, 0.015)
    hs.sphere("orbiter_core_hot", (0.0, -0.78, 0.0), (0.28, 0.14, 0.28), "hot", 12, 6)

    return render_named("enemy_orbiter")


def build_b22_contact():
    """Side-by-side contact sheet showing all four B22 sprites (Level 1 neon + Level 2 pixel)."""
    l1_boss_path = os.path.join(L1_EXTRAS_DIR, "boss_hive_mother.png")
    l1_orb_path = os.path.join(L1_EXTRAS_DIR, "enemy_orbiter.png")
    for path in (l1_boss_path, l1_orb_path):
        if not os.path.isfile(path):
            raise FileNotFoundError("missing Level 1 B22 sprite for contact sheet: " + path)

    l1_boss = load_png_rgba(l1_boss_path)
    l1_orb = load_png_rgba(l1_orb_path)
    l2_boss = IMAGE_CACHE["boss_hive_mother"]
    l2_orb = IMAGE_CACHE["enemy_orbiter"]

    cw, ch = ASSETS["b22_contact"]["size"]
    canvas = np.zeros((ch, cw, 4), dtype=np.float32)
    bg_rgb = hs.color("sheet")
    canvas[:, :, 0] = bg_rgb[0]
    canvas[:, :, 1] = bg_rgb[1]
    canvas[:, :, 2] = bg_rgb[2]
    canvas[:, :, 3] = 1.0
    for y in range(0, ch, 16):
        canvas[y : y + 1, :, :3] *= 0.78

    # Two side-by-side review panels: Left = Level 1 neon, Right = Level 2 pixel
    panel_w, panel_h = 684, 812
    left_x, right_x, panel_y = 24, 732, 24
    hs.fill_rect(canvas, left_x, panel_y, panel_w, panel_h, (0.04, 0.03, 0.08, 0.92))
    hs.fill_rect(canvas, right_x, panel_y, panel_w, panel_h, (0.07, 0.08, 0.11, 0.92))

    # Top accent stripes identifying each art style
    hs.fill_rect(canvas, left_x, panel_y + panel_h - 6, panel_w, 6, (0.0, 0.92, 1.0, 1.0))
    hs.fill_rect(canvas, right_x, panel_y + panel_h - 6, panel_w, 6, (0.94, 0.24, 0.06, 1.0))

    # Horizontal sub-divider inside each panel separating zoomed boss from 1x + orbiter row
    for px in (left_x, right_x):
        hs.fill_rect(canvas, px + 16, 408, panel_w - 32, 2, (0.24, 0.28, 0.36, 0.75))

    # Center vertical divider
    hs.fill_rect(canvas, cw // 2 - 2, panel_y, 4, panel_h, (0.25, 0.28, 0.36, 0.90))

    for px, boss_arr, orb_arr in ((left_x, l1_boss, l1_orb), (right_x, l2_boss, l2_orb)):
        # Top half: boss_hive_mother at 1.5x (432x336)
        boss_zoom = hs.resize_nearest(boss_arr, 432, 336)
        hs.paste(canvas, boss_zoom, px + (panel_w - 432) // 2, 444)

        # Bottom half: boss_hive_mother 1x (288x224), enemy_orbiter 3x (192x192), enemy_orbiter 1x (64x64)
        hs.paste(canvas, boss_arr, px + 28, 100)
        hs.paste(canvas, hs.resize_nearest(orb_arr, 192, 192), px + 348, 116)
        hs.paste(canvas, orb_arr, px + 576, 180)

    finish_asset("b22_contact", canvas)
    return canvas


BUILDERS = {
    "boss_hive_mother": build_boss_hive_mother,
    "enemy_orbiter": build_enemy_orbiter,
}


def main():
    t0 = time.monotonic()
    os.makedirs(OUT_DIR, exist_ok=True)
    for name, builder in BUILDERS.items():
        print("b22 building", name, flush=True)
        builder()
    print("b22 building b22_contact", flush=True)
    build_b22_contact()
    elapsed = time.monotonic() - t0
    print(f"b22 complete in {elapsed:.2f}s", flush=True)


if __name__ == "__main__":
    main()
