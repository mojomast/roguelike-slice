"""Procedural Blender blood-level enemy sprites for Level 3 batch b38 (ART-L3E6).

Imports shared palette, geometry, lighting, PNG I/O, downsampling, outline,
and contact-sheet helpers from assets/level3/build_enemies.py (read-only).

Renders two organic/biomech blood-level enemies (side view facing +X, matching
enemy_sniper and existing Level 3 enemies so SkinnedSprite flip_h faces them
left in-game; transparent RGBA 8-bit PNGs with wet highlights, crimson/bile-amber
accents, and dark outlines for readability over red backgrounds):
  - enemy_fibrin_weaver.png  (52x44) -> assets/level3/ and assets/level1/extras/
  - enemy_macrophage.png     (72x64) -> assets/level3/ and assets/level1/extras/
  - enemies_b38_contact.png  (both at 1x and 3x) -> assets/level3/

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level3/build_enemies_b38.py
"""
import copy
import math
import os
import sys
import tempfile

import bpy
import numpy as np
from mathutils import Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

import build_enemies as l3  # noqa: E402

if os.environ.get("LEVEL3_OUT"):
    OUT_DIR = os.environ["LEVEL3_OUT"]
    EXTRAS_DIR = os.environ.get("LEVEL1_EXTRAS_OUT") or os.path.join(OUT_DIR, "extras")
else:
    OUT_DIR = SCRIPT_DIR
    EXTRAS_DIR = os.environ.get("LEVEL1_EXTRAS_OUT") or os.path.abspath(
        os.path.join(SCRIPT_DIR, "..", "level1", "extras")
    )

SEED = 3838

ASSETS = {
    "enemy_fibrin_weaver": {"kind": "sprite", "size": (52, 44)},
    "enemy_macrophage": {"kind": "sprite", "size": (72, 64)},
}

CONTACT_SHEET_NAME = "enemies_b38_contact"

STYLE = copy.deepcopy(l3.STYLE)
STYLE["seed"] = SEED
STYLE["palette"].update({
    # Pale fibrin strand tones (high contrast over crimson backgrounds)
    "fibrin_pale": (0.96, 0.90, 0.80, 1.0),
    "fibrin_cream": (0.86, 0.72, 0.62, 1.0),
    "fibrin_glow": (1.00, 0.94, 0.84, 1.0),
    # Macrophage pale pink-white membrane & cytoplasm
    "macro_white": (0.98, 0.91, 0.94, 1.0),
    "macro_pink": (0.91, 0.74, 0.81, 1.0),
    "macro_rim": (0.82, 0.56, 0.68, 1.0),
    "macro_cyto": (0.93, 0.82, 0.87, 1.0),
    # Macrophage dark lobed nucleus
    "nucleus_dark": (0.025, 0.004, 0.022, 1.0),
    "nucleus_mid": (0.11, 0.012, 0.075, 1.0),
    "nucleus_rim": (0.34, 0.060, 0.220, 1.0),
    # Engulfed red blood cell specks
    "engulfed_red": (0.94, 0.018, 0.032, 1.0),
    "engulfed_bright": (1.00, 0.14, 0.18, 1.0),
})
STYLE["materials"].update({
    "fibrin_strand": {
        "color": "fibrin_pale",
        "accent": "fibrin_cream",
        "roughness": 0.18,
        "metallic": 0.0,
        "coat": 0.85,
        "coat_roughness": 0.08,
        "subsurface": 0.22,
        "noise_scale": 8.0,
        "emission": 0.32,
        "emission_color": "fibrin_glow",
    },
    "fibrin_silk": {
        "color": "fibrin_glow",
        "accent": "fibrin_pale",
        "roughness": 0.14,
        "metallic": 0.0,
        "coat": 0.95,
        "coat_roughness": 0.05,
        "subsurface": 0.28,
        "noise_scale": 9.0,
        "emission": 0.45,
        "emission_color": "fibrin_glow",
    },
    "macro_cytoplasm": {
        "color": "macro_cyto",
        "accent": "macro_pink",
        "roughness": 0.14,
        "metallic": 0.0,
        "coat": 0.90,
        "coat_roughness": 0.05,
        "subsurface": 0.35,
        "noise_scale": 5.5,
        "emission": 0.22,
        "emission_color": "macro_white",
    },
    "macro_membrane": {
        "color": "macro_white",
        "accent": "macro_pink",
        "roughness": 0.10,
        "metallic": 0.0,
        "coat": 0.50,
        "coat_roughness": 0.06,
        "subsurface": 0.0,
        "noise_scale": 6.0,
        "emission": 0.08,
        "emission_color": "macro_white",
        "fresnel_alpha": (0.08, 0.72),
        "blended": True,
    },
    "macro_pseudopod": {
        "color": "macro_white",
        "accent": "macro_rim",
        "roughness": 0.10,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.04,
        "subsurface": 0.32,
        "noise_scale": 7.0,
        "emission": 0.22,
        "emission_color": "macro_white",
        "alpha": 0.78,
        "blended": True,
    },
    "macro_nucleus": {
        "color": "nucleus_dark",
        "accent": "nucleus_mid",
        "roughness": 0.22,
        "metallic": 0.02,
        "coat": 0.55,
        "coat_roughness": 0.10,
        "subsurface": 0.02,
        "noise_scale": 6.5,
        "emission": 0.0,
        "emission_color": "nucleus_dark",
    },
    "macro_nucleus_rim": {
        "color": "nucleus_mid",
        "accent": "nucleus_dark",
        "roughness": 0.18,
        "metallic": 0.02,
        "coat": 0.70,
        "coat_roughness": 0.08,
        "subsurface": 0.04,
        "noise_scale": 7.5,
        "emission": 0.01,
        "emission_color": "nucleus_mid",
    },
    "engulfed_speck": {
        "color": "engulfed_red",
        "accent": "crimson_deep",
        "roughness": 0.08,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.03,
        "subsurface": 0.15,
        "noise_scale": 7.0,
        "emission": 0.95,
        "emission_color": "engulfed_red",
    },
})
STYLE["camera"]["margin"] = 1.16
STYLE["contact_sheet"].update({
    "width": 720,
    "height": 380,
    "scale_large": 3,
})

MATS = {}
RENDER_CACHE = {}


def reset_scene():
    MATS.clear()
    return l3.reset_scene()


def mat(key):
    if key in MATS:
        return MATS[key]
    spec = STYLE["materials"][key]
    pal = STYLE["palette"]
    m = bpy.data.materials.new("l3b38_" + key)
    m.use_nodes = True
    nodes = m.node_tree.nodes
    links = m.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    bsdf.inputs["Metallic"].default_value = spec["metallic"]
    bsdf.inputs["Roughness"].default_value = spec["roughness"]
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = spec["coat"]
    if "Coat Roughness" in bsdf.inputs:
        bsdf.inputs["Coat Roughness"].default_value = spec["coat_roughness"]
    if "Subsurface Weight" in bsdf.inputs:
        bsdf.inputs["Subsurface Weight"].default_value = spec["subsurface"]
    if "Emission Color" in bsdf.inputs:
        bsdf.inputs["Emission Color"].default_value = pal[spec["emission_color"]]
    if "Emission Strength" in bsdf.inputs:
        bsdf.inputs["Emission Strength"].default_value = spec["emission"]
    if "fresnel_alpha" in spec and "Alpha" in bsdf.inputs:
        a_center, a_rim = spec["fresnel_alpha"]
        lw = nodes.new("ShaderNodeLayerWeight")
        lw.inputs["Blend"].default_value = 0.45
        aramp = nodes.new("ShaderNodeValToRGB")
        aramp.color_ramp.elements[0].position = 0.15
        aramp.color_ramp.elements[0].color = (a_center, a_center, a_center, 1.0)
        aramp.color_ramp.elements[1].position = 0.82
        aramp.color_ramp.elements[1].color = (a_rim, a_rim, a_rim, 1.0)
        links.new(lw.outputs["Facing"], aramp.inputs["Fac"])
        links.new(aramp.outputs["Color"], bsdf.inputs["Alpha"])
    elif "alpha" in spec and "Alpha" in bsdf.inputs:
        bsdf.inputs["Alpha"].default_value = spec["alpha"]
    if spec.get("blended"):
        if hasattr(m, "surface_render_method"):
            m.surface_render_method = "BLENDED"
        m.use_backface_culling = True
    if "transmission" in spec and "Transmission Weight" in bsdf.inputs:
        bsdf.inputs["Transmission Weight"].default_value = spec["transmission"]

    coord = nodes.new("ShaderNodeTexCoord")
    noise = nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = spec["noise_scale"]
    noise.inputs["Detail"].default_value = 3.5
    noise.inputs["Roughness"].default_value = 0.65

    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.28
    ramp.color_ramp.elements[0].color = pal[spec["accent"]]
    ramp.color_ramp.elements[1].position = 0.74
    ramp.color_ramp.elements[1].color = pal[spec["color"]]

    links.new(coord.outputs["Object"], noise.inputs["Vector"])
    links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
    links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])

    MATS[key] = m
    return m


def _set_mat(obj, key):
    obj.data.materials.clear()
    obj.data.materials.append(mat(key))
    return obj


def blob(name, loc, scale, material, seed=0.0, wobble=0.08, subdivisions=3, rot=(0.0, 0.0, 0.0)):
    obj = l3.blob(
        name,
        loc,
        scale,
        "wet_crimson",
        seed=seed + SEED * 0.01,
        wobble=wobble,
        subdivisions=subdivisions,
        rot=rot,
    )
    return _set_mat(obj, material)


def spike(name, loc, r1, r2, length, direction, material, vertices=12):
    obj = l3.spike(name, loc, r1, r2, length, direction, "wet_crimson", vertices=vertices)
    return _set_mat(obj, material)


def torus_ring(name, loc, major_r, minor_r, direction, material, major_seg=24, minor_seg=10):
    obj = l3.torus_ring(
        name, loc, major_r, minor_r, direction, "wet_crimson", major_seg=major_seg, minor_seg=minor_seg
    )
    return _set_mat(obj, material)


def tube(name, points, radius, material, cyclic=False, bevel_res=3):
    obj = l3.tube(name, points, radius, "wet_crimson", cyclic=cyclic, bevel_res=bevel_res)
    return _set_mat(obj, material)


def render_sprite(name):
    width, height = ASSETS[name]["size"]
    ss = STYLE["render"]["supersample"]
    scene = bpy.context.scene
    scene.render.resolution_x = width * ss
    scene.render.resolution_y = height * ss
    scene.render.resolution_percentage = 100

    minx, maxx, minz, maxz = l3.xz_bounds(l3.geometry_objects())
    cx = (minx + maxx) * 0.5
    cz = (minz + maxz) * 0.5
    aspect = width / float(height)
    margin = STYLE["camera"]["margin"]
    ortho = max((maxx - minx) * margin, (maxz - minz) * margin * aspect)

    cam_data = bpy.data.cameras.new(name + "_cam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = ortho
    cam_data.clip_start = 0.1
    cam_data.clip_end = 100.0
    cam_obj = bpy.data.objects.new(name + "_cam", cam_data)
    cam_obj.location = (cx, -STYLE["camera"]["distance"], cz)
    cam_obj.rotation_euler = (math.radians(90.0), 0.0, 0.0)
    bpy.context.collection.objects.link(cam_obj)
    scene.camera = cam_obj

    l3.add_lights()

    with tempfile.NamedTemporaryFile(suffix=".png", delete=False) as tf:
        tmp_path = tf.name
    try:
        scene.render.filepath = tmp_path
        bpy.ops.render.render(write_still=True)
        hi = l3.read_png_rgba(tmp_path)
    finally:
        if os.path.exists(tmp_path):
            os.remove(tmp_path)

    arr = l3.downsample_premultiplied(hi, ss)
    arr = l3.apply_dark_outline(arr)

    out_path = os.path.join(OUT_DIR, name + ".png")
    l3.write_png(out_path, arr)
    extras_path = os.path.join(EXTRAS_DIR, name + ".png")
    l3.write_png(extras_path, arr)
    RENDER_CACHE[name] = arr
    print(
        f"level3 b38 rendered {name} ({arr.shape[1]}x{arr.shape[0]}) -> {out_path} & {extras_path}",
        flush=True,
    )
    return arr


# ---------------------------------------------------------------------------
# Enemy Builders (side view facing +X; SkinnedSprite flip_h faces them left)
# ---------------------------------------------------------------------------

def build_enemy_fibrin_weaver():
    """52x44 spidery clot cell facing +X (left in-game) trailing pale fibrin strands (-X)."""
    reset_scene()

    # Main coagulated clot-cell abdomen (shifted slightly +X so trailing strands balance bbox)
    blob(
        "weaver_abdomen",
        (0.08, 0.02, 0.02),
        (0.66, 0.56, 0.54),
        "wet_crimson",
        seed=1.2,
        wobble=0.11,
        subdivisions=3,
    )
    # Glossy clot-crust dorsal carapace over abdomen
    blob(
        "weaver_dorsal_crust",
        (0.14, -0.06, 0.24),
        (0.50, 0.44, 0.30),
        "glossy_crimson",
        seed=2.4,
        wobble=0.09,
        subdivisions=3,
    )
    # Deep fleshy underside + spinneret base at rear (-X)
    blob(
        "weaver_underside",
        (0.02, 0.06, -0.18),
        (0.56, 0.44, 0.32),
        "deep_flesh",
        seed=3.6,
        wobble=0.08,
        subdivisions=3,
    )
    blob(
        "weaver_spinneret",
        (-0.50, 0.00, 0.00),
        (0.24, 0.26, 0.26),
        "chitin",
        seed=4.1,
        wobble=0.06,
        subdivisions=2,
    )
    torus_ring(
        "weaver_spinneret_collar",
        (-0.54, 0.00, 0.00),
        0.22,
        0.055,
        (-1.0, 0.0, 0.0),
        "vein",
    )

    # Forward cephalothorax head facing +X
    blob(
        "weaver_head",
        (0.76, -0.02, -0.02),
        (0.42, 0.40, 0.38),
        "wet_crimson",
        seed=5.3,
        wobble=0.08,
        subdivisions=3,
    )
    # Dark chitinous brow plate
    blob(
        "weaver_brow",
        (0.86, -0.14, 0.14),
        (0.32, 0.28, 0.18),
        "chitin_dark",
        seed=6.2,
        wobble=0.05,
        subdivisions=2,
    )

    # Cluster of glowing bile-amber spider eyes on the +X face
    eye_specs = [
        ((1.04, -0.28, 0.10), (0.13, 0.10, 0.13), "bile_hot"),
        ((0.96, -0.26, 0.22), (0.08, 0.07, 0.08), "bile_glow"),
        ((1.06, -0.24, -0.04), (0.075, 0.07, 0.075), "bile_glow"),
        ((0.84, -0.28, 0.14), (0.065, 0.06, 0.065), "bile_glow"),
    ]
    for idx, (loc, sc, mat_key) in enumerate(eye_specs):
        blob(
            f"weaver_eye_{idx}",
            loc,
            sc,
            mat_key,
            seed=10.0 + idx * 1.1,
            wobble=0.02,
            subdivisions=2,
        )

    # Forward chelicerae / fangs (+X)
    spike(
        "weaver_fang_top",
        (1.06, -0.14, -0.12),
        0.09,
        0.015,
        0.38,
        (0.88, -0.10, -0.45),
        "tooth",
        vertices=10,
    )
    spike(
        "weaver_fang_bot",
        (1.00, 0.08, -0.16),
        0.08,
        0.015,
        0.34,
        (0.92, 0.10, -0.35),
        "tooth",
        vertices=10,
    )

    # Glowing bile-amber dorsal pustules along the clot abdomen
    for idx, (loc, sc) in enumerate([
        ((0.18, -0.34, 0.30), (0.13, 0.10, 0.12)),
        ((-0.14, -0.24, 0.26), (0.095, 0.08, 0.09)),
        ((0.36, -0.30, 0.10), (0.085, 0.08, 0.085)),
    ]):
        blob(
            f"weaver_pustule_{idx}",
            loc,
            sc,
            "bile_glow",
            seed=15.0 + idx * 1.7,
            wobble=0.03,
            subdivisions=2,
        )

    # Dark vein straps lacing across the clot body
    vein_paths = [
        [(-0.42, -0.24, 0.14), (-0.08, -0.36, 0.24), (0.34, -0.34, 0.18), (0.72, -0.24, 0.06)],
        [(-0.38, -0.22, -0.12), (0.02, -0.34, -0.18), (0.46, -0.32, -0.12), (0.78, -0.22, -0.06)],
    ]
    for idx, pts in enumerate(vein_paths):
        tube(f"weaver_vein_{idx}", pts, 0.045, "vein", bevel_res=2)

    # 6 spidery jointed legs arching above (+Z) and below (-Z) the clot body
    leg_defs = [
        # Upper front leg
        [
            (0.66, -0.12, 0.26),
            (0.92, -0.18, 0.86),
            (1.30, -0.10, 0.72),
            (1.48, -0.06, 0.38),
        ],
        # Upper mid leg
        [
            (0.32, -0.10, 0.36),
            (0.46, -0.16, 1.06),
            (0.86, -0.08, 1.02),
            (1.12, -0.04, 0.76),
        ],
        # Upper rear leg
        [
            (-0.08, -0.08, 0.32),
            (-0.24, -0.14, 0.98),
            (-0.62, -0.08, 0.92),
            (-0.84, -0.04, 0.64),
        ],
        # Lower front leg
        [
            (0.64, -0.12, -0.26),
            (0.90, -0.18, -0.84),
            (1.28, -0.10, -0.70),
            (1.46, -0.06, -0.38),
        ],
        # Lower mid leg
        [
            (0.28, -0.10, -0.34),
            (0.42, -0.16, -1.04),
            (0.82, -0.08, -1.00),
            (1.08, -0.04, -0.74),
        ],
        # Lower rear leg
        [
            (-0.10, -0.08, -0.30),
            (-0.26, -0.14, -0.96),
            (-0.64, -0.08, -0.88),
            (-0.86, -0.04, -0.60),
        ],
    ]
    for idx, pts in enumerate(leg_defs):
        # Upper chitinous leg segment
        tube(f"weaver_leg_a_{idx}", pts[:3], 0.065, "chitin", bevel_res=2)
        # Tapered lower leg segment
        tube(f"weaver_leg_b_{idx}", pts[1:], 0.048, "chitin_dark", bevel_res=2)
        # Glowing crimson-red knee knuckle at the main bend
        blob(
            f"weaver_joint_{idx}",
            pts[1],
            (0.095, 0.085, 0.095),
            "vein_joint",
            seed=25.0 + idx * 1.3,
            wobble=0.03,
            subdivisions=2,
        )
        # Sharp claw tip
        p2, p3 = Vector(pts[2]), Vector(pts[3])
        d = (p3 - p2).normalized()
        spike(
            f"weaver_claw_{idx}",
            pts[3],
            0.042,
            0.008,
            0.18,
            (d.x, d.y, d.z),
            "tooth",
            vertices=8,
        )

    # Trailing pale fibrin strands streaming toward -X from the spinneret & rear legs
    strand_defs = [
        # Upper long wavy strand
        (
            [
                (-0.48, -0.06, 0.16),
                (-0.88, -0.10, 0.42),
                (-1.26, -0.06, 0.30),
                (-1.62, -0.08, 0.50),
            ],
            0.056,
            "fibrin_silk",
        ),
        # Upper-mid strand
        (
            [
                (-0.54, -0.04, 0.06),
                (-0.96, -0.08, 0.14),
                (-1.38, -0.04, 0.06),
                (-1.74, -0.06, 0.16),
            ],
            0.062,
            "fibrin_strand",
        ),
        # Center-low primary trailing strand
        (
            [
                (-0.54, -0.02, -0.05),
                (-0.98, -0.08, -0.16),
                (-1.42, -0.04, -0.08),
                (-1.78, -0.06, -0.22),
            ],
            0.060,
            "fibrin_silk",
        ),
        # Lower long wavy strand
        (
            [
                (-0.48, -0.06, -0.18),
                (-0.88, -0.10, -0.44),
                (-1.28, -0.06, -0.34),
                (-1.60, -0.08, -0.52),
            ],
            0.054,
            "fibrin_strand",
        ),
        # Cross-webbing silk bridges between trailing strands
        (
            [(-0.92, -0.08, 0.38), (-0.98, -0.08, 0.12), (-1.00, -0.08, -0.16), (-0.90, -0.08, -0.40)],
            0.038,
            "fibrin_silk",
        ),
        (
            [(-1.34, -0.06, 0.28), (-1.40, -0.06, 0.04), (-1.42, -0.06, -0.10), (-1.32, -0.06, -0.34)],
            0.036,
            "fibrin_strand",
        ),
    ]
    for idx, (pts, rad, mat_key) in enumerate(strand_defs):
        tube(f"weaver_fibrin_{idx}", pts, rad, mat_key, bevel_res=2)

    # Small caught crimson clot beads clinging to the pale fibrin web
    for idx, (loc, sc) in enumerate([
        ((-0.96, -0.14, 0.14), (0.09, 0.08, 0.09)),
        ((-1.40, -0.14, -0.08), (0.085, 0.075, 0.085)),
        ((-1.26, -0.12, 0.30), (0.075, 0.07, 0.075)),
    ]):
        blob(
            f"weaver_clot_bead_{idx}",
            loc,
            sc,
            "glossy_crimson",
            seed=45.0 + idx * 1.5,
            wobble=0.06,
            subdivisions=2,
        )

    return render_sprite("enemy_fibrin_weaver")


def build_enemy_macrophage():
    """72x64 big translucent amoeba-like white cell with dark nucleus & engulfed red specks."""
    reset_scene()

    # Soft pale pink-white cytoplasm backing (+Y) so translucent cell reads luminous & solid
    blob(
        "macro_cyto_core",
        (0.00, 0.36, 0.00),
        (1.06, 0.36, 0.92),
        "macro_cytoplasm",
        seed=1.1,
        wobble=0.10,
        subdivisions=3,
    )

    # Extending amoeboid pseudopod lobes around the perimeter (pale pink-white)
    pseudopod_specs = [
        # Forward upper engulfing pseudopod (+X, +Z)
        ((0.92, 0.18, 0.56), (0.56, 0.34, 0.36), (0.0, 0.25, 0.0), "macro_pseudopod"),
        # Forward lower engulfing pseudopod (+X, -Z)
        ((0.96, 0.16, -0.46), (0.54, 0.34, 0.34), (0.0, -0.22, 0.0), "macro_pseudopod"),
        # Forward snout bulge (+X)
        ((0.74, 0.24, 0.06), (0.48, 0.34, 0.42), (0.0, 0.0, 0.0), "macro_cytoplasm"),
        # Upper dorsal pseudopod (+Z)
        ((-0.06, 0.20, 0.92), (0.54, 0.34, 0.42), (0.0, -0.10, 0.0), "macro_pseudopod"),
        # Upper-rear pseudopod (-X, +Z)
        ((-0.88, 0.18, 0.58), (0.52, 0.34, 0.38), (0.0, -0.28, 0.0), "macro_pseudopod"),
        # Rear trailing pseudopod (-X)
        ((-1.08, 0.20, -0.08), (0.56, 0.34, 0.36), (0.0, 0.12, 0.0), "macro_pseudopod"),
        # Lower-rear pseudopod (-X, -Z)
        ((-0.72, 0.18, -0.74), (0.50, 0.34, 0.38), (0.0, 0.24, 0.0), "macro_pseudopod"),
        # Lower ventral pseudopod (-Z)
        ((0.16, 0.20, -0.92), (0.52, 0.34, 0.38), (0.0, 0.08, 0.0), "macro_pseudopod"),
    ]
    for idx, (loc, sc, rot, mat_key) in enumerate(pseudopod_specs):
        blob(
            f"macro_pseudopod_{idx}",
            loc,
            sc,
            mat_key,
            seed=10.0 + idx * 2.1,
            wobble=0.11,
            subdivisions=3,
            rot=rot,
        )

    # Large dark kidney-bean / multi-lobed nucleus suspended inside the pale cell
    # Placed in front of cytoplasm backing (y = -0.18) and behind translucent front shell
    nucleus_lobes = [
        ((-0.26, -0.24, 0.20), (0.40, 0.24, 0.36), "macro_nucleus"),
        ((-0.34, -0.26, -0.18), (0.36, 0.22, 0.34), "macro_nucleus"),
        ((-0.04, -0.22, 0.02), (0.28, 0.20, 0.26), "macro_nucleus_rim"),
    ]
    for idx, (loc, sc, mat_key) in enumerate(nucleus_lobes):
        blob(
            f"macro_nucleus_{idx}",
            loc,
            sc,
            mat_key,
            seed=30.0 + idx * 1.8,
            wobble=0.07,
            subdivisions=3,
        )
    # Dark chromatin bridge ring framing the nucleus
    torus_ring(
        "macro_nucleus_bridge",
        (-0.26, -0.22, 0.02),
        0.24,
        0.055,
        (0.0, -1.0, 0.0),
        "macro_nucleus_rim",
        major_seg=20,
        minor_seg=8,
    )

    # Engulfed red blood cell specks & crimson granules suspended in the cytoplasm
    # Mostly toward +X (phagocytic side) and scattered through the pale body
    red_specks = [
        ((0.46, -0.24, 0.28), (0.17, 0.12, 0.15)),
        ((0.64, -0.26, -0.06), (0.16, 0.11, 0.14)),
        ((0.38, -0.24, -0.34), (0.15, 0.11, 0.14)),
        ((0.18, -0.22, 0.56), (0.13, 0.10, 0.12)),
        ((-0.06, -0.22, -0.58), (0.14, 0.10, 0.13)),
        ((-0.72, -0.20, 0.32), (0.13, 0.10, 0.12)),
        ((-0.68, -0.20, -0.38), (0.12, 0.09, 0.11)),
        ((0.86, -0.22, 0.42), (0.11, 0.09, 0.10)),
        ((0.84, -0.22, -0.38), (0.11, 0.09, 0.10)),
    ]
    for idx, (loc, sc) in enumerate(red_specks):
        blob(
            f"macro_red_speck_{idx}",
            loc,
            sc,
            "engulfed_speck",
            seed=50.0 + idx * 1.4,
            wobble=0.06,
            subdivisions=2,
        )

    # Small glowing bile-amber lysosome vesicles tying into the Level 3 blood palette
    for idx, (loc, sc) in enumerate([
        ((0.28, -0.25, 0.06), (0.095, 0.08, 0.095)),
        ((-0.48, -0.23, 0.52), (0.085, 0.075, 0.085)),
        ((0.54, -0.25, -0.54), (0.085, 0.075, 0.085)),
    ]):
        blob(
            f"macro_lysosome_{idx}",
            loc,
            sc,
            "bile_glow",
            seed=70.0 + idx * 1.9,
            wobble=0.04,
            subdivisions=2,
        )

    # Translucent glossy outer membrane shell wrapping the front (-Y) so the dark nucleus
    # and engulfed red specks read through a wet gelatinous pale pink-white layer
    blob(
        "macro_outer_membrane",
        (0.02, -0.52, 0.00),
        (1.10, 0.16, 0.94),
        "macro_membrane",
        seed=85.0,
        wobble=0.09,
        subdivisions=4,
    )

    # Delicate pale membrane ruffles framing the amoeboid silhouette
    ruffle_paths = [
        [(-0.76, -0.36, 0.64), (-0.12, -0.40, 0.96), (0.64, -0.36, 0.68), (1.06, -0.32, 0.48)],
        [(-0.74, -0.36, -0.68), (0.08, -0.40, -0.96), (0.70, -0.36, -0.66), (1.08, -0.32, -0.42)],
    ]
    for idx, pts in enumerate(ruffle_paths):
        tube(f"macro_ruffle_{idx}", pts, 0.055, "macro_membrane", bevel_res=2)

    return render_sprite("enemy_macrophage")


# ---------------------------------------------------------------------------
# Contact sheet (both enemies at 1x and 3x over blood-red and dark swatches)
# ---------------------------------------------------------------------------

def build_contact_sheet():
    cs = STYLE["contact_sheet"]
    w, h = cs["width"], cs["height"]
    canvas = np.zeros((h, w, 4), dtype=np.uint8)
    canvas[:, :] = cs["bg_dark"]

    l3.draw_text(canvas, 28, 18, "LEVEL 3 BLOOD ENEMIES B38 - 1X AND 3X", cs["label_color"], scale=2)

    order = ("enemy_fibrin_weaver", "enemy_macrophage")
    col_w = (w - 56) // 2
    scale_big = cs["scale_large"]

    for idx, key in enumerate(order):
        sprite = RENDER_CACHE[key]
        sh, sw = sprite.shape[:2]
        x0 = 28 + idx * col_w
        panel_w = col_w - 16
        panel_y0, panel_y1 = 52, h - 22
        canvas[panel_y0:panel_y1, x0:x0 + panel_w] = cs["bg_red"]
        canvas[panel_y0:panel_y0 + 2, x0:x0 + panel_w] = cs["frame_border"]
        canvas[panel_y1 - 2:panel_y1, x0:x0 + panel_w] = cs["frame_border"]
        canvas[panel_y0:panel_y1, x0:x0 + 2] = cs["frame_border"]
        canvas[panel_y0:panel_y1, x0 + panel_w - 2:x0 + panel_w] = cs["frame_border"]

        short_name = key.replace("enemy_", "").replace("_", " ").upper()
        l3.draw_text(canvas, x0 + 12, panel_y0 + 12, f"{short_name} {sw}X{sh}", cs["label_color"], scale=1)

        bw, bh = sw * scale_big, sh * scale_big
        bx = x0 + (panel_w - bw) // 2
        by = panel_y0 + 30 + (194 - bh) // 2
        l3.alpha_blit(canvas, sprite, bx, by, scale=scale_big)
        l3.draw_text(canvas, x0 + 12, panel_y0 + 214, "3X", cs["sub_label_color"], scale=1)

        sx0 = x0 + 12
        sx1 = x0 + panel_w - 12
        sy0 = panel_y0 + 228
        sy1 = panel_y1 - 10
        mid_x = (sx0 + sx1) // 2
        canvas[sy0:sy1, sx0:mid_x] = cs["bg_dark"]
        canvas[sy0:sy1, mid_x:sx1] = cs["bg_red"]
        ox = x0 + (panel_w - sw) // 2
        oy = sy0 + ((sy1 - sy0) - sh) // 2
        l3.alpha_blit(canvas, sprite, ox, oy, scale=1)
        l3.draw_text(canvas, sx0 + 4, sy0 + 4, "1X", cs["sub_label_color"], scale=1)

    out_path = os.path.join(OUT_DIR, CONTACT_SHEET_NAME + ".png")
    l3.write_png(out_path, canvas)
    print(f"level3 b38 rendered {CONTACT_SHEET_NAME} ({w}x{h}) -> {out_path}", flush=True)
    return canvas


BUILDERS = {
    "enemy_fibrin_weaver": build_enemy_fibrin_weaver,
    "enemy_macrophage": build_enemy_macrophage,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    os.makedirs(EXTRAS_DIR, exist_ok=True)
    for name, fn in BUILDERS.items():
        fn()
    build_contact_sheet()


if __name__ == "__main__":
    main()
