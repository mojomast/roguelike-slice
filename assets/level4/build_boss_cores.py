"""Procedural Level 4 'Cel Shock' boss weak-point CORE sprites (ART-BOS-L4CORE).

Builds:
  - assets/level4/boss_windup_giant_core.png (318x53, 6 frames of 53x53, RGBA 8-bit):
      Glowing cel-shaded clockwork-iris weak-point core for Windup Giant.
      Heavy black ink outline, flat cel bands, hot pink / sunny yellow / electric
      cyan / incandescent white glow pulsing smoothly across a seamless 6-frame loop.
  - assets/level4/boss_ink_tyrant_core.png (318x53, 6 frames of 53x53, RGBA 8-bit):
      Glowing cel-shaded comic starburst tyrant-eye weak-point core for Ink Tyrant.
      Heavy black ink outline, flat cel bands, hot pink / sunny yellow / electric
      cyan / incandescent white glow pulsing smoothly across a seamless 6-frame loop.
  - assets/level1/extras/boss_windup_giant_core.png (318x53, RGBA 8-bit):
      Byte-identical copy of assets/level4/boss_windup_giant_core.png.
  - assets/level1/extras/boss_ink_tyrant_core.png (318x53, RGBA 8-bit):
      Byte-identical copy of assets/level4/boss_ink_tyrant_core.png.
  - assets/level4/boss_cores_contact.png (1180x736, RGBA 8-bit):
      Contact sheet showing all 6 frames of both cores at 1x and 3x composited
      over an eye-centered crop of the matching Level 4 boss sprite, plus the
      raw 1x strip preview.

Imports shared helpers from `assets/level1/_shared/neon_style.py` and
`assets/level1/extras/build.py` without modifying any existing scripts.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level4/build_boss_cores.py
"""
import copy
import math
import os
import shutil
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

SEED = 4049
AREA = "level4_boss_cores"

LEVEL4_OUT = os.environ.get("LEVEL4_OUT") or SCRIPT_DIR
LEVEL1_EXTRAS_OUT = os.environ.get("LEVEL1_EXTRAS_OUT") or L1_EXTRAS_DIR

FRAME_WIDTH = 53
FRAME_HEIGHT = 53
FRAME_COUNT = 6
STRIP_SIZE = (FRAME_WIDTH * FRAME_COUNT, FRAME_HEIGHT)

ASSETS = {
    "boss_windup_giant_core": {
        "kind": "strip",
        "frame_size": (FRAME_WIDTH, FRAME_HEIGHT),
        "frames": FRAME_COUNT,
        "size": STRIP_SIZE,
        "boss_sprite": "boss_windup_giant.png",
        # Pixel center of Windup Giant's glowing visor eye in 280x250 sprite.
        "boss_eye_px": (152, 82),
    },
    "boss_ink_tyrant_core": {
        "kind": "strip",
        "frame_size": (FRAME_WIDTH, FRAME_HEIGHT),
        "frames": FRAME_COUNT,
        "size": STRIP_SIZE,
        "boss_sprite": "boss_ink_tyrant.png",
        # Pixel center of Ink Tyrant's glowing tyrant eye in 360x320 sprite.
        "boss_eye_px": (222, 134),
    },
}

# Data-driven style, palette, cel shading, outline, pulse, and layout parameters.
STYLE = {
    "palette": {
        "ink": "#141022",
        "hot_pink": "#ff2e88",
        "hot_pink_bright": "#ff62b0",
        "sunny_yellow": "#ffd92e",
        "sunny_bright": "#fff67a",
        "cyan": "#00e8ff",
        "cyan_bright": "#8cfaff",
        "white": "#ffffff",
        "warm_white": "#fffef2",
        "sheet_bg_bot": "#1c1538",
        "sheet_bg_top": "#312463",
        "sheet_grid": "#43347d",
    },
    "neon": copy.deepcopy(neon_style.STYLE),
    "tones": {
        "shadow_pos": 0.00,
        "mid_pos": 0.30,
        "high_pos": 0.80,
        "shadow_factor": 0.62,
        "mid_factor": 1.00,
        "high_factor": 1.15,
    },
    "materials": {
        "roughness": 0.85,
        "metallic": 0.0,
        "specular": 0.12,
    },
    "outline": {
        "mesh_thickness": 0.048,
        "outer_radius_px": 2,
        "alpha_low": 0.12,
        "alpha_high": 0.50,
    },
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
    "pulse": {
        "windup": {
            "gear_teeth": 6,
            "base_scale": 0.90,
            "scale_amp": 0.12,
            "core_scale_amp": 0.22,
            "glow_base": 1.18,
            "glow_amp": 0.72,
            "star_rays": 6,
        },
        "tyrant": {
            "petals": 8,
            "base_scale": 0.88,
            "scale_amp": 0.13,
            "core_scale_amp": 0.25,
            "glow_base": 1.22,
            "glow_amp": 0.78,
            "wobble_deg": 8.0,
        },
    },
    "contact_sheet": {
        "size": (1180, 736),
        "margin_x": 38,
        "margin_y": 36,
        "section_gap": 32,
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
    return tuple(srgb_channel(int(hx[i : i + 2], 16)) for i in (0, 2, 4)) + (1.0,)


def hex_to_srgb_rgb(key_or_hex):
    hx = STYLE["palette"].get(key_or_hex, key_or_hex).lstrip("#")
    return tuple(int(hx[i : i + 2], 16) / 255.0 for i in (0, 2, 4))


def shade_rgba(color, factor):
    return (
        min(1.0, color[0] * factor),
        min(1.0, color[1] * factor),
        min(1.0, color[2] * factor),
        1.0,
    )


def level4_path(key):
    return os.path.join(LEVEL4_OUT, key + ".png")


def extras_path(key):
    return os.path.join(LEVEL1_EXTRAS_OUT, key + ".png")


def contact_path():
    return os.path.join(LEVEL4_OUT, "boss_cores_contact.png")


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
        bg.inputs[0].default_value = (0.04, 0.02, 0.08, 1.0)
        bg.inputs[1].default_value = 0.25


def make_toon_material(name, color_key, emission_boost=0.0):
    """Flat 3-band cel-shaded material with optional bright emission lift."""
    base = hex_to_linear_rgba(color_key)
    tones = STYLE["tones"]
    mcfg = STYLE["materials"]

    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()

    out = nodes.new("ShaderNodeOutputMaterial")
    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (1.0, 1.0, 1.0, 1.0)
    bsdf.inputs["Roughness"].default_value = mcfg["roughness"]
    bsdf.inputs["Metallic"].default_value = mcfg["metallic"]
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = mcfg["specular"]

    s2rgb = nodes.new("ShaderNodeShaderToRGB")
    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.interpolation = "CONSTANT"
    elems = ramp.color_ramp.elements
    elems[0].position = tones["shadow_pos"]
    elems[0].color = shade_rgba(base, tones["shadow_factor"])
    elems[1].position = tones["mid_pos"]
    elems[1].color = shade_rgba(base, tones["mid_factor"])
    high = ramp.color_ramp.elements.new(tones["high_pos"])
    high.color = shade_rgba(base, tones["high_factor"])

    emit = nodes.new("ShaderNodeEmission")
    emit.inputs["Strength"].default_value = 1.0 + emission_boost

    links.new(bsdf.outputs["BSDF"], s2rgb.inputs["Shader"])
    links.new(s2rgb.outputs["Color"], ramp.inputs["Fac"])
    links.new(ramp.outputs["Color"], emit.inputs["Color"])
    links.new(emit.outputs["Emission"], out.inputs["Surface"])
    return mat


def make_emission_material(name, color_key, strength=1.0, backface_cull=False):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    if backface_cull:
        mat.use_backface_culling = True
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


def _finish(obj, mat, ink_mat, outline=True, thickness=None, smooth=True):
    obj.data.materials.clear()
    obj.data.materials.append(mat)
    if smooth:
        for poly in obj.data.polygons:
            poly.use_smooth = True
    if outline and ink_mat is not None:
        obj.data.materials.append(ink_mat)
        mod = obj.modifiers.new("InkOutline", "SOLIDIFY")
        mod.thickness = (
            STYLE["outline"]["mesh_thickness"] if thickness is None else thickness
        )
        mod.offset = 1.0
        mod.use_flip_normals = True
        mod.material_offset = 1
        mod.use_even_offset = True
    return obj


def _prism_xz(name, pts_xz, depth, mat, ink_mat, loc=(0.0, 0.0, 0.0), outline=True, thickness=None):
    """Build an extruded 2D polygon in the XZ plane facing the -Y side camera."""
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
    return _finish(obj, mat, ink_mat, outline=outline, thickness=thickness, smooth=False)


def _disk_xz(name, radius, depth, mat, ink_mat, loc=(0.0, 0.0, 0.0), segments=40, x_scale=1.0, z_scale=1.0, outline=True, thickness=None):
    pts = []
    for i in range(segments):
        a = math.tau * i / segments
        pts.append((math.cos(a) * radius * x_scale, math.sin(a) * radius * z_scale))
    return _prism_xz(name, pts, depth, mat, ink_mat, loc=loc, outline=outline, thickness=thickness)


def _star_xz(name, r_outer, r_inner, points, rot_rad, depth, mat, ink_mat, loc=(0.0, 0.0, 0.0), outline=True, thickness=None):
    pts = []
    total = points * 2
    for i in range(total):
        a = rot_rad + math.tau * i / total
        r = r_outer if (i % 2 == 0) else r_inner
        pts.append((math.cos(a) * r, math.sin(a) * r))
    return _prism_xz(name, pts, depth, mat, ink_mat, loc=loc, outline=outline, thickness=thickness)


def _gear_ring_xz(name, r_outer, r_root, teeth, rot_rad, depth, mat, ink_mat, loc=(0.0, 0.0, 0.0), outline=True, thickness=None):
    """Chunky cartoon toothed gear profile in XZ plane."""
    pts = []
    step = math.tau / teeth
    for i in range(teeth):
        a0 = rot_rad + i * step
        a1 = a0 + step * 0.16
        a2 = a0 + step * 0.44
        a3 = a0 + step * 0.60
        for ang, rad in (
            (a0, r_root),
            (a1, r_outer),
            (a2, r_outer),
            (a3, r_root),
        ):
            pts.append((math.cos(ang) * rad, math.sin(ang) * rad))
    return _prism_xz(name, pts, depth, mat, ink_mat, loc=loc, outline=outline, thickness=thickness)


def _sphere(name, loc, scale, mat, ink_mat, outline=True, thickness=None, segments=28, rings=16):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=rings, radius=1.0, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    _apply_scale(obj)
    return _finish(obj, mat, ink_mat, outline=outline, thickness=thickness, smooth=True)


def add_lights():
    def _sun(name, rot_deg, energy, color_key):
        ldata = bpy.data.lights.new(name, type="SUN")
        ldata.energy = energy
        ldata.color = hex_to_linear_rgba(color_key)[:3]
        lobj = bpy.data.objects.new(name, ldata)
        bpy.context.collection.objects.link(lobj)
        lobj.rotation_euler = tuple(math.radians(a) for a in rot_deg)
        return lobj

    # Key light from upper-left per ASSET_CONTRACT.md
    _sun("KeySun", (30.0, 26.0, 24.0), 3.6, "white")
    _sun("FillSun", (-20.0, -28.0, -16.0), 0.9, "cyan")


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


def _dilate_mask(mask, radius):
    h, w = mask.shape
    out = np.zeros_like(mask, dtype=np.float32)
    r2 = radius * radius
    for dy in range(-radius, radius + 1):
        for dx in range(-radius, radius + 1):
            if dx * dx + dy * dy > r2:
                continue
            y0_dst = max(0, dy)
            y1_dst = min(h, h + dy)
            x0_dst = max(0, dx)
            x1_dst = min(w, w + dx)
            y0_src = max(0, -dy)
            y1_src = min(h, h - dy)
            x0_src = max(0, -dx)
            x1_src = min(w, w - dx)
            np.maximum(
                out[y0_dst:y1_dst, x0_dst:x1_dst],
                mask[y0_src:y1_src, x0_src:x1_src],
                out=out[y0_dst:y1_dst, x0_dst:x1_dst],
            )
    return out


def apply_toon_ink_outline(arr):
    """Apply crisp heavy black ink outer silhouette outline to a rendered RGBA float32 array."""
    ocfg = STYLE["outline"]
    ink_col = np.array(hex_to_srgb_rgb("ink"), dtype=np.float32)
    alpha = arr[..., 3]
    solid = np.clip(
        (alpha - ocfg["alpha_low"]) / max(1e-4, ocfg["alpha_high"] - ocfg["alpha_low"]),
        0.0,
        1.0,
    )
    dilated = _dilate_mask(solid, ocfg["outer_radius_px"])
    fg_a = arr[..., 3:4]
    bg_a = dilated[..., None]
    combined_a = np.clip(fg_a + bg_a * (1.0 - fg_a), 0.0, 1.0)
    safe_a = np.where(combined_a > 1e-5, combined_a, 1.0)

    out = np.zeros_like(arr)
    out[..., :3] = (
        arr[..., :3] * fg_a + ink_col[None, None, :] * bg_a * (1.0 - fg_a)
    ) / safe_a
    out[..., 3:4] = combined_a
    return out


def build_windup_giant_core_frame(frame_idx):
    """Build one frame of Windup Giant's glowing clockwork-iris cel core."""
    pcfg = STYLE["pulse"]["windup"]
    phase = math.tau * frame_idx / float(FRAME_COUNT)
    # Smooth symmetric loop: 0 at frame 0, peaks at frame 3, wraps smoothly to frame 0.
    pulse = 0.5 - 0.5 * math.cos(phase)
    # Seamless 6-fold gear rotation across 6 frames.
    gear_rot = (math.tau / pcfg["gear_teeth"]) * (frame_idx / float(FRAME_COUNT))
    star_rot = -gear_rot + math.pi / pcfg["star_rays"]

    outer_s = pcfg["base_scale"] + pcfg["scale_amp"] * pulse
    core_s = 1.0 + pcfg["core_scale_amp"] * pulse
    glow_str = pcfg["glow_base"] + pcfg["glow_amp"] * pulse

    ink = make_emission_material("Ink", "ink", 1.0, backface_cull=True)
    ink_solid = make_emission_material("InkSolid", "ink", 1.0, backface_cull=False)
    pink_toon = make_toon_material("HotPinkToon", "hot_pink", emission_boost=0.25 + 0.35 * pulse)
    yellow_emit = make_emission_material(
        "YellowGlow",
        "sunny_bright" if pulse > 0.65 else "sunny_yellow",
        strength=1.10 + 0.55 * pulse,
    )
    cyan_emit = make_emission_material(
        "CyanGlow",
        "cyan_bright" if pulse > 0.70 else "cyan",
        strength=glow_str,
    )
    white_emit = make_emission_material("WhiteCore", "white", strength=1.50 + 0.85 * pulse)

    # 1. Outer hot-pink 6-tooth clockwork bezel gear (rotates smoothly)
    _gear_ring_xz(
        "ClockworkBezel",
        r_outer=1.06 * outer_s,
        r_root=0.86 * outer_s,
        teeth=pcfg["gear_teeth"],
        rot_rad=gear_rot,
        depth=0.22,
        mat=pink_toon,
        ink_mat=ink,
        loc=(0.0, 0.14, 0.0),
        outline=True,
        thickness=0.045,
    )

    # 2. Heavy black ink socket divider ring so inner core pops like a cartoon jewel
    _disk_xz(
        "InkSocketRing",
        radius=0.77 * outer_s,
        depth=0.16,
        mat=ink_solid,
        ink_mat=None,
        loc=(0.0, 0.02, 0.0),
        segments=40,
        outline=False,
    )

    # 3. Blazing sunny-yellow cel iris ring
    _disk_xz(
        "YellowIrisRing",
        radius=0.67 * outer_s,
        depth=0.14,
        mat=yellow_emit,
        ink_mat=None,
        loc=(0.0, -0.08, 0.0),
        segments=40,
        outline=False,
    )

    # 4. Electric cyan 6-point starburst expanding smoothly with pulse
    _star_xz(
        "CyanStarburst",
        r_outer=0.58 * core_s * pcfg["base_scale"],
        r_inner=0.36 * core_s * pcfg["base_scale"],
        points=pcfg["star_rays"],
        rot_rad=star_rot,
        depth=0.12,
        mat=cyan_emit,
        ink_mat=ink,
        loc=(0.0, -0.18, 0.0),
        outline=True,
        thickness=0.028,
    )

    # 5. Scorching white incandescent inner core orb
    _sphere(
        "WhiteHotCore",
        loc=(0.0, -0.32, 0.0),
        scale=(0.28 * core_s, 0.12, 0.28 * core_s),
        mat=white_emit,
        ink_mat=None,
        outline=False,
    )

    # 6. Crisp upper-left cartoon specular glint dot (fixed upper-left key light cue)
    _sphere(
        "ToonGlint",
        loc=(-0.22 * outer_s, -0.44, 0.22 * outer_s),
        scale=(0.095, 0.06, 0.095),
        mat=white_emit,
        ink_mat=None,
        outline=False,
    )


def build_ink_tyrant_core_frame(frame_idx):
    """Build one frame of Ink Tyrant's glowing comic starburst tyrant-eye cel core."""
    pcfg = STYLE["pulse"]["tyrant"]
    phase = math.tau * frame_idx / float(FRAME_COUNT)
    pulse = 0.5 - 0.5 * math.cos(phase)
    wobble = math.radians(pcfg["wobble_deg"]) * math.sin(phase)

    outer_s = pcfg["base_scale"] + pcfg["scale_amp"] * pulse
    core_s = 1.0 + pcfg["core_scale_amp"] * pulse
    glow_str = pcfg["glow_base"] + pcfg["glow_amp"] * pulse

    ink = make_emission_material("Ink", "ink", 1.0, backface_cull=True)
    ink_solid = make_emission_material("InkSolid", "ink", 1.0, backface_cull=False)
    pink_emit = make_emission_material(
        "HotPinkBurst",
        "hot_pink_bright" if pulse > 0.65 else "hot_pink",
        strength=1.12 + 0.58 * pulse,
    )
    yellow_toon = make_toon_material(
        "SunnyYellowToon",
        "sunny_bright" if pulse > 0.70 else "sunny_yellow",
        emission_boost=0.45 + 0.45 * pulse,
    )
    cyan_emit = make_emission_material(
        "CyanRing",
        "cyan_bright" if pulse > 0.65 else "cyan",
        strength=glow_str,
    )
    white_emit = make_emission_material("WhiteSlit", "white", strength=1.55 + 0.90 * pulse)

    # 1. Outer hot-pink 8-point comic energy starburst (pulses & rocks slightly)
    _star_xz(
        "TyrantOuterBurst",
        r_outer=1.08 * outer_s,
        r_inner=0.76 * outer_s,
        points=pcfg["petals"],
        rot_rad=wobble + math.pi / 8.0,
        depth=0.22,
        mat=pink_emit,
        ink_mat=ink,
        loc=(0.0, 0.16, 0.0),
        outline=True,
        thickness=0.045,
    )

    # 2. Bold black ink cartoon iris outline ring
    _disk_xz(
        "TyrantInkRing",
        radius=0.74 * outer_s,
        depth=0.16,
        mat=ink_solid,
        ink_mat=None,
        loc=(0.0, 0.04, 0.0),
        segments=40,
        outline=False,
    )

    # 3. Blazing sunny-yellow tyrant eye body
    _disk_xz(
        "TyrantYellowIris",
        radius=0.65 * outer_s,
        depth=0.14,
        mat=yellow_toon,
        ink_mat=None,
        loc=(0.0, -0.06, 0.0),
        segments=40,
        outline=False,
    )

    # 4. Electric cyan energy halo ring inside the yellow eye
    _disk_xz(
        "TyrantCyanCore",
        radius=0.44 * core_s * pcfg["base_scale"],
        depth=0.12,
        mat=cyan_emit,
        ink_mat=ink,
        loc=(0.0, -0.18, 0.0),
        segments=36,
        outline=True,
        thickness=0.030,
    )

    # 5. Fierce incandescent white diamond/slit pupil (widens on peak pulse)
    slit_rx = (0.18 + 0.10 * pulse) * core_s
    slit_rz = (0.36 + 0.06 * pulse) * core_s
    _star_xz(
        "TyrantWhiteSlit",
        r_outer=slit_rz,
        r_inner=slit_rx,
        points=4,
        rot_rad=0.0,
        depth=0.10,
        mat=white_emit,
        ink_mat=None,
        loc=(0.0, -0.30, 0.0),
        outline=False,
    )

    # 6. Crisp upper-left cartoon highlight dot
    _sphere(
        "TyrantGlint",
        loc=(-0.24 * outer_s, -0.42, 0.24 * outer_s),
        scale=(0.095, 0.06, 0.095),
        mat=white_emit,
        ink_mat=None,
        outline=False,
    )


BUILDERS = {
    "boss_windup_giant_core": build_windup_giant_core_frame,
    "boss_ink_tyrant_core": build_ink_tyrant_core_frame,
}


def render_core_strip(key):
    """Render all 6 frames of a core sprite and stitch them into a 318x53 horizontal strip."""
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
            arr = apply_toon_ink_outline(arr)
            x0 = i * FRAME_WIDTH
            strip[:, x0 : x0 + FRAME_WIDTH, :] = arr

    out_l4 = level4_path(key)
    out_l1 = extras_path(key)
    extras_build.write_image(out_l4, strip)
    shutil.copy2(out_l4, out_l1)
    print(f"[level4-cores] rendered {key} ({STRIP_SIZE[0]}x{STRIP_SIZE[1]}) -> {out_l4}", flush=True)
    print(f"[level4-cores] copied identical strip -> {out_l1}", flush=True)
    return strip


def _crop_boss_eye(boss_arr, eye_xy, crop_size):
    """Crop a square region centered on eye_xy from boss_arr (padded with transparency if needed)."""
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
        out[dst_y0 : dst_y0 + copy_h, dst_x0 : dst_x0 + copy_w, :] = boss_arr[
            sy0 : sy0 + copy_h, sx0 : sx0 + copy_w, :
        ]
    return out


def build_contact_sheet(strips):
    """Assemble 1180x736 contact sheet showing all 6 frames at 1x and 3x over matching boss crops."""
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

    # Rich Cel Shock violet gradient backdrop with subtle comic grid lines
    t = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    bg_bot = np.array(hex_to_srgb_rgb("sheet_bg_bot"), dtype=np.float32)
    bg_top = np.array(hex_to_srgb_rgb("sheet_bg_top"), dtype=np.float32)
    canvas[..., :3] = bg_bot * (1.0 - t) + bg_top * t
    canvas[..., 3] = 1.0

    grid_col = np.array(hex_to_srgb_rgb("sheet_grid"), dtype=np.float32) * 0.25
    for y in range(28, height - 20, 48):
        canvas[y : y + 1, :, :3] = np.clip(canvas[y : y + 1, :, :3] + grid_col, 0.0, 1.0)

    pink_bar = np.array(hex_to_srgb_rgb("hot_pink"), dtype=np.float32)
    cyan_bar = np.array(hex_to_srgb_rgb("cyan"), dtype=np.float32)
    yellow_bar = np.array(hex_to_srgb_rgb("sunny_yellow"), dtype=np.float32)

    # Two sections: top = Windup Giant core, bottom = Ink Tyrant core
    section_h = (height - 2 * my - sec_gap) // 2
    keys_order = ("boss_windup_giant_core", "boss_ink_tyrant_core")
    trim_cols = (pink_bar, cyan_bar)

    for sec_idx, key in enumerate(keys_order):
        meta = ASSETS[key]
        strip = strips[key]
        boss_path = os.path.join(SCRIPT_DIR, meta["boss_sprite"])
        boss_arr = extras_build.image_array(boss_path)

        # In extras_build.image_array, row 0 is the bottom of the image (Blender convention).
        # Convert top-down eye_y to bottom-up row index for cropping.
        bh = boss_arr.shape[0]
        eye_x, eye_y_top = meta["boss_eye_px"]
        eye_xy_bu = (eye_x, bh - 1 - eye_y_top)

        crop_1x = _crop_boss_eye(boss_arr, eye_xy_bu, t1)
        crop_3x_src = _crop_boss_eye(boss_arr, eye_xy_bu, int(round(t3 / float(s3))))
        crop_3x = extras_build.resize_nearest(crop_3x_src, t3, t3)

        # Bottom-up y coordinates: section 0 goes on top, section 1 on bottom.
        if sec_idx == 0:
            sec_y0 = height - my - section_h
        else:
            sec_y0 = my
        sec_y1 = sec_y0 + section_h

        # Section backdrop panel
        extras_build.draw_rect(canvas, mx - 8, sec_y0, width - mx + 8, sec_y1, (0.05, 0.03, 0.12, 0.45))
        canvas[sec_y1 - 3 : sec_y1, mx - 8 : width - mx + 8, :3] = trim_cols[sec_idx]
        canvas[sec_y0 : sec_y0 + 3, mx - 8 : width - mx + 8, :3] = yellow_bar

        # Upper sub-row inside section: 6 frames at 1x over 66x66 boss eye crop + raw 318x53 strip on the right
        row1_y = sec_y1 - 16 - t1
        for i in range(FRAME_COUNT):
            frame = strip[:, i * FRAME_WIDTH : (i + 1) * FRAME_WIDTH, :]
            tx = mx + i * (t1 + g1)
            extras_build.draw_rect(canvas, tx - 2, row1_y - 2, tx + t1 + 2, row1_y + t1 + 2, (0.08, 0.06, 0.18, 0.80))
            extras_build.composite(canvas, crop_1x, tx, row1_y)
            ox = tx + (t1 - FRAME_WIDTH) // 2
            oy = row1_y + (t1 - FRAME_HEIGHT) // 2
            extras_build.composite(canvas, frame, ox, oy)

        # Raw 1x 318x53 strip preview beside the 1x over-boss tiles
        raw_x = width - mx - STRIP_SIZE[0] - 6
        raw_y = row1_y + (t1 - FRAME_HEIGHT) // 2
        extras_build.draw_rect(
            canvas,
            raw_x - 4,
            raw_y - 4,
            raw_x + STRIP_SIZE[0] + 4,
            raw_y + STRIP_SIZE[1] + 4,
            (0.06, 0.04, 0.14, 0.85),
        )
        extras_build.composite(canvas, strip, raw_x, raw_y)

        # Lower sub-row inside section: all 6 frames at 3x (159x159) over 172x172 3x boss eye crop
        row3_y = sec_y0 + 16
        total_3x_w = FRAME_COUNT * t3 + (FRAME_COUNT - 1) * g3
        start_3x_x = (width - total_3x_w) // 2
        f3_w = FRAME_WIDTH * s3
        f3_h = FRAME_HEIGHT * s3
        for i in range(FRAME_COUNT):
            frame = strip[:, i * FRAME_WIDTH : (i + 1) * FRAME_WIDTH, :]
            frame_3x = extras_build.resize_nearest(frame, f3_w, f3_h)
            tx = start_3x_x + i * (t3 + g3)
            extras_build.draw_rect(canvas, tx - 2, row3_y - 2, tx + t3 + 2, row3_y + t3 + 2, (0.08, 0.06, 0.18, 0.85))
            extras_build.composite(canvas, crop_3x, tx, row3_y)
            ox = tx + (t3 - f3_w) // 2
            oy = row3_y + (t3 - f3_h) // 2
            extras_build.composite(canvas, frame_3x, ox, oy)

    extras_build.write_image(contact_path(), canvas)
    print(f"[level4-cores] wrote contact sheet -> {contact_path()}", flush=True)


def main():
    t0 = time.monotonic()
    os.makedirs(LEVEL4_OUT, exist_ok=True)
    os.makedirs(LEVEL1_EXTRAS_OUT, exist_ok=True)
    strips = {}
    for key in ("boss_windup_giant_core", "boss_ink_tyrant_core"):
        strips[key] = render_core_strip(key)
    build_contact_sheet(strips)
    elapsed = time.monotonic() - t0
    print(f"[level4-cores] complete in {elapsed:.2f}s", flush=True)


if __name__ == "__main__":
    main()
