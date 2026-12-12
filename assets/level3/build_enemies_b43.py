"""Procedural Blender blood-level enemy sprites for Level 3 batch b43 (ART-L3E8).

Imports shared palette, geometry, lighting, PNG I/O, downsampling, outline,
and contact-sheet helpers from assets/level3/build_enemies.py (read-only).

Renders two organic/biomech blood-level enemies (side view facing +X, matching
enemy_sniper and existing Level 3 enemies so SkinnedSprite flip_h faces them
left in-game; transparent RGBA 8-bit PNGs with wet highlights, crimson/bile-amber
accents, and dark outlines for readability over red backgrounds):
  - enemy_neutrophil.png     (44x38) -> assets/level3/ and assets/level1/extras/
  - enemy_thrombus.png       (80x70) -> assets/level3/ and assets/level1/extras/
  - enemies_b43_contact.png  (both at 1x and 3x) -> assets/level3/

Run from the repository root:
    blender -b --factory-startup -noaudio -P assets/level3/build_enemies_b43.py
"""
import copy
import math
import os
import sys
import tempfile

import bpy
import numpy as np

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

SEED = 4343

ASSETS = {
    "enemy_neutrophil": {"kind": "sprite", "size": (44, 38)},
    "enemy_thrombus": {"kind": "sprite", "size": (80, 70)},
}

CONTACT_SHEET_NAME = "enemies_b43_contact"

STYLE = copy.deepcopy(l3.STYLE)
STYLE["seed"] = SEED
STYLE["palette"].update({
    # Neutrophil pale lilac-white cytoplasm & ruffled membrane
    "lilac_white": (0.95, 0.90, 1.00, 1.0),
    "lilac_pale": (0.86, 0.78, 0.97, 1.0),
    "lilac_mid": (0.72, 0.59, 0.89, 1.0),
    "lilac_rim": (0.58, 0.44, 0.80, 1.0),
    # Neutrophil dark granular multi-lobed core
    "core_dark": (0.025, 0.008, 0.055, 1.0),
    "core_plum": (0.14, 0.032, 0.24, 1.0),
    "granule_violet": (0.26, 0.045, 0.34, 1.0),
    "granule_crimson": (0.78, 0.055, 0.14, 1.0),
    # Thrombus dark red layered coagulated clot & cracked glossy surface
    "clot_blackred": (0.09, 0.006, 0.014, 1.0),
    "clot_dark": (0.22, 0.012, 0.024, 1.0),
    "clot_mid": (0.44, 0.024, 0.040, 1.0),
    "clot_edge": (0.68, 0.048, 0.068, 1.0),
    "crack_hot": (1.00, 0.32, 0.08, 1.0),
    "crack_crimson": (0.98, 0.09, 0.12, 1.0),
    # Trailing pale fibrin strands (high contrast over crimson backgrounds)
    "fibrin_pale": (0.95, 0.88, 0.78, 1.0),
    "fibrin_stained": (0.82, 0.64, 0.56, 1.0),
    "fibrin_glow": (1.00, 0.93, 0.83, 1.0),
})
STYLE["materials"].update({
    "neutro_cytoplasm": {
        "color": "lilac_white",
        "accent": "lilac_pale",
        "roughness": 0.14,
        "metallic": 0.0,
        "coat": 0.92,
        "coat_roughness": 0.05,
        "subsurface": 0.32,
        "noise_scale": 5.5,
        "emission": 0.24,
        "emission_color": "lilac_white",
    },
    "neutro_lobe": {
        "color": "lilac_pale",
        "accent": "lilac_mid",
        "roughness": 0.12,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.04,
        "subsurface": 0.28,
        "noise_scale": 6.5,
        "emission": 0.20,
        "emission_color": "lilac_white",
    },
    "neutro_membrane": {
        "color": "lilac_white",
        "accent": "lilac_rim",
        "roughness": 0.12,
        "metallic": 0.0,
        "coat": 0.25,
        "coat_roughness": 0.08,
        "subsurface": 0.0,
        "noise_scale": 6.0,
        "emission": 0.02,
        "emission_color": "lilac_white",
        "fresnel_alpha": (0.0, 0.58),
        "blended": True,
    },
    "neutro_nucleus": {
        "color": "core_dark",
        "accent": "core_plum",
        "roughness": 0.34,
        "metallic": 0.0,
        "coat": 0.22,
        "coat_roughness": 0.14,
        "subsurface": 0.0,
        "noise_scale": 7.0,
        "emission": 0.0,
        "emission_color": "core_dark",
    },
    "neutro_chromatin": {
        "color": "core_plum",
        "accent": "core_dark",
        "roughness": 0.18,
        "metallic": 0.02,
        "coat": 0.70,
        "coat_roughness": 0.08,
        "subsurface": 0.04,
        "noise_scale": 8.0,
        "emission": 0.02,
        "emission_color": "core_plum",
    },
    "neutro_granule": {
        "color": "granule_violet",
        "accent": "core_dark",
        "roughness": 0.14,
        "metallic": 0.0,
        "coat": 0.85,
        "coat_roughness": 0.05,
        "subsurface": 0.06,
        "noise_scale": 9.0,
        "emission": 0.08,
        "emission_color": "granule_violet",
    },
    "neutro_granule_red": {
        "color": "granule_crimson",
        "accent": "crimson_deep",
        "roughness": 0.10,
        "metallic": 0.0,
        "coat": 0.95,
        "coat_roughness": 0.04,
        "subsurface": 0.14,
        "noise_scale": 8.5,
        "emission": 0.42,
        "emission_color": "granule_crimson",
    },
    "clot_crust_dark": {
        "color": "clot_dark",
        "accent": "clot_blackred",
        "roughness": 0.08,
        "metallic": 0.04,
        "coat": 1.0,
        "coat_roughness": 0.03,
        "subsurface": 0.08,
        "noise_scale": 6.5,
        "emission": 0.02,
        "emission_color": "clot_dark",
    },
    "clot_crust_mid": {
        "color": "clot_mid",
        "accent": "clot_dark",
        "roughness": 0.09,
        "metallic": 0.02,
        "coat": 1.0,
        "coat_roughness": 0.03,
        "subsurface": 0.14,
        "noise_scale": 7.5,
        "emission": 0.05,
        "emission_color": "clot_mid",
    },
    "clot_crust_rim": {
        "color": "clot_edge",
        "accent": "clot_mid",
        "roughness": 0.08,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.03,
        "subsurface": 0.20,
        "noise_scale": 8.0,
        "emission": 0.12,
        "emission_color": "clot_edge",
    },
    "crack_crimson_glow": {
        "color": "crack_crimson",
        "accent": "crimson_bright",
        "roughness": 0.08,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.03,
        "subsurface": 0.16,
        "noise_scale": 7.0,
        "emission": 1.45,
        "emission_color": "crack_crimson",
    },
    "crack_amber_glow": {
        "color": "crack_hot",
        "accent": "bile_amber",
        "roughness": 0.07,
        "metallic": 0.0,
        "coat": 1.0,
        "coat_roughness": 0.03,
        "subsurface": 0.12,
        "noise_scale": 6.5,
        "emission": 2.30,
        "emission_color": "bile_amber",
    },
    "fibrin_strand": {
        "color": "fibrin_pale",
        "accent": "fibrin_stained",
        "roughness": 0.16,
        "metallic": 0.0,
        "coat": 0.88,
        "coat_roughness": 0.07,
        "subsurface": 0.22,
        "noise_scale": 8.0,
        "emission": 0.34,
        "emission_color": "fibrin_glow",
    },
    "fibrin_silk": {
        "color": "fibrin_glow",
        "accent": "fibrin_pale",
        "roughness": 0.13,
        "metallic": 0.0,
        "coat": 0.95,
        "coat_roughness": 0.05,
        "subsurface": 0.28,
        "noise_scale": 9.0,
        "emission": 0.48,
        "emission_color": "fibrin_glow",
    },
})
STYLE["camera"]["margin"] = 1.16
STYLE["contact_sheet"].update({
    "width": 760,
    "height": 420,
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
    m = bpy.data.materials.new("l3b43_" + key)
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
        aramp.color_ramp.elements[0].position = 0.40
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
        f"level3 b43 rendered {name} ({arr.shape[1]}x{arr.shape[0]}) -> {out_path} & {extras_path}",
        flush=True,
    )
    return arr


# ---------------------------------------------------------------------------
# Enemy Builders (side view facing +X; SkinnedSprite flip_h faces them left)
# ---------------------------------------------------------------------------

def build_enemy_neutrophil():
    """44x38 pale lilac multi-lobed white cell with a dark granular core, facing +X."""
    reset_scene()

    # Luminous pale lilac-white cytoplasm backing (+Y) so the cell pops over crimson backgrounds
    blob(
        "neutro_cyto_base",
        (0.00, 0.34, 0.00),
        (0.92, 0.36, 0.78),
        "neutro_cytoplasm",
        seed=1.4,
        wobble=0.08,
        subdivisions=3,
    )

    # Distinct multi-lobed pale lilac cell body lobes arranged with clear +X forward reach
    lobe_specs = [
        # Forward upper probing pseudopod (+X, +Z)
        ((0.76, 0.14, 0.36), (0.48, 0.32, 0.34), (0.0, 0.24, 0.0), "neutro_cytoplasm"),
        # Forward lower probing pseudopod (+X, -Z)
        ((0.80, 0.14, -0.30), (0.46, 0.32, 0.32), (0.0, -0.22, 0.0), "neutro_cytoplasm"),
        # Forward central snout lobe (+X)
        ((0.64, 0.20, 0.02), (0.42, 0.32, 0.34), (0.0, 0.0, 0.0), "neutro_lobe"),
        # Upper dorsal lobe (+Z)
        ((-0.02, 0.18, 0.68), (0.48, 0.32, 0.38), (0.0, -0.10, 0.0), "neutro_lobe"),
        # Lower ventral lobe (-Z)
        ((0.02, 0.18, -0.68), (0.48, 0.32, 0.36), (0.0, 0.10, 0.0), "neutro_lobe"),
        # Upper-rear lobe (-X, +Z)
        ((-0.68, 0.18, 0.44), (0.44, 0.32, 0.36), (0.0, -0.26, 0.0), "neutro_lobe"),
        # Lower-rear lobe (-X, -Z)
        ((-0.66, 0.18, -0.44), (0.44, 0.32, 0.36), (0.0, 0.24, 0.0), "neutro_lobe"),
        # Tapered trailing rear lobe (-X) for directional silhouette
        ((-0.94, 0.20, 0.02), (0.42, 0.28, 0.30), (0.0, 0.0, 0.0), "neutro_lobe"),
    ]
    for idx, (loc, sc, rot, mat_key) in enumerate(lobe_specs):
        blob(
            f"neutro_lobe_{idx}",
            loc,
            sc,
            mat_key,
            seed=10.0 + idx * 1.9,
            wobble=0.09,
            subdivisions=3,
            rot=rot,
        )

    # Signature polymorphonuclear 3-lobed dark purple-black nucleus suspended in center-rear
    nucleus_lobes = [
        ((-0.32, -0.26, 0.25), (0.31, 0.22, 0.28), "neutro_nucleus"),
        ((-0.34, -0.26, -0.25), (0.29, 0.22, 0.27), "neutro_nucleus"),
        ((0.14, -0.26, 0.02), (0.31, 0.22, 0.28), "neutro_nucleus"),
    ]
    for idx, (loc, sc, mat_key) in enumerate(nucleus_lobes):
        blob(
            f"neutro_nuc_lobe_{idx}",
            loc,
            sc,
            mat_key,
            seed=30.0 + idx * 2.3,
            wobble=0.06,
            subdivisions=3,
        )

    # Thin chromatin filament bridges linking the three nuclear lobes
    bridge_paths = [
        [(-0.34, -0.22, 0.16), (-0.40, -0.24, 0.00), (-0.36, -0.22, -0.16)],
        [(-0.24, -0.22, 0.20), (-0.06, -0.24, 0.14), (0.08, -0.22, 0.06)],
        [(-0.26, -0.22, -0.20), (-0.08, -0.24, -0.12), (0.08, -0.22, -0.04)],
    ]
    for idx, pts in enumerate(bridge_paths):
        tube(f"neutro_chromatin_{idx}", pts, 0.060, "neutro_chromatin", bevel_res=2)

    # Dense dark violet & crimson azurophilic granules clustered around the core
    granule_specs = [
        # (loc, scale, mat_key)
        ((-0.08, -0.28, 0.34), (0.095, 0.08, 0.095), "neutro_granule"),
        ((-0.06, -0.28, -0.34), (0.095, 0.08, 0.095), "neutro_granule"),
        ((0.36, -0.26, 0.24), (0.090, 0.08, 0.090), "neutro_granule"),
        ((0.38, -0.26, -0.22), (0.090, 0.08, 0.090), "neutro_granule"),
        ((-0.58, -0.24, 0.02), (0.095, 0.08, 0.095), "neutro_granule"),
        ((-0.18, -0.30, 0.02), (0.085, 0.07, 0.085), "neutro_granule"),
        ((0.24, -0.27, 0.44), (0.080, 0.07, 0.080), "neutro_granule_red"),
        ((0.26, -0.27, -0.42), (0.080, 0.07, 0.080), "neutro_granule_red"),
        ((-0.50, -0.24, 0.38), (0.075, 0.07, 0.075), "neutro_granule_red"),
        ((-0.50, -0.24, -0.38), (0.075, 0.07, 0.075), "neutro_granule_red"),
    ]
    for idx, (loc, sc, mat_key) in enumerate(granule_specs):
        blob(
            f"neutro_granule_{idx}",
            loc,
            sc,
            mat_key,
            seed=50.0 + idx * 1.3,
            wobble=0.05,
            subdivisions=2,
        )

    # Forward-facing (+X) glowing bile-amber chemotactic sensor vesicles (cues facing direction)
    for idx, (loc, sc, mat_key) in enumerate([
        ((0.64, -0.25, 0.14), (0.095, 0.08, 0.095), "bile_glow"),
        ((0.66, -0.25, -0.12), (0.090, 0.08, 0.090), "bile_glow"),
        ((0.70, -0.28, 0.14), (0.048, 0.045, 0.048), "bile_hot"),
        ((0.72, -0.28, -0.12), (0.045, 0.045, 0.045), "bile_hot"),
    ]):
        blob(
            f"neutro_sensor_{idx}",
            loc,
            sc,
            mat_key,
            seed=72.0 + idx * 1.7,
            wobble=0.03,
            subdivisions=2,
        )

    # Translucent Fresnel lilac outer membrane shell wrapping the front (-Y)
    blob(
        "neutro_outer_membrane",
        (0.02, -0.46, 0.00),
        (0.94, 0.15, 0.78),
        "neutro_membrane",
        seed=88.0,
        wobble=0.08,
        subdivisions=4,
    )

    # Delicate pale lilac membrane crest ridges framing the silhouette
    ruffle_paths = [
        [(-0.76, -0.32, 0.42), (-0.06, -0.36, 0.74), (0.58, -0.32, 0.48), (0.94, -0.26, 0.30)],
        [(-0.74, -0.32, -0.42), (-0.04, -0.36, -0.74), (0.60, -0.32, -0.46), (0.96, -0.26, -0.26)],
    ]
    for idx, pts in enumerate(ruffle_paths):
        tube(f"neutro_ruffle_{idx}", pts, 0.048, "neutro_membrane", bevel_res=2)

    return render_sprite("enemy_neutrophil")


def build_enemy_thrombus():
    """80x70 huge dark red layered clot with a glossy cracked surface and trailing fibrin."""
    reset_scene()

    # Glowing molten-crimson inner clot core (+Y) that peeks through surface cracks
    blob(
        "thrombus_inner_core",
        (0.24, 0.24, 0.00),
        (1.06, 0.56, 0.96),
        "crack_crimson_glow",
        seed=2.1,
        wobble=0.07,
        subdivisions=3,
    )

    # Deep rear clot under-layer (darkest coagulated stratum)
    under_layers = [
        ((-0.26, 0.14, 0.62), (0.68, 0.46, 0.52), (0.0, -0.24, 0.0), "clot_crust_dark"),
        ((-0.28, 0.14, -0.62), (0.68, 0.46, 0.50), (0.0, 0.24, 0.0), "clot_crust_dark"),
        ((-0.52, 0.16, 0.02), (0.58, 0.48, 0.62), (0.0, 0.04, 0.0), "clot_crust_dark"),
        ((0.88, 0.12, 0.46), (0.58, 0.44, 0.48), (0.0, 0.32, 0.0), "clot_crust_mid"),
        ((0.86, 0.12, -0.48), (0.58, 0.44, 0.46), (0.0, -0.30, 0.0), "clot_crust_mid"),
    ]
    for idx, (loc, sc, rot, mat_key) in enumerate(under_layers):
        blob(
            f"thrombus_under_{idx}",
            loc,
            sc,
            mat_key,
            seed=12.0 + idx * 2.1,
            wobble=0.10,
            subdivisions=3,
            rot=rot,
        )

    # Mid-strata overlapping clot terraces (gives unmistakable layered coagulation silhouette)
    mid_strata = [
        ((0.28, -0.06, 0.80), (0.76, 0.44, 0.40), (0.0, 0.10, 0.0), "clot_crust_mid"),
        ((0.26, -0.06, -0.80), (0.76, 0.44, 0.40), (0.0, -0.10, 0.0), "clot_crust_mid"),
        ((1.16, -0.04, 0.04), (0.56, 0.46, 0.58), (0.0, 0.0, 0.0), "clot_crust_rim"),
        ((-0.34, -0.08, 0.26), (0.56, 0.42, 0.44), (0.0, -0.18, 0.0), "clot_crust_dark"),
        ((-0.34, -0.08, -0.28), (0.56, 0.42, 0.44), (0.0, 0.18, 0.0), "clot_crust_dark"),
    ]
    for idx, (loc, sc, rot, mat_key) in enumerate(mid_strata):
        blob(
            f"thrombus_stratum_{idx}",
            loc,
            sc,
            mat_key,
            seed=25.0 + idx * 2.4,
            wobble=0.09,
            subdivisions=3,
            rot=rot,
        )

    # Raised glossy dark-red fractured surface plates on the front (-Y) separated by crack channels
    crust_plates = [
        # (loc, scale, rot, mat_key)
        # Upper-forward glossy plate
        ((0.58, -0.44, 0.42), (0.52, 0.24, 0.36), (0.0, 0.18, 0.0), "clot_crust_dark"),
        # Lower-forward glossy plate
        ((0.56, -0.44, -0.42), (0.52, 0.24, 0.36), (0.0, -0.16, 0.0), "clot_crust_dark"),
        # Front prow glossy plate (+X)
        ((1.06, -0.38, 0.02), (0.38, 0.24, 0.34), (0.0, 0.0, 0.0), "clot_crust_mid"),
        # Central-rear upper plate
        ((-0.10, -0.46, 0.38), (0.44, 0.24, 0.32), (0.0, -0.14, 0.0), "clot_crust_mid"),
        # Central-rear lower plate
        ((-0.10, -0.46, -0.38), (0.44, 0.24, 0.32), (0.0, 0.14, 0.0), "clot_crust_dark"),
        # Center-front raised clot cap
        ((0.24, -0.52, 0.00), (0.38, 0.22, 0.28), (0.0, 0.04, 0.0), "clot_crust_dark"),
    ]
    for idx, (loc, sc, rot, mat_key) in enumerate(crust_plates):
        blob(
            f"thrombus_plate_{idx}",
            loc,
            sc,
            mat_key,
            seed=40.0 + idx * 1.9,
            wobble=0.07,
            subdivisions=3,
            rot=rot,
        )

    # Jagged glowing crimson & bile-amber surface cracks snaking between the glossy crust plates
    crack_paths = [
        # Main horizontal-jagged fault line from rear through center to prow
        (
            [
                (-0.56, -0.54, 0.04),
                (-0.14, -0.62, -0.08),
                (0.26, -0.64, 0.12),
                (0.68, -0.60, -0.04),
                (1.18, -0.48, 0.02),
            ],
            0.056,
            "crack_amber_glow",
        ),
        # Upper diagonal fracture branching across dorsal plates
        (
            [
                (0.24, -0.64, 0.12),
                (0.32, -0.62, 0.44),
                (0.14, -0.56, 0.78),
                (0.36, -0.44, 1.02),
            ],
            0.046,
            "crack_crimson_glow",
        ),
        # Lower diagonal fracture branching across ventral plates
        (
            [
                (0.22, -0.62, -0.06),
                (0.34, -0.60, -0.42),
                (0.18, -0.54, -0.78),
                (0.42, -0.42, -1.00),
            ],
            0.046,
            "crack_crimson_glow",
        ),
        # Forward upper fissure toward +X rim
        (
            [
                (0.68, -0.60, -0.04),
                (0.86, -0.56, 0.28),
                (1.12, -0.42, 0.56),
            ],
            0.042,
            "crack_amber_glow",
        ),
        # Forward lower fissure toward +X rim
        (
            [
                (0.68, -0.60, -0.04),
                (0.88, -0.56, -0.32),
                (1.10, -0.42, -0.58),
            ],
            0.042,
            "crack_crimson_glow",
        ),
        # Rear vertical seam
        (
            [
                (-0.18, -0.56, 0.68),
                (-0.24, -0.60, 0.18),
                (-0.20, -0.60, -0.22),
                (-0.14, -0.54, -0.68),
            ],
            0.038,
            "crack_crimson_glow",
        ),
    ]
    for idx, (pts, rad, mat_key) in enumerate(crack_paths):
        tube(f"thrombus_crack_{idx}", pts, rad, mat_key, bevel_res=2)

    # Dark ridged vein-crust collars framing key strata edges for deep silhouette contrast
    ridge_paths = [
        [(-0.46, -0.34, 0.72), (0.24, -0.42, 0.96), (0.94, -0.32, 0.66)],
        [(-0.46, -0.34, -0.72), (0.24, -0.42, -0.96), (0.94, -0.32, -0.66)],
    ]
    for idx, pts in enumerate(ridge_paths):
        tube(f"thrombus_ridge_{idx}", pts, 0.068, "vein", bevel_res=2)

    # Glossy trapped crimson clot nodules & pressurized bile-amber fissure nodes
    for idx, (loc, sc, mat_key) in enumerate([
        ((0.26, -0.66, 0.12), (0.12, 0.09, 0.11), "bile_hot"),
        ((0.70, -0.62, -0.04), (0.11, 0.09, 0.10), "bile_glow"),
        ((0.94, -0.50, 0.34), (0.12, 0.09, 0.11), "glossy_crimson"),
        ((0.92, -0.50, -0.34), (0.12, 0.09, 0.11), "glossy_crimson"),
        ((-0.16, -0.62, -0.08), (0.10, 0.08, 0.10), "bile_glow"),
    ]):
        blob(
            f"thrombus_node_{idx}",
            loc,
            sc,
            mat_key,
            seed=60.0 + idx * 1.6,
            wobble=0.05,
            subdivisions=2,
        )

    # Trailing pale fibrin mesh strands streaming off the rear (-X) of the clot
    fibrin_strands = [
        # Upper sweeping fibrin cord
        (
            [
                (-0.48, -0.10, 0.62),
                (-0.96, -0.16, 0.82),
                (-1.42, -0.10, 0.68),
                (-1.54, -0.12, 0.86),
            ],
            0.058,
            "fibrin_silk",
        ),
        # Upper-mid tangled fibrin strand
        (
            [
                (-0.56, -0.08, 0.28),
                (-1.04, -0.14, 0.38),
                (-1.52, -0.10, 0.20),
                (-1.66, -0.12, 0.34),
            ],
            0.064,
            "fibrin_strand",
        ),
        # Central thick trailing fibrin tether
        (
            [
                (-0.60, -0.12, -0.02),
                (-1.08, -0.18, -0.12),
                (-1.56, -0.12, 0.02),
                (-1.70, -0.14, -0.14),
            ],
            0.068,
            "fibrin_silk",
        ),
        # Lower-mid wavy fibrin strand
        (
            [
                (-0.56, -0.08, -0.34),
                (-1.02, -0.14, -0.48),
                (-1.48, -0.10, -0.32),
                (-1.62, -0.12, -0.50),
            ],
            0.060,
            "fibrin_strand",
        ),
        # Lower sweeping fibrin cord
        (
            [
                (-0.46, -0.10, -0.66),
                (-0.92, -0.16, -0.84),
                (-1.38, -0.10, -0.70),
                (-1.50, -0.12, -0.86),
            ],
            0.054,
            "fibrin_strand",
        ),
        # Cross-linked fibrin web bridges weaving the trailing strands together
        (
            [
                (-0.94, -0.16, 0.80),
                (-1.04, -0.16, 0.36),
                (-1.08, -0.18, -0.12),
                (-1.00, -0.16, -0.48),
                (-0.92, -0.16, -0.82),
            ],
            0.042,
            "fibrin_silk",
        ),
        (
            [
                (-1.42, -0.12, 0.66),
                (-1.52, -0.12, 0.20),
                (-1.56, -0.14, 0.00),
                (-1.48, -0.12, -0.34),
                (-1.38, -0.12, -0.68),
            ],
            0.038,
            "fibrin_strand",
        ),
        # Surface fibrin filaments gripping the rear flank of the clot
        (
            [(-0.08, -0.56, 0.56), (-0.42, -0.44, 0.42), (-0.74, -0.22, 0.50)],
            0.040,
            "fibrin_silk",
        ),
        (
            [(-0.06, -0.56, -0.54), (-0.40, -0.44, -0.40), (-0.72, -0.22, -0.48)],
            0.040,
            "fibrin_silk",
        ),
    ]
    for idx, (pts, rad, mat_key) in enumerate(fibrin_strands):
        tube(f"thrombus_fibrin_{idx}", pts, rad, mat_key, bevel_res=2)

    # Small caught dark-red clot droplets clinging to the trailing fibrin net
    for idx, (loc, sc, mat_key) in enumerate([
        ((-1.04, -0.22, 0.36), (0.12, 0.10, 0.11), "glossy_crimson"),
        ((-1.54, -0.20, 0.02), (0.11, 0.09, 0.11), "clot_crust_mid"),
        ((-1.02, -0.20, -0.46), (0.11, 0.09, 0.10), "glossy_crimson"),
        ((-1.44, -0.18, 0.68), (0.09, 0.08, 0.09), "clot_crust_rim"),
        ((-1.46, -0.18, -0.34), (0.09, 0.08, 0.09), "clot_crust_mid"),
    ]):
        blob(
            f"thrombus_droplet_{idx}",
            loc,
            sc,
            mat_key,
            seed=80.0 + idx * 1.4,
            wobble=0.07,
            subdivisions=2,
        )

    return render_sprite("enemy_thrombus")


# ---------------------------------------------------------------------------
# Contact sheet (both enemies at 1x and 3x over blood-red and dark swatches)
# ---------------------------------------------------------------------------

def build_contact_sheet():
    cs = STYLE["contact_sheet"]
    w, h = cs["width"], cs["height"]
    canvas = np.zeros((h, w, 4), dtype=np.uint8)
    canvas[:, :] = cs["bg_dark"]

    l3.draw_text(canvas, 28, 18, "LEVEL 3 BLOOD ENEMIES B43 - 1X AND 3X", cs["label_color"], scale=2)

    order = ("enemy_neutrophil", "enemy_thrombus")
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
        l3.draw_text(canvas, x0 + 12, panel_y0 + 10, f"{short_name} {sw}X{sh}", cs["label_color"], scale=1)

        bw, bh = sw * scale_big, sh * scale_big
        bx = x0 + (panel_w - bw) // 2
        by = panel_y0 + 26 + (216 - bh) // 2
        l3.alpha_blit(canvas, sprite, bx, by, scale=scale_big)
        l3.draw_text(canvas, x0 + 12, panel_y0 + 244, "3X", cs["sub_label_color"], scale=1)

        sx0 = x0 + 12
        sx1 = x0 + panel_w - 12
        sy0 = panel_y0 + 258
        sy1 = panel_y1 - 8
        mid_x = (sx0 + sx1) // 2
        canvas[sy0:sy1, sx0:mid_x] = cs["bg_dark"]
        canvas[sy0:sy1, mid_x:sx1] = cs["bg_red"]
        ox = x0 + (panel_w - sw) // 2
        oy = sy0 + ((sy1 - sy0) - sh) // 2
        l3.alpha_blit(canvas, sprite, ox, oy, scale=1)
        l3.draw_text(canvas, sx0 + 4, sy0 + 4, "1X", cs["sub_label_color"], scale=1)

    out_path = os.path.join(OUT_DIR, CONTACT_SHEET_NAME + ".png")
    l3.write_png(out_path, canvas)
    print(f"level3 b43 rendered {CONTACT_SHEET_NAME} ({w}x{h}) -> {out_path}", flush=True)
    return canvas


BUILDERS = {
    "enemy_neutrophil": build_enemy_neutrophil,
    "enemy_thrombus": build_enemy_thrombus,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    os.makedirs(EXTRAS_DIR, exist_ok=True)
    for name, fn in BUILDERS.items():
        fn()
    build_contact_sheet()


if __name__ == "__main__":
    main()
