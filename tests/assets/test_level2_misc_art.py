"""Acceptance tests for Level 2 misc hard-surface pixel art (ART-L2MISC).

Run from the repo root:
    timeout 900 python3 -m unittest tests.assets.test_level2_misc_art -v
"""
import os
import struct
import subprocess
import sys
import tempfile
import unittest

from tests.assets.audition_check import read_png

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
LEVEL1_DIR = os.path.join(ROOT, "assets", "level1")
LEVEL2_EXTRAS_DIR = os.path.join(ROOT, "assets", "level2", "extras")
BUILD_SCRIPT = os.path.join(LEVEL2_EXTRAS_DIR, "build_misc.py")

# level-2 filename -> (level-1 counterpart relative path, frame count)
ART_SPECS = {
    "boss_gatekeeper_core.png": (os.path.join("extras", "boss_gatekeeper_core.png"), 6),
    "boss_dreadnought_core.png": (os.path.join("extras", "boss_dreadnought_core.png"), 6),
    "hit_flash.png": (os.path.join("fx", "hit_flash.png"), 1),
    "capsule.png": (os.path.join("pickups", "powerup_capsule.png"), 2),
    "bullet_enemy_needle.png": (os.path.join("projectiles", "enemy_needle.png"), 1),
}
PNG_OUTPUTS = tuple(ART_SPECS) + ("contact_sheet.png",)
CORE_FILES = ("boss_gatekeeper_core.png", "boss_dreadnought_core.png")
CORE_FRAME_WIDTH = 53
CORE_FRAME_COUNT = 6
BORDER_TRANSPARENT_MIN = 0.95
LOOP_MEAN_ABS_DIFF_MAX = 2.0


def read_png_ihdr(path):
    """Return (width, height, bit depth, colour type) from a PNG IHDR chunk."""
    with open(path, "rb") as handle:
        header = handle.read(33)
    if len(header) < 33 or header[:8] != b"\x89PNG\r\n\x1a\n" or header[12:16] != b"IHDR":
        raise ValueError("invalid PNG header: " + path)
    width, height, depth, colour_type, _compression, _filter, _interlace = struct.unpack(
        ">IIBBBBB", header[16:29]
    )
    return width, height, depth, colour_type


def slice_frames(rows, width, height, frame_count):
    """Return one bytes object per horizontal frame in an RGBA strip."""
    frame_width = width // frame_count
    frames = []
    for frame_index in range(frame_count):
        x0 = frame_index * frame_width * 4
        x1 = (frame_index + 1) * frame_width * 4
        frames.append(b"".join(row[x0:x1] for row in rows))
    return frames


def mean_abs_diff(left, right):
    if len(left) != len(right):
        raise ValueError("cannot diff byte strings of different lengths")
    if not left:
        return 0.0
    return sum(abs(a - b) for a, b in zip(left, right)) / float(len(left))


class Level2MiscArt(unittest.TestCase):
    """Contract checks for the five bespoke Level 2 misc art files."""

    def _load_rgba8(self, path):
        self.assertTrue(os.path.isfile(path), "missing " + os.path.relpath(path, ROOT))
        width, height, depth, colour_type = read_png_ihdr(path)
        self.assertEqual(depth, 8, os.path.basename(path) + " must be 8-bit")
        self.assertEqual(colour_type, 6, os.path.basename(path) + " must be RGBA")
        decoded_width, decoded_height, decoded_type, rows = read_png(path)
        self.assertEqual((decoded_width, decoded_height, decoded_type), (width, height, 6))
        self.assertIsNotNone(rows, os.path.basename(path) + " must be non-interlaced RGBA")
        return width, height, rows

    def test_sizes_and_frames_match_level1(self):
        for filename, (level1_relative, frame_count) in ART_SPECS.items():
            with self.subTest(asset=filename):
                level1_path = os.path.join(LEVEL1_DIR, level1_relative)
                level2_path = os.path.join(LEVEL2_EXTRAS_DIR, filename)
                self.assertTrue(os.path.isfile(level1_path), "missing level 1 reference " + level1_relative)
                expected_size = read_png_ihdr(level1_path)[:2]
                width, height, _rows = self._load_rgba8(level2_path)
                self.assertEqual(
                    (width, height),
                    expected_size,
                    filename + " must exactly match its level 1 counterpart size",
                )
                self.assertEqual(
                    width % frame_count,
                    0,
                    filename + " strip width must divide evenly into its frames",
                )
                expected_frame_width = expected_size[0] // frame_count
                self.assertEqual(
                    width // frame_count,
                    expected_frame_width,
                    filename + " frame width must match the level 1 strip layout",
                )

    def test_rgba_and_transparent_border(self):
        for filename in ART_SPECS:
            with self.subTest(asset=filename):
                path = os.path.join(LEVEL2_EXTRAS_DIR, filename)
                width, height, rows = self._load_rgba8(path)
                border_alphas = []
                for x in range(width):
                    border_alphas.append(rows[0][x * 4 + 3])
                    border_alphas.append(rows[height - 1][x * 4 + 3])
                for y in range(height):
                    border_alphas.append(rows[y][3])
                    border_alphas.append(rows[y][(width - 1) * 4 + 3])
                transparent = sum(1 for alpha in border_alphas if alpha == 0)
                fraction = transparent / float(len(border_alphas))
                self.assertGreaterEqual(
                    fraction,
                    BORDER_TRANSPARENT_MIN,
                    "%s outer 1px border is only %.1f%% transparent" % (filename, fraction * 100.0),
                )

    def test_cores_have_six_distinct_frames(self):
        for filename in CORE_FILES:
            with self.subTest(asset=filename):
                path = os.path.join(LEVEL2_EXTRAS_DIR, filename)
                width, height, rows = self._load_rgba8(path)
                self.assertEqual(width, CORE_FRAME_WIDTH * CORE_FRAME_COUNT)
                self.assertEqual(height, CORE_FRAME_WIDTH)
                frames = slice_frames(rows, width, height, CORE_FRAME_COUNT)
                self.assertEqual(
                    len(set(frames)),
                    CORE_FRAME_COUNT,
                    filename + " must contain six visibly distinct pulse frames",
                )
                loop_diff = mean_abs_diff(frames[5], frames[0])
                self.assertLessEqual(
                    loop_diff,
                    LOOP_MEAN_ABS_DIFF_MAX,
                    "%s frame 5 must stay close to frame 0 for looping (mean abs diff %.3f)"
                    % (filename, loop_diff),
                )
                peak_diff = mean_abs_diff(frames[3], frames[0])
                self.assertGreater(
                    peak_diff,
                    loop_diff * 2.0,
                    filename + " pulse peak must be clearly stronger than the loop-end variation",
                )

    def test_build_is_deterministic(self):
        self.assertTrue(os.path.isfile(BUILD_SCRIPT), "missing build_misc.py")
        with tempfile.TemporaryDirectory(prefix="art-l2misc-") as temp_dir:
            env = dict(os.environ)
            env["LEVEL2_MISC_OUT"] = temp_dir
            proc = subprocess.run(
                [sys.executable, BUILD_SCRIPT],
                cwd=ROOT,
                env=env,
                capture_output=True,
                text=True,
                timeout=120,
            )
            self.assertEqual(
                proc.returncode,
                0,
                "build_misc.py failed\nstdout:\n%s\nstderr:\n%s" % (proc.stdout[-1200:], proc.stderr[-1200:]),
            )
            for filename in PNG_OUTPUTS:
                with self.subTest(asset=filename):
                    committed_path = os.path.join(LEVEL2_EXTRAS_DIR, filename)
                    rebuilt_path = os.path.join(temp_dir, filename)
                    self.assertTrue(os.path.isfile(rebuilt_path), "rebuild missing " + filename)
                    with open(committed_path, "rb") as committed_file:
                        committed_bytes = committed_file.read()
                    with open(rebuilt_path, "rb") as rebuilt_file:
                        rebuilt_bytes = rebuilt_file.read()
                    self.assertEqual(
                        rebuilt_bytes,
                        committed_bytes,
                        filename + " rebuild bytes differ from the committed deterministic output",
                    )


if __name__ == "__main__":
    unittest.main()
