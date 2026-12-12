"""Acceptance tests for B14 art (enemy_shieldbearer, pickup_medal) in Level 1 and Level 2 (ART-SHB, stdlib only).

Run from the repo root:
    timeout 1500 python3 -m unittest tests.assets.test_b14_art -v
"""
import os
import re
import struct
import unittest

from tests.assets.audition_check import alpha_stats, read_png

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
L1_EXTRAS_DIR = os.path.join(ROOT, "assets", "level1", "extras")
L2_DIR = os.path.join(ROOT, "assets", "level2")

L1_SKIN_TRES = os.path.join(ROOT, "data", "art", "neon_synthwave.tres")
L2_SKIN_TRES = os.path.join(ROOT, "data", "art", "hardsurface_pixel.tres")

EXPECTED_SIZES = {
    "enemy_shieldbearer.png": (96, 64),
    "pickup_medal.png": (32, 32),
}
CONTACT_MIN_SIZE = (640, 320)
CONTACT_MAX_AREA = 4096 * 4096

SPRITE_SPECS = (
    ("level1/extras/enemy_shieldbearer.png", os.path.join(L1_EXTRAS_DIR, "enemy_shieldbearer.png"), (96, 64)),
    ("level1/extras/pickup_medal.png", os.path.join(L1_EXTRAS_DIR, "pickup_medal.png"), (32, 32)),
    ("level2/enemy_shieldbearer.png", os.path.join(L2_DIR, "enemy_shieldbearer.png"), (96, 64)),
    ("level2/pickup_medal.png", os.path.join(L2_DIR, "pickup_medal.png"), (32, 32)),
)
CONTACT_PATH = os.path.join(L2_DIR, "b14_contact.png")

SUBJECT_ALPHA_MIN = 32
CENTER_TOLERANCE = 0.15


def _read_png_ihdr(path):
    """Return (width, height, bit_depth, color_type) from a PNG IHDR chunk."""
    with open(path, "rb") as f:
        header = f.read(33)
    if header[:8] != b"\x89PNG\r\n\x1a\n" or header[12:16] != b"IHDR":
        raise ValueError("invalid PNG header: " + path)
    w, h, depth, ctype, _, _, _ = struct.unpack(">IIBBBBB", header[16:29])
    return w, h, depth, ctype


def _subject_bbox_center(rows, w, h):
    """Return normalized (cx, cy) of the visible subject bounding box."""
    min_x, max_x = w, -1
    min_y, max_y = h, -1
    for y, row in enumerate(rows):
        for x in range(w):
            if row[x * 4 + 3] >= SUBJECT_ALPHA_MIN:
                if x < min_x:
                    min_x = x
                if x > max_x:
                    max_x = x
                if y < min_y:
                    min_y = y
                if y > max_y:
                    max_y = y
    if max_x < min_x or max_y < min_y:
        return None
    return ((min_x + max_x) * 0.5 / float(w), (min_y + max_y) * 0.5 / float(h))


def _parse_search_dirs(tres_path):
    with open(tres_path, encoding="utf-8") as f:
        text = f.read()
    m = re.search(r"search_dirs\s*=\s*PackedStringArray\(([^)]*)\)", text)
    if not m:
        return []
    return re.findall(r'"([^"]+)"', m.group(1))


def _find_in_search_dirs(search_dirs, filename):
    """Resolve a filename across SkinDef search_dirs (matching SkinDef walk order)."""
    for res_dir in search_dirs:
        if not res_dir.startswith("res://"):
            continue
        base = os.path.join(ROOT, res_dir[len("res://"):])
        if not os.path.isdir(base):
            continue
        for dirpath, dirnames, filenames in os.walk(base):
            dirnames[:] = sorted(
                d for d in dirnames if not d.startswith(".") and not d.startswith("_")
            )
            if filename in filenames:
                return os.path.join(dirpath, filename)
    return None


class B14Art(unittest.TestCase):
    """Acceptance checks for ART-SHB deliverables."""

    def _check_rgba8(self, path, label):
        self.assertTrue(os.path.isfile(path), "missing " + label)
        w, h, depth, ctype = _read_png_ihdr(path)
        self.assertEqual(ctype, 6, label + " must be RGBA (PNG color type 6)")
        self.assertEqual(depth, 8, label + " must be 8-bit RGBA")
        rw, rh, rctype, rows = read_png(path)
        self.assertEqual((rw, rh, rctype), (w, h, 6), label + " IHDR/decoder mismatch")
        self.assertIsNotNone(rows, label + " must be non-interlaced RGBA")
        return w, h, rows

    def test_sizes_and_format(self):
        # Verify both build_b14.py scripts exist and import helpers from their sibling build scripts.
        l1_script = os.path.join(L1_EXTRAS_DIR, "build_b14.py")
        l2_script = os.path.join(L2_DIR, "build_b14.py")
        self.assertTrue(os.path.isfile(l1_script), "missing assets/level1/extras/build_b14.py")
        self.assertTrue(os.path.isfile(l2_script), "missing assets/level2/build_b14.py")
        with open(l1_script, encoding="utf-8") as f:
            l1_src = f.read()
        self.assertIn("neon_style", l1_src, "level1 build_b14.py must import neon_style")
        self.assertIn("extras_build", l1_src, "level1 build_b14.py must import extras build helpers")
        with open(l2_script, encoding="utf-8") as f:
            l2_src = f.read()
        self.assertIn("level2_build", l2_src, "level2 build_b14.py must import level2 build helpers")

        # Verify all four B14 sprites.
        for label, path, expected_size in SPRITE_SPECS:
            with self.subTest(asset=label):
                w, h, rows = self._check_rgba8(path, label)
                self.assertEqual((w, h), expected_size, label + " exact pixel size")
                clear, solid = alpha_stats(rows, w)
                self.assertGreater(clear, 0.05, label + " needs a transparent background")
                self.assertGreater(solid, 0.02, label + " looks empty")
                corners = (rows[0][3], rows[0][-1], rows[-1][3], rows[-1][-1])
                for corner_alpha in corners:
                    self.assertLess(corner_alpha, 16, label + " corners must be transparent")
                center = _subject_bbox_center(rows, w, h)
                self.assertIsNotNone(center, label + " has no visible subject")
                cx, cy = center
                self.assertAlmostEqual(
                    cx,
                    0.5,
                    delta=CENTER_TOLERANCE,
                    msg=f"{label} subject not centred horizontally (cx={cx:.3f})",
                )
                self.assertAlmostEqual(
                    cy,
                    0.5,
                    delta=CENTER_TOLERANCE,
                    msg=f"{label} subject not centred vertically (cy={cy:.3f})",
                )

        # Verify four-sprite contact sheet.
        sw, sh, srows = self._check_rgba8(CONTACT_PATH, "level2/b14_contact.png")
        self.assertGreaterEqual(sw, CONTACT_MIN_SIZE[0], "b14_contact width too small")
        self.assertGreaterEqual(sh, CONTACT_MIN_SIZE[1], "b14_contact height too small")
        self.assertLessEqual(sw * sh, CONTACT_MAX_AREA, "b14_contact area too large")
        _, solid = alpha_stats(srows, sw)
        self.assertGreater(solid, 0.5, "b14_contact looks empty")

    def test_keys_resolve(self):
        skin_checks = (
            (
                "neon_synthwave",
                L1_SKIN_TRES,
                "res://assets/level1/extras",
                L1_EXTRAS_DIR,
            ),
            (
                "hardsurface_pixel",
                L2_SKIN_TRES,
                "res://assets/level2",
                L2_DIR,
            ),
        )
        for skin_name, tres_path, expected_dir, expected_base in skin_checks:
            self.assertTrue(os.path.isfile(tres_path), "missing " + tres_path)
            search_dirs = _parse_search_dirs(tres_path)
            self.assertIn(expected_dir, search_dirs, skin_name + " missing " + expected_dir)
            for filename, expected_size in EXPECTED_SIZES.items():
                with self.subTest(skin=skin_name, asset=filename):
                    resolved = _find_in_search_dirs(search_dirs, filename)
                    self.assertIsNotNone(
                        resolved, f"{filename} did not resolve in {skin_name}"
                    )
                    expected_file = os.path.join(expected_base, filename)
                    self.assertEqual(
                        os.path.abspath(resolved),
                        os.path.abspath(expected_file),
                        f"{skin_name} resolved {filename} to unexpected path",
                    )
                    w, h, _ = self._check_rgba8(resolved, f"{skin_name}:{filename}")
                    self.assertEqual(
                        (w, h), expected_size, f"{skin_name}:{filename} resolved sprite size"
                    )


def sizes_and_format():
    """Alias entry point for AC-001."""
    suite = unittest.TestSuite([B14Art("test_sizes_and_format")])
    result = unittest.TestResult()
    suite.run(result)
    if not result.wasSuccessful():
        details = "\n".join(tb for _, tb in result.failures + result.errors)
        raise AssertionError(details)


def keys_resolve():
    """Alias entry point for AC-002."""
    suite = unittest.TestSuite([B14Art("test_keys_resolve")])
    result = unittest.TestResult()
    suite.run(result)
    if not result.wasSuccessful():
        details = "\n".join(tb for _, tb in result.failures + result.errors)
        raise AssertionError(details)


if __name__ == "__main__":
    unittest.main()
