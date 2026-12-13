"""Procedural ambient foreground particles for Level 3, "Vein Choir" (ART-AMB-L3).

Run from the repository root:
    blender -b -P assets/level3/ambient/build.py

Outputs three deterministic 256x32 looping strips (eight 32x32 frames each):
  - ambient_a_strip.png: small slow blood-motes, dim and subtle
  - ambient_b_strip.png: medium tissue flecks turning gently
  - ambient_c_strip.png: larger rare spore/cell accents with a soft glow
plus contact_sheet.png at 1600x900. The strips are rendered in Eevee through an
orthographic camera at 4x and area-downsampled with numpy; the contact sheet is
composited with nearest-neighbour enlargement. No textures, addons, or network.
"""
import math
import os
import time

import bpy
import numpy as np

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
OUT_DIR = os.environ.get("LEVEL3_AMBIENT_OUT") or SCRIPT_DIR

FRAMES = 8
FRAME_SIZE = 32
STRIP_WIDTH = FRAME_SIZE * FRAMES
SUPER = 4
CONTACT_SIZE = (1600, 900)

ASSETS = {
    "ambient_a_strip": {"kind": "motes", "seed": 7301},
    "ambient_b_strip": {"kind": "flecks", "seed": 7411},
    "ambient_c_strip": {"kind": "spores", "seed": 7523},
}

# Crimson / bile-amber palette sampled from the Level 3 track and boss backdrops.
STYLE = {
    "palette": {
        "void": (0.006, 0.001, 0.003, 1.0),
        "clot_shadow": (0.055, 0.003, 0.010, 1.0),
        "maroon_deep": (0.125, 0.006, 0.018, 1.0),
        "flesh_dark": (0.190, 0.012, 0.026, 1.0),
        "flesh_mid": (0.340, 0.025, 0.045, 1.0),
        "crimson_rich": (0.570, 0.025, 0.080, 1.0),
        "blood_bright": (0.820, 0.075, 0.135, 1.0),
        "wet_rose": (0.980, 0.310, 0.360, 1.0),
        "sinew_pale": (0.760, 0.470, 0.430, 1.0),
        "bone_dim": (0.590, 0.450, 0.370, 1.0),
        "bile_amber": (0.930, 0.520, 0.050, 1.0),
        "spore_glow": (1.000, 0.105, 0.220, 1.0),
    },
    "render": {
        "engine": "BLENDER_EEVEE_NEXT",
        "samples": 2,
        "resolution_percentage": 100,
    },
    "shading": {
        "view_transform": "Standard",
        "look": "Medium High Contrast",
        "exposure": 0.0,
    },
    "camera": {
        "distance": 8.0,
        "width": float(FRAMES),
    },
    "motes": {
        "radius_x": 0.170,
        "radius_z": 0.112,
        "drift": 0.034,
        "tilt": 0.32,
        "glint_radius": 0.018,
    },
    "flecks": {
        "radius": 0.285,
        "wobble": 0.20,
        "inner_scale": 0.62,
        "flicker": 0.16,
    },
    "spores": {
        "body_radius": 0.300,
        "rim_radius": 0.326,
        "halo_radius": 0.445,
        "pulse": 0.065,
        "nucleus_radius": 0.065,
        "nucleus_orbit": 0.070,
    },
    "sheet": {
        "dark": (0.018, 0.004, 0.012, 1.0),
        "grey": (0.245, 0.235, 0.245, 1.0),
        "panel_edge": (0.520, 0.025, 0.080, 1.0),
        "amber_edge": (0.930, 0.520, 0.050, 1.0),
    },
}


def pal(name):
    return STYLE["palette"][name]


def with_alpha(rgba, alpha):
    return (rgba[0], rgba[1], rgba[2], alpha)


def scaled_color(rgba, scale):
    return (min(1.0, rgba[0] * scale), min(1.0, rgba[1] * scale),
            min(1.0, rgba[2] * scale), rgba[3])


def asset_path(filename):
    return os.path.join(OUT_DIR, filename)


def reset_scene():
    scene = bpy.context.scene
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for blocks in (bpy.data.meshes, bpy.data.curves, bpy.data.cameras,
                   bpy.data.lights, bpy.data.materials):
        for block in list(blocks):
            blocks.remove(block)
    scene.camera = None
    if scene.world:
        scene.world.use_nodes = False
        scene.world.color = STYLE["palette"]["void"][:3]
    return scene


def flat_material(name, rgba, alpha=1.0, strength=1.0):
    """Unlit transparent-capable material; flat graphic colour like the track art."""
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    transparent = nodes.new("ShaderNodeBsdfTransparent")
    emission = nodes.new("ShaderNodeEmission")
    emission.inputs["Color"].default_value = rgba
    emission.inputs["Strength"].default_value = strength
    mix = nodes.new("ShaderNodeMixShader")
    mix.inputs[0].default_value = alpha
    links.new(transparent.outputs[0], mix.inputs[1])
    links.new(emission.outputs[0], mix.inputs[2])
    links.new(mix.outputs[0], out.inputs["Surface"])
    try:
        mat.surface_render_method = "BLENDED"
    except (TypeError, ValueError):
        pass
    return mat


def plate(name, points_xz, material, xoff=0.0, zoff=0.0, y=0.0):
    mesh = bpy.data.meshes.new(name + "_mesh")
    verts = [(x + xoff, y, z + zoff) for x, z in points_xz]
    mesh.from_pydata(verts, [], [tuple(range(len(verts)))])
    mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def line_plate(name, points_xz, width, material, xoff=0.0, zoff=0.0, y=-0.01):
    """Small camera-facing stroke built as a triangle-strip-like polygon chain."""
    if len(points_xz) < 2:
        return None
    pieces = []
    for idx in range(len(points_xz) - 1):
        x0, z0 = points_xz[idx]
        x1, z1 = points_xz[idx + 1]
        dx, dz = x1 - x0, z1 - z0
        length = math.hypot(dx, dz)
        if length <= 1.0e-6:
            continue
        nx, nz = -dz / length * width * 0.5, dx / length * width * 0.5
        pieces.append([(x0 - nx, z0 - nz), (x0 + nx, z0 + nz),
                       (x1 + nx, z1 + nz), (x1 - nx, z1 - nz)])
    for piece_idx, piece in enumerate(pieces):
        plate(name + "_%02d" % piece_idx, piece, material, xoff, zoff, y)


def ellipse_points(rx, rz, count=24, angle=0.0, wobble=0.0, seed=0.0):
    pts = []
    ca, sa = math.cos(angle), math.sin(angle)
    for i in range(count):
        t = math.tau * i / count
        scale = 1.0
        if wobble:
            scale += wobble * math.sin(t * 3.0 + seed) + wobble * 0.45 * math.sin(t * 5.0 - seed * 0.7)
        x, z = math.cos(t) * rx * scale, math.sin(t) * rz * scale
        pts.append((x * ca - z * sa, x * sa + z * ca))
    return pts


def irregular_points(radius, count, wobble, seed):
    pts = []
    for i in range(count):
        t = math.tau * i / count
        r = radius * (1.0 + wobble * math.sin(t * 2.0 + seed)
                      + wobble * 0.55 * math.sin(t * 5.0 + seed * 1.71))
        pts.append((math.cos(t) * r, math.sin(t) * r))
    return pts


def transform(points, angle, scale=1.0):
    ca, sa = math.cos(angle), math.sin(angle)
    return [((x * ca - z * sa) * scale, (x * sa + z * ca) * scale) for x, z in points]


def cell_center(frame):
    return frame - (FRAMES - 1) * 0.5


def add_mote_frame(frame, mats):
    cfg = STYLE["motes"]
    phase = math.tau * frame / FRAMES
    cx = cell_center(frame) + math.cos(phase) * cfg["drift"]
    cz = math.sin(phase) * cfg["drift"] * 0.72
    tilt = math.sin(phase) * cfg["tilt"]
    pulse = 1.0 + 0.055 * math.sin(phase + 0.4)
    rx, rz = cfg["radius_x"] * pulse, cfg["radius_z"] * pulse

    shadow = ellipse_points(rx * 1.04, rz * 1.08, 20, tilt)
    plate("mote_shadow_%d" % frame, shadow, mats["mote_shadow"], cx, cz - 0.008, 0.04)
    body = ellipse_points(rx, rz, 20, tilt)
    plate("mote_body_%d" % frame, body, mats["mote_body"], cx, cz, 0.02)
    inset = ellipse_points(rx * 0.52, rz * 0.48, 16, tilt)
    plate("mote_inset_%d" % frame, inset, mats["mote_inset"], cx, cz + 0.004, -0.01)
    # A tiny wet glint orbits with the same period, so frame 7 flows into frame 0.
    gx = math.cos(phase) * rx * 0.50
    gz = math.sin(phase) * rz * 0.42
    glint = ellipse_points(cfg["glint_radius"], cfg["glint_radius"] * 0.72, 10, tilt)
    plate("mote_glint_%d" % frame, glint, mats["mote_glint"], cx + gx, cz + gz, -0.03)


def add_fleck_frame(frame, mats):
    cfg = STYLE["flecks"]
    phase = math.tau * frame / FRAMES
    cx = cell_center(frame)
    seed = 73.01 + 0.37
    base = irregular_points(cfg["radius"], 9, cfg["wobble"], seed)
    # One complete rotation in eight frames is exact and seamless.
    spun = transform(base, phase)
    flicker = 1.0 - cfg["flicker"] * 0.5 + cfg["flicker"] * math.sin(phase * 2.0)
    body_mat = mats["fleck_body_hi" if flicker > 1.0 else "fleck_body"]

    shadow = transform([(x * 1.06, z * 1.06) for x, z in base], phase)
    plate("fleck_shadow_%d" % frame, shadow, mats["fleck_shadow"], cx, -0.010, 0.05)
    plate("fleck_body_%d" % frame, spun, body_mat, cx, 0.0, 0.02)

    inner = irregular_points(cfg["radius"] * cfg["inner_scale"], 7, cfg["wobble"] * 0.65, seed + 1.9)
    plate("fleck_inner_%d" % frame, transform(inner, phase), mats["fleck_inner"], cx, 0.004, -0.01)
    line_plate("fleck_sinew_%d" % frame,
               transform([(-0.15, -0.03), (-0.04, 0.035), (0.12, 0.01)], phase),
               0.018, mats["fleck_sinew"], cx, 0.0, -0.03)
    line_plate("fleck_edge_%d" % frame,
               transform([(0.03, -0.18), (0.17, -0.08)], phase),
               0.015, mats["fleck_edge"], cx, 0.0, -0.035)


def add_spore_frame(frame, mats):
    cfg = STYLE["spores"]
    phase = math.tau * frame / FRAMES
    cx = cell_center(frame)
    pulse = 1.0 + cfg["pulse"] * math.sin(phase)
    halo_pulse = 1.0 + cfg["pulse"] * 1.65 * math.sin(phase)

    # Layered translucent discs approximate a soft radial glow while staying unlit.
    for layer, (scale, mat) in enumerate(((1.00, mats["halo_outer"]),
                                          (0.82, mats["halo_mid"]),
                                          (0.64, mats["halo_inner"]))):
        radius = cfg["halo_radius"] * scale * halo_pulse
        halo = ellipse_points(radius, radius * 0.92, 28, 0.0, 0.025, frame + layer)
        plate("spore_halo_%d_%d" % (frame, layer), halo, mat, cx, 0.0, 0.09 + layer * 0.012)

    rim_r = cfg["rim_radius"] * pulse
    body_r = cfg["body_radius"] * pulse
    rim = ellipse_points(rim_r, rim_r * 0.94, 26, 0.0, 0.055, frame * 0.31)
    body = ellipse_points(body_r, body_r * 0.92, 26, 0.0, 0.065, frame * 0.31 + 2.0)
    plate("spore_rim_%d" % frame, rim, mats["spore_rim"], cx, 0.0, 0.03)
    plate("spore_body_%d" % frame, body, mats["spore_body"], cx, 0.0, 0.01)

    crater = ellipse_points(body_r * 0.48, body_r * 0.30, 16, -0.25)
    plate("spore_crater_%d" % frame, crater, mats["spore_crater"], cx - body_r * 0.08, -0.012, -0.012)

    orbit = cfg["nucleus_orbit"] * pulse
    nx = math.cos(phase) * orbit
    nz = math.sin(phase) * orbit * 0.72
    nucleus = ellipse_points(cfg["nucleus_radius"], cfg["nucleus_radius"] * 0.82, 14, phase * 0.5)
    plate("spore_nucleus_%d" % frame, nucleus, mats["spore_nucleus"], cx + nx, nz, -0.035)
    line_plate("spore_highlight_%d" % frame,
               [(-body_r * 0.34, body_r * 0.17), (-body_r * 0.10, body_r * 0.30),
                (body_r * 0.18, body_r * 0.24)],
               0.018, mats["spore_highlight"], cx, 0.0, -0.045)


def make_materials():
    return {
        "mote_shadow": flat_material("mote_shadow", pal("clot_shadow"), 0.72),
        "mote_body": flat_material("mote_body", pal("crimson_rich"), 0.92),
        "mote_inset": flat_material("mote_inset", pal("maroon_deep"), 0.82),
        "mote_glint": flat_material("mote_glint", pal("wet_rose"), 0.95, 1.25),
        "fleck_shadow": flat_material("fleck_shadow", pal("clot_shadow"), 0.94),
        "fleck_body": flat_material("fleck_body", pal("flesh_mid"), 0.97),
        "fleck_body_hi": flat_material("fleck_body_hi", scaled_color(pal("flesh_mid"), 1.18), 0.97),
        "fleck_inner": flat_material("fleck_inner", pal("flesh_dark"), 0.88),
        "fleck_sinew": flat_material("fleck_sinew", pal("sinew_pale"), 0.92, 1.12),
        "fleck_edge": flat_material("fleck_edge", pal("wet_rose"), 0.88, 1.1),
        "halo_outer": flat_material("halo_outer", pal("spore_glow"), 0.055, 0.75),
        "halo_mid": flat_material("halo_mid", pal("spore_glow"), 0.095, 0.85),
        "halo_inner": flat_material("halo_inner", pal("spore_glow"), 0.145, 0.95),
        "spore_rim": flat_material("spore_rim", pal("clot_shadow"), 0.97),
        "spore_body": flat_material("spore_body", pal("blood_bright"), 0.98, 1.08),
        "spore_crater": flat_material("spore_crater", pal("maroon_deep"), 0.78),
        "spore_nucleus": flat_material("spore_nucleus", pal("bile_amber"), 0.97, 1.35),
        "spore_highlight": flat_material("spore_highlight", pal("wet_rose"), 0.86, 1.2),
    }


POPULATORS = {
    "motes": add_mote_frame,
    "flecks": add_fleck_frame,
    "spores": add_spore_frame,
}


def configure_strip_render(path):
    scene = bpy.context.scene
    scene.render.engine = STYLE["render"]["engine"]
    if hasattr(scene, "eevee") and hasattr(scene.eevee, "taa_render_samples"):
        scene.eevee.taa_render_samples = STYLE["render"]["samples"]
    scene.render.resolution_x = STRIP_WIDTH * SUPER
    scene.render.resolution_y = FRAME_SIZE * SUPER
    scene.render.resolution_percentage = STYLE["render"]["resolution_percentage"]
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    scene.render.film_transparent = True
    scene.render.filepath = path
    try:
        scene.view_settings.view_transform = STYLE["shading"]["view_transform"]
        scene.view_settings.look = STYLE["shading"]["look"]
        scene.view_settings.exposure = STYLE["shading"]["exposure"]
    except (TypeError, ValueError):
        pass
    scene.use_nodes = False

    cam_data = bpy.data.cameras.new("strip_camera")
    cam_data.type = "ORTHO"
    cam_data.sensor_fit = "HORIZONTAL"
    cam_data.ortho_scale = STYLE["camera"]["width"]
    cam_data.clip_start = 0.01
    cam_data.clip_end = 50.0
    cam = bpy.data.objects.new("strip_camera", cam_data)
    cam.location = (0.0, -STYLE["camera"]["distance"], 0.0)
    cam.rotation_euler = (math.pi * 0.5, 0.0, 0.0)
    bpy.context.collection.objects.link(cam)
    scene.camera = cam


def load_image_array(path):
    img = bpy.data.images.load(path, check_existing=False)
    arr = np.empty(len(img.pixels), dtype=np.float32)
    img.pixels.foreach_get(arr)
    arr = arr.reshape((img.size[1], img.size[0], 4)).copy()
    bpy.data.images.remove(img)
    return arr


def write_image_array(path, arr):
    arr = np.clip(arr, 0.0, 1.0).astype(np.float32)
    img = bpy.data.images.new(os.path.basename(path), width=arr.shape[1], height=arr.shape[0], alpha=True)
    img.pixels.foreach_set(arr.reshape(-1))
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


def downsample_strip(path, final_path):
    arr = load_image_array(path)
    h, w = arr.shape[:2]
    if h % SUPER or w % SUPER:
        raise RuntimeError("render size is not divisible by the supersample factor")
    arr = arr.reshape(h // SUPER, SUPER, w // SUPER, SUPER, 4).mean(axis=(1, 3))
    # Keep the transparent field genuinely empty after area averaging.
    transparent = arr[..., 3] < (1.0 / 255.0)
    arr[transparent] = 0.0
    write_image_array(final_path, arr)


def build_strip(name):
    reset_scene()
    mats = make_materials()
    populate = POPULATORS[ASSETS[name]["kind"]]
    for frame in range(FRAMES):
        populate(frame, mats)
    hi_path = asset_path("_" + name + "_hi.png")
    final_path = asset_path(name + ".png")
    configure_strip_render(hi_path)
    print("[level3-ambient] rendering " + name, flush=True)
    bpy.ops.render.render(write_still=True)
    downsample_strip(hi_path, final_path)
    if os.path.exists(hi_path):
        os.remove(hi_path)
    print("[level3-ambient] wrote " + os.path.basename(final_path), flush=True)


def composite(dst, src, xpos, ypos):
    x0, y0 = int(xpos), int(ypos)
    x1, y1 = x0 + src.shape[1], y0 + src.shape[0]
    dx0, dy0 = max(0, x0), max(0, y0)
    dx1, dy1 = min(dst.shape[1], x1), min(dst.shape[0], y1)
    if dx0 >= dx1 or dy0 >= dy1:
        return
    src = src[dy0 - y0:dy0 - y0 + dy1 - dy0, dx0 - x0:dx0 - x0 + dx1 - dx0]
    region = dst[dy0:dy1, dx0:dx1]
    alpha = src[..., 3:4]
    region[..., :3] = src[..., :3] * alpha + region[..., :3] * (1.0 - alpha)
    region[..., 3:4] = alpha + region[..., 3:4] * (1.0 - alpha)


def fill_rect(dst, x0, y0, x1, y1, rgba):
    x0, y0, x1, y1 = int(x0), int(y0), int(x1), int(y1)
    dst[y0:y1, x0:x1, :] = rgba


def nearest_scale(arr, factor):
    return np.repeat(np.repeat(arr, factor, axis=0), factor, axis=1)


def build_contact_sheet():
    width, height = CONTACT_SIZE
    canvas = np.zeros((height, width, 4), dtype=np.float32)
    half = height // 2
    # Blender image rows are bottom-up: the lower half is the mid-grey panel.
    canvas[:half, :, :] = STYLE["sheet"]["grey"]
    canvas[half:, :, :] = STYLE["sheet"]["dark"]
    fill_rect(canvas, 0, half - 2, width, half + 2, STYLE["sheet"]["panel_edge"])
    fill_rect(canvas, 0, half + 2, width, half + 4, STYLE["sheet"]["amber_edge"])

    names = ("ambient_a_strip", "ambient_b_strip", "ambient_c_strip")
    row_tops = (18, 160, 302)
    for row, name in enumerate(names):
        strip = load_image_array(asset_path(name + ".png"))
        big = nearest_scale(strip, 4)
        for base in (0, half):
            y = base + row_tops[row]
            # Fine grid behind each magnified strip makes transparent pixels readable.
            fill_rect(canvas, 34, y - 8, 34 + big.shape[1] + 12, y + big.shape[0] + 8,
                      (0.185, 0.175, 0.190, 1.0) if base == 0 else (0.035, 0.008, 0.018, 1.0))
            composite(canvas, big, 40, y)
            composite(canvas, strip, 1120, y + 48)
            # Colour-coded row tabs: dim crimson=A, flesh rose=B, bile amber=C.
            tab_cols = ((0.34, 0.025, 0.045, 1.0), (0.82, 0.075, 0.135, 1.0),
                        (0.93, 0.52, 0.05, 1.0))
            fill_rect(canvas, 1410, y + 42, 1450, y + 86, tab_cols[row])
            fill_rect(canvas, 1460, y + 42, 1476, y + 86, STYLE["sheet"]["panel_edge"])
    write_image_array(asset_path("contact_sheet.png"), canvas)
    print("[level3-ambient] wrote contact_sheet.png", flush=True)


BUILDERS = {
    "ambient_a_strip": lambda: build_strip("ambient_a_strip"),
    "ambient_b_strip": lambda: build_strip("ambient_b_strip"),
    "ambient_c_strip": lambda: build_strip("ambient_c_strip"),
    "contact_sheet": build_contact_sheet,
}


def main():
    started = time.time()
    os.makedirs(OUT_DIR, exist_ok=True)
    for name in ("ambient_a_strip", "ambient_b_strip", "ambient_c_strip"):
        BUILDERS[name]()
    build_contact_sheet()
    print("[level3-ambient] done in %.2fs" % (time.time() - started), flush=True)


if __name__ == "__main__":
    main()
