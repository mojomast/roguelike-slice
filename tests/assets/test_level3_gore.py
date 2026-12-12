"""Acceptance tests for Level 3 gore texture kit in assets/level3/gore/ (ART-GORE, stdlib only).

Run from the repo root:
    timeout 1500 python3 -m unittest tests.assets.test_level3_gore -v
"""
import os
import re
import struct
import unittest

from tests.assets.audition_check import alpha_stats, read_png

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
GORE_DIR = os.path.join(ROOT, "assets", "level3", "gore")
SKIN_TRES = os.path.join(ROOT, "data", "art", "blood_flesh.tres")

EXPECTED_SPRITES = {
    "splat_1": (128, 128),
    "splat_2": (128, 128),
    "splat_3": (128, 128),
    "splat_4": (128, 128),
    "drip_1": (32, 96),
    "drip_2": (32, 96),
    "gib_1": (32, 32),
    "gib_2": (32, 32),
    "gib_3": (32, 32),
    "gib_4": (32, 32),
    "blood_pool": (256, 96),
}

EXPECTED_OVERLAYS = {
    "vignette_edge": (512, 512),
}

ALL_GORE_KEYS = dict(EXPECTED_SPRITES, **EXPECTED_OVERLAYS)

CONTACT_MIN_SIZE = (1280, 720)
CONTACT_MAX_AREA = 4096 * 4096
SUBJECT_ALPHA_MIN = 32
CENTER_TOLERANCE = 0.15
SKIN_MAX_DEPTH = 4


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


def _parse_skin_folders(tres_path):
    """Return SkinDef own_folders() order: [root_dir] + search_dirs."""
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


def _find_in_skin_folders(folders, filename):
    """Resolve a filename across SkinDef folders (matching SkinDef._scan_dir)."""
    for res_dir in folders:
        if not res_dir.startswith("res://"):
            continue
        base = os.path.join(ROOT, res_dir[len("res://"):])
        if not os.path.isdir(base):
            continue
        base_depth = base.rstrip(os.sep).count(os.sep)
        for dirpath, dirnames, filenames in os.walk(base):
            depth = dirpath.rstrip(os.sep).count(os.sep) - base_depth
            if depth >= SKIN_MAX_DEPTH:
                dirnames[:] = []
            else:
                dirnames[:] = sorted(
                    d for d in dirnames if not d.startswith(".") and not d.startswith("_")
                )
            if filename in filenames:
                return os.path.join(dirpath, filename)
    return None


class Level3GoreArt(unittest.TestCase):
    """Acceptance checks for ART-GORE deliverables."""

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
        build_script = os.path.join(GORE_DIR, "build.py")
        self.assertTrue(os.path.isfile(build_script), "missing assets/level3/gore/build.py")
        with open(build_script, encoding="utf-8") as f:
            src = f.read()
        for token in ("ASSETS", "STYLE", "SEEDS", "BUILDERS"):
            self.assertIn(token, src, "build.py must define " + token)

        # Verify all sprite decals, drips, gibs, and blood_pool.
        raw_blobs = {}
        for name, expected_size in EXPECTED_SPRITES.items():
            filename = name + ".png"
            path = os.path.join(GORE_DIR, filename)
            with self.subTest(asset=filename):
                w, h, rows = self._check_rgba8(path, filename)
                self.assertEqual((w, h), expected_size, filename + " exact pixel size")
                clear, solid = alpha_stats(rows, w)
                self.assertGreater(clear, 0.05, filename + " needs a transparent background")
                self.assertGreater(solid, 0.02, filename + " looks empty")
                corners = (rows[0][3], rows[0][-1], rows[-1][3], rows[-1][-1])
                for corner_alpha in corners:
                    self.assertLess(corner_alpha, 16, filename + " corners must be transparent")
                center = _subject_bbox_center(rows, w, h)
                self.assertIsNotNone(center, filename + " has no visible subject")
                cx, cy = center
                self.assertAlmostEqual(
                    cx, 0.5, delta=CENTER_TOLERANCE,
                    msg=f"{filename} subject not centred horizontally (cx={cx:.3f})",
                )
                self.assertAlmostEqual(
                    cy, 0.5, delta=CENTER_TOLERANCE,
                    msg=f"{filename} subject not centred vertically (cy={cy:.3f})",
                )
                raw_blobs[name] = b"".join(rows)

        # Ensure numbered variants are visually distinct from one another.
        for group in (
            ("splat_1", "splat_2", "splat_3", "splat_4"),
            ("drip_1", "drip_2"),
            ("gib_1", "gib_2", "gib_3", "gib_4"),
        ):
            unique = {raw_blobs[k] for k in group}
            self.assertEqual(len(unique), len(group), f"variants in {group} must be distinct")

        # Verify vignette_edge overlay (clear centre, thick blood at edges & top drips).
        for name, expected_size in EXPECTED_OVERLAYS.items():
            filename = name + ".png"
            path = os.path.join(GORE_DIR, filename)
            with self.subTest(asset=filename):
                w, h, rows = self._check_rgba8(path, filename)
                self.assertEqual((w, h), expected_size, filename + " exact pixel size")
                clear, solid = alpha_stats(rows, w)
                self.assertGreater(clear, 0.15, filename + " must have a clear transparent centre")
                self.assertGreater(solid, 0.10, filename + " edges look empty")
                center_max_alpha = max(
                    rows[y][x * 4 + 3]
                    for y in range(h // 3, 2 * h // 3)
                    for x in range(w // 3, 2 * w // 3)
                )
                self.assertLess(
                    center_max_alpha, 16,
                    f"{filename} centre must be transparent (max alpha={center_max_alpha})",
                )
                corners = (rows[0][3], rows[0][-1], rows[-1][3], rows[-1][-1])
                for corner_alpha in corners:
                    self.assertGreaterEqual(corner_alpha, 128, filename + " edges/corners must have blood")
                center = _subject_bbox_center(rows, w, h)
                self.assertIsNotNone(center, filename + " has no visible subject")
                cx, cy = center
                self.assertAlmostEqual(cx, 0.5, delta=CENTER_TOLERANCE)
                self.assertAlmostEqual(cy, 0.5, delta=CENTER_TOLERANCE)

        # Verify contact_sheet.png shows both dark and light halves cleanly.
        sheet_path = os.path.join(GORE_DIR, "contact_sheet.png")
        sw, sh, srows = self._check_rgba8(sheet_path, "contact_sheet.png")
        self.assertGreaterEqual(sw, CONTACT_MIN_SIZE[0], "contact_sheet width below minimum")
        self.assertGreaterEqual(sh, CONTACT_MIN_SIZE[1], "contact_sheet height below minimum")
        self.assertLessEqual(sw * sh, CONTACT_MAX_AREA, "contact_sheet area limit")
        _, solid = alpha_stats(srows, sw)
        self.assertGreater(solid, 0.5, "contact_sheet looks empty")

        # Left half should be dark background, right half light background.
        sample_row = srows[12]
        left_luma = (sample_row[12 * 4] + sample_row[12 * 4 + 1] + sample_row[12 * 4 + 2]) / (3.0 * 255.0)
        rx = sw - 16
        right_luma = (sample_row[rx * 4] + sample_row[rx * 4 + 1] + sample_row[rx * 4 + 2]) / (3.0 * 255.0)
        self.assertLess(left_luma, 0.25, "contact_sheet left half should have dark background")
        self.assertGreater(right_luma, 0.65, "contact_sheet right half should have light background")

    def test_keys_resolve(self):
        self.assertTrue(os.path.isfile(SKIN_TRES), "missing " + SKIN_TRES)
        folders = _parse_skin_folders(SKIN_TRES)
        self.assertIn("res://assets/level3", folders, "blood_flesh.tres must search res://assets/level3")
        for key, expected_size in ALL_GORE_KEYS.items():
            filename = key + ".png"
            expected_file = os.path.join(GORE_DIR, filename)
            with self.subTest(key=key):
                resolved = _find_in_skin_folders(folders, filename)
                self.assertIsNotNone(resolved, f"{filename} did not resolve in blood_flesh skin folders")
                self.assertEqual(
                    os.path.abspath(resolved),
                    os.path.abspath(expected_file),
                    f"{key} resolved to unexpected path: {resolved}",
                )
                w, h, _ = self._check_rgba8(resolved, key)
                self.assertEqual((w, h), expected_size, f"{key} resolved size mismatch")


def sizes_and_format():
    """Alias entry point for AC-001."""
    suite = unittest.TestSuite([Level3GoreArt("test_sizes_and_format")])
    result = unittest.TestResult()
    suite.run(result)
    if not result.wasSuccessful():
        details = "\n".join(tb for _, tb in result.failures + result.errors)
        raise AssertionError(details)


def keys_resolve():
    """Alias entry point for AC-002."""
    suite = unittest.TestSuite([Level3GoreArt("test_keys_resolve")])
    result = unittest.TestResult()
    suite.run(result)
    if not result.wasSuccessful():
        details = "\n".join(tb for _, tb in result.failures + result.errors)
        raise AssertionError(details)


if __name__ == "__main__":
    unittest.main()
