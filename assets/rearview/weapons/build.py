"""Procedural rear-view weapon identity effects for the four proof archetypes.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/rearview/weapons/build.py

Set REARVIEW_OUT to redirect the PNGs.  The script is deterministic and uses no
random numbers, external art or network access.  The effects are procedural
raster passes evaluated inside Blender Python; this gives exact alpha edges,
repeatable glow falloff and a truly periodic Solar Lance beam tile.
"""
import math
import os
import sys

import bpy
import numpy as np

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "..", ".."))
SHARED_DIR = os.path.join(REPO_ROOT, "assets", "level1", "_shared")
if SHARED_DIR not in sys.path:
    sys.path.insert(0, SHARED_DIR)
import neon_style  # noqa: E402

OUT_DIR = os.environ.get("REARVIEW_OUT") or SCRIPT_DIR
TUNNEL_FAR = os.path.join(REPO_ROOT, "assets", "rearview", "neon_reef", "tunnel_far.png")
SHIP_REAR = os.path.join(REPO_ROOT, "assets", "rearview", "ship", "ship_rear.png")

PALETTE = dict(neon_style.STYLE["palette"])
PALETTE.update({
    "deep_space": (0.003, 0.001, 0.014, 1.0),
    "gravity_dark": (0.008, 0.003, 0.025, 1.0),
    "gravity_mid": (0.055, 0.010, 0.130, 1.0),
    "solar_gold": (1.0, 0.46, 0.025, 1.0),
    "pale_cyan": (0.45, 1.0, 1.0, 1.0),
})

CONFIG = {
    "png_specs": {
        "mirror_engine_orbit": (256, 256),
        "solar_lance_beam": (128, 512),
        "solar_lance_beam_end": (256, 256),
        "graviton_well_core": (256, 256),
        "graviton_well_ring": (512, 512),
        "chrono_fracture_echo": (256, 256),
    },
    "contact_size": (1280, 720),
    "edge_softness": 0.018,
    "mirror": {
        "orbit_x_radius": 0.70,
        "orbit_y_radius": 0.43,
        "orbit_tilt_degrees": -10.0,
        "orbit_band_width": 0.050,
        "orbit_alpha": 0.20,
        "shard_count": 9,
        "shard_length": 0.175,
        "shard_width": 0.072,
        "shard_front_taper": 0.72,
        "shard_rear_taper": 1.22,
        "phase": 0.18,
    },
    "beam": {
        "periods": 8,
        "core_width": 0.155,
        "width_modulation": 0.20,
        "halo_width": 0.70,
        "filament_amplitude": 0.29,
        "filament_width": 0.030,
        "chevron_frequency": 2.0,
        "chevron_power": 18.0,
    },
    "beam_end": {
        "core_radius": 0.16,
        "halo_radius": 0.58,
        "ring_radius": 0.46,
        "ring_width": 0.045,
        "ray_power": 20.0,
        "diagonal_power": 28.0,
    },
    "well_core": {
        "disk_radius": 0.56,
        "dark_radius": 0.255,
        "spiral_arms": 3.0,
        "spiral_twist": 5.3,
        "spiral_power": 16.0,
        "inner_rim_radius": 0.285,
    },
    "well_ring": {
        "radius": 0.705,
        "width": 0.018,
        "ripple_primary": 0.021,
        "ripple_secondary": 0.010,
        "echo_offset": 0.052,
        "echo_width": 0.010,
        "spoke_count": 8.0,
    },
    "chrono": {
        "axis_degrees": 34.0,
        "bolt_half_length": 0.20,
        "bolt_half_width": 0.068,
        "spacing": 0.280,
        "primary_offset": (0.34, 0.22),
        "perpendicular_offsets": (0.0, 0.042, -0.034, 0.056),
        "echo_alphas": (1.0, 0.65, 0.45, 0.30),
        "slice_frequency": 23.0,
        "trail_axis_min": -0.56,
        "trail_axis_max": 0.62,
    },
    "sheet_placements": {
        "graviton_well_ring": (0.48, 810, 300, "additive"),
        "graviton_well_core": (0.52, 866, 356, "additive"),
        "solar_lance_beam": (0.58, 603, 248, "additive"),
        "solar_lance_beam_end": (0.55, 570, 493, "additive"),
        "chrono_fracture_echo": (0.88, 178, 238, "additive"),
        "mirror_engine_orbit": (0.95, 519, 59, "additive"),
        "ship_rear": (0.43, 530, 44, "normal"),
    },
}

PNG_SPECS = CONFIG["png_specs"]


def rgb(name):
    return np.array(PALETTE[name][:3], dtype=np.float32)


def smoothstep(edge0, edge1, value):
    t = np.clip((value - edge0) / (edge1 - edge0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def normalized_grid(width, height):
    yy, xx = np.mgrid[0:height, 0:width].astype(np.float32)
    x = (xx + 0.5 - width * 0.5) / (width * 0.5)
    y = (yy + 0.5 - height * 0.5) / (height * 0.5)
    return x, y, xx, yy


def transparent_canvas(width, height):
    return np.zeros((height, width, 4), dtype=np.float32)


def blend_additive(arr, color, alpha):
    alpha = np.clip(alpha, 0.0, 1.0).astype(np.float32)
    arr[..., :3] += np.asarray(color, dtype=np.float32) * alpha[..., None]
    arr[..., 3] = 1.0 - (1.0 - arr[..., 3]) * (1.0 - alpha)


def blend_normal(arr, color, alpha):
    alpha = np.clip(alpha, 0.0, 1.0).astype(np.float32)[..., None]
    arr[..., :3] = np.asarray(color, dtype=np.float32) * alpha + arr[..., :3] * (1.0 - alpha)
    arr[..., 3:4] = alpha + arr[..., 3:4] * (1.0 - alpha)


def rotate_coords(x, y, degrees):
    angle = math.radians(degrees)
    ca, sa = math.cos(angle), math.sin(angle)
    return x * ca - y * sa, x * sa + y * ca


def write_image(path, arr):
    arr = np.clip(arr, 0.0, 1.0).astype(np.float32)
    img = bpy.data.images.new(os.path.basename(path), width=arr.shape[1], height=arr.shape[0], alpha=True)
    img.pixels.foreach_set(arr.reshape(-1))
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


def image_array(path):
    img = bpy.data.images.load(path, check_existing=False)
    arr = np.empty(len(img.pixels), dtype=np.float32)
    img.pixels.foreach_get(arr)
    arr = arr.reshape((img.size[1], img.size[0], 4)).copy()
    bpy.data.images.remove(img)
    return arr


def resize_nearest(arr, width, height):
    ys = np.linspace(0, arr.shape[0] - 1, height).astype(np.int32)
    xs = np.linspace(0, arr.shape[1] - 1, width).astype(np.int32)
    return arr[ys][:, xs]


def composite_normal(dst, src, xpos, ypos):
    x0, y0 = int(xpos), int(ypos)
    x1, y1 = x0 + src.shape[1], y0 + src.shape[0]
    dx0, dy0 = max(0, x0), max(0, y0)
    dx1, dy1 = min(dst.shape[1], x1), min(dst.shape[0], y1)
    if dx0 >= dx1 or dy0 >= dy1:
        return
    sx0, sy0 = dx0 - x0, dy0 - y0
    src = src[sy0:sy0 + (dy1 - dy0), sx0:sx0 + (dx1 - dx0)]
    region = dst[dy0:dy1, dx0:dx1]
    alpha = src[..., 3:4]
    region[..., :3] = src[..., :3] * alpha + region[..., :3] * (1.0 - alpha)
    region[..., 3:4] = alpha + region[..., 3:4] * (1.0 - alpha)


def composite_additive(dst, src, xpos, ypos):
    x0, y0 = int(xpos), int(ypos)
    x1, y1 = x0 + src.shape[1], y0 + src.shape[0]
    dx0, dy0 = max(0, x0), max(0, y0)
    dx1, dy1 = min(dst.shape[1], x1), min(dst.shape[0], y1)
    if dx0 >= dx1 or dy0 >= dy1:
        return
    sx0, sy0 = dx0 - x0, dy0 - y0
    src = src[sy0:sy0 + (dy1 - dy0), sx0:sx0 + (dx1 - dx0)]
    region = dst[dy0:dy1, dx0:dx1]
    alpha = src[..., 3:4]
    region[..., :3] = np.clip(region[..., :3] + src[..., :3] * alpha, 0.0, 1.0)


def polygon_mask(px, py, vertices, softness):
    inside = np.zeros(px.shape, dtype=bool)
    distance = np.full(px.shape, 1000.0, dtype=np.float32)
    count = len(vertices)
    for index in range(count):
        x1, y1 = vertices[index]
        x2, y2 = vertices[(index + 1) % count]
        crosses = ((y1 > py) != (y2 > py))
        denominator = y2 - y1 + (1.0e-9 if y2 >= y1 else -1.0e-9)
        x_hit = x1 + (py - y1) * (x2 - x1) / denominator
        inside ^= crosses & (px < x_hit)

        ex, ey = x2 - x1, y2 - y1
        length2 = ex * ex + ey * ey
        t = np.clip(((px - x1) * ex + (py - y1) * ey) / max(length2, 1.0e-8), 0.0, 1.0)
        dx = px - (x1 + t * ex)
        dy = py - (y1 + t * ey)
        distance = np.minimum(distance, np.sqrt(dx * dx + dy * dy))
    signed = np.where(inside, -distance, distance)
    return 1.0 - smoothstep(-softness, softness, signed)


def build_mirror_engine_orbit():
    width, height = PNG_SPECS["mirror_engine_orbit"]
    cfg = CONFIG["mirror"]
    x0, y0, _, _ = normalized_grid(width, height)
    x, y = rotate_coords(x0, y0, cfg["orbit_tilt_degrees"])
    arr = transparent_canvas(width, height)

    ellipse = np.sqrt((x / cfg["orbit_x_radius"]) ** 2 + (y / cfg["orbit_y_radius"]) ** 2)
    theta = np.arctan2(y / cfg["orbit_y_radius"], x / cfg["orbit_x_radius"])
    band = np.exp(-((ellipse - 1.0) / cfg["orbit_band_width"]) ** 2)
    uneven = 0.70 + 0.30 * np.cos(theta * 3.0 + 0.7)
    blend_additive(arr, rgb("violet"), band * uneven * cfg["orbit_alpha"] * 0.70)
    blend_additive(arr, rgb("cyan"), band * (1.15 - uneven * 0.35) * cfg["orbit_alpha"])

    count = cfg["shard_count"]
    for index in range(count):
        angle = math.tau * index / count + cfg["phase"]
        ox = math.cos(angle) * cfg["orbit_x_radius"]
        oy = math.sin(angle) * cfg["orbit_y_radius"]
        # Transform the elliptical orbit point back into the tilted image frame.
        tilt = math.radians(-cfg["orbit_tilt_degrees"])
        ca, sa = math.cos(tilt), math.sin(tilt)
        cx = ox * ca - oy * sa
        cy = ox * sa + oy * ca
        tangent_x = -math.sin(angle) * cfg["orbit_x_radius"]
        tangent_y = math.cos(angle) * cfg["orbit_y_radius"]
        tx = tangent_x * ca - tangent_y * sa
        ty = tangent_x * sa + tangent_y * ca
        tangent_angle = math.atan2(ty, tx)
        dx = x0 - cx
        dy = y0 - cy
        ta, sa2 = math.cos(-tangent_angle), math.sin(-tangent_angle)
        u = dx * ta - dy * sa2
        v = dx * sa2 + dy * ta
        depth_scale = 0.86 + 0.14 * (0.5 + 0.5 * math.sin(angle))
        half_length = cfg["shard_length"] * depth_scale
        half_width = cfg["shard_width"] * depth_scale
        nu = u / half_length
        nv = v / half_width
        kite_distance = np.where(nu >= 0.0, nu * cfg["shard_front_taper"], -nu * cfg["shard_rear_taper"]) + abs(nv)
        shard = 1.0 - smoothstep(0.91, 1.02, kite_distance)
        colour_names = ("cyan", "violet", "magenta")
        body_colour = rgb(colour_names[index % len(colour_names)])
        blend_additive(arr, body_colour, shard * (0.66 + 0.18 * depth_scale))
        centre_line = shard * (1.0 - smoothstep(0.012, 0.065, abs(nv)))
        blend_additive(arr, rgb("white"), centre_line * 0.64)
        facet = shard * (1.0 - smoothstep(0.010, 0.050, abs(nu * 0.42 + nv)))
        blend_additive(arr, rgb("pale_cyan") if index % 2 else rgb("magenta"), facet * 0.22)
        nose = shard * (1.0 - smoothstep(0.10, 0.30, abs(nu - 0.54) + abs(nv)))
        blend_additive(arr, rgb("white"), nose * 0.45)

    centre_cut = smoothstep(0.15, 0.28, np.sqrt(x0 * x0 + y0 * y0))
    arr[..., 3] *= centre_cut
    arr[..., :3] *= centre_cut[..., None]
    return arr


def build_solar_lance_beam():
    width, height = PNG_SPECS["solar_lance_beam"]
    cfg = CONFIG["beam"]
    x, _, _, yy = normalized_grid(width, height)
    tile_y = (yy + 0.5) / float(height)
    phase = math.tau * cfg["periods"] * tile_y
    arr = transparent_canvas(width, height)

    width_wave = cfg["core_width"] * (1.0 + cfg["width_modulation"] * np.cos(phase))
    ax = abs(x)
    halo = 1.0 - smoothstep(width_wave * 1.4, cfg["halo_width"], ax)
    core = 1.0 - smoothstep(width_wave * 0.48, width_wave, ax)
    hot = np.exp(-((x / (width_wave * 0.34)) ** 2))
    filament_a = cfg["filament_amplitude"] * np.sin(phase)
    filament_b = cfg["filament_amplitude"] * np.sin(phase + math.pi)
    filaments = np.exp(-((x - filament_a) / cfg["filament_width"]) ** 2)
    filaments += np.exp(-((x - filament_b) / cfg["filament_width"]) ** 2)
    chevron_phase = phase + ax * math.tau * cfg["chevron_frequency"]
    chevrons = np.maximum(0.0, np.cos(chevron_phase)) ** cfg["chevron_power"]
    chevrons *= 1.0 - smoothstep(0.25, 0.70, ax)

    blend_additive(arr, rgb("magenta"), halo * 0.20)
    blend_additive(arr, rgb("violet"), chevrons * 0.30)
    blend_additive(arr, rgb("solar_gold"), core * 0.52 + chevrons * 0.18)
    blend_additive(arr, rgb("orange"), filaments * 0.30)
    blend_additive(arr, rgb("white"), hot * 0.90)
    edge_fade = 1.0 - smoothstep(0.91, 1.0, ax)
    arr[..., :3] *= edge_fade[..., None]
    arr[..., 3] *= edge_fade
    return arr


def build_solar_lance_beam_end():
    width, height = PNG_SPECS["solar_lance_beam_end"]
    cfg = CONFIG["beam_end"]
    x, y, _, _ = normalized_grid(width, height)
    arr = transparent_canvas(width, height)
    radius = np.sqrt(x * x + y * y)
    theta = np.arctan2(y, x)

    core = np.exp(-((radius / cfg["core_radius"]) ** 2))
    halo = np.exp(-((radius / cfg["halo_radius"]) ** 2))
    ring = np.exp(-((radius - cfg["ring_radius"]) / cfg["ring_width"]) ** 2)
    cardinal = abs(np.cos(2.0 * theta)) ** cfg["ray_power"]
    diagonal = abs(np.sin(2.0 * theta)) ** cfg["diagonal_power"]
    ray_falloff = np.exp(-radius * 3.1) * (1.0 - smoothstep(0.74, 0.95, radius))
    outer_fade = 1.0 - smoothstep(0.82, 0.99, radius)

    blend_additive(arr, rgb("magenta"), halo * 0.17 + ring * 0.22)
    blend_additive(arr, rgb("violet"), ring * 0.30)
    blend_additive(arr, rgb("solar_gold"), (cardinal * 0.72 + diagonal * 0.38) * ray_falloff)
    blend_additive(arr, rgb("orange"), core * 0.58 + cardinal * ray_falloff * 0.20)
    blend_additive(arr, rgb("white"), core * 0.92 + diagonal * ray_falloff * 0.18)
    arr[..., :3] *= outer_fade[..., None]
    arr[..., 3] *= outer_fade
    return arr


def build_graviton_well_core():
    width, height = PNG_SPECS["graviton_well_core"]
    cfg = CONFIG["well_core"]
    x, y, _, _ = normalized_grid(width, height)
    arr = transparent_canvas(width, height)
    radius = np.sqrt(x * x + y * y)
    theta = np.arctan2(y, x)

    disk = 1.0 - smoothstep(cfg["disk_radius"] * 0.88, cfg["disk_radius"], radius)
    blend_normal(arr, rgb("gravity_mid"), disk * 0.68)
    dark = 1.0 - smoothstep(cfg["dark_radius"] * 0.76, cfg["dark_radius"], radius)
    blend_normal(arr, rgb("gravity_dark"), dark * 0.95)

    safe_radius = np.maximum(radius, 0.035)
    spiral_angle = cfg["spiral_arms"] * theta + cfg["spiral_twist"] * np.log(safe_radius)
    spiral = np.maximum(0.0, np.cos(spiral_angle)) ** cfg["spiral_power"]
    spiral *= smoothstep(0.075, 0.16, radius) * (1.0 - smoothstep(0.47, cfg["disk_radius"], radius))
    counter = np.maximum(0.0, np.cos(spiral_angle + math.pi)) ** (cfg["spiral_power"] * 1.4)
    counter *= smoothstep(0.11, 0.24, radius) * (1.0 - smoothstep(0.40, 0.53, radius))
    rim = np.exp(-((radius - cfg["inner_rim_radius"]) / 0.018) ** 2)
    outer_rim = np.exp(-((radius - cfg["disk_radius"] * 0.91) / 0.024) ** 2)

    blend_additive(arr, rgb("cyan"), spiral * 0.62)
    blend_additive(arr, rgb("magenta"), counter * 0.28)
    blend_additive(arr, rgb("violet"), outer_rim * 0.42)
    blend_additive(arr, rgb("white"), rim * 0.62)
    blend_additive(arr, rgb("cyan"), rim * 0.28)
    return arr


def build_graviton_well_ring():
    width, height = PNG_SPECS["graviton_well_ring"]
    cfg = CONFIG["well_ring"]
    x, y, _, _ = normalized_grid(width, height)
    arr = transparent_canvas(width, height)
    radius = np.sqrt(x * x + y * y)
    theta = np.arctan2(y, x)

    ripple = cfg["ripple_primary"] * np.sin(theta * 12.0 + 0.4)
    ripple += cfg["ripple_secondary"] * np.sin(theta * 5.0 - 0.8)
    centre_radius = cfg["radius"] + ripple
    main = np.exp(-((radius - centre_radius) / cfg["width"]) ** 2)
    echo = np.exp(-((radius - (centre_radius - cfg["echo_offset"])) / cfg["echo_width"]) ** 2)
    outer_echo = np.exp(-((radius - (centre_radius + cfg["echo_offset"] * 0.62)) / (cfg["echo_width"] * 1.4)) ** 2)
    spokes = np.maximum(0.0, np.cos(theta * cfg["spoke_count"])) ** 18.0
    radial_window = np.exp(-((radius - cfg["radius"]) / 0.095) ** 2)
    angular_glints = spokes * radial_window

    blend_additive(arr, rgb("cyan"), main * 0.62)
    blend_additive(arr, rgb("white"), main * 0.18)
    blend_additive(arr, rgb("magenta"), echo * 0.46)
    blend_additive(arr, rgb("violet"), outer_echo * 0.32)
    blend_additive(arr, rgb("pale_cyan"), angular_glints * 0.34)
    blend_additive(arr, rgb("orange"), angular_glints * spokes * 0.10)
    return arr


def bolt_vertices(half_length, half_width):
    return (
        (half_length, 0.0),
        (half_length * 0.34, half_width),
        (-half_length * 0.48, half_width * 0.72),
        (-half_length, 0.0),
        (-half_length * 0.48, -half_width * 0.72),
        (half_length * 0.34, -half_width),
    )


def build_chrono_fracture_echo():
    width, height = PNG_SPECS["chrono_fracture_echo"]
    cfg = CONFIG["chrono"]
    x, y, _, _ = normalized_grid(width, height)
    arr = transparent_canvas(width, height)
    axis_angle = math.radians(cfg["axis_degrees"])
    ax, ay = math.cos(axis_angle), math.sin(axis_angle)
    px, py = -ay, ax
    verts = bolt_vertices(cfg["bolt_half_length"], cfg["bolt_half_width"])
    colours = (rgb("white"), rgb("cyan"), rgb("violet"), rgb("magenta"))

    for index, echo_alpha in enumerate(cfg["echo_alphas"]):
        offset = index * cfg["spacing"]
        wobble = cfg["perpendicular_offsets"][index]
        cx = cfg["primary_offset"][0] - ax * offset + px * wobble
        cy = cfg["primary_offset"][1] - ay * offset + py * wobble
        dx = x - cx
        dy = y - cy
        u = dx * ax + dy * ay
        v = dx * px + dy * py
        local_x = u
        local_y = v
        mask = polygon_mask(local_x, local_y, verts, CONFIG["edge_softness"])
        slice_wave = 0.82 + 0.18 * np.cos((u + cfg["bolt_half_length"]) * cfg["slice_frequency"] + index * 0.9)
        if index:
            mask *= slice_wave
        core = mask * np.exp(-((v / (cfg["bolt_half_width"] * 0.38)) ** 2))
        blend_additive(arr, colours[index], mask * echo_alpha * 0.60)
        blend_additive(arr, rgb("white") if index == 0 else rgb("pale_cyan"), core * echo_alpha * 0.48)
        if index:
            edge_shift = polygon_mask(local_x - 0.018, local_y + 0.012, verts, CONFIG["edge_softness"])
            blend_additive(arr, rgb("magenta"), edge_shift * echo_alpha * 0.15)

    # Short time-combed streaks connect the copies without merging them into a beam.
    axis_coord = x * ax + y * ay
    trail_side = abs(x * px + y * py + 0.008)
    trail_range = smoothstep(cfg["trail_axis_min"], cfg["trail_axis_min"] + 0.08, axis_coord)
    trail_range *= 1.0 - smoothstep(cfg["trail_axis_max"] - 0.08, cfg["trail_axis_max"], axis_coord)
    trail_phase = (axis_coord - cfg["trail_axis_min"]) / (cfg["trail_axis_max"] - cfg["trail_axis_min"])
    trail = np.exp(-((trail_side / 0.024) ** 2)) * trail_range
    trail *= 0.30 + 0.70 * (0.5 + 0.5 * np.cos(trail_phase * math.tau * 7.0))
    blend_additive(arr, rgb("cyan"), trail * 0.08)
    return arr


BUILDERS = {
    "mirror_engine_orbit": build_mirror_engine_orbit,
    "solar_lance_beam": build_solar_lance_beam,
    "solar_lance_beam_end": build_solar_lance_beam_end,
    "graviton_well_core": build_graviton_well_core,
    "graviton_well_ring": build_graviton_well_ring,
    "chrono_fracture_echo": build_chrono_fracture_echo,
}


def build_contact_sheet():
    width, height = CONFIG["contact_size"]
    canvas = image_array(TUNNEL_FAR)
    canvas = resize_nearest(canvas, width, height).copy()
    yy, xx = np.mgrid[0:height, 0:width].astype(np.float32)
    horizontal = abs((xx + 0.5) / width - 0.5) * 2.0
    vertical = abs((yy + 0.5) / height - 0.5) * 2.0
    vignette = 1.0 - np.clip(np.sqrt(horizontal * horizontal + vertical * vertical) - 0.35, 0.0, 0.75) * 0.48
    canvas[..., :3] *= vignette[..., None] * 0.72
    canvas[..., 3] = 1.0

    scanline = (yy.astype(np.int32) % 7 == 0).astype(np.float32)
    canvas[..., :3] += rgb("cyan") * scanline[..., None] * 0.012
    horizon = np.exp(-(((yy / height) - 0.56) / 0.010) ** 2)
    canvas[..., :3] += rgb("magenta") * horizon[..., None] * 0.025

    for key, (scale, xpos, ypos, mode) in CONFIG["sheet_placements"].items():
        source = SHIP_REAR if key == "ship_rear" else os.path.join(OUT_DIR, key + ".png")
        sprite = image_array(source)
        sprite = resize_nearest(sprite, max(1, int(sprite.shape[1] * scale)), max(1, int(sprite.shape[0] * scale)))
        if mode == "additive":
            composite_additive(canvas, sprite, xpos, ypos)
        else:
            composite_normal(canvas, sprite, xpos, ypos)

    # Thin review rails match the other rear-view contact sheets without adding text.
    canvas[19:22, :, :3] = rgb("cyan")
    canvas[height - 23:height - 20, :, :3] = rgb("magenta")
    canvas[..., :3] = np.clip(canvas[..., :3], 0.0, 1.0)
    canvas[..., 3] = 1.0
    write_image(os.path.join(OUT_DIR, "contact_sheet.png"), canvas)
    print("[rearview_weapons] wrote contact_sheet", flush=True)


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    for name, builder in BUILDERS.items():
        arr = builder()
        write_image(os.path.join(OUT_DIR, name + ".png"), arr)
        print("[rearview_weapons] wrote " + name, flush=True)
    build_contact_sheet()
    print("[rearview_weapons] complete", flush=True)


if __name__ == "__main__":
    main()
