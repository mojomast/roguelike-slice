"""Procedural level 1 neon synthwave B13 extras (enemy_lancer, enemy_bomber, boss_dreadnought).

Imports shared helpers from assets/level1/extras/build.py and assets/level1/_shared/
without modifying them.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level1/extras/build_b13.py
"""
import copy
import math
import os
import sys

import bpy
import numpy as np

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
SHARED_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "_shared"))
for path in (SCRIPT_DIR, SHARED_DIR):
    if path not in sys.path:
        sys.path.insert(0, path)

import build as extras_build  # noqa: E402
import level1_assets  # noqa: E402
import neon_style  # noqa: E402

AREA = "extras_b13"
OUT_DIR = os.environ.get("LEVEL1_OUT") or SCRIPT_DIR
CONTACT_SHEET_NAME = "b13_contact"

# Asset specifications for ART-B13N (all side-view sprites facing +X, matching enemy_sniper).
ASSETS = {
    "enemy_lancer": {"kind": "sprite", "size": (96, 48)},
    "enemy_bomber": {"kind": "sprite", "size": (128, 64)},
    "boss_dreadnought": {"kind": "sprite", "size": (512, 256)},
}

STYLE = copy.deepcopy(neon_style.STYLE)
STYLE["camera"]["frames"].update({
    "enemy_lancer": (3.20, 1.60),
    "enemy_bomber": (3.60, 1.80),
    "boss_dreadnought": (6.40, 3.20),
})
STYLE["b13"] = {
    "lancer_rim_scale": 1.44,
    "lancer_detail_scale": 0.92,
    "lancer_lance_scale": 1.12,
    "bomber_rim_scale": 1.46,
    "bomber_detail_scale": 0.94,
    "bomber_bay_scale": 1.05,
    "dread_rim_scale": 1.75,
    "dread_detail_scale": 1.08,
    "dread_turret_scale": 1.28,
    "dread_core_scale": 1.45,
    "hot_strength": 13.0,
    "sheet_margin": 48,
    "sheet_placements": {
        "enemy_lancer": (4.0, 148, 566),
        "enemy_bomber": (3.5, 964, 550),
        "boss_dreadnought": (1.85, 326, 62),
    },
}


def asset_path(name):
    return os.path.join(OUT_DIR, level1_assets.filename(name))


def configure_render(name):
    scene = bpy.context.scene
    width, height = ASSETS[name]["size"]
    scene.render.engine = STYLE["render"]["engine"]
    if hasattr(scene, "eevee") and hasattr(scene.eevee, "taa_render_samples"):
        scene.eevee.taa_render_samples = STYLE["render"]["samples"]
    scene.render.resolution_x = width
    scene.render.resolution_y = height
    scene.render.resolution_percentage = int(
        STYLE["render"]["resolution_percentage"] * STYLE["render_scale"]
    )
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    scene.render.film_transparent = True
    scene.render.filepath = asset_path(name)
    try:
        scene.view_settings.view_transform = STYLE["shading"]["view_transform"]
        scene.view_settings.look = STYLE["shading"]["look"]
        scene.view_settings.exposure = STYLE["shading"]["exposure"]
    except (TypeError, ValueError):
        pass
    scene.use_nodes = False
    if STYLE["render"]["use_glare"]:
        scene.use_nodes = True
        nodes = scene.node_tree.nodes
        nodes.clear()
        layers = nodes.new("CompositorNodeRLayers")
        glare = nodes.new("CompositorNodeGlare")
        glare.glare_type = STYLE["render"]["glare_type"]
        glare.quality = STYLE["render"]["glare_quality"]
        extras_build._set_glare_param(
            glare, "threshold", "Threshold", STYLE["render"]["glare_threshold"]
        )
        extras_build._set_glare_param(
            glare, "size", "Size", STYLE["render"]["glare_size"]
        )
        extras_build._set_glare_param(
            glare, "mix", "Mix", STYLE["render"]["glare_mix"]
        )
        comp = nodes.new("CompositorNodeComposite")
        scene.node_tree.links.new(layers.outputs["Image"], glare.inputs["Image"])
        scene.node_tree.links.new(glare.outputs["Image"], comp.inputs["Image"])


def render_asset(name):
    configure_render(name)
    print("[level1-b13] rendering " + name, flush=True)
    bpy.ops.render.render(write_still=True)


def build_enemy_lancer():
    """96x48 slim lance-nosed interceptor facing +X."""
    extras_build.reset_scene()
    mats = extras_build.shared_materials("_lancer")
    r = STYLE["materials"]["wire_radius"]
    rim_r = r * STYLE["b13"]["lancer_rim_scale"]
    det_r = r * STYLE["b13"]["lancer_detail_scale"]
    lance_r = r * STYLE["b13"]["lancer_lance_scale"]

    # Slim dart-like fuselage tapering into a sharp lance nose toward +X
    fuselage = [
        (1.38, 0.0),
        (0.76, 0.085),
        (0.10, 0.165),
        (-0.56, 0.22),
        (-1.14, 0.16),
        (-1.02, 0.0),
        (-1.14, -0.16),
        (-0.56, -0.22),
        (0.10, -0.165),
        (0.76, -0.085),
    ]
    extras_build.prism("lancer_fuselage", fuselage, 0.30, mats["hull_dark"])
    extras_build.wire(
        "lancer_fuselage_rim", [extras_build.closed(fuselage)], mats["magenta"], rim_r, -0.22
    )

    # Swept-back slim interceptor wings (upper and lower)
    for side in (-1, 1):
        wing = [
            (-0.18, side * 0.18),
            (-0.78, side * 0.52),
            (-1.16, side * 0.46),
            (-0.84, side * 0.18),
        ]
        extras_build.prism("lancer_wing_" + str(side), wing, 0.20, mats["hull"])
        extras_build.wire(
            "lancer_wing_rim_" + str(side),
            [extras_build.closed(wing)],
            mats["cyan"],
            det_r * 1.1,
            -0.24,
        )
        # Wing accent stripe
        extras_build.wire(
            "lancer_wing_trim_" + str(side),
            [[(-0.34, side * 0.22), (-0.82, side * 0.44), (-1.04, side * 0.41)]],
            mats["magenta"],
            det_r * 0.8,
            -0.26,
        )

    # Forward twin lance-guard prongs framing the spear tip
    for side in (-1, 1):
        prong = [
            (0.20, side * 0.14),
            (0.86, side * 0.14),
            (1.12, side * 0.075),
            (0.78, side * 0.065),
            (0.20, side * 0.085),
        ]
        extras_build.wire(
            "lancer_prong_" + str(side),
            [extras_build.closed(prong)],
            mats["cyan"],
            det_r * 0.95,
            -0.25,
        )

    # Glowing central energy lance running down the nose to a sharp +X tip
    lance_glow = [
        (1.44, 0.0),
        (0.74, 0.055),
        (0.08, 0.045),
        (0.08, -0.045),
        (0.74, -0.055),
    ]
    extras_build.plate("lancer_lance_glow", lance_glow, mats["cyan"], -0.27)
    extras_build.wire(
        "lancer_lance_core",
        [[(0.02, 0.0), (1.44, 0.0)]],
        mats["white"],
        lance_r * 0.72,
        -0.29,
    )
    # Energy collar rings along the lance
    collars = [
        [(0.34, 0.10), (0.34, -0.10)],
        [(0.66, 0.085), (0.66, -0.085)],
        [(0.96, 0.06), (0.96, -0.06)],
    ]
    extras_build.wire("lancer_collars", collars, mats["magenta"], det_r * 0.9, -0.30)

    # Slim canopy visor set back from the lance
    canopy = [(-0.52, 0.06), (-0.16, 0.13), (0.14, 0.07), (-0.18, 0.02)]
    extras_build.plate("lancer_canopy", canopy, mats["cyan"], -0.28)
    extras_build.wire(
        "lancer_canopy_rim", [extras_build.closed(canopy)], mats["white"], r * 0.6, -0.29
    )

    # Rear thruster exhaust plume on -X
    extras_build.plate(
        "lancer_thruster",
        [(-1.04, 0.11), (-1.40, 0.0), (-1.04, -0.11)],
        mats["magenta"],
        -0.25,
    )
    extras_build.plate(
        "lancer_thruster_core",
        [(-1.04, 0.05), (-1.28, 0.0), (-1.04, -0.05)],
        mats["white"],
        -0.26,
    )

    frame_w, _ = STYLE["camera"]["frames"]["enemy_lancer"]
    extras_build.side_camera(frame_w)
    render_asset("enemy_lancer")


def build_enemy_bomber():
    """128x64 wide-bellied bomber with a visible ventral bomb bay, facing +X."""
    extras_build.reset_scene()
    mats = extras_build.shared_materials("_bomber")
    r = STYLE["materials"]["wire_radius"]
    rim_r = r * STYLE["b13"]["bomber_rim_scale"]
    det_r = r * STYLE["b13"]["bomber_detail_scale"]
    bay_r = r * STYLE["b13"]["bomber_bay_scale"]

    # Heavy wide-bellied main hull (armored upper back + deep ventral belly)
    hull = [
        (1.48, 0.06),
        (1.24, 0.30),
        (0.54, 0.50),
        (-0.56, 0.54),
        (-1.26, 0.42),
        (-1.38, 0.16),
        (-1.34, -0.18),
        (-1.08, -0.48),
        (-0.78, -0.64),
        (0.76, -0.64),
        (1.16, -0.44),
        (1.44, -0.16),
    ]
    extras_build.prism("bomber_hull", hull, 0.56, mats["hull_dark"])
    extras_build.wire(
        "bomber_hull_rim", [extras_build.closed(hull)], mats["cyan"], rim_r, -0.32
    )

    # Dorsal stabilizer fin
    dorsal = [(-0.46, 0.50), (-0.98, 0.68), (-1.34, 0.62), (-1.18, 0.40)]
    extras_build.prism("bomber_dorsal_fin", dorsal, 0.24, mats["hull"])
    extras_build.wire(
        "bomber_dorsal_rim", [extras_build.closed(dorsal)], mats["magenta"], det_r, -0.34
    )

    # Upper armored cockpit & forward nose sensor
    cockpit = [(0.52, 0.20), (1.16, 0.16), (1.06, 0.34), (0.60, 0.38)]
    extras_build.plate("bomber_cockpit", cockpit, mats["cyan"], -0.36)
    extras_build.wire(
        "bomber_cockpit_rim", [extras_build.closed(cockpit)], mats["white"], r * 0.72, -0.37
    )
    extras_build.wire(
        "bomber_nose_rib",
        [[(1.22, 0.04), (1.46, 0.04)], [(1.20, -0.10), (1.42, -0.10)]],
        mats["magenta"],
        det_r * 0.9,
        -0.36,
    )

    # Prominent recessed ventral bomb bay
    bay_outline = [
        (-0.76, -0.14),
        (0.74, -0.14),
        (0.84, -0.30),
        (0.70, -0.58),
        (-0.72, -0.58),
        (-0.86, -0.30),
    ]
    extras_build.plate("bomber_bay_recess", bay_outline, mats["hull"], -0.35)
    extras_build.wire(
        "bomber_bay_frame",
        [extras_build.closed(bay_outline)],
        mats["magenta"],
        bay_r,
        -0.37,
    )

    # Angled open bomb-bay doors flanking the underside
    fore_door = [(0.70, -0.58), (0.98, -0.68), (1.04, -0.58), (0.82, -0.46)]
    aft_door = [(-0.72, -0.58), (-1.00, -0.68), (-1.06, -0.58), (-0.84, -0.46)]
    for tag, door in (("fore", fore_door), ("aft", aft_door)):
        extras_build.prism("bomber_door_" + tag, door, 0.30, mats["hull_dark"])
        extras_build.wire(
            "bomber_door_rim_" + tag, [extras_build.closed(door)], mats["cyan"], det_r, -0.38
        )

    # Three glowing payload bombs racked visibly inside the bomb bay
    for idx, bx in enumerate((-0.44, 0.0, 0.44)):
        bomb = extras_build.circle(bx, -0.38, 0.135, 20, xradius=0.145)
        extras_build.plate("bomber_bomb_" + str(idx), bomb, mats["orange"], -0.39)
        core = extras_build.circle(bx, -0.38, 0.065, 16, xradius=0.072)
        extras_build.plate("bomber_bomb_core_" + str(idx), core, mats["white"], -0.41)
        # Rack clamp bar above each bomb
        extras_build.wire(
            "bomber_bomb_rack_" + str(idx),
            [[(bx, -0.14), (bx, -0.24)]],
            mats["cyan"],
            det_r * 0.85,
            -0.40,
        )

    # Horizontal bay rail and violet fuselage panel seams
    seams = [
        [(-1.14, 0.22), (0.44, 0.22), (0.44, -0.06), (-1.18, -0.06)],
        [(-0.56, 0.50), (-0.56, -0.06)],
        [(0.04, 0.48), (0.04, -0.06)],
    ]
    extras_build.wire("bomber_seams", seams, mats["violet"], det_r * 0.9, -0.34)
    extras_build.wire(
        "bomber_belly_rail",
        [[(-0.82, -0.10), (0.82, -0.10)]],
        mats["cyan_soft"],
        det_r * 0.9,
        -0.36,
    )

    # Twin rear engine thrusters on -X
    for idx, tz in enumerate((0.26, -0.04)):
        extras_build.plate(
            "bomber_thruster_" + str(idx),
            [(-1.34, tz + 0.10), (-1.58, tz), (-1.34, tz - 0.10)],
            mats["orange"],
            -0.35,
        )
        extras_build.plate(
            "bomber_thruster_core_" + str(idx),
            [(-1.34, tz + 0.045), (-1.48, tz), (-1.34, tz - 0.045)],
            mats["white"],
            -0.37,
        )

    frame_w, _ = STYLE["camera"]["frames"]["enemy_bomber"]
    extras_build.side_camera(frame_w)
    render_asset("enemy_bomber")


def build_boss_dreadnought():
    """512x256 long battleship with three turret bumps and a glowing core, facing +X."""
    extras_build.reset_scene()
    mats = extras_build.shared_materials("_dreadnought")
    r = STYLE["materials"]["wire_radius"]
    rim_r = r * STYLE["b13"]["dread_rim_scale"]
    det_r = r * STYLE["b13"]["dread_detail_scale"]
    turret_r = r * STYLE["b13"]["dread_turret_scale"]
    core_r = r * STYLE["b13"]["dread_core_scale"]

    # Main elongated capital battleship hull facing +X
    hull = [
        (2.84, 0.06),
        (2.44, 0.44),
        (1.88, 0.62),
        (-1.98, 0.72),
        (-2.58, 0.56),
        (-2.72, 0.24),
        (-2.64, -0.32),
        (-2.46, -0.68),
        (-1.68, -0.94),
        (1.26, -0.92),
        (2.18, -0.60),
        (2.74, -0.22),
    ]
    extras_build.prism("dread_hull", hull, 0.78, mats["hull_dark"])
    extras_build.wire(
        "dread_hull_rim", [extras_build.closed(hull)], mats["cyan"], rim_r, -0.44
    )

    # Layered upper & lower armored hull belt plates
    armor_belt = [
        (2.46, 0.14),
        (1.96, 0.44),
        (-1.94, 0.52),
        (-2.42, 0.34),
        (-2.36, -0.46),
        (-1.58, -0.74),
        (1.22, -0.72),
        (2.14, -0.42),
    ]
    extras_build.wire(
        "dread_armor_belt", [extras_build.closed(armor_belt)], mats["magenta"], det_r, -0.46
    )

    # Ventral keel stabilizer fins along the bottom
    for idx, (kx0, kx1, kz) in enumerate(((-1.92, -0.96, -1.16), (0.52, 1.48, -1.14))):
        keel = [(kx0, -0.84), (kx0 + 0.18, kz), (kx1 - 0.14, kz), (kx1, -0.84)]
        extras_build.prism("dread_keel_" + str(idx), keel, 0.34, mats["hull"])
        extras_build.wire(
            "dread_keel_rim_" + str(idx),
            [extras_build.closed(keel)],
            mats["magenta"],
            det_r,
            -0.46,
        )

    # Forward prow energy lance / bow cannon emitter on +X
    prow_plate = [(2.12, 0.16), (2.78, 0.04), (2.78, -0.06), (2.12, -0.18)]
    extras_build.plate("dread_prow_glow", prow_plate, mats["cyan"], -0.48)
    extras_build.wire(
        "dread_prow_filament",
        [[(1.96, -0.01), (2.86, -0.01)]],
        mats["white"],
        det_r * 0.95,
        -0.50,
    )

    # Three distinct dorsal turret bumps along the battleship spine
    turrets = [
        # (center_x, base_z, half_w, height, barrel_len)
        (-1.46, 0.68, 0.44, 0.48, 0.56),
        (0.06, 0.65, 0.48, 0.56, 0.64),
        (1.42, 0.60, 0.40, 0.44, 0.52),
    ]
    for idx, (tx, bz, hw, th, blen) in enumerate(turrets):
        dome = [
            (tx - hw, bz),
            (tx - hw * 0.74, bz + th * 0.78),
            (tx - hw * 0.24, bz + th),
            (tx + hw * 0.48, bz + th * 0.92),
            (tx + hw * 0.88, bz + th * 0.46),
            (tx + hw, bz),
        ]
        extras_build.prism("dread_turret_" + str(idx), dome, 0.52, mats["hull_dark"])
        extras_build.wire(
            "dread_turret_rim_" + str(idx),
            [extras_build.closed(dome)],
            mats["magenta"],
            turret_r,
            -0.48,
        )
        # Turret sensor visor
        visor = [
            (tx - hw * 0.36, bz + th * 0.58),
            (tx + hw * 0.46, bz + th * 0.54),
            (tx + hw * 0.56, bz + th * 0.38),
            (tx - hw * 0.36, bz + th * 0.40),
        ]
        extras_build.plate("dread_turret_visor_" + str(idx), visor, mats["cyan"], -0.50)

        # Twin forward-angled turret barrels
        for b_idx, z_off in enumerate((0.68, 0.44)):
            by = bz + th * z_off
            bx0 = tx + hw * 0.58
            bx1 = bx0 + blen
            extras_build.wire(
                f"dread_turret_{idx}_barrel_{b_idx}",
                [[(bx0, by), (bx1, by + 0.04)]],
                mats["cyan"],
                det_r * 1.1,
                -0.51,
            )
            extras_build.plate(
                f"dread_turret_{idx}_muzzle_{b_idx}",
                extras_build.circle(bx1, by + 0.04, 0.042, 12, xradius=0.055),
                mats["white"],
                -0.52,
            )

    # Prominent mid-hull glowing reactor core
    core_x, core_z = 0.08, -0.08
    # Armored octagonal core housing recess
    core_bay = [
        (core_x - 0.74, core_z + 0.34),
        (core_x - 0.42, core_z + 0.56),
        (core_x + 0.42, core_z + 0.56),
        (core_x + 0.74, core_z + 0.34),
        (core_x + 0.74, core_z - 0.34),
        (core_x + 0.42, core_z - 0.56),
        (core_x - 0.42, core_z - 0.56),
        (core_x - 0.74, core_z - 0.34),
    ]
    extras_build.plate("dread_core_bay", core_bay, mats["hull"], -0.47)
    extras_build.wire(
        "dread_core_bay_rim",
        [extras_build.closed(core_bay)],
        mats["cyan"],
        core_r,
        -0.49,
    )

    # Concentric glowing reactor core layers (magenta aura -> orange plasma -> white-hot heart)
    extras_build.plate(
        "dread_core_outer",
        extras_build.circle(core_x, core_z, 0.40, 32, xradius=0.46),
        mats["magenta"],
        -0.50,
    )
    extras_build.plate(
        "dread_core_mid",
        extras_build.circle(core_x, core_z, 0.27, 28, xradius=0.31),
        mats["orange"],
        -0.51,
    )
    extras_build.plate(
        "dread_core_hot",
        extras_build.circle(core_x, core_z, 0.14, 24, xradius=0.17),
        mats["white"],
        -0.52,
    )
    # Cyan containment cage ribs crossing the core aperture
    cage = [
        [(core_x - 0.52, core_z + 0.24), (core_x - 0.22, core_z + 0.14)],
        [(core_x + 0.52, core_z + 0.24), (core_x + 0.22, core_z + 0.14)],
        [(core_x - 0.52, core_z - 0.24), (core_x - 0.22, core_z - 0.14)],
        [(core_x + 0.52, core_z - 0.24), (core_x + 0.22, core_z - 0.14)],
    ]
    extras_build.wire("dread_core_cage", cage, mats["cyan"], det_r * 0.95, -0.53)

    # Power conduits feeding fore and aft from the core
    conduits = [
        [(-2.36, 0.12), (core_x - 0.74, core_z + 0.18)],
        [(-2.34, -0.26), (core_x - 0.74, core_z - 0.18)],
        [(core_x + 0.74, core_z + 0.16), (2.14, 0.10)],
        [(core_x + 0.74, core_z - 0.16), (2.06, -0.14)],
    ]
    extras_build.wire("dread_conduits", conduits, mats["cyan_soft"], det_r * 0.9, -0.48)

    # Structural bulkhead seams across the long hull
    bulkheads = [
        [(-1.86, 0.58), (-1.86, -0.78)],
        [(-1.02, 0.62), (-1.02, -0.82)],
        [(1.06, 0.56), (1.06, -0.80)],
        [(1.82, 0.48), (1.82, -0.56)],
    ]
    extras_build.wire("dread_bulkheads", bulkheads, mats["violet"], det_r * 0.85, -0.46)

    # Triple stern engine bank on -X
    for idx, tz in enumerate((0.34, -0.04, -0.42)):
        extras_build.plate(
            "dread_engine_" + str(idx),
            [(-2.64, tz + 0.13), (-2.90, tz), (-2.64, tz - 0.13)],
            mats["magenta"] if idx != 1 else mats["orange"],
            -0.47,
        )
        extras_build.plate(
            "dread_engine_core_" + str(idx),
            [(-2.64, tz + 0.055), (-2.79, tz), (-2.64, tz - 0.055)],
            mats["white"],
            -0.49,
        )

    frame_w, _ = STYLE["camera"]["frames"]["boss_dreadnought"]
    extras_build.side_camera(frame_w)
    render_asset("boss_dreadnought")


def build_contact_sheet():
    min_width, min_height = level1_assets.CONTACT_SHEET["size"]
    width = int(min_width * STYLE["contact_sheet_scale"])
    height = int(min_height * STYLE["contact_sheet_scale"])
    canvas = np.zeros((height, width, 4), dtype=np.float32)

    top = np.array(extras_build.color("hull")[:3], dtype=np.float32) * 1.4
    bottom = np.array(extras_build.color("void")[:3], dtype=np.float32) + np.array(
        (0.010, 0.0, 0.022), dtype=np.float32
    )
    t = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    canvas[..., :3] = bottom * (1.0 - t) + top * t
    canvas[..., 3] = 1.0

    cyan = np.array(extras_build.color("cyan"), dtype=np.float32)
    magenta = np.array(extras_build.color("magenta"), dtype=np.float32)
    violet = np.array(extras_build.color("violet"), dtype=np.float32)

    for y in range(44, height - 32, 60):
        canvas[y:y + 1, :, :3] += cyan[:3] * 0.075
    for x in range(28, width, 84):
        canvas[:, x:x + 1, :3] += violet[:3] * 0.045

    margin = STYLE["b13"]["sheet_margin"]
    # Upper-left box (enemy_lancer), upper-right box (enemy_bomber), bottom box (boss_dreadnought)
    extras_build.draw_rect(canvas, margin, 510, 770, height - 48, (0.0, 0.0, 0.0, 0.26))
    extras_build.draw_rect(canvas, 800, 510, width - margin, height - 48, (0.0, 0.0, 0.0, 0.26))
    extras_build.draw_rect(canvas, margin, 48, width - margin, 482, (0.0, 0.0, 0.0, 0.26))

    for name, (scale, xpos, ypos) in STYLE["b13"]["sheet_placements"].items():
        img = extras_build.image_array(asset_path(name))
        img = extras_build.resize_nearest(
            img, max(1, int(img.shape[1] * scale)), max(1, int(img.shape[0] * scale))
        )
        extras_build.composite(canvas, img, xpos, ypos)

    canvas[height - 48:height - 46, margin:width - margin, :3] = cyan[:3] * 0.65
    canvas[482:484, margin:width - margin, :3] = violet[:3] * 0.65
    canvas[46:48, margin:width - margin, :3] = magenta[:3] * 0.72

    extras_build.write_image(asset_path(CONTACT_SHEET_NAME), canvas)
    print("[level1-b13] wrote " + CONTACT_SHEET_NAME, flush=True)


BUILDERS = {
    "enemy_lancer": build_enemy_lancer,
    "enemy_bomber": build_enemy_bomber,
    "boss_dreadnought": build_boss_dreadnought,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    for name in ASSETS:
        if name not in BUILDERS:
            raise RuntimeError("missing builder: " + name)
    for name in ASSETS:
        BUILDERS[name]()
    build_contact_sheet()
    print("[level1-b13] complete", flush=True)


if __name__ == "__main__":
    main()
