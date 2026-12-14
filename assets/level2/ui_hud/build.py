"""Procedural level 2 Iron Lattice HUD assets.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level2/ui_hud/build.py

The meshes are rendered with the same hard-surface pixel pipeline as the level
2 ships, then nearest-neighbour upscaled into crisp pixel blocks (4x, or 2x
for the tiny life icon).
"""
import os
import sys
import time

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
HS_DIR = os.path.abspath(os.path.join(HERE, "..", "..", "auditions", "hardsurface_pixel"))
if HS_DIR not in sys.path:
    sys.path.insert(0, HS_DIR)
import build as hs  # noqa: E402

OUT_DIR = os.environ.get("LEVEL2_UI_HUD_OUT", HERE)
hs.OUT_DIR = OUT_DIR
RENDER_ENGINE = "BLENDER_EEVEE_NEXT"
CAMERA_TYPE = "ORTHO"

# Every adjustable colour, opacity, radius and layout number lives here.  World
# units are screen units: x is horizontal, z is vertical, y is depth toward the
# orthographic side camera.
HUD = {
    "panel_alpha": 0.74,
    "inset_alpha": 0.88,
    "shadow_alpha": 0.58,
    "world_widths": {
        "hud_frame": 20.0,
        "hud_power_bar": 12.0,
        "hud_power_slot_lit": 2.0,
        "hud_life_icon": 2.0,
        "hud_boss_bar_frame": 21.333333,
        "hud_boss_bar_fill": 2.0,
    },
    "rivet_radius": 0.040,
    "rivet_depth": 0.070,
    "micro_light": 0.065,
    "slot_count": 6,
    "boss_segments": 16,
}

ASSETS = {
    "hud_frame": (1920, 1080),
    "hud_power_bar": (768, 64),
    "hud_power_slot_lit": (128, 64),
    "hud_life_icon": (32, 32),
    "hud_boss_bar_frame": (1024, 48),
    "hud_boss_bar_fill": (64, 32),
    "contact_sheet": (1600, 900),
}

IMAGE_CACHE = {}
ALPHA_MATERIALS = {}


def rgba(name, alpha=1.0):
    return (*hs.color(name), alpha)


MATERIAL_ALIASES = {
    "steel_dark": "dark",
    "steel_light": "light",
    "warm": "accent",
    "warm_hot": "hot",
}


def alpha_material(slot, alpha, emission=0.0):
    """Cached translucent variant of one hard-surface material."""
    slot = MATERIAL_ALIASES.get(slot, slot)
    key = (slot, round(alpha, 3), round(emission, 3))
    if key in ALPHA_MATERIALS:
        return ALPHA_MATERIALS[key]
    spec = hs.STYLE["materials"][slot]
    base = hs.color(spec["color"])
    mat = bpy.data.materials.new("l2hud_%s_%s" % (slot, key[1]))
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*base, 1.0)
    bsdf.inputs["Metallic"].default_value = spec.get("metallic", 0.0)
    bsdf.inputs["Roughness"].default_value = spec.get("roughness", 0.4)
    bsdf.inputs["Alpha"].default_value = alpha
    strength = emission or spec.get("emission", 0.0)
    if strength:
        bsdf.inputs["Emission Color"].default_value = (*base, 1.0)
        bsdf.inputs["Emission Strength"].default_value = strength
    mat.surface_render_method = "BLENDED"
    ALPHA_MATERIALS[key] = mat
    return mat


def finish_with_material(obj, mat, bevel=0.0):
    obj.data.materials.append(mat)
    if bevel > 0.0:
        mod = obj.modifiers.new("pixel_edge_bevel", "BEVEL")
        mod.width = bevel
        mod.segments = hs.STYLE["shading"]["bevel_segments"]
        mod.limit_method = "ANGLE"
    return obj


def plate(name, points_xz, depth, y, mat, bevel=0.025):
    """Flat-front polygon prism in the camera-facing XZ plane."""
    n = len(points_xz)
    verts = [(x, y - depth * 0.5, z) for x, z in points_xz]
    verts += [(x, y + depth * 0.5, z) for x, z in points_xz]
    faces = [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))]
    for i in range(n):
        j = (i + 1) % n
        faces.append((i, j, n + j, n + i))
    mesh = bpy.data.meshes.new(name + "_mesh")
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return finish_with_material(obj, mat, bevel)


def panel_box(name, loc, dims, slot="steel", rot_y=0.0, bevel=0.02):
    return hs.box(name, loc, dims, slot, rot=(0.0, rot_y, 0.0), bevel=bevel)


def alpha_box(name, loc, dims, slot, alpha, rot_y=0.0, bevel=0.02, emission=0.0):
    obj = hs.box(name, loc, dims, "steel", rot=(0.0, rot_y, 0.0), bevel=bevel)
    obj.data.materials.clear()
    obj.data.materials.append(alpha_material(slot, alpha, emission))
    return obj


def rivet(name, x, z, y=-0.22, scale=1.0, slot="light"):
    return hs.cylinder(
        name,
        (x, y, z),
        HUD["rivet_radius"] * scale,
        HUD["rivet_depth"],
        slot,
        "Y",
        8,
        0.006,
    )


def indicator(name, x, z, slot="accent", scale=1.0, y=-0.25):
    s = HUD["micro_light"] * scale
    return panel_box(name, (x, y, z), (s, 0.055, s), slot, bevel=0.006)


def warning_stripes(prefix, x0, z0, count, step=0.17, size=(0.12, 0.055, 0.32), angle=-0.55):
    """Clamped amber/black hazard stripe run in the screen plane."""
    for i in range(count):
        slot = "accent" if i % 2 == 0 else "outline"
        panel_box(
            prefix + "_stripe",
            (x0 + i * step, -0.24, z0),
            size,
            slot,
            rot_y=angle,
            bevel=0.004,
        )


def slot_outline(cx, width, height, slant, zc=0.0):
    hw = width * 0.5
    hh = height * 0.5
    return [
        (cx - hw + slant, zc - hh),
        (cx + hw, zc - hh),
        (cx + hw - slant, zc + hh),
        (cx - hw, zc + hh),
    ]


def rect(x0, z0, x1, z1):
    return [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]


def mirrored(poly, sx=1.0, sz=1.0):
    return [(x * sx, z * sz) for x, z in poly]


def render_ui(name):
    width, height = ASSETS[name]
    bpy.context.view_layer.update()
    cam, _center = hs.ortho_side_camera(width, height, (0.0, 0.0), HUD["world_widths"][name])
    if cam.data.type != CAMERA_TYPE:
        raise RuntimeError(name + " camera must be " + CAMERA_TYPE)
    hs.add_lights((0.0, 0.0))
    arr = hs.render_scene(width, height)
    os.makedirs(OUT_DIR, exist_ok=True)
    path = os.path.join(OUT_DIR, name + ".png")
    hs.write_png(path, arr)
    IMAGE_CACHE[name] = arr
    print("level2 ui_hud rendered", name, width, height, flush=True)
    return arr


def build_hud_frame():
    hs.reset_scene()
    panel = alpha_material("gunmetal", HUD["panel_alpha"])
    inset = alpha_material("outline", HUD["inset_alpha"])
    shadow = alpha_material("steel_dark", HUD["shadow_alpha"])

    # Long armoured header/footer plates.  Their sloped inner edges echo the
    # level's lattice girders while leaving the whole playfield transparent.
    plate("top_armour", [(-9.90, 4.58), (9.90, 4.58), (9.98, 5.62), (-9.98, 5.62)], 0.16, 0.10, panel, 0.035)
    plate("bottom_armour", [(-9.98, -5.62), (9.98, -5.62), (9.90, -4.53), (-9.90, -4.53)], 0.16, 0.10, panel, 0.035)
    plate("top_inner_shadow", [(-9.72, 4.55), (9.72, 4.55), (9.58, 4.76), (-9.58, 4.76)], 0.10, -0.02, shadow, 0.012)
    plate("bottom_inner_shadow", [(-9.58, -4.70), (9.58, -4.70), (9.72, -4.50), (-9.72, -4.50)], 0.10, -0.02, shadow, 0.012)

    # Heavy rectangular lips and segmented panel seams.
    for z in (4.58, 5.54, -4.53, -5.54):
        panel_box("frame_edge_rail", (0.0, -0.12, z), (19.70, 0.20, 0.085), "steel", bevel=0.018)
    for z in (4.70, -4.65):
        panel_box("frame_dark_gasket", (0.0, -0.18, z), (19.25, 0.16, 0.055), "outline", bevel=0.008)
    for x in (-7.6, -4.9, -2.2, 2.2, 4.9, 7.6):
        panel_box("top_panel_seam", (x, -0.20, 5.12), (0.055, 0.08, 0.64), "outline", bevel=0.004)
        panel_box("bottom_panel_seam", (x, -0.20, -5.12), (0.055, 0.08, 0.64), "outline", bevel=0.004)

    # Corner brackets are layered plates with a diagonal lattice brace.
    corner = [(-9.98, 4.52), (-8.72, 4.52), (-9.42, 5.60), (-9.98, 5.60)]
    for sx in (-1.0, 1.0):
        for sz in (-1.0, 1.0):
            plate("corner_bracket", mirrored(corner, sx, sz), 0.20, -0.03, alpha_material("steel_dark", 0.92), 0.035)
            bx = sx * 9.42
            bz = sz * 5.10
            panel_box("corner_face_rail", (sx * 9.22, -0.22, sz * 5.50), (1.35, 0.15, 0.12), "light", bevel=0.018)
            panel_box("corner_side_rail", (sx * 9.84, -0.22, sz * 4.94), (0.13, 0.15, 1.02), "light", bevel=0.018)
            brace_x = sx * 9.40
            brace_z = sz * 4.92
            panel_box("corner_diagonal", (brace_x, -0.25, brace_z), (0.16, 0.12, 1.10), "steel", rot_y=sx * sz * 0.62, bevel=0.018)
            rivet("corner_rivet_a", bx, bz, -0.31, 1.25)
            rivet("corner_rivet_b", sx * 9.72, sz * 5.42, -0.31, 1.10)
            indicator("corner_lamp", sx * 8.90, sz * 5.39, "enemy_hot" if sx > 0 else "accent", 0.95)

    # Score strip inset at upper right, with amber segmented numerals glyphs.
    score_poly = [(2.88, 4.78), (9.20, 4.78), (9.34, 5.42), (2.98, 5.42)]
    plate("score_recess", score_poly, 0.12, -0.05, inset, 0.025)
    plate("score_inner", [(3.10, 4.88), (9.03, 4.88), (9.12, 5.30), (3.10, 5.30)], 0.07, -0.15, alpha_material("space", 0.90), 0.012)
    for x, z in ((3.02, 4.86), (9.16, 4.86), (3.08, 5.35), (9.05, 5.35)):
        rivet("score_rivet", x, z, -0.28, 0.82)
    for i in range(8):
        x = 3.48 + i * 0.54
        panel_box("score_digit_top", (x, -0.27, 5.18), (0.30, 0.045, 0.045), "accent", bevel=0.003)
        if i % 3 != 1:
            panel_box("score_digit_mid", (x, -0.27, 5.06), (0.24, 0.045, 0.038), "hot", bevel=0.003)
    indicator("score_red_status", 8.89, 5.07, "enemy_hot", 0.90)
    indicator("score_amber_status", 8.68, 5.07, "accent", 0.90)

    # Gradius power meter inset, lower centre: six recessed empty cells.
    power_poly = [(-2.72, -5.43), (2.72, -5.43), (2.55, -4.73), (-2.55, -4.73)]
    plate("power_recess", power_poly, 0.12, -0.06, inset, 0.025)
    total_w = 4.72
    cell_w = 0.64
    gap = (total_w - 6.0 * cell_w) / 5.0
    for i in range(HUD["slot_count"]):
        cx = -total_w * 0.5 + cell_w * 0.5 + i * (cell_w + gap)
        plate("power_mini_cell", slot_outline(cx, cell_w, 0.34, 0.055, -5.08), 0.055, -0.18, alpha_material("space", 0.86), 0.010)
        panel_box("power_cell_top", (cx, -0.28, -4.90), (cell_w * 0.76, 0.045, 0.035), "light", bevel=0.004)
        panel_box("power_cell_floor", (cx, -0.28, -5.25), (cell_w * 0.76, 0.045, 0.035), "dark", bevel=0.004)
    warning_stripes("power_left", -2.48, -4.82, 4, 0.14, (0.09, 0.045, 0.20), -0.55)
    warning_stripes("power_right", 2.02, -4.82, 4, 0.14, (0.09, 0.045, 0.20), 0.55)

    # Life-strip inset at lower left, with three tiny amber ship ticks.
    lives_poly = [(-9.28, -5.42), (-6.82, -5.42), (-6.96, -4.76), (-9.15, -4.76)]
    plate("lives_recess", lives_poly, 0.12, -0.06, inset, 0.025)
    for i in range(3):
        cx = -8.78 + i * 0.56
        plate("life_tick", [(cx - 0.18, -5.10), (cx + 0.15, -5.00), (cx - 0.04, -4.91), (cx - 0.18, -4.96)], 0.05, -0.23, alpha_material("accent", 0.95, 1.2), 0.005)
    rivet("lives_rivet_a", -9.02, -5.24, -0.27, 0.90)
    rivet("lives_rivet_b", -7.08, -5.24, -0.27, 0.90)
    indicator("lives_red_status", -7.20, -4.94, "enemy_hot", 0.85)

    # Industrial rivet rows and sparse status lights along the metal frame.
    for x in (-8.2, -6.0, -3.8, -1.4, 1.4, 3.8, 6.0, 8.2):
        rivet("top_rivet", x, 5.43, -0.25, 0.90)
        rivet("bottom_rivet", x, -5.43, -0.25, 0.90)
    for i, x in enumerate((-5.7, -5.25, 5.25, 5.7)):
        indicator("frame_status", x, -4.80, "enemy_hot" if i in (1, 2) else "accent", 0.72)

    return render_ui("hud_frame")


def build_hud_power_bar():
    hs.reset_scene()
    panel = alpha_material("gunmetal", 0.72)
    cavity = alpha_material("space", 0.88)
    count = HUD["slot_count"]
    slot_w, gap, height, slant = 1.61, 0.19, 0.64, 0.13
    total = count * slot_w + (count - 1) * gap
    plate("power_bar_backplate", [(-5.88, -0.43), (5.88, -0.43), (5.76, 0.43), (-5.76, 0.43)], 0.12, 0.08, panel, 0.025)
    panel_box("power_bar_top_rail", (0.0, -0.15, 0.39), (11.65, 0.14, 0.10), "steel", bevel=0.016)
    panel_box("power_bar_bottom_rail", (0.0, -0.15, -0.39), (11.65, 0.14, 0.10), "dark", bevel=0.016)
    for i in range(count):
        cx = -total * 0.5 + slot_w * 0.5 + i * (slot_w + gap)
        outer = slot_outline(cx, slot_w, height, slant)
        inner = slot_outline(cx, slot_w * 0.79, height * 0.58, slant * 0.65)
        plate("power_slot_cell", outer, 0.09, -0.08, cavity, 0.018)
        plate("power_slot_inner_shadow", inner, 0.06, -0.18, alpha_material("outline", 0.90), 0.010)
        # Four bright armour lips make each empty meter cell read at HUD scale.
        panel_box("slot_lip_top", (cx - slant * 0.20, -0.25, height * 0.36), (slot_w * 0.77, 0.065, 0.065), "light", bevel=0.008)
        panel_box("slot_lip_bottom", (cx + slant * 0.20, -0.25, -height * 0.36), (slot_w * 0.77, 0.065, 0.065), "steel", bevel=0.008)
        panel_box("slot_lip_left", (cx - slot_w * 0.43, -0.24, 0.0), (0.060, 0.060, height * 0.56), "steel", rot_y=-0.11, bevel=0.006)
        panel_box("slot_lip_right", (cx + slot_w * 0.43, -0.24, 0.0), (0.060, 0.060, height * 0.56), "dark", rot_y=-0.11, bevel=0.006)
        panel_box("slot_index_light", (cx - slot_w * 0.28, -0.29, -0.23), (0.14, 0.04, 0.045), "accent" if i == 0 else "dark", bevel=0.004)
    for x in (-5.64, 5.64):
        rivet("power_end_rivet", x, 0.0, -0.28, 1.15)
        indicator("power_end_lamp", x * 0.965, -0.25, "enemy_hot" if x > 0 else "accent", 0.82)
    return render_ui("hud_power_bar")


def build_hud_power_slot_lit():
    hs.reset_scene()
    outer = slot_outline(0.0, 1.76, 0.80, 0.15)
    middle = slot_outline(0.0, 1.48, 0.59, 0.12)
    core = slot_outline(0.02, 1.08, 0.28, 0.07)
    plate("lit_outer_steel", outer, 0.15, 0.04, alpha_material("steel_dark", 0.98), 0.035)
    plate("lit_red_charge", middle, 0.10, -0.07, alpha_material("enemy_hot", 0.94, 2.0), 0.022)
    plate("lit_amber_core", core, 0.07, -0.15, alpha_material("warm_hot", 0.98, 4.5), 0.012)
    panel_box("lit_top_highlight", (-0.03, -0.25, 0.30), (1.22, 0.07, 0.075), "light", bevel=0.009)
    panel_box("lit_bottom_shadow", (0.04, -0.25, -0.31), (1.22, 0.07, 0.075), "outline", bevel=0.009)
    panel_box("lit_hot_core_line", (0.06, -0.29, 0.0), (0.72, 0.045, 0.065), "hot", bevel=0.004)
    for x in (-0.72, 0.72):
        rivet("lit_rivet", x, 0.0, -0.29, 0.82)
    indicator("lit_alarm_left", -0.51, 0.19, "enemy_hot", 0.72)
    indicator("lit_alarm_right", 0.57, -0.19, "accent", 0.72)
    return render_ui("hud_power_slot_lit")


def build_hud_life_icon():
    hs.reset_scene()
    # At 32x32 a 4x block is too coarse for the nose taper, so this one tiny
    # icon uses the same Eevee/ortho mesh pipeline at 2x pixel blocks.
    old_pixel_scale = hs.STYLE["render"]["pixel_scale"]
    hs.STYLE["render"]["pixel_scale"] = 0.5
    # Chunky sixteen-pixel silhouette.  The long nose is +X and the stepped
    # wings remain readable after nearest-neighbour upscaling to 32x32.
    hull = [(-0.84, 0.15), (-0.48, 0.28), (0.12, 0.25), (0.92, 0.0),
            (0.12, -0.25), (-0.48, -0.28), (-0.84, -0.15), (-0.68, 0.0)]
    plate("life_hull", hull, 0.18, 0.02, alpha_material("steel_light", 1.0), 0.035)
    plate("life_wing_top", [(-0.52, 0.20), (-0.14, 0.48), (0.28, 0.20), (-0.04, 0.13)], 0.12, -0.03, alpha_material("gunmetal", 1.0), 0.025)
    plate("life_wing_bottom", [(-0.52, -0.20), (-0.14, -0.48), (0.28, -0.20), (-0.04, -0.13)], 0.12, -0.03, alpha_material("gunmetal", 1.0), 0.025)
    plate("life_canopy", [(0.05, 0.14), (0.39, 0.04), (0.20, -0.10), (-0.06, -0.04)], 0.07, -0.17, alpha_material("glass", 1.0, 1.5), 0.012)
    panel_box("life_red_strip", (-0.20, -0.20, 0.0), (0.54, 0.06, 0.08), "enemy", bevel=0.006)
    panel_box("life_engine", (-0.72, -0.18, 0.0), (0.16, 0.08, 0.22), "hot", bevel=0.008)
    try:
        return render_ui("hud_life_icon")
    finally:
        hs.STYLE["render"]["pixel_scale"] = old_pixel_scale


def build_hud_boss_bar_frame():
    hs.reset_scene()
    outer = [(-10.18, -0.35), (9.94, -0.35), (10.25, -0.14), (10.25, 0.14),
             (9.94, 0.35), (-10.18, 0.35), (-10.38, 0.15), (-10.38, -0.15)]
    plate("boss_frame_outer", outer, 0.16, 0.06, alpha_material("steel_dark", 0.96), 0.035)
    plate("boss_frame_track", rect(-9.65, -0.19, 9.65, 0.19), 0.08, -0.08, alpha_material("space", 0.84), 0.012)
    panel_box("boss_top_rail", (0.0, -0.20, 0.28), (19.75, 0.12, 0.11), "steel", bevel=0.014)
    panel_box("boss_bottom_rail", (0.0, -0.20, -0.28), (19.75, 0.12, 0.11), "gunmetal", bevel=0.014)
    # End jaws and red warning eyes.
    for sx in (-1.0, 1.0):
        plate("boss_end_jaw", [(sx * 9.72, -0.31), (sx * 10.22, -0.10), (sx * 10.22, 0.10), (sx * 9.72, 0.31)], 0.12, -0.18, alpha_material("gunmetal", 1.0), 0.020)
        indicator("boss_end_lamp", sx * 9.91, 0.0, "enemy_hot", 0.95)
        rivet("boss_end_rivet", sx * 10.05, 0.22, -0.28, 0.80)
    # Rail ticks and raised separators split the track into sixteen visible
    # boss-health segments; a later HUD layout can inset the fill below them.
    for i in range(HUD["boss_segments"] + 1):
        x = -9.60 + i * (19.20 / HUD["boss_segments"])
        panel_box("boss_segment_tick", (x, -0.27, 0.225), (0.075, 0.055, 0.12), "light" if i % 4 == 0 else "dark", bevel=0.004)
        panel_box("boss_segment_tick_low", (x, -0.27, -0.225), (0.075, 0.055, 0.12), "dark", bevel=0.004)
        if 0 < i < HUD["boss_segments"]:
            panel_box("boss_minor_separator", (x, -0.235, 0.0), (0.085, 0.045, 0.25), "steel" if i % 4 else "outline", bevel=0.003)
        if i % 4 == 0:
            panel_box("boss_major_separator", (x, -0.24, 0.0), (0.085, 0.045, 0.31), "outline", bevel=0.003)
            indicator("boss_major_lamp", x + 0.16, 0.0, "accent" if i % 8 else "enemy_hot", 0.95)
    for x in (-8.9, -4.5, 0.0, 4.5, 8.9):
        rivet("boss_rivet", x, 0.31, -0.29, 0.74)
    return render_ui("hud_boss_bar_frame")


def build_hud_boss_bar_fill():
    hs.reset_scene()
    # A repeating hot reactor fill.  The pattern period divides the visible
    # width exactly, and the edge column is copied after rendering as a final
    # deterministic seam guarantee.
    plate("fill_red_base", rect(-1.02, -0.34, 1.02, 0.34), 0.12, 0.06, alpha_material("enemy", 0.98), 0.010)
    plate("fill_amber_mid", rect(-1.02, -0.22, 1.02, 0.22), 0.08, -0.06, alpha_material("warm", 0.98, 2.0), 0.008)
    plate("fill_hot_core", rect(-1.02, -0.070, 1.02, 0.070), 0.05, -0.14, alpha_material("warm_hot", 1.0, 4.0), 0.004)
    for x in (-1.0, -0.5, 0.0, 0.5, 1.0):
        panel_box("fill_chevron_a", (x, -0.20, 0.0), (0.095, 0.055, 0.48), "hot", rot_y=0.55, bevel=0.004)
        panel_box("fill_chevron_b", (x + 0.13, -0.21, 0.0), (0.060, 0.050, 0.35), "enemy_hot", rot_y=0.55, bevel=0.003)
    arr = render_ui("hud_boss_bar_fill")
    arr[:, -1, :] = arr[:, 0, :]
    path = os.path.join(OUT_DIR, "hud_boss_bar_fill.png")
    hs.write_png(path, arr)
    IMAGE_CACHE["hud_boss_bar_fill"] = arr
    return arr


def paste_scaled(canvas, arr, scale, x, y, backing=True):
    w = max(1, int(round(arr.shape[1] * scale)))
    h = max(1, int(round(arr.shape[0] * scale)))
    part = hs.resize_nearest(arr, w, h)
    if backing:
        hs.fill_rect(canvas, x - 12, y - 12, w + 24, h + 24, (0.035, 0.050, 0.070, 0.82))
        # Amber top edge and red lower edge make each crop read as a specimen
        # plate without needing font assets.
        hs.fill_rect(canvas, x - 12, y + h + 9, w + 24, 3, (1.0, 0.42, 0.08, 0.75))
        hs.fill_rect(canvas, x - 12, y - 12, w + 24, 3, (0.72, 0.12, 0.16, 0.75))
    hs.paste(canvas, part, x, y)


def build_contact_sheet():
    cw, ch = ASSETS["contact_sheet"]
    canvas = np.zeros((ch, cw, 4), dtype=np.float32)
    canvas[:, :, 0] = 0.018
    canvas[:, :, 1] = 0.028
    canvas[:, :, 2] = 0.052
    canvas[:, :, 3] = 1.0
    # Procedural Iron Lattice backdrop: crisp blue-black girders, rivets and
    # hazard lamps generated directly in the sheet rather than copying art.
    for y in range(0, ch, 64):
        canvas[y:y + 3, :, :3] = (0.075, 0.105, 0.145)
    for x in range(0, cw, 96):
        canvas[:, x:x + 3, :3] = (0.055, 0.078, 0.115)
    for i in range(12):
        x = 70 + i * 128
        for y in range(34, ch, 128):
            canvas[y:y + 5, x:x + 5, :3] = (0.32, 0.42, 0.52)
            canvas[y + 28:y + 33, x + 7:x + 12, :3] = (1.0, 0.42, 0.08) if (i + y) % 3 else (0.72, 0.12, 0.16)
    # Diagonal lattice scratches, sparse enough not to fight the HUD specimens.
    for i in range(-6, 18):
        base = i * 128
        for step in range(0, 180, 4):
            x = base + step
            y = 80 + step // 2
            if 0 <= x < cw and 0 <= y < ch:
                canvas[y:y + 2, x:x + 8, :3] = (0.12, 0.18, 0.24)

    paste_scaled(canvas, IMAGE_CACHE["hud_frame"], 0.52, 30, 250)
    paste_scaled(canvas, IMAGE_CACHE["hud_power_bar"], 1.36, 290, 64)
    paste_scaled(canvas, IMAGE_CACHE["hud_power_slot_lit"], 2.10, 1110, 650)
    paste_scaled(canvas, IMAGE_CACHE["hud_life_icon"], 4.0, 1405, 655)
    paste_scaled(canvas, IMAGE_CACHE["hud_boss_bar_frame"], 0.90, 46, 160)
    paste_scaled(canvas, IMAGE_CACHE["hud_boss_bar_fill"], 3.0, 1010, 150)

    # Palette chips document the hard-surface HUD family at a glance.
    chips = (
        ("steel", 1115), ("gunmetal", 1175), ("outline", 1235),
        ("warm", 1295), ("warm_hot", 1355), ("enemy_hot", 1415),
    )
    for slot, x in chips:
        hs.fill_rect(canvas, x, 38, 44, 44, rgba(slot, 1.0))
    path = os.path.join(OUT_DIR, "contact_sheet.png")
    hs.write_png(path, canvas)
    print("level2 ui_hud rendered contact_sheet", cw, ch, flush=True)
    return canvas


BUILDERS = {
    "hud_frame": build_hud_frame,
    "hud_power_bar": build_hud_power_bar,
    "hud_power_slot_lit": build_hud_power_slot_lit,
    "hud_life_icon": build_hud_life_icon,
    "hud_boss_bar_frame": build_hud_boss_bar_frame,
    "hud_boss_bar_fill": build_hud_boss_bar_fill,
}


def main():
    if hs.STYLE["render"]["engine"] != RENDER_ENGINE:
        raise RuntimeError("level2 ui_hud requires " + RENDER_ENGINE)
    if hs.STYLE["render"]["pixel_scale"] <= 0.0:
        raise RuntimeError("pixel_scale must be positive")
    started = time.time()
    os.makedirs(OUT_DIR, exist_ok=True)
    for name in ("hud_frame", "hud_power_bar", "hud_power_slot_lit", "hud_life_icon", "hud_boss_bar_frame", "hud_boss_bar_fill"):
        print("level2 ui_hud building", name, flush=True)
        BUILDERS[name]()
    build_contact_sheet()
    print("level2 ui_hud complete in %.1fs" % (time.time() - started), flush=True)


if __name__ == "__main__":
    main()
