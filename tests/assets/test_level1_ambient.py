"""Acceptance checks for the level 1 ambient particle strips.

From the repository root:
    timeout 1500 python3 -m unittest tests.assets.test_level1_ambient -v

The preferred pixel reader is Pillow (PIL).  The sandbox used for the art pass
may only ship Pillow inside applications rather than system Python, so the
test falls back to the repository's small stdlib PNG decoder when PIL is not
importable; every assertion remains the same either way.
"""
import os
import struct
import unittest

try:
    from PIL import Image
except ImportError:  # pragma: no cover - depends on the host Python image
    Image = None

from tests.assets.audition_check import read_png as read_png_stdlib

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
AMBIENT_DIR = os.path.join(ROOT, "assets", "level1", "ambient")
FRAME_COUNT = 8
FRAME_SIZE = 32
STRIP_SIZE = (256, 32)
CONTACT_SIZE = (1600, 900)
STRIP_FILES = (
    "ambient_a_strip.png",
    "ambient_b_strip.png",
    "ambient_c_strip.png",
)


def png_header(path):
    with open(path, "rb") as handle:
        data = handle.read(33)
    if data[:8] != b"\x89PNG\r\n\x1a\n" or data[12:16] != b"IHDR":
        raise AssertionError(path + " is not a PNG")
    width, height, depth, color_type, _, _, interlace = struct.unpack(">IIBBBBB", data[16:29])
    return width, height, depth, color_type, interlace


def load_rgba(path):
    """Return (size, flat RGBA bytes), validating exact PNG format first."""
    width, height, depth, color_type, interlace = png_header(path)
    assert color_type == 6, path + " must be RGBA (PNG colour type 6)"
    assert depth == 8, path + " must be 8-bit per channel"
    assert interlace == 0, path + " must be non-interlaced"
    if Image is not None:
        with Image.open(path) as image:
            assert image.mode == "RGBA", path + " must decode as RGBA"
            assert image.size == (width, height)
            return image.size, image.tobytes()
    rw, rh, rctype, rows = read_png_stdlib(path)
    assert (rw, rh, rctype) == (width, height, 6)
    assert rows is not None, path + " must decode as non-interlaced RGBA"
    return (width, height), b"".join(rows)


def frame_bytes(pixels, width, height, frame_index):
    x0 = frame_index * FRAME_SIZE * 4
    row_length = width * 4
    cell_length = FRAME_SIZE * 4
    return b"".join(
        pixels[y * row_length + x0:y * row_length + x0 + cell_length]
        for y in range(height)
    )


def mean_absolute_difference(first, second):
    return sum(abs(a - b) for a, b in zip(first, second)) / len(first)


def alpha_metrics(frame):
    alphas = frame[3::4]
    total = sum(alphas)
    weighted_x = sum(alpha * x for y in range(FRAME_SIZE) for x in range(FRAME_SIZE)
                     for alpha in (frame[(y * FRAME_SIZE + x) * 4 + 3],))
    weighted_y = sum(alpha * y for y in range(FRAME_SIZE) for x in range(FRAME_SIZE)
                     for alpha in (frame[(y * FRAME_SIZE + x) * 4 + 3],))
    return {
        "sum": total,
        "maximum": max(alphas),
        "covered": sum(1 for alpha in alphas if alpha > 64),
        "centroid": (weighted_x / total, weighted_y / total) if total else (0.0, 0.0),
    }


class Level1Ambient(unittest.TestCase):
    """ART-AMB-L1 contract checks."""

    def test_sizes_and_format(self):
        for filename in STRIP_FILES:
            with self.subTest(asset=filename):
                path = os.path.join(AMBIENT_DIR, filename)
                self.assertTrue(os.path.isfile(path), "missing assets/level1/ambient/" + filename)
                size, pixels = load_rgba(path)
                self.assertEqual(size, STRIP_SIZE, filename + " exact pixel size")

                width, height = size
                self.assertEqual(width, FRAME_COUNT * FRAME_SIZE)
                self.assertEqual(height, FRAME_SIZE)
                frames = [frame_bytes(pixels, width, height, index) for index in range(FRAME_COUNT)]

                for index, frame in enumerate(frames):
                    corners = (
                        frame[3],
                        frame[(FRAME_SIZE - 1) * 4 + 3],
                        frame[(FRAME_SIZE - 1) * FRAME_SIZE * 4 + 3],
                        frame[(FRAME_SIZE * FRAME_SIZE - 1) * 4 + 3],
                    )
                    for corner_alpha in corners:
                        self.assertLess(corner_alpha, 16,
                                        "%s frame %d corners must be transparent" % (filename, index))

                    metrics = alpha_metrics(frame)
                    self.assertGreater(metrics["sum"], 4000,
                                       "%s frame %d needs a clearly non-empty subject" % (filename, index))
                    self.assertGreater(metrics["maximum"], 200,
                                       "%s frame %d needs a solid readable core" % (filename, index))
                    self.assertGreater(metrics["covered"], 20,
                                       "%s frame %d needs more than isolated stray pixels" % (filename, index))
                    centre_x, centre_y = metrics["centroid"]
                    self.assertLess(abs(centre_x - (FRAME_SIZE - 1) * 0.5), 4.0,
                                    "%s frame %d subject must stay horizontally centred" % (filename, index))
                    self.assertLess(abs(centre_y - (FRAME_SIZE - 1) * 0.5), 4.0,
                                    "%s frame %d subject must stay vertically centred" % (filename, index))

                for first in range(FRAME_COUNT):
                    for second in range(first + 1, FRAME_COUNT):
                        difference = mean_absolute_difference(frames[first], frames[second])
                        self.assertGreater(
                            difference, 0.35,
                            "%s frames %d and %d are too similar; animation frames must differ" %
                            (filename, first, second),
                        )

                loop_difference = mean_absolute_difference(frames[0], frames[-1])
                self.assertLess(
                    loop_difference, 8.0,
                    "%s first/last frames must be close enough for a seamless loop (mean diff %.2f)" %
                    (filename, loop_difference),
                )

        contact_path = os.path.join(AMBIENT_DIR, "contact_sheet.png")
        self.assertTrue(os.path.isfile(contact_path), "missing assets/level1/ambient/contact_sheet.png")
        contact_size, contact_pixels = load_rgba(contact_path)
        self.assertEqual(contact_size, CONTACT_SIZE, "contact_sheet.png exact pixel size")
        self.assertEqual(contact_pixels[3], 255, "contact sheet must be an opaque review image")
        self.assertEqual(contact_pixels[-1], 255, "contact sheet must be an opaque review image")


def sizes_and_format():
    """Alias entry point for AC-001."""
    suite = unittest.TestSuite([Level1Ambient("test_sizes_and_format")])
    result = unittest.TestResult()
    suite.run(result)
    if not result.wasSuccessful():
        details = "\n".join(tb for _, tb in result.failures + result.errors)
        raise AssertionError(details)


if __name__ == "__main__":
    unittest.main()
