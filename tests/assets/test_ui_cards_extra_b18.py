"""Acceptance tests for assets/level1/ui_cards_extra/ B18 icons (ART-ICONS2, stdlib only).

Run from the repo root:
    timeout 1500 python3 -m unittest tests.assets.test_ui_cards_extra_b18 -v
"""
import os
import re
import shutil
import struct
import subprocess
import sys
import tempfile
import unittest

from tests.assets.audition_check import alpha_stats, read_png

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
L1 = os.path.join(ROOT, "assets", "level1")
EXTRA_DIR = os.path.join(L1, "ui_cards_extra")
SKIN_TRES = os.path.join(ROOT, "data", "art", "neon_synthwave.tres")

sys.path.insert(0, os.path.join(L1, "_shared"))
import level1_assets  # noqa: E402

RENDER_TIMEOUT_S = 1200

EXPECTED_ICONS = {
    "mut_bank_shot": (96, 96),
    "mut_mine_layer": (96, 96),
    "mut_wave_shot": (96, 96),
    "mut_bullet_eater": (96, 96),
    "mut_steady_hands": (96, 96),
    "mut_hive_mind": (96, 96),
}

CONTACT_SHEET_NAME = "contact_sheet_b18"

SUBJECT_ALPHA_MIN = 32
CENTER_TOLERANCE = 0.15


def _png_bit_depth(path):
    with open(path, "rb") as f:
        header = f.read(33)
    if header[:8] != b"\x89PNG\r\n\x1a\n" or header[12:16] != b"IHDR":
        raise ValueError("invalid PNG header: " + path)
    _, _, depth, ctype = struct.unpack(">IIBB", header[16:26])
    return depth, ctype


def _subject_bbox_center(rows, w, h):
    xs = []
    ys = []
    for y, row in enumerate(rows):
        for x in range(w):
            if row[x * 4 + 3] >= SUBJECT_ALPHA_MIN:
                xs.append(x)
                ys.append(y)
    if not xs:
        return None
    cx = ((min(xs) + max(xs)) * 0.5) / float(w)
    cy = ((min(ys) + max(ys)) * 0.5) / float(h)
    return cx, cy


def _parse_search_dirs(tres_path):
    with open(tres_path, encoding="utf-8") as f:
        text = f.read()
    m = re.search(r"search_dirs\s*=\s*PackedStringArray\(([^)]*)\)", text)
    if not m:
        return []
    return re.findall(r'"([^"]+)"', m.group(1))


def _find_in_search_dirs(search_dirs, filename):
    for res_dir in search_dirs:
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


class UiCardsExtraB18(unittest.TestCase):
    """Acceptance checks for B18 icons in assets/level1/ui_cards_extra/."""

    @classmethod
    def setUpClass(cls):
        script = os.path.join(EXTRA_DIR, "build_b18.py")
        if os.environ.get("LEVEL1_SKIP_RENDER") == "1":
            cls.out = EXTRA_DIR
            cls._tmp = None
            return
        if not os.path.isfile(script):
            raise AssertionError("missing " + script)
        blender = os.environ.get("BLENDER") or shutil.which("blender")
        if not blender:
            raise AssertionError("blender not found (set BLENDER)")
        cls._tmp = tempfile.mkdtemp(prefix="level1-ui-cards-extra-b18-")
        cls.out = cls._tmp
        proc = subprocess.run(
            [blender, "-b", "--factory-startup", "-noaudio", "-P", script],
            cwd=ROOT,
            env=dict(os.environ, LEVEL1_OUT=cls._tmp),
            capture_output=True,
            text=True,
            timeout=RENDER_TIMEOUT_S,
        )
        log = proc.stdout[-4000:] + proc.stderr[-4000:]
        if proc.returncode != 0 or "Traceback" in proc.stdout + proc.stderr:
            raise AssertionError("build_b18.py failed (rc=%s):\n%s" % (proc.returncode, log))

    @classmethod
    def tearDownClass(cls):
        if getattr(cls, "_tmp", None):
            shutil.rmtree(cls._tmp, ignore_errors=True)

    def _check_rgba8(self, path, name):
        self.assertTrue(os.path.isfile(path), "missing " + path)
        depth, ctype = _png_bit_depth(path)
        self.assertEqual(ctype, 6, name + " must be RGBA (PNG color type 6)")
        self.assertEqual(depth, 8, name + " must be 8-bit RGBA")
        w, h, rctype, rows = read_png(path)
        self.assertEqual(rctype, 6, name + " must be RGBA")
        self.assertIsNotNone(rows, name + " must be non-interlaced RGBA")
        return w, h, rows

    def test_sizes_and_format(self):
        build_py = os.path.join(EXTRA_DIR, "build_b18.py")
        self.assertTrue(os.path.isfile(build_py), "missing " + build_py)
        with open(build_py, encoding="utf-8") as f:
            src = f.read()
        for token in ("level1_assets", "neon_style", "ui_cards", "STYLE", "BUILDERS"):
            self.assertIn(token, src, "build_b18.py must use " + token)

        for name, expected_size in EXPECTED_ICONS.items():
            with self.subTest(asset=name):
                path = os.path.join(self.out, level1_assets.filename(name))
                w, h, rows = self._check_rgba8(path, name)
                self.assertEqual((w, h), expected_size, name + " size")
                clear, solid = alpha_stats(rows, w)
                self.assertGreater(clear, 0.05, name + " needs a transparent background")
                self.assertGreater(solid, 0.01, name + " looks empty")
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

        sheet_path = os.path.join(self.out, level1_assets.filename(CONTACT_SHEET_NAME))
        sw, sh, _ = self._check_rgba8(sheet_path, CONTACT_SHEET_NAME)
        mw, mh = level1_assets.CONTACT_SHEET["size"]
        self.assertGreaterEqual(sw, mw, "contact_sheet_b18 width below minimum")
        self.assertGreaterEqual(sh, mh, "contact_sheet_b18 height below minimum")
        self.assertLessEqual(sw * sh, 4096 * 4096, "contact_sheet_b18 too large")

    def test_keys_resolve(self):
        self.assertTrue(os.path.isfile(SKIN_TRES), "missing " + SKIN_TRES)
        search_dirs = _parse_search_dirs(SKIN_TRES)
        self.assertIn("res://assets/level1", search_dirs)
        for key, expected_size in EXPECTED_ICONS.items():
            with self.subTest(key=key):
                resolved = _find_in_search_dirs(search_dirs, key + ".png")
                self.assertIsNotNone(
                    resolved, key + " did not resolve in neon_synthwave search_dirs"
                )
                self.assertTrue(os.path.isfile(resolved), "resolved file missing: " + str(resolved))
                self.assertEqual(
                    os.path.abspath(resolved),
                    os.path.abspath(os.path.join(EXTRA_DIR, key + ".png")),
                    key + " resolved to unexpected location",
                )
                w, h, _ = self._check_rgba8(resolved, key)
                self.assertEqual((w, h), expected_size, key + " committed size")

        committed_sheet = os.path.join(EXTRA_DIR, CONTACT_SHEET_NAME + ".png")
        sw, sh, _ = self._check_rgba8(committed_sheet, CONTACT_SHEET_NAME)
        mw, mh = level1_assets.CONTACT_SHEET["size"]
        self.assertGreaterEqual(sw, mw, "committed contact_sheet_b18 width below minimum")
        self.assertGreaterEqual(sh, mh, "committed contact_sheet_b18 height below minimum")


def sizes_and_format():
    """Alias entry point for AC-001."""
    suite = unittest.TestSuite([UiCardsExtraB18("test_sizes_and_format")])
    result = unittest.TestResult()
    suite.run(result)
    if not result.wasSuccessful():
        details = "\n".join(tb for _, tb in result.failures + result.errors)
        raise AssertionError(details)


def keys_resolve():
    """Alias entry point for AC-002."""
    suite = unittest.TestSuite([UiCardsExtraB18("test_keys_resolve")])
    result = unittest.TestResult()
    suite.run(result)
    if not result.wasSuccessful():
        details = "\n".join(tb for _, tb in result.failures + result.errors)
        raise AssertionError(details)


if __name__ == "__main__":
    unittest.main()
