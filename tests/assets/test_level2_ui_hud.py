"""Acceptance test for the Level 2 Iron Lattice HUD set (ART-HUD-L2).

Run from the repository root:
    timeout 1500 python3 -m unittest tests.assets.test_level2_ui_hud -v

PIL is used when available.  The sandbox image used for the art tickets does
not ship Pillow, so the same RGBA pixels can also be decoded through the
repo's stdlib PNG reader without installing anything.
"""
import os
import struct
import unittest

from tests.assets.audition_check import read_png as read_png_stdlib

try:
    from PIL import Image
except ImportError:  # Pillow is optional in the offline art sandbox.
    Image = None

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
HUD_DIR = os.path.join(ROOT, "assets", "level2", "ui_hud")
BUILD_SCRIPT = os.path.join(HUD_DIR, "build.py")
NOTES = os.path.join(HUD_DIR, "NOTES.md")

EXPECTED_SIZES = {
    "hud_frame.png": (1920, 1080),
    "hud_power_bar.png": (768, 64),
    "hud_power_slot_lit.png": (128, 64),
    "hud_life_icon.png": (32, 32),
    "hud_boss_bar_frame.png": (1024, 48),
    "hud_boss_bar_fill.png": (64, 32),
    "contact_sheet.png": (1600, 900),
}

SUBJECT_ASSETS = tuple(name for name in EXPECTED_SIZES if name not in ("hud_frame.png", "contact_sheet.png"))
CENTER_X0 = 0.25
CENTER_X1 = 0.75
CENTER_Y0 = 0.20
CENTER_Y1 = 0.80
ALPHA_THRESHOLD = 16
MIN_SUBJECT_FRACTION = 0.02
MAX_TILE_COLUMN_MEAN_DIFF = 2.0


def read_png_ihdr(path):
    """Return (width, height, bit depth, color type, interlace) from IHDR."""
    with open(path, "rb") as f:
        header = f.read(33)
    if len(header) < 33 or header[:8] != b"\x89PNG\r\n\x1a\n" or header[12:16] != b"IHDR":
        raise ValueError("invalid PNG IHDR: " + path)
    w, h, depth, ctype, _compression, _filtering, interlace = struct.unpack(">IIBBBBB", header[16:29])
    return w, h, depth, ctype, interlace


def load_rgba_rows(path):
    """Return (width, height, rows), preferring PIL with a stdlib fallback."""
    if Image is not None:
        with Image.open(path) as image:
            rgba = image.convert("RGBA")
            w, h = rgba.size
            raw = rgba.tobytes()
        return w, h, [raw[y * w * 4:(y + 1) * w * 4] for y in range(h)]
    w, h, _ctype, rows = read_png_stdlib(path)
    if rows is None:
        raise ValueError("could not decode non-interlaced 8-bit RGBA PNG: " + path)
    return w, h, rows


def alpha_at(rows, x, y):
    return rows[y][x * 4 + 3]


def visible_fraction(rows, w, h):
    visible = 0
    for row in rows:
        visible += sum(1 for a in row[3::4] if a >= ALPHA_THRESHOLD)
    return visible / float(w * h)


def column_mean_diff(rows, h):
    total = 0
    count = 0
    for y in range(h):
        row = rows[y]
        for channel in range(4):
            total += abs(row[channel] - row[len(row) - 4 + channel])
            count += 1
    return total / float(max(1, count))


class Level2UiHud(unittest.TestCase):
    """File, pixel-format, readability and tiling checks for ART-HUD-L2."""

    @classmethod
    def setUpClass(cls):
        cls.loaded = {}
        for filename in EXPECTED_SIZES:
            path = os.path.join(HUD_DIR, filename)
            if os.path.isfile(path):
                cls.loaded[filename] = (read_png_ihdr(path), load_rgba_rows(path))

    def test_sizes_and_format(self):
        self.assertTrue(os.path.isfile(BUILD_SCRIPT), "missing assets/level2/ui_hud/build.py")
        self.assertTrue(os.path.isfile(NOTES), "missing assets/level2/ui_hud/NOTES.md")
        with open(BUILD_SCRIPT, encoding="utf-8") as f:
            source = f.read()
        for token in ("BLENDER_EEVEE_NEXT", "ORTHO", "HUD", "BUILDERS", "LEVEL2_UI_HUD_OUT"):
            self.assertIn(token, source, "build.py must reference " + token)

        for filename, expected in EXPECTED_SIZES.items():
            with self.subTest(asset=filename):
                self.assertIn(filename, self.loaded, "missing assets/level2/ui_hud/" + filename)
                ihdr, decoded = self.loaded[filename]
                iw, ih, depth, ctype, interlace = ihdr
                rw, rh, rows = decoded
                self.assertEqual((iw, ih), expected, filename + " IHDR exact pixel size")
                self.assertEqual((rw, rh), expected, filename + " decoded exact pixel size")
                self.assertEqual(depth, 8, filename + " must be 8-bit per channel")
                self.assertEqual(ctype, 6, filename + " must be RGBA PNG color type 6")
                self.assertEqual(interlace, 0, filename + " must be non-interlaced")
                self.assertEqual(len(rows), ih, filename + " decoded row count")
                self.assertTrue(all(len(row) == iw * 4 for row in rows), filename + " decoded row width")

        frame_rows = self.loaded["hud_frame.png"][1][2]
        fw, fh = EXPECTED_SIZES["hud_frame.png"]
        x0, x1 = int(fw * CENTER_X0), int(fw * CENTER_X1)
        y0, y1 = int(fh * CENTER_Y0), int(fh * CENTER_Y1)
        centre_alphas = [
            alpha_at(frame_rows, x, y)
            for y in range(y0, y1, 8)
            for x in range(x0, x1, 8)
        ]
        self.assertEqual(max(centre_alphas), 0, "hud_frame.png centre region must be fully transparent")
        self.assertEqual(alpha_at(frame_rows, fw // 2, fh // 2), 0, "hud_frame.png exact centre pixel must be transparent")

        for filename in SUBJECT_ASSETS:
            with self.subTest(subject=filename):
                rows = self.loaded[filename][1][2]
                w, h = EXPECTED_SIZES[filename]
                fraction = visible_fraction(rows, w, h)
                self.assertGreaterEqual(
                    fraction,
                    MIN_SUBJECT_FRACTION,
                    "%s visible subject fraction %.4f is empty or nearly empty" % (filename, fraction),
                )

        fill_rows = self.loaded["hud_boss_bar_fill.png"][1][2]
        fill_w, fill_h = EXPECTED_SIZES["hud_boss_bar_fill.png"]
        self.assertEqual((len(fill_rows[0]) // 4, len(fill_rows)), (fill_w, fill_h))
        seam_diff = column_mean_diff(fill_rows, fill_h)
        self.assertLessEqual(
            seam_diff,
            MAX_TILE_COLUMN_MEAN_DIFF,
            "hud_boss_bar_fill.png left/right columns do not tile seamlessly (mean diff %.3f)" % seam_diff,
        )


def sizes_and_format():
    """Alias entry point for AC-001."""
    suite = unittest.TestSuite([Level2UiHud("test_sizes_and_format")])
    result = unittest.TestResult()
    suite.run(result)
    if not result.wasSuccessful():
        details = "\n".join(tb for _, tb in result.failures + result.errors)
        raise AssertionError(details)


if __name__ == "__main__":
    unittest.main()
