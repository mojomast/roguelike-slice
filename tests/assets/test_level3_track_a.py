"""Acceptance tests for Level 3 (BLOOD) track parallax layers, segments 1-3 (ART-L3A).

Run from the repository root:
    timeout 1500 python3 -m unittest tests.assets.test_level3_track_a -v
"""
import os
import struct
import unittest

from tests.assets.audition_check import alpha_stats, edge_diff, read_png

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
TRACK_DIR = os.path.join(ROOT, "assets", "level3", "track")
BUILD_DIR = os.path.join(TRACK_DIR, "_build_a")
BUILD_SCRIPT = os.path.join(BUILD_DIR, "build.py")
CONTACT_SHEET = os.path.join(BUILD_DIR, "contact_sheet.png")

SEGMENTS = (
    "s01_vein_gate",
    "s02_artery_tunnel",
    "s03_heart_chamber",
)

LAYERS = ("sky", "far", "mid", "near")

EXPECTED_SIZES = {
    "sky": (1920, 1080),
    "far": (960, 1080),
    "mid": (1728, 1080),
    "near": (2496, 1080),
}

OVERLAP_ART_PX = 192
CENTER_TOLERANCE = 0.15
MAX_SKY_EDGE_DIFF = 6.0
MAX_SKY_LANE_MEAN_VAL = 0.70
MAX_SKY_NEIGHBOUR_JUMP = 0.15
LANE_Y_TOP = 180
LANE_Y_BOT = 900
LANE_MAX_VAL_U8 = 180
MIN_SHEET_SIZE = (1280, 720)
MAX_SHEET_PIXELS = 4096 * 4096


def read_png_ihdr(path):
    """Return (width, height, bit_depth, color_type, interlace) from PNG IHDR."""
    with open(path, "rb") as f:
        header = f.read(33)
    if len(header) < 33 or header[:8] != b"\x89PNG\r\n\x1a\n" or header[12:16] != b"IHDR":
        raise ValueError("invalid PNG IHDR: " + path)
    w, h, depth, ctype, _comp, _filt, interlace = struct.unpack(">IIBBBBB", header[16:29])
    return w, h, depth, ctype, interlace


def subject_center(rows, w, h, alpha_threshold=16, step=2):
    """Return normalized (cx, cy) of the non-transparent bounding box."""
    min_x, max_x = w, -1
    min_y, max_y = h, -1
    for y in range(0, h, step):
        row = rows[y]
        for x in range(0, w, step):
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


def bullet_lane_mean_value(rows, width):
    """Mean HSV Value (max(R, G, B) / 255) sampled across the combat lane."""
    total = 0.0
    count = 0
    for y in range(LANE_Y_TOP, min(LANE_Y_BOT, len(rows)), 4):
        row = rows[y]
        for off in range(0, width * 4, 16):
            total += max(row[off], row[off + 1], row[off + 2]) / 255.0
            count += 1
    return total / max(1, count)


class Level3TrackATests(unittest.TestCase):
    """Contract checks for ART-L3A Blood level parallax segments 1-3."""

    @classmethod
    def setUpClass(cls):
        cls._images = {}
        for seg in SEGMENTS:
            for layer in LAYERS:
                rel = f"{seg}/{layer}.png"
                path = os.path.join(TRACK_DIR, seg, layer + ".png")
                if os.path.isfile(path):
                    cls._images[rel] = (read_png_ihdr(path), read_png(path))

    def test_sizes_and_format(self):
        # Build script and contact sheet exist and meet conventions
        self.assertTrue(os.path.isfile(BUILD_SCRIPT), "missing " + BUILD_SCRIPT)
        with open(BUILD_SCRIPT, encoding="utf-8") as f:
            src = f.read()
        for token in ("neon_style", "STYLE", "BUILDERS", "LEVEL3_OUT"):
            self.assertIn(token, src, "build.py must reference " + token)

        self.assertTrue(os.path.isfile(CONTACT_SHEET), "missing " + CONTACT_SHEET)
        sw, sh, sdepth, sctype, sinterlace = read_png_ihdr(CONTACT_SHEET)
        self.assertEqual((sdepth, sctype, sinterlace), (8, 6, 0), "contact_sheet must be 8-bit RGBA")
        self.assertGreaterEqual(sw, MIN_SHEET_SIZE[0], "contact_sheet width")
        self.assertGreaterEqual(sh, MIN_SHEET_SIZE[1], "contact_sheet height")
        self.assertLessEqual(sw * sh, MAX_SHEET_PIXELS, "contact_sheet max area")

        sky_lane_means = []
        for seg in SEGMENTS:
            for layer in LAYERS:
                rel = f"{seg}/{layer}.png"
                with self.subTest(asset=rel):
                    self.assertIn(rel, self._images, "missing " + rel)
                    (iw, ih, depth, ctype, interlace), (w, h, rctype, rows) = self._images[rel]
                    self.assertEqual((iw, ih), EXPECTED_SIZES[layer], rel + " exact pixel size")
                    self.assertEqual((w, h), EXPECTED_SIZES[layer], rel + " decoded size")
                    self.assertEqual(depth, 8, rel + " must be 8-bit PNG")
                    self.assertEqual(ctype, 6, rel + " must be RGBA (color type 6)")
                    self.assertEqual(rctype, 6, rel + " decoded RGBA")
                    self.assertEqual(interlace, 0, rel + " must be non-interlaced")
                    self.assertIsNotNone(rows, rel + " failed to decode")

                    clear, solid = alpha_stats(rows, w)
                    if layer == "sky":
                        self.assertEqual(clear, 0.0, rel + " sky must be opaque")
                        self.assertGreaterEqual(solid, 0.999, rel + " sky must be fully opaque")
                        ed = edge_diff(rows)
                        self.assertLess(ed, MAX_SKY_EDGE_DIFF, f"{rel} edge_diff {ed:.2f} too high")
                        lane_mean = bullet_lane_mean_value(rows, w)
                        self.assertLess(
                            lane_mean,
                            MAX_SKY_LANE_MEAN_VAL,
                            f"{rel} bullet lane mean {lane_mean:.3f} too bright",
                        )
                        sky_lane_means.append(lane_mean)
                    else:
                        self.assertGreater(clear, 0.15, rel + " must have transparent background")
                        self.assertGreater(solid, 0.05, rel + " looks empty")
                        center = subject_center(rows, w, h)
                        self.assertIsNotNone(center, rel + " has no visible subject")
                        cx, cy = center
                        self.assertAlmostEqual(
                            cx, 0.5, delta=CENTER_TOLERANCE,
                            msg=f"{rel} subject horizontally off-center ({cx:.3f})",
                        )
                        self.assertAlmostEqual(
                            cy, 0.5, delta=CENTER_TOLERANCE,
                            msg=f"{rel} subject vertically off-center ({cy:.3f})",
                        )
                        if layer in ("far", "mid"):
                            max_lane_val = 0
                            for y in range(LANE_Y_TOP, LANE_Y_BOT, 2):
                                row = rows[y]
                                for i in range(0, len(row), 4):
                                    if row[i + 3] > 16:
                                        v = max(row[i], row[i + 1], row[i + 2])
                                        if v > max_lane_val:
                                            max_lane_val = v
                            self.assertLessEqual(
                                max_lane_val,
                                LANE_MAX_VAL_U8,
                                f"{rel} bullet lane max value {max_lane_val} exceeds {LANE_MAX_VAL_U8}",
                            )

        # Sky brightness continuity across consecutive segments
        for i in range(len(SEGMENTS) - 1):
            jump = abs(sky_lane_means[i + 1] - sky_lane_means[i])
            self.assertLess(
                jump,
                MAX_SKY_NEIGHBOUR_JUMP,
                f"sky brightness jump {SEGMENTS[i]}->{SEGMENTS[i + 1]} too large ({jump:.3f})",
            )

        # Exact 192px edge continuity for far, mid, near across consecutive segments
        overlap_bytes = OVERLAP_ART_PX * 4
        for layer in ("far", "mid", "near"):
            for i in range(len(SEGMENTS) - 1):
                left_rel = f"{SEGMENTS[i]}/{layer}.png"
                right_rel = f"{SEGMENTS[i + 1]}/{layer}.png"
                with self.subTest(seam=f"{left_rel}->{right_rel}"):
                    _, (lw, lh, _, lrows) = self._images[left_rel]
                    _, (_rw, rh, _, rrows) = self._images[right_rel]
                    self.assertEqual(lh, rh)
                    left_offset = (lw - OVERLAP_ART_PX) * 4
                    mismatched = sum(
                        1 for y in range(lh)
                        if lrows[y][left_offset:] != rrows[y][:overlap_bytes]
                    )
                    self.assertEqual(
                        mismatched,
                        0,
                        f"{layer} seam {SEGMENTS[i]}->{SEGMENTS[i + 1]} has {mismatched} mismatched rows",
                    )

    def test_keys_resolve(self):
        # Verify LevelTrackDef art_path resolution: res://assets/level3/track/<seg>/<layer>.png
        for seg in SEGMENTS:
            for layer in LAYERS:
                res_path = f"res://assets/level3/track/{seg}/{layer}.png"
                fs_path = os.path.join(ROOT, res_path.replace("res://", "", 1))
                with self.subTest(key=res_path):
                    self.assertTrue(os.path.isfile(fs_path), "unresolved track art key: " + res_path)
                    w, h, depth, ctype, interlace = read_png_ihdr(fs_path)
                    self.assertEqual((w, h), EXPECTED_SIZES[layer], res_path + " size")
                    self.assertEqual((depth, ctype, interlace), (8, 6, 0), res_path + " RGBA8")


def sizes_and_format():
    """Alias entry point for AC-001."""
    suite = unittest.TestSuite([Level3TrackATests("test_sizes_and_format")])
    result = unittest.TestResult()
    suite.run(result)
    if not result.wasSuccessful():
        details = "\n".join(tb for _, tb in result.failures + result.errors)
        raise AssertionError(details)


def keys_resolve():
    """Alias entry point for AC-002."""
    suite = unittest.TestSuite([Level3TrackATests("test_keys_resolve")])
    result = unittest.TestResult()
    suite.run(result)
    if not result.wasSuccessful():
        details = "\n".join(tb for _, tb in result.failures + result.errors)
        raise AssertionError(details)


if __name__ == "__main__":
    unittest.main()
