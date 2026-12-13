"""Procedural Level 3 blood-flesh boss weak-point CORE sprites (ART-BOS-L3CORE).

Builds five glowing weak-point pulse strips (one per Level 3 boss), each a
horizontal strip of 6 frames at exactly 53x53 px per frame (318x53 RGBA 8-bit),
written straight into `assets/level1/extras/`:

  - boss_heart_of_the_vein_core.png  scarlet cardiac core: twin-lobed heart
        membrane beating around a hot pink-white centre.
  - boss_clot_colossus_core.png      bile-amber clot core: lumpy cluster of
        coagulated blobs swelling around a hot amber centre.
  - boss_plaque_titan_core.png       ivory-gold crystal core: angular calcified
        shard (octahedron + crossing splinters) flaring at the pulse peak.
  - boss_aneurysm_core.png           magenta blister core: swollen vessel
        blister behind a darker membrane ring, bulging hard at the peak.
  - boss_leech_queen_core.png        bile-green brood core: oval egg-sac nucleus
        orbited seamlessly by six glowing satellite beads.

Also writes `assets/level3/boss_cores_ore_contact.png` (1180x1640 RGBA 8-bit):
every frame of each core at 1x and 3x composited over a crop of the matching
Level 3 boss sprite, plus the raw 1x strip previews.

Imports shared image helpers from `assets/level1/extras/build.py` and the
shared palette conventions from `assets/level1/_shared/neon_style.py` without
modifying any existing scripts. All geometry is procedural, deterministic,
lit/emission only; no addons, no external textures, no network.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level3/build_boss_cores_ore.py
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
REPO_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, "..", ".."))
L1_SHARED_DIR = os.path.join(REPO_ROOT, "assets", "level1", "_shared")
L1_EXTRAS_DIR = os.path.join(REPO_ROOT, "assets", "level1", "extras")
for _path in (L1_SHARED_DIR, L1_EXTRAS_DIR):
    if _path not in sys.path:
        sys.path.insert(0, _path)

import build as extras_build  # noqa: E402
import neon_style  # noqa: E402

SEED = 3137
AREA = "level3_boss_cores_ore"

LEVEL3_OUT = os.environ.get("LEVEL3_OUT") or SCRIPT_DIR
LEVEL1_EXTRAS_OUT = os.environ.get("LEVEL1_EXTRAS_OUT") or L1_EXTRAS_DIR

FRAME_WIDTH = 53
FRAME_HEIGHT = 53
FRAME_COUNT = 6
STRIP_SIZE = (FRAME_WIDTH * FRAME_COUNT, FRAME_HEIGHT)

# Per-core metadata: which Level 3 boss sprite backs the contact-sheet crop and
# which top-down pixel (inside pose 0 of that strip) the crop is centred on.
# Centres sit on each boss's glowing weak-point/front-glow region.
CORE_ORDER = (
    "boss_heart_of_the_vein_core",
    "boss_clot_colossus_core",
    "boss_plaque_titan_core",
    "boss_aneurysm_core",
    "boss_leech_queen_core",
)

ASSETS = {
    "boss_heart_of_the_vein_core": {
        "boss_sprite": "boss_heart_of_the_vein.png",
        "boss_frame_w": 352,
        "boss_eye_px": (170, 158),
    },
    "boss_clot_colossus_core": {
        "boss_sprite": "boss_clot_colossus.png",
        "boss_frame_w": 256,
        "boss_eye_px": (205, 112),
    },
    "boss_plaque_titan_core": {
        "boss_sprite": "boss_plaque_titan.png",
        "boss_frame_w": 300,
        "boss_eye_px": (168, 110),
    },
    "boss_aneurysm_core": {
        "boss_sprite": "boss_aneurysm.png",
        "boss_frame_w": 280,
        "boss_eye_px": (138, 122),
    },
    "boss_leech_queen_core": {
        "boss_sprite": "boss_leech_queen.png",
        "boss_frame_w": 288,
        "boss_eye_px": (222, 112),
    },
}

# Data-driven palette, materials, pulse and layout parameters.
STYLE = {
    "palette": {
        # shared organic shading tones
        "membrane_dark": "#3d0510",
        "membrane_mid": "#6a0a18",
        "rim_blood": "#8f1220",
        "white": "#ffffff",
        "warm_white": "#fff6ea",
        # heart of the vein: hot scarlet cardiac core
        "heart_membrane": "#7a0e1e",
        "heart_body": "#e8233a",
        "heart_hot": "#ff5a66",
        "heart_core": "#ffd9de",
        # clot colossus: bile-amber clot core
        "clot_membrane": "#54300a",
        "clot_body": "#e07f16",
        "clot_hot": "#ffb43c",
        "clot_core": "#ffe9ad",
        # plaque titan: ivory-gold calcified crystal core
        "plaque_membrane": "#4d4022",
        "plaque_body": "#d8c268",
        "plaque_hot": "#f4e389",
        "plaque_core": "#fffbe0",
        # aneurysm: magenta-rose vessel blister core
        "aneurysm_membrane": "#570a2e",
        "aneurysm_body": "#e8287a",
        "aneurysm_hot": "#ff6eb4",
        "aneurysm_core": "#ffd8ec",
        # leech queen: bile-green brood-sac core
        "leech_membrane": "#2e440c",
        "leech_body": "#9ed42e",
        "leech_hot": "#cdf05e",
        "leech_core": "#f2ffc8",
        "sheet_bg_bot": "#18040a",
        "sheet_bg_top": "#3a0a16",
        "sheet_grid": "#571624",
    },
    "neon": copy.deepcopy(neon_style.STYLE),
    "render": {
        "engine": "BLENDER_EEVEE_NEXT",
        "samples": 8,
        "resolution_percentage": 100,
        "view_transform": "Standard",
        "look": "None",
    },
    "camera": {
        "distance": 12.0,
        "ortho_scale": 2.75,
        "xcenter": 0.0,
        "zcenter": 0.0,
    },
    "outline": {
        "mesh_thickness": 0.045,
        "membrane_strength": 0.85,
    },
    "pulse": {
        "base_scale": 0.90,
        "scale_amp": 0.13,
        "core_scale_amp": 0.24,
        "glow_base": 1.20,
        "glow_amp": 0.85,
    },
    "contact_sheet": {
        "size": (1180, 1640),
        "margin_x": 38,
        "margin_y": 34,
        "section_gap": 24,
        "tile_1x_size": 66,
        "tile_1x_gap": 10,
        "tile_3x_size": 172,
        "tile_3x_gap": 12,
        "scale_3x": 3,
    },
}


def srgb_channel(byte_val):
    c = byte_val / 255.0
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def hex_to_linear_rgba(key_or_hex):
    hx = STYLE["palette"].get(key_or_hex, key_or_hex).lstrip("#")
    return tuple(srgb_channel(int(hx[i:i + 2], 16)) for i in (0, 2, 4)) + (1.0,)


def hex_to_srgb_rgb(key_or_hex):
    hx = STYLE["palette"].get(key_or_hex, key_or_hex).lstrip("#")
    return tuple(int(hx[i:i + 2], 16) / 255.0 for i in (0, 2, 4))


def extras_path(key):
    return os.path.join(LEVEL1_EXTRAS_OUT, key + ".png")


def contact_path():
    return os.path.join(LEVEL3_OUT, "boss_cores_ore_contact.png")


def reset_scene():
    scene = bpy.context.scene
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for pool in (
        bpy.data.meshes,
        bpy.data.curves,
        bpy.data.materials,
        bpy.data.lights,
        bpy.data.cameras,
    ):
        for item in list(pool):
            pool.remove(item)
    scene.camera = None
    if scene.world is None:
        scene.world = bpy.data.worlds.new("World")
    scene.world.use_nodes = True
    bg = scene.world.node_tree.nodes.get("Background")
    if bg is not None:
        bg.inputs[0].default_value = (0.02, 0.004, 0.008, 1.0)
        bg.inputs[1].default_value = 0.2


def make_emission_material(name, color_key, strength=1.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    emit = nodes.new("ShaderNodeEmission")
    emit.inputs["Color"].default_value = hex_to_linear_rgba(color_key)
    emit.inputs["Strength"].default_value = strength
    links.new(emit.outputs["Emission"], out.inputs["Surface"])
    return mat


def _apply_scale(obj):
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.select_set(False)


def _finish(obj, mat, rim_mat=None, outline=False, thickness=None, smooth=True):
    obj.data.materials.clear()
    obj.data.materials.append(mat)
    if smooth:
        for poly in obj.data.polygons:
            poly.use_smooth = True
    if outline and rim_mat is not None:
        obj.data.materials.append(rim_mat)
        mod = obj.modifiers.new("MembraneRim", "SOLIDIFY")
        mod.thickness = (
            STYLE["outline"]["mesh_thickness"] if thickness is None else thickness
        )
        mod.offset = 1.0
        mod.use_flip_normals = True
        mod.material_offset = 1
        mod.use_even_offset = True
    return obj


def _prism_xz(name, pts_xz, depth, mat, rim_mat=None, loc=(0.0, 0.0, 0.0), outline=False, thickness=None):
    """Extruded 2D polygon in the XZ plane facing the -Y side camera."""
    n = len(pts_xz)
    half_y = depth * 0.5
    verts = [(x, -half_y, z) for (x, z) in pts_xz] + [(x, half_y, z) for (x, z) in pts_xz]
    faces = [list(range(n)), list(range(2 * n - 1, n - 1, -1))]
    for i in range(n):
        j = (i + 1) % n
        faces.append([i, j, n + j, n + i])
    mesh = bpy.data.meshes.new(name + "_mesh")
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = loc
    return _finish(obj, mat, rim_mat, outline=outline, thickness=thickness, smooth=False)


def _disk_xz(name, radius, depth, mat, rim_mat=None, loc=(0.0, 0.0, 0.0), segments=40, x_scale=1.0, z_scale=1.0, rot_rad=0.0, outline=False, thickness=None):
    pts = []
    for i in range(segments):
        a = math.tau * i / segments + rot_rad
        pts.append((math.cos(a) * radius * x_scale, math.sin(a) * radius * z_scale))
    return _prism_xz(name, pts, depth, mat, rim_mat, loc=loc, outline=outline, thickness=thickness)


def _star_xz(name, r_outer, r_inner, points, rot_rad, depth, mat, rim_mat=None, loc=(0.0, 0.0, 0.0), outline=False, thickness=None):
    pts = []
    total = points * 2
    for i in range(total):
        a = rot_rad + math.tau * i / total
        r = r_outer if (i % 2 == 0) else r_inner
        pts.append((math.cos(a) * r, math.sin(a) * r))
    return _prism_xz(name, pts, depth, mat, rim_mat, loc=loc, outline=outline, thickness=thickness)


def _sphere(name, loc, scale, mat, rim_mat=None, outline=False, thickness=None, segments=28, rings=16):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=rings, radius=1.0, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    _apply_scale(obj)
    return _finish(obj, mat, rim_mat, outline=outline, thickness=thickness, smooth=True)


def _torus_xz(name, major, minor, mat, loc=(0.0, 0.0, 0.0), rot_rad=0.0):
    bpy.ops.mesh.primitive_torus_add(
        major_radius=major,
        minor_radius=minor,
        major_segments=36,
        minor_segments=10,
        location=loc,
        rotation=(math.pi / 2.0, 0.0, rot_rad),
    )
    obj = bpy.context.active_object
    obj.name = name
    return _finish(obj, mat, None, outline=False, smooth=True)


def add_lights():
    ldata = bpy.data.lights.new("KeySun", type="SUN")
    ldata.energy = 2.6
    ldata.color = (1.0, 0.9, 0.9)
    lobj = bpy.data.objects.new("KeySun", ldata)
    bpy.context.collection.objects.link(lobj)
    lobj.rotation_euler = tuple(math.radians(a) for a in (30.0, 26.0, 24.0))


def add_ortho_camera():
    ccfg = STYLE["camera"]
    scene = bpy.context.scene
    cam_data = bpy.data.cameras.new("SideOrtho")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = ccfg["ortho_scale"]
    cam_data.clip_start = 0.05
    cam_data.clip_end = 100.0
    cam = bpy.data.objects.new("SideOrtho", cam_data)
    bpy.context.collection.objects.link(cam)
    cam.location = (ccfg["xcenter"], -ccfg["distance"], ccfg["zcenter"])
    direction = Vector((ccfg["xcenter"], 0.0, ccfg["zcenter"])) - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam
    return cam


def configure_render(out_path):
    scene = bpy.context.scene
    rcfg = STYLE["render"]
    scene.render.engine = rcfg["engine"]
    if hasattr(scene, "eevee") and hasattr(scene.eevee, "taa_render_samples"):
        scene.eevee.taa_render_samples = rcfg["samples"]
    scene.render.resolution_x = FRAME_WIDTH
    scene.render.resolution_y = FRAME_HEIGHT
    scene.render.resolution_percentage = rcfg["resolution_percentage"]
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    scene.render.film_transparent = True
    scene.render.filepath = out_path
    scene.use_nodes = False
    try:
        scene.view_settings.view_transform = rcfg["view_transform"]
        scene.view_settings.look = rcfg["look"]
        scene.view_settings.exposure = 0.0
        scene.view_settings.gamma = 1.0
    except (TypeError, ValueError):
        pass


def pulse_frame(frame_idx):
    """Smooth symmetric 0..1..0 pulse looping seamlessly across 6 frames."""
    phase = math.tau * frame_idx / float(FRAME_COUNT)
    return 0.5 - 0.5 * math.cos(phase)


def _mats(prefix, membrane_key, body_key, hot_key, core_key, pulse):
    pcfg = STYLE["pulse"]
    glow = pcfg["glow_base"] + pcfg["glow_amp"] * pulse
    membrane = make_emission_material(
        prefix + "Membrane", membrane_key, STYLE["outline"]["membrane_strength"]
    )
    body = make_emission_material(
        prefix + "Body", hot_key if pulse > 0.65 else body_key, strength=0.95 + 0.45 * pulse  # gitleaks:allow (colour key, not a secret)
    )
    hot = make_emission_material(prefix + "Hot", hot_key, strength=glow)
    core = make_emission_material(
        prefix + "Core", "white" if pulse > 0.55 else core_key, strength=1.60 + 1.05 * pulse  # gitleaks:allow (colour key, not a secret)
    )
    return membrane, body, hot, core


def build_heart_core_frame(frame_idx):
    """Scarlet cardiac core: twin-lobed heart membrane beating over a hot centre."""
    pulse = pulse_frame(frame_idx)
    pcfg = STYLE["pulse"]
    # Cardiac beat: sharp swell, using the squared pulse for a thump-like envelope.
    beat = pulse * pulse
    outer_s = pcfg["base_scale"] + pcfg["scale_amp"] * beat
    core_s = 1.0 + pcfg["core_scale_amp"] * beat
    membrane, body, hot, core = _mats(
        "Heart", "heart_membrane", "heart_body", "heart_hot", "heart_core", pulse
    )
    rim = make_emission_material("HeartRim", "membrane_dark", 0.7)

    # Twin upper lobes + tapered lower cone -> organic heart silhouette.
    lobe_r = 0.52 * outer_s
    lobe_dx = 0.34 * outer_s
    lobe_dz = 0.24 * outer_s
    for side, lx in (("L", -lobe_dx), ("R", lobe_dx)):
        _sphere(
            "HeartLobe" + side,
            loc=(lx, 0.10, lobe_dz),
            scale=(lobe_r, 0.20, lobe_r),
            mat=body,
            rim_mat=rim,
            outline=True,
            thickness=0.05,
        )
    cone_pts = [
        (-0.72 * outer_s, 0.30 * outer_s),
        (0.72 * outer_s, 0.30 * outer_s),
        (0.30 * outer_s, -0.28 * outer_s),
        (0.0, -0.78 * outer_s),
        (-0.30 * outer_s, -0.28 * outer_s),
    ]
    _prism_xz(
        "HeartCone",
        cone_pts,
        depth=0.34,
        mat=body,
        rim_mat=rim,
        loc=(0.0, 0.16, 0.0),
        outline=True,
        thickness=0.05,
    )

    # Hot scarlet inner orb and blazing white-pink centre swelling with the beat.
    _sphere(
        "HeartInner",
        loc=(0.0, -0.10, -0.04),
        scale=(0.44 * outer_s * core_s, 0.14, 0.44 * outer_s * core_s),
        mat=hot,
    )
    _sphere(
        "HeartWhiteCore",
        loc=(0.0, -0.26, -0.04),
        scale=(0.24 * core_s, 0.10, 0.24 * core_s),
        mat=core,
    )
    # Wet specular glint, upper-left key-light cue.
    _sphere(
        "HeartGlint",
        loc=(-0.30 * outer_s, -0.34, 0.34 * outer_s),
        scale=(0.085, 0.05, 0.085),
        mat=core,
    )


def build_clot_core_frame(frame_idx):
    """Bile-amber clot core: lumpy cluster of coagulated blobs around a hot centre."""
    pulse = pulse_frame(frame_idx)
    pcfg = STYLE["pulse"]
    outer_s = pcfg["base_scale"] + pcfg["scale_amp"] * pulse
    core_s = 1.0 + pcfg["core_scale_amp"] * pulse
    membrane, body, hot, core = _mats(
        "Clot", "clot_membrane", "clot_body", "clot_hot", "clot_core", pulse
    )
    rim = make_emission_material("ClotRim", "membrane_dark", 0.7)

    # Four uneven blobs, fixed positions, swelling unevenly for a lumpy silhouette.
    lumps = (
        (-0.42, 0.30, 0.44, 0.00),
        (0.38, 0.34, 0.48, 0.05),
        (-0.30, -0.36, 0.46, 0.10),
        (0.34, -0.32, 0.42, 0.15),
    )
    for idx, (lx, lz, lr, stagger) in enumerate(lumps):
        lump_pulse = pulse_frame((frame_idx + int(stagger * FRAME_COUNT)) % FRAME_COUNT)
        r = lr * outer_s * (1.0 + 0.10 * lump_pulse)
        _sphere(
            f"ClotLump{idx}",
            loc=(lx * outer_s, 0.10 + 0.02 * idx, lz * outer_s),
            scale=(r, 0.18, r),
            mat=body,
            rim_mat=rim,
            outline=True,
            thickness=0.045,
        )

    # Binding membrane disc behind the lumps, then hot amber centre mass.
    _disk_xz(
        "ClotMembraneDisc",
        radius=0.62 * outer_s,
        depth=0.18,
        mat=membrane,
        loc=(0.0, 0.22, 0.0),
        segments=36,
    )
    _sphere(
        "ClotHotCore",
        loc=(0.0, -0.12, 0.0),
        scale=(0.42 * core_s * pcfg["base_scale"], 0.14, 0.42 * core_s * pcfg["base_scale"]),
        mat=hot,
    )
    _sphere(
        "ClotWhiteCore",
        loc=(0.0, -0.28, 0.0),
        scale=(0.22 * core_s, 0.10, 0.22 * core_s),
        mat=core,
    )
    _sphere(
        "ClotGlint",
        loc=(-0.26 * outer_s, -0.36, 0.30 * outer_s),
        scale=(0.08, 0.05, 0.08),
        mat=core,
    )


def build_plaque_core_frame(frame_idx):
    """Ivory-gold calcified crystal core: angular shards flaring at pulse peak."""
    pulse = pulse_frame(frame_idx)
    pcfg = STYLE["pulse"]
    outer_s = pcfg["base_scale"] + pcfg["scale_amp"] * pulse
    core_s = 1.0 + pcfg["core_scale_amp"] * pulse
    # Rocking wobble loops seamlessly (sin is zero at both ends of the loop).
    phase = math.tau * frame_idx / float(FRAME_COUNT)
    wobble = math.radians(7.0) * math.sin(phase)
    membrane, body, hot, core = _mats(
        "Plaque", "plaque_membrane", "plaque_body", "plaque_hot", "plaque_core", pulse
    )
    rim = make_emission_material("PlaqueRim", "membrane_dark", 0.7)

    # Calcified socket ring the crystal nests in.
    _disk_xz(
        "PlaqueSocket",
        radius=0.92 * outer_s,
        depth=0.22,
        mat=membrane,
        rim_mat=rim,
        loc=(0.0, 0.20, 0.0),
        segments=12,
        rot_rad=math.pi / 12.0,
        outline=True,
        thickness=0.04,
    )
    # Main angular octahedron shard (pointed diamond silhouette).
    _star_xz(
        "PlaqueOctahedron",
        r_outer=0.80 * outer_s,
        r_inner=0.38 * outer_s,
        points=4,
        rot_rad=wobble,
        depth=0.20,
        mat=body,
        rim_mat=rim,
        loc=(0.0, 0.02, 0.0),
        outline=True,
        thickness=0.035,
    )
    # Two crossing splinter shards rotated 45 degrees off the main crystal.
    _star_xz(
        "PlaqueSplinters",
        r_outer=0.66 * outer_s,
        r_inner=0.22 * outer_s,
        points=4,
        rot_rad=wobble + math.pi / 4.0,
        depth=0.14,
        mat=hot,
        loc=(0.0, -0.10, 0.0),
    )
    # Blazing inner diamond heart of the crystal.
    inner_r = (0.30 + 0.06 * pulse) * core_s
    _star_xz(
        "PlaqueWhiteHeart",
        r_outer=inner_r,
        r_inner=inner_r * 0.55,
        points=4,
        rot_rad=wobble,
        depth=0.10,
        mat=core,
        loc=(0.0, -0.24, 0.0),
    )
    _sphere(
        "PlaqueGlint",
        loc=(-0.26 * outer_s, -0.34, 0.28 * outer_s),
        scale=(0.08, 0.05, 0.08),
        mat=core,
    )


def build_aneurysm_core_frame(frame_idx):
    """Magenta blister core: swollen vessel bulging hard inside a membrane ring."""
    pulse = pulse_frame(frame_idx)
    pcfg = STYLE["pulse"]
    outer_s = pcfg["base_scale"] + pcfg["scale_amp"] * pulse
    # Aneurysm bulges harder than the others: the blister is the whole point.
    bulge = 1.0 + 0.34 * pulse
    membrane, body, hot, core = _mats(
        "Aneurysm", "aneurysm_membrane", "aneurysm_body", "aneurysm_hot", "aneurysm_core", pulse
    )

    # Darker membrane containment ring the blister strains against.
    _torus_xz(
        "AneurysmRing",
        major=0.86 * outer_s,
        minor=0.13,
        mat=membrane,
        loc=(0.0, 0.18, 0.0),
    )
    # Thin vessel struts crossing behind the blister (two rotated bars).
    for idx, rot in enumerate((0.6, -0.6)):
        pts = [
            (-0.78 * outer_s, -0.10),
            (0.78 * outer_s, -0.10),
            (0.78 * outer_s, 0.10),
            (-0.78 * outer_s, 0.10),
        ]
        cosr, sinr = math.cos(rot), math.sin(rot)
        rpts = [(x * cosr - z * sinr, x * sinr + z * cosr) for (x, z) in pts]
        _prism_xz(
            f"AneurysmStrut{idx}",
            rpts,
            depth=0.12,
            mat=membrane,
            loc=(0.0, 0.26, 0.0),
        )

    # The swollen blister itself: big smooth sphere, hot magenta with a white-hot
    # pressure point that flares as the bulge peaks.
    _sphere(
        "AneurysmBlister",
        loc=(0.0, -0.06, 0.0),
        scale=(0.60 * outer_s * bulge, 0.16, 0.60 * outer_s * bulge),
        mat=body,
    )
    _sphere(
        "AneurysmHotSpot",
        loc=(0.0, -0.22, 0.04),
        scale=(0.34 * bulge * pcfg["base_scale"], 0.11, 0.34 * bulge * pcfg["base_scale"]),
        mat=hot,
    )
    _sphere(
        "AneurysmWhiteCore",
        loc=(0.0, -0.34, 0.04),
        scale=(0.17 + 0.09 * pulse, 0.09, 0.17 + 0.09 * pulse),
        mat=core,
    )
    # Tight specular bead riding the upper-left of the bulge.
    _sphere(
        "AneurysmGlint",
        loc=(-0.24 * outer_s * bulge, -0.42, 0.26 * outer_s * bulge),
        scale=(0.075, 0.05, 0.075),
        mat=core,
    )


def build_leech_core_frame(frame_idx):
    """Bile-green brood core: egg-sac nucleus orbited by six glowing beads."""
    pulse = pulse_frame(frame_idx)
    pcfg = STYLE["pulse"]
    outer_s = pcfg["base_scale"] + pcfg["scale_amp"] * pulse
    core_s = 1.0 + pcfg["core_scale_amp"] * pulse
    membrane, body, hot, core = _mats(
        "Leech", "leech_membrane", "leech_body", "leech_hot", "leech_core", pulse
    )
    rim = make_emission_material("LeechRim", "membrane_dark", 0.7)

    # Outer dark egg-sac membrane halo, then the bile-green brood egg (oval).
    _disk_xz(
        "LeechSacHalo",
        radius=0.86 * outer_s,
        depth=0.20,
        mat=membrane,
        rim_mat=rim,
        loc=(0.0, 0.18, 0.0),
        segments=40,
        outline=True,
        thickness=0.04,
    )
    _sphere(
        "LeechEgg",
        loc=(0.0, -0.02, 0.0),
        scale=(0.52 * outer_s, 0.15, 0.66 * outer_s),
        mat=body,
    )
    # Bright nucleus inside the egg swelling with the pulse.
    _sphere(
        "LeechNucleus",
        loc=(0.0, -0.20, -0.04),
        scale=(0.30 * core_s * pcfg["base_scale"], 0.11, 0.36 * core_s * pcfg["base_scale"]),
        mat=hot,
    )
    _sphere(
        "LeechWhiteCore",
        loc=(0.0, -0.32, -0.04),
        scale=(0.16 + 0.08 * pulse, 0.09, 0.16 + 0.08 * pulse),
        mat=core,
    )

    # Six orbiting satellite beads: one full revolution per loop -> seamless.
    orbit_rot = math.tau * frame_idx / float(FRAME_COUNT)
    bead_r = 0.94 * outer_s
    for i in range(FRAME_COUNT):
        a = orbit_rot + math.tau * i / float(FRAME_COUNT)
        bx = math.cos(a) * bead_r
        bz = math.sin(a) * bead_r
        # Beads glow hotter as they sweep the top of the orbit.
        bead_pulse = 0.5 + 0.5 * math.sin(a)
        bead_mat = make_emission_material(
            f"LeechBead{i}", "leech_hot", strength=0.9 + 1.0 * bead_pulse * (0.5 + pulse)
        )
        _sphere(
            f"LeechBead{i}",
            loc=(bx, 0.06, bz),
            scale=(0.13, 0.09, 0.13),
            mat=bead_mat,
        )

    _sphere(
        "LeechGlint",
        loc=(-0.22 * outer_s, -0.40, 0.30 * outer_s),
        scale=(0.075, 0.05, 0.075),
        mat=core,
    )


BUILDERS = {
    "boss_heart_of_the_vein_core": build_heart_core_frame,
    "boss_clot_colossus_core": build_clot_core_frame,
    "boss_plaque_titan_core": build_plaque_core_frame,
    "boss_aneurysm_core": build_aneurysm_core_frame,
    "boss_leech_queen_core": build_leech_core_frame,
}


def render_core_strip(key):
    """Render all 6 frames of one core and stitch them into a 318x53 strip."""
    builder = BUILDERS[key]
    strip = np.zeros((FRAME_HEIGHT, FRAME_WIDTH * FRAME_COUNT, 4), dtype=np.float32)

    with tempfile.TemporaryDirectory(prefix=f"{key}_") as tmp_dir:
        for i in range(FRAME_COUNT):
            frame_path = os.path.join(tmp_dir, f"frame_{i}.png")
            reset_scene()
            builder(i)
            add_lights()
            add_ortho_camera()
            configure_render(frame_path)
            bpy.ops.render.render(write_still=True)
            arr = extras_build.image_array(frame_path)
            x0 = i * FRAME_WIDTH
            strip[:, x0:x0 + FRAME_WIDTH, :] = arr

    out_path = extras_path(key)
    extras_build.write_image(out_path, strip)
    print(f"[l3-cores] rendered {key} ({STRIP_SIZE[0]}x{STRIP_SIZE[1]}) -> {out_path}", flush=True)
    return strip


def _crop_boss_eye(boss_arr, eye_xy, crop_size):
    """Crop a square region centred on eye_xy (bottom-up coords), padded transparent."""
    bh, bw, _ = boss_arr.shape
    cx, cy = eye_xy
    half = crop_size // 2
    out = np.zeros((crop_size, crop_size, 4), dtype=np.float32)
    src_x0 = cx - half
    src_y0 = cy - half
    dst_x0 = max(0, -src_x0)
    dst_y0 = max(0, -src_y0)
    sx0 = max(0, src_x0)
    sy0 = max(0, src_y0)
    copy_w = min(crop_size - dst_x0, bw - sx0)
    copy_h = min(crop_size - dst_y0, bh - sy0)
    if copy_w > 0 and copy_h > 0:
        out[dst_y0:dst_y0 + copy_h, dst_x0:dst_x0 + copy_w, :] = boss_arr[
            sy0:sy0 + copy_h, sx0:sx0 + copy_w, :
        ]
    return out


def build_contact_sheet(strips):
    """Assemble the contact sheet: all frames at 1x and 3x over boss crops."""
    cfg = STYLE["contact_sheet"]
    width, height = cfg["size"]
    mx = cfg["margin_x"]
    my = cfg["margin_y"]
    sec_gap = cfg["section_gap"]
    t1 = cfg["tile_1x_size"]
    g1 = cfg["tile_1x_gap"]
    t3 = cfg["tile_3x_size"]
    g3 = cfg["tile_3x_gap"]
    s3 = cfg["scale_3x"]

    canvas = np.zeros((height, width, 4), dtype=np.float32)

    # Dark blood-nave gradient backdrop with faint vein grid lines.
    t = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    bg_bot = np.array(hex_to_srgb_rgb("sheet_bg_bot"), dtype=np.float32)
    bg_top = np.array(hex_to_srgb_rgb("sheet_bg_top"), dtype=np.float32)
    canvas[..., :3] = bg_bot * (1.0 - t) + bg_top * t
    canvas[..., 3] = 1.0
    grid_col = np.array(hex_to_srgb_rgb("sheet_grid"), dtype=np.float32) * 0.30
    for y in range(26, height - 20, 46):
        canvas[y:y + 1, :, :3] = np.clip(canvas[y:y + 1, :, :3] + grid_col, 0.0, 1.0)

    trim_keys = (
        "heart_body",
        "clot_body",
        "plaque_body",
        "aneurysm_body",
        "leech_body",
    )
    n = len(CORE_ORDER)
    section_h = (height - 2 * my - sec_gap * (n - 1)) // n

    for sec_idx, key in enumerate(CORE_ORDER):
        meta = ASSETS[key]
        strip = strips[key]
        boss_path = os.path.join(SCRIPT_DIR, meta["boss_sprite"])
        boss_arr = extras_build.image_array(boss_path)
        # Pose 0 occupies the leftmost boss_frame_w pixels of the strip.
        pose = boss_arr[:, : meta["boss_frame_w"], :]

        # image_array rows are bottom-up (Blender convention); convert the
        # top-down eye pixel to bottom-up row space before cropping.
        ph = pose.shape[0]
        eye_x, eye_y_top = meta["boss_eye_px"]
        eye_xy_bu = (eye_x, ph - 1 - eye_y_top)

        crop_1x = _crop_boss_eye(pose, eye_xy_bu, t1)
        crop_3x_src = _crop_boss_eye(pose, eye_xy_bu, int(round(t3 / float(s3))))
        crop_3x = extras_build.resize_nearest(crop_3x_src, t3, t3)

        # Section 0 on top (bottom-up y space means counting down from the top).
        sec_y1 = height - my - sec_idx * (section_h + sec_gap)
        sec_y0 = sec_y1 - section_h

        trim = np.array(hex_to_srgb_rgb(trim_keys[sec_idx]), dtype=np.float32)
        extras_build.draw_rect(canvas, mx - 8, sec_y0, width - mx + 8, sec_y1, (0.10, 0.02, 0.05, 0.55))
        canvas[sec_y1 - 3:sec_y1, mx - 8:width - mx + 8, :3] = trim
        canvas[sec_y0:sec_y0 + 3, mx - 8:width - mx + 8, :3] = trim * 0.6

        # Upper sub-row: 6 frames at 1x over the 66x66 boss crop + raw strip preview.
        row1_y = sec_y1 - 14 - t1
        for i in range(FRAME_COUNT):
            frame = strip[:, i * FRAME_WIDTH:(i + 1) * FRAME_WIDTH, :]
            tx = mx + i * (t1 + g1)
            extras_build.draw_rect(canvas, tx - 2, row1_y - 2, tx + t1 + 2, row1_y + t1 + 2, (0.16, 0.04, 0.08, 0.85))
            extras_build.composite(canvas, crop_1x, tx, row1_y)
            ox = tx + (t1 - FRAME_WIDTH) // 2
            oy = row1_y + (t1 - FRAME_HEIGHT) // 2
            extras_build.composite(canvas, frame, ox, oy)

        raw_x = width - mx - STRIP_SIZE[0] - 6
        raw_y = row1_y + (t1 - FRAME_HEIGHT) // 2
        extras_build.draw_rect(
            canvas,
            raw_x - 4,
            raw_y - 4,
            raw_x + STRIP_SIZE[0] + 4,
            raw_y + STRIP_SIZE[1] + 4,
            (0.14, 0.03, 0.07, 0.9),
        )
        extras_build.composite(canvas, strip, raw_x, raw_y)

        # Lower sub-row: all 6 frames at 3x over the 172x172 3x boss crop.
        row3_y = sec_y0 + 14
        total_3x_w = FRAME_COUNT * t3 + (FRAME_COUNT - 1) * g3
        start_3x_x = (width - total_3x_w) // 2
        f3_w = FRAME_WIDTH * s3
        f3_h = FRAME_HEIGHT * s3
        for i in range(FRAME_COUNT):
            frame = strip[:, i * FRAME_WIDTH:(i + 1) * FRAME_WIDTH, :]
            frame_3x = extras_build.resize_nearest(frame, f3_w, f3_h)
            tx = start_3x_x + i * (t3 + g3)
            extras_build.draw_rect(canvas, tx - 2, row3_y - 2, tx + t3 + 2, row3_y + t3 + 2, (0.16, 0.04, 0.08, 0.9))
            extras_build.composite(canvas, crop_3x, tx, row3_y)
            ox = tx + (t3 - f3_w) // 2
            oy = row3_y + (t3 - f3_h) // 2
            extras_build.composite(canvas, frame_3x, ox, oy)

    extras_build.write_image(contact_path(), canvas)
    print(f"[l3-cores] wrote contact sheet -> {contact_path()}", flush=True)


def main():
    t0 = time.monotonic()
    os.makedirs(LEVEL3_OUT, exist_ok=True)
    os.makedirs(LEVEL1_EXTRAS_OUT, exist_ok=True)
    strips = {}
    for key in CORE_ORDER:
        strips[key] = render_core_strip(key)
    build_contact_sheet(strips)
    elapsed = time.monotonic() - t0
    print(f"[l3-cores] complete in {elapsed:.2f}s (seed {SEED}, area {AREA})", flush=True)


if __name__ == "__main__":
    main()
