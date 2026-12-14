"""Acceptance tests for the Level 5 (Hive Forge) HUD set (ART-L5HUD).

Run from the repository root:
    timeout 900 python3 -m unittest tests.assets.test_level5_hud -v
"""
import hashlib
import os
import shutil
import struct
import subprocess
import tempfile
import unittest

from tests.assets.audition_check import read_png

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
HUD_DIR = os.path.join(ROOT, "assets", "level5", "ui_hud")
L1_HUD_DIR = os.path.join(ROOT, "assets", "level1", "ui_hud")
BUILD_SCRIPT = os.path.join(HUD_DIR, "build.py")
NOTES = os.path.join(HUD_DIR, "NOTES.md")
CONTACT_SHEET = os.path.join(HUD_DIR, "contact_sheet.png")

HUD_FILES = (
    "hud_frame.png",
    "hud_life_icon.png",
    "hud_power_bar.png",
    "hud_power_slot_lit.png",
    "hud_boss_bar_frame.png",
    "hud_boss_bar_fill.png",
)
ALL_PNGS = HUD_FILES + ("contact_sheet.png",)
CONTACT_SIZE = (1600, 900)
RENDER_TIMEOUT_S = 600

# The transparent play area must match level 1 within a few pixels; allow a
# small fraction of mask disagreements for anti-aliased edge pixels.
MAX_MASK_MISMATCH = 0.02
# Power slot centres/widths may drift by at most this many pixels.
MAX_SLOT_DRIFT_PX = 4


def read_png_ihdr(path):
    """Return (width, height, bit_depth, color_type, interlace) from a PNG IHDR."""
    with open(path, "rb") as handle:
        header = handle.read(33)
    if len(header) < 33 or header[:8] != b"\x89PNG\r\n\x1a\n" or header[12:16] != b"IHDR":
        raise ValueError("invalid PNG IHDR: " + path)
    width, height, depth, ctype, _comp, _filt, interlace = struct.unpack(">IIBBBBB", header[16:29])
    return width, height, depth, ctype, interlace


def sha256_file(path):
    digest = hashlib.sha256()
    with open(path, "rb") as handle:
        for block in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def alpha_matrix(rows, width):
    """Return a list of rows of alpha bytes (0-255) for mask comparisons."""
    return [[row[x * 4 + 3] for x in range(width)] for row in rows]


def slot_segments(rows, width):
    """Column spans of the power bar's dense (mostly opaque) slot bodies."""
    height = len(rows)
    covered = []
    for x in range(width):
        count = 0
        for y in range(height):
            if rows[y][x * 4 + 3] > 5:
                count += 1
        covered.append(count / height)
    segments = []
    start = None
    for x, dense in enumerate(covered):
        if dense > 0.5 and start is None:
            start = x
        elif dense <= 0.5 and start is not None:
            segments.append((start, x - 1))
            start = None
    if start is not None:
        segments.append((start, width - 1))
    return segments


class Level5Hud(unittest.TestCase):
    """Contract checks for ART-L5HUD deliverables."""

    @classmethod
    def setUpClass(cls):
        cls.images = {}
        for filename in ALL_PNGS:
            path = os.path.join(HUD_DIR, filename)
            if os.path.isfile(path):
                cls.images[filename] = (read_png_ihdr(path), read_png(path))
        cls.l1_images = {}
        for filename in HUD_FILES:
            path = os.path.join(L1_HUD_DIR, filename)
            if os.path.isfile(path):
                cls.l1_images[filename] = read_png(path)

    def test_sizes_match_level1(self):
        self.assertTrue(os.path.isfile(BUILD_SCRIPT), "missing build.py")
        self.assertTrue(os.path.isfile(NOTES), "missing NOTES.md")
        with open(BUILD_SCRIPT, encoding="utf-8") as handle:
            source = handle.read()
        self.assertIn("LEVEL5HUD_OUT", source, "build.py must support redirected output")
        self.assertIn('"seed": 7150', source, "build.py must use fixed seeds")

        for filename in HUD_FILES:
            with self.subTest(asset=filename):
                self.assertIn(filename, self.images, "missing " + filename)
                self.assertIn(filename, self.l1_images, "missing level 1 reference " + filename)
                width, height, depth, ctype, interlace = self.images[filename][0]
                l1_w, l1_h, _l1_ctype, _l1_rows = self.l1_images[filename]
                self.assertEqual((width, height), (l1_w, l1_h), filename + " size must match level 1 exactly")
                self.assertEqual((depth, ctype, interlace), (8, 6, 0), filename + " must be 8-bit non-interlaced RGBA")
                decoded_w, decoded_h, decoded_ctype, rows = self.images[filename][1]
                self.assertEqual((decoded_w, decoded_h), (l1_w, l1_h), filename + " decoded size")
                self.assertEqual(decoded_ctype, 6, filename + " decoded color type")
                self.assertIsNotNone(rows, filename + " failed to decode")

        self.assertIn("contact_sheet.png", self.images, "missing contact_sheet.png")
        width, height, depth, ctype, interlace = self.images["contact_sheet.png"][0]
        self.assertEqual((width, height), CONTACT_SIZE, "contact sheet exact size")
        self.assertEqual((depth, ctype, interlace), (8, 6, 0), "contact sheet must be 8-bit non-interlaced RGBA")

    def test_frame_play_area_transparent(self):
        filename = "hud_frame.png"
        self.assertIn(filename, self.images, "missing " + filename)
        width, height, _ctype, rows = self.images[filename][1]
        l1_w, l1_h, _l1_ctype, l1_rows = self.l1_images[filename]
        self.assertEqual((width, height), (l1_w, l1_h))
        self.assertIsNotNone(rows)
        alpha = alpha_matrix(rows, width)
        l1_alpha = alpha_matrix(l1_rows, width)

        # The transparent/opaque mask must match level 1 within a few pixels.
        total = width * height
        mismatches = 0
        for y in range(height):
            row5 = alpha[y]
            row1 = l1_alpha[y]
            for x in range(width):
                if (row1[x] == 0) != (row5[x] == 0):
                    mismatches += 1
        self.assertLessEqual(
            mismatches / total,
            MAX_MASK_MISMATCH,
            "transparent mask drifted from level 1 by %d pixels" % mismatches,
        )

        # The central play area (well clear of every panel) must be fully transparent.
        x0, x1 = int(width * 0.05), int(width * 0.95)
        y0, y1 = int(height * 0.28), int(height * 0.72)
        for y in range(y0, y1):
            for x in range(x0, x1):
                self.assertEqual(alpha[y][x], 0, "play area not transparent at (%d, %d)" % (x, y))

    def test_power_slots_line_up(self):
        filename = "hud_power_bar.png"
        self.assertIn(filename, self.images, "missing " + filename)
        width, _height, _ctype, rows = self.images[filename][1]
        l1_w, _l1_h, _l1_ctype, l1_rows = self.l1_images[filename]
        self.assertEqual(width, l1_w)
        slots5 = slot_segments(rows, width)
        slots1 = slot_segments(l1_rows, width)
        self.assertEqual(len(slots5), len(slots1), "slot count differs from level 1")
        self.assertGreater(len(slots5), 0, "no power slots found")
        for index, (seg5, seg1) in enumerate(zip(slots5, slots1)):
            centre5 = (seg5[0] + seg5[1]) / 2.0
            centre1 = (seg1[0] + seg1[1]) / 2.0
            width5 = seg5[1] - seg5[0]
            width1 = seg1[1] - seg1[0]
            self.assertLessEqual(
                abs(centre5 - centre1),
                MAX_SLOT_DRIFT_PX,
                "slot %d centre drifted %.1f px from level 1" % (index, abs(centre5 - centre1)),
            )
            self.assertLessEqual(
                abs(width5 - width1),
                MAX_SLOT_DRIFT_PX,
                "slot %d width drifted %.1f px from level 1" % (index, abs(width5 - width1)),
            )

    def test_build_is_deterministic(self):
        blender = os.environ.get("BLENDER") or shutil.which("blender")
        self.assertIsNotNone(blender, "blender not found (set BLENDER)")
        tempdirs = [tempfile.mkdtemp(prefix="level5-hud-a-"), tempfile.mkdtemp(prefix="level5-hud-b-")]
        try:
            outputs = []
            for out_dir in tempdirs:
                proc = subprocess.run(
                    [blender, "-b", "--factory-startup", "-noaudio", "-P", BUILD_SCRIPT],
                    cwd=ROOT,
                    env=dict(os.environ, LEVEL5HUD_OUT=out_dir),
                    capture_output=True,
                    text=True,
                    timeout=RENDER_TIMEOUT_S,
                )
                log = proc.stdout[-3000:] + proc.stderr[-3000:]
                self.assertEqual(proc.returncode, 0, "hud build failed:\n" + log)
                self.assertNotIn("Traceback", proc.stdout + proc.stderr, "hud build traceback:\n" + log)
                outputs.append({
                    filename: sha256_file(os.path.join(out_dir, filename))
                    for filename in ALL_PNGS
                })
            self.assertEqual(outputs[0], outputs[1], "two fixed-seed builds produced different bytes")
        finally:
            for out_dir in tempdirs:
                shutil.rmtree(out_dir, ignore_errors=True)


if __name__ == "__main__":
    unittest.main()
