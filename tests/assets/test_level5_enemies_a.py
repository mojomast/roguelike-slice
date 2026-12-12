"""Acceptance tests for Level 5 biomech enemy sprites (ART-L5E1, stdlib only).

Run from the repo root:
    timeout 1500 python3 -m unittest tests.assets.test_level5_enemies_a -v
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
L5_DIR = os.path.join(ROOT, "assets", "level5")
L1_EXTRAS_DIR = os.path.join(ROOT, "assets", "level1", "extras")
BUILD_SCRIPT = os.path.join(L5_DIR, "build_enemies_a.py")
NEON_SKIN_TRES = os.path.join(ROOT, "data", "art", "neon_synthwave.tres")

EXPECTED_SIZE = (48, 44)
EXPECTED_CONTACT_SIZE = (760, 420)
ENEMY_KEYS = (
    "enemy_piston_crawler",
    "enemy_sinew_whip",
    "enemy_chrome_wasp",
)
CONTACT_NAME = "enemies_a_contact"

RENDER_TIMEOUT_S = 1200
SUBJECT_ALPHA_MIN = 32
CENTER_TOLERANCE = 0.15


def _read_png_ihdr(path):
    """Return (width, height, bit_depth, color_type) from a PNG IHDR chunk."""
    with open(path, "rb") as f:
        header = f.read(33)
    if header[:8] != b"\x89PNG\r\n\x1a\n" or header[12:16] != b"IHDR":
        raise ValueError("invalid PNG header: " + path)
    w, h, depth, ctype, _, _, _ = struct.unpack(">IIBBBBB", header[16:29])
    return w, h, depth, ctype


def _subject_bbox_center(rows, w, h):
    """Return normalized (cx, cy) of the visible subject bounding box."""
    min_x, max_x = w, -1
    min_y, max_y = h, -1
    for y, row in enumerate(rows):
        for x in range(w):
            if row[x * 4 + 3] >= SUBJECT_ALPHA_MIN:
                min_x = min(min_x, x)
                max_x = max(max_x, x)
                min_y = min(min_y, y)
                max_y = max(max_y, y)
    if max_x < min_x or max_y < min_y:
        return None
    return ((min_x + max_x) * 0.5 / float(w), (min_y + max_y) * 0.5 / float(h))


def _parse_own_folders(tres_path):
    """Return SkinDef own_folders() in search order: root_dir then search_dirs."""
    with open(tres_path, encoding="utf-8") as f:
        text = f.read()
    folders = []
    root_m = re.search(r'^root_dir\s*=\s*"([^"]+)"', text, re.MULTILINE)
    if root_m and root_m.group(1):
        folders.append(root_m.group(1))
    dirs_m = re.search(r"search_dirs\s*=\s*PackedStringArray\(([^)]*)\)", text)
    if dirs_m:
        folders.extend(re.findall(r'"([^"]+)"', dirs_m.group(1)))
    return folders


def _find_in_folders(folders, filename):
    """Resolve a filename across SkinDef folders using the same recursive walk order."""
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


class Level5EnemiesA(unittest.TestCase):
    """Contract checks for the ART-L5E1 enemy sprite deliverables."""

    @classmethod
    def setUpClass(cls):
        if os.environ.get("LEVEL5_SKIP_RENDER") == "1":
            cls.out = L5_DIR
            cls.extras_out = L1_EXTRAS_DIR
            cls._tmp = None
            return
        if not os.path.isfile(BUILD_SCRIPT):
            raise AssertionError("missing " + BUILD_SCRIPT)
        blender = os.environ.get("BLENDER") or shutil.which("blender")
        if not blender:
            raise AssertionError("blender not found (set BLENDER)")
        cls._tmp = tempfile.mkdtemp(prefix="level5-enemies-a-")
        cls.out = cls._tmp
        cls.extras_out = os.path.join(cls._tmp, "extras")
        proc = subprocess.run(
            [blender, "-b", "--factory-startup", "-noaudio", "-P", BUILD_SCRIPT],
            cwd=ROOT,
            env=dict(os.environ, LEVEL5_OUT=cls.out, LEVEL1_EXTRAS_OUT=cls.extras_out),
            capture_output=True,
            text=True,
            timeout=RENDER_TIMEOUT_S,
        )
        log = proc.stdout[-4000:] + proc.stderr[-4000:]
        if proc.returncode != 0 or "Traceback" in proc.stdout + proc.stderr:
            raise AssertionError("build_enemies_a.py failed (rc=%s):\n%s" % (proc.returncode, log))

    @classmethod
    def tearDownClass(cls):
        if getattr(cls, "_tmp", None):
            shutil.rmtree(cls._tmp, ignore_errors=True)

    def _check_rgba8(self, path, label):
        self.assertTrue(os.path.isfile(path), "missing " + label)
        w, h, depth, ctype = _read_png_ihdr(path)
        self.assertEqual(ctype, 6, label + " must be RGBA (PNG color type 6)")
        self.assertEqual(depth, 8, label + " must be 8-bit RGBA")
        rw, rh, rctype, rows = read_png(path)
        self.assertEqual((rw, rh, rctype), (w, h, 6), label + " IHDR/decoder mismatch")
        self.assertIsNotNone(rows, label + " must be non-interlaced RGBA")
        return w, h, rows

    def _check_subject_png(self, path, label, expected_size):
        w, h, rows = self._check_rgba8(path, label)
        self.assertEqual((w, h), expected_size, label + " exact pixel size")
        clear, solid = alpha_stats(rows, w)
        self.assertGreater(clear, 0.05, label + " needs a transparent background")
        self.assertGreater(solid, 0.02, label + " looks empty")
        corners = (rows[0][3], rows[0][-1], rows[-1][3], rows[-1][-1])
        for corner_alpha in corners:
            self.assertLess(corner_alpha, 16, label + " corners must be transparent")
        center = _subject_bbox_center(rows, w, h)
        self.assertIsNotNone(center, label + " has no visible subject")
        cx, cy = center
        self.assertAlmostEqual(
            cx,
            0.5,
            delta=CENTER_TOLERANCE,
            msg="%s subject not centred horizontally (cx=%.3f)" % (label, cx),
        )
        self.assertAlmostEqual(
            cy,
            0.5,
            delta=CENTER_TOLERANCE,
            msg="%s subject not centred vertically (cy=%.3f)" % (label, cy),
        )

    def test_sizes_and_format(self):
        self.assertTrue(os.path.isfile(BUILD_SCRIPT), "missing assets/level5/build_enemies_a.py")
        with open(BUILD_SCRIPT, encoding="utf-8") as f:
            src = f.read()
        for token in ("build_enemies.py", "neon_style", "ASSETS", "BUILDERS"):
            self.assertIn(token, src, "build_enemies_a.py must use " + token)

        for key in ENEMY_KEYS:
            rendered_level5 = os.path.join(self.out, key + ".png")
            rendered_extras = os.path.join(self.extras_out, key + ".png")
            committed_level5 = os.path.join(L5_DIR, key + ".png")
            committed_extras = os.path.join(L1_EXTRAS_DIR, key + ".png")
            for label, path in (
                ("rendered level5/" + key, rendered_level5),
                ("rendered level1/extras/" + key, rendered_extras),
                ("committed level5/" + key, committed_level5),
                ("committed level1/extras/" + key, committed_extras),
            ):
                with self.subTest(asset=label):
                    self._check_subject_png(path, label, EXPECTED_SIZE)
            for label, level5_path, extras_path in (
                ("rendered " + key, rendered_level5, rendered_extras),
                ("committed " + key, committed_level5, committed_extras),
            ):
                with self.subTest(asset=label + " identical copies"):
                    with open(level5_path, "rb") as f_l5, open(extras_path, "rb") as f_l1:
                        self.assertEqual(
                            f_l5.read(),
                            f_l1.read(),
                            key + " must be the same image in assets/level5 and assets/level1/extras",
                        )

        for label, contact_path in (
            ("rendered " + CONTACT_NAME, os.path.join(self.out, CONTACT_NAME + ".png")),
            ("committed " + CONTACT_NAME, os.path.join(L5_DIR, CONTACT_NAME + ".png")),
        ):
            with self.subTest(asset=label):
                self._check_subject_png(contact_path, label, EXPECTED_CONTACT_SIZE)

    def test_keys_resolve(self):
        self.assertTrue(os.path.isfile(NEON_SKIN_TRES), "missing data/art/neon_synthwave.tres")
        folders = _parse_own_folders(NEON_SKIN_TRES)
        self.assertIn("res://assets/level1", folders)
        self.assertIn("res://assets/level1/extras", folders)
        for key in ENEMY_KEYS:
            with self.subTest(key=key):
                filename = key + ".png"
                resolved = _find_in_folders(folders, filename)
                self.assertIsNotNone(resolved, filename + " did not resolve in neon_synthwave")
                self.assertEqual(
                    os.path.normpath(resolved),
                    os.path.normpath(os.path.join(L1_EXTRAS_DIR, filename)),
                    key + " should resolve to the level1/extras copy",
                )
                self.assertTrue(os.path.isfile(resolved), "resolved file missing: " + str(resolved))


def sizes_and_format():
    """Alias entry point for AC-001."""
    suite = unittest.TestSuite([Level5EnemiesA("test_sizes_and_format")])
    result = unittest.TestResult()
    suite.run(result)
    if not result.wasSuccessful():
        details = "\n".join(tb for _, tb in result.failures + result.errors)
        raise AssertionError(details)


def keys_resolve():
    """Alias entry point for AC-002."""
    suite = unittest.TestSuite([Level5EnemiesA("test_keys_resolve")])
    result = unittest.TestResult()
    suite.run(result)
    if not result.wasSuccessful():
        details = "\n".join(tb for _, tb in result.failures + result.errors)
        raise AssertionError(details)


if __name__ == "__main__":
    unittest.main()
