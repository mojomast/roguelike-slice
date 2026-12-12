"""Acceptance tests for Level 4 Cel Shock (toon) enemy bullets (ART-L4BUL, stdlib only).

Run from the repo root:
    timeout 1500 python3 -m unittest tests.assets.test_level4_bullets -v
"""
import os
import shutil
import struct
import subprocess
import tempfile
import unittest

from tests.assets.audition_check import alpha_stats, read_png

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
LEVEL4_DIR = os.path.join(ROOT, "assets", "level4")
BUILD_SCRIPT = os.path.join(LEVEL4_DIR, "build_bullets.py")

RENDER_TIMEOUT_S = 1200

EXPECTED_SPRITES = {
    "bullet_enemy_round": (18, 18),
    "bullet_enemy_violet": (16, 16),
    "bullet_enemy_needle": (28, 9),
    "bullet_enemy_big": (34, 34),
    "bullet_enemy_curve": (14, 14),
}
CONTACT_SHEET_FILENAME = "bullets_contact.png"

SUBJECT_ALPHA_MIN = 32
CENTER_TOLERANCE = 0.15


def _read_png_ihdr(path):
    """Return (width, height, bit_depth, color_type) from a PNG IHDR chunk."""
    with open(path, "rb") as f:
        header = f.read(33)
    if header[:8] != b"\x89PNG\r\n\x1a\n" or header[12:16] != b"IHDR":
        raise ValueError("not a valid PNG: " + path)
    w, h, depth, ctype, _, _, _ = struct.unpack(">IIBBBBB", header[16:29])
    return w, h, depth, ctype


def _subject_bbox_center(rows, w, h):
    """Return normalized (cx, cy) of the non-transparent subject bounding box."""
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


def _scan_dir_for_png(base_dir, filename):
    """Mirror SkinDef._scan_dir search order inside a res:// folder."""
    if not os.path.isdir(base_dir):
        return None
    for dirpath, dirnames, filenames in os.walk(base_dir):
        dirnames[:] = sorted(
            d for d in dirnames if not d.startswith(".") and not d.startswith("_")
        )
        if filename in filenames:
            return os.path.join(dirpath, filename)
    return None


class Level4Bullets(unittest.TestCase):
    """Contract checks for ART-L4BUL Cel Shock (toon) enemy bullet sprites."""

    @classmethod
    def setUpClass(cls):
        if os.environ.get("LEVEL4_SKIP_RENDER") == "1":
            cls.out = LEVEL4_DIR
            cls._tmp = None
            return
        if not os.path.isfile(BUILD_SCRIPT):
            raise AssertionError("missing " + BUILD_SCRIPT)
        blender = os.environ.get("BLENDER") or shutil.which("blender")
        if not blender:
            raise AssertionError("blender not found (set BLENDER)")
        cls._tmp = tempfile.mkdtemp(prefix="level4-bullets-")
        cls.out = cls._tmp
        proc = subprocess.run(
            [blender, "-b", "--factory-startup", "-noaudio", "-P", BUILD_SCRIPT],
            cwd=ROOT,
            env=dict(os.environ, LEVEL4_OUT=cls._tmp),
            capture_output=True,
            text=True,
            timeout=RENDER_TIMEOUT_S,
        )
        log = proc.stdout[-4000:] + proc.stderr[-4000:]
        if proc.returncode != 0 or "Traceback" in proc.stdout + proc.stderr:
            raise AssertionError("build_bullets.py failed (rc=%s):\n%s" % (proc.returncode, log))

    @classmethod
    def tearDownClass(cls):
        if getattr(cls, "_tmp", None):
            shutil.rmtree(cls._tmp, ignore_errors=True)

    def _load_rgba8(self, path, label):
        self.assertTrue(os.path.isfile(path), "missing " + path)
        w, h, depth, ctype = _read_png_ihdr(path)
        self.assertEqual(ctype, 6, label + " must be RGBA (PNG color type 6)")
        self.assertEqual(depth, 8, label + " must be 8-bit per channel")
        rw, rh, rctype, rows = read_png(path)
        self.assertEqual((rw, rh, rctype), (w, h, 6), label + " IHDR/decode mismatch")
        self.assertIsNotNone(rows, label + " must be non-interlaced 8-bit RGBA")
        return w, h, rows

    def _assert_sprite_contract(self, path, name, expected_size):
        w, h, rows = self._load_rgba8(path, name)
        self.assertEqual((w, h), expected_size, name + " exact pixel size")
        clear, solid = alpha_stats(rows, w)
        self.assertGreater(clear, 0.05, name + " needs a transparent background")
        self.assertGreater(solid, 0.02, name + " looks empty")
        for corner in (rows[0][3], rows[0][-1], rows[-1][3], rows[-1][-1]):
            self.assertLess(corner, 16, name + " corners must be transparent")
        center = _subject_bbox_center(rows, w, h)
        self.assertIsNotNone(center, name + " has no visible subject")
        cx, cy = center
        self.assertLessEqual(
            abs(cx - 0.5),
            CENTER_TOLERANCE,
            "%s subject not centred horizontally (cx=%.3f)" % (name, cx),
        )
        self.assertLessEqual(
            abs(cy - 0.5),
            CENTER_TOLERANCE,
            "%s subject not centred vertically (cy=%.3f)" % (name, cy),
        )

    def test_sizes_and_format(self):
        self.assertTrue(os.path.isfile(BUILD_SCRIPT), "missing " + BUILD_SCRIPT)
        with open(BUILD_SCRIPT, encoding="utf-8") as f:
            src = f.read()
        for token in ("STYLE", "BUILDERS", "SEED"):
            self.assertIn(token, src, "build_bullets.py must define " + token)

        for key, expected_size in EXPECTED_SPRITES.items():
            with self.subTest(asset=key):
                path = os.path.join(self.out, key + ".png")
                self._assert_sprite_contract(path, key, expected_size)

        sheet_path = os.path.join(self.out, CONTACT_SHEET_FILENAME)
        sw, sh, rows = self._load_rgba8(sheet_path, CONTACT_SHEET_FILENAME)
        self.assertGreaterEqual(sw, 640, "bullets_contact width too small")
        self.assertGreaterEqual(sh, 300, "bullets_contact height too small")
        self.assertLessEqual(sw * sh, 4096 * 4096, "bullets_contact area limit")
        _, solid = alpha_stats(rows, sw)
        self.assertGreater(solid, 0.5, "bullets_contact should be filled")

    def test_keys_resolve(self):
        self.assertTrue(os.path.isdir(LEVEL4_DIR), "missing assets/level4 directory")
        for key, expected_size in EXPECTED_SPRITES.items():
            filename = key + ".png"
            with self.subTest(key=key):
                resolved = _scan_dir_for_png(LEVEL4_DIR, filename)
                self.assertIsNotNone(
                    resolved,
                    f"{key} did not resolve as {filename} under res://assets/level4",
                )
                expected_path = os.path.join(LEVEL4_DIR, filename)
                self.assertEqual(os.path.abspath(resolved), os.path.abspath(expected_path))
                self._assert_sprite_contract(resolved, key, expected_size)

        committed_sheet = os.path.join(LEVEL4_DIR, CONTACT_SHEET_FILENAME)
        sw, sh, _ = self._load_rgba8(committed_sheet, CONTACT_SHEET_FILENAME)
        self.assertGreaterEqual(sw, 640, "committed bullets_contact width too small")
        self.assertGreaterEqual(sh, 300, "committed bullets_contact height too small")


def sizes_and_format():
    """Alias entry point for AC-001."""
    Level4Bullets.setUpClass()
    try:
        suite = unittest.TestSuite([Level4Bullets("test_sizes_and_format")])
        result = unittest.TestResult()
        suite.run(result)
        if not result.wasSuccessful():
            details = "\n".join(tb for _, tb in result.failures + result.errors)
            raise AssertionError(details)
    finally:
        Level4Bullets.tearDownClass()


def keys_resolve():
    """Alias entry point for AC-002."""
    suite = unittest.TestSuite([Level4Bullets("test_keys_resolve")])
    result = unittest.TestResult()
    suite.run(result)
    if not result.wasSuccessful():
        details = "\n".join(tb for _, tb in result.failures + result.errors)
        raise AssertionError(details)


if __name__ == "__main__":
    unittest.main()
