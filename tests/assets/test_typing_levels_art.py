"""Acceptance tests for assets/ui/typing/levels/ Per-Level Typing Mode Art (ART-TYP-2, stdlib only).

Run from the repo root:
    timeout 900 python3 -m unittest tests.assets.test_typing_levels_art -v
"""
import os
import struct
import unittest

from tests.assets.audition_check import read_png

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
LEVELS_DIR = os.path.join(ROOT, "assets", "ui", "typing", "levels")

FRAME_SIZE = (1280, 720)
PATH_SIZE = (256, 256)

FRAME_FILES = tuple("l%d_frame.png" % n for n in range(1, 6))
PATH_FILES = tuple("l%d_path.png" % n for n in range(1, 6))

EXPECTED_SIZES = {name: FRAME_SIZE for name in FRAME_FILES}
EXPECTED_SIZES.update({name: PATH_SIZE for name in PATH_FILES})

CONTACT_SHEET = "typing_levels_contact.png"
BUILD_SCRIPT = "build_typing_levels.py"

CENTRE_W = 800
CENTRE_H = 400
MAX_CENTRE_ALPHA = 10
MAX_PATH_ALPHA = 140


def _png_bit_depth(path):
    with open(path, "rb") as f:
        header = f.read(33)
    if header[:8] != b"\x89PNG\r\n\x1a\n" or header[12:16] != b"IHDR":
        raise ValueError("invalid PNG header: " + path)
    _, _, depth, ctype = struct.unpack(">IIBB", header[16:26])
    return depth, ctype


class TypingLevelsArtTest(unittest.TestCase):
    """Acceptance checks for per-level Typing Mode art (ART-TYP-2)."""

    def _check_rgba8(self, path, name):
        self.assertTrue(os.path.isfile(path), "missing " + path)
        depth, ctype = _png_bit_depth(path)
        self.assertEqual(ctype, 6, name + " must be RGBA (PNG color type 6)")
        self.assertEqual(depth, 8, name + " must be 8-bit RGBA")
        w, h, rctype, rows = read_png(path)
        self.assertEqual(rctype, 6, name + " must be RGBA")
        self.assertIsNotNone(rows, name + " must be non-interlaced RGBA")
        return w, h, rows

    def test_sizes_and_format(self):
        build_py = os.path.join(LEVELS_DIR, BUILD_SCRIPT)
        self.assertTrue(os.path.isfile(build_py), "missing " + build_py)

        for filename, expected_size in EXPECTED_SIZES.items():
            with self.subTest(asset=filename):
                path = os.path.join(LEVELS_DIR, filename)
                w, h, _ = self._check_rgba8(path, filename)
                self.assertEqual((w, h), expected_size, filename + " size")

        contact_path = os.path.join(LEVELS_DIR, CONTACT_SHEET)
        cw, ch, _ = self._check_rgba8(contact_path, CONTACT_SHEET)
        self.assertGreaterEqual(cw, 640, CONTACT_SHEET + " width too small")
        self.assertGreaterEqual(ch, 360, CONTACT_SHEET + " height too small")

    def test_frames_have_clear_centre(self):
        for filename in FRAME_FILES:
            with self.subTest(frame=filename):
                path = os.path.join(LEVELS_DIR, filename)
                w, h, rows = self._check_rgba8(path, filename)
                x0 = (w - CENTRE_W) // 2
                x1 = x0 + CENTRE_W
                y0 = (h - CENTRE_H) // 2
                y1 = y0 + CENTRE_H

                max_centre_a = 0
                for y in range(y0, y1):
                    row = rows[y]
                    for x in range(x0, x1):
                        a = row[x * 4 + 3]
                        if a > max_centre_a:
                            max_centre_a = a
                self.assertLess(
                    max_centre_a,
                    MAX_CENTRE_ALPHA,
                    "%s central %dx%d region max alpha %d >= %d"
                    % (filename, CENTRE_W, CENTRE_H, max_centre_a, MAX_CENTRE_ALPHA),
                )

                # Verify the rim itself is actually drawn
                rim_max_a = max(rows[4][x * 4 + 3] for x in range(w))
                self.assertGreater(
                    rim_max_a,
                    150,
                    "%s top rim appears empty (max alpha=%d)" % (filename, rim_max_a),
                )

        for filename in PATH_FILES:
            with self.subTest(path_tile=filename):
                path = os.path.join(LEVELS_DIR, filename)
                w, h, rows = self._check_rgba8(path, filename)
                nonzero_count = 0
                max_a = 0
                for y in range(h):
                    row = rows[y]
                    for x in range(w):
                        a = row[x * 4 + 3]
                        if a > 0:
                            nonzero_count += 1
                            if a > max_a:
                                max_a = a
                self.assertGreater(
                    nonzero_count,
                    0,
                    filename + " must contain pixels with alpha > 0",
                )
                self.assertLessEqual(
                    max_a,
                    MAX_PATH_ALPHA,
                    "%s max alpha %d > %d" % (filename, max_a, MAX_PATH_ALPHA),
                )


def sizes_and_format():
    """Named acceptance test entry point for AC-001."""
    suite = unittest.TestSuite([TypingLevelsArtTest("test_sizes_and_format")])
    result = unittest.TestResult()
    suite.run(result)
    if not result.wasSuccessful():
        details = "\n".join(tb for _, tb in result.failures + result.errors)
        raise AssertionError(details)


def frames_have_clear_centre():
    """Named acceptance test entry point for AC-002."""
    suite = unittest.TestSuite([TypingLevelsArtTest("test_frames_have_clear_centre")])
    result = unittest.TestResult()
    suite.run(result)
    if not result.wasSuccessful():
        details = "\n".join(tb for _, tb in result.failures + result.errors)
        raise AssertionError(details)


if __name__ == "__main__":
    unittest.main()
