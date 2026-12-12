"""Procedural Level 1 neon synthwave enemy_pulsar asset (80x80, symmetric, facing +X).

Builds a round reactor-core drone surrounded by a glowing ring emitter,
visibly charged and about to emit a radial energy pulse. Imports helpers
from assets/level1/extras/build.py and assets/level1/_shared/neon_style.py
without modifying them.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level1/extras/build_b15.py
"""
import copy
import math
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

SEED = 1501
ASSET_NAME = "enemy_pulsar"
ASSET_SIZE = (80, 80)
OUT_DIR = os.environ.get("LEVEL1_OUT") or SCRIPT_DIR

STYLE = copy.deepcopy(neon_style.STYLE)
STYLE["camera"]["frames"][ASSET_NAME] = (2.50, 2.50)
STYLE["pulsar"] = {
    "rim_scale": 1.38,
    "ring_scale": 1.65,
    "halo_scale": 0.72,
    "detail_scale": 0.92,
    "conduit_scale": 1.05,
    "core_hot_strength": 14.0,
    "ring_hot_strength": 10.0,
    "hull_depth": 0.34,
    "strut_depth": 0.24,
    "ring_radius": 0.94,
    "halo_radius": 1.08,
    "body_radius": 0.56,
    "chamber_radius": 0.40,
    "core_outer_radius": 0.29,
    "core_inner_radius": 0.16,
    "num_cardinal": 4,
    "num_nodes": 8,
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


def _rotated_rect(cx, cz, length, width, angle):
    """Return a 2D rectangle centered at (cx, cz) rotated by angle in XZ."""
    ca, sa = math.cos(angle), math.sin(angle)
    hx, hz = length * 0.5, width * 0.5
    corners = ((-hx, -hz), (hx, -hz), (hx, hz), (-hx, hz))
    return [(cx + x * ca - z * sa, cz + x * sa + z * ca) for x, z in corners]


def build_enemy_pulsar():
    """80x80 neon synthwave pulsar drone: round reactor core + glowing ring emitter."""
    extras_build.reset_scene()
    cfg = STYLE["pulsar"]
    mats = extras_build.shared_materials("_pulsar")
    mats["hot_core"] = extras_build.emission_material(
        "pulsar_hot_core", "white", cfg["core_hot_strength"]
    )
    mats["ring_hot"] = extras_build.emission_material(
        "pulsar_ring_hot", "cyan", cfg["ring_hot_strength"]
    )

    r = STYLE["materials"]["wire_radius"]
    rim_r = r * cfg["rim_scale"]
    ring_r = r * cfg["ring_scale"]
    halo_r = r * cfg["halo_scale"]
    det_r = r * cfg["detail_scale"]
    cond_r = r * cfg["conduit_scale"]

    r_ring = cfg["ring_radius"]
    r_halo = cfg["halo_radius"]
    r_body = cfg["body_radius"]
    r_chamber = cfg["chamber_radius"]

    # 1. Outer pulse-wave charge halo (thin concentric ring telegraphing imminent pulse)
    halo_pts = extras_build.closed(extras_build.circle(0.0, 0.0, r_halo, 48))
    extras_build.wire("pulsar_pulse_halo", [halo_pts], mats["cyan_soft"], halo_r, -0.20)

    # 2. Outer emitter ring backing plates (4 symmetric armored emitter arcs)
    for i in range(cfg["num_cardinal"]):
        base_ang = i * (math.tau / cfg["num_cardinal"])
        arc_span = 0.52
        outer_arc = extras_build.circle(
            0.0, 0.0, r_ring + 0.09, 10, start=base_ang - arc_span, end=base_ang + arc_span
        )
        inner_arc = list(
            reversed(
                extras_build.circle(
                    0.0,
                    0.0,
                    r_ring - 0.09,
                    10,
                    start=base_ang - arc_span,
                    end=base_ang + arc_span,
                )
            )
        )
        arc_poly = outer_arc + inner_arc
        extras_build.prism(
            f"pulsar_ring_housing_{i}", arc_poly, cfg["strut_depth"], mats["hull_dark"]
        )
        extras_build.wire(
            f"pulsar_ring_housing_rim_{i}",
            [extras_build.closed(arc_poly)],
            mats["violet"],
            det_r,
            -0.23,
        )

    # 3. Primary glowing ring emitter (continuous high-energy cyan ring around the core)
    emitter_pts = extras_build.closed(extras_build.circle(0.0, 0.0, r_ring, 48))
    extras_build.wire("pulsar_emitter_ring", [emitter_pts], mats["ring_hot"], ring_r, -0.27)

    # 4. Four cardinal armored pylons + glowing energy conduits linking core to emitter ring
    conduits = []
    for i in range(cfg["num_cardinal"]):
        ang = i * (math.tau / cfg["num_cardinal"])
        dx, dz = math.cos(ang), math.sin(ang)
        mid_r = (r_body + r_ring) * 0.5
        strut_len = (r_ring - r_body) + 0.14
        strut_poly = _rotated_rect(dx * mid_r, dz * mid_r, strut_len, 0.22, ang)
        extras_build.prism(
            f"pulsar_strut_{i}", strut_poly, cfg["strut_depth"], mats["hull"]
        )
        extras_build.wire(
            f"pulsar_strut_rim_{i}",
            [extras_build.closed(strut_poly)],
            mats["magenta"],
            det_r,
            -0.25,
        )
        conduits.append(
            [(dx * (r_chamber * 0.85), dz * (r_chamber * 0.85)), (dx * r_ring, dz * r_ring)]
        )

    # Diagonal energy spokes for symmetric radial charge transfer
    for i in range(cfg["num_cardinal"]):
        ang = (i + 0.5) * (math.tau / cfg["num_cardinal"])
        dx, dz = math.cos(ang), math.sin(ang)
        conduits.append(
            [(dx * (r_body * 0.90), dz * (r_body * 0.90)), (dx * r_ring, dz * r_ring)]
        )
    extras_build.wire("pulsar_conduits", conduits, mats["orange"], cond_r, -0.29)

    # 5. Eight symmetric discharge nodes on the emitter ring (cardinal hot, diagonal magenta)
    for i in range(cfg["num_nodes"]):
        ang = i * (math.tau / cfg["num_nodes"])
        nx, nz = math.cos(ang) * r_ring, math.sin(ang) * r_ring
        cardinal = (i % 2 == 0)
        outer_r = 0.105 if cardinal else 0.070
        inner_r = 0.055 if cardinal else 0.036
        extras_build.plate(
            f"pulsar_node_outer_{i}",
            extras_build.circle(nx, nz, outer_r, 16),
            mats["orange"] if cardinal else mats["magenta"],
            -0.31,
        )
        extras_build.plate(
            f"pulsar_node_inner_{i}",
            extras_build.circle(nx, nz, inner_r, 12),
            mats["hot_core"] if cardinal else mats["cyan"],
            -0.32,
        )

    # 6. Central round reactor-core drone body
    body_poly = extras_build.circle(0.0, 0.0, r_body, 24)
    extras_build.prism("pulsar_body", body_poly, cfg["hull_depth"], mats["hull_dark"])
    extras_build.wire(
        "pulsar_body_rim",
        [extras_build.closed(body_poly)],
        mats["magenta"],
        rim_r,
        -0.28,
    )

    # Inner containment bezel ring
    chamber_pts = extras_build.closed(extras_build.circle(0.0, 0.0, r_chamber, 24))
    extras_build.wire("pulsar_chamber_ring", [chamber_pts], mats["cyan"], det_r * 1.15, -0.31)

    # 7. Overcharged central reactor core (layered glowing discs)
    extras_build.plate(
        "pulsar_core_outer",
        extras_build.circle(0.0, 0.0, cfg["core_outer_radius"], 24),
        mats["orange"],
        -0.33,
    )
    extras_build.plate(
        "pulsar_core_mid",
        extras_build.circle(0.0, 0.0, cfg["core_outer_radius"] * 0.72, 20),
        mats["magenta"],
        -0.34,
    )
    extras_build.plate(
        "pulsar_core_inner",
        extras_build.circle(0.0, 0.0, cfg["core_inner_radius"], 18),
        mats["hot_core"],
        -0.35,
    )

    frame_w, _ = STYLE["camera"]["frames"][ASSET_NAME]
    extras_build.side_camera(frame_w)
    configure_render(ASSET_NAME)
    print("[level1-extras] rendering " + ASSET_NAME, flush=True)
    bpy.ops.render.render(write_still=True)


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    build_enemy_pulsar()
    print("[level1-extras] pulsar complete", flush=True)


if __name__ == "__main__":
    main()
