"""Acceptance tests for Level 5 biomech track parallax layers, segments 5-6 (ART-L5C).

Run from the repo root:
    timeout 1500 python3 -m unittest tests.assets.test_level5_track_c -v
"""
import os
import struct
import unittest

from tests.assets.audition_check import alpha_stats, edge_diff, read_png

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
TRACK_DIR = os.path.join(ROOT, "assets", "level5", "track")
BUILD_DIR = os.path.join(TRACK_DIR, "_build_c")
BUILD_SCRIPT = os.path.join(BUILD_DIR, "build.py")
CONTACT_SHEET = os.path.join(BUILD_DIR, "contact_sheet.png")

SEGMENTS = (
    "s05_hive_forge",
    "s06_neural_spire",
)
LAYERS = ("sky", "far", "mid", "near")

EXPECTED_SIZES = {
    "s05_hive_forge": {
        "sky": (1920, 1080),
        "far": (960, 1080),
        "mid": (1728, 1080),
        "near": (2496, 1080),
    },
    "s06_neural_spire": {
        "sky": (1920, 1080),
        "far": (2400, 1080),
        "mid": (2688, 1080),
        "near": (2976, 1080),
    },
}

OVERLAP_ART_PX = 192
MAX_SKY_EDGE_DIFF = 2.0
BULLET_LANE_Y0 = 180
BULLET_LANE_Y1 = 900
MAX_BULLET_LANE_MEAN_VALUE = 0.70
MAX_SKY_NEIGHBOUR_JUMP = 0.15
MIN_SHEET_SIZE = (1280, 720)
MAX_SHEET_PIXELS = 4096 * 4096
CENTER_TOLERANCE = 0.22


def read_png_ihdr(path):
    """Return (width, height, bit_depth, color_type, interlace) from PNG IHDR."""
    with open(path, "rb") as f:
        header = f.read(33)
    if len(header) < 33 or header[:8] != b"\x89PNG\r\n\x1a\n" or header[12:16] != b"IHDR":
        raise ValueError("invalid PNG IHDR: " + path)
    w, h, depth, ctype, _comp, _filt, interlace = struct.unpack(">IIBBBBB", header[16:29])
    return w, h, depth, ctype, interlace


def bullet_lane_mean_value(rows, width):
    """Mean HSV value over visible pixels in the gameplay lane."""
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
    """Return normalized centre of the visible-pixel bounding box, or None."""
    min_x, max_x = width, -1
    min_y, max_y = len(rows), -1
    for y in range(0, len(rows), 4):
        row = rows[y]
        for x in range(0, width, 4):
            if row[x * 4 + 3] >= alpha_threshold:
                min_x = min(min_x, x)
                max_x = max(max_x, x)
                min_y = min(min_y, y)
                max_y = max(max_y, y)
    if max_x < min_x or max_y < min_y:
        return None
    return ((min_x + max_x) * 0.5 / width, (min_y + max_y) * 0.5 / len(rows))


class Level5TrackCTests(unittest.TestCase):
    """Contract checks for ART-L5C deliverables (Level 5 track segments 5-6)."""

    @classmethod
    def setUpClass(cls):
        cls.loaded = {}
        for seg in SEGMENTS:
            for layer in LAYERS:
                path = os.path.join(TRACK_DIR, seg, layer + ".png")
                if os.path.isfile(path):
                    cls.loaded[(seg, layer)] = (read_png_ihdr(path), read_png(path))

    def test_sizes_and_format(self):
        self.assertTrue(os.path.isfile(BUILD_SCRIPT), "missing " + BUILD_SCRIPT)
        with open(BUILD_SCRIPT, encoding="utf-8") as f:
            src = f.read()
        for token in ("neon_style", "STYLE", "BUILDERS", "LEVEL5_OUT"):
            self.assertIn(token, src, "build.py must reference " + token)

        self.assertTrue(os.path.isfile(CONTACT_SHEET), "missing " + CONTACT_SHEET)
        sw, sh, sdepth, sctype, sil = read_png_ihdr(CONTACT_SHEET)
        self.assertEqual((sdepth, sctype, sil), (8, 6, 0), "contact_sheet must be 8-bit non-interlaced RGBA")
        self.assertGreaterEqual(sw, MIN_SHEET_SIZE[0], "contact_sheet width")
        self.assertGreaterEqual(sh, MIN_SHEET_SIZE[1], "contact_sheet height")
        self.assertLessEqual(sw * sh, MAX_SHEET_PIXELS, "contact_sheet pixel area limit")

        sky_lane_means = []
        for seg in SEGMENTS:
            for layer in LAYERS:
                rel = "%s/%s.png" % (seg, layer)
                with self.subTest(asset=rel):
                    self.assertIn((seg, layer), self.loaded, "missing " + rel)
                    (iw, ih, depth, ctype, interlace), (rw, rh, rct, rows) = self.loaded[(seg, layer)]
                    self.assertEqual((iw, ih), EXPECTED_SIZES[seg][layer], rel + " exact pixel size")
                    self.assertEqual((rw, rh), EXPECTED_SIZES[seg][layer], rel + " decoded size")
                    self.assertEqual(depth, 8, rel + " must be 8-bit")
                    self.assertEqual(ctype, 6, rel + " must be RGBA (color type 6)")
                    self.assertEqual(rct, 6, rel + " decoded color type")
                    self.assertEqual(interlace, 0, rel + " must be non-interlaced")
                    self.assertIsNotNone(rows, rel + " rows failed to decode")

                    clear, solid = alpha_stats(rows, rw)
                    lane_val = bullet_lane_mean_value(rows, rw)
                    self.assertLess(
                        lane_val,
                        MAX_BULLET_LANE_MEAN_VALUE,
                        "%s bullet lane mean value %.3f exceeds %.2f" % (rel, lane_val, MAX_BULLET_LANE_MEAN_VALUE),
                    )

                    if layer == "sky":
                        self.assertEqual(clear, 0.0, rel + " sky must be opaque")
                        self.assertGreaterEqual(solid, 0.999, rel + " sky must be fully opaque")
                        diff = edge_diff(rows)
                        self.assertLess(
                            diff,
                            MAX_SKY_EDGE_DIFF,
                            "%s left/right edges do not wrap seamlessly (diff=%.2f)" % (rel, diff),
                        )
                        sky_lane_means.append(lane_val)
                    else:
                        self.assertGreater(clear, 0.15, rel + " must have transparent background")
                        self.assertGreater(solid, 0.03, rel + " subject looks empty")
                        self.assertLess(max(rows[0][3::4]), 16, rel + " top row must be transparent")
                        center = subject_center(rows, rw)
                        self.assertIsNotNone(center, rel + " has no visible subject")
                        cx, cy = center
                        self.assertAlmostEqual(
                            cx, 0.5, delta=CENTER_TOLERANCE,
                            msg="%s horizontal subject center %.3f off-center" % (rel, cx),
                        )
                        self.assertAlmostEqual(
                            cy, 0.5, delta=CENTER_TOLERANCE,
                            msg="%s vertical subject center %.3f off-center" % (rel, cy),
                        )

        for i in range(len(sky_lane_means) - 1):
            with self.subTest(sky_transition="%s->%s" % (SEGMENTS[i], SEGMENTS[i + 1])):
                jump = abs(sky_lane_means[i + 1] - sky_lane_means[i])
                self.assertLess(
                    jump,
                    MAX_SKY_NEIGHBOUR_JUMP,
                    "sky brightness jump too large between %s and %s (%.3f)" % (SEGMENTS[i], SEGMENTS[i + 1], jump),
                )

    def test_keys_resolve(self):
        # LVL-5 references these exact segment directory names and layer keys.
        for seg in SEGMENTS:
            for layer in LAYERS:
                res_path = "res://assets/level5/track/%s/%s.png" % (seg, layer)
                fs_path = os.path.join(ROOT, res_path.replace("res://", "", 1))
                with self.subTest(key=res_path):
                    self.assertTrue(os.path.isfile(fs_path), "unresolved track art key: " + res_path)
                    w, h, depth, ctype, interlace = read_png_ihdr(fs_path)
                    self.assertEqual((w, h), EXPECTED_SIZES[seg][layer], res_path + " size")
                    self.assertEqual((depth, ctype, interlace), (8, 6, 0), res_path + " RGBA8")

        # Consecutive strip chunks share pixel-identical 192 art px overlap.
        overlap_bytes = OVERLAP_ART_PX * 4
        for layer in ("far", "mid", "near"):
            left_seg, right_seg = SEGMENTS
            with self.subTest(seam="%s:%s->%s" % (layer, left_seg, right_seg)):
                _, (lw, lh, _lct, left_rows) = self.loaded[(left_seg, layer)]
                _, (_rw, rh, _rct, right_rows) = self.loaded[(right_seg, layer)]
                self.assertEqual(lh, rh)
                left_offset = (lw - OVERLAP_ART_PX) * 4
                mismatched = sum(
                    1 for y in range(lh)
                    if left_rows[y][left_offset:] != right_rows[y][:overlap_bytes]
                )
                self.assertEqual(
                    mismatched,
                    0,
                    "%s seam %s->%s has %d mismatched rows across %dpx overlap" % (
                        layer, left_seg, right_seg, mismatched, OVERLAP_ART_PX),
                )


def sizes_and_format():
    """Alias entry point for AC-001."""
    suite = unittest.TestSuite([Level5TrackCTests("test_sizes_and_format")])
    result = unittest.TestResult()
    suite.run(result)
    if not result.wasSuccessful():
        details = "\n".join(tb for _case, tb in result.failures + result.errors)
        raise AssertionError(details)


def keys_resolve():
    """Alias entry point for AC-002."""
    suite = unittest.TestSuite([Level5TrackCTests("test_keys_resolve")])
    result = unittest.TestResult()
    suite.run(result)
    if not result.wasSuccessful():
        details = "\n".join(tb for _case, tb in result.failures + result.errors)
        raise AssertionError(details)


if __name__ == "__main__":
    unittest.main()
