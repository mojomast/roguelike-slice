"""Acceptance tests for Level 4 toon/cel enemies batch E2 (ART-L4E2, stdlib only).

Checks enemy_paint_can, enemy_comic_bubble and enemy_balloon_bomber in both
assets/level4/ and assets/level1/extras/, plus assets/level4/enemies_b_contact.png.

Run from the repo root:
    timeout 1500 python3 -m unittest tests.assets.test_level4_enemies_b -v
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
LEVEL4_DIR = os.path.join(ROOT, "assets", "level4")
EXTRAS_DIR = os.path.join(ROOT, "assets", "level1", "extras")
BUILD_SCRIPT = os.path.join(LEVEL4_DIR, "build_enemies_b.py")
NEON_SKIN_TRES = os.path.join(ROOT, "data", "art", "neon_synthwave.tres")

RENDER_TIMEOUT_S = 1200

EXPECTED_SPRITES = {
    "enemy_paint_can": (48, 44),
    "enemy_comic_bubble": (48, 44),
    "enemy_balloon_bomber": (48, 44),
}
CONTACT_SHEET_FILENAME = "enemies_b_contact.png"

SUBJECT_ALPHA_MIN = 32
CENTER_TOLERANCE = 0.15
CONTACT_MIN_SIZE = (640, 320)
CONTACT_MAX_AREA = 4096 * 4096


def _read_png_ihdr(path):
    """Return (width, height, bit_depth, color_type) from a PNG IHDR chunk."""
    with open(path, "rb") as f:
        header = f.read(33)
    if header[:8] != b"\x89PNG\r\n\x1a\n" or header[12:16] != b"IHDR":
        raise ValueError("not a valid PNG: " + path)
    w, h, depth, ctype, _, _, _ = struct.unpack(">IIBBBBB", header[16:29])
    return w, h, depth, ctype


def _subject_bbox_center(rows, w, h):
    """Return normalized (cx, cy) of the visible subject bounding box."""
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


def _parse_search_dirs(tres_path):
    """Parse root_dir and search_dirs entries in SkinDef search order."""
    with open(tres_path, encoding="utf-8") as f:
        text = f.read()
    dirs = []
    m_root = re.search(r'root_dir\s*=\s*"([^"]+)"', text)
    if m_root:
        dirs.append(m_root.group(1))
    m_search = re.search(r"search_dirs\s*=\s*PackedStringArray\(([^)]*)\)", text)
    if m_search:
        dirs.extend(re.findall(r'"([^"]+)"', m_search.group(1)))
    return dirs


def _find_in_res_dirs(res_dirs, filename):
    for res_dir in res_dirs:
        if not res_dir.startswith("res://"):
            continue
        base = os.path.join(ROOT, res_dir[len("res://"):])
        found = _scan_dir_for_png(base, filename)
        if found:
            return found
    return None


class Level4EnemiesB(unittest.TestCase):
    """Contract checks for ART-L4E2 toon/cel enemy sprites."""

    @classmethod
    def setUpClass(cls):
        if os.environ.get("LEVEL4_SKIP_RENDER") == "1":
            cls.out = LEVEL4_DIR
            cls.extras_out = EXTRAS_DIR
            cls._tmp = None
            return
        if not os.path.isfile(BUILD_SCRIPT):
            raise AssertionError("missing " + BUILD_SCRIPT)
        blender = os.environ.get("BLENDER") or shutil.which("blender")
        if not blender:
            raise AssertionError("blender not found (set BLENDER)")
        cls._tmp = tempfile.mkdtemp(prefix="level4-enemies-b-")
        cls.out = cls._tmp
        cls.extras_out = os.path.join(cls._tmp, "extras")
        proc = subprocess.run(
            [blender, "-b", "--factory-startup", "-noaudio", "-P", BUILD_SCRIPT],
            cwd=ROOT,
            env=dict(os.environ, LEVEL4_OUT=cls._tmp, LEVEL1_EXTRAS_OUT=cls.extras_out),
            capture_output=True,
            text=True,
            timeout=RENDER_TIMEOUT_S,
        )
        log = proc.stdout[-4000:] + proc.stderr[-4000:]
        if proc.returncode != 0 or "Traceback" in proc.stdout + proc.stderr:
            raise AssertionError(
                "build_enemies_b.py failed (rc=%s):\n%s" % (proc.returncode, log)
            )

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
        for token in ("STYLE", "BUILDERS", "SEED", "toon_cel_helpers", "level3_png_helpers"):
            self.assertIn(token, src, "build_enemies_b.py must reference " + token)

        for key, expected_size in EXPECTED_SPRITES.items():
            with self.subTest(asset=key):
                l4_path = os.path.join(self.out, key + ".png")
                ex_path = os.path.join(self.extras_out, key + ".png")
                self._assert_sprite_contract(l4_path, key + " (level4)", expected_size)
                self._assert_sprite_contract(ex_path, key + " (extras)", expected_size)
                with open(l4_path, "rb") as f4, open(ex_path, "rb") as f1:
                    self.assertEqual(
                        f4.read(),
                        f1.read(),
                        key + " rendered level4 and extras copies must match",
                    )

        sheet_path = os.path.join(self.out, CONTACT_SHEET_FILENAME)
        sw, sh, rows = self._load_rgba8(sheet_path, CONTACT_SHEET_FILENAME)
        self.assertGreaterEqual(sw, CONTACT_MIN_SIZE[0], "enemies_b_contact width too small")
        self.assertGreaterEqual(sh, CONTACT_MIN_SIZE[1], "enemies_b_contact height too small")
        self.assertLessEqual(sw * sh, CONTACT_MAX_AREA, "enemies_b_contact area limit")
        _, solid = alpha_stats(rows, sw)
        self.assertGreater(solid, 0.5, "enemies_b_contact should be filled")

    def test_keys_resolve(self):
        self.assertTrue(os.path.isdir(LEVEL4_DIR), "missing assets/level4 directory")
        for key, expected_size in EXPECTED_SPRITES.items():
            filename = key + ".png"
            with self.subTest(location="level4", key=key):
                resolved = _scan_dir_for_png(LEVEL4_DIR, filename)
                self.assertIsNotNone(resolved, key + " did not resolve under assets/level4")
                self.assertEqual(
                    os.path.abspath(resolved),
                    os.path.abspath(os.path.join(LEVEL4_DIR, filename)),
                )
                w, h, _ = self._load_rgba8(resolved, "level4:" + key)
                self.assertEqual((w, h), expected_size, "level4:" + key + " resolved size")

        self.assertTrue(os.path.isfile(NEON_SKIN_TRES), "missing data/art/neon_synthwave.tres")
        folders = _parse_search_dirs(NEON_SKIN_TRES)
        self.assertIn(
            "res://assets/level1/extras",
            folders,
            "neon_synthwave skin must search res://assets/level1/extras",
        )
        for key, expected_size in EXPECTED_SPRITES.items():
            filename = key + ".png"
            with self.subTest(location="neon_synthwave", key=key):
                resolved = _find_in_res_dirs(folders, filename)
                self.assertIsNotNone(resolved, key + " did not resolve in neon_synthwave")
                self.assertEqual(
                    os.path.abspath(resolved),
                    os.path.abspath(os.path.join(EXTRAS_DIR, filename)),
                )
                w, h, _ = self._load_rgba8(resolved, "neon_synthwave:" + key)
                self.assertEqual((w, h), expected_size, "neon_synthwave:" + key + " resolved size")

        committed_sheet = os.path.join(LEVEL4_DIR, CONTACT_SHEET_FILENAME)
        sw, sh, _ = self._load_rgba8(committed_sheet, CONTACT_SHEET_FILENAME)
        self.assertGreaterEqual(sw, CONTACT_MIN_SIZE[0], "committed contact width too small")
        self.assertGreaterEqual(sh, CONTACT_MIN_SIZE[1], "committed contact height too small")


def sizes_and_format():
    """Alias entry point for AC-001."""
    Level4EnemiesB.setUpClass()
    try:
        suite = unittest.TestSuite([Level4EnemiesB("test_sizes_and_format")])
        result = unittest.TestResult()
        suite.run(result)
        if not result.wasSuccessful():
            details = "\n".join(tb for _, tb in result.failures + result.errors)
            raise AssertionError(details)
    finally:
        Level4EnemiesB.tearDownClass()


def keys_resolve():
    """Alias entry point for AC-002."""
    suite = unittest.TestSuite([Level4EnemiesB("test_keys_resolve")])
    result = unittest.TestResult()
    suite.run(result)
    if not result.wasSuccessful():
        details = "\n".join(tb for _, tb in result.failures + result.errors)
        raise AssertionError(details)


if __name__ == "__main__":
    unittest.main()
