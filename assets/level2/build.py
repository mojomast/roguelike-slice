"""Procedural hard-surface pixel-art enemies for Level 2.

Imports STYLE and mesh/render helpers from assets/auditions/hardsurface_pixel/build.py
so palette, bevels, lighting, and 4x pixel_scale match the audition art set.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level2/build.py
"""
import math
import os
import sys
import time

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
HS_DIR = os.path.abspath(os.path.join(HERE, "..", "auditions", "hardsurface_pixel"))
if HS_DIR not in sys.path:
    sys.path.insert(0, HS_DIR)
import build as hs  # noqa: E402

OUT_DIR = os.environ.get("LEVEL2_OUT", HERE)
hs.OUT_DIR = OUT_DIR

STYLE = hs.STYLE
SEED = 2042

ASSETS = {
    "enemy_carrier": {"kind": "sprite", "size": (128, 64)},
    "enemy_mine": {"kind": "sprite", "size": (64, 64)},
    "enemy_sniper": {"kind": "sprite", "size": (96, 48)},
    "boss_gatekeeper": {"kind": "sprite", "size": (384, 256)},
    "contact_sheet": {"kind": "sheet", "size": (1440, 860)},
}

IMAGE_CACHE = {}


def finish_asset(name, arr):
    os.makedirs(OUT_DIR, exist_ok=True)
    path = os.path.join(OUT_DIR, name + ".png")
    hs.write_png(path, arr)
    IMAGE_CACHE[name] = arr
    print("level2 rendered", name, arr.shape[1], arr.shape[0], flush=True)


def render_named(name):
    width, height = ASSETS[name]["size"]
    bpy.context.view_layer.update()
    hs.ortho_side_camera(width, height)
    hs.add_lights(hs.object_bounds_center())
    arr = hs.render_scene(width, height)
    finish_asset(name, arr)
    return arr


def build_enemy_carrier():
    """Bulky armored transport with a recessed hangar bay, facing right (+X)."""
    hs.reset_scene()
    # Heavy boxy transport hull
    hull = [
        (-3.05, 0.85), (-2.35, 1.25), (1.30, 1.25), (2.45, 0.92), (3.15, 0.25),
        (3.15, -0.55), (2.35, -1.10), (-2.45, -1.10), (-3.05, -0.78),
    ]
    hs.prism("carrier_hull", hull, 1.10, 0.0, "gunmetal", 0.09)

    # Dorsal red armor deck and forward command prow
    dorsal = [
        (-2.15, 0.85), (-1.65, 1.42), (1.45, 1.42), (2.25, 0.96), (1.20, 0.72), (-1.85, 0.72),
    ]
    hs.prism("carrier_dorsal_armor", dorsal, 0.42, -0.42, "enemy", 0.06)
    hs.box("carrier_prow_plate", (2.55, -0.45, 0.25), (1.10, 0.30, 0.92), "enemy", bevel=0.05)
    hs.box("carrier_bridge_eye", (2.10, -0.64, 0.88), (0.85, 0.14, 0.22), "enemy_hot", bevel=0.015)

    # Ventral red keel plate
    hs.box("carrier_keel", (-0.15, -0.42, -1.04), (4.20, 0.34, 0.26), "enemy", bevel=0.04)

    # Visible recessed hangar bay along lower-mid flank
    hs.box("carrier_bay_frame", (0.15, -0.52, -0.22), (2.55, 0.18, 1.06), "steel", bevel=0.04)
    hs.box("carrier_bay_cavity", (0.18, -0.59, -0.22), (2.15, 0.16, 0.74), "outline", bevel=0.015)
    hs.box("carrier_bay_glow", (0.18, -0.64, -0.18), (1.85, 0.08, 0.34), "accent", bevel=0.01)
    hs.box("carrier_bay_core", (0.18, -0.66, -0.18), (1.40, 0.06, 0.14), "hot", bevel=0.008)
    # Hangar gantry ribs & landing-deck guide lights
    for rx in (-0.62, 0.18, 0.98):
        hs.box("carrier_bay_rib", (rx, -0.62, 0.22), (0.18, 0.16, 0.20), "light", bevel=0.015)
        hs.box("carrier_bay_light", (rx, -0.65, -0.64), (0.22, 0.08, 0.10), "hot", bevel=0.01)

    # Aft armor ribs and twin heavy thrusters
    for bx in (-2.25, -1.65):
        hs.box("carrier_aft_rib", (bx, -0.52, 0.05), (0.26, 0.22, 1.45), "light", bevel=0.025)
    for tz in (-0.52, 0.45):
        hs.cylinder("carrier_thruster", (-3.12, 0.0, tz), 0.36, 0.52, "dark", "X", 12, 0.03)
        hs.cylinder("carrier_thruster_core", (-3.38, -0.02, tz), 0.22, 0.12, "accent", "X", 10, 0.01)

    # Forward nose cannon stub
    hs.cylinder("carrier_nose_gun", (3.25, -0.08, -0.28), 0.14, 0.55, "outline", "X", 10, 0.015)
    return render_named("enemy_carrier")


def build_enemy_mine():
    """Spiked naval/space mine with glowing proximity core, facing right (+X)."""
    hs.reset_scene()
    # Heavy octagonal/spherical armored body
    hs.sphere("mine_core", (0.0, 0.0, 0.0), (1.18, 0.85, 1.18), "gunmetal", 14, 8)
    hs.cylinder("mine_outer_ring", (0.0, -0.08, 0.0), 1.28, 0.46, "dark", "Y", 12, 0.045)
    hs.cylinder("mine_armor_bezel", (0.0, -0.44, 0.0), 0.94, 0.28, "enemy", "Y", 12, 0.035)

    # Glowing proximity core facing camera
    hs.sphere("mine_eye_outer", (0.0, -0.74, 0.0), (0.50, 0.24, 0.50), "enemy_hot", 12, 6)
    hs.sphere("mine_eye_inner", (0.0, -0.90, 0.0), (0.24, 0.12, 0.24), "hot", 10, 6)

    # 8 chunky radial spikes around the XZ plane so all 8 read clearly at 16x16
    num_spikes = 8
    for i in range(num_spikes):
        ang = i * math.tau / num_spikes
        dx, dz = math.cos(ang), math.sin(ang)
        cardinal = (i % 2 == 0)
        collar_r = 1.22
        hs.box(
            f"mine_collar_{i}",
            (dx * collar_r, -0.04, dz * collar_r),
            (0.36, 0.48, 0.44),
            "outline" if cardinal else "steel",
            rot=(0.0, -ang, 0.0),
            bevel=0.025,
        )
        spike_len = 0.88 if cardinal else 0.76
        if i == 0:  # subtle +X forward bias
            spike_len = 0.94
        spike_r = 1.24 + spike_len * 0.5
        c = hs.cone(
            f"mine_spike_{i}",
            (dx * spike_r, -0.04, dz * spike_r),
            0.34 if cardinal else 0.26,
            0.14 if cardinal else 0.12,
            spike_len,
            "steel" if cardinal else "dark",
            "X",
            8,
        )
        c.rotation_euler = (0.0, math.pi * 0.5 - ang, 0.0)
        tip_r = 1.24 + spike_len - 0.04
        hs.sphere(
            f"mine_tip_{i}",
            (dx * tip_r, -0.06, dz * tip_r),
            (0.22, 0.22, 0.22) if cardinal else (0.16, 0.16, 0.16),
            "accent" if i == 0 else ("enemy" if cardinal else "light"),
            8,
            6,
        )

    return render_named("enemy_mine")


def build_enemy_sniper():
    """Sleek long-barrel sniper craft facing right (+X)."""
    hs.reset_scene()
    # Compact angular rear chassis
    chassis = [
        (-2.55, 0.34), (-1.90, 0.88), (-0.25, 0.84), (0.65, 0.42), (0.65, -0.42),
        (-0.25, -0.84), (-1.90, -0.88), (-2.55, -0.34),
    ]
    hs.prism("sniper_chassis", chassis, 0.78, 0.0, "gunmetal", 0.07)

    # Swept red armor plates / stabilizer fins
    top_fin = [(-2.35, 0.52), (-1.35, 1.18), (0.15, 0.76), (-0.45, 0.46)]
    bot_fin = [(-2.35, -0.52), (-0.45, -0.46), (0.15, -0.76), (-1.35, -1.18)]
    hs.prism("sniper_top_fin", top_fin, 0.34, -0.42, "enemy", 0.045)
    hs.prism("sniper_bot_fin", bot_fin, 0.34, -0.42, "enemy", 0.045)

    # Targeting optic pod on upper-forward chassis
    hs.box("sniper_scope_shroud", (-0.35, -0.46, 0.50), (0.85, 0.24, 0.30), "light", bevel=0.025)
    hs.sphere("sniper_optic", (-0.10, -0.58, 0.50), (0.24, 0.12, 0.18), "enemy_hot", 10, 6)

    # Rear thruster nozzle
    hs.cylinder("sniper_engine", (-2.62, 0.0, 0.0), 0.32, 0.42, "dark", "X", 10, 0.025)
    hs.cylinder("sniper_engine_core", (-2.82, -0.02, 0.0), 0.19, 0.10, "accent", "X", 10, 0.01)

    # Long sniper rail barrel extending far to +X
    hs.cylinder("sniper_barrel_core", (1.90, -0.04, 0.0), 0.16, 3.30, "dark", "X", 10, 0.02)
    hs.box("sniper_rail_top", (1.92, -0.08, 0.24), (3.15, 0.24, 0.14), "outline", bevel=0.018)
    hs.box("sniper_rail_bot", (1.92, -0.08, -0.24), (3.15, 0.24, 0.14), "outline", bevel=0.018)
    # Glowing charge slit along barrel
    hs.box("sniper_charge_slit", (1.85, -0.24, 0.0), (2.70, 0.08, 0.14), "accent", bevel=0.008)

    # Cooling jacket collars along the barrel
    for cx in (0.85, 1.75, 2.65):
        hs.box(f"sniper_collar_{cx}", (cx, -0.10, 0.0), (0.24, 0.34, 0.66), "light", bevel=0.02)

    # Red muzzle brake and hot emitter tip
    hs.box("sniper_muzzle", (3.38, -0.08, 0.0), (0.42, 0.36, 0.56), "enemy", bevel=0.03)
    hs.cylinder("sniper_muzzle_tip", (3.62, -0.08, 0.0), 0.18, 0.20, "hot", "X", 10, 0.01)
    return render_named("enemy_sniper")


def build_boss_gatekeeper():
    """Gate-like mid-boss with two massive gate pods and a glowing core slit, facing right (+X)."""
    hs.reset_scene()

    # Rear armored bulkhead spine connecting upper and lower gate pods
    spine = [
        (-4.30, 2.45), (-2.10, 2.85), (-1.40, 1.55), (-1.40, -1.55),
        (-2.10, -2.85), (-4.30, -2.45), (-4.65, -1.35), (-4.65, 1.35),
    ]
    hs.prism("gk_spine", spine, 1.35, 0.0, "dark", 0.09)
    hs.box("gk_spine_rib_mid", (-3.25, -0.68, 0.0), (1.35, 0.32, 4.40), "gunmetal", bevel=0.06)
    for sz in (-1.45, 0.0, 1.45):
        hs.cylinder(f"gk_rear_exhaust_{sz}", (-4.65, 0.0, sz), 0.42, 0.65, "outline", "X", 12, 0.035)
        hs.cylinder(f"gk_rear_glow_{sz}", (-4.96, -0.04, sz), 0.26, 0.12, "accent", "X", 10, 0.01)

    # Upper and lower Gate Pods (+Z and -Z)
    for sign, tag in ((1.0, "top"), (-1.0, "bot")):
        pod_hull = [
            (-3.40, sign * 1.40), (-2.55, sign * 3.10), (1.85, sign * 3.10),
            (3.45, sign * 2.45), (3.45, sign * 1.35), (1.55, sign * 1.15), (-2.10, sign * 1.15),
        ]
        if sign < 0:
            pod_hull = list(reversed(pod_hull))
        hs.prism(f"gk_pod_{tag}_hull", pod_hull, 1.30, 0.0, "gunmetal", 0.09)

        # Heavy red outer armor carapace
        armor = [
            (-2.35, sign * 2.05), (-1.65, sign * 3.30), (1.75, sign * 3.30),
            (2.95, sign * 2.55), (2.20, sign * 1.90), (-1.85, sign * 1.90),
        ]
        if sign < 0:
            armor = list(reversed(armor))
        hs.prism(f"gk_pod_{tag}_armor", armor, 0.48, -0.58, "enemy", 0.065)

        # Beveled steel structural plates and inner gate rails
        hs.box(f"gk_pod_{tag}_rail", (0.55, -0.66, sign * 1.42), (4.60, 0.30, 0.36), "steel", bevel=0.04)
        hs.box(f"gk_pod_{tag}_trim", (-0.30, -0.78, sign * 2.45), (2.40, 0.16, 0.24), "light", bevel=0.025)

        # Glowing pod capacitor node & inner gate hazard lights
        hs.sphere(f"gk_pod_{tag}_node", (1.65, -0.84, sign * 2.25), (0.44, 0.18, 0.34), "enemy_hot", 12, 6)
        hs.sphere(f"gk_pod_{tag}_node_core", (1.65, -0.96, sign * 2.25), (0.20, 0.09, 0.16), "hot", 10, 6)
        for hx in (-0.80, 0.45, 1.70):
            hs.box(f"gk_pod_{tag}_hazard_{hx}", (hx, -0.82, sign * 1.42), (0.36, 0.08, 0.14), "accent", bevel=0.01)

        # Forward twin gate cannons protruding right (+X)
        hs.box(f"gk_pod_{tag}_cannon_housing", (3.45, -0.10, sign * 1.95), (1.10, 0.62, 0.88), "outline", bevel=0.045)
        hs.cylinder(f"gk_pod_{tag}_barrel_a", (4.10, -0.14, sign * 2.18), 0.18, 1.15, "steel", "X", 10, 0.02)
        hs.cylinder(f"gk_pod_{tag}_barrel_b", (4.10, -0.14, sign * 1.72), 0.18, 1.15, "steel", "X", 10, 0.02)
        hs.cylinder(f"gk_pod_{tag}_muzzle_a", (4.62, -0.14, sign * 2.18), 0.22, 0.22, "enemy", "X", 10, 0.015)
        hs.cylinder(f"gk_pod_{tag}_muzzle_b", (4.62, -0.14, sign * 1.72), 0.22, 0.22, "enemy", "X", 10, 0.015)

        # Outer dorsal/ventral armor spur
        hs.box(
            f"gk_pod_{tag}_spur",
            (-0.40, -0.10, sign * 3.35),
            (1.65, 0.56, 0.38),
            "outline",
            rot=(0.0, sign * 0.18, 0.0),
            bevel=0.04,
        )

    # Central Gate Housing & Core Slit
    hs.box("gk_core_housing", (-0.65, -0.15, 0.0), (3.45, 1.05, 2.30), "steel", bevel=0.07)
    hs.box("gk_core_cavity", (0.25, -0.58, 0.0), (2.25, 0.42, 1.85), "outline", bevel=0.03)

    # Glowing vertical core slit (recessed behind shutter jaws)
    hs.box("gk_core_slit_outer", (0.35, -0.74, 0.0), (1.05, 0.16, 1.62), "enemy_hot", bevel=0.02)
    hs.box("gk_core_slit_inner", (0.38, -0.84, 0.0), (0.44, 0.12, 1.38), "hot", bevel=0.01)

    # Heavy interlocking shutter jaws framing the core slit
    hs.box("gk_shutter_left", (-0.70, -0.76, 0.0), (1.10, 0.34, 2.05), "dark", bevel=0.045)
    hs.box("gk_shutter_left_edge", (-0.18, -0.90, 0.0), (0.22, 0.16, 1.82), "light", bevel=0.02)
    hs.box("gk_shutter_right_top", (1.42, -0.76, 0.64), (1.05, 0.34, 0.84), "enemy", bevel=0.045)
    hs.box("gk_shutter_right_bot", (1.42, -0.76, -0.64), (1.05, 0.34, 0.84), "enemy", bevel=0.045)
    hs.box("gk_shutter_right_edge_t", (0.94, -0.90, 0.64), (0.18, 0.16, 0.72), "light", bevel=0.018)
    hs.box("gk_shutter_right_edge_b", (0.94, -0.90, -0.64), (0.18, 0.16, 0.72), "light", bevel=0.018)

    # Energy conduit beams bridging the core slit to the upper and lower pods
    for cx in (-1.35, 1.40):
        hs.cylinder(f"gk_conduit_{cx}", (cx, -0.52, 0.0), 0.14, 2.65, "accent", "Z", 10, 0.015)

    return render_named("boss_gatekeeper")


def build_contact_sheet():
    cw, ch = ASSETS["contact_sheet"]["size"]
    canvas = np.zeros((ch, cw, 4), dtype=np.float32)
    bg_rgb = hs.color("sheet")
    canvas[:, :, 0] = bg_rgb[0]
    canvas[:, :, 1] = bg_rgb[1]
    canvas[:, :, 2] = bg_rgb[2]
    canvas[:, :, 3] = 1.0
    for y in range(0, ch, 16):
        canvas[y:y + 1, :, :3] *= 0.78

    # Left panel: boss_gatekeeper (1x and 1.5x zoomed)
    hs.fill_rect(canvas, 24, 24, 720, 812, (0.07, 0.08, 0.11, 0.90))
    # Top-right panel: enemy_carrier (1x and 2x)
    hs.fill_rect(canvas, 764, 576, 652, 260, (0.07, 0.08, 0.11, 0.90))
    # Mid-right panel: enemy_sniper (1x and 3x)
    hs.fill_rect(canvas, 764, 300, 652, 256, (0.07, 0.08, 0.11, 0.90))
    # Bottom-right panel: enemy_mine (1x and 3x)
    hs.fill_rect(canvas, 764, 24, 652, 256, (0.07, 0.08, 0.11, 0.90))

    boss = IMAGE_CACHE["boss_gatekeeper"]
    carrier = IMAGE_CACHE["enemy_carrier"]
    sniper = IMAGE_CACHE["enemy_sniper"]
    mine = IMAGE_CACHE["enemy_mine"]

    # Boss at 1.5x (576x384) and 1x (384x256)
    hs.paste(canvas, hs.resize_nearest(boss, 576, 384), 96, 412)
    hs.paste(canvas, boss, 192, 84)

    # Carrier at 1x (128x64) and 2x (256x128)
    hs.paste(canvas, carrier, 810, 674)
    hs.paste(canvas, hs.resize_nearest(carrier, 256, 128), 1020, 642)

    # Sniper at 1x (96x48) and 3x (288x144)
    hs.paste(canvas, sniper, 826, 404)
    hs.paste(canvas, hs.resize_nearest(sniper, 288, 144), 1004, 356)

    # Mine at 1x (64x64) and 3x (192x192)
    hs.paste(canvas, mine, 842, 120)
    hs.paste(canvas, hs.resize_nearest(mine, 192, 192), 1052, 56)

    finish_asset("contact_sheet", canvas)
    return canvas


BUILDERS = {
    "enemy_carrier": build_enemy_carrier,
    "enemy_mine": build_enemy_mine,
    "enemy_sniper": build_enemy_sniper,
    "boss_gatekeeper": build_boss_gatekeeper,
}


def main():
    t0 = time.monotonic()
    os.makedirs(OUT_DIR, exist_ok=True)
    for name, builder in BUILDERS.items():
        print("level2 building", name, flush=True)
        builder()
    print("level2 building contact_sheet", flush=True)
    build_contact_sheet()
    elapsed = time.monotonic() - t0
    print(f"level2 complete in {elapsed:.2f}s", flush=True)


if __name__ == "__main__":
    main()
