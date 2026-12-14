"""Acceptance tests for the Level 5 (Hive Forge) parallax backdrop set (ART-L5BG).

Run from the repository root:
    timeout 900 python3 -m unittest tests.assets.test_level5_backgrounds -v
"""
import hashlib
import os
import shutil
import struct
import subprocess
import tempfile
import unittest

from tests.assets.audition_check import alpha_stats, edge_diff, read_png

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
BG_DIR = os.path.join(ROOT, "assets", "level5", "backgrounds")
BUILD_SCRIPT = os.path.join(BG_DIR, "build.py")
NOTES = os.path.join(BG_DIR, "NOTES.md")
CONTACT_SHEET = os.path.join(BG_DIR, "contact_sheet.png")

LAYER_FILES = (
    "bg_l5a_sky.png",
    "bg_l5a_far.png",
    "bg_l5a_mid.png",
    "bg_l5a_near.png",
)
ALL_PNGS = LAYER_FILES + ("contact_sheet.png",)
LAYER_SIZE = (1920, 1080)
CONTACT_SIZE = (1600, 900)
RENDER_TIMEOUT_S = 600
MAX_EDGE_DIFF = 4.0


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


def alpha_in_band(rows, width, y0, y1):
    total = 0
    transparent = 0
    visible = 0
    for y in range(y0, min(y1, len(rows))):
        row = rows[y]
        for offset in range(3, width * 4, 4):
            total += 1
            if row[offset] == 0:
                transparent += 1
            elif row[offset] >= 16:
                visible += 1
    return transparent / max(1, total), visible / max(1, total)


class Level5Backgrounds(unittest.TestCase):
    """Contract checks for ART-L5BG deliverables."""

    @classmethod
    def setUpClass(cls):
        cls.layers = {}
        for filename in LAYER_FILES:
            path = os.path.join(BG_DIR, filename)
            if os.path.isfile(path):
                cls.layers[filename] = (read_png_ihdr(path), read_png(path))

    def test_sizes_and_modes(self):
        self.assertTrue(os.path.isfile(BUILD_SCRIPT), "missing build.py")
        self.assertTrue(os.path.isfile(NOTES), "missing NOTES.md")
        with open(BUILD_SCRIPT, encoding="utf-8") as handle:
            source = handle.read()
        self.assertIn('"seed": 5150', source, "build.py must use fixed seeds")
        self.assertIn("LEVEL5_BACKGROUNDS_OUT", source, "build.py must support redirected output")

        for filename in LAYER_FILES:
            with self.subTest(layer=filename):
                self.assertIn(filename, self.layers, "missing " + filename)
                (width, height, depth, ctype, interlace), (rw, rh, rctype, rows) = self.layers[filename]
                self.assertEqual((width, height), LAYER_SIZE, filename + " exact IHDR size")
                self.assertEqual((rw, rh), LAYER_SIZE, filename + " decoded size")
                self.assertEqual((depth, ctype, interlace), (8, 6, 0), filename + " must be 8-bit non-interlaced RGBA")
                self.assertEqual(rctype, 6, filename + " decoded color type")
                self.assertIsNotNone(rows, filename + " failed to decode")
                clear, solid = alpha_stats(rows, rw)
                if filename == "bg_l5a_sky.png":
                    self.assertEqual(clear, 0.0, "sky must be opaque")
                    self.assertGreaterEqual(solid, 0.999, "sky alpha must be fully opaque")
                else:
                    self.assertGreater(clear, 0.15, filename + " needs transparent space")
                    self.assertGreater(solid, 0.005, filename + " looks empty")

        self.assertTrue(os.path.isfile(CONTACT_SHEET), "missing contact_sheet.png")
        width, height, depth, ctype, interlace = read_png_ihdr(CONTACT_SHEET)
        self.assertEqual((width, height), CONTACT_SIZE, "contact sheet exact size")
        self.assertEqual((depth, ctype, interlace), (8, 6, 0), "contact sheet must be 8-bit non-interlaced RGBA")

    def test_layers_tile_horizontally(self):
        for filename in LAYER_FILES:
            with self.subTest(layer=filename):
                self.assertIn(filename, self.layers, "missing " + filename)
                _ihdr, (_width, _height, _ctype, rows) = self.layers[filename]
                diff = edge_diff(rows)
                self.assertLess(
                    diff,
                    MAX_EDGE_DIFF,
                    "%s left/right edge mismatch %.3f exceeds %.3f" % (filename, diff, MAX_EDGE_DIFF),
                )

    def test_near_layer_keeps_middle_clear(self):
        filename = "bg_l5a_near.png"
        self.assertIn(filename, self.layers, "missing " + filename)
        _ihdr, (width, height, _ctype, rows) = self.layers[filename]
        mid_y0 = int(height * 0.20)
        mid_y1 = int(height * 0.80)
        clear_fraction, visible_fraction = alpha_in_band(rows, width, mid_y0, mid_y1)
        self.assertEqual(visible_fraction, 0.0, "near layer has foreground art in the central 60%")
        self.assertEqual(clear_fraction, 1.0, "near layer central 60% must be fully transparent")

        top_clear, top_visible = alpha_in_band(rows, width, 0, mid_y0)
        bottom_clear, bottom_visible = alpha_in_band(rows, width, mid_y1, height)
        self.assertGreater(top_visible, 0.01, "near layer needs visible top-edge ribs or cables")
        self.assertGreater(bottom_visible, 0.01, "near layer needs visible bottom-edge ribs or cables")
        self.assertGreater(top_clear + bottom_clear, 0.0, "near edge bands should remain sparse")

    def test_build_is_deterministic(self):
        blender = os.environ.get("BLENDER") or shutil.which("blender")
        self.assertIsNotNone(blender, "blender not found (set BLENDER)")
        tempdirs = [tempfile.mkdtemp(prefix="level5-bg-a-"), tempfile.mkdtemp(prefix="level5-bg-b-")]
        try:
            outputs = []
            for out_dir in tempdirs:
                proc = subprocess.run(
                    [blender, "-b", "--factory-startup", "-noaudio", "-P", BUILD_SCRIPT],
                    cwd=ROOT,
                    env=dict(os.environ, LEVEL5_BACKGROUNDS_OUT=out_dir),
                    capture_output=True,
                    text=True,
                    timeout=RENDER_TIMEOUT_S,
                )
                log = proc.stdout[-3000:] + proc.stderr[-3000:]
                self.assertEqual(proc.returncode, 0, "background build failed:\n" + log)
                self.assertNotIn("Traceback", proc.stdout + proc.stderr, "background build traceback:\n" + log)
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
