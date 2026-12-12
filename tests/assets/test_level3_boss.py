"""Acceptance tests for Level 3 end-boss 'Heart of the Vein' art (ART-BOS8, stdlib only).

Checks:
  - assets/level3/boss_heart_of_the_vein.png (352x320, RGBA 8-bit, transparent bg, centred)
  - assets/level1/extras/boss_heart_of_the_vein.png (352x320, RGBA 8-bit, transparent bg, centred)
  - assets/level3/boss_contact.png (RGBA 8-bit, shows both renders)
  - Key resolution in data/art/blood_flesh.tres and data/art/neon_synthwave.tres

Run from the repo root:
    timeout 1500 python3 -m unittest tests.assets.test_level3_boss -v
"""
import os
import re
import struct
import unittest

from tests.assets.audition_check import alpha_stats, read_png

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
L3_DIR = os.path.join(ROOT, "assets", "level3")
L1_EXTRAS_DIR = os.path.join(ROOT, "assets", "level1", "extras")
BUILD_SCRIPT = os.path.join(L3_DIR, "build_boss.py")

BLOOD_SKIN_TRES = os.path.join(ROOT, "data", "art", "blood_flesh.tres")
NEON_SKIN_TRES = os.path.join(ROOT, "data", "art", "neon_synthwave.tres")

ASSET_KEY = "boss_heart_of_the_vein"
EXPECTED_SIZE = (352, 320)

CONTACT_PATH = os.path.join(L3_DIR, "boss_contact.png")
CONTACT_MIN_SIZE = (640, 320)
CONTACT_MAX_AREA = 4096 * 4096

SPRITE_SPECS = (
    ("level3/boss_heart_of_the_vein.png", os.path.join(L3_DIR, ASSET_KEY + ".png"), EXPECTED_SIZE),
    ("level1/extras/boss_heart_of_the_vein.png", os.path.join(L1_EXTRAS_DIR, ASSET_KEY + ".png"), EXPECTED_SIZE),
)

SUBJECT_ALPHA_MIN = 32
CENTER_TOLERANCE = 0.15
SILHOUETTE_MIN_IOU = 0.85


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


def _silhouette_mask(rows, w):
    mask = set()
    for y, row in enumerate(rows):
        for x in range(w):
            if row[x * 4 + 3] >= SUBJECT_ALPHA_MIN:
                mask.add((x, y))
    return mask


def _parse_skin_folders(tres_path):
    """Return SkinDef own_folders() in search order: [root_dir] + search_dirs."""
    with open(tres_path, encoding="utf-8") as f:
        text = f.read()
    folders = []
    m_root = re.search(r'^\s*root_dir\s*=\s*"([^"]+)"', text, re.MULTILINE)
    if m_root:
        folders.append(m_root.group(1))
    m_dirs = re.search(r"search_dirs\s*=\s*PackedStringArray\(([^)]*)\)", text)
    if m_dirs:
        folders.extend(re.findall(r'"([^"]+)"', m_dirs.group(1)))
    return folders


def _find_in_folders(folders, filename):
    """Resolve a filename across SkinDef folders (matching SkinDef._scan order)."""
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


class Level3BossArt(unittest.TestCase):
    """Acceptance checks for ART-BOS8 Heart of the Vein deliverables."""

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
        self.assertTrue(os.path.isfile(BUILD_SCRIPT), "missing assets/level3/build_boss.py")
        with open(BUILD_SCRIPT, encoding="utf-8") as f:
            src = f.read()
        self.assertIn("neon_style", src, "build_boss.py must import neon_style")
        self.assertIn("extras_build", src, "build_boss.py must import level1/extras/build.py helpers")

        masks = []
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
                masks.append(_silhouette_mask(rows, w))

        # Both blood-flesh and neon versions must share the same silhouette.
        inter = len(masks[0] & masks[1])
        union = len(masks[0] | masks[1])
        iou = inter / float(max(1, union))
        self.assertGreaterEqual(
            iou,
            SILHOUETTE_MIN_IOU,
            f"blood and neon boss silhouettes diverged (IoU={iou:.3f})",
        )

        # Contact sheet showing both renders.
        sw, sh, srows = self._check_rgba8(CONTACT_PATH, "level3/boss_contact.png")
        self.assertGreaterEqual(sw, CONTACT_MIN_SIZE[0], "boss_contact width too small")
        self.assertGreaterEqual(sh, CONTACT_MIN_SIZE[1], "boss_contact height too small")
        self.assertLessEqual(sw * sh, CONTACT_MAX_AREA, "boss_contact area too large")
        _, solid = alpha_stats(srows, sw)
        self.assertGreater(solid, 0.5, "boss_contact looks empty")

    def test_keys_resolve(self):
        skin_checks = (
            ("blood_flesh", BLOOD_SKIN_TRES, "res://assets/level3", L3_DIR),
            ("neon_synthwave", NEON_SKIN_TRES, "res://assets/level1/extras", L1_EXTRAS_DIR),
        )
        filename = ASSET_KEY + ".png"
        for skin_name, tres_path, expected_dir, expected_base in skin_checks:
            self.assertTrue(os.path.isfile(tres_path), "missing " + tres_path)
            folders = _parse_skin_folders(tres_path)
            self.assertIn(expected_dir, folders, skin_name + " missing " + expected_dir)
            expected_file = os.path.join(expected_base, filename)
            with self.subTest(skin=skin_name, key=ASSET_KEY):
                resolved = _find_in_folders(folders, filename)
                self.assertIsNotNone(resolved, f"{filename} did not resolve in {skin_name}")
                self.assertEqual(
                    os.path.abspath(resolved),
                    os.path.abspath(expected_file),
                    f"{skin_name}:{ASSET_KEY} resolved to unexpected path",
                )
                w, h, _ = self._check_rgba8(resolved, f"{skin_name}:{ASSET_KEY}")
                self.assertEqual(
                    (w, h), EXPECTED_SIZE, f"{skin_name}:{ASSET_KEY} resolved sprite size"
                )


def sizes_and_format():
    """Alias entry point for AC-001."""
    suite = unittest.TestSuite([Level3BossArt("test_sizes_and_format")])
    result = unittest.TestResult()
    suite.run(result)
    if not result.wasSuccessful():
        details = "\n".join(tb for _, tb in result.failures + result.errors)
        raise AssertionError(details)


def keys_resolve():
    """Alias entry point for AC-002."""
    suite = unittest.TestSuite([Level3BossArt("test_keys_resolve")])
    result = unittest.TestResult()
    suite.run(result)
    if not result.wasSuccessful():
        details = "\n".join(tb for _, tb in result.failures + result.errors)
        raise AssertionError(details)


if __name__ == "__main__":
    unittest.main()
