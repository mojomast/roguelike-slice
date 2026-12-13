"""Acceptance tests for ART-BOS-L12CORE boss weak-point core strips (stdlib only).

Run from the repo root:
    timeout 1500 python3 -m unittest tests.assets.test_boss_cores_ore -v
"""
import os
import struct
import unittest

from tests.assets.audition_check import alpha_stats, read_png

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
L1_EXTRAS_DIR = os.path.join(ROOT, "assets", "level1", "extras")
L2_DIR = os.path.join(ROOT, "assets", "level2")

FRAME_WIDTH = 53
FRAME_HEIGHT = 53
FRAME_COUNT = 6
EXPECTED_STRIP_SIZE = (FRAME_WIDTH * FRAME_COUNT, FRAME_HEIGHT)
EXPECTED_CONTACT_SIZE = (1248, 1120)

CORE_KEYS = (
    "boss_gatekeeper_core",
    "boss_dreadnought_core",
    "boss_seraph_engine_core",
    "boss_hive_mother_core",
)

BUILD_SCRIPT_PATH = os.path.join(L2_DIR, "build_boss_cores_ore.py")
CONTACT_PATH = os.path.join(L2_DIR, "boss_cores_ore_contact.png")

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


def _slice_frame_rows(rows, frame_idx):
    start = frame_idx * FRAME_WIDTH * 4
    end = (frame_idx + 1) * FRAME_WIDTH * 4
    return [row[start:end] for row in rows]


def _frame_metrics(frows):
    """Return (center_xy, solid_px, bright_px, corner_alphas, mean_luma)."""
    min_x, max_x = FRAME_WIDTH, -1
    min_y, max_y = FRAME_HEIGHT, -1
    solid_px = 0
    bright_px = 0
    lum_sum = 0.0
    corners = (
        frows[0][3],
        frows[0][(FRAME_WIDTH - 1) * 4 + 3],
        frows[FRAME_HEIGHT - 1][3],
        frows[FRAME_HEIGHT - 1][(FRAME_WIDTH - 1) * 4 + 3],
    )
    for y in range(FRAME_HEIGHT):
        row = frows[y]
        for x in range(FRAME_WIDTH):
            off = x * 4
            r, g, b, a = row[off], row[off + 1], row[off + 2], row[off + 3]
            if a >= SUBJECT_ALPHA_MIN:
                solid_px += 1
                min_x = min(min_x, x)
                max_x = max(max_x, x)
                min_y = min(min_y, y)
                max_y = max(max_y, y)
                luma = 0.2126 * r + 0.7152 * g + 0.0722 * b
                lum_sum += luma
                if luma >= BRIGHT_LUMA_MIN:
                    bright_px += 1
    center = None
    if max_x >= min_x and max_y >= min_y:
        center = (
            (min_x + max_x) * 0.5 / float(FRAME_WIDTH),
            (min_y + max_y) * 0.5 / float(FRAME_HEIGHT),
        )
    mean_luma = lum_sum / float(solid_px) if solid_px else 0.0
    return center, solid_px, bright_px, corners, mean_luma


class BossCoresOreArt(unittest.TestCase):
    """Acceptance checks for the four hard-surface boss core pulse strips."""

    def _check_rgba8(self, path, label):
        self.assertTrue(os.path.isfile(path), "missing " + label)
        w, h, depth, ctype = _read_png_ihdr(path)
        self.assertEqual(depth, 8, label + " must be 8-bit")
        self.assertEqual(ctype, 6, label + " must be RGBA (PNG color type 6)")
        rw, rh, rctype, rows = read_png(path)
        self.assertEqual((rw, rh, rctype), (w, h, 6), label + " IHDR/decoder mismatch")
        self.assertIsNotNone(rows, label + " must be non-interlaced RGBA")
        return w, h, rows

    def test_sizes_and_format(self):
        self.assertTrue(os.path.isfile(BUILD_SCRIPT_PATH), "missing build_boss_cores_ore.py")
        with open(BUILD_SCRIPT_PATH, encoding="utf-8") as f:
            src = f.read()
        self.assertIn("neon_style", src, "build script must import the shared neon style")
        self.assertIn("extras_build", src, "build script must import level1 extras helpers")
        self.assertIn("BLENDER_WORKBENCH", src, "build script must use the low-sample Workbench renderer")

        for key in CORE_KEYS:
            path = os.path.join(L1_EXTRAS_DIR, key + ".png")
            label = "level1/extras/" + key + ".png"
            with self.subTest(asset=label):
                w, h, rows = self._check_rgba8(path, label)
                self.assertEqual(
                    (w, h),
                    EXPECTED_STRIP_SIZE,
                    f"{label} must be exactly {EXPECTED_STRIP_SIZE[0]}x{EXPECTED_STRIP_SIZE[1]}",
                )
                clear, solid = alpha_stats(rows, w)
                self.assertGreater(clear, 0.05, label + " needs a transparent background")
                self.assertGreater(solid, 0.02, label + " looks empty")

                frame_means = []
                frame_signatures = []
                for frame_idx in range(FRAME_COUNT):
                    frows = _slice_frame_rows(rows, frame_idx)
                    center, solid_px, bright_px, corners, mean_luma = _frame_metrics(frows)
                    frame_means.append(mean_luma)
                    frame_signatures.append(b"".join(frows))
                    flabel = f"{label}[frame {frame_idx}]"
                    for corner_alpha in corners:
                        self.assertLess(corner_alpha, 16, flabel + " corners must be transparent")
                    self.assertGreater(solid_px, 50, flabel + " has too little visible subject")
                    self.assertGreater(bright_px, 20, flabel + " needs a bright glowing core")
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

                self.assertGreater(
                    len(set(frame_signatures)),
                    1,
                    label + " pulse frames are all identical",
                )
                self.assertGreater(
                    frame_means[3],
                    frame_means[0],
                    label + " must visibly brighten toward pulse peak frame 3",
                )

        w, h, rows = self._check_rgba8(CONTACT_PATH, "level2/boss_cores_ore_contact.png")
        self.assertEqual((w, h), EXPECTED_CONTACT_SIZE, "contact sheet exact size mismatch")
        _, solid = alpha_stats(rows, w)
        self.assertGreater(solid, 0.5, "contact sheet looks empty")


if __name__ == "__main__":
    unittest.main()
