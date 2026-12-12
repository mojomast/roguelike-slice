"""Procedural Level 1 track `near` (scroll factor 0.75) panorama builder.

Renders ONE continuous near-layer panorama covering all 8 segments of
`data/levels/tracks/level_1_track.tres` in horizontal tiles with a shifted
orthographic camera and glare bleed, stitches them with numpy, and slices the
8 segment chunks so neighbouring chunks share 192 pixel-identical art pixels.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level1/track/_build_near/build.py

Set LEVEL1_OUT to redirect output to a custom track root directory.
"""
import copy
import math
import os
import sys
import tempfile
import time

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

ENV_OUT = os.environ.get("LEVEL1_OUT")
TRACK_OUT_DIR = os.path.abspath(ENV_OUT) if ENV_OUT else TRACK_DIR
BUILD_OUT_DIR = os.path.join(TRACK_OUT_DIR, "_build_near") if ENV_OUT else SCRIPT_DIR

# Track / panorama constants (data-driven from docs/art/LEVEL_TRACK_SPEC.md)
ART_SCALE = 1.5
SCROLL_FACTOR = 0.75
SEG_WIDTH_LOGICAL = 2048
OVERLAP_LOGICAL = 64
SCREEN_WIDTH_LOGICAL = 1280
ART_HEIGHT = 1080
PX_PER_UNIT = 96.0  # 1080 art px = 11.25 world units (matches backgrounds/build.py)
WORLD_HEIGHT = ART_HEIGHT / PX_PER_UNIT  # 11.25
HALF_H = WORLD_HEIGHT * 0.5  # 5.625

SEGMENTS = (
    ("s01_neon_gate", "neon city"),
    ("s02_neon_boulevard", "neon city"),
    ("s03_foundry_intake", "industrial"),
    ("s04_foundry_stacks", "industrial"),
    ("s05_coolant_trench", "industrial"),
    ("s06_storm_front", "data storm"),
    ("s07_storm_eye", "data storm"),
    ("s08_core_arena", "boss arena"),
)

OVERLAP_ART = int(round(ART_SCALE * OVERLAP_LOGICAL))  # 96 px per side; 192 px shared
STEP_ART = int(round(ART_SCALE * SCROLL_FACTOR * SEG_WIDTH_LOGICAL))  # 2304 px
CHUNK_W = STEP_ART + 2 * OVERLAP_ART  # 2496 px
LAST_EXTRA_ART = int(round(ART_SCALE * (1.0 - SCROLL_FACTOR) * SCREEN_WIDTH_LOGICAL))  # 480 px
LAST_CHUNK_W = CHUNK_W + LAST_EXTRA_ART  # 2976 px

PANO_START_ART = -OVERLAP_ART  # -96 px
PANO_WIDTH_ART = (len(SEGMENTS) - 1) * STEP_ART + LAST_CHUNK_W  # 19104 px
PANO_START_X = PANO_START_ART / PX_PER_UNIT  # -1.0 world units
PANO_WIDTH_X = PANO_WIDTH_ART / PX_PER_UNIT  # 199.0 world units

# Horizontal tile rendering (8 exact tiles of 2388 px = 19104 px, plus 192 px glare bleed/side)
TILE_COUNT = 8
TILE_CORE_W = PANO_WIDTH_ART // TILE_COUNT  # 2388 px
TILE_BLEED = 192  # 2.0 world units bleed on each side for seamless Fog Glow
TILE_RENDER_W = TILE_CORE_W + 2 * TILE_BLEED  # 2772 px
TILE_CORE_X = TILE_CORE_W / PX_PER_UNIT  # 24.875 world units
TILE_RENDER_X = TILE_RENDER_W / PX_PER_UNIT  # 28.875 world units

STYLE = copy.deepcopy(neon_style.STYLE)
STYLE.update({
    "near_palette": {
        # Neon city (s01-s02)
        "neon_sil": (0.012, 0.005, 0.032, 1.0),
        "neon_sil_dark": (0.007, 0.003, 0.020, 1.0),
        "neon_cyan": (0.04, 0.72, 0.85, 1.0),
        "neon_cyan_dim": (0.02, 0.28, 0.36, 1.0),
        "neon_magenta": (0.78, 0.04, 0.56, 1.0),
        "neon_magenta_dim": (0.30, 0.02, 0.22, 1.0),
        "neon_violet": (0.36, 0.07, 0.76, 1.0),
        "neon_orange": (0.96, 0.04, 0.68, 1.0),
        "neon_orange_dim": (0.48, 0.04, 0.72, 1.0),
        # Industrial (s03-s05 — TRK-NEON: dark indigo metal + magenta/cyan emissive trim)
        "ind_sil": (0.010, 0.005, 0.028, 1.0),
        "ind_sil_dark": (0.005, 0.003, 0.016, 1.0),
        "ind_rust": (0.58, 0.04, 0.96, 1.0),
        "ind_orange": (1.00, 0.02, 0.72, 1.0),
        "ind_orange_dim": (0.00, 0.92, 1.00, 1.0),
        "ind_coolant": (0.00, 0.96, 1.00, 1.0),
        "ind_furnace": (1.00, 0.36, 0.03, 1.0),
        # Data storm (s06-s07)
        "storm_sil": (0.014, 0.032, 0.052, 1.0),
        "storm_sil_dark": (0.008, 0.018, 0.032, 1.0),
        "storm_slate": (0.045, 0.11, 0.17, 1.0),
        "storm_green": (0.22, 0.74, 0.52, 1.0),
        "storm_green_dim": (0.10, 0.34, 0.25, 1.0),
        "storm_cyan": (0.08, 0.38, 0.50, 1.0),
        # Boss arena (s08)
        "boss_sil": (0.045, 0.008, 0.026, 1.0),
        "boss_sil_dark": (0.026, 0.004, 0.015, 1.0),
        "boss_crimson": (0.42, 0.04, 0.16, 1.0),
        "boss_pink": (0.86, 0.20, 0.42, 1.0),
        "boss_pink_dim": (0.38, 0.08, 0.20, 1.0),
    },
    "near_layers": {
        "fill_y": 0.28,
        "sub_fill_y": 0.18,
        "wire_y": -0.06,
        "detail_y": -0.14,
        "fg_y": -0.22,
        "deck_bottom": -5.68,
        "ceil_top": 5.68,
        "wire_base": 0.048,
        "wire_thin": 0.024,
        "wire_bold": 0.062,
        "glare_mix": -0.24,
        "glare_threshold": 0.55,
        "samples": 2,
    },
    "sheet": {
        "width": 1920,
        "height": 1080,
        "margin": 28,
        "gap": 18,
        "pano_h": 190,
        "thumb_w": 452,
        "thumb_h": 254,
    },
})


def npal(name):
    return STYLE["near_palette"][name]


def reset_scene():
    scene = bpy.context.scene
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for datablocks in (bpy.data.meshes, bpy.data.curves, bpy.data.cameras, bpy.data.materials):
        for block in list(datablocks):
            datablocks.remove(block)
    scene.camera = None
    if scene.world:
        scene.world.color = (0.0, 0.0, 0.0)
    return scene


def emission_material(name, rgba_color, strength=1.0):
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


def alpha_emission_material(name, rgba_color, alpha, strength=1.0):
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
    """Subdued, low-contrast near-layer materials so bullets read clearly."""
    return {
        # Neon city
        "neon_sil": emission_material("neon_sil", npal("neon_sil"), 0.85),
        "neon_sil_dark": emission_material("neon_sil_dark", npal("neon_sil_dark"), 0.85),
        "neon_sil_soft": alpha_emission_material("neon_sil_soft", npal("neon_sil"), 0.78, 0.80),
        "neon_cyan": emission_material("neon_cyan", npal("neon_cyan"), 1.65),
        "neon_cyan_dim": emission_material("neon_cyan_dim", npal("neon_cyan_dim"), 0.85),
        "neon_magenta": emission_material("neon_magenta", npal("neon_magenta"), 1.65),
        "neon_magenta_dim": emission_material("neon_magenta_dim", npal("neon_magenta_dim"), 0.85),
        "neon_violet": emission_material("neon_violet", npal("neon_violet"), 1.35),
        "neon_orange": emission_material("neon_orange", npal("neon_orange"), 1.50),
        "neon_orange_dim": emission_material("neon_orange_dim", npal("neon_orange_dim"), 0.85),
        # Industrial (TRK-NEON)
        "ind_sil": emission_material("ind_sil", npal("ind_sil"), 0.85),
        "ind_sil_dark": emission_material("ind_sil_dark", npal("ind_sil_dark"), 0.85),
        "ind_rust": emission_material("ind_rust", npal("ind_rust"), 1.65),
        "ind_orange": emission_material("ind_orange", npal("ind_orange"), 2.85),
        "ind_orange_dim": emission_material("ind_orange_dim", npal("ind_orange_dim"), 2.15),
        "ind_coolant": emission_material("ind_coolant", npal("ind_coolant"), 2.85),
        "ind_furnace": emission_material("ind_furnace", npal("ind_furnace"), 2.40),
        # Data storm
        "storm_sil": emission_material("storm_sil", npal("storm_sil"), 0.90),
        "storm_sil_dark": emission_material("storm_sil_dark", npal("storm_sil_dark"), 0.90),
        "storm_slate": emission_material("storm_slate", npal("storm_slate"), 0.95),
        "storm_green": emission_material("storm_green", npal("storm_green"), 1.45),
        "storm_green_dim": emission_material("storm_green_dim", npal("storm_green_dim"), 0.78),
        "storm_cyan": emission_material("storm_cyan", npal("storm_cyan"), 1.15),
        # Boss arena
        "boss_sil": emission_material("boss_sil", npal("boss_sil"), 0.90),
        "boss_sil_dark": emission_material("boss_sil_dark", npal("boss_sil_dark"), 0.90),
        "boss_crimson": emission_material("boss_crimson", npal("boss_crimson"), 1.25),
        "boss_pink": emission_material("boss_pink", npal("boss_pink"), 1.65),
        "boss_pink_dim": emission_material("boss_pink_dim", npal("boss_pink_dim"), 0.85),
    }


def closed(poly):
    return list(poly) + [poly[0]]


def rect(x0, x1, z0, z1):
    return [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]


def circle(cx, cz, radius, count=24, xradius=None, start=0.0, end=math.tau):
    xr = xradius if xradius is not None else radius
    return [
        (cx + math.cos(start + (end - start) * i / (count - 1)) * xr,
         cz + math.sin(start + (end - start) * i / (count - 1)) * radius)
        for i in range(count)
    ]


class MeshBatcher:
    """Collects 2D polygons per (material, y) into minimal Blender meshes."""

    def __init__(self, mats):
        self.mats = mats
        self.plates = {}  # (mat_key, y) -> (verts, faces)
        self.wires = {}   # (mat_key, radius, y) -> [polyline, ...]

    def add_plate(self, outline, mat_key, y=None):
        yy = STYLE["near_layers"]["fill_y"] if y is None else y
        key = (mat_key, round(yy, 3))
        verts, faces = self.plates.setdefault(key, ([], []))
        base = len(verts)
        for x, z in outline:
            verts.append((float(x), float(yy), float(z)))
        faces.append(tuple(range(base, base + len(outline))))

    def add_wire(self, polylines, mat_key, radius=None, y=None):
        rr = STYLE["near_layers"]["wire_base"] if radius is None else radius
        yy = STYLE["near_layers"]["wire_y"] if y is None else y
        key = (mat_key, round(rr, 4), round(yy, 3))
        bucket = self.wires.setdefault(key, [])
        for poly in polylines:
            if len(poly) >= 2:
                bucket.append(poly)

    def flush(self):
        for idx, ((mat_key, yy), (verts, faces)) in enumerate(self.plates.items()):
            mesh = bpy.data.meshes.new(f"plate_{mat_key}_{idx}")
            mesh.from_pydata(verts, [], faces)
            mesh.materials.append(self.mats[mat_key])
            obj = bpy.data.objects.new(f"plate_{mat_key}_{idx}", mesh)
            bpy.context.collection.objects.link(obj)
        for idx, ((mat_key, rr, yy), polylines) in enumerate(self.wires.items()):
            curve = bpy.data.curves.new(f"wire_{mat_key}_{idx}", "CURVE")
            curve.dimensions = "3D"
            curve.resolution_u = 1
            curve.bevel_depth = rr
            curve.bevel_resolution = STYLE["materials"]["bevel_resolution"]
            for poly in polylines:
                spline = curve.splines.new("POLY")
                spline.points.add(len(poly) - 1)
                for pt, (x, z) in zip(spline.points, poly):
                    pt.co = (float(x), float(yy), float(z), 1.0)
            curve.materials.append(self.mats[mat_key])
            obj = bpy.data.objects.new(f"wire_{mat_key}_{idx}", curve)
            bpy.context.collection.objects.link(obj)


def det_hash(n, seed=17):
    v = math.sin(n * 12.9898 + seed * 78.233) * 43758.5453
    return v - math.floor(v)


def build_neon_city(b):
    """Segments s01_neon_gate [-3..24] and s02_neon_boulevard [24..48]."""
    cfg = STYLE["near_layers"]
    bot = cfg["deck_bottom"]
    r_base = cfg["wire_base"]
    r_thin = cfg["wire_thin"]
    r_bold = cfg["wire_bold"]

    x_start, x_end = -3.0, 48.0
    # Continuous dark silhouette highway deck at bottom (matches bg_l1a_near)
    b.add_plate(rect(x_start, x_end, bot, -4.22), "neon_sil_dark", cfg["fill_y"])
    b.add_plate(rect(x_start, x_end, -4.22, -3.96), "neon_sil", cfg["sub_fill_y"])

    # Horizontal neon rails & deck grid (echoes bg_l1a_near)
    for z in (-5.18, -4.72, -4.22):
        b.add_wire([[(x_start, z), (x_end, z)]], "neon_cyan", r_base * 0.85, cfg["wire_y"])
    for row in range(4):
        z = -5.42 + row * 0.36
        b.add_wire([[(x_start, z), (x_end, z)]], "neon_cyan_dim", r_thin * 0.85, cfg["detail_y"])

    # Diamond cross-braces & tapered pylons along the whole neon highway
    cell = 4.0
    for idx, x0 in enumerate(np.arange(-4.0, 48.0, cell)):
        x1 = x0 + cell
        xm = x0 + cell * 0.5
        b.add_wire([[(x0, -5.18), (xm, -4.22), (x1, -5.18)],
                    [(x0, -4.22), (xm, -5.18), (x1, -4.22)]],
                   "neon_magenta_dim", r_base * 0.65, cfg["detail_y"])

        # Pylons (subdued in bullet lane z > -3.75)
        px = x0 + 0.55
        if -2.0 <= px <= 46.5:
            h_var = 0.28 * det_hash(idx, 11)
            ptop = -2.85 + h_var
            hb, ht = 0.34, 0.17
            pylon = [(px - hb, -5.35), (px + hb, -5.35), (px + ht, ptop), (px - ht, ptop)]
            b.add_plate(pylon, "neon_sil", cfg["sub_fill_y"] - 0.02)
            b.add_wire([closed(pylon)], "neon_violet", r_base * 0.68, cfg["fg_y"])
            b.add_wire([[(px - hb, -4.92), (px + ht, ptop - 0.25)],
                        [(px + hb, -4.92), (px - ht, ptop - 0.25)],
                        [(px, ptop), (px, ptop + 0.42)]],
                       "neon_orange_dim", r_thin * 0.90, cfg["fg_y"] - 0.02)

    # Slung energy cables (low-contrast dim orange/magenta in lower lane)
    for phase, amp, zbase, mat_k in ((0.0, 0.16, -2.95, "neon_orange_dim"),
                                     (math.pi, 0.12, -2.58, "neon_magenta_dim")):
        pts = []
        steps = 200
        for i in range(steps + 1):
            x = x_start + (x_end - x_start) * i / steps
            z = zbase + amp * math.sin(math.tau * x / 8.0 + phase)
            pts.append((x, z))
        b.add_wire([pts], mat_k, r_thin * 0.85, cfg["fg_y"])

    # Landmark: Neon Gate overhead lintel + piers in s01 (x ~ 11..19)
    for gx in (11.8, 18.2):
        pier = [(gx - 0.55, bot), (gx + 0.55, bot), (gx + 0.38, -2.25), (gx - 0.38, -2.25)]
        b.add_plate(pier, "neon_sil_dark", cfg["sub_fill_y"] - 0.04)
        b.add_wire([closed(pier)], "neon_cyan_dim", r_base * 0.72, cfg["fg_y"])
        b.add_wire([[(gx - 0.28, -4.10), (gx - 0.22, -2.45)],
                    [(gx + 0.28, -4.10), (gx + 0.22, -2.45)]],
                   "neon_magenta_dim", r_thin, cfg["fg_y"] - 0.02)
    # Overhead gate header (above bullet lane, z = +4.45..+5.68)
    header = [(11.0, cfg["ceil_top"]), (19.0, cfg["ceil_top"]), (18.2, 4.55), (11.8, 4.55)]
    b.add_plate(header, "neon_sil_dark", cfg["fill_y"])
    b.add_wire([closed(header)], "neon_cyan", r_base * 0.82, cfg["wire_y"])
    b.add_wire([[(12.3, 4.82), (17.7, 4.82)], [(13.0, 5.18), (17.0, 5.18)]],
               "neon_magenta", r_thin * 1.1, cfg["detail_y"])

    # s02_neon_boulevard rooftop parapets & transit gantries (x = 24..46)
    for idx, bx in enumerate(np.arange(25.5, 45.0, 4.8)):
        bw = 1.6 + 0.6 * det_hash(idx, 23)
        bh = 1.15 + 0.45 * det_hash(idx, 29)
        top_z = -4.22 + bh
        parapet = rect(bx - bw * 0.5, bx + bw * 0.5, -4.22, top_z)
        b.add_plate(parapet, "neon_sil_soft", cfg["sub_fill_y"] - 0.03)
        b.add_wire([closed(parapet)], "neon_cyan_dim" if idx % 2 == 0 else "neon_violet",
                   r_thin * 1.1, cfg["detail_y"])
        # Horizontal window slit
        b.add_wire([[(bx - bw * 0.35, top_z - 0.28), (bx + bw * 0.35, top_z - 0.28)]],
                   "neon_magenta_dim", r_thin * 0.75, cfg["fg_y"])

    # Transition seam x = 44..50: industrial gussets & amber chevrons blend into foundry
    for tx in np.arange(44.0, 49.5, 1.5):
        gusset = [(tx, bot), (tx + 0.9, bot), (tx + 0.55, -3.75), (tx + 0.15, -3.75)]
        b.add_plate(gusset, "ind_sil_dark", cfg["sub_fill_y"] - 0.05)
        b.add_wire([closed(gusset)], "ind_orange_dim", r_thin * 0.95, cfg["fg_y"])


def build_industrial(b):
    """Segments s03_foundry_intake [48..72], s04_foundry_stacks [72..96], s05_coolant_trench [96..120]."""
    cfg = STYLE["near_layers"]
    bot = cfg["deck_bottom"]
    top = cfg["ceil_top"]
    r_base = cfg["wire_base"]
    r_thin = cfg["wire_thin"]
    r_bold = cfg["wire_bold"]

    x_start, x_end = 47.5, 120.5

    # Continuous heavy rust-iron floor deck
    b.add_plate(rect(x_start, x_end, bot, -4.08), "ind_sil_dark", cfg["fill_y"])
    b.add_plate(rect(x_start, x_end, -4.08, -3.86), "ind_sil", cfg["sub_fill_y"])
    b.add_wire([[(x_start, -5.22), (x_end, -5.22)],
                [(x_start, -4.55), (x_end, -4.55)],
                [(x_start, -3.92), (x_end, -3.92)]],
               "ind_rust", r_bold * 0.85, cfg["wire_y"])
    b.add_wire([[(x_start, -4.18), (x_end, -4.18)]], "ind_orange", r_thin * 1.15, cfg["detail_y"])

    # Diagonal foundry floor trusses across s03-s05
    cell = 4.0
    for x0 in np.arange(48.0, 120.0, cell):
        x1 = x0 + cell
        xm = x0 + cell * 0.5
        b.add_wire([[(x0, -5.22), (xm, -4.18), (x1, -5.22)],
                    [(x0, -4.18), (xm, -5.22), (x1, -4.18)]],
                   "ind_orange_dim", r_base * 0.62, cfg["detail_y"])

    # Overhead industrial ceiling structure ramps in during s03 (x=54..60), runs through s05, exits in s06
    ceil_poly = [
        (53.5, top), (126.5, top), (124.5, 4.45),
        (120.0, 4.18), (96.0, 4.18),
        (94.0, 4.38), (72.0, 4.38),
        (60.0, 4.55), (55.5, 4.85),
    ]
    b.add_plate(ceil_poly, "ind_sil_dark", cfg["fill_y"])
    b.add_wire([[(55.5, 4.85), (60.0, 4.55), (72.0, 4.38), (94.0, 4.38), (96.0, 4.18), (120.0, 4.18), (124.5, 4.45)]],
               "ind_rust", r_bold * 0.80, cfg["wire_y"])
    b.add_wire([[(60.0, 4.72), (120.0, 4.72)]], "ind_orange_dim", r_thin * 1.1, cfg["detail_y"])

    # s03_foundry_intake: intake louver housings & heavy horizontal ducts (x = 48..72)
    for idx, ix in enumerate(np.arange(50.0, 71.0, 5.2)):
        duct = rect(ix - 1.5, ix + 1.5, -4.08, -3.35)
        b.add_plate(duct, "ind_sil", cfg["sub_fill_y"] - 0.02)
        b.add_wire([closed(duct)], "ind_rust", r_base * 0.65, cfg["fg_y"])
        for lv in range(3):
            lz = -3.92 + lv * 0.18
            b.add_wire([[(ix - 1.15, lz), (ix + 1.15, lz)]], "ind_orange_dim", r_thin * 0.85, cfg["fg_y"] - 0.02)
        # Overhead intake rib
        if ix > 57.0:
            rib = rect(ix - 0.45, ix + 0.45, 4.32, top)
            b.add_plate(rib, "ind_sil", cfg["sub_fill_y"] - 0.02)
            b.add_wire([closed(rib)], "ind_orange_dim", r_thin, cfg["fg_y"])

    # s04_foundry_stacks: smokestack bases, vertical manifolds, hanging cables (x = 72..96)
    for idx, sx in enumerate(np.arange(74.0, 95.0, 4.6)):
        sw = 1.05 + 0.35 * det_hash(idx, 41)
        sh = 1.05 + 0.55 * det_hash(idx, 43)
        stack = [(sx - sw * 0.55, -4.08), (sx + sw * 0.55, -4.08),
                 (sx + sw * 0.40, -4.08 + sh), (sx - sw * 0.40, -4.08 + sh)]
        b.add_plate(stack, "ind_sil", cfg["sub_fill_y"] - 0.02)
        b.add_wire([closed(stack)], "ind_rust", r_base * 0.68, cfg["fg_y"])
        # Crown lip & amber beacon
        cz = -4.08 + sh
        b.add_wire([[(sx - sw * 0.48, cz), (sx + sw * 0.48, cz)],
                    [(sx - sw * 0.45, cz - 0.22), (sx + sw * 0.45, cz - 0.22)]],
                   "ind_orange_dim", r_thin * 1.1, cfg["fg_y"] - 0.02)
        b.add_plate(circle(sx, cz + 0.14, 0.085, 12), "ind_furnace", cfg["fg_y"] - 0.03)

        # Hanging overhead cables (short, staying above z = +3.65 to keep bullet lane clean)
        hx = sx + 1.6
        hlen = 0.62 + 0.22 * det_hash(idx, 47)
        b.add_wire([[(hx, 4.38), (hx + 0.14, 4.38 - hlen * 0.5), (hx - 0.06, 4.38 - hlen)],
                    [(hx - 0.16, 4.38 - hlen), (hx + 0.16, 4.38 - hlen)]],
                   "ind_orange_dim", r_thin * 0.90, cfg["fg_y"])

    # s05_coolant_trench: insulated twin coolant pipes top & bottom (x = 96..120)
    b.add_plate(rect(96.0, 120.0, -3.92, -3.48), "ind_sil", cfg["sub_fill_y"] - 0.02)
    b.add_wire([[(96.0, -3.52), (120.0, -3.52)], [(96.0, -3.84), (120.0, -3.84)]],
               "ind_coolant", r_thin * 1.05, cfg["fg_y"])
    b.add_plate(rect(96.0, 120.0, 3.92, 4.28), "ind_sil", cfg["sub_fill_y"] - 0.02)
    b.add_wire([[(96.0, 3.94), (120.0, 3.94)], [(96.0, 4.24), (120.0, 4.24)]],
               "ind_coolant", r_thin * 1.05, cfg["fg_y"])

    for idx, vx in enumerate(np.arange(97.5, 119.5, 3.6)):
        # Pipe flange collars top & bottom
        for z0, z1 in ((-4.02, -3.38), (3.82, 4.38)):
            flange = rect(vx - 0.22, vx + 0.22, z0, z1)
            b.add_plate(flange, "ind_sil_dark", cfg["fg_y"] + 0.04)
            b.add_wire([closed(flange)], "ind_orange_dim" if idx % 2 == 0 else "ind_coolant",
                       r_thin * 0.90, cfg["fg_y"] - 0.02)


def build_data_storm(b):
    """Segments s06_storm_front [120..144] and s07_storm_eye [144..168]."""
    cfg = STYLE["near_layers"]
    bot = cfg["deck_bottom"]
    r_base = cfg["wire_base"]
    r_thin = cfg["wire_thin"]
    r_bold = cfg["wire_bold"]

    x_start, x_end = 119.5, 168.5

    # Wet-slate data conduit deck
    b.add_plate(rect(x_start, x_end, bot, -4.18), "storm_sil_dark", cfg["fill_y"])
    b.add_plate(rect(x_start, x_end, -4.18, -3.98), "storm_sil", cfg["sub_fill_y"])
    b.add_wire([[(x_start, -5.20), (x_end, -5.20)],
                [(x_start, -4.58), (x_end, -4.58)],
                [(x_start, -4.02), (x_end, -4.02)]],
               "storm_slate", r_bold * 0.78, cfg["wire_y"])
    b.add_wire([[(x_start, -4.26), (x_end, -4.26)]], "storm_green", r_thin * 1.05, cfg["detail_y"])

    # Angular data-truss lattice along bottom
    cell = 4.0
    for idx, x0 in enumerate(np.arange(120.0, 168.0, cell)):
        x1 = x0 + cell
        xm = x0 + cell * 0.5
        b.add_wire([[(x0, -5.20), (xm, -4.26), (x1, -5.20)]],
                   "storm_cyan", r_thin * 1.15, cfg["detail_y"])
        # Pulse node markers
        b.add_plate(rect(xm - 0.25, xm + 0.25, -4.42, -4.14), "storm_green_dim", cfg["fg_y"])

    # s06_storm_front: angled relay pylons & fractured conduit bridges (x = 121..144)
    for idx, px in enumerate(np.arange(122.0, 143.5, 4.4)):
        tilt = 0.28 if idx % 2 == 0 else -0.22
        h = 1.25 + 0.45 * det_hash(idx, 61)
        pylon = [(px - 0.36, -4.18), (px + 0.36, -4.18),
                 (px + 0.18 + tilt, -4.18 + h), (px - 0.18 + tilt, -4.18 + h)]
        b.add_plate(pylon, "storm_sil", cfg["sub_fill_y"] - 0.02)
        b.add_wire([closed(pylon)], "storm_cyan", r_thin * 1.15, cfg["fg_y"])
        # Antenna mast
        tx = px + tilt
        tz = -4.18 + h
        b.add_wire([[(tx, tz), (tx + tilt * 0.5, tz + 0.52)],
                    [(tx - 0.24, tz + 0.25), (tx + 0.24, tz + 0.25)]],
                   "storm_green_dim", r_thin * 0.85, cfg["fg_y"] - 0.02)

    # s07_storm_eye: sleek open-sky sensor masts & low-slung fiber cables (x = 144..166)
    for idx, mx in enumerate(np.arange(146.0, 166.0, 5.0)):
        h = 1.35 + 0.55 * det_hash(idx, 73)
        base_blk = rect(mx - 0.48, mx + 0.48, -4.18, -3.55)
        b.add_plate(base_blk, "storm_sil", cfg["sub_fill_y"] - 0.02)
        b.add_wire([closed(base_blk)], "storm_slate", r_thin * 1.15, cfg["fg_y"])
        b.add_wire([[(mx, -3.55), (mx, -3.55 + h)],
                    [(mx - 0.28, -3.55 + h * 0.55), (mx + 0.28, -3.55 + h * 0.55)]],
                   "storm_green_dim", r_thin * 0.90, cfg["fg_y"] - 0.02)
        b.add_plate(circle(mx, -3.55 + h + 0.06, 0.075, 10), "storm_green", cfg["fg_y"] - 0.03)

    # Fiber-optic cables spanning storm eye
    pts = []
    for i in range(121):
        x = 120.0 + 48.0 * i / 120.0
        z = -3.30 + 0.15 * math.sin(math.tau * x / 10.0)
        pts.append((x, z))
    b.add_wire([pts], "storm_green_dim", r_thin * 0.80, cfg["fg_y"])

    # Transition seam x = 164..169: wine-maroon armor plates introduce the Core Arena
    for tx in np.arange(164.0, 168.5, 1.5):
        plate_poly = [(tx, bot), (tx + 0.95, bot), (tx + 0.65, -3.82), (tx + 0.15, -3.82)]
        b.add_plate(plate_poly, "boss_sil_dark", cfg["sub_fill_y"] - 0.04)
        b.add_wire([closed(plate_poly)], "boss_pink_dim", r_thin * 0.90, cfg["fg_y"])


def build_boss_arena(b):
    """Segment s08_core_arena [168..200]. Parked boss camera views x in [177..197], center 187."""
    cfg = STYLE["near_layers"]
    bot = cfg["deck_bottom"]
    top = cfg["ceil_top"]
    r_base = cfg["wire_base"]
    r_thin = cfg["wire_thin"]
    r_bold = cfg["wire_bold"]

    x_start, x_end = 167.5, 200.5
    center_x = 187.0

    # Armored wine-maroon arena deck
    b.add_plate(rect(x_start, x_end, bot, -4.24), "boss_sil_dark", cfg["fill_y"])
    b.add_plate(rect(x_start, x_end, -4.24, -4.02), "boss_sil", cfg["sub_fill_y"])
    b.add_wire([[(x_start, -5.24), (x_end, -5.24)],
                [(x_start, -4.64), (x_end, -4.64)],
                [(x_start, -4.06), (x_end, -4.06)]],
               "boss_crimson", r_bold * 0.82, cfg["wire_y"])
    b.add_wire([[(x_start, -4.32), (x_end, -4.32)]], "boss_pink", r_thin * 1.15, cfg["detail_y"])

    # Symmetrical deck ribs centered on x = 187.0
    for dx in np.arange(-18.0, 14.0, 3.0):
        rx = center_x + dx
        b.add_wire([[(rx - 0.8, -5.24), (rx, -4.32), (rx + 0.8, -5.24)]],
                   "boss_pink_dim", r_thin * 1.05, cfg["detail_y"])

    # Symmetrical flanking reactor buttresses at x = 178.2 and x = 195.8 (edges of parked view)
    for side in (-1.0, 1.0):
        bx = center_x + side * 8.8
        buttress = [
            (bx - 0.95, bot), (bx + 0.95, bot),
            (bx + 0.55 - side * 0.25, -2.65), (bx - 0.55 - side * 0.25, -2.65),
        ]
        b.add_plate(buttress, "boss_sil", cfg["sub_fill_y"] - 0.03)
        b.add_wire([closed(buttress)], "boss_crimson", r_base * 0.72, cfg["fg_y"])
        b.add_wire([[(bx - 0.35, -3.95), (bx - 0.25 - side * 0.15, -2.85)],
                    [(bx + 0.35, -3.95), (bx + 0.25 - side * 0.15, -2.85)]],
                   "boss_pink_dim", r_thin * 0.95, cfg["fg_y"] - 0.02)

        # Symmetrical overhead arena crown trusses at top corners (above bullet lane, z >= +4.55)
        cx0 = center_x + side * 4.5
        cx1 = center_x + side * 11.5
        lo, hi = min(cx0, cx1), max(cx0, cx1)
        crown = [(lo, top), (hi, top), (hi - (0.6 if side > 0 else 0.0), 4.62), (lo + (0.0 if side > 0 else 0.6), 4.62)]
        b.add_plate(crown, "boss_sil_dark", cfg["fill_y"])
        b.add_wire([closed(crown)], "boss_crimson", r_base * 0.78, cfg["wire_y"])
        b.add_wire([[(lo + 0.8, 4.92), (hi - 0.8, 4.92)]], "boss_pink", r_thin * 1.05, cfg["detail_y"])

    # Central boss pedestal accent directly below arena center (x = 187.0)
    ped = [(center_x - 2.6, -4.06), (center_x + 2.6, -4.06),
           (center_x + 2.0, -3.62), (center_x - 2.0, -3.62)]
    b.add_plate(ped, "boss_sil", cfg["sub_fill_y"] - 0.03)
    b.add_wire([closed(ped)], "boss_pink_dim", r_thin * 1.15, cfg["fg_y"])
    b.add_wire([[(center_x - 1.5, -3.82), (center_x + 1.5, -3.82)]], "boss_pink", r_thin, cfg["fg_y"] - 0.02)


def setup_camera_and_render(tile_render_w, tile_render_h, ortho_width):
    scene = bpy.context.scene
    cam_data = bpy.data.cameras.new("near_ortho_cam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = ortho_width
    cam_data.clip_start = 0.01
    cam_data.clip_end = 100.0
    cam = bpy.data.objects.new("near_ortho_cam", cam_data)
    bpy.context.collection.objects.link(cam)
    cam.location = (0.0, -STYLE["camera"]["distance"], 0.0)
    direction = Vector((0.0, 0.0, 0.0)) - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam

    scene.render.engine = STYLE["render"]["engine"]
    scene.eevee.taa_render_samples = STYLE["near_layers"]["samples"]
    scene.render.resolution_x = tile_render_w
    scene.render.resolution_y = tile_render_h
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    scene.render.film_transparent = True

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
        rl = nodes.new("CompositorNodeRLayers")
        glare = nodes.new("CompositorNodeGlare")
        glare.glare_type = STYLE["render"]["glare_type"]
        glare.quality = STYLE["render"]["glare_quality"]
        glare.threshold = STYLE["near_layers"]["glare_threshold"]
        glare.size = STYLE["render"]["glare_size"]
        glare.mix = STYLE["near_layers"]["glare_mix"]
        comp = nodes.new("CompositorNodeComposite")
        scene.node_tree.links.new(rl.outputs["Image"], glare.inputs["Image"])
        scene.node_tree.links.new(glare.outputs["Image"], comp.inputs["Image"])

    return cam


def load_image_array(path):
    img = bpy.data.images.load(path, check_existing=False)
    arr = np.empty(len(img.pixels), dtype=np.float32)
    img.pixels.foreach_get(arr)
    arr = arr.reshape((img.size[1], img.size[0], 4)).copy()
    bpy.data.images.remove(img)
    return arr


def save_image_array(path, arr):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    arr_f = np.clip(arr, 0.0, 1.0).astype(np.float32)
    img = bpy.data.images.new(os.path.basename(path), width=arr_f.shape[1], height=arr_f.shape[0], alpha=True)
    img.pixels.foreach_set(arr_f.reshape(-1))
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


def resize_area_or_nearest(arr, width, height):
    ys = np.linspace(0, arr.shape[0] - 1, height).astype(np.int32)
    xs = np.linspace(0, arr.shape[1] - 1, width).astype(np.int32)
    return arr[ys][:, xs]


def composite(dst, src, xpos, ypos):
    x0, y0 = int(xpos), int(ypos)
    x1, y1 = x0 + src.shape[1], y0 + src.shape[0]
    dx0, dy0 = max(0, x0), max(0, y0)
    dx1, dy1 = min(dst.shape[1], x1), min(dst.shape[0], y1)
    if dx0 >= dx1 or dy0 >= dy1:
        return
    sx0, sy0 = dx0 - x0, dy0 - y0
    sub = src[sy0:sy0 + (dy1 - dy0), sx0:sx0 + (dx1 - dx0)]
    region = dst[dy0:dy1, dx0:dx1]
    alpha = sub[..., 3:4]
    region[..., :3] = sub[..., :3] * alpha + region[..., :3] * (1.0 - alpha)
    region[..., 3:4] = alpha + region[..., 3:4] * (1.0 - alpha)


def draw_rect(dst, x0, y0, x1, y1, rgba_color):
    x0, x1 = sorted((int(x0), int(x1)))
    y0, y1 = sorted((int(y0), int(y1)))
    x0, y0 = max(0, x0), max(0, y0)
    x1, y1 = min(dst.shape[1], x1), min(dst.shape[0], y1)
    if x0 >= x1 or y0 >= y1:
        return
    src = np.zeros((y1 - y0, x1 - x0, 4), dtype=np.float32)
    src[:, :] = rgba_color
    composite(dst, src, x0, y0)


def framed_panel(canvas, x, y, width, height, accent):
    draw_rect(canvas, x - 4, y - 4, x + width + 4, y + height + 4, (0.015, 0.010, 0.028, 0.92))
    draw_rect(canvas, x - 2, y + height + 1, x + width + 2, y + height + 3, accent)
    draw_rect(canvas, x - 2, y - 3, x + width + 2, y - 1, accent)


def build_contact_sheet(pano_u8, chunks):
    sh = STYLE["sheet"]
    width, height = sh["width"], sh["height"]
    canvas = np.zeros((height, width, 4), dtype=np.float32)
    top_col = np.array((0.020, 0.008, 0.048), dtype=np.float32)
    bot_col = np.array((0.004, 0.002, 0.012), dtype=np.float32)
    t = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    canvas[..., :3] = bot_col * (1.0 - t) + top_col * t
    canvas[..., 3] = 1.0

    # Subtle background grid so transparent areas read clearly
    for yy in range(0, height, 48):
        canvas[yy:yy + 1, :, :3] += np.array((0.0, 0.03, 0.04), dtype=np.float32)
    for xx in range(0, width, 64):
        canvas[:, xx:xx + 1, :3] += np.array((0.03, 0.0, 0.03), dtype=np.float32)

    margin = sh["margin"]
    gap = sh["gap"]

    # Top strip: full continuous panorama overview (left to right s01..s08)
    pano_w = width - 2 * margin
    pano_h = sh["pano_h"]
    pano_y = height - margin - pano_h
    framed_panel(canvas, margin, pano_y, pano_w, pano_h, npal("neon_cyan"))
    pano_f = pano_u8.astype(np.float32) / 255.0
    pano_thumb = resize_area_or_nearest(pano_f, pano_w, pano_h)
    composite(canvas, pano_thumb, margin, pano_y)

    # Two rows of 4 chunks in track order left-to-right (s01..s04 top, s05..s08 bottom)
    thumb_w = sh["thumb_w"]
    thumb_h = sh["thumb_h"]
    row_ys = (pano_y - gap - 28 - thumb_h, pano_y - 2 * gap - 56 - 2 * thumb_h)
    biome_accents = {
        "neon city": npal("neon_cyan"),
        "industrial": npal("ind_orange"),
        "data storm": npal("storm_green"),
        "boss arena": npal("boss_pink"),
    }
    for i, ((seg_id, biome), chunk_u8) in enumerate(zip(SEGMENTS, chunks)):
        row = i // 4
        col = i % 4
        xpos = margin + col * (thumb_w + gap)
        ypos = row_ys[row]
        framed_panel(canvas, xpos, ypos, thumb_w, thumb_h, biome_accents[biome])
        chunk_f = chunk_u8.astype(np.float32) / 255.0
        thumb = resize_area_or_nearest(chunk_f, thumb_w, thumb_h)
        composite(canvas, thumb, xpos, ypos)

    sheet_path = os.path.join(BUILD_OUT_DIR, "contact_sheet.png")
    save_image_array(sheet_path, canvas)
    print(f"[trk_near] wrote {sheet_path}", flush=True)


def build_near_panorama():
    t0 = time.time()
    reset_scene()
    mats = make_materials()
    batcher = MeshBatcher(mats)

    build_neon_city(batcher)
    build_industrial(batcher)
    build_data_storm(batcher)
    build_boss_arena(batcher)
    batcher.flush()

    cam = setup_camera_and_render(TILE_RENDER_W, ART_HEIGHT, TILE_RENDER_X)
    pano_u8 = np.zeros((ART_HEIGHT, PANO_WIDTH_ART, 4), dtype=np.uint8)

    with tempfile.TemporaryDirectory(prefix="trk-near-tiles-") as tmpdir:
        tile_path = os.path.join(tmpdir, "tile.png")
        bpy.context.scene.render.filepath = tile_path
        for t in range(TILE_COUNT):
            cx = PANO_START_X + (t + 0.5) * TILE_CORE_X
            cam.location.x = cx
            print(f"[trk_near] rendering tile {t + 1}/{TILE_COUNT} (cx={cx:.3f})", flush=True)
            bpy.ops.render.render(write_still=True)
            tile_f = load_image_array(tile_path)
            core_f = tile_f[:, TILE_BLEED:TILE_BLEED + TILE_CORE_W, :]
            core_u8 = np.clip(np.round(core_f * 255.0), 0, 255).astype(np.uint8)
            x0 = t * TILE_CORE_W
            pano_u8[:, x0:x0 + TILE_CORE_W, :] = core_u8

    chunks = []
    for i, (seg_id, _biome) in enumerate(SEGMENTS):
        start_px = i * STEP_ART
        width_px = LAST_CHUNK_W if i == len(SEGMENTS) - 1 else CHUNK_W
        chunk_u8 = pano_u8[:, start_px:start_px + width_px, :]
        chunks.append(chunk_u8)
        out_path = os.path.join(TRACK_OUT_DIR, seg_id, "near.png")
        save_image_array(out_path, chunk_u8.astype(np.float32) / 255.0)
        print(f"[trk_near] wrote {out_path} ({width_px}x{ART_HEIGHT})", flush=True)

    build_contact_sheet(pano_u8, chunks)
    elapsed = time.time() - t0
    print(f"[trk_near] complete in {elapsed:.1f}s", flush=True)


BUILDERS = {
    "near": build_near_panorama,
}


def main():
    os.makedirs(TRACK_OUT_DIR, exist_ok=True)
    os.makedirs(BUILD_OUT_DIR, exist_ok=True)
    BUILDERS["near"]()


if __name__ == "__main__":
    main()
