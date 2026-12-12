"""Acceptance tests for ART-B16P hard-surface pixel art (assets/level2/).

From the repo root:
    timeout 1500 python3 -m unittest tests.assets.test_b16_pixel_art -v
"""
import os
import re
import struct
import unittest

from tests.assets.audition_check import alpha_stats, read_png

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
LEVEL2_DIR = os.path.join(ROOT, "assets", "level2")
SKIN_TRES = os.path.join(ROOT, "data", "art", "hardsurface_pixel.tres")

EXPECTED_SPRITES = (
    ("enemy_stalker", (80, 64)),
    ("boss_overseer", (320, 320)),
    ("boss_overseer_core", (64, 64)),
)

EXPECTED_SEARCH_DIRS = (
    "res://assets/level2",
    "res://assets/auditions/hardsurface_pixel",
)

CENTER_TOLERANCE = 0.15


def read_png_ihdr(path):
    """Return (width, height, bit_depth, color_type) from a PNG IHDR chunk."""
    with open(path, "rb") as f:
        data = f.read(33)
    if data[:8] != b"\x89PNG\r\n\x1a\n" or data[12:16] != b"IHDR":
        raise ValueError("not a valid PNG: " + path)
    w, h, depth, ctype, _, _, _ = struct.unpack(">IIBBBBB", data[16:29])
    return w, h, depth, ctype


def subject_center(rows, w, h, alpha_threshold=16):
    """Return normalized (cx, cy) of the non-transparent bounding box."""
    min_x, max_x = w, -1
    min_y, max_y = h, -1
    for y, row in enumerate(rows):
        for x in range(w):
            if row[x * 4 + 3] >= alpha_threshold:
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
    return ((min_x + max_x) * 0.5 / w, (min_y + max_y) * 0.5 / h)


def parse_search_dirs(tres_path):
    """Extract PackedStringArray entries from search_dirs in a .tres file."""
    with open(tres_path, encoding="utf-8") as f:
        text = f.read()
    m = re.search(r"search_dirs\s*=\s*PackedStringArray\(([^)]*)\)", text)
    if not m:
        return []
    return re.findall(r'"([^"]+)"', m.group(1))


class B16PixelArt(unittest.TestCase):
    """Contract checks for ART-B16P deliverables."""

    def _load_rgba8(self, filename):
        path = os.path.join(LEVEL2_DIR, filename)
        self.assertTrue(os.path.isfile(path), "missing assets/level2/" + filename)
        w, h, depth, ctype = read_png_ihdr(path)
        self.assertEqual(ctype, 6, filename + " must be RGBA (PNG color type 6)")
        self.assertEqual(depth, 8, filename + " must be 8-bit per channel")
        rw, rh, rctype, rows = read_png(path)
        self.assertEqual((rw, rh, rctype), (w, h, 6))
        self.assertIsNotNone(rows, filename + " must be non-interlaced RGBA")
        return w, h, rows

    def test_sizes_and_format(self):
        for key, expected_size in EXPECTED_SPRITES:
            filename = key + ".png"
            with self.subTest(asset=filename):
                w, h, rows = self._load_rgba8(filename)
                self.assertEqual((w, h), expected_size, filename + " exact pixel size")
                clear, solid = alpha_stats(rows, w)
                self.assertGreater(clear, 0.05, filename + " needs a transparent background")
                self.assertGreater(solid, 0.02, filename + " looks empty")
                corners = (rows[0][3], rows[0][-1], rows[-1][3], rows[-1][-1])
                for corner_alpha in corners:
                    self.assertLess(corner_alpha, 16, filename + " corners must be transparent")
                center = subject_center(rows, w, h)
                self.assertIsNotNone(center, filename + " has no visible subject")
                cx, cy = center
                self.assertAlmostEqual(
                    cx,
                    0.5,
                    delta=CENTER_TOLERANCE,
                    msg=f"{filename} subject horizontally off-center ({cx:.3f})",
                )
                self.assertAlmostEqual(
                    cy,
                    0.5,
                    delta=CENTER_TOLERANCE,
                    msg=f"{filename} subject vertically off-center ({cy:.3f})",
                )

        # Contact sheet and build script
        sw, sh, srows = self._load_rgba8("b16_contact.png")
        self.assertGreaterEqual(sw, 1280, "b16_contact width")
        self.assertGreaterEqual(sh, 720, "b16_contact height")
        self.assertLessEqual(sw * sh, 4096 * 4096, "b16_contact area limit")
        _, ssolid = alpha_stats(srows, sw)
        self.assertGreater(ssolid, 0.5, "b16_contact looks empty")

        build_path = os.path.join(LEVEL2_DIR, "build_b16.py")
        self.assertTrue(os.path.isfile(build_path), "missing assets/level2/build_b16.py")
        with open(build_path, encoding="utf-8") as f:
            src = f.read()
        self.assertIn("build.py", src, "build_b16.py must import helpers from assets/level2/build.py")

    def test_keys_resolve(self):
        self.assertTrue(os.path.isfile(SKIN_TRES), "missing data/art/hardsurface_pixel.tres")
        dirs = parse_search_dirs(SKIN_TRES)
        self.assertGreaterEqual(len(dirs), 2, "hardsurface_pixel.tres must list both search_dirs")
        self.assertEqual(
            tuple(dirs[:2]),
            EXPECTED_SEARCH_DIRS,
            "search_dirs must list res://assets/level2 first and auditions/hardsurface_pixel second",
        )

        # Verify SkinDef search-order resolution finds each key in assets/level2
        for key, _ in EXPECTED_SPRITES:
            with self.subTest(key=key):
                resolved = None
                for res_dir in dirs:
                    rel_dir = res_dir.replace("res://", "", 1)
                    candidate = os.path.join(ROOT, rel_dir, key + ".png")
                    if os.path.isfile(candidate):
                        resolved = res_dir + "/" + key + ".png"
                        break
                self.assertEqual(
                    resolved,
                    f"res://assets/level2/{key}.png",
                    f"{key} must resolve to res://assets/level2/{key}.png",
                )


if __name__ == "__main__":
    unittest.main()
