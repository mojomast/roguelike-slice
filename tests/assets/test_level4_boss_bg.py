"""Acceptance tests for Level 4 (CEL SHOCK) boss-fight parallax backdrop (ART-L4BOSSBG).

Run from the repo root:
    timeout 1500 python3 -m unittest tests.assets.test_level4_boss_bg -v
"""
import os
import struct
import unittest

from tests.assets.audition_check import alpha_stats, edge_diff, read_png

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
BOSS_BG_DIR = os.path.join(ROOT, "assets", "level4", "boss_bg")
BUILD_SCRIPT = os.path.join(BOSS_BG_DIR, "build.py")
CONTACT_SHEET = os.path.join(BOSS_BG_DIR, "contact_sheet.png")

LAYERS = ("far", "mid", "near")

EXPECTED_SIZES = {
    "far": (1920, 1080),
    "mid": (1920, 1080),
    "near": (1920, 1080),
    "contact_sheet": (1920, 1080),
}

MAX_EDGE_DIFF = 6.0
BULLET_LANE_Y0 = 180   # 120 logical * 1.5
BULLET_LANE_Y1 = 900   # 600 logical * 1.5
MAX_BULLET_LANE_MEAN_VALUE = 0.70
MIN_SHEET_SIZE = (1280, 720)
MAX_SHEET_PIXELS = 4096 * 4096
SUBJECT_CENTER_TOLERANCE = 0.15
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
    """Return normalized (cx, cy) center of the non-transparent bounding box."""
    height = len(rows)
    min_x, max_x = width, -1
    min_y, max_y = height, -1
    for y in range(0, height, 4):
        row = rows[y]
        for x in range(0, width, 4):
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
    return (min_x + max_x) * 0.5 / width, (min_y + max_y) * 0.5 / height


def band_clear_fraction(rows, width, y0, y1):
    """Fraction of transparent (alpha == 0) pixels in vertical band [y0, y1)."""
    clear = 0
    total = 0
    for y in range(y0, min(y1, len(rows)), 4):
        row = rows[y]
        for off in range(3, width * 4, 16):
            total += 1
            if row[off] == 0:
                clear += 1
    return clear / max(1, total)


class Level4BossBgTests(unittest.TestCase):
    """Contract checks for ART-L4BOSSBG deliverables (Level 4 Cel Shock boss backdrop)."""

    @classmethod
    def setUpClass(cls):
        cls.loaded = {}
        for layer in LAYERS:
            path = os.path.join(BOSS_BG_DIR, layer + ".png")
            if os.path.isfile(path):
                cls.loaded[layer] = (read_png_ihdr(path), read_png(path))

    def test_sizes_and_format(self):
        # Build script checks
        self.assertTrue(os.path.isfile(BUILD_SCRIPT), "missing " + BUILD_SCRIPT)
        with open(BUILD_SCRIPT, encoding="utf-8") as f:
            src = f.read()
        for token in ("neon_style", "STYLE", "BUILDERS", "LEVEL4_BOSS_BG_OUT"):
            self.assertIn(token, src, "build.py must reference " + token)

        # Contact sheet checks
        self.assertTrue(os.path.isfile(CONTACT_SHEET), "missing " + CONTACT_SHEET)
        sw, sh, sdepth, sctype, sil = read_png_ihdr(CONTACT_SHEET)
        self.assertEqual((sw, sh), EXPECTED_SIZES["contact_sheet"], "contact_sheet exact size")
        self.assertEqual((sdepth, sctype, sil), (8, 6, 0), "contact_sheet must be 8-bit non-interlaced RGBA")
        self.assertGreaterEqual(sw, MIN_SHEET_SIZE[0], "contact_sheet width")
        self.assertGreaterEqual(sh, MIN_SHEET_SIZE[1], "contact_sheet height")
        self.assertLessEqual(sw * sh, MAX_SHEET_PIXELS, "contact_sheet pixel area limit")

        # Layer checks
        for layer in LAYERS:
            rel = f"boss_bg/{layer}.png"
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

                if layer == "near":
                    self.assertGreater(
                        clear,
                        MIN_NEAR_CLEAR_FRACTION,
                        f"{rel} should be mostly transparent (clear={clear:.3f})",
                    )

                center = subject_center(rows, rw)
                self.assertIsNotNone(center, rel + " has no visible subject")
                cx, cy = center
                self.assertAlmostEqual(
                    cx,
                    0.5,
                    delta=SUBJECT_CENTER_TOLERANCE,
                    msg=f"{rel} horizontal subject center {cx:.3f} off-center",
                )
                self.assertAlmostEqual(
                    cy,
                    0.5,
                    delta=SUBJECT_CENTER_TOLERANCE,
                    msg=f"{rel} vertical subject center {cy:.3f} off-center",
                )

                diff = edge_diff(rows)
                self.assertLess(
                    diff,
                    MAX_EDGE_DIFF,
                    f"{rel} left/right edges do not tile seamlessly (diff={diff:.2f})",
                )

                lane_val = bullet_lane_mean_value(rows, rw)
                self.assertLess(
                    lane_val,
                    MAX_BULLET_LANE_MEAN_VALUE,
                    f"{rel} bullet lane mean value {lane_val:.3f} exceeds {MAX_BULLET_LANE_MEAN_VALUE}",
                )

    def test_keys_resolve(self):
        # Every boss_bg layer key resolves under assets/level4/boss_bg/<layer>.png
        for layer in LAYERS:
            rel = f"assets/level4/boss_bg/{layer}.png"
            with self.subTest(key=rel):
                path = os.path.join(BOSS_BG_DIR, layer + ".png")
                self.assertTrue(os.path.isfile(path), "unresolved boss_bg key: " + rel)
                self.assertIn(layer, self.loaded)

        self.assertTrue(os.path.isfile(CONTACT_SHEET), "unresolved contact_sheet.png")
        self.assertTrue(os.path.isfile(BUILD_SCRIPT), "unresolved build.py")

        # Near layer frames top & bottom while leaving the central playfield clear
        _, (nw, nh, _, nrows) = self.loaded["near"]
        mid_clear = band_clear_fraction(nrows, nw, int(nh * 0.20), int(nh * 0.80))
        self.assertGreaterEqual(
            mid_clear,
            MIN_NEAR_CENTER_CLEAR,
            f"near.png central 60% clear fraction {mid_clear:.3f} below {MIN_NEAR_CENTER_CLEAR}",
        )


def sizes_and_format():
    """Alias entry point for AC-001."""
    suite = unittest.TestSuite([Level4BossBgTests("test_sizes_and_format")])
    result = unittest.TestResult()
    suite.run(result)
    if not result.wasSuccessful():
        details = "\n".join(tb for _, tb in result.failures + result.errors)
        raise AssertionError(details)


def keys_resolve():
    """Alias entry point for AC-002."""
    suite = unittest.TestSuite([Level4BossBgTests("test_keys_resolve")])
    result = unittest.TestResult()
    suite.run(result)
    if not result.wasSuccessful():
        details = "\n".join(tb for _, tb in result.failures + result.errors)
        raise AssertionError(details)


if __name__ == "__main__":
    unittest.main()
