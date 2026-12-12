"""Acceptance tests for Level 5 boss Forge Core art (ART-BOS-L5E, stdlib only).

Run from the repo root:
    timeout 1500 python3 -m unittest tests.assets.test_level5_boss_l5e -v
"""
import os
import re
import struct
import unittest

from tests.assets.audition_check import alpha_stats, read_png

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
L5_DIR = os.path.join(ROOT, "assets", "level5")
L1_EXTRAS_DIR = os.path.join(ROOT, "assets", "level1", "extras")

NEON_SKIN_TRES = os.path.join(ROOT, "data", "art", "neon_synthwave.tres")

EXPECTED_KEY = "boss_forge_core"
EXPECTED_SIZE = (360, 320)
EXPECTED_CONTACT_SIZE = (1344, 760)

CONTACT_MIN_SIZE = (640, 320)
CONTACT_MAX_AREA = 4096 * 4096

SPRITE_SPECS = (
    (
        "level5/boss_forge_core.png",
        os.path.join(L5_DIR, EXPECTED_KEY + ".png"),
        EXPECTED_SIZE,
    ),
    (
        "level1/extras/boss_forge_core.png",
        os.path.join(L1_EXTRAS_DIR, EXPECTED_KEY + ".png"),
        EXPECTED_SIZE,
    ),
)
CONTACT_PATH = os.path.join(L5_DIR, "boss_l5e_contact.png")
BUILD_SCRIPT_PATH = os.path.join(L5_DIR, "build_boss_l5e.py")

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


def _parse_own_folders(tres_path):
    """Return SkinDef own_folders() in search order: root_dir (if set) then search_dirs."""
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
    """Resolve a filename across SkinDef folders (matching SkinDef walk order)."""
    for res_dir in folders:
        if not res_dir.startswith("res://"):
            continue
        base = os.path.join(ROOT, res_dir[len("res://") :])
        if not os.path.isdir(base):
            continue
        for dirpath, dirnames, filenames in os.walk(base):
            dirnames[:] = sorted(
                d for d in dirnames if not d.startswith(".") and not d.startswith("_")
            )
            if filename in filenames:
                return os.path.join(dirpath, filename)
    return None


class Level5BossL5EArt(unittest.TestCase):
    """Acceptance checks for ART-BOS-L5E (Forge Core) deliverables."""

    def _check_rgba8(self, path, label):
        self.assertTrue(os.path.isfile(path), "missing " + label)
        w, h, depth, ctype = _read_png_ihdr(path)
        self.assertEqual(ctype, 6, label + " must be RGBA (PNG color type 6)")
        self.assertEqual(depth, 8, label + " must be 8-bit RGBA")
        rw, rh, rctype, rows = read_png(path)
        self.assertEqual((rw, rh, rctype), (w, h, 6), label + " IHDR/decoder mismatch")
        self.assertIsNotNone(rows, label + " must be non-interlaced RGBA")
        return w, h, rows

    def test_sizes_and_format(self):
        # Verify procedural build script exists and imports shared helpers.
        self.assertTrue(
            os.path.isfile(BUILD_SCRIPT_PATH),
            "missing assets/level5/build_boss_l5e.py",
        )
        with open(BUILD_SCRIPT_PATH, encoding="utf-8") as f:
            src = f.read()
        self.assertIn("neon_style", src, "build_boss_l5e.py must import neon_style")
        self.assertIn(
            "build_boss_b29",
            src,
            "build_boss_l5e.py must import build_boss_b29 helpers",
        )

        # Verify both boss_forge_core PNGs (level5 and level1/extras).
        for label, path, expected_size in SPRITE_SPECS:
            with self.subTest(asset=label):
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
                    msg=f"{label} subject not centred horizontally (cx={cx:.3f})",
                )
                self.assertAlmostEqual(
                    cy,
                    0.5,
                    delta=CENTER_TOLERANCE,
                    msg=f"{label} subject not centred vertically (cy={cy:.3f})",
                )

        # Verify level5 and level1/extras hold the exact same image.
        with open(SPRITE_SPECS[0][1], "rb") as f_l5, open(SPRITE_SPECS[1][1], "rb") as f_l1:
            self.assertEqual(
                f_l5.read(),
                f_l1.read(),
                "assets/level5/boss_forge_core.png and assets/level1/extras/boss_forge_core.png must match",
            )

        # Verify 1x/2x contact sheet.
        sw, sh, srows = self._check_rgba8(CONTACT_PATH, "level5/boss_l5e_contact.png")
        self.assertEqual((sw, sh), EXPECTED_CONTACT_SIZE, "boss_l5e_contact exact pixel size")
        self.assertGreaterEqual(sw, CONTACT_MIN_SIZE[0], "boss_l5e_contact width too small")
        self.assertGreaterEqual(sh, CONTACT_MIN_SIZE[1], "boss_l5e_contact height too small")
        self.assertLessEqual(sw * sh, CONTACT_MAX_AREA, "boss_l5e_contact area too large")
        _, solid = alpha_stats(srows, sw)
        self.assertGreater(solid, 0.5, "boss_l5e_contact looks empty")

    def test_keys_resolve(self):
        filename = EXPECTED_KEY + ".png"

        # 1. Resolve in neon_synthwave via res://assets/level1/extras.
        with self.subTest(skin="neon_synthwave", key=EXPECTED_KEY):
            self.assertTrue(os.path.isfile(NEON_SKIN_TRES), "missing " + NEON_SKIN_TRES)
            folders = _parse_own_folders(NEON_SKIN_TRES)
            self.assertIn(
                "res://assets/level1/extras",
                folders,
                "neon_synthwave missing res://assets/level1/extras",
            )
            resolved = _find_in_folders(folders, filename)
            self.assertIsNotNone(
                resolved, f"{filename} did not resolve in neon_synthwave"
            )
            self.assertEqual(
                os.path.abspath(resolved),
                os.path.abspath(os.path.join(L1_EXTRAS_DIR, filename)),
                f"neon_synthwave:{EXPECTED_KEY} resolved to unexpected path",
            )
            w, h, _ = self._check_rgba8(resolved, f"neon_synthwave:{EXPECTED_KEY}")
            self.assertEqual(
                (w, h),
                EXPECTED_SIZE,
                f"neon_synthwave:{EXPECTED_KEY} resolved sprite size",
            )

        # 2. Resolve in Level 5 biomech root folder (res://assets/level5).
        with self.subTest(skin="level5", key=EXPECTED_KEY):
            resolved_l5 = _find_in_folders(["res://assets/level5"], filename)
            self.assertIsNotNone(
                resolved_l5, f"{filename} did not resolve in res://assets/level5"
            )
            self.assertEqual(
                os.path.abspath(resolved_l5),
                os.path.abspath(os.path.join(L5_DIR, filename)),
                f"level5:{EXPECTED_KEY} resolved to unexpected path",
            )
            w, h, _ = self._check_rgba8(resolved_l5, f"level5:{EXPECTED_KEY}")
            self.assertEqual(
                (w, h),
                EXPECTED_SIZE,
                f"level5:{EXPECTED_KEY} resolved sprite size",
            )


def sizes_and_format():
    """Alias entry point for AC-001."""
    suite = unittest.TestSuite([Level5BossL5EArt("test_sizes_and_format")])
    result = unittest.TestResult()
    suite.run(result)
    if not result.wasSuccessful():
        details = "\n".join(tb for _, tb in result.failures + result.errors)
        raise AssertionError(details)


def keys_resolve():
    """Alias entry point for AC-002."""
    suite = unittest.TestSuite([Level5BossL5EArt("test_keys_resolve")])
    result = unittest.TestResult()
    suite.run(result)
    if not result.wasSuccessful():
        details = "\n".join(tb for _, tb in result.failures + result.errors)
        raise AssertionError(details)


if __name__ == "__main__":
    unittest.main()
