"""Acceptance tests for Level 4 (CEL SHOCK) track parallax layers, segments 5-6 (ART-L4C).

Run from the repository root:
    timeout 1500 python3 -m unittest tests.assets.test_level4_track_c -v
"""
import os
import struct
import unittest

from tests.assets.audition_check import alpha_stats, edge_diff, read_png

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
TRACK_DIR = os.path.join(ROOT, "assets", "level4", "track")
BUILD_DIR = os.path.join(TRACK_DIR, "_build_c")
BUILD_SCRIPT = os.path.join(BUILD_DIR, "build.py")
CONTACT_SHEET = os.path.join(BUILD_DIR, "contact_sheet.png")

SEGMENTS = (
    "s05_balloon_sky",
    "s06_paint_factory",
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
BULLET_LANE_Y0 = 180   # 120 logical * 1.5
BULLET_LANE_Y1 = 900   # 600 logical * 1.5
MAX_BULLET_LANE_MEAN_VALUE = 0.70
MAX_SKY_NEIGHBOUR_JUMP = 0.15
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


def subject_center(rows, width, height, alpha_threshold=16, step=4):
    """Return normalized (cx, cy) of the non-transparent bounding box."""
    min_x, max_x = width, -1
    min_y, max_y = height, -1
    for y in range(0, height, step):
        row = rows[y]
        for x in range(0, width, step):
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
    return ((min_x + max_x) * 0.5 / width, (min_y + max_y) * 0.5 / height)


class Level4TrackCTests(unittest.TestCase):
    """Contract checks for ART-L4C deliverables (Level 4 Cel Shock segments 5-6)."""

    @classmethod
    def setUpClass(cls):
        cls.loaded = {}
        for seg in SEGMENTS:
            for layer in LAYERS:
                path = os.path.join(TRACK_DIR, seg, layer + ".png")
                if os.path.isfile(path):
                    cls.loaded[(seg, layer)] = (read_png_ihdr(path), read_png(path))

    def test_sizes_and_format(self):
        # Build script and contact sheet conventions
        self.assertTrue(os.path.isfile(BUILD_SCRIPT), "missing " + BUILD_SCRIPT)
        with open(BUILD_SCRIPT, encoding="utf-8") as f:
            src = f.read()
        for token in ("neon_style", "STYLE", "BUILDERS", "LEVEL4_OUT"):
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
                rel = f"{seg}/{layer}.png"
                with self.subTest(asset=rel):
                    self.assertIn((seg, layer), self.loaded, "missing " + rel)
                    (iw, ih, depth, ctype, interlace), (rw, rh, rct, rows) = self.loaded[(seg, layer)]
                    self.assertEqual((iw, ih), EXPECTED_SIZES[layer], rel + " exact pixel size")
                    self.assertEqual((rw, rh), EXPECTED_SIZES[layer], rel + " decoded size")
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
                        f"{rel} bullet lane mean value {lane_val:.3f} exceeds {MAX_BULLET_LANE_MEAN_VALUE}",
                    )

                    if layer == "sky":
                        self.assertEqual(clear, 0.0, rel + " sky must be opaque")
                        self.assertGreaterEqual(solid, 0.999, rel + " sky must be fully opaque")
                        diff = edge_diff(rows)
                        self.assertLess(
                            diff,
                            MAX_SKY_EDGE_DIFF,
                            f"{rel} left/right edges do not wrap seamlessly (diff={diff:.2f})",
                        )
                        sky_lane_means.append(lane_val)
                    else:
                        self.assertGreater(clear, 0.15, rel + " must have transparent background")
                        self.assertGreater(solid, 0.05, rel + " subject looks empty")
                        self.assertLess(max(rows[0][3::4]), 16, rel + " top row must be transparent")
                        center = subject_center(rows, rw, rh)
                        self.assertIsNotNone(center, rel + " has no visible subject")
                        cx, cy = center
                        self.assertAlmostEqual(
                            cx, 0.5, delta=CENTER_TOLERANCE,
                            msg=f"{rel} horizontal subject center {cx:.3f} off-center",
                        )
                        self.assertAlmostEqual(
                            cy, 0.5, delta=CENTER_TOLERANCE,
                            msg=f"{rel} vertical subject center {cy:.3f} off-center",
                        )

        for i in range(len(sky_lane_means) - 1):
            with self.subTest(sky_transition=f"{SEGMENTS[i]}->{SEGMENTS[i + 1]}"):
                jump = abs(sky_lane_means[i + 1] - sky_lane_means[i])
                self.assertLess(
                    jump,
                    MAX_SKY_NEIGHBOUR_JUMP,
                    f"sky brightness jump too large between {SEGMENTS[i]} and {SEGMENTS[i + 1]} ({jump:.3f})",
                )

    def test_keys_resolve(self):
        # Every (segment, layer) key resolves under res://assets/level4/track/<segment>/<layer>.png
        for seg in SEGMENTS:
            for layer in LAYERS:
                res_path = f"res://assets/level4/track/{seg}/{layer}.png"
                fs_path = os.path.join(ROOT, res_path.replace("res://", "", 1))
                with self.subTest(key=res_path):
                    self.assertTrue(os.path.isfile(fs_path), "unresolved track key: " + res_path)
                    self.assertIn((seg, layer), self.loaded)
                    w, h, depth, ctype, interlace = read_png_ihdr(fs_path)
                    self.assertEqual((w, h), EXPECTED_SIZES[layer], res_path + " size")
                    self.assertEqual((depth, ctype, interlace), (8, 6, 0), res_path + " RGBA8")

        # Consecutive STRIP segments share pixel-identical 192 art px overlap
        overlap_bytes = OVERLAP_ART_PX * 4
        for layer in ("far", "mid", "near"):
            for i in range(len(SEGMENTS) - 1):
                left_seg = SEGMENTS[i]
                right_seg = SEGMENTS[i + 1]
                with self.subTest(seam=f"{layer}:{left_seg}->{right_seg}"):
                    _, (lw, lh, _, left_rows) = self.loaded[(left_seg, layer)]
                    _, (_rw, rh, _, right_rows) = self.loaded[(right_seg, layer)]
                    self.assertEqual(lh, rh)
                    left_offset = (lw - OVERLAP_ART_PX) * 4
                    mismatched = sum(
                        1 for y in range(lh)
                        if left_rows[y][left_offset:] != right_rows[y][:overlap_bytes]
                    )
                    self.assertEqual(
                        mismatched,
                        0,
                        f"{layer} seam {left_seg}->{right_seg} has {mismatched} mismatched rows across {OVERLAP_ART_PX}px overlap",
                    )


def sizes_and_format():
    """Alias entry point for AC-001."""
    suite = unittest.TestSuite([Level4TrackCTests("test_sizes_and_format")])
    result = unittest.TestResult()
    suite.run(result)
    if not result.wasSuccessful():
        details = "\n".join(tb for _, tb in result.failures + result.errors)
        raise AssertionError(details)


def keys_resolve():
    """Alias entry point for AC-002."""
    suite = unittest.TestSuite([Level4TrackCTests("test_keys_resolve")])
    result = unittest.TestResult()
    suite.run(result)
    if not result.wasSuccessful():
        details = "\n".join(tb for _, tb in result.failures + result.errors)
        raise AssertionError(details)


if __name__ == "__main__":
    unittest.main()
