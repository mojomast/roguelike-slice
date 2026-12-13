"""Acceptance tests for Level 5 boss weak-point CORE sprites (ART-BOS-L5CORE, stdlib only).

Checks:
  - assets/level5/boss_hive_guardian_core.png (318x53, 6 frames of 53x53)
  - assets/level5/boss_forge_core_core.png (318x53, 6 frames of 53x53)
  - assets/level1/extras/boss_hive_guardian_core.png (identical copy)
  - assets/level1/extras/boss_forge_core_core.png (identical copy)
  - assets/level5/boss_cores_contact.png (1248x720, RGBA 8-bit)
  - assets/level5/build_boss_cores.py (procedural Blender script importing shared helpers)

Run from the repo root:
    timeout 1500 python3 -m unittest tests.assets.test_level5_boss_cores -v
"""
import os
import struct
import unittest

from tests.assets.audition_check import alpha_stats, read_png

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
L5_DIR = os.path.join(ROOT, "assets", "level5")
L1_EXTRAS_DIR = os.path.join(ROOT, "assets", "level1", "extras")

FRAME_SIZE = 53
FRAME_COUNT = 6
EXPECTED_STRIP_SIZE = (FRAME_SIZE * FRAME_COUNT, FRAME_SIZE)
EXPECTED_CONTACT_SIZE = (1248, 720)

CONTACT_MIN_SIZE = (640, 320)
CONTACT_MAX_AREA = 4096 * 4096

CORE_KEYS = (
    "boss_hive_guardian_core",
    "boss_forge_core_core",
)

CONTACT_PATH = os.path.join(L5_DIR, "boss_cores_contact.png")
BUILD_SCRIPT_PATH = os.path.join(L5_DIR, "build_boss_cores.py")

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


def _slice_frame_rows(rows, frame_index, frame_width):
    """Extract one horizontal frame slice from decoded RGBA scanlines."""
    start = frame_index * frame_width * 4
    end = start + frame_width * 4
    return [row[start:end] for row in rows]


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


def _frame_luminance_stats(rows, w):
    """Return (mean_lum, max_lum) over visible pixels in a single frame."""
    lum_sum = 0.0
    vis = 0
    max_lum = 0.0
    for row in rows:
        for x in range(w):
            off = x * 4
            if row[off + 3] >= SUBJECT_ALPHA_MIN:
                r, g, b = row[off], row[off + 1], row[off + 2]
                lum = (0.2126 * r + 0.7152 * g + 0.0722 * b) / 255.0
                lum_sum += lum
                vis += 1
                if lum > max_lum:
                    max_lum = lum
    mean_lum = lum_sum / float(vis) if vis > 0 else 0.0
    return mean_lum, max_lum


class Level5BossCoresArt(unittest.TestCase):
    """Acceptance checks for ART-BOS-L5CORE deliverables."""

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
        # 1. Verify procedural build script exists and imports shared helpers.
        self.assertTrue(
            os.path.isfile(BUILD_SCRIPT_PATH),
            "missing assets/level5/build_boss_cores.py",
        )
        with open(BUILD_SCRIPT_PATH, encoding="utf-8") as f:
            src = f.read()
        self.assertIn("neon_style", src, "build_boss_cores.py must import neon_style")
        self.assertIn(
            "build_boss_b29",
            src,
            "build_boss_cores.py must import build_boss_b29 helpers",
        )

        # 2. Verify both core pulse strips in assets/level5/ and assets/level1/extras/.
        for key in CORE_KEYS:
            l5_path = os.path.join(L5_DIR, key + ".png")
            l1_path = os.path.join(L1_EXTRAS_DIR, key + ".png")

            for label, path in (
                (f"level5/{key}.png", l5_path),
                (f"level1/extras/{key}.png", l1_path),
            ):
                with self.subTest(asset=label):
                    w, h, rows = self._check_rgba8(path, label)
                    self.assertEqual(
                        (w, h),
                        EXPECTED_STRIP_SIZE,
                        f"{label} must be {EXPECTED_STRIP_SIZE[0]}x{EXPECTED_STRIP_SIZE[1]} (6x {FRAME_SIZE}x{FRAME_SIZE})",
                    )
                    frame_means = []
                    for f_idx in range(FRAME_COUNT):
                        frows = _slice_frame_rows(rows, f_idx, FRAME_SIZE)
                        flabel = f"{label}[frame {f_idx}]"
                        clear, solid = alpha_stats(frows, FRAME_SIZE)
                        self.assertGreater(
                            clear, 0.05, flabel + " needs a transparent background"
                        )
                        self.assertGreater(solid, 0.02, flabel + " looks empty")
                        corners = (
                            frows[0][3],
                            frows[0][-1],
                            frows[-1][3],
                            frows[-1][-1],
                        )
                        for corner_alpha in corners:
                            self.assertLess(
                                corner_alpha,
                                16,
                                flabel + " corners must be transparent",
                            )
                        center = _subject_bbox_center(frows, FRAME_SIZE, FRAME_SIZE)
                        self.assertIsNotNone(center, flabel + " has no visible subject")
                        cx, cy = center
                        self.assertAlmostEqual(
                            cx,
                            0.5,
                            delta=CENTER_TOLERANCE,
                            msg=f"{flabel} subject not centred horizontally (cx={cx:.3f})",
                        )
                        self.assertAlmostEqual(
                            cy,
                            0.5,
                            delta=CENTER_TOLERANCE,
                            msg=f"{flabel} subject not centred vertically (cy={cy:.3f})",
                        )
                        mean_lum, max_lum = _frame_luminance_stats(frows, FRAME_SIZE)
                        self.assertGreaterEqual(
                            max_lum,
                            0.90,
                            f"{flabel} plasma core must be intensely bright (max_lum={max_lum:.3f})",
                        )
                        frame_means.append(mean_lum)

                    # Verify smooth pulse across the 6 frames (peak at frame 3 > trough at frame 0).
                    self.assertGreater(
                        frame_means[3],
                        frame_means[0] + 0.02,
                        f"{label} must visibly pulse brighter from frame 0 to peak frame 3",
                    )

            # Verify level5 and level1/extras hold the exact same PNG bytes.
            with open(l5_path, "rb") as f_l5, open(l1_path, "rb") as f_l1:
                self.assertEqual(
                    f_l5.read(),
                    f_l1.read(),
                    f"assets/level5/{key}.png and assets/level1/extras/{key}.png must match",
                )

        # 3. Verify contact sheet (1x and 3x over matching boss crops).
        sw, sh, srows = self._check_rgba8(CONTACT_PATH, "level5/boss_cores_contact.png")
        self.assertEqual(
            (sw, sh), EXPECTED_CONTACT_SIZE, "boss_cores_contact exact pixel size"
        )
        self.assertGreaterEqual(
            sw, CONTACT_MIN_SIZE[0], "boss_cores_contact width too small"
        )
        self.assertGreaterEqual(
            sh, CONTACT_MIN_SIZE[1], "boss_cores_contact height too small"
        )
        self.assertLessEqual(
            sw * sh, CONTACT_MAX_AREA, "boss_cores_contact area too large"
        )
        _, solid = alpha_stats(srows, sw)
        self.assertGreater(solid, 0.5, "boss_cores_contact looks empty")


def sizes_and_format():
    """Alias entry point for AC-001."""
    suite = unittest.TestSuite([Level5BossCoresArt("test_sizes_and_format")])
    result = unittest.TestResult()
    suite.run(result)
    if not result.wasSuccessful():
        details = "\n".join(tb for _, tb in result.failures + result.errors)
        raise AssertionError(details)


if __name__ == "__main__":
    unittest.main()
