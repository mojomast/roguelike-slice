"""Procedural level 1 neon synthwave B16 extras (enemy_stalker, boss_overseer, boss_overseer_core).

Imports shared helpers from assets/level1/extras/build.py and assets/level1/_shared/
without modifying them.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level1/extras/build_b16.py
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

AREA = "extras_b16"
OUT_DIR = os.environ.get("LEVEL1_OUT") or SCRIPT_DIR
CONTACT_SHEET_NAME = "b16_contact"

# Asset specifications for ART-B16N (all side-view sprites facing +X, matching enemy_sniper).
ASSETS = {
    "enemy_stalker": {"kind": "sprite", "size": (80, 64)},
    "boss_overseer": {"kind": "sprite", "size": (320, 320)},
    "boss_overseer_core": {"kind": "sprite", "size": (64, 64)},
}

STYLE = copy.deepcopy(neon_style.STYLE)
STYLE["camera"]["frames"].update({
    "enemy_stalker": (2.50, 2.00),
    "boss_overseer": (5.60, 5.60),
    "boss_overseer_core": (2.20, 2.20),
})
STYLE["b16"] = {
    "stalker_rim_scale": 1.48,
    "stalker_detail_scale": 0.94,
    "stalker_barrel_scale": 1.12,
    "overseer_rim_scale": 1.72,
    "overseer_detail_scale": 1.06,
    "overseer_plate_scale": 1.42,
    "overseer_pod_scale": 1.38,
    "core_rim_scale": 1.60,
    "core_detail_scale": 0.95,
    "hot_strength": 13.0,
    "sheet_margin": 48,
    "sheet_placements": {
        "enemy_stalker": (4.5, 174, 520),
        "boss_overseer_core": (4.5, 210, 126),
        "boss_overseer": (2.25, 761, 90),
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
    print("[level1-b16] rendering " + name, flush=True)
    bpy.ops.render.render(write_still=True)


def _arc_plate(cx, cz, r_in, r_out, a0, a1, steps=8):
    outer = [
        (cx + math.cos(a0 + (a1 - a0) * i / steps) * r_out,
         cz + math.sin(a0 + (a1 - a0) * i / steps) * r_out)
        for i in range(steps + 1)
    ]
    inner = [
        (cx + math.cos(a1 - (a1 - a0) * i / steps) * r_in,
         cz + math.sin(a1 - (a1 - a0) * i / steps) * r_in)
        for i in range(steps + 1)
    ]
    return outer + inner


def build_enemy_stalker():
    """80x64 hunched hunter drone with a single targeting eye and twin barrels, facing +X."""
    extras_build.reset_scene()
    mats = extras_build.shared_materials("_stalker")
    r = STYLE["materials"]["wire_radius"]
    rim_r = r * STYLE["b16"]["stalker_rim_scale"]
    det_r = r * STYLE["b16"]["stalker_detail_scale"]
    bar_r = r * STYLE["b16"]["stalker_barrel_scale"]

    # Hunched predatory dorsal carapace leaning forward toward +X
    carapace = [
        (0.46, 0.34),
        (0.18, 0.64),
        (-0.34, 0.74),
        (-0.82, 0.56),
        (-1.04, 0.14),
        (-0.92, -0.34),
        (-0.56, -0.60),
        (-0.08, -0.54),
        (0.34, -0.36),
        (0.56, -0.02),
    ]
    extras_build.prism("stalker_carapace", carapace, 0.42, mats["hull_dark"])
    extras_build.wire(
        "stalker_carapace_rim", [extras_build.closed(carapace)], mats["magenta"], rim_r, -0.26
    )

    # Dorsal hunched spine ridge & sweeping sensor crest
    crest = [
        (-0.74, 0.52),
        (-0.32, 0.82),
        (0.16, 0.72),
        (0.02, 0.54),
        (-0.36, 0.58),
    ]
    extras_build.prism("stalker_crest", crest, 0.24, mats["hull"])
    extras_build.wire(
        "stalker_crest_rim", [extras_build.closed(crest)], mats["cyan"], det_r * 1.1, -0.28
    )

    # Ventral tucked hunter claw / stabilizer keel
    keel = [
        (-0.58, -0.52),
        (-0.30, -0.78),
        (0.14, -0.74),
        (0.32, -0.52),
        (-0.10, -0.46),
    ]
    extras_build.prism("stalker_keel", keel, 0.26, mats["hull"])
    extras_build.wire(
        "stalker_keel_rim", [extras_build.closed(keel)], mats["cyan"], det_r, -0.28
    )

    # Segmented hunched carapace rib seams
    ribs = [
        [(-0.62, 0.50), (-0.48, 0.06), (-0.64, -0.40)],
        [(-0.28, 0.60), (-0.16, 0.14), (-0.30, -0.44)],
    ]
    extras_build.wire("stalker_ribs", ribs, mats["violet"], det_r * 0.9, -0.28)

    # Single prominent targeting eye set into the hunched brow facing +X
    eye_x, eye_z = 0.20, 0.18
    socket = extras_build.circle(eye_x, eye_z, 0.24, 24, xradius=0.26)
    extras_build.plate("stalker_eye_socket", socket, mats["hull"], -0.29)
    extras_build.wire(
        "stalker_eye_bezel", [extras_build.closed(socket)], mats["cyan"], det_r * 1.05, -0.30
    )
    extras_build.plate(
        "stalker_eye_iris",
        extras_build.circle(eye_x + 0.03, eye_z, 0.16, 20, xradius=0.17),
        mats["magenta"],
        -0.31,
    )
    extras_build.plate(
        "stalker_eye_mid",
        extras_build.circle(eye_x + 0.05, eye_z, 0.10, 18, xradius=0.10),
        mats["orange"],
        -0.32,
    )
    extras_build.plate(
        "stalker_eye_pupil",
        extras_build.circle(eye_x + 0.07, eye_z, 0.055, 16, xradius=0.055),
        mats["white"],
        -0.33,
    )

    # Twin forward hunter barrels mounted below the eye pointing +X
    shroud = [
        (0.24, -0.06),
        (0.70, -0.08),
        (0.66, -0.44),
        (0.20, -0.42),
    ]
    extras_build.prism("stalker_barrel_shroud", shroud, 0.30, mats["hull_dark"])
    extras_build.wire(
        "stalker_shroud_rim", [extras_build.closed(shroud)], mats["magenta"], det_r, -0.29
    )

    for idx, bz in enumerate((-0.14, -0.36)):
        x0, x1 = 0.44, 1.06 if idx == 0 else 1.00
        extras_build.wire(
            "stalker_barrel_" + str(idx),
            [[(x0, bz), (x1, bz)]],
            mats["cyan"],
            bar_r,
            -0.31,
        )
        extras_build.wire(
            "stalker_barrel_core_" + str(idx),
            [[(x0 + 0.08, bz), (x1 - 0.04, bz)]],
            mats["white"],
            bar_r * 0.40,
            -0.32,
        )
        # Muzzle ring & hot tip
        extras_build.wire(
            "stalker_barrel_collar_" + str(idx),
            [[(x1 - 0.16, bz + 0.055), (x1 - 0.16, bz - 0.055)]],
            mats["magenta"],
            det_r * 0.85,
            -0.33,
        )
        extras_build.plate(
            "stalker_muzzle_" + str(idx),
            extras_build.circle(x1, bz, 0.045, 12, xradius=0.055),
            mats["white"],
            -0.34,
        )

    # Rear thruster nozzle and exhaust plume on -X
    extras_build.plate(
        "stalker_exhaust",
        [(-0.96, 0.08), (-1.16, -0.04), (-0.96, -0.18)],
        mats["orange"],
        -0.29,
    )
    extras_build.plate(
        "stalker_exhaust_core",
        [(-0.96, 0.02), (-1.08, -0.04), (-0.96, -0.10)],
        mats["white"],
        -0.31,
    )

    frame_w, _ = STYLE["camera"]["frames"]["enemy_stalker"]
    extras_build.side_camera(frame_w)
    render_asset("enemy_stalker")


def build_boss_overseer():
    """320x320 floating eye-fortress with two side pods and a ring of armor plates, facing +X."""
    extras_build.reset_scene()
    mats = extras_build.shared_materials("_overseer")
    r = STYLE["materials"]["wire_radius"]
    rim_r = r * STYLE["b16"]["overseer_rim_scale"]
    det_r = r * STYLE["b16"]["overseer_detail_scale"]
    plate_r = r * STYLE["b16"]["overseer_plate_scale"]
    pod_r = r * STYLE["b16"]["overseer_pod_scale"]

    # Central octagonal eye-fortress core body
    core_hull = [
        (math.cos(i * math.tau / 8.0 + math.pi / 8.0) * 1.38,
         math.sin(i * math.tau / 8.0 + math.pi / 8.0) * 1.38)
        for i in range(8)
    ]
    extras_build.prism("overseer_core_hull", core_hull, 0.86, mats["hull_dark"])
    extras_build.wire(
        "overseer_core_hull_rim", [extras_build.closed(core_hull)], mats["cyan"], rim_r, -0.48
    )

    # Ring of 8 armored floating plates encircling the central eye-fortress
    plate_count = 8
    span = math.tau / plate_count
    gap = 0.14
    for idx in range(plate_count):
        center_angle = idx * span + span * 0.5
        a0 = center_angle - (span * 0.5 - gap)
        a1 = center_angle + (span * 0.5 - gap)
        # Slightly flare the forward-facing (+X) brow plates for clear facing
        r_in = 1.50
        r_out = 1.98 if abs(math.cos(center_angle)) < 0.75 else 2.08
        poly = _arc_plate(0.0, 0.0, r_in, r_out, a0, a1, steps=6)
        extras_build.prism("overseer_armor_plate_" + str(idx), poly, 0.54, mats["hull_dark"])
        extras_build.wire(
            "overseer_armor_rim_" + str(idx),
            [extras_build.closed(poly)],
            mats["magenta"] if idx % 2 == 0 else mats["cyan"],
            plate_r,
            -0.50,
        )
        # Inner radial strut linking each armor plate to the core hull
        sx0, sz0 = math.cos(center_angle) * 1.24, math.sin(center_angle) * 1.24
        sx1, sz1 = math.cos(center_angle) * 1.54, math.sin(center_angle) * 1.54
        extras_build.wire(
            "overseer_strut_" + str(idx),
            [[(sx0, sz0), (sx1, sz1)]],
            mats["violet"],
            det_r * 1.05,
            -0.46,
        )

    # Forward (+X) targeting prow fin / brow visor accentuating rightward facing
    for side in (-1, 1):
        fin = [
            (1.62, side * 0.34),
            (2.38, side * 0.18),
            (2.26, side * 0.06),
            (1.56, side * 0.16),
        ]
        extras_build.prism("overseer_prow_fin_" + str(side), fin, 0.36, mats["hull"])
        extras_build.wire(
            "overseer_prow_fin_rim_" + str(side),
            [extras_build.closed(fin)],
            mats["cyan"],
            det_r * 1.15,
            -0.52,
        )

    # Two flanking side pods (dorsal & ventral) tethered to the fortress, aimed +X
    for side in (-1, 1):
        pz = side * 2.04
        px = -0.18
        pod_hull = [
            (px + 0.96, pz + side * 0.04),
            (px + 0.56, pz + side * 0.36),
            (px - 0.62, pz + side * 0.34),
            (px - 0.98, pz + side * 0.06),
            (px - 0.84, pz - side * 0.24),
            (px + 0.46, pz - side * 0.26),
        ]
        extras_build.prism("overseer_pod_" + str(side), pod_hull, 0.56, mats["hull_dark"])
        extras_build.wire(
            "overseer_pod_rim_" + str(side),
            [extras_build.closed(pod_hull)],
            mats["cyan"],
            pod_r,
            -0.52,
        )
        # Pod internal neon core orb
        extras_build.plate(
            "overseer_pod_orb_" + str(side),
            extras_build.circle(px + 0.08, pz + side * 0.05, 0.16, 18, xradius=0.22),
            mats["magenta"],
            -0.54,
        )
        extras_build.plate(
            "overseer_pod_orb_hot_" + str(side),
            extras_build.circle(px + 0.12, pz + side * 0.05, 0.075, 14, xradius=0.10),
            mats["white"],
            -0.55,
        )
        # Forward-facing pod emitter barrel pointing +X
        bx0, bx1 = px + 0.90, px + 1.56
        bz = pz + side * 0.04
        extras_build.wire(
            "overseer_pod_barrel_" + str(side),
            [[(bx0, bz), (bx1, bz)]],
            mats["magenta"],
            det_r * 1.25,
            -0.54,
        )
        extras_build.plate(
            "overseer_pod_muzzle_" + str(side),
            extras_build.circle(bx1, bz, 0.07, 14, xradius=0.085),
            mats["white"],
            -0.56,
        )
        # Tether conduit arms connecting each side pod to the central fortress
        tethers = [
            [(px - 0.40, pz - side * 0.24), (-0.46, side * 1.38)],
            [(px + 0.26, pz - side * 0.24), (0.18, side * 1.38)],
        ]
        extras_build.wire(
            "overseer_pod_tether_" + str(side), tethers, mats["cyan_soft"], det_r * 1.0, -0.45
        )
        # Rear pod thruster glow on -X
        extras_build.plate(
            "overseer_pod_thruster_" + str(side),
            [(px - 0.96, pz + side * 0.14), (px - 1.24, pz), (px - 0.96, pz - side * 0.14)],
            mats["orange"],
            -0.53,
        )

    # Central giant recessed eye socket and layered glowing iris looking +X
    socket_ring = extras_build.circle(0.0, 0.0, 1.06, 40)
    extras_build.plate("overseer_eye_socket", socket_ring, mats["hull"], -0.50)
    extras_build.wire(
        "overseer_eye_bezel", [extras_build.closed(socket_ring)], mats["magenta"], rim_r * 0.95, -0.52
    )
    inner_bezel = extras_build.circle(0.0, 0.0, 0.92, 36)
    extras_build.wire(
        "overseer_eye_inner_bezel", [extras_build.closed(inner_bezel)], mats["cyan"], det_r * 0.95, -0.53
    )

    # Concentric iris layers shifted slightly toward +X to look right
    eye_shift_x = 0.08
    extras_build.plate(
        "overseer_iris_violet",
        extras_build.circle(eye_shift_x, 0.0, 0.80, 36),
        mats["violet"],
        -0.54,
    )
    extras_build.plate(
        "overseer_iris_magenta",
        extras_build.circle(eye_shift_x + 0.02, 0.0, 0.62, 32),
        mats["magenta"],
        -0.55,
    )
    # Radial iris energy filaments
    spokes = []
    for i in range(12):
        ang = i * math.tau / 12.0
        spokes.append([
            (eye_shift_x + 0.02 + math.cos(ang) * 0.34, math.sin(ang) * 0.34),
            (eye_shift_x + 0.02 + math.cos(ang) * 0.76, math.sin(ang) * 0.76),
        ])
    extras_build.wire("overseer_iris_spokes", spokes, mats["cyan"], det_r * 0.75, -0.56)

    extras_build.plate(
        "overseer_iris_orange",
        extras_build.circle(eye_shift_x + 0.04, 0.0, 0.38, 28),
        mats["orange"],
        -0.57,
    )
    # Vertical slit hot white pupil
    extras_build.plate(
        "overseer_pupil_white",
        extras_build.circle(eye_shift_x + 0.06, 0.0, 0.28, 24, xradius=0.14),
        mats["white"],
        -0.58,
    )

    # Rear engine vents on -X of the main fortress
    for tz in (-0.36, 0.0, 0.36):
        extras_build.plate(
            "overseer_rear_vent_" + str(int(tz * 100)),
            [(-2.06, tz + 0.12), (-2.38, tz), (-2.06, tz - 0.12)],
            mats["orange"] if tz == 0.0 else mats["magenta"],
            -0.51,
        )
        extras_build.plate(
            "overseer_rear_vent_hot_" + str(int(tz * 100)),
            [(-2.06, tz + 0.05), (-2.24, tz), (-2.06, tz - 0.05)],
            mats["white"],
            -0.52,
        )

    frame_w, _ = STYLE["camera"]["frames"]["boss_overseer"]
    extras_build.side_camera(frame_w)
    render_asset("boss_overseer")


def build_boss_overseer_core():
    """64x64 glowing iris core sprite, centred on transparent background."""
    extras_build.reset_scene()
    mats = extras_build.shared_materials("_overseer_core")
    r = STYLE["materials"]["wire_radius"]
    rim_r = r * STYLE["b16"]["core_rim_scale"]
    det_r = r * STYLE["b16"]["core_detail_scale"]

    # Outer dark armored bezel ring
    outer = extras_build.circle(0.0, 0.0, 0.88, 36)
    extras_build.prism("core_base", outer, 0.24, mats["hull_dark"])
    extras_build.wire("core_outer_rim", [extras_build.closed(outer)], mats["cyan"], rim_r, -0.22)

    # 8 radial bezel notches around the outer casing
    notches = []
    for i in range(8):
        ang = i * math.tau / 8.0
        notches.append([
            (math.cos(ang) * 0.72, math.sin(ang) * 0.72),
            (math.cos(ang) * 0.94, math.sin(ang) * 0.94),
        ])
    extras_build.wire("core_notches", notches, mats["magenta"], det_r * 1.15, -0.24)

    # Layered glowing iris discs
    extras_build.plate(
        "core_iris_violet",
        extras_build.circle(0.0, 0.0, 0.74, 32),
        mats["violet"],
        -0.25,
    )
    extras_build.plate(
        "core_iris_magenta",
        extras_build.circle(0.0, 0.0, 0.58, 32),
        mats["magenta"],
        -0.26,
    )

    # Concentric iris ring & radial spokes
    iris_ring = extras_build.circle(0.0, 0.0, 0.56, 32)
    extras_build.wire(
        "core_iris_ring", [extras_build.closed(iris_ring)], mats["cyan"], det_r * 0.95, -0.27
    )
    spokes = []
    for i in range(12):
        ang = i * math.tau / 12.0
        spokes.append([
            (math.cos(ang) * 0.30, math.sin(ang) * 0.30),
            (math.cos(ang) * 0.68, math.sin(ang) * 0.68),
        ])
    extras_build.wire("core_spokes", spokes, mats["cyan"], det_r * 0.75, -0.28)

    # Inner orange plasma halo & bright white vertical-slit pupil
    extras_build.plate(
        "core_iris_orange",
        extras_build.circle(0.0, 0.0, 0.34, 24),
        mats["orange"],
        -0.29,
    )
    extras_build.plate(
        "core_pupil_white",
        extras_build.circle(0.0, 0.0, 0.26, 24, xradius=0.13),
        mats["white"],
        -0.30,
    )

    frame_w, _ = STYLE["camera"]["frames"]["boss_overseer_core"]
    extras_build.side_camera(frame_w)
    render_asset("boss_overseer_core")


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

    margin = STYLE["b16"]["sheet_margin"]
    # Upper-left box (enemy_stalker), lower-left box (boss_overseer_core), right box (boss_overseer)
    extras_build.draw_rect(canvas, margin, 466, 660, height - 48, (0.0, 0.0, 0.0, 0.26))
    extras_build.draw_rect(canvas, margin, 48, 660, 440, (0.0, 0.0, 0.0, 0.26))
    extras_build.draw_rect(canvas, 690, 48, width - margin, height - 48, (0.0, 0.0, 0.0, 0.26))

    for name, (scale, xpos, ypos) in STYLE["b16"]["sheet_placements"].items():
        img = extras_build.image_array(asset_path(name))
        img = extras_build.resize_nearest(
            img, max(1, int(img.shape[1] * scale)), max(1, int(img.shape[0] * scale))
        )
        extras_build.composite(canvas, img, xpos, ypos)

    canvas[height - 48:height - 46, margin:width - margin, :3] = cyan[:3] * 0.65
    canvas[452:454, margin:660, :3] = violet[:3] * 0.65
    canvas[46:48, margin:width - margin, :3] = magenta[:3] * 0.72

    extras_build.write_image(asset_path(CONTACT_SHEET_NAME), canvas)
    print("[level1-b16] wrote " + CONTACT_SHEET_NAME, flush=True)


BUILDERS = {
    "enemy_stalker": build_enemy_stalker,
    "boss_overseer": build_boss_overseer,
    "boss_overseer_core": build_boss_overseer_core,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    for name in ASSETS:
        if name not in BUILDERS:
            raise RuntimeError("missing builder: " + name)
    for name in ASSETS:
        BUILDERS[name]()
    build_contact_sheet()
    print("[level1-b16] complete", flush=True)


if __name__ == "__main__":
    main()
