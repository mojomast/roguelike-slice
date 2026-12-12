"""Procedural Level 1 neon synthwave B14 assets: enemy_shieldbearer (96x64) and pickup_medal (32x32).

Builds:
  - enemy_shieldbearer.png (96x64, facing +X): stubby neon gunship holding a
    large curved cyan energy shield across its front (+X), matching enemy_sniper's facing.
  - pickup_medal.png (32x32): shiny gold medal/coin with a bold 5-pointed star,
    readable at small size.

Imports helpers from assets/level1/extras/build.py and
assets/level1/_shared/neon_style.py without modifying them.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level1/extras/build_b14.py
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

SEED = 1014
OUT_DIR = os.environ.get("LEVEL1_OUT") or SCRIPT_DIR

ASSETS = {
    "enemy_shieldbearer": {"size": (96, 64), "frame": (3.10, 2.067), "use_glare": True},
    "pickup_medal": {"size": (32, 32), "frame": (2.25, 2.25), "use_glare": True},
}

STYLE = copy.deepcopy(neon_style.STYLE)
STYLE["palette"].update({
    "gold_dark": (0.20, 0.08, 0.008, 1.0),
    "gold_mid": (0.50, 0.25, 0.015, 1.0),
    "gold": (1.00, 0.68, 0.04, 1.0),
    "gold_bright": (1.00, 0.88, 0.22, 1.0),
    "shield_fill": (0.04, 0.78, 1.00, 1.0),
})
STYLE["b14"] = {
    "rim_scale": 1.44,
    "detail_scale": 0.90,
    "shield_rim_scale": 1.65,
    "shield_arc_scale": 0.88,
    "shield_fill_alpha": 0.34,
    "shield_fill_strength": 2.8,
    "shield_hot_strength": 12.0,
    "hull_depth": 0.38,
    "pylon_depth": 0.30,
    "medal_depth": 0.28,
    "medal_outer_r": 0.90,
    "medal_inner_r": 0.70,
    "medal_star_outer_r": 0.54,
    "medal_star_inner_r": 0.24,
    "medal_rim_wire": 0.068,
    "medal_inner_wire": 0.036,
    "medal_glare_mix": -0.78,
    "medal_glare_size": 4,
    "medal_glare_threshold": 1.60,
}


def asset_path(name):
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


def translucent_emission(name, rgba, strength, alpha):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Roughness"].default_value = 0.22
    bsdf.inputs["Emission Color"].default_value = rgba
    bsdf.inputs["Emission Strength"].default_value = strength
    bsdf.inputs["Alpha"].default_value = alpha
    mat.surface_render_method = "BLENDED"
    return mat


def configure_render(name):
    scene = bpy.context.scene
    spec = ASSETS[name]
    width, height = spec["size"]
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
    if STYLE["render"]["use_glare"] and spec["use_glare"]:
        scene.use_nodes = True
        nodes = scene.node_tree.nodes
        nodes.clear()
        layers = nodes.new("CompositorNodeRLayers")
        glare = nodes.new("CompositorNodeGlare")
        glare.glare_type = STYLE["render"]["glare_type"]
        glare.quality = STYLE["render"]["glare_quality"]
        is_medal = name == "pickup_medal"
        threshold = (
            STYLE["b14"]["medal_glare_threshold"]
            if is_medal
            else STYLE["render"]["glare_threshold"]
        )
        size = STYLE["b14"]["medal_glare_size"] if is_medal else STYLE["render"]["glare_size"]
        mix = STYLE["b14"]["medal_glare_mix"] if is_medal else STYLE["render"]["glare_mix"]
        extras_build._set_glare_param(glare, "threshold", "Threshold", threshold)
        extras_build._set_glare_param(glare, "size", "Size", size)
        extras_build._set_glare_param(glare, "mix", "Mix", mix)
        comp = nodes.new("CompositorNodeComposite")
        scene.node_tree.links.new(layers.outputs["Image"], glare.inputs["Image"])
        scene.node_tree.links.new(glare.outputs["Image"], comp.inputs["Image"])


def _arc_points(cx, cz, rx, rz, ang_start, ang_end, steps=20):
    return [
        (
            cx + math.cos(ang_start + (ang_end - ang_start) * i / (steps - 1)) * rx,
            cz + math.sin(ang_start + (ang_end - ang_start) * i / (steps - 1)) * rz,
        )
        for i in range(steps)
    ]


def _star_points(cx, cz, outer_r, inner_r, points=5, start_angle=math.pi * 0.5):
    verts = []
    for i in range(points * 2):
        ang = start_angle + i * math.pi / points
        rad = outer_r if i % 2 == 0 else inner_r
        verts.append((cx + math.cos(ang) * rad, cz + math.sin(ang) * rad))
    return verts


def build_enemy_shieldbearer():
    """96x64 neon synthwave stubby gunship holding a large curved energy shield on +X."""
    extras_build.reset_scene()
    mats = extras_build.shared_materials("_shieldbearer")
    mats["shield_fill"] = translucent_emission(
        "shb_shield_fill",
        STYLE["palette"]["shield_fill"],
        STYLE["b14"]["shield_fill_strength"],
        STYLE["b14"]["shield_fill_alpha"],
    )
    mats["shield_hot"] = custom_emission(
        "shb_shield_hot",
        STYLE["palette"]["white"],
        STYLE["b14"]["shield_hot_strength"],
    )

    r = STYLE["materials"]["wire_radius"]
    rim_r = r * STYLE["b14"]["rim_scale"]
    det_r = r * STYLE["b14"]["detail_scale"]
    sh_rim_r = r * STYLE["b14"]["shield_rim_scale"]
    sh_arc_r = r * STYLE["b14"]["shield_arc_scale"]

    # Stubby armored gunship chassis (compact, centered left of the shield)
    hull = [
        (-1.12, 0.34),
        (-0.80, 0.56),
        (-0.08, 0.58),
        (0.32, 0.36),
        (0.42, 0.16),
        (0.42, -0.16),
        (0.32, -0.36),
        (-0.08, -0.58),
        (-0.80, -0.56),
        (-1.12, -0.34),
        (-1.22, -0.16),
        (-1.22, 0.16),
    ]
    extras_build.prism("shb_hull", hull, STYLE["b14"]["hull_depth"], mats["hull_dark"])
    extras_build.wire("shb_hull_rim", [extras_build.closed(hull)], mats["magenta"], rim_r, -0.26)

    # Dorsal & ventral heavy shield-projector arms reaching forward toward the curved shield
    for sign, tag in ((1.0, "top"), (-1.0, "bot")):
        arm = [
            (-0.62, sign * 0.44),
            (-0.18, sign * 0.72),
            (0.48, sign * 0.76),
            (0.70, sign * 0.64),
            (0.56, sign * 0.48),
            (0.06, sign * 0.44),
        ]
        if sign < 0:
            arm = list(reversed(arm))
        extras_build.prism("shb_arm_" + tag, arm, STYLE["b14"]["pylon_depth"], mats["hull"])
        extras_build.wire(
            "shb_arm_rim_" + tag, [extras_build.closed(arm)], mats["violet"], det_r * 1.15, -0.28
        )
        # Emitter clamp node anchoring the shield tip
        extras_build.plate(
            "shb_emitter_" + tag,
            extras_build.circle(0.64, sign * 0.68, 0.075, 16, xradius=0.095),
            mats["cyan"],
            -0.31,
        )
        extras_build.plate(
            "shb_emitter_hot_" + tag,
            extras_build.circle(0.66, sign * 0.68, 0.036, 12, xradius=0.048),
            mats["shield_hot"],
            -0.32,
        )

        # Stubby twin cannon barrels tucked behind the shield
        gun = extras_build.rect(0.46, sign * 0.24, 0.38, 0.10)
        extras_build.prism("shb_gun_" + tag, gun, 0.20, mats["hull_dark"])
        extras_build.wire(
            "shb_gun_rim_" + tag, [extras_build.closed(gun)], mats["orange"], det_r * 0.90, -0.29
        )

    # Armored cockpit visor & fuselage structural trim
    visor = [(-0.46, 0.18), (0.08, 0.22), (0.24, 0.08), (0.24, -0.08), (0.08, -0.22), (-0.46, -0.18)]
    extras_build.plate("shb_visor_bg", visor, mats["hull"], -0.27)
    extras_build.wire("shb_visor_rim", [extras_build.closed(visor)], mats["orange"], det_r * 1.1, -0.29)
    extras_build.plate(
        "shb_visor_eye",
        extras_build.rect(-0.08, 0.0, 0.34, 0.12),
        mats["orange"],
        -0.30,
    )
    extras_build.wire(
        "shb_hull_ribs",
        [
            [(-0.88, 0.36), (-0.54, 0.36)],
            [(-0.88, -0.36), (-0.54, -0.36)],
            [(-0.74, 0.44), (-0.74, -0.44)],
        ],
        mats["violet"],
        det_r * 0.85,
        -0.28,
    )

    # Twin rear thrusters on -X
    for sign, tag in ((1.0, "top"), (-1.0, "bot")):
        z_t = sign * 0.22
        extras_build.plate(
            "shb_thruster_" + tag,
            [(-1.18, z_t + 0.10), (-1.44, z_t), (-1.18, z_t - 0.10)],
            mats["orange"],
            -0.26,
        )
        extras_build.plate(
            "shb_thruster_hot_" + tag,
            [(-1.19, z_t + 0.045), (-1.33, z_t), (-1.19, z_t - 0.045)],
            mats["shield_hot"],
            -0.27,
        )

    # BIG curved energy shield arcing across the FRONT (+X)
    ang_lo, ang_hi = -1.26, 1.26
    outer_arc = _arc_points(0.46, 0.0, 0.90, 0.90, ang_lo, ang_hi, steps=22)
    inner_arc = _arc_points(0.42, 0.0, 0.56, 0.72, ang_hi, ang_lo, steps=22)
    shield_poly = outer_arc + inner_arc
    extras_build.plate("shb_shield_field", shield_poly, mats["shield_fill"], -0.30)

    # Bright leading-edge arc, inner arc, and energy ribs across the shield
    extras_build.wire("shb_shield_outer_rim", [outer_arc], mats["cyan"], sh_rim_r, -0.33)
    extras_build.wire("shb_shield_inner_rim", [inner_arc], mats["cyan_soft"], sh_arc_r, -0.32)
    mid_arc = _arc_points(0.45, 0.0, 0.75, 0.82, -1.16, 1.16, steps=20)
    extras_build.wire("shb_shield_mid_arc", [mid_arc], mats["cyan_soft"], det_r * 0.78, -0.33)
    hot_arc = _arc_points(0.47, 0.0, 0.90, 0.88, -0.92, 0.92, steps=18)
    extras_build.wire("shb_shield_hot_edge", [hot_arc], mats["shield_hot"], det_r * 0.92, -0.35)

    # Radial energy lattice ribs connecting inner and outer shield arcs
    ribs = []
    for ang in (-0.82, -0.41, 0.0, 0.41, 0.82):
        p_in = (0.42 + math.cos(ang) * 0.56, math.sin(ang) * 0.72)
        p_out = (0.46 + math.cos(ang) * 0.90, math.sin(ang) * 0.90)
        ribs.append([p_in, p_out])
    extras_build.wire("shb_shield_ribs", ribs, mats["cyan"], det_r * 0.72, -0.34)

    frame_w, _ = ASSETS["enemy_shieldbearer"]["frame"]
    extras_build.side_camera(frame_w)
    configure_render("enemy_shieldbearer")
    print("[level1-extras] rendering enemy_shieldbearer", flush=True)
    bpy.ops.render.render(write_still=True)


def build_pickup_medal():
    """32x32 neon synthwave shiny gold medal/coin with a bold 5-pointed star."""
    extras_build.reset_scene()
    mats = {
        "gold_dark": custom_emission("medal_gold_dark", STYLE["palette"]["gold_dark"], 0.8),
        "gold_mid": custom_emission("medal_gold_mid", STYLE["palette"]["gold_mid"], 1.0),
        "gold": custom_emission("medal_gold", STYLE["palette"]["gold"], 1.8),
        "gold_bright": custom_emission("medal_gold_bright", STYLE["palette"]["gold_bright"], 2.6),
        "shine": custom_emission("medal_shine", STYLE["palette"]["white"], 4.2),
    }

    outer_r = STYLE["b14"]["medal_outer_r"]
    inner_r = STYLE["b14"]["medal_inner_r"]
    star_outer = STYLE["b14"]["medal_star_outer_r"]
    star_inner = STYLE["b14"]["medal_star_inner_r"]

    # Coin body disc (warm dark amber-gold face so the bright gold rim and star pop)
    outer_circle = extras_build.circle(0.0, 0.0, outer_r, 32)
    extras_build.prism("medal_disc", outer_circle, STYLE["b14"]["medal_depth"], mats["gold_dark"])

    # Inner stepped face ring for metallic coin depth
    inner_circle = extras_build.circle(0.0, 0.0, inner_r, 28)
    extras_build.plate("medal_inner_face", inner_circle, mats["gold_mid"], -0.18)

    # Raised bright gold outer rim and inner bezel ring
    extras_build.wire(
        "medal_outer_rim",
        [extras_build.closed(outer_circle)],
        mats["gold"],
        STYLE["b14"]["medal_rim_wire"],
        -0.22,
    )
    extras_build.wire(
        "medal_inner_bezel",
        [extras_build.closed(inner_circle)],
        mats["gold_bright"],
        STYLE["b14"]["medal_inner_wire"],
        -0.23,
    )

    # Upper-left specular gleam arc along the gold rim
    gleam_arc = _arc_points(0.0, 0.0, outer_r * 0.96, outer_r * 0.96, 1.85, 2.72, steps=10)
    extras_build.wire("medal_rim_gleam", [gleam_arc], mats["shine"], 0.044, -0.26)

    # Bold 5-pointed star centered on the coin face
    star_outline = _star_points(0.0, 0.0, star_outer, star_inner, points=5)
    extras_build.plate("medal_star_base", star_outline, mats["gold_bright"], -0.25)
    extras_build.wire(
        "medal_star_edge",
        [extras_build.closed(star_outline)],
        mats["gold"],
        0.026,
        -0.26,
    )
    # Bright white-gold star core highlight for crisp readability at 32x32
    star_core = _star_points(0.0, 0.0, star_outer * 0.48, star_inner * 0.52, points=5)
    extras_build.plate("medal_star_core", star_core, mats["shine"], -0.28)

    frame_w, _ = ASSETS["pickup_medal"]["frame"]
    extras_build.side_camera(frame_w)
    configure_render("pickup_medal")
    print("[level1-extras] rendering pickup_medal", flush=True)
    bpy.ops.render.render(write_still=True)


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    build_enemy_shieldbearer()
    build_pickup_medal()
    print("[level1-extras] b14 complete", flush=True)


if __name__ == "__main__":
    main()
