"""Procedural level 1 track far (0.25) and mid (0.50) STRIP layers.

Renders each STRIP layer as one continuous panorama in that layer's own space
using horizontal padded tiles with an orthographic Eevee camera, stitches with
numpy, and slices into the 8 segment chunks so neighbours share 192 art px of
pixel-identical content.

Run from the repository root:
    blender -b -P assets/level1/track/_build_farmid/build.py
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
TRACK_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, ".."))
SHARED_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "..", "_shared"))
if SHARED_DIR not in sys.path:
    sys.path.insert(0, SHARED_DIR)
import level1_assets  # noqa: E402
import neon_style  # noqa: E402

OUT_ROOT = os.environ.get("LEVEL1_OUT") or TRACK_DIR
SHEET_PATH = (
    os.path.join(OUT_ROOT, "_build_farmid", "contact_sheet.png")
    if os.environ.get("LEVEL1_OUT")
    else os.path.join(SCRIPT_DIR, "contact_sheet.png")
)

# Track layout constants (mirrors docs/art/LEVEL_TRACK_SPEC.md and level_1_track.tres)
ART_SCALE = 1.5
LOGICAL_W = 1280
LOGICAL_H = 720
ART_H = int(LOGICAL_H * ART_SCALE)  # 1080
SEGMENT_LOGICAL_W = 2048
OVERLAP_LOGICAL = 64  # 96 art px per side, 192 art px shared between neighbours
OVERLAP_ART = int(OVERLAP_LOGICAL * ART_SCALE * 2)  # 192
PX_PER_WU = 96.0  # 1 world unit = 96 art px = 64 logical px (1080 px = 11.25 wu)
WORLD_H = ART_H / PX_PER_WU  # 11.25

SEGMENTS = (
    ("s01_neon_gate", "neon"),
    ("s02_neon_boulevard", "neon"),
    ("s03_foundry_intake", "industrial"),
    ("s04_foundry_stacks", "industrial"),
    ("s05_coolant_trench", "industrial"),
    ("s06_storm_front", "storm"),
    ("s07_storm_eye", "storm"),
    ("s08_core_arena", "arena"),
)

LAYER_SPECS = {
    "far": {"factor": 0.25, "tile_count": 2},
    "mid": {"factor": 0.50, "tile_count": 4},
}

TILE_PAD_PX = 128  # bleed per side so fog glare is seamless across tile joins
LANE_Y_TOP = int(120 * ART_SCALE)  # 180 art px from top (bullet lane upper bound)
LANE_Y_BOT = int(600 * ART_SCALE)  # 900 art px from top (bullet lane lower bound)
LANE_VALUE_CAP = 0.68  # keep bullet lane below ~70% value for shot readability

STYLE = copy.deepcopy(neon_style.STYLE)
STYLE.update({
    "render": {
        **neon_style.STYLE["render"],
        "samples": 4,
        "glare_threshold": 0.55,
        "glare_size": 6,
        "glare_mix": -0.28,
    },
    "track_palette": {
        # Neon city (s01-s02, continuous with LVL-1 backgrounds)
        "neon_fill": (0.010, 0.004, 0.028, 1.0),
        "neon_far_fill": (0.014, 0.006, 0.038, 1.0),
        "neon_cyan": (0.04, 0.72, 0.84, 1.0),
        "neon_violet": (0.38, 0.08, 0.82, 1.0),
        "neon_magenta": (0.78, 0.04, 0.56, 1.0),
        "neon_dim_magenta": (0.28, 0.012, 0.20, 1.0),
        # Industrial foundry (s03-s05 — TRK-NEON: dark indigo metal + magenta/cyan neon)
        "ind_fill": (0.008, 0.004, 0.024, 1.0),
        "ind_far_fill": (0.011, 0.006, 0.032, 1.0),
        "ind_rust": (0.44, 0.06, 0.96, 1.0),
        "ind_orange": (1.00, 0.02, 0.72, 1.0),
        "ind_amber": (0.00, 0.92, 1.00, 1.0),
        "ind_coolant": (0.00, 0.96, 1.00, 1.0),
        "ind_furnace": (1.00, 0.36, 0.03, 1.0),
        # Data storm (s06-s07)
        "storm_fill": (0.010, 0.024, 0.042, 1.0),
        "storm_far_fill": (0.014, 0.032, 0.056, 1.0),
        "storm_slate": (0.08, 0.22, 0.34, 1.0),
        "storm_green": (0.22, 0.84, 0.56, 1.0),
        "storm_cyan": (0.10, 0.66, 0.78, 1.0),
        "storm_glitch": (0.30, 0.92, 0.68, 1.0),
        # Boss arena (s08)
        "arena_fill": (0.034, 0.004, 0.018, 1.0),
        "arena_far_fill": (0.046, 0.008, 0.026, 1.0),
        "arena_maroon": (0.34, 0.04, 0.16, 1.0),
        "arena_pink": (0.86, 0.16, 0.38, 1.0),
        "arena_crimson": (0.62, 0.04, 0.18, 1.0),
    },
    "depth": {
        "fill_back_y": 0.36,
        "fill_y": 0.24,
        "fill_front_y": 0.14,
        "wire_back_y": 0.04,
        "wire_y": -0.06,
        "detail_y": -0.14,
        "accent_y": -0.20,
    },
    "line_radii": {
        "thin": 0.014,
        "detail": 0.022,
        "main": 0.030,
        "bold": 0.040,
        "lightning": 0.026,
    },
    "strengths": {
        "fill": 0.55,
        "far_fill_alpha": 0.68,
        "mid_fill_alpha": 0.86,
        "wire_dim": 0.75,
        "wire_soft": 1.25,
        "wire_main": 1.85,
        "wire_accent": 2.40,
        "glitch": 1.65,
        "lightning": 2.65,
    },
    "sheet": {
        "width": 1920,
        "height": 1080,
        "margin_x": 36,
        "gap_x": 8,
        "row_h": 264,
        "far_y": 756,
        "mid_y": 416,
        "comp_y": 76,
    },
})


def layer_chunks(layer_name):
    """Return list of (seg_id, biome, x0_px, width_px) and total panorama width."""
    factor = LAYER_SPECS[layer_name]["factor"]
    n = len(SEGMENTS)
    step_px = int(round(ART_SCALE * factor * SEGMENT_LOGICAL_W))
    base_w = int(round(ART_SCALE * (factor * SEGMENT_LOGICAL_W + 2 * OVERLAP_LOGICAL)))
    extra_last = int(round(ART_SCALE * (1.0 - factor) * LOGICAL_W))
    chunks = []
    for idx, (seg_id, biome) in enumerate(SEGMENTS):
        x0 = idx * step_px
        w = base_w + (extra_last if idx == n - 1 else 0)
        chunks.append((seg_id, biome, x0, w))
    total_w = chunks[-1][2] + chunks[-1][3]
    return chunks, total_w


def hash1(index, seed):
    val = math.sin(index * 12.9898 + seed * 78.233) * 43758.5453
    return val - math.floor(val)


def smoothstep(edge0, edge1, x):
    if edge1 == edge0:
        return 1.0 if x >= edge1 else 0.0
    t = max(0.0, min(1.0, (x - edge0) / (edge1 - edge0)))
    return t * t * (3.0 - 2.0 * t)


def closed(poly):
    return list(poly) + [poly[0]]


def rect(x0, x1, z0, z1):
    return [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]


def arc_pts(cx, cz, radius, count=28, xradius=None, start=0.0, end=math.tau):
    xr = xradius if xradius is not None else radius
    return [
        (
            cx + math.cos(start + (end - start) * i / (count - 1)) * xr,
            cz + math.sin(start + (end - start) * i / (count - 1)) * radius,
        )
        for i in range(count)
    ]


def reset_scene():
    scene = bpy.context.scene
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for datablocks in (bpy.data.meshes, bpy.data.curves, bpy.data.cameras, bpy.data.materials):
        for block in list(datablocks):
            datablocks.remove(block)
    scene.camera = None
    if scene.world:
        scene.world.color = STYLE["palette"]["void"][:3]
    return scene


def emission_material(name, rgba_color, strength):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    emit = nodes.new("ShaderNodeEmission")
    emit.inputs["Color"].default_value = rgba_color
    emit.inputs["Strength"].default_value = strength
    mat.node_tree.links.new(emit.outputs["Emission"], out.inputs["Surface"])
    return mat


def alpha_emission_material(name, rgba_color, alpha, strength):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    transparent = nodes.new("ShaderNodeBsdfTransparent")
    emit = nodes.new("ShaderNodeEmission")
    emit.inputs["Color"].default_value = rgba_color
    emit.inputs["Strength"].default_value = strength
    mix = nodes.new("ShaderNodeMixShader")
    mix.inputs[0].default_value = alpha
    mat.node_tree.links.new(transparent.outputs[0], mix.inputs[1])
    mat.node_tree.links.new(emit.outputs["Emission"], mix.inputs[2])
    mat.node_tree.links.new(mix.outputs[0], out.inputs["Surface"])
    mat.surface_render_method = "BLENDED"
    return mat


def make_materials():
    pal = STYLE["track_palette"]
    st = STYLE["strengths"]
    return {
        # Fills (far translucent silhouettes + mid denser silhouettes)
        "neon_far_fill": alpha_emission_material("neon_far_fill", pal["neon_far_fill"], st["far_fill_alpha"], st["fill"]),
        "neon_mid_fill": alpha_emission_material("neon_mid_fill", pal["neon_fill"], st["mid_fill_alpha"], st["fill"]),
        "ind_far_fill": alpha_emission_material("ind_far_fill", pal["ind_far_fill"], st["far_fill_alpha"], st["fill"]),
        "ind_mid_fill": alpha_emission_material("ind_mid_fill", pal["ind_fill"], st["mid_fill_alpha"], st["fill"]),
        "storm_far_fill": alpha_emission_material("storm_far_fill", pal["storm_far_fill"], st["far_fill_alpha"], st["fill"]),
        "storm_mid_fill": alpha_emission_material("storm_mid_fill", pal["storm_fill"], st["mid_fill_alpha"], st["fill"]),
        "arena_far_fill": alpha_emission_material("arena_far_fill", pal["arena_far_fill"], st["far_fill_alpha"], st["fill"]),
        "arena_mid_fill": alpha_emission_material("arena_mid_fill", pal["arena_fill"], st["mid_fill_alpha"], st["fill"]),
        # Translucent glitch bands
        "glitch_fill": alpha_emission_material("glitch_fill", pal["storm_glitch"], 0.24, st["glitch"]),
        "glitch_cyan_fill": alpha_emission_material("glitch_cyan_fill", pal["storm_cyan"], 0.20, st["wire_soft"]),
        # Neon wires
        "neon_cyan": emission_material("neon_cyan", pal["neon_cyan"], st["wire_main"]),
        "neon_violet": emission_material("neon_violet", pal["neon_violet"], st["wire_soft"]),
        "neon_magenta": emission_material("neon_magenta", pal["neon_magenta"], st["wire_accent"]),
        "neon_dim_magenta": emission_material("neon_dim_magenta", pal["neon_dim_magenta"], st["wire_dim"]),
        # Industrial neon wires (magenta/cyan rims + sparse amber furnace glints)
        "ind_rust": emission_material("ind_rust", pal["ind_rust"], st["wire_soft"]),
        "ind_orange": emission_material("ind_orange", pal["ind_orange"], st["wire_accent"]),
        "ind_amber": emission_material("ind_amber", pal["ind_amber"], st["wire_main"]),
        "ind_coolant": emission_material("ind_coolant", pal["ind_coolant"], st["wire_accent"]),
        "ind_furnace": emission_material("ind_furnace", pal["ind_furnace"], st["wire_main"]),
        "ind_neon_mag_hi": emission_material("ind_neon_mag_hi", pal["ind_orange"], 4.2),
        "ind_neon_cya_hi": emission_material("ind_neon_cya_hi", pal["ind_coolant"], 4.2),
        # Storm wires
        "storm_slate": emission_material("storm_slate", pal["storm_slate"], st["wire_soft"]),
        "storm_green": emission_material("storm_green", pal["storm_green"], st["wire_main"]),
        "storm_cyan": emission_material("storm_cyan", pal["storm_cyan"], st["wire_soft"]),
        "storm_lightning": emission_material("storm_lightning", pal["storm_glitch"], st["lightning"]),
        # Arena wires
        "arena_maroon": emission_material("arena_maroon", pal["arena_maroon"], st["wire_soft"]),
        "arena_pink": emission_material("arena_pink", pal["arena_pink"], st["wire_main"]),
        "arena_crimson": emission_material("arena_crimson", pal["arena_crimson"], st["wire_soft"]),
    }


def add_plates(name, outlines, material, y):
    """Batch multiple 2D polygon outlines into a single Blender mesh object."""
    verts = []
    faces = []
    for outline in outlines:
        if len(outline) < 3:
            continue
        base = len(verts)
        for x, z in outline:
            verts.append((float(x), float(y), float(z)))
        faces.append(tuple(range(base, base + len(outline))))
    if not faces:
        return None
    mesh = bpy.data.meshes.new(name + "_mesh")
    mesh.from_pydata(verts, [], faces)
    mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def add_wires(name, polylines, material, radius, y):
    """Batch multiple 2D polylines into a single bevelled Blender curve object."""
    valid = [p for p in polylines if len(p) >= 2]
    if not valid:
        return None
    curve = bpy.data.curves.new(name + "_curve", "CURVE")
    curve.dimensions = "3D"
    curve.resolution_u = 1
    curve.bevel_depth = radius
    curve.bevel_resolution = STYLE["materials"]["bevel_resolution"]
    for poly in valid:
        spline = curve.splines.new("POLY")
        spline.points.add(len(poly) - 1)
        for pt, (x, z) in zip(spline.points, poly):
            pt.co = (float(x), float(y), float(z), 1.0)
    curve.materials.append(material)
    obj = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(obj)
    return obj


def ridge_height(x, seed, base_z, amp, freq=0.52):
    pos = x * freq
    cell = int(math.floor(pos))
    frac = pos - cell
    h0 = hash1(cell, seed)
    h1 = hash1(cell + 1, seed)
    peak = h0 * (1.0 - frac) + h1 * frac
    detail = 0.06 * math.sin(x * 2.1 + seed) + 0.03 * math.sin(x * 5.3 - seed * 1.4)
    return base_z + amp * (0.14 + peak * 1.08 + detail)


def jagged_bolt(x0, z0, x1, z1, steps, jitter, seed):
    pts = [(x0, z0)]
    for i in range(1, steps):
        t = i / steps
        bx = x0 + (x1 - x0) * t
        bz = z0 + (z1 - z0) * t
        off = (hash1(i * 17 + int(x0 * 3), seed) - 0.5) * 2.0 * jitter
        pts.append((bx + off, bz))
    pts.append((x1, z1))
    return pts


def build_far_scene(total_w_wu):
    """Build the continuous 81-wu far panorama (s01 neon -> s08 core arena)."""
    reset_scene()
    mats = make_materials()
    d = STYLE["depth"]
    r = STYLE["line_radii"]
    bottom = -WORLD_H * 0.5 - 0.15
    horizon = STYLE["background"]["horizon_z"]  # -0.85

    # Continuous base horizon line per biome span (smoothly overlapping)
    # Biome spans in far world units (segment i starts at 1 + 8*i):
    #   neon:       x in [-2, 18]
    #   industrial: x in [16, 42]
    #   storm:      x in [40, 58]
    #   arena:      x in [56, 83]

    # --- 1. NEON CITY (s01-s02, x: -2..19) ---
    xs_neon = np.linspace(-2.0, 19.5, 110)
    back_ridge = []
    front_ridge = []
    echo_ridge = []
    for x in xs_neon:
        fade_out = 1.0 - smoothstep(15.5, 19.5, x)
        zb = horizon + 0.18 + (ridge_height(x, 0.30, 0.0, 1.35, 0.55) * (0.35 + 0.65 * fade_out))
        zf = horizon - 0.16 + (ridge_height(x, 2.10, 0.0, 0.96, 0.68) * (0.35 + 0.65 * fade_out))
        back_ridge.append((float(x), zb))
        front_ridge.append((float(x), zf))
        echo_ridge.append((float(x), zf - 0.18 - 0.06 * math.sin(x * 1.4)))

    add_plates("far_neon_back_fill", [back_ridge + [(19.5, bottom), (-2.0, bottom)]], mats["neon_far_fill"], d["fill_back_y"])
    add_plates("far_neon_front_fill", [front_ridge + [(19.5, bottom), (-2.0, bottom)]], mats["neon_far_fill"], d["fill_y"])
    add_wires("far_neon_back_wire", [back_ridge], mats["neon_violet"], r["detail"], d["wire_back_y"])
    add_wires("far_neon_front_wire", [front_ridge], mats["neon_cyan"], r["main"], d["wire_y"])
    add_wires("far_neon_echo", [echo_ridge, [(-2.0, horizon), (17.5, horizon)]], mats["neon_dim_magenta"], r["thin"], d["detail_y"])

    # Distant neon spires rising in s02 (x: 10..16.5) as bridge to industrial
    neon_spire_fills = []
    neon_spire_wires = []
    for i in range(9):
        cx = 9.8 + i * 0.78
        w = 0.24 + 0.18 * hash1(i, 4.2)
        h = 0.95 + 1.15 * hash1(i, 7.1)
        z0 = horizon - 0.45
        box = rect(cx - w * 0.5, cx + w * 0.5, z0, z0 + h)
        neon_spire_fills.append(box)
        neon_spire_wires.append(closed(box))
        neon_spire_wires.append([(cx, z0 + h), (cx, z0 + h + 0.35)])
    add_plates("far_neon_spires_fill", neon_spire_fills, mats["neon_far_fill"], d["fill_front_y"])
    add_wires("far_neon_spires_wire", neon_spire_wires, mats["neon_violet"], r["thin"], d["detail_y"])

    # --- 2. INDUSTRIAL FOUNDRY (s03-s05, x: 16..42.5) ---
    ind_fills_back = []
    ind_fills_front = []
    ind_rust_wires = []
    ind_orange_wires = []
    ind_coolant_wires = []

    # Continuous industrial ridge/deck silhouette
    xs_ind = np.linspace(16.0, 42.5, 110)
    ind_ridge = []
    for x in xs_ind:
        stepped = math.floor(ridge_height(x, 5.5, 0.0, 1.0, 0.42) * 4.0) / 4.0
        z = horizon - 0.22 + stepped * 0.95
        ind_ridge.append((float(x), z))
    ind_fills_back.append(ind_ridge + [(42.5, bottom), (16.0, bottom)])
    ind_rust_wires.append(ind_ridge)
    ind_orange_wires.append([(16.5, horizon - 0.35), (41.5, horizon - 0.35)])

    # Distant refinery domes, cooling towers & smokestacks across s03-s05
    for idx in range(22):
        cx = 17.0 + idx * 1.12
        kind = idx % 3
        base_z = horizon - 0.65
        if kind == 0:
            # Hyperboloid cooling tower
            bw = 0.56 + 0.18 * hash1(idx, 1.3)
            tw = bw * 0.66
            h = 1.65 + 0.95 * hash1(idx, 2.7)
            poly = [
                (cx - bw, base_z), (cx + bw, base_z),
                (cx + tw * 0.88, base_z + h * 0.62), (cx + tw, base_z + h),
                (cx - tw, base_z + h), (cx - tw * 0.88, base_z + h * 0.62),
            ]
            ind_fills_front.append(poly)
            ind_rust_wires.append(closed(poly))
            ind_orange_wires.append([(cx - tw, base_z + h - 0.12), (cx + tw, base_z + h - 0.12)])
        elif kind == 1:
            # Twin smokestacks
            h = 1.90 + 1.20 * hash1(idx, 3.9)
            for dx in (-0.22, 0.22):
                sx = cx + dx
                st_poly = [(sx - 0.12, base_z), (sx + 0.12, base_z), (sx + 0.08, base_z + h), (sx - 0.08, base_z + h)]
                ind_fills_front.append(st_poly)
                ind_rust_wires.append(closed(st_poly))
                if cx > 34.5:
                    ind_coolant_wires.append([(sx - 0.09, base_z + h * 0.85), (sx + 0.09, base_z + h * 0.85)])
                else:
                    ind_orange_wires.append([(sx - 0.09, base_z + h * 0.85), (sx + 0.09, base_z + h * 0.85)])
        else:
            # Blast furnace dome + gantry bridge
            w = 0.72 + 0.25 * hash1(idx, 6.1)
            h = 1.25 + 0.70 * hash1(idx, 8.4)
            box = rect(cx - w * 0.5, cx + w * 0.5, base_z, base_z + h)
            ind_fills_front.append(box)
            ind_rust_wires.append(closed(box))
            dome = arc_pts(cx, base_z + h, w * 0.45, 12, start=0.0, end=math.pi)
            if cx > 35.5:
                ind_coolant_wires.append(dome)
            else:
                ind_orange_wires.append(dome)

    # Long viaduct girder line spanning s03-s05
    ind_rust_wires.append([(17.0, horizon - 1.35), (41.5, horizon - 1.35)])
    ind_orange_wires.append([(17.0, horizon - 1.55), (36.0, horizon - 1.55)])
    ind_coolant_wires.append([(35.5, horizon - 1.55), (42.5, horizon - 1.55)])

    # Bright neon synthwave lower-deck conduit rails & vent strips below bullet lane (z < -3.85)
    ind_low_mag = []
    ind_low_cya = []
    for rz in (-4.10, -4.65, -5.25):
        ind_low_mag.append([(16.0, rz), (35.5, rz)])
        ind_low_cya.append([(34.8, rz), (42.5, rz)])
    ind_low_cya.append([(16.0, -4.38), (42.5, -4.38)])
    ind_low_mag.append([(16.0, -4.95), (42.5, -4.95)])
    for gx in np.arange(16.4, 42.3, 0.85):
        if gx < 35.0:
            ind_low_mag.append([(float(gx), -5.45), (float(gx), -4.05)])
            ind_low_cya.append([(float(gx) + 0.32, -4.60), (float(gx) + 0.58, -4.60)])
        else:
            ind_low_cya.append([(float(gx), -5.45), (float(gx), -4.05)])
            ind_low_mag.append([(float(gx) + 0.32, -4.60), (float(gx) + 0.58, -4.60)])

    add_plates("far_ind_back_fill", ind_fills_back, mats["ind_far_fill"], d["fill_back_y"])
    add_plates("far_ind_front_fill", ind_fills_front, mats["ind_far_fill"], d["fill_y"])
    add_wires("far_ind_rust", ind_rust_wires, mats["ind_rust"], r["detail"], d["wire_y"])
    add_wires("far_ind_orange", ind_orange_wires, mats["ind_orange"], r["detail"], d["detail_y"])
    add_wires("far_ind_coolant", ind_coolant_wires, mats["ind_coolant"], r["detail"], d["detail_y"])
    add_wires("far_ind_low_mag", ind_low_mag, mats["ind_neon_mag_hi"], r["bold"], d["accent_y"])
    add_wires("far_ind_low_cya", ind_low_cya, mats["ind_neon_cya_hi"], r["bold"], d["accent_y"])

    # --- 3. DATA STORM (s06-s07, x: 40.5..58.5) ---
    storm_fills = []
    storm_slate_wires = []
    storm_green_wires = []
    storm_cyan_wires = []
    storm_glitch_plates = []
    storm_lightning = []

    xs_storm = np.linspace(40.5, 58.5, 90)
    storm_base_line = [(float(x), horizon - 0.35 + 0.32 * math.sin(x * 0.9) + 0.14 * math.sin(x * 2.7)) for x in xs_storm]
    storm_fills.append(storm_base_line + [(58.5, bottom), (40.5, bottom)])
    storm_slate_wires.append(storm_base_line)

    # Fractured monolithic data-arches (echoing LVL-1 stage B far)
    for idx in range(7):
        cx = 42.2 + idx * 2.35
        base_z = horizon - 0.75
        arch_r = 1.15 + 0.25 * (idx % 3)
        for side in (-1, 1):
            px = cx + side * arch_r * 0.78
            col = [
                (px - 0.18, base_z), (px + 0.18, base_z),
                (px + 0.13, base_z + 1.45 + 0.25 * side),
                (px - 0.13, base_z + 1.62 - 0.15 * side),
            ]
            storm_fills.append(col)
            storm_slate_wires.append(closed(col))
        storm_cyan_wires.append(arc_pts(cx, base_z + 0.45, arch_r, 16, start=0.14, end=0.44 * math.pi))
        storm_cyan_wires.append(arc_pts(cx, base_z + 0.45, arch_r, 16, start=0.58 * math.pi, end=0.88 * math.pi))
        storm_green_wires.append([(cx - 0.55, base_z + 1.72), (cx - 0.12, base_z + 1.32), (cx + 0.40, base_z + 1.66)])

    # Upper-sky glitch bands (keep mostly in upper sky z > 1.8 so bullet lane stays clean)
    for g in range(18):
        gx = 41.2 + hash1(g, 11.4) * 16.0
        gw = 0.85 + hash1(g, 13.7) * 2.40
        gz = 1.85 + hash1(g, 17.2) * 3.15
        gh = 0.06 + hash1(g, 19.5) * 0.14
        storm_glitch_plates.append(rect(gx, gx + gw, gz, gz + gh))
        storm_green_wires.append([(gx, gz + gh * 0.5), (gx + gw, gz + gh * 0.5)])

    # High-altitude data-storm lightning bolts (upper sky -> arch crowns, clear of center lane)
    bolt_xs = (42.5, 45.2, 47.8, 50.6, 53.2, 55.8)
    for b_idx, bx in enumerate(bolt_xs):
        z_top = 5.35 - 0.35 * (b_idx % 2)
        z_bot = 1.65 + 0.55 * hash1(b_idx, 23.1)
        main_bolt = jagged_bolt(bx, z_top, bx + (0.45 if b_idx % 2 == 0 else -0.45), z_bot, 7, 0.28, 31.0 + b_idx)
        storm_lightning.append(main_bolt)
        mid_pt = main_bolt[3]
        fork = jagged_bolt(mid_pt[0], mid_pt[1], mid_pt[0] + (0.65 if b_idx % 2 == 0 else -0.65), mid_pt[1] - 0.85, 4, 0.18, 41.0 + b_idx)
        storm_lightning.append(fork)

    add_plates("far_storm_fill", storm_fills, mats["storm_far_fill"], d["fill_y"])
    add_plates("far_storm_glitch", storm_glitch_plates, mats["glitch_fill"], d["fill_front_y"])
    add_wires("far_storm_slate", storm_slate_wires, mats["storm_slate"], r["detail"], d["wire_y"])
    add_wires("far_storm_cyan", storm_cyan_wires, mats["storm_cyan"], r["main"], d["wire_y"])
    add_wires("far_storm_green", storm_green_wires, mats["storm_green"], r["thin"], d["detail_y"])
    add_wires("far_storm_lightning", storm_lightning, mats["storm_lightning"], r["lightning"], d["accent_y"])

    # --- 4. CORE ARENA (s08, x: 56.5..83.0; parked camera shows x = 60..80, center = 70.0) ---
    arena_fills = []
    arena_maroon_wires = []
    arena_pink_wires = []
    arena_crimson_wires = []

    cx_arena = 70.0
    xs_arena = np.linspace(56.5, total_w_wu + 2.0, 120)
    arena_ridge = []
    for x in xs_arena:
        dist = abs(x - cx_arena)
        # Dip cleanly in the center of the arena so the boss fight lane is unobstructed
        bowl = smoothstep(2.5, 9.5, dist)
        z = horizon - 0.55 + bowl * 0.95 + 0.16 * math.sin(x * 1.1)
        arena_ridge.append((float(x), z))
    arena_fills.append(arena_ridge + [(total_w_wu + 2.0, bottom), (56.5, bottom)])
    arena_maroon_wires.append(arena_ridge)

    # Symmetrical flanking Core Citadel buttress spires at x = 70 +/- {7.6, 5.4, 9.6}
    for side in (-1, 1):
        for offset, w, h in ((9.6, 1.10, 3.25), (7.5, 0.85, 2.55), (5.5, 0.62, 1.55)):
            px = cx_arena + side * offset
            base_z = horizon - 0.90
            spire = [
                (px - w * 0.5, base_z), (px + w * 0.5, base_z),
                (px + w * 0.22, base_z + h), (px - w * 0.22, base_z + h),
            ]
            arena_fills.append(spire)
            arena_maroon_wires.append(closed(spire))
            arena_pink_wires.append([(px, base_z + 0.25), (px, base_z + h + 0.35)])

    # Giant sweeping lower cathedral ribs framing the arena center (kept subdued)
    for rad in (4.8, 6.4, 8.2):
        arena_crimson_wires.append(arc_pts(cx_arena, horizon - 2.35, rad * 0.68, 36, xradius=rad, start=0.06 * math.pi, end=0.94 * math.pi))
    arena_pink_wires.append([(57.0, horizon - 0.72), (total_w_wu + 2.0, horizon - 0.72)])

    add_plates("far_arena_fill", arena_fills, mats["arena_far_fill"], d["fill_y"])
    add_wires("far_arena_maroon", arena_maroon_wires, mats["arena_maroon"], r["detail"], d["wire_y"])
    add_wires("far_arena_crimson", arena_crimson_wires, mats["arena_crimson"], r["thin"], d["wire_back_y"])
    add_wires("far_arena_pink", arena_pink_wires, mats["arena_pink"], r["main"], d["detail_y"])


def build_mid_scene(total_w_wu):
    """Build the continuous 140-wu mid panorama (s01 neon -> s08 core arena)."""
    reset_scene()
    mats = make_materials()
    d = STYLE["depth"]
    r = STYLE["line_radii"]
    bottom = -WORLD_H * 0.5 - 0.15
    city_base = STYLE["stage_a"]["city_base"] if "stage_a" in STYLE else -4.72

    # --- 1. NEON CITY (s01-s02, x: -2..34) ---
    neon_fills = []
    neon_cyan = []
    neon_violet = []
    neon_magenta = []
    neon_dim_mag = []

    neon_cyan.append([(-2.0, city_base), (34.0, city_base)])
    neon_cyan.append([(-2.0, city_base + 0.22), (34.0, city_base + 0.22)])

    # Continuous dark footing below city_base
    neon_fills.append(rect(-2.0, 34.5, bottom, city_base + 0.10))

    prev_tower = None
    x = -1.2
    idx = 0
    while x < 33.8:
        tw = 0.56 + 0.42 * hash1(idx, 1.7)
        th = 1.65 + 1.85 * hash1(idx, 3.1)
        spire = 0.38 + 0.58 * hash1(idx, 5.4)
        # Slight density ramp in s02
        if x > 17.0:
            th *= 1.06
        top = city_base + th
        box = rect(x - tw * 0.5, x + tw * 0.5, city_base, top)
        neon_fills.append(box)
        target = neon_violet if idx % 2 else neon_cyan
        target.append(closed(box))
        rows = 4
        for row in range(1, rows + 1):
            z = city_base + th * row / (rows + 1)
            inset = tw * 0.18
            target.append([(x - tw * 0.5 + inset, z), (x + tw * 0.5 - inset, z)])
        crown = [(x - tw * 0.5, top), (x, top + spire * 0.48), (x + tw * 0.5, top)]
        antenna = [(x, top + spire * 0.48), (x, top + spire)]
        neon_magenta.append(crown)
        neon_magenta.append(antenna)
        if prev_tower is not None and idx % 3 == 0:
            px, pw, ph = prev_tower
            lx = px + pw * 0.5
            rx = x - tw * 0.5
            if rx > lx + 0.08:
                bz = city_base + min(ph, th) * 0.62
                mx = 0.5 * (lx + rx)
                neon_dim_mag.append([(lx, bz), (rx, bz)])
                neon_dim_mag.append([(lx, bz), (mx, bz + 0.24), (rx, bz)])
        prev_tower = (x, tw, th)
        x += tw + 0.32 + 0.34 * hash1(idx, 9.2)
        idx += 1

    add_plates("mid_neon_fill", neon_fills, mats["neon_mid_fill"], d["fill_y"])
    add_wires("mid_neon_cyan", neon_cyan, mats["neon_cyan"], r["detail"], d["wire_y"])
    add_wires("mid_neon_violet", neon_violet, mats["neon_violet"], r["detail"], d["wire_y"])
    add_wires("mid_neon_magenta", neon_magenta, mats["neon_magenta"], r["thin"], d["detail_y"])
    add_wires("mid_neon_bridges", neon_dim_mag, mats["neon_dim_magenta"], r["thin"], d["detail_y"])

    # --- 2. INDUSTRIAL FOUNDRY (s03-s05, x: 33.5..82.5) ---
    ind_fills = [rect(33.5, 82.5, bottom, city_base + 0.16)]
    ind_rust = [
        [(33.5, city_base), (82.5, city_base)],
        [(33.5, city_base + 0.32), (82.5, city_base + 0.32)],
    ]
    ind_orange = []
    ind_amber = []
    ind_coolant = []

    x = 34.4
    idx = 0
    while x < 81.8:
        in_trench = x >= 65.0
        tw = (0.74 + 0.52 * hash1(idx, 12.1)) if not in_trench else (0.85 + 0.55 * hash1(idx, 12.1))
        th = (2.05 + 1.95 * hash1(idx, 14.3)) if not in_trench else (1.45 + 1.35 * hash1(idx, 14.3))
        top = city_base + th
        body = rect(x - tw * 0.5, x + tw * 0.5, city_base, top)
        ind_fills.append(body)
        ind_rust.append(closed(body))
        # Structural X-bracing & ribs
        for frac in (0.30, 0.58, 0.82):
            z = city_base + th * frac
            ind_rust.append([(x - tw * 0.5, z), (x + tw * 0.5, z)])
        ind_amber.append([(x - tw * 0.45, city_base + th * 0.24), (x + tw * 0.45, city_base + th * 0.68)])

        if not in_trench:
            # Smokestack / crane mast
            mast = 0.65 + 0.95 * hash1(idx, 16.8)
            ind_rust.append([(x - tw * 0.28, top), (x, top + mast * 0.55), (x + tw * 0.28, top)])
            ind_orange.append([(x, top), (x, top + mast)])
            # Subdued furnace vent bar
            ind_orange.append([(x - tw * 0.30, top - 0.22), (x + tw * 0.30, top - 0.22)])
        else:
            # Coolant trench: ribbed fin stacks + teal coolant strips
            for f_i in range(3):
                fz = city_base + th * (0.35 + f_i * 0.22)
                ind_coolant.append([(x - tw * 0.38, fz), (x + tw * 0.38, fz)])
            ind_orange.append([(x, top), (x, top + 0.42)])
        x += tw + 0.42 + 0.38 * hash1(idx, 19.7)
        idx += 1

    # Slung power cable across industrial sector (kept low near city_base + 1.8)
    cable_xs = np.linspace(34.0, 82.0, 140)
    cable_pts = [(float(cx), city_base + 1.75 + 0.22 * math.sin(cx * 0.85)) for cx in cable_xs]
    ind_amber.append(cable_pts)

    # Bright neon synthwave lower-deck pipes, vents & conduit rails below bullet lane (z < -3.85)
    mid_low_mag = []
    mid_low_cya = []
    for rz in (-4.12, -4.68, -5.22):
        mid_low_mag.append([(33.5, rz), (66.0, rz)])
        mid_low_cya.append([(65.0, rz), (82.5, rz)])
    mid_low_cya.append([(33.5, -4.40), (82.5, -4.40)])
    mid_low_mag.append([(33.5, -4.96), (82.5, -4.96)])
    for gx in np.arange(34.0, 82.2, 1.15):
        if gx < 65.0:
            mid_low_mag.append([(float(gx), -5.45), (float(gx), -4.05)])
            mid_low_cya.append([(float(gx) + 0.35, -4.62), (float(gx) + 0.78, -4.62)])
        else:
            mid_low_cya.append([(float(gx), -5.45), (float(gx), -4.05)])
            mid_low_mag.append([(float(gx) + 0.35, -4.62), (float(gx) + 0.78, -4.62)])

    add_plates("mid_ind_fill", ind_fills, mats["ind_mid_fill"], d["fill_y"])
    add_wires("mid_ind_rust", ind_rust, mats["ind_rust"], r["detail"], d["wire_y"])
    add_wires("mid_ind_amber", ind_amber, mats["ind_amber"], r["thin"], d["detail_y"])
    add_wires("mid_ind_orange", ind_orange, mats["ind_orange"], r["detail"], d["detail_y"])
    add_wires("mid_ind_coolant", ind_coolant, mats["ind_coolant"], r["detail"], d["detail_y"])
    add_wires("mid_ind_low_mag", mid_low_mag, mats["ind_neon_mag_hi"], r["bold"], d["accent_y"])
    add_wires("mid_ind_low_cya", mid_low_cya, mats["ind_neon_cya_hi"], r["bold"], d["accent_y"])

    # --- 3. DATA STORM (s06-s07, x: 81.5..114.5) ---
    storm_fills = [rect(81.5, 114.5, bottom, city_base + 0.14)]
    storm_slate = [[(81.5, city_base), (114.5, city_base)]]
    storm_cyan = []
    storm_green = []
    storm_glitch = []
    storm_lightning = []

    x = 82.6
    idx = 0
    while x < 113.8:
        tw = 0.52 + 0.44 * hash1(idx, 25.1)
        th = 1.60 + 2.15 * hash1(idx, 27.4)
        lean = (hash1(idx, 29.8) - 0.5) * 0.36
        top = city_base + th
        pylon = [
            (x - tw * 0.5, city_base), (x + tw * 0.5, city_base),
            (x + tw * 0.34 + lean, top), (x - tw * 0.34 + lean, top),
        ]
        storm_fills.append(pylon)
        storm_slate.append(closed(pylon))
        # Broken top fracture + glowing data core strips
        storm_cyan.append([(x + lean * 0.5, city_base + 0.30), (x + lean, top)])
        storm_green.append([(x - tw * 0.22 + lean, top - 0.16), (x + tw * 0.22 + lean, top - 0.16)])
        storm_green.append([(x + lean, top), (x + lean + 0.24, top + 0.45)])
        x += tw + 0.62 + 0.48 * hash1(idx, 33.2)
        idx += 1

    # Horizontal glitch bands in upper sky and low fringe (outside core combat lane)
    for g in range(28):
        gx = 82.2 + hash1(g, 37.1) * 30.5
        gw = 0.90 + hash1(g, 39.4) * 2.80
        upper = (g % 3 != 0)
        gz = (2.15 + hash1(g, 41.8) * 3.05) if upper else (-4.55 + hash1(g, 43.2) * 0.90)
        gh = 0.05 + hash1(g, 45.6) * 0.12
        storm_glitch.append(rect(gx, gx + gw, gz, gz + gh))
        storm_green.append([(gx, gz + gh * 0.5), (gx + gw, gz + gh * 0.5)])

    # Mid-layer forked lightning arcs (upper sky down to upper storm fringes)
    for b in range(10):
        bx = 83.5 + b * 3.05 + (hash1(b, 47.3) - 0.5) * 0.8
        z_top = 5.45
        z_bot = 1.95 + 0.70 * hash1(b, 49.9)
        bolt = jagged_bolt(bx, z_top, bx + (0.55 if b % 2 == 0 else -0.55), z_bot, 7, 0.32, 53.0 + b)
        storm_lightning.append(bolt)
        fork_start = bolt[4]
        storm_lightning.append(
            jagged_bolt(fork_start[0], fork_start[1], fork_start[0] + (0.75 if b % 2 else -0.75), fork_start[1] - 0.75, 4, 0.20, 61.0 + b)
        )

    add_plates("mid_storm_fill", storm_fills, mats["storm_mid_fill"], d["fill_y"])
    add_plates("mid_storm_glitch", storm_glitch, mats["glitch_cyan_fill"], d["fill_front_y"])
    add_wires("mid_storm_slate", storm_slate, mats["storm_slate"], r["detail"], d["wire_y"])
    add_wires("mid_storm_cyan", storm_cyan, mats["storm_cyan"], r["thin"], d["detail_y"])
    add_wires("mid_storm_green", storm_green, mats["storm_green"], r["detail"], d["detail_y"])
    add_wires("mid_storm_lightning", storm_lightning, mats["storm_lightning"], r["lightning"], d["accent_y"])

    # --- 4. CORE ARENA (s08, x: 113.5..142.0; parked camera shows x = 119..139, center = 129.0) ---
    arena_fills = [rect(113.5, total_w_wu + 2.0, bottom, city_base + 0.18)]
    arena_maroon = [
        [(113.5, city_base), (total_w_wu + 2.0, city_base)],
        [(113.5, city_base + 0.34), (total_w_wu + 2.0, city_base + 0.34)],
    ]
    arena_crimson = []
    arena_pink = []

    cx_arena = 129.0
    # Approach buttresses (x: 114.5..119.5) leading into the arena
    for ax, h in ((115.0, 2.50), (116.8, 2.95), (118.4, 3.30)):
        poly = [(ax - 0.55, city_base), (ax + 0.55, city_base), (ax + 0.32, city_base + h), (ax - 0.32, city_base + h)]
        arena_fills.append(poly)
        arena_maroon.append(closed(poly))
        arena_pink.append([(ax, city_base + 0.35), (ax, city_base + h + 0.40)])

    # Symmetrical flanking citadel buttresses framing the parked viewport (119..139)
    for side in (-1, 1):
        for off, bw, h in ((8.6, 1.35, 4.10), (6.4, 1.05, 3.05), (4.4, 0.72, 1.75)):
            px = cx_arena + side * off
            poly = [
                (px - bw * 0.5, city_base), (px + bw * 0.5, city_base),
                (px + bw * 0.28, city_base + h), (px - bw * 0.28, city_base + h),
            ]
            arena_fills.append(poly)
            arena_maroon.append(closed(poly))
            for frac in (0.35, 0.65):
                z = city_base + h * frac
                arena_crimson.append([(px - bw * 0.36, z), (px + bw * 0.36, z)])
            arena_pink.append([(px, city_base + 0.40), (px, city_base + h + 0.38)])

    # Low stepped core dais under the arena center (z <= -3.7, below bullet lane)
    dais = [
        (cx_arena - 3.6, city_base), (cx_arena + 3.6, city_base),
        (cx_arena + 2.8, city_base + 0.85), (cx_arena - 2.8, city_base + 0.85),
    ]
    arena_fills.append(dais)
    arena_maroon.append(closed(dais))
    arena_pink.append([(cx_arena - 2.6, city_base + 0.85), (cx_arena + 2.6, city_base + 0.85)])
    arena_crimson.append(arc_pts(cx_arena, city_base + 0.45, 1.25, 24, xradius=2.2, start=0.08 * math.pi, end=0.92 * math.pi))

    add_plates("mid_arena_fill", arena_fills, mats["arena_mid_fill"], d["fill_y"])
    add_wires("mid_arena_maroon", arena_maroon, mats["arena_maroon"], r["detail"], d["wire_y"])
    add_wires("mid_arena_crimson", arena_crimson, mats["arena_crimson"], r["thin"], d["detail_y"])
    add_wires("mid_arena_pink", arena_pink, mats["arena_pink"], r["main"], d["detail_y"])


def setup_camera(center_x_wu, render_w_wu):
    scene = bpy.context.scene
    cam_obj = bpy.data.objects.get("track_camera")
    if cam_obj is None:
        cam_data = bpy.data.cameras.new("track_camera")
        cam_data.type = "ORTHO"
        cam_data.sensor_fit = "HORIZONTAL"
        cam_data.clip_start = 0.01
        cam_data.clip_end = 100.0
        cam_obj = bpy.data.objects.new("track_camera", cam_data)
        bpy.context.collection.objects.link(cam_obj)
    cam_obj.data.ortho_scale = render_w_wu
    cam_obj.location = (center_x_wu, -STYLE["camera"]["distance"], 0.0)
    direction = Vector((center_x_wu, 0.0, 0.0)) - cam_obj.location
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam_obj
    return cam_obj


def configure_render(res_x, res_y, filepath):
    scene = bpy.context.scene
    scene.render.engine = STYLE["render"]["engine"]
    scene.eevee.taa_render_samples = min(8, STYLE["render"]["samples"])
    scene.render.resolution_x = int(res_x)
    scene.render.resolution_y = int(res_y)
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    scene.render.film_transparent = True
    scene.render.filepath = filepath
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
        glare.threshold = STYLE["render"]["glare_threshold"]
        glare.size = STYLE["render"]["glare_size"]
        glare.mix = STYLE["render"]["glare_mix"]
        comp = nodes.new("CompositorNodeComposite")
        scene.node_tree.links.new(layers.outputs["Image"], glare.inputs["Image"])
        scene.node_tree.links.new(glare.outputs["Image"], comp.inputs["Image"])


def load_rgba_array(path):
    img = bpy.data.images.load(path, check_existing=False)
    arr = np.empty(len(img.pixels), dtype=np.float32)
    img.pixels.foreach_get(arr)
    arr = arr.reshape((img.size[1], img.size[0], 4)).copy()
    bpy.data.images.remove(img)
    return arr


def save_rgba_array(path, arr):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    arr = np.clip(arr, 0.0, 1.0).astype(np.float32)
    img = bpy.data.images.new(os.path.basename(path), width=arr.shape[1], height=arr.shape[0], alpha=True)
    img.pixels.foreach_set(arr.reshape(-1))
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


def soft_cap_bullet_lane(pano):
    """Ensure bullet-lane RGB values stay below ~70% value (smoothly preserving hue)."""
    # Blender array row 0 is bottom (y=1080), row ART_H-1 is top (y=0).
    # LANE_Y_TOP=180..LANE_Y_BOT=900 from top maps to rows [ART_H-900, ART_H-180] = [180, 900].
    r0 = ART_H - LANE_Y_BOT
    r1 = ART_H - LANE_Y_TOP
    lane = pano[r0:r1, :, :3]
    val = np.max(lane, axis=2, keepdims=True)
    scale = np.where(val > LANE_VALUE_CAP, LANE_VALUE_CAP / np.maximum(val, 1e-6), 1.0)
    pano[r0:r1, :, :3] = lane * scale


def render_panorama_tiled(layer_name, total_w_px, tile_count):
    """Render the full panorama in padded horizontal tiles and stitch with numpy."""
    assert total_w_px % tile_count == 0, f"{total_w_px} not divisible by {tile_count}"
    core_w = total_w_px // tile_count
    render_w = core_w + 2 * TILE_PAD_PX
    render_w_wu = render_w / PX_PER_WU
    pano = np.zeros((ART_H, total_w_px, 4), dtype=np.float32)

    with tempfile.TemporaryDirectory(prefix=f"farmid_{layer_name}_") as tmp:
        for t_idx in range(tile_count):
            core_x0_px = t_idx * core_w
            center_x_wu = (core_x0_px + core_w * 0.5) / PX_PER_WU
            tile_path = os.path.join(tmp, f"{layer_name}_tile_{t_idx:02d}.png")
            setup_camera(center_x_wu, render_w_wu)
            configure_render(render_w, ART_H, tile_path)
            print(f"[farmid] rendering {layer_name} tile {t_idx + 1}/{tile_count} ({render_w}x{ART_H})", flush=True)
            bpy.ops.render.render(write_still=True)
            tile_arr = load_rgba_array(tile_path)
            pano[:, core_x0_px:core_x0_px + core_w, :] = tile_arr[:, TILE_PAD_PX:TILE_PAD_PX + core_w, :]

    soft_cap_bullet_lane(pano)
    return pano


def build_layer(layer_name):
    chunks, total_w_px = layer_chunks(layer_name)
    total_w_wu = total_w_px / PX_PER_WU
    if layer_name == "far":
        build_far_scene(total_w_wu)
    elif layer_name == "mid":
        build_mid_scene(total_w_wu)
    else:
        raise ValueError("unknown layer: " + layer_name)

    pano = render_panorama_tiled(layer_name, total_w_px, LAYER_SPECS[layer_name]["tile_count"])
    for seg_id, _biome, x0, w in chunks:
        out_path = os.path.join(OUT_ROOT, seg_id, f"{layer_name}.png")
        save_rgba_array(out_path, pano[:, x0:x0 + w, :])
        print(f"[farmid] wrote {seg_id}/{layer_name}.png ({w}x{ART_H})", flush=True)
    return pano


def resize_area(arr, dst_w, dst_h):
    """Simple box/bilinear-ish downscale using numpy strided sampling."""
    ys = np.linspace(0, arr.shape[0] - 1, dst_h).astype(np.int32)
    xs = np.linspace(0, arr.shape[1] - 1, dst_w).astype(np.int32)
    return arr[ys][:, xs]


def composite(dst, src, xpos, ypos):
    x0, y0 = int(xpos), int(ypos)
    x1, y1 = x0 + src.shape[1], y0 + src.shape[0]
    dx0, dy0 = max(0, x0), max(0, y0)
    dx1, dy1 = min(dst.shape[1], x1), min(dst.shape[0], y1)
    if dx0 >= dx1 or dy0 >= dy1:
        return
    sx0, sy0 = dx0 - x0, dy0 - y0
    src_crop = src[sy0:sy0 + (dy1 - dy0), sx0:sx0 + (dx1 - dx0)]
    region = dst[dy0:dy1, dx0:dx1]
    alpha = src_crop[..., 3:4]
    region[..., :3] = src_crop[..., :3] * alpha + region[..., :3] * (1.0 - alpha)
    region[..., 3:4] = alpha + region[..., 3:4] * (1.0 - alpha)


def draw_rect(dst, x0, y0, x1, y1, color):
    x0, x1 = sorted((max(0, int(x0)), min(dst.shape[1], int(x1))))
    y0, y1 = sorted((max(0, int(y0)), min(dst.shape[0], int(y1))))
    if x0 >= x1 or y0 >= y1:
        return
    patch = np.empty((y1 - y0, x1 - x0, 4), dtype=np.float32)
    patch[:, :] = color
    composite(dst, patch, x0, y0)


def build_contact_sheet(far_pano, mid_pano):
    sh = STYLE["sheet"]
    w, h = sh["width"], sh["height"]
    canvas = np.zeros((h, w, 4), dtype=np.float32)
    top = np.array((0.020, 0.004, 0.055), dtype=np.float32)
    bot = np.array((0.004, 0.001, 0.014), dtype=np.float32)
    t = np.linspace(0.0, 1.0, h, dtype=np.float32)[:, None, None]
    canvas[..., :3] = bot * (1.0 - t) + top * t
    canvas[..., 3] = 1.0

    cyan = STYLE["palette"]["cyan"]
    magenta = STYLE["palette"]["magenta"]
    for yy in range(0, h, 48):
        canvas[yy:yy + 1, :, :3] += np.array(cyan[:3], dtype=np.float32) * 0.025
    for xx in range(0, w, 96):
        canvas[:, xx:xx + 1, :3] += np.array(magenta[:3], dtype=np.float32) * 0.018

    usable_w = w - 2 * sh["margin_x"]
    row_h = sh["row_h"]
    gap = sh["gap_x"]

    # Rows 1 & 2: each rendered chunk in track order (s01..s08), proportional widths
    for layer_name, row_y in (("far", sh["far_y"]), ("mid", sh["mid_y"])):
        chunks, _ = layer_chunks(layer_name)
        sum_w = sum(c[3] for c in chunks)
        avail_w = usable_w - gap * (len(chunks) - 1)
        cursor_x = sh["margin_x"]
        for idx, (seg_id, _biome, _x0, cw) in enumerate(chunks):
            tw = max(48, int(round(avail_w * (cw / sum_w))))
            if idx == len(chunks) - 1:
                tw = (sh["margin_x"] + usable_w) - cursor_x
            draw_rect(canvas, cursor_x - 2, row_y - 2, cursor_x + tw + 2, row_y + row_h + 2, (0.008, 0.003, 0.022, 0.94))
            draw_rect(canvas, cursor_x - 2, row_y + row_h + 1, cursor_x + tw + 2, row_y + row_h + 3, cyan)
            draw_rect(canvas, cursor_x - 2, row_y - 3, cursor_x + tw + 2, row_y - 1, magenta)
            chunk_arr = load_rgba_array(os.path.join(OUT_ROOT, seg_id, f"{layer_name}.png"))
            composite(canvas, resize_area(chunk_arr, tw, row_h), cursor_x, row_y)
            cursor_x += tw + gap

    # Row 3: stitched full-track far + mid composite overview
    comp_y = sh["comp_y"]
    draw_rect(canvas, sh["margin_x"] - 2, comp_y - 2, sh["margin_x"] + usable_w + 2, comp_y + row_h + 2, (0.010, 0.004, 0.026, 0.96))
    draw_rect(canvas, sh["margin_x"] - 2, comp_y + row_h + 1, sh["margin_x"] + usable_w + 2, comp_y + row_h + 3, cyan)
    draw_rect(canvas, sh["margin_x"] - 2, comp_y - 3, sh["margin_x"] + usable_w + 2, comp_y - 1, magenta)
    composite(canvas, resize_area(far_pano, usable_w, row_h), sh["margin_x"], comp_y)
    composite(canvas, resize_area(mid_pano, usable_w, row_h), sh["margin_x"], comp_y)

    save_rgba_array(SHEET_PATH, canvas)
    print(f"[farmid] wrote contact_sheet ({w}x{h}) -> {SHEET_PATH}", flush=True)


BUILDERS = {
    "far": lambda: build_layer("far"),
    "mid": lambda: build_layer("mid"),
}


def main():
    os.makedirs(OUT_ROOT, exist_ok=True)
    far_pano = BUILDERS["far"]()
    mid_pano = BUILDERS["mid"]()
    build_contact_sheet(far_pano, mid_pano)
    print("[farmid] complete", flush=True)


if __name__ == "__main__":
    main()
