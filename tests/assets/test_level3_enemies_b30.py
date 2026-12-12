"""Acceptance tests for Level 3 blood-level enemies (ART-L3E2, stdlib only).

Checks enemy_marrow_turret (64x56), enemy_plasma_cell (32x32) in both
assets/level3/ and assets/level1/extras/, plus assets/level3/enemies_b30_contact.png.

Run from the repo root:
    timeout 1500 python3 -m unittest tests.assets.test_level3_enemies_b30 -v
"""
import os
import re
import struct
import unittest

from tests.assets.audition_check import alpha_stats, read_png

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
L3_DIR = os.path.join(ROOT, "assets", "level3")
L1_EXTRAS_DIR = os.path.join(ROOT, "assets", "level1", "extras")

L3_SKIN_TRES = os.path.join(ROOT, "data", "art", "blood_flesh.tres")
L1_SKIN_TRES = os.path.join(ROOT, "data", "art", "neon_synthwave.tres")

EXPECTED_SIZES = {
    "enemy_marrow_turret": (64, 56),
    "enemy_plasma_cell": (32, 32),
}

CONTACT_MIN_SIZE = (640, 320)
CONTACT_MAX_AREA = 4096 * 4096

SPRITE_SPECS = (
    (
        "level3/enemy_marrow_turret.png",
        os.path.join(L3_DIR, "enemy_marrow_turret.png"),
        EXPECTED_SIZES["enemy_marrow_turret"],
    ),
    (
        "level3/enemy_plasma_cell.png",
        os.path.join(L3_DIR, "enemy_plasma_cell.png"),
        EXPECTED_SIZES["enemy_plasma_cell"],
    ),
    (
        "level1/extras/enemy_marrow_turret.png",
        os.path.join(L1_EXTRAS_DIR, "enemy_marrow_turret.png"),
        EXPECTED_SIZES["enemy_marrow_turret"],
    ),
    (
        "level1/extras/enemy_plasma_cell.png",
        os.path.join(L1_EXTRAS_DIR, "enemy_plasma_cell.png"),
        EXPECTED_SIZES["enemy_plasma_cell"],
    ),
)
CONTACT_PATH = os.path.join(L3_DIR, "enemies_b30_contact.png")
BUILD_SCRIPT_PATH = os.path.join(L3_DIR, "build_enemies_b30.py")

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
    """Parse root_dir followed by search_dirs from a SkinDef .tres (matching SkinDef.own_folders)."""
    with open(tres_path, encoding="utf-8") as f:
        text = f.read()
    folders = []
    m_root = re.search(r'root_dir\s*=\s*"([^"]+)"', text)
    if m_root and m_root.group(1):
        folders.append(m_root.group(1))
    m_dirs = re.search(r"search_dirs\s*=\s*PackedStringArray\(([^)]*)\)", text)
    if m_dirs:
        folders.extend(re.findall(r'"([^"]+)"', m_dirs.group(1)))
    return folders


def _find_in_folders(folders, filename):
    """Resolve a filename across SkinDef folders (matching SkinDef walk order)."""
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


class Level3EnemiesB30Art(unittest.TestCase):
    """Acceptance checks for ART-L3E2 deliverables."""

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
        # Verify the build script exists and imports helpers instead of duplicating/editing.
        self.assertTrue(os.path.isfile(BUILD_SCRIPT_PATH), "missing assets/level3/build_enemies_b30.py")
        with open(BUILD_SCRIPT_PATH, encoding="utf-8") as f:
            src = f.read()
        self.assertIn("biomech_build", src, "build_enemies_b30.py must import biomech helpers")

        # Verify all four sprite PNGs.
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

        # Verify level3 and level1/extras copies are identical for each sprite.
        for key in EXPECTED_SIZES:
            l3_path = os.path.join(L3_DIR, key + ".png")
            l1_path = os.path.join(L1_EXTRAS_DIR, key + ".png")
            with open(l3_path, "rb") as f3, open(l1_path, "rb") as f1:
                self.assertEqual(
                    f3.read(),
                    f1.read(),
                    f"{key}.png in level3 and level1/extras must match identically",
                )

        # Verify 1x/3x contact sheet.
        sw, sh, srows = self._check_rgba8(CONTACT_PATH, "level3/enemies_b30_contact.png")
        self.assertGreaterEqual(sw, CONTACT_MIN_SIZE[0], "enemies_b30_contact width too small")
        self.assertGreaterEqual(sh, CONTACT_MIN_SIZE[1], "enemies_b30_contact height too small")
        self.assertLessEqual(sw * sh, CONTACT_MAX_AREA, "enemies_b30_contact area too large")
        _, solid = alpha_stats(srows, sw)
        self.assertGreater(solid, 0.5, "enemies_b30_contact looks empty")

    def test_keys_resolve(self):
        skin_checks = (
            ("blood_flesh", L3_SKIN_TRES, "res://assets/level3", L3_DIR),
            ("neon_synthwave", L1_SKIN_TRES, "res://assets/level1/extras", L1_EXTRAS_DIR),
        )
        for skin_name, tres_path, expected_dir, expected_base in skin_checks:
            self.assertTrue(os.path.isfile(tres_path), "missing " + tres_path)
            folders = _parse_own_folders(tres_path)
            self.assertIn(expected_dir, folders, skin_name + " missing " + expected_dir)
            for key, expected_size in EXPECTED_SIZES.items():
                filename = key + ".png"
                expected_file = os.path.join(expected_base, filename)
                with self.subTest(skin=skin_name, key=key):
                    resolved = _find_in_folders(folders, filename)
                    self.assertIsNotNone(
                        resolved, f"{filename} did not resolve in {skin_name}"
                    )
                    self.assertEqual(
                        os.path.abspath(resolved),
                        os.path.abspath(expected_file),
                        f"{skin_name}:{key} resolved to unexpected path",
                    )
                    w, h, _ = self._check_rgba8(resolved, f"{skin_name}:{key}")
                    self.assertEqual(
                        (w, h), expected_size, f"{skin_name}:{key} resolved sprite size"
                    )


def sizes_and_format():
    """Alias entry point for AC-001."""
    suite = unittest.TestSuite([Level3EnemiesB30Art("test_sizes_and_format")])
    result = unittest.TestResult()
    suite.run(result)
    if not result.wasSuccessful():
        details = "\n".join(tb for _, tb in result.failures + result.errors)
        raise AssertionError(details)


def keys_resolve():
    """Alias entry point for AC-002."""
    suite = unittest.TestSuite([Level3EnemiesB30Art("test_keys_resolve")])
    result = unittest.TestResult()
    suite.run(result)
    if not result.wasSuccessful():
        details = "\n".join(tb for _, tb in result.failures + result.errors)
        raise AssertionError(details)


if __name__ == "__main__":
    unittest.main()
