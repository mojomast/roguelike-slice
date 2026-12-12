"""Procedural Level 1 neon synthwave B24 end-boss: boss_seraph_engine (384x288).

Builds:
  - assets/level1/extras/boss_seraph_engine.png (384x288, facing +X): a radiant
    angelic war machine with a central reactor eye ringed by a halo and two
    large symmetric segmented mechanical wings.

Imports shared helpers from assets/level1/extras/build.py and
assets/level1/_shared/neon_style.py without modifying them.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level1/extras/build_b24.py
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

SEED = 1024
OUT_DIR = os.environ.get("LEVEL1_OUT") or SCRIPT_DIR

ASSETS = {
    "boss_seraph_engine": (384, 288),
}

STYLE = copy.deepcopy(neon_style.STYLE)
STYLE["camera"]["frames"]["boss_seraph_engine"] = (7.68, 5.76)
STYLE["b24"] = {
    "rim_scale": 1.68,
    "detail_scale": 1.02,
    "wing_rim_scale": 1.44,
    "halo_rim_scale": 1.56,
    "core_depth": 0.88,
    "wing_depth": 0.44,
    "halo_depth": 0.30,
    "hull_alpha": 0.90,
    "hot_strength": 13.5,
    "halo_strength": 10.5,
    "glare_threshold": 0.48,
    "glare_size": 6,
    "glare_mix": -0.20,
}


def asset_path(name):
    return os.path.join(OUT_DIR, name + ".png")


def _arc_plate(cx, cz, r_in, r_out, a0, a1, steps=8):
    outer = [
        (
            cx + math.cos(a0 + (a1 - a0) * i / steps) * r_out,
            cz + math.sin(a0 + (a1 - a0) * i / steps) * r_out,
        )
        for i in range(steps + 1)
    ]
    inner = [
        (
            cx + math.cos(a1 - (a1 - a0) * i / steps) * r_in,
            cz + math.sin(a1 - (a1 - a0) * i / steps) * r_in,
        )
        for i in range(steps + 1)
    ]
    return outer + inner


def _diamond(cx, cz, rx, rz):
    return [
        (cx + rx, cz),
        (cx, cz + rz),
        (cx - rx, cz),
        (cx, cz - rz),
    ]


def configure_render(name):
    scene = bpy.context.scene
    width, height = ASSETS[name]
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
            glare, "threshold", "Threshold", STYLE["b24"]["glare_threshold"]
        )
        extras_build._set_glare_param(
            glare, "size", "Size", STYLE["b24"]["glare_size"]
        )
        extras_build._set_glare_param(
            glare, "mix", "Mix", STYLE["b24"]["glare_mix"]
        )
        comp = nodes.new("CompositorNodeComposite")
        scene.node_tree.links.new(layers.outputs["Image"], glare.inputs["Image"])
        scene.node_tree.links.new(glare.outputs["Image"], comp.inputs["Image"])


def render_asset(name):
    configure_render(name)
    print("[level1-b24] rendering " + name, flush=True)
    bpy.ops.render.render(write_still=True)


def _build_wing(side, mats, rim_r, wing_r, det_r):
    """Build one symmetric segmented mechanical wing (side = +1 upper, -1 lower)."""
    tag = "top" if side > 0 else "bot"
    s = float(side)

    # Heavy shoulder pauldron / hinge housing anchored to the central reactor core
    pauldron = [
        (-0.82, s * 0.92),
        (0.54, s * 0.98),
        (0.86, s * 1.38),
        (0.32, s * 1.66),
        (-0.68, s * 1.62),
        (-1.04, s * 1.24),
    ]
    extras_build.prism(f"seraph_pauldron_{tag}", pauldron, 0.56, mats["hull_dark"])
    extras_build.wire(
        f"seraph_pauldron_rim_{tag}",
        [extras_build.closed(pauldron)],
        mats["cyan"],
        wing_r,
        -0.46,
    )

    # Articulated two-segment leading wing spar sweeping out and slightly aft/fore
    spar_inner = [
        (-0.28, s * 1.48),
        (0.46, s * 1.54),
        (0.18, s * 2.28),
        (-0.56, s * 2.34),
        (-0.88, s * 1.98),
    ]
    extras_build.prism(f"seraph_spar_in_{tag}", spar_inner, 0.44, mats["hull_dark"])
    extras_build.wire(
        f"seraph_spar_in_rim_{tag}",
        [extras_build.closed(spar_inner)],
        mats["magenta"],
        wing_r,
        -0.48,
    )

    spar_outer = [
        (-0.48, s * 2.18),
        (0.24, s * 2.20),
        (1.62, s * 2.66),
        (1.18, s * 2.74),
        (-0.62, s * 2.54),
        (-1.42, s * 2.40),
    ]
    extras_build.prism(f"seraph_spar_out_{tag}", spar_outer, 0.36, mats["hull_dark"])
    extras_build.wire(
        f"seraph_spar_out_rim_{tag}",
        [extras_build.closed(spar_outer)],
        mats["cyan"],
        wing_r * 0.95,
        -0.49,
    )

    # Glowing mechanical pivot nodes at shoulder, elbow, and wrist joints
    for j_idx, (jx, jz, jr) in enumerate((
        (-0.08, s * 1.30, 0.16),
        (-0.24, s * 2.26, 0.15),
        (0.96, s * 2.54, 0.11),
    )):
        extras_build.plate(
            f"seraph_joint_ring_{tag}_{j_idx}",
            extras_build.circle(jx, jz, jr, 20),
            mats["orange"],
            -0.52,
        )
        extras_build.plate(
            f"seraph_joint_hot_{tag}_{j_idx}",
            extras_build.circle(jx, jz, jr * 0.50, 14),
            mats["white"],
            -0.54,
        )

    # 6 large segmented mechanical feather pinions fanning dramatically across the wing
    # Each entry: (root_x, root_z, tip_x, tip_z, half_width, edge_mat_key, vein_mat_key)
    feathers = (
        # Forward-swept angelic lance feathers framing the upper/lower brow (+X)
        (0.68, s * 1.46, 2.58, s * 2.14, 0.21, "cyan", "white"),
        (0.32, s * 1.88, 2.84, s * 2.62, 0.19, "orange", "white"),
        # High apex sovereign pinion
        (-0.26, s * 2.24, -1.32, s * 2.74, 0.22, "cyan", "orange"),
        # Swept-back primary mechanical wing pinions (-X)
        (-0.66, s * 2.12, -2.58, s * 2.56, 0.23, "magenta", "orange"),
        (-0.84, s * 1.72, -3.22, s * 1.98, 0.24, "cyan", "white"),
        (-0.88, s * 1.24, -3.38, s * 1.20, 0.22, "magenta", "orange"),
        (-0.82, s * 0.80, -2.84, s * 0.54, 0.19, "violet", "cyan"),
    )

    for idx, (rx, rz, tx, tz, hw, edge_key, vein_key) in enumerate(feathers):
        dx = tx - rx
        dz = tz - rz
        length = math.hypot(dx, dz)
        ux, uz = dx / length, dz / length
        nx, nz = -uz, ux
        # Segmented tapered feather polygon (narrow root, broad mid-blade, sharp tip)
        mx1 = rx + dx * 0.28
        mz1 = rz + dz * 0.28
        mx2 = rx + dx * 0.72
        mz2 = rz + dz * 0.72
        poly = [
            (rx + nx * (hw * 0.48), rz + nz * (hw * 0.48)),
            (mx1 + nx * hw, mz1 + nz * hw),
            (mx2 + nx * (hw * 0.74), mz2 + nz * (hw * 0.74)),
            (tx, tz),
            (mx2 - nx * (hw * 0.62), mz2 - nz * (hw * 0.62)),
            (mx1 - nx * (hw * 0.85), mz1 - nz * (hw * 0.85)),
            (rx - nx * (hw * 0.42), rz - nz * (hw * 0.42)),
        ]
        extras_build.prism(
            f"seraph_feather_{tag}_{idx}",
            poly,
            STYLE["b24"]["wing_depth"] * (0.95 - idx * 0.04),
            mats["hull_dark"] if idx % 2 == 0 else mats["hull"],
        )
        extras_build.wire(
            f"seraph_feather_rim_{tag}_{idx}",
            [extras_build.closed(poly)],
            mats[edge_key],
            wing_r * 0.82,
            -0.44 - idx * 0.005,
        )
        # Mechanical segmentation notch line across the mid-blade
        notch = [
            (mx1 + nx * (hw * 0.88), mz1 + nz * (hw * 0.88)),
            (mx1 - nx * (hw * 0.78), mz1 - nz * (hw * 0.78)),
        ]
        extras_build.wire(
            f"seraph_feather_notch_{tag}_{idx}",
            [notch],
            mats["violet"],
            det_r * 0.78,
            -0.47,
        )
        # Radiant plasma vein running along the center of each mechanical feather
        vein = [
            (rx + dx * 0.14, rz + dz * 0.14),
            (rx + dx * 0.84, rz + dz * 0.84),
        ]
        extras_build.wire(
            f"seraph_feather_vein_{tag}_{idx}",
            [vein],
            mats[vein_key],
            det_r * 0.72,
            -0.50,
        )
        # Bright glowing energy feather-tip node
        extras_build.plate(
            f"seraph_feather_tip_{tag}_{idx}",
            extras_build.circle(tx - ux * 0.08, tz - uz * 0.08, 0.065, 12),
            mats["white"],
            -0.53,
        )

    # Secondary inner energy struts linking the shoulder pauldron to the halo frame
    struts = [
        [(-0.36, s * 1.12), (-0.54, s * 1.54)],
        [(0.28, s * 1.14), (0.48, s * 1.50)],
    ]
    extras_build.wire(
        f"seraph_wing_strut_{tag}", struts, mats["cyan_soft"], det_r * 0.90, -0.42
    )


def build_boss_seraph_engine():
    """384x288 radiant angelic war machine facing +X: central reactor eye, halo, twin symmetric wings."""
    extras_build.reset_scene()
    mats = extras_build.shared_materials("_seraph")
    mats["hull_solid"] = extras_build.hull_material(
        "hull_solid_seraph", alpha=STYLE["b24"]["hull_alpha"]
    )
    mats["halo_gold"] = extras_build.emission_material(
        "halo_gold_seraph", "orange", STYLE["b24"]["halo_strength"]
    )
    mats["hot_core"] = extras_build.emission_material(
        "hot_core_seraph", "white", STYLE["b24"]["hot_strength"]
    )

    r = STYLE["materials"]["wire_radius"]
    rim_r = r * STYLE["b24"]["rim_scale"]
    det_r = r * STYLE["b24"]["detail_scale"]
    wing_r = r * STYLE["b24"]["wing_rim_scale"]
    halo_r = r * STYLE["b24"]["halo_rim_scale"]

    # 1. Two large symmetric segmented mechanical wings (upper +Z and lower -Z)
    for side in (1, -1):
        _build_wing(side, mats, rim_r, wing_r, det_r)

    # 2. Central armored seraphic core fuselage (octagonal/cathedral hull)
    core_hull = [
        (1.42, 0.42),
        (0.84, 1.16),
        (-0.68, 1.16),
        (-1.38, 0.56),
        (-1.54, 0.00),
        (-1.38, -0.56),
        (-0.68, -1.16),
        (0.84, -1.16),
        (1.42, -0.42),
    ]
    extras_build.prism("seraph_core_hull", core_hull, STYLE["b24"]["core_depth"], mats["hull_solid"])
    extras_build.wire(
        "seraph_core_hull_rim",
        [extras_build.closed(core_hull)],
        mats["cyan"],
        rim_r,
        -0.48,
    )

    # 3. Forward (+X) angelic prow mandibles & lance emitter array (clear right-facing read)
    for side in (1, -1):
        s = float(side)
        tag = "top" if side > 0 else "bot"
        prow_blade = [
            (1.18, s * 0.58),
            (2.58, s * 0.34),
            (3.26, s * 0.16),
            (2.74, s * 0.08),
            (1.38, s * 0.24),
        ]
        extras_build.prism(f"seraph_prow_{tag}", prow_blade, 0.42, mats["hull_solid"])
        extras_build.wire(
            f"seraph_prow_rim_{tag}",
            [extras_build.closed(prow_blade)],
            mats["cyan"],
            wing_r * 0.95,
            -0.52,
        )
        # Inner golden energy channel along the prow lance
        extras_build.wire(
            f"seraph_prow_channel_{tag}",
            [[(1.48, s * 0.34), (2.92, s * 0.17)]],
            mats["halo_gold"],
            det_r * 0.88,
            -0.54,
        )
        extras_build.plate(
            f"seraph_prow_tip_{tag}",
            extras_build.circle(3.22, s * 0.16, 0.08, 14),
            mats["hot_core"],
            -0.56,
        )

    # Central forward targeting spire / beacon right on the +X nose axis
    nose_spire = [
        (1.42, 0.14),
        (2.42, 0.06),
        (2.72, 0.00),
        (2.42, -0.06),
        (1.42, -0.14),
    ]
    extras_build.prism("seraph_nose_spire", nose_spire, 0.32, mats["hull_dark"])
    extras_build.wire(
        "seraph_nose_spire_rim",
        [extras_build.closed(nose_spire)],
        mats["magenta"],
        det_r * 1.05,
        -0.54,
    )

    # 4. Rear (-X) cathedral thruster keel & radiant exhaust plume (reinforces +X facing)
    rear_keel = [
        (-1.42, 0.44),
        (-2.22, 0.26),
        (-2.54, 0.00),
        (-2.22, -0.26),
        (-1.42, -0.44),
    ]
    extras_build.prism("seraph_rear_keel", rear_keel, 0.48, mats["hull_solid"])
    extras_build.wire(
        "seraph_rear_keel_rim",
        [extras_build.closed(rear_keel)],
        mats["violet"],
        wing_r * 0.90,
        -0.50,
    )
    for idx, (tz, tlen, tw) in enumerate((
        (0.00, 0.68, 0.16),
        (0.32, 0.44, 0.10),
        (-0.32, 0.44, 0.10),
    )):
        tx0 = -2.42 if tz == 0.0 else -2.14
        plume = [
            (tx0, tz + tw),
            (tx0 - tlen, tz),
            (tx0, tz - tw),
        ]
        extras_build.plate(f"seraph_thruster_plume_{idx}", plume, mats["halo_gold"], -0.52)
        inner_plume = [
            (tx0, tz + tw * 0.48),
            (tx0 - tlen * 0.56, tz),
            (tx0, tz - tw * 0.48),
        ]
        extras_build.plate(f"seraph_thruster_hot_{idx}", inner_plume, mats["hot_core"], -0.54)

    # 5. Radiant Sacred Halo ringing the central reactor eye
    halo_segments = 12
    seg_span = math.tau / halo_segments
    seg_gap = 0.07
    for idx in range(halo_segments):
        center_ang = idx * seg_span
        a0 = center_ang - (seg_span * 0.5 - seg_gap)
        a1 = center_ang + (seg_span * 0.5 - seg_gap)
        seg_poly = _arc_plate(0.0, 0.0, 1.32, 1.56, a0, a1, steps=5)
        extras_build.prism(
            f"seraph_halo_seg_{idx}", seg_poly, STYLE["b24"]["halo_depth"], mats["hull_dark"]
        )
        extras_build.wire(
            f"seraph_halo_seg_rim_{idx}",
            [extras_build.closed(seg_poly)],
            mats["halo_gold"] if idx % 2 == 0 else mats["hot_core"],
            halo_r * 0.85,
            -0.52,
        )
        # Radiant halo spoke ray projecting outward from each segment
        ca, sa = math.cos(center_ang), math.sin(center_ang)
        ray_len = 0.34 if idx % 3 == 0 else 0.22
        extras_build.wire(
            f"seraph_halo_ray_{idx}",
            [[(ca * 1.56, sa * 1.56), (ca * (1.56 + ray_len), sa * (1.56 + ray_len))]],
            mats["halo_gold"] if idx % 3 != 0 else mats["hot_core"],
            det_r * (1.15 if idx % 3 == 0 else 0.80),
            -0.54,
        )

    # Outer thin radiant halo containment ring + inner luminous ring
    halo_outer_ring = extras_build.circle(0.0, 0.0, 1.66, 48)
    extras_build.wire(
        "seraph_halo_outer_ring",
        [extras_build.closed(halo_outer_ring)],
        mats["halo_gold"],
        det_r * 0.90,
        -0.53,
    )
    halo_inner_ring = extras_build.circle(0.0, 0.0, 1.24, 44)
    extras_build.wire(
        "seraph_halo_inner_ring",
        [extras_build.closed(halo_inner_ring)],
        mats["cyan"],
        det_r * 0.95,
        -0.54,
    )

    # Cardinal sacred diamond sigils around the halo (top, bottom, fore, aft)
    for idx, (ang, rx, rz) in enumerate((
        (0.0, 0.16, 0.12),
        (math.pi * 0.5, 0.12, 0.18),
        (math.pi, 0.16, 0.12),
        (math.pi * 1.5, 0.12, 0.18),
    )):
        dx, dz = math.cos(ang) * 1.68, math.sin(ang) * 1.68
        extras_build.plate(
            f"seraph_halo_sigil_{idx}", _diamond(dx, dz, rx, rz), mats["hot_core"], -0.56
        )

    # 6. Central Reactor Eye (gazing right +X, ringed by the halo)
    eye_socket = extras_build.circle(0.02, 0.0, 1.04, 42)
    extras_build.plate("seraph_eye_socket", eye_socket, mats["hull_solid"], -0.51)
    extras_build.wire(
        "seraph_eye_bezel_outer",
        [extras_build.closed(eye_socket)],
        mats["magenta"],
        rim_r * 0.92,
        -0.53,
    )
    eye_inner_bezel = extras_build.circle(0.02, 0.0, 0.90, 36)
    extras_build.wire(
        "seraph_eye_bezel_inner",
        [extras_build.closed(eye_inner_bezel)],
        mats["cyan"],
        det_r * 0.95,
        -0.54,
    )

    # Concentric blazing iris layers shifted slightly toward +X
    ex = 0.10
    extras_build.plate(
        "seraph_iris_violet",
        extras_build.circle(ex, 0.0, 0.80, 36),
        mats["violet"],
        -0.55,
    )
    extras_build.plate(
        "seraph_iris_magenta",
        extras_build.circle(ex + 0.02, 0.0, 0.64, 32),
        mats["magenta"],
        -0.56,
    )
    extras_build.plate(
        "seraph_iris_gold",
        extras_build.circle(ex + 0.04, 0.0, 0.46, 28),
        mats["halo_gold"],
        -0.57,
    )

    # Radial iris reactor filaments
    filaments = []
    for i in range(12):
        ang = i * math.tau / 12.0
        filaments.append([
            (ex + 0.04 + math.cos(ang) * 0.24, math.sin(ang) * 0.24),
            (ex + math.cos(ang) * 0.82, math.sin(ang) * 0.82),
        ])
    extras_build.wire("seraph_iris_filaments", filaments, mats["cyan"], det_r * 0.56, -0.58)

    # Blazing white-hot reactor core & vertical angelic slit pupil
    extras_build.plate(
        "seraph_eye_core_hot",
        extras_build.circle(ex + 0.06, 0.0, 0.30, 24),
        mats["hot_core"],
        -0.59,
    )
    pupil = _diamond(ex + 0.08, 0.0, 0.11, 0.42)
    extras_build.plate("seraph_eye_pupil", pupil, mats["hull_solid"], -0.60)
    extras_build.wire(
        "seraph_eye_pupil_rim",
        [extras_build.closed(pupil)],
        mats["hot_core"],
        det_r * 0.55,
        -0.61,
    )
    extras_build.plate(
        "seraph_eye_glint",
        extras_build.circle(ex + 0.22, 0.18, 0.075, 14),
        mats["hot_core"],
        -0.62,
    )

    frame_w, _ = STYLE["camera"]["frames"]["boss_seraph_engine"]
    extras_build.side_camera(frame_w, zcenter=0.0, xcenter=0.0)
    render_asset("boss_seraph_engine")


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    build_boss_seraph_engine()
    print("[level1-b24] done ->", asset_path("boss_seraph_engine"), flush=True)


if __name__ == "__main__":
    main()
