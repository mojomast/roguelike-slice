"""Acceptance tests for assets/level4/setpieces/ (ART-L4FX, stdlib only).

Run from the repo root:
    timeout 1500 python3 -m unittest tests.assets.test_level4_setpieces -v
"""
import os
import re
import shutil
import struct
import subprocess
import tempfile
import unittest

from tests.assets.audition_check import alpha_stats, read_png

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SETPIECES_DIR = os.path.join(ROOT, "assets", "level4", "setpieces")
SKIN_TRES = os.path.join(ROOT, "data", "art", "toon_cel.tres")

RENDER_TIMEOUT_S = 1200

EXPECTED_SPRITES = {
    "ink_fall": (192, 480),
    "stage_curtain": (256, 192),
    "paint_drip_cluster": (240, 160),
    "balloon_bunch": (128, 128),
    "candy_arch": (320, 240),
}

CONTACT_SHEET_MIN_SIZE = (1280, 720)
CONTACT_SHEET_MAX_AREA = 4096 * 4096
SUBJECT_ALPHA_MIN = 32
CENTER_TOLERANCE = 0.15


def _png_ihdr(path):
    with open(path, "rb") as f:
        header = f.read(33)
    if header[:8] != b"\x89PNG\r\n\x1a\n" or header[12:16] != b"IHDR":
        raise ValueError("invalid PNG header: " + path)
    w, h, depth, ctype = struct.unpack(">IIBB", header[16:26])
    return w, h, depth, ctype


def _subject_bbox_center(rows, w, h):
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


def _parse_skin_folders(tres_path):
    """Extract root_dir and search_dirs from a SkinDef .tres file in search order."""
    with open(tres_path, encoding="utf-8") as f:
        text = f.read()
    folders = []
    m_root = re.search(r'root_dir\s*=\s*"([^"]+)"', text)
    if m_root and m_root.group(1):
        folders.append(m_root.group(1))
    m_search = re.search(r"search_dirs\s*=\s*PackedStringArray\(([^)]*)\)", text)
    if m_search:
        folders.extend(re.findall(r'"([^"]+)"', m_search.group(1)))
    return folders


def _find_in_skin_folders(folders, filename):
    """Match SkinDef._scan_dir recursive resolution (skipping dot/underscore dirs)."""
    for res_dir in folders:
        if not res_dir.startswith("res://"):
            continue
        base = os.path.join(ROOT, res_dir[len("res://"):])
        if not os.path.isdir(base):
            continue
        for dirpath, dirnames, filenames in os.walk(base):
            dirnames[:] = sorted(
                d for d in dirnames if not d.startswith(".") and not d.startswith("_")
            )
            if filename in filenames:
                return os.path.join(dirpath, filename)
    return None


class Level4Setpieces(unittest.TestCase):
    """Contract acceptance tests for ART-L4FX."""

    @classmethod
    def setUpClass(cls):
        script = os.path.join(SETPIECES_DIR, "build.py")
        if os.environ.get("LEVEL4_SKIP_RENDER") == "1":
            cls.out = SETPIECES_DIR
            cls._tmp = None
            return
        if not os.path.isfile(script):
            raise AssertionError("missing " + script)
        blender = os.environ.get("BLENDER") or shutil.which("blender")
        if not blender:
            raise AssertionError("blender not found (set BLENDER)")
        cls._tmp = tempfile.mkdtemp(prefix="level4-setpieces-")
        cls.out = cls._tmp
        proc = subprocess.run(
            [blender, "-b", "--factory-startup", "-noaudio", "-P", script],
            cwd=ROOT,
            env=dict(os.environ, LEVEL4_OUT=cls._tmp),
            capture_output=True,
            text=True,
            timeout=RENDER_TIMEOUT_S,
        )
        log = proc.stdout[-4000:] + proc.stderr[-4000:]
        if proc.returncode != 0 or "Traceback" in proc.stdout + proc.stderr:
            raise AssertionError(
                "build.py failed (rc=%s):\n%s" % (proc.returncode, log)
            )

    @classmethod
    def tearDownClass(cls):
        if getattr(cls, "_tmp", None):
            shutil.rmtree(cls._tmp, ignore_errors=True)

    def _check_rgba8(self, path, name):
        self.assertTrue(os.path.isfile(path), "missing " + path)
        w, h, depth, ctype = _png_ihdr(path)
        self.assertEqual(ctype, 6, name + " must be RGBA (PNG color type 6)")
        self.assertEqual(depth, 8, name + " must be 8-bit RGBA")
        rw, rh, rctype, rows = read_png(path)
        self.assertEqual((rw, rh, rctype), (w, h, 6))
        self.assertIsNotNone(rows, name + " must be non-interlaced RGBA")
        return w, h, rows

    def test_sizes_and_format(self):
        build_py = os.path.join(SETPIECES_DIR, "build.py")
        self.assertTrue(os.path.isfile(build_py), "missing assets/level4/setpieces/build.py")
        with open(build_py, encoding="utf-8") as f:
            src = f.read()
        for token in ("neon_style", "STYLE", "ASSETS", "BUILDERS"):
            self.assertIn(token, src, "build.py must define/use " + token)

        for name, expected_size in EXPECTED_SPRITES.items():
            with self.subTest(asset=name):
                path = os.path.join(self.out, name + ".png")
                w, h, rows = self._check_rgba8(path, name)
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

        sheet_path = os.path.join(self.out, "contact_sheet.png")
        sw, sh, _ = self._check_rgba8(sheet_path, "contact_sheet")
        self.assertGreaterEqual(sw, CONTACT_SHEET_MIN_SIZE[0], "contact_sheet width")
        self.assertGreaterEqual(sh, CONTACT_SHEET_MIN_SIZE[1], "contact_sheet height")
        self.assertLessEqual(sw * sh, CONTACT_SHEET_MAX_AREA, "contact_sheet area limit")

    def test_keys_resolve(self):
        self.assertTrue(os.path.isfile(SKIN_TRES), "missing " + SKIN_TRES)
        folders = _parse_skin_folders(SKIN_TRES)
        self.assertIn("res://assets/level4", folders, "toon_cel.tres must search res://assets/level4")

        for key, expected_size in EXPECTED_SPRITES.items():
            with self.subTest(key=key):
                resolved = _find_in_skin_folders(folders, key + ".png")
                expected_path = os.path.join(SETPIECES_DIR, key + ".png")
                self.assertEqual(
                    resolved,
                    expected_path,
                    f"{key} must resolve to {expected_path}",
                )
                w, h, _ = self._check_rgba8(resolved, key)
                self.assertEqual((w, h), expected_size, key + " committed size")

        committed_sheet = os.path.join(SETPIECES_DIR, "contact_sheet.png")
        sw, sh, _ = self._check_rgba8(committed_sheet, "contact_sheet")
        self.assertGreaterEqual(sw, CONTACT_SHEET_MIN_SIZE[0])
        self.assertGreaterEqual(sh, CONTACT_SHEET_MIN_SIZE[1])


def sizes_and_format():
    """Alias entry point for AC-001."""
    suite = unittest.TestSuite([Level4Setpieces("test_sizes_and_format")])
    result = unittest.TestResult()
    suite.run(result)
    if not result.wasSuccessful():
        details = "\n".join(tb for _, tb in result.failures + result.errors)
        raise AssertionError(details)


def keys_resolve():
    """Alias entry point for AC-002."""
    suite = unittest.TestSuite([Level4Setpieces("test_keys_resolve")])
    result = unittest.TestResult()
    suite.run(result)
    if not result.wasSuccessful():
        details = "\n".join(tb for _, tb in result.failures + result.errors)
        raise AssertionError(details)


if __name__ == "__main__":
    unittest.main()
