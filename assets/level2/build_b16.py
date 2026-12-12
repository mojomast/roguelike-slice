"""Procedural hard-surface pixel-art enemies/boss for ART-B16P in assets/level2/.

Imports STYLE and mesh/render helpers from assets/level2/build.py (which in turn
imports assets/auditions/hardsurface_pixel/build.py) without modifying either file.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level2/build_b16.py
"""
import importlib.util
import math
import os
import time

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))


def _load_level2_build():
    spec = importlib.util.spec_from_file_location(
        "level2_build", os.path.join(HERE, "build.py")
    )
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


l2 = _load_level2_build()
hs = l2.hs

OUT_DIR = os.environ.get("LEVEL2_OUT", HERE)
l2.OUT_DIR = OUT_DIR
hs.OUT_DIR = OUT_DIR

STYLE = l2.STYLE
SEED = 2016

ASSETS = {
    "enemy_stalker": {"kind": "sprite", "size": (80, 64)},
    "boss_overseer": {"kind": "sprite", "size": (320, 320)},
    "boss_overseer_core": {"kind": "sprite", "size": (64, 64)},
    "b16_contact": {"kind": "sheet", "size": (1440, 860)},
}

IMAGE_CACHE = {}


def finish_asset(name, arr):
    os.makedirs(OUT_DIR, exist_ok=True)
    path = os.path.join(OUT_DIR, name + ".png")
    hs.write_png(path, arr)
    IMAGE_CACHE[name] = arr
    print("b16 rendered", name, arr.shape[1], arr.shape[0], flush=True)


def render_named(name):
    width, height = ASSETS[name]["size"]
    bpy.context.view_layer.update()
    hs.ortho_side_camera(width, height)
    hs.add_lights(hs.object_bounds_center())
    arr = hs.render_scene(width, height)
    finish_asset(name, arr)
    return arr


def build_enemy_stalker():
    """Hunched hunter drone with a single targeting eye and twin barrels, facing right (+X)."""
    hs.reset_scene()

    # Hunched forward-leaning armored chassis (arched back sloping into forward brow)
    hull = [
        (-2.15, -0.35), (-1.95, 0.72), (-1.05, 1.48), (0.35, 1.42),
        (1.45, 0.85), (1.72, 0.08), (1.28, -0.58), (0.15, -0.78),
        (-0.95, -0.55), (-1.65, -0.95), (-2.15, -0.72),
    ]
    hs.prism("stalker_hull", hull, 0.92, 0.0, "gunmetal", 0.07)

    # Red hunched dorsal carapace armor plates arched over the back
    carapace = [
        (-1.82, 0.52), (-1.05, 1.68), (0.42, 1.62), (1.42, 0.98),
        (0.95, 0.56), (-0.75, 0.82), (-1.45, 0.25),
    ]
    hs.prism("stalker_carapace", carapace, 0.44, -0.34, "enemy", 0.05)

    # Dorsal spine ridge / sensor crest on the hunch
    hs.box(
        "stalker_crest",
        (-0.38, -0.18, 1.56),
        (1.30, 0.34, 0.28),
        "steel",
        rot=(0.0, 0.14, 0.0),
        bevel=0.025,
    )
    hs.box(
        "stalker_crest_trim",
        (-0.28, -0.46, 1.24),
        (1.45, 0.14, 0.22),
        "light",
        rot=(0.0, 0.16, 0.0),
        bevel=0.015,
    )

    # Ventral hunter strut / tucked predatory lower fin
    ventral_fin = [
        (-1.55, -0.55), (-0.65, -0.45), (-0.25, -1.42), (-1.05, -1.52),
    ]
    hs.prism("stalker_ventral_fin", ventral_fin, 0.36, -0.14, "dark", 0.035)
    hs.box(
        "stalker_ventral_claw",
        (0.10, -0.22, -1.32),
        (0.75, 0.24, 0.26),
        "enemy",
        rot=(0.0, -0.25, 0.0),
        bevel=0.02,
    )

    # Single prominent targeting eye mounted in armored forward brow
    hs.cylinder("stalker_eye_housing", (0.88, -0.44, 0.42), 0.56, 0.38, "outline", "Y", 12, 0.03)
    hs.cylinder("stalker_eye_bezel", (0.90, -0.56, 0.42), 0.46, 0.20, "light", "Y", 12, 0.02)
    hs.sphere("stalker_eye_outer", (0.94, -0.64, 0.42), (0.36, 0.18, 0.36), "enemy_hot", 12, 6)
    hs.sphere("stalker_eye_pupil", (1.00, -0.74, 0.42), (0.17, 0.10, 0.17), "hot", 10, 6)

    # Under-slung weapon mount and twin parallel forward barrels (+X)
    hs.box("stalker_gun_mount", (0.95, -0.18, -0.62), (1.30, 0.62, 0.72), "steel", bevel=0.035)
    for tag, bz in (("top", -0.38), ("bot", -0.88)):
        hs.cylinder(f"stalker_barrel_{tag}", (1.98, -0.18, bz), 0.14, 1.55, "dark", "X", 10, 0.018)
        hs.box(f"stalker_collar_{tag}", (1.75, -0.22, bz), (0.28, 0.32, 0.34), "light", bevel=0.015)
        hs.cylinder(f"stalker_muzzle_{tag}", (2.68, -0.18, bz), 0.18, 0.24, "enemy", "X", 10, 0.015)
        hs.cylinder(f"stalker_tip_{tag}", (2.82, -0.18, bz), 0.10, 0.10, "hot", "X", 8, 0.008)

    # Glowing charge strip between twin barrels
    hs.box("stalker_charge_bar", (1.88, -0.32, -0.63), (1.10, 0.10, 0.12), "accent", bevel=0.008)

    # Flank armor vent and rear thruster tucked under the hunched tail
    hs.box("stalker_flank_vent", (-0.82, -0.50, 0.18), (0.78, 0.14, 0.44), "outline", bevel=0.015)
    hs.box("stalker_flank_glow", (-0.82, -0.56, 0.18), (0.52, 0.08, 0.14), "accent", bevel=0.008)
    hs.cylinder("stalker_thruster", (-2.22, 0.0, -0.12), 0.34, 0.46, "dark", "X", 10, 0.025)
    hs.cylinder("stalker_thruster_core", (-2.46, -0.02, -0.12), 0.22, 0.12, "accent", "X", 10, 0.01)
    hs.cylinder("stalker_thruster_hot", (-2.52, -0.04, -0.12), 0.12, 0.08, "hot", "X", 8, 0.008)

    return render_named("enemy_stalker")


def build_boss_overseer():
    """Floating eye-fortress with two side pods and a ring of armor plates, facing right (+X)."""
    hs.reset_scene()

    # Central armored fortress core chassis (octagonal/spherical hub)
    hs.sphere("ov_body_core", (0.0, 0.10, 0.0), (2.75, 1.35, 2.75), "gunmetal", 16, 10)
    hs.cylinder("ov_body_ring", (0.0, -0.18, 0.0), 2.95, 0.86, "dark", "Y", 16, 0.07)
    hs.cylinder("ov_eye_socket", (0.10, -0.62, 0.0), 2.38, 0.56, "outline", "Y", 16, 0.05)
    hs.cylinder("ov_eye_collar", (0.10, -0.82, 0.0), 2.12, 0.32, "steel", "Y", 16, 0.04)

    # Central glowing iris eye (biased slightly toward +X to reinforce right-facing focus)
    hs.sphere("ov_iris_outer", (0.16, -0.92, 0.0), (1.76, 0.38, 1.76), "enemy_hot", 18, 8)
    hs.cylinder("ov_iris_mid_ring", (0.20, -1.14, 0.0), 1.32, 0.18, "accent", "Y", 16, 0.02)
    hs.sphere("ov_iris_inner", (0.24, -1.20, 0.0), (0.94, 0.24, 0.94), "hot", 16, 8)
    # Dark vertical slit pupil inside the blazing iris
    hs.box("ov_iris_slit", (0.34, -1.36, 0.0), (0.30, 0.14, 1.26), "outline", bevel=0.02)
    hs.box("ov_iris_glint", (0.58, -1.38, 0.38), (0.22, 0.10, 0.22), "hot", bevel=0.01)

    # Radial iris shutter teeth around the central eye bezel
    for i in range(8):
        ang = i * math.tau / 8.0 + math.tau / 16.0
        dx, dz = math.cos(ang), math.sin(ang)
        hs.box(
            f"ov_shutter_tooth_{i}",
            (0.10 + dx * 1.98, -0.98, dz * 1.98),
            (0.42, 0.24, 0.24),
            "light",
            rot=(0.0, -ang, 0.0),
            bevel=0.02,
        )

    # Ring of 8 distinct segmented armor plates encircling the central eye
    num_plates = 8
    ring_r = 3.55
    for i in range(num_plates):
        ang = i * math.tau / num_plates
        dx, dz = math.cos(ang), math.sin(ang)
        px, pz = dx * ring_r, dz * ring_r
        # Mounting pylon connecting hub to each armor plate
        hs.box(
            f"ov_strut_{i}",
            (dx * 2.95, 0.02, dz * 2.95),
            (0.85, 0.56, 0.44),
            "dark",
            rot=(0.0, -ang, 0.0),
            bevel=0.03,
        )
        # Main armored plate block (tangential to the ring)
        is_cardinal = (i % 2 == 0)
        plate_thick = 0.92 if is_cardinal else 0.78
        plate_arc = 1.88 if is_cardinal else 1.64
        hs.box(
            f"ov_plate_base_{i}",
            (px, -0.10, pz),
            (plate_thick, 0.95, plate_arc),
            "gunmetal",
            rot=(0.0, -ang, 0.0),
            bevel=0.055,
        )
        # Red outer armor face on each ring plate
        hs.box(
            f"ov_plate_red_{i}",
            (dx * (ring_r + 0.16), -0.52, dz * (ring_r + 0.16)),
            (plate_thick * 0.72, 0.34, plate_arc * 0.78),
            "enemy",
            rot=(0.0, -ang, 0.0),
            bevel=0.04,
        )
        # Light steel trim rib on each plate
        hs.box(
            f"ov_plate_trim_{i}",
            (dx * (ring_r - 0.18), -0.64, dz * (ring_r - 0.18)),
            (0.22, 0.18, plate_arc * 0.64),
            "light",
            rot=(0.0, -ang, 0.0),
            bevel=0.02,
        )
        # Warm amber energy node on each armor plate
        hs.box(
            f"ov_plate_node_{i}",
            (dx * (ring_r + 0.04), -0.70, dz * (ring_r + 0.04)),
            (0.24, 0.12, 0.36),
            "accent",
            rot=(0.0, -ang, 0.0),
            bevel=0.012,
        )

    # Forward (+X) armored prow emitter / mandibles on the right side of the ring
    for sign, tag in ((1.0, "top"), (-1.0, "bot")):
        hs.box(
            f"ov_prow_jaw_{tag}",
            (4.55, -0.18, sign * 0.92),
            (1.35, 0.56, 0.54),
            "steel",
            rot=(0.0, sign * 0.16, 0.0),
            bevel=0.04,
        )
        hs.cylinder(
            f"ov_prow_emitter_{tag}",
            (5.28, -0.22, sign * 0.84),
            0.16,
            0.34,
            "hot",
            "X",
            10,
            0.012,
        )

    # Rear (-X) stabilizing thruster bank so right-facing (+X) silhouette is unmistakable
    for tz in (-0.95, 0.0, 0.95):
        rad = 0.42 if tz == 0.0 else 0.32
        hs.cylinder(f"ov_rear_thruster_{tz}", (-4.52, 0.0, tz), rad, 0.72, "dark", "X", 12, 0.03)
        hs.cylinder(f"ov_rear_glow_{tz}", (-4.88, -0.02, tz), rad * 0.64, 0.14, "accent", "X", 10, 0.01)
        hs.cylinder(f"ov_rear_hot_{tz}", (-4.94, -0.04, tz), rad * 0.32, 0.08, "hot", "X", 8, 0.008)

    # TWO SIDE PODS (upper +Z and lower -Z flanking the eye-fortress ring)
    for sign, tag in ((1.0, "top"), (-1.0, "bot")):
        pod_x = 0.45
        pod_z = sign * 5.05

        # Armored pylon & glowing energy conduit linking pod to main fortress ring
        hs.box(
            f"ov_pod_{tag}_pylon",
            (pod_x - 0.35, 0.05, sign * 4.18),
            (1.15, 0.62, 1.05),
            "dark",
            bevel=0.04,
        )
        hs.cylinder(
            f"ov_pod_{tag}_conduit",
            (pod_x + 0.25, -0.44, sign * 4.22),
            0.16,
            1.15,
            "accent",
            "Z",
            10,
            0.015,
        )

        # Pod armored hull
        pod_hull = [
            (pod_x - 2.25, pod_z - sign * 0.58),
            (pod_x - 1.55, pod_z + sign * 0.78),
            (pod_x + 1.45, pod_z + sign * 0.76),
            (pod_x + 2.45, pod_z + sign * 0.18),
            (pod_x + 2.45, pod_z - sign * 0.48),
            (pod_x + 1.15, pod_z - sign * 0.74),
            (pod_x - 1.75, pod_z - sign * 0.74),
        ]
        if sign < 0:
            pod_hull = list(reversed(pod_hull))
        hs.prism(f"ov_pod_{tag}_hull", pod_hull, 1.05, 0.0, "gunmetal", 0.075)

        # Red pod carapace armor and steel trim
        hs.box(
            f"ov_pod_{tag}_armor",
            (pod_x - 0.05, -0.48, pod_z + sign * 0.24),
            (3.10, 0.34, 0.72),
            "enemy",
            bevel=0.045,
        )
        hs.box(
            f"ov_pod_{tag}_trim",
            (pod_x - 0.15, -0.62, pod_z - sign * 0.32),
            (2.85, 0.18, 0.26),
            "light",
            bevel=0.02,
        )

        # Pod glowing sensor eye
        hs.sphere(
            f"ov_pod_{tag}_eye_outer",
            (pod_x + 0.85, -0.68, pod_z + sign * 0.08),
            (0.44, 0.18, 0.38),
            "enemy_hot",
            12,
            6,
        )
        hs.sphere(
            f"ov_pod_{tag}_eye_inner",
            (pod_x + 0.90, -0.78, pod_z + sign * 0.08),
            (0.20, 0.09, 0.18),
            "hot",
            10,
            6,
        )

        # Forward-facing pod twin cannons (+X)
        hs.box(
            f"ov_pod_{tag}_gun_housing",
            (pod_x + 2.52, -0.10, pod_z - sign * 0.08),
            (0.88, 0.56, 0.72),
            "outline",
            bevel=0.035,
        )
        hs.cylinder(
            f"ov_pod_{tag}_barrel_a",
            (pod_x + 3.25, -0.14, pod_z + sign * 0.14),
            0.14,
            1.10,
            "steel",
            "X",
            10,
            0.018,
        )
        hs.cylinder(
            f"ov_pod_{tag}_barrel_b",
            (pod_x + 3.25, -0.14, pod_z - sign * 0.24),
            0.14,
            1.10,
            "steel",
            "X",
            10,
            0.018,
        )
        hs.cylinder(
            f"ov_pod_{tag}_muzzle_a",
            (pod_x + 3.78, -0.14, pod_z + sign * 0.14),
            0.18,
            0.22,
            "enemy",
            "X",
            10,
            0.015,
        )
        hs.cylinder(
            f"ov_pod_{tag}_muzzle_b",
            (pod_x + 3.78, -0.14, pod_z - sign * 0.24),
            0.18,
            0.22,
            "hot",
            "X",
            10,
            0.012,
        )

        # Pod rear thruster (-X)
        hs.cylinder(
            f"ov_pod_{tag}_thruster",
            (pod_x - 2.38, 0.0, pod_z - sign * 0.12),
            0.30,
            0.48,
            "dark",
            "X",
            10,
            0.025,
        )
        hs.cylinder(
            f"ov_pod_{tag}_thruster_glow",
            (pod_x - 2.62, -0.02, pod_z - sign * 0.12),
            0.18,
            0.10,
            "accent",
            "X",
            8,
            0.01,
        )

    return render_named("boss_overseer")


def build_boss_overseer_core():
    """Glowing iris core matching boss_overseer's central eye, facing right (+X)."""
    hs.reset_scene()

    # Armored octagonal iris housing & collar
    hs.cylinder("core_outer_ring", (0.0, 0.0, 0.0), 1.56, 0.62, "dark", "Y", 12, 0.05)
    hs.cylinder("core_steel_bezel", (0.0, -0.24, 0.0), 1.38, 0.34, "steel", "Y", 12, 0.04)
    hs.cylinder("core_socket", (0.0, -0.38, 0.0), 1.18, 0.24, "outline", "Y", 12, 0.025)

    # Four cardinal red armor clamps around the iris core
    for i in range(4):
        ang = i * math.tau / 4.0
        dx, dz = math.cos(ang), math.sin(ang)
        hs.box(
            f"core_clamp_{i}",
            (dx * 1.46, -0.22, dz * 1.46),
            (0.46, 0.42, 0.64),
            "enemy",
            rot=(0.0, -ang, 0.0),
            bevel=0.03,
        )
        hs.box(
            f"core_clamp_trim_{i}",
            (dx * 1.34, -0.44, dz * 1.34),
            (0.20, 0.14, 0.42),
            "light",
            rot=(0.0, -ang, 0.0),
            bevel=0.015,
        )

    # Diagonal light-steel iris aperture blades
    for i in range(4):
        ang = i * math.tau / 4.0 + math.tau / 8.0
        dx, dz = math.cos(ang), math.sin(ang)
        hs.box(
            f"core_blade_{i}",
            (dx * 1.22, -0.46, dz * 1.22),
            (0.34, 0.20, 0.30),
            "light",
            rot=(0.0, -ang, 0.0),
            bevel=0.02,
        )

    # Glowing concentric iris layers and vertical pupil core
    hs.sphere("core_iris_outer", (0.04, -0.50, 0.0), (1.02, 0.28, 1.02), "enemy_hot", 14, 8)
    hs.cylinder("core_iris_mid", (0.06, -0.68, 0.0), 0.74, 0.14, "accent", "Y", 14, 0.015)
    hs.sphere("core_iris_hot", (0.08, -0.74, 0.0), (0.50, 0.18, 0.50), "hot", 12, 6)
    hs.box("core_pupil_slit", (0.12, -0.88, 0.0), (0.18, 0.10, 0.72), "outline", bevel=0.015)

    return render_named("boss_overseer_core")


def build_b16_contact():
    cw, ch = ASSETS["b16_contact"]["size"]
    canvas = np.zeros((ch, cw, 4), dtype=np.float32)
    bg_rgb = hs.color("sheet")
    canvas[:, :, 0] = bg_rgb[0]
    canvas[:, :, 1] = bg_rgb[1]
    canvas[:, :, 2] = bg_rgb[2]
    canvas[:, :, 3] = 1.0
    for y in range(0, ch, 16):
        canvas[y:y + 1, :, :3] *= 0.78

    # Left panel: boss_overseer (1x 320x320 and 1.5x 480x480)
    hs.fill_rect(canvas, 24, 24, 856, 812, (0.07, 0.08, 0.11, 0.90))
    # Top-right panel: enemy_stalker (1x 80x64 and 4x 320x256)
    hs.fill_rect(canvas, 904, 440, 512, 396, (0.07, 0.08, 0.11, 0.90))
    # Bottom-right panel: boss_overseer_core (1x 64x64 and 4x 256x256)
    hs.fill_rect(canvas, 904, 24, 512, 392, (0.07, 0.08, 0.11, 0.90))

    boss = IMAGE_CACHE["boss_overseer"]
    stalker = IMAGE_CACHE["enemy_stalker"]
    core = IMAGE_CACHE["boss_overseer_core"]

    # Boss at 1x (320x320) and 1.5x (480x480)
    hs.paste(canvas, boss, 40, 270)
    hs.paste(canvas, hs.resize_nearest(boss, 480, 480), 384, 190)

    # Stalker at 1x (80x64) and 4x (320x256)
    hs.paste(canvas, stalker, 936, 606)
    hs.paste(canvas, hs.resize_nearest(stalker, 320, 256), 1056, 510)

    # Core at 1x (64x64) and 4x (256x256)
    hs.paste(canvas, core, 956, 188)
    hs.paste(canvas, hs.resize_nearest(core, 256, 256), 1088, 92)

    finish_asset("b16_contact", canvas)
    return canvas


BUILDERS = {
    "enemy_stalker": build_enemy_stalker,
    "boss_overseer": build_boss_overseer,
    "boss_overseer_core": build_boss_overseer_core,
}


def main():
    t0 = time.monotonic()
    os.makedirs(OUT_DIR, exist_ok=True)
    for name, builder in BUILDERS.items():
        print("b16 building", name, flush=True)
        builder()
    print("b16 building b16_contact", flush=True)
    build_b16_contact()
    elapsed = time.monotonic() - t0
    print(f"b16 complete in {elapsed:.2f}s", flush=True)


if __name__ == "__main__":
    main()
