"""Acceptance tests for assets/ui/typing/plates/ Typing Phase Word Plates & Lock Slots (ART-TYP-3, stdlib only).

Run from the repo root:
    timeout 900 python3 -m unittest tests.assets.test_typing_plates_art -v
"""
import os
import struct
import unittest

from tests.assets.audition_check import read_png

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
PLATES_DIR = os.path.join(ROOT, "assets", "ui", "typing", "plates")

EXPECTED_SIZES = {
    "l1_plate.png": (192, 56),
    "l1_slot.png": (64, 64),
    "l2_plate.png": (192, 56),
    "l2_slot.png": (64, 64),
    "l3_plate.png": (192, 56),
    "l3_slot.png": (64, 64),
    "l4_plate.png": (192, 56),
    "l4_slot.png": (64, 64),
    "l5_plate.png": (192, 56),
    "l5_slot.png": (64, 64),
    "plate_cleared.png": (192, 56),
}

LEVEL_PLATES = (
    "l1_plate.png",
    "l2_plate.png",
    "l3_plate.png",
    "l4_plate.png",
    "l5_plate.png",
)

CONTACT_SHEET = "typing_plates_contact.png"
BUILD_SCRIPT = "build_typing_plates.py"

TEXT_REGION_W = 140
TEXT_REGION_H = 28
MIN_CENTER_ALPHA = 200.0
MAX_CENTER_LUMINANCE = 90.0


def _png_bit_depth(path):
    with open(path, "rb") as f:
        header = f.read(33)
    if header[:8] != b"\x89PNG\r\n\x1a\n" or header[12:16] != b"IHDR":
        raise ValueError("invalid PNG header: " + path)
    _, _, depth, ctype = struct.unpack(">IIBB", header[16:26])
    return depth, ctype


def _center_region_stats(w, h, rows, region_w=TEXT_REGION_W, region_h=TEXT_REGION_H):
    """Return (mean_alpha, mean_luminance) over the central region_w x region_h box."""
    x0 = (w - region_w) // 2
    x1 = x0 + region_w
    y0 = (h - region_h) // 2
    y1 = y0 + region_h
    alpha_sum = 0.0
    lum_sum = 0.0
    count = 0
    for y in range(y0, y1):
        row = rows[y]
        for x in range(x0, x1):
            idx = x * 4
            r = row[idx]
            g = row[idx + 1]
            b = row[idx + 2]
            a = row[idx + 3]
            alpha_sum += a
            lum_sum += 0.299 * r + 0.587 * g + 0.114 * b
            count += 1
    return (alpha_sum / count, lum_sum / count)


class TypingPlatesArtTest(unittest.TestCase):
    """Acceptance checks for the Boss-Fight Typing Phase Word Plates & Lock Slots (ART-TYP-3)."""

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
        build_py = os.path.join(PLATES_DIR, BUILD_SCRIPT)
        self.assertTrue(os.path.isfile(build_py), "missing " + build_py)
        with open(build_py, encoding="utf-8") as f:
            src = f.read()
        self.assertIn("neon_style", src, BUILD_SCRIPT + " must import neon_style")

        for filename, expected_size in EXPECTED_SIZES.items():
            with self.subTest(asset=filename):
                path = os.path.join(PLATES_DIR, filename)
                w, h, _ = self._check_rgba8(path, filename)
                self.assertEqual((w, h), expected_size, filename + " size")

        contact_path = os.path.join(PLATES_DIR, CONTACT_SHEET)
        cw, ch, _ = self._check_rgba8(contact_path, CONTACT_SHEET)
        self.assertGreaterEqual(cw, 640, CONTACT_SHEET + " should fit 1x and 2x assets")
        self.assertGreaterEqual(ch, 512, CONTACT_SHEET + " should fit all rows")

    def test_plates_have_clear_text_area(self):
        for filename in LEVEL_PLATES:
            with self.subTest(plate=filename):
                path = os.path.join(PLATES_DIR, filename)
                w, h, rows = self._check_rgba8(path, filename)
                mean_alpha, mean_lum = _center_region_stats(w, h, rows)
                self.assertGreater(
                    mean_alpha,
                    MIN_CENTER_ALPHA,
                    "%s central %dx%d mean alpha %.2f <= %.1f"
                    % (filename, TEXT_REGION_W, TEXT_REGION_H, mean_alpha, MIN_CENTER_ALPHA),
                )
                self.assertLess(
                    mean_lum,
                    MAX_CENTER_LUMINANCE,
                    "%s central %dx%d mean luminance %.2f >= %.1f"
                    % (filename, TEXT_REGION_W, TEXT_REGION_H, mean_lum, MAX_CENTER_LUMINANCE),
                )


def sizes_and_format():
    """Named acceptance test entry point for AC-001."""
    suite = unittest.TestSuite([TypingPlatesArtTest("test_sizes_and_format")])
    result = unittest.TestResult()
    suite.run(result)
    if not result.wasSuccessful():
        details = "\n".join(tb for _, tb in result.failures + result.errors)
        raise AssertionError(details)


def plates_have_clear_text_area():
    """Named acceptance test entry point for AC-002."""
    suite = unittest.TestSuite([TypingPlatesArtTest("test_plates_have_clear_text_area")])
    result = unittest.TestResult()
    suite.run(result)
    if not result.wasSuccessful():
        details = "\n".join(tb for _, tb in result.failures + result.errors)
        raise AssertionError(details)


if __name__ == "__main__":
    unittest.main()
