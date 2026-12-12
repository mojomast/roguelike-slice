"""Procedural Level 1 neon synthwave enemy_sentinel asset (96x72, facing +X).

Builds a heavy armored mini-gunship with thick layered side plating, dorsal and
ventral armor sponsons, dual rear thrusters, an armored forward sensor visor,
and a triple-barrel turret facing right (+X) like enemy_sniper. Imports helpers
from assets/level1/extras/build.py and assets/level1/_shared/neon_style.py
without modifying them.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level1/extras/build_b22s.py
"""
import copy
import os
import sys

import bpy

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
SHARED_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "_shared"))
for path in (SCRIPT_DIR, SHARED_DIR):
    if path not in sys.path:
        sys.path.insert(0, path)

import build as extras_build  # noqa: E402
import neon_style  # noqa: E402

SEED = 2201
ASSET_NAME = "enemy_sentinel"
ASSET_SIZE = (96, 72)
OUT_DIR = os.environ.get("LEVEL1_OUT") or SCRIPT_DIR

STYLE = copy.deepcopy(neon_style.STYLE)
STYLE["camera"]["frames"][ASSET_NAME] = (2.88, 2.16)
STYLE["sentinel"] = {
    "rim_scale": 1.42,
    "detail_scale": 0.92,
    "barrel_scale": 1.05,
    "hull_depth": 0.44,
    "sponson_depth": 0.34,
    "plate_depth": 0.50,
    "turret_depth": 0.36,
    "muzzle_hot_strength": 13.5,
    "visor_hot_strength": 11.0,
    "barrel_zs": (0.21, 0.0, -0.21),
    "barrel_x0": 0.54,
    "barrel_x1s": (1.16, 1.24, 1.16),
    "thruster_zs": (0.28, -0.28),
}


def asset_path(name=ASSET_NAME):
    return os.path.join(OUT_DIR, name + ".png")


def configure_render(name=ASSET_NAME):
    scene = bpy.context.scene
    width, height = ASSET_SIZE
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


def build_enemy_sentinel():
    """96x72 neon synthwave heavy armored mini-gunship facing +X."""
    extras_build.reset_scene()
    cfg = STYLE["sentinel"]
    mats = extras_build.shared_materials("_sentinel")
    mats["muzzle_hot"] = extras_build.emission_material(
        "sentinel_muzzle_hot", "white", cfg["muzzle_hot_strength"]
    )
    mats["visor_hot"] = extras_build.emission_material(
        "sentinel_visor_hot", "orange", cfg["visor_hot_strength"]
    )

    r = STYLE["materials"]["wire_radius"]
    rim_r = r * cfg["rim_scale"]
    det_r = r * cfg["detail_scale"]
    bar_r = r * cfg["barrel_scale"]

    # 1. Heavy armored main gunship hull (boxy-chamfered fortress silhouette)
    hull = [
        (0.54, 0.42),
        (0.18, 0.68),
        (-0.74, 0.68),
        (-1.08, 0.46),
        (-1.08, -0.46),
        (-0.74, -0.68),
        (0.18, -0.68),
        (0.54, -0.42),
    ]
    extras_build.prism("sentinel_hull", hull, cfg["hull_depth"], mats["hull_dark"])
    extras_build.wire(
        "sentinel_hull_rim", [extras_build.closed(hull)], mats["magenta"], rim_r, -0.25
    )

    # 2. Thick dorsal and ventral armored shoulder sponsons
    for side in (-1, 1):
        sponson = [
            (-0.88, side * 0.56),
            (-0.62, side * 0.88),
            (0.08, side * 0.88),
            (0.32, side * 0.64),
            (0.06, side * 0.50),
            (-0.72, side * 0.50),
        ]
        extras_build.prism(
            f"sentinel_sponson_{side}", sponson, cfg["sponson_depth"], mats["hull"]
        )
        extras_build.wire(
            f"sentinel_sponson_rim_{side}",
            [extras_build.closed(sponson)],
            mats["cyan"],
            det_r * 1.15,
            -0.27,
        )
        # Heavy armor bulkhead ribs on sponsons
        extras_build.wire(
            f"sentinel_sponson_rib_{side}",
            [
                [(-0.46, side * 0.84), (-0.46, side * 0.54)],
                [(-0.10, side * 0.84), (-0.10, side * 0.54)],
            ],
            mats["magenta"],
            det_r * 0.85,
            -0.29,
        )

    # 3. Thick layered side armor plating slab (central flank shield)
    side_plate = [
        (-0.82, 0.36),
        (-0.62, 0.48),
        (0.12, 0.48),
        (0.30, 0.32),
        (0.30, -0.32),
        (0.12, -0.48),
        (-0.62, -0.48),
        (-0.82, -0.36),
    ]
    extras_build.prism("sentinel_side_plate", side_plate, cfg["plate_depth"], mats["hull"])
    extras_build.wire(
        "sentinel_side_plate_rim",
        [extras_build.closed(side_plate)],
        mats["cyan"],
        rim_r * 0.92,
        -0.29,
    )

    # Inner recessed armor panel seams and armored vent core
    inner_plate = [
        (-0.64, 0.24),
        (-0.50, 0.32),
        (0.02, 0.32),
        (0.14, 0.20),
        (0.14, -0.20),
        (0.02, -0.32),
        (-0.50, -0.32),
        (-0.64, -0.24),
    ]
    extras_build.wire(
        "sentinel_inner_plate",
        [extras_build.closed(inner_plate)],
        mats["violet"],
        det_r * 0.95,
        -0.31,
    )
    # Horizontal armor reinforcement bars & reactor vent glow
    extras_build.wire(
        "sentinel_armor_ribs",
        [
            [(-0.56, 0.14), (0.06, 0.14)],
            [(-0.56, -0.14), (0.06, -0.14)],
            [(-0.26, 0.30), (-0.26, -0.30)],
        ],
        mats["magenta"],
        det_r * 0.82,
        -0.32,
    )
    extras_build.plate(
        "sentinel_core_vent",
        extras_build.rect(-0.26, 0.0, 0.34, 0.12),
        mats["visor_hot"],
        -0.33,
    )
    extras_build.plate(
        "sentinel_core_vent_hot",
        extras_build.rect(-0.26, 0.0, 0.18, 0.05),
        mats["muzzle_hot"],
        -0.34,
    )

    # 4. Armored forward sensor visor on upper-forward brow
    visor = [
        (0.16, 0.56),
        (0.42, 0.44),
        (0.36, 0.34),
        (0.12, 0.42),
    ]
    extras_build.plate("sentinel_visor_outer", visor, mats["visor_hot"], -0.32)
    visor_core = [
        (0.20, 0.51),
        (0.37, 0.43),
        (0.34, 0.38),
        (0.17, 0.44),
    ]
    extras_build.plate("sentinel_visor_core", visor_core, mats["muzzle_hot"], -0.33)

    # 5. Forward triple-barrel turret housing and three parallel barrels (+X)
    turret = [
        (0.30, 0.34),
        (0.62, 0.30),
        (0.68, 0.22),
        (0.68, -0.22),
        (0.62, -0.30),
        (0.30, -0.34),
    ]
    extras_build.prism("sentinel_turret", turret, cfg["turret_depth"], mats["hull_dark"])
    extras_build.wire(
        "sentinel_turret_rim",
        [extras_build.closed(turret)],
        mats["magenta"],
        rim_r * 0.90,
        -0.31,
    )

    x0 = cfg["barrel_x0"]
    for idx, (bz, x1) in enumerate(zip(cfg["barrel_zs"], cfg["barrel_x1s"])):
        extras_build.wire(
            f"sentinel_barrel_{idx}",
            [[(x0, bz), (x1, bz)]],
            mats["cyan"],
            bar_r,
            -0.33,
        )
        extras_build.wire(
            f"sentinel_barrel_core_{idx}",
            [[(x0 + 0.08, bz), (x1 - 0.04, bz)]],
            mats["muzzle_hot"],
            bar_r * 0.40,
            -0.34,
        )
        extras_build.plate(
            f"sentinel_muzzle_{idx}",
            extras_build.circle(x1, bz, 0.044, 12, xradius=0.055),
            mats["muzzle_hot"],
            -0.35,
        )

    # Vertical magnetic stabilizer clamp spanning all three barrels
    extras_build.wire(
        "sentinel_barrel_clamp",
        [
            [(0.84, 0.28), (0.84, -0.28)],
            [(1.02, 0.26), (1.02, -0.26)],
        ],
        mats["magenta"],
        det_r * 0.92,
        -0.35,
    )

    # 6. Dual heavy rear thruster nozzles and exhaust plumes (-X)
    for idx, tz in enumerate(cfg["thruster_zs"]):
        nozzle = [
            (-1.02, tz + 0.14),
            (-1.14, tz + 0.11),
            (-1.14, tz - 0.11),
            (-1.02, tz - 0.14),
        ]
        extras_build.prism(f"sentinel_nozzle_{idx}", nozzle, 0.30, mats["hull"])
        extras_build.wire(
            f"sentinel_nozzle_rim_{idx}",
            [extras_build.closed(nozzle)],
            mats["cyan"],
            det_r * 0.90,
            -0.29,
        )
        extras_build.plate(
            f"sentinel_exhaust_{idx}",
            [(-1.12, tz + 0.10), (-1.30, tz), (-1.12, tz - 0.10)],
            mats["visor_hot"],
            -0.30,
        )
        extras_build.plate(
            f"sentinel_exhaust_core_{idx}",
            [(-1.12, tz + 0.045), (-1.22, tz), (-1.12, tz - 0.045)],
            mats["muzzle_hot"],
            -0.31,
        )

    frame_w, _ = STYLE["camera"]["frames"][ASSET_NAME]
    extras_build.side_camera(frame_w)
    configure_render(ASSET_NAME)
    print("[level1-extras] rendering " + ASSET_NAME, flush=True)
    bpy.ops.render.render(write_still=True)


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    build_enemy_sentinel()
    print("[level1-extras] sentinel complete", flush=True)


if __name__ == "__main__":
    main()
