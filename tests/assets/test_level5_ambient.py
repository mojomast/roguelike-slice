"""Acceptance checks for Level 5 Hive Forge ambient particle strips (ART-AMB-L5).

Run from the repo root:
    timeout 1500 python3 -m unittest tests.assets.test_level5_ambient -v

Pixel loading uses Pillow when it is installed. The sandbox python used for these
art checks is intentionally dependency-free, so a stdlib PNG decoder fallback is
used when Pillow is unavailable; IHDR validation is always explicit.
"""
import os
import shutil
import struct
import subprocess
import tempfile
import unittest

try:
    from PIL import Image
except ImportError:  # pragma: no cover - exercised in the dependency-free sandbox
    Image = None

from tests.assets.audition_check import read_png

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
AMBIENT_DIR = os.path.join(ROOT, "assets", "level5", "ambient")
BUILD_SCRIPT = os.path.join(AMBIENT_DIR, "build.py")
RENDER_TIMEOUT_S = 600

FRAME_COUNT = 8
FRAME_SIZE = 32
STRIP_SIZE = (256, 32)
CONTACT_SIZE = (1600, 900)
CORNER_ALPHA_MAX = 8
MIN_ALPHA_SUM = 1200
MIN_VISIBLE_PIXELS = 16
CENTER_TOLERANCE = 0.20
MIN_PAIRWISE_DIFFERENCE = 0.20
LOOP_CLOSURE_RATIO = 1.35

EXPECTED_STRIPS = {
    "ambient_a": "ambient_a_strip.png",
    "ambient_b": "ambient_b_strip.png",
    "ambient_c": "ambient_c_strip.png",
}
CONTACT_SHEET_FILENAME = "contact_sheet.png"


def read_png_ihdr(path):
    """Return (width, height, bit_depth, color_type) from a PNG IHDR chunk."""
    with open(path, "rb") as f:
        header = f.read(33)
    if header[:8] != b"\x89PNG\r\n\x1a\n" or header[12:16] != b"IHDR":
        raise ValueError("not a valid PNG: " + path)
    w, h, depth, ctype, _, _, _ = struct.unpack(">IIBBBBB", header[16:29])
    return w, h, depth, ctype


def load_rgba_rows(path):
    """Return (width, height, rows), with rows as bytes in RGBA8 order."""
    w, h, depth, ctype = read_png_ihdr(path)
    if ctype != 6 or depth != 8:
        return w, h, None
    if Image is not None:
        with Image.open(path) as image:
            if image.mode != "RGBA":
                return w, h, None
            raw = image.tobytes()
        stride = w * 4
        return w, h, [raw[y * stride:(y + 1) * stride] for y in range(h)]
    rw, rh, rctype, rows = read_png(path)
    if (rw, rh, rctype) != (w, h, ctype):
        return w, h, None
    return w, h, rows


def frame_rows(rows, width, height, frame_index):
    frame_width = width // FRAME_COUNT
    x0 = frame_index * frame_width * 4
    x1 = (frame_index + 1) * frame_width * 4
    return [row[x0:x1] for row in rows[:height]]


def split_frames(rows, width, height):
    return [frame_rows(rows, width, height, index) for index in range(FRAME_COUNT)]


def frame_metrics(frame, frame_width=FRAME_SIZE, frame_height=FRAME_SIZE):
    alpha_sum = 0
    visible = 0
    weighted_x = 0.0
    weighted_y = 0.0
    dark_visible = 0
    bright_visible = 0
    for y, row in enumerate(frame):
        for x in range(frame_width):
            offset = x * 4
            red, green, blue, alpha = row[offset:offset + 4]
            if alpha:
                alpha_sum += alpha
                weighted_x += alpha * (x + 0.5) / float(frame_width)
                weighted_y += alpha * (y + 0.5) / float(frame_height)
                if alpha >= 16:
                    visible += 1
                if alpha >= 80:
                    luminance = red * 0.2126 + green * 0.7152 + blue * 0.0722
                    if luminance < 80.0:
                        dark_visible += 1
                    if luminance > 120.0:
                        bright_visible += 1
    if alpha_sum:
        centroid = (weighted_x / alpha_sum, weighted_y / alpha_sum)
    else:
        centroid = (0.0, 0.0)
    return {
        "alpha_sum": alpha_sum,
        "visible": visible,
        "centroid": centroid,
        "dark_visible": dark_visible,
        "bright_visible": bright_visible,
    }


def mean_abs_difference(first, second):
    total = 0
    count = 0
    for first_row, second_row in zip(first, second):
        for a, b in zip(first_row, second_row):
            total += abs(a - b)
            count += 1
    return total / float(count)


class Level5Ambient(unittest.TestCase):
    """Contract checks for ART-AMB-L5 ambient foreground particle art."""

    @classmethod
    def setUpClass(cls):
        if os.environ.get("LEVEL5_AMBIENT_SKIP_RENDER") == "1":
            cls.out_dir = AMBIENT_DIR
            cls._tmp = None
            return
        if not os.path.isfile(BUILD_SCRIPT):
            raise AssertionError("missing " + BUILD_SCRIPT)
        blender = os.environ.get("BLENDER") or shutil.which("blender")
        if not blender:
            raise AssertionError("blender not found (set BLENDER)")
        cls._tmp = tempfile.mkdtemp(prefix="level5-ambient-")
        cls.out_dir = cls._tmp
        proc = subprocess.run(
            [blender, "-b", "--factory-startup", "-noaudio", "-P", BUILD_SCRIPT],
            cwd=ROOT,
            env=dict(os.environ, LEVEL5_AMBIENT_OUT=cls._tmp),
            capture_output=True,
            text=True,
            timeout=RENDER_TIMEOUT_S,
        )
        log = proc.stdout[-4000:] + proc.stderr[-4000:]
        if proc.returncode != 0 or "Traceback" in proc.stdout + proc.stderr:
            raise AssertionError("ambient build.py failed (rc=%s):\n%s" % (proc.returncode, log))

    @classmethod
    def tearDownClass(cls):
        if getattr(cls, "_tmp", None):
            shutil.rmtree(cls._tmp, ignore_errors=True)

    def load_contract_png(self, path, label):
        self.assertTrue(os.path.isfile(path), "missing " + path)
        w, h, depth, ctype = read_png_ihdr(path)
        self.assertEqual(ctype, 6, label + " must be RGBA (PNG color type 6)")
        self.assertEqual(depth, 8, label + " must be 8-bit per channel")
        rw, rh, rows = load_rgba_rows(path)
        self.assertEqual((rw, rh), (w, h), label + " IHDR/decode mismatch")
        self.assertIsNotNone(rows, label + " must decode as non-interlaced RGBA8")
        return w, h, rows

    def test_sizes_and_format(self):
        """Every strip is exact RGBA8, populated, animated and loop-closing."""
        for key, filename in EXPECTED_STRIPS.items():
            with self.subTest(strip=key):
                path = os.path.join(self.out_dir, filename)
                w, h, rows = self.load_contract_png(path, key)
                self.assertEqual((w, h), STRIP_SIZE, key + " exact pixel size")
                self.assertEqual(w % FRAME_COUNT, 0, key + " width must divide into frames")
                self.assertEqual(h, FRAME_SIZE, key + " frame height")

                for corner in (rows[0][3], rows[0][-1], rows[-1][3], rows[-1][-1]):
                    self.assertLessEqual(corner, CORNER_ALPHA_MAX, key + " corners must be transparent")

                frames = split_frames(rows, w, h)
                self.assertEqual(len(frames), FRAME_COUNT, key + " frame count")
                for index, frame in enumerate(frames):
                    metrics = frame_metrics(frame)
                    with self.subTest(strip=key, frame=index):
                        self.assertGreaterEqual(
                            metrics["alpha_sum"], MIN_ALPHA_SUM,
                            key + " frame %d has no clear subject" % index,
                        )
                        self.assertGreaterEqual(
                            metrics["visible"], MIN_VISIBLE_PIXELS,
                            key + " frame %d subject is too sparse" % index,
                        )
                        cx, cy = metrics["centroid"]
                        self.assertAlmostEqual(cx, 0.5, delta=CENTER_TOLERANCE,
                                               msg=key + " frame %d subject off centre horizontally" % index)
                        self.assertAlmostEqual(cy, 0.5, delta=CENTER_TOLERANCE,
                                               msg=key + " frame %d subject off centre vertically" % index)
                        self.assertGreater(metrics["dark_visible"], 0,
                                           key + " frame %d needs a dark silhouette rim" % index)
                        self.assertGreater(metrics["bright_visible"], 0,
                                           key + " frame %d needs a bright readable core" % index)

                pairwise = []
                for first in range(FRAME_COUNT):
                    for second in range(first + 1, FRAME_COUNT):
                        pairwise.append(mean_abs_difference(frames[first], frames[second]))
                self.assertGreater(min(pairwise), MIN_PAIRWISE_DIFFERENCE,
                                   key + " has two indistinguishable frames")

                adjacent = [
                    mean_abs_difference(frames[index], frames[index + 1])
                    for index in range(FRAME_COUNT - 1)
                ]
                closure = mean_abs_difference(frames[-1], frames[0])
                self.assertLessEqual(
                    closure, max(adjacent) * LOOP_CLOSURE_RATIO,
                    key + " last frame does not flow back into the first frame",
                )

        with self.subTest(asset="contact_sheet"):
            path = os.path.join(self.out_dir, CONTACT_SHEET_FILENAME)
            w, h, rows = self.load_contract_png(path, "contact_sheet")
            self.assertEqual((w, h), CONTACT_SIZE, "contact sheet exact pixel size")
            opaque = sum(1 for row in rows for alpha in row[3::4] if alpha >= 250)
            self.assertGreater(opaque / float(w * h), 0.95, "contact sheet should be mostly opaque")


def sizes_and_format():
    """Alias entry point for AC-001."""
    suite = unittest.TestSuite([Level5Ambient("test_sizes_and_format")])
    result = unittest.TestResult()
    suite.run(result)
    if not result.wasSuccessful():
        details = "\n".join(tb for _, tb in result.failures + result.errors)
        raise AssertionError(details)


if __name__ == "__main__":
    unittest.main()
