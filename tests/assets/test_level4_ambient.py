"""Acceptance checks for ART-AMB-L4 Level 4 ambient particle strips.

Run from the repository root:
    timeout 1500 python3 -m unittest tests.assets.test_level4_ambient -v
"""
import os
import struct
import unittest

try:
    from PIL import Image
except ImportError:  # The sandbox python is stdlib-only; use the PNG decoder below.
    Image = None

from tests.assets.audition_check import read_png

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
AMBIENT_DIR = os.path.join(ROOT, "assets", "level4", "ambient")
BUILD_SCRIPT = os.path.join(AMBIENT_DIR, "build.py")
NOTES = os.path.join(AMBIENT_DIR, "NOTES.md")

FRAME_COUNT = 8
FRAME_SIZE = 32
STRIP_SIZE = (256, 32)
CONTACT_SIZE = (1600, 900)

STRIP_SPECS = {
    "ambient_a_strip.png": {"min_visible": 24, "min_opaque": 12},
    "ambient_b_strip.png": {"min_visible": 70, "min_opaque": 35},
    "ambient_c_strip.png": {"min_visible": 200, "min_opaque": 80},
}

ALPHA_THRESHOLD = 24
OPAQUE_THRESHOLD = 160
CENTER_TOLERANCE = 0.12
MIN_PAIR_DIFFERENT_BYTES = 240
LOOP_MIN_IOU = 0.75
LOOP_MAX_MEAN_ABS = 30.0


def read_png_header(path):
    """Return (width, height, bit_depth, color_type, interlace) from IHDR."""
    with open(path, "rb") as handle:
        header = handle.read(33)
    if header[:8] != b"\x89PNG\r\n\x1a\n" or header[12:16] != b"IHDR":
        raise ValueError("invalid PNG header: " + path)
    w, h, depth, ctype, _, _, interlace = struct.unpack(">IIBBBBB", header[16:29])
    return w, h, depth, ctype, interlace


def frame_pixel_rows(rows, frame):
    """Extract one 32x32 RGBA frame as rows of bytes from a horizontal strip."""
    out = []
    x0 = frame * FRAME_SIZE
    for y in range(FRAME_SIZE):
        row = rows[y]
        out.append(row[x0 * 4:(x0 + FRAME_SIZE) * 4])
    return out


def visible_mask(frame_rows, threshold=ALPHA_THRESHOLD):
    mask = set()
    for y, row in enumerate(frame_rows):
        for x in range(FRAME_SIZE):
            if row[x * 4 + 3] >= threshold:
                mask.add((x, y))
    return mask


def bbox_for_mask(mask):
    xs = [p[0] for p in mask]
    ys = [p[1] for p in mask]
    return min(xs), min(ys), max(xs), max(ys)


def flattened_rgba(frame_rows):
    return [channel for row in frame_rows for channel in row]


class Level4AmbientArt(unittest.TestCase):
    """Contract checks for the Cel Shock ambient particle art."""

    def load_rgba8(self, filename):
        path = os.path.join(AMBIENT_DIR, filename)
        self.assertTrue(os.path.isfile(path), "missing assets/level4/ambient/" + filename)
        w, h, depth, ctype, interlace = read_png_header(path)
        self.assertEqual(depth, 8, filename + " must be 8-bit per channel")
        self.assertEqual(ctype, 6, filename + " must be RGBA (PNG color type 6)")
        self.assertEqual(interlace, 0, filename + " must be non-interlaced")
        if Image is not None:
            with Image.open(path) as image:
                self.assertEqual(image.mode, "RGBA", filename + " PIL mode")
                self.assertEqual(image.size, (w, h), filename + " PIL size disagrees with IHDR")
        rw, rh, rctype, rows = read_png(path)
        self.assertEqual((rw, rh, rctype), (w, h, 6), filename + " decoded PNG header mismatch")
        self.assertIsNotNone(rows, filename + " must decode as RGBA rows")
        return w, h, rows

    def assert_strip_contract(self, filename, spec):
        w, h, rows = self.load_rgba8(filename)
        self.assertEqual((w, h), STRIP_SIZE, filename + " exact strip size")
        self.assertEqual(w // FRAME_SIZE, FRAME_COUNT, filename + " must contain eight square frames")

        frames = [frame_pixel_rows(rows, frame) for frame in range(FRAME_COUNT)]
        masks = []
        for frame, frame_rows in enumerate(frames):
            with self.subTest(asset=filename, frame=frame):
                mask = visible_mask(frame_rows)
                masks.append(mask)
                self.assertGreaterEqual(
                    len(mask), spec["min_visible"],
                    "%s frame %d needs a clearly non-empty subject" % (filename, frame),
                )
                opaque = len(visible_mask(frame_rows, OPAQUE_THRESHOLD))
                self.assertGreaterEqual(
                    opaque, spec["min_opaque"],
                    "%s frame %d is too faint to read as a particle" % (filename, frame),
                )
                min_x, min_y, max_x, max_y = bbox_for_mask(mask)
                cx = (min_x + max_x + 1) * 0.5 / FRAME_SIZE
                cy = (min_y + max_y + 1) * 0.5 / FRAME_SIZE
                self.assertAlmostEqual(cx, 0.5, delta=CENTER_TOLERANCE,
                                       msg="%s frame %d subject off-centre horizontally (%.3f)" % (filename, frame, cx))
                self.assertAlmostEqual(cy, 0.5, delta=CENTER_TOLERANCE,
                                       msg="%s frame %d subject off-centre vertically (%.3f)" % (filename, frame, cy))
                corners = (
                    frame_rows[0][3], frame_rows[0][(FRAME_SIZE - 1) * 4 + 3],
                    frame_rows[-1][3], frame_rows[-1][(FRAME_SIZE - 1) * 4 + 3],
                )
                for alpha in corners:
                    self.assertLess(alpha, 16, "%s frame %d corners must stay transparent" % (filename, frame))

                dark = bright = 0
                for row in frame_rows:
                    for x in range(FRAME_SIZE):
                        r, g, b, a = row[x * 4:x * 4 + 4]
                        if a >= 128:
                            luminance = 0.2126 * r + 0.7152 * g + 0.0722 * b
                            dark += luminance < 70
                            bright += luminance > 100
                self.assertGreaterEqual(dark, 2, "%s frame %d needs its dark ink silhouette" % (filename, frame))
                self.assertGreaterEqual(bright, 2, "%s frame %d needs a bright cel fill" % (filename, frame))

        flat = [flattened_rgba(frame_rows) for frame_rows in frames]
        for left in range(FRAME_COUNT):
            for right in range(left + 1, FRAME_COUNT):
                with self.subTest(asset=filename, frame_pair=(left, right)):
                    different = sum(1 for a, b in zip(flat[left], flat[right]) if a != b)
                    self.assertGreaterEqual(
                        different, MIN_PAIR_DIFFERENT_BYTES,
                        "%s frames %d and %d do not differ enough" % (filename, left, right),
                    )

        first_last_iou = len(masks[0] & masks[-1]) / float(len(masks[0] | masks[-1]))
        mean_abs = sum(abs(a - b) for a, b in zip(flat[0], flat[-1])) / float(len(flat[0]))
        self.assertGreaterEqual(
            first_last_iou, LOOP_MIN_IOU,
            "%s frame 7 does not overlap frame 0 enough for a seamless loop (IoU %.3f)" % (filename, first_last_iou),
        )
        self.assertLessEqual(
            mean_abs, LOOP_MAX_MEAN_ABS,
            "%s frame 7 is too different from frame 0 (mean abs %.2f)" % (filename, mean_abs),
        )

    def test_sizes_and_format(self):
        self.assertTrue(os.path.isfile(BUILD_SCRIPT), "missing assets/level4/ambient/build.py")
        self.assertTrue(os.path.isfile(NOTES), "missing assets/level4/ambient/NOTES.md")
        with open(BUILD_SCRIPT, encoding="utf-8") as handle:
            source = handle.read()
        for token in ("BLENDER_EEVEE_NEXT", "ORTHO", "film_transparent", "FRAME_COUNT = 8", "np.repeat"):
            self.assertIn(token, source, "build.py missing procedural contract token " + token)

        for filename, spec in STRIP_SPECS.items():
            with self.subTest(asset=filename):
                self.assert_strip_contract(filename, spec)

        w, h, rows = self.load_rgba8("contact_sheet.png")
        self.assertEqual((w, h), CONTACT_SIZE, "contact_sheet.png exact size")
        total = w * h
        opaque = sum(1 for row in rows for alpha in row[3::4] if alpha >= 250)
        self.assertGreaterEqual(opaque / float(total), 0.98, "contact sheet should be essentially opaque")

        def pixel(x, y):
            return rows[y][x * 4:x * 4 + 4]

        dark = pixel(100, 250)
        grey = pixel(1450, 250)
        dark_lum = 0.2126 * dark[0] + 0.7152 * dark[1] + 0.0722 * dark[2]
        grey_lum = 0.2126 * grey[0] + 0.7152 * grey[1] + 0.0722 * grey[2]
        self.assertGreater(grey_lum - dark_lum, 25.0, "contact sheet needs distinct dark and mid-grey panels")


def sizes_and_format():
    """Alias entry point for AC-001."""
    suite = unittest.TestSuite([Level4AmbientArt("test_sizes_and_format")])
    result = unittest.TestResult()
    suite.run(result)
    if not result.wasSuccessful():
        details = "\n".join(tb for _, tb in result.failures + result.errors)
        raise AssertionError(details)


if __name__ == "__main__":
    unittest.main()
