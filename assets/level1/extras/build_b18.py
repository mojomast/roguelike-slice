"""Procedural Level 1 neon synthwave pickup_bomb asset (32x32, facing +X).

Builds a round red-orange screen-clear bomb pickup with a lit fuse spark on
the upper-right (+X, +Z) and a bold blast glyph on its face, readable at
32x32. Imports helpers from assets/level1/extras/build.py and
assets/level1/_shared/neon_style.py without modifying them.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level1/extras/build_b18.py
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

SEED = 1801
ASSET_NAME = "pickup_bomb"
ASSET_SIZE = (32, 32)
OUT_DIR = os.environ.get("LEVEL1_OUT") or SCRIPT_DIR

STYLE = copy.deepcopy(neon_style.STYLE)
STYLE["camera"]["frames"][ASSET_NAME] = (2.30, 2.30)
STYLE["palette"].update({
    "bomb_dark": (0.16, 0.01, 0.005, 1.0),
    "bomb_mid": (0.48, 0.04, 0.008, 1.0),
    "bomb_red": (1.00, 0.09, 0.01, 1.0),
    "bomb_orange": (1.00, 0.28, 0.02, 1.0),
    "spark_yellow": (1.00, 0.84, 0.14, 1.0),
    "fuse_metal": (0.26, 0.22, 0.34, 1.0),
    "fuse_cord": (0.76, 0.46, 0.18, 1.0),
})
STYLE["b18"] = {
    "body_cx": -0.09,
    "body_cz": -0.15,
    "body_r": 0.72,
    "inner_r": 0.57,
    "body_depth": 0.30,
    "rim_wire": 0.068,
    "gleam_wire": 0.032,
    "blast_outer_r": 0.43,
    "blast_mid_r": 0.29,
    "blast_inner_r": 0.14,
    "blast_core_r": 0.14,
    "collar_angle": 0.90,
    "collar_w": 0.30,
    "collar_h": 0.18,
    "collar_depth": 0.26,
    "fuse_wire": 0.046,
    "spark_cx": 0.56,
    "spark_cz": 0.64,
    "spark_outer_r": 0.29,
    "spark_inner_r": 0.09,
    "spark_core_r": 0.10,
    "glare_threshold": 1.85,
    "glare_size": 4,
    "glare_mix": -0.82,
}


def asset_path(name=ASSET_NAME):
    return os.path.join(OUT_DIR, name + ".png")


def custom_emission(name, rgba, strength):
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


def configure_render(name=ASSET_NAME):
    scene = bpy.context.scene
    width, height = ASSET_SIZE
    cfg = STYLE["b18"]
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
            glare, "threshold", "Threshold", cfg["glare_threshold"]
        )
        extras_build._set_glare_param(glare, "size", "Size", cfg["glare_size"])
        extras_build._set_glare_param(glare, "mix", "Mix", cfg["glare_mix"])
        comp = nodes.new("CompositorNodeComposite")
        scene.node_tree.links.new(layers.outputs["Image"], glare.inputs["Image"])
        scene.node_tree.links.new(glare.outputs["Image"], comp.inputs["Image"])


def _arc_points(cx, cz, rx, rz, ang_start, ang_end, steps=16):
    return [
        (
            cx + math.cos(ang_start + (ang_end - ang_start) * i / (steps - 1)) * rx,
            cz + math.sin(ang_start + (ang_end - ang_start) * i / (steps - 1)) * rz,
        )
        for i in range(steps)
    ]


def _rotated_rect(cx, cz, length, width, angle):
    """Return a 2D rectangle centered at (cx, cz) rotated by angle in XZ."""
    ca, sa = math.cos(angle), math.sin(angle)
    hx, hz = length * 0.5, width * 0.5
    corners = ((-hx, -hz), (hx, -hz), (hx, hz), (-hx, hz))
    return [(cx + x * ca - z * sa, cz + x * sa + z * ca) for x, z in corners]


def _blast_points(cx, cz, major_r, minor_r, valley_r, rays=8):
    """Return an 8-ray alternating blast starburst polygon centered at (cx, cz)."""
    verts = []
    for i in range(rays * 2):
        ang = i * math.pi / rays
        if i % 2 == 0:
            rad = major_r if (i // 2) % 2 == 0 else minor_r
        else:
            rad = valley_r
        verts.append((cx + math.cos(ang) * rad, cz + math.sin(ang) * rad))
    return verts


def _star_points(cx, cz, outer_r, inner_r, points=6, start_angle=0.2):
    verts = []
    for i in range(points * 2):
        ang = start_angle + i * math.pi / points
        rad = outer_r if i % 2 == 0 else inner_r
        verts.append((cx + math.cos(ang) * rad, cz + math.sin(ang) * rad))
    return verts


def build_pickup_bomb():
    """32x32 neon synthwave red-orange bomb with lit fuse spark and blast glyph."""
    extras_build.reset_scene()
    cfg = STYLE["b18"]
    pal = STYLE["palette"]

    mats = {
        "bomb_dark": custom_emission("bomb_dark", pal["bomb_dark"], 0.70),
        "bomb_mid": custom_emission("bomb_mid", pal["bomb_mid"], 0.95),
        "bomb_red": custom_emission("bomb_red", pal["bomb_red"], 1.70),
        "bomb_orange": custom_emission("bomb_orange", pal["bomb_orange"], 2.10),
        "spark_yellow": custom_emission("bomb_spark_yellow", pal["spark_yellow"], 3.00),
        "fuse_metal": custom_emission("bomb_fuse_metal", pal["fuse_metal"], 0.85),
        "fuse_cord": custom_emission("bomb_fuse_cord", pal["fuse_cord"], 1.35),
        "gleam": custom_emission("bomb_gleam", pal["spark_yellow"], 2.20),
        "white_hot": custom_emission("bomb_white_hot", pal["white"], 4.60),
    }

    cx, cz = cfg["body_cx"], cfg["body_cz"]
    body_r = cfg["body_r"]
    inner_r = cfg["inner_r"]

    # 1. Fuse collar/cap angled on upper-right (+X, +Z) of the bomb sphere
    ang = cfg["collar_angle"]
    dx, dz = math.cos(ang), math.sin(ang)
    collar_cx = cx + dx * (body_r + 0.03)
    collar_cz = cz + dz * (body_r + 0.03)
    collar_poly = _rotated_rect(
        collar_cx, collar_cz, cfg["collar_h"], cfg["collar_w"], ang
    )
    extras_build.prism("bomb_collar", collar_poly, cfg["collar_depth"], mats["fuse_metal"])
    extras_build.wire(
        "bomb_collar_rim",
        [extras_build.closed(collar_poly)],
        mats["bomb_orange"],
        0.026,
        -0.21,
    )

    # 2. Curved lit fuse cord extending up and right from the collar toward the spark
    fuse_pts = [
        (collar_cx + dx * 0.06, collar_cz + dz * 0.06),
        (collar_cx + 0.11, collar_cz + 0.16),
        (cfg["spark_cx"] - 0.10, cfg["spark_cz"] + 0.03),
        (cfg["spark_cx"], cfg["spark_cz"]),
    ]
    extras_build.wire("bomb_fuse", [fuse_pts], mats["fuse_cord"], cfg["fuse_wire"], -0.22)

    # 3. Round red-orange bomb body (deep crimson core + rich red-orange inner face)
    body_circle = extras_build.circle(cx, cz, body_r, 32)
    extras_build.prism("bomb_body", body_circle, cfg["body_depth"], mats["bomb_dark"])

    inner_circle = extras_build.circle(cx, cz, inner_r, 28)
    extras_build.plate("bomb_inner_face", inner_circle, mats["bomb_mid"], -0.18)

    # Raised glowing red-orange outer rim
    extras_build.wire(
        "bomb_outer_rim",
        [extras_build.closed(body_circle)],
        mats["bomb_red"],
        cfg["rim_wire"],
        -0.23,
    )

    # Subtle upper-left specular gleam arc for spherical readability
    gleam_arc = _arc_points(cx, cz, body_r * 0.86, body_r * 0.86, 2.08, 2.80, steps=10)
    extras_build.wire("bomb_gleam", [gleam_arc], mats["gleam"], cfg["gleam_wire"], -0.26)

    # 4. Bold 8-ray blast glyph centered on the bomb face
    blast_poly = _blast_points(
        cx, cz, cfg["blast_outer_r"], cfg["blast_mid_r"], cfg["blast_inner_r"], rays=8
    )
    extras_build.plate("bomb_blast_outer", blast_poly, mats["spark_yellow"], -0.26)
    extras_build.wire(
        "bomb_blast_edge",
        [extras_build.closed(blast_poly)],
        mats["bomb_orange"],
        0.020,
        -0.27,
    )
    core_circle = extras_build.circle(cx, cz, cfg["blast_core_r"], 16)
    extras_build.plate("bomb_blast_core", core_circle, mats["white_hot"], -0.29)

    # 5. Lit starburst spark at the fuse tip (upper-right)
    sx, sz = cfg["spark_cx"], cfg["spark_cz"]
    spark_outer = _star_points(sx, sz, cfg["spark_outer_r"], cfg["spark_inner_r"], points=6)
    extras_build.plate("bomb_spark_outer", spark_outer, mats["bomb_orange"], -0.25)
    spark_mid = _star_points(
        sx, sz, cfg["spark_outer_r"] * 0.78, cfg["spark_inner_r"] * 0.85, points=6
    )
    extras_build.plate("bomb_spark_mid", spark_mid, mats["spark_yellow"], -0.27)
    spark_core = extras_build.circle(sx, sz, cfg["spark_core_r"], 12)
    extras_build.plate("bomb_spark_core", spark_core, mats["white_hot"], -0.30)

    frame_w, _ = STYLE["camera"]["frames"][ASSET_NAME]
    extras_build.side_camera(frame_w)
    configure_render(ASSET_NAME)
    print("[level1-extras] rendering " + ASSET_NAME, flush=True)
    bpy.ops.render.render(write_still=True)


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    build_pickup_bomb()
    print("[level1-extras] b18 complete", flush=True)


if __name__ == "__main__":
    main()
