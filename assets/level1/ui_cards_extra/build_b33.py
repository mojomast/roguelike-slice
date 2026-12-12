"""Procedural level 1 ui_cards_extra B33 assets: two extra mutation card icons.

Icons:
  - mut_transfusion: IV blood bag with a heart-shaped drop and a tube
  - mut_blood_rush: crimson speed chevron with blood droplets streaming behind

Run from the repository root:
    blender -b -P assets/level1/ui_cards_extra/build_b33.py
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

AREA = "ui_cards_extra_b33"
OUT_DIR = os.environ.get("LEVEL1_OUT") or SCRIPT_DIR
SEED = 33042

ICON_NAMES = (
    "mut_transfusion",
    "mut_blood_rush",
)

ASSETS = {name: {"kind": "sprite", "size": (96, 96)} for name in ICON_NAMES}

STYLE = copy.deepcopy(neon_style.STYLE)
STYLE["palette"]["gold"] = ui_cards.STYLE["palette"]["gold"]
STYLE["palette"]["crimson"] = (1.00, 0.04, 0.14, 1.0)
STYLE["palette"]["crimson_deep"] = (0.58, 0.015, 0.08, 1.0)
STYLE["icons"] = copy.deepcopy(ui_cards.STYLE["icons"])
STYLE["ui_cards_extra_b33"] = {
    "seed": SEED,
    "transfusion": {
        "bag_center": (-0.18, 0.08),
        "bag_half_w": 0.38,
        "bag_half_h": 0.52,
        "bag_corner_r": 0.11,
        "bag_rim_scale": 0.92,
        "hanger_center": (-0.18, 0.67),
        "hanger_half_w": 0.15,
        "hanger_half_h": 0.08,
        "hanger_corner_r": 0.04,
        "hanger_hole_r": 0.032,
        "fluid_top_z": -0.04,
        "fluid_bot_z": -0.40,
        "fluid_half_w": 0.33,
        "tick_x0": -0.52,
        "tick_x1": -0.39,
        "tick_zs": (0.36, 0.18, 0.00),
        "heart_center": (-0.18, 0.14),
        "heart_scale": 0.25,
        "heart_rim_scale": 1.10,
        "heart_glint_offset": (-0.075, 0.075),
        "heart_glint_r": 0.036,
        "port_center": (-0.18, -0.50),
        "port_half_w": 0.08,
        "port_half_h": 0.09,
        "port_corner_r": 0.03,
        "tube_ctrl": (
            (-0.18, -0.58),
            (-0.18, -0.76),
            (0.18, -0.76),
            (0.38, -0.44),
            (0.46, 0.02),
            (0.56, 0.24),
            (0.72, 0.24),
        ),
        "tube_wire_scale": 0.78,
        "tube_core_scale": 0.55,
        "clamp_center": (0.43, -0.18),
        "clamp_half_w": 0.09,
        "clamp_half_h": 0.055,
        "clamp_corner_r": 0.02,
        "tip_outline": (
            (0.62, 0.31),
            (0.78, 0.24),
            (0.62, 0.17),
        ),
    },
    "blood_rush": {
        "chevron_outline": (
            (0.78, 0.00),
            (0.06, 0.66),
            (-0.20, 0.66),
            (0.32, 0.00),
            (-0.20, -0.66),
            (0.06, -0.66),
        ),
        "chevron_core_v": (
            (0.02, 0.52),
            (0.58, 0.00),
            (0.02, -0.52),
        ),
        "chevron_rim_scale": 1.08,
        "chevron_core_scale": 0.90,
        "echo_v": (
            (-0.28, 0.48),
            (0.14, 0.00),
            (-0.28, -0.48),
        ),
        "echo_wire_scale": 0.85,
        "droplets": (
            # (head_x, head_z, tail_len, radius)
            (-0.46, 0.44, 0.28, 0.095),
            (-0.56, 0.13, 0.30, 0.105),
            (-0.36, -0.15, 0.24, 0.085),
            (-0.52, -0.44, 0.28, 0.095),
        ),
        "droplet_rim_scale": 0.85,
        "droplet_glint_scale": 0.28,
        "speed_streaks": (
            ((-0.80, 0.28), (-0.32, 0.28)),
            ((-0.82, -0.02), (-0.08, -0.02)),
            ((-0.76, -0.30), (-0.28, -0.30)),
        ),
        "streak_detail_scale": 0.72,
    },
}


def asset_path(name):
    return os.path.join(OUT_DIR, level1_assets.filename(name))


def _emission_color_material(name, rgba, strength):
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


def _b33_icon_scene():
    mats, rw, rd = ui_cards.icon_scene()
    mats["crimson"] = _emission_color_material(
        "crimson_wire",
        STYLE["palette"]["crimson"],
        STYLE["materials"]["accent_strength"],
    )
    mats["crimson_fill"] = _emission_color_material(
        "crimson_fill",
        STYLE["palette"]["crimson_deep"],
        STYLE["materials"]["fill_strength"],
    )
    return mats, rw, rd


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
    print("[ui_cards_extra_b33] rendering " + name, flush=True)
    bpy.ops.render.render(write_still=True)


def _heart_drop_polygon(cx, cz, scale, steps=36):
    """Crisp heart-shaped blood drop centred at (cx, cz)."""
    pts = []
    for i in range(steps):
        t = math.tau * i / float(steps)
        # Classic parametric heart slightly elongated downward for a drop feel
        hx = 16.0 * (math.sin(t) ** 3)
        hz = (
            13.0 * math.cos(t)
            - 5.0 * math.cos(2.0 * t)
            - 2.0 * math.cos(3.0 * t)
            - math.cos(4.0 * t)
        )
        # Normalize to roughly [-1, 1] and elongate bottom tip slightly
        nx = hx / 16.0
        nz = (hz + 2.0) / 16.0
        if nz < 0.0:
            nz *= 1.18
        pts.append((cx + nx * scale, cz + nz * scale))
    return pts


def _horizontal_droplet_polygon(head_x, head_z, tail_len, radius, arc_steps=16):
    """Teardrop streaming horizontally to the right (rounded head +X, tapered tail -X)."""
    pts = []
    # Semicircle on the right (+X) side from -90 deg to +90 deg
    for i in range(arc_steps):
        a = -math.pi * 0.5 + math.pi * i / float(arc_steps - 1)
        pts.append((head_x + math.cos(a) * radius, head_z + math.sin(a) * radius))
    # Tapered tail point trailing to the left (-X)
    pts.append((head_x - tail_len, head_z))
    return pts


def _smooth_polyline(ctrl_pts, subdivisions=4):
    """Chaikin corner-cutting for a smooth deterministic curve without external deps."""
    pts = list(ctrl_pts)
    for _ in range(subdivisions):
        nxt = [pts[0]]
        for i in range(len(pts) - 1):
            ax, az = pts[i]
            bx, bz = pts[i + 1]
            nxt.append((ax * 0.75 + bx * 0.25, az * 0.75 + bz * 0.25))
            nxt.append((ax * 0.25 + bx * 0.75, az * 0.25 + bz * 0.75))
        nxt.append(pts[-1])
        pts = nxt
    return pts


# ---------------------------------------------------------------------------
# B33 mutation icons (96x96 RGBA, level 1 neon glyph style)
# ---------------------------------------------------------------------------

def build_mut_transfusion():
    """IV blood bag with a heart-shaped drop and a tube (Transfusion)."""
    mats, rw, rd = _b33_icon_scene()
    cfg = STYLE["ui_cards_extra_b33"]["transfusion"]

    bcx, bcz = cfg["bag_center"]
    bhw = cfg["bag_half_w"]
    bhh = cfg["bag_half_h"]
    bcr = cfg["bag_corner_r"]

    # Main IV bag body (translucent dark hull backing + cyan neon frame)
    bag_outline = ui_cards.rounded_rect(bcx, bcz, bhw, bhh, bcr, 6)
    ui_cards.plate("tf_bag_hull", bag_outline, mats["hull"], -0.16)
    ui_cards.wire(
        "tf_bag_rim",
        [ui_cards.closed(bag_outline)],
        mats["cyan"],
        rw * cfg["bag_rim_scale"],
        -0.22,
    )

    # Top hanger tab with small mounting hole
    hcx, hcz = cfg["hanger_center"]
    hanger = ui_cards.rounded_rect(
        hcx, hcz, cfg["hanger_half_w"], cfg["hanger_half_h"], cfg["hanger_corner_r"], 4
    )
    ui_cards.wire("tf_hanger_rim", [ui_cards.closed(hanger)], mats["cyan"], rd * 1.05, -0.22)
    ui_cards.wire(
        "tf_hanger_hole",
        [ui_cards.circle(hcx, hcz, cfg["hanger_hole_r"], 14)],
        mats["white"],
        rd * 0.75,
        -0.24,
    )

    # Blood fluid pool filling the lower section of the bag
    fw = cfg["fluid_half_w"]
    ftop = cfg["fluid_top_z"]
    fbot = cfg["fluid_bot_z"]
    fluid_poly = [
        (bcx - fw, ftop),
        (bcx - fw * 0.35, ftop + 0.03),
        (bcx + fw * 0.35, ftop - 0.03),
        (bcx + fw, ftop),
        (bcx + fw, fbot + 0.06),
        (bcx + fw - 0.06, fbot),
        (bcx - fw + 0.06, fbot),
        (bcx - fw, fbot + 0.06),
    ]
    ui_cards.plate("tf_fluid_fill", fluid_poly, mats["crimson_fill"], -0.19)
    meniscus = fluid_poly[:4]
    ui_cards.wire("tf_fluid_meniscus", [meniscus], mats["crimson"], rd * 0.85, -0.21)

    # Calibrated measurement ticks on the left side of the bag
    ticks = [[(cfg["tick_x0"], tz), (cfg["tick_x1"], tz)] for tz in cfg["tick_zs"]]
    ui_cards.wire("tf_bag_ticks", ticks, mats["violet"], rd * 0.85, -0.23)

    # Central heart-shaped blood drop emblem on the bag
    heart_cx, heart_cz = cfg["heart_center"]
    heart_poly = _heart_drop_polygon(heart_cx, heart_cz, cfg["heart_scale"], 36)
    ui_cards.plate("tf_heart_fill", heart_poly, mats["crimson"], -0.235)
    ui_cards.wire(
        "tf_heart_rim",
        [ui_cards.closed(heart_poly)],
        mats["magenta"],
        rd * cfg["heart_rim_scale"],
        -0.25,
    )
    gx, gz = cfg["heart_glint_offset"]
    ui_cards.plate(
        "tf_heart_glint",
        ui_cards.circle(heart_cx + gx, heart_cz + gz, cfg["heart_glint_r"], 14),
        mats["white"],
        -0.27,
    )

    # Bottom drip port / outlet neck
    pcx, pcz = cfg["port_center"]
    port_rect = ui_cards.rounded_rect(
        pcx, pcz, cfg["port_half_w"], cfg["port_half_h"], cfg["port_corner_r"], 4
    )
    ui_cards.plate("tf_port_hull", port_rect, mats["hull"], -0.20)
    ui_cards.wire("tf_port_rim", [ui_cards.closed(port_rect)], mats["cyan"], rd * 1.00, -0.23)

    # Flowing IV tube curving from bottom port up and out to the right (+X)
    tube_pts = _smooth_polyline(cfg["tube_ctrl"], subdivisions=3)
    ui_cards.wire(
        "tf_tube_blood",
        [tube_pts],
        mats["crimson"],
        rw * cfg["tube_wire_scale"],
        -0.22,
    )
    ui_cards.wire(
        "tf_tube_core",
        [tube_pts],
        mats["white"],
        rd * cfg["tube_core_scale"],
        -0.25,
    )

    # Roller-clamp cuff on the rising section of the IV tube
    ccx, ccz = cfg["clamp_center"]
    clamp = ui_cards.rounded_rect(
        ccx, ccz, cfg["clamp_half_w"], cfg["clamp_half_h"], cfg["clamp_corner_r"], 4
    )
    ui_cards.plate("tf_clamp_hull", clamp, mats["hull"], -0.24)
    ui_cards.wire("tf_clamp_rim", [ui_cards.closed(clamp)], mats["cyan"], rd * 0.90, -0.26)

    # Needle/nozzle tip at the right end of the tube
    tip = list(cfg["tip_outline"])
    ui_cards.wire("tf_tube_tip", [tip], mats["cyan"], rd * 1.05, -0.25)

    render_icon("mut_transfusion")


def build_mut_blood_rush():
    """Crimson speed chevron with blood droplets streaming behind (Blood Rush)."""
    mats, rw, rd = _b33_icon_scene()
    cfg = STYLE["ui_cards_extra_b33"]["blood_rush"]

    # High-speed horizontal streak lines behind the chevron
    streaks = [[a, b] for a, b in cfg["speed_streaks"]]
    ui_cards.wire(
        "br_speed_streaks",
        streaks,
        mats["orange"],
        rd * cfg["streak_detail_scale"],
        -0.19,
    )

    # Secondary trailing afterimage chevron
    ui_cards.wire(
        "br_echo_chevron",
        [list(cfg["echo_v"])],
        mats["magenta"],
        rw * cfg["echo_wire_scale"],
        -0.21,
    )

    # Primary bold crimson speed chevron pointing right (+X)
    chev = list(cfg["chevron_outline"])
    ui_cards.plate("br_chevron_fill", chev, mats["crimson_fill"], -0.20)
    ui_cards.wire(
        "br_chevron_rim",
        [ui_cards.closed(chev)],
        mats["crimson"],
        rw * cfg["chevron_rim_scale"],
        -0.24,
    )
    ui_cards.wire(
        "br_chevron_core",
        [list(cfg["chevron_core_v"])],
        mats["white"],
        rd * cfg["chevron_core_scale"],
        -0.27,
    )

    # Streaming blood droplets trailing to the left (-X)
    for idx, (hx, hz, tail_len, rad) in enumerate(cfg["droplets"]):
        drop_poly = _horizontal_droplet_polygon(hx, hz, tail_len, rad)
        ui_cards.plate(f"br_drop_fill_{idx}", drop_poly, mats["crimson"], -0.22)
        ui_cards.wire(
            f"br_drop_rim_{idx}",
            [ui_cards.closed(drop_poly)],
            mats["magenta"] if idx % 2 else mats["crimson"],
            rd * cfg["droplet_rim_scale"],
            -0.245,
        )
        glint_r = rad * cfg["droplet_glint_scale"]
        ui_cards.plate(
            f"br_drop_glint_{idx}",
            ui_cards.circle(hx + rad * 0.22, hz + rad * 0.25, glint_r, 12),
            mats["white"],
            -0.265,
        )

    render_icon("mut_blood_rush")


BUILDERS = {
    "mut_transfusion": build_mut_transfusion,
    "mut_blood_rush": build_mut_blood_rush,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    missing = [name for name in ASSETS if name not in BUILDERS]
    if missing:
        raise RuntimeError("missing builders: " + ", ".join(missing))
    for name in ICON_NAMES:
        BUILDERS[name]()
    print("[ui_cards_extra_b33] complete", flush=True)


if __name__ == "__main__":
    main()
