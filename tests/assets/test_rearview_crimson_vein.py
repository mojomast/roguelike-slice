"""Acceptance tests for assets/rearview/crimson_vein/ (stdlib only).

Runs the Blender build into a temporary folder unless REARVIEW_SKIP_RENDER=1,
in which case it checks the committed files:
    timeout 900 python3 -m unittest tests.assets.test_rearview_crimson_vein -v
"""
import json
import os
import shutil
import struct
import subprocess
import tempfile
import unittest
import zlib

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
ASSET_DIR = os.path.join(ROOT, "assets", "rearview", "crimson_vein")
RENDER_TIMEOUT_S = 840
GLB_SIZE_MAX = 2 * 1024 * 1024

EXPECTED_PNGS = {
    "tunnel_ring_a.png": (1024, 1024),
    "tunnel_ring_b.png": (1024, 1024),
    "tunnel_far.png": (1920, 1080),
    "obstacle_pylon.png": (512, 512),
    "obstacle_gate.png": (512, 512),
    "route_sign_left.png": (512, 256),
    "route_sign_right.png": (512, 256),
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


class RearviewCrimsonVeinTests(unittest.TestCase):
    """Validates the rear-camera Crimson Vein environment art deliverables."""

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
        cls._tmp = tempfile.mkdtemp(prefix="rearview-crimson-vein-")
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

    def png_rows(self, filename):
        path = os.path.join(self.out, filename)
        self.assertTrue(os.path.isfile(path), "missing " + filename)
        width, height, ctype, rows = read_png(path)
        self.assertEqual(ctype, 6, filename + " must be RGBA (PNG color type 6)")
        self.assertIsNotNone(rows, filename + " must be 8/16-bit non-interlaced RGBA")
        return width, height, rows

    def test_sprites_exist_with_expected_sizes_and_alpha(self):
        for extra in ("build.py", "NOTES.md"):
            self.assertTrue(os.path.isfile(os.path.join(ASSET_DIR, extra)), "missing " + extra)
        decoded = {}
        for filename, expected_size in EXPECTED_PNGS.items():
            with self.subTest(asset=filename):
                width, height, rows = self.png_rows(filename)
                self.assertEqual((width, height), expected_size, filename + " size")
                decoded[filename] = rows
                transparent, opaque = alpha_stats(rows)
                corners = (rows[0][3], rows[0][-1], rows[-1][3], rows[-1][-1])
                if filename.startswith("tunnel_ring_"):
                    self.assertLess(max(corners), 16, filename + " corners must be transparent")
                    center_alpha = rows[height // 2][(width // 2) * 4 + 3]
                    self.assertEqual(center_alpha, 0, filename + " centre must remain transparent")
                    self.assertGreater(transparent, 0.20, filename + " needs open space inside the ring")
                    self.assertGreater(opaque, 0.005, filename + " ring body looks empty")
                elif filename == "tunnel_far.png" or filename == "contact_sheet.png":
                    self.assertGreater(opaque, 0.95, filename + " must be an opaque vista/sheet")
                else:
                    self.assertLess(max(corners), 16, filename + " corners must be transparent")
                    self.assertGreater(transparent, 0.10, filename + " needs a transparent background")
                    self.assertGreater(opaque, 0.005, filename + " shape looks empty")
        masks = [b"".join(row[3::4] for row in decoded[f"tunnel_ring_{variant}.png"])
                 for variant in "ab"]
        self.assertNotEqual(*masks, "ring silhouettes must differ")
        left = decoded["route_sign_left.png"]
        right = decoded["route_sign_right.png"]
        self.assertNotEqual(left, right, "left and right route signs must not be identical")
        gate = decoded["obstacle_gate.png"]
        gate_center = gate[len(gate) // 2][(EXPECTED_PNGS["obstacle_gate.png"][0] // 2) * 4 + 3]
        self.assertLess(gate_center, 16, "obstacle gate must keep its flight opening transparent")

    def test_tunnel_segment_glb_is_valid_and_small(self):
        path = os.path.join(self.out, "tunnel_segment.glb")
        self.assertTrue(os.path.isfile(path), "missing tunnel_segment.glb")
        actual_size = os.path.getsize(path)
        self.assertGreater(actual_size, 1024, "tunnel_segment.glb is suspiciously tiny")
        self.assertLess(actual_size, GLB_SIZE_MAX, "tunnel_segment.glb must stay under 2 MB")
        with open(path, "rb") as handle:
            header = handle.read(12)
            self.assertEqual(len(header), 12, "tunnel_segment.glb header is truncated")
            magic, version, declared_length = struct.unpack("<4sII", header)
            self.assertEqual(magic, b"glTF", "tunnel_segment.glb must start with the glTF magic")
            self.assertEqual(version, 2, "tunnel_segment.glb must be glTF version 2")
            self.assertEqual(declared_length, actual_size, "GLB declared length must match file size")
            chunk_header = handle.read(8)
            self.assertEqual(len(chunk_header), 8, "tunnel_segment.glb JSON chunk is missing")
            json_length, chunk_type = struct.unpack("<I4s", chunk_header)
            self.assertEqual(chunk_type, b"JSON", "first GLB chunk must be JSON")
            payload = handle.read(json_length)
            self.assertEqual(len(payload), json_length, "JSON chunk is truncated")
        document = json.loads(payload.decode("utf-8"))
        self.assertIn("meshes", document, "tunnel segment glTF has no meshes")
        self.assertIn("materials", document, "tunnel segment glTF has no materials")


if __name__ == "__main__":
    unittest.main()
