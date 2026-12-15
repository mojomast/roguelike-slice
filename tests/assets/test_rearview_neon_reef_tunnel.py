"""Acceptance tests for assets/rearview/neon_reef_tunnel/ (stdlib only).

Runs the Blender build into a temporary folder unless REARVIEW_SKIP_RENDER=1,
in which case it checks the committed files:
    timeout 900 python3 -m unittest tests.assets.test_rearview_neon_reef_tunnel -v
"""
import os
import shutil
import struct
import subprocess
import tempfile
import unittest
import zlib

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
ASSET_DIR = os.path.join(ROOT, "assets", "rearview", "neon_reef_tunnel")
MAIN_ASSET_DIR = os.path.join(ROOT, "assets", "rearview", "neon_reef")
RENDER_TIMEOUT_S = 840
MAX_PNG_BYTES = 1536 * 1024

EXPECTED_PNGS = {
    "maint_ring_a.png": (1024, 1024),
    "maint_ring_b.png": (1024, 1024),
    "maint_far.png": (1024, 1024),
    "maint_hazard_vent.png": (512, 512),
    "maint_hazard_laser_grid.png": (512, 512),
    "contact_sheet.png": (1600, 900),
}


def read_png(path):
    """Return (width, height, color_type, rows) with rows as RGBA bytes."""
    with open(path, "rb") as handle:
        data = handle.read()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError("not a PNG: " + path)
    pos = 8
    idat = []
    width = height = depth = ctype = interlace = None
    while pos < len(data):
        (length,) = struct.unpack(">I", data[pos:pos + 4])
        chunk_type = data[pos + 4:pos + 8]
        body = data[pos + 8:pos + 8 + length]
        pos += 12 + length
        if chunk_type == b"IHDR":
            width, height, depth, ctype, _, _, interlace = struct.unpack(">IIBBBBB", body)
        elif chunk_type == b"IDAT":
            idat.append(body)
        elif chunk_type == b"IEND":
            break
    if width is None:
        raise ValueError("no IHDR: " + path)
    if ctype != 6 or depth not in (8, 16) or interlace != 0:
        return width, height, ctype, None
    bpp = 4 * depth // 8
    stride = width * bpp
    raw = zlib.decompress(b"".join(idat))
    rows = []
    prev = bytearray(stride)
    index = 0
    for _ in range(height):
        filter_type = raw[index]
        line = bytearray(raw[index + 1:index + 1 + stride])
        index += 1 + stride
        if filter_type == 1:
            for x in range(bpp, stride):
                line[x] = (line[x] + line[x - bpp]) & 255
        elif filter_type == 2:
            for x in range(stride):
                line[x] = (line[x] + prev[x]) & 255
        elif filter_type == 3:
            for x in range(stride):
                left = line[x - bpp] if x >= bpp else 0
                line[x] = (line[x] + ((left + prev[x]) >> 1)) & 255
        elif filter_type == 4:
            for x in range(stride):
                left = line[x - bpp] if x >= bpp else 0
                up = prev[x]
                upper_left = prev[x - bpp] if x >= bpp else 0
                predictor = left + up - upper_left
                pa = abs(predictor - left)
                pb = abs(predictor - up)
                pc = abs(predictor - upper_left)
                nearest = left if (pa <= pb and pa <= pc) else (up if pb <= pc else upper_left)
                line[x] = (line[x] + nearest) & 255
        if depth == 16:
            rows.append(bytes(line[0::2]))
        else:
            rows.append(bytes(line))
        prev = line
    return width, height, ctype, rows


def alpha_stats(rows):
    total = transparent = opaque = 0
    for row in rows:
        for alpha in row[3::4]:
            total += 1
            if alpha == 0:
                transparent += 1
            elif alpha >= 250:
                opaque += 1
    return transparent / total, opaque / total


def alpha_luminance(rows):
    total = 0.0
    for row in rows:
        for x in range(0, len(row), 4):
            alpha = row[x + 3] / 255.0
            total += (row[x] * 0.2126 + row[x + 1] * 0.7152 + row[x + 2] * 0.0722) * alpha
    return total / (len(rows) * len(rows[0]) // 4)


def transparent_centre_run(rows):
    height = len(rows)
    width = len(rows[0]) // 4
    row = rows[height // 2]
    centre = width // 2
    if row[centre * 4 + 3] >= 16:
        return 0
    left = centre
    while left > 0 and row[(left - 1) * 4 + 3] < 16:
        left -= 1
    right = centre
    while right + 1 < width and row[(right + 1) * 4 + 3] < 16:
        right += 1
    return right - left + 1


def alpha_mask(rows, threshold):
    width = len(rows[0]) // 4
    return [[row[x * 4 + 3] >= threshold for x in range(width)] for row in rows]


def bbox(mask):
    xs = []
    ys = []
    for y, row in enumerate(mask):
        for x, value in enumerate(row):
            if value:
                xs.append(x)
                ys.append(y)
    if not xs:
        return None
    return min(xs), min(ys), max(xs) + 1, max(ys) + 1


def projection_groups(mask, box, horizontal=True, threshold_fraction=0.45):
    x0, y0, x1, y1 = box
    fills = []
    if horizontal:
        for y in range(y0, y1):
            fills.append(sum(1 for x in range(x0, x1) if mask[y][x]) / max(1, x1 - x0))
    else:
        for x in range(x0, x1):
            fills.append(sum(1 for y in range(y0, y1) if mask[y][x]) / max(1, y1 - y0))
    groups = 0
    in_group = False
    for fill in fills:
        if fill >= threshold_fraction:
            if not in_group:
                groups += 1
                in_group = True
        else:
            in_group = False
    return groups


class RearviewNeonReefTunnelTests(unittest.TestCase):
    """Validates the maintenance-tunnel rear-camera art deliverables."""

    @classmethod
    def setUpClass(cls):
        cls.out = ASSET_DIR
        cls._tmp = None
        if os.environ.get("REARVIEW_SKIP_RENDER") == "1":
            return
        script = os.path.join(ASSET_DIR, "build.py")
        if not os.path.isfile(script):
            raise AssertionError("missing " + script)
        blender = os.environ.get("BLENDER") or shutil.which("blender")
        if not blender:
            raise AssertionError("blender not found (set BLENDER)")
        cls._tmp = tempfile.mkdtemp(prefix="rearview-maint-tunnel-")
        cls.out = cls._tmp
        proc = subprocess.run(
            [blender, "-b", "--factory-startup", "-noaudio", "-P", script],
            cwd=ROOT,
            env=dict(os.environ, REARVIEW_OUT=cls._tmp),
            capture_output=True,
            text=True,
            timeout=RENDER_TIMEOUT_S,
        )
        log = proc.stdout[-4000:] + proc.stderr[-4000:]
        if proc.returncode != 0 or "Traceback" in proc.stdout + proc.stderr:
            raise AssertionError("build.py failed (rc=%s):\n%s" % (proc.returncode, log))

    @classmethod
    def tearDownClass(cls):
        if cls._tmp:
            shutil.rmtree(cls._tmp, ignore_errors=True)

    def png_rows(self, filename, base_dir=None):
        path = os.path.join(base_dir or self.out, filename)
        self.assertTrue(os.path.isfile(path), "missing " + filename)
        width, height, ctype, rows = read_png(path)
        self.assertEqual(ctype, 6, filename + " must be RGBA (PNG color type 6)")
        self.assertIsNotNone(rows, filename + " must be 8/16-bit non-interlaced RGBA")
        return width, height, rows

    def test_maintenance_tunnel_art_exists_with_size_and_alpha(self):
        for extra in ("build.py", "NOTES.md"):
            self.assertTrue(os.path.isfile(os.path.join(ASSET_DIR, extra)), "missing " + extra)
        decoded = {}
        for filename, expected_size in EXPECTED_PNGS.items():
            with self.subTest(asset=filename):
                path = os.path.join(self.out, filename)
                self.assertTrue(os.path.isfile(path), "missing " + filename)
                self.assertLess(os.path.getsize(path), MAX_PNG_BYTES, filename + " exceeds 1.5 MB")
                width, height, rows = self.png_rows(filename)
                self.assertEqual((width, height), expected_size, filename + " size")
                decoded[filename] = rows
                transparent, opaque = alpha_stats(rows)
                corners = (rows[0][3], rows[0][-1], rows[-1][3], rows[-1][-1])
                if filename.startswith("maint_ring_"):
                    self.assertLess(max(corners), 16, filename + " corners must be transparent")
                    centre_alpha = rows[height // 2][(width // 2) * 4 + 3]
                    self.assertEqual(centre_alpha, 0, filename + " centre must remain transparent")
                    self.assertGreater(transparent, 0.18, filename + " needs open space inside the ring")
                    self.assertGreater(opaque, 0.003, filename + " ring body looks empty")
                elif filename in ("maint_far.png", "contact_sheet.png"):
                    self.assertGreater(opaque, 0.95, filename + " must be an opaque vista/sheet")
                else:
                    self.assertLess(max(corners), 16, filename + " corners must be transparent")
                    self.assertGreater(transparent, 0.08, filename + " needs a transparent background")
                    self.assertGreater(opaque, 0.003, filename + " shape looks empty")

        for suffix in ("a", "b"):
            maint_rows = decoded["maint_ring_" + suffix + ".png"]
            main_rows = self.png_rows("tunnel_ring_" + suffix + ".png", MAIN_ASSET_DIR)[2]
            maint_run = transparent_centre_run(maint_rows)
            main_run = transparent_centre_run(main_rows)
            self.assertGreater(maint_run, 180, "maintenance ring " + suffix + " lost its central opening")
            self.assertLess(maint_run, int(main_run * 0.82),
                            "maintenance ring " + suffix + " must read tighter than the main tunnel")
            self.assertLess(alpha_luminance(maint_rows), alpha_luminance(main_rows) * 0.90,
                            "maintenance ring " + suffix + " must read at least 10% darker than the main tunnel")

        maint_far_lum = alpha_luminance(decoded["maint_far.png"])
        main_far_rows = self.png_rows("tunnel_far.png", MAIN_ASSET_DIR)[2]
        main_far_lum = alpha_luminance(main_far_rows)
        self.assertLess(maint_far_lum, main_far_lum * 0.78,
                        "maintenance far vista must read darker than the main tunnel vista")

    def test_tunnel_hazards_read_by_shape(self):
        vent_width, vent_height, vent_rows = self.png_rows("maint_hazard_vent.png")
        laser_width, laser_height, laser_rows = self.png_rows("maint_hazard_laser_grid.png")
        self.assertEqual((vent_width, vent_height), (512, 512))
        self.assertEqual((laser_width, laser_height), (512, 512))

        vent_mask = alpha_mask(vent_rows, 48)
        laser_mask = alpha_mask(laser_rows, 48)
        vent_box = bbox(vent_mask)
        laser_box = bbox(laser_mask)
        self.assertIsNotNone(vent_box, "vent hazard has no visible silhouette")
        self.assertIsNotNone(laser_box, "laser-grid hazard has no visible silhouette")

        vent_w = vent_box[2] - vent_box[0]
        vent_h = vent_box[3] - vent_box[1]
        laser_w = laser_box[2] - laser_box[0]
        laser_h = laser_box[3] - laser_box[1]
        vent_aspect = vent_h / vent_w
        laser_aspect = laser_h / laser_w
        self.assertGreater(vent_aspect, 1.15,
                           "steam vent must read as a tall erupting plume in silhouette")
        self.assertLess(laser_aspect, 1.10,
                        "laser grid must read as a broad beam lattice, not the vent plume")
        self.assertGreater(vent_aspect, laser_aspect + 0.25,
                           "vent and laser-grid silhouettes are not distinct enough")

        horizontal_groups = projection_groups(laser_mask, laser_box, horizontal=True)
        vertical_groups = projection_groups(laser_mask, laser_box, horizontal=False)
        self.assertGreaterEqual(horizontal_groups, 3,
                                "laser grid needs at least three separated horizontal beam bands")
        self.assertGreaterEqual(vertical_groups, 3,
                                "laser grid needs at least three separated vertical beam bands")
        vent_horizontal_groups = projection_groups(vent_mask, vent_box, horizontal=True)
        vent_vertical_groups = projection_groups(vent_mask, vent_box, horizontal=False)
        self.assertFalse(vent_horizontal_groups >= 3 and vent_vertical_groups >= 3,
                         "steam vent must not have the same lattice signature as the laser grid")

        centre_x = (laser_box[0] + laser_box[2]) // 2
        centre_y = (laser_box[1] + laser_box[3]) // 2
        self.assertTrue(laser_mask[centre_y][centre_x],
                        "laser grid beams should cross at the silhouette centre")


if __name__ == "__main__":
    unittest.main()
