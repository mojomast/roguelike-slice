"""Procedural Blender blood-level pickup sprites for Level 5 (ART-L5PICK).

Imports shared blood palette, geometry, lighting, PNG I/O, downsampling,
outline, and contact-sheet helpers from assets/level3/build_enemies.py and
player-side cyan/white accent colors from assets/level1/_shared/neon_style.py
(both read-only).

Renders three Level 5 pickups (orthographic side view facing +X, transparent
RGBA 8-bit PNGs, deterministic fixed SEED):
  - capsule.png         (44x22, 2-frame blink strip, 22x22 per frame):
                        glowing cyan-white power cell in a bony casing
                        (strictly non-red so it never reads as a blood bullet)
  - pickup_medal.png    (32x32, 1 frame): gold medal with a ruby heart inset
  - pickup_bomb.png     (32x32, 1 frame): orange-white bomb capsule with a
                        biohazard-like vein mark
  - pickups_contact.png (1x and 3x preview over a Level 5 background crop)

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level5/build_pickups.py
"""
import copy
import importlib.util
import math
import os
import tempfile

import bpy
import numpy as np
from mathutils import Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, "..", ".."))
LEVEL3_ENEMIES_SCRIPT = os.path.join(REPO_ROOT, "assets", "level3", "build_enemies.py")
NEON_STYLE_SCRIPT = os.path.join(REPO_ROOT, "assets", "level1", "_shared", "neon_style.py")


def _load_module(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


l3 = _load_module("level3_blood_helpers", LEVEL3_ENEMIES_SCRIPT)
neon_style = _load_module("level1_neon_style", NEON_STYLE_SCRIPT)

OUT_DIR = os.environ.get("LEVEL5_OUT") or SCRIPT_DIR
TRACK_BG_DIR = os.path.join(SCRIPT_DIR, "track", "s01_bone_gate")

SEED = 5507

CAPSULE_FRAME_SIZE = (22, 22)
CAPSULE_FRAME_COUNT = 2
CAPSULE_FIXED_CENTER = (0.02, 0.0)
CAPSULE_FIXED_ORTHO = 3.32

ASSETS = {
    "capsule": {
        "kind": "strip",
        "size": (CAPSULE_FRAME_SIZE[0] * CAPSULE_FRAME_COUNT, CAPSULE_FRAME_SIZE[1]),
        "frame_size": CAPSULE_FRAME_SIZE,
        "frames": CAPSULE_FRAME_COUNT,
    },
    "pickup_medal": {"kind": "sprite", "size": (32, 32)},
    "pickup_bomb": {"kind": "sprite", "size": (32, 32)},
}

CONTACT_SHEET_NAME = "pickups_contact"

STYLE = copy.deepcopy(l3.STYLE)
STYLE["seed"] = SEED
STYLE["render"]["supersample"] = 4
STYLE["camera"]["margin"] = 1.16

STYLE["palette"].update({
    # Hero-side cyan-white power cell (from neon_style, zero red)
    "cell_cyan": neon_style.STYLE["palette"]["cyan"],
    "cell_white": neon_style.STYLE["palette"]["white"],
    "cell_teal_deep": (0.012, 0.34, 0.46, 1.0),
    # Cool ivory/bleached-bone casing + dark slate-teal biomech clamp (strictly non-red)
    "bone_light": (0.86, 0.89, 0.83, 1.0),
    "bone_mid": (0.62, 0.67, 0.64, 1.0),
    "bone_shade": (0.24, 0.32, 0.35, 1.0),
    "clamp_slate": (0.16, 0.28, 0.32, 1.0),
    # Gold medal with ruby heart inset
    "gold_bright": (1.00, 0.87, 0.25, 1.0),
    "gold_mid": (0.90, 0.62, 0.08, 1.0),
    "gold_deep": (0.44, 0.25, 0.02, 1.0),
    "ruby_bright": (1.00, 0.14, 0.24, 1.0),
    "ruby_deep": (0.40, 0.015, 0.06, 1.0),
    "ruby_glint": (1.00, 0.74, 0.80, 1.0),
    # Orange-white bomb capsule with biohazard-like vein mark
    "bomb_orange": (1.00, 0.43, 0.03, 1.0),
    "bomb_orange_hot": (1.00, 0.74, 0.18, 1.0),
    "bomb_orange_deep": (0.60, 0.17, 0.01, 1.0),
    "bomb_white": (0.96, 0.94, 0.90, 1.0),
    "bomb_white_shade": (0.64, 0.61, 0.57, 1.0),
    "bomb_mark_dark": (0.10, 0.015, 0.04, 1.0),
})

STYLE["materials"].update({
    "bone_casing": {
        "color": "bone_light",
        "accent": "bone_mid",
        "roughness": 0.26,
        "metallic": 0.06,
        "coat": 0.65,
        "coat_roughness": 0.12,
        "subsurface": 0.06,
        "noise_scale": 9.0,
        "emission": 0.22,
        "emission_color": "bone_light",
    },
    "bone_rib": {
        "color": "bone_mid",
        "accent": "bone_shade",
        "roughness": 0.30,
        "metallic": 0.12,
        "coat": 0.55,
        "coat_roughness": 0.15,
        "subsurface": 0.02,
        "noise_scale": 10.0,
        "emission": 0.08,
        "emission_color": "bone_mid",
    },
    "bone_clamp": {
        "color": "clamp_slate",
        "accent": "bone_shade",
        "roughness": 0.24,
        "metallic": 0.65,
        "coat": 0.70,
        "coat_roughness": 0.08,
        "subsurface": 0.0,
        "noise_scale": 8.0,
        "emission": 0.04,
        "emission_color": "cell_teal_deep",
    },
    "cell_cyan_calm": {
        "color": "cell_cyan",
        "accent": "cell_teal_deep",
        "roughness": 0.06,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.02,
        "subsurface": 0.15,
        "noise_scale": 6.0,
        "emission": 3.5,
        "emission_color": "cell_cyan",
    },
    "cell_cyan_flash": {
        "color": "cell_white",
        "accent": "cell_cyan",
        "roughness": 0.04,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.02,
        "subsurface": 0.10,
        "noise_scale": 5.0,
        "emission": 6.4,
        "emission_color": "cell_white",
    },
    "cell_core_white": {
        "color": "cell_white",
        "accent": "cell_cyan",
        "roughness": 0.04,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.02,
        "subsurface": 0.0,
        "noise_scale": 4.0,
        "emission": 5.6,
        "emission_color": "cell_white",
    },
    "gold_rim": {
        "color": "gold_bright",
        "accent": "gold_mid",
        "roughness": 0.14,
        "metallic": 0.88,
        "coat": 1.0,
        "coat_roughness": 0.05,
        "subsurface": 0.0,
        "noise_scale": 8.0,
        "emission": 0.44,
        "emission_color": "gold_bright",
    },
    "gold_face": {
        "color": "gold_mid",
        "accent": "gold_deep",
        "roughness": 0.18,
        "metallic": 0.82,
        "coat": 0.90,
        "coat_roughness": 0.07,
        "subsurface": 0.0,
        "noise_scale": 7.0,
        "emission": 0.24,
        "emission_color": "gold_mid",
    },
    "gold_bezel": {
        "color": "gold_deep",
        "accent": "chitin_dark",
        "roughness": 0.26,
        "metallic": 0.72,
        "coat": 0.60,
        "coat_roughness": 0.12,
        "subsurface": 0.0,
        "noise_scale": 6.0,
        "emission": 0.04,
        "emission_color": "gold_deep",
    },
    "ruby_gem": {
        "color": "ruby_bright",
        "accent": "ruby_deep",
        "roughness": 0.05,
        "metallic": 0.08,
        "coat": 1.0,
        "coat_roughness": 0.02,
        "subsurface": 0.22,
        "noise_scale": 7.5,
        "emission": 1.18,
        "emission_color": "ruby_bright",
    },
    "ruby_glint": {
        "color": "ruby_glint",
        "accent": "ruby_bright",
        "roughness": 0.04,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.02,
        "subsurface": 0.0,
        "noise_scale": 4.0,
        "emission": 3.4,
        "emission_color": "ruby_glint",
    },
    "bomb_shell_white": {
        "color": "bomb_white",
        "accent": "bomb_white_shade",
        "roughness": 0.16,
        "metallic": 0.12,
        "coat": 0.95,
        "coat_roughness": 0.05,
        "subsurface": 0.04,
        "noise_scale": 8.0,
        "emission": 0.36,
        "emission_color": "bomb_white",
    },
    "bomb_shell_orange": {
        "color": "bomb_orange",
        "accent": "bomb_orange_deep",
        "roughness": 0.12,
        "metallic": 0.08,
        "coat": 1.0,
        "coat_roughness": 0.04,
        "subsurface": 0.08,
        "noise_scale": 7.0,
        "emission": 1.38,
        "emission_color": "bomb_orange",
    },
    "bomb_core_hot": {
        "color": "bomb_orange_hot",
        "accent": "bomb_orange",
        "roughness": 0.06,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.02,
        "subsurface": 0.05,
        "noise_scale": 5.0,
        "emission": 3.8,
        "emission_color": "bomb_orange_hot",
    },
    "bomb_vein_mark": {
        "color": "bomb_mark_dark",
        "accent": "vein_purple",
        "roughness": 0.16,
        "metallic": 0.06,
        "coat": 0.90,
        "coat_roughness": 0.06,
        "subsurface": 0.02,
        "noise_scale": 10.0,
        "emission": 0.0,
        "emission_color": "vein_purple",
    },
})

OUTLINES = {
    # Cool deep teal-slate outline for capsule so zero red tint bleeds in
    "capsule": (8, 20, 28, 255),
    "pickup_medal": (22, 8, 6, 255),
    "pickup_bomb": (18, 5, 8, 255),
}

STYLE["contact_sheet"].update({
    "width": 920,
    "height": 420,
    "frame_border": (140, 82, 42, 255),
    "label_color": (252, 232, 164, 255),
    "sub_label_color": (196, 240, 248, 255),
    "scale_large": 3,
})

RENDER_CACHE = {}


def sync_l3_style():
    """Point imported helper module globals at this script's STYLE and SEED."""
    l3.STYLE = STYLE
    l3.SEED = SEED


def apply_outline_rgba(arr, rgba):
    """Apply a 1px silhouette outline with a specific RGBA color."""
    prev_rgba = STYLE["outline"]["rgba"]
    STYLE["outline"]["rgba"] = rgba
    try:
        return l3.apply_dark_outline(arr)
    finally:
        STYLE["outline"]["rgba"] = prev_rgba


def render_frame_array(name, width, height, outline_rgba, ortho_override=None, center_override=None):
    """Render the current Blender scene to an (H, W, 4) uint8 RGBA numpy array."""
    ss = STYLE["render"]["supersample"]
    scene = bpy.context.scene
    scene.render.resolution_x = width * ss
    scene.render.resolution_y = height * ss
    scene.render.resolution_percentage = 100

    if center_override is not None and ortho_override is not None:
        cx, cz = center_override
        ortho = ortho_override
    else:
        minx, maxx, minz, maxz = l3.xz_bounds(l3.geometry_objects())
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

    l3.add_lights()

    with tempfile.NamedTemporaryFile(suffix=".png", delete=False) as tf:
        tmp_path = tf.name
    try:
        scene.render.filepath = tmp_path
        bpy.ops.render.render(write_still=True)
        hi = l3.read_png_rgba(tmp_path)
    finally:
        if os.path.exists(tmp_path):
            os.remove(tmp_path)

    arr = l3.downsample_premultiplied(hi, ss)
    arr = apply_outline_rgba(arr, outline_rgba)
    return arr


def cylinder(name, loc, radius, depth, direction, material, vertices=24):
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=vertices, radius=radius, depth=depth, location=loc
    )
    obj = bpy.context.object
    obj.name = name
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = Vector(direction).normalized().to_track_quat("Z", "Y")
    l3.use_mat(obj, material)
    l3.smooth(obj)
    return obj


# ---------------------------------------------------------------------------
# Pickup Builders (all orthographic side view facing +X)
# ---------------------------------------------------------------------------

def _populate_capsule_scene(flash):
    """Build one frame of the glowing cyan-white power cell in a bony casing."""
    sync_l3_style()
    l3.reset_scene()

    # Keep world and lights cool-neutral for the capsule so no red tint washes onto the bone
    scene = bpy.context.scene
    if scene.world and scene.world.use_nodes:
        bg = scene.world.node_tree.nodes.get("Background")
        if bg:
            bg.inputs["Color"].default_value = (0.01, 0.03, 0.04, 1.0)
            bg.inputs["Strength"].default_value = 0.35

    core_mat = "cell_cyan_flash" if flash else "cell_cyan_calm"
    inner_mat = "cell_core_white"

    # Central glowing cyan-white power cell cylinder (horizontal along X)
    cylinder("cap_core_outer", (0.0, 0.0, 0.0), 0.56, 1.32, (1.0, 0.0, 0.0), core_mat, vertices=24)
    l3.blob(
        "cap_core_bulb",
        (0.0, -0.18, 0.0),
        (0.58 if flash else 0.44, 0.44, 0.45 if flash else 0.36),
        inner_mat,
        seed=1.0,
        wobble=0.02,
        subdivisions=3,
    )

    # Bony end caps on left (-X) and right (+X), slightly directional nose on +X
    l3.blob("cap_bone_left", (-0.82, 0.0, 0.0), (0.50, 0.62, 0.68), "bone_casing", seed=2.1, wobble=0.04, subdivisions=3)
    l3.blob("cap_bone_right", (0.86, 0.0, 0.0), (0.56, 0.62, 0.66), "bone_casing", seed=3.4, wobble=0.04, subdivisions=3)

    # Bony clamping rib rings + cool slate biomech collars framing the exposed cell chamber
    l3.torus_ring("cap_rib_left", (-0.54, 0.0, 0.0), 0.62, 0.14, (1.0, 0.0, 0.0), "bone_rib", major_seg=24, minor_seg=10)
    l3.torus_ring("cap_rib_right", (0.54, 0.0, 0.0), 0.62, 0.14, (1.0, 0.0, 0.0), "bone_rib", major_seg=24, minor_seg=10)
    l3.torus_ring("cap_clamp_left", (-0.68, 0.0, 0.0), 0.58, 0.07, (1.0, 0.0, 0.0), "bone_clamp", major_seg=20, minor_seg=8)
    l3.torus_ring("cap_clamp_right", (0.68, 0.0, 0.0), 0.58, 0.07, (1.0, 0.0, 0.0), "bone_clamp", major_seg=20, minor_seg=8)

    # Top and bottom bony clasp struts bridging the end caps (classic Gradius capsule frame)
    l3.tube("cap_strut_top", [(-0.78, -0.10, 0.62), (0.0, -0.12, 0.72), (0.78, -0.10, 0.62)], 0.11, "bone_casing")
    l3.tube("cap_strut_bot", [(-0.78, -0.10, -0.62), (0.0, -0.12, -0.72), (0.78, -0.10, -0.62)], 0.11, "bone_casing")

    # Small bone knuckle tabs at top/bottom center to reinforce pickup silhouette
    l3.blob("cap_tab_top", (0.0, -0.05, 0.78), (0.24, 0.18, 0.16), "bone_rib", seed=4.0, wobble=0.03, subdivisions=2)
    l3.blob("cap_tab_bot", (0.0, -0.05, -0.78), (0.24, 0.18, 0.16), "bone_rib", seed=5.0, wobble=0.03, subdivisions=2)

    # Blink-frame energy pulse nodes at the 4 diagonal corners around the chamber
    if flash:
        spark_coords = [
            (-0.46, -0.52, 0.44),
            (0.46, -0.52, 0.44),
            (-0.46, -0.52, -0.44),
            (0.46, -0.52, -0.44),
        ]
        for idx, (sx, sy, sz) in enumerate(spark_coords):
            l3.blob(f"cap_spark_{idx}", (sx, sy, sz), (0.14, 0.12, 0.14), inner_mat, wobble=0.0, subdivisions=2)


def build_capsule():
    """44x22 two-frame blink strip (22x22 per frame): cyan-white cell in bony casing."""
    fw, fh = CAPSULE_FRAME_SIZE
    frames = []
    # Fixed camera framing across both frames so the capsule never jitters when blinking
    for flash in (False, True):
        _populate_capsule_scene(flash)
        arr = render_frame_array(
            f"capsule_f{int(flash)}",
            fw,
            fh,
            OUTLINES["capsule"],
            ortho_override=CAPSULE_FIXED_ORTHO,
            center_override=CAPSULE_FIXED_CENTER,
        )
        frames.append(arr)

    strip = np.concatenate(frames, axis=1)
    out_path = os.path.join(OUT_DIR, "capsule.png")
    l3.write_png(out_path, strip)
    RENDER_CACHE["capsule"] = strip
    print(f"level5 rendered capsule ({strip.shape[1]}x{strip.shape[0]}, 2 frames) -> {out_path}", flush=True)
    return strip


def build_pickup_medal():
    """32x32 gleaming gold medal with a faceted ruby heart inset."""
    sync_l3_style()
    l3.reset_scene()

    # Main gold medallion disc facing the camera (-Y)
    cylinder("medal_disc", (0.0, 0.0, 0.0), 1.18, 0.36, (0.0, 1.0, 0.0), "gold_face", vertices=32)
    # Raised outer gold rim torus
    l3.torus_ring("medal_outer_rim", (0.0, -0.10, 0.0), 1.14, 0.19, (0.0, 1.0, 0.0), "gold_rim", major_seg=32, minor_seg=12)
    # Recessed dark-gold bezel ring framing the ruby heart
    l3.torus_ring("medal_inner_bezel", (0.0, -0.18, -0.02), 0.72, 0.09, (0.0, 1.0, 0.0), "gold_bezel", major_seg=28, minor_seg=10)

    # Top medal bail/ring + subtle side crest notches (reads immediately as a medal)
    l3.torus_ring("medal_bail", (0.0, 0.0, 1.32), 0.24, 0.09, (0.0, 1.0, 0.0), "gold_rim", major_seg=20, minor_seg=10)
    for idx, (nx, nz) in enumerate(((-1.26, 0.0), (1.26, 0.0), (0.0, -1.26))):
        l3.blob(f"medal_crest_{idx}", (nx, -0.04, nz), (0.16, 0.16, 0.16), "gold_rim", wobble=0.0, subdivisions=2)

    # Decorative gold studs around the rim at 45-degree diagonals
    for idx in range(4):
        ang = math.radians(45.0 + idx * 90.0)
        sx = math.cos(ang) * 0.94
        sz = math.sin(ang) * 0.94
        l3.blob(f"medal_stud_{idx}", (sx, -0.22, sz), (0.09, 0.09, 0.09), "gold_rim", wobble=0.0, subdivisions=2)

    # Sculpted ruby heart inset centered on the front (-Y) face:
    # Two upper lobes + tapered lower point + central bridge
    l3.blob("ruby_lobe_l", (-0.24, -0.26, 0.20), (0.31, 0.22, 0.30), "ruby_gem", wobble=0.0, subdivisions=3)
    l3.blob("ruby_lobe_r", (0.24, -0.26, 0.20), (0.31, 0.22, 0.30), "ruby_gem", wobble=0.0, subdivisions=3)
    l3.blob("ruby_center", (0.0, -0.28, 0.04), (0.38, 0.23, 0.30), "ruby_gem", wobble=0.0, subdivisions=3)
    l3.spike("ruby_tip", (0.0, -0.26, -0.28), 0.42, 0.04, 0.56, (0.0, 0.0, -1.0), "ruby_gem", vertices=16)

    # Specular ruby glint on upper-left heart lobe
    l3.blob("ruby_spec", (-0.28, -0.46, 0.28), (0.11, 0.08, 0.09), "ruby_glint", wobble=0.0, subdivisions=2)

    w, h = ASSETS["pickup_medal"]["size"]
    arr = render_frame_array("pickup_medal", w, h, OUTLINES["pickup_medal"])
    out_path = os.path.join(OUT_DIR, "pickup_medal.png")
    l3.write_png(out_path, arr)
    RENDER_CACHE["pickup_medal"] = arr
    print(f"level5 rendered pickup_medal ({arr.shape[1]}x{arr.shape[0]}) -> {out_path}", flush=True)
    return arr


def build_pickup_bomb():
    """32x32 orange-white bomb capsule with a biohazard-like vein mark."""
    sync_l3_style()
    l3.reset_scene()

    # Main rounded bomb canister body (bright orange core)
    l3.blob("bomb_body", (0.0, 0.0, -0.04), (1.14, 0.96, 1.06), "bomb_shell_orange", seed=12.0, wobble=0.02, subdivisions=4)

    # Crisp white armored shell bands / end-caps
    l3.torus_ring("bomb_band_left", (-0.76, 0.0, -0.04), 0.78, 0.22, (1.0, 0.0, 0.0), "bomb_shell_white", major_seg=24, minor_seg=12)
    l3.torus_ring("bomb_band_right", (0.76, 0.0, -0.04), 0.78, 0.22, (1.0, 0.0, 0.0), "bomb_shell_white", major_seg=24, minor_seg=12)
    l3.blob("bomb_cap_left", (-0.98, 0.0, -0.04), (0.28, 0.56, 0.60), "bomb_shell_white", wobble=0.0, subdivisions=3)
    l3.blob("bomb_cap_right", (1.00, 0.0, -0.04), (0.30, 0.56, 0.60), "bomb_shell_white", wobble=0.0, subdivisions=3)

    # Top armed fuse / detonator collar + hot glowing orange-white primer orb
    cylinder("bomb_collar", (0.0, 0.0, 1.04), 0.34, 0.26, (0.0, 0.0, 1.0), "bomb_shell_white", vertices=20)
    l3.blob("bomb_primer", (0.0, -0.04, 1.24), (0.22, 0.20, 0.20), "bomb_core_hot", wobble=0.02, subdivisions=3)

    # Biohazard-like vein mark on the front (-Y) face:
    # 3 curved dark-vein trefoil arcs at 90, 210, 330 degrees + central dark ring + hot core
    front_y = -0.98
    cz = -0.06
    l3.torus_ring("bio_center_ring", (0.0, front_y, cz), 0.20, 0.075, (0.0, 1.0, 0.0), "bomb_vein_mark", major_seg=20, minor_seg=8)
    l3.blob("bio_center_dot", (0.0, front_y - 0.04, cz), (0.11, 0.08, 0.11), "bomb_core_hot", wobble=0.0, subdivisions=2)

    for lobe_idx in range(3):
        base_ang = math.radians(90.0 + lobe_idx * 120.0)
        lcx = math.cos(base_ang) * 0.34
        lcz = cz + math.sin(base_ang) * 0.34
        arc_pts = []
        for step in range(7):
            a = base_ang - math.radians(115.0) + math.radians(230.0) * (step / 6.0)
            px = lcx + math.cos(a) * 0.30
            pz = lcz + math.sin(a) * 0.30
            py = front_y + 0.08 * (px * px + (pz - cz) * (pz - cz))
            arc_pts.append((px, py, pz))
        l3.tube(f"bio_vein_lobe_{lobe_idx}", arc_pts, 0.085, "bomb_vein_mark", cyclic=False)

    w, h = ASSETS["pickup_bomb"]["size"]
    arr = render_frame_array("pickup_bomb", w, h, OUTLINES["pickup_bomb"])
    out_path = os.path.join(OUT_DIR, "pickup_bomb.png")
    l3.write_png(out_path, arr)
    RENDER_CACHE["pickup_bomb"] = arr
    print(f"level5 rendered pickup_bomb ({arr.shape[1]}x{arr.shape[0]}) -> {out_path}", flush=True)
    return arr


# ---------------------------------------------------------------------------
# Contact sheet over a real Level 5 background crop (1x and 3x)
# ---------------------------------------------------------------------------

def _load_image_rgba_fast(path):
    """Load an image via Blender's C loader into a top-down (H, W, 4) uint8 numpy array."""
    img = bpy.data.images.load(path, check_existing=False)
    try:
        w, h = img.size[0], img.size[1]
        buf = np.empty(w * h * 4, dtype=np.float32)
        img.pixels.foreach_get(buf)
        arr = np.round(np.clip(buf.reshape((h, w, 4)), 0.0, 1.0) * 255.0).astype(np.uint8)
        return np.ascontiguousarray(arr[::-1])
    finally:
        bpy.data.images.remove(img)


def _load_level5_bg_crop(w, h):
    """Return a (h, w, 4) uint8 RGBA crop of the Level 5 biomech/bone-gate background."""
    sky_path = os.path.join(TRACK_BG_DIR, "sky.png")
    mid_path = os.path.join(TRACK_BG_DIR, "mid.png")
    if os.path.isfile(sky_path):
        sky = _load_image_rgba_fast(sky_path)
        sh, sw = sky.shape[:2]
        y0 = max(0, (sh - h) // 2)
        x0 = max(0, (sw - w) // 2)
        crop = sky[y0:y0 + h, x0:x0 + w].copy()
        crop[:, :, 3] = 255
        if os.path.isfile(mid_path):
            mid = _load_image_rgba_fast(mid_path)
            mh, mw = mid.shape[:2]
            my0 = max(0, (mh - h) // 2)
            mx0 = max(0, (mw - w) // 2)
            mid_crop = mid[my0:my0 + h, mx0:mx0 + w]
            l3.alpha_blit(crop, mid_crop, 0, 0, scale=1)
        return crop

    # Fallback dark biomech-blood backdrop if track folder is absent
    canvas = np.zeros((h, w, 4), dtype=np.uint8)
    canvas[:, :] = (38, 14, 16, 255)
    return canvas


def build_contact_sheet():
    cs = STYLE["contact_sheet"]
    w, h = cs["width"], cs["height"]
    bg_crop = _load_level5_bg_crop(w, h)
    canvas = bg_crop.copy()

    # Subtle dark header bar so title text is crisp over the Level 5 background
    header_bar = np.zeros((46, w, 4), dtype=np.uint8)
    header_bar[:, :] = (14, 8, 10, 215)
    l3.alpha_blit(canvas, header_bar, 0, 0, scale=1)
    l3.draw_text(canvas, 24, 16, "LEVEL 5 PICKUPS - 1X AND 3X ON L5 BG", cs["label_color"], scale=2)

    order = ("capsule", "pickup_medal", "pickup_bomb")
    col_w = (w - 48) // 3
    scale_big = cs["scale_large"]

    for idx, key in enumerate(order):
        sprite = RENDER_CACHE[key]
        sh, sw = sprite.shape[:2]
        x0 = 24 + idx * col_w
        panel_w = col_w - 16
        panel_y0, panel_y1 = 60, h - 22

        # Thin border around each Level 5 background crop panel
        canvas[panel_y0:panel_y0 + 2, x0:x0 + panel_w] = cs["frame_border"]
        canvas[panel_y1 - 2:panel_y1, x0:x0 + panel_w] = cs["frame_border"]
        canvas[panel_y0:panel_y1, x0:x0 + 2] = cs["frame_border"]
        canvas[panel_y0:panel_y1, x0 + panel_w - 2:x0 + panel_w] = cs["frame_border"]

        # Semi-transparent label strip at top of panel
        lbl_bg = np.zeros((24, panel_w - 4, 4), dtype=np.uint8)
        lbl_bg[:, :] = (14, 8, 10, 195)
        l3.alpha_blit(canvas, lbl_bg, x0 + 2, panel_y0 + 2, scale=1)

        short_name = key.replace("pickup_", "").replace("_", " ").upper()
        l3.draw_text(canvas, x0 + 10, panel_y0 + 10, f"{short_name} {sw}X{sh}", cs["label_color"], scale=1)

        # 3x preview centered in upper region over the real Level 5 background crop
        bw, bh = sw * scale_big, sh * scale_big
        bx = x0 + (panel_w - bw) // 2
        by = panel_y0 + 44 + (168 - bh) // 2
        l3.alpha_blit(canvas, sprite, bx, by, scale=scale_big)
        l3.draw_text(canvas, x0 + 10, panel_y0 + 220, "3X", cs["sub_label_color"], scale=1)

        # Divider line between 3x and 1x regions
        div_y = panel_y0 + 236
        canvas[div_y:div_y + 1, x0 + 10:x0 + panel_w - 10] = cs["frame_border"]

        # 1x native preview centered in lower region over the Level 5 background crop
        ox = x0 + (panel_w - sw) // 2
        oy = div_y + ((panel_y1 - div_y) - sh) // 2
        l3.alpha_blit(canvas, sprite, ox, oy, scale=1)
        l3.draw_text(canvas, x0 + 10, div_y + 8, "1X", cs["sub_label_color"], scale=1)

    out_path = os.path.join(OUT_DIR, CONTACT_SHEET_NAME + ".png")
    l3.write_png(out_path, canvas)
    print(f"level5 rendered {CONTACT_SHEET_NAME} ({w}x{h}) -> {out_path}", flush=True)
    return canvas


BUILDERS = {
    "capsule": build_capsule,
    "pickup_medal": build_pickup_medal,
    "pickup_bomb": build_pickup_bomb,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    for name, fn in BUILDERS.items():
        fn()
    build_contact_sheet()


if __name__ == "__main__":
    main()
