"""Procedural level 1 ui_cards_extra B32 assets: three Fusion Core card icons.

Run from the repository root:
    blender -b -P assets/level1/ui_cards_extra/build_b32.py
"""
import copy
import importlib.util
import math
import os
import sys

import bpy

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
SHARED_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "_shared"))
UI_CARDS_BUILD_PATH = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "ui_cards", "build.py"))
UI_CARDS_EXTRA_BUILD_PATH = os.path.abspath(os.path.join(SCRIPT_DIR, "build.py"))

if SHARED_DIR not in sys.path:
    sys.path.insert(0, SHARED_DIR)
import level1_assets  # noqa: E402
import neon_style  # noqa: E402


def _load_module(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


ui_cards = _load_module("level1_ui_cards_build", UI_CARDS_BUILD_PATH)
ui_cards_extra = _load_module("level1_ui_cards_extra_build", UI_CARDS_EXTRA_BUILD_PATH)

AREA = "ui_cards_extra_b32"
OUT_DIR = os.environ.get("LEVEL1_OUT") or SCRIPT_DIR
SEED = 32042

ICON_NAMES = (
    "mut_essence_amp",
    "mut_fusion_reactor",
    "mut_unstable_core",
)

ASSETS = {name: {"kind": "sprite", "size": (96, 96)} for name in ICON_NAMES}

STYLE = copy.deepcopy(neon_style.STYLE)
STYLE["palette"]["gold"] = ui_cards.STYLE["palette"]["gold"]
STYLE["icons"] = copy.deepcopy(ui_cards.STYLE["icons"])
STYLE["ui_cards_extra_b32"] = {
    "seed": SEED,
    "essence_amp": {
        "droplet_center_z": -0.08,
        "droplet_radius_x": 0.30,
        "droplet_radius_z": 0.30,
        "droplet_tip_z": 0.44,
        "droplet_arc_steps": 24,
        "droplet_core_scale": 0.44,
        "droplet_core_z_offset": -0.05,
        "droplet_rim_scale": 1.02,
        "ring_center": (0.00, -0.02),
        "ring_radius": 0.64,
        "ring_arc_steps": 28,
        "ring_gap_half_deg": 28.0,
        "ring_wire_scale": 0.92,
        "up_arrow_start": (0.00, 0.46),
        "up_arrow_end": (0.00, 0.82),
        "up_arrow_head": 0.25,
        "up_arrow_wire_scale": 1.04,
        "up_arrow_core_scale": 0.78,
        "side_chevrons_x": 0.64,
        "side_chevrons_z": 0.02,
        "side_chevron_w": 0.13,
        "side_chevron_h": 0.15,
        "side_chevron_scale": 0.92,
        "base_tick_half_w": 0.20,
        "base_tick_z": -0.76,
        "base_tick_scale": 0.95,
    },
    "fusion_reactor": {
        "core_sides": 6,
        "core_outer_r": 0.34,
        "core_inner_r": 0.19,
        "core_hub_r": 0.09,
        "core_rim_scale": 1.00,
        "core_inner_scale": 0.95,
        "orbit_radius": 0.62,
        "orbit_steps": 48,
        "orbit_wire_scale": 0.95,
        "slot_angles_deg": (45.0, 135.0, 225.0, 315.0),
        "slot_half_w": 0.15,
        "slot_half_h": 0.15,
        "slot_corner_r": 0.05,
        "slot_rim_scale": 0.85,
        "slot_core_r": 0.055,
        "slot_highlight_index": 0,
        "spoke_inner_r": 0.34,
        "spoke_outer_r": 0.47,
        "spoke_wire_scale": 0.88,
        "plus_size": 0.085,
        "plus_wire_scale": 0.90,
    },
    "unstable_core": {
        "core_sides": 8,
        "core_outer_r": 0.48,
        "core_inner_r": 0.24,
        "core_hub_r": 0.11,
        "core_rim_scale": 0.98,
        "core_inner_scale": 1.05,
        "crack_paths": (
            ((0.02, 0.02), (0.18, 0.22), (0.34, 0.18), (0.56, 0.44)),
            ((-0.02, -0.02), (-0.22, -0.14), (-0.28, -0.34), (-0.54, -0.48)),
            ((-0.02, 0.04), (-0.24, 0.20), (-0.48, 0.34)),
            ((0.04, -0.04), (0.26, -0.18), (0.48, -0.36)),
        ),
        "crack_wire_scale": 0.96,
        "crack_core_scale": 0.72,
        "spark_arcs": (
            ((0.56, 0.44), (0.72, 0.50), (0.66, 0.66)),
            ((-0.54, -0.48), (-0.70, -0.44), (-0.64, -0.66)),
            ((-0.48, 0.34), (-0.66, 0.46), (-0.58, 0.62)),
            ((0.48, -0.36), (0.68, -0.42), (0.62, -0.60)),
        ),
        "spark_arc_scale": 0.92,
        "spark_stars": (
            (0.68, 0.66, 0.14),
            (-0.68, -0.62, 0.14),
            (-0.64, 0.58, 0.12),
            (0.66, -0.58, 0.12),
            (0.04, 0.74, 0.11),
            (-0.04, -0.74, 0.11),
        ),
        "spark_star_scale": 0.88,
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
        ui_cards_extra._set_glare_param(
            glare, "threshold", "Threshold", STYLE["render"]["glare_threshold"]
        )
        ui_cards_extra._set_glare_param(
            glare, "size", "Size", STYLE["render"]["glare_size"]
        )
        ui_cards_extra._set_glare_param(
            glare, "mix", "Mix", STYLE["render"]["glare_mix"]
        )
        comp = nodes.new("CompositorNodeComposite")
        scene.node_tree.links.new(layers.outputs["Image"], glare.inputs["Image"])
        scene.node_tree.links.new(glare.outputs["Image"], comp.inputs["Image"])


def render_icon(name):
    world_w = STYLE["icons"]["world_width"]
    ui_cards.side_camera(world_w, world_w)
    configure_render(name)
    print("[ui_cards_extra_b32] rendering " + name, flush=True)
    bpy.ops.render.render(write_still=True)


def _regular_polygon(cx, cz, radius, sides, start_deg=0.0):
    base = math.radians(start_deg)
    return [
        (
            cx + math.cos(base + math.tau * i / float(sides)) * radius,
            cz + math.sin(base + math.tau * i / float(sides)) * radius,
        )
        for i in range(sides)
    ]


def _droplet_outline(cz, rx, rz, tip_z, arc_steps=24):
    """Smooth teardrop outline pointing up (+Z) with a rounded bottom lobe."""
    pts = [(0.0, tip_z)]
    # Right side curve from tip down to equator, then bottom semicircle, then left side up
    right_mid = (rx * 0.72, cz + (tip_z - cz) * 0.42)
    pts.append(right_mid)
    for i in range(arc_steps):
        a = -math.pi * i / float(arc_steps - 1)
        pts.append((math.cos(a) * rx, cz + math.sin(a) * rz))
    left_mid = (-rx * 0.72, cz + (tip_z - cz) * 0.42)
    pts.append(left_mid)
    return pts


def _lerp_pt(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)


# ---------------------------------------------------------------------------
# B32 Fusion Core mutation icons (96x96 RGBA, level 1 neon glyph style)
# ---------------------------------------------------------------------------

def build_mut_essence_amp():
    """Glowing essence droplet inside an up-arrow amplifier ring (Essence Amp)."""
    mats, rw, rd = ui_cards.icon_scene()
    cfg = STYLE["ui_cards_extra_b32"]["essence_amp"]

    # Outer open amplifier ring split at the top for the up-arrow crown
    rcx, rcz = cfg["ring_center"]
    rr = cfg["ring_radius"]
    gap = cfg["ring_gap_half_deg"]
    ring_arc = ui_cards.circle(
        rcx,
        rcz,
        rr,
        cfg["ring_arc_steps"],
        start=math.radians(90.0 + gap),
        end=math.radians(450.0 - gap),
    )
    ui_cards.wire(
        "ea_amp_ring",
        [ring_arc],
        mats["violet"],
        rw * cfg["ring_wire_scale"],
        -0.20,
    )

    # Side upward-pointing amplifier chevrons integrated onto the ring flanks
    scx = cfg["side_chevrons_x"]
    scz = cfg["side_chevrons_z"]
    scw = cfg["side_chevron_w"]
    sch = cfg["side_chevron_h"]
    side_chevrons = [
        [(-scx - scw, scz - sch * 0.5), (-scx, scz + sch * 0.5), (-scx + scw, scz - sch * 0.5)],
        [(scx - scw, scz - sch * 0.5), (scx, scz + sch * 0.5), (scx + scw, scz - sch * 0.5)],
    ]
    ui_cards.wire(
        "ea_side_chevrons",
        side_chevrons,
        mats["gold"],
        rd * cfg["side_chevron_scale"] * 1.25,
        -0.23,
    )

    # Bottom stabilizing tick below the ring to balance vertical silhouette
    btw = cfg["base_tick_half_w"]
    btz = cfg["base_tick_z"]
    ui_cards.wire(
        "ea_base_tick",
        [[(-btw, btz), (btw, btz)]],
        mats["cyan"],
        rd * cfg["base_tick_scale"],
        -0.21,
    )

    # Prominent upward amplifier arrow crowning the top of the ring
    a_start = cfg["up_arrow_start"]
    a_end = cfg["up_arrow_end"]
    ui_cards.wire(
        "ea_up_arrow",
        ui_cards.arrow_polys(a_start, a_end, cfg["up_arrow_head"]),
        mats["gold"],
        rw * cfg["up_arrow_wire_scale"],
        -0.24,
    )
    ui_cards.wire(
        "ea_up_arrow_core",
        [[a_start, _lerp_pt(a_start, a_end, 0.72)]],
        mats["white"],
        rd * cfg["up_arrow_core_scale"],
        -0.27,
    )

    # Central glowing essence droplet
    drop_pts = _droplet_outline(
        cfg["droplet_center_z"],
        cfg["droplet_radius_x"],
        cfg["droplet_radius_z"],
        cfg["droplet_tip_z"],
        cfg["droplet_arc_steps"],
    )
    ui_cards.plate("ea_droplet_hull", drop_pts, mats["hull"], -0.17)
    ui_cards.wire(
        "ea_droplet_rim",
        [ui_cards.closed(drop_pts)],
        mats["cyan"],
        rw * cfg["droplet_rim_scale"],
        -0.23,
    )

    # Glowing white inner essence core droplet
    cs = cfg["droplet_core_scale"]
    core_pts = _droplet_outline(
        cfg["droplet_center_z"] + cfg["droplet_core_z_offset"],
        cfg["droplet_radius_x"] * cs,
        cfg["droplet_radius_z"] * cs,
        cfg["droplet_center_z"] + (cfg["droplet_tip_z"] - cfg["droplet_center_z"]) * cs * 1.15,
        16,
    )
    ui_cards.plate("ea_droplet_core", core_pts, mats["white"], -0.26)
    render_icon("mut_essence_amp")


def build_mut_fusion_reactor():
    """Compact reactor core with orbiting weapon slots (Fusion Reactor)."""
    mats, rw, rd = ui_cards.icon_scene()
    cfg = STYLE["ui_cards_extra_b32"]["fusion_reactor"]

    # Outer circular orbital track
    orbit_r = cfg["orbit_radius"]
    ui_cards.wire(
        "fr_orbit_ring",
        [ui_cards.circle(0.0, 0.0, orbit_r, cfg["orbit_steps"])],
        mats["violet"],
        rd * cfg["orbit_wire_scale"] * 1.15,
        -0.19,
    )

    # Energy conduits linking the central reactor core to each orbiting slot
    spokes = []
    for deg in cfg["slot_angles_deg"]:
        a = math.radians(deg)
        spokes.append([
            (math.cos(a) * cfg["spoke_inner_r"], math.sin(a) * cfg["spoke_inner_r"]),
            (math.cos(a) * cfg["spoke_outer_r"], math.sin(a) * cfg["spoke_outer_r"]),
        ])
    ui_cards.wire(
        "fr_spokes",
        spokes,
        mats["magenta"],
        rd * cfg["spoke_wire_scale"],
        -0.20,
    )

    # Compact hexagonal reactor core at the center
    hex_pts = _regular_polygon(0.0, 0.0, cfg["core_outer_r"], cfg["core_sides"], start_deg=30.0)
    ui_cards.plate("fr_core_hull", hex_pts, mats["hull"], -0.17)
    ui_cards.wire(
        "fr_core_rim",
        [ui_cards.closed(hex_pts)],
        mats["magenta"],
        rw * cfg["core_rim_scale"],
        -0.23,
    )
    ui_cards.wire(
        "fr_core_inner",
        [ui_cards.circle(0.0, 0.0, cfg["core_inner_r"], 28)],
        mats["cyan"],
        rd * cfg["core_inner_scale"],
        -0.245,
    )
    ui_cards.plate(
        "fr_core_hub",
        ui_cards.circle(0.0, 0.0, cfg["core_hub_r"], 18),
        mats["white"],
        -0.27,
    )

    # Four orbiting slot pods around the track (one highlighted gold as the extra slot)
    hw = cfg["slot_half_w"]
    hh = cfg["slot_half_h"]
    cr = cfg["slot_corner_r"]
    hi_idx = cfg["slot_highlight_index"]
    for idx, deg in enumerate(cfg["slot_angles_deg"]):
        a = math.radians(deg)
        sx = math.cos(a) * orbit_r
        sz = math.sin(a) * orbit_r
        box = ui_cards.rounded_rect(sx, sz, hw, hh, cr, 4)
        ui_cards.plate("fr_slot_hull_%d" % idx, box, mats["hull"], -0.21)
        is_hi = idx == hi_idx
        rim_mat = mats["gold"] if is_hi else mats["cyan"]
        ui_cards.wire(
            "fr_slot_rim_%d" % idx,
            [ui_cards.closed(box)],
            rim_mat,
            rw * cfg["slot_rim_scale"],
            -0.24,
        )
        if is_hi:
            ui_cards.wire(
                "fr_slot_plus_%d" % idx,
                ui_cards.plus_polys(sx, sz, cfg["plus_size"]),
                mats["white"],
                rd * cfg["plus_wire_scale"],
                -0.27,
            )
        else:
            ui_cards.plate(
                "fr_slot_dot_%d" % idx,
                ui_cards.circle(sx, sz, cfg["slot_core_r"], 14),
                mats["white"],
                -0.27,
            )
    render_icon("mut_fusion_reactor")


def build_mut_unstable_core():
    """Cracked overcharged reactor core leaking sparks (Unstable Core)."""
    mats, rw, rd = ui_cards.icon_scene()
    cfg = STYLE["ui_cards_extra_b32"]["unstable_core"]

    # Octagonal overcharged core shell
    oct_pts = _regular_polygon(0.0, 0.0, cfg["core_outer_r"], cfg["core_sides"], start_deg=22.5)
    ui_cards.plate("uc_core_hull", oct_pts, mats["hull"], -0.17)
    ui_cards.wire(
        "uc_core_rim",
        [ui_cards.closed(oct_pts)],
        mats["magenta"],
        rw * cfg["core_rim_scale"],
        -0.22,
    )
    ui_cards.wire(
        "uc_core_inner",
        [ui_cards.circle(0.0, 0.0, cfg["core_inner_r"], 28)],
        mats["orange"],
        rd * cfg["core_inner_scale"],
        -0.235,
    )
    ui_cards.plate(
        "uc_core_hub",
        ui_cards.circle(0.0, 0.0, cfg["core_hub_r"], 18),
        mats["white"],
        -0.275,
    )

    # Jagged fissure cracks splitting outward through the core casing
    cracks = [list(path) for path in cfg["crack_paths"]]
    ui_cards.wire(
        "uc_cracks_glow",
        cracks,
        mats["orange"],
        rw * cfg["crack_wire_scale"],
        -0.245,
    )
    ui_cards.wire(
        "uc_cracks_core",
        cracks,
        mats["white"],
        rd * cfg["crack_core_scale"],
        -0.265,
    )

    # Leaking electric spark arcs escaping from the crack exits
    arcs = [list(arc) for arc in cfg["spark_arcs"]]
    ui_cards.wire(
        "uc_spark_arcs",
        arcs,
        mats["gold"],
        rd * cfg["spark_arc_scale"] * 1.1,
        -0.24,
    )

    # Crisp leaking spark bursts scattered around the perimeter
    star_polys = []
    for sx, sz, sr in cfg["spark_stars"]:
        star_polys += ui_cards.star_polys(sx, sz, sr, count=4, ratio=0.22)
    ui_cards.wire(
        "uc_spark_stars",
        star_polys,
        mats["gold"],
        rd * cfg["spark_star_scale"],
        -0.255,
    )
    render_icon("mut_unstable_core")


BUILDERS = {
    "mut_essence_amp": build_mut_essence_amp,
    "mut_fusion_reactor": build_mut_fusion_reactor,
    "mut_unstable_core": build_mut_unstable_core,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    missing = [name for name in ASSETS if name not in BUILDERS]
    if missing:
        raise RuntimeError("missing builders: " + ", ".join(missing))
    for name in ICON_NAMES:
        BUILDERS[name]()
    print("[ui_cards_extra_b32] complete", flush=True)


if __name__ == "__main__":
    main()
