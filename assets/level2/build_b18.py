"""Procedural Level 2 hard-surface pixel pickup_bomb (32x32) and contact sheet.

Builds:
  - assets/level2/pickup_bomb.png (32x32, facing +X): chunky hard-surface pixel
    round red-orange screen-clear bomb with a lit fuse spark and bold blast glyph.
  - assets/level2/b18_contact.png (768x384): side-by-side contact sheet showing
    Level 1 (neon synthwave) and Level 2 (hard-surface pixel) at 4x and 1x scales.

Imports helpers from assets/level2/build.py (and its hardsurface_pixel module)
without modifying them.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level2/build_b18.py
"""
import importlib.util
import math
import os
import time

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
L1_BOMB_PATH = os.path.join(REPO_ROOT, "assets", "level1", "extras", "pickup_bomb.png")


def _load_level2_build():
    """Load assets/level2/build.py under a non-colliding module name."""
    path = os.path.join(HERE, "build.py")
    spec = importlib.util.spec_from_file_location("level2_build", path)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


level2_build = _load_level2_build()
hs = level2_build.hs

OUT_DIR = os.environ.get("LEVEL2_OUT", HERE)
level2_build.OUT_DIR = OUT_DIR
hs.OUT_DIR = OUT_DIR

SEED = 2801
ASSET_NAME = "pickup_bomb"
ASSET_SIZE = (32, 32)
BOMB_PIXEL_SCALE = 0.5  # 16x16 upscaled 2x to 32x32 matching pickup_medal

CONTACT_NAME = "b18_contact"
CONTACT_SIZE = (768, 384)
CONTACT_ZOOM = 4

# Local bomb materials (does not mutate shared palette files)
EXTRA_MATERIALS = {
    "bomb_outline": {"rgb": (0.20, 0.03, 0.02), "metallic": 0.65, "roughness": 0.40, "emission": 0.12},
    "bomb_body": {"rgb": (0.94, 0.20, 0.04), "metallic": 0.55, "roughness": 0.28, "emission": 0.95},
    "bomb_face": {"rgb": (0.52, 0.07, 0.02), "metallic": 0.60, "roughness": 0.34, "emission": 0.35},
    "bomb_orange": {"rgb": (1.00, 0.46, 0.05), "metallic": 0.25, "roughness": 0.20, "emission": 2.10},
    "spark_yellow": {"rgb": (1.00, 0.88, 0.20), "metallic": 0.10, "roughness": 0.16, "emission": 3.00},
    "spark_hot": {"rgb": (1.00, 0.98, 0.86), "metallic": 0.05, "roughness": 0.12, "emission": 4.60},
    "fuse_metal": {"rgb": (0.48, 0.52, 0.58), "metallic": 0.80, "roughness": 0.30, "emission": 0.25},
    "fuse_cord": {"rgb": (0.86, 0.56, 0.20), "metallic": 0.20, "roughness": 0.45, "emission": 0.85},
}

# Geometry constants
BODY_CX = -0.18
BODY_CZ = -0.26
OUTLINE_RADIUS = 1.24
BODY_RADIUS = 1.08
FACE_RADIUS = 0.82
BLAST_MAJOR_R = 0.68
BLAST_MINOR_R = 0.44
BLAST_VALLEY_R = 0.22
BLAST_CORE_R = 0.24
COLLAR_ANGLE = 0.88
SPARK_CX = 0.92
SPARK_CZ = 1.04
SPARK_OUTER_R = 0.48
SPARK_INNER_R = 0.17
SPARK_CORE_R = 0.18


def _extra_material(slot):
    name = "b18_" + slot
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    spec = EXTRA_MATERIALS[slot]
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    rgb = spec["rgb"]
    bsdf.inputs["Base Color"].default_value = (*rgb, 1.0)
    bsdf.inputs["Metallic"].default_value = spec["metallic"]
    bsdf.inputs["Roughness"].default_value = spec["roughness"]
    if spec["emission"]:
        bsdf.inputs["Emission Color"].default_value = (*rgb, 1.0)
        bsdf.inputs["Emission Strength"].default_value = spec["emission"]
    return mat


def _set_extra_mat(obj, slot):
    mat = _extra_material(slot)
    obj.data.materials.clear()
    obj.data.materials.append(mat)
    return obj


def _arc_points(cx, cz, rx, rz, ang_start, ang_end, steps=12):
    return [
        (
            cx + math.cos(ang_start + (ang_end - ang_start) * i / (steps - 1)) * rx,
            cz + math.sin(ang_start + (ang_end - ang_start) * i / (steps - 1)) * rz,
        )
        for i in range(steps)
    ]


def _blast_points(cx, cz, major_r, minor_r, valley_r, rays=8):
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


def load_png_rgba(path):
    """Load a PNG as a float32 (H, W, 4) array in [0, 1] via Blender."""
    img = bpy.data.images.load(path, check_existing=False)
    arr = np.empty(len(img.pixels), dtype=np.float32)
    img.pixels.foreach_get(arr)
    arr = arr.reshape((img.size[1], img.size[0], 4)).copy()
    bpy.data.images.remove(img)
    return arr


def build_pickup_bomb():
    """32x32 hard-surface pixel red-orange bomb with lit fuse spark and blast glyph."""
    hs.reset_scene()

    cx, cz = BODY_CX, BODY_CZ

    # 1. Dark crimson outer outline disc for silhouette separation against space
    outer_disc = hs.cylinder(
        "bomb_outline", (cx, 0.14, cz), OUTLINE_RADIUS, 0.36, "outline", "Y", 24, 0.03
    )
    _set_extra_mat(outer_disc, "bomb_outline")

    # 2. Raised armored red-orange bomb body
    body_disc = hs.cylinder(
        "bomb_body", (cx, -0.02, cz), BODY_RADIUS, 0.38, "enemy", "Y", 24, 0.04
    )
    _set_extra_mat(body_disc, "bomb_body")

    # 3. Recessed darker crimson inner face so the blast glyph pops cleanly
    face_disc = hs.cylinder(
        "bomb_face", (cx, -0.20, cz), FACE_RADIUS, 0.20, "dark", "Y", 20, 0.02
    )
    _set_extra_mat(face_disc, "bomb_face")

    # 4. Upper-left specular gleam arc on the bomb casing
    gleam_outer = _arc_points(cx, cz, BODY_RADIUS * 0.96, BODY_RADIUS * 0.96, 2.02, 2.78, steps=10)
    gleam_inner = _arc_points(cx, cz, BODY_RADIUS * 0.78, BODY_RADIUS * 0.78, 2.78, 2.02, steps=10)
    gleam = hs.prism("bomb_gleam", gleam_outer + gleam_inner, 0.18, -0.34, "hot", 0.01)
    _set_extra_mat(gleam, "bomb_orange")

    # 5. Bold 8-ray blast glyph centered on the bomb face
    blast_verts = _blast_points(cx, cz, BLAST_MAJOR_R, BLAST_MINOR_R, BLAST_VALLEY_R, rays=8)
    blast_obj = hs.prism("bomb_blast", blast_verts, 0.24, -0.36, "hot", 0.02)
    _set_extra_mat(blast_obj, "spark_yellow")

    blast_core = hs.cylinder(
        "bomb_blast_core", (cx, -0.46, cz), BLAST_CORE_R, 0.14, "hot", "Y", 12, 0.01
    )
    _set_extra_mat(blast_core, "spark_hot")

    # 6. Heavy metallic fuse collar mounted on the upper-right (+X, +Z)
    dx, dz = math.cos(COLLAR_ANGLE), math.sin(COLLAR_ANGLE)
    collar_x = cx + dx * (BODY_RADIUS + 0.10)
    collar_z = cz + dz * (BODY_RADIUS + 0.10)
    collar = hs.box(
        "bomb_collar",
        (collar_x, -0.06, collar_z),
        (0.34, 0.44, 0.56),
        "steel",
        rot=(0.0, -COLLAR_ANGLE, 0.0),
        bevel=0.03,
    )
    _set_extra_mat(collar, "fuse_metal")

    # 7. Curved segmented fuse cord extending up and right to the spark
    fuse_seg1 = hs.box(
        "bomb_fuse_1",
        (collar_x + 0.16, -0.10, collar_z + 0.24),
        (0.38, 0.22, 0.20),
        "accent",
        rot=(0.0, -1.05, 0.0),
        bevel=0.02,
    )
    _set_extra_mat(fuse_seg1, "fuse_cord")

    fuse_seg2 = hs.box(
        "bomb_fuse_2",
        (SPARK_CX - 0.18, -0.10, SPARK_CZ - 0.04),
        (0.42, 0.22, 0.20),
        "accent",
        rot=(0.0, -0.22, 0.0),
        bevel=0.02,
    )
    _set_extra_mat(fuse_seg2, "fuse_cord")

    # 8. Bright lit starburst spark at the fuse tip
    spark_outer = hs.prism(
        "bomb_spark_outer",
        _star_points(SPARK_CX, SPARK_CZ, SPARK_OUTER_R, SPARK_INNER_R, points=6),
        0.22,
        -0.28,
        "hot",
        0.01,
    )
    _set_extra_mat(spark_outer, "bomb_orange")

    spark_inner = hs.prism(
        "bomb_spark_inner",
        _star_points(SPARK_CX, SPARK_CZ, SPARK_OUTER_R * 0.72, SPARK_INNER_R * 0.80, points=6),
        0.20,
        -0.38,
        "hot",
        0.01,
    )
    _set_extra_mat(spark_inner, "spark_yellow")

    spark_core = hs.sphere(
        "bomb_spark_core",
        (SPARK_CX, -0.46, SPARK_CZ),
        (SPARK_CORE_R, 0.14, SPARK_CORE_R),
        "hot",
        10,
        6,
    )
    _set_extra_mat(spark_core, "spark_hot")

    width, height = ASSET_SIZE
    bpy.context.view_layer.update()
    hs.ortho_side_camera(width, height)
    hs.add_lights(hs.object_bounds_center())

    prev_scale = hs.STYLE["render"]["pixel_scale"]
    hs.STYLE["render"]["pixel_scale"] = BOMB_PIXEL_SCALE
    try:
        arr = hs.render_scene(width, height)
    finally:
        hs.STYLE["render"]["pixel_scale"] = prev_scale

    level2_build.finish_asset(ASSET_NAME, arr)
    return arr


def build_b18_contact(level2_arr):
    """Side-by-side contact sheet comparing Level 1 neon and Level 2 pixel bombs at 4x and 1x."""
    if not os.path.isfile(L1_BOMB_PATH):
        raise FileNotFoundError("missing Level 1 bomb PNG for contact sheet: " + L1_BOMB_PATH)
    level1_arr = load_png_rgba(L1_BOMB_PATH)

    cw, ch = CONTACT_SIZE
    canvas = np.zeros((ch, cw, 4), dtype=np.float32)
    bg_rgb = hs.color("sheet")
    canvas[:, :, 0] = bg_rgb[0]
    canvas[:, :, 1] = bg_rgb[1]
    canvas[:, :, 2] = bg_rgb[2]
    canvas[:, :, 3] = 1.0
    for y in range(0, ch, 16):
        canvas[y : y + 1, :, :3] *= 0.80

    # Two side-by-side dark review panels (Left = Level 1 neon, Right = Level 2 pixel)
    panel_w, panel_h = 348, 336
    left_x, right_x, panel_y = 24, 396, 24
    hs.fill_rect(canvas, left_x, panel_y, panel_w, panel_h, (0.04, 0.03, 0.08, 0.92))
    hs.fill_rect(canvas, right_x, panel_y, panel_w, panel_h, (0.07, 0.08, 0.11, 0.92))

    # Top accent stripes identifying each style panel
    hs.fill_rect(canvas, left_x, panel_y + panel_h - 6, panel_w, 6, (0.0, 0.92, 1.0, 1.0))
    hs.fill_rect(canvas, right_x, panel_y + panel_h - 6, panel_w, 6, (0.94, 0.24, 0.06, 1.0))

    # Center vertical divider
    hs.fill_rect(canvas, cw // 2 - 2, panel_y, 4, panel_h, (0.25, 0.28, 0.36, 0.90))

    sw, sh = ASSET_SIZE
    zw, zh = sw * CONTACT_ZOOM, sh * CONTACT_ZOOM

    for px, sprite_arr in ((left_x, level1_arr), (right_x, level2_arr)):
        # 4x zoomed on top, 1x native below
        hs.paste(canvas, hs.resize_nearest(sprite_arr, zw, zh), px + (panel_w - zw) // 2, 164)
        hs.paste(canvas, sprite_arr, px + (panel_w - sw) // 2, 74)

    level2_build.finish_asset(CONTACT_NAME, canvas)
    return canvas


def main():
    t0 = time.monotonic()
    os.makedirs(OUT_DIR, exist_ok=True)
    print("level2 building", ASSET_NAME, flush=True)
    level2_arr = build_pickup_bomb()
    print("level2 building", CONTACT_NAME, flush=True)
    build_b18_contact(level2_arr)
    elapsed = time.monotonic() - t0
    print(f"level2 b18 complete in {elapsed:.2f}s", flush=True)


if __name__ == "__main__":
    main()
