"""Acceptance tests for assets/ui/typing/abilities/ Typing Abilities & Mode Badge (ART-TYP-4, stdlib only).

Run from the repo root:
    timeout 900 python3 -m unittest tests.assets.test_typing_abilities_art -v
"""
import itertools
import os
import struct
import unittest

from tests.assets.audition_check import read_png

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
ABILITIES_DIR = os.path.join(ROOT, "assets", "ui", "typing", "abilities")

ABILITY_ICONS = (
    "ability_mend.png",
    "ability_purge.png",
    "ability_slow.png",
    "ability_lance.png",
    "ability_surge.png",
    "ability_echo.png",
)

EXPECTED_SIZES = {
    "ability_mend.png": (64, 64),
    "ability_purge.png": (64, 64),
    "ability_slow.png": (64, 64),
    "ability_lance.png": (64, 64),
    "ability_surge.png": (64, 64),
    "ability_echo.png": (64, 64),
    "mode_type_pew.png": (192, 64),
}

CONTACT_SHEET = "typing_abilities_contact.png"
BUILD_SCRIPT = "build_typing_abilities.py"
MIN_PAIRWISE_RGBA_MAD = 8.0


def _png_bit_depth(path):
    with open(path, "rb") as f:
        header = f.read(33)
    if header[:8] != b"\x89PNG\r\n\x1a\n" or header[12:16] != b"IHDR":
        raise ValueError("invalid PNG header: " + path)
    _, _, depth, ctype = struct.unpack(">IIBB", header[16:26])
    return depth, ctype


def _mean_abs_rgba_diff(rows_a, rows_b):
    """Mean absolute pixel difference across all RGBA channels of two same-size images."""
    total_diff = 0
    total_samples = 0
    for ra, rb in zip(rows_a, rows_b):
        total_samples += len(ra)
        for va, vb in zip(ra, rb):
            diff = va - vb
            total_diff += diff if diff >= 0 else -diff
    return total_diff / float(total_samples) if total_samples else 0.0


class TypingAbilitiesArtTest(unittest.TestCase):
    """Acceptance checks for Typing Mode Ability Icons & Mode Badge (ART-TYP-4)."""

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
        build_py = os.path.join(ABILITIES_DIR, BUILD_SCRIPT)
        self.assertTrue(os.path.isfile(build_py), "missing " + build_py)
        with open(build_py, encoding="utf-8") as f:
            src = f.read()
        self.assertIn("neon_style", src, BUILD_SCRIPT + " must import neon_style")

        for filename, expected_size in EXPECTED_SIZES.items():
            with self.subTest(asset=filename):
                path = os.path.join(ABILITIES_DIR, filename)
                w, h, _ = self._check_rgba8(path, filename)
                self.assertEqual((w, h), expected_size, filename + " size")

        contact_path = os.path.join(ABILITIES_DIR, CONTACT_SHEET)
        cw, ch, _ = self._check_rgba8(contact_path, CONTACT_SHEET)
        self.assertGreaterEqual(cw, 768, CONTACT_SHEET + " should fit 1x and 2x rows")
        self.assertGreaterEqual(ch, 384, CONTACT_SHEET + " should fit 1x and 2x rows")

    def test_icons_are_distinct(self):
        loaded = {}
        for filename in ABILITY_ICONS:
            path = os.path.join(ABILITIES_DIR, filename)
            w, h, rows = self._check_rgba8(path, filename)
            self.assertEqual((w, h), (64, 64), filename + " size")
            loaded[filename] = rows

        for name_a, name_b in itertools.combinations(ABILITY_ICONS, 2):
            with self.subTest(pair=(name_a, name_b)):
                mad = _mean_abs_rgba_diff(loaded[name_a], loaded[name_b])
                self.assertGreater(
                    mad,
                    MIN_PAIRWISE_RGBA_MAD,
                    "%s vs %s mean abs RGBA diff %.3f <= %.1f"
                    % (name_a, name_b, mad, MIN_PAIRWISE_RGBA_MAD),
                )


def sizes_and_format():
    """Named acceptance test entry point for AC-001."""
    suite = unittest.TestSuite([TypingAbilitiesArtTest("test_sizes_and_format")])
    result = unittest.TestResult()
    suite.run(result)
    if not result.wasSuccessful():
        details = "\n".join(tb for _, tb in result.failures + result.errors)
        raise AssertionError(details)


def icons_are_distinct():
    """Named acceptance test entry point for AC-002."""
    suite = unittest.TestSuite([TypingAbilitiesArtTest("test_icons_are_distinct")])
    result = unittest.TestResult()
    suite.run(result)
    if not result.wasSuccessful():
        details = "\n".join(tb for _, tb in result.failures + result.errors)
        raise AssertionError(details)


if __name__ == "__main__":
    unittest.main()
