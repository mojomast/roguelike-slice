"""Procedural Blender blood-level enemy sprites for Level 3 batch 33 (ART-L3E4).

Imports scene, material, geometry, post-processing, and PNG helpers from
assets/level3/build_enemies.py (read-only) and renders two additional
organic/biomech blood-level enemies (side view facing +X in PNG so in-game
flip_h=true faces left toward the player, transparent RGBA 8-bit PNGs with
wet crimson/bile-amber look and 1px dark outlines):
  - enemy_antibody.png      (56x56)
  - enemy_tapeworm_head.png (72x48)
  - enemies_b33_contact.png (both at 1x and 3x)

Each enemy sprite is written to assets/level3/ and mirrored to
assets/level1/extras/ so keys resolve in both Level 3 and Level 1 art sets.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level3/build_enemies_b33.py
"""
import copy
import math
import os
import sys
import tempfile

import bpy
import numpy as np
from mathutils import Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

import build_enemies as l3_base

OUT_DIR = os.environ.get("LEVEL3_OUT") or SCRIPT_DIR
_DEFAULT_EXTRAS_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "level1", "extras"))
if os.environ.get("LEVEL1_EXTRAS_OUT"):
    EXTRAS_OUT_DIR = os.environ["LEVEL1_EXTRAS_OUT"]
elif os.environ.get("LEVEL3_OUT"):
    EXTRAS_OUT_DIR = None
else:
    EXTRAS_OUT_DIR = _DEFAULT_EXTRAS_DIR

SEED = 3304

ASSETS = {
    "enemy_antibody": {"kind": "sprite", "size": (56, 56)},
    "enemy_tapeworm_head": {"kind": "sprite", "size": (72, 48)},
}

CONTACT_SHEET_NAME = "enemies_b33_contact"

STYLE = copy.deepcopy(l3_base.STYLE)
STYLE["seed"] = SEED
STYLE["palette"].update(
    {
        "violet_pale": (0.82, 0.72, 0.98, 1.0),
        "violet_mid": (0.56, 0.40, 0.80, 1.0),
        "violet_deep": (0.28, 0.14, 0.46, 1.0),
        "tip_glow": (0.90, 0.70, 1.00, 1.0),
        "tip_hot": (1.00, 0.95, 0.78, 1.0),
        "cream_bright": (0.96, 0.90, 0.74, 1.0),
        "cream_mid": (0.78, 0.64, 0.48, 1.0),
        "cream_shadow": (0.54, 0.34, 0.28, 1.0),
    }
)
STYLE["materials"].update(
    {
        "antibody_body": {
            "color": "violet_pale",
            "accent": "violet_mid",
            "roughness": 0.11,
            "metallic": 0.0,
            "coat": 1.0,
            "coat_roughness": 0.04,
            "subsurface": 0.26,
            "noise_scale": 7.0,
            "emission": 0.22,
            "emission_color": "violet_mid",
        },
        "antibody_core": {
            "color": "violet_mid",
            "accent": "violet_deep",
            "roughness": 0.15,
            "metallic": 0.0,
            "coat": 0.95,
            "coat_roughness": 0.06,
            "subsurface": 0.18,
            "noise_scale": 6.5,
            "emission": 0.08,
            "emission_color": "violet_deep",
        },
        "binding_tip": {
            "color": "tip_glow",
            "accent": "violet_pale",
            "roughness": 0.08,
            "metallic": 0.0,
            "coat": 1.0,
            "coat_roughness": 0.03,
            "subsurface": 0.15,
            "noise_scale": 5.5,
            "emission": 3.4,
            "emission_color": "tip_glow",
        },
        "binding_hot": {
            "color": "tip_hot",
            "accent": "bile_hot",
            "roughness": 0.06,
            "metallic": 0.0,
            "coat": 1.0,
            "coat_roughness": 0.02,
            "subsurface": 0.10,
            "noise_scale": 5.0,
            "emission": 5.0,
            "emission_color": "tip_hot",
        },
        "cream_ridge": {
            "color": "cream_bright",
            "accent": "cream_mid",
            "roughness": 0.14,
            "metallic": 0.0,
            "coat": 0.95,
            "coat_roughness": 0.05,
            "subsurface": 0.22,
            "noise_scale": 7.5,
            "emission": 0.12,
            "emission_color": "cream_bright",
        },
        "cream_flesh": {
            "color": "cream_mid",
            "accent": "cream_shadow",
            "roughness": 0.16,
            "metallic": 0.0,
            "coat": 0.90,
            "coat_roughness": 0.06,
            "subsurface": 0.18,
            "noise_scale": 6.5,
            "emission": 0.05,
            "emission_color": "cream_mid",
        },
    }
)
STYLE["camera"] = {
    "distance": 18.0,
    "margin": 1.16,
}
STYLE["contact_sheet"] = {
    "width": 720,
    "height": 400,
    "bg_red": (76, 12, 18, 255),
    "bg_dark": (18, 6, 10, 255),
    "frame_border": (140, 36, 44, 255),
    "label_color": (250, 224, 150, 255),
    "sub_label_color": (235, 165, 160, 255),
    "scale_large": 3,
}

RENDER_CACHE = {}


def _sync_base_style():
    """Register batch-33 palette/materials on the imported base module in memory."""
    l3_base.SEED = SEED
    l3_base.STYLE["palette"].update(STYLE["palette"])
    l3_base.STYLE["materials"].update(STYLE["materials"])
    l3_base.STYLE["camera"] = dict(STYLE["camera"])


def render_sprite(name):
    width, height = ASSETS[name]["size"]
    ss = STYLE["render"]["supersample"]
    scene = bpy.context.scene
    scene.render.resolution_x = width * ss
    scene.render.resolution_y = height * ss
    scene.render.resolution_percentage = 100

    minx, maxx, minz, maxz = l3_base.xz_bounds(l3_base.geometry_objects())
    cx = (minx + maxx) * 0.5
    cz = (minz + maxz) * 0.5
    aspect = width / float(height)
    margin = STYLE["camera"]["margin"]
    ortho = max((maxx - minx) * margin, (maxz - minz) * margin * aspect)

    cam_data = bpy.data.cameras.new(name + "_cam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = ortho
    cam_data.clip_start = 0.1
    cam_data.clip_end = 100.0
    cam_obj = bpy.data.objects.new(name + "_cam", cam_data)
    cam_obj.location = (cx, -STYLE["camera"]["distance"], cz)
    cam_obj.rotation_euler = (math.radians(90.0), 0.0, 0.0)
    bpy.context.collection.objects.link(cam_obj)
    scene.camera = cam_obj

    l3_base.add_lights()

    with tempfile.NamedTemporaryFile(suffix=".png", delete=False) as tf:
        tmp_path = tf.name
    try:
        scene.render.filepath = tmp_path
        bpy.ops.render.render(write_still=True)
        hi = l3_base.read_png_rgba(tmp_path)
    finally:
        if os.path.exists(tmp_path):
            os.remove(tmp_path)

    arr = l3_base.downsample_premultiplied(hi, ss)
    arr = l3_base.apply_dark_outline(arr)

    out_path = os.path.join(OUT_DIR, name + ".png")
    l3_base.write_png(out_path, arr)
    if EXTRAS_OUT_DIR:
        extras_path = os.path.join(EXTRAS_OUT_DIR, name + ".png")
        l3_base.write_png(extras_path, arr)
    RENDER_CACHE[name] = arr
    print(f"level3_b33 rendered {name} ({arr.shape[1]}x{arr.shape[0]}) -> {out_path}", flush=True)
    return arr


# ---------------------------------------------------------------------------
# Enemy Builders (side view facing +X; game flips horizontally for left flight)
# ---------------------------------------------------------------------------

def build_enemy_antibody():
    """56x56 Y-shaped pale-violet antibody hunter with glowing binding tips facing +X."""
    _sync_base_style()
    l3_base.reset_scene()

    # Fc tail stem (-X side): paired pale-violet heavy chains with wet crimson base & dark vein seam
    l3_base.blob(
        "ab_stem_rear",
        (-1.18, 0.0, 0.0),
        (0.46, 0.34, 0.34),
        "antibody_core",
        seed=1.3,
        wobble=0.05,
        subdivisions=3,
    )
    l3_base.blob(
        "ab_stem_upper",
        (-0.62, -0.04, 0.14),
        (0.56, 0.30, 0.24),
        "antibody_body",
        seed=2.4,
        wobble=0.04,
        subdivisions=3,
    )
    l3_base.blob(
        "ab_stem_lower",
        (-0.62, -0.04, -0.14),
        (0.56, 0.30, 0.24),
        "antibody_body",
        seed=3.5,
        wobble=0.04,
        subdivisions=3,
    )
    # Crimson organic tail cap & disulfide collar bands on stem
    l3_base.blob(
        "ab_tail_cap",
        (-1.52, -0.02, 0.0),
        (0.20, 0.22, 0.24),
        "wet_crimson",
        seed=4.1,
        wobble=0.05,
        subdivisions=3,
    )
    l3_base.torus_ring("ab_stem_ring_0", (-1.10, 0.0, 0.0), 0.32, 0.065, (1.0, 0.0, 0.0), "vein")
    l3_base.torus_ring("ab_stem_ring_1", (-0.36, 0.0, 0.0), 0.33, 0.068, (1.0, 0.0, 0.0), "wet_crimson")
    # Dark vein midline seam along the stem facing the camera
    l3_base.tube(
        "ab_stem_vein",
        [(-1.44, -0.24, 0.0), (-0.82, -0.32, 0.02), (-0.18, -0.30, 0.0)],
        0.052,
        "vein",
    )

    # Central hinge nexus (wet crimson flesh + glowing bile-amber hunter eye/core)
    l3_base.blob(
        "ab_hinge_flesh",
        (-0.04, 0.0, 0.0),
        (0.42, 0.38, 0.44),
        "glossy_crimson",
        seed=5.2,
        wobble=0.05,
        subdivisions=3,
    )
    l3_base.blob(
        "ab_hinge_eye_rim",
        (0.06, -0.32, 0.0),
        (0.20, 0.12, 0.20),
        "vein",
        seed=6.0,
        wobble=0.03,
        subdivisions=2,
    )
    l3_base.blob(
        "ab_hinge_eye",
        (0.10, -0.36, 0.0),
        (0.14, 0.10, 0.14),
        "bile_hot",
        seed=6.5,
        wobble=0.02,
        subdivisions=2,
    )

    # Twin Y-fork Fab arms extending toward +X (+Z upper, -Z lower)
    for sign, tag in ((1.0, "top"), (-1.0, "bot")):
        # Heavy-chain main arm
        arm_pts = [
            (0.04, 0.0, sign * 0.18),
            (0.48, -0.04, sign * 0.56),
            (0.96, -0.06, sign * 0.94),
        ]
        l3_base.tube(f"ab_arm_heavy_{tag}", arm_pts, 0.21, "antibody_body", bevel_res=4)

        # Parallel outer light-chain lobe for crisp Y-antibody silhouette
        l3_base.blob(
            f"ab_arm_light_{tag}",
            (0.62, -0.06, sign * 0.86),
            (0.40, 0.24, 0.20),
            "antibody_core",
            seed=10.0 + sign * 2.0,
            wobble=0.04,
            subdivisions=3,
            rot=(0.0, -sign * math.radians(38.0), 0.0),
        )

        # Crimson/vein collar cuff binding heavy & light chains mid-arm
        arm_dir = Vector((0.76, 0.0, sign * 0.65)).normalized()
        l3_base.torus_ring(
            f"ab_arm_cuff_{tag}",
            (0.54, -0.03, sign * 0.60),
            0.24,
            0.062,
            arm_dir,
            "wet_crimson",
        )
        l3_base.torus_ring(
            f"ab_tip_collar_{tag}",
            (0.92, -0.05, sign * 0.90),
            0.23,
            0.060,
            arm_dir,
            "vein",
        )

        # Cupped antigen-binding tip facing forward (+X) with glowing receptor orb
        tip_center = Vector((1.16, -0.08, sign * 1.06))
        tip_dir = Vector((0.86, -0.18, sign * 0.48)).normalized()

        # Glowing binding receptor bulb + bright inner hot spark
        l3_base.blob(
            f"ab_tip_glow_{tag}",
            tip_center,
            (0.28, 0.24, 0.26),
            "binding_tip",
            seed=20.0 + sign * 3.0,
            wobble=0.04,
            subdivisions=3,
        )
        l3_base.blob(
            f"ab_tip_hot_{tag}",
            tip_center + Vector((0.10, -0.10, sign * 0.04)),
            (0.15, 0.14, 0.15),
            "binding_hot",
            seed=24.0 + sign,
            wobble=0.02,
            subdivisions=2,
        )

        # Twin pale-violet binding pincer prongs framing the glowing tip
        outer_prong = tip_center + Vector((0.18, -0.04, sign * 0.24))
        inner_prong = tip_center + Vector((0.24, -0.04, -sign * 0.12))
        l3_base.spike(
            f"ab_prong_outer_{tag}",
            outer_prong,
            0.095,
            0.020,
            0.34,
            (0.88, 0.0, sign * 0.48),
            "antibody_body",
            vertices=10,
        )
        l3_base.spike(
            f"ab_prong_inner_{tag}",
            inner_prong,
            0.090,
            0.020,
            0.32,
            (0.96, 0.0, sign * 0.10),
            "antibody_body",
            vertices=10,
        )
        # Subtle bile-amber vein bead on inner elbow
        l3_base.blob(
            f"ab_elbow_bead_{tag}",
            (0.32, -0.22, sign * 0.36),
            (0.08, 0.07, 0.08),
            "bile_glow",
            seed=30.0 + sign,
            wobble=0.02,
            subdivisions=2,
        )

    return render_sprite("enemy_antibody")


def build_enemy_tapeworm_head():
    """72x48 ridged cream-and-crimson worm head with a hooked sucker mouth facing +X."""
    _sync_base_style()
    l3_base.reset_scene()

    # Alternating ridged cream and wet-crimson proglottid segments (-X tail -> +X scolex neck)
    seg_specs = [
        # (x, z, rx, ry, rz, mat_key, seed)
        (-1.66, -0.08, 0.26, 0.30, 0.36, "cream_flesh", 1.1),
        (-1.32, -0.14, 0.30, 0.36, 0.46, "wet_crimson", 2.2),
        (-0.92, -0.10, 0.34, 0.42, 0.56, "cream_ridge", 3.3),
        (-0.48, 0.02, 0.36, 0.46, 0.62, "glossy_crimson", 4.4),
        (-0.02, 0.10, 0.38, 0.50, 0.68, "cream_ridge", 5.5),
        (0.46, 0.06, 0.44, 0.54, 0.74, "wet_crimson", 6.6),
    ]
    for idx, (x, z, rx, ry, rz, mk, sd) in enumerate(seg_specs):
        l3_base.blob(
            f"tw_seg_{idx}",
            (x, 0.0, z),
            (rx, ry, rz),
            mk,
            seed=sd,
            wobble=0.04,
            subdivisions=3,
        )
        # Pronounced raised ridge ring on cream segments + dark vein crease between segments
        if idx > 0:
            px, pz = seg_specs[idx - 1][0], seg_specs[idx - 1][1]
            mx, mz = (x + px) * 0.5, (z + pz) * 0.5
            r_ring = min(rz, seg_specs[idx - 1][4]) * 0.90
            l3_base.torus_ring(
                f"tw_crease_{idx}",
                (mx, 0.0, mz),
                r_ring,
                0.065,
                (x - px, 0.0, z - pz),
                "vein",
                major_seg=24,
                minor_seg=10,
            )
        if mk == "cream_ridge":
            l3_base.torus_ring(
                f"tw_ridge_crest_{idx}",
                (x, 0.0, z),
                rz * 0.92,
                0.085,
                (1.0, 0.0, 0.0),
                "cream_ridge",
                major_seg=24,
                minor_seg=10,
            )

    # Dorsal & lateral crimson ridge spines + bile-amber sensory pores along body
    pore_specs = [
        (-1.30, -0.34, 0.14, 0.085),
        (-0.46, -0.44, 0.28, 0.105),
        (0.44, -0.50, 0.30, 0.110),
    ]
    for idx, (px, py, pz, pr) in enumerate(pore_specs):
        l3_base.blob(
            f"tw_pore_rim_{idx}",
            (px, py + 0.04, pz),
            (pr * 1.35, pr * 0.65, pr * 1.30),
            "vein",
            seed=idx + 12.0,
            wobble=0.03,
            subdivisions=2,
        )
        l3_base.blob(
            f"tw_pore_{idx}",
            (px, py, pz),
            (pr, pr * 0.65, pr * 0.95),
            "bile_glow",
            seed=idx + 16.0,
            wobble=0.02,
            subdivisions=2,
        )

    # Bulbous scolex head crown at +X
    l3_base.blob(
        "tw_scolex_crown",
        (0.88, 0.0, 0.02),
        (0.50, 0.56, 0.72),
        "cream_ridge",
        seed=22.4,
        wobble=0.04,
        subdivisions=3,
    )
    # Crimson muscular collar behind the mouth
    l3_base.torus_ring(
        "tw_scolex_collar",
        (0.76, 0.0, 0.02),
        0.64,
        0.11,
        (1.0, 0.0, 0.0),
        "glossy_crimson",
        major_seg=26,
        minor_seg=10,
    )

    # Twin lateral tapeworm scolex sucker cups (upper & lower flanks, angled toward camera)
    for sign, tag in ((1.0, "top"), (-1.0, "bot")):
        s_pos = Vector((0.86, -0.38, sign * 0.54))
        s_dir = Vector((0.35, -0.78, sign * 0.52)).normalized()
        l3_base.torus_ring(
            f"tw_sucker_lip_{tag}",
            s_pos,
            0.22,
            0.085,
            s_dir,
            "glossy_crimson",
            major_seg=22,
            minor_seg=10,
        )
        l3_base.blob(
            f"tw_sucker_cup_{tag}",
            s_pos - s_dir * 0.04,
            (0.16, 0.14, 0.16),
            "gullet",
            wobble=0.0,
            subdivisions=2,
        )
        l3_base.blob(
            f"tw_sucker_glint_{tag}",
            s_pos + s_dir * 0.02,
            (0.065, 0.06, 0.065),
            "bile_hot",
            wobble=0.02,
            subdivisions=2,
        )

    # Forward-facing hooked sucker mouth (rostellum) at +X, angled slightly toward -Y
    mouth_dir = Vector((0.78, -0.62, -0.02)).normalized()
    mouth_center = Vector((1.28, -0.10, 0.01))
    l3_base.torus_ring(
        "tw_mouth_outer_lip",
        mouth_center,
        0.48,
        0.15,
        mouth_dir,
        "deep_flesh",
        major_seg=28,
        minor_seg=12,
    )
    l3_base.torus_ring(
        "tw_mouth_inner_ring",
        mouth_center + mouth_dir * 0.05,
        0.36,
        0.09,
        mouth_dir,
        "vein",
        major_seg=24,
        minor_seg=10,
    )
    l3_base.blob(
        "tw_mouth_gullet",
        mouth_center - mouth_dir * 0.06,
        (0.32, 0.34, 0.40),
        "gullet",
        wobble=0.0,
        subdivisions=2,
    )
    # Venomous bile-amber core inside the sucker throat
    l3_base.blob(
        "tw_mouth_venom",
        mouth_center + mouth_dir * 0.04,
        (0.14, 0.13, 0.14),
        "bile_hot",
        wobble=0.03,
        subdivisions=2,
    )

    # Crown of 10 curved ivory rostellum hooks projecting forward from the sucker rim
    up_ref = Vector((0.0, 0.0, 1.0))
    u_axis = mouth_dir.cross(up_ref).normalized()
    v_axis = u_axis.cross(mouth_dir).normalized()
    num_hooks = 10
    for i in range(num_hooks):
        ang = i * math.tau / num_hooks
        radial = u_axis * math.cos(ang) + v_axis * math.sin(ang)
        base_pt = mouth_center + radial * 0.36 + mouth_dir * 0.10
        mid_pt = mouth_center + radial * 0.48 + mouth_dir * 0.28
        tip_pt = mouth_center + radial * 0.34 + mouth_dir * 0.44
        l3_base.tube(
            f"tw_hook_shaft_{i}",
            [tuple(base_pt), tuple(mid_pt), tuple(tip_pt)],
            0.042,
            "tooth",
            bevel_res=2,
        )
        hook_dir = (tip_pt - mid_pt).normalized()
        l3_base.spike(
            f"tw_hook_barb_{i}",
            tip_pt + hook_dir * 0.06,
            0.050,
            0.008,
            0.18,
            hook_dir,
            "tooth",
            vertices=8,
        )

    return render_sprite("enemy_tapeworm_head")


# ---------------------------------------------------------------------------
# Contact sheet (1x and 3x over blood-red and dark swatches)
# ---------------------------------------------------------------------------

def build_contact_sheet():
    cs = STYLE["contact_sheet"]
    w, h = cs["width"], cs["height"]
    canvas = np.zeros((h, w, 4), dtype=np.uint8)
    canvas[:, :] = cs["bg_dark"]

    l3_base.draw_text(canvas, 28, 18, "LEVEL 3 BLOOD ENEMIES B33 - 1X AND 3X", cs["label_color"], scale=2)

    order = ("enemy_antibody", "enemy_tapeworm_head")
    col_w = (w - 56) // len(order)
    scale_big = cs["scale_large"]

    for idx, key in enumerate(order):
        sprite = RENDER_CACHE[key]
        sh, sw = sprite.shape[:2]
        x0 = 28 + idx * col_w
        panel_w = col_w - 16
        panel_y0, panel_y1 = 54, h - 22
        canvas[panel_y0:panel_y1, x0:x0 + panel_w] = cs["bg_red"]
        canvas[panel_y0:panel_y0 + 2, x0:x0 + panel_w] = cs["frame_border"]
        canvas[panel_y1 - 2:panel_y1, x0:x0 + panel_w] = cs["frame_border"]
        canvas[panel_y0:panel_y1, x0:x0 + 2] = cs["frame_border"]
        canvas[panel_y0:panel_y1, x0 + panel_w - 2:x0 + panel_w] = cs["frame_border"]

        short_name = key.replace("enemy_", "").replace("_", " ").upper()
        l3_base.draw_text(canvas, x0 + 12, panel_y0 + 12, f"{short_name} {sw}X{sh}", cs["label_color"], scale=1)

        # 3x centered in upper area
        bw, bh = sw * scale_big, sh * scale_big
        bx = x0 + (panel_w - bw) // 2
        by = panel_y0 + 34 + (210 - bh) // 2
        l3_base.alpha_blit(canvas, sprite, bx, by, scale=scale_big)
        l3_base.draw_text(canvas, x0 + 12, panel_y0 + 236, "3X", cs["sub_label_color"], scale=1)

        # 1x centered in lower swatch (half dark, half blood-red)
        sx0 = x0 + 12
        sx1 = x0 + panel_w - 12
        sy0 = panel_y0 + 252
        sy1 = panel_y1 - 12
        mid_x = (sx0 + sx1) // 2
        canvas[sy0:sy1, sx0:mid_x] = cs["bg_dark"]
        canvas[sy0:sy1, mid_x:sx1] = cs["bg_red"]
        ox = x0 + (panel_w - sw) // 2
        oy = sy0 + ((sy1 - sy0) - sh) // 2
        l3_base.alpha_blit(canvas, sprite, ox, oy, scale=1)
        l3_base.draw_text(canvas, sx0 + 4, sy0 + 4, "1X", cs["sub_label_color"], scale=1)

    out_path = os.path.join(OUT_DIR, CONTACT_SHEET_NAME + ".png")
    l3_base.write_png(out_path, canvas)
    print(f"level3_b33 rendered {CONTACT_SHEET_NAME} ({w}x{h}) -> {out_path}", flush=True)
    return canvas


BUILDERS = {
    "enemy_antibody": build_enemy_antibody,
    "enemy_tapeworm_head": build_enemy_tapeworm_head,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    if EXTRAS_OUT_DIR:
        os.makedirs(EXTRAS_OUT_DIR, exist_ok=True)
    for fn in BUILDERS.values():
        fn()
    build_contact_sheet()


if __name__ == "__main__":
    main()
