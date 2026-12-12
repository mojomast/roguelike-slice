"""Procedural level 1 ui_cards_extra B35 assets: three mutation card icons.

Run from the repository root:
    blender -b -P assets/level1/ui_cards_extra/build_b35.py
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

AREA = "ui_cards_extra_b35"
OUT_DIR = os.environ.get("LEVEL1_OUT") or SCRIPT_DIR
SEED = 35042

ICON_NAMES = (
    "mut_clot_bomb",
    "mut_adrenaline",
    "mut_clotting_factor",
)

ASSETS = {name: {"kind": "sprite", "size": (96, 96)} for name in ICON_NAMES}

STYLE = copy.deepcopy(neon_style.STYLE)
STYLE["palette"]["gold"] = ui_cards.STYLE["palette"]["gold"]
STYLE["palette"]["crimson"] = (0.95, 0.015, 0.065, 1.0)
STYLE["palette"]["crimson_deep"] = (0.36, 0.004, 0.022, 1.0)
STYLE["palette"]["crimson_core"] = (0.68, 0.010, 0.048, 1.0)
STYLE["palette"]["crimson_glow"] = (1.00, 0.12, 0.16, 1.0)
STYLE["icons"] = copy.deepcopy(ui_cards.STYLE["icons"])
STYLE["ui_cards_extra_b35"] = {
    "seed": SEED,
    "crimson_rim_strength": 6.2,
    "crimson_fill_strength": 1.6,
    "crimson_core_strength": 3.4,
    "crimson_glow_strength": 8.5,
    "clot_bomb": {
        "glob_center": (-0.16, -0.12),
        "glob_base_r": 0.48,
        "glob_steps": 44,
        "glob_harmonics": (
            (2, 0.055, -0.45),
            (3, 0.048, 0.85),
            (4, 0.032, 2.10),
            (5, 0.018, -1.20),
        ),
        "glob_rim_scale": 1.08,
        "inner_lobe_center": (-0.22, -0.16),
        "inner_lobe_r": 0.25,
        "inner_lobe_harmonics": (
            (2, 0.030, 0.30),
            (3, 0.025, -0.90),
        ),
        "highlight_arc_center": (-0.26, 0.02),
        "highlight_arc_r": 0.18,
        "highlight_arc_start_deg": 98.0,
        "highlight_arc_end_deg": 182.0,
        "droplets": (
            (-0.62, -0.54, 0.075),
            (0.24, -0.56, 0.062),
        ),
        "collar_center": (0.14, 0.24),
        "collar_half_w": 0.11,
        "collar_half_h": 0.075,
        "collar_corner_r": 0.032,
        "collar_angle_deg": -38.0,
        "fuse_ctrl": (
            (0.18, 0.28),
            (0.30, 0.56),
            (0.56, 0.36),
            (0.64, 0.62),
        ),
        "fuse_steps": 20,
        "fuse_wire_scale": 0.92,
        "fuse_core_scale": 0.55,
        "spark_center": (0.65, 0.63),
        "spark_outer_r": 0.22,
        "spark_inner_ratio": 0.28,
        "spark_rays": 6,
        "spark_dot_r": 0.065,
        "ember_pts": (
            (0.46, 0.72),
            (0.76, 0.44),
        ),
        "ember_r": 0.038,
    },
    "adrenaline": {
        "angle_deg": 24.0,
        "origin": (0.00, 0.00),
        "barrel_x0": -0.34,
        "barrel_x1": 0.30,
        "barrel_half_h": 0.19,
        "barrel_corner_r": 0.045,
        "fluid_x0": -0.30,
        "fluid_x1": 0.18,
        "fluid_half_h": 0.135,
        "plunger_rod_x0": -0.68,
        "plunger_rod_x1": -0.34,
        "plunger_cap_x": -0.70,
        "plunger_cap_half_h": 0.20,
        "flange_x": -0.34,
        "flange_half_h": 0.27,
        "nozzle_x0": 0.30,
        "nozzle_x1": 0.44,
        "nozzle_half_h": 0.085,
        "needle_x0": 0.44,
        "needle_x1": 0.78,
        "tick_xs": (-0.18, -0.04, 0.10),
        "tick_z0": 0.05,
        "tick_z1": 0.18,
        "barrel_wire_scale": 0.92,
        "needle_wire_scale": 0.78,
        "bolt_pts": (
            (-0.62, 0.50),
            (-0.22, 0.50),
            (-0.34, 0.16),
            (0.06, 0.20),
            (-0.08, -0.22),
            (0.32, -0.18),
            (0.16, -0.58),
            (0.56, -0.46),
        ),
        "bolt_wire_scale": 1.02,
        "bolt_core_scale": 0.64,
        "tip_spark_r": 0.15,
        "tip_spark_ratio": 0.28,
    },
    "clotting_factor": {
        "outer_shield": (
            (0.00, 0.76),
            (0.62, 0.50),
            (0.56, -0.14),
            (0.00, -0.76),
            (-0.56, -0.14),
            (-0.62, 0.50),
        ),
        "shield_rim_scale": 0.94,
        "platelets": (
            # Top-left platelet
            (
                (-0.04, 0.66),
                (-0.52, 0.44),
                (-0.48, 0.10),
                (-0.14, 0.18),
            ),
            # Top-right platelet
            (
                (0.04, 0.66),
                (0.14, 0.18),
                (0.48, 0.10),
                (0.52, 0.44),
            ),
            # Center keystone platelet (hexagonal)
            (
                (0.00, 0.30),
                (0.24, 0.14),
                (0.22, -0.14),
                (0.00, -0.28),
                (-0.22, -0.14),
                (-0.24, 0.14),
            ),
            # Mid-left platelet
            (
                (-0.48, 0.02),
                (-0.26, 0.08),
                (-0.24, -0.18),
                (-0.06, -0.34),
                (-0.44, -0.18),
            ),
            # Mid-right platelet
            (
                (0.48, 0.02),
                (0.44, -0.18),
                (0.06, -0.34),
                (0.24, -0.18),
                (0.26, 0.08),
            ),
            # Bottom apex platelet
            (
                (0.00, -0.34),
                (0.28, -0.26),
                (0.00, -0.66),
                (-0.28, -0.26),
            ),
        ),
        "platelet_rim_scale": 0.62,
        "fibrin_links": (
            ((-0.10, 0.38), (0.10, 0.38)),
            ((-0.34, 0.12), (-0.18, 0.04)),
            ((0.34, 0.12), (0.18, 0.04)),
            ((-0.20, -0.22), (-0.06, -0.34)),
            ((0.20, -0.22), (0.06, -0.34)),
        ),
        "fibrin_scale": 0.85,
        "core_dot_r": 0.075,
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
    print("[ui_cards_extra_b35] rendering " + name, flush=True)
    bpy.ops.render.render(write_still=True)


def _emission_mat_rgba(name, rgba, strength):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    emit = nodes.new("ShaderNodeEmission")
    emit.inputs["Color"].default_value = rgba
    emit.inputs["Strength"].default_value = strength
    mat.node_tree.links.new(emit.outputs["Emission"], out.inputs["Surface"])
    return mat


def _crimson_materials():
    cfg = STYLE["ui_cards_extra_b35"]
    return {
        "crimson_rim": _emission_mat_rgba(
            "b35_crimson_rim", STYLE["palette"]["crimson"], cfg["crimson_rim_strength"]
        ),
        "crimson_fill": _emission_mat_rgba(
            "b35_crimson_fill", STYLE["palette"]["crimson_deep"], cfg["crimson_fill_strength"]
        ),
        "crimson_core": _emission_mat_rgba(
            "b35_crimson_core", STYLE["palette"]["crimson_core"], cfg["crimson_core_strength"]
        ),
        "crimson_glow": _emission_mat_rgba(
            "b35_crimson_glow", STYLE["palette"]["crimson_glow"], cfg["crimson_glow_strength"]
        ),
    }


def _organic_blob(cx, cz, base_r, harmonics, steps=44):
    pts = []
    for i in range(steps):
        a = math.tau * i / float(steps)
        r = base_r
        for freq, amp, phase in harmonics:
            r += amp * math.cos(freq * a + phase)
        pts.append((cx + math.cos(a) * r, cz + math.sin(a) * r))
    return pts


def _cubic_bezier(p0, p1, p2, p3, steps=20):
    pts = []
    for i in range(steps + 1):
        t = i / float(steps)
        u = 1.0 - t
        x = (
            (u ** 3) * p0[0]
            + 3.0 * (u ** 2) * t * p1[0]
            + 3.0 * u * (t ** 2) * p2[0]
            + (t ** 3) * p3[0]
        )
        z = (
            (u ** 3) * p0[1]
            + 3.0 * (u ** 2) * t * p1[1]
            + 3.0 * u * (t ** 2) * p2[1]
            + (t ** 3) * p3[1]
        )
        pts.append((x, z))
    return pts


# ---------------------------------------------------------------------------
# B35 mutation icons (96x96 RGBA, level 1 neon glyph style)
# ---------------------------------------------------------------------------

def build_mut_clot_bomb():
    """Heavy dark-red organic glob with a curved burning fuse trail (Clot Bomb)."""
    mats, rw, rd = ui_cards.icon_scene()
    cmats = _crimson_materials()
    cfg = STYLE["ui_cards_extra_b35"]["clot_bomb"]

    gx, gz = cfg["glob_center"]
    glob_pts = _organic_blob(
        gx, gz, cfg["glob_base_r"], cfg["glob_harmonics"], cfg["glob_steps"]
    )
    ui_cards.plate("cb_glob_fill", glob_pts, cmats["crimson_fill"], -0.17)
    ui_cards.wire(
        "cb_glob_rim",
        [ui_cards.closed(glob_pts)],
        cmats["crimson_rim"],
        rw * cfg["glob_rim_scale"],
        -0.22,
    )

    # Dense inner clot nucleus and glossy meniscus highlight
    ix, iz = cfg["inner_lobe_center"]
    inner_pts = _organic_blob(
        ix, iz, cfg["inner_lobe_r"], cfg["inner_lobe_harmonics"], 28
    )
    ui_cards.plate("cb_inner_core", inner_pts, cmats["crimson_core"], -0.19)
    hx, hz = cfg["highlight_arc_center"]
    hi_arc = ui_cards.circle(
        hx,
        hz,
        cfg["highlight_arc_r"],
        14,
        start=math.radians(cfg["highlight_arc_start_deg"]),
        end=math.radians(cfg["highlight_arc_end_deg"]),
    )
    ui_cards.wire("cb_highlight", [hi_arc], cmats["crimson_glow"], rd * 0.90, -0.24)

    # Small heavy viscous droplets near the base
    drop_rims = []
    for idx, (dx, dz, dr) in enumerate(cfg["droplets"]):
        d_poly = ui_cards.circle(dx, dz, dr, 16)
        ui_cards.plate("cb_drop_fill_%d" % idx, d_poly, cmats["crimson_fill"], -0.17)
        drop_rims.append(d_poly)
    ui_cards.wire("cb_drop_rims", drop_rims, cmats["crimson_rim"], rd * 0.95, -0.22)

    # Fuse collar seated on the upper-right of the glob
    cx, cz = cfg["collar_center"]
    collar = ui_cards_extra._rotate_pts(
        ui_cards.rounded_rect(
            cx, cz, cfg["collar_half_w"], cfg["collar_half_h"], cfg["collar_corner_r"], 4
        ),
        math.radians(cfg["collar_angle_deg"]),
        cx,
        cz,
    )
    ui_cards.plate("cb_collar_fill", collar, mats["hull"], -0.20)
    ui_cards.wire("cb_collar_rim", [ui_cards.closed(collar)], mats["magenta"], rd * 1.10, -0.23)

    # Curved fuse trail trailing up-right into a bright spark burst
    p0, p1, p2, p3 = cfg["fuse_ctrl"]
    fuse_pts = _cubic_bezier(p0, p1, p2, p3, cfg["fuse_steps"])
    ui_cards.wire(
        "cb_fuse_outer",
        [fuse_pts],
        mats["orange"],
        rw * cfg["fuse_wire_scale"],
        -0.23,
    )
    ui_cards.wire(
        "cb_fuse_core",
        [fuse_pts],
        mats["gold"],
        rd * cfg["fuse_core_scale"],
        -0.25,
    )

    sx, sz = cfg["spark_center"]
    sparks = ui_cards.star_polys(
        sx, sz, cfg["spark_outer_r"], count=cfg["spark_rays"], ratio=cfg["spark_inner_ratio"]
    )
    ui_cards.wire("cb_spark_rays", sparks, mats["gold"], rd * 1.05, -0.26)
    ui_cards.plate(
        "cb_spark_dot",
        ui_cards.circle(sx, sz, cfg["spark_dot_r"], 14),
        mats["white"],
        -0.28,
    )

    for idx, (ex, ez) in enumerate(cfg["ember_pts"]):
        ui_cards.plate(
            "cb_ember_%d" % idx,
            ui_cards.circle(ex, ez, cfg["ember_r"], 12),
            mats["orange"],
            -0.25,
        )

    render_icon("mut_clot_bomb")


def build_mut_adrenaline():
    """Neon syringe facing right with a jagged lightning pulse (Adrenaline)."""
    mats, rw, rd = ui_cards.icon_scene()
    cfg = STYLE["ui_cards_extra_b35"]["adrenaline"]
    ang = math.radians(cfg["angle_deg"])
    ox, oz = cfg["origin"]

    def rot(pts):
        return ui_cards_extra._rotate_pts(pts, ang, ox, oz)

    # Syringe barrel (rounded rect) + glowing magenta/crimson adrenaline fluid
    bx0, bx1, bh = cfg["barrel_x0"], cfg["barrel_x1"], cfg["barrel_half_h"]
    bcx = (bx0 + bx1) * 0.5
    bhw = (bx1 - bx0) * 0.5
    barrel_local = ui_cards.rounded_rect(bcx, 0.0, bhw, bh, cfg["barrel_corner_r"], 4)
    barrel_pts = rot(barrel_local)
    ui_cards.plate("adr_barrel_hull", barrel_pts, mats["hull"], -0.17)

    fx0, fx1, fh = cfg["fluid_x0"], cfg["fluid_x1"], cfg["fluid_half_h"]
    fluid_pts = rot([(fx0, fh), (fx1, fh), (fx1, -fh), (fx0, -fh)])
    ui_cards.plate("adr_fluid", fluid_pts, mats["magenta"], -0.19)

    ui_cards.wire(
        "adr_barrel_rim",
        [ui_cards.closed(barrel_pts)],
        mats["cyan"],
        rw * cfg["barrel_wire_scale"],
        -0.22,
    )

    # Plunger rod, thumb cap, and barrel finger flange on the left (-X)
    plunger_lines = [
        rot([(cfg["plunger_rod_x0"], 0.0), (cfg["plunger_rod_x1"], 0.0)]),
        rot([
            (cfg["plunger_cap_x"], cfg["plunger_cap_half_h"]),
            (cfg["plunger_cap_x"], -cfg["plunger_cap_half_h"]),
        ]),
        rot([
            (cfg["flange_x"], cfg["flange_half_h"]),
            (cfg["flange_x"], -cfg["flange_half_h"]),
        ]),
    ]
    ui_cards.wire("adr_plunger", plunger_lines, mats["cyan"], rw * 0.88, -0.22)

    # Graduation ticks along upper barrel wall
    ticks = [rot([(tx, cfg["tick_z0"]), (tx, cfg["tick_z1"])]) for tx in cfg["tick_xs"]]
    ui_cards.wire("adr_ticks", ticks, mats["white"], rd * 0.78, -0.23)

    # Tapered nozzle and sharp needle pointing right (+X)
    nx0, nx1, nh = cfg["nozzle_x0"], cfg["nozzle_x1"], cfg["nozzle_half_h"]
    nozzle_pts = rot([(nx0, nh), (nx1, nh * 0.55), (nx1, -nh * 0.55), (nx0, -nh)])
    ui_cards.plate("adr_nozzle_hull", nozzle_pts, mats["hull"], -0.18)
    ui_cards.wire("adr_nozzle_rim", [ui_cards.closed(nozzle_pts)], mats["cyan"], rd * 1.15, -0.22)

    needle_line = rot([(cfg["needle_x0"], 0.0), (cfg["needle_x1"], 0.0)])
    ui_cards.wire("adr_needle", [needle_line], mats["white"], rw * cfg["needle_wire_scale"], -0.24)

    # Small electric glint at needle tip
    tip_x, tip_z = needle_line[-1]
    tip_spark = ui_cards.star_polys(
        tip_x, tip_z, cfg["tip_spark_r"], count=4, ratio=cfg["tip_spark_ratio"]
    )
    ui_cards.wire("adr_tip_spark", tip_spark, mats["cyan"], rd * 0.80, -0.25)

    # Jagged lightning pulse surging diagonally across the syringe
    bolt = list(cfg["bolt_pts"])
    ui_cards.wire(
        "adr_bolt_outer",
        [bolt],
        mats["gold"],
        rw * cfg["bolt_wire_scale"],
        -0.25,
    )
    ui_cards.wire(
        "adr_bolt_core",
        [bolt],
        mats["white"],
        rd * cfg["bolt_core_scale"],
        -0.28,
    )

    render_icon("mut_adrenaline")


def build_mut_clotting_factor():
    """Interlocking crimson platelets forming a protective shield (Clotting Factor)."""
    mats, rw, rd = ui_cards.icon_scene()
    cmats = _crimson_materials()
    cfg = STYLE["ui_cards_extra_b35"]["clotting_factor"]

    # Outer shield silhouette backing and crisp neon perimeter
    shield_pts = list(cfg["outer_shield"])
    ui_cards.plate("cf_shield_hull", shield_pts, mats["hull"], -0.15)
    ui_cards.wire(
        "cf_shield_rim",
        [ui_cards.closed(shield_pts)],
        mats["cyan"],
        rw * cfg["shield_rim_scale"],
        -0.24,
    )

    # Six interlocking platelets tiling the shield interior
    platelet_rims = []
    for idx, poly in enumerate(cfg["platelets"]):
        pts = list(poly)
        fill_mat = cmats["crimson_core"] if idx == 2 else cmats["crimson_fill"]
        ui_cards.plate("cf_platelet_fill_%d" % idx, pts, fill_mat, -0.18 - (0.01 if idx == 2 else 0.0))
        platelet_rims.append(ui_cards.closed(pts))

    ui_cards.wire(
        "cf_platelet_rims",
        platelet_rims,
        cmats["crimson_rim"],
        rw * cfg["platelet_rim_scale"],
        -0.22,
    )

    # Glowing white/gold fibrin cross-links stitching the platelets together
    fibrin_polys = [[a, b] for a, b in cfg["fibrin_links"]]
    ui_cards.wire(
        "cf_fibrin_links",
        fibrin_polys,
        mats["white"],
        rd * cfg["fibrin_scale"],
        -0.26,
    )

    # Central glowing keystone nucleus
    ui_cards.plate(
        "cf_keystone_dot",
        ui_cards.circle(0.0, 0.0, cfg["core_dot_r"], 16),
        cmats["crimson_glow"],
        -0.27,
    )

    render_icon("mut_clotting_factor")


BUILDERS = {
    "mut_clot_bomb": build_mut_clot_bomb,
    "mut_adrenaline": build_mut_adrenaline,
    "mut_clotting_factor": build_mut_clotting_factor,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    missing = [name for name in ASSETS if name not in BUILDERS]
    if missing:
        raise RuntimeError("missing builders: " + ", ".join(missing))
    for name in ICON_NAMES:
        BUILDERS[name]()
    print("[ui_cards_extra_b35] complete", flush=True)


if __name__ == "__main__":
    main()
