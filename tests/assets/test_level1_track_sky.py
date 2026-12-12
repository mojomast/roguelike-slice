"""Acceptance tests for level 1 track sky loop tiles (TRK-SKY).

Run from the repo root:
    timeout 1500 python3 -m unittest tests.assets.test_level1_track_sky -v

Set LEVEL1_SKIP_RENDER=1 to check committed PNGs without re-rendering.
"""
import os
import shutil
import struct
import subprocess
import tempfile
import unittest

from tests.assets.audition_check import alpha_stats, edge_diff, read_png

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
TRACK_DIR = os.path.join(ROOT, "assets", "level1", "track")
BUILD_DIR = os.path.join(TRACK_DIR, "_build_sky")
BUILD_SCRIPT = os.path.join(BUILD_DIR, "build.py")

RENDER_TIMEOUT_S = 1200

SEGMENTS = (
    "s01_neon_gate",
    "s02_neon_boulevard",
    "s03_foundry_intake",
    "s04_foundry_stacks",
    "s05_coolant_trench",
    "s06_storm_front",
    "s07_storm_eye",
    "s08_core_arena",
)

MIN_TILE_WIDTH = 1920
EXACT_TILE_HEIGHT = 1080
MAX_EDGE_DIFF = 6.0
BULLET_LANE_Y0 = 180  # 120 logical * 1.5
BULLET_LANE_Y1 = 900  # 600 logical * 1.5
MAX_BULLET_LANE_MEAN_VALUE = 0.70
MAX_NEIGHBOUR_VALUE_JUMP = 0.15
MIN_SHEET_SIZE = (1280, 720)


def read_png_depth(path):
    """Return PNG bit depth from IHDR chunk."""
    with open(path, "rb") as f:
        header = f.read(33)
    if header[:8] != b"\x89PNG\r\n\x1a\n" or header[12:16] != b"IHDR":
        raise ValueError("not a valid PNG: " + path)
    _, _, depth, _, _, _, _ = struct.unpack(">IIBBBBB", header[16:29])
    return depth


def bullet_lane_mean_value(rows, width):
    """Mean HSV Value (max(R, G, B) / 255) sampled across the bullet lane."""
    total = 0.0
    count = 0
    for y in range(BULLET_LANE_Y0, min(BULLET_LANE_Y1, len(rows)), 4):
        row = rows[y]
        for off in range(0, width * 4, 16):
            total += max(row[off], row[off + 1], row[off + 2]) / 255.0
            count += 1
    return total / max(1, count)


class TestLevel1TrackSky(unittest.TestCase):
    """Checks for the 8 level 1 track sky LOOP tiles and contact sheet."""

    @classmethod
    def setUpClass(cls):
        cls._tmp = None
        if os.environ.get("LEVEL1_SKIP_RENDER") == "1":
            cls.out_root = TRACK_DIR
            cls.sheet_dir = BUILD_DIR
            return
        if not os.path.isfile(BUILD_SCRIPT):
            raise AssertionError("missing " + BUILD_SCRIPT)
        blender = os.environ.get("BLENDER") or shutil.which("blender")
        if not blender:
            raise AssertionError("blender not found (set BLENDER)")
        cls._tmp = tempfile.mkdtemp(prefix="level1-track-sky-")
        cls.out_root = cls._tmp
        cls.sheet_dir = os.path.join(cls._tmp, "_build_sky")
        proc = subprocess.run(
            [blender, "-b", "--factory-startup", "-noaudio", "-P", BUILD_SCRIPT],
            cwd=ROOT,
            env=dict(os.environ, LEVEL1_OUT=cls._tmp),
            capture_output=True,
            text=True,
            timeout=RENDER_TIMEOUT_S,
        )
        log = proc.stdout[-4000:] + proc.stderr[-4000:]
        if proc.returncode != 0 or "Traceback" in proc.stdout + proc.stderr:
            raise AssertionError("build.py failed (rc=%s):\n%s" % (proc.returncode, log))

    @classmethod
    def tearDownClass(cls):
        if getattr(cls, "_tmp", None):
            shutil.rmtree(cls._tmp, ignore_errors=True)

    def _sky_path(self, seg_id, root=None):
        return os.path.join(root or self.out_root, seg_id, "sky.png")

    def _read_rgba8(self, path):
        self.assertTrue(os.path.isfile(path), "missing " + path)
        depth = read_png_depth(path)
        self.assertEqual(depth, 8, path + " must be 8-bit PNG")
        w, h, ctype, rows = read_png(path)
        self.assertEqual(ctype, 6, path + " must be RGBA (PNG color type 6)")
        self.assertIsNotNone(rows, path + " must be non-interlaced RGBA")
        return w, h, rows

    def test_sizes_and_format(self):
        for extra in ("build.py", "NOTES.md"):
            self.assertTrue(os.path.isfile(os.path.join(BUILD_DIR, extra)), "missing " + extra)
        with open(BUILD_SCRIPT, encoding="utf-8") as f:
            src = f.read()
        for token in ("neon_style", "STYLE", "BUILDERS", "LEVEL1_OUT"):
            self.assertIn(token, src, "build.py must use " + token)

        for seg_id in SEGMENTS:
            with self.subTest(segment=seg_id):
                path = self._sky_path(seg_id)
                w, h, rows = self._read_rgba8(path)
                self.assertEqual(h, EXACT_TILE_HEIGHT, seg_id + " height must be 1080")
                self.assertGreaterEqual(w, MIN_TILE_WIDTH, seg_id + " width must be >= 1920")
                clear, solid = alpha_stats(rows, w)
                self.assertEqual(clear, 0.0, seg_id + " sky must be opaque (no transparent pixels)")
                self.assertGreaterEqual(solid, 0.999, seg_id + " sky must be fully opaque")
                lane_val = bullet_lane_mean_value(rows, w)
                self.assertLess(
                    lane_val,
                    MAX_BULLET_LANE_MEAN_VALUE,
                    "%s bullet lane too bright (mean value %.3f)" % (seg_id, lane_val),
                )
                # Also verify the committed deliverable exists on disk.
                self.assertTrue(
                    os.path.isfile(self._sky_path(seg_id, root=TRACK_DIR)),
                    "missing committed sky.png for " + seg_id,
                )

        sheet_path = os.path.join(self.sheet_dir, "contact_sheet.png")
        sw, sh, _ = self._read_rgba8(sheet_path)
        self.assertGreaterEqual(sw, MIN_SHEET_SIZE[0], "contact_sheet width")
        self.assertGreaterEqual(sh, MIN_SHEET_SIZE[1], "contact_sheet height")
        self.assertLessEqual(sw * sh, 4096 * 4096, "contact_sheet max area")
        self.assertTrue(
            os.path.isfile(os.path.join(BUILD_DIR, "contact_sheet.png")),
            "missing committed contact_sheet.png",
        )

    def test_edges_match(self):
        lane_means = []
        for seg_id in SEGMENTS:
            with self.subTest(segment=seg_id):
                path = self._sky_path(seg_id)
                w, h, rows = self._read_rgba8(path)
                diff = edge_diff(rows)
                self.assertLess(
                    diff,
                    MAX_EDGE_DIFF,
                    "%s left/right edges do not wrap seamlessly (diff=%.3f)" % (seg_id, diff),
                )
                lane_means.append(bullet_lane_mean_value(rows, w))

        for i in range(len(SEGMENTS) - 1):
            with self.subTest(transition="%s->%s" % (SEGMENTS[i], SEGMENTS[i + 1])):
                jump = abs(lane_means[i + 1] - lane_means[i])
                self.assertLess(
                    jump,
                    MAX_NEIGHBOUR_VALUE_JUMP,
                    "brightness jump too large between %s and %s (%.3f)"
                    % (SEGMENTS[i], SEGMENTS[i + 1], jump),
                )


if __name__ == "__main__":
    unittest.main()
