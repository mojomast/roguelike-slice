"""Acceptance test for assets/level3/ui_hud/. From the repo root:
    timeout 900 python3 -m unittest tests.assets.test_level3_hud -v
"""
import hashlib
import os
import subprocess
import sys
import tempfile
import unittest

from tests.assets.audition_check import read_png

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
LEVEL1_DIR = os.path.join(ROOT, "assets", "level1", "ui_hud")
LEVEL3_DIR = os.path.join(ROOT, "assets", "level3", "ui_hud")
BUILD_SCRIPT = os.path.join(LEVEL3_DIR, "build.py")

HUD_FILES = (
    "hud_frame.png",
    "hud_life_icon.png",
    "hud_power_bar.png",
    "hud_power_slot_lit.png",
    "hud_boss_bar_frame.png",
    "hud_boss_bar_fill.png",
)
CONTACT_SHEET = "contact_sheet.png"
TRANSPARENT_ALPHA_TOLERANCE = 8


def png_path(base, filename):
    return os.path.join(base, filename)


def alpha_at(rows, x, y):
    return rows[y][x * 4 + 3]


class Level3Hud(unittest.TestCase):
    def test_sizes_match_level1(self):
        for filename in HUD_FILES:
            with self.subTest(asset=filename):
                level1 = read_png(png_path(LEVEL1_DIR, filename))
                level3 = read_png(png_path(LEVEL3_DIR, filename))
                self.assertEqual(level1[:2], level3[:2], filename + " size differs from level 1")
                self.assertEqual(level3[2], 6, filename + " must be RGBA")
                self.assertIsNotNone(level3[3], filename + " must decode as 8-bit RGBA")
        sheet_w, sheet_h, sheet_type, sheet_rows = read_png(png_path(LEVEL3_DIR, CONTACT_SHEET))
        self.assertEqual((sheet_w, sheet_h), (1600, 900), "contact sheet size")
        self.assertEqual(sheet_type, 6, "contact sheet must be RGBA")
        self.assertIsNotNone(sheet_rows, "contact sheet must decode as 8-bit RGBA")

    def test_frame_play_area_transparent(self):
        w1, _h1, _c1, level1_rows = read_png(png_path(LEVEL1_DIR, "hud_frame.png"))
        _w3, _h3, _c3, level3_rows = read_png(png_path(LEVEL3_DIR, "hud_frame.png"))
        mismatches = []
        checked = 0
        for y, (level1_row, level3_row) in enumerate(zip(level1_rows, level3_rows)):
            for x in range(0, w1):
                if level1_row[x * 4 + 3] == 0:
                    checked += 1
                    if level3_row[x * 4 + 3] > TRANSPARENT_ALPHA_TOLERANCE:
                        mismatches.append((x, y, level3_row[x * 4 + 3]))
                        if len(mismatches) >= 8:
                            break
            if len(mismatches) >= 8:
                break
        self.assertEqual(
            mismatches, [],
            "level 3 frame draws in level 1 transparent regions (first mismatches x/y/alpha): "
            + repr(mismatches),
        )
        self.assertGreater(checked, 1000000, "test should scan the full transparent frame mask")

    def test_power_slots_line_up(self):
        level1_bar = read_png(png_path(LEVEL1_DIR, "hud_power_bar.png"))
        level3_bar = read_png(png_path(LEVEL3_DIR, "hud_power_bar.png"))
        level1_lit = read_png(png_path(LEVEL1_DIR, "hud_power_slot_lit.png"))
        level3_lit = read_png(png_path(LEVEL3_DIR, "hud_power_slot_lit.png"))

        level1_count = level1_bar[0] // level1_lit[0]
        level3_count = level3_bar[0] // level3_lit[0]
        self.assertEqual(level1_count, level3_count, "lit-slot width implies a different slot count")
        self.assertEqual(level3_count, 6, "Crimson Vein power bar should have six slots")
        self.assertEqual(level1_bar[0] % level1_lit[0], 0, "level 1 reference bar does not divide evenly")
        self.assertEqual(level3_bar[0] % level3_lit[0], 0, "level 3 bar does not divide evenly")

        cell_width = level3_lit[0]
        for slot in range(level3_count):
            with self.subTest(slot=slot):
                centroids = []
                for rows in (level1_bar[3], level3_bar[3]):
                    weighted = 0.0
                    total = 0.0
                    x0 = slot * cell_width
                    x1 = x0 + cell_width
                    for row in rows:
                        for x in range(x0, x1):
                            alpha = row[x * 4 + 3]
                            weighted += alpha * (x - x0)
                            total += alpha
                    self.assertGreater(total, 0, "slot has no alpha")
                    centroids.append(weighted / total)
                self.assertAlmostEqual(
                    centroids[0], centroids[1], delta=0.75,
                    msg="slot %d alpha centroid does not line up with level 1" % slot,
                )

    def test_build_is_deterministic(self):
        outputs = []
        for index in range(2):
            with tempfile.TemporaryDirectory(prefix="level3-hud-%d-" % index) as out_dir:
                env = dict(os.environ, LEVEL3HUD_OUT=out_dir)
                proc = subprocess.run(
                    [sys.executable, BUILD_SCRIPT],
                    cwd=ROOT,
                    env=env,
                    capture_output=True,
                    text=True,
                    timeout=240,
                )
                self.assertEqual(
                    proc.returncode, 0,
                    "build.py failed:\n" + proc.stdout[-2000:] + proc.stderr[-2000:],
                )
                digests = {}
                for filename in HUD_FILES + (CONTACT_SHEET,):
                    path = os.path.join(out_dir, filename)
                    self.assertTrue(os.path.isfile(path), "build did not write " + filename)
                    with open(path, "rb") as handle:
                        digests[filename] = hashlib.sha256(handle.read()).hexdigest()
                outputs.append(digests)
        self.assertEqual(outputs[0], outputs[1], "two clean builds produced different bytes")


if __name__ == "__main__":
    unittest.main()
