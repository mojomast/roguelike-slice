"""Acceptance tests for the Level 2 (Iron Lattice) boss-fight backdrop.

Run from the repo root:
    timeout 1500 python3 -m unittest tests.assets.test_level2_boss_bg -v
"""
import os
import struct
import unittest

from tests.assets.audition_check import alpha_stats, edge_diff, read_png

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
BOSS_BG_DIR = os.path.join(ROOT, "assets", "level2", "boss_bg")
BUILD_SCRIPT = os.path.join(BOSS_BG_DIR, "build.py")
CONTACT_SHEET = os.path.join(BOSS_BG_DIR, "contact_sheet.png")

LAYERS = ("far", "mid", "near")
EXPECTED_SIZE = (1920, 1080)
MAX_EDGE_DIFF = 6.0
SUBJECT_CENTER_TOLERANCE = 0.15
MIN_LAYER_CLEAR_FRACTION = 0.15
MIN_SUBJECT_FRACTION = 0.05
MIN_NEAR_CLEAR_FRACTION = 0.65
MIN_NEAR_CENTER_CLEAR = 0.90


def read_png_ihdr(path):
    """Return (width, height, bit_depth, color_type, interlace) from PNG IHDR."""
    with open(path, "rb") as f:
        header = f.read(33)
    if len(header) < 33 or header[:8] != b"\x89PNG\r\n\x1a\n" or header[12:16] != b"IHDR":
        raise ValueError("invalid PNG IHDR: " + path)
    w, h, depth, ctype, _comp, _filt, interlace = struct.unpack(">IIBBBBB", header[16:29])
    return w, h, depth, ctype, interlace


def subject_center(rows, width, alpha_threshold=16):
    """Return normalized centre of the non-transparent bounding box."""
    height = len(rows)
    min_x, max_x = width, -1
    min_y, max_y = height, -1
    for y in range(0, height, 4):
        row = rows[y]
        for x in range(0, width, 4):
            if row[x * 4 + 3] >= alpha_threshold:
                min_x = min(min_x, x)
                max_x = max(max_x, x)
                min_y = min(min_y, y)
                max_y = max(max_y, y)
    if max_x < min_x or max_y < min_y:
        return None
    return (min_x + max_x) * 0.5 / width, (min_y + max_y) * 0.5 / height


def band_clear_fraction(rows, width, y0, y1):
    """Fraction of fully transparent pixels in vertical band [y0, y1)."""
    clear = 0
    total = 0
    for y in range(y0, min(y1, len(rows)), 4):
        row = rows[y]
        for off in range(3, width * 4, 16):
            total += 1
            if row[off] == 0:
                clear += 1
    return clear / max(1, total)


class Level2BossBgTests(unittest.TestCase):
    """Contract checks for the ART-L2BOSSBG deliverables."""

    @classmethod
    def setUpClass(cls):
        cls.loaded = {}
        for name in LAYERS + ("contact_sheet",):
            path = os.path.join(BOSS_BG_DIR, name + ".png")
            if os.path.isfile(path):
                cls.loaded[name] = (read_png_ihdr(path), read_png(path))

    def sizes_and_format(self):
        """Every owned PNG has exact size/format, transparency, subject, centre and tiling."""
        self.assertTrue(os.path.isfile(BUILD_SCRIPT), "missing " + BUILD_SCRIPT)
        with open(BUILD_SCRIPT, encoding="utf-8") as f:
            src = f.read()
        for token in ("neon_style", "STYLE", "BUILDERS", "LEVEL2_BOSS_BG_OUT"):
            self.assertIn(token, src, "build.py must reference " + token)

        for name in LAYERS + ("contact_sheet",):
            rel = "assets/level2/boss_bg/" + name + ".png"
            with self.subTest(asset=rel):
                self.assertIn(name, self.loaded, "missing " + rel)
                (iw, ih, depth, ctype, interlace), (rw, rh, rct, rows) = self.loaded[name]
                self.assertEqual((iw, ih), EXPECTED_SIZE, rel + " exact pixel size")
                self.assertEqual((rw, rh), EXPECTED_SIZE, rel + " decoded pixel size")
                self.assertEqual((depth, ctype, interlace), (8, 6, 0), rel + " must be 8-bit non-interlaced RGBA")
                self.assertEqual(rct, 6, rel + " decoded color type")
                self.assertIsNotNone(rows, rel + " rows failed to decode")

                clear, solid = alpha_stats(rows, rw)
                min_clear = 0.01 if name == "contact_sheet" else MIN_LAYER_CLEAR_FRACTION
                self.assertGreater(clear, min_clear, rel + " must have a transparent background")
                self.assertGreater(solid, MIN_SUBJECT_FRACTION, rel + " subject looks empty")

                center = subject_center(rows, rw)
                self.assertIsNotNone(center, rel + " has no visible subject")
                cx, cy = center
                self.assertAlmostEqual(cx, 0.5, delta=SUBJECT_CENTER_TOLERANCE,
                                       msg=rel + " horizontal subject centre %.3f is off-centre" % cx)
                self.assertAlmostEqual(cy, 0.5, delta=SUBJECT_CENTER_TOLERANCE,
                                       msg=rel + " vertical subject centre %.3f is off-centre" % cy)

                if name in LAYERS:
                    self.assertLess(max(rows[0][3::4]), 16, rel + " top row must be transparent")
                    diff = edge_diff(rows)
                    self.assertLess(diff, MAX_EDGE_DIFF,
                                    msg=rel + " left/right edges do not tile seamlessly (diff=%.2f)" % diff)

        self.assertIn("near", self.loaded, "missing near.png")
        _ihdr, (nw, nh, _rct, nrows) = self.loaded["near"]
        clear, _solid = alpha_stats(nrows, nw)
        self.assertGreater(clear, MIN_NEAR_CLEAR_FRACTION,
                           "near.png should be mostly transparent (clear=%.3f)" % clear)
        mid_clear = band_clear_fraction(nrows, nw, int(nh * 0.20), int(nh * 0.80))
        self.assertGreaterEqual(mid_clear, MIN_NEAR_CENTER_CLEAR,
                                "near.png central playfield clear fraction %.3f" % mid_clear)

    # unittest discovers the exact behavior contract under its conventional name.
    test_sizes_and_format = sizes_and_format


if __name__ == "__main__":
    unittest.main()
