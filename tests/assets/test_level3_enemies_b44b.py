"""Acceptance tests for Level 3 blood-level enemies batch b44b (ART-L3E10, stdlib only).

Run from the repo root:
    timeout 1500 python3 -m unittest tests.assets.test_level3_enemies_b44b -v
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
LEVEL3_DIR = os.path.join(ROOT, "assets", "level3")
EXTRAS_DIR = os.path.join(ROOT, "assets", "level1", "extras")
BUILD_SCRIPT = os.path.join(LEVEL3_DIR, "build_enemies_b44b.py")
BLOOD_SKIN_TRES = os.path.join(ROOT, "data", "art", "blood_flesh.tres")
NEON_SKIN_TRES = os.path.join(ROOT, "data", "art", "neon_synthwave.tres")

RENDER_TIMEOUT_S = 1200

EXPECTED_SPRITES = {
    "enemy_mast_cell": (48, 48),
    "enemy_dendritic_cell": (50, 44),
}
CONTACT_SHEET_FILENAME = "enemies_b44b_contact.png"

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


def _parse_search_dirs(tres_path):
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


class Level3EnemiesB44b(unittest.TestCase):
    """Contract checks for ART-L3E10 blood-level enemy sprites."""

    @classmethod
    def setUpClass(cls):
        if os.environ.get("LEVEL3_SKIP_RENDER") == "1":
            cls.out = LEVEL3_DIR
            cls.extras_out = EXTRAS_DIR
            cls._tmp = None
            return
        if not os.path.isfile(BUILD_SCRIPT):
            raise AssertionError("missing " + BUILD_SCRIPT)
        blender = os.environ.get("BLENDER") or shutil.which("blender")
        if not blender:
            raise AssertionError("blender not found (set BLENDER)")
        cls._tmp = tempfile.mkdtemp(prefix="level3-enemies-b44b-")
        cls.out = cls._tmp
        cls.extras_out = os.path.join(cls._tmp, "extras")
        proc = subprocess.run(
            [blender, "-b", "--factory-startup", "-noaudio", "-P", BUILD_SCRIPT],
            cwd=ROOT,
            env=dict(os.environ, LEVEL3_OUT=cls._tmp, LEVEL1_EXTRAS_OUT=cls.extras_out),
            capture_output=True,
            text=True,
            timeout=RENDER_TIMEOUT_S,
        )
        log = proc.stdout[-4000:] + proc.stderr[-4000:]
        if proc.returncode != 0 or "Traceback" in proc.stdout + proc.stderr:
            raise AssertionError(
                "build_enemies_b44b.py failed (rc=%s):\n%s" % (proc.returncode, log)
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
        for token in ("STYLE", "BUILDERS", "SEED", "build_enemies"):
            self.assertIn(token, src, "build_enemies_b44b.py must reference " + token)

        for key, expected_size in EXPECTED_SPRITES.items():
            with self.subTest(asset=key):
                l3_path = os.path.join(self.out, key + ".png")
                ex_path = os.path.join(self.extras_out, key + ".png")
                self._assert_sprite_contract(l3_path, key + " (level3)", expected_size)
                self._assert_sprite_contract(ex_path, key + " (extras)", expected_size)
                with open(l3_path, "rb") as f1, open(ex_path, "rb") as f2:
                    self.assertEqual(
                        f1.read(),
                        f2.read(),
                        key + " rendered level3 and extras copies must match",
                    )

        sheet_path = os.path.join(self.out, CONTACT_SHEET_FILENAME)
        sw, sh, rows = self._load_rgba8(sheet_path, CONTACT_SHEET_FILENAME)
        self.assertGreaterEqual(sw, 640, "enemies_b44b_contact width too small")
        self.assertGreaterEqual(sh, 300, "enemies_b44b_contact height too small")
        self.assertLessEqual(sw * sh, 4096 * 4096, "enemies_b44b_contact area limit")
        _, solid = alpha_stats(rows, sw)
        self.assertGreater(solid, 0.5, "enemies_b44b_contact should be filled")

    def test_keys_resolve(self):
        self.assertTrue(os.path.isdir(LEVEL3_DIR), "missing assets/level3 directory")
        self.assertTrue(os.path.isdir(EXTRAS_DIR), "missing assets/level1/extras directory")
        self.assertTrue(os.path.isfile(BLOOD_SKIN_TRES), "missing " + BLOOD_SKIN_TRES)
        self.assertTrue(os.path.isfile(NEON_SKIN_TRES), "missing " + NEON_SKIN_TRES)

        blood_dirs = _parse_search_dirs(BLOOD_SKIN_TRES)
        neon_dirs = _parse_search_dirs(NEON_SKIN_TRES)

        for key, expected_size in EXPECTED_SPRITES.items():
            filename = key + ".png"
            with self.subTest(key=key):
                l3_resolved = _find_in_res_dirs(blood_dirs, filename)
                self.assertIsNotNone(
                    l3_resolved,
                    f"{key} did not resolve under blood_flesh search dirs ({blood_dirs})",
                )
                self.assertEqual(
                    os.path.abspath(l3_resolved),
                    os.path.abspath(os.path.join(LEVEL3_DIR, filename)),
                )
                self._assert_sprite_contract(l3_resolved, key + " (level3)", expected_size)

                ex_resolved = _find_in_res_dirs(neon_dirs, filename)
                self.assertIsNotNone(
                    ex_resolved,
                    f"{key} did not resolve under neon_synthwave search dirs ({neon_dirs})",
                )
                self.assertEqual(
                    os.path.abspath(ex_resolved),
                    os.path.abspath(os.path.join(EXTRAS_DIR, filename)),
                )
                self._assert_sprite_contract(ex_resolved, key + " (extras)", expected_size)

                with open(l3_resolved, "rb") as f1, open(ex_resolved, "rb") as f2:
                    self.assertEqual(
                        f1.read(),
                        f2.read(),
                        key + " committed level3 and extras copies must match",
                    )

        committed_sheet = os.path.join(LEVEL3_DIR, CONTACT_SHEET_FILENAME)
        sw, sh, _ = self._load_rgba8(committed_sheet, CONTACT_SHEET_FILENAME)
        self.assertGreaterEqual(sw, 640, "committed enemies_b44b_contact width too small")
        self.assertGreaterEqual(sh, 300, "committed enemies_b44b_contact height too small")


def sizes_and_format():
    """Alias entry point for AC-001."""
    Level3EnemiesB44b.setUpClass()
    try:
        suite = unittest.TestSuite([Level3EnemiesB44b("test_sizes_and_format")])
        result = unittest.TestResult()
        suite.run(result)
        if not result.wasSuccessful():
            details = "\n".join(tb for _, tb in result.failures + result.errors)
            raise AssertionError(details)
    finally:
        Level3EnemiesB44b.tearDownClass()


def keys_resolve():
    """Alias entry point for AC-002."""
    suite = unittest.TestSuite([Level3EnemiesB44b("test_keys_resolve")])
    result = unittest.TestResult()
    suite.run(result)
    if not result.wasSuccessful():
        details = "\n".join(tb for _, tb in result.failures + result.errors)
        raise AssertionError(details)


if __name__ == "__main__":
    unittest.main()
