"""Procedural Level 3 end-boss 'Heart of the Vein' (352x320) + Neon copy & contact sheet.

Builds:
  - assets/level3/boss_heart_of_the_vein.png (352x320, RGBA 8-bit, facing +X):
      Blood Flesh style — giant anatomical beating heart wrapped in pulsing
      arteries, three thick artery stumps that read as separate targets,
      glistening wet highlights, dark maroon myocardium with hot crimson and
      bile-amber glow, and a dark outline so it reads over red backgrounds.
  - assets/level1/extras/boss_heart_of_the_vein.png (352x320, RGBA 8-bit, facing +X):
      Neon Synthwave style — exact same silhouette with dark indigo hull and
      magenta/crimson neon rim glow, pulsing neon arteries, and hot target cores.
  - assets/level3/boss_contact.png:
      Side-by-side contact sheet displaying both renders over contrasting
      Level 3 blood-red and Level 1 synthwave panels.

Imports shared helpers from assets/level1/_shared/neon_style.py and
assets/level1/extras/build.py without modifying them.

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level3/build_boss.py
"""
import copy
import math
import os
import random
import sys
import time

import bpy
import numpy as np
from mathutils import Matrix, Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, "..", ".."))
L1_EXTRAS_DIR = os.path.join(REPO_ROOT, "assets", "level1", "extras")
L1_SHARED_DIR = os.path.join(REPO_ROOT, "assets", "level1", "_shared")

for _p in (L1_EXTRAS_DIR, L1_SHARED_DIR):
    if _p not in sys.path:
        sys.path.insert(0, _p)

import build as extras_build  # noqa: E402
import neon_style  # noqa: E402

SEED = 3808
ASSET_KEY = "boss_heart_of_the_vein"
SPRITE_SIZE = (352, 320)
CONTACT_SHEET_NAME = "boss_contact.png"

OUT_LEVEL3 = os.environ.get("LEVEL3_OUT") or SCRIPT_DIR
OUT_LEVEL1_EXTRAS = os.environ.get("LEVEL1_EXTRAS_OUT") or L1_EXTRAS_DIR

ASSETS = {
    ASSET_KEY: {"kind": "sprite", "size": SPRITE_SIZE},
}

# Shared framing: 352x320 has 1.10 aspect ratio -> 5.50 x 5.00 world units.
CAMERA_FRAME = (5.50, 5.00)
CAMERA_MARGIN = 1.04
CAMERA_DISTANCE = 18.0

STYLE = copy.deepcopy(neon_style.STYLE)
STYLE["camera"]["frames"][ASSET_KEY] = CAMERA_FRAME
STYLE["blood"] = {
    "palette": {
        "void": (0.020, 0.003, 0.006, 1.0),
        "outline": (0.032, 0.004, 0.008, 1.0),
        "maroon_deep": (0.055, 0.004, 0.009, 1.0),
        "maroon_mid": (0.135, 0.010, 0.018, 1.0),
        "maroon_wet": (0.20, 0.016, 0.026, 1.0),
        "artery_wall": (0.18, 0.011, 0.022, 1.0),
        "collar_flesh": (0.095, 0.007, 0.014, 1.0),
        "crimson_hot": (1.00, 0.055, 0.080, 1.0),
        "bile_amber": (1.00, 0.62, 0.045, 1.0),
        "bile_hot": (1.00, 0.90, 0.34, 1.0),
        "wet_spec": (1.00, 0.86, 0.84, 1.0),
    },
    "render": {
        "engine": "BLENDER_EEVEE_NEXT",
        "samples": 8,
        "glare_threshold": 1.35,
        "glare_size": 5,
        "glare_mix": -0.55,
    },
    "outline_px": 3,
    "outline_alpha_thresh": 0.14,
}

STYLE["neon_boss"] = {
    "palette": {
        "hull_base": (0.014, 0.006, 0.038, 1.0),
        "hull_deep": (0.008, 0.003, 0.024, 1.0),
        "rim_magenta": (1.00, 0.020, 0.72, 1.0),
        "rim_crimson": (1.00, 0.040, 0.20, 1.0),
        "artery_glow": (1.00, 0.030, 0.44, 1.0),
        "vein_cyan": (0.00, 0.92, 1.00, 1.0),
        "core_amber": (1.00, 0.30, 0.04, 1.0),
        "core_white": (1.00, 0.92, 0.96, 1.0),
    },
    "render": {
        "engine": "BLENDER_EEVEE_NEXT",
        "samples": 4,
        "glare_threshold": 0.85,
        "glare_size": 6,
        "glare_mix": -0.38,
    },
    "rim_px": 2,
}

STYLE["contact_sheet"] = {
    "size": (1280, 640),
    "margin": 44,
    "sprite_scale": 1.45,
}

# Three distinct targetable artery stumps (base_pt -> mid_pt -> tip_pt, base_r, tip_r)
# Positioned to read clearly as 3 separate targets around the heart silhouette:
#   1. Superior Aortic Arch Stump (upper-forward)
#   2. Anterior Coronary/Pulmonary Cannon Stump (mid-forward, pointing +X)
#   3. Inferior Ventral Artery Stump (lower-forward)
ARTERY_STUMPS = (
    {
        "name": "stump_superior",
        "points": [
            (-0.18, -0.05, 0.72),
            (0.06, -0.10, 1.38),
            (0.56, -0.14, 1.72),
            (0.98, -0.16, 1.74),
        ],
        "radii": [0.46, 0.40, 0.36, 0.42],
        "ring_fracs": (0.42, 0.68, 0.90),
    },
    {
        "name": "stump_anterior",
        "points": [
            (0.74, -0.08, 0.14),
            (1.24, -0.12, 0.16),
            (1.68, -0.15, 0.14),
            (2.04, -0.16, 0.10),
        ],
        "radii": [0.44, 0.38, 0.34, 0.40],
        "ring_fracs": (0.40, 0.68, 0.90),
    },
    {
        "name": "stump_inferior",
        "points": [
            (-0.08, -0.05, -0.78),
            (0.18, -0.10, -1.36),
            (0.60, -0.14, -1.66),
            (0.98, -0.16, -1.66),
        ],
        "radii": [0.44, 0.38, 0.34, 0.40],
        "ring_fracs": (0.42, 0.68, 0.90),
    },
)

# Rear venous roots (-X) to anchor the organic silhouette and balance horizontal center
REAR_ROOTS = (
    {
        "name": "rear_root_upper",
        "points": [
            (-0.78, 0.04, 0.62),
            (-1.38, 0.06, 0.96),
            (-1.90, 0.10, 0.92),
        ],
        "radii": [0.34, 0.24, 0.15],
    },
    {
        "name": "rear_root_mid",
        "points": [
            (-1.02, 0.02, 0.04),
            (-1.62, 0.06, 0.08),
            (-2.08, 0.12, -0.06),
        ],
        "radii": [0.38, 0.26, 0.14],
    },
    {
        "name": "rear_root_lower",
        "points": [
            (-0.82, 0.04, -0.66),
            (-1.40, 0.08, -0.96),
            (-1.86, 0.12, -0.90),
        ],
        "radii": [0.32, 0.22, 0.14],
    },
)


def _catmull_rom(points, samples_per_seg=8):
    """Smoothly interpolate 3D control points with clamped endpoints."""
    pts = [Vector(p) for p in points]
    if len(pts) < 2:
        return pts
    ext = [pts[0]] + pts + [pts[-1]]
    out = []
    for i in range(len(pts) - 1):
        p0, p1, p2, p3 = ext[i], ext[i + 1], ext[i + 2], ext[i + 3]
        steps = samples_per_seg if i < len(pts) - 2 else samples_per_seg + 1
        for s in range(steps):
            t = s / float(samples_per_seg)
            t2 = t * t
            t3 = t2 * t
            pos = 0.5 * (
                (2.0 * p1)
                + (-p0 + p2) * t
                + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
                + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
            )
            out.append(pos)
    return out


def _interp_list(values, count):
    if count <= 1:
        return [values[0]]
    out = []
    n = len(values) - 1
    for i in range(count):
        u = i / float(count - 1) * n
        idx = min(int(u), n - 1)
        frac = u - idx
        out.append(values[idx] * (1.0 - frac) + values[idx + 1] * frac)
    return out


def _set_smooth(mesh):
    for poly in mesh.polygons:
        poly.use_smooth = True


def _create_organic_lobe(
    name,
    center,
    radii,
    mat,
    u_segs=32,
    v_segs=20,
    tilt_rad=0.0,
    taper_x=0.0,
    bulge_z=0.0,
    rib_amp=0.04,
    rib_freq=6.0,
    seed_offset=0.0,
):
    """Create a smooth, organically sculpted 3D heart chamber lobe."""
    cx, cy, cz = center
    rx, ry, rz = radii
    ct, st = math.cos(tilt_rad), math.sin(tilt_rad)

    verts = []
    for iv in range(v_segs + 1):
        phi = -math.pi * 0.5 + math.pi * iv / float(v_segs)
        cp = math.cos(phi)
        sp = math.sin(phi)
        for iu in range(u_segs):
            theta = math.tau * iu / float(u_segs)
            cth = math.cos(theta)
            sth = math.sin(theta)

            # Base ellipsoid coords
            lx = cp * cth * rx
            ly = cp * sth * ry
            lz = sp * rz

            # Organic tapering toward +X (heart apex) and muscular bulges
            nx = lx / max(rx, 1e-4)
            nz = lz / max(rz, 1e-4)
            scale = 1.0 - taper_x * max(0.0, nx) + bulge_z * math.sin(nz * math.pi * 0.5)
            # Muscular striations + organic lobing
            ridge = rib_amp * math.sin(theta * rib_freq + phi * 2.5 + seed_offset) * (0.4 + 0.6 * cp)
            ridge += (rib_amp * 0.65) * math.cos(phi * 5.0 - theta * 3.0 + seed_offset * 1.7)
            r_mult = max(0.45, scale + ridge)

            lx *= r_mult
            ly *= r_mult
            lz *= r_mult

            # Rotate in XZ plane
            wx = lx * ct - lz * st + cx
            wz = lx * st + lz * ct + cz
            wy = ly + cy
            verts.append((wx, wy, wz))

    faces = []
    for iv in range(v_segs):
        row0 = iv * u_segs
        row1 = (iv + 1) * u_segs
        for iu in range(u_segs):
            iu_next = (iu + 1) % u_segs
            faces.append((row0 + iu, row0 + iu_next, row1 + iu_next, row1 + iu))

    mesh = bpy.data.meshes.new(name + "_mesh")
    mesh.from_pydata(verts, [], faces)
    _set_smooth(mesh)
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def _create_tube_mesh(name, spine_pts, radii, mat, radial_segs=18, cap_start=True, cap_end=False, hollow_end=False):
    """Build a smooth 3D tubular artery/stump mesh along spine_pts with variable radius."""
    n_pts = len(spine_pts)
    verts = []
    rings = []

    prev_up = Vector((0.0, 1.0, 0.0))
    for i, pos in enumerate(spine_pts):
        if i == 0:
            tangent = (spine_pts[1] - spine_pts[0]).normalized()
        elif i == n_pts - 1:
            tangent = (spine_pts[-1] - spine_pts[-2]).normalized()
        else:
            tangent = (spine_pts[i + 1] - spine_pts[i - 1]).normalized()
        if tangent.length < 1e-6:
            tangent = Vector((1.0, 0.0, 0.0))

        # Parallel-transport frame to avoid twist
        up = prev_up - tangent * prev_up.dot(tangent)
        if up.length < 1e-4:
            up = Vector((0.0, 0.0, 1.0)) - tangent * tangent.z
        up.normalize()
        prev_up = up
        side = tangent.cross(up).normalized()

        rad = radii[i]
        ring_idx = []
        for s in range(radial_segs):
            ang = math.tau * s / float(radial_segs)
            # Subtle organic arterial ribbing
            rib = 1.0 + 0.04 * math.sin(ang * 5.0 + i * 0.45)
            offset = (side * math.cos(ang) + up * math.sin(ang)) * (rad * rib)
            ring_idx.append(len(verts))
            verts.append(tuple(pos + offset))
        rings.append(ring_idx)

    faces = []
    for i in range(n_pts - 1):
        r0 = rings[i]
        r1 = rings[i + 1]
        for s in range(radial_segs):
            sn = (s + 1) % radial_segs
            faces.append((r0[s], r0[sn], r1[sn], r1[s]))

    if cap_start:
        c_idx = len(verts)
        verts.append(tuple(spine_pts[0]))
        r0 = rings[0]
        for s in range(radial_segs):
            sn = (s + 1) % radial_segs
            faces.append((c_idx, r0[sn], r0[s]))

    if hollow_end:
        # Inward lip so the artery stump reads as a thick hollow fleshy target mouth
        tip_pos = spine_pts[-1]
        tangent = (spine_pts[-1] - spine_pts[-2]).normalized()
        up = prev_up
        side = tangent.cross(up).normalized()
        inner_r = radii[-1] * 0.58
        in_ring = []
        for s in range(radial_segs):
            ang = math.tau * s / float(radial_segs)
            offset = (side * math.cos(ang) + up * math.sin(ang)) * inner_r
            in_ring.append(len(verts))
            verts.append(tuple(tip_pos - tangent * 0.14 + offset))
        outer_r = rings[-1]
        for s in range(radial_segs):
            sn = (s + 1) % radial_segs
            faces.append((outer_r[s], outer_r[sn], in_ring[sn], in_ring[s]))
        c_idx = len(verts)
        verts.append(tuple(tip_pos - tangent * 0.22))
        for s in range(radial_segs):
            sn = (s + 1) % radial_segs
            faces.append((in_ring[s], in_ring[sn], c_idx))
    elif cap_end:
        c_idx = len(verts)
        verts.append(tuple(spine_pts[-1]))
        rn = rings[-1]
        for s in range(radial_segs):
            sn = (s + 1) % radial_segs
            faces.append((rn[s], rn[sn], c_idx))

    mesh = bpy.data.meshes.new(name + "_mesh")
    mesh.from_pydata(verts, [], faces)
    _set_smooth(mesh)
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def _create_torus_collar(name, center, tangent, major_r, minor_r, mat, segs_u=20, segs_v=10):
    """Create a muscular sphincter/collar ring around an artery stump."""
    t = tangent.normalized()
    ref = Vector((0.0, 1.0, 0.0))
    if abs(t.dot(ref)) > 0.9:
        ref = Vector((0.0, 0.0, 1.0))
    side = t.cross(ref).normalized()
    up = side.cross(t).normalized()

    verts = []
    for iu in range(segs_u):
        au = math.tau * iu / float(segs_u)
        radial = side * math.cos(au) + up * math.sin(au)
        ring_center = center + radial * major_r
        for iv in range(segs_v):
            av = math.tau * iv / float(segs_v)
            pt = ring_center + radial * (math.cos(av) * minor_r) + t * (math.sin(av) * minor_r)
            verts.append(tuple(pt))

    faces = []
    for iu in range(segs_u):
        iu_n = (iu + 1) % segs_u
        for iv in range(segs_v):
            iv_n = (iv + 1) % segs_v
            a = iu * segs_v + iv
            b = iu_n * segs_v + iv
            c = iu_n * segs_v + iv_n
            d = iu * segs_v + iv_n
            faces.append((a, b, c, d))

    mesh = bpy.data.meshes.new(name + "_mesh")
    mesh.from_pydata(verts, [], faces)
    _set_smooth(mesh)
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def _create_lumen_disc(name, center, tangent, radius, mat, segs=20):
    """Create a glowing circular lumen plug inside an artery stump mouth."""
    t = tangent.normalized()
    ref = Vector((0.0, 1.0, 0.0))
    if abs(t.dot(ref)) > 0.9:
        ref = Vector((0.0, 0.0, 1.0))
    side = t.cross(ref).normalized()
    up = side.cross(t).normalized()

    verts = [tuple(center + t * 0.06)]
    for i in range(segs):
        ang = math.tau * i / float(segs)
        pt = center + (side * math.cos(ang) + up * math.sin(ang)) * radius
        verts.append(tuple(pt))
    faces = [(0, i + 1, (i + 1) % segs + 1) for i in range(segs)]
    mesh = bpy.data.meshes.new(name + "_mesh")
    mesh.from_pydata(verts, [], faces)
    _set_smooth(mesh)
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


# ---------------------------------------------------------------------------
# Materials: Blood Flesh (Level 3) and Neon Synthwave (Level 1 extras)
# ---------------------------------------------------------------------------

def _blood_wet_flesh_mat(name, base_rgba, dark_rgba, roughness=0.14, coat=1.0, emit_rgba=None, emit_strength=0.0, bump_scale=6.0, bump_strength=0.22):
    """Glistening wet organic flesh material with procedural cellular bump & clearcoat."""
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()

    out = nodes.new("ShaderNodeOutputMaterial")
    bsdf = nodes.new("ShaderNodeBsdfPrincipled")

    tex_coord = nodes.new("ShaderNodeTexCoord")
    noise = nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = bump_scale
    noise.inputs["Detail"].default_value = 4.5
    noise.inputs["Roughness"].default_value = 0.55

    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.28
    ramp.color_ramp.elements[0].color = dark_rgba
    ramp.color_ramp.elements[1].position = 0.78
    ramp.color_ramp.elements[1].color = base_rgba

    bump = nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = bump_strength
    bump.inputs["Distance"].default_value = 0.06

    bsdf.inputs["Metallic"].default_value = 0.04
    bsdf.inputs["Roughness"].default_value = roughness
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.85
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = coat
    if "Coat Roughness" in bsdf.inputs:
        bsdf.inputs["Coat Roughness"].default_value = 0.06
    if "Subsurface Weight" in bsdf.inputs:
        bsdf.inputs["Subsurface Weight"].default_value = 0.18
    if emit_rgba is not None and emit_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = emit_rgba
        bsdf.inputs["Emission Strength"].default_value = emit_strength

    links.new(tex_coord.outputs["Object"], noise.inputs["Vector"])
    links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
    links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    links.new(noise.outputs["Fac"], bump.inputs["Height"])
    links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def _emission_mat(name, rgba, strength):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    emit = nodes.new("ShaderNodeEmission")
    emit.inputs["Color"].default_value = rgba
    emit.inputs["Strength"].default_value = strength
    mat.node_tree.links.new(emit.outputs["Emission"], out.inputs["Surface"])
    return mat


def _neon_rim_hull_mat(name, base_rgba, rim_rgba, rim_power=2.2, rim_strength=6.2):
    """Dark neon hull with bright magenta/crimson Fresnel rim glow."""
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()

    out = nodes.new("ShaderNodeOutputMaterial")
    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = base_rgba
    bsdf.inputs["Metallic"].default_value = 0.25
    bsdf.inputs["Roughness"].default_value = 0.28

    lw = nodes.new("ShaderNodeLayerWeight")
    lw.inputs["Blend"].default_value = 0.28

    power = nodes.new("ShaderNodeMath")
    power.operation = "POWER"
    power.inputs[1].default_value = rim_power

    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.32
    ramp.color_ramp.elements[0].color = (0.04, 0.005, 0.08, 1.0)
    ramp.color_ramp.elements[1].position = 0.78
    ramp.color_ramp.elements[1].color = rim_rgba

    mult = nodes.new("ShaderNodeMath")
    mult.operation = "MULTIPLY"
    mult.inputs[1].default_value = rim_strength

    links.new(lw.outputs["Facing"], power.inputs[0])
    links.new(power.outputs["Value"], ramp.inputs["Fac"])
    links.new(power.outputs["Value"], mult.inputs[0])
    links.new(ramp.outputs["Color"], bsdf.inputs["Emission Color"])
    links.new(mult.outputs["Value"], bsdf.inputs["Emission Strength"])
    links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def make_blood_materials():
    p = STYLE["blood"]["palette"]
    return {
        "heart_main": _blood_wet_flesh_mat(
            "blood_heart_main", p["maroon_mid"], p["maroon_deep"],
            roughness=0.14, coat=1.0, emit_rgba=p["crimson_hot"], emit_strength=0.04,
            bump_scale=5.5, bump_strength=0.26,
        ),
        "heart_wet": _blood_wet_flesh_mat(
            "blood_heart_wet", p["maroon_wet"], p["maroon_mid"],
            roughness=0.10, coat=1.0, emit_rgba=p["crimson_hot"], emit_strength=0.06,
            bump_scale=7.0, bump_strength=0.20,
        ),
        "stump_wall": _blood_wet_flesh_mat(
            "blood_stump_wall", p["artery_wall"], p["maroon_deep"],
            roughness=0.13, coat=1.0, emit_rgba=p["crimson_hot"], emit_strength=0.08,
            bump_scale=6.5, bump_strength=0.24,
        ),
        "collar": _blood_wet_flesh_mat(
            "blood_collar", p["collar_flesh"], p["outline"],
            roughness=0.16, coat=0.95, emit_rgba=p["crimson_hot"], emit_strength=0.05,
            bump_scale=8.0, bump_strength=0.18,
        ),
        "artery_pulse": _emission_mat("blood_artery_pulse", p["crimson_hot"], 2.4),
        "vein_amber": _emission_mat("blood_vein_amber", p["bile_amber"], 3.0),
        "lumen_outer": _emission_mat("blood_lumen_outer", p["crimson_hot"], 3.2),
        "lumen_inner": _emission_mat("blood_lumen_inner", p["bile_amber"], 4.5),
        "lumen_hot": _emission_mat("blood_lumen_hot", p["bile_hot"], 6.5),
        "root_flesh": _blood_wet_flesh_mat(
            "blood_root_flesh", p["maroon_deep"], p["outline"],
            roughness=0.18, coat=0.90, emit_rgba=p["crimson_hot"], emit_strength=0.03,
            bump_scale=5.0, bump_strength=0.22,
        ),
    }


def make_neon_materials():
    p = STYLE["neon_boss"]["palette"]
    return {
        "heart_main": _neon_rim_hull_mat("neon_heart_main", p["hull_base"], p["rim_magenta"], rim_power=3.0, rim_strength=6.5),
        "heart_wet": _neon_rim_hull_mat("neon_heart_wet", p["hull_deep"], p["rim_crimson"], rim_power=2.8, rim_strength=7.0),
        "stump_wall": _neon_rim_hull_mat("neon_stump_wall", p["hull_base"], p["rim_crimson"], rim_power=2.6, rim_strength=7.5),
        "collar": _emission_mat("neon_collar", p["rim_magenta"], 7.5),
        "artery_pulse": _emission_mat("neon_artery_pulse", p["rim_crimson"], 8.5),
        "vein_amber": _emission_mat("neon_vein_amber", p["artery_glow"], 9.0),
        "lumen_outer": _emission_mat("neon_lumen_outer", p["rim_magenta"], 9.5),
        "lumen_inner": _emission_mat("neon_lumen_inner", p["core_amber"], 11.0),
        "lumen_hot": _emission_mat("neon_lumen_hot", p["core_white"], 13.5),
        "root_flesh": _neon_rim_hull_mat("neon_root_flesh", p["hull_deep"], p["rim_magenta"], rim_power=3.2, rim_strength=5.5),
    }


# ---------------------------------------------------------------------------
# Shared 3D Heart Geometry (identical silhouette for Blood Flesh & Neon)
# ---------------------------------------------------------------------------

def build_heart_geometry(mats):
    """Construct the anatomical Heart of the Vein + 3 thick targetable artery stumps."""
    rng = random.Random(SEED)

    # 1. Primary ventricular myocardium (main muscular heart body tilted forward-right)
    _create_organic_lobe(
        "heart_left_ventricle",
        center=(-0.12, 0.0, -0.04),
        radii=(1.32, 0.98, 1.18),
        mat=mats["heart_main"],
        u_segs=36,
        v_segs=22,
        tilt_rad=-0.28,
        taper_x=0.18,
        bulge_z=0.10,
        rib_amp=0.045,
        rib_freq=7.0,
        seed_offset=rng.uniform(0.0, 6.28),
    )

    # 2. Forward-right ventricular apex bulge (gives directional +X heart silhouette)
    _create_organic_lobe(
        "heart_right_ventricle",
        center=(0.62, -0.14, -0.22),
        radii=(0.94, 0.76, 0.78),
        mat=mats["heart_wet"],
        u_segs=32,
        v_segs=20,
        tilt_rad=-0.36,
        taper_x=0.22,
        bulge_z=-0.06,
        rib_amp=0.040,
        rib_freq=6.0,
        seed_offset=rng.uniform(0.0, 6.28),
    )

    # 3. Upper-rear atrial muscular chamber (classic heart upper-left shoulder)
    _create_organic_lobe(
        "heart_dorsal_atrium",
        center=(-0.62, -0.06, 0.56),
        radii=(0.82, 0.72, 0.68),
        mat=mats["heart_wet"],
        u_segs=28,
        v_segs=18,
        tilt_rad=0.22,
        taper_x=0.06,
        bulge_z=0.08,
        rib_amp=0.042,
        rib_freq=5.0,
        seed_offset=rng.uniform(0.0, 6.28),
    )

    # 4. Lower-rear ventricular belly lobe
    _create_organic_lobe(
        "heart_ventral_lobe",
        center=(-0.54, -0.04, -0.66),
        radii=(0.76, 0.68, 0.62),
        mat=mats["heart_main"],
        u_segs=28,
        v_segs=18,
        tilt_rad=-0.18,
        taper_x=0.08,
        bulge_z=-0.06,
        rib_amp=0.038,
        rib_freq=6.0,
        seed_offset=rng.uniform(0.0, 6.28),
    )

    # 5. Rear venous anchor roots (-X) for silhouette depth & horizontal balance
    for root in REAR_ROOTS:
        spine = _catmull_rom(root["points"], samples_per_seg=7)
        radii = _interp_list(root["radii"], len(spine))
        _create_tube_mesh(
            root["name"], spine, radii, mats["root_flesh"],
            radial_segs=16, cap_start=True, cap_end=True, hollow_end=False,
        )

    # 6. Three thick targetable artery stumps (superior, anterior, inferior)
    for stump in ARTERY_STUMPS:
        spine = _catmull_rom(stump["points"], samples_per_seg=8)
        radii = _interp_list(stump["radii"], len(spine))
        _create_tube_mesh(
            stump["name"], spine, radii, mats["stump_wall"],
            radial_segs=22, cap_start=True, cap_end=False, hollow_end=True,
        )

        # Muscular sphincter collar rings along each stump so it pops as a target
        n_sp = len(spine)
        for r_idx, frac in enumerate(stump["ring_fracs"]):
            idx = max(1, min(n_sp - 2, int(frac * (n_sp - 1))))
            tan = (spine[min(n_sp - 1, idx + 1)] - spine[max(0, idx - 1)]).normalized()
            ring_mat = mats["collar"] if r_idx < 2 else mats["artery_pulse"]
            _create_torus_collar(
                f"{stump['name']}_collar_{r_idx}",
                spine[idx],
                tan,
                major_r=radii[idx] * 1.04,
                minor_r=0.075 if r_idx < 2 else 0.062,
                mat=ring_mat,
                segs_u=20,
                segs_v=10,
            )

        # Glowing arterial target lumen inside the stump mouth (slightly angled toward camera + +X)
        tip = spine[-1]
        tip_tan = (spine[-1] - spine[-2]).normalized()
        lumen_tan = (tip_tan + Vector((0.15, -0.55, 0.0))).normalized()
        _create_lumen_disc(f"{stump['name']}_lumen_outer", tip - tip_tan * 0.02, lumen_tan, radii[-1] * 0.72, mats["lumen_outer"])
        _create_lumen_disc(f"{stump['name']}_lumen_mid", tip + lumen_tan * 0.03, lumen_tan, radii[-1] * 0.46, mats["lumen_inner"])
        _create_lumen_disc(f"{stump['name']}_lumen_hot", tip + lumen_tan * 0.07, lumen_tan, radii[-1] * 0.22, mats["lumen_hot"])

    # 7. Pulsing beating cardiac core cleft / valve on the camera-facing myocardium (-Y)
    cleft_outer = _create_organic_lobe(
        "heart_core_outer",
        center=(0.24, -0.82, -0.02),
        radii=(0.42, 0.16, 0.56),
        mat=mats["lumen_outer"],
        u_segs=24,
        v_segs=14,
        tilt_rad=-0.26,
        rib_amp=0.03,
        rib_freq=4.0,
    )
    cleft_outer.scale = (1.0, 1.0, 1.0)
    _create_organic_lobe(
        "heart_core_amber",
        center=(0.28, -0.92, -0.02),
        radii=(0.24, 0.12, 0.36),
        mat=mats["lumen_inner"],
        u_segs=20,
        v_segs=12,
        tilt_rad=-0.26,
        rib_amp=0.02,
        rib_freq=4.0,
    )
    _create_organic_lobe(
        "heart_core_hot",
        center=(0.30, -0.98, -0.02),
        radii=(0.11, 0.09, 0.20),
        mat=mats["lumen_hot"],
        u_segs=16,
        v_segs=10,
        tilt_rad=-0.26,
        rib_amp=0.01,
        rib_freq=4.0,
    )

    # 8. Thick pulsing arteries & coronary veins wrapping across the heart face (-Y)
    wrapped_arteries = (
        # Upper-left to anterior stump coronary trunk (hot crimson)
        (
            "artery_coronary_upper",
            [
                (-1.18, -0.42, 0.54),
                (-0.56, -0.86, 0.68),
                (0.08, -0.98, 0.52),
                (0.74, -0.80, 0.28),
                (1.22, -0.44, 0.20),
            ],
            [0.065, 0.095, 0.105, 0.090, 0.065],
            "artery_pulse",
        ),
        # Lower-left to inferior stump coronary trunk (hot crimson)
        (
            "artery_coronary_lower",
            [
                (-1.12, -0.44, -0.48),
                (-0.50, -0.86, -0.66),
                (0.10, -0.94, -0.62),
                (0.54, -0.70, -0.96),
                (0.68, -0.42, -1.32),
            ],
            [0.060, 0.090, 0.098, 0.085, 0.062],
            "artery_pulse",
        ),
        # Dorsal wrapping bile-amber glowing vein from superior stump into central core
        (
            "vein_amber_superior",
            [
                (0.32, -0.46, 1.48),
                (-0.10, -0.84, 1.04),
                (-0.24, -0.98, 0.42),
                (0.14, -1.00, 0.10),
            ],
            [0.055, 0.078, 0.082, 0.062],
            "vein_amber",
        ),
        # Ventral wrapping bile-amber glowing vein from inferior stump into central core
        (
            "vein_amber_inferior",
            [
                (0.36, -0.46, -1.42),
                (-0.08, -0.84, -0.96),
                (-0.18, -0.98, -0.36),
                (0.18, -1.00, -0.10),
            ],
            [0.055, 0.074, 0.080, 0.060],
            "vein_amber",
        ),
        # Mid-body diagonal pulsing vein wrapping from rear root across heart belly
        (
            "vein_rear_wrap",
            [
                (-1.58, -0.18, 0.06),
                (-0.98, -0.78, 0.12),
                (-0.42, -1.00, -0.06),
                (0.06, -1.00, -0.02),
            ],
            [0.052, 0.082, 0.086, 0.068],
            "artery_pulse",
        ),
        # Forward arterial branch curving from central core to anterior stump
        (
            "vein_anterior_feed",
            [
                (0.36, -0.96, -0.02),
                (0.84, -0.84, -0.06),
                (1.36, -0.48, 0.06),
                (1.68, -0.34, 0.12),
            ],
            [0.064, 0.076, 0.068, 0.050],
            "vein_amber",
        ),
        # Upper-back curving rib vein over dorsal atrium
        (
            "vein_dorsal_rib",
            [
                (-1.26, -0.20, 0.78),
                (-0.76, -0.70, 0.96),
                (-0.22, -0.68, 1.06),
            ],
            [0.045, 0.068, 0.052],
            "vein_amber",
        ),
    )

    for vname, pts, rads, mkey in wrapped_arteries:
        spine = _catmull_rom(pts, samples_per_seg=8)
        radii = _interp_list(rads, len(spine))
        _create_tube_mesh(
            vname, spine, radii, mats[mkey],
            radial_segs=14, cap_start=True, cap_end=True, hollow_end=False,
        )

    # 9. Pulsing amber/crimson blister nodes along artery junctions
    nodes_spec = (
        (-0.54, -0.92, 0.64, 0.11),
        (-0.48, -0.92, -0.62, 0.10),
        (-0.94, -0.84, 0.10, 0.11),
        (0.76, -0.86, 0.24, 0.10),
        (0.62, -0.78, -0.78, 0.095),
    )
    for idx, (nx, ny, nz, nr) in enumerate(nodes_spec):
        _create_organic_lobe(
            f"artery_node_{idx}",
            center=(nx, ny, nz),
            radii=(nr * 1.15, nr * 0.85, nr),
            mat=mats["lumen_inner"] if idx % 2 == 0 else mats["lumen_outer"],
            u_segs=14,
            v_segs=10,
            rib_amp=0.02,
            rib_freq=3.0,
        )


# ---------------------------------------------------------------------------
# Lighting, Camera, Render & Post-Compositing
# ---------------------------------------------------------------------------

def _add_light(name, light_type, location, energy, color_rgb, size=2.0, target=(0.0, 0.0, 0.0)):
    data = bpy.data.lights.new(name, type=light_type)
    data.energy = energy
    data.color = color_rgb
    if light_type == "AREA":
        data.size = size
    elif light_type == "POINT":
        data.shadow_soft_size = size
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    obj.location = location
    if light_type in ("AREA", "SUN", "SPOT"):
        direction = Vector(target) - obj.location
        obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    return obj


def setup_blood_lighting():
    """Three-point + wet specular highlight rig for glistening dark maroon flesh."""
    scene = bpy.context.scene
    if scene.world:
        scene.world.use_nodes = True
        bg = scene.world.node_tree.nodes.get("Background")
        if bg:
            bg.inputs["Color"].default_value = STYLE["blood"]["palette"]["void"]
            bg.inputs["Strength"].default_value = 0.25

    # Sharp upper-front-left wet specular key light (creates crisp glistening highlights)
    _add_light("key_wet_top", "AREA", (-2.4, -8.5, 5.2), energy=260.0, color_rgb=(1.0, 0.90, 0.88), size=1.4)
    # Secondary glossy highlight kicker on forward-right curves
    _add_light("key_wet_front", "AREA", (4.4, -7.2, 2.4), energy=150.0, color_rgb=(1.0, 0.82, 0.76), size=1.2)
    # Warm crimson under-fill so lower ventricles retain deep maroon form
    _add_light("fill_crimson_low", "AREA", (0.8, -6.5, -4.8), energy=110.0, color_rgb=(1.0, 0.16, 0.14), size=3.2)
    # Bile-amber rim accent from forward-right
    _add_light("rim_amber", "POINT", (3.6, -2.4, 0.2), energy=90.0, color_rgb=(1.0, 0.62, 0.10), size=0.6)
    # Subtle rear edge kicker so rear roots separate cleanly
    _add_light("rim_rear", "AREA", (-5.0, -3.0, 1.6), energy=85.0, color_rgb=(0.92, 0.20, 0.28), size=2.2)


def setup_neon_lighting():
    """Minimal ambient lighting so neon Fresnel rim & emissive veins dominate."""
    scene = bpy.context.scene
    if scene.world:
        scene.world.use_nodes = True
        bg = scene.world.node_tree.nodes.get("Background")
        if bg:
            bg.inputs["Color"].default_value = STYLE["palette"]["void"]
            bg.inputs["Strength"].default_value = 0.08
    _add_light("neon_key", "AREA", (-1.5, -8.0, 3.0), energy=140.0, color_rgb=(0.85, 0.25, 1.0), size=4.0)


def setup_camera():
    frame_w, _ = CAMERA_FRAME
    extras_build.side_camera(frame_w, zcenter=0.0, xcenter=0.0, margin=CAMERA_MARGIN)


def configure_render(filepath, mode):
    scene = bpy.context.scene
    width, height = SPRITE_SIZE
    rcfg = STYLE["blood"]["render"] if mode == "blood" else STYLE["neon_boss"]["render"]

    scene.render.engine = rcfg["engine"]
    if hasattr(scene, "eevee") and hasattr(scene.eevee, "taa_render_samples"):
        scene.eevee.taa_render_samples = rcfg["samples"]
    scene.render.resolution_x = width
    scene.render.resolution_y = height
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    scene.render.film_transparent = True
    scene.render.filepath = filepath

    try:
        if mode == "blood":
            scene.view_settings.view_transform = "Standard"
            scene.view_settings.look = "Medium High Contrast"
            scene.view_settings.exposure = -0.10
        else:
            scene.view_settings.view_transform = STYLE["shading"]["view_transform"]
            scene.view_settings.look = STYLE["shading"]["look"]
            scene.view_settings.exposure = STYLE["shading"]["exposure"]
    except (TypeError, ValueError):
        pass

    scene.use_nodes = True
    nodes = scene.node_tree.nodes
    nodes.clear()
    layers = nodes.new("CompositorNodeRLayers")
    glare = nodes.new("CompositorNodeGlare")
    glare.glare_type = "FOG_GLOW"
    glare.quality = "LOW"
    extras_build._set_glare_param(glare, "threshold", "Threshold", rcfg["glare_threshold"])
    extras_build._set_glare_param(glare, "size", "Size", rcfg["glare_size"])
    extras_build._set_glare_param(glare, "mix", "Mix", rcfg["glare_mix"])
    comp = nodes.new("CompositorNodeComposite")
    scene.node_tree.links.new(layers.outputs["Image"], glare.inputs["Image"])
    scene.node_tree.links.new(glare.outputs["Image"], comp.inputs["Image"])


def _dilate_alpha(alpha, radius_px):
    """Circular max-filter dilation of a 2D float alpha array using pure numpy."""
    h, w = alpha.shape
    out = alpha.copy()
    r2 = radius_px * radius_px
    for dy in range(-radius_px, radius_px + 1):
        for dx in range(-radius_px, radius_px + 1):
            if dx * dx + dy * dy > r2 or (dx == 0 and dy == 0):
                continue
            src_y0 = max(0, -dy)
            src_y1 = min(h, h - dy)
            src_x0 = max(0, -dx)
            src_x1 = min(w, w - dx)
            dst_y0 = max(0, dy)
            dst_y1 = min(h, h + dy)
            dst_x0 = max(0, dx)
            dst_x1 = min(w, w + dx)
            np.maximum(out[dst_y0:dst_y1, dst_x0:dst_x1], alpha[src_y0:src_y1, src_x0:src_x1], out=out[dst_y0:dst_y1, dst_x0:dst_x1])
    return out


def apply_dark_outline(path):
    """Add a crisp dark outline behind the Blood Flesh boss so it reads over red backgrounds."""
    arr = extras_build.image_array(path)
    alpha = arr[..., 3]
    radius = STYLE["blood"]["outline_px"]
    thresh = STYLE["blood"]["outline_alpha_thresh"]

    # Crisp dilated silhouette mask
    mask = np.clip((alpha - thresh) / max(1e-4, 0.45 - thresh), 0.0, 1.0)
    dilated = _dilate_alpha(mask, radius)

    outline_rgb = np.array(STYLE["blood"]["palette"]["outline"][:3], dtype=np.float32)
    out = np.zeros_like(arr)
    # Composite foreground over dark outline
    fg_a = alpha[..., None]
    bg_a = dilated[..., None]
    out_a = fg_a + bg_a * (1.0 - fg_a)
    safe_a = np.where(out_a > 1e-5, out_a, 1.0)
    out_rgb = (arr[..., :3] * fg_a + outline_rgb[None, None, :] * bg_a * (1.0 - fg_a)) / safe_a
    out[..., :3] = np.where(out_a > 1e-5, out_rgb, 0.0)
    out[..., 3:4] = out_a
    extras_build.write_image(path, out)


def apply_neon_rim_polish(path):
    """Add a subtle crisp magenta/crimson neon rim halo around the Neon copy."""
    arr = extras_build.image_array(path)
    alpha = arr[..., 3]
    radius = STYLE["neon_boss"]["rim_px"]
    mask = np.clip((alpha - 0.12) / 0.38, 0.0, 1.0)
    dilated = _dilate_alpha(mask, radius)
    rim_only = np.clip(dilated - alpha, 0.0, 1.0)

    rim_rgb = np.array((1.0, 0.03, 0.56), dtype=np.float32)
    out = np.zeros_like(arr)
    fg_a = alpha[..., None]
    bg_a = (rim_only * 0.82)[..., None]
    out_a = fg_a + bg_a * (1.0 - fg_a)
    safe_a = np.where(out_a > 1e-5, out_a, 1.0)
    out_rgb = (arr[..., :3] * fg_a + rim_rgb[None, None, :] * bg_a * (1.0 - fg_a)) / safe_a
    out[..., :3] = np.where(out_a > 1e-5, out_rgb, 0.0)
    out[..., 3:4] = out_a
    extras_build.write_image(path, out)


def render_blood_boss(out_path):
    extras_build.reset_scene()
    mats = make_blood_materials()
    build_heart_geometry(mats)
    setup_blood_lighting()
    setup_camera()
    configure_render(out_path, mode="blood")
    print("[level3-boss] rendering Blood Flesh " + ASSET_KEY, flush=True)
    bpy.ops.render.render(write_still=True)
    apply_dark_outline(out_path)


def render_neon_boss(out_path):
    extras_build.reset_scene()
    mats = make_neon_materials()
    build_heart_geometry(mats)
    setup_neon_lighting()
    setup_camera()
    configure_render(out_path, mode="neon")
    print("[level3-boss] rendering Neon Synthwave " + ASSET_KEY, flush=True)
    bpy.ops.render.render(write_still=True)
    apply_neon_rim_polish(out_path)


def build_contact_sheet(blood_path, neon_path, sheet_path):
    """Side-by-side contact sheet showing Blood Flesh (over blood-red panel) and Neon copy (over synthwave panel)."""
    width, height = STYLE["contact_sheet"]["size"]
    margin = STYLE["contact_sheet"]["margin"]
    scale = STYLE["contact_sheet"]["sprite_scale"]

    canvas = np.zeros((height, width, 4), dtype=np.float32)
    canvas[..., :3] = np.array((0.025, 0.008, 0.018), dtype=np.float32)
    canvas[..., 3] = 1.0

    mid_x = width // 2
    gap = 18

    # Left panel: deep blood-red gradient to prove the dark outline reads cleanly over red backgrounds
    lx0, lx1 = margin, mid_x - gap
    py0, py1 = margin, height - margin
    ph = py1 - py0
    ty = np.linspace(0.0, 1.0, ph, dtype=np.float32)[:, None, None]
    red_bot = np.array((0.20, 0.015, 0.025), dtype=np.float32)
    red_top = np.array((0.46, 0.035, 0.052), dtype=np.float32)
    canvas[py0:py1, lx0:lx1, :3] = red_bot * (1.0 - ty) + red_top * ty

    # Subtle arterial grid lines on left blood panel
    for y in range(py0 + 36, py1, 56):
        canvas[y:y + 1, lx0:lx1, :3] *= 0.82

    # Right panel: synthwave dark indigo/void gradient + cyan/violet grid
    rx0, rx1 = mid_x + gap, width - margin
    neo_bot = np.array((0.010, 0.004, 0.024), dtype=np.float32)
    neo_top = np.array((0.032, 0.012, 0.072), dtype=np.float32)
    canvas[py0:py1, rx0:rx1, :3] = neo_bot * (1.0 - ty) + neo_top * ty

    cyan = np.array(STYLE["palette"]["cyan"][:3], dtype=np.float32)
    magenta = np.array(STYLE["palette"]["magenta"][:3], dtype=np.float32)
    amber = np.array(STYLE["blood"]["palette"]["bile_amber"][:3], dtype=np.float32)
    for y in range(py0 + 36, py1, 56):
        canvas[y:y + 1, rx0:rx1, :3] += cyan * 0.08
    for x in range(rx0 + 40, rx1, 72):
        canvas[py0:py1, x:x + 1, :3] += magenta * 0.05

    # Composite both boss sprites centered in their respective panels
    blood_img = extras_build.image_array(blood_path)
    neon_img = extras_build.image_array(neon_path)
    sw = max(1, int(blood_img.shape[1] * scale))
    sh = max(1, int(blood_img.shape[0] * scale))
    blood_scaled = extras_build.resize_nearest(blood_img, sw, sh)
    neon_scaled = extras_build.resize_nearest(neon_img, sw, sh)

    l_cx = (lx0 + lx1 - sw) // 2
    r_cx = (rx0 + rx1 - sw) // 2
    cy = (py0 + py1 - sh) // 2
    extras_build.composite(canvas, blood_scaled, l_cx, cy)
    extras_build.composite(canvas, neon_scaled, r_cx, cy)

    # Panel accent borders
    canvas[py1 - 2:py1, lx0:lx1, :3] = amber * 0.78
    canvas[py0:py0 + 2, lx0:lx1, :3] = np.array((0.85, 0.08, 0.12), dtype=np.float32)
    canvas[py1 - 2:py1, rx0:rx1, :3] = cyan * 0.78
    canvas[py0:py0 + 2, rx0:rx1, :3] = magenta * 0.85

    extras_build.write_image(sheet_path, canvas)
    print("[level3-boss] wrote " + sheet_path, flush=True)


BUILDERS = {
    "blood": render_blood_boss,
    "neon": render_neon_boss,
}


def main():
    t0 = time.monotonic()
    os.makedirs(OUT_LEVEL3, exist_ok=True)
    os.makedirs(OUT_LEVEL1_EXTRAS, exist_ok=True)

    blood_path = os.path.join(OUT_LEVEL3, ASSET_KEY + ".png")
    neon_path = os.path.join(OUT_LEVEL1_EXTRAS, ASSET_KEY + ".png")
    sheet_path = os.path.join(OUT_LEVEL3, CONTACT_SHEET_NAME)

    BUILDERS["blood"](blood_path)
    BUILDERS["neon"](neon_path)
    build_contact_sheet(blood_path, neon_path, sheet_path)

    elapsed = time.monotonic() - t0
    print(f"[level3-boss] complete in {elapsed:.2f}s", flush=True)


if __name__ == "__main__":
    main()
