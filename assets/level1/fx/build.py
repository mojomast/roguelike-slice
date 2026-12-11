"""Procedural neon synthwave flipbook FX for level 1.

Run from the repository root:
    blender -b -P assets/level1/fx/build.py
"""
import copy
import math
import os
import random
import sys

import bpy
import numpy as np
from mathutils import Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
SHARED_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "_shared"))
if SHARED_DIR not in sys.path:
    sys.path.insert(0, SHARED_DIR)
import level1_assets  # noqa: E402
import neon_style  # noqa: E402

OUT_DIR = os.environ.get("LEVEL1_OUT") or SCRIPT_DIR

STYLE = copy.deepcopy(neon_style.STYLE)
STYLE.update({
    "fx": {
        "seed": 4187,
        "world_cell": 2.0,
        "flash_fill": 0.86,
        "small_explosion": {
            "salt": 11, "max_radius": 0.73, "particles": 22, "shards": 14,
            "ember_speed": 0.92, "ring": False,
        },
        "large_explosion": {
            "salt": 23, "max_radius": 0.86, "particles": 34, "shards": 22,
            "ember_speed": 1.04, "ring": True,
        },
        "spark": {
            "salt": 37, "max_radius": 0.80, "rays": 13, "particles": 10,
            "ray_width_scale": 1.35,
        },
        "smoke": {
            "salt": 51, "max_radius": 0.78, "puffs": 7, "wisps": 5,
            "start_alpha": 0.72, "end_alpha": 0.20,
        },
        "shockwave": {
            "salt": 67, "inner_radius": 0.15, "outer_radius": 0.88,
            "echo_offset": 0.12, "band_width": 0.048, "band_min": 0.014,
        },
        "wire_widths": {"heavy": 1.65, "normal": 1.05, "fine": 0.58},
        "glare_size_linear": 0.45,
        "strengths": {"dim": 3.0, "smoke": 2.8, "fill": 1.15},
        "contact": {
            "rule_height": 2,
            "placements": {
                "explosion_large": {"x": 36, "y": 718, "max_w": 1240, "max_h": 132},
                "explosion_small": {"x": 36, "y": 558, "max_w": 780, "max_h": 106},
                "shockwave_ring": {"x": 36, "y": 388, "max_w": 790, "max_h": 136},
                "smoke_puff": {"x": 36, "y": 238, "max_w": 710, "max_h": 112},
                "impact_spark": {"x": 36, "y": 104, "max_w": 410, "max_h": 102},
                "hit_flash": {"x": 1320, "y": 175, "max_w": 225, "max_h": 225},
            },
        },
    },
})


def color(name):
    return STYLE["palette"][name]


def spec(name):
    return level1_assets.AREAS["fx"][name]


def scene_path(name):
    return os.path.join(OUT_DIR, level1_assets.filename(name))


def reset_scene():
    scene = bpy.context.scene
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for datablocks in (bpy.data.meshes, bpy.data.curves, bpy.data.cameras, bpy.data.materials):
        for block in list(datablocks):
            datablocks.remove(block)
    scene.camera = None
    if scene.world:
        scene.world.color = color("void")[:3]
    return scene


def emission_material(name, color_name, strength=None):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    emit = nodes.new("ShaderNodeEmission")
    emit.inputs["Color"].default_value = color(color_name)
    emit.inputs["Strength"].default_value = strength or STYLE["materials"]["wire_strength"]
    mat.node_tree.links.new(emit.outputs["Emission"], out.inputs["Surface"])
    return mat


def smoke_material(name, alpha):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = color("violet")
    bsdf.inputs["Emission Color"].default_value = color("violet")
    bsdf.inputs["Emission Strength"].default_value = STYLE["fx"]["strengths"]["smoke"]
    bsdf.inputs["Alpha"].default_value = alpha
    bsdf.inputs["Roughness"].default_value = 0.7
    mat.surface_render_method = "BLENDED"
    return mat


def fx_materials():
    dim = STYLE["fx"]["strengths"]["dim"]
    fill = STYLE["fx"]["strengths"]["fill"]
    return {
        "white": emission_material("fx_white", "white", STYLE["materials"]["accent_strength"]),
        "cyan": emission_material("fx_cyan", "cyan"),
        "cyan_fill": emission_material("fx_cyan_fill", "cyan", fill),
        "dim_cyan": emission_material("fx_dim_cyan", "cyan", dim),
        "magenta": emission_material("fx_magenta", "magenta", STYLE["materials"]["accent_strength"]),
        "magenta_fill": emission_material("fx_magenta_fill", "magenta", fill),
        "violet": emission_material("fx_violet", "violet"),
        "orange": emission_material("fx_orange", "orange", STYLE["materials"]["accent_strength"]),
        "orange_fill": emission_material("fx_orange_fill", "orange", fill),
        "dim_magenta": emission_material("fx_dim_magenta", "magenta", dim),
        "dim_orange": emission_material("fx_dim_orange", "orange", dim),
        "dim_violet": emission_material("fx_dim_violet", "violet", dim),
    }


def closed(poly):
    return list(poly) + [poly[0]]


def circle(cx, cz, radius, count=48, xradius=None, start=0.0, end=math.tau):
    xr = xradius if xradius is not None else radius
    return [(cx + math.cos(start + (end - start) * i / (count - 1)) * xr,
             cz + math.sin(start + (end - start) * i / (count - 1)) * radius)
            for i in range(count)]


def star(cx, cz, outer, inner, points=8, rotation=-math.pi * 0.5):
    pts = []
    for i in range(points * 2):
        r = outer if i % 2 == 0 else inner
        a = rotation + math.pi * i / points
        pts.append((cx + math.cos(a) * r, cz + math.sin(a) * r))
    return pts


def diamond(cx, cz, radius, squash=1.0):
    return [(cx, cz + radius), (cx + radius * squash, cz),
            (cx, cz - radius), (cx - radius * squash, cz)]


def blob(cx, cz, radius, rng, count=18, squash=1.0):
    pts = []
    for i in range(count):
        a = math.tau * i / count
        r = radius * rng.uniform(0.78, 1.12)
        pts.append((cx + math.cos(a) * r * squash, cz + math.sin(a) * r))
    return pts


def annulus(cx, cz, outer, inner, count=64):
    quads = []
    for i in range(count):
        a0 = math.tau * i / count
        a1 = math.tau * (i + 1) / count
        quads.append([(cx + math.cos(a0) * outer, cz + math.sin(a0) * outer),
                      (cx + math.cos(a1) * outer, cz + math.sin(a1) * outer),
                      (cx + math.cos(a1) * inner, cz + math.sin(a1) * inner),
                      (cx + math.cos(a0) * inner, cz + math.sin(a0) * inner)])
    return quads


def plates(name, polygons, material, y=-0.10):
    verts, faces = [], []
    for poly in polygons:
        start = len(verts)
        verts.extend((x, y, z) for x, z in poly)
        faces.append(tuple(range(start, start + len(poly))))
    mesh = bpy.data.meshes.new(name + "_mesh")
    mesh.from_pydata(verts, [], faces)
    mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def wire(name, polylines, material, radius=None, y=-0.18):
    curve = bpy.data.curves.new(name + "_curve", "CURVE")
    curve.dimensions = "3D"
    curve.resolution_u = 1
    curve.bevel_depth = radius if radius is not None else STYLE["materials"]["wire_radius"]
    curve.bevel_resolution = STYLE["materials"]["bevel_resolution"]
    for poly in polylines:
        if len(poly) < 2:
            continue
        spline = curve.splines.new("POLY")
        spline.points.add(len(poly) - 1)
        for point, co in zip(spline.points, poly):
            x, z = co[:2]
            yy = y if len(co) == 2 else co[1]
            point.co = (x, yy, z, 1.0)
    curve.materials.append(material)
    obj = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(obj)
    return obj


def cell_offset(index, frames, cell):
    return (index - (frames - 1) * 0.5) * cell


def strip_camera(name):
    width, height = spec(name)["size"]
    frames = spec(name).get("frames", 1)
    cell = STYLE["fx"]["world_cell"]
    side_camera(cell * frames, cell * (height / (width / frames)), margin=1.0)


def render_strip(name, add_frame):
    frames = spec(name)["frames"]
    cell = STYLE["fx"]["world_cell"]
    for index in range(frames):
        add_frame(cell_offset(index, frames, cell), index, frames)
    strip_camera(name)
    render_asset(name)


def side_camera(width, height, zcenter=0.0, margin=None):
    scene = bpy.context.scene
    data = bpy.data.cameras.new("side_camera")
    data.type = "ORTHO"
    data.ortho_scale = width * (STYLE["camera"]["margin"] if margin is None else margin)
    data.clip_start = 0.01
    data.clip_end = 100.0
    cam = bpy.data.objects.new("side_camera", data)
    bpy.context.collection.objects.link(cam)
    cam.location = (0.0, -STYLE["camera"]["distance"], zcenter)
    direction = Vector((0.0, 0.0, zcenter)) - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam
    return cam


def configure_render(name):
    scene = bpy.context.scene
    width, height = spec(name)["size"]
    scene.render.engine = STYLE["render"]["engine"]
    try:
        scene.eevee.taa_render_samples = STYLE["render"]["samples"]
    except AttributeError:
        pass
    scene.render.resolution_x = width
    scene.render.resolution_y = height
    scene.render.resolution_percentage = int(STYLE["render"]["resolution_percentage"] * STYLE["render_scale"])
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    scene.render.film_transparent = True
    scene.render.filepath = scene_path(name)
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
        if "Threshold" in glare.inputs:
            glare.inputs["Threshold"].default_value = STYLE["render"]["glare_threshold"]
            glare.inputs["Strength"].default_value = max(0.0, 1.0 + min(0.0, STYLE["render"]["glare_mix"]))
            glare.inputs["Size"].default_value = STYLE["fx"]["glare_size_linear"]
        else:
            glare.threshold = STYLE["render"]["glare_threshold"]
            glare.size = STYLE["render"]["glare_size"]
            glare.mix = STYLE["render"]["glare_mix"]
        comp = nodes.new("CompositorNodeComposite")
        scene.node_tree.links.new(layers.outputs["Image"], glare.inputs["Image"])
        scene.node_tree.links.new(glare.outputs["Image"], comp.inputs["Image"])


def render_asset(name, tile=False):
    configure_render(name)
    print("[level1_fx] rendering " + name, flush=True)
    bpy.ops.render.render(write_still=True)
    if tile:
        force_tile_edges(scene_path(name))


def image_array(path):
    img = bpy.data.images.load(path, check_existing=False)
    arr = np.empty(len(img.pixels), dtype=np.float32)
    img.pixels.foreach_get(arr)
    arr = arr.reshape((img.size[1], img.size[0], 4)).copy()
    bpy.data.images.remove(img)
    return arr


def write_image(path, arr):
    arr = np.clip(arr, 0.0, 1.0).astype(np.float32)
    img = bpy.data.images.new(os.path.basename(path), width=arr.shape[1], height=arr.shape[0], alpha=True)
    img.pixels.foreach_set(arr.reshape(-1))
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


def force_tile_edges(path):
    arr = image_array(path)
    arr[:, -1, :] = arr[:, 0, :]
    write_image(path, arr)


def rng_for(part, salt):
    return random.Random(STYLE["fx"]["seed"] + salt)


def add_explosion_frame(xoff, index, count, cfg, particles, shards, mats):
    t = index / (count - 1)
    maxr = cfg["max_radius"]
    grow = 0.16 + 0.84 * (t ** 0.68)
    hot = max(0.0, 1.0 - t * 2.8)
    local_rng = random.Random(STYLE["fx"]["seed"] + cfg["salt"] * 101 + index)
    core_env = math.sin(math.pi * min(1.0, t * 1.15))
    core_r = maxr * grow * (0.12 + 0.52 * core_env) * (1.0 - 0.22 * t)
    if core_r > 0.025:
        core = blob(xoff, 0.0, core_r, local_rng, 20, squash=1.06)
        plates("blast_core", [core], mats["orange_fill" if t > 0.16 else "white"], -0.12)
    if hot > 0.0:
        plates("blast_hot", [star(xoff, 0.0, maxr * (0.38 + 0.20 * hot), maxr * 0.12, 8)],
               mats["white" if t < 0.18 else "orange_fill"], -0.16)
    shard_polys, magenta_lines, orange_lines, embers, sparks = [], [], [], [], []
    for shard_index, (angle, length, width, side) in enumerate(shards):
        a = angle + side * t * 0.16
        inner = maxr * (0.14 + 0.24 * t)
        outer = inner + maxr * length * (0.36 + 0.72 * math.sin(math.pi * min(1.0, t + 0.18)))
        outer *= (1.0 - 0.38 * t)
        dx, dz = math.cos(a), math.sin(a)
        px, pz = -dz * width * maxr, dx * width * maxr
        bx, bz = xoff + dx * inner, dz * inner
        tip = (xoff + dx * outer, dz * outer)
        shard_polys.append([(bx + px, bz + pz), tip, (bx - px, bz - pz)])
        line = [(xoff + dx * inner * 0.45, dz * inner * 0.45), tip]
        (magenta_lines if shard_index % 2 == 0 else orange_lines).append(line)
    for angle, speed, size, phase in particles:
        dist = maxr * (0.10 + speed * cfg["ember_speed"] * (t ** 0.74))
        wobble = 0.06 * math.sin(phase + t * 5.0)
        x = xoff + math.cos(angle + wobble) * dist
        z = math.sin(angle + wobble) * dist
        scale = size * maxr * (1.05 - 0.72 * t)
        if scale > 0.006:
            sparks.append(diamond(x, z, scale, 0.72))
            embers.append([(xoff + math.cos(angle) * dist * 0.44, math.sin(angle) * dist * 0.44), (x, z)])
    plates("blast_shards", shard_polys, mats["magenta_fill" if t < 0.70 else "dim_magenta"], -0.22)
    plates("blast_sparks", sparks, mats["orange_fill" if t < 0.36 else "dim_orange"], -0.23)
    widths = STYLE["fx"]["wire_widths"]
    wire("blast_magenta_streaks", magenta_lines, mats["magenta" if t < 0.70 else "dim_magenta"],
         STYLE["materials"]["wire_radius"] * widths["normal"] * (1.0 - 0.42 * t), -0.24)
    wire("blast_orange_streaks", orange_lines, mats["orange" if t < 0.70 else "dim_orange"],
         STYLE["materials"]["wire_radius"] * widths["normal"] * (1.0 - 0.42 * t), -0.15)
    wire("blast_embers", embers, mats["dim_orange" if t > 0.35 else "orange"],
         STYLE["materials"]["wire_radius"] * widths["fine"], -0.14)
    if cfg["ring"] and index > 0:
        rr = maxr * (0.12 + 0.86 * (t ** 0.82))
        ring_lines = [circle(xoff, 0.0, rr, 64), circle(xoff, 0.0, rr * 0.83, 64)]
        wire("blast_ring", ring_lines, mats["cyan" if t < 0.55 else "dim_violet"],
             STYLE["materials"]["wire_radius"] * widths["heavy"] * (1.0 - 0.55 * t), -0.22)


def build_explosion(kind):
    name = "explosion_" + kind
    reset_scene()
    cfg = STYLE["fx"]["small_explosion" if kind == "small" else "large_explosion"]
    rng = rng_for(name, cfg["salt"])
    particles = [(rng.uniform(0.0, math.tau), rng.uniform(0.45, 1.0),
                  rng.uniform(0.035, 0.085), rng.uniform(0.0, math.tau))
                 for _ in range(cfg["particles"])]
    shards = [(rng.uniform(0.0, math.tau), rng.uniform(0.40, 1.0),
               rng.uniform(0.018, 0.052), rng.choice((-1.0, 1.0)))
              for _ in range(cfg["shards"])]
    mats = fx_materials()
    render_strip(name, lambda xoff, i, count: add_explosion_frame(
        xoff, i, count, cfg, particles, shards, mats))


def build_explosion_small():
    build_explosion("small")


def build_explosion_large():
    build_explosion("large")


def add_spark_frame(xoff, index, count, cfg, rays, mats):
    t = index / (count - 1)
    maxr = cfg["max_radius"]
    reach = maxr * (0.22 + 0.78 * (t ** 0.70))
    shrink = 1.0 - 0.55 * t
    flash_r = maxr * (0.43 - 0.14 * t)
    ray_color = "cyan" if index < count - 1 else "dim_cyan"
    fill_color = "cyan_fill" if index < count - 1 else "dim_cyan"
    plates("spark_core", [star(xoff, 0.0, flash_r, flash_r * 0.34, 6)], mats["white"], -0.22)
    lines, bits, ray_polys = [], [], []
    for angle, length, width, drift in rays:
        a = angle + drift * t
        end = reach * length
        start = maxr * 0.07
        dx, dz = math.cos(a), math.sin(a)
        tip = (xoff + dx * end, dz * end)
        lines.append([(xoff + dx * start, dz * start), tip])
        spread = width * maxr * 0.60 * shrink
        bx, bz = xoff + dx * start, dz * start
        px, pz = -dz * spread, dx * spread
        ray_polys.append([(bx + px, bz + pz), tip, (bx - px, bz - pz)])
        if index > 0:
            tx = xoff + dx * end * 1.07
            tz = dz * end * 1.07
            bits.append(diamond(tx, tz, width * maxr * shrink, 0.65))
    plates("spark_ray_fill", ray_polys, mats[fill_color], -0.16)
    plates("spark_tips", bits, mats[ray_color], -0.18)
    widths = STYLE["fx"]["wire_widths"]
    wire("spark_rays", lines, mats[ray_color],
         STYLE["materials"]["wire_radius"] * widths["heavy"] * cfg["ray_width_scale"] * shrink, -0.20)


def build_impact_spark():
    name = "impact_spark"
    reset_scene()
    cfg = STYLE["fx"]["spark"]
    rng = rng_for(name, cfg["salt"])
    rays = [(rng.uniform(0.0, math.tau), rng.uniform(0.62, 1.0),
             rng.uniform(0.035, 0.075), rng.uniform(-0.24, 0.24))
            for _ in range(cfg["rays"])]
    mats = fx_materials()
    render_strip(name, lambda xoff, i, count: add_spark_frame(xoff, i, count, cfg, rays, mats))


def smoke_arc(cx, cz, radius, start, sweep, count=20, squash=1.0):
    return [(cx + math.cos(start + sweep * i / (count - 1)) * radius * squash,
             cz + math.sin(start + sweep * i / (count - 1)) * radius)
            for i in range(count)]


def add_smoke_frame(xoff, index, count, cfg, puffs, mats, smoke_mats):
    t = index / (count - 1)
    maxr = cfg["max_radius"]
    blobs, wisps = [], []
    alpha_index = min(len(smoke_mats) - 1, int(t * len(smoke_mats)))
    for ox, oz, size, angle, turn in puffs:
        drift = maxr * 0.22 * t
        cx = xoff + ox * (0.5 + t) + math.cos(angle) * drift
        cz = oz * (0.5 + t * 0.7) + math.sin(angle) * drift + t * 0.12
        radius = maxr * size * (0.44 + 0.82 * t)
        local_rng = random.Random(STYLE["fx"]["seed"] + cfg["salt"] * 13 + index * 31 + int(size * 1000))
        blobs.append(blob(cx, cz, radius, local_rng, 14, squash=1.18))
        wisps.append(smoke_arc(cx, cz, radius * (0.74 + 0.18 * t), angle + turn * t,
                               math.pi * (1.1 + 0.45 * size), 18, squash=1.18))
    plates("smoke_blobs", blobs, smoke_mats[alpha_index], -0.08)
    widths = STYLE["fx"]["wire_widths"]
    wire("smoke_wisps", wisps, mats["dim_violet" if t > 0.35 else "violet"],
         STYLE["materials"]["wire_radius"] * widths["normal"] * (1.0 - 0.35 * t), -0.20)
    if index == 0:
        plates("smoke_ignition", [star(xoff, 0.0, maxr * 0.28, maxr * 0.11, 6)], mats["orange"], -0.17)


def build_smoke_puff():
    name = "smoke_puff"
    reset_scene()
    cfg = STYLE["fx"]["smoke"]
    rng = rng_for(name, cfg["salt"])
    puffs = [(rng.uniform(-0.30, 0.30), rng.uniform(-0.24, 0.24), rng.uniform(0.40, 0.68),
              rng.uniform(0.0, math.tau), rng.uniform(-1.2, 1.2)) for _ in range(cfg["puffs"])]
    mats = fx_materials()
    frames = spec(name)["frames"]
    smoke_mats = []
    for i in range(frames):
        u = i / max(1, frames - 1)
        alpha = cfg["start_alpha"] * (1.0 - u) + cfg["end_alpha"] * u
        smoke_mats.append(smoke_material("smoke_alpha_%d" % i, alpha))
    render_strip(name, lambda xoff, i, count: add_smoke_frame(
        xoff, i, count, cfg, puffs, mats, smoke_mats))


def add_shockwave_frame(xoff, index, count, cfg, mats):
    t = index / (count - 1)
    widths = STYLE["fx"]["wire_widths"]
    radius = cfg["inner_radius"] + (cfg["outer_radius"] - cfg["inner_radius"]) * (t ** 0.72)
    thickness = widths["heavy"] * (1.0 - 0.68 * t)
    band = cfg["band_min"] + cfg["band_width"] * (1.0 - 0.58 * t)
    ring_color = "cyan" if t < 0.62 else "dim_violet"
    plates("shock_band", annulus(xoff, 0.0, radius + band, max(0.01, radius - band)),
           mats["cyan_fill" if t < 0.62 else "dim_violet"], -0.18)
    wire("shock_ring", [circle(xoff, 0.0, radius + band, 72)], mats["white" if t < 0.25 else ring_color],
         STYLE["materials"]["wire_radius"] * thickness, -0.22)
    echo_r = radius * (1.0 - cfg["echo_offset"])
    if echo_r > band * 2.0:
        plates("shock_echo", annulus(xoff, 0.0, echo_r + band * 0.45, echo_r - band * 0.45),
               mats["magenta_fill" if t < 0.62 else "dim_magenta"], -0.17)
    plates("shock_center", [star(xoff, 0.0, 0.13 * (1.0 - 0.55 * t), 0.045, 6)],
           mats["white"], -0.18)


def build_shockwave_ring():
    name = "shockwave_ring"
    reset_scene()
    cfg = STYLE["fx"]["shockwave"]
    mats = fx_materials()
    render_strip(name, lambda xoff, i, count: add_shockwave_frame(xoff, i, count, cfg, mats))


def build_hit_flash():
    name = "hit_flash"
    reset_scene()
    mats = fx_materials()
    fill = STYLE["fx"]["flash_fill"]
    plates("hit_outer", [star(0.0, 0.0, fill, fill * 0.23, 8)], mats["cyan"], -0.10)
    plates("hit_core", [star(0.0, 0.0, fill * 0.56, fill * 0.18, 8, rotation=0.0)], mats["white"], -0.16)
    plates("hit_center", [diamond(0.0, 0.0, fill * 0.20, 1.0)], mats["white"], -0.20)
    rays = []
    for i in range(8):
        a = math.tau * i / 8.0
        rays.append([(math.cos(a) * fill * 0.20, math.sin(a) * fill * 0.20),
                     (math.cos(a) * fill * 0.93, math.sin(a) * fill * 0.93)])
    wire("hit_rays", rays, mats["white"], STYLE["materials"]["wire_radius"] * STYLE["fx"]["wire_widths"]["normal"], -0.22)
    wire("hit_accents", [circle(0.0, 0.0, fill * 0.34, 32)], mats["magenta"],
         STYLE["materials"]["wire_radius"] * STYLE["fx"]["wire_widths"]["fine"], -0.23)
    strip_camera(name)
    render_asset(name)


def resize_nearest(arr, width, height):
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
    src = src[dy0 - y0:dy0 - y0 + (dy1 - dy0), dx0 - x0:dx0 - x0 + (dx1 - dx0)]
    region = dst[dy0:dy1, dx0:dx1]
    alpha = src[..., 3:4]
    region[..., :3] = src[..., :3] * alpha + region[..., :3] * (1.0 - alpha)
    region[..., 3:4] = alpha + region[..., 3:4] * (1.0 - alpha)


def draw_rect(dst, x0, y0, x1, y1, rgba):
    x0, x1 = sorted((int(x0), int(x1)))
    y0, y1 = sorted((int(y0), int(y1)))
    src = np.zeros((max(1, y1 - y0), max(1, x1 - x0), 4), dtype=np.float32)
    src[:, :] = rgba
    composite(dst, src, x0, y0)


def fitted(img, max_w, max_h):
    scale = min(max_w / img.shape[1], max_h / img.shape[0])
    return resize_nearest(img, max(1, int(img.shape[1] * scale)), max(1, int(img.shape[0] * scale)))


def build_contact_sheet():
    min_width, min_height = level1_assets.CONTACT_SHEET["size"]
    width = int(min_width * STYLE["contact_sheet_scale"])
    height = int(min_height * STYLE["contact_sheet_scale"])
    canvas = np.zeros((height, width, 4), dtype=np.float32)
    top = np.array(color("hull")[:3], dtype=np.float32)
    bottom = np.array(color("void")[:3], dtype=np.float32)
    grad = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    canvas[..., :3] = bottom * (1.0 - grad) + top * grad
    canvas[..., 3] = 1.0
    cyan = np.array(color("cyan"), dtype=np.float32)
    magenta = np.array(color("magenta"), dtype=np.float32)
    for y in range(48, height, 96):
        canvas[y:y + 1, :, :3] += cyan[:3] * 0.055
    for x in range(0, width, 120):
        canvas[:, x:x + 1, :3] += magenta[:3] * 0.035
    layout = STYLE["fx"]["contact"]["placements"]
    rule = STYLE["fx"]["contact"]["rule_height"]
    for asset_name in level1_assets.AREAS["fx"]:
        place = layout[asset_name]
        img = fitted(image_array(scene_path(asset_name)), place["max_w"], place["max_h"])
        draw_rect(canvas, place["x"] - 8, place["y"] - 8,
                  place["x"] + img.shape[1] + 8, place["y"] + img.shape[0] + 8,
                  (0.0, 0.0, 0.0, 0.24))
        composite(canvas, img, place["x"], place["y"])
        canvas[place["y"] - rule:place["y"], place["x"]:place["x"] + img.shape[1], :3] = magenta[:3] * 0.62
    write_image(scene_path("contact_sheet"), canvas)
    print("[level1_fx] wrote contact_sheet", flush=True)


BUILDERS = {
    "explosion_small": build_explosion_small,
    "explosion_large": build_explosion_large,
    "impact_spark": build_impact_spark,
    "smoke_puff": build_smoke_puff,
    "shockwave_ring": build_shockwave_ring,
    "hit_flash": build_hit_flash,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    expected = list(level1_assets.AREAS["fx"])
    missing = [name for name in expected if name not in BUILDERS]
    if missing:
        raise RuntimeError("missing builders: " + ", ".join(missing))
    for name in expected:
        BUILDERS[name]()
    build_contact_sheet()
    print("[level1_fx] complete", flush=True)


if __name__ == "__main__":
    main()
