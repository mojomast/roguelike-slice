"""Procedural level 1 ui_cards_extra B31 asset: Blood Needle mutation card icon.

Run from the repository root:
    blender -b -P assets/level1/ui_cards_extra/build_b31.py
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

AREA = "ui_cards_extra_b31"
OUT_DIR = os.environ.get("LEVEL1_OUT") or SCRIPT_DIR
SEED = 31042

ICON_NAMES = ("mut_blood_needle",)

ASSETS = {name: {"kind": "sprite", "size": (96, 96)} for name in ICON_NAMES}

STYLE = copy.deepcopy(neon_style.STYLE)
STYLE["palette"]["gold"] = ui_cards.STYLE["palette"]["gold"]
STYLE["palette"]["crimson"] = (1.00, 0.012, 0.055, 1.0)
STYLE["palette"]["crimson_deep"] = (0.55, 0.004, 0.030, 1.0)
STYLE["palette"]["crimson_glow"] = (1.00, 0.08, 0.14, 1.0)
STYLE["icons"] = copy.deepcopy(ui_cards.STYLE["icons"])
STYLE["ui_cards_extra_b31"] = {
    "seed": SEED,
    "crimson_rim_strength": 5.5,
    "crimson_fill_strength": 1.8,
    "tip_halo_strength": 8.5,
    "tip_white_strength": 11.0,
    "fan_origin": (-0.70, 0.00),
    "needle_specs": (
        {"angle_deg": 16.5, "start_offset": 0.06, "length": 1.38, "half_width": 0.054},
        {"angle_deg": 0.0, "start_offset": 0.02, "length": 1.44, "half_width": 0.060},
        {"angle_deg": -16.5, "start_offset": 0.06, "length": 1.38, "half_width": 0.054},
    ),
    "needle_shoulder_t": 0.22,
    "needle_tip_core_start_t": 0.76,
    "needle_rim_scale": 0.56,
    "tip_glint_radius": 0.135,
    "tip_glint_ratio": 0.24,
    "tip_glint_wire_scale": 0.62,
    "tip_dot_radius": 0.042,
    "base_arc_radius": 0.22,
    "base_arc_start_deg": 122.0,
    "base_arc_end_deg": 238.0,
    "base_arc_steps": 16,
    "base_arc_wire_scale": 0.85,
    "base_core_radius": 0.065,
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
    print("[ui_cards_extra_b31] rendering " + name, flush=True)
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


def _needle_geometry(origin, angle_deg, start_offset, length, half_width, shoulder_t, tip_start_t):
    ox, oz = origin
    rad = math.radians(angle_deg)
    ux, uz = math.cos(rad), math.sin(rad)
    px, pz = -uz, ux

    sx = ox + ux * start_offset
    sz = oz + uz * start_offset
    ex = sx + ux * length
    ez = sz + uz * length

    shx = sx + ux * (length * shoulder_t)
    shz = sz + uz * (length * shoulder_t)

    outline = [
        (sx, sz),
        (shx + px * half_width, shz + pz * half_width),
        (ex, ez),
        (shx - px * half_width, shz - pz * half_width),
    ]

    tip_base_x = sx + ux * (length * tip_start_t)
    tip_base_z = sz + uz * (length * tip_start_t)
    tip_hw = half_width * 0.45
    tip_core = [
        (tip_base_x + px * tip_hw, tip_base_z + pz * tip_hw),
        (ex, ez),
        (tip_base_x - px * tip_hw, tip_base_z - pz * tip_hw),
    ]

    return outline, tip_core, (ex, ez)


# ---------------------------------------------------------------------------
# B31 mutation icon (96x96 RGBA, level 1 neon glyph style)
# ---------------------------------------------------------------------------

def build_mut_blood_needle():
    """Tight fan of three thin crimson needles with glowing tips (Blood Needle)."""
    mats, rw, rd = ui_cards.icon_scene()
    cfg = STYLE["ui_cards_extra_b31"]

    crimson_rim_mat = _emission_mat_rgba(
        "bn_crimson_rim",
        STYLE["palette"]["crimson"],
        cfg["crimson_rim_strength"],
    )
    crimson_fill_mat = _emission_mat_rgba(
        "bn_crimson_fill",
        STYLE["palette"]["crimson_deep"],
        cfg["crimson_fill_strength"],
    )
    tip_halo_mat = _emission_mat_rgba(
        "bn_tip_halo",
        STYLE["palette"]["crimson_glow"],
        cfg["tip_halo_strength"],
    )
    tip_white_mat = _emission_mat_rgba(
        "bn_tip_white",
        STYLE["palette"]["white"],
        cfg["tip_white_strength"],
    )

    origin = cfg["fan_origin"]

    # Compact crimson/magenta convergence arc anchoring the tight needle fan on the left
    base_arc = ui_cards.circle(
        origin[0] + 0.04,
        origin[1],
        cfg["base_arc_radius"],
        cfg["base_arc_steps"],
        start=math.radians(cfg["base_arc_start_deg"]),
        end=math.radians(cfg["base_arc_end_deg"]),
    )
    ui_cards.wire(
        "bn_base_arc",
        [base_arc],
        mats["magenta"],
        rd * cfg["base_arc_wire_scale"],
        -0.19,
    )
    ui_cards.plate(
        "bn_base_core",
        ui_cards.circle(origin[0], origin[1], cfg["base_core_radius"], 14),
        crimson_rim_mat,
        -0.21,
    )

    rim_polys = []
    glint_polys = []

    for idx, spec in enumerate(cfg["needle_specs"]):
        outline, tip_core, tip_pt = _needle_geometry(
            origin,
            spec["angle_deg"],
            spec["start_offset"],
            spec["length"],
            spec["half_width"],
            cfg["needle_shoulder_t"],
            cfg["needle_tip_core_start_t"],
        )
        ui_cards.plate("bn_needle_fill_%d" % idx, outline, crimson_fill_mat, -0.18)
        rim_polys.append(ui_cards.closed(outline))

        # Glowing hot-white needle tip core and apex dot
        ui_cards.plate("bn_tip_core_%d" % idx, tip_core, tip_white_mat, -0.26)
        ui_cards.plate(
            "bn_tip_dot_%d" % idx,
            ui_cards.circle(tip_pt[0], tip_pt[1], cfg["tip_dot_radius"], 12),
            tip_white_mat,
            -0.27,
        )
        glint_polys += ui_cards.star_polys(
            tip_pt[0],
            tip_pt[1],
            cfg["tip_glint_radius"],
            count=4,
            ratio=cfg["tip_glint_ratio"],
        )

    ui_cards.wire(
        "bn_needle_rims",
        rim_polys,
        crimson_rim_mat,
        rw * cfg["needle_rim_scale"],
        -0.22,
    )
    ui_cards.wire(
        "bn_tip_glints",
        glint_polys,
        tip_halo_mat,
        rd * cfg["tip_glint_wire_scale"],
        -0.25,
    )

    render_icon("mut_blood_needle")


BUILDERS = {
    "mut_blood_needle": build_mut_blood_needle,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    missing = [name for name in ASSETS if name not in BUILDERS]
    if missing:
        raise RuntimeError("missing builders: " + ", ".join(missing))
    for name in ICON_NAMES:
        BUILDERS[name]()
    print("[ui_cards_extra_b31] complete", flush=True)


if __name__ == "__main__":
    main()
