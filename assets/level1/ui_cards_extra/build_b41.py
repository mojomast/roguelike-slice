"""Procedural level 1 ui_cards_extra B41 assets: three mutation card icons.

Run from the repository root:
    blender -b -P assets/level1/ui_cards_extra/build_b41.py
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

AREA = "ui_cards_extra_b41"
OUT_DIR = os.environ.get("LEVEL1_OUT") or SCRIPT_DIR
SEED = 41042

ICON_NAMES = (
    "mut_platelet_plating",
    "mut_hemostasis",
    "mut_marrow_driver",
)

ASSETS = {name: {"kind": "sprite", "size": (96, 96)} for name in ICON_NAMES}

STYLE = copy.deepcopy(neon_style.STYLE)
STYLE["palette"]["gold"] = ui_cards.STYLE["palette"]["gold"]
STYLE["palette"]["crimson"] = (0.95, 0.025, 0.085, 1.0)
STYLE["palette"]["crimson_deep"] = (0.34, 0.006, 0.028, 1.0)
STYLE["palette"]["crimson_core"] = (0.68, 0.015, 0.055, 1.0)
STYLE["palette"]["crimson_glow"] = (1.00, 0.16, 0.20, 1.0)
STYLE["palette"]["bone_fill"] = (0.62, 0.58, 0.50, 1.0)
STYLE["palette"]["bone_bright"] = (0.96, 0.94, 0.86, 1.0)
STYLE["palette"]["bone_shadow"] = (0.28, 0.25, 0.26, 1.0)
STYLE["palette"]["emerald"] = (0.08, 1.00, 0.68, 1.0)
STYLE["icons"] = copy.deepcopy(ui_cards.STYLE["icons"])
STYLE["ui_cards_extra_b41"] = {
    "seed": SEED,
    "crimson_rim_strength": 6.4,
    "crimson_fill_strength": 1.6,
    "crimson_core_strength": 3.4,
    "crimson_glow_strength": 8.4,
    "bone_fill_strength": 2.4,
    "bone_bright_strength": 7.6,
    "bone_shadow_strength": 1.2,
    "emerald_strength": 7.8,
    "platelet_plating": {
        "frame_outline": (
            (-0.68, 0.42),
            (-0.46, 0.62),
            (0.46, 0.62),
            (0.74, 0.26),
            (0.74, -0.26),
            (0.46, -0.62),
            (-0.46, -0.62),
            (-0.68, -0.42),
        ),
        "frame_rim_scale": 0.96,
        "inner_bevel_scale": 0.88,
        "tile_template": (
            (-0.24, 0.14),
            (0.08, 0.18),
            (0.26, 0.00),
            (0.08, -0.18),
            (-0.24, -0.14),
            (-0.16, 0.00),
        ),
        # Overlapping armour-like platelets (back-to-front order: left-to-right, outer-to-center)
        "tiles": (
            (-0.34, 0.32, 0.94, "crimson_fill", -0.175),
            (0.02, 0.32, 0.94, "crimson_fill", -0.185),
            (0.36, 0.26, 0.92, "crimson_core", -0.195),
            (-0.34, -0.32, 0.94, "crimson_fill", -0.175),
            (0.02, -0.32, 0.94, "crimson_fill", -0.185),
            (0.36, -0.26, 0.92, "crimson_core", -0.195),
            (-0.36, 0.00, 1.00, "crimson_core", -0.205),
            (0.02, 0.00, 1.02, "crimson_core", -0.215),
            (0.40, 0.00, 1.00, "crimson_core", -0.225),
        ),
        "tile_rim_scale": 0.66,
        "tile_edge_scale": 0.72,
        "rivet_pts": (
            (-0.56, 0.44),
            (-0.56, -0.44),
            (0.42, 0.48),
            (0.42, -0.48),
        ),
        "rivet_r": 0.042,
    },
    "hemostasis": {
        "ring_center": (0.00, 0.00),
        "ring_radius": 0.72,
        "ring_steps": 52,
        "ring_rim_scale": 0.96,
        "inner_ring_radius": 0.60,
        "inner_ring_scale": 0.70,
        "wound_cavity": (
            (-0.50, 0.06),
            (-0.18, 0.24),
            (0.18, 0.22),
            (0.50, 0.02),
            (0.18, -0.18),
            (-0.18, -0.20),
        ),
        "wound_upper_lip": (
            (-0.52, 0.06),
            (-0.22, 0.25),
            (0.02, 0.27),
            (0.26, 0.21),
            (0.52, 0.02),
        ),
        "wound_lower_lip": (
            (-0.52, 0.06),
            (-0.24, -0.18),
            (0.02, -0.22),
            (0.26, -0.17),
            (0.52, 0.02),
        ),
        "wound_lip_scale": 0.92,
        "clot_center": (-0.02, 0.03),
        "clot_base_r": 0.30,
        "clot_steps": 40,
        "clot_harmonics": (
            (2, 0.045, 0.25),
            (3, 0.032, -0.80),
            (4, 0.018, 1.40),
        ),
        "clot_rim_scale": 0.88,
        "clot_core_r": 0.16,
        "clot_core_harmonics": (
            (2, 0.020, -0.40),
            (3, 0.014, 0.60),
        ),
        "stitch_lines": (
            ((-0.34, 0.20), (-0.28, -0.14)),
            ((-0.14, 0.28), (-0.08, -0.20)),
            ((0.12, 0.26), (0.06, -0.18)),
            ((0.32, 0.16), (0.28, -0.12)),
        ),
        "stitch_scale": 0.78,
        "check_badge_center": (0.43, -0.43),
        "check_badge_r": 0.25,
        "check_badge_rim_scale": 0.80,
        "check_pts": (
            (0.31, -0.43),
            (0.40, -0.53),
            (0.57, -0.33),
        ),
        "check_wire_scale": 0.86,
        "check_core_scale": 0.56,
    },
    "marrow_driver": {
        "slug_outline": (
            (-0.72, 0.34),
            (-0.08, 0.36),
            (0.24, 0.31),
            (0.54, 0.18),
            (0.78, 0.00),
            (0.54, -0.18),
            (0.24, -0.31),
            (-0.08, -0.36),
            (-0.72, -0.34),
            (-0.78, -0.22),
            (-0.78, 0.22),
        ),
        "slug_rim_scale": 1.02,
        "marrow_band": (
            (-0.68, 0.28),
            (-0.44, 0.29),
            (-0.44, -0.29),
            (-0.68, -0.28),
        ),
        "marrow_rim_scale": 0.90,
        "nose_spear": (
            (0.44, 0.12),
            (0.74, 0.00),
            (0.44, -0.12),
        ),
        "spiral_starts_x": (-0.34, -0.08, 0.18, 0.40),
        "spiral_dx": 0.22,
        "spiral_steps": 14,
        "spiral_wire_scale": 0.88,
        "spiral_core_scale": 0.54,
        "spin_arcs": (
            (0.18, 0.54, 0.44, 0.16, 25.0, 155.0),
            (0.18, -0.54, 0.44, 0.16, 205.0, 335.0),
        ),
        "spin_wire_scale": 0.78,
        "recoil_bars": (
            ((-0.86, 0.24), (-0.86, -0.24)),
        ),
        "recoil_scale": 1.05,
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
    print("[ui_cards_extra_b41] rendering " + name, flush=True)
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


def _b41_materials():
    cfg = STYLE["ui_cards_extra_b41"]
    pal = STYLE["palette"]
    return {
        "crimson_rim": _emission_mat_rgba(
            "b41_crimson_rim", pal["crimson"], cfg["crimson_rim_strength"]
        ),
        "crimson_fill": _emission_mat_rgba(
            "b41_crimson_fill", pal["crimson_deep"], cfg["crimson_fill_strength"]
        ),
        "crimson_core": _emission_mat_rgba(
            "b41_crimson_core", pal["crimson_core"], cfg["crimson_core_strength"]
        ),
        "crimson_glow": _emission_mat_rgba(
            "b41_crimson_glow", pal["crimson_glow"], cfg["crimson_glow_strength"]
        ),
        "bone_fill": _emission_mat_rgba(
            "b41_bone_fill", pal["bone_fill"], cfg["bone_fill_strength"]
        ),
        "bone_bright": _emission_mat_rgba(
            "b41_bone_bright", pal["bone_bright"], cfg["bone_bright_strength"]
        ),
        "bone_shadow": _emission_mat_rgba(
            "b41_bone_shadow", pal["bone_shadow"], cfg["bone_shadow_strength"]
        ),
        "emerald": _emission_mat_rgba(
            "b41_emerald", pal["emerald"], cfg["emerald_strength"]
        ),
    }


def _organic_blob(cx, cz, base_r, harmonics, steps=40):
    pts = []
    for i in range(steps):
        a = math.tau * i / float(steps)
        r = base_r
        for freq, amp, phase in harmonics:
            r += amp * math.cos(freq * a + phase)
        pts.append((cx + math.cos(a) * r, cz + math.sin(a) * r))
    return pts


def _transform_pts(pts, tx, tz, scale=1.0):
    return [(x * scale + tx, z * scale + tz) for x, z in pts]


def _slug_half_height(x):
    """Half-height profile of the Marrow Driver slug at horizontal coordinate x."""
    if x <= -0.08:
        return 0.34
    if x <= 0.24:
        t = (x + 0.08) / 0.32
        return 0.34 * (1.0 - t) + 0.29 * t
    if x <= 0.54:
        t = (x - 0.24) / 0.30
        return 0.29 * (1.0 - t) + 0.16 * t
    if x < 0.76:
        t = (x - 0.54) / 0.22
        return 0.16 * (1.0 - t)
    return 0.0


# ---------------------------------------------------------------------------
# B41 mutation icons (96x96 RGBA, level 1 neon glyph style)
# ---------------------------------------------------------------------------

def build_mut_platelet_plating():
    """Overlapping armour-like platelets forming a directional plate (Platelet Plating)."""
    mats, rw, rd = ui_cards.icon_scene()
    bmats = _b41_materials()
    cfg = STYLE["ui_cards_extra_b41"]["platelet_plating"]

    # Outer armoured plate backing silhouette (angled toward +X)
    frame_pts = list(cfg["frame_outline"])
    ui_cards.plate("pp_frame_hull", frame_pts, mats["hull"], -0.15)
    ui_cards.wire(
        "pp_frame_rim",
        [ui_cards.closed(frame_pts)],
        mats["cyan"],
        rw * cfg["frame_rim_scale"],
        -0.25,
    )

    # Subtle inner chamfered bevel inside the armour frame
    inner_pts = _transform_pts(frame_pts, 0.0, 0.0, cfg["inner_bevel_scale"])
    ui_cards.wire(
        "pp_inner_bevel",
        [ui_cards.closed(inner_pts)],
        mats["violet"],
        rd * 0.75,
        -0.165,
    )

    # Overlapping scale/armour-like platelets layered back-to-front in Y
    template = cfg["tile_template"]
    leading_edges = []
    for idx, (tx, tz, sc, fill_key, y_layer) in enumerate(cfg["tiles"]):
        pts = _transform_pts(template, tx, tz, sc)
        ui_cards.plate("pp_tile_fill_%d" % idx, pts, bmats[fill_key], y_layer)
        ui_cards.wire(
            "pp_tile_rim_%d" % idx,
            [ui_cards.closed(pts)],
            bmats["crimson_rim"],
            rw * cfg["tile_rim_scale"],
            y_layer - 0.004,
        )
        # Bright leading-edge bevel glint on the right-facing prow of each platelet
        leading_edges.append([pts[1], pts[2], pts[3]])

    ui_cards.wire(
        "pp_tile_leading_edges",
        leading_edges,
        mats["white"],
        rd * cfg["tile_edge_scale"],
        -0.24,
    )

    # Corner armour rivets anchoring the plate
    for idx, (rx, rz) in enumerate(cfg["rivet_pts"]):
        ui_cards.plate(
            "pp_rivet_%d" % idx,
            ui_cards.circle(rx, rz, cfg["rivet_r"], 12),
            mats["gold"],
            -0.26,
        )

    render_icon("mut_platelet_plating")


def build_mut_hemostasis():
    """A crimson clot sealing a wound framed by a glowing check ring (Hemostasis)."""
    mats, rw, rd = ui_cards.icon_scene()
    bmats = _b41_materials()
    cfg = STYLE["ui_cards_extra_b41"]["hemostasis"]

    rcx, rcz = cfg["ring_center"]
    outer_ring = ui_cards.circle(rcx, rcz, cfg["ring_radius"], cfg["ring_steps"])
    inner_ring = ui_cards.circle(rcx, rcz, cfg["inner_ring_radius"], cfg["ring_steps"])

    # Dark backing disc inside the check ring so the wound & clot pop cleanly
    ui_cards.plate("hm_ring_hull", inner_ring, mats["hull"], -0.15)
    ui_cards.wire(
        "hm_inner_ring",
        [inner_ring],
        mats["violet"],
        rd * cfg["inner_ring_scale"],
        -0.17,
    )

    # Open wound cleft and glowing tissue edges across the center
    ui_cards.plate("hm_wound_cavity", list(cfg["wound_cavity"]), bmats["crimson_fill"], -0.18)
    ui_cards.wire(
        "hm_wound_lips",
        [list(cfg["wound_upper_lip"]), list(cfg["wound_lower_lip"])],
        mats["magenta"],
        rd * cfg["wound_lip_scale"],
        -0.20,
    )

    # Dense organic crimson clot plugging the center of the wound
    cx, cz = cfg["clot_center"]
    clot_pts = _organic_blob(
        cx, cz, cfg["clot_base_r"], cfg["clot_harmonics"], cfg["clot_steps"]
    )
    ui_cards.plate("hm_clot_fill", clot_pts, bmats["crimson_core"], -0.21)
    ui_cards.wire(
        "hm_clot_rim",
        [ui_cards.closed(clot_pts)],
        bmats["crimson_rim"],
        rw * cfg["clot_rim_scale"],
        -0.225,
    )

    core_pts = _organic_blob(cx - 0.03, cz + 0.02, cfg["clot_core_r"], cfg["clot_core_harmonics"], 24)
    ui_cards.plate("hm_clot_core", core_pts, bmats["crimson_glow"], -0.23)

    # Fibrin seal stitches binding the wound closed across the clot
    stitches = [[a, b] for a, b in cfg["stitch_lines"]]
    ui_cards.wire("hm_stitches", stitches, mats["white"], rd * cfg["stitch_scale"], -0.24)

    # Glowing outer check ring framing the sealed wound
    ui_cards.wire(
        "hm_check_ring",
        [outer_ring],
        bmats["emerald"],
        rw * cfg["ring_rim_scale"],
        -0.245,
    )
    ui_cards.wire(
        "hm_check_ring_core",
        [outer_ring],
        mats["cyan"],
        rd * 0.65,
        -0.25,
    )

    # Crisp glowing check badge seated cleanly on the lower-right of the check ring
    bx, bz = cfg["check_badge_center"]
    badge_disc = ui_cards.circle(bx, bz, cfg["check_badge_r"], 28)
    ui_cards.plate("hm_badge_hull", badge_disc, mats["hull"], -0.255)
    ui_cards.wire(
        "hm_badge_rim",
        [badge_disc],
        bmats["emerald"],
        rw * cfg["check_badge_rim_scale"],
        -0.265,
    )
    check_pts = list(cfg["check_pts"])
    ui_cards.wire(
        "hm_check_outer",
        [check_pts],
        bmats["emerald"],
        rw * cfg["check_wire_scale"],
        -0.275,
    )
    ui_cards.wire(
        "hm_check_core",
        [check_pts],
        mats["white"],
        rd * cfg["check_core_scale"],
        -0.285,
    )

    render_icon("mut_hemostasis")


def build_mut_marrow_driver():
    """Heavy bone-white slug facing right with a drilling spiral (Marrow Driver)."""
    mats, rw, rd = ui_cards.icon_scene()
    bmats = _b41_materials()
    cfg = STYLE["ui_cards_extra_b41"]["marrow_driver"]

    # Heavy bone-white slug body facing right (+X)
    slug = list(cfg["slug_outline"])
    ui_cards.plate("md_slug_body", slug, bmats["bone_fill"], -0.17)
    ui_cards.wire(
        "md_slug_rim",
        [ui_cards.closed(slug)],
        bmats["bone_bright"],
        rw * cfg["slug_rim_scale"],
        -0.24,
    )

    # Crimson marrow drive core band near the left rear casing
    marrow_band = list(cfg["marrow_band"])
    ui_cards.plate("md_marrow_fill", marrow_band, bmats["crimson_core"], -0.19)
    ui_cards.wire(
        "md_marrow_rim",
        [ui_cards.closed(marrow_band)],
        bmats["crimson_rim"],
        rd * cfg["marrow_rim_scale"],
        -0.215,
    )

    # Helical drilling spiral flutes wrapping across the slug and tapering nose
    spiral_polys = []
    spiral_shadow_polys = []
    steps = cfg["spiral_steps"]
    dx_span = cfg["spiral_dx"]
    for sx0 in cfg["spiral_starts_x"]:
        flute = []
        shadow = []
        for i in range(steps + 1):
            t = i / float(steps)
            # S-curved helical sweep from top (+Z) to bottom (-Z) as X advances
            x = sx0 + dx_span * t + 0.045 * math.sin(math.pi * t)
            hh = _slug_half_height(x) * 0.94
            z = hh * math.cos(math.pi * t)
            flute.append((x, z))
            shadow.append((x - 0.045, z))
        spiral_polys.append(flute)
        spiral_shadow_polys.append(shadow)

    ui_cards.wire(
        "md_spiral_shadow",
        spiral_shadow_polys,
        bmats["bone_shadow"],
        rw * 0.72,
        -0.205,
    )
    ui_cards.wire(
        "md_spiral_glow",
        spiral_polys,
        mats["cyan"],
        rw * cfg["spiral_wire_scale"],
        -0.23,
    )
    ui_cards.wire(
        "md_spiral_core",
        spiral_polys,
        mats["white"],
        rd * cfg["spiral_core_scale"],
        -0.255,
    )

    # Sharp bright drill spearhead core at the right tip (+X)
    ui_cards.plate("md_nose_spear", list(cfg["nose_spear"]), mats["white"], -0.26)

    # Curved torque / spin arcs above and below the drilling nose
    spin_polys = []
    for cx, cz, xr, zr, a0_deg, a1_deg in cfg["spin_arcs"]:
        arc = ui_cards.circle(
            cx,
            cz,
            zr,
            18,
            xradius=xr,
            start=math.radians(a0_deg),
            end=math.radians(a1_deg),
        )
        spin_polys.append(arc)
        # Small arrowhead on the leading end of each spin arc
        spin_polys += ui_cards.arrow_polys(arc[-4], arc[-1], 0.14)[1:]
    ui_cards.wire(
        "md_spin_arcs",
        spin_polys,
        mats["gold"],
        rw * cfg["spin_wire_scale"],
        -0.245,
    )

    # Heavy recoil charge bar behind the slug base
    recoil_polys = [[a, b] for a, b in cfg["recoil_bars"]]
    ui_cards.wire(
        "md_recoil",
        recoil_polys,
        mats["violet"],
        rd * cfg["recoil_scale"],
        -0.22,
    )

    render_icon("mut_marrow_driver")


BUILDERS = {
    "mut_platelet_plating": build_mut_platelet_plating,
    "mut_hemostasis": build_mut_hemostasis,
    "mut_marrow_driver": build_mut_marrow_driver,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    missing = [name for name in ASSETS if name not in BUILDERS]
    if missing:
        raise RuntimeError("missing builders: " + ", ".join(missing))
    for name in ICON_NAMES:
        BUILDERS[name]()
    print("[ui_cards_extra_b41] complete", flush=True)


if __name__ == "__main__":
    main()
