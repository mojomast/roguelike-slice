"""Procedural Level 1 (Neon Reef) boss-fight parallax backdrop builder.

Renders three crisp pixel-art layers used while a boss is on screen:
  - far.png  : 1920x1080 RGBA transparent seamless horizontal loop tile
               (dark coral-and-circuit trench wall, magenta/cyan sky traces,
               distant pulsing beacons)
  - mid.png  : 1920x1080 RGBA transparent seamless horizontal loop tile
               (giant neon coral spires, cables and broken reef machinery)
  - near.png : 1920x1080 RGBA transparent seamless horizontal loop tile
               (chunky foreground coral branches and cables framing top/bottom)
  - contact_sheet.png : 1920x1080 RGBA 2x2 overview (far, mid, near, composite)

The renderer is deliberately low resolution (480x270, then 4x nearest-neighbour)
with binary alpha and quantized colour. That keeps the edges hard and the palette
limited like pixel art, while Blender still supplies deterministic orthographic
geometry. No textures, addons, network access, or external inputs are used.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level1/boss_bg/build.py

Set LEVEL1_BOSS_BG_OUT to redirect output to a custom directory.
"""
import copy
import importlib.util
import math
import os
import sys
import tempfile
import time

import bpy
import numpy as np

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "..", ".."))
SHARED_DIR = os.path.join(REPO_ROOT, "assets", "level1", "_shared")
if SHARED_DIR not in sys.path:
    sys.path.insert(0, SHARED_DIR)
import neon_style  # noqa: E402


def load_helper_module(module_name, relative_path):
    """Import a prior art build script for its helpers without running its main()."""
    path = os.path.join(REPO_ROOT, *relative_path.split("/"))
    spec = importlib.util.spec_from_file_location(module_name, path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


# ART-L4BOSSBG/ART-L3BOSSBG established this orthographic emission-render and
# image IO pipeline. Importing keeps this ticket from editing or forking them.
L4_HELPERS = load_helper_module("art_l4bossbg_helpers", "assets/level4/boss_bg/build.py")

ENV_OUT = os.environ.get("LEVEL1_BOSS_BG_OUT")
OUT_DIR = os.path.abspath(ENV_OUT) if ENV_OUT else SCRIPT_DIR

# ---------------------------------------------------------------------------
# Data-driven geometry, scale, palette, and render constants
# ---------------------------------------------------------------------------
ART_WIDTH = 1920
ART_HEIGHT = 1080
PIXEL_SCALE = 4
LOW_WIDTH = ART_WIDTH // PIXEL_SCALE
LOW_HEIGHT = ART_HEIGHT // PIXEL_SCALE
WORLD_W = 20.0
WORLD_H = 11.25
HALF_W = WORLD_W * 0.5
HALF_H = WORLD_H * 0.5
LAYERS = ("far", "mid", "near")

EXPECTED_SIZES = {
    "far": (ART_WIDTH, ART_HEIGHT),
    "mid": (ART_WIDTH, ART_HEIGHT),
    "near": (ART_WIDTH, ART_HEIGHT),
    "contact_sheet": (ART_WIDTH, ART_HEIGHT),
}

SEED_FAR = 101
SEED_MID = 211
SEED_NEAR = 307

# Shared depth planes. The camera sits at negative Y, so smaller Y is nearer.
Y_BACK = 0.48
Y_FILL = 0.34
Y_MID = 0.20
Y_LINE = 0.02
Y_DETAIL = -0.10
Y_FRONT = -0.20

STYLE = copy.deepcopy(neon_style.STYLE)
STYLE.update({
    "boss_palette": {
        # Dark negative-space trench and silhouette family
        "abyss": (0.002, 0.001, 0.008, 1.0),
        "trench_dark": (0.007, 0.003, 0.022, 1.0),
        "trench_mid": (0.016, 0.007, 0.052, 1.0),
        "trench_edge": (0.035, 0.012, 0.095, 1.0),
        "coral_shadow": (0.018, 0.002, 0.034, 1.0),
        "coral_mid": (0.060, 0.006, 0.105, 1.0),
        "coral_lit": (0.145, 0.012, 0.190, 1.0),
        # Broken reef machinery: cold blue-black metal with violet edges
        "machine_dark": (0.010, 0.018, 0.038, 1.0),
        "machine_mid": (0.028, 0.054, 0.088, 1.0),
        "machine_edge": (0.060, 0.100, 0.150, 1.0),
        # Neon accents in the level 1 cyan/magenta/violet family, dimmed for bullets
        "cyan_dim": (0.000, 0.130, 0.175, 1.0),
        "cyan_mid": (0.000, 0.360, 0.480, 1.0),
        "cyan_hot": (0.080, 0.760, 0.900, 1.0),
        "magenta_dim": (0.145, 0.002, 0.095, 1.0),
        "magenta_mid": (0.430, 0.006, 0.250, 1.0),
        "pink_hot": (0.820, 0.025, 0.480, 1.0),
        "violet_dim": (0.070, 0.010, 0.190, 1.0),
        "violet_mid": (0.220, 0.030, 0.520, 1.0),
        "amber_beacon": (0.900, 0.260, 0.025, 1.0),
        "white_star": (0.560, 0.800, 0.920, 1.0),
    },
    "pixel_render": {
        "samples": 2,
        "alpha_threshold": 0.32,
        "color_levels": 9,
        "top_margin_pixels": 2,
    },
    "far_layout": {
        "ridge_cells": 32,
        "ridge_base_z": -0.25,
        "ridge_amp": 0.95,
        "ridge_bottom_z": -5.90,
        "sky_lane_count": 5,
        "circuit_step_x": 1.25,
        "beacon_xs": (-8.6, -4.2, 0.0, 4.2, 8.6),
        "relief_count": 12,
    },
    "mid_layout": {
        "spire_xs": (-7.8, -3.9, 0.0, 3.9, 7.8),
        "spire_base_z": -5.55,
        "machine_centres": (-5.8, 5.8),
        "cable_rows": (3.78, 3.22),
    },
    "near_layout": {
        "top_edge_z": 5.85,
        "top_inner_z": 3.48,
        "bottom_edge_z": -5.85,
        "bottom_inner_z": -3.48,
        "coral_xs": (-9.0, -5.4, -1.8, 1.8, 5.4, 9.0),
    },
    "sheet": {
        "width": ART_WIDTH,
        "height": ART_HEIGHT,
        "margin": 28,
        "gap_x": 22,
        "gap_y": 22,
    },
})


def pal(name):
    return STYLE["boss_palette"][name]


def det_hash(seed, idx):
    """Deterministic pseudo-random float in [0, 1)."""
    val = math.sin(seed * 127.1 + idx * 311.7) * 43758.5453123
    return val - math.floor(val)


def det_range(seed, idx, lo, hi):
    return lo + (hi - lo) * det_hash(seed, idx)


def periodic_noise(x, cells, seed):
    """Periodic linear value noise over one WORLD_W tile; endpoints match exactly."""
    position = ((x + HALF_W) / WORLD_W * cells) % cells
    cell = int(math.floor(position))
    frac = position - cell
    h0 = det_hash(seed, cell % cells)
    h1 = det_hash(seed, (cell + 1) % cells)
    return h0 * (1.0 - frac) + h1 * frac


def shifted(points, dx):
    return [(x + dx, z) for x, z in points]


def closed(points):
    return list(points) + [points[0]]


def rect(x0, x1, z0, z1):
    return [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]


def ellipse_poly(cx, cz, rx, rz, count=12, start=0.0, end=math.tau):
    if abs((end - start) - math.tau) < 1e-5:
        return [
            (cx + math.cos(start + math.tau * i / count) * rx,
             cz + math.sin(start + math.tau * i / count) * rz)
            for i in range(count)
        ]
    return [
        (cx + math.cos(start + (end - start) * i / max(1, count - 1)) * rx,
         cz + math.sin(start + (end - start) * i / max(1, count - 1)) * rz)
        for i in range(count)
    ]


def arc_points(cx, cz, rx, rz, a0, a1, count=16):
    return [
        (cx + math.cos(a0 + (a1 - a0) * i / max(1, count - 1)) * rx,
         cz + math.sin(a0 + (a1 - a0) * i / max(1, count - 1)) * rz)
        for i in range(count)
    ]


def catenary_points(x0, z0, x1, z1, sag, count=24):
    pts = []
    for i in range(count):
        t = i / max(1, count - 1)
        x = x0 + (x1 - x0) * t
        z = z0 + (z1 - z0) * t - sag * math.sin(math.pi * t)
        pts.append((x, z))
    return pts


def segment_poly(p0, p1, w0, w1):
    """Chunky tapered quadrilateral between two XZ points."""
    x0, z0 = p0
    x1, z1 = p1
    dx, dz = x1 - x0, z1 - z0
    length = max(math.hypot(dx, dz), 1e-5)
    nx, nz = -dz / length, dx / length
    return [
        (x0 + nx * w0 * 0.5, z0 + nz * w0 * 0.5),
        (x1 + nx * w1 * 0.5, z1 + nz * w1 * 0.5),
        (x1 - nx * w1 * 0.5, z1 - nz * w1 * 0.5),
        (x0 - nx * w0 * 0.5, z0 - nz * w0 * 0.5),
    ]


def square(cx, cz, half):
    return rect(cx - half, cx + half, cz - half, cz + half)


class PixelBatcher:
    """Collect flat XZ polygons and low-resolution beveled wires into few objects."""

    def __init__(self, mats):
        self.mats = mats
        self.plates = {}
        self.wires = {}

    def add_plate(self, points, mat_key, y=Y_FILL):
        if len(points) < 3:
            return
        key = (mat_key, round(float(y), 3))
        verts, faces = self.plates.setdefault(key, ([], []))
        base = len(verts)
        for x, z in points:
            verts.append((float(x), float(y), float(z)))
        faces.append(tuple(range(base, base + len(points))))

    def add_wire(self, polylines, mat_key, radius=0.04, y=Y_LINE):
        key = (mat_key, round(float(radius), 4), round(float(y), 3))
        bucket = self.wires.setdefault(key, [])
        for poly in polylines:
            if len(poly) >= 2:
                bucket.append(list(poly))

    def flush(self):
        for idx, ((mat_key, _yy), (verts, faces)) in enumerate(self.plates.items()):
            mesh = bpy.data.meshes.new(f"l1boss_plate_{mat_key}_{idx}")
            mesh.from_pydata(verts, [], faces)
            mesh.materials.append(self.mats[mat_key])
            obj = bpy.data.objects.new(f"l1boss_plate_{mat_key}_{idx}", mesh)
            bpy.context.collection.objects.link(obj)
        for idx, ((mat_key, radius, yy), polylines) in enumerate(self.wires.items()):
            curve = bpy.data.curves.new(f"l1boss_wire_{mat_key}_{idx}", "CURVE")
            curve.dimensions = "3D"
            curve.resolution_u = 1
            curve.bevel_depth = radius
            # Bevel resolution zero is intentionally blocky; it survives pixel snapping well.
            curve.bevel_resolution = 0
            curve.use_fill_caps = True
            for poly in polylines:
                spline = curve.splines.new("POLY")
                spline.points.add(len(poly) - 1)
                for p_idx, (x, z) in enumerate(poly):
                    spline.points[p_idx].co = (float(x), float(yy), float(z), 1.0)
            curve.materials.append(self.mats[mat_key])
            obj = bpy.data.objects.new(f"l1boss_wire_{mat_key}_{idx}", curve)
            bpy.context.collection.objects.link(obj)


def add_periodic_plate(batcher, points, mat_key, y=Y_FILL):
    for dx in (-WORLD_W, 0.0, WORLD_W):
        batcher.add_plate(shifted(points, dx), mat_key, y)


def add_periodic_wire(batcher, polylines, mat_key, radius=0.04, y=Y_LINE):
    for dx in (-WORLD_W, 0.0, WORLD_W):
        batcher.add_wire([shifted(poly, dx) for poly in polylines], mat_key, radius, y)


def make_materials():
    return {
        key: L4_HELPERS.emission_material("l1boss_" + key, rgba, 1.0)
        for key, rgba in STYLE["boss_palette"].items()
    }


def add_tapered_path(batcher, points, widths, fill_key, y, joint_key=None):
    """Overlapping tapered angular segments with chunky low-side joints."""
    for idx in range(len(points) - 1):
        batcher.add_plate(segment_poly(points[idx], points[idx + 1], widths[idx], widths[idx + 1]), fill_key, y)
        if joint_key and idx + 1 < len(points) - 1:
            r = widths[idx + 1] * 0.48
            batcher.add_plate(ellipse_poly(points[idx + 1][0], points[idx + 1][1], r, r, 8), joint_key, y - 0.012)


def add_coral_branch(batcher, x, z, angle, length, width, depth, seed, idx, y=Y_MID, far=False):
    """Recursive angular coral branch: dark filled silhouette plus neon rim strokes."""
    x1 = x + math.cos(angle) * length
    z1 = z + math.sin(angle) * length
    fill = "coral_shadow" if depth > 1 else "coral_mid"
    batcher.add_plate(segment_poly((x, z), (x1, z1), width, width * 0.68), fill, y)

    # Hard rim light: cyan on right-facing edges, pink on left/upward edges.
    rim_key = "cyan_mid" if math.cos(angle) >= 0.0 else "magenta_mid"
    inset = width * 0.20
    rim_line = [(x, z + inset * 0.25), (x1, z1 + inset * 0.25)]
    rim_radius = max(0.018 if far else 0.026, width * 0.095)
    batcher.add_wire([rim_line], rim_key, radius=rim_radius, y=y - 0.075)

    # Pixel-hot square node at a branch fork; sparse enough to read as coral polyps.
    if depth > 0 and idx % 2 == 0:
        node_r = width * (0.22 if far else 0.26)
        batcher.add_plate(square(x1, z1, node_r), "violet_mid", y - 0.025)

    if depth <= 0:
        tip = square(x1, z1, max(width * 0.22, 0.045 if far else 0.065))
        batcher.add_plate(tip, "pink_hot" if idx % 3 == 0 else "cyan_mid", y - 0.09)
        return

    branch_count = 2 if depth >= 2 else (1 + (idx % 2))
    for branch_idx in range(branch_count):
        side = -1.0 if branch_idx == 0 else 1.0
        spread = det_range(seed, idx * 17 + branch_idx, 0.38, 0.72) * side
        lean = det_range(seed, idx * 23 + branch_idx, -0.14, 0.14)
        next_angle = angle + spread + lean
        next_len = length * det_range(seed, idx * 31 + branch_idx, 0.56, 0.72)
        next_width = width * det_range(seed, idx * 37 + branch_idx, 0.55, 0.70)
        add_coral_branch(
            batcher, x1, z1, next_angle, next_len, next_width,
            depth - 1, seed, idx * 3 + branch_idx + 1, y - 0.015, far=far,
        )


# ---------------------------------------------------------------------------
# FAR — coral-and-circuit trench wall under a magenta/cyan traced sky
# ---------------------------------------------------------------------------
def build_far_layer(batcher):
    cfg = STYLE["far_layout"]
    seed = SEED_FAR

    # Transparent sky punctuated by sparse stars and stepped circuit traces.
    star_rows = []
    for idx in range(36):
        cell_x = -HALF_W + (idx % 18) * (WORLD_W / 18.0) + det_range(seed, idx, -0.26, 0.26)
        z = 1.30 + (idx // 18) * 1.65 + det_range(seed, idx + 90, -0.30, 0.58)
        r = 0.022 + 0.010 * (idx % 3)
        star_rows.append([(cell_x - r, z), (cell_x + r, z)])
        if idx % 4 == 0:
            star_rows.append([(cell_x, z - r), (cell_x, z + r)])
    add_periodic_wire(batcher, star_rows, "white_star", radius=0.018, y=Y_DETAIL)

    for lane in range(cfg["sky_lane_count"]):
        z0 = 1.12 + lane * 0.78
        pts = []
        steps = int(WORLD_W / cfg["circuit_step_x"])
        for step in range(steps + 1):
            x = -HALF_W + step * cfg["circuit_step_x"]
            jog = (periodic_noise(x, steps, seed + lane * 19) - 0.5) * 0.20
            pts.append((x, z0 + jog))
            if step < steps and (step + lane) % 4 == 1:
                pts.append((x, z0 + jog + 0.22))
                pts.append((x + cfg["circuit_step_x"] * 0.45, z0 + jog + 0.22))
        key = "cyan_dim" if lane % 2 == 0 else "magenta_dim"
        add_periodic_wire(batcher, [pts], key, radius=0.025, y=Y_LINE)
        nodes = []
        for step in range(2, steps, 5):
            x = -HALF_W + step * cfg["circuit_step_x"]
            z = z0 + (periodic_noise(x, steps, seed + lane * 19) - 0.5) * 0.20
            nodes.append(square(x, z, 0.055))
        for node in nodes:
            add_periodic_plate(batcher, node, key, Y_MID)

    # Jagged trench crest: periodic value noise gives a continuous silhouette.
    ridge = []
    samples = 96
    for i in range(samples + 1):
        x = -HALF_W + WORLD_W * i / samples
        n1 = periodic_noise(x, cfg["ridge_cells"], seed)
        n2 = periodic_noise(x, cfg["ridge_cells"] // 2, seed + 71)
        z = cfg["ridge_base_z"] + cfg["ridge_amp"] * (0.30 + 0.58 * n1 + 0.24 * n2)
        # Angular pixel terraces rather than a smooth organic line.
        z = round(z * 8.0) / 8.0
        ridge.append((x, z))
    wall_poly = ridge + [(HALF_W, cfg["ridge_bottom_z"]), (-HALF_W, cfg["ridge_bottom_z"])]
    batcher.add_plate(wall_poly, "trench_dark", y=Y_BACK)
    batcher.add_wire([ridge], "violet_mid", radius=0.050, y=Y_LINE)

    # Stepped lower strata and circuit seams etched into the trench wall.
    for band in range(4):
        zbase = -1.05 - band * 0.92
        seam = []
        for i in range(33):
            x = -HALF_W + WORLD_W * i / 32.0
            step = 0.12 if (i + band) % 5 == 0 else 0.0
            z = zbase + step + 0.18 * (periodic_noise(x, 16, seed + band * 31) - 0.5)
            seam.append((x, z))
        key = "magenta_dim" if band % 2 else "cyan_dim"
        add_periodic_wire(batcher, [seam], key, radius=0.027, y=Y_DETAIL)

    # Circuit trenches: rectangular right-angle runs and bright square vias.
    for module in range(5):
        x0 = -HALF_W + module * 4.0 + 0.45
        z0 = -1.55 - (module % 3) * 0.82
        run = [
            (x0, z0), (x0 + 0.70, z0), (x0 + 0.70, z0 - 0.34),
            (x0 + 1.65, z0 - 0.34), (x0 + 1.65, z0 + 0.18), (x0 + 2.55, z0 + 0.18),
        ]
        key = "cyan_mid" if module % 2 == 0 else "magenta_mid"
        add_periodic_wire(batcher, [run], key, radius=0.030, y=Y_DETAIL)
        for nidx, (nx, nz) in enumerate((run[0], run[2], run[-1])):
            add_periodic_plate(batcher, square(nx, nz, 0.065), key, Y_DETAIL - 0.02)

    # Small broken coral relief along the crest.
    for relief in range(cfg["relief_count"]):
        x = -HALF_W + (relief + 0.5) * WORLD_W / cfg["relief_count"]
        crest_z = cfg["ridge_base_z"] + cfg["ridge_amp"] * (
            0.30 + 0.58 * periodic_noise(x, cfg["ridge_cells"], seed)
            + 0.24 * periodic_noise(x, cfg["ridge_cells"] // 2, seed + 71)
        )
        crest_z = round(crest_z * 8.0) / 8.0 - 0.04
        height = det_range(seed, relief + 140, 0.55, 1.15)
        width = det_range(seed, relief + 180, 0.15, 0.25)
        angle = math.pi * 0.5 + det_range(seed, relief + 220, -0.24, 0.24)
        add_coral_branch(
            batcher, x, crest_z, angle, height, width, 1,
            seed + 300, relief, y=Y_MID + 0.05, far=True,
        )

    # Distant pulsing beacons: blocky mast, stacked halo pixels, hot square core.
    for bidx, bx in enumerate(cfg["beacon_xs"]):
        base_z = 0.10 + 0.25 * (bidx % 2)
        mast_h = 0.72 + 0.20 * (bidx % 3)
        key = "cyan_hot" if bidx % 2 == 0 else "pink_hot"
        mast = rect(bx - 0.045, bx + 0.045, base_z, base_z + mast_h)
        add_periodic_plate(batcher, mast, "machine_dark", Y_MID)
        add_periodic_wire(batcher, [closed(mast)], "machine_edge", radius=0.025, y=Y_DETAIL)
        zc = base_z + mast_h + 0.12
        add_periodic_plate(batcher, square(bx, zc, 0.105), key, Y_DETAIL)
        add_periodic_wire(
            batcher,
            [[(bx - 0.20, zc), (bx + 0.20, zc)], [(bx, zc - 0.20), (bx, zc + 0.20)]],
            key, radius=0.022, y=Y_DETAIL - 0.02,
        )


# ---------------------------------------------------------------------------
# MID — giant neon coral spires, sagging cables, broken reef machinery
# ---------------------------------------------------------------------------
def add_machine_block(batcher, cx, cz, width, height, idx):
    body = [
        (cx - width * 0.52, cz - height * 0.50),
        (cx + width * 0.48, cz - height * 0.50),
        (cx + width * 0.54, cz + height * 0.28),
        (cx + width * 0.25, cz + height * 0.52),
        (cx - width * 0.46, cz + height * 0.42),
    ]
    add_periodic_plate(batcher, body, "machine_dark", Y_MID + 0.04)
    add_periodic_wire(batcher, [closed(body)], "machine_edge", radius=0.045, y=Y_DETAIL)
    for row in (-0.18, 0.10):
        z = cz + row * height
        add_periodic_wire(
            batcher,
            [[(cx - width * 0.32, z), (cx + width * 0.30, z)]],
            "cyan_dim" if idx % 2 == 0 else "magenta_dim",
            radius=0.030, y=Y_DETAIL - 0.02,
        )
    lamp_key = "amber_beacon" if idx % 2 == 0 else "pink_hot"
    add_periodic_plate(batcher, square(cx + width * 0.28, cz + height * 0.27, 0.095), lamp_key, Y_DETAIL - 0.04)


def build_mid_layer(batcher):
    cfg = STYLE["mid_layout"]
    seed = SEED_MID
    base_z = cfg["spire_base_z"]

    # Giant coral spires. Symmetric positions keep the subject centred while the
    # alternating heights preserve negative space in the central bullet lane.
    for sidx, sx in enumerate(cfg["spire_xs"]):
        height = 6.25 + 1.15 * math.sin((sidx + 1) * 1.7)
        if sidx == 2:
            height -= 1.25
        lean = det_range(seed, sidx, -0.18, 0.18)
        trunk_pts = []
        trunk_widths = []
        segments = 5
        for k in range(segments + 1):
            t = k / segments
            z = base_z + height * t
            x = sx + lean * height * t + 0.22 * math.sin(math.tau * t + sidx)
            trunk_pts.append((x, z))
            trunk_widths.append(0.78 * (1.0 - t) + 0.30 * t)
        add_tapered_path(batcher, trunk_pts, trunk_widths, "coral_shadow", Y_MID + 0.08, joint_key="coral_mid")

        left_edge = []
        right_edge = []
        for k, ((x, z), width) in enumerate(zip(trunk_pts, trunk_widths)):
            taper = width * 0.46
            left_edge.append((x - taper, z))
            right_edge.append((x + taper, z))
        add_periodic_wire(batcher, [left_edge], "magenta_mid", radius=0.045, y=Y_DETAIL)
        add_periodic_wire(batcher, [right_edge], "cyan_mid", radius=0.045, y=Y_DETAIL - 0.02)

        # Large primary branches leave the spire at staggered heights.
        for branch_idx in range(3):
            t = 0.36 + branch_idx * 0.19 + det_range(seed, sidx * 9 + branch_idx, -0.025, 0.025)
            ti = min(segments - 1, int(t * segments))
            bx, bz = trunk_pts[ti]
            side = -1.0 if (branch_idx + sidx) % 2 == 0 else 1.0
            angle = math.pi * 0.5 + side * det_range(seed, sidx * 21 + branch_idx, 0.58, 0.92)
            length = det_range(seed, sidx * 27 + branch_idx, 1.15, 1.85)
            width = det_range(seed, sidx * 31 + branch_idx, 0.26, 0.38)
            add_coral_branch(
                batcher, bx, bz, angle, length, width, 2,
                seed + sidx * 43, branch_idx + sidx * 5, y=Y_MID, far=False,
            )

        # Crown fork makes every spire end in a readable bold silhouette.
        top_x, top_z = trunk_pts[-1]
        for fork_idx, side in enumerate((-1.0, 1.0)):
            angle = math.pi * 0.5 + side * 0.45
            add_coral_branch(
                batcher, top_x, top_z - 0.05, angle, 0.90, 0.25, 1,
                seed + 500 + sidx, fork_idx + 20, y=Y_MID - 0.01, far=False,
            )

    # Broken reef machinery: arc fragments, gear teeth, boxes and short pipes.
    for midx, cx in enumerate(cfg["machine_centres"]):
        cz = -1.38 + 0.32 * midx
        rx = 1.48
        rz = 1.10
        for arc_idx, (a0, a1) in enumerate(((0.10, 1.35), (1.72, 2.82), (3.35, 4.45))):
            arc = arc_points(cx, cz, rx, rz, a0, a1, 13)
            add_periodic_wire(batcher, [arc], "machine_mid", radius=0.155, y=Y_MID)
            accent = arc[2:-2]
            if accent:
                add_periodic_wire(
                    batcher, [accent], "cyan_mid" if (arc_idx + midx) % 2 == 0 else "magenta_mid",
                    radius=0.040, y=Y_DETAIL,
                )
        for tooth in range(8):
            if tooth in (1, 5):
                continue
            ang = math.tau * tooth / 8.0 + 0.12 * midx
            tx = cx + math.cos(ang) * rx
            tz = cz + math.sin(ang) * rz
            plate = segment_poly((tx, tz), (tx + math.cos(ang) * 0.42, tz + math.sin(ang) * 0.42), 0.24, 0.18)
            add_periodic_plate(batcher, plate, "machine_dark", Y_MID + 0.03)
        add_machine_block(batcher, cx + (0.35 if midx == 0 else -0.35), cz - 0.12, 1.18, 0.96, midx)

    # Broken horizontal pipework low in the layer; thick dark fills and thin neon rims.
    for pipe_idx, z in enumerate((-4.55, -3.72)):
        pipe = []
        for i in range(25):
            x = -HALF_W + WORLD_W * i / 24.0
            pipe.append((x, z + 0.12 * math.sin(math.tau * (2 + pipe_idx) * x / WORLD_W)))
        add_periodic_wire(batcher, [pipe], "machine_dark", radius=0.135, y=Y_MID + 0.02)
        key = "cyan_dim" if pipe_idx == 0 else "magenta_dim"
        highlight = [(x, zz + 0.09) for x, zz in pipe]
        add_periodic_wire(batcher, [highlight], key, radius=0.035, y=Y_DETAIL)

    # Sagging high cables connect the spires without filling the central lane.
    for row_idx, zrow in enumerate(cfg["cable_rows"]):
        for x0 in (-10.0, -5.0, 0.0, 5.0):
            x1 = x0 + 5.0
            sag = 0.46 + 0.12 * row_idx
            cable = catenary_points(x0 + 0.12, zrow, x1 - 0.12, zrow + 0.04, sag, 20)
            add_periodic_wire(batcher, [cable], "violet_dim", radius=0.070, y=Y_MID)
            inner = cable[2:-2]
            add_periodic_wire(
                batcher, [inner], "cyan_dim" if (row_idx + int(x0)) % 2 == 0 else "magenta_dim",
                radius=0.026, y=Y_DETAIL,
            )
            hang_x = x0 + 2.5
            hang_z = zrow - sag * 0.92
            hanger = [(hang_x, hang_z), (hang_x + 0.12, hang_z - 0.48)]
            add_periodic_wire(batcher, [hanger], "machine_edge", radius=0.042, y=Y_DETAIL)
            add_periodic_plate(batcher, square(hang_x + 0.12, hang_z - 0.54, 0.085), "amber_beacon", Y_DETAIL - 0.03)


# ---------------------------------------------------------------------------
# NEAR — chunky foreground coral branches and cables framing top and bottom
# ---------------------------------------------------------------------------
def add_near_coral_cluster(batcher, x, from_top, idx):
    cfg = STYLE["near_layout"]
    seed = SEED_NEAR + idx * 17
    if from_top:
        root_z = cfg["top_edge_z"]
        angle = -math.pi * 0.5 + det_range(seed, 1, -0.30, 0.30)
    else:
        root_z = cfg["bottom_edge_z"]
        angle = math.pi * 0.5 + det_range(seed, 2, -0.30, 0.30)
    length = det_range(seed, 3, 1.20, 1.70)
    width = det_range(seed, 4, 0.40, 0.55)
    add_coral_branch(
        batcher, x, root_z, angle, length, width, 2,
        seed, idx, y=Y_FRONT + 0.08, far=False,
    )


def build_near_layer(batcher):
    cfg = STYLE["near_layout"]
    seed = SEED_NEAR

    # Heavy cable runs clamped to the top/bottom strips only. Central 60% stays clear.
    for side_idx, (edge_z, inward) in enumerate(((cfg["top_edge_z"], -1.0), (cfg["bottom_edge_z"], 1.0))):
        for row in range(3):
            zbase = edge_z + inward * (0.42 + row * 0.42)
            cable = []
            for i in range(33):
                x = -HALF_W + WORLD_W * i / 32.0
                cable.append((x, zbase + inward * 0.08 * math.sin(math.tau * (row + 2) * x / WORLD_W)))
            radius = 0.115 - row * 0.018
            add_periodic_wire(batcher, [cable], "coral_shadow", radius=radius, y=Y_FRONT)
            key = "cyan_mid" if (row + side_idx) % 2 == 0 else "magenta_mid"
            highlight = [(x, z + inward * radius * 0.45) for x, z in cable]
            add_periodic_wire(batcher, [highlight], key, radius=0.034, y=Y_FRONT - 0.09)

        # Repeated clamp blocks and tiny indicator pixels make the foreground read as machinery.
        for clamp_idx in range(6):
            cx = -HALF_W + (clamp_idx + 0.5) * WORLD_W / 6.0
            cz = edge_z + inward * 0.62
            body = rect(cx - 0.34, cx + 0.34, cz - 0.20, cz + 0.20)
            add_periodic_plate(batcher, body, "machine_dark", Y_FRONT + 0.02)
            add_periodic_wire(batcher, [closed(body)], "machine_edge", radius=0.042, y=Y_FRONT - 0.04)
            light_key = "amber_beacon" if (clamp_idx + side_idx) % 2 else "cyan_hot"
            add_periodic_plate(batcher, square(cx, cz, 0.070), light_key, Y_FRONT - 0.10)

    # Coral clusters grow inward from both edges. Their recursive tips stop before
    # the central playfield, preserving negative space for the protagonist/boss.
    for idx, x in enumerate(cfg["coral_xs"]):
        add_near_coral_cluster(batcher, x + det_range(seed, idx, -0.22, 0.22), True, idx)
        add_near_coral_cluster(batcher, x + det_range(seed, idx + 40, -0.22, 0.22), False, idx + 20)

    # Extra chunky foreground polyps in the corners; square silhouettes, no soft glow.
    for corner_idx, x in enumerate((-9.7, -6.9, 6.9, 9.7)):
        for top in (True, False):
            zedge = cfg["top_edge_z"] if top else cfg["bottom_edge_z"]
            inward = -1.0 if top else 1.0
            cz = zedge + inward * det_range(seed, corner_idx + (7 if top else 31), 0.80, 1.28)
            r = det_range(seed, corner_idx + (13 if top else 43), 0.22, 0.36)
            key = "coral_mid" if (corner_idx + int(top)) % 2 else "coral_shadow"
            add_periodic_plate(batcher, ellipse_poly(x, cz, r * 1.2, r, 8), key, Y_FRONT + 0.04)
            add_periodic_wire(
                batcher, [closed(ellipse_poly(x, cz, r * 1.2, r, 8))],
                "pink_hot" if corner_idx % 2 else "cyan_mid", radius=0.042, y=Y_FRONT - 0.08,
            )


LAYER_BUILDERS = {
    "far": build_far_layer,
    "mid": build_mid_layer,
    "near": build_near_layer,
}


# ---------------------------------------------------------------------------
# Pixel render postprocess and contact sheet
# ---------------------------------------------------------------------------
def harden_and_upscale(low_arr):
    """Binary alpha, quantized colour, exact 4x nearest-neighbour pixel upscale."""
    cfg = STYLE["pixel_render"]
    rgb = np.clip(low_arr[..., :3], 0.0, 1.0)
    alpha = low_arr[..., 3]
    mask = alpha >= cfg["alpha_threshold"]
    levels = float(cfg["color_levels"] - 1)
    qrgb = np.floor(rgb * levels + 0.5) / levels
    out = np.zeros_like(low_arr)
    out[..., :3] = qrgb
    out[..., 3] = mask.astype(np.float32)
    out[~mask, :] = 0.0

    # Low-res edge copy makes the wrap exact before nearest-neighbour expansion.
    out[:, -1, :] = out[:, 0, :]
    up = np.repeat(np.repeat(out, PIXEL_SCALE, axis=0), PIXEL_SCALE, axis=1)
    up[:, -1, :] = up[:, 0, :]
    top_margin = int(cfg["top_margin_pixels"])
    if top_margin > 0:
        up[-top_margin:, :, :] = 0.0
    return np.clip(up, 0.0, 1.0).astype(np.float32)


def render_layer(layer_name):
    L4_HELPERS.reset_scene()
    mats = make_materials()
    batcher = PixelBatcher(mats)
    LAYER_BUILDERS[layer_name](batcher)
    batcher.flush()
    L4_HELPERS.setup_camera_and_render(LOW_WIDTH, LOW_HEIGHT, WORLD_W)
    try:
        bpy.context.scene.eevee.taa_render_samples = STYLE["pixel_render"]["samples"]
    except AttributeError:
        pass

    print(f"[art_l1bossbg] rendering {layer_name}.png ({ART_WIDTH}x{ART_HEIGHT})", flush=True)
    with tempfile.TemporaryDirectory(prefix=f"l1bossbg-{layer_name}-") as tmpdir:
        raw_path = os.path.join(tmpdir, f"{layer_name}.png")
        bpy.context.scene.render.filepath = raw_path
        bpy.ops.render.render(write_still=True)
        low = L4_HELPERS.load_image_array(raw_path)

    final = harden_and_upscale(low)
    out_path = os.path.join(OUT_DIR, f"{layer_name}.png")
    L4_HELPERS.save_image_array(out_path, final)
    print(f"[art_l1bossbg] wrote {out_path}", flush=True)
    return np.clip(np.round(final * 255.0), 0, 255).astype(np.uint8)


def alpha_over(dst, src):
    sa = src[..., 3:4]
    da = dst[..., 3:4]
    out_a = sa + da * (1.0 - sa)
    out_rgb = (src[..., :3] * sa + dst[..., :3] * da * (1.0 - sa)) / np.maximum(out_a, 1e-6)
    return np.concatenate([out_rgb, out_a], axis=-1)


def downsample_nearest(arr, width, height):
    ys = (np.arange(height) * arr.shape[0] // height).astype(np.int32)
    xs = (np.arange(width) * arr.shape[1] // width).astype(np.int32)
    return arr[ys[:, None], xs[None, :], :]


def build_contact_sheet(rendered):
    cfg = STYLE["sheet"]
    sw, sh = cfg["width"], cfg["height"]
    margin = cfg["margin"]
    gap_x, gap_y = cfg["gap_x"], cfg["gap_y"]
    cell_w = (sw - 2 * margin - gap_x) // 2
    cell_h = (sh - 2 * margin - gap_y) // 2

    sheet = np.zeros((sh, sw, 4), dtype=np.float32)
    top_col = np.array((0.010, 0.002, 0.030), dtype=np.float32)
    bot_col = np.array((0.001, 0.0005, 0.006), dtype=np.float32)
    t = np.linspace(0.0, 1.0, sh, dtype=np.float32)[:, None, None]
    sheet[..., :3] = bot_col * (1.0 - t) + top_col * t
    sheet[..., 3] = 1.0

    # Subtle hard-edged pixel grid on the sheet backing.
    sheet[::36, :, :3] += np.array((0.010, 0.020, 0.028), dtype=np.float32)
    sheet[:, ::48, :3] += np.array((0.018, 0.004, 0.020), dtype=np.float32)

    comp = np.zeros((ART_HEIGHT, ART_WIDTH, 4), dtype=np.float32)
    comp[..., :3] = np.array(pal("abyss")[:3], dtype=np.float32)
    comp[..., 3] = 1.0
    for name in LAYERS:
        layer_f = rendered[name].astype(np.float32) / 255.0
        comp = alpha_over(comp, layer_f)

    # row 0 is the bottom in Blender image arrays.
    cells = (
        (0, 1, rendered["far"].astype(np.float32) / 255.0, "cyan_mid"),
        (1, 1, rendered["mid"].astype(np.float32) / 255.0, "magenta_mid"),
        (0, 0, rendered["near"].astype(np.float32) / 255.0, "pink_hot"),
        (1, 0, comp, "cyan_hot"),
    )
    for col, row, image, accent_key in cells:
        x0 = margin + col * (cell_w + gap_x)
        y0 = margin + row * (cell_h + gap_y)
        thumb = downsample_nearest(image, cell_w, cell_h)
        tile = alpha_over(sheet[y0:y0 + cell_h, x0:x0 + cell_w].copy(), thumb)
        sheet[y0:y0 + cell_h, x0:x0 + cell_w] = tile
        accent = np.array(pal(accent_key), dtype=np.float32)
        sheet[y0:y0 + 3, x0:x0 + cell_w] = accent
        sheet[y0 + cell_h - 3:y0 + cell_h, x0:x0 + cell_w] = accent
        sheet[y0:y0 + cell_h, x0:x0 + 3] = accent
        sheet[y0:y0 + cell_h, x0 + cell_w - 3:x0 + cell_w] = accent

    sheet_path = os.path.join(OUT_DIR, "contact_sheet.png")
    L4_HELPERS.save_image_array(sheet_path, sheet)
    print(f"[art_l1bossbg] wrote {sheet_path} ({sw}x{sh})", flush=True)


def build_all():
    t0 = time.time()
    os.makedirs(OUT_DIR, exist_ok=True)
    rendered = {}
    for layer in LAYERS:
        rendered[layer] = BUILDERS[layer]()
    build_contact_sheet(rendered)
    print(f"[art_l1bossbg] complete in {time.time() - t0:.1f}s", flush=True)


BUILDERS = {
    "far": lambda: render_layer("far"),
    "mid": lambda: render_layer("mid"),
    "near": lambda: render_layer("near"),
    "all": build_all,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    BUILDERS["all"]()


if __name__ == "__main__":
    main()
