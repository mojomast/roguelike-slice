"""Procedural Level 1 neon synthwave enemy_scatterling asset (56x48, facing +X).

Builds a small ribbed organic-mechanical seed-pod drone with eight glowing
vents around its rim, facing right (+X) like enemy_sniper. Imports helpers
from assets/level1/extras/build.py and assets/level1/_shared/neon_style.py
without modifying them.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level1/extras/build_b23.py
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

SEED = 2301
ASSET_NAME = "enemy_scatterling"
ASSET_SIZE = (56, 48)
OUT_DIR = os.environ.get("LEVEL1_OUT") or SCRIPT_DIR

STYLE = copy.deepcopy(neon_style.STYLE)
STYLE["camera"]["frames"][ASSET_NAME] = (2.10, 1.80)
STYLE["scatterling"] = {
    "rim_scale": 1.42,
    "detail_scale": 0.92,
    "rib_scale": 0.88,
    "vent_scale": 1.05,
    "vent_hot_strength": 13.5,
    "vent_glow_strength": 10.0,
    "pod_depth": 0.34,
    "calyx_depth": 0.24,
    "pod_rx": 0.78,
    "pod_rz": 0.62,
    "pod_segments": 24,
    "vent_count": 8,
    "vent_ring_rx": 0.80,
    "vent_ring_rz": 0.64,
    "vent_nozzle_len": 0.14,
    "vent_outer_r": 0.072,
    "vent_core_r": 0.038,
    "rib_xs": (-0.48, -0.22, 0.04, 0.30, 0.54),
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


def _seed_pod_outline(rx, rz, count):
    """Build a slightly directional organic seed-pod contour facing +X."""
    pts = []
    for i in range(count):
        theta = math.tau * i / count
        cos_t = math.cos(theta)
        sin_t = math.sin(theta)
        # Subtle organic taper: slightly fuller toward +X prow, slightly pinched at -X stem
        taper = 1.0 + 0.08 * cos_t - 0.05 * (sin_t * sin_t) * (1.0 - cos_t)
        x = cos_t * rx
        z = sin_t * rz * taper
        pts.append((x, z))
    return pts


def build_enemy_scatterling():
    """56x48 neon synthwave ribbed seed-pod drone with 8 glowing rim vents, facing +X."""
    extras_build.reset_scene()
    cfg = STYLE["scatterling"]
    mats = extras_build.shared_materials("_scatterling")
    mats["vent_hot"] = extras_build.emission_material(
        "scatterling_vent_hot", "white", cfg["vent_hot_strength"]
    )
    mats["vent_glow"] = extras_build.emission_material(
        "scatterling_vent_glow", "orange", cfg["vent_glow_strength"]
    )

    r = STYLE["materials"]["wire_radius"]
    rim_r = r * cfg["rim_scale"]
    det_r = r * cfg["detail_scale"]
    rib_r = r * cfg["rib_scale"]
    vent_r = r * cfg["vent_scale"]

    # 1. Rear mechanical calyx fins (-X) and forward prow petals (+X) for clear +X facing
    for side in (-1, 1):
        rear_fin = [
            (-0.56, side * 0.34),
            (-0.88, side * 0.44),
            (-0.96, side * 0.24),
            (-0.74, side * 0.14),
        ]
        extras_build.prism(
            f"scatter_rear_fin_{side}", rear_fin, cfg["calyx_depth"], mats["hull"]
        )
        extras_build.wire(
            f"scatter_rear_fin_rim_{side}",
            [extras_build.closed(rear_fin)],
            mats["cyan"],
            det_r,
            -0.22,
        )

        prow_petal = [
            (0.46, side * 0.38),
            (0.86, side * 0.30),
            (0.98, side * 0.14),
            (0.72, side * 0.12),
        ]
        extras_build.prism(
            f"scatter_prow_petal_{side}", prow_petal, cfg["calyx_depth"], mats["hull"]
        )
        extras_build.wire(
            f"scatter_prow_petal_rim_{side}",
            [extras_build.closed(prow_petal)],
            mats["magenta"],
            det_r * 1.05,
            -0.23,
        )

    # 2. Main organic-mechanical seed-pod hull
    pod_outline = _seed_pod_outline(cfg["pod_rx"], cfg["pod_rz"], cfg["pod_segments"])
    extras_build.prism("scatter_pod_hull", pod_outline, cfg["pod_depth"], mats["hull_dark"])
    extras_build.wire(
        "scatter_pod_rim",
        [extras_build.closed(pod_outline)],
        mats["magenta"],
        rim_r,
        -0.24,
    )

    # Inner mechanical containment ring
    inner_ring = _seed_pod_outline(
        cfg["pod_rx"] * 0.64, cfg["pod_rz"] * 0.60, cfg["pod_segments"]
    )
    extras_build.wire(
        "scatter_inner_ring",
        [extras_build.closed(inner_ring)],
        mats["cyan"],
        det_r * 0.95,
        -0.26,
    )

    # 3. Curved organic-mechanical ribs spanning top-to-bottom across the pod
    rib_lines = []
    for rx_pos in cfg["rib_xs"]:
        ratio = max(-0.92, min(0.92, rx_pos / cfg["pod_rx"]))
        half_z = cfg["pod_rz"] * math.sqrt(max(0.05, 1.0 - ratio * ratio)) * 0.94
        bow = 0.08 * (1.0 - abs(ratio))
        pts = []
        steps = 9
        for s in range(steps):
            t = -1.0 + 2.0 * s / (steps - 1)
            px = rx_pos + bow * (1.0 - t * t)
            pz = t * half_z
            pts.append((px, pz))
        rib_lines.append(pts)
    extras_build.wire("scatter_ribs", rib_lines, mats["violet"], rib_r, -0.25)

    # Longitudinal spine ridge running along the seed pod
    extras_build.wire(
        "scatter_spine",
        [[(-0.74, 0.0), (0.76, 0.0)]],
        mats["cyan_soft"],
        det_r * 0.82,
        -0.26,
    )

    # 4. Central organic core chamber + forward-biased targeting optic (+X)
    core_poly = extras_build.circle(-0.04, 0.0, 0.20, 18, xradius=0.26)
    extras_build.plate("scatter_core_glow", core_poly, mats["magenta"], -0.27)
    core_inner = extras_build.circle(-0.02, 0.0, 0.10, 14, xradius=0.14)
    extras_build.plate("scatter_core_hot", core_inner, mats["cyan"], -0.28)

    # Forward sensor eye visor (+X side) for directional read
    visor = [
        (0.58, 0.0),
        (0.38, 0.14),
        (0.24, 0.08),
        (0.24, -0.08),
        (0.38, -0.14),
    ]
    extras_build.plate("scatter_visor_outer", visor, mats["vent_glow"], -0.29)
    visor_core = [
        (0.50, 0.0),
        (0.38, 0.07),
        (0.30, 0.0),
        (0.38, -0.07),
    ]
    extras_build.plate("scatter_visor_core", visor_core, mats["vent_hot"], -0.30)

    # 5. Eight glowing vents evenly arranged around the seed-pod rim
    vent_count = cfg["vent_count"]
    vent_struts = []
    for idx in range(vent_count):
        angle = math.tau * idx / vent_count
        ca = math.cos(angle)
        sa = math.sin(angle)
        bx = ca * (cfg["vent_ring_rx"] - 0.04)
        bz = sa * (cfg["vent_ring_rz"] - 0.04)
        vx = ca * (cfg["vent_ring_rx"] + cfg["vent_nozzle_len"] * 0.55)
        vz = sa * (cfg["vent_ring_rz"] + cfg["vent_nozzle_len"] * 0.55)

        # Short mechanical nozzle strut connecting rim to vent emitter
        vent_struts.append([(bx, bz), (vx, vz)])

        # Outer vent collar + glowing port + hot white center
        collar = extras_build.circle(vx, vz, cfg["vent_outer_r"] * 1.25, 12)
        extras_build.plate(f"scatter_vent_collar_{idx}", collar, mats["hull_dark"], -0.27)
        glow_mat = mats["vent_glow"] if idx % 2 == 0 else mats["cyan"]
        outer = extras_build.circle(vx, vz, cfg["vent_outer_r"], 12)
        extras_build.plate(f"scatter_vent_glow_{idx}", outer, glow_mat, -0.29)
        inner = extras_build.circle(vx, vz, cfg["vent_core_r"], 10)
        extras_build.plate(f"scatter_vent_core_{idx}", inner, mats["vent_hot"], -0.31)

    extras_build.wire("scatter_vent_struts", vent_struts, mats["cyan"], vent_r * 0.85, -0.26)

    frame_w, _ = STYLE["camera"]["frames"][ASSET_NAME]
    extras_build.side_camera(frame_w)
    configure_render(ASSET_NAME)
    print("[level1-extras] rendering " + ASSET_NAME, flush=True)
    bpy.ops.render.render(write_still=True)


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    build_enemy_scatterling()
    print("[level1-extras] scatterling complete", flush=True)


if __name__ == "__main__":
    main()
