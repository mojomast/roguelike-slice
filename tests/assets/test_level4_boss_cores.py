"""Acceptance tests for Level 4 Cel Shock boss weak-point CORE sprites (ART-BOS-L4CORE, stdlib only).

Run from the repo root:
    timeout 1500 python3 -m unittest tests.assets.test_level4_boss_cores -v
"""
import os
import struct
import unittest

from tests.assets.audition_check import alpha_stats, read_png

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
L4_DIR = os.path.join(ROOT, "assets", "level4")
L1_EXTRAS_DIR = os.path.join(ROOT, "assets", "level1", "extras")

FRAME_WIDTH = 53
FRAME_HEIGHT = 53
FRAME_COUNT = 6
EXPECTED_STRIP_SIZE = (FRAME_WIDTH * FRAME_COUNT, FRAME_HEIGHT)
EXPECTED_CONTACT_SIZE = (1180, 736)

CONTACT_MIN_SIZE = (640, 320)
CONTACT_MAX_AREA = 4096 * 4096

CORE_KEYS = (
    "boss_windup_giant_core",
    "boss_ink_tyrant_core",
)

SPRITE_SPECS = tuple(
    (
        f"{folder_label}/{key}.png",
        os.path.join(base_dir, key + ".png"),
        EXPECTED_STRIP_SIZE,
    )
    for key in CORE_KEYS
    for folder_label, base_dir in (("level4", L4_DIR), ("level1/extras", L1_EXTRAS_DIR))
)

CONTACT_PATH = os.path.join(L4_DIR, "boss_cores_contact.png")
BUILD_SCRIPT_PATH = os.path.join(L4_DIR, "build_boss_cores.py")

SUBJECT_ALPHA_MIN = 32
CENTER_TOLERANCE = 0.15
BRIGHT_LUMA_MIN = 220


def _read_png_ihdr(path):
    """Return (width, height, bit_depth, color_type) from a PNG IHDR chunk."""
    with open(path, "rb") as f:
        header = f.read(33)
    if header[:8] != b"\x89PNG\r\n\x1a\n" or header[12:16] != b"IHDR":
        raise ValueError("invalid PNG header: " + path)
    w, h, depth, ctype, _, _, _ = struct.unpack(">IIBBBBB", header[16:29])
    return w, h, depth, ctype


def _frame_metrics(rows, frame_idx):
    """Return (center_xy, solid_px, bright_px, corner_alphas) for one 53x53 strip frame."""
    x0 = frame_idx * FRAME_WIDTH
    min_x, max_x = FRAME_WIDTH, -1
    min_y, max_y = FRAME_HEIGHT, -1
    solid_px = 0
    bright_px = 0
    corners = (
        rows[0][x0 * 4 + 3],
        rows[0][(x0 + FRAME_WIDTH - 1) * 4 + 3],
        rows[FRAME_HEIGHT - 1][x0 * 4 + 3],
        rows[FRAME_HEIGHT - 1][(x0 + FRAME_WIDTH - 1) * 4 + 3],
    )
    for y in range(FRAME_HEIGHT):
        row = rows[y]
        for x in range(FRAME_WIDTH):
            px = (x0 + x) * 4
            r, g, b, a = row[px], row[px + 1], row[px + 2], row[px + 3]
            if a >= SUBJECT_ALPHA_MIN:
                solid_px += 1
                if x < min_x:
                    min_x = x
                if x > max_x:
                    max_x = x
                if y < min_y:
                    min_y = y
                if y > max_y:
                    max_y = y
                luma = 0.2126 * r + 0.7152 * g + 0.0722 * b
                if luma >= BRIGHT_LUMA_MIN:
                    bright_px += 1
    if max_x < min_x or max_y < min_y:
        center = None
    else:
        center = (
            (min_x + max_x) * 0.5 / float(FRAME_WIDTH),
            (min_y + max_y) * 0.5 / float(FRAME_HEIGHT),
        )
    return center, solid_px, bright_px, corners


class Level4BossCoresArt(unittest.TestCase):
    """Acceptance checks for ART-BOS-L4CORE (Level 4 boss weak-point cores)."""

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
        # Verify procedural build script exists and imports shared helpers.
        self.assertTrue(
            os.path.isfile(BUILD_SCRIPT_PATH),
            "missing assets/level4/build_boss_cores.py",
        )
        with open(BUILD_SCRIPT_PATH, encoding="utf-8") as f:
            src = f.read()
        self.assertIn("neon_style", src, "build_boss_cores.py must import neon_style")
        self.assertIn(
            "extras_build",
            src,
            "build_boss_cores.py must import level1/extras image helpers",
        )

        # Verify all 4 core strip PNGs (level4 + level1/extras for both bosses).
        for label, path, expected_size in SPRITE_SPECS:
            with self.subTest(asset=label):
                w, h, rows = self._check_rgba8(path, label)
                self.assertEqual((w, h), expected_size, label + " exact pixel size (318x53)")
                clear, solid = alpha_stats(rows, w)
                self.assertGreater(clear, 0.05, label + " needs a transparent background")
                self.assertGreater(solid, 0.02, label + " looks empty")

                frame_solids = []
                frame_brights = []
                for frame_idx in range(FRAME_COUNT):
                    center, solid_px, bright_px, corners = _frame_metrics(rows, frame_idx)
                    for corner_alpha in corners:
                        self.assertLess(
                            corner_alpha,
                            16,
                            f"{label} frame {frame_idx} corners must be transparent",
                        )
                    self.assertGreater(
                        solid_px,
                        50,
                        f"{label} frame {frame_idx} looks empty",
                    )
                    self.assertGreater(
                        bright_px,
                        20,
                        f"{label} frame {frame_idx} must have bright glowing pixels",
                    )
                    self.assertIsNotNone(center, f"{label} frame {frame_idx} has no visible subject")
                    cx, cy = center
                    self.assertAlmostEqual(
                        cx,
                        0.5,
                        delta=CENTER_TOLERANCE,
                        msg=f"{label} frame {frame_idx} not centred horizontally (cx={cx:.3f})",
                    )
                    self.assertAlmostEqual(
                        cy,
                        0.5,
                        delta=CENTER_TOLERANCE,
                        msg=f"{label} frame {frame_idx} not centred vertically (cy={cy:.3f})",
                    )
                    frame_solids.append(solid_px)
                    frame_brights.append(bright_px)

                # Verify smooth pulse animation across the 6 frames.
                self.assertGreater(
                    max(frame_solids) - min(frame_solids),
                    40,
                    f"{label} should pulse in size across the 6 frames",
                )
                self.assertGreater(
                    max(frame_brights) - min(frame_brights),
                    40,
                    f"{label} should pulse in brightness across the 6 frames",
                )

        # Verify level4 and level1/extras hold the exact same bytes for each boss core.
        raw_by_key = {}
        for key in CORE_KEYS:
            l4_file = os.path.join(L4_DIR, key + ".png")
            l1_file = os.path.join(L1_EXTRAS_DIR, key + ".png")
            with open(l4_file, "rb") as f_l4, open(l1_file, "rb") as f_l1:
                l4_bytes = f_l4.read()
                l1_bytes = f_l1.read()
            self.assertEqual(
                l4_bytes,
                l1_bytes,
                f"assets/level4/{key}.png and assets/level1/extras/{key}.png must match",
            )
            raw_by_key[key] = l4_bytes

        # Verify the two boss cores are distinct designs.
        self.assertNotEqual(
            raw_by_key[CORE_KEYS[0]],
            raw_by_key[CORE_KEYS[1]],
            "windup giant and ink tyrant cores should be distinct sprites",
        )

        # Verify 1x/3x contact sheet over matching boss crops.
        sw, sh, srows = self._check_rgba8(CONTACT_PATH, "level4/boss_cores_contact.png")
        self.assertEqual((sw, sh), EXPECTED_CONTACT_SIZE, "boss_cores_contact exact pixel size")
        self.assertGreaterEqual(sw, CONTACT_MIN_SIZE[0], "boss_cores_contact width too small")
        self.assertGreaterEqual(sh, CONTACT_MIN_SIZE[1], "boss_cores_contact height too small")
        self.assertLessEqual(sw * sh, CONTACT_MAX_AREA, "boss_cores_contact area too large")
        _, solid = alpha_stats(srows, sw)
        self.assertGreater(solid, 0.5, "boss_cores_contact looks empty")


def sizes_and_format():
    """Alias entry point for AC-001."""
    suite = unittest.TestSuite([Level4BossCoresArt("test_sizes_and_format")])
    result = unittest.TestResult()
    suite.run(result)
    if not result.wasSuccessful():
        details = "\n".join(tb for _, tb in result.failures + result.errors)
        raise AssertionError(details)


if __name__ == "__main__":
    unittest.main()
