"""Acceptance tests for Level 1 track `near` (factor 0.75) STRIP assets.

From the repository root:
    timeout 1500 python3 -m unittest tests.assets.test_level1_track_near -v

Set LEVEL1_SKIP_RENDER=1 to validate the committed PNGs without re-rendering.
"""
import os
import shutil
import struct
import subprocess
import tempfile
import unittest

from tests.assets.audition_check import read_png

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
TRACK_DIR = os.path.join(ROOT, "assets", "level1", "track")
BUILD_DIR = os.path.join(TRACK_DIR, "_build_near")
BUILD_SCRIPT = os.path.join(BUILD_DIR, "build.py")

RENDER_TIMEOUT_S = 1200
OVERLAP_ART_PX = 192
EXPECTED_HEIGHT = 1080
MIN_SHEET_SIZE = (1280, 720)
MAX_SHEET_PIXELS = 4096 * 4096

SEGMENTS = (
    ("s01_neon_gate", 2496),
    ("s02_neon_boulevard", 2496),
    ("s03_foundry_intake", 2496),
    ("s04_foundry_stacks", 2496),
    ("s05_coolant_trench", 2496),
    ("s06_storm_front", 2496),
    ("s07_storm_eye", 2496),
    ("s08_core_arena", 2976),
)


def fast_alpha_stats(rows, w):
    total = len(rows) * w
    transparent = 0
    opaque = 0
    for r in rows:
        ab = r[3::4]
        transparent += ab.count(0)
        opaque += (
            ab.count(250) + ab.count(251) + ab.count(252)
            + ab.count(253) + ab.count(254) + ab.count(255)
        )
    return transparent / total, opaque / total


def read_png_ihdr(path):
    """Return (width, height, bit_depth, color_type, interlace) from PNG IHDR."""
    with open(path, "rb") as f:
        header = f.read(33)
    if len(header) < 33 or header[:8] != b"\x89PNG\r\n\x1a\n" or header[12:16] != b"IHDR":
        raise ValueError("invalid PNG IHDR: " + path)
    w, h, depth, ctype, _, _, interlace = struct.unpack(">IIBBBBB", header[16:29])
    return w, h, depth, ctype, interlace


class Level1TrackNear(unittest.TestCase):
    """Validates the 8 near-layer STRIP chunks and contact sheet."""

    @classmethod
    def setUpClass(cls):
        cls._tmp = None
        if os.environ.get("LEVEL1_SKIP_RENDER") == "1":
            cls.out_root = TRACK_DIR
            cls.out_build = BUILD_DIR
        else:
            if not os.path.isfile(BUILD_SCRIPT):
                raise AssertionError("missing " + BUILD_SCRIPT)
            blender = os.environ.get("BLENDER") or shutil.which("blender")
            if not blender:
                raise AssertionError("blender not found (set BLENDER)")
            cls._tmp = tempfile.mkdtemp(prefix="level1-track-near-")
            cls.out_root = cls._tmp
            cls.out_build = os.path.join(cls._tmp, "_build_near")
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

        cls._loaded = {}
        for seg_id, _exp_w in SEGMENTS:
            path = os.path.join(cls.out_root, seg_id, "near.png")
            if os.path.isfile(path):
                cls._loaded[seg_id] = (read_png_ihdr(path), read_png(path))

    @classmethod
    def tearDownClass(cls):
        if cls._tmp:
            shutil.rmtree(cls._tmp, ignore_errors=True)

    def test_sizes_and_format(self):
        for seg_id, exp_w in SEGMENTS:
            with self.subTest(segment=seg_id):
                path = os.path.join(self.out_root, seg_id, "near.png")
                self.assertTrue(os.path.isfile(path), "missing " + path)
                (w, h, depth, ctype, interlace), (rw, rh, rct, rows) = self._loaded[seg_id]
                self.assertEqual((w, h), (exp_w, EXPECTED_HEIGHT), seg_id + " size")
                self.assertEqual((rw, rh), (exp_w, EXPECTED_HEIGHT), seg_id + " decoded size")
                self.assertEqual(depth, 8, seg_id + " must be 8-bit PNG")
                self.assertEqual(ctype, 6, seg_id + " must be RGBA (color type 6)")
                self.assertEqual(rct, 6, seg_id + " decoded color type")
                self.assertEqual(interlace, 0, seg_id + " must be non-interlaced")
                self.assertIsNotNone(rows, seg_id + " rows failed to decode")

                clear, solid = fast_alpha_stats(rows, w)
                self.assertGreater(clear, 0.25, seg_id + " must be transparent above silhouettes")
                self.assertGreater(solid, 0.05, seg_id + " looks empty")

        # Also check committed files exist on disk
        for seg_id, _exp_w in SEGMENTS:
            committed = os.path.join(TRACK_DIR, seg_id, "near.png")
            self.assertTrue(os.path.isfile(committed), "missing committed " + committed)

        sheet_path = os.path.join(self.out_build, "contact_sheet.png")
        self.assertTrue(os.path.isfile(sheet_path), "missing contact_sheet.png")
        sw, sh, sdepth, sctype, sinterlace = read_png_ihdr(sheet_path)
        self.assertEqual(sdepth, 8, "contact_sheet.png must be 8-bit")
        self.assertEqual(sctype, 6, "contact_sheet.png must be RGBA")
        self.assertEqual(sinterlace, 0, "contact_sheet.png must be non-interlaced")
        self.assertGreaterEqual(sw, MIN_SHEET_SIZE[0])
        self.assertGreaterEqual(sh, MIN_SHEET_SIZE[1])
        self.assertLessEqual(sw * sh, MAX_SHEET_PIXELS)

    def test_edges_match(self):
        overlap_bytes = OVERLAP_ART_PX * 4
        for i in range(len(SEGMENTS) - 1):
            left_id, left_w = SEGMENTS[i]
            right_id, _right_w = SEGMENTS[i + 1]
            with self.subTest(pair=f"{left_id}->{right_id}"):
                _, (_, _, _, left_rows) = self._loaded[left_id]
                _, (_, _, _, right_rows) = self._loaded[right_id]
                self.assertEqual(len(left_rows), EXPECTED_HEIGHT)
                self.assertEqual(len(right_rows), EXPECTED_HEIGHT)
                right_start = (left_w - OVERLAP_ART_PX) * 4
                for y in range(EXPECTED_HEIGHT):
                    a = left_rows[y][right_start:right_start + overlap_bytes]
                    b = right_rows[y][:overlap_bytes]
                    if a != b:
                        self.fail(
                            f"{left_id} right 192px != {right_id} left 192px at row y={y}"
                        )

    def test_build_files(self):
        for fname in ("build.py", "NOTES.md", "contact_sheet.png"):
            p = os.path.join(BUILD_DIR, fname)
            self.assertTrue(os.path.isfile(p), "missing " + p)
        with open(BUILD_SCRIPT, encoding="utf-8") as f:
            src = f.read()
        for token in ("neon_style", "STYLE", "BUILDERS", "LEVEL1_OUT"):
            self.assertIn(token, src, "build.py must use " + token)


if __name__ == "__main__":
    unittest.main()
