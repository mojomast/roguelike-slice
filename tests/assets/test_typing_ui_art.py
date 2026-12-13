"""Acceptance tests for assets/ui/typing/ Typing Mode UI Art Kit (ART-TYP-1, stdlib only).

Run from the repo root:
    timeout 900 python3 -m unittest tests.assets.test_typing_ui_art -v
"""
import os
import struct
import unittest

from tests.assets.audition_check import read_png

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
TYPING_UI_DIR = os.path.join(ROOT, "assets", "ui", "typing")

EXPECTED_SIZES = {
    "ticker_frame.png": (512, 96),
    "caret.png": (8, 48),
    "glyph_shot.png": (40, 40),
    "deflect_ring.png": (128, 128),
    "lock_reticle.png": (96, 96),
    "letterbox_bar.png": (1280, 96),
    "iris_vignette.png": (1280, 720),
    "combo_badge_1.png": (96, 96),
    "combo_badge_2.png": (96, 96),
    "combo_badge_3.png": (96, 96),
    "combo_badge_4.png": (96, 96),
    "combo_badge_5.png": (96, 96),
}

CONTACT_SHEET = "typing_ui_contact.png"
TINTABLE_ASSETS = ("glyph_shot.png", "deflect_ring.png", "lock_reticle.png")
OPAQUE_ALPHA_MIN = 128
MAX_TINTABLE_SATURATION = 0.25
MAX_VIGNETTE_CENTER_ALPHA = 10


def _png_bit_depth(path):
    with open(path, "rb") as f:
        header = f.read(33)
    if header[:8] != b"\x89PNG\r\n\x1a\n" or header[12:16] != b"IHDR":
        raise ValueError("invalid PNG header: " + path)
    _, _, depth, ctype = struct.unpack(">IIBB", header[16:26])
    return depth, ctype


def _mean_saturation_opaque(rows, alpha_min=OPAQUE_ALPHA_MIN):
    """Return (mean_hsv_saturation, opaque_pixel_count) over pixels with a >= alpha_min."""
    sat_sum = 0.0
    count = 0
    for row in rows:
        for i in range(0, len(row), 4):
            a = row[i + 3]
            if a >= alpha_min:
                r = row[i]
                g = row[i + 1]
                b = row[i + 2]
                mx = max(r, g, b)
                mn = min(r, g, b)
                sat_sum += 0.0 if mx == 0 else (mx - mn) / float(mx)
                count += 1
    return (sat_sum / count if count else 1.0), count


class TypingUiArtTest(unittest.TestCase):
    """Acceptance checks for the Typing Mode UI Art Kit (ART-TYP-1)."""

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
        build_py = os.path.join(TYPING_UI_DIR, "build_typing_ui.py")
        self.assertTrue(os.path.isfile(build_py), "missing " + build_py)
        with open(build_py, encoding="utf-8") as f:
            src = f.read()
        self.assertIn("neon_style", src, "build_typing_ui.py must import neon_style")

        for filename, expected_size in EXPECTED_SIZES.items():
            with self.subTest(asset=filename):
                path = os.path.join(TYPING_UI_DIR, filename)
                w, h, _ = self._check_rgba8(path, filename)
                self.assertEqual((w, h), expected_size, filename + " size")

        contact_path = os.path.join(TYPING_UI_DIR, CONTACT_SHEET)
        cw, ch, _ = self._check_rgba8(contact_path, CONTACT_SHEET)
        self.assertGreaterEqual(cw, 1280, CONTACT_SHEET + " should fit 1x wide assets")
        self.assertGreaterEqual(ch, 720, CONTACT_SHEET + " should fit 1x tall assets")

    def test_alpha_and_tintable(self):
        for filename in TINTABLE_ASSETS:
            with self.subTest(tintable=filename):
                path = os.path.join(TYPING_UI_DIR, filename)
                w, h, rows = self._check_rgba8(path, filename)
                mean_sat, count = _mean_saturation_opaque(rows, OPAQUE_ALPHA_MIN)
                self.assertGreater(count, 0, filename + " has no opaque pixels")
                self.assertLess(
                    mean_sat,
                    MAX_TINTABLE_SATURATION,
                    "%s mean saturation %.4f >= %.2f"
                    % (filename, mean_sat, MAX_TINTABLE_SATURATION),
                )
                # Centre should be transparent for glyph_shot, deflect_ring, and lock_reticle
                cx, cy = w // 2, h // 2
                center_alpha = rows[cy][cx * 4 + 3]
                self.assertLess(
                    center_alpha,
                    10,
                    "%s centre pixel should be transparent (alpha=%d)" % (filename, center_alpha),
                )

        vignette_path = os.path.join(TYPING_UI_DIR, "iris_vignette.png")
        vw, vh, vrows = self._check_rgba8(vignette_path, "iris_vignette.png")
        center_alpha = vrows[vh // 2][(vw // 2) * 4 + 3]
        self.assertLess(
            center_alpha,
            MAX_VIGNETTE_CENTER_ALPHA,
            "iris_vignette centre pixel alpha %d >= %d"
            % (center_alpha, MAX_VIGNETTE_CENTER_ALPHA),
        )
        # Outer corner of iris_vignette should be dark/opaque
        corner_alpha = vrows[0][3]
        self.assertGreater(
            corner_alpha,
            150,
            "iris_vignette corner should be opaque (alpha=%d)" % corner_alpha,
        )


def sizes_and_format():
    """Named acceptance test entry point for AC-001."""
    suite = unittest.TestSuite([TypingUiArtTest("test_sizes_and_format")])
    result = unittest.TestResult()
    suite.run(result)
    if not result.wasSuccessful():
        details = "\n".join(tb for _, tb in result.failures + result.errors)
        raise AssertionError(details)


def alpha_and_tintable():
    """Named acceptance test entry point for AC-002."""
    suite = unittest.TestSuite([TypingUiArtTest("test_alpha_and_tintable")])
    result = unittest.TestResult()
    suite.run(result)
    if not result.wasSuccessful():
        details = "\n".join(tb for _, tb in result.failures + result.errors)
        raise AssertionError(details)


if __name__ == "__main__":
    unittest.main()
