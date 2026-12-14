"""Acceptance tests for the Level 2 (Iron Lattice) parallax backgrounds.

Run from the repo root:
    timeout 1500 python3 -m unittest tests.assets.test_level2_backgrounds -v
"""
import hashlib
import os
import shutil
import struct
import subprocess
import sys
import tempfile
import unittest

from tests.assets.audition_check import alpha_stats, edge_diff, read_png

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
BG_DIR = os.path.join(ROOT, "assets", "level2", "backgrounds")
BUILD_SCRIPT = os.path.join(BG_DIR, "build.py")
CONTACT_SHEET = os.path.join(BG_DIR, "contact_sheet.png")

LAYERS = ("sky", "far", "mid", "near")
LAYER_FILES = {name: "bg_l2a_" + name + ".png" for name in LAYERS}
EXPECTED_LAYER_SIZE = (1920, 1080)
EXPECTED_SHEET_SIZE = (1600, 900)
MAX_EDGE_DIFF = 0.5
NEAR_MIDDLE_Y0 = 216
NEAR_MIDDLE_Y1 = 864
MIN_NEAR_MIDDLE_CLEAR = 0.995
BUILD_TIMEOUT_S = 300


def read_png_ihdr(path):
    """Return (width, height, bit_depth, color_type, interlace) from PNG IHDR."""
    with open(path, "rb") as f:
        header = f.read(33)
    if len(header) < 33 or header[:8] != b"\x89PNG\r\n\x1a\n" or header[12:16] != b"IHDR":
        raise ValueError("invalid PNG IHDR: " + path)
    w, h, depth, ctype, _comp, _filt, interlace = struct.unpack(">IIBBBBB", header[16:29])
    return w, h, depth, ctype, interlace


def sha256_file(path):
    digest = hashlib.sha256()
    with open(path, "rb") as f:
        for block in iter(lambda: f.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def band_clear_fraction(rows, width, y0, y1):
    clear = 0
    total = 0
    for y in range(y0, min(y1, len(rows))):
        row = rows[y]
        for x in range(width):
            total += 1
            if row[x * 4 + 3] == 0:
                clear += 1
    return clear / max(1, total)


class Level2BackgroundsTests(unittest.TestCase):
    """Contract checks for ART-L2BG deliverables."""

    @classmethod
    def setUpClass(cls):
        cls.loaded = {}
        for name, filename in LAYER_FILES.items():
            path = os.path.join(BG_DIR, filename)
            if os.path.isfile(path):
                cls.loaded[name] = (read_png_ihdr(path), read_png(path))

    def test_sizes_and_modes(self):
        self.assertTrue(os.path.isfile(BUILD_SCRIPT), "missing " + BUILD_SCRIPT)
        self.assertTrue(os.path.isfile(os.path.join(BG_DIR, "NOTES.md")), "missing NOTES.md")
        self.assertTrue(os.path.isfile(CONTACT_SHEET), "missing contact_sheet.png")
        with open(BUILD_SCRIPT, encoding="utf-8") as f:
            src = f.read()
        for token in ("PALETTE", "DRAW_W", "LEVEL2_BG_OUT", "normalize_edges", "build_all"):
            self.assertIn(token, src, "build.py must reference " + token)

        sw, sh, sdepth, sctype, sinterlace = read_png_ihdr(CONTACT_SHEET)
        self.assertEqual((sw, sh), EXPECTED_SHEET_SIZE, "contact_sheet exact size")
        self.assertEqual((sdepth, sctype, sinterlace), (8, 6, 0), "contact_sheet must be 8-bit non-interlaced RGBA")

        for name in LAYERS:
            rel = "assets/level2/backgrounds/" + LAYER_FILES[name]
            with self.subTest(asset=rel):
                self.assertIn(name, self.loaded, "missing " + rel)
                (iw, ih, depth, ctype, interlace), (rw, rh, rct, rows) = self.loaded[name]
                self.assertEqual((iw, ih), EXPECTED_LAYER_SIZE, rel + " IHDR size")
                self.assertEqual((rw, rh), EXPECTED_LAYER_SIZE, rel + " decoded size")
                self.assertEqual((depth, ctype, interlace), (8, 6, 0), rel + " must be 8-bit non-interlaced RGBA")
                self.assertEqual(rct, 6, rel + " decoded color type")
                self.assertIsNotNone(rows, rel + " rows failed to decode")

                clear, solid = alpha_stats(rows, rw)
                if name == "sky":
                    self.assertEqual(clear, 0.0, rel + " sky must be opaque")
                    self.assertGreaterEqual(solid, 0.999, rel + " sky must be fully opaque")
                else:
                    self.assertGreater(clear, 0.20, rel + " must leave the layers behind visible")
                    self.assertGreater(solid, 0.01, rel + " subject looks empty")

    def test_layers_tile_horizontally(self):
        for name in LAYERS:
            rel = LAYER_FILES[name]
            with self.subTest(layer=rel):
                self.assertIn(name, self.loaded, "missing " + rel)
                _ihdr, (w, _h, _ctype, rows) = self.loaded[name]
                self.assertEqual(w, EXPECTED_LAYER_SIZE[0])
                diff = edge_diff(rows)
                self.assertLessEqual(
                    diff,
                    MAX_EDGE_DIFF,
                    "%s left/right edge columns do not continue cleanly (diff %.3f)" % (rel, diff),
                )

    def test_near_layer_keeps_middle_clear(self):
        self.assertIn("near", self.loaded, "missing bg_l2a_near.png")
        _ihdr, (w, h, _ctype, rows) = self.loaded["near"]
        clear, solid = alpha_stats(rows, w)
        self.assertGreater(clear, 0.60, "near layer should be mostly transparent")
        self.assertGreater(solid, 0.01, "near layer foreground subject looks empty")
        middle_clear = band_clear_fraction(rows, w, NEAR_MIDDLE_Y0, NEAR_MIDDLE_Y1)
        self.assertGreaterEqual(
            middle_clear,
            MIN_NEAR_MIDDLE_CLEAR,
            "near layer central 60%% playfield clear fraction %.4f" % middle_clear,
        )
        self.assertEqual(h, EXPECTED_LAYER_SIZE[1])

    def test_build_is_deterministic(self):
        tmp_root = tempfile.mkdtemp(prefix="level2-backgrounds-")
        try:
            out_a = os.path.join(tmp_root, "a")
            out_b = os.path.join(tmp_root, "b")
            outputs = []
            for out_dir in (out_a, out_b):
                proc = subprocess.run(
                    [sys.executable, BUILD_SCRIPT],
                    cwd=ROOT,
                    env=dict(os.environ, LEVEL2_BG_OUT=out_dir),
                    capture_output=True,
                    text=True,
                    timeout=BUILD_TIMEOUT_S,
                )
                log = proc.stdout[-2000:] + proc.stderr[-2000:]
                self.assertEqual(proc.returncode, 0, "build.py failed in " + out_dir + ":\n" + log)
                outputs.append(out_dir)

            expected_files = [LAYER_FILES[name] for name in LAYERS] + ["contact_sheet.png"]
            for filename in expected_files:
                with self.subTest(output=filename):
                    path_a = os.path.join(outputs[0], filename)
                    path_b = os.path.join(outputs[1], filename)
                    self.assertTrue(os.path.isfile(path_a), "first build missing " + filename)
                    self.assertTrue(os.path.isfile(path_b), "second build missing " + filename)
                    self.assertEqual(
                        sha256_file(path_a),
                        sha256_file(path_b),
                        filename + " differs between deterministic rebuilds",
                    )
        finally:
            shutil.rmtree(tmp_root, ignore_errors=True)


if __name__ == "__main__":
    unittest.main()
