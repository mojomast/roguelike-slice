"""Procedural hard-surface pixel-art enemies for ART-B13P in assets/level2/.

Imports STYLE and mesh/render helpers from assets/level2/build.py (which in turn
imports assets/auditions/hardsurface_pixel/build.py) without modifying either file.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level2/build_b13.py
"""
import importlib.util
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
SEED = 2013

ASSETS = {
    "enemy_lancer": {"kind": "sprite", "size": (96, 48)},
    "enemy_bomber": {"kind": "sprite", "size": (128, 64)},
    "boss_dreadnought": {"kind": "sprite", "size": (512, 256)},
    "b13_contact": {"kind": "sheet", "size": (1440, 860)},
}

IMAGE_CACHE = {}


def finish_asset(name, arr):
    os.makedirs(OUT_DIR, exist_ok=True)
    path = os.path.join(OUT_DIR, name + ".png")
    hs.write_png(path, arr)
    IMAGE_CACHE[name] = arr
    print("b13 rendered", name, arr.shape[1], arr.shape[0], flush=True)


def render_named(name):
    width, height = ASSETS[name]["size"]
    bpy.context.view_layer.update()
    hs.ortho_side_camera(width, height)
    hs.add_lights(hs.object_bounds_center())
    arr = hs.render_scene(width, height)
    finish_asset(name, arr)
    return arr


def build_enemy_lancer():
    """Slim lance-nosed interceptor facing right (+X)."""
    hs.reset_scene()

    # Slim needle-nosed fuselage tapering to a sharp forward lance
    hull = [
        (-2.65, 0.34), (-2.05, 0.62), (-0.45, 0.58), (1.45, 0.34),
        (3.15, 0.16), (3.15, -0.16), (1.45, -0.34), (-0.45, -0.58),
        (-2.05, -0.62), (-2.65, -0.34),
    ]
    hs.prism("lancer_hull", hull, 0.72, 0.0, "gunmetal", 0.06)

    # Raised steel dorsal/forward lance ridge
    spine = [
        (-1.85, 0.24), (1.15, 0.24), (3.05, 0.14), (3.05, -0.14),
        (1.15, -0.24), (-1.85, -0.24),
    ]
    hs.prism("lancer_spine", spine, 0.24, -0.36, "steel", 0.03)

    # Swept-back red interceptor delta wings (top and bottom)
    top_wing = [(-2.45, 0.44), (-1.55, 1.24), (-0.65, 1.16), (0.25, 0.46)]
    bot_wing = [(-2.45, -0.44), (0.25, -0.46), (-0.65, -1.16), (-1.55, -1.24)]
    hs.prism("lancer_top_wing", top_wing, 0.28, -0.22, "enemy", 0.04)
    hs.prism("lancer_bot_wing", bot_wing, 0.28, -0.22, "enemy", 0.04)

    # Wing leading-edge light steel trim
    hs.box(
        "lancer_wing_trim_t",
        (-0.85, -0.36, 0.80),
        (1.05, 0.14, 0.16),
        "light",
        rot=(0.0, -0.55, 0.0),
        bevel=0.015,
    )
    hs.box(
        "lancer_wing_trim_b",
        (-0.85, -0.36, -0.80),
        (1.05, 0.14, 0.16),
        "light",
        rot=(0.0, 0.55, 0.0),
        bevel=0.015,
    )

    # Forward lance collar, bright blade edge, and crisp glowing plasma lance tip
    hs.box("lancer_collar", (1.55, -0.10, 0.0), (0.42, 0.48, 0.58), "enemy", bevel=0.025)
    hs.box("lancer_lance_bar", (2.45, -0.14, 0.0), (1.35, 0.26, 0.28), "light", bevel=0.015)
    hs.box("lancer_lance_tip", (3.22, -0.10, 0.0), (0.56, 0.28, 0.26), "hot", bevel=0.015)

    # Glowing interceptor sensor slit / cockpit eye
    hs.box("lancer_visor_frame", (0.15, -0.46, 0.16), (0.95, 0.16, 0.28), "outline", bevel=0.015)
    hs.box("lancer_visor_glow", (0.20, -0.52, 0.16), (0.72, 0.10, 0.16), "enemy_hot", bevel=0.01)
    hs.box("lancer_visor_core", (0.32, -0.56, 0.16), (0.34, 0.06, 0.08), "hot", bevel=0.006)

    # Flank warm accent stripe and intake vent
    hs.box("lancer_vent", (-1.35, -0.44, 0.0), (0.68, 0.14, 0.26), "dark", bevel=0.015)
    hs.box("lancer_accent", (-0.55, -0.48, -0.18), (1.10, 0.08, 0.12), "accent", bevel=0.008)

    # Rear thruster nozzle & hot exhaust core
    hs.cylinder("lancer_engine", (-2.78, 0.0, 0.0), 0.32, 0.46, "dark", "X", 10, 0.025)
    hs.cylinder("lancer_engine_core", (-3.02, -0.02, 0.0), 0.21, 0.12, "accent", "X", 10, 0.01)
    hs.cylinder("lancer_engine_hot", (-3.08, -0.04, 0.0), 0.12, 0.08, "hot", "X", 8, 0.008)

    return render_named("enemy_lancer")


def build_enemy_bomber():
    """Wide-bellied heavy bomber with a recessed ventral bomb bay, facing right (+X)."""
    hs.reset_scene()

    # Heavy wide-bellied bomber fuselage
    hull = [
        (-2.85, 0.55), (-2.15, 1.05), (0.95, 1.08), (2.25, 0.78), (2.95, 0.18),
        (2.85, -0.58), (2.05, -1.22), (-1.75, -1.28), (-2.65, -0.82), (-2.95, -0.25),
    ]
    hs.prism("bomber_hull", hull, 1.16, 0.0, "gunmetal", 0.09)

    # Heavy red dorsal armor carapace
    dorsal = [
        (-2.05, 0.68), (-1.40, 1.26), (1.15, 1.26), (2.05, 0.86), (1.20, 0.56), (-1.75, 0.56),
    ]
    hs.prism("bomber_dorsal_armor", dorsal, 0.46, -0.42, "enemy", 0.06)

    # Aft dorsal stabilizer fin
    tail_fin = [(-2.75, 0.62), (-2.25, 1.44), (-1.45, 1.38), (-1.60, 0.72)]
    hs.prism("bomber_tail_fin", tail_fin, 0.28, -0.10, "dark", 0.035)
    hs.box("bomber_tail_stripe", (-2.05, -0.24, 1.14), (0.56, 0.12, 0.14), "enemy", bevel=0.012)

    # Armored nose brow and glowing cockpit visor
    hs.box("bomber_nose_plate", (2.35, -0.44, 0.34), (1.08, 0.30, 0.72), "steel", bevel=0.04)
    hs.box("bomber_visor_outer", (2.18, -0.60, 0.50), (0.78, 0.14, 0.24), "enemy_hot", bevel=0.015)
    hs.box("bomber_visor_inner", (2.28, -0.66, 0.50), (0.42, 0.08, 0.10), "hot", bevel=0.008)

    # Wide-bellied ventral bomb bay with open doors and glowing ordinance
    hs.box("bomber_bay_frame", (0.15, -0.46, -0.78), (2.85, 0.36, 0.96), "steel", bevel=0.045)
    hs.box("bomber_bay_cavity", (0.15, -0.58, -0.82), (2.42, 0.28, 0.72), "outline", bevel=0.02)

    # Angled red bomb-bay doors flanking the ventral bay
    hs.box(
        "bomber_bay_door_aft",
        (-1.26, -0.42, -1.24),
        (0.42, 0.44, 0.32),
        "enemy",
        rot=(0.0, 0.35, 0.0),
        bevel=0.025,
    )
    hs.box(
        "bomber_bay_door_fore",
        (1.56, -0.42, -1.24),
        (0.42, 0.44, 0.32),
        "enemy",
        rot=(0.0, -0.35, 0.0),
        bevel=0.025,
    )

    # Three visible bombs loaded inside the bomb bay
    for i, bx in enumerate((-0.65, 0.15, 0.95)):
        hs.cylinder(f"bomber_bomb_body_{i}", (bx, -0.62, -0.76), 0.20, 0.42, "dark", "Z", 10, 0.02)
        hs.sphere(f"bomber_bomb_tip_{i}", (bx, -0.66, -1.04), (0.20, 0.16, 0.22), "accent", 10, 6)
        hs.sphere(f"bomber_bomb_hot_{i}", (bx, -0.74, -1.06), (0.10, 0.08, 0.11), "hot", 8, 6)

    # Upper flank structural ribs and warning strip
    for rx in (-1.45, -0.35, 0.75):
        hs.box(f"bomber_rib_{rx}", (rx, -0.58, 0.22), (0.24, 0.18, 0.86), "light", bevel=0.02)
    hs.box("bomber_bay_beacon", (0.15, -0.66, -0.32), (1.90, 0.08, 0.10), "accent", bevel=0.008)

    # Twin heavy rear thrusters
    for tz in (-0.36, 0.48):
        hs.cylinder(f"bomber_thruster_{tz}", (-3.02, 0.0, tz), 0.34, 0.52, "dark", "X", 12, 0.03)
        hs.cylinder(f"bomber_thruster_core_{tz}", (-3.28, -0.02, tz), 0.20, 0.12, "accent", "X", 10, 0.01)

    # Forward chin cannon stub
    hs.cylinder("bomber_chin_gun", (3.08, -0.10, -0.22), 0.13, 0.56, "outline", "X", 10, 0.015)

    return render_named("enemy_bomber")


def build_boss_dreadnought():
    """Long battleship with three dorsal turret bumps and a glowing core, facing right (+X)."""
    hs.reset_scene()

    # Long armored capital-ship main hull
    main_hull = [
        (-7.65, 1.35), (-6.35, 2.05), (4.65, 2.00), (6.55, 1.48), (7.85, 0.48),
        (7.85, -0.78), (6.45, -1.95), (4.15, -2.55), (-5.85, -2.55),
        (-7.45, -1.85), (-7.85, -0.85),
    ]
    hs.prism("dn_main_hull", main_hull, 1.75, 0.0, "gunmetal", 0.11)

    # Lower armored keel & ventral weapon skirt
    keel = [
        (-6.20, -1.75), (4.85, -1.75), (5.95, -2.25), (3.90, -3.05),
        (-4.95, -3.05), (-6.75, -2.35),
    ]
    hs.prism("dn_ventral_keel", keel, 1.35, 0.05, "dark", 0.09)
    hs.box("dn_keel_red_aft", (-3.45, -0.72, -2.72), (3.40, 0.36, 0.44), "enemy", bevel=0.05)
    hs.box("dn_keel_red_fore", (2.65, -0.72, -2.68), (3.20, 0.36, 0.44), "enemy", bevel=0.05)

    # Dorsal red armor deck and beveled steel belt along the long flank
    dorsal_deck = [
        (-6.10, 1.35), (-5.20, 2.28), (4.75, 2.22), (6.15, 1.62),
        (4.85, 1.18), (-5.45, 1.18),
    ]
    hs.prism("dn_dorsal_deck", dorsal_deck, 0.62, -0.62, "enemy", 0.07)
    hs.box("dn_belt_upper", (-0.40, -0.88, 1.38), (11.60, 0.28, 0.38), "steel", bevel=0.04)
    hs.box("dn_belt_lower", (-0.55, -0.88, -1.78), (10.80, 0.28, 0.38), "steel", bevel=0.04)

    # Armored forward prow / ram & main bow battery (+X)
    hs.box("dn_prow_armor", (6.55, -0.62, 0.20), (2.25, 0.56, 1.85), "enemy", bevel=0.06)
    hs.box("dn_prow_bridge", (5.95, -0.94, 0.92), (1.35, 0.20, 0.30), "enemy_hot", bevel=0.02)
    hs.box("dn_prow_bridge_core", (6.10, -1.04, 0.92), (0.72, 0.10, 0.12), "hot", bevel=0.01)
    hs.box("dn_bow_cannon_housing", (7.70, -0.14, -0.22), (1.25, 0.72, 0.96), "outline", bevel=0.045)
    hs.cylinder("dn_bow_barrel_a", (8.25, -0.18, 0.02), 0.18, 1.10, "steel", "X", 10, 0.02)
    hs.cylinder("dn_bow_barrel_b", (8.25, -0.18, -0.46), 0.18, 1.10, "steel", "X", 10, 0.02)
    hs.box("dn_bow_charge", (7.85, -0.52, -0.22), (0.95, 0.10, 0.16), "accent", bevel=0.01)

    # THREE DISTINCT DORSAL TURRET BUMPS (aft, mid superfiring, fore)
    turret_specs = (
        ("aft", -4.45, 2.38, 2.35, 1.10),
        ("mid", -0.35, 2.68, 2.65, 1.28),
        ("fore", 3.65, 2.38, 2.30, 1.10),
    )
    for tag, tx, tz, tw, th in turret_specs:
        # Turret barbette pedestal
        hs.box(f"dn_turret_{tag}_base", (tx, -0.15, tz - th * 0.42), (tw * 1.08, 1.05, 0.55), "steel", bevel=0.045)
        # Sloped turret cupola bump (clearly protruding from dorsal silhouette)
        cupola = [
            (tx - tw * 0.52, tz - 0.18),
            (tx - tw * 0.34, tz + th * 0.68),
            (tx + tw * 0.24, tz + th * 0.68),
            (tx + tw * 0.54, tz + th * 0.14),
            (tx + tw * 0.54, tz - 0.18),
        ]
        hs.prism(f"dn_turret_{tag}_cupola", cupola, 0.96, -0.18, "enemy", 0.06)
        # Light steel turret cheek armor & glowing targeting visor
        hs.box(f"dn_turret_{tag}_cheek", (tx - 0.08, -0.68, tz + th * 0.22), (tw * 0.58, 0.20, th * 0.34), "light", bevel=0.025)
        hs.box(f"dn_turret_{tag}_visor", (tx + tw * 0.28, -0.74, tz + th * 0.34), (0.52, 0.12, 0.20), "accent", bevel=0.01)
        hs.box(f"dn_turret_{tag}_beacon", (tx - 0.05, -0.70, tz + th * 0.62), (0.44, 0.14, 0.12), "hot", bevel=0.01)
        # Twin forward-facing turret cannon barrels
        hs.cylinder(f"dn_turret_{tag}_gun_a", (tx + tw * 0.78, -0.22, tz + th * 0.30), 0.13, 1.25, "outline", "X", 10, 0.015)
        hs.cylinder(f"dn_turret_{tag}_gun_b", (tx + tw * 0.78, -0.22, tz + th * 0.02), 0.13, 1.25, "outline", "X", 10, 0.015)
        hs.cylinder(f"dn_turret_{tag}_muzzle_a", (tx + tw * 0.78 + 0.58, -0.22, tz + th * 0.30), 0.17, 0.18, "hot", "X", 8, 0.01)

    # GLOWING REACTOR CORE recessed in mid-hull flank
    core_x, core_z = 0.65, -0.22
    hs.cylinder("dn_core_collar", (core_x, -0.64, core_z), 1.62, 0.62, "steel", "Y", 16, 0.06)
    hs.cylinder("dn_core_ring_dark", (core_x, -0.92, core_z), 1.32, 0.28, "outline", "Y", 16, 0.03)
    hs.sphere("dn_core_outer", (core_x, -0.98, core_z), (1.14, 0.34, 1.14), "enemy_hot", 16, 8)
    hs.sphere("dn_core_inner", (core_x, -1.16, core_z), (0.64, 0.18, 0.64), "hot", 14, 6)

    # Core containment clamps (leaving the glowing core prominently exposed)
    for sx in (-1.38, 1.38):
        hs.box(f"dn_core_clamp_x_{sx}", (core_x + sx, -0.96, core_z), (0.48, 0.34, 1.18), "dark", bevel=0.035)
        hs.box(f"dn_core_clamp_trim_{sx}", (core_x + sx * 0.84, -1.12, core_z), (0.16, 0.12, 0.92), "light", bevel=0.015)
    for sz in (-1.32, 1.32):
        hs.box(f"dn_core_clamp_z_{sz}", (core_x, -0.96, core_z + sz), (1.18, 0.34, 0.42), "enemy", bevel=0.03)

    # Energy conduits feeding out from the glowing core along the flank
    hs.cylinder("dn_conduit_aft", (-2.65, -0.90, core_z), 0.14, 4.10, "accent", "X", 10, 0.015)
    hs.cylinder("dn_conduit_fore", (3.65, -0.90, core_z), 0.14, 3.15, "accent", "X", 10, 0.015)

    # Hard-surface flank bulkhead ribs, recessed vents, and hull light strips
    for rx in (-5.65, -4.15, -2.65, 3.25, 4.65):
        hs.box(f"dn_flank_rib_{rx}", (rx, -0.92, -0.18), (0.38, 0.24, 2.75), "light", bevel=0.03)
    for vx in (-4.90, -3.40, 3.95):
        hs.box(f"dn_vent_{vx}", (vx, -0.90, 0.58), (0.82, 0.18, 0.56), "outline", bevel=0.02)
        hs.box(f"dn_vent_glow_{vx}", (vx, -0.96, -1.02), (0.72, 0.10, 0.16), "accent", bevel=0.01)

    # Ventral gun blister under mid-fore hull
    hs.box("dn_ventral_turret", (1.25, -0.25, -3.12), (1.65, 0.72, 0.56), "steel", bevel=0.04)
    hs.cylinder("dn_ventral_gun", (2.35, -0.25, -3.16), 0.13, 0.95, "outline", "X", 10, 0.015)

    # Aft capital-ship triple engine bank (-X)
    for ez, rad in ((-1.45, 0.50), (0.0, 0.62), (1.32, 0.48)):
        hs.cylinder(f"dn_engine_{ez}", (-7.85, 0.0, ez), rad, 0.85, "dark", "X", 12, 0.04)
        hs.cylinder(f"dn_engine_ring_{ez}", (-7.55, -0.02, ez), rad * 1.12, 0.24, "outline", "X", 12, 0.02)
        hs.cylinder(f"dn_engine_glow_{ez}", (-8.26, -0.04, ez), rad * 0.66, 0.16, "accent", "X", 10, 0.01)
        hs.cylinder(f"dn_engine_hot_{ez}", (-8.32, -0.06, ez), rad * 0.34, 0.10, "hot", "X", 8, 0.008)

    return render_named("boss_dreadnought")


def build_b13_contact():
    cw, ch = ASSETS["b13_contact"]["size"]
    canvas = np.zeros((ch, cw, 4), dtype=np.float32)
    bg_rgb = hs.color("sheet")
    canvas[:, :, 0] = bg_rgb[0]
    canvas[:, :, 1] = bg_rgb[1]
    canvas[:, :, 2] = bg_rgb[2]
    canvas[:, :, 3] = 1.0
    for y in range(0, ch, 16):
        canvas[y:y + 1, :, :3] *= 0.78

    # Top wide panel: boss_dreadnought (1x and 1.5x)
    hs.fill_rect(canvas, 24, 356, 1392, 480, (0.07, 0.08, 0.11, 0.90))
    # Bottom-left panel: enemy_bomber (1x and 3x)
    hs.fill_rect(canvas, 24, 24, 684, 312, (0.07, 0.08, 0.11, 0.90))
    # Bottom-right panel: enemy_lancer (1x and 4x)
    hs.fill_rect(canvas, 732, 24, 684, 312, (0.07, 0.08, 0.11, 0.90))

    boss = IMAGE_CACHE["boss_dreadnought"]
    bomber = IMAGE_CACHE["enemy_bomber"]
    lancer = IMAGE_CACHE["enemy_lancer"]

    # Boss at 1x (512x256) and 1.5x (768x384)
    hs.paste(canvas, boss, 56, 468)
    hs.paste(canvas, hs.resize_nearest(boss, 768, 384), 608, 404)

    # Bomber at 1x (128x64) and 3x (384x192)
    hs.paste(canvas, bomber, 64, 148)
    hs.paste(canvas, hs.resize_nearest(bomber, 384, 192), 264, 84)

    # Lancer at 1x (96x48) and 4x (384x192)
    hs.paste(canvas, lancer, 780, 156)
    hs.paste(canvas, hs.resize_nearest(lancer, 384, 192), 964, 84)

    finish_asset("b13_contact", canvas)
    return canvas


BUILDERS = {
    "enemy_lancer": build_enemy_lancer,
    "enemy_bomber": build_enemy_bomber,
    "boss_dreadnought": build_boss_dreadnought,
}


def main():
    t0 = time.monotonic()
    os.makedirs(OUT_DIR, exist_ok=True)
    for name, builder in BUILDERS.items():
        print("b13 building", name, flush=True)
        builder()
    print("b13 building b13_contact", flush=True)
    build_b13_contact()
    elapsed = time.monotonic() - t0
    print(f"b13 complete in {elapsed:.2f}s", flush=True)


if __name__ == "__main__":
    main()
