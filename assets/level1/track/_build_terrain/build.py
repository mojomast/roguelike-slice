"""Procedural level 1 track terrain (s03-s06) and set pieces in the neon synthwave style.

Run from the repository root:
    blender -b -P assets/level1/track/_build_terrain/build.py
"""
import copy
import math
import os
import random
import re
import sys

import bpy
import numpy as np
from mathutils import Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
TRACK_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, ".."))
REPO_ROOT = os.path.abspath(os.path.join(TRACK_DIR, "..", "..", ".."))
SHARED_DIR = os.path.abspath(os.path.join(TRACK_DIR, "..", "_shared"))
if SHARED_DIR not in sys.path:
    sys.path.insert(0, SHARED_DIR)
import neon_style  # noqa: E402

OUT_ROOT = os.environ.get("LEVEL1_OUT") or TRACK_DIR
TRACK_TRES = os.path.join(REPO_ROOT, "data", "levels", "tracks", "level_1_track.tres")

STYLE = copy.deepcopy(neon_style.STYLE)
STYLE.update({
    "seed": 20261211,
    "track": {
        "scale": 1.5,
        "logical_width": 2048.0,
        "logical_height": 720.0,
        "overlap_logical": 64.0,
        "px_per_unit": 96.0,
        "bleed_art_px": 24.0,
        "tile_bleed_px": 96,
        "terrain_segments": (
            "s03_foundry_intake",
            "s04_foundry_stacks",
            "s05_coolant_trench",
            "s06_storm_front",
        ),
        "set_piece_order": (
            ("s01_neon_gate", "billboard"),
            ("s02_neon_boulevard", "holo_tower"),
            ("s04_foundry_stacks", "vent_turret"),
            ("s04_foundry_stacks", "stack_light"),
            ("s05_coolant_trench", "coolant_valve"),
            ("s06_storm_front", "storm_pylon"),
        ),
        "storm_blend_start_log": 7550.0,
        "storm_blend_end_log": 8650.0,
        "coolant_start_log": 4096.0,
        "coolant_end_log": 6250.0,
    },
    "terrain_palette": {
        # TRK-NEON: near-black indigo rock + magenta ceiling / cyan floor neon rims
        "void_bg": (0.004, 0.002, 0.012, 1.0),
        "iron_dark": (0.006, 0.003, 0.018, 1.0),
        "iron_mid": (0.014, 0.006, 0.038, 1.0),
        "iron_light": (0.026, 0.012, 0.068, 1.0),
        "iron_bevel": (0.036, 0.014, 0.088, 1.0),
        "ceil_glow_bevel": (0.34, 0.012, 0.26, 1.0),
        "floor_glow_bevel": (0.012, 0.28, 0.34, 1.0),
        "neon_magenta": (1.00, 0.02, 0.72, 1.0),
        "neon_cyan": (0.00, 0.94, 1.00, 1.0),
        "neon_violet": (0.44, 0.06, 0.96, 1.0),
        "furnace_orange": (1.00, 0.36, 0.03, 1.0),
        "furnace_dim": (0.36, 0.04, 0.78, 1.0),
        "slate_dark": (0.005, 0.010, 0.024, 1.0),
        "slate_mid": (0.012, 0.026, 0.052, 1.0),
        "slate_light": (0.024, 0.048, 0.088, 1.0),
        "slate_bevel": (0.032, 0.110, 0.180, 1.0),
        "data_green": (0.20, 0.96, 0.76, 1.0),
        "storm_cyan": (0.02, 0.88, 1.00, 1.0),
        "coolant_cyan": (0.00, 0.96, 1.00, 1.0),
    },
    "terrain_materials": {
        "edge_wire_radius": 0.030,
        "sub_wire_radius": 0.016,
        "detail_wire_radius": 0.014,
        "edge_strength": 4.8,
        "sub_strength": 1.8,
        "vent_strength": 3.4,
        "bevel_width_px": 16.0,
        "sub_inset_px": 28.0,
    },
    "set_piece_render": {
        "samples": 2,
        "wire_radius": 0.024,
        "thin_radius": 0.014,
        "bold_radius": 0.036,
        "edge_strength": 3.8,
        "accent_strength": 4.8,
        "dim_strength": 1.6,
    },
    "sheet": {
        "width": 1920,
        "height": 1080,
        "margin": 28,
        "gap": 18,
    },
})


def rgba(name):
    if name in STYLE["terrain_palette"]:
        return STYLE["terrain_palette"][name]
    return STYLE["palette"][name]


def mix_rgba(a, b, t):
    t = max(0.0, min(1.0, float(t)))
    return tuple(a[i] * (1.0 - t) + b[i] * t for i in range(4))


def smoothstep(edge0, edge1, x):
    if edge1 == edge0:
        return 0.0 if x < edge0 else 1.0
    t = max(0.0, min(1.0, (x - edge0) / (edge1 - edge0)))
    return t * t * (3.0 - 2.0 * t)


def parse_track_tres(path):
    """Parse segments, terrain polylines and set pieces from level_1_track.tres."""
    with open(path, encoding="utf-8") as f:
        text = f.read()

    sub_resources = {}
    header_re = re.compile(r'^\[sub_resource\s+type="([^"]+)"\s+id="([^"]+)"\]\s*$', re.MULTILINE)
    matches = list(header_re.finditer(text))
    for i, m in enumerate(matches):
        res_id = m.group(2)
        start = m.end()
        end = matches[i + 1].start() if i + 1 < len(matches) else text.find("[resource]", start)
        if end < 0:
            end = len(text)
        body = text[start:end]
        fields = {}
        for line in body.splitlines():
            line = line.strip()
            if "=" in line:
                k, v = line.split("=", 1)
                fields[k.strip()] = v.strip()
        sub_resources[res_id] = fields

    def parse_vec2_array(val):
        m = re.search(r"PackedVector2Array\(([^)]*)\)", val)
        if not m or not m.group(1).strip():
            return []
        nums = [float(x.strip()) for x in m.group(1).split(",") if x.strip()]
        return [(nums[j], nums[j + 1]) for j in range(0, len(nums) - 1, 2)]

    def parse_vec2(val):
        m = re.search(r"Vector2\(([^,]+),\s*([^)]+)\)", val)
        return (float(m.group(1)), float(m.group(2))) if m else (0.0, 0.0)

    def parse_str(val):
        return val.strip().lstrip("&").strip('"')

    segments = {}
    for res_id, fields in sub_resources.items():
        if "biome" not in fields or "id" not in fields:
            continue
        seg_id = parse_str(fields["id"])
        seg = {
            "id": seg_id,
            "biome": parse_str(fields["biome"]),
            "ceiling": [],
            "floor": [],
            "set_pieces": {},
        }
        if "terrain" in fields:
            tm = re.search(r'SubResource\("([^"]+)"\)', fields["terrain"])
            if tm and tm.group(1) in sub_resources:
                tf = sub_resources[tm.group(1)]
                if "ceiling_line" in tf:
                    seg["ceiling"] = parse_vec2_array(tf["ceiling_line"])
                if "floor_line" in tf:
                    seg["floor"] = parse_vec2_array(tf["floor_line"])
        if "set_pieces" in fields:
            for sp_id in re.findall(r'SubResource\("([^"]+)"\)', fields["set_pieces"]):
                if sp_id in sub_resources:
                    sf = sub_resources[sp_id]
                    pid = parse_str(sf["id"])
                    seg["set_pieces"][pid] = {
                        "id": pid,
                        "at": parse_vec2(sf.get("at", "")),
                        "size": parse_vec2(sf.get("size", "")),
                        "label": parse_str(sf.get("label", '""')),
                    }
        segments[seg_id] = seg
    return segments


def sample_polyline(pts, x):
    if not pts:
        return 0.0
    if x <= pts[0][0]:
        return pts[0][1]
    if x >= pts[-1][0]:
        return pts[-1][1]
    lo, hi = 0, len(pts) - 1
    while hi - lo > 1:
        mid = (lo + hi) // 2
        if pts[mid][0] <= x:
            lo = mid
        else:
            hi = mid
    x0, y0 = pts[lo]
    x1, y1 = pts[hi]
    if x1 == x0:
        return y0
    t = (x - x0) / (x1 - x0)
    return y0 * (1.0 - t) + y1 * t


def build_continuous_polylines(track_data):
    """Stitch s03-s06 polylines into one continuous global-logical-x coordinate space."""
    cfg = STYLE["track"]
    w_log = cfg["logical_width"]
    m_log = cfg["overlap_logical"]
    seg_ids = cfg["terrain_segments"]

    ceil_pts = []
    floor_pts = []
    for k, seg_id in enumerate(seg_ids):
        seg = track_data[seg_id]
        x_off = k * w_log
        for x, y in seg["ceiling"]:
            gx = x_off + x
            if ceil_pts and abs(ceil_pts[-1][0] - gx) < 1e-4:
                continue
            ceil_pts.append((gx, y))
        for x, y in seg["floor"]:
            gx = x_off + x
            if floor_pts and abs(floor_pts[-1][0] - gx) < 1e-4:
                continue
            floor_pts.append((gx, y))

    total_log = len(seg_ids) * w_log
    ceil_pts = [(-m_log - 128.0, ceil_pts[0][1])] + ceil_pts + [(total_log + m_log + 128.0, ceil_pts[-1][1])]
    floor_pts = [(-m_log - 128.0, floor_pts[0][1])] + floor_pts + [(total_log + m_log + 128.0, floor_pts[-1][1])]
    return ceil_pts, floor_pts


def log_to_art_x(x_log):
    cfg = STYLE["track"]
    return cfg["scale"] * (x_log + cfg["overlap_logical"])


def art_x_to_world_x(art_x):
    return art_x / STYLE["track"]["px_per_unit"]


def log_to_world_x(x_log):
    return art_x_to_world_x(log_to_art_x(x_log))


def art_y_to_world_z(art_y):
    h_art = STYLE["track"]["logical_height"] * STYLE["track"]["scale"]
    return (h_art * 0.5 - art_y) / STYLE["track"]["px_per_unit"]


def log_to_world_z(y_log):
    return art_y_to_world_z(y_log * STYLE["track"]["scale"])


def reset_scene():
    scene = bpy.context.scene
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for datablocks in (bpy.data.meshes, bpy.data.curves, bpy.data.cameras, bpy.data.materials):
        for block in list(datablocks):
            datablocks.remove(block)
    scene.camera = None
    if scene.world:
        scene.world.use_nodes = False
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


def make_biome_rock_material(name, shade_mul=1.0, noise_scale=0.55, voronoi_scale=1.15):
    """Procedural rock/industrial-plate material that transitions smoothly from iron (s03-s05) to slate (s06)."""
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()

    out = nodes.new("ShaderNodeOutputMaterial")
    emit = nodes.new("ShaderNodeEmission")
    emit.inputs["Strength"].default_value = shade_mul

    tex = nodes.new("ShaderNodeTexCoord")
    sep = nodes.new("ShaderNodeSeparateXYZ")
    links.new(tex.outputs["Object"], sep.inputs["Vector"])

    # Smooth biome transition factor from Object.X
    cfg = STYLE["track"]
    x0 = log_to_world_x(cfg["storm_blend_start_log"])
    x1 = log_to_world_x(cfg["storm_blend_end_log"])
    map_r = nodes.new("ShaderNodeMapRange")
    map_r.clamp = True
    map_r.interpolation_type = "SMOOTHSTEP"
    map_r.inputs["From Min"].default_value = x0
    map_r.inputs["From Max"].default_value = x1
    map_r.inputs["To Min"].default_value = 0.0
    map_r.inputs["To Max"].default_value = 1.0
    links.new(sep.outputs["X"], map_r.inputs["Value"])

    # Procedural multi-scale rock / armor texture
    vor = nodes.new("ShaderNodeTexVoronoi")
    vor.feature = "DISTANCE_TO_EDGE"
    vor.distance = "MANHATTAN"
    vor.inputs["Scale"].default_value = voronoi_scale
    vor.inputs["Randomness"].default_value = 0.65
    links.new(tex.outputs["Object"], vor.inputs["Vector"])

    noi = nodes.new("ShaderNodeTexNoise")
    noi.inputs["Scale"].default_value = noise_scale
    noi.inputs["Detail"].default_value = 5.0
    noi.inputs["Roughness"].default_value = 0.62
    links.new(tex.outputs["Object"], noi.inputs["Vector"])

    # Combine Voronoi edge seams with rock strata noise
    ramp_v = nodes.new("ShaderNodeValToRGB")
    ramp_v.color_ramp.elements[0].position = 0.0
    ramp_v.color_ramp.elements[0].color = (0.0, 0.0, 0.0, 1.0)
    ramp_v.color_ramp.elements[1].position = 0.14
    ramp_v.color_ramp.elements[1].color = (1.0, 1.0, 1.0, 1.0)
    links.new(vor.outputs["Distance"], ramp_v.inputs["Fac"])

    mul_tex = nodes.new("ShaderNodeMath")
    mul_tex.operation = "MULTIPLY"
    links.new(noi.outputs["Fac"], mul_tex.inputs[0])
    links.new(ramp_v.outputs["Color"], mul_tex.inputs[1])

    # Industrial burnt-iron color ramp
    ramp_iron = nodes.new("ShaderNodeValToRGB")
    ramp_iron.color_ramp.elements[0].position = 0.05
    ramp_iron.color_ramp.elements[0].color = rgba("iron_dark")
    ramp_iron.color_ramp.elements[1].position = 0.85
    ramp_iron.color_ramp.elements[1].color = rgba("iron_light")
    mid_i = ramp_iron.color_ramp.elements.new(0.45)
    mid_i.color = rgba("iron_mid")
    links.new(mul_tex.outputs["Value"], ramp_iron.inputs["Fac"])

    # Data-storm wet-slate color ramp
    ramp_slate = nodes.new("ShaderNodeValToRGB")
    ramp_slate.color_ramp.elements[0].position = 0.05
    ramp_slate.color_ramp.elements[0].color = rgba("slate_dark")
    ramp_slate.color_ramp.elements[1].position = 0.85
    ramp_slate.color_ramp.elements[1].color = rgba("slate_light")
    mid_s = ramp_slate.color_ramp.elements.new(0.45)
    mid_s.color = rgba("slate_mid")
    links.new(mul_tex.outputs["Value"], ramp_slate.inputs["Fac"])

    # Blend iron -> slate across X
    mix_biome = nodes.new("ShaderNodeMix")
    mix_biome.data_type = "RGBA"
    links.new(map_r.outputs["Result"], mix_biome.inputs["Factor"])
    links.new(ramp_iron.outputs["Color"], mix_biome.inputs["A"])
    links.new(ramp_slate.outputs["Color"], mix_biome.inputs["B"])

    links.new(mix_biome.outputs["Result"], emit.inputs["Color"])
    links.new(emit.outputs["Emission"], out.inputs["Surface"])
    return mat


def make_biome_blend_emission(name, color_a, color_b, strength=2.5):
    """Emission material that blends smoothly from color_a (industrial) to color_b (data storm) along X."""
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()

    out = nodes.new("ShaderNodeOutputMaterial")
    emit = nodes.new("ShaderNodeEmission")
    emit.inputs["Strength"].default_value = strength

    tex = nodes.new("ShaderNodeTexCoord")
    sep = nodes.new("ShaderNodeSeparateXYZ")
    links.new(tex.outputs["Object"], sep.inputs["Vector"])

    cfg = STYLE["track"]
    x0 = log_to_world_x(cfg["storm_blend_start_log"])
    x1 = log_to_world_x(cfg["storm_blend_end_log"])
    map_r = nodes.new("ShaderNodeMapRange")
    map_r.clamp = True
    map_r.interpolation_type = "SMOOTHSTEP"
    map_r.inputs["From Min"].default_value = x0
    map_r.inputs["From Max"].default_value = x1
    map_r.inputs["To Min"].default_value = 0.0
    map_r.inputs["To Max"].default_value = 1.0
    links.new(sep.outputs["X"], map_r.inputs["Value"])

    mix = nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.inputs["A"].default_value = color_a
    mix.inputs["B"].default_value = color_b
    links.new(map_r.outputs["Result"], mix.inputs["Factor"])
    links.new(mix.outputs["Result"], emit.inputs["Color"])
    links.new(emit.outputs["Emission"], out.inputs["Surface"])
    return mat


def closed(poly):
    return list(poly) + [poly[0]]


def circle(cx, cz, radius, count=36, xradius=None, start=0.0, end=math.tau):
    xr = xradius if xradius is not None else radius
    return [
        (cx + math.cos(start + (end - start) * i / max(1, count - 1)) * xr,
         cz + math.sin(start + (end - start) * i / max(1, count - 1)) * radius)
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


def quad_strip_mesh(name, top_pts, bot_pts, material, y=0.0):
    """Build a quad-strip mesh between two equal-length (x, z) polylines."""
    n = len(top_pts)
    verts = [(x, y, z) for x, z in top_pts] + [(x, y, z) for x, z in bot_pts]
    faces = [(i, i + 1, n + i + 1, n + i) for i in range(n - 1)]
    mesh = bpy.data.meshes.new(name + "_mesh")
    mesh.from_pydata(verts, [], faces)
    mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def wire(name, polylines, material, radius=0.024, y=-0.10):
    curve = bpy.data.curves.new(name + "_curve", "CURVE")
    curve.dimensions = "3D"
    curve.resolution_u = 1
    curve.bevel_depth = radius
    curve.bevel_resolution = STYLE["materials"]["bevel_resolution"]
    for poly in polylines:
        if len(poly) < 2:
            continue
        spline = curve.splines.new("POLY")
        spline.points.add(len(poly) - 1)
        for point, (x, z) in zip(spline.points, poly):
            point.co = (x, y, z, 1.0)
    curve.materials.append(material)
    obj = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(obj)
    return obj


def setup_ortho_camera(cx, cz, world_w, res_x, res_y):
    scene = bpy.context.scene
    if scene.camera is None:
        data = bpy.data.cameras.new("ortho_cam")
        cam = bpy.data.objects.new("ortho_cam", data)
        bpy.context.collection.objects.link(cam)
        scene.camera = cam
    else:
        cam = scene.camera
        data = cam.data
    data.type = "ORTHO"
    data.sensor_fit = "HORIZONTAL"
    data.ortho_scale = world_w
    data.clip_start = 0.01
    data.clip_end = 100.0
    cam.location = (cx, -STYLE["camera"]["distance"], cz)
    direction = Vector((cx, 0.0, cz)) - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.render.resolution_x = int(res_x)
    scene.render.resolution_y = int(res_y)
    scene.render.resolution_percentage = 100
    return cam


def configure_render_base(transparent=True, samples=4, use_glare=True):
    scene = bpy.context.scene
    scene.render.engine = STYLE["render"]["engine"]
    scene.eevee.taa_render_samples = min(8, samples)
    if hasattr(scene.eevee, "use_raytracing"):
        scene.eevee.use_raytracing = False
    if hasattr(scene.eevee, "use_shadows"):
        scene.eevee.use_shadows = False
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    scene.render.film_transparent = transparent
    try:
        scene.view_settings.view_transform = STYLE["shading"]["view_transform"]
        scene.view_settings.look = STYLE["shading"]["look"]
        scene.view_settings.exposure = STYLE["shading"]["exposure"]
    except (TypeError, ValueError):
        pass
    scene.use_nodes = False
    if use_glare:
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


def read_image_array(path):
    """Load PNG into float32 (H, W, 4) array, bottom-to-top (Blender image convention)."""
    img = bpy.data.images.load(path, check_existing=False)
    arr = np.empty(len(img.pixels), dtype=np.float32)
    img.pixels.foreach_get(arr)
    arr = arr.reshape((img.size[1], img.size[0], 4)).copy()
    bpy.data.images.remove(img)
    return arr


def write_image_array(path, arr):
    """Write float32 (H, W, 4) bottom-to-top array to 8-bit RGBA PNG."""
    os.makedirs(os.path.dirname(path), exist_ok=True)
    arr = np.clip(arr, 0.0, 1.0).astype(np.float32)
    h, w = arr.shape[0], arr.shape[1]
    img = bpy.data.images.new(os.path.basename(path), width=w, height=h, alpha=True)
    img.pixels.foreach_set(arr.reshape(-1))
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


def out_path(seg_id, filename):
    return os.path.join(OUT_ROOT, seg_id, filename + ".png")


def build_terrain_strip(track_data):
    """Build one continuous s03-s06 terrain scene, render in seamless tiles, slice into 4 chunks."""
    reset_scene()
    rng = random.Random(STYLE["seed"])
    cfg = STYLE["track"]
    tmat = STYLE["terrain_materials"]
    scale = cfg["scale"]
    px_u = cfg["px_per_unit"]
    bleed_u = cfg["bleed_art_px"] / px_u
    bevel_u = tmat["bevel_width_px"] / px_u
    sub_inset_u = tmat["sub_inset_px"] / px_u

    ceil_pts, floor_pts = build_continuous_polylines(track_data)

    # Dimensions of the full continuous strip
    n_segs = len(cfg["terrain_segments"])
    step_art = int(round(cfg["logical_width"] * scale))         # 3072
    chunk_w = int(round((cfg["logical_width"] + 2 * cfg["overlap_logical"]) * scale))  # 3264
    total_w = (n_segs - 1) * step_art + chunk_w                 # 12480
    total_h = int(round(cfg["logical_height"] * scale))         # 1080

    # Materials (TRK-NEON: near-black indigo rock, magenta ceiling rim, cyan floor rim)
    mat_bg = make_biome_rock_material("terrain_bg_rock", shade_mul=0.55, noise_scale=0.35, voronoi_scale=0.65)
    mat_rock = make_biome_rock_material("terrain_main_rock", shade_mul=0.95, noise_scale=0.65, voronoi_scale=1.25)
    mat_plate = make_biome_rock_material("terrain_armor_plate", shade_mul=0.80, noise_scale=1.10, voronoi_scale=2.40)
    mat_ceil_bevel = emission_material("terrain_ceil_bevel", rgba("ceil_glow_bevel"), strength=1.35)
    mat_floor_bevel = emission_material("terrain_floor_bevel", rgba("floor_glow_bevel"), strength=1.35)
    mat_ceil_edge = emission_material("terrain_ceil_edge", rgba("neon_magenta"), strength=tmat["edge_strength"])
    mat_floor_edge = emission_material("terrain_floor_edge", rgba("neon_cyan"), strength=tmat["edge_strength"])
    mat_ceil_sub = emission_material("terrain_ceil_sub", rgba("neon_magenta"), strength=tmat["sub_strength"])
    mat_floor_sub = emission_material("terrain_floor_sub", rgba("neon_cyan"), strength=tmat["sub_strength"])
    mat_sub = make_biome_blend_emission(
        "terrain_sub_glow", rgba("neon_violet"), rgba("storm_cyan"), strength=1.25)
    mat_vent = make_biome_blend_emission(
        "terrain_vent_glow", rgba("neon_magenta"), rgba("storm_cyan"), strength=tmat["vent_strength"])
    mat_coolant = emission_material("terrain_coolant", rgba("coolant_cyan"), strength=3.6)
    mat_dark_seam = emission_material("terrain_dark_seam", rgba("void_bg"), strength=0.35)

    # 1. Full opaque rock backing across the entire strip (ensures 100% opaque PNGs everywhere)
    x_min_w = -4.0
    x_max_w = total_w / px_u + 4.0
    plate("terrain_backing", rect(x_min_w, x_max_w, -6.0, 6.0), mat_bg, y=0.80)

    # 2. Sample dense continuous X grid for ceiling and floor bands (every 32 logical px = 48 art px)
    x_samples_log = []
    # Include all polyline vertices plus regular grid points
    grid_log = [float(x) for x in range(-192, int(n_segs * cfg["logical_width"]) + 224, 32)]
    all_x = sorted(set(grid_log + [p[0] for p in ceil_pts] + [p[0] for p in floor_pts]))
    x_samples_log = [x for x in all_x if -192.0 <= x <= n_segs * cfg["logical_width"] + 192.0]

    ceil_edge_w = []
    ceil_bleed_w = []
    ceil_bevel_w = []
    ceil_sub_w = []
    ceil_top_w = []

    floor_edge_w = []
    floor_bleed_w = []
    floor_bevel_w = []
    floor_sub_w = []
    floor_bot_w = []

    for x_log in x_samples_log:
        wx = log_to_world_x(x_log)
        cy = sample_polyline(ceil_pts, x_log)
        fy = sample_polyline(floor_pts, x_log)
        cz = log_to_world_z(cy)
        fz = log_to_world_z(fy)

        # Ceiling: extends 24 art px downward past collision edge (toward -Z)
        ceil_edge_w.append((wx, cz))
        ceil_bleed_w.append((wx, cz - bleed_u))
        ceil_bevel_w.append((wx, cz + bevel_u))
        ceil_sub_w.append((wx, cz + sub_inset_u))
        ceil_top_w.append((wx, 5.90))

        # Floor: extends 24 art px upward past collision edge (toward +Z)
        floor_edge_w.append((wx, fz))
        floor_bleed_w.append((wx, fz + bleed_u))
        floor_bevel_w.append((wx, fz - bevel_u))
        floor_sub_w.append((wx, fz - sub_inset_u))
        floor_bot_w.append((wx, -5.90))

    # Main rock bodies (painted 24 art px past collision edge)
    quad_strip_mesh("ceil_rock_mass", ceil_top_w, ceil_bleed_w, mat_rock, y=0.35)
    quad_strip_mesh("floor_rock_mass", floor_bleed_w, floor_bot_w, mat_rock, y=0.35)

    # Soft neon glow bands ~16 px into the rock (magenta ceiling, cyan floor)
    quad_strip_mesh("ceil_bevel_band", ceil_bevel_w, ceil_edge_w, mat_ceil_bevel, y=0.18)
    quad_strip_mesh("floor_bevel_band", floor_edge_w, floor_bevel_w, mat_floor_bevel, y=0.18)

    # 3. Embedded architectural rock/industrial detail (armor plates, trusses, conduits, vents)
    truss_lines = []
    seam_lines = []
    vent_lines = []
    coolant_lines = []
    ceil_stud_lines = []
    floor_stud_lines = []

    bay_step_log = 96.0
    x_cur = -64.0
    bay_idx = 0
    while x_cur < n_segs * cfg["logical_width"] + 64.0:
        x_next = x_cur + bay_step_log
        x_mid = 0.5 * (x_cur + x_next)
        wx0 = log_to_world_x(x_cur)
        wx1 = log_to_world_x(x_next)
        wxm = log_to_world_x(x_mid)

        # Ceiling interior details where ceiling thickness is enough
        cy0 = sample_polyline(ceil_pts, x_cur)
        cy1 = sample_polyline(ceil_pts, x_next)
        cym = sample_polyline(ceil_pts, x_mid)
        if min(cy0, cy1) >= 48.0:
            cz0 = log_to_world_z(cy0)
            cz1 = log_to_world_z(cy1)
            cz_in = max(cz0, cz1) + 0.30
            cz_hi = min(5.50, cz_in + 0.85 + rng.uniform(0.0, 0.35))
            if cz_hi - cz_in > 0.25:
                pad = 0.08
                panel = rect(wx0 + pad, wx1 - pad, cz_in, cz_hi)
                plate(f"ceil_panel_{bay_idx}", panel, mat_plate, y=0.22)
                seam_lines.append(closed(panel))
                # Diagonal industrial rib or vertical strut
                if bay_idx % 2 == 0:
                    truss_lines.append([(wx0 + pad, cz_in), (wx1 - pad, cz_hi)])
                    truss_lines.append([(wx1 - pad, cz_in), (wx0 + pad, cz_hi)])
                else:
                    truss_lines.append([(wxm, cz_in), (wxm, cz_hi)])
                # Recessed glowing slit or coolant pipe
                if bay_idx % 3 == 0:
                    sz = 0.5 * (cz_in + cz_hi)
                    if cfg["coolant_start_log"] <= x_mid <= cfg["coolant_end_log"]:
                        coolant_lines.append([(wx0 + 0.16, sz), (wx1 - 0.16, sz)])
                    else:
                        vent_lines.append([(wx0 + 0.22, sz), (wx1 - 0.22, sz)])

        # Floor interior details where floor thickness is enough
        fy0 = sample_polyline(floor_pts, x_cur)
        fy1 = sample_polyline(floor_pts, x_next)
        fym = sample_polyline(floor_pts, x_mid)
        if max(fy0, fy1) <= 672.0:
            fz0 = log_to_world_z(fy0)
            fz1 = log_to_world_z(fy1)
            fz_in = min(fz0, fz1) - 0.30
            fz_lo = max(-5.50, fz_in - 0.85 - rng.uniform(0.0, 0.35))
            if fz_in - fz_lo > 0.25:
                pad = 0.08
                panel = rect(wx0 + pad, wx1 - pad, fz_lo, fz_in)
                plate(f"floor_panel_{bay_idx}", panel, mat_plate, y=0.22)
                seam_lines.append(closed(panel))
                if bay_idx % 2 == 1:
                    truss_lines.append([(wx0 + pad, fz_lo), (wx1 - pad, fz_in)])
                    truss_lines.append([(wx1 - pad, fz_lo), (wx0 + pad, fz_in)])
                else:
                    truss_lines.append([(wxm, fz_lo), (wxm, fz_in)])
                if bay_idx % 3 == 1:
                    sz = 0.5 * (fz_lo + fz_in)
                    if cfg["coolant_start_log"] <= x_mid <= cfg["coolant_end_log"]:
                        coolant_lines.append([(wx0 + 0.16, sz), (wx1 - 0.16, sz)])
                    else:
                        vent_lines.append([(wx0 + 0.22, sz), (wx1 - 0.22, sz)])

        # Sparse glowing circuit ticks along the ceiling (magenta) and floor (cyan) edge bands
        if cym > 12.0:
            czm = log_to_world_z(cym)
            ceil_stud_lines.append([(wxm - 0.08, czm + 0.08), (wxm + 0.08, czm + 0.08)])
            if bay_idx % 2 == 0:
                ceil_stud_lines.append([(wxm, czm + 0.06), (wxm, czm + 0.24)])
        if fym < 708.0:
            fzm = log_to_world_z(fym)
            floor_stud_lines.append([(wxm - 0.08, fzm - 0.08), (wxm + 0.08, fzm - 0.08)])
            if bay_idx % 2 == 1:
                floor_stud_lines.append([(wxm, fzm - 0.06), (wxm, fzm - 0.24)])

        x_cur = x_next
        bay_idx += 1

    wire("terrain_seams", seam_lines, mat_dark_seam, radius=0.015, y=0.14)
    wire("terrain_trusses", truss_lines, mat_sub, radius=tmat["detail_wire_radius"], y=0.06)
    if vent_lines:
        wire("terrain_vents", vent_lines, mat_vent, radius=0.020, y=0.02)
    if coolant_lines:
        wire("terrain_coolant_pipes", coolant_lines, mat_coolant, radius=0.022, y=0.02)
    if ceil_stud_lines:
        wire("terrain_ceil_studs", ceil_stud_lines, mat_ceil_edge, radius=0.020, y=-0.04)
    if floor_stud_lines:
        wire("terrain_floor_studs", floor_stud_lines, mat_floor_edge, radius=0.020, y=-0.04)

    # 4. Crisp glowing collision edge polylines (magenta ceiling, cyan floor) + recessed sub-lines
    wire("ceil_edge_wire", [ceil_edge_w], mat_ceil_edge, radius=tmat["edge_wire_radius"], y=-0.08)
    wire("floor_edge_wire", [floor_edge_w], mat_floor_edge, radius=tmat["edge_wire_radius"], y=-0.08)
    wire("ceil_sub_wire", [ceil_sub_w], mat_ceil_sub, radius=tmat["sub_wire_radius"], y=-0.02)
    wire("floor_sub_wire", [floor_sub_w], mat_floor_sub, radius=tmat["sub_wire_radius"], y=-0.02)

    # 5. Render the continuous strip in 4 seamless tiles with bleed, assemble into one 12480x1080 array
    configure_render_base(transparent=False, samples=2, use_glare=True)
    tile_bleed = cfg["tile_bleed_px"]
    n_tiles = 4
    tile_content_w = total_w // n_tiles  # 3120
    assert tile_content_w * n_tiles == total_w, "total_w must divide evenly by n_tiles"

    full_strip = np.zeros((total_h, total_w, 4), dtype=np.float32)
    tmp_tile_path = os.path.join(OUT_ROOT, "_build_terrain", "_tmp_terrain_tile.png")
    os.makedirs(os.path.dirname(tmp_tile_path), exist_ok=True)

    for t in range(n_tiles):
        x0 = t * tile_content_w
        x1 = x0 + tile_content_w
        rx0 = x0 - tile_bleed
        rx1 = x1 + tile_bleed
        rw = rx1 - rx0
        cx_w = 0.5 * (rx0 + rx1) / px_u
        setup_ortho_camera(cx_w, 0.0, rw / px_u, rw, total_h)
        bpy.context.scene.render.filepath = tmp_tile_path
        print(f"[trk_terrain] rendering terrain tile {t + 1}/{n_tiles} (art x {x0}..{x1})", flush=True)
        bpy.ops.render.render(write_still=True)
        arr = read_image_array(tmp_tile_path)
        full_strip[:, x0:x1, :] = arr[:, tile_bleed:tile_bleed + tile_content_w, :]

    if os.path.exists(tmp_tile_path):
        os.remove(tmp_tile_path)

    # Guarantee 100% opaque alpha for terrain textures
    full_strip[..., 3] = 1.0

    # 6. Slice into the 4 segment chunks (192 px overlaps are pixel-identical by construction)
    for k, seg_id in enumerate(cfg["terrain_segments"]):
        sx0 = k * step_art
        sx1 = sx0 + chunk_w
        chunk = full_strip[:, sx0:sx1, :]
        dst = out_path(seg_id, "terrain")
        write_image_array(dst, chunk)
        print(f"[trk_terrain] wrote {seg_id}/terrain.png ({chunk.shape[1]}x{chunk.shape[0]})", flush=True)


# ---------------------------------------------------------------------------
# Set piece builders (transparent background, 1.5x SetPieceDef.size)
# ---------------------------------------------------------------------------

def render_set_piece(seg_id, piece_id, size_px, build_fn):
    reset_scene()
    w_px, h_px = size_px
    px_u = STYLE["track"]["px_per_unit"]
    w_u = w_px / px_u
    h_u = h_px / px_u
    build_fn(w_u, h_u)
    configure_render_base(transparent=True, samples=STYLE["set_piece_render"]["samples"], use_glare=True)
    setup_ortho_camera(0.0, 0.0, w_u, w_px, h_px)
    dst = out_path(seg_id, piece_id)
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    bpy.context.scene.render.filepath = dst
    print(f"[trk_terrain] rendering {seg_id}/{piece_id}.png ({w_px}x{h_px})", flush=True)
    bpy.ops.render.render(write_still=True)


def build_billboard(w, h):
    """s01_neon_gate/billboard.png (360x144): Holo billboard over the neon gate."""
    sp = STYLE["set_piece_render"]
    m_hull = alpha_emission_material("bb_hull", rgba("hull"), 0.86, 0.55)
    m_screen = alpha_emission_material("bb_screen", (0.04, 0.02, 0.14, 1.0), 0.72, 0.85)
    m_cyan = emission_material("bb_cyan", rgba("cyan"), sp["edge_strength"])
    m_mag = emission_material("bb_mag", rgba("magenta"), sp["accent_strength"])
    m_vio = emission_material("bb_vio", rgba("violet"), sp["dim_strength"] * 1.6)
    m_org = emission_material("bb_org", rgba("orange"), sp["edge_strength"] * 0.85)

    hw, hh = w * 0.42, h * 0.36
    # Mounting brackets on top
    for sx in (-1.0, 1.0):
        bx = sx * hw * 0.68
        strut = rect(bx - 0.09, bx + 0.09, hh * 0.88, h * 0.44)
        plate(f"bb_strut_{sx}", strut, m_hull, y=0.14)
        wire(f"bb_strut_w_{sx}", [closed(strut)], m_vio, sp["thin_radius"], y=-0.02)

    # Outer beveled billboard frame
    cham = 0.12
    outer = [
        (-hw + cham, -hh), (hw - cham, -hh), (hw, -hh + cham), (hw, hh - cham),
        (hw - cham, hh), (-hw + cham, hh), (-hw, hh - cham), (-hw, -hh + cham),
    ]
    inner = rect(-hw + 0.13, hw - 0.13, -hh + 0.11, hh - 0.11)
    plate("bb_backing", outer, m_hull, y=0.12)
    plate("bb_screen_fill", inner, m_screen, y=0.06)

    wire("bb_outer_wire", [closed(outer)], m_cyan, sp["wire_radius"], y=-0.06)
    wire("bb_inner_wire", [closed(inner)], m_mag, sp["thin_radius"], y=-0.04)

    # Stylized synthwave holo graphics inside the billboard
    # Left emblem: neon chevron / capsule drive wing
    chevrons = []
    for k in range(3):
        dx = -hw * 0.62 + k * 0.22
        chevrons.append([(dx - 0.10, -0.22), (dx + 0.06, 0.0), (dx - 0.10, 0.22)])
    wire("bb_chevrons", chevrons, m_cyan, sp["wire_radius"] * 0.82, y=-0.08)

    # Center-right geometric holo wave & scan bars
    wave = []
    for i in range(25):
        t = i / 24.0
        x = -0.15 + t * (hw * 0.88)
        z = 0.06 + 0.14 * math.sin(t * math.tau * 2.0)
        wave.append((x, z))
    wire("bb_wave", [wave], m_mag, sp["thin_radius"] * 1.15, y=-0.08)

    bars = []
    for row in range(3):
        bz = -0.24 + row * 0.11
        bx1 = hw * (0.72 - row * 0.12)
        bars.append([(-0.15, bz), (bx1, bz)])
    wire("bb_bars", bars, m_org, sp["thin_radius"] * 0.9, y=-0.06)

    # Side antenna stubs
    antennas = [
        [(-hw, 0.0), (-hw - 0.16, 0.0), (-hw - 0.20, 0.16)],
        [(hw, 0.0), (hw + 0.16, 0.0), (hw + 0.20, 0.16)],
    ]
    wire("bb_antennas", antennas, m_vio, sp["thin_radius"], y=-0.04)


def build_holo_tower(w, h):
    """s02_neon_boulevard/holo_tower.png (180x300): Rooftop holo tower."""
    sp = STYLE["set_piece_render"]
    m_hull = alpha_emission_material("ht_hull", rgba("hull"), 0.90, 0.50)
    m_cyan = emission_material("ht_cyan", rgba("cyan"), sp["edge_strength"])
    m_mag = emission_material("ht_mag", rgba("magenta"), sp["accent_strength"])
    m_vio = emission_material("ht_vio", rgba("violet"), sp["edge_strength"] * 0.78)
    m_wht = emission_material("ht_wht", rgba("white"), sp["edge_strength"] * 0.90)

    zb = -h * 0.44
    zt = h * 0.43
    # Stepped base plinth
    base = [(-w * 0.36, zb), (w * 0.36, zb), (w * 0.26, zb + 0.52), (-w * 0.26, zb + 0.52)]
    shaft = [(-w * 0.18, zb + 0.52), (w * 0.18, zb + 0.52), (w * 0.09, zt - 0.48), (-w * 0.09, zt - 0.48)]
    plate("ht_base", base, m_hull, y=0.14)
    plate("ht_shaft", shaft, m_hull, y=0.12)

    # Structural outlines + cross bracing
    struct_lines = [closed(base), closed(shaft)]
    z_s0 = zb + 0.52
    z_s1 = zt - 0.48
    n_bays = 5
    for i in range(n_bays):
        t0 = i / n_bays
        t1 = (i + 1) / n_bays
        za = z_s0 + (z_s1 - z_s0) * t0
        zbb = z_s0 + (z_s1 - z_s0) * t1
        wa = w * (0.18 * (1 - t0) + 0.09 * t0)
        wb = w * (0.18 * (1 - t1) + 0.09 * t1)
        struct_lines.append([(-wa, za), (wb, zbb)])
        struct_lines.append([(wa, za), (-wb, zbb)])
        struct_lines.append([(-wa, za), (wa, za)])
    wire("ht_struct", struct_lines, m_vio, sp["thin_radius"] * 1.15, y=-0.04)

    # Glowing central energy core column
    wire("ht_core", [[(0.0, zb + 0.20), (0.0, zt)]], m_cyan, sp["wire_radius"] * 0.90, y=-0.06)

    # Stacked holographic projector rings around upper half
    rings_c = []
    rings_m = []
    for k, (rz, rx, ry) in enumerate(((0.30, w * 0.34, 0.08), (0.64, w * 0.28, 0.07), (0.95, w * 0.21, 0.06))):
        ring = circle(0.0, rz, ry, 28, xradius=rx)
        (rings_m if k % 2 else rings_c).append(closed(ring))
    wire("ht_rings_c", rings_c, m_cyan, sp["wire_radius"] * 0.78, y=-0.08)
    wire("ht_rings_m", rings_m, m_mag, sp["wire_radius"] * 0.85, y=-0.09)

    # Spire tip beacon
    plate("ht_beacon", circle(0.0, zt, 0.075, 16), m_wht, y=-0.08)
    wire("ht_beacon_ring", [closed(circle(0.0, zt, 0.13, 20))], m_mag, sp["thin_radius"], y=-0.09)


def build_vent_turret(w, h):
    """s04_foundry_stacks/vent_turret.png (144x60): Dark neon-trimmed floor vent housing (no turret)."""
    sp = STYLE["set_piece_render"]
    m_body = emission_material("vt_body", rgba("iron_mid"), 0.85)
    m_dark = emission_material("vt_dark", rgba("void_bg"), 0.75)
    m_cheek = emission_material("vt_cheek", rgba("iron_bevel"), 0.90)
    m_cyan = emission_material("vt_cyan", rgba("neon_cyan"), sp["edge_strength"])
    m_mag = emission_material("vt_mag", rgba("neon_magenta"), sp["accent_strength"] * 0.90)
    m_amb = emission_material("vt_amb", rgba("furnace_orange"), sp["edge_strength"])

    hw, hh = w * 0.43, h * 0.38
    # Trapezoidal dark indigo armored housing base
    housing = [(-hw, -hh), (hw, -hh), (hw * 0.78, hh), (-hw * 0.78, hh)]
    plate("vt_housing", housing, m_body, y=0.14)

    # Recessed dark vent bay opening at top center (where the turret pops out)
    bay = [(-hw * 0.44, -hh * 0.25), (hw * 0.44, -hh * 0.25), (hw * 0.38, hh * 0.96), (-hw * 0.38, hh * 0.96)]
    plate("vt_bay", bay, m_dark, y=0.06)

    # Dark armored side cheek plates
    for sx in (-1.0, 1.0):
        cheek = [
            (sx * hw * 0.46, -hh * 0.80), (sx * hw * 0.86, -hh * 0.80),
            (sx * hw * 0.72, hh * 0.75), (sx * hw * 0.42, hh * 0.75),
        ]
        plate(f"vt_cheek_{sx}", cheek, m_cheek, y=0.08)

    # Glowing cyan louver slats inside the vent opening
    louvers = []
    for k in range(3):
        lz = -hh * 0.05 + k * (hh * 0.30)
        louvers.append([(-hw * 0.34, lz), (hw * 0.34, lz)])
    wire("vt_louvers", louvers, m_cyan, sp["thin_radius"] * 0.95, y=-0.02)

    # Outer cyan/magenta neon rim & amber warning slits
    wire("vt_outline", [closed(housing)], m_mag, sp["thin_radius"] * 1.25, y=-0.06)
    slits = [
        [(-hw * 0.76, -hh * 0.15), (-hw * 0.52, -hh * 0.15)],
        [(hw * 0.52, -hh * 0.15), (hw * 0.76, -hh * 0.15)],
    ]
    wire("vt_slits", slits, m_amb, sp["wire_radius"] * 0.75, y=-0.08)


def build_stack_light(w, h):
    """s04_foundry_stacks/stack_light.png (120x90): Dark neon-trimmed smokestack crown."""
    sp = STYLE["set_piece_render"]
    m_body = emission_material("sl_body", rgba("iron_mid"), 0.85)
    m_dark = emission_material("sl_dark", rgba("void_bg"), 0.75)
    m_crown = emission_material("sl_crown", rgba("iron_bevel"), 0.90)
    m_cyan = emission_material("sl_cyan", rgba("neon_cyan"), sp["edge_strength"])
    m_mag = emission_material("sl_mag", rgba("neon_magenta"), sp["accent_strength"] * 0.90)
    m_amb = emission_material("sl_amb", rgba("furnace_orange"), sp["accent_strength"] * 0.95)

    hw, hh = w * 0.38, h * 0.40
    # Lower stack body + flared crown collar
    body = [(-hw * 0.76, -hh), (hw * 0.76, -hh), (hw * 0.70, hh * 0.25), (-hw * 0.70, hh * 0.25)]
    crown = [(-hw, hh * 0.20), (hw, hh * 0.20), (hw * 0.86, hh * 0.72), (-hw * 0.86, hh * 0.72)]
    grate = rect(-hw * 0.62, hw * 0.62, hh * 0.34, hh * 0.62)

    plate("sl_body", body, m_body, y=0.14)
    plate("sl_crown", crown, m_crown, y=0.10)
    plate("sl_grate", grate, m_dark, y=0.05)

    # Vertical cyan neon cooling ribs on the dark stack body
    fins = []
    for k in (-2, -1, 0, 1, 2):
        fx = k * (hw * 0.28)
        fins.append([(fx, -hh * 0.92), (fx, hh * 0.18)])
    wire("sl_fins", fins, m_cyan, sp["thin_radius"] * 0.85, y=-0.02)

    # Glowing amber furnace exhaust slits inside dark crown grate
    slits = []
    for k in (-1, 0, 1):
        sx = k * (hw * 0.32)
        slits.append([(sx - 0.06, hh * 0.48), (sx + 0.06, hh * 0.48)])
    wire("sl_furnace_slits", slits, m_amb, sp["wire_radius"] * 0.90, y=-0.06)
    wire("sl_crown_rim", [closed(crown), closed(body)], m_mag, sp["thin_radius"] * 1.15, y=-0.04)

    # Twin glowing magenta/amber aviation warning beacons on top corners
    for sx in (-1.0, 1.0):
        bx = sx * hw * 0.78
        wire(f"sl_post_{sx}", [[(bx, hh * 0.70), (bx, hh * 0.92)]], m_cyan, sp["thin_radius"], y=-0.04)
        plate(f"sl_beacon_{sx}", circle(bx, hh * 0.94, 0.055, 16), m_mag, y=-0.08)


def build_coolant_valve(w, h):
    """s05_coolant_trench/coolant_valve.png (225x72): Dark neon-trimmed ceiling coolant valve."""
    sp = STYLE["set_piece_render"]
    m_body = emission_material("cv_body", rgba("iron_mid"), 0.85)
    m_dark = emission_material("cv_dark", rgba("void_bg"), 0.75)
    m_flange = emission_material("cv_flange", rgba("iron_bevel"), 0.90)
    m_cyan = emission_material("cv_cyan", rgba("coolant_cyan"), sp["accent_strength"] * 0.90)
    m_mag = emission_material("cv_mag", rgba("neon_magenta"), sp["edge_strength"] * 0.95)

    hw, hh = w * 0.44, h * 0.38
    # Upper ceiling mount bar
    mount = rect(-hw * 0.92, hw * 0.92, hh * 0.45, hh)
    # Main horizontal pressure drum
    drum = rect(-hw * 0.72, hw * 0.72, -hh * 0.48, hh * 0.48)
    # Side pipe flanges
    flange_l = rect(-hw, -hw * 0.72, -hh * 0.32, hh * 0.32)
    flange_r = rect(hw * 0.72, hw, -hh * 0.32, hh * 0.32)
    # Lower nozzle housing
    nozzle = [(-hw * 0.26, -hh * 0.48), (hw * 0.26, -hh * 0.48), (hw * 0.16, -hh), (-hw * 0.16, -hh)]

    plate("cv_mount", mount, m_dark, y=0.16)
    plate("cv_drum", drum, m_body, y=0.12)
    plate("cv_flange_l", flange_l, m_flange, y=0.10)
    plate("cv_flange_r", flange_r, m_flange, y=0.10)
    plate("cv_nozzle", nozzle, m_flange, y=0.08)

    # Glowing electric cyan coolant sight-glass bar across center of drum
    sight = rect(-hw * 0.42, hw * 0.42, -hh * 0.14, hh * 0.14)
    plate("cv_sight", sight, m_cyan, y=-0.02)

    # Hot magenta spoked valve wheel on the center
    wheel_r = hh * 0.56
    wheel_lines = [closed(circle(0.0, 0.0, wheel_r, 24))]
    for a in (0.0, math.pi * 0.5, math.pi * 0.25, math.pi * 0.75):
        c, s = math.cos(a) * wheel_r, math.sin(a) * wheel_r
        wheel_lines.append([(-c, -s), (c, s)])
    wire("cv_wheel", wheel_lines, m_mag, sp["thin_radius"] * 1.15, y=-0.06)

    # Outline & glowing cyan coolant edge accents
    wire("cv_outlines", [closed(drum), closed(flange_l), closed(flange_r), closed(nozzle)],
         m_cyan, sp["thin_radius"] * 1.05, y=-0.05)


def build_storm_pylon(w, h):
    """s06_storm_front/storm_pylon.png (135x225): Broken data pylon."""
    sp = STYLE["set_piece_render"]
    m_slate = emission_material("sp_slate", rgba("slate_mid"), 1.05)
    m_dark = emission_material("sp_dark", rgba("slate_dark"), 0.85)
    m_bevel = emission_material("sp_bevel", rgba("slate_bevel"), 1.25)
    m_green = emission_material("sp_green", rgba("data_green"), sp["accent_strength"] * 0.92)
    m_cyan = emission_material("sp_cyan", rgba("storm_cyan"), sp["edge_strength"])

    hw, hh = w * 0.36, h * 0.44
    # Lower intact pylon body (fractured near z = +0.18)
    lower = [
        (-hw * 0.82, -hh), (hw * 0.82, -hh),
        (hw * 0.42, 0.12), (hw * 0.10, 0.24), (-hw * 0.15, 0.06), (-hw * 0.46, 0.22),
    ]
    # Upper broken-off crown, tilted slightly to the right
    upper = [
        (-hw * 0.32, 0.46), (-hw * 0.02, 0.34), (hw * 0.28, 0.48), (hw * 0.46, 0.36),
        (hw * 0.22, hh * 0.96), (-hw * 0.08, hh),
    ]
    plate("sp_lower", lower, m_slate, y=0.14)
    plate("sp_upper", upper, m_bevel, y=0.12)

    # Dark inner lattice core
    core = [(-hw * 0.28, -hh * 0.85), (hw * 0.28, -hh * 0.85), (hw * 0.14, 0.04), (-hw * 0.14, 0.04)]
    plate("sp_core", core, m_dark, y=0.08)

    # Structural outlines + diagonal trusses
    truss = [closed(lower), closed(upper)]
    for i in range(4):
        za = -hh * 0.82 + i * 0.24
        zb = za + 0.22
        wa = hw * (0.58 - i * 0.07)
        wb = hw * (0.51 - i * 0.07)
        truss.append([(-wa, za), (wb, zb)])
        truss.append([(wa, za), (-wb, zb)])
    wire("sp_truss", truss, m_cyan, sp["thin_radius"] * 1.05, y=-0.04)

    # Arcing data-green lightning filaments across the fracture gap
    arcs = [
        [(-hw * 0.36, 0.20), (-hw * 0.18, 0.30), (-hw * 0.28, 0.38), (-hw * 0.14, 0.44)],
        [(hw * 0.06, 0.22), (hw * 0.18, 0.30), (hw * 0.04, 0.36), (hw * 0.22, 0.46)],
        [(hw * 0.34, 0.14), (hw * 0.48, 0.26), (hw * 0.36, 0.32), (hw * 0.42, 0.38)],
    ]
    wire("sp_arcs", arcs, m_green, sp["wire_radius"] * 0.80, y=-0.08)

    # Data node rings along lower mast
    nodes_lines = [
        [(-hw * 0.72, -hh * 0.55), (hw * 0.72, -hh * 0.55)],
        [(-hw * 0.58, -hh * 0.18), (hw * 0.58, -hh * 0.18)],
    ]
    wire("sp_nodes", nodes_lines, m_green, sp["thin_radius"] * 1.1, y=-0.07)


SET_PIECE_BUILDERS = {
    "billboard": build_billboard,
    "holo_tower": build_holo_tower,
    "vent_turret": build_vent_turret,
    "stack_light": build_stack_light,
    "coolant_valve": build_coolant_valve,
    "storm_pylon": build_storm_pylon,
}


# ---------------------------------------------------------------------------
# Contact sheet compositing
# ---------------------------------------------------------------------------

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


def framed_panel(canvas, x, y, w, h):
    draw_rect(canvas, x - 4, y - 4, x + w + 4, y + h + 4, (0.012, 0.008, 0.028, 0.94))
    cyan = rgba("cyan")
    mag = rgba("magenta")
    draw_rect(canvas, x - 3, y + h + 1, x + w + 3, y + h + 3, cyan)
    draw_rect(canvas, x - 3, y - 3, x + w + 3, y - 1, mag)


def build_contact_sheet():
    sh = STYLE["sheet"]
    w, h = sh["width"], sh["height"]
    margin, gap = sh["margin"], sh["gap"]
    canvas = np.zeros((h, w, 4), dtype=np.float32)
    top = np.array((0.018, 0.006, 0.042), dtype=np.float32)
    bot = np.array((0.004, 0.002, 0.012), dtype=np.float32)
    t = np.linspace(0.0, 1.0, h, dtype=np.float32)[:, None, None]
    canvas[..., :3] = bot * (1.0 - t) + top * t
    canvas[..., 3] = 1.0

    # Subtle grid
    cyan = np.array(rgba("cyan")[:3], dtype=np.float32)
    mag = np.array(rgba("magenta")[:3], dtype=np.float32)
    for yy in range(0, h, 54):
        canvas[yy:yy + 1, :, :3] += cyan * 0.020
    for xx in range(0, w, 96):
        canvas[:, xx:xx + 1, :3] += mag * 0.015

    # Row 1 (top, in Blender bottom-to-top coords): 4 terrain chunks left to right
    terrains = STYLE["track"]["terrain_segments"]
    tw = (w - 2 * margin - 3 * gap) // 4
    th = int(round(tw * (1080.0 / 3264.0)))
    y_row1 = h - margin - th - 16
    for i, seg_id in enumerate(terrains):
        arr = read_image_array(out_path(seg_id, "terrain"))
        thumb = resize_nearest(arr, tw, th)
        xp = margin + i * (tw + gap)
        framed_panel(canvas, xp, y_row1, tw, th)
        composite(canvas, thumb, xp, y_row1)

    # Row 2 (middle): continuous stitched overview of s03-s06
    full_w = w - 2 * margin
    full_h = int(round(full_w * (1080.0 / 12480.0)))
    y_row2 = y_row1 - gap - full_h - 24
    # Stitch downscaled continuous view
    chunks = [read_image_array(out_path(s, "terrain")) for s in terrains]
    stitched = np.concatenate([chunks[0]] + [c[:, 192:, :] for c in chunks[1:]], axis=1)
    stitched_thumb = resize_nearest(stitched, full_w, full_h)
    framed_panel(canvas, margin, y_row2, full_w, full_h)
    composite(canvas, stitched_thumb, margin, y_row2)

    # Row 3 (bottom): 6 set pieces left to right in track order
    pieces = STYLE["track"]["set_piece_order"]
    slot_w = (w - 2 * margin - (len(pieces) - 1) * gap) // len(pieces)
    slot_h = min(380, y_row2 - margin - 42)
    y_row3 = margin + 18
    for i, (seg_id, pid) in enumerate(pieces):
        arr = read_image_array(out_path(seg_id, pid))
        xp = margin + i * (slot_w + gap)
        framed_panel(canvas, xp, y_row3, slot_w, slot_h)
        # Fit preserving aspect ratio with padding
        pad = 16
        avail_w, avail_h = slot_w - 2 * pad, slot_h - 2 * pad
        scale = min(avail_w / arr.shape[1], avail_h / arr.shape[0])
        rw = max(1, int(round(arr.shape[1] * scale)))
        rh = max(1, int(round(arr.shape[0] * scale)))
        thumb = resize_nearest(arr, rw, rh)
        composite(canvas, thumb, xp + (slot_w - rw) // 2, y_row3 + (slot_h - rh) // 2)

    sheet_path = os.path.join(OUT_ROOT, "_build_terrain", "contact_sheet.png")
    write_image_array(sheet_path, canvas)
    print(f"[trk_terrain] wrote contact_sheet.png ({w}x{h})", flush=True)


def build_all_set_pieces(track_data):
    scale = STYLE["track"]["scale"]
    for seg_id, pid in STYLE["track"]["set_piece_order"]:
        sp = track_data[seg_id]["set_pieces"][pid]
        w_px = int(round(sp["size"][0] * scale))
        h_px = int(round(sp["size"][1] * scale))
        render_set_piece(seg_id, pid, (w_px, h_px), SET_PIECE_BUILDERS[pid])


BUILDERS = {
    "terrain": build_terrain_strip,
    "set_pieces": build_all_set_pieces,
    "contact_sheet": lambda _data: build_contact_sheet(),
}


def main():
    track_data = parse_track_tres(TRACK_TRES)
    BUILDERS["terrain"](track_data)
    BUILDERS["set_pieces"](track_data)
    BUILDERS["contact_sheet"](track_data)
    print("[trk_terrain] complete", flush=True)


if __name__ == "__main__":
    main()
