"""Acceptance tests for ART-HITFLASH345 bespoke level 3/4/5 hit flashes.

Run from the repo root:
    timeout 900 python3 -m unittest tests.assets.test_hit_flash_345 -v
"""
import math
import os
import struct
import subprocess
import sys
import tempfile
import unittest

from tests.assets.audition_check import alpha_stats, read_png

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
BUILD_SCRIPT = os.path.join(ROOT, "assets", "level3", "fx", "build_hit_flash.py")
LEVEL1_FLASH = os.path.join(ROOT, "assets", "level1", "fx", "hit_flash.png")
LEVELS = ("level3", "level4", "level5")
RENDER_TIMEOUT_S = 120
CORNER_ALPHA_MAX = 8
CENTER_RADIUS_PX = 8.0
MIN_CENTER_LUMINANCE = 120.0
MIN_CENTER_MAX_LUMINANCE = 220.0
MIN_MEAN_COLOR_DISTANCE = 45.0


def read_png_ihdr(path):
    with open(path, "rb") as f:
        header = f.read(33)
    if header[:8] != b"\x89PNG\r\n\x1a\n" or header[12:16] != b"IHDR":
        raise ValueError("not a valid PNG: " + path)
    w, h, depth, ctype, _, _, _ = struct.unpack(">IIBBBBB", header[16:29])
    return w, h, depth, ctype


def flash_path(root, level):
    return os.path.join(root, "assets", level, "fx", "hit_flash.png")


def output_path(root, level):
    return os.path.join(root, level, "fx", "hit_flash.png")


def luminance(rgb):
    return 0.299 * rgb[0] + 0.587 * rgb[1] + 0.114 * rgb[2]


def centre_pixels(rows, w, h):
    out = []
    cx = w * 0.5
    cy = h * 0.5
    for y, row in enumerate(rows):
        for x in range(w):
            dx = x + 0.5 - cx
            dy = y + 0.5 - cy
            if dx * dx + dy * dy <= CENTER_RADIUS_PX * CENTER_RADIUS_PX:
                out.append(tuple(row[x * 4:x * 4 + 4]))
    return out


def visible_mean_rgb(rows, w, alpha_threshold=20):
    totals = [0.0, 0.0, 0.0]
    count = 0
    for row in rows:
        for x in range(w):
            if row[x * 4 + 3] > alpha_threshold:
                for channel in range(3):
                    totals[channel] += row[x * 4 + channel]
                count += 1
    if not count:
        raise ValueError("sprite has no visible pixels")
    return tuple(total / count for total in totals)


def run_hit_flash_build(out_root):
    env = dict(os.environ, HITFLASH_OUT=out_root)
    proc = subprocess.run(
        [sys.executable, BUILD_SCRIPT],
        cwd=ROOT,
        env=env,
        capture_output=True,
        text=True,
        timeout=RENDER_TIMEOUT_S,
    )
    log = proc.stdout[-3000:] + proc.stderr[-3000:]
    if proc.returncode != 0 or "Traceback" in proc.stdout + proc.stderr:
        raise AssertionError("build_hit_flash.py failed (rc=%s):\n%s" % (proc.returncode, log))


class HitFlash345(unittest.TestCase):
    """Contract checks for the three bespoke hit_flash sprites."""

    def _load_rgba8(self, path, label):
        self.assertTrue(os.path.isfile(path), "missing " + path)
        w, h, depth, ctype = read_png_ihdr(path)
        self.assertEqual(ctype, 6, label + " must be RGBA (PNG color type 6)")
        self.assertEqual(depth, 8, label + " must be 8-bit per channel")
        rw, rh, rctype, rows = read_png(path)
        self.assertEqual((rw, rh, rctype), (w, h, 6), label + " IHDR/decode mismatch")
        self.assertIsNotNone(rows, label + " must be non-interlaced RGBA")
        return w, h, rows

    def test_sizes_match_level1(self):
        lw, lh, lrows = self._load_rgba8(LEVEL1_FLASH, "level1 hit_flash")
        self.assertEqual((lw, lh), (64, 64), "level 1 reference hit_flash must be 64x64")
        clear, _solid = alpha_stats(lrows, lw)
        self.assertGreater(clear, 0.05, "level 1 reference should have transparent space")

        for level in LEVELS:
            with self.subTest(level=level):
                w, h, rows = self._load_rgba8(flash_path(ROOT, level), level + " hit_flash")
                self.assertEqual((w, h), (lw, lh), level + " hit_flash size must match level 1")
                self.assertEqual((w, h), (64, 64), level + " hit_flash must be exactly 64x64")

    def test_transparent_corners_bright_centre(self):
        for level in LEVELS:
            with self.subTest(level=level):
                w, h, rows = self._load_rgba8(flash_path(ROOT, level), level + " hit_flash")
                corners = (rows[0][3], rows[0][-1], rows[-1][3], rows[-1][-1])
                for corner_alpha in corners:
                    self.assertLessEqual(
                        corner_alpha,
                        CORNER_ALPHA_MAX,
                        level + " corners must be transparent",
                    )

                centre = centre_pixels(rows, w, h)
                alpha_sum = sum(pixel[3] for pixel in centre)
                self.assertGreater(alpha_sum, 0, level + " centre must be visible")
                mean_alpha = alpha_sum / len(centre)
                self.assertGreaterEqual(mean_alpha, 220.0, level + " centre must be mostly opaque")
                weighted_luminance = sum(luminance(pixel[:3]) * pixel[3] for pixel in centre) / alpha_sum
                max_luminance = max(luminance(pixel[:3]) for pixel in centre)
                self.assertGreaterEqual(
                    weighted_luminance,
                    MIN_CENTER_LUMINANCE,
                    level + " centre is not bright enough (%.2f)" % weighted_luminance,
                )
                self.assertGreaterEqual(
                    max_luminance,
                    MIN_CENTER_MAX_LUMINANCE,
                    level + " centre needs a hot core (max %.2f)" % max_luminance,
                )

    def test_three_styles_differ(self):
        means = {}
        for level in LEVELS:
            w, _h, rows = self._load_rgba8(flash_path(ROOT, level), level + " hit_flash")
            means[level] = visible_mean_rgb(rows, w)

        for index, first in enumerate(LEVELS):
            for second in LEVELS[index + 1:]:
                with self.subTest(pair=(first, second)):
                    distance = math.sqrt(sum(
                        (means[first][channel] - means[second][channel]) ** 2
                        for channel in range(3)
                    ))
                    self.assertGreaterEqual(
                        distance,
                        MIN_MEAN_COLOR_DISTANCE,
                        "%s and %s mean colours are too close (%.2f)" % (first, second, distance),
                    )

    def test_build_is_deterministic(self):
        self.assertTrue(os.path.isfile(BUILD_SCRIPT), "missing " + BUILD_SCRIPT)
        expected = [output_path("", level) for level in LEVELS]
        expected.append(os.path.join("", "level3", "fx", "hit_flash_contact.png"))
        expected = [os.path.normpath(path) for path in expected]

        with tempfile.TemporaryDirectory(prefix="hitflash345-a-") as out_a:
            with tempfile.TemporaryDirectory(prefix="hitflash345-b-") as out_b:
                run_hit_flash_build(out_a)
                run_hit_flash_build(out_b)
                for rel_path in expected:
                    with self.subTest(output=rel_path):
                        path_a = os.path.join(out_a, rel_path)
                        path_b = os.path.join(out_b, rel_path)
                        self.assertTrue(os.path.isfile(path_a), "first build missing " + rel_path)
                        self.assertTrue(os.path.isfile(path_b), "second build missing " + rel_path)
                        with open(path_a, "rb") as f:
                            bytes_a = f.read()
                        with open(path_b, "rb") as f:
                            bytes_b = f.read()
                        self.assertEqual(bytes_a, bytes_b, rel_path + " differs between deterministic builds")


if __name__ == "__main__":
    unittest.main()
