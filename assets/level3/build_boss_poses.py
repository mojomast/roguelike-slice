"""Build multi-pose damage strips for the five Level 3 blood/flesh bosses (ART-POSE3).

Loads each boss's existing pose-0 PNG from assets/level3/<key>.png (preserving
pose 0 unchanged, and remaining idempotent if re-run on an already-built strip),
synthesises progressive blood/flesh damage poses (torn membranes, bleeding
wounds, exposed bone, pulsing veins) within the exact same silhouette and
weak-point alignment, writes the horizontal strip to assets/level3/<key>.png,
copies it byte-identical to assets/level1/extras/<key>.png, and renders a
contact sheet at assets/level3/boss_poses_contact.png.

Run from the repository root:
    python3 assets/level3/build_boss_poses.py
"""
import math
import os
import random
import shutil
import struct
import zlib

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, "..", ".."))
L3_DIR = os.environ.get("LEVEL3_OUT") or SCRIPT_DIR
L1_EXTRAS_DIR = os.environ.get("LEVEL1_EXTRAS_OUT") or os.path.join(
    REPO_ROOT, "assets", "level1", "extras"
)
CONTACT_PATH = os.path.join(L3_DIR, "boss_poses_contact.png")

# Data-driven boss specifications:
#   frame_size: (w, h) of a single pose
#   poses: total phase poses in the strip
#   seed: deterministic RNG seed for wound/vein/bone layout
#   core_norm: (nx, ny) approximate weak-point position in [0, 1]^2 (facing +X)
#   phase_names: phase display names from data/bosses/<boss>.tres
BOSS_SPECS = (
    {
        "key": "boss_clot_colossus",
        "frame_size": (256, 224),
        "poses": 2,
        "seed": 3031,
        "core_norm": (0.36, 0.50),
        "phase_names": ("Spray", "Globs"),
    },
    {
        "key": "boss_leech_queen",
        "frame_size": (288, 224),
        "poses": 2,
        "seed": 3032,
        "core_norm": (0.37, 0.50),
        "phase_names": ("Spit", "Brood"),
    },
    {
        "key": "boss_plaque_titan",
        "frame_size": (300, 240),
        "poses": 2,
        "seed": 3033,
        "core_norm": (0.38, 0.50),
        "phase_names": ("Shards", "Slam"),
    },
    {
        "key": "boss_aneurysm",
        "frame_size": (280, 250),
        "poses": 2,
        "seed": 3034,
        "core_norm": (0.37, 0.50),
        "phase_names": ("Drip", "Burst"),
    },
    {
        "key": "boss_heart_of_the_vein",
        "frame_size": (352, 320),
        "poses": 3,
        "seed": 3035,
        "core_norm": (0.61, 0.50),
        "phase_names": ("Pulse", "Arteries", "Bleed-out"),
    },
)

# Blood/flesh damage palette (R, G, B)
COL_WOUND_DEEP = (26, 4, 8)
COL_WOUND_FLESH = (118, 12, 22)
COL_BLOOD_FRESH = (212, 24, 34)
COL_BLOOD_GLINT = (255, 118, 108)
COL_VEIN_DARK = (92, 8, 36)
COL_VEIN_HOT = (232, 36, 72)
COL_VEIN_CORE = (255, 168, 72)
COL_BONE_SHADE = (162, 134, 116)
COL_BONE_LIGHT = (234, 218, 194)
COL_BONE_SPEC = (252, 244, 228)
COL_BRUISE = (54, 10, 26)
COL_BILE_GLOW = (248, 178, 52)

# Contact sheet layout constants
CONTACT_PAD = 16
CONTACT_BG = (22, 8, 14, 255)
CONTACT_PANEL_BG = (40, 14, 22, 255)
CONTACT_PANEL_BORDER = (110, 34, 48, 255)
CONTACT_DIVIDER = (82, 24, 36, 255)

ALPHA_OPAQUE_MIN = 32
ALPHA_INTERIOR_MIN = 200


# ---------------------------------------------------------------------------
# Pure-stdlib PNG reader / writer (RGBA 8-bit)
# ---------------------------------------------------------------------------

def read_png_rgba(path):
    """Read an 8-bit or 16-bit RGBA PNG into (width, height, bytearray RGBA8)."""
    with open(path, "rb") as f:
        data = f.read()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError("not a PNG: " + path)
    pos = 8
    idat = []
    w = h = depth = ctype = interlace = None
    while pos < len(data):
        (length,) = struct.unpack(">I", data[pos:pos + 4])
        typ = data[pos + 4:pos + 8]
        body = data[pos + 8:pos + 8 + length]
        pos += 12 + length
        if typ == b"IHDR":
            w, h, depth, ctype, _, _, interlace = struct.unpack(">IIBBBBB", body)
        elif typ == b"IDAT":
            idat.append(body)
        elif typ == b"IEND":
            break
    if w is None or ctype != 6 or depth not in (8, 16) or interlace != 0:
        raise ValueError(f"unsupported PNG format in {path}: ctype={ctype}, depth={depth}")
    bpp = 4 * depth // 8
    stride = w * bpp
    raw = zlib.decompress(b"".join(idat))
    out = bytearray(w * h * 4)
    prev = bytearray(stride)
    idx = 0
    for y in range(h):
        ft = raw[idx]
        line = bytearray(raw[idx + 1:idx + 1 + stride])
        idx += 1 + stride
        if ft == 1:
            for x in range(bpp, stride):
                line[x] = (line[x] + line[x - bpp]) & 255
        elif ft == 2:
            for x in range(stride):
                line[x] = (line[x] + prev[x]) & 255
        elif ft == 3:
            for x in range(stride):
                left = line[x - bpp] if x >= bpp else 0
                line[x] = (line[x] + ((left + prev[x]) >> 1)) & 255
        elif ft == 4:
            for x in range(stride):
                a = line[x - bpp] if x >= bpp else 0
                b = prev[x]
                c = prev[x - bpp] if x >= bpp else 0
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                pr = a if (pa <= pb and pa <= pc) else (b if pb <= pc else c)
                line[x] = (line[x] + pr) & 255
        row_out = line[0::2] if depth == 16 else line
        out[y * w * 4:(y + 1) * w * 4] = row_out
        prev = line
    return w, h, out


def _png_chunk(tag, payload):
    crc = zlib.crc32(tag + payload) & 0xFFFFFFFF
    return struct.pack(">I", len(payload)) + tag + payload + struct.pack(">I", crc)


def write_png_rgba(path, w, h, buf):
    """Write an RGBA 8-bit PNG from a flat bytearray/bytes of length w * h * 4."""
    stride = w * 4
    raw = bytearray((stride + 1) * h)
    for y in range(h):
        raw[y * (stride + 1)] = 0  # filter type None
        raw[y * (stride + 1) + 1:(y + 1) * (stride + 1)] = buf[y * stride:(y + 1) * stride]
    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    idat = zlib.compress(bytes(raw), level=6)
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n")
        f.write(_png_chunk(b"IHDR", ihdr))
        f.write(_png_chunk(b"IDAT", idat))
        f.write(_png_chunk(b"IEND", b""))


def crop_frame(buf, src_w, x0, frame_w, frame_h):
    """Extract a (frame_w, frame_h) slice starting at column x0."""
    out = bytearray(frame_w * frame_h * 4)
    for y in range(frame_h):
        s0 = (y * src_w + x0) * 4
        d0 = y * frame_w * 4
        out[d0:d0 + frame_w * 4] = buf[s0:s0 + frame_w * 4]
    return out


def blit_frame(dst, dst_w, dst_h, src, src_w, src_h, ox, oy):
    """Alpha-composite src onto dst at (ox, oy)."""
    for y in range(src_h):
        dy = oy + y
        if dy < 0 or dy >= dst_h:
            continue
        for x in range(src_w):
            dx = ox + x
            if dx < 0 or dx >= dst_w:
                continue
            si = (y * src_w + x) * 4
            sa = src[si + 3]
            if sa == 0:
                continue
            di = (dy * dst_w + dx) * 4
            if sa == 255:
                dst[di:di + 4] = src[si:si + 4]
            else:
                inv = 255 - sa
                dst[di] = (src[si] * sa + dst[di] * inv) // 255
                dst[di + 1] = (src[si + 1] * sa + dst[di + 1] * inv) // 255
                dst[di + 2] = (src[si + 2] * sa + dst[di + 2] * inv) // 255
                dst[di + 3] = min(255, sa + (dst[di + 3] * inv) // 255)


# ---------------------------------------------------------------------------
# Blood/flesh damage pose synthesis (strict silhouette preservation)
# ---------------------------------------------------------------------------

def _clamp8(v):
    if v < 0:
        return 0
    if v > 255:
        return 255
    return int(v)


def _blend_pixel(buf, idx, col, weight):
    """Blend RGB color into pixel idx by weight in [0, 1], keeping alpha."""
    if weight <= 0.0:
        return
    if weight >= 1.0:
        buf[idx] = col[0]
        buf[idx + 1] = col[1]
        buf[idx + 2] = col[2]
        return
    inv = 1.0 - weight
    buf[idx] = _clamp8(buf[idx] * inv + col[0] * weight)
    buf[idx + 1] = _clamp8(buf[idx + 1] * inv + col[1] * weight)
    buf[idx + 2] = _clamp8(buf[idx + 2] * inv + col[2] * weight)


def _compute_interior_mask(buf, w, h, margin=3):
    """Return a bytearray mask where 1 means pixel is opaque and >= margin inside silhouette."""
    opaque = bytearray(w * h)
    for i in range(w * h):
        if buf[i * 4 + 3] >= ALPHA_INTERIOR_MIN:
            opaque[i] = 1
    # Simple separable erosion by `margin` pixels so wounds stay cleanly inside the outline.
    eroded_x = bytearray(w * h)
    for y in range(h):
        row = y * w
        for x in range(margin, w - margin):
            ok = 1
            for k in range(-margin, margin + 1):
                if not opaque[row + x + k]:
                    ok = 0
                    break
            eroded_x[row + x] = ok
    eroded = bytearray(w * h)
    for y in range(margin, h - margin):
        row = y * w
        for x in range(margin, w - margin):
            ok = 1
            for k in range(-margin, margin + 1):
                if not eroded_x[(y + k) * w + x]:
                    ok = 0
                    break
            eroded[row + x] = ok
    return eroded


def _subject_bbox(buf, w, h):
    min_x, max_x = w, -1
    min_y, max_y = h, -1
    for y in range(h):
        row = y * w * 4
        for x in range(w):
            if buf[row + x * 4 + 3] >= ALPHA_OPAQUE_MIN:
                if x < min_x:
                    min_x = x
                if x > max_x:
                    max_x = x
                if y < min_y:
                    min_y = y
                if y > max_y:
                    max_y = y
    return min_x, min_y, max_x, max_y


def _draw_vein_branch(buf, mask, w, h, x0, y0, angle, length, thickness, severity, rng, depth=0):
    """Paint a sinuous pulsing blood vein strictly inside the interior mask."""
    steps = max(12, int(length * 1.5))
    x, y = float(x0), float(y0)
    cur_angle = angle
    for s in range(steps):
        t = s / float(steps)
        cur_angle += rng.uniform(-0.24, 0.24)
        x += math.cos(cur_angle) * 0.72
        y += math.sin(cur_angle) * 0.72
        ix, iy = int(round(x)), int(round(y))
        if ix < 2 or ix >= w - 2 or iy < 2 or iy >= h - 2:
            break
        if not mask[iy * w + ix]:
            continue
        rad = max(0.8, thickness * (1.0 - 0.55 * t))
        ir = int(math.ceil(rad + 1.5))
        pulse = 0.55 + 0.45 * math.sin(t * 14.0 + depth * 1.7)
        for dy in range(-ir, ir + 1):
            py = iy + dy
            if py < 0 or py >= h:
                continue
            for dx in range(-ir, ir + 1):
                px = ix + dx
                if px < 0 or px >= w or not mask[py * w + px]:
                    continue
                d = math.hypot(px - x, py - y)
                idx = (py * w + px) * 4
                if d <= rad * 0.45:
                    col = COL_VEIN_CORE if (severity >= 0.85 and pulse > 0.78) else COL_VEIN_HOT
                    _blend_pixel(buf, idx, col, 0.72 + 0.22 * severity)
                elif d <= rad:
                    _blend_pixel(buf, idx, COL_VEIN_HOT, 0.58 * (1.0 - (d / rad) * 0.4))
                elif d <= rad + 1.3:
                    _blend_pixel(buf, idx, COL_VEIN_DARK, 0.48 * (1.0 - (d - rad) / 1.3))
        if depth < 2 and s > steps // 4 and s % max(8, steps // 3) == 0 and rng.random() < 0.72:
            branch_dir = cur_angle + rng.choice((-1.0, 1.0)) * rng.uniform(0.45, 0.95)
            _draw_vein_branch(
                buf, mask, w, h, x, y, branch_dir,
                length * rng.uniform(0.42, 0.62),
                thickness * 0.68,
                severity, rng, depth + 1,
            )


def _draw_torn_wound(buf, mask, w, h, cx, cy, half_len, width, angle, severity, expose_bone, rng):
    """Paint a jagged torn membrane wound with deep cavity, exposed bone ribs, and fresh blood."""
    ca = math.cos(angle)
    sa = math.sin(angle)
    # Bounding box in pixel space
    pad = int(half_len + width + 10)
    x_min = max(0, int(cx - pad))
    x_max = min(w - 1, int(cx + pad))
    y_min = max(0, int(cy - pad))
    y_max = min(h - 1, int(cy + pad))

    # Jaggedness phases
    p1 = rng.uniform(0.0, math.tau)
    p2 = rng.uniform(0.0, math.tau)
    rib_count = max(2, int(half_len / 7.5))

    for py in range(y_min, y_max + 1):
        row_m = py * w
        for px in range(x_min, x_max + 1):
            if not mask[row_m + px]:
                continue
            rx = px - cx
            ry = py - cy
            # Local coordinates along and across the tear
            u = rx * ca + ry * sa
            v = -rx * sa + ry * ca
            if abs(u) > half_len + 6.0:
                continue
            un = u / max(1.0, half_len)
            taper = max(0.0, 1.0 - un * un)
            jag = 1.0 + 0.28 * math.sin(u * 0.42 + p1) + 0.16 * math.cos(u * 0.85 + p2)
            local_w = width * taper * jag
            av = abs(v)
            idx = (row_m + px) * 4

            if av <= local_w * 0.85 and local_w > 1.0:
                # Deep torn cavity
                cavity_t = av / max(0.5, local_w * 0.85)
                _blend_pixel(buf, idx, COL_WOUND_DEEP, 0.92 - 0.18 * cavity_t)
                if expose_bone and abs(un) < 0.78:
                    # Curved ivory ribs/bone shards bridging across the tear
                    rib_phase = (u / max(1.0, half_len) + 0.8) * rib_count * math.pi
                    rib_val = math.sin(rib_phase + 0.35 * v / max(1.0, width))
                    if rib_val > 0.46:
                        bone_t = (rib_val - 0.46) / 0.54
                        # Specular ridge along center of rib
                        if bone_t > 0.65 and v < 0.5:
                            bcol = COL_BONE_SPEC
                        elif bone_t > 0.25:
                            bcol = COL_BONE_LIGHT
                        else:
                            bcol = COL_BONE_SHADE
                        _blend_pixel(buf, idx, bcol, min(0.95, 0.55 + 0.45 * bone_t))
                elif cavity_t > 0.55:
                    _blend_pixel(buf, idx, COL_WOUND_FLESH, 0.55)
            elif av <= local_w * 1.45 + 1.5 and local_w > 0.6:
                # Torn glistening membrane lip & fresh arterial blood
                lip_t = (av - local_w * 0.85) / max(0.8, local_w * 0.6 + 1.5)
                if lip_t < 0.45:
                    _blend_pixel(buf, idx, COL_BLOOD_FRESH, 0.82 * (1.0 - lip_t * 0.5))
                    if v < 0.0 and lip_t < 0.22:
                        _blend_pixel(buf, idx, COL_BLOOD_GLINT, 0.45)
                else:
                    _blend_pixel(buf, idx, COL_WOUND_FLESH, 0.60 * (1.0 - lip_t))
            elif av <= local_w * 2.3 + 4.0 and taper > 0.1:
                # Dark bruised tissue surrounding the tear
                bruise_t = 1.0 - (av - (local_w * 1.45 + 1.5)) / max(1.0, local_w * 0.85 + 2.5)
                if bruise_t > 0.0:
                    _blend_pixel(buf, idx, COL_BRUISE, 0.34 * bruise_t * severity)


def _draw_blood_drips(buf, mask, w, h, cx, cy, count, severity, rng):
    """Paint wet crimson blood streaks and droplets below a wound inside the silhouette."""
    for _ in range(count):
        sx = cx + rng.uniform(-14.0, 14.0)
        sy = cy + rng.uniform(-4.0, 6.0)
        drip_len = rng.uniform(10.0, 26.0) * (0.7 + 0.5 * severity)
        rad = rng.uniform(1.1, 2.2)
        for step in range(int(drip_len)):
            t = step / max(1.0, drip_len)
            px = int(round(sx + math.sin(t * 4.0) * 1.2))
            py = int(round(sy + step))
            if px < 1 or px >= w - 1 or py < 1 or py >= h - 1:
                break
            if not mask[py * w + px]:
                break
            r = rad * (1.0 - 0.35 * t)
            if t > 0.82:
                r = rad * 1.15  # swollen droplet tip
            ir = int(math.ceil(r))
            for dy in range(-ir, ir + 1):
                qy = py + dy
                if qy < 0 or qy >= h:
                    continue
                for dx in range(-ir, ir + 1):
                    qx = px + dx
                    if qx < 0 or qx >= w or not mask[qy * w + qx]:
                        continue
                    d = math.hypot(dx, dy)
                    if d <= r:
                        idx = (qy * w + qx) * 4
                        col = COL_BLOOD_GLINT if (dx < 0 and dy < 0 and d < r * 0.55) else COL_BLOOD_FRESH
                        _blend_pixel(buf, idx, col, 0.78 if col == COL_BLOOD_FRESH else 0.50)


def _apply_damage_grade(buf, mask, w, h, core_x, core_y, bbox, severity):
    """Apply subtle necrotic darkening on outer hull + hot pulsing glow around weak point."""
    min_x, min_y, max_x, max_y = bbox
    bw = max(1.0, float(max_x - min_x))
    bh = max(1.0, float(max_y - min_y))
    core_rad = min(bw, bh) * (0.18 + 0.06 * severity)

    for y in range(min_y, max_y + 1):
        row = y * w
        for x in range(min_x, max_x + 1):
            idx = (row + x) * 4
            a = buf[idx + 3]
            if a < ALPHA_OPAQUE_MIN:
                continue
            r, g, b = buf[idx], buf[idx + 1], buf[idx + 2]
            # Slight arterial crimson stress tint + deeper contrast across damaged hull
            if mask[row + x]:
                r = _clamp8(r * (1.0 + 0.08 * severity) + 6.0 * severity)
                g = _clamp8(g * (1.0 - 0.14 * severity))
                b = _clamp8(b * (1.0 - 0.12 * severity))
                buf[idx], buf[idx + 1], buf[idx + 2] = r, g, b

            # Hot pulsing weak-point glow (keeps weak point readable & aligned)
            dc = math.hypot(x - core_x, y - core_y)
            if dc < core_rad and mask[row + x]:
                gt = (1.0 - dc / core_rad) ** 1.8
                glow_col = COL_BILE_GLOW if dc < core_rad * 0.45 else COL_VEIN_HOT
                _blend_pixel(buf, idx, glow_col, gt * (0.28 + 0.24 * severity))


def synthesise_damage_pose(pose0_buf, w, h, spec, pose_index):
    """Create pose `pose_index` (>= 1) from pose 0 with blood/flesh damage."""
    total_poses = spec["poses"]
    severity = pose_index / float(max(1, total_poses - 1))
    # Map 2-pose bosses to ~0.72 severity on pose 1; 3-pose boss to 0.55 and 1.0
    if total_poses == 2:
        severity = 0.72
    elif total_poses == 3:
        severity = 0.52 if pose_index == 1 else 1.0

    out = bytearray(pose0_buf)
    mask = _compute_interior_mask(pose0_buf, w, h, margin=3)
    bbox = _subject_bbox(pose0_buf, w, h)
    min_x, min_y, max_x, max_y = bbox
    bw = max_x - min_x
    bh = max_y - min_y
    core_x = min_x + bw * spec["core_norm"][0]
    core_y = min_y + bh * spec["core_norm"][1]

    rng = random.Random(spec["seed"] * 100 + pose_index * 17)

    # 1. Global blood-stress color grade & weak-point pulse
    _apply_damage_grade(out, mask, w, h, core_x, core_y, bbox, severity)

    # 2. Pulsing engorged veins radiating from core and flanks
    vein_count = int(5 + 7 * severity)
    for i in range(vein_count):
        if i % 2 == 0:
            vx = core_x + rng.uniform(-bw * 0.14, bw * 0.14)
            vy = core_y + rng.uniform(-bh * 0.14, bh * 0.14)
        else:
            vx = min_x + bw * rng.uniform(0.22, 0.78)
            vy = min_y + bh * rng.uniform(0.20, 0.80)
        ang = rng.uniform(0.0, math.tau)
        vlen = min(bw, bh) * rng.uniform(0.22, 0.42) * (0.85 + 0.35 * severity)
        vthick = rng.uniform(1.4, 2.5) * (0.85 + 0.35 * severity)
        _draw_vein_branch(out, mask, w, h, vx, vy, ang, vlen, vthick, severity, rng)

    # 3. Torn membranes with bleeding wounds and exposed bone ribs
    wound_count = 3 if severity < 0.65 else (4 if severity < 0.85 else 6)
    wound_anchors = []
    for i in range(wound_count):
        # Place wounds on upper/lower/rear/front hull while avoiding burying the core itself
        for _attempt in range(24):
            wx = min_x + bw * rng.uniform(0.20, 0.82)
            wy = min_y + bh * rng.uniform(0.18, 0.82)
            if not mask[int(wy) * w + int(wx)]:
                continue
            if math.hypot(wx - core_x, wy - core_y) < min(bw, bh) * 0.16:
                continue
            if any(math.hypot(wx - ax, wy - ay) < min(bw, bh) * 0.18 for ax, ay in wound_anchors):
                continue
            wound_anchors.append((wx, wy))
            break
        else:
            wx = min_x + bw * (0.30 + 0.40 * (i / max(1, wound_count - 1)))
            wy = min_y + bh * (0.28 if i % 2 == 0 else 0.72)
            wound_anchors.append((wx, wy))

        half_len = min(bw, bh) * rng.uniform(0.11, 0.19) * (0.85 + 0.35 * severity)
        w_width = min(bw, bh) * rng.uniform(0.032, 0.058) * (0.85 + 0.38 * severity)
        ang = rng.uniform(-0.85, 0.85)
        expose_bone = (i % 2 == 0) or (severity >= 0.85)
        _draw_torn_wound(out, mask, w, h, wx, wy, half_len, w_width, ang, severity, expose_bone, rng)
        _draw_blood_drips(out, mask, w, h, wx, wy, 2 + int(2 * severity), severity, rng)

    # Ensure alpha channel is 100% identical to pose 0 (preserves exact silhouette & transparent corners)
    for i in range(3, len(out), 4):
        out[i] = pose0_buf[i]

    return out


# ---------------------------------------------------------------------------
# Contact sheet generator
# ---------------------------------------------------------------------------

def _fill_rect(buf, w, h, x0, y0, rw, rh, col):
    x1 = min(w, x0 + rw)
    y1 = min(h, y0 + rh)
    x0 = max(0, x0)
    y0 = max(0, y0)
    r, g, b, a = col
    for y in range(y0, y1):
        row = y * w * 4
        for x in range(x0, x1):
            i = row + x * 4
            buf[i] = r
            buf[i + 1] = g
            buf[i + 2] = b
            buf[i + 3] = a


def _stroke_rect(buf, w, h, x0, y0, rw, rh, col):
    _fill_rect(buf, w, h, x0, y0, rw, 1, col)
    _fill_rect(buf, w, h, x0, y0 + rh - 1, rw, 1, col)
    _fill_rect(buf, w, h, x0, y0, 1, rh, col)
    _fill_rect(buf, w, h, x0 + rw - 1, y0, 1, rh, col)


def build_contact_sheet(rendered_rows):
    """Arrange every boss strip vertically on a single RGBA contact sheet."""
    max_strip_w = max(w for _, w, _, _, _ in rendered_rows)
    total_h = CONTACT_PAD
    for _, _, fh, _, _ in rendered_rows:
        total_h += fh + CONTACT_PAD * 2
    canvas_w = max_strip_w + CONTACT_PAD * 2
    canvas = bytearray(canvas_w * total_h * 4)
    _fill_rect(canvas, canvas_w, total_h, 0, 0, canvas_w, total_h, CONTACT_BG)

    cur_y = CONTACT_PAD
    for _, strip_w, fh, poses, strip_buf in rendered_rows:
        fw = strip_w // poses
        panel_x = CONTACT_PAD
        panel_y = cur_y
        _fill_rect(canvas, canvas_w, total_h, panel_x, panel_y, strip_w, fh, CONTACT_PANEL_BG)
        for p in range(1, poses):
            _fill_rect(canvas, canvas_w, total_h, panel_x + p * fw, panel_y, 1, fh, CONTACT_DIVIDER)
        blit_frame(canvas, canvas_w, total_h, strip_buf, strip_w, fh, panel_x, panel_y)
        _stroke_rect(canvas, canvas_w, total_h, panel_x, panel_y, strip_w, fh, CONTACT_PANEL_BORDER)
        cur_y += fh + CONTACT_PAD * 2

    write_png_rgba(CONTACT_PATH, canvas_w, total_h, canvas)
    return canvas_w, total_h


# ---------------------------------------------------------------------------
# Main entry point
# ---------------------------------------------------------------------------

def build_all():
    os.makedirs(L3_DIR, exist_ok=True)
    os.makedirs(L1_EXTRAS_DIR, exist_ok=True)
    rendered_rows = []

    for spec in BOSS_SPECS:
        key = spec["key"]
        fw, fh = spec["frame_size"]
        poses = spec["poses"]
        strip_w = fw * poses
        src_path = os.path.join(L3_DIR, key + ".png")
        extras_path = os.path.join(L1_EXTRAS_DIR, key + ".png")

        src_w, src_h, src_buf = read_png_rgba(src_path)
        if src_h != fh or src_w not in (fw, strip_w):
            raise ValueError(
                f"{src_path} has unexpected size {src_w}x{src_h} (expected {fw}x{fh} or {strip_w}x{fh})"
            )
        pose0 = src_buf if src_w == fw else crop_frame(src_buf, src_w, 0, fw, fh)

        frames = [pose0]
        for pose_idx in range(1, poses):
            frames.append(synthesise_damage_pose(pose0, fw, fh, spec, pose_idx))

        strip = bytearray(strip_w * fh * 4)
        for pose_idx, frame_buf in enumerate(frames):
            ox = pose_idx * fw
            for y in range(fh):
                s0 = y * fw * 4
                d0 = (y * strip_w + ox) * 4
                strip[d0:d0 + fw * 4] = frame_buf[s0:s0 + fw * 4]

        write_png_rgba(src_path, strip_w, fh, strip)
        shutil.copyfile(src_path, extras_path)
        rendered_rows.append((key, strip_w, fh, poses, strip))
        print(f"[ART-POSE3] wrote {key}.png ({strip_w}x{fh}, {poses} poses) + extras copy")

    cw, ch = build_contact_sheet(rendered_rows)
    print(f"[ART-POSE3] wrote boss_poses_contact.png ({cw}x{ch})")


if __name__ == "__main__":
    build_all()
