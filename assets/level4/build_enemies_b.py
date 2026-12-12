"""Procedural toon/cel enemy sprites for Level 4 batch E2 (ART-L4E2).

Builds three 48x44 side-view enemy sprites in Blender, using the approved
flat-shaded toon/cel helper pipeline and the PNG/compositing helpers from the
Level 3 enemy build. No external textures, network access, or addons.

Outputs:
  assets/level4/enemy_paint_can.png
  assets/level4/enemy_comic_bubble.png
  assets/level4/enemy_balloon_bomber.png
  matching copies in assets/level1/extras/
  assets/level4/enemies_b_contact.png (all three at 1x and 3x)

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level4/build_enemies_b.py
"""
import importlib.util
import math
import os
import shutil
import tempfile

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
TOON_BUILD_PATH = os.path.join(REPO_ROOT, "assets", "auditions", "toon_cel", "build.py")
L3_BUILD_PATH = os.path.join(REPO_ROOT, "assets", "level3", "build_enemies.py")
LEVEL4_OUT = os.environ.get("LEVEL4_OUT", HERE)
LEVEL1_EXTRAS_OUT = os.environ.get(
    "LEVEL1_EXTRAS_OUT", os.path.join(REPO_ROOT, "assets", "level1", "extras")
)


def _load_module(module_name, path):
    spec = importlib.util.spec_from_file_location(module_name, path)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


toon = _load_module("toon_cel_helpers", TOON_BUILD_PATH)
png_tools = _load_module("level3_png_helpers", L3_BUILD_PATH)

SEED = 4402
SUPERSAMPLE = 4
CONTACT_SHEET_NAME = "enemies_b_contact"

ASSETS = {
    "enemy_paint_can": (48, 44),
    "enemy_comic_bubble": (48, 44),
    "enemy_balloon_bomber": (48, 44),
}

STYLE = {
    "palette": {
        "ink": "#171427",
        "hot_pink": "#ff4fa3",
        "pink_shadow": "#c92876",
        "sunny_yellow": "#ffd84f",
        "yellow_shadow": "#e39b28",
        "cyan": "#31dfff",
        "cyan_shadow": "#168bb8",
        "violet": "#8f55ff",
        "violet_shadow": "#5530a8",
        "bubble_white": "#fff8df",
        "bomb_dark": "#262139",
        "rope": "#171427",
        "spark": "#fff06a",
        "sheet_bg": "#202139",
        "sheet_panel": "#34365c",
        "sheet_card": "#45486f",
        "sheet_label": "#fff06a",
        "sheet_sub": "#8ee6ff",
    },
    "outline_thickness": 0.115,
    "camera_padding": 1.075,
    "render_samples": 8,
    "contact": {
        "width": 760,
        "height": 390,
        "scale_large": 3,
        "margin": 26,
        "header_y": 18,
        "panel_top": 58,
    },
}

# Extend the approved toon palette rather than editing the audition script.
toon.STYLE["palette"].update(STYLE["palette"])
toon.STYLE["outline"]["thickness"] = STYLE["outline_thickness"]
toon.STYLE["render"]["samples"] = STYLE["render_samples"]

RENDER_CACHE = {}


def reset_toon_scene():
    toon.reset_scene()
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE_NEXT"
    scene.eevee.taa_render_samples = STYLE["render_samples"]
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    scene.render.film_transparent = True
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"
    scene.view_settings.exposure = 0.0
    return scene


def add_lighting():
    # Point lights keep the Shader-to-RGB cel bands crisp without realism gradients.
    def point(name, location, energy, color_key, size):
        data = bpy.data.lights.new(name, "POINT")
        data.energy = energy
        data.color = toon.color_hex(color_key)[:3]
        data.shadow_soft_size = size
        obj = bpy.data.objects.new(name, data)
        obj.location = location
        bpy.context.collection.objects.link(obj)

    point("L4 Key", (2.8, -5.5, 4.5), 760.0, "bubble_white", 1.4)
    point("L4 Fill", (-3.4, -3.0, -2.4), 300.0, "cyan", 2.5)


def disk(name, location, radius, color, outline=True, vertices=20, emission=False):
    return toon.cylinder(
        name,
        location,
        radius,
        0.08,
        color,
        axis="Y",
        vertices=vertices,
        outline=outline,
        emission=emission,
    )


def halftone_dots(prefix, centers, radius, color):
    objects = []
    for idx, (x, z) in enumerate(centers):
        objects.append(
            disk(
                "%s halftone %02d" % (prefix, idx),
                (x, -0.53, z),
                radius,
                color,
                outline=False,
                vertices=12,
            )
        )
    return objects


def wobbly_bubble_points(seed=SEED, count=28):
    # Fixed trigonometric wobble: deterministic, convex enough to read as one inked bubble.
    pts = []
    for i in range(count):
        a = math.tau * i / count
        r = 1.0 + 0.105 * math.sin(3.0 * a + seed * 0.01) + 0.055 * math.sin(7.0 * a)
        pts.append((math.cos(a) * 1.36 * r, math.sin(a) * 1.10 * r))
    return pts


def scene_mesh_objects():
    return [obj for obj in bpy.context.scene.objects if obj.type == "MESH"]


def render_sprite(name):
    width, height = ASSETS[name]
    scene = bpy.context.scene
    scene.render.resolution_x = width * SUPERSAMPLE
    scene.render.resolution_y = height * SUPERSAMPLE
    scene.render.resolution_percentage = 100

    objects = scene_mesh_objects()
    mins, maxs = toon.scene_bounds_xz(objects)
    cx = (mins.x + maxs.x) * 0.5
    cz = (mins.y + maxs.y) * 0.5
    aspect = width / float(height)
    subject_w = maxs.x - mins.x
    subject_h = maxs.y - mins.y
    ortho = max(subject_w, subject_h * aspect) * STYLE["camera_padding"]

    cam_data = bpy.data.cameras.new(name + " ortho")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = ortho
    cam_data.clip_start = 0.1
    cam_data.clip_end = 160.0
    cam = bpy.data.objects.new(name + " ortho", cam_data)
    bpy.context.collection.objects.link(cam)
    cam.location = (cx, -toon.STYLE["camera"]["distance"], cz)
    toon.point_camera(cam, (cx, 0.0, cz))
    scene.camera = cam

    add_lighting()

    with tempfile.NamedTemporaryFile(suffix=".png", delete=False) as tmp:
        tmp_path = tmp.name
    try:
        scene.render.filepath = tmp_path
        bpy.ops.render.render(write_still=True)
        hi = png_tools.read_png_rgba(tmp_path)
    finally:
        if os.path.exists(tmp_path):
            os.remove(tmp_path)

    arr = png_tools.downsample_premultiplied(hi, SUPERSAMPLE)
    os.makedirs(LEVEL4_OUT, exist_ok=True)
    os.makedirs(LEVEL1_EXTRAS_OUT, exist_ok=True)
    out_path = os.path.join(LEVEL4_OUT, name + ".png")
    png_tools.write_png(out_path, arr)
    shutil.copy2(out_path, os.path.join(LEVEL1_EXTRAS_OUT, name + ".png"))
    RENDER_CACHE[name] = arr
    print("level4 rendered %s (%dx%d) -> %s" % (name, width, height, out_path), flush=True)
    return arr


def build_enemy_paint_can():
    """Paint-can turret: parked can body, splat muzzle and cartoon face."""
    reset_toon_scene()

    # Squat bouncy can silhouette, with feet and lid making the parked-turret read.
    body_pts = [
        (-1.02, -1.05), (0.92, -1.08), (1.18, -0.86), (1.26, 0.72),
        (1.06, 1.05), (-0.88, 1.10), (-1.16, 0.82), (-1.24, -0.78),
    ]
    toon.prism("Paint Can body", body_pts, 0.74, "hot_pink")
    lid_pts = [(-1.15, 0.92), (1.08, 0.90), (1.30, 1.13), (1.08, 1.38), (-0.98, 1.40), (-1.30, 1.16)]
    toon.prism("Paint Can sunny lid", lid_pts, 0.80, "sunny_yellow")
    base_pts = [(-0.96, -1.16), (0.92, -1.18), (1.12, -0.98), (-1.12, -0.94)]
    toon.prism("Paint Can violet base", base_pts, 0.82, "violet")

    # Label and stylized paint splash bolt.
    label_pts = [(-0.74, -0.58), (0.56, -0.62), (0.72, 0.30), (-0.62, 0.42)]
    toon.prism("Paint Can cyan label", label_pts, 0.78, "cyan", yoff=-0.03)
    bolt_pts = [(-0.18, 0.28), (0.28, 0.30), (0.02, -0.02), (0.36, -0.04), (-0.30, -0.54), (-0.08, -0.14), (-0.42, -0.12)]
    toon.prism("Paint Can label bolt", bolt_pts, 0.80, "sunny_yellow", yoff=-0.08, outline=False)

    # Right-facing splat barrel with a chunky violet muzzle and escaping drops.
    toon.cylinder("Paint Can barrel", (1.55, -0.05, -0.08), 0.28, 0.82, "ink", axis="X", vertices=20)
    toon.cylinder("Paint Can muzzle rim", (1.98, -0.06, -0.08), 0.38, 0.22, "violet", axis="X", vertices=20)
    toon.cylinder("Paint Can muzzle hole", (2.10, -0.10, -0.08), 0.22, 0.08, "bomb_dark", axis="X", vertices=18, outline=False)
    for idx, (x, z, r, col) in enumerate(((2.34, 0.20, 0.13, "cyan"), (2.42, -0.05, 0.11, "sunny_yellow"), (2.30, -0.30, 0.10, "hot_pink"))):
        toon.uv_sphere("Paint splat %02d" % idx, (x, -0.15, z), (r, 0.08, r), col, outline=False, segments=16, rings=8, emission=True)

    # Cartoon eyes and heavy brows on the front of the can.
    disk("Paint Can eye white A", (0.30, -0.47, 0.63), 0.20, "bubble_white", outline=True, vertices=16)
    disk("Paint Can eye white B", (0.76, -0.47, 0.59), 0.18, "bubble_white", outline=True, vertices=16)
    disk("Paint Can pupil A", (0.36, -0.54, 0.60), 0.075, "ink", outline=False, vertices=12)
    disk("Paint Can pupil B", (0.81, -0.54, 0.56), 0.070, "ink", outline=False, vertices=12)
    brow_a = [(0.08, 0.86), (0.52, 0.77), (0.54, 0.88), (0.12, 0.97)]
    brow_b = [(0.58, 0.84), (0.98, 0.72), (1.00, 0.83), (0.62, 0.95)]
    toon.prism("Paint Can brow A", brow_a, 0.82, "ink", yoff=-0.12, outline=False)
    toon.prism("Paint Can brow B", brow_b, 0.82, "ink", yoff=-0.12, outline=False)

    # Small parked feet and halftone print texture on the lower pink shell.
    foot_l = [(-0.82, -1.12), (-0.48, -1.12), (-0.38, -1.42), (-0.90, -1.42)]
    foot_r = [(0.40, -1.12), (0.76, -1.12), (0.88, -1.42), (0.30, -1.42)]
    toon.prism("Paint Can foot L", foot_l, 0.64, "ink")
    toon.prism("Paint Can foot R", foot_r, 0.64, "ink")
    halftone_dots(
        "paint can",
        [(-0.88, -0.60), (-0.66, -0.78), (-0.91, -0.28), (-0.55, -0.43), (-0.28, -0.76)],
        0.070,
        "pink_shadow",
    )
    return render_sprite("enemy_paint_can")


def build_enemy_comic_bubble():
    """Drifting speech bubble with inked burst lines, expressive face, no weapon."""
    reset_toon_scene()

    # One continuous wobbly bubble silhouette; the tail trails back to the left.
    bubble_pts = wobbly_bubble_points()
    toon.prism("Comic Bubble body", bubble_pts, 0.78, "bubble_white")
    tail_pts = [(-0.86, -0.56), (-1.76, -1.20), (-0.52, -0.90)]
    toon.prism("Comic Bubble tail", tail_pts, 0.75, "bubble_white")

    # Cel shade crescent and halftone print dots.
    shade_pts = [(-0.96, -0.52), (0.78, -0.52), (1.03, -0.88), (0.36, -1.04), (-0.66, -0.96)]
    toon.prism("Comic Bubble cyan shade", shade_pts, 0.79, "cyan", yoff=-0.06, outline=False)
    halftone_dots(
        "comic bubble",
        [(-0.82, 0.48), (-0.55, 0.34), (-0.28, 0.51), (-0.76, 0.12), (-0.38, 0.08), (0.00, 0.28)],
        0.070,
        "violet",
    )

    # Face at the forward/right side: big eyes and a determined zigzag mouth.
    disk("Comic Bubble eye white A", (0.40, -0.49, 0.35), 0.25, "bubble_white", outline=True, vertices=18)
    disk("Comic Bubble eye white B", (0.91, -0.49, 0.30), 0.22, "bubble_white", outline=True, vertices=18)
    disk("Comic Bubble pupil A", (0.47, -0.56, 0.31), 0.095, "ink", outline=False, vertices=12)
    disk("Comic Bubble pupil B", (0.97, -0.56, 0.26), 0.085, "ink", outline=False, vertices=12)
    mouth_pts = [(0.34, -0.25), (0.52, -0.12), (0.70, -0.27), (0.89, -0.14), (1.04, -0.28), (1.00, -0.40), (0.86, -0.29), (0.68, -0.43), (0.50, -0.28), (0.38, -0.38)]
    toon.prism("Comic Bubble mouth", mouth_pts, 0.82, "ink", yoff=-0.12, outline=False)

    # Burst/memory action ticks trailing behind, suggesting the pop-on-death ring.
    tick_specs = [
        ("upper", [(-1.30, 0.62), (-1.72, 0.92), (-1.38, 0.44)]),
        ("mid", [(-1.48, 0.02), (-1.96, 0.02), (-1.50, -0.16)]),
        ("lower", [(-1.18, -0.68), (-1.55, -1.02), (-1.30, -0.50)]),
    ]
    for label, pts in tick_specs:
        toon.prism("Comic Bubble burst tick " + label, pts, 0.54, "sunny_yellow")
    return render_sprite("enemy_comic_bubble")


def build_enemy_balloon_bomber():
    """Slow hot-pink balloon with a hanging bomb and rear fins."""
    reset_toon_scene()

    # Rear fins make the forward/right drift readable despite the round envelope.
    fin_top = [(-1.02, 0.54), (-1.84, 1.06), (-1.55, 0.30)]
    fin_low = [(-1.00, -0.10), (-1.78, -0.60), (-1.48, 0.10)]
    toon.prism("Balloon Bomber upper fin", fin_top, 0.58, "sunny_yellow")
    toon.prism("Balloon Bomber lower fin", fin_low, 0.58, "cyan")

    # Big bouncy balloon envelope and alternating saturated panels.
    toon.uv_sphere("Balloon Bomber envelope", (0.0, 0.0, 0.58), (1.32, 0.60, 1.42), "hot_pink", segments=28, rings=14)
    panel_center = [(-0.10, 1.52), (0.24, 1.30), (0.32, -0.22), (0.04, -0.56), (-0.20, -0.20), (-0.26, 1.28)]
    toon.prism("Balloon Bomber yellow panel", panel_center, 0.64, "sunny_yellow", yoff=-0.05, outline=False)
    panel_front = [(0.62, 1.32), (0.96, 0.98), (0.88, 0.02), (0.52, -0.38), (0.38, 0.26), (0.40, 1.12)]
    toon.prism("Balloon Bomber cyan panel", panel_front, 0.65, "cyan", yoff=-0.07, outline=False)
    halftone_dots(
        "balloon",
        [(-0.72, 0.95), (-0.48, 0.74), (-0.84, 0.48), (-0.42, 0.28), (-0.66, 0.03)],
        0.072,
        "pink_shadow",
    )

    # Balloon neck, violet suspension band, ropes and small bomber gondola.
    neck_pts = [(-0.34, -0.58), (0.34, -0.58), (0.22, -0.90), (-0.22, -0.90)]
    toon.prism("Balloon Bomber neck", neck_pts, 0.62, "violet")
    rope_l = [(-0.30, -0.84), (-0.22, -0.84), (-0.48, -1.38), (-0.56, -1.38)]
    rope_r = [(0.24, -0.84), (0.32, -0.84), (0.52, -1.38), (0.44, -1.38)]
    toon.prism("Balloon Bomber rope L", rope_l, 0.50, "rope", outline=False)
    toon.prism("Balloon Bomber rope R", rope_r, 0.50, "rope", outline=False)
    basket_pts = [(-0.58, -1.38), (0.58, -1.38), (0.46, -1.78), (-0.48, -1.78)]
    toon.prism("Balloon Bomber gondola", basket_pts, 0.66, "sunny_yellow")
    band_pts = [(-0.55, -1.44), (0.55, -1.44), (0.51, -1.56), (-0.53, -1.56)]
    toon.prism("Balloon Bomber gondola band", band_pts, 0.69, "violet", yoff=-0.06, outline=False)

    # Bomb slung beneath: dark round body, cyan cap, yellow spark.
    toon.uv_sphere("Balloon Bomber bomb", (0.0, -0.02, -1.98), (0.38, 0.30, 0.38), "bomb_dark", segments=20, rings=10)
    toon.cylinder("Balloon Bomber bomb cap", (0.0, -0.08, -1.67), 0.14, 0.12, "cyan", axis="Z", vertices=14, outline=True)
    spark_pts = [(0.02, -1.54), (0.16, -1.42), (0.11, -1.56), (0.28, -1.57), (0.11, -1.66), (0.16, -1.82), (0.02, -1.70), (-0.12, -1.82), (-0.06, -1.65), (-0.24, -1.57), (-0.07, -1.56)]
    toon.prism("Balloon Bomber spark", spark_pts, 0.36, "spark", yoff=-0.15, outline=False)

    # Tiny forward goggle/eye on the envelope gives the otherwise round craft a face.
    disk("Balloon Bomber eye rim", (0.76, -0.55, 0.58), 0.22, "violet", outline=True, vertices=16)
    disk("Balloon Bomber eye", (0.79, -0.61, 0.58), 0.12, "bubble_white", outline=False, vertices=14)
    disk("Balloon Bomber pupil", (0.84, -0.66, 0.56), 0.055, "ink", outline=False, vertices=10)
    return render_sprite("enemy_balloon_bomber")


BUILDERS = {
    "enemy_paint_can": build_enemy_paint_can,
    "enemy_comic_bubble": build_enemy_comic_bubble,
    "enemy_balloon_bomber": build_enemy_balloon_bomber,
}


def build_contact_sheet():
    cs = STYLE["contact"]
    w, h = cs["width"], cs["height"]
    canvas = np.zeros((h, w, 4), dtype=np.uint8)
    canvas[:, :] = (32, 33, 57, 255)

    png_tools.draw_text(canvas, 28, cs["header_y"], "LEVEL 4 TOON ENEMIES B - 1X AND 3X", (255, 240, 106, 255), scale=2)
    order = tuple(BUILDERS.keys())
    col_w = (w - 2 * cs["margin"]) // len(order)
    scale_big = cs["scale_large"]

    for idx, key in enumerate(order):
        sprite = RENDER_CACHE[key]
        sh, sw = sprite.shape[:2]
        x0 = cs["margin"] + idx * col_w
        panel_w = col_w - 14
        panel_y0 = cs["panel_top"]
        panel_y1 = h - 22
        canvas[panel_y0:panel_y1, x0:x0 + panel_w] = (52, 54, 92, 255)
        canvas[panel_y0:panel_y0 + 2, x0:x0 + panel_w] = (143, 85, 255, 255)
        canvas[panel_y1 - 2:panel_y1, x0:x0 + panel_w] = (143, 85, 255, 255)
        canvas[panel_y0:panel_y1, x0:x0 + 2] = (143, 85, 255, 255)
        canvas[panel_y0:panel_y1, x0 + panel_w - 2:x0 + panel_w] = (143, 85, 255, 255)

        short_name = key.replace("enemy_", "").replace("_", " ").upper()
        png_tools.draw_text(canvas, x0 + 10, panel_y0 + 10, short_name, (255, 240, 106, 255), scale=1)
        png_tools.draw_text(canvas, x0 + 10, panel_y0 + 22, "%dx%d" % (sw, sh), (142, 230, 255, 255), scale=1)

        bw, bh = sw * scale_big, sh * scale_big
        bx = x0 + (panel_w - bw) // 2
        by = panel_y0 + 42 + (198 - bh) // 2
        png_tools.alpha_blit(canvas, sprite, bx, by, scale=scale_big)
        png_tools.draw_text(canvas, x0 + 10, panel_y0 + 232, "3X", (142, 230, 255, 255), scale=1)

        sx0 = x0 + 10
        sx1 = x0 + panel_w - 10
        sy0 = panel_y0 + 250
        sy1 = panel_y1 - 10
        mid_x = (sx0 + sx1) // 2
        canvas[sy0:sy1, sx0:mid_x] = (32, 33, 57, 255)
        canvas[sy0:sy1, mid_x:sx1] = (69, 72, 111, 255)
        ox = x0 + (panel_w - sw) // 2
        oy = sy0 + ((sy1 - sy0) - sh) // 2
        png_tools.alpha_blit(canvas, sprite, ox, oy, scale=1)
        png_tools.draw_text(canvas, sx0 + 4, sy0 + 4, "1X", (142, 230, 255, 255), scale=1)

    os.makedirs(LEVEL4_OUT, exist_ok=True)
    out_path = os.path.join(LEVEL4_OUT, CONTACT_SHEET_NAME + ".png")
    png_tools.write_png(out_path, canvas)
    print("level4 rendered %s (%dx%d) -> %s" % (CONTACT_SHEET_NAME, w, h, out_path), flush=True)
    return canvas


def main():
    os.makedirs(LEVEL4_OUT, exist_ok=True)
    os.makedirs(LEVEL1_EXTRAS_OUT, exist_ok=True)
    for name, builder in BUILDERS.items():
        builder()
    build_contact_sheet()


if __name__ == "__main__":
    main()
