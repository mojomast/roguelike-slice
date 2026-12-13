"""Acceptance checks for Level 2 ambient particle strips.

From the repository root:
    timeout 1500 python3 -m unittest tests.assets.test_level2_ambient -v

Pillow is used when available; the committed stdlib PNG reader is the fallback
so this test remains runnable in the minimal headless asset environment.
"""
import os
import struct
import unittest

from tests.assets.audition_check import read_png

try:
    from PIL import Image
except ImportError:  # pragma: no cover - depends on the local Python image stack
    Image = None

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
AMBIENT_DIR = os.path.join(ROOT, "assets", "level2", "ambient")

STRIP_SIZE = (256, 32)
FRAME_SIZE = 32
FRAME_COUNT = 8
CONTACT_SIZE = (1600, 900)
STRIPS = (
    "ambient_a_strip.png",
    "ambient_b_strip.png",
    "ambient_c_strip.png",
)
MIN_VISIBLE_PIXELS = 24
CENTER_TOLERANCE = 0.18
LOOP_MEAN_DELTA_MAX = 12.0
FRAME_MEAN_DELTA_MIN = 0.15


def read_png_header(path):
    """Return (width, height, bit_depth, color_type) from the PNG IHDR."""
    with open(path, "rb") as handle:
        data = handle.read(33)
    if data[:8] != b"\x89PNG\r\n\x1a\n" or data[12:16] != b"IHDR":
        raise ValueError("not a valid PNG: " + path)
    width, height, depth, ctype, _, _, _ = struct.unpack(">IIBBBBB", data[16:29])
    return width, height, depth, ctype


def load_rgba_rows(path):
    """Return rows as bytes using Pillow when present, otherwise stdlib PNG decoding."""
    if Image is not None:
        with Image.open(path) as image:
            if image.mode != "RGBA":
                return None
            width, height = image.size
            raw = image.tobytes()
        return [raw[y * width * 4:(y + 1) * width * 4] for y in range(height)]
    _, _, _, rows = read_png(path)
    return rows


def frame_bytes(rows, frame_index):
    x0 = frame_index * FRAME_SIZE * 4
    x1 = (frame_index + 1) * FRAME_SIZE * 4
    return b"".join(row[x0:x1] for row in rows)


def visible_bbox(data):
    min_x, max_x = FRAME_SIZE, -1
    min_y, max_y = FRAME_SIZE, -1
    visible = 0
    for y in range(FRAME_SIZE):
        for x in range(FRAME_SIZE):
            alpha = data[(y * FRAME_SIZE + x) * 4 + 3]
            if alpha >= 16:
                visible += 1
                min_x = min(min_x, x)
                max_x = max(max_x, x)
                min_y = min(min_y, y)
                max_y = max(max_y, y)
    if not visible:
        return None, 0
    return (min_x, max_x, min_y, max_y), visible


def mean_absolute_delta(first, second):
    return sum(abs(a - b) for a, b in zip(first, second)) / len(first)


def check_sizes_and_format(case):
    """Check exact PNG contracts, per-frame occupancy, motion and loop closure."""
    for filename in STRIPS + ("contact_sheet.png",):
        path = os.path.join(AMBIENT_DIR, filename)
        with case.subTest(png=filename):
            case.assertTrue(os.path.isfile(path), "missing assets/level2/ambient/" + filename)
            width, height, depth, ctype = read_png_header(path)
            case.assertEqual(ctype, 6, filename + " must be RGBA (PNG color type 6)")
            case.assertEqual(depth, 8, filename + " must be 8-bit per channel")
            rows = load_rgba_rows(path)
            case.assertIsNotNone(rows, filename + " must decode as non-interlaced RGBA")
            expected = CONTACT_SIZE if filename == "contact_sheet.png" else STRIP_SIZE
            case.assertEqual((width, height), expected, filename + " exact pixel size")

    for filename in STRIPS:
        path = os.path.join(AMBIENT_DIR, filename)
        rows = load_rgba_rows(path)
        frames = [frame_bytes(rows, index) for index in range(FRAME_COUNT)]
        for index, data in enumerate(frames):
            with case.subTest(strip=filename, frame=index):
                bbox, visible = visible_bbox(data)
                case.assertIsNotNone(bbox, "%s frame %d has no visible subject" % (filename, index))
                case.assertGreaterEqual(
                    visible, MIN_VISIBLE_PIXELS,
                    "%s frame %d has too little visible subject" % (filename, index),
                )
                min_x, max_x, min_y, max_y = bbox
                center_x = (min_x + max_x) * 0.5 / (FRAME_SIZE - 1)
                center_y = (min_y + max_y) * 0.5 / (FRAME_SIZE - 1)
                case.assertAlmostEqual(
                    center_x, 0.5, delta=CENTER_TOLERANCE,
                    msg="%s frame %d subject is horizontally off-centre" % (filename, index),
                )
                case.assertAlmostEqual(
                    center_y, 0.5, delta=CENTER_TOLERANCE,
                    msg="%s frame %d subject is vertically off-centre" % (filename, index),
                )
                corners = (data[3], data[(FRAME_SIZE - 1) * 4 + 3],
                           data[(FRAME_SIZE - 1) * FRAME_SIZE * 4 + 3], data[-1])
                for corner in corners:
                    case.assertLess(corner, 16, "%s frame %d corners must be transparent" % (filename, index))

        case.assertEqual(
            len(set(frames)), FRAME_COUNT,
            filename + " frames must all differ from each other",
        )
        for index in range(1, FRAME_COUNT):
            case.assertGreater(
                mean_absolute_delta(frames[index - 1], frames[index]), FRAME_MEAN_DELTA_MIN,
                "%s frames %d/%d do not animate" % (filename, index - 1, index),
            )
        loop_delta = mean_absolute_delta(frames[0], frames[-1])
        case.assertLessEqual(
            loop_delta, LOOP_MEAN_DELTA_MAX,
            "%s first/last frames differ by %.3f, above the loop tolerance" % (filename, loop_delta),
        )


class Level2Ambient(unittest.TestCase):
    """Contract checks for ART-AMB-L2 deliverables."""

    def test_sizes_and_format(self):
        self.sizes_and_format()

    def sizes_and_format(self):
        check_sizes_and_format(self)
        for filename in ("build.py", "NOTES.md"):
            self.assertTrue(
                os.path.isfile(os.path.join(AMBIENT_DIR, filename)),
                "missing assets/level2/ambient/" + filename,
            )
        with open(os.path.join(AMBIENT_DIR, "build.py"), encoding="utf-8") as handle:
            source = handle.read()
        self.assertIn("bpy", source, "build.py must run inside Blender")
        self.assertIn("numpy", source, "build.py must use deterministic numpy compositing")
        self.assertIn("ORTHO", source, "build.py must configure an orthographic particle stage")


if __name__ == "__main__":
    unittest.main()
