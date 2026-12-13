"""Acceptance tests for the Level 1 (Neon Reef) boss-fight backdrop (ART-L1BOSSBG).

Run from the repo root:
    timeout 1500 python3 -m unittest tests.assets.test_level1_boss_bg -v
"""
import os
import struct
import unittest

from tests.assets.audition_check import alpha_stats, edge_diff, read_png

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
BOSS_BG_DIR = os.path.join(ROOT, "assets", "level1", "boss_bg")
BUILD_SCRIPT = os.path.join(BOSS_BG_DIR, "build.py")
CONTACT_SHEET = os.path.join(BOSS_BG_DIR, "contact_sheet.png")

LAYERS = ("far", "mid", "near")

EXPECTED_SIZES = {
    "far": (1920, 1080),
    "mid": (1920, 1080),
    "near": (1920, 1080),
    "contact_sheet": (1920, 1080),
}

MAX_EDGE_DIFF = 1.0
BULLET_LANE_Y0 = 180
BULLET_LANE_Y1 = 900
MAX_BULLET_LANE_MEAN_VALUE = 0.70
MIN_SHEET_SIZE = (1280, 720)
MAX_SHEET_PIXELS = 4096 * 4096
SUBJECT_CENTER_TOLERANCE = 0.15
MIN_NEAR_CLEAR_FRACTION = 0.65
MIN_NEAR_CENTER_CLEAR = 0.90
MAX_PARTIAL_ALPHA_FRACTION = 0.01


def read_png_ihdr(path):
    """Return (width, height, bit_depth, color_type, interlace) from PNG IHDR."""
    with open(path, "rb") as f:
        header = f.read(33)
    if len(header) < 33 or header[:8] != b"\x89PNG\r\n\x1a\n" or header[12:16] != b"IHDR":
        raise ValueError("invalid PNG IHDR: " + path)
    w, h, depth, ctype, _comp, _filt, interlace = struct.unpack(">IIBBBBB", header[16:29])
    return w, h, depth, ctype, interlace


def bullet_lane_mean_value(rows, width):
    """Mean HSV Value (max(R, G, B) / 255) over visible pixels in the bullet lane."""
    total = 0.0
    count = 0
    for y in range(BULLET_LANE_Y0, min(BULLET_LANE_Y1, len(rows)), 4):
        row = rows[y]
        for off in range(0, width * 4, 16):
            if row[off + 3] > 16:
                total += max(row[off], row[off + 1], row[off + 2]) / 255.0
                count += 1
    return total / max(1, count)


def subject_center(rows, width, alpha_threshold=16):
    """Return normalized (cx, cy) centre of the non-transparent bounding box."""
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


def partial_alpha_fraction(rows):
    total = 0
    partial = 0
    for row in rows:
        for alpha in row[3::4]:
            total += 1
            if 0 < alpha < 250:
                partial += 1
    return partial / max(1, total)


class Level1BossBgTests(unittest.TestCase):
    """Contract checks for ART-L1BOSSBG deliverables."""

    @classmethod
    def setUpClass(cls):
        cls.loaded = {}
        for layer in LAYERS:
            path = os.path.join(BOSS_BG_DIR, layer + ".png")
            if os.path.isfile(path):
                cls.loaded[layer] = (read_png_ihdr(path), read_png(path))

    def test_sizes_and_format(self):
        self.assertTrue(os.path.isfile(BUILD_SCRIPT), "missing " + BUILD_SCRIPT)
        with open(BUILD_SCRIPT, encoding="utf-8") as f:
            src = f.read()
        for token in ("neon_style", "STYLE", "BUILDERS", "LEVEL1_BOSS_BG_OUT"):
            self.assertIn(token, src, "build.py must reference " + token)

        self.assertTrue(os.path.isfile(CONTACT_SHEET), "missing " + CONTACT_SHEET)
        sw, sh, sdepth, sctype, sil = read_png_ihdr(CONTACT_SHEET)
        self.assertEqual((sw, sh), EXPECTED_SIZES["contact_sheet"], "contact_sheet exact size")
        self.assertEqual((sdepth, sctype, sil), (8, 6, 0), "contact_sheet must be 8-bit non-interlaced RGBA")
        self.assertGreaterEqual(sw, MIN_SHEET_SIZE[0], "contact_sheet width")
        self.assertGreaterEqual(sh, MIN_SHEET_SIZE[1], "contact_sheet height")
        self.assertLessEqual(sw * sh, MAX_SHEET_PIXELS, "contact_sheet pixel area limit")

        for layer in LAYERS:
            rel = "boss_bg/" + layer + ".png"
            with self.subTest(asset=rel):
                self.assertIn(layer, self.loaded, "missing " + rel)
                (iw, ih, depth, ctype, interlace), (rw, rh, rct, rows) = self.loaded[layer]
                self.assertEqual((iw, ih), EXPECTED_SIZES[layer], rel + " exact pixel size")
                self.assertEqual((rw, rh), EXPECTED_SIZES[layer], rel + " decoded size")
                self.assertEqual(depth, 8, rel + " must be 8-bit")
                self.assertEqual(ctype, 6, rel + " must be RGBA (color type 6)")
                self.assertEqual(rct, 6, rel + " decoded color type")
                self.assertEqual(interlace, 0, rel + " must be non-interlaced")
                self.assertIsNotNone(rows, rel + " rows failed to decode")

                clear, solid = alpha_stats(rows, rw)
                self.assertGreater(clear, 0.15, rel + " must have transparent background")
                self.assertGreater(solid, 0.05, rel + " subject looks empty")
                self.assertLess(max(rows[0][3::4]), 16, rel + " top row must be transparent")
                self.assertLess(
                    partial_alpha_fraction(rows),
                    MAX_PARTIAL_ALPHA_FRACTION,
                    rel + " should keep crisp mostly-binary pixel-art alpha",
                )

                if layer == "near":
                    self.assertGreater(
                        clear,
                        MIN_NEAR_CLEAR_FRACTION,
                        rel + " should be mostly transparent (clear=%.3f)" % clear,
                    )
                    _, (nw, nh, _, nrows) = self.loaded["near"]
                    mid_clear = band_clear_fraction(nrows, nw, int(nh * 0.20), int(nh * 0.80))
                    self.assertGreaterEqual(
                        mid_clear,
                        MIN_NEAR_CENTER_CLEAR,
                        rel + " central playfield clear fraction %.3f" % mid_clear,
                    )

                center = subject_center(rows, rw)
                self.assertIsNotNone(center, rel + " has no visible subject")
                cx, cy = center
                self.assertAlmostEqual(
                    cx, 0.5, delta=SUBJECT_CENTER_TOLERANCE,
                    msg=rel + " horizontal subject centre %.3f off-centre" % cx,
                )
                self.assertAlmostEqual(
                    cy, 0.5, delta=SUBJECT_CENTER_TOLERANCE,
                    msg=rel + " vertical subject centre %.3f off-centre" % cy,
                )

                diff = edge_diff(rows)
                self.assertLess(
                    diff,
                    MAX_EDGE_DIFF,
                    rel + " left/right edges do not tile seamlessly (diff=%.2f)" % diff,
                )

                lane_val = bullet_lane_mean_value(rows, rw)
                self.assertLess(
                    lane_val,
                    MAX_BULLET_LANE_MEAN_VALUE,
                    rel + " bullet lane mean value %.3f" % lane_val,
                )


def sizes_and_format():
    """Alias entry point for AC-001."""
    suite = unittest.TestSuite([Level1BossBgTests("test_sizes_and_format")])
    result = unittest.TestResult()
    suite.run(result)
    if not result.wasSuccessful():
        details = "\n".join(tb for _, tb in result.failures + result.errors)
        raise AssertionError(details)


if __name__ == "__main__":
    unittest.main()
