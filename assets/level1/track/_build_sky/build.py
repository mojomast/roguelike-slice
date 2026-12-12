"""Procedural level 1 track sky loop tiles (8 segments, 4 biomes).

Run from the repository root:
    blender -b -P assets/level1/track/_build_sky/build.py

Set LEVEL1_OUT to redirect outputs to another directory (used by tests):
    LEVEL1_OUT=/tmp/sky_out blender -b -P assets/level1/track/_build_sky/build.py
"""
import copy
import math
import os
import sys
import time

import bpy
import numpy as np
from mathutils import Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
TRACK_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, ".."))
SHARED_DIR = os.path.abspath(os.path.join(TRACK_DIR, "..", "_shared"))
if SHARED_DIR not in sys.path:
    sys.path.insert(0, SHARED_DIR)
import neon_style  # noqa: E402

OUT_ROOT = os.environ.get("LEVEL1_OUT") or TRACK_DIR
SHEET_OUT_DIR = (
    os.path.join(OUT_ROOT, "_build_sky") if os.environ.get("LEVEL1_OUT") else SCRIPT_DIR
)

SEGMENTS = (
    "s01_neon_gate",
    "s02_neon_boulevard",
    "s03_foundry_intake",
    "s04_foundry_stacks",
    "s05_coolant_trench",
    "s06_storm_front",
    "s07_storm_eye",
    "s08_core_arena",
)

STYLE = copy.deepcopy(neon_style.STYLE)
STYLE["render"]["samples"] = 2
STYLE.update({
    "seed": 101,
    "tile_size": (1920, 1080),
    "seam_blend_px": 24,
    "layers": {
        "width": 20.0,
        "height": 11.25,
        "backing_padding": 0.40,
        "backing_y": 2.00,
        "haze_y": 0.80,
        "fill_y": 0.30,
        "wire_y": -0.06,
        "detail_y": -0.14,
        "horizon_z": -0.85,
        "horizon_stop": 0.424,
        "mid_stop": 0.64,
        "thin_line_scale": 0.36,
        "detail_line_scale": 0.62,
        "bold_line_scale": 1.02,
        "sun_line_scale": 0.96,
        "curve_steps": 128,
    },
    # Linear RGB stops calibrated for Standard + Medium High Contrast + exposure 0.25.
    # Keeps bullet lane (y 120-600 logical) well below 70% sRGB value and keeps
    # horizon height & overall luminance continuous across neighbouring segments.
    "biomes": {
        "s01_neon_gate": {
            "biome": "neon city",
            "bottom": (0.014, 0.003, 0.030, 1.0),
            "horizon": (0.062, 0.008, 0.072, 1.0),
            "mid": (0.012, 0.003, 0.038, 1.0),
            "top": (0.002, 0.001, 0.010, 1.0),
            "accent_a": (0.00, 0.92, 1.00, 1.0),
            "accent_b": (1.00, 0.02, 0.72, 1.0),
            "accent_c": (0.46, 0.06, 1.00, 1.0),
            "haze": (0.075, 0.008, 0.095, 1.0),
        },
        "s02_neon_boulevard": {
            "biome": "neon city",
            "bottom": (0.013, 0.003, 0.028, 1.0),
            "horizon": (0.058, 0.010, 0.068, 1.0),
            "mid": (0.011, 0.003, 0.036, 1.0),
            "top": (0.002, 0.001, 0.009, 1.0),
            "accent_a": (0.02, 0.92, 1.00, 1.0),
            "accent_b": (0.98, 0.04, 0.68, 1.0),
            "accent_c": (0.44, 0.08, 0.96, 1.0),
            "haze": (0.060, 0.012, 0.095, 1.0),
        },
        "s03_foundry_intake": {
            "biome": "industrial",
            "bottom": (0.012, 0.003, 0.028, 1.0),
            "horizon": (0.056, 0.008, 0.070, 1.0),
            "mid": (0.011, 0.003, 0.036, 1.0),
            "top": (0.002, 0.001, 0.010, 1.0),
            "accent_a": (1.00, 0.02, 0.72, 1.0),
            "accent_b": (0.00, 0.92, 1.00, 1.0),
            "accent_c": (0.46, 0.06, 1.00, 1.0),
            "furnace": (1.00, 0.32, 0.04, 1.0),
            "haze": (0.070, 0.008, 0.090, 1.0),
        },
        "s04_foundry_stacks": {
            "biome": "industrial",
            "bottom": (0.012, 0.003, 0.028, 1.0),
            "horizon": (0.060, 0.007, 0.074, 1.0),
            "mid": (0.011, 0.003, 0.035, 1.0),
            "top": (0.002, 0.001, 0.010, 1.0),
            "accent_a": (1.00, 0.02, 0.72, 1.0),
            "accent_b": (0.00, 0.92, 1.00, 1.0),
            "accent_c": (0.44, 0.06, 0.96, 1.0),
            "furnace": (1.00, 0.36, 0.04, 1.0),
            "haze": (0.075, 0.008, 0.095, 1.0),
        },
        "s05_coolant_trench": {
            "biome": "industrial",
            "bottom": (0.007, 0.010, 0.028, 1.0),
            "horizon": (0.018, 0.044, 0.074, 1.0),
            "mid": (0.007, 0.012, 0.034, 1.0),
            "top": (0.002, 0.002, 0.010, 1.0),
            "accent_a": (0.00, 0.94, 1.00, 1.0),
            "accent_b": (1.00, 0.03, 0.70, 1.0),
            "accent_c": (0.08, 0.56, 0.88, 1.0),
            "furnace": (1.00, 0.34, 0.04, 1.0),
            "haze": (0.014, 0.055, 0.082, 1.0),
        },
        "s06_storm_front": {
            "biome": "data storm",
            "bottom": (0.005, 0.013, 0.028, 1.0),
            "horizon": (0.012, 0.048, 0.072, 1.0),
            "mid": (0.004, 0.015, 0.034, 1.0),
            "top": (0.001, 0.003, 0.010, 1.0),
            "accent_a": (0.16, 0.96, 0.80, 1.0),
            "accent_b": (0.02, 0.86, 1.00, 1.0),
            "accent_c": (0.08, 0.32, 0.58, 1.0),
            "haze": (0.016, 0.062, 0.090, 1.0),
        },
        "s07_storm_eye": {
            "biome": "data storm",
            "bottom": (0.008, 0.011, 0.026, 1.0),
            "horizon": (0.020, 0.042, 0.068, 1.0),
            "mid": (0.006, 0.013, 0.032, 1.0),
            "top": (0.002, 0.003, 0.010, 1.0),
            "accent_a": (0.18, 0.96, 0.80, 1.0),
            "accent_b": (0.94, 0.08, 0.56, 1.0),
            "accent_c": (0.12, 0.42, 0.66, 1.0),
            "haze": (0.024, 0.052, 0.085, 1.0),
        },
        "s08_core_arena": {
            "biome": "boss arena",
            "bottom": (0.020, 0.002, 0.016, 1.0),
            "horizon": (0.072, 0.005, 0.040, 1.0),
            "mid": (0.020, 0.002, 0.018, 1.0),
            "top": (0.006, 0.001, 0.008, 1.0),
            "accent_a": (1.00, 0.12, 0.54, 1.0),
            "accent_b": (0.90, 0.04, 0.36, 1.0),
            "accent_c": (0.46, 0.05, 0.34, 1.0),
            "haze": (0.080, 0.008, 0.048, 1.0),
        },
    },
    "sheet": {
        "cols": 4,
        "rows": 2,
        "thumb_w": 440,
        "thumb_h": 248,
        "strip_w": 227,
        "strip_h": 128,
        "margin": 32,
        "gap_x": 20,
        "gap_y": 24,
        "header_h": 28,
        "footer_h": 24,
    },
})


def rgba(name):
    return STYLE["palette"][name]


def mix_rgba(a, b, t):
    return tuple(a[i] * (1.0 - t) + b[i] * t for i in range(4))


def scale_rgba(c, s):
    return (c[0] * s, c[1] * s, c[2] * s, c[3])


def reset_scene():
    scene = bpy.context.scene
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for datablocks in (bpy.data.meshes, bpy.data.curves, bpy.data.cameras, bpy.data.materials):
        for block in list(datablocks):
            datablocks.remove(block)
    scene.camera = None
    if scene.world:
        scene.world.color = rgba("void")[:3]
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


def sky_gradient_material(name, spec, strength=1.05):
    cfg = STYLE["layers"]
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    emit = nodes.new("ShaderNodeEmission")
    emit.inputs["Strength"].default_value = strength
    tex = nodes.new("ShaderNodeTexCoord")
    separate = nodes.new("ShaderNodeSeparateXYZ")
    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.interpolation = "B_SPLINE"
    ramp.color_ramp.elements[0].position = 0.0
    ramp.color_ramp.elements[0].color = spec["bottom"]
    ramp.color_ramp.elements[1].position = 1.0
    ramp.color_ramp.elements[1].color = spec["top"]
    e_hor = ramp.color_ramp.elements.new(cfg["horizon_stop"])
    e_hor.color = spec["horizon"]
    e_mid = ramp.color_ramp.elements.new(cfg["mid_stop"])
    e_mid.color = spec["mid"]
    mat.node_tree.links.new(tex.outputs["Generated"], separate.inputs["Vector"])
    mat.node_tree.links.new(separate.outputs["Z"], ramp.inputs["Fac"])
    mat.node_tree.links.new(ramp.outputs["Color"], emit.inputs["Color"])
    mat.node_tree.links.new(emit.outputs["Emission"], out.inputs["Surface"])
    return mat


def circle(cx, cz, radius, count=64, xradius=None, start=0.0, end=math.tau):
    xr = xradius if xradius is not None else radius
    return [
        (
            cx + math.cos(start + (end - start) * i / (count - 1)) * xr,
            cz + math.sin(start + (end - start) * i / (count - 1)) * radius,
        )
        for i in range(count)
    ]


def rect(x0, x1, z0, z1):
    return [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]


def plate(name, outline, material, y=0.0):
    mesh = bpy.data.meshes.new(name + "_mesh")
    mesh.from_pydata([(x, y, z) for x, z in outline], [], [tuple(range(len(outline)))])
    mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def wire(name, polylines, material, radius=None, y=None):
    curve = bpy.data.curves.new(name + "_curve", "CURVE")
    curve.dimensions = "3D"
    curve.resolution_u = 1
    curve.bevel_depth = radius if radius is not None else STYLE["materials"]["background_wire_radius"]
    curve.bevel_resolution = STYLE["materials"]["bevel_resolution"]
    yy = STYLE["layers"]["wire_y"] if y is None else y
    for poly in polylines:
        if len(poly) < 2:
            continue
        spline = curve.splines.new("POLY")
        spline.points.add(len(poly) - 1)
        for point, co in zip(spline.points, poly):
            x, z = co
            point.co = (x, yy, z, 1.0)
    curve.materials.append(material)
    obj = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(obj)
    return obj


def periodic_lines(lines, width):
    result = []
    for line in lines:
        for shift in (-width, 0.0, width):
            result.append([(x + shift, z) for x, z in line])
    return result


def add_periodic_wire(name, lines, material, radius, y=None):
    return wire(name, periodic_lines(lines, STYLE["layers"]["width"]), material, radius, y)


def add_periodic_plate(name, outline, material, y=0.0):
    width = STYLE["layers"]["width"]
    for idx, shift in enumerate((-width, 0.0, width)):
        shifted = [(x + shift, z) for x, z in outline]
        plate("%s_%d" % (name, idx), shifted, material, y)


def add_sky_backing(seg_id):
    cfg = STYLE["layers"]
    spec = STYLE["biomes"][seg_id]
    width = cfg["width"] + cfg["backing_padding"]
    height = cfg["height"] + cfg["backing_padding"]
    mat = sky_gradient_material(seg_id + "_grad", spec, 1.04)
    plate("sky_backing", rect(-width / 2, width / 2, -height / 2, height / 2), mat, cfg["backing_y"])


def add_horizon_ribbons(seg_id, mat_main, mat_sub, offsets=(0.0, 0.18, 0.40)):
    cfg = STYLE["layers"]
    width = cfg["width"]
    hz = cfg["horizon_z"]
    r = STYLE["materials"]["background_wire_radius"]
    add_periodic_wire(
        seg_id + "_hor_main",
        [[(-width / 2, hz + offsets[0]), (width / 2, hz + offsets[0])]],
        mat_main,
        r * cfg["detail_line_scale"],
        cfg["wire_y"],
    )
    sub_lines = [[(-width / 2, hz + dz), (width / 2, hz + dz)] for dz in offsets[1:]]
    if sub_lines:
        add_periodic_wire(
            seg_id + "_hor_sub",
            sub_lines,
            mat_sub,
            r * cfg["thin_line_scale"],
            cfg["detail_y"],
        )


def add_starfield(seg_id, count, seed_offset, mat_bright, mat_dim, z_min=0.45, z_max=5.25):
    rng = np.random.default_rng(STYLE["seed"] + seed_offset)
    cfg = STYLE["layers"]
    width = cfg["width"]
    r = STYLE["materials"]["background_wire_radius"]
    bright = []
    dim = []
    for i in range(count):
        x = float(rng.uniform(-width * 0.5, width * 0.5))
        z = float(rng.uniform(z_min, z_max))
        size = 0.015 + float(rng.uniform(0.0, 0.022))
        target = bright if i % 4 == 0 else dim
        target.append([(x - size, z), (x + size, z)])
        if i % 3 == 0:
            target.append([(x, z - size), (x, z + size)])
    if bright:
        add_periodic_wire(seg_id + "_stars_hi", bright, mat_bright, r * 0.34, cfg["detail_y"])
    if dim:
        add_periodic_wire(seg_id + "_stars_lo", dim, mat_dim, r * 0.26, cfg["detail_y"])


def wave_curve(width, zbase, amps, freqs, phases, steps):
    pts = []
    for i in range(steps + 1):
        x = -width * 0.5 + width * i / steps
        u = math.tau * x / width
        z = zbase
        for amp, freq, phase in zip(amps, freqs, phases):
            z += amp * math.sin(u * freq + phase)
        pts.append((x, z))
    return pts


def add_haze_band(name, z0, z1, amps, freqs, phases, mat, y):
    cfg = STYLE["layers"]
    width = cfg["width"]
    steps = cfg["curve_steps"]
    top = wave_curve(width, z1, amps, freqs, phases, steps)
    bot = wave_curve(width, z0, [a * 0.65 for a in amps], freqs, [p + 0.8 for p in phases], steps)
    poly = top + list(reversed(bot))
    plate(name, poly, mat, y)


def sun_band(cx, cz, radius, zcenter, halfheight):
    zlo = max(cz - radius, zcenter - halfheight)
    zhi = min(cz + radius, zcenter + halfheight)
    if zlo >= zhi:
        return None
    xlo = math.sqrt(max(0.0, radius * radius - (zlo - cz) ** 2))
    xhi = math.sqrt(max(0.0, radius * radius - (zhi - cz) ** 2))
    return [(cx - xlo, zlo), (cx + xlo, zlo), (cx + xhi, zhi), (cx - xhi, zhi)]


def side_camera():
    cfg = STYLE["layers"]
    scene = bpy.context.scene
    data = bpy.data.cameras.new("side_camera")
    data.type = "ORTHO"
    data.ortho_scale = cfg["width"]
    data.clip_start = 0.01
    data.clip_end = 100.0
    cam = bpy.data.objects.new("side_camera", data)
    bpy.context.collection.objects.link(cam)
    cam.location = (0.0, -STYLE["camera"]["distance"], 0.0)
    direction = Vector((0.0, 0.0, 0.0)) - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam
    return cam


def segment_path(seg_id):
    return os.path.join(OUT_ROOT, seg_id, "sky.png")


def configure_render(out_path):
    scene = bpy.context.scene
    width, height = STYLE["tile_size"]
    scene.render.engine = STYLE["render"]["engine"]
    scene.eevee.taa_render_samples = min(8, STYLE["render"]["samples"])
    scene.render.resolution_x = width
    scene.render.resolution_y = height
    scene.render.resolution_percentage = int(
        STYLE["render"]["resolution_percentage"] * STYLE["render_scale"]
    )
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    scene.render.film_transparent = False
    scene.render.filepath = out_path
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


def finalize_seamless_opaque(path):
    """Ensure exact horizontal wrap and full opacity (alpha == 1.0)."""
    img = bpy.data.images.load(path, check_existing=False)
    arr = np.empty(len(img.pixels), dtype=np.float32)
    img.pixels.foreach_get(arr)
    arr = arr.reshape((img.size[1], img.size[0], 4))
    blend = STYLE["seam_blend_px"]
    if blend > 1 and arr.shape[1] > blend * 2:
        # Smooth cosine blend at left/right seam to absorb any subtle glare edge drift.
        edge_avg = 0.5 * (arr[:, 0, :3] + arr[:, -1, :3])
        fade = (0.5 * (1.0 + np.cos(np.linspace(0.0, math.pi, blend, dtype=np.float32))))[None, :, None]
        arr[:, :blend, :3] = arr[:, :blend, :3] * (1.0 - fade) + edge_avg[:, None, :] * fade
        arr[:, -blend:, :3] = arr[:, -blend:, :3] * (1.0 - fade[:, ::-1, :]) + edge_avg[:, None, :] * fade[:, ::-1, :]
    arr[:, -1, :3] = arr[:, 0, :3]
    arr[..., 3] = 1.0
    np.clip(arr, 0.0, 1.0, out=arr)
    img.pixels.foreach_set(arr.reshape(-1))
    img.save()
    bpy.data.images.remove(img)


def render_segment(seg_id):
    out_path = segment_path(seg_id)
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    side_camera()
    configure_render(out_path)
    t0 = time.time()
    print("[track_sky] rendering %s -> %s" % (seg_id, out_path), flush=True)
    bpy.ops.render.render(write_still=True)
    finalize_seamless_opaque(out_path)
    dt = time.time() - t0
    print("[track_sky] done %s in %.1fs" % (seg_id, dt), flush=True)
    return dt


# ---------------------------------------------------------------------------
# Segment builders (8 segments across 4 biomes)
# ---------------------------------------------------------------------------

def build_s01_neon_gate():
    seg_id = "s01_neon_gate"
    reset_scene()
    cfg = STYLE["layers"]
    spec = STYLE["biomes"][seg_id]
    bg = STYLE["background"]
    r = STYLE["materials"]["background_wire_radius"]

    add_sky_backing(seg_id)

    mat_star_hi = emission_material("s01_star_hi", rgba("white"), 2.4)
    mat_star_lo = emission_material("s01_star_lo", spec["accent_a"], 1.1)
    add_starfield(seg_id, 78, 11, mat_star_hi, mat_star_lo, z_min=0.35, z_max=5.30)

    # Soft magenta/violet atmospheric haze above horizon
    mat_haze = alpha_emission_material("s01_haze", spec["haze"], 0.24, 0.85)
    add_haze_band("s01_haze_band", cfg["horizon_z"] - 0.15, cfg["horizon_z"] + 1.15,
                  (0.18, 0.09), (1.0, 3.0), (0.2, 1.4), mat_haze, cfg["haze_y"])

    # Classic LVL-1 striped synthwave sun (calibrated so bullet lane stays readable)
    sun_x, sun_z = bg["sun_center"]
    sun_r = bg["sun_radius"] * 0.94
    count = bg["sun_band_count"]
    for i in range(count):
        frac = i / max(1, count - 1)
        zrel = -sun_r * 0.82 + frac * sun_r * 1.64
        half_h = sun_r * (0.066 + frac * 0.020)
        band = sun_band(sun_x, sun_z, sun_r, sun_z + zrel, half_h)
        if band:
            color = mix_rgba(rgba("orange"), rgba("magenta"), frac)
            mat = emission_material("s01_sun_%02d" % i, color, 0.52)
            plate("s01_sun_band_%02d" % i, band, mat, cfg["fill_y"])
    mat_rim = emission_material("s01_sun_rim", spec["accent_b"], 1.45)
    wire("s01_sun_rim", [circle(sun_x, sun_z, sun_r, 96)], mat_rim, r * cfg["sun_line_scale"], cfg["wire_y"])

    # Subtle horizon glow lines
    mat_hor = emission_material("s01_hor", spec["accent_c"], 2.2)
    mat_hor_sub = emission_material("s01_hor_sub", spec["accent_a"], 1.1)
    add_horizon_ribbons(seg_id, mat_hor, mat_hor_sub, offsets=(0.0, 0.20, 0.42))

    return render_segment(seg_id)


def build_s02_neon_boulevard():
    seg_id = "s02_neon_boulevard"
    reset_scene()
    cfg = STYLE["layers"]
    spec = STYLE["biomes"][seg_id]
    width = cfg["width"]
    r = STYLE["materials"]["background_wire_radius"]

    add_sky_backing(seg_id)

    mat_star_hi = emission_material("s02_star_hi", rgba("white"), 2.2)
    mat_star_lo = emission_material("s02_star_lo", spec["accent_a"], 1.0)
    add_starfield(seg_id, 92, 22, mat_star_hi, mat_star_lo, z_min=0.25, z_max=5.35)

    # Layered neon city atmospheric haze bands
    mat_haze1 = alpha_emission_material("s02_haze1", spec["haze"], 0.26, 0.85)
    mat_haze2 = alpha_emission_material("s02_haze2", spec["accent_b"], 0.10, 0.70)
    add_haze_band("s02_haze_low", cfg["horizon_z"] - 0.10, cfg["horizon_z"] + 1.25,
                  (0.16, 0.10), (2.0, 5.0), (0.5, 2.1), mat_haze1, cfg["haze_y"])
    add_haze_band("s02_haze_high", 2.35, 3.35,
                  (0.22, 0.11), (1.0, 3.0), (1.1, 0.4), mat_haze2, cfg["haze_y"] - 0.05)

    # Distant orbital ring / moon pair in upper sky (well above main bullet lane)
    mat_moon = alpha_emission_material("s02_moon", spec["accent_c"], 0.26, 0.95)
    mat_ring = emission_material("s02_ring", spec["accent_a"], 1.8)
    plate("s02_moon_disc", circle(-4.2, 3.45, 0.95, 64), mat_moon, cfg["fill_y"])
    wire("s02_moon_rim", [circle(-4.2, 3.45, 0.95, 72)], mat_ring, r * 0.55, cfg["wire_y"])
    wire("s02_moon_orbit", [circle(-4.2, 3.45, 0.34, 72, xradius=1.75)],
         emission_material("s02_orbit", spec["accent_b"], 1.6), r * 0.40, cfg["detail_y"])

    # Faint diagonal city searchlights rising from horizon (periodic)
    beam_mat = alpha_emission_material("s02_beam", spec["accent_a"], 0.075, 0.85)
    for idx, (bx, tilt, bw) in enumerate(((-7.5, 1.6, 0.42), (-1.5, -1.2, 0.38),
                                          (3.8, 1.4, 0.45), (8.2, -1.5, 0.36))):
        hz = cfg["horizon_z"]
        poly = [(bx - bw, hz), (bx + bw, hz), (bx + tilt + bw * 2.4, 5.65), (bx + tilt - bw * 2.4, 5.65)]
        add_periodic_plate("s02_beam_%d" % idx, poly, beam_mat, cfg["haze_y"] - 0.12)

    # Subtle upper-sky data ribbons
    mat_rib = emission_material("s02_rib", spec["accent_c"], 1.15)
    ribbons = [
        wave_curve(width, 4.35, (0.14, 0.06), (2.0, 5.0), (0.3, 1.7), cfg["curve_steps"]),
        wave_curve(width, 4.80, (0.12, 0.05), (3.0, 6.0), (1.9, 0.5), cfg["curve_steps"]),
    ]
    add_periodic_wire("s02_ribbons", ribbons, mat_rib, r * cfg["thin_line_scale"], cfg["detail_y"])

    mat_hor = emission_material("s02_hor", spec["accent_b"], 2.0)
    mat_hor_sub = emission_material("s02_hor_sub", spec["accent_a"], 1.15)
    add_horizon_ribbons(seg_id, mat_hor, mat_hor_sub, offsets=(0.0, 0.18, 0.38))

    return render_segment(seg_id)


def build_s03_foundry_intake():
    seg_id = "s03_foundry_intake"
    reset_scene()
    cfg = STYLE["layers"]
    spec = STYLE["biomes"][seg_id]
    width = cfg["width"]
    r = STYLE["materials"]["background_wire_radius"]
    hz = cfg["horizon_z"]

    add_sky_backing(seg_id)

    # Neon synthwave night haze bands (magenta/violet/cyan — no brown smog)
    mat_haze_lo = alpha_emission_material("s03_haze_lo", spec["haze"], 0.24, 0.78)
    mat_haze_hi = alpha_emission_material("s03_haze_hi", scale_rgba(spec["accent_c"], 0.16), 0.18, 0.65)
    add_haze_band("s03_haze_0", hz - 0.10, hz + 1.25,
                  (0.24, 0.12), (2.0, 5.0), (0.4, 1.8), mat_haze_lo, cfg["haze_y"])
    add_haze_band("s03_haze_1", 1.10, 2.55,
                  (0.28, 0.14), (1.0, 4.0), (2.1, 0.7), mat_haze_hi, cfg["haze_y"] - 0.06)
    add_haze_band("s03_haze_2", 3.10, 4.45,
                  (0.22, 0.10), (2.0, 3.0), (0.9, 2.5), mat_haze_hi, cfg["haze_y"] - 0.12)

    # Glowing magenta & cyan diagonal light shafts rising from industrial horizon
    shaft_mag = alpha_emission_material("s03_shaft_m", spec["accent_a"], 0.055, 0.90)
    shaft_cya = alpha_emission_material("s03_shaft_c", spec["accent_b"], 0.050, 0.85)
    for idx, (bx, tilt, bw, mat_s) in enumerate((
        (-7.4, 1.4, 0.44, shaft_mag),
        (-1.8, -1.1, 0.40, shaft_cya),
        (3.6, 1.5, 0.46, shaft_mag),
        (8.1, -1.3, 0.38, shaft_cya),
    )):
        poly = [(bx - bw, hz), (bx + bw, hz), (bx + tilt + bw * 2.2, 5.65), (bx + tilt - bw * 2.2, 5.65)]
        add_periodic_plate("s03_shaft_%d" % idx, poly, mat_s, cfg["haze_y"] - 0.10)

    # Neon magenta/cyan contour traces
    mat_trace = emission_material("s03_trace", spec["accent_b"], 1.05)
    traces = [
        wave_curve(width, 0.55 + i * 0.92, (0.20, 0.09), (2.0, 5.0), (i * 1.1, i * 2.3), cfg["curve_steps"])
        for i in range(5)
    ]
    add_periodic_wire("s03_smog_traces", traces, mat_trace, r * cfg["thin_line_scale"], cfg["wire_y"])

    # High-sky neon sparks + sparse amber furnace glints
    mat_emb_hi = emission_material("s03_emb_hi", spec["accent_b"], 1.9)
    mat_emb_lo = emission_material("s03_emb_lo", spec["furnace"], 1.4)
    add_starfield(seg_id, 54, 33, mat_emb_hi, mat_emb_lo, z_min=0.10, z_max=5.20)

    # Neon magenta/cyan horizon ribbons
    mat_hor = emission_material("s03_hor", spec["accent_a"], 2.1)
    mat_hor_sub = emission_material("s03_hor_sub", spec["accent_b"], 1.4)
    add_horizon_ribbons(seg_id, mat_hor, mat_hor_sub, offsets=(0.0, 0.22, 0.48))

    return render_segment(seg_id)


def build_s04_foundry_stacks():
    seg_id = "s04_foundry_stacks"
    reset_scene()
    cfg = STYLE["layers"]
    spec = STYLE["biomes"][seg_id]
    width = cfg["width"]
    r = STYLE["materials"]["background_wire_radius"]
    hz = cfg["horizon_z"]

    add_sky_backing(seg_id)

    # Glowing magenta/cyan light shafts rising periodically from horizon
    mat_plume_m = alpha_emission_material("s04_plume_m", spec["accent_a"], 0.065, 0.95)
    mat_plume_c = alpha_emission_material("s04_plume_c", spec["accent_b"], 0.055, 0.90)
    for idx, (px, pw, tilt, mat_p) in enumerate((
        (-7.0, 1.05, 0.9, mat_plume_m),
        (-1.2, 1.25, 1.1, mat_plume_c),
        (4.8, 1.15, 0.8, mat_plume_m),
    )):
        poly = [(px - pw, hz - 0.1), (px + pw, hz - 0.1),
                (px + tilt + pw * 1.8, 5.55), (px + tilt - pw * 1.5, 5.55)]
        add_periodic_plate("s04_plume_%d" % idx, poly, mat_p, cfg["haze_y"] + 0.05)

    # Deep night indigo vapor banks (no brown smoke)
    mat_vapor_dark = alpha_emission_material("s04_vapor_d", (0.010, 0.004, 0.032, 1.0), 0.32, 0.65)
    mat_vapor_neon = alpha_emission_material("s04_vapor_n", spec["haze"], 0.24, 0.80)
    add_haze_band("s04_smoke_0", hz, hz + 1.35,
                  (0.28, 0.16), (2.0, 4.0), (0.8, 2.0), mat_vapor_neon, cfg["haze_y"])
    add_haze_band("s04_smoke_1", 1.35, 3.05,
                  (0.32, 0.14), (1.0, 3.0), (1.7, 0.6), mat_vapor_dark, cfg["haze_y"] - 0.08)
    add_haze_band("s04_smoke_2", 3.35, 5.10,
                  (0.24, 0.12), (2.0, 5.0), (0.2, 2.9), mat_vapor_dark, cfg["haze_y"] - 0.14)

    # Cyan & magenta neon wave contours + sparse amber furnace sparks
    mat_line = emission_material("s04_line", spec["accent_b"], 1.15)
    lines = [
        wave_curve(width, 0.35 + i * 0.96, (0.24, 0.11), (2.0, 4.0), (i * 0.9 + 0.4, i * 1.7), cfg["curve_steps"])
        for i in range(5)
    ]
    add_periodic_wire("s04_traces", lines, mat_line, r * cfg["thin_line_scale"], cfg["wire_y"])

    rng = np.random.default_rng(STYLE["seed"] + 44)
    streaks = []
    for _ in range(36):
        x = float(rng.uniform(-width * 0.5, width * 0.5))
        z = float(rng.uniform(0.2, 4.9))
        dx = float(rng.uniform(0.12, 0.34))
        dz = float(rng.uniform(0.08, 0.24))
        streaks.append([(x, z), (x + dx, z + dz)])
    add_periodic_wire("s04_embers", streaks, emission_material("s04_emb", spec["furnace"], 1.9),
                      r * 0.26, cfg["detail_y"])

    mat_hor = emission_material("s04_hor", spec["accent_a"], 2.2)
    mat_hor_sub = emission_material("s04_hor_sub", spec["accent_b"], 1.4)
    add_horizon_ribbons(seg_id, mat_hor, mat_hor_sub, offsets=(0.0, 0.19, 0.42))

    return render_segment(seg_id)


def build_s05_coolant_trench():
    seg_id = "s05_coolant_trench"
    reset_scene()
    cfg = STYLE["layers"]
    spec = STYLE["biomes"][seg_id]
    width = cfg["width"]
    r = STYLE["materials"]["background_wire_radius"]
    hz = cfg["horizon_z"]

    add_sky_backing(seg_id)

    # Deep night indigo + cool cyan/teal coolant vapor haze bands (bridges to s06)
    mat_cool_lo = alpha_emission_material("s05_cool_lo", spec["haze"], 0.24, 0.78)
    mat_cool_hi = alpha_emission_material("s05_cool_hi", scale_rgba(spec["accent_a"], 0.08), 0.16, 0.72)
    add_haze_band("s05_mist_low", hz - 0.12, hz + 1.20,
                  (0.20, 0.10), (2.0, 5.0), (1.2, 0.4), mat_cool_lo, cfg["haze_y"])
    add_haze_band("s05_vapor_mid", 1.15, 2.70,
                  (0.26, 0.12), (1.0, 4.0), (0.3, 2.2), mat_cool_hi, cfg["haze_y"] - 0.06)
    add_haze_band("s05_vapor_hi", 3.25, 4.65,
                  (0.18, 0.09), (2.0, 6.0), (2.0, 1.0), mat_cool_hi, cfg["haze_y"] - 0.12)

    # Glowing cyan/magenta light shafts
    shaft_c = alpha_emission_material("s05_shaft_c", spec["accent_a"], 0.055, 0.90)
    shaft_m = alpha_emission_material("s05_shaft_m", spec["accent_b"], 0.040, 0.85)
    for idx, (bx, tilt, bw, mat_s) in enumerate((
        (-6.2, 1.2, 0.42, shaft_c),
        (0.4, -1.0, 0.45, shaft_m),
        (6.4, 1.3, 0.42, shaft_c),
    )):
        poly = [(bx - bw, hz), (bx + bw, hz), (bx + tilt + bw * 2.0, 5.65), (bx + tilt - bw * 2.0, 5.65)]
        add_periodic_plate("s05_shaft_%d" % idx, poly, mat_s, cfg["haze_y"] - 0.10)

    # Distant neon conduit grid in upper band
    grid = []
    for x in np.arange(-width * 0.5, width * 0.5, 2.5):
        grid.append([(float(x), 2.8), (float(x), 5.65)])
    for z in (3.3, 4.1, 4.9):
        grid.append([(-width * 0.5, z), (width * 0.5, z)])
    add_periodic_wire("s05_upper_grid", grid, emission_material("s05_grid", spec["accent_c"], 0.85),
                      r * 0.28, cfg["wire_y"])

    # Vapor stream traces in bright coolant cyan
    streams = [
        wave_curve(width, 0.65 + i * 0.85, (0.16, 0.08), (2.0, 5.0), (i * 1.4, i * 0.8), cfg["curve_steps"])
        for i in range(4)
    ]
    add_periodic_wire("s05_streams", streams, emission_material("s05_st", spec["accent_a"], 1.05),
                      r * cfg["thin_line_scale"], cfg["detail_y"])

    mat_hor = emission_material("s05_hor", spec["accent_a"], 2.1)
    mat_hor_sub = emission_material("s05_hor_sub", spec["accent_b"], 1.35)
    add_horizon_ribbons(seg_id, mat_hor, mat_hor_sub, offsets=(0.0, 0.20, 0.44))

    return render_segment(seg_id)


def build_s06_storm_front():
    seg_id = "s06_storm_front"
    reset_scene()
    cfg = STYLE["layers"]
    spec = STYLE["biomes"][seg_id]
    width = cfg["width"]
    height = cfg["height"]
    r = STYLE["materials"]["background_wire_radius"]

    add_sky_backing(seg_id)

    # Subdued digital sky grid (low strength so bullet lane stays clean)
    grid = []
    for x in np.arange(-width * 0.5, width * 0.5, 2.0):
        grid.append([(float(x), -height * 0.5), (float(x), height * 0.5)])
    for z in np.arange(-4.5, 5.5, 1.125):
        grid.append([(-width * 0.5, float(z)), (width * 0.5, float(z))])
    add_periodic_wire("s06_grid", grid, emission_material("s06_grid_mat", spec["accent_c"], 0.48),
                      r * 0.24, cfg["haze_y"] - 0.15)

    # Rolling storm front cloud bands
    mat_cloud_fill = alpha_emission_material("s06_cfill", spec["haze"], 0.28, 0.72)
    add_haze_band("s06_cloud_0", 1.50, 3.20,
                  (0.30, 0.15, 0.07), (1.0, 3.0, 7.0), (0.3, 1.5, 2.7), mat_cloud_fill, cfg["haze_y"])
    add_haze_band("s06_cloud_1", 3.40, 5.20,
                  (0.24, 0.12, 0.06), (2.0, 5.0, 9.0), (1.8, 0.4, 1.1), mat_cloud_fill, cfg["haze_y"] - 0.06)

    mat_cloud_wire = emission_material("s06_cwire", spec["accent_b"], 1.05)
    clouds = [
        wave_curve(width, 1.35 + i * 0.68, (0.24, 0.12, 0.05), (2.0, 5.0, 9.0),
                   (i * 1.2, i * 0.7, i * 2.1), cfg["curve_steps"])
        for i in range(6)
    ]
    add_periodic_wire("s06_cloud_lines", clouds, mat_cloud_wire, r * 0.42, cfg["wire_y"])

    # Faint diagonal data-rain traces in the upper atmosphere
    rng = np.random.default_rng(STYLE["seed"] + 66)
    rain = []
    for _ in range(44):
        x = float(rng.uniform(-width * 0.5, width * 0.5))
        z = float(rng.uniform(1.6, 5.2))
        length = float(rng.uniform(0.35, 0.85))
        rain.append([(x, z), (x - length * 0.35, z - length)])
    add_periodic_wire("s06_data_rain", rain, emission_material("s06_rain", spec["accent_a"], 0.95),
                      r * 0.24, cfg["detail_y"])

    mat_hor = emission_material("s06_hor", spec["accent_a"], 1.65)
    mat_hor_sub = emission_material("s06_hor_sub", spec["accent_b"], 1.05)
    add_horizon_ribbons(seg_id, mat_hor, mat_hor_sub, offsets=(0.0, 0.20, 0.44))

    return render_segment(seg_id)


def build_s07_storm_eye():
    seg_id = "s07_storm_eye"
    reset_scene()
    cfg = STYLE["layers"]
    spec = STYLE["biomes"][seg_id]
    width = cfg["width"]
    height = cfg["height"]
    r = STYLE["materials"]["background_wire_radius"]

    add_sky_backing(seg_id)

    # Subdued data grid
    grid = []
    for x in np.arange(-width * 0.5, width * 0.5, 2.0):
        grid.append([(float(x), -height * 0.5), (float(x), height * 0.5)])
    for z in np.arange(-4.5, 5.5, 1.125):
        grid.append([(-width * 0.5, float(z)), (width * 0.5, float(z))])
    add_periodic_wire("s07_grid", grid, emission_material("s07_grid_mat", spec["accent_c"], 0.44),
                      r * 0.24, cfg["haze_y"] - 0.15)

    # Storm eye vortex arcs high in the sky
    mat_eye_haze = alpha_emission_material("s07_eye_haze", spec["haze"], 0.26, 0.78)
    add_haze_band("s07_eye_band", 2.05, 4.10,
                  (0.34, 0.14), (1.0, 3.0), (0.0, math.pi), mat_eye_haze, cfg["haze_y"])

    mat_arc_a = emission_material("s07_arc_a", spec["accent_a"], 1.20)
    mat_arc_b = emission_material("s07_arc_b", spec["accent_b"], 1.35)
    arcs_a = []
    arcs_b = []
    for i in range(4):
        rx = 2.6 + i * 1.15
        rz = 0.72 + i * 0.32
        arcs_a.append(circle(0.0, 3.25, rz, 72, xradius=rx, start=0.08 * math.pi, end=0.92 * math.pi))
        arcs_b.append(circle(0.0, 3.25, rz * 0.86, 64, xradius=rx * 0.92, start=1.12 * math.pi, end=1.88 * math.pi))
    add_periodic_wire("s07_eye_arcs_a", arcs_a, mat_arc_a, r * 0.42, cfg["wire_y"])
    add_periodic_wire("s07_eye_arcs_b", arcs_b, mat_arc_b, r * 0.34, cfg["detail_y"])

    # Faint crimson boss-approach warning haze along horizon (bridges s07 -> s08)
    mat_warn = alpha_emission_material("s07_warn", spec["accent_b"], 0.12, 0.85)
    add_haze_band("s07_warn_band", cfg["horizon_z"] - 0.18, cfg["horizon_z"] + 0.75,
                  (0.14, 0.08), (2.0, 5.0), (0.6, 1.9), mat_warn, cfg["haze_y"] - 0.05)

    mat_hor = emission_material("s07_hor", spec["accent_a"], 1.65)
    mat_hor_sub = emission_material("s07_hor_sub", spec["accent_b"], 1.25)
    add_horizon_ribbons(seg_id, mat_hor, mat_hor_sub, offsets=(0.0, 0.18, 0.40))

    return render_segment(seg_id)


def build_s08_core_arena():
    seg_id = "s08_core_arena"
    reset_scene()
    cfg = STYLE["layers"]
    spec = STYLE["biomes"][seg_id]
    width = cfg["width"]
    r = STYLE["materials"]["background_wire_radius"]

    add_sky_backing(seg_id)

    # Subtle crimson reactor haze centered on the arena horizon (looks great parked!)
    mat_haze = alpha_emission_material("s08_haze", spec["haze"], 0.28, 0.82)
    add_haze_band("s08_haze_band", cfg["horizon_z"] - 0.20, cfg["horizon_z"] + 1.35,
                  (0.16, 0.08), (1.0, 3.0), (math.pi * 0.5, 0.0), mat_haze, cfg["haze_y"])

    # Monumental dark-crimson core halo rings (low strength so bullets stay vivid)
    cx, cz = 0.0, 0.65
    mat_core_fill = alpha_emission_material("s08_core_fill", spec["accent_c"], 0.20, 0.75)
    plate("s08_core_disc", circle(cx, cz, 2.35, 96), mat_core_fill, cfg["fill_y"])

    mat_ring_a = emission_material("s08_ring_a", spec["accent_a"], 1.55)
    mat_ring_b = emission_material("s08_ring_b", spec["accent_b"], 1.20)
    mat_ring_c = emission_material("s08_ring_c", spec["accent_c"], 0.90)
    wire("s08_ring_inner", [circle(cx, cz, 1.75, 96)], mat_ring_b, r * 0.50, cfg["wire_y"])
    wire("s08_ring_mid", [circle(cx, cz, 2.40, 96)], mat_ring_a, r * 0.68, cfg["wire_y"])
    wire("s08_ring_outer", [circle(cx, cz, 3.35, 96, xradius=4.10)], mat_ring_c, r * 0.40, cfg["detail_y"])

    # Subtle radial reactor spokes in upper half (avoiding clutter in center)
    spokes = []
    for k in range(12):
        ang = k * math.tau / 12.0
        r0, r1 = 2.55, 3.30
        spokes.append([(cx + math.cos(ang) * r0, cz + math.sin(ang) * r0),
                       (cx + math.cos(ang) * r1, cz + math.sin(ang) * r1)])
    wire("s08_spokes", spokes, mat_ring_b, r * 0.34, cfg["detail_y"])

    # Sparse crimson embers / high stars
    mat_emb_hi = emission_material("s08_emb_hi", spec["accent_a"], 1.85)
    mat_emb_lo = emission_material("s08_emb_lo", spec["accent_c"], 1.0)
    add_starfield(seg_id, 64, 88, mat_emb_hi, mat_emb_lo, z_min=0.40, z_max=5.30)

    # Subtle upper-sky arena framing waves
    waves = [
        wave_curve(width, 4.15, (0.14, 0.06), (2.0, 4.0), (0.0, math.pi * 0.5), cfg["curve_steps"]),
        wave_curve(width, 4.75, (0.10, 0.05), (3.0, 6.0), (math.pi * 0.5, 0.0), cfg["curve_steps"]),
    ]
    add_periodic_wire("s08_upper_waves", waves, mat_ring_c, r * cfg["thin_line_scale"], cfg["detail_y"])

    mat_hor = emission_material("s08_hor", spec["accent_a"], 1.95)
    mat_hor_sub = emission_material("s08_hor_sub", spec["accent_b"], 1.15)
    add_horizon_ribbons(seg_id, mat_hor, mat_hor_sub, offsets=(0.0, 0.18, 0.40))

    return render_segment(seg_id)


BUILDERS = {
    "s01_neon_gate": build_s01_neon_gate,
    "s02_neon_boulevard": build_s02_neon_boulevard,
    "s03_foundry_intake": build_s03_foundry_intake,
    "s04_foundry_stacks": build_s04_foundry_stacks,
    "s05_coolant_trench": build_s05_coolant_trench,
    "s06_storm_front": build_s06_storm_front,
    "s07_storm_eye": build_s07_storm_eye,
    "s08_core_arena": build_s08_core_arena,
}


# ---------------------------------------------------------------------------
# Contact sheet (8 segments left to right in track order, 2x4 grid)
# ---------------------------------------------------------------------------

def image_array(path):
    img = bpy.data.images.load(path, check_existing=False)
    arr = np.empty(len(img.pixels), dtype=np.float32)
    img.pixels.foreach_get(arr)
    arr = arr.reshape((img.size[1], img.size[0], 4)).copy()
    bpy.data.images.remove(img)
    return arr


def write_image(path, arr):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    arr = np.clip(arr, 0.0, 1.0).astype(np.float32)
    img = bpy.data.images.new(os.path.basename(path), width=arr.shape[1], height=arr.shape[0], alpha=True)
    img.pixels.foreach_set(arr.reshape(-1))
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


def resize_area(arr, width, height):
    ys = np.linspace(0, arr.shape[0] - 1, height).astype(np.int32)
    xs = np.linspace(0, arr.shape[1] - 1, width).astype(np.int32)
    return arr[ys][:, xs]


def draw_rect(dst, x0, y0, x1, y1, color):
    x0, x1 = max(0, int(x0)), min(dst.shape[1], int(x1))
    y0, y1 = max(0, int(y0)), min(dst.shape[0], int(y1))
    if x0 < x1 and y0 < y1:
        dst[y0:y1, x0:x1, :3] = color[:3]
        dst[y0:y1, x0:x1, 3] = 1.0


def build_contact_sheet():
    sh = STYLE["sheet"]
    cols, rows = sh["cols"], sh["rows"]
    tw, th = sh["thumb_w"], sh["thumb_h"]
    margin, gx, gy = sh["margin"], sh["gap_x"], sh["gap_y"]
    width = margin * 2 + cols * tw + (cols - 1) * gx
    sw, sh_h = sh["strip_w"], sh["strip_h"]
    height = margin * 2 + sh["header_h"] + sh["footer_h"] + rows * th + rows * gy + sh_h

    canvas = np.zeros((height, width, 4), dtype=np.float32)
    t = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    bottom = np.array((0.005, 0.003, 0.014), dtype=np.float32)
    top = np.array((0.016, 0.006, 0.036), dtype=np.float32)
    canvas[..., :3] = bottom * (1.0 - t) + top * t
    canvas[..., 3] = 1.0

    cyan = np.array(rgba("cyan"), dtype=np.float32)
    magenta = np.array(rgba("magenta"), dtype=np.float32)

    strip_y0 = margin + sh["footer_h"]
    strip_x0 = (width - sw * len(SEGMENTS)) // 2
    draw_rect(canvas, strip_x0 - 4, strip_y0 - 4, strip_x0 + sw * len(SEGMENTS) + 4,
              strip_y0 + sh_h + 4, (0.012, 0.006, 0.024, 1.0))
    draw_rect(canvas, strip_x0 - 2, strip_y0 + sh_h + 1, strip_x0 + sw * len(SEGMENTS) + 2,
              strip_y0 + sh_h + 3, cyan * 0.75)
    draw_rect(canvas, strip_x0 - 2, strip_y0 - 3, strip_x0 + sw * len(SEGMENTS) + 2,
              strip_y0 - 1, magenta * 0.75)

    for idx, seg_id in enumerate(SEGMENTS):
        row = idx // cols  # 0 = top row (s01..s04), 1 = bottom row (s05..s08)
        col = idx % cols
        x0 = margin + col * (tw + gx)
        # Blender image y=0 is at the bottom
        y0 = strip_y0 + sh_h + gy + (rows - 1 - row) * (th + gy)
        draw_rect(canvas, x0 - 4, y0 - 4, x0 + tw + 4, y0 + th + 4, (0.012, 0.006, 0.024, 1.0))
        draw_rect(canvas, x0 - 2, y0 + th + 1, x0 + tw + 2, y0 + th + 3, cyan * 0.75)
        draw_rect(canvas, x0 - 2, y0 - 3, x0 + tw + 2, y0 - 1, magenta * 0.75)
        img_arr = image_array(segment_path(seg_id))
        thumb = resize_area(img_arr, tw, th)
        canvas[y0:y0 + th, x0:x0 + tw, :3] = thumb[..., :3]
        canvas[y0:y0 + th, x0:x0 + tw, 3] = 1.0
        sx = strip_x0 + idx * sw
        strip_thumb = resize_area(img_arr, sw, sh_h)
        canvas[strip_y0:strip_y0 + sh_h, sx:sx + sw, :3] = strip_thumb[..., :3]
        canvas[strip_y0:strip_y0 + sh_h, sx:sx + sw, 3] = 1.0

    draw_rect(canvas, margin, height - 18, width - margin, height - 15, cyan * 0.6)
    draw_rect(canvas, margin, 14, width - margin, 17, magenta * 0.6)

    out_path = os.path.join(SHEET_OUT_DIR, "contact_sheet.png")
    write_image(out_path, canvas)
    print("[track_sky] wrote contact sheet -> %s (%dx%d)" % (out_path, width, height), flush=True)


def main():
    t_start = time.time()
    for seg_id in SEGMENTS:
        BUILDERS[seg_id]()
    build_contact_sheet()
    print("[track_sky] complete in %.1fs" % (time.time() - t_start), flush=True)


if __name__ == "__main__":
    main()
