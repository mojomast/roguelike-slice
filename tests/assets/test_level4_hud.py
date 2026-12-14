"""Acceptance tests for the Level 4 (Cel Shock) HUD art.

Run from the repo root:
    timeout 900 python3 -m unittest tests.assets.test_level4_hud -v
"""
import hashlib
import os
import shutil
import subprocess
import sys
import tempfile
import unittest

from tests.assets.audition_check import read_png

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
HUD_DIR = os.path.join(ROOT, "assets", "level4", "ui_hud")
LEVEL1_HUD_DIR = os.path.join(ROOT, "assets", "level1", "ui_hud")
BUILD_SCRIPT = os.path.join(HUD_DIR, "build.py")

HUD_FILES = (
    "hud_frame.png",
    "hud_life_icon.png",
    "hud_power_bar.png",
    "hud_power_slot_lit.png",
    "hud_boss_bar_frame.png",
    "hud_boss_bar_fill.png",
)
ALL_OUTPUTS = HUD_FILES + ("contact_sheet.png",)
EXPECTED_CONTACT_SIZE = (1600, 900)
PLAY_ROWS = (120, 960)
BUILD_TIMEOUT_S = 300


def sha256_file(path):
    digest = hashlib.sha256()
    with open(path, "rb") as f:
        for block in iter(lambda: f.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def alpha_bbox(rows, width, height, y0=0, y1=None):
    if y1 is None:
        y1 = height - 1
    xs = []
    ys = []
    for y in range(y0, min(height, y1 + 1)):
        row = rows[y]
        for x in range(width):
            if row[x * 4 + 3] > 0:
                xs.append(x)
                ys.append(y)
    if not xs:
        return None
    return min(xs), min(ys), max(xs), max(ys)


def active_rows(rows, width, height):
    return [y for y in range(height) if any(rows[y][x * 4 + 3] > 0 for x in range(width))]


def power_slot_runs(rows, width, height):
    projection = []
    for x in range(width):
        projection.append(sum(1 for y in range(height) if rows[y][x * 4 + 3] > 0))
    xs = [x for x, count in enumerate(projection) if count >= 10]
    runs = []
    for x in xs:
        if not runs or x > runs[-1][1] + 1:
            runs.append([x, x])
        else:
            runs[-1][1] = x
    return runs


class Level4HudTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.level4 = {}
        cls.level1 = {}
        for filename in HUD_FILES:
            path4 = os.path.join(HUD_DIR, filename)
            path1 = os.path.join(LEVEL1_HUD_DIR, filename)
            if os.path.isfile(path4):
                cls.level4[filename] = read_png(path4)
            if os.path.isfile(path1):
                cls.level1[filename] = read_png(path1)

    def test_sizes_match_level1(self):
        self.assertTrue(os.path.isfile(BUILD_SCRIPT), "missing build.py")
        self.assertTrue(os.path.isfile(os.path.join(HUD_DIR, "NOTES.md")), "missing NOTES.md")
        self.assertTrue(os.path.isfile(os.path.join(HUD_DIR, "contact_sheet.png")), "missing contact_sheet.png")
        for filename in HUD_FILES:
            with self.subTest(asset=filename):
                self.assertIn(filename, self.level4, "missing level 4 " + filename)
                self.assertIn(filename, self.level1, "missing level 1 reference " + filename)
                w4, h4, ctype4, rows4 = self.level4[filename]
                w1, h1, ctype1, rows1 = self.level1[filename]
                self.assertEqual((w4, h4), (w1, h1), filename + " size must match level 1")
                self.assertEqual(ctype4, 6, filename + " must be RGBA")
                self.assertEqual(ctype1, 6, filename + " level 1 reference must be RGBA")
                self.assertIsNotNone(rows4, filename + " must decode as 8-bit RGBA")
                self.assertIsNotNone(rows1, filename + " level 1 reference must decode")
        contact_path = os.path.join(HUD_DIR, "contact_sheet.png")
        cw, ch, cctype, crows = read_png(contact_path)
        self.assertEqual((cw, ch), EXPECTED_CONTACT_SIZE, "contact sheet exact size")
        self.assertEqual(cctype, 6, "contact sheet must be RGBA")
        self.assertIsNotNone(crows, "contact sheet must decode as 8-bit RGBA")

    def test_frame_play_area_transparent(self):
        filename = "hud_frame.png"
        self.assertIn(filename, self.level4, "missing level 4 frame")
        self.assertIn(filename, self.level1, "missing level 1 frame")
        w4, h4, _ct4, rows4 = self.level4[filename]
        w1, h1, _ct1, rows1 = self.level1[filename]
        self.assertEqual((w4, h4), (1920, 1080))
        self.assertEqual((w1, h1), (1920, 1080))

        y0, y1 = PLAY_ROWS
        for label, rows in (("level 1", rows1), ("level 4", rows4)):
            nonzero = sum(
                1
                for y in range(y0, y1 + 1)
                for x in range(w4)
                if rows[y][x * 4 + 3] != 0
            )
            self.assertEqual(nonzero, 0, label + " play area rows %d-%d must be fully transparent" % (y0, y1))
        self.assertEqual(rows4[h4 // 2][(w4 // 2) * 4 + 3], 0, "level 4 frame centre pixel must be transparent")

        active4 = active_rows(rows4, w4, h4)
        active1 = active_rows(rows1, w1, h1)
        top4 = [y for y in active4 if y < h4 // 2]
        top1 = [y for y in active1 if y < h1 // 2]
        bottom4 = [y for y in active4 if y >= h4 // 2]
        bottom1 = [y for y in active1 if y >= h1 // 2]
        self.assertLessEqual(abs(min(top4) - min(top1)), 4, "top frame first active row registration")
        self.assertLessEqual(abs(max(top4) - max(top1)), 4, "top frame last active row registration")
        self.assertLessEqual(abs(min(bottom4) - min(bottom1)), 4, "bottom frame first active row registration")
        self.assertLessEqual(abs(max(bottom4) - max(bottom1)), 4, "bottom frame last active row registration")

        bbox4_top = alpha_bbox(rows4, w4, h4, 0, h4 // 2 - 1)
        bbox1_top = alpha_bbox(rows1, w1, h1, 0, h1 // 2 - 1)
        bbox4_bottom = alpha_bbox(rows4, w4, h4, h4 // 2, h4 - 1)
        bbox1_bottom = alpha_bbox(rows1, w1, h1, h1 // 2, h1 - 1)
        for label, got, expected in (
            ("top", bbox4_top, bbox1_top),
            ("bottom", bbox4_bottom, bbox1_bottom),
        ):
            self.assertIsNotNone(got, label + " level 4 frame band is empty")
            self.assertIsNotNone(expected, label + " level 1 frame band is empty")
            self.assertLessEqual(abs(got[0] - expected[0]), 4, label + " left edge registration")
            self.assertLessEqual(abs(got[2] - expected[2]), 4, label + " right edge registration")

    def test_power_slots_line_up(self):
        filename = "hud_power_bar.png"
        self.assertIn(filename, self.level4, "missing level 4 power bar")
        self.assertIn(filename, self.level1, "missing level 1 power bar")
        w4, h4, _ct4, rows4 = self.level4[filename]
        w1, h1, _ct1, rows1 = self.level1[filename]
        runs4 = power_slot_runs(rows4, w4, h4)
        runs1 = power_slot_runs(rows1, w1, h1)
        self.assertEqual(len(runs4), 6, "level 4 power bar must read as six separated slots")
        self.assertEqual(len(runs1), 6, "level 1 reference must read as six separated slots")
        for i, (got, expected) in enumerate(zip(runs4, runs1)):
            with self.subTest(slot=i):
                got_center = (got[0] + got[1]) * 0.5
                expected_center = (expected[0] + expected[1]) * 0.5
                self.assertLessEqual(abs(got_center - expected_center), 2.0,
                                     "slot %d centre %.2f does not match level 1 centre %.2f" %
                                     (i, got_center, expected_center))
                got_width = got[1] - got[0] + 1
                expected_width = expected[1] - expected[0] + 1
                self.assertLessEqual(abs(got_width - expected_width), 8,
                                     "slot %d width registration drifted" % i)

        lit4 = self.level4["hud_power_slot_lit.png"]
        lit1 = self.level1["hud_power_slot_lit.png"]
        bbox4 = alpha_bbox(lit4[3], lit4[0], lit4[1])
        bbox1 = alpha_bbox(lit1[3], lit1[0], lit1[1])
        self.assertIsNotNone(bbox4)
        self.assertIsNotNone(bbox1)
        for edge in range(4):
            self.assertLessEqual(abs(bbox4[edge] - bbox1[edge]), 3,
                                 "lit slot footprint must match level 1")

    def test_build_is_deterministic(self):
        tmp_root = tempfile.mkdtemp(prefix="level4-hud-")
        try:
            hashes = []
            for label in ("a", "b"):
                out_dir = os.path.join(tmp_root, label)
                proc = subprocess.run(
                    [sys.executable, BUILD_SCRIPT],
                    cwd=ROOT,
                    env=dict(os.environ, LEVEL4HUD_OUT=out_dir),
                    capture_output=True,
                    text=True,
                    timeout=BUILD_TIMEOUT_S,
                )
                log = proc.stdout[-4000:] + proc.stderr[-4000:]
                self.assertEqual(proc.returncode, 0, "build.py failed:\n" + log)
                self.assertNotIn("Traceback", proc.stdout + proc.stderr, "build.py traceback:\n" + log)
                digest = {}
                for filename in ALL_OUTPUTS:
                    path = os.path.join(out_dir, filename)
                    self.assertTrue(os.path.isfile(path), "rebuild missing " + filename)
                    digest[filename] = sha256_file(path)
                hashes.append(digest)
            self.assertEqual(hashes[0], hashes[1], "two clean rebuilds must be byte-identical")
        finally:
            shutil.rmtree(tmp_root, ignore_errors=True)


if __name__ == "__main__":
    unittest.main()
