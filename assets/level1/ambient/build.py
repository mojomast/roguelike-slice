"""Procedural ambient foreground motes for level 1, Neon Reef.

Run from the repository root:
    blender -b -P assets/level1/ambient/build.py

The particles are resolution-independent vector shapes rasterised with numpy
inside Blender's Python, then written as exact 8-bit RGBA PNGs.  The Blender
scene itself is kept in the low-sample Eevee/orthographic/transparent setup
used by the rest of the level; no external textures, addons or network access
are involved.
"""

import math
import os
import sys

import bpy
import numpy as np

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
OUT_DIR = os.environ.get("LEVEL1_OUT") or SCRIPT_DIR
SHARED_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "_shared"))
if SHARED_DIR not in sys.path:
    sys.path.insert(0, SHARED_DIR)
import neon_style  # noqa: E402

# All art direction knobs live here.  Sizes are exact output pixels; shape
# measurements are in frame pixels, with (0, 0) at the centre of a 32x32 cell.
CONFIG = {
    "frames": 8,
    "frame_size": 32,
    "strip_width": 256,
    "strip_height": 32,
    "contact_size": (1600, 900),
    "render": {
        "engine": "BLENDER_EEVEE_NEXT",
        "samples": 4,
        "ortho_scale": 2.0,
    },
    "particles": {
        "ambient_a": {
            "filename": "ambient_a_strip.png",
            "core_radius": 2.25,
            "core_pulse": 0.34,
            "glow_radius": 6.2,
            "satellite_orbit": 4.7,
            "satellite_drift": 0.85,
            "satellite_radius": 1.25,
            "alpha": 0.78,
        },
        "ambient_b": {
            "filename": "ambient_b_strip.png",
            "length": 11.8,
            "width": 4.8,
            "swing_degrees": 15.0,
            "glow_radius": 6.8,
            "spark_radius": 1.0,
            "alpha": 0.88,
        },
        "ambient_c": {
            "filename": "ambient_c_strip.png",
            "ring_radius": 8.1,
            "ring_thickness": 1.45,
            "scale_pulse": 0.055,
            "swing_degrees": 7.0,
            "core_radius": 2.05,
            "glow_radius": 11.3,
            "alpha": 0.92,
        },
    },
    "sheet": {
        "margin": 20,
        "dark": (0.008, 0.004, 0.020, 1.0),
        "grey": (0.34, 0.32, 0.40, 1.0),
        "ink": (0.76, 0.94, 1.0, 1.0),
        "dim_ink": (0.38, 0.68, 0.78, 1.0),
    },
}

PALETTE = neon_style.STYLE["palette"]
CYAN = np.array(PALETTE["cyan"][:3], dtype=np.float32)
MAGENTA = np.array(PALETTE["magenta"][:3], dtype=np.float32)
VIOLET = np.array(PALETTE["violet"][:3], dtype=np.float32)
WHITE = np.array(PALETTE["white"][:3], dtype=np.float32)
DEEP = np.array((0.018, 0.002, 0.045), dtype=np.float32)

FONT_3X5 = {
    "A": ("010", "101", "111", "101", "101"),
    "B": ("110", "101", "110", "101", "110"),
    "C": ("011", "100", "100", "100", "011"),
    "D": ("110", "101", "101", "101", "110"),
    "E": ("111", "100", "110", "100", "111"),
    "F": ("111", "100", "110", "100", "100"),
    "G": ("011", "100", "101", "101", "011"),
    "H": ("101", "101", "111", "101", "101"),
    "I": ("111", "010", "010", "010", "111"),
    "J": ("001", "001", "001", "101", "010"),
    "K": ("101", "101", "110", "101", "101"),
    "L": ("100", "100", "100", "100", "111"),
    "M": ("101", "111", "111", "101", "101"),
    "N": ("101", "111", "111", "111", "101"),
    "O": ("010", "101", "101", "101", "010"),
    "P": ("110", "101", "110", "100", "100"),
    "Q": ("010", "101", "101", "111", "011"),
    "R": ("110", "101", "110", "101", "101"),
    "S": ("011", "100", "010", "001", "110"),
    "T": ("111", "010", "010", "010", "010"),
    "U": ("101", "101", "101", "101", "111"),
    "V": ("101", "101", "101", "101", "010"),
    "W": ("101", "101", "111", "111", "101"),
    "X": ("101", "101", "010", "101", "101"),
    "Y": ("101", "101", "010", "010", "010"),
    "Z": ("111", "001", "010", "100", "111"),
    "0": ("111", "101", "101", "101", "111"),
    "1": ("010", "110", "010", "010", "111"),
    "2": ("110", "001", "010", "100", "111"),
    "3": ("110", "001", "010", "001", "110"),
    "4": ("101", "101", "111", "001", "001"),
    "5": ("111", "100", "110", "001", "110"),
    "6": ("011", "100", "110", "101", "010"),
    "7": ("111", "001", "010", "010", "010"),
    "8": ("010", "101", "010", "101", "010"),
    "9": ("010", "101", "011", "001", "110"),
    "-": ("000", "000", "111", "000", "000"),
    ".": ("000", "000", "000", "000", "010"),
    " ": ("000", "000", "000", "000", "000"),
}


def configure_blender_scene():
    """Keep the mandated deterministic Eevee/ortho/transparent context."""
    scene = bpy.context.scene
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    scene.render.engine = CONFIG["render"]["engine"]
    if hasattr(scene, "eevee"):
        scene.eevee.taa_render_samples = CONFIG["render"]["samples"]
    scene.render.resolution_x = CONFIG["frame_size"]
    scene.render.resolution_y = CONFIG["frame_size"]
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    scene.render.film_transparent = True
    cam_data = bpy.data.cameras.new("ambient_ortho")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = CONFIG["render"]["ortho_scale"]
    cam = bpy.data.objects.new("ambient_ortho", cam_data)
    bpy.context.collection.objects.link(cam)
    cam.location = (0.0, -8.0, 0.0)
    cam.rotation_euler = (math.radians(90.0), 0.0, 0.0)
    scene.camera = cam
    scene.world.color = (0.0, 0.0, 0.0)


def pixel_grid(size):
    half = size * 0.5
    coords = np.arange(size, dtype=np.float32) + 0.5 - half
    x, y = np.meshgrid(coords, coords)
    return x, -y


def smoothstep(edge0, edge1, value):
    t = np.clip((value - edge0) / (edge1 - edge0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def circle_mask(x, y, cx, cy, radius, softness=0.65):
    d = np.sqrt((x - cx) ** 2 + (y - cy) ** 2)
    return smoothstep(radius + softness, radius - softness, d).astype(np.float32)


def ring_mask(x, y, cx, cy, radius, thickness, softness=0.55):
    d = np.abs(np.sqrt((x - cx) ** 2 + (y - cy) ** 2) - radius)
    return smoothstep(thickness + softness, thickness - softness, d).astype(np.float32)


def diamond_mask(x, y, cx, cy, length, width, angle, softness=0.10):
    ca = math.cos(angle)
    sa = math.sin(angle)
    xr = (x - cx) * ca + (y - cy) * sa
    yr = -(x - cx) * sa + (y - cy) * ca
    d = np.abs(xr) / (length * 0.5) + np.abs(yr) / (width * 0.5)
    return smoothstep(1.0 + softness, 1.0 - softness, d).astype(np.float32)


def angular_mask(x, y, cx, cy, centres, width_radians):
    ang = np.arctan2(y - cy, x - cx)
    result = np.zeros_like(ang, dtype=np.float32)
    for centre in centres:
        delta = (ang - centre + math.pi) % (2.0 * math.pi) - math.pi
        result = np.maximum(result, smoothstep(width_radians, width_radians * 0.45, np.abs(delta)))
    return result.astype(np.float32)


def over(dst, color, mask, opacity=1.0):
    src_a = np.clip(mask * opacity, 0.0, 1.0).astype(np.float32)[..., None]
    rgb = np.asarray(color, dtype=np.float32)[None, None, :]
    dst_a = dst[..., 3:4]
    out_a = src_a + dst_a * (1.0 - src_a)
    safe = np.maximum(out_a, 1.0e-6)
    dst[..., :3] = (rgb * src_a + dst[..., :3] * dst_a * (1.0 - src_a)) / safe
    dst[..., 3:4] = out_a


def loop_amount(phase):
    """0..1..0 cyclic ease with close but distinct first/last frames."""
    return (0.5 - 0.5 * math.cos(phase)
            + 0.050 * math.sin(2.0 * phase)
            + 0.025 * math.sin(3.0 * phase))


def new_frame(size):
    return np.zeros((size, size, 4), dtype=np.float32)


def add_glow(frame, x, y, cx, cy, radius, color, strength):
    over(frame, color, circle_mask(x, y, cx, cy, radius, radius * 0.42), strength)


def frame_ambient_a(index, spec):
    size = CONFIG["frame_size"]
    x, y = pixel_grid(size)
    frame = new_frame(size)
    phase = 2.0 * math.pi * index / CONFIG["frames"]
    pulse = math.sin(phase)
    core_r = spec["core_radius"] + spec["core_pulse"] * pulse

    add_glow(frame, x, y, 0.0, 0.0, spec["glow_radius"], VIOLET, 0.10 + 0.025 * pulse)
    over(frame, DEEP, circle_mask(x, y, 0.0, 0.0, core_r + 0.75, 0.8), 0.34)
    over(frame, CYAN, circle_mask(x, y, 0.0, 0.0, core_r, 0.65), spec["alpha"])
    over(frame, WHITE, circle_mask(x, y, -0.35, 0.25, core_r * 0.43, 0.45), 0.82)

    # Two plankton motes drift on tiny periodic offsets.  The tight orbit keeps
    # frame 7 visually close to frame 0 while still reading as a living cluster.
    satellites = (
        (0.35, CYAN, spec["satellite_orbit"], spec["satellite_radius"]),
        (math.pi + 0.8, MAGENTA, spec["satellite_orbit"] * 0.78, spec["satellite_radius"] * 0.88),
    )
    for base_angle, color, orbit, radius in satellites:
        ang = base_angle + 0.23 * math.sin(phase + base_angle)
        cx = math.cos(ang) * orbit + spec["satellite_drift"] * math.sin(phase)
        cy = math.sin(ang) * orbit * 0.72 + spec["satellite_drift"] * 0.45 * math.cos(phase)
        over(frame, DEEP, circle_mask(x, y, cx, cy, radius + 0.55, 0.6), 0.28)
        over(frame, color, circle_mask(x, y, cx, cy, radius, 0.5), 0.78)
        over(frame, WHITE, circle_mask(x, y, cx - 0.12, cy + 0.10, radius * 0.38, 0.32), 0.62)
    return frame


def frame_ambient_b(index, spec):
    size = CONFIG["frame_size"]
    x, y = pixel_grid(size)
    frame = new_frame(size)
    phase = 2.0 * math.pi * index / CONFIG["frames"]
    pulse = math.sin(phase)
    cycle = loop_amount(phase)
    flicker = 0.35 + 0.65 * cycle
    angle = math.radians(spec["swing_degrees"]) * (cycle - 0.5) * 2.0
    length = spec["length"] * (1.0 + 0.035 * (cycle - 0.5))
    width = spec["width"] * (1.0 - 0.025 * (cycle - 0.5))

    add_glow(frame, x, y, 0.0, 0.0, spec["glow_radius"], MAGENTA, 0.09 + 0.05 * flicker)
    over(frame, DEEP, diamond_mask(x, y, 0.0, 0.0, length + 2.0, width + 1.8, angle, 0.11), 0.42)
    over(frame, MAGENTA, diamond_mask(x, y, 0.0, 0.0, length, width, angle, 0.10), spec["alpha"])
    over(frame, VIOLET, diamond_mask(x, y, -0.3, 0.0, length * 0.72, width * 0.58, angle, 0.09), 0.72)
    over(frame, WHITE, diamond_mask(x, y, 0.4, 0.0, length * 0.42, width * 0.24, angle, 0.08), 0.88)

    # Cyan edge sparks make the silhouette legible over mid-grey as well as black.
    ca = math.cos(angle)
    sa = math.sin(angle)
    tips = ((length * 0.50, 0.0), (-length * 0.47, 0.0))
    for tip_index, (tx, ty) in enumerate(tips):
        px = tx * ca - ty * sa
        py = tx * sa + ty * ca
        rr = spec["spark_radius"] * (1.0 + 0.20 * math.sin(phase + tip_index * math.pi))
        over(frame, CYAN, circle_mask(x, y, px, py, rr, 0.45), 0.90)
    return frame


def frame_ambient_c(index, spec):
    size = CONFIG["frame_size"]
    x, y = pixel_grid(size)
    frame = new_frame(size)
    phase = 2.0 * math.pi * index / CONFIG["frames"]
    cycle = loop_amount(phase)
    pulse = cycle - 0.5
    scale = 1.0 + spec["scale_pulse"] * pulse
    ring_r = spec["ring_radius"] * scale
    swing = math.radians(spec["swing_degrees"]) * pulse * 2.0

    add_glow(frame, x, y, 0.0, 0.0, spec["glow_radius"] * scale, CYAN, 0.11 + 0.025 * cycle)
    over(frame, DEEP, ring_mask(x, y, 0.0, 0.0, ring_r, spec["ring_thickness"] + 0.9, 0.7), 0.38)
    over(frame, CYAN, ring_mask(x, y, 0.0, 0.0, ring_r, spec["ring_thickness"], 0.55), spec["alpha"])

    centres = [swing + i * math.pi * 0.5 for i in range(4)]
    arcs = angular_mask(x, y, 0.0, 0.0, centres, 0.38)
    ring_band = ring_mask(x, y, 0.0, 0.0, ring_r, spec["ring_thickness"] + 0.25, 0.45)
    over(frame, MAGENTA, ring_band * arcs, 0.92)
    hot_centres = [swing + math.pi * 0.25, swing + math.pi * 1.25]
    hot_arcs = angular_mask(x, y, 0.0, 0.0, hot_centres, 0.18)
    over(frame, WHITE, ring_band * hot_arcs, 0.78)

    core_r = spec["core_radius"] * (1.0 + 0.07 * cycle)
    over(frame, DEEP, circle_mask(x, y, 0.0, 0.0, core_r + 0.55, 0.55), 0.32)
    over(frame, VIOLET, circle_mask(x, y, 0.0, 0.0, core_r, 0.48), 0.86)
    over(frame, WHITE, circle_mask(x, y, -0.22, 0.18, core_r * 0.43, 0.34), 0.90)
    return frame


BUILDERS = {
    "ambient_a": frame_ambient_a,
    "ambient_b": frame_ambient_b,
    "ambient_c": frame_ambient_c,
}


def quantize_for_pixel_finish(frame):
    # Keep anti-aliased alpha for readability, but posterize colour very gently
    # toward the limited neon palette used by the painted backgrounds.
    out = frame.copy()
    out[..., :3] = np.floor(np.clip(out[..., :3], 0.0, 1.0) * 31.0 + 0.5) / 31.0
    return out


def make_strip(name):
    spec = CONFIG["particles"][name]
    size = CONFIG["frame_size"]
    frames = []
    for index in range(CONFIG["frames"]):
        frames.append(quantize_for_pixel_finish(BUILDERS[name](index, spec)))
    return np.concatenate(frames, axis=1)


def write_png(path, arr):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    arr = np.clip(arr, 0.0, 1.0).astype(np.float32)
    img = bpy.data.images.new(os.path.basename(path), width=arr.shape[1], height=arr.shape[0], alpha=True)
    img.alpha_mode = "STRAIGHT"
    # Blender's pixel buffer is bottom-up.
    img.pixels.foreach_set(arr[::-1, :, :].reshape(-1))
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


def alpha_over(dst, src, xpos, ypos):
    x0 = int(xpos)
    y0 = int(ypos)
    x1 = x0 + src.shape[1]
    y1 = y0 + src.shape[0]
    if x0 < 0 or y0 < 0 or x1 > dst.shape[1] or y1 > dst.shape[0]:
        raise ValueError("contact sheet placement outside canvas")
    region = dst[y0:y1, x0:x1]
    src_a = src[..., 3:4]
    dst_a = region[..., 3:4]
    out_a = src_a + dst_a * (1.0 - src_a)
    safe = np.maximum(out_a, 1.0e-6)
    region[..., :3] = (src[..., :3] * src_a + region[..., :3] * dst_a * (1.0 - src_a)) / safe
    region[..., 3:4] = out_a


def fill_rect(dst, x0, y0, x1, y1, color):
    dst[int(y0):int(y1), int(x0):int(x1), :] = np.asarray(color, dtype=np.float32)


def draw_text(dst, text, xpos, ypos, color, scale=2):
    xcursor = int(xpos)
    for char in text.upper():
        glyph = FONT_3X5.get(char, FONT_3X5[" "])
        for gy, row in enumerate(glyph):
            for gx, bit in enumerate(row):
                if bit == "1":
                    fill_rect(dst, xcursor + gx * scale, ypos + gy * scale,
                              xcursor + (gx + 1) * scale, ypos + (gy + 1) * scale, color)
        xcursor += 4 * scale


def nearest_scale(src, factor):
    return np.repeat(np.repeat(src, factor, axis=0), factor, axis=1)


def strip_frame(strip, index):
    size = CONFIG["frame_size"]
    return strip[:, index * size:(index + 1) * size, :]


def build_contact_sheet(strips):
    width, height = CONFIG["contact_size"]
    canvas = np.zeros((height, width, 4), dtype=np.float32)
    canvas[..., 3] = 1.0
    top = np.array((0.006, 0.002, 0.016), dtype=np.float32)
    bottom = np.array((0.018, 0.004, 0.035), dtype=np.float32)
    ramp = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    canvas[..., :3] = top * (1.0 - ramp) + bottom * ramp

    sheet = CONFIG["sheet"]
    margin = sheet["margin"]
    panel_w = width - margin * 2
    panel_h = 136
    row_step = panel_h + 6
    names = ("ambient_a", "ambient_b", "ambient_c")
    short_names = {"ambient_a": "AMB A", "ambient_b": "AMB B", "ambient_c": "AMB C"}

    draw_text(canvas, "LEVEL 1 NEON REEF  AMBIENT PARTICLES", margin, 7,
              sheet["ink"], scale=2)

    row = 0
    for name in names:
        for backdrop_key, backdrop_label in (("dark", "DARK"), ("grey", "MID GREY")):
            x0 = margin
            y0 = 28 + row * row_step
            x1 = x0 + panel_w
            y1 = y0 + panel_h
            fill_rect(canvas, x0, y0, x1, y1, sheet[backdrop_key])
            fill_rect(canvas, x0, y0, x1, y0 + 2, (CYAN[0], CYAN[1], CYAN[2], 0.78))
            fill_rect(canvas, x0, y1 - 2, x1, y1, (MAGENTA[0], MAGENTA[1], MAGENTA[2], 0.68))

            strip = strips[name]
            strip4x = nearest_scale(strip, 4)
            # The complete 4x strip is the main audition.  The complete 1x
            # strip sits at the right, so both scales are checked over the
            # same opaque backdrop in every row.
            alpha_over(canvas, strip4x, x0 + 112, y0 + 4)
            alpha_over(canvas, strip, x0 + 1208, y0 + 52)

            draw_text(canvas, short_names[name], x0 + 10, y0 + 16, sheet["ink"], scale=2)
            draw_text(canvas, backdrop_label, x0 + 10, y0 + 38, sheet["dim_ink"], scale=2)
            draw_text(canvas, "4X FULL", x0 + 10, y0 + 72, sheet["dim_ink"], scale=1)
            draw_text(canvas, "1X FULL", x0 + 1208, y0 + 30, sheet["dim_ink"], scale=1)
            row += 1
    return canvas


def validate_outputs(strips, sheet):
    expected_strip = (CONFIG["strip_height"], CONFIG["strip_width"])
    for name, strip in strips.items():
        if strip.shape[:2] != expected_strip:
            raise RuntimeError("%s has shape %r, expected %r" % (name, strip.shape[:2], expected_strip))
        for frame_index in range(CONFIG["frames"]):
            if float(np.max(strip_frame(strip, frame_index)[..., 3])) <= 0.0:
                raise RuntimeError("%s frame %d is empty" % (name, frame_index))
    if sheet.shape[:2] != (CONFIG["contact_size"][1], CONFIG["contact_size"][0]):
        raise RuntimeError("contact sheet size mismatch")


def main():
    configure_blender_scene()
    os.makedirs(OUT_DIR, exist_ok=True)
    strips = {}
    for name in ("ambient_a", "ambient_b", "ambient_c"):
        print("[level1_ambient] building " + name, flush=True)
        strips[name] = make_strip(name)
        write_png(os.path.join(OUT_DIR, CONFIG["particles"][name]["filename"]), strips[name])
    print("[level1_ambient] composing contact sheet", flush=True)
    sheet = build_contact_sheet(strips)
    validate_outputs(strips, sheet)
    write_png(os.path.join(OUT_DIR, "contact_sheet.png"), sheet)
    print("[level1_ambient] done", flush=True)


if __name__ == "__main__":
    main()
