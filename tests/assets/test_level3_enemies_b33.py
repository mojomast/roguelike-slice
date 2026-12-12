"""Acceptance tests for Level 3 blood-level enemies batch 33 (ART-L3E4, stdlib only).

Run from the repo root:
    timeout 1500 python3 -m unittest tests.assets.test_level3_enemies_b33 -v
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
L1_EXTRAS_DIR = os.path.join(ROOT, "assets", "level1", "extras")
L1_SKIN_TRES = os.path.join(ROOT, "data", "art", "neon_synthwave.tres")
BUILD_SCRIPT = os.path.join(LEVEL3_DIR, "build_enemies_b33.py")

RENDER_TIMEOUT_S = 1200

EXPECTED_SPRITES = {
    "enemy_antibody": (56, 56),
    "enemy_tapeworm_head": (72, 48),
}
CONTACT_SHEET_FILENAME = "enemies_b33_contact.png"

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
    m = re.search(r"search_dirs\s*=\s*PackedStringArray\(([^)]*)\)", text)
    if not m:
        return []
    return re.findall(r'"([^"]+)"', m.group(1))


def _find_in_search_dirs(search_dirs, filename):
    """Resolve a filename across SkinDef search_dirs (matching SkinDef walk order)."""
    for res_dir in search_dirs:
        if not res_dir.startswith("res://"):
            continue
        base = os.path.join(ROOT, res_dir[len("res://"):])
        hit = _scan_dir_for_png(base, filename)
        if hit is not None:
            return hit
    return None


class Level3EnemiesB33(unittest.TestCase):
    """Contract checks for ART-L3E4 blood-level enemy sprites."""

    @classmethod
    def setUpClass(cls):
        if os.environ.get("LEVEL3_SKIP_RENDER") == "1":
            cls.out_l3 = LEVEL3_DIR
            cls.out_extras = L1_EXTRAS_DIR
            cls._tmp = None
            return
        if not os.path.isfile(BUILD_SCRIPT):
            raise AssertionError("missing " + BUILD_SCRIPT)
        blender = os.environ.get("BLENDER") or shutil.which("blender")
        if not blender:
            raise AssertionError("blender not found (set BLENDER)")
        cls._tmp = tempfile.mkdtemp(prefix="level3-enemies-b33-")
        cls.out_l3 = os.path.join(cls._tmp, "level3")
        cls.out_extras = os.path.join(cls._tmp, "extras")
        env = dict(
            os.environ,
            LEVEL3_OUT=cls.out_l3,
            LEVEL1_EXTRAS_OUT=cls.out_extras,
        )
        proc = subprocess.run(
            [blender, "-b", "--factory-startup", "-noaudio", "-P", BUILD_SCRIPT],
            cwd=ROOT,
            env=env,
            capture_output=True,
            text=True,
            timeout=RENDER_TIMEOUT_S,
        )
        log = proc.stdout[-4000:] + proc.stderr[-4000:]
        if proc.returncode != 0 or "Traceback" in proc.stdout + proc.stderr:
            raise AssertionError(
                "build_enemies_b33.py failed (rc=%s):\n%s" % (proc.returncode, log)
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
            self.assertIn(token, src, "build_enemies_b33.py must reference " + token)

        for key, expected_size in EXPECTED_SPRITES.items():
            filename = key + ".png"
            with self.subTest(asset="level3/" + key):
                l3_path = os.path.join(self.out_l3, filename)
                self._assert_sprite_contract(l3_path, "level3/" + key, expected_size)
            with self.subTest(asset="level1/extras/" + key):
                extras_path = os.path.join(self.out_extras, filename)
                self._assert_sprite_contract(extras_path, "level1/extras/" + key, expected_size)
            with open(os.path.join(self.out_l3, filename), "rb") as f_a, open(
                os.path.join(self.out_extras, filename), "rb"
            ) as f_b:
                self.assertEqual(
                    f_a.read(),
                    f_b.read(),
                    filename + " must match between level3 and level1/extras",
                )

        sheet_path = os.path.join(self.out_l3, CONTACT_SHEET_FILENAME)
        sw, sh, rows = self._load_rgba8(sheet_path, CONTACT_SHEET_FILENAME)
        self.assertGreaterEqual(sw, 640, "enemies_b33_contact width too small")
        self.assertGreaterEqual(sh, 300, "enemies_b33_contact height too small")
        self.assertLessEqual(sw * sh, 4096 * 4096, "enemies_b33_contact area limit")
        _, solid = alpha_stats(rows, sw)
        self.assertGreater(solid, 0.5, "enemies_b33_contact should be filled")

    def test_keys_resolve(self):
        self.assertTrue(os.path.isdir(LEVEL3_DIR), "missing assets/level3 directory")
        self.assertTrue(os.path.isdir(L1_EXTRAS_DIR), "missing assets/level1/extras directory")
        self.assertTrue(os.path.isfile(L1_SKIN_TRES), "missing " + L1_SKIN_TRES)

        search_dirs = _parse_search_dirs(L1_SKIN_TRES)
        self.assertIn("res://assets/level1/extras", search_dirs)

        for key, expected_size in EXPECTED_SPRITES.items():
            filename = key + ".png"
            expected_l3 = os.path.join(LEVEL3_DIR, filename)
            expected_extras = os.path.join(L1_EXTRAS_DIR, filename)

            with self.subTest(target="level3", key=key):
                resolved_l3 = _scan_dir_for_png(LEVEL3_DIR, filename)
                self.assertIsNotNone(
                    resolved_l3,
                    f"{key} did not resolve as {filename} under res://assets/level3",
                )
                self.assertEqual(os.path.abspath(resolved_l3), os.path.abspath(expected_l3))
                self._assert_sprite_contract(resolved_l3, "level3/" + key, expected_size)

            with self.subTest(target="neon_synthwave", key=key):
                resolved_l1 = _find_in_search_dirs(search_dirs, filename)
                self.assertIsNotNone(
                    resolved_l1,
                    f"{key} did not resolve as {filename} under neon_synthwave search_dirs",
                )
                self.assertEqual(os.path.abspath(resolved_l1), os.path.abspath(expected_extras))
                self._assert_sprite_contract(resolved_l1, "level1/extras/" + key, expected_size)

            with open(expected_l3, "rb") as f_a, open(expected_extras, "rb") as f_b:
                self.assertEqual(
                    f_a.read(),
                    f_b.read(),
                    filename + " committed copy must match between level3 and level1/extras",
                )

        committed_sheet = os.path.join(LEVEL3_DIR, CONTACT_SHEET_FILENAME)
        sw, sh, _ = self._load_rgba8(committed_sheet, CONTACT_SHEET_FILENAME)
        self.assertGreaterEqual(sw, 640, "committed enemies_b33_contact width too small")
        self.assertGreaterEqual(sh, 300, "committed enemies_b33_contact height too small")


def sizes_and_format():
    """Alias entry point for AC-001."""
    Level3EnemiesB33.setUpClass()
    try:
        suite = unittest.TestSuite([Level3EnemiesB33("test_sizes_and_format")])
        result = unittest.TestResult()
        suite.run(result)
        if not result.wasSuccessful():
            details = "\n".join(tb for _, tb in result.failures + result.errors)
            raise AssertionError(details)
    finally:
        Level3EnemiesB33.tearDownClass()


def keys_resolve():
    """Alias entry point for AC-002."""
    suite = unittest.TestSuite([Level3EnemiesB33("test_keys_resolve")])
    result = unittest.TestResult()
    suite.run(result)
    if not result.wasSuccessful():
        details = "\n".join(tb for _, tb in result.failures + result.errors)
        raise AssertionError(details)


if __name__ == "__main__":
    unittest.main()
