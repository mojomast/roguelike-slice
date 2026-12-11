"""Procedural biomech audition assets. Run from the repository root:
    blender -b -P assets/auditions/biomech/build.py
"""
import math
import os
import struct
import sys
import tempfile
import zlib

import bpy
from mathutils import Vector

SHARED = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "_shared"))
if SHARED not in sys.path:
    sys.path.insert(0, SHARED)
import asset_list  # noqa: E402

STYLE = {
    "palette": {
        "flesh": (0.58, 0.115, 0.16, 1.0),
        "flesh_light": (0.94, 0.39, 0.43, 1.0),
        "flesh_dark": (0.18, 0.018, 0.035, 1.0),
        "bone": (0.82, 0.74, 0.56, 1.0),
        "bone_dark": (0.28, 0.22, 0.15, 1.0),
        "sickly": (0.35, 0.95, 0.28, 1.0),
        "sickly_dark": (0.045, 0.20, 0.055, 1.0),
        "metal": (0.12, 0.105, 0.12, 1.0),
        "membrane": (0.70, 0.16, 0.25, 1.0),
        "flame_hot": (0.82, 1.0, 0.28, 1.0),
        "flame_edge": (0.12, 0.58, 0.15, 1.0),
        "sheet_bg": (0.055, 0.018, 0.026, 1.0),
    },
    "materials": {
        "flesh": {"color": "flesh", "accent": "flesh_light", "roughness": 0.24, "metallic": 0.0, "noise_scale": 5.0, "noise_strength": 0.50, "subsurface": 0.12, "emission": 0.0},
        "wet_flesh": {"color": "flesh_light", "accent": "flesh", "roughness": 0.13, "metallic": 0.0, "noise_scale": 7.0, "noise_strength": 0.45, "subsurface": 0.22, "emission": 0.0},
        "dark_flesh": {"color": "flesh_dark", "accent": "flesh", "roughness": 0.30, "metallic": 0.0, "noise_scale": 4.0, "noise_strength": 0.35, "subsurface": 0.08, "emission": 0.0},
        "bone": {"color": "bone", "accent": "bone_dark", "roughness": 0.38, "metallic": 0.05, "noise_scale": 6.0, "noise_strength": 0.30, "subsurface": 0.03, "emission": 0.0},
        "bone_dark": {"color": "bone_dark", "accent": "flesh_dark", "roughness": 0.44, "metallic": 0.0, "noise_scale": 5.0, "noise_strength": 0.32, "subsurface": 0.02, "emission": 0.0},
        "metal": {"color": "metal", "accent": "bone_dark", "roughness": 0.24, "metallic": 0.72, "noise_scale": 10.0, "noise_strength": 0.18, "subsurface": 0.0, "emission": 0.0},
        "membrane": {"color": "membrane", "accent": "flesh_dark", "roughness": 0.19, "metallic": 0.0, "noise_scale": 8.0, "noise_strength": 0.48, "subsurface": 0.20, "emission": 0.0},
        "sickly": {"color": "sickly", "accent": "sickly_dark", "roughness": 0.18, "metallic": 0.0, "noise_scale": 5.0, "noise_strength": 0.25, "subsurface": 0.08, "emission": 1.8},
        "flame": {"color": "flame_hot", "accent": "flame_edge", "roughness": 0.10, "metallic": 0.0, "noise_scale": 4.0, "noise_strength": 0.45, "subsurface": 0.0, "emission": 4.0},
    },
    "shading": {"world_color": (0.012, 0.004, 0.008, 1.0), "world_strength": 0.32, "key_energy": 3.2, "fill_energy": 1.15, "point_energy": 90.0},
    "outline": {"enabled": False, "thickness": 0.025, "color": "flesh_dark"},
    "render": {"engine": "BLENDER_EEVEE_NEXT", "samples": 8, "scale": 100, "background_scale": 50},
    "camera": {"margin": 1.08, "distance": 18.0, "background_width": 16.0, "background_height": 9.0},
    "background": {"seed": 19, "far_plane_color": "flesh_dark", "features": 9},
}

MATS = {}


def out_dir():
    return os.environ.get("AUDITION_OUT") or os.path.dirname(os.path.abspath(__file__))


def reset_scene():
    scene = bpy.context.scene
    for obj in list(scene.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    scene.render.engine = STYLE["render"]["engine"]
    scene.eevee.taa_render_samples = STYLE["render"]["samples"]
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    scene.render.film_transparent = True
    scene.world.use_nodes = True
    bg = scene.world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = STYLE["shading"]["world_color"]
    bg.inputs["Strength"].default_value = STYLE["shading"]["world_strength"]
    try:
        scene.view_settings.view_transform = "AgX"
        scene.view_settings.look = "AgX - Medium High Contrast"
    except TypeError:
        pass


def mat(key):
    if key in MATS:
        return MATS[key]
    spec = STYLE["materials"][key]
    pal = STYLE["palette"]
    m = bpy.data.materials.new("biomech_" + key)
    m.use_nodes = True
    m.diffuse_color = pal[spec["color"]]
    nodes = m.node_tree.nodes
    links = m.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    bsdf.inputs["Metallic"].default_value = spec["metallic"]
    bsdf.inputs["Roughness"].default_value = spec["roughness"]
    bsdf.inputs["Subsurface Weight"].default_value = spec["subsurface"]
    bsdf.inputs["Emission Color"].default_value = pal[spec["color"]]
    bsdf.inputs["Emission Strength"].default_value = spec["emission"]
    tex = nodes.new("ShaderNodeTexNoise")
    tex.inputs["Scale"].default_value = spec["noise_scale"]
    tex.inputs["Detail"].default_value = 3.0
    tex.inputs["Roughness"].default_value = 0.72
    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].color = pal[spec["accent"]]
    ramp.color_ramp.elements[1].color = pal[spec["color"]]
    ramp.color_ramp.elements[0].position = 0.25
    ramp.color_ramp.elements[1].position = 0.78
    coord = nodes.new("ShaderNodeTexCoord")
    links.new(coord.outputs["Generated"], tex.inputs["Vector"])
    links.new(tex.outputs["Fac"], ramp.inputs["Fac"])
    links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    MATS[key] = m
    return m


def use_mat(obj, key):
    obj.data.materials.append(mat(key))


def smooth(obj):
    if obj.type == "MESH":
        for poly in obj.data.polygons:
            poly.use_smooth = True


def organicize(obj, seed, amount):
    for v in obj.data.vertices:
        p = v.co
        n = (math.sin(p.x * 3.1 + seed) + math.sin(p.y * 4.3 + seed * 1.7)
             + math.sin(p.z * 5.1 + seed * 0.6) + math.sin((p.x + p.y - p.z) * 4.0 + seed * 2.2)) * 0.25
        v.co = p * (1.0 + amount * n)
    obj.data.update()


def blob(name, loc, scale, material, seed=0.0, wobble=0.10, subdivisions=2):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=subdivisions, radius=1.0, location=loc)
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    if wobble:
        organicize(obj, seed, wobble)
    use_mat(obj, material)
    smooth(obj)
    return obj


def spike(name, loc, radius, length, direction, material, vertices=12):
    bpy.ops.mesh.primitive_cone_add(vertices=vertices, radius1=radius, radius2=0.0, depth=length, location=loc)
    obj = bpy.context.object
    obj.name = name
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = Vector(direction).normalized().to_track_quat("Z", "Y")
    use_mat(obj, material)
    smooth(obj)
    return obj


def cylinder(name, loc, radius, length, direction, material, vertices=16):
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=length, location=loc)
    obj = bpy.context.object
    obj.name = name
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = Vector(direction).normalized().to_track_quat("Z", "Y")
    use_mat(obj, material)
    smooth(obj)
    return obj


def tube(name, points, radius, material, cyclic=False):
    curve = bpy.data.curves.new(name, "CURVE")
    curve.dimensions = "3D"
    curve.resolution_u = 2
    curve.bevel_depth = radius
    curve.bevel_resolution = 2
    spline = curve.splines.new("BEZIER")
    spline.bezier_points.add(len(points) - 1)
    for bp, co in zip(spline.bezier_points, points):
        bp.co = co
        bp.handle_left_type = "AUTO"
        bp.handle_right_type = "AUTO"
    spline.use_cyclic_u = cyclic
    obj = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(obj)
    use_mat(obj, material)
    return obj


def fin(name, xz_points, thickness, y, material):
    verts = [(x, y - thickness * 0.5, z) for x, z in xz_points] + [(x, y + thickness * 0.5, z) for x, z in xz_points]
    n = len(xz_points)
    faces = [tuple(range(n)), tuple(range(n, n * 2))]
    faces += [(i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)]
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    use_mat(obj, material)
    return obj


def plane_xz(name, width, height, y, material):
    w, h = width * 0.5, height * 0.5
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([(-w, y, -h), (w, y, -h), (w, y, h), (-w, y, h)], [], [(0, 1, 2, 3)])
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    use_mat(obj, material)
    return obj


def add_lights(background=False):
    def sun(name, energy, color, rot):
        data = bpy.data.lights.new(name, "SUN")
        data.energy = energy
        data.color = color[:3]
        obj = bpy.data.objects.new(name, data)
        obj.rotation_euler = rot
        bpy.context.collection.objects.link(obj)
    sun("KeySun", STYLE["shading"]["key_energy"], (1.0, 0.58, 0.55, 1.0), (math.radians(32), math.radians(-28), math.radians(-18)))
    sun("FillSun", STYLE["shading"]["fill_energy"], (0.35, 0.72, 0.48, 1.0), (math.radians(-24), math.radians(38), math.radians(24)))
    if not background:
        data = bpy.data.lights.new("WetGlint", "POINT")
        data.energy = STYLE["shading"]["point_energy"]
        data.color = (0.65, 1.0, 0.52)
        obj = bpy.data.objects.new("WetGlint", data)
        obj.location = (0.2, -3.5, 2.8)
        bpy.context.collection.objects.link(obj)


def geometry_objects():
    return [o for o in bpy.context.scene.objects if o.type in {"MESH", "CURVE"}]


def xz_bounds(objects):
    bpy.context.view_layer.update()
    minx = minz = 1e9
    maxx = maxz = -1e9
    for obj in objects:
        for corner in obj.bound_box:
            p = obj.matrix_world @ Vector(corner)
            minx, maxx = min(minx, p.x), max(maxx, p.x)
            minz, maxz = min(minz, p.z), max(maxz, p.z)
    return minx, maxx, minz, maxz


def render_scene(name, path, fixed_bounds=None, margin=None, scale=None):
    scene = bpy.context.scene
    w, h = asset_list.size(name)
    scene.render.resolution_x = w
    scene.render.resolution_y = h
    scene.render.resolution_percentage = scale or STYLE["render"]["scale"]
    aspect = w / h
    if fixed_bounds is None:
        fixed_bounds = xz_bounds(geometry_objects())
    minx, maxx, minz, maxz = fixed_bounds
    margin = margin or STYLE["camera"]["margin"]
    # Blender's ortho_scale is the horizontal frame width, not the height.
    ortho = max((maxx - minx) * margin, (maxz - minz) * margin * aspect)
    cam_data = bpy.data.cameras.new(name + "_camera")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = ortho
    cam_data.clip_start = 0.1
    cam_data.clip_end = 100.0
    cam = bpy.data.objects.new(name + "_camera", cam_data)
    cam.location = ((minx + maxx) * 0.5, -STYLE["camera"]["distance"], (minz + maxz) * 0.5)
    cam.rotation_euler = (math.pi * 0.5, 0.0, 0.0)
    bpy.context.collection.objects.link(cam)
    scene.camera = cam
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


# PNG helpers are stdlib-only so strips, tileable seams, normal maps and the
# contact sheet can be assembled without addons or external image libraries.
def read_png(path):
    data = open(path, "rb").read()
    pos, idat, w, h = 8, [], None, None
    while pos < len(data):
        n = struct.unpack(">I", data[pos:pos + 4])[0]
        typ, body = data[pos + 4:pos + 8], data[pos + 8:pos + 8 + n]
        pos += n + 12
        if typ == b"IHDR":
            w, h, depth, ctype, _, _, interlace = struct.unpack(">IIBBBBB", body)
            if depth != 8 or ctype != 6 or interlace:
                raise ValueError("unsupported PNG format in " + path)
        elif typ == b"IDAT":
            idat.append(body)
        elif typ == b"IEND":
            break
    raw = zlib.decompress(b"".join(idat))
    stride, bpp = w * 4, 4
    rows, prev = [], bytearray(stride)
    i = 0
    for _ in range(h):
        ft = raw[i]
        line = bytearray(raw[i + 1:i + 1 + stride])
        i += stride + 1
        if ft == 1:
            for x in range(bpp, stride):
                line[x] = (line[x] + line[x - bpp]) & 255
        elif ft == 2:
            for x in range(stride):
                line[x] = (line[x] + prev[x]) & 255
        elif ft == 3:
            for x in range(stride):
                line[x] = (line[x] + (((line[x - bpp] if x >= bpp else 0) + prev[x]) >> 1)) & 255
        elif ft == 4:
            for x in range(stride):
                a = line[x - bpp] if x >= bpp else 0
                b = prev[x]
                c = prev[x - bpp] if x >= bpp else 0
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                line[x] = (line[x] + (a if pa <= pb and pa <= pc else b if pb <= pc else c)) & 255
        rows.append(line)
        prev = line
    return w, h, rows


def write_png(path, w, h, rows):
    def chunk(typ, body):
        return struct.pack(">I", len(body)) + typ + body + struct.pack(">I", zlib.crc32(typ + body) & 0xffffffff)
    raw = b"".join(b"\x00" + bytes(row) for row in rows)
    data = (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(raw, 6)) + chunk(b"IEND", b""))
    with open(path, "wb") as f:
        f.write(data)


def resize_rows(rows, w, h, nw, nh):
    out = []
    for y in range(nh):
        src = rows[min(h - 1, (y * h) // nh)]
        row = bytearray(nw * 4)
        for x in range(nw):
            sx = min(w - 1, (x * w) // nw) * 4
            row[x * 4:x * 4 + 4] = src[sx:sx + 4]
        out.append(row)
    return out


def composite(dst, src, sw, sh, x0, y0):
    for sy in range(sh):
        dy = y0 + sy
        if dy < 0 or dy >= len(dst):
            continue
        srow, drow = src[sy], dst[dy]
        for sx in range(sw):
            dx = x0 + sx
            if dx < 0 or dx * 4 >= len(drow):
                continue
            si, di = sx * 4, dx * 4
            sa = srow[si + 3]
            if not sa:
                continue
            da = drow[di + 3]
            inv = 255 - sa
            oa = sa + (da * inv + 127) // 255
            if oa:
                for c in range(3):
                    num = srow[si + c] * sa * 255 + drow[di + c] * da * inv
                    drow[di + c] = min(255, (num + oa * 127) // (oa * 255))
                drow[di + 3] = oa


def place(dst, path, x, y, nw, nh):
    sw, sh, rows = read_png(path)
    if (sw, sh) != (nw, nh):
        rows = resize_rows(rows, sw, sh, nw, nh)
    composite(dst, rows, nw, nh, x, y)


def make_ship(flame_frame=None):
    blob("ShipHull", (0.0, 0.0, 0.0), (1.46, 0.46, 0.50), "bone", 2.1, 0.045, 3)
    blob("ShipFlesh", (-0.18, -0.12, -0.07), (1.22, 0.43, 0.42), "flesh", 3.8, 0.12, 3)
    blob("CockpitSac", (0.45, -0.43, 0.17), (0.53, 0.15, 0.25), "wet_flesh", 5.2, 0.10, 2)
    blob("CockpitEye", (0.61, -0.56, 0.20), (0.15, 0.055, 0.105), "sickly", 1.2, 0.03, 2)
    spike("BoneProw", (1.68, 0.0, 0.02), 0.27, 0.78, (1, 0, 0.03), "bone")
    cylinder("GunBarrel", (1.18, -0.40, -0.17), 0.07, 0.90, (1, 0, 0), "metal", 12)
    cylinder("EngineNozzle", (-1.47, 0.0, 0.0), 0.39, 0.52, (1, 0, 0), "metal", 16)
    fin("UpperFin", [(-0.72, 0.30), (-0.10, 0.92), (0.38, 0.32)], 0.16, 0.02, "bone")
    fin("LowerFin", [(-0.66, -0.30), (0.05, -0.84), (0.43, -0.28)], 0.16, 0.02, "bone")
    for x in (-0.82, -0.28, 0.30):
        tube("HullRib", [(x - 0.08, -0.49, 0.42), (x + 0.12, -0.56, 0.0), (x - 0.05, -0.49, -0.40)], 0.045, "bone")
    tube("TailTendrilA", [(-1.30, -0.06, 0.22), (-1.70, -0.12, 0.56), (-1.98, -0.08, 0.37)], 0.055, "wet_flesh")
    tube("TailTendrilB", [(-1.30, -0.06, -0.20), (-1.72, -0.12, -0.54), (-1.93, -0.08, -0.30)], 0.050, "wet_flesh")
    for x, z in ((-0.55, 0.20), (-0.08, -0.25), (0.35, -0.02)):
        blob("GreenGland", (x, -0.49, z), (0.095, 0.045, 0.075), "sickly", x * 4.0, 0.02, 1)
    if flame_frame is not None:
        lengths = (0.52, 0.86, 0.63, 1.02)
        widths = (0.25, 0.34, 0.22, 0.37)
        length, width = lengths[flame_frame], widths[flame_frame]
        spike("EngineFlame", (-1.72 - length * 0.48, 0.0, 0.0), width, length, (-1, 0, 0.04 * (flame_frame - 1.5)), "flame", 16)
        blob("FlameCore", (-1.76 - length * 0.24, -0.01, 0.0), (length * 0.28, width * 0.45, width * 0.55), "sickly", flame_frame + 8.0, 0.16, 2)


def sprite_setup(builder, name, path, bounds):
    reset_scene()
    builder()
    add_lights()
    render_scene(name, path, fixed_bounds=bounds)


def build_player_ship(out):
    sprite_setup(lambda: make_ship(None), "player_ship", os.path.join(out, asset_list.filename("player_ship")), (-2.12, 2.15, -1.00, 1.00))


def build_player_ship_thruster(out):
    frame_count = asset_list.ASSETS["player_ship_thruster"]["frames"]
    with tempfile.TemporaryDirectory() as tmp:
        strip = None
        sw = sh = 0
        for frame in range(frame_count):
            fp = os.path.join(tmp, "frame%d.png" % frame)
            sprite_setup(lambda f=frame: make_ship(f), "player_ship", fp, (-2.18, 2.15, -1.00, 1.00))
            sw, sh, rows = read_png(fp)
            if strip is None:
                strip = [bytearray(sw * 4 * frame_count) for _ in range(sh)]
            for y in range(sh):
                strip[y][frame * sw * 4:(frame + 1) * sw * 4] = rows[y]
        write_png(os.path.join(out, asset_list.filename("player_ship_thruster")), sw * frame_count, sh, strip)


def build_enemy_drone(out):
    def scene():
        blob("DroneBody", (0, 0, 0), (0.92, 0.55, 0.92), "wet_flesh", 4.2, 0.16, 3)
        blob("DroneEye", (0.43, -0.50, 0.10), (0.32, 0.14, 0.32), "sickly", 2.8, 0.04, 2)
        spike("DroneBeak", (1.00, 0, 0.02), 0.25, 0.62, (1, 0, 0), "bone")
        for ang in (-0.75, 0.0, 0.75):
            z = math.sin(ang) * 0.65
            tube("DroneRib", [(-0.45, -0.52, z), (0.0, -0.62, z * 0.65), (0.48, -0.52, z)], 0.055, "bone")
        tube("DroneTendrilA", [(-0.62, 0, 0.35), (-1.12, -0.04, 0.78), (-1.34, 0, 0.52)], 0.07, "flesh")
        tube("DroneTendrilB", [(-0.64, 0, -0.32), (-1.10, -0.04, -0.72), (-1.32, 0, -0.43)], 0.065, "flesh")
    sprite_setup(scene, "enemy_drone", os.path.join(out, asset_list.filename("enemy_drone")), (-1.50, 1.50, -1.45, 1.45))


def build_enemy_gunship(out):
    def scene():
        blob("GunshipBody", (-0.05, 0, 0), (1.42, 0.52, 0.56), "flesh", 7.0, 0.13, 3)
        blob("GunshipHead", (0.95, -0.05, 0.05), (0.62, 0.47, 0.48), "wet_flesh", 3.4, 0.10, 2)
        spike("GunshipHorn", (1.55, 0, 0.08), 0.24, 0.74, (1, 0, 0.08), "bone")
        cylinder("BoneCannonA", (0.86, -0.43, -0.19), 0.105, 1.20, (1, 0, 0), "bone", 12)
        cylinder("BoneCannonB", (0.67, -0.41, 0.22), 0.085, 0.95, (1, 0, 0), "bone", 12)
        fin("GunshipWingTop", [(-0.88, 0.26), (-0.20, 0.91), (0.55, 0.27)], 0.16, 0.05, "membrane")
        fin("GunshipWingBottom", [(-0.78, -0.25), (-0.08, -0.84), (0.52, -0.25)], 0.16, 0.05, "membrane")
        for x in (-0.75, -0.25, 0.28):
            tube("GunshipRib", [(x, -0.53, 0.47), (x + 0.16, -0.60, 0.0), (x, -0.53, -0.45)], 0.055, "bone")
        tube("GunshipTail", [(-1.20, 0, 0.1), (-1.70, -0.03, 0.40), (-1.98, 0, 0.18)], 0.085, "wet_flesh")
        blob("GunshipEye", (1.10, -0.48, 0.17), (0.14, 0.055, 0.11), "sickly", 1.1, 0.02, 1)
    sprite_setup(scene, "enemy_gunship", os.path.join(out, asset_list.filename("enemy_gunship")), (-2.10, 2.08, -0.98, 0.98))


def build_boss_core(out):
    def scene():
        blob("BossMass", (0, 0.05, 0), (1.75, 0.72, 1.18), "dark_flesh", 9.0, 0.17, 3)
        blob("BossHeart", (0.22, -0.53, 0.02), (0.82, 0.24, 0.68), "wet_flesh", 8.3, 0.10, 3)
        blob("BossNucleus", (0.35, -0.76, 0.04), (0.39, 0.10, 0.34), "sickly", 4.9, 0.06, 2)
        for ang in range(-2, 3):
            x = ang * 0.55
            tube("BossRibcage", [(x - 0.24, -0.66, 1.05), (x + 0.22, -0.80, 0.0), (x - 0.20, -0.66, -1.02)], 0.095, "bone")
        for i, z in enumerate((-0.85, -0.38, 0.42, 0.88)):
            spike("BossSpike", (-0.95 + 0.18 * i, 0.0, z), 0.18, 0.76, (-0.75, 0, z * 0.30), "bone")
        for i, z in enumerate((-0.78, 0.0, 0.76)):
            tube("BossTendril", [(-1.15, -0.02, z * 0.4), (-1.85, -0.04, z), (-2.18, 0.0, z * 0.72)], 0.12 - i * 0.015, "flesh")
        for x, z in ((-0.72, 0.48), (-0.38, -0.58), (0.86, 0.53), (1.02, -0.36)):
            blob("BossGland", (x, -0.66, z), (0.14, 0.055, 0.12), "sickly", x * 6.0, 0.02, 1)
    sprite_setup(scene, "boss_core", os.path.join(out, asset_list.filename("boss_core")), (-2.35, 2.25, -1.48, 1.48))


def build_bullet_player(out):
    def scene():
        spike("PlayerBoltBone", (0.06, 0, 0), 0.25, 1.20, (1, 0, 0), "bone", 12)
        blob("PlayerBoltCore", (-0.18, -0.01, 0), (0.47, 0.18, 0.20), "sickly", 2.0, 0.07, 2)
        tube("BoltVein", [(-0.55, -0.17, 0), (-0.05, -0.21, 0.09), (0.38, -0.16, 0)], 0.035, "flame")
    sprite_setup(scene, "bullet_player", os.path.join(out, asset_list.filename("bullet_player")), (-0.96, 0.96, -0.48, 0.48))


def build_bullet_enemy(out):
    def scene():
        blob("EnemySpore", (0, 0, 0), (0.48, 0.32, 0.48), "wet_flesh", 5.1, 0.13, 2)
        blob("EnemySporeEye", (0.12, -0.31, 0.05), (0.19, 0.08, 0.18), "sickly", 1.7, 0.02, 1)
        for z in (-0.28, 0.0, 0.28):
            tube("SporeCilia", [(-0.20, -0.02, z), (-0.52, 0, z * 1.35)], 0.035, "bone")
    sprite_setup(scene, "bullet_enemy", os.path.join(out, asset_list.filename("bullet_enemy")), (-0.66, 0.66, -0.64, 0.64))


def periodic_x(base_x):
    period = STYLE["camera"]["background_width"]
    return (base_x - period, base_x, base_x + period)


def bg_feature_positions(count, spread, seed):
    return [-spread + (2.0 * spread * i / max(1, count - 1)) + math.sin(i * 2.17 + seed) * 0.32 for i in range(count)]


def render_background(name, out, fill_plane, feature_kind):
    reset_scene()
    width = STYLE["camera"]["background_width"]
    height = STYLE["camera"]["background_height"]
    if fill_plane:
        plane_xz("FarFleshWall", width, height, 1.15, "dark_flesh")
    count = STYLE["background"]["features"]
    seed = STYLE["background"]["seed"] + (0 if name == "bg_layer_far" else 11 if name == "bg_layer_mid" else 23)
    positions = bg_feature_positions(count, width * 0.43, seed)
    for i, x0 in enumerate(positions):
        for x in periodic_x(x0):
            if feature_kind == "far":
                blob("FarWallLobe", (x, 0.70, 3.58 + math.sin(i) * 0.18), (1.35 + 0.18 * (i % 3), 0.52, 0.70), "dark_flesh", i + seed, 0.17, 2)
                blob("FarWallLobeLow", (x + 0.45, 0.68, -3.58 - math.cos(i) * 0.15), (1.45, 0.52, 0.75), "dark_flesh", i + seed * 2.0, 0.17, 2)
                if i % 2 == 0:
                    tube("FarRibArch", [(x - 0.40, 0.28, -3.35), (x + 0.25, 0.24, 0.0), (x - 0.30, 0.28, 3.35)], 0.12, "bone")
            elif feature_kind == "mid":
                tube("MidRibArch", [(x - 0.55, 0.05, -3.30), (x + 0.45, 0.0, 0.0), (x - 0.45, 0.05, 3.30)], 0.16, "bone")
                tube("MidVein", [(x - 1.0, -0.04, -2.8 + (i % 4)), (x, -0.08, -1.0 + (i % 3)), (x + 1.1, -0.04, -2.4 + ((i + 2) % 4))], 0.09, "membrane")
                blob("MidPolyp", (x + 0.25, -0.05, -2.65 + (i % 5) * 1.20), (0.35, 0.23, 0.42), "flesh", i + seed, 0.18, 2)
            else:
                tube("NearTendril", [(x - 0.75, -0.30, -4.0), (x + 0.15, -0.34, -2.0 + (i % 3)), (x + 0.82, -0.30, -4.1)], 0.24, "dark_flesh")
                if i % 2:
                    tube("NearBoneSilhouette", [(x - 0.40, -0.26, 4.0), (x + 0.15, -0.30, 2.2), (x + 0.55, -0.26, 4.0)], 0.18, "bone_dark")
                blob("NearCyst", (x - 0.25, -0.28, -3.20 + (i % 2) * 6.2), (0.48, 0.30, 0.58), "dark_flesh", i * 3.0, 0.18, 2)
    add_lights(background=True)
    path = os.path.join(out, asset_list.filename(name))
    scale = STYLE["render"]["background_scale"]
    render_scene(name, path, fixed_bounds=(-width * 0.5, width * 0.5, -height * 0.5, height * 0.5), margin=1.0, scale=scale)
    rw, rh, rows = read_png(path)
    w, h = asset_list.size(name)
    if (rw, rh) != (w, h):
        rows = resize_rows(rows, rw, rh, w, h)
    for row in rows:
        row[-4:] = row[:4]
    write_png(path, w, h, rows)


def build_bg_layer_far(out):
    render_background("bg_layer_far", out, True, "far")


def build_bg_layer_mid(out):
    render_background("bg_layer_mid", out, False, "mid")


def build_bg_layer_near(out):
    render_background("bg_layer_near", out, False, "near")


def build_player_ship_n(out):
    src = os.path.join(out, asset_list.filename("player_ship"))
    w, h, rows = read_png(src)
    out_rows = []
    for y in range(h):
        row = bytearray(w * 4)
        for x in range(w):
            def alpha(xx, yy):
                xx, yy = min(w - 1, max(0, xx)), min(h - 1, max(0, yy))
                return rows[yy][xx * 4 + 3] / 255.0
            dx = alpha(x + 1, y) - alpha(x - 1, y)
            dy = alpha(x, y + 1) - alpha(x, y - 1)
            nx, ny, nz = -dx * 2.2, dy * 2.2, 1.0
            length = math.sqrt(nx * nx + ny * ny + nz * nz) or 1.0
            i = x * 4
            row[i] = int((nx / length * 0.5 + 0.5) * 255)
            row[i + 1] = int((ny / length * 0.5 + 0.5) * 255)
            row[i + 2] = int((nz / length * 0.5 + 0.5) * 255)
            row[i + 3] = 255 if rows[y][i + 3] else 0
        out_rows.append(row)
    write_png(os.path.join(out, asset_list.filename("player_ship_n")), w, h, out_rows)


def build_contact_sheet(out):
    w, h = asset_list.size("contact_sheet")
    base = STYLE["palette"]["sheet_bg"]
    rows = []
    for y in range(h):
        row = bytearray(w * 4)
        shade = 1.0 + 0.18 * math.sin(y * 0.021)
        for x in range(w):
            i = x * 4
            vignette = 0.82 + 0.18 * (1.0 - abs(x / w - 0.5) * 1.2)
            for c in range(3):
                row[i + c] = max(0, min(255, int(base[c] * 255 * shade * vignette + 10)))
            row[i + 3] = 255
        rows.append(row)
    panel_w, panel_h = 820, 461
    for layer in asset_list.BACKGROUND_ORDER:
        place(rows, os.path.join(out, asset_list.filename(layer)), 20, 20, panel_w, panel_h)
    for j, layer in enumerate(asset_list.BACKGROUND_ORDER):
        place(rows, os.path.join(out, asset_list.filename(layer)), 860, 20 + j * 236, 400, 225)
    place(rows, os.path.join(out, asset_list.filename("boss_core")), 20, 512, 210, 140)
    place(rows, os.path.join(out, asset_list.filename("player_ship")), 250, 500, 180, 90)
    place(rows, os.path.join(out, asset_list.filename("enemy_gunship")), 450, 500, 180, 90)
    place(rows, os.path.join(out, asset_list.filename("enemy_drone")), 655, 498, 92, 92)
    place(rows, os.path.join(out, asset_list.filename("bullet_player")), 760, 522, 64, 32)
    place(rows, os.path.join(out, asset_list.filename("bullet_enemy")), 778, 566, 32, 32)
    place(rows, os.path.join(out, asset_list.filename("player_ship_n")), 250, 594, 128, 64)
    place(rows, os.path.join(out, asset_list.filename("player_ship_thruster")), 390, 620, 440, 55)
    write_png(os.path.join(out, asset_list.filename("contact_sheet")), w, h, rows)


BUILDERS = {
    "player_ship": build_player_ship,
    "player_ship_thruster": build_player_ship_thruster,
    "enemy_drone": build_enemy_drone,
    "enemy_gunship": build_enemy_gunship,
    "boss_core": build_boss_core,
    "bullet_player": build_bullet_player,
    "bullet_enemy": build_bullet_enemy,
    "bg_layer_far": build_bg_layer_far,
    "bg_layer_mid": build_bg_layer_mid,
    "bg_layer_near": build_bg_layer_near,
    "player_ship_n": build_player_ship_n,
}


def main():
    out = out_dir()
    os.makedirs(out, exist_ok=True)
    for name, builder in BUILDERS.items():
        print("biomech audition: building " + name, flush=True)
        builder(out)
    print("biomech audition: assembling contact_sheet", flush=True)
    build_contact_sheet(out)
    print("biomech audition: complete", flush=True)


if __name__ == "__main__":
    main()
