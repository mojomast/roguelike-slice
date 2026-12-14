"""Acceptance tests for the level 3 Crimson Vein parallax backgrounds.

Run from the repository root:
    timeout 900 python3 -m unittest tests.assets.test_level3_backgrounds -v

The test uses the repository's stdlib PNG decoder, so it does not depend on
Pillow being installed in system Python.
"""
import hashlib
import os
import struct
import subprocess
import sys
import tempfile
import unittest

from tests.assets.audition_check import alpha_stats, edge_diff, read_png

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
BG_DIR = os.path.join(ROOT, "assets", "level3", "backgrounds")
BUILD_SCRIPT = os.path.join(BG_DIR, "build.py")
NOTES = os.path.join(BG_DIR, "NOTES.md")

WIDTH = 1920
HEIGHT = 1080
CONTACT_SIZE = (1600, 900)
RENDER_TIMEOUT_S = 420
LAYER_FILES = (
    "bg_l3a_sky.png",
    "bg_l3a_far.png",
    "bg_l3a_mid.png",
    "bg_l3a_near.png",
)
OUTPUT_FILES = LAYER_FILES + ("contact_sheet.png",)


def png_header(path):
    """Return (width, height, bit depth, colour type, interlace) from IHDR."""
    with open(path, "rb") as handle:
        data = handle.read(33)
    if len(data) < 33 or data[:8] != b"\x89PNG\r\n\x1a\n" or data[12:16] != b"IHDR":
        raise AssertionError(path + " is not a PNG")
    width, height, depth, color_type, _comp, _filt, interlace = struct.unpack(
        ">IIBBBBB", data[16:29]
    )
    return width, height, depth, color_type, interlace


def sha256_file(path):
    digest = hashlib.sha256()
    with open(path, "rb") as handle:
        for block in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


class TestLevel3Backgrounds(unittest.TestCase):
    """Contract checks for ART-L3BG deliverables."""

    def _load_rgba8(self, filename, root=None):
        path = os.path.join(root or BG_DIR, filename)
        self.assertTrue(os.path.isfile(path), "missing " + filename)
        width, height, depth, color_type, interlace = png_header(path)
        self.assertEqual(
            (depth, color_type, interlace),
            (8, 6, 0),
            filename + " must be non-interlaced 8-bit RGBA",
        )
        rw, rh, rctype, rows = read_png(path)
        self.assertEqual((rw, rh, rctype), (width, height, 6), filename + " PNG header/decoder mismatch")
        self.assertIsNotNone(rows, filename + " rows failed to decode")
        return width, height, rows

    def test_sizes_and_modes(self):
        self.assertTrue(os.path.isfile(BUILD_SCRIPT), "missing assets/level3/backgrounds/build.py")
        self.assertTrue(os.path.isfile(NOTES), "missing assets/level3/backgrounds/NOTES.md")
        with open(BUILD_SCRIPT, encoding="utf-8") as handle:
            source = handle.read()
        for token in ("STYLE", "LAYER_FILES", "LEVEL3BG_OUT", "seeds", "write_png"):
            self.assertIn(token, source, "build.py must define/use " + token)

        for filename in LAYER_FILES:
            with self.subTest(asset=filename):
                width, height, rows = self._load_rgba8(filename)
                self.assertEqual((width, height), (WIDTH, HEIGHT), filename + " exact layer size")
                transparent, opaque = alpha_stats(rows, width)
                visible = sum(
                    1
                    for row in rows[::8]
                    for alpha in row[3::32]
                    if alpha >= 16
                )
                self.assertGreater(visible, 64, filename + " looks empty")
                if filename == "bg_l3a_sky.png":
                    self.assertEqual(transparent, 0.0, filename + " sky must be opaque")
                    self.assertGreater(opaque, 0.999, filename + " sky must be fully opaque")
                else:
                    self.assertGreater(transparent, 0.05, filename + " must leave lower layers visible")

        width, height, rows = self._load_rgba8("contact_sheet.png")
        self.assertEqual((width, height), CONTACT_SIZE, "contact_sheet exact size")
        transparent, opaque = alpha_stats(rows, width)
        self.assertEqual(transparent, 0.0, "contact_sheet must be opaque")
        self.assertGreater(opaque, 0.999, "contact_sheet must be fully opaque")

    def test_layers_tile_horizontally(self):
        for filename in LAYER_FILES:
            with self.subTest(asset=filename):
                width, height, rows = self._load_rgba8(filename)
                difference = edge_diff(rows)
                self.assertLess(
                    difference,
                    0.1,
                    "%s left/right edge columns do not tile (mean diff %.3f)" % (filename, difference),
                )
                mismatched_rows = sum(
                    1
                    for row in rows
                    if row[:4] != row[len(row) - 4:]
                )
                self.assertEqual(mismatched_rows, 0, filename + " edge pixels must match exactly")

    def test_near_layer_keeps_middle_clear(self):
        width, height, rows = self._load_rgba8("bg_l3a_near.png")
        self.assertEqual((width, height), (WIDTH, HEIGHT))
        y0 = int(height * 0.20)
        y1 = int(height * 0.80) + 1
        nonzero_middle = sum(
            1
            for y in range(y0, y1)
            for alpha in rows[y][3::4]
            if alpha != 0
        )
        self.assertEqual(
            nonzero_middle,
            0,
            "near layer must leave the middle 60% of the screen completely clear",
        )

        top_visible = sum(
            1
            for y in range(0, int(height * 0.18), 2)
            for alpha in rows[y][3::16]
            if alpha >= 32
        )
        bottom_visible = sum(
            1
            for y in range(int(height * 0.82), height, 2)
            for alpha in rows[y][3::16]
            if alpha >= 32
        )
        self.assertGreater(top_visible, 200, "near layer needs visible vessel lips/sinews at the top edge")
        self.assertGreater(bottom_visible, 200, "near layer needs visible vessel lips/sinews at the bottom edge")

    def test_build_is_deterministic(self):
        def run_build(out_dir):
            env = dict(os.environ, LEVEL3BG_OUT=out_dir)
            proc = subprocess.run(
                [sys.executable, BUILD_SCRIPT],
                cwd=ROOT,
                env=env,
                capture_output=True,
                text=True,
                timeout=RENDER_TIMEOUT_S,
            )
            log = proc.stdout[-3000:] + proc.stderr[-3000:]
            self.assertEqual(proc.returncode, 0, "build.py failed:\n" + log)
            self.assertNotIn("Traceback", proc.stdout + proc.stderr, "build.py traceback:\n" + log)

        with tempfile.TemporaryDirectory(prefix="level3-bg-a-") as first, tempfile.TemporaryDirectory(
            prefix="level3-bg-b-"
        ) as second:
            run_build(first)
            run_build(second)
            for filename in OUTPUT_FILES:
                with self.subTest(asset=filename):
                    first_path = os.path.join(first, filename)
                    second_path = os.path.join(second, filename)
                    self.assertTrue(os.path.isfile(first_path), "first build missing " + filename)
                    self.assertTrue(os.path.isfile(second_path), "second build missing " + filename)
                    self.assertEqual(
                        sha256_file(first_path),
                        sha256_file(second_path),
                        filename + " differs between deterministic builds",
                    )


if __name__ == "__main__":
    unittest.main()
