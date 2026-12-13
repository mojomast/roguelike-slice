"""Acceptance tests for Level 3 ambient foreground particle strips (ART-AMB-L3).

Run from the repo root:
    timeout 1500 python3 -m unittest tests.assets.test_level3_ambient -v

The sandbox has no Pillow wheel, so this follows the repository's other asset
acceptance tests and uses the stdlib PNG decoder in tests.assets.audition_check.
"""
import os
import struct
import unittest

from tests.assets.audition_check import alpha_stats, read_png

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
AMBIENT_DIR = os.path.join(ROOT, "assets", "level3", "ambient")
BUILD_SCRIPT = os.path.join(AMBIENT_DIR, "build.py")
NOTES = os.path.join(AMBIENT_DIR, "NOTES.md")

FRAME_COUNT = 8
FRAME_W = 32
FRAME_H = 32
STRIP_SIZE = (FRAME_W * FRAME_COUNT, FRAME_H)
CONTACT_SIZE = (1600, 900)
STRIPS = ("ambient_a_strip", "ambient_b_strip", "ambient_c_strip")

MIN_VISIBLE_PIXELS = 48
MIN_OPAQUE_PIXELS = 32
CENTER_TOLERANCE = 0.20
MIN_CONSECUTIVE_DIFF = 0.8
MIN_OPPOSED_DIFF = 1.0
MAX_LOOP_DIFF = 24.0
MIN_LOOP_SIMILARITY = 0.88


def read_png_ihdr(path):
    """Return (width, height, bit_depth, color_type, interlace) from PNG IHDR."""
    with open(path, "rb") as f:
        header = f.read(33)
    if len(header) < 33 or header[:8] != b"\x89PNG\r\n\x1a\n" or header[12:16] != b"IHDR":
        raise ValueError("invalid PNG header: " + path)
    w, h, depth, ctype, _comp, _filt, interlace = struct.unpack(">IIBBBBB", header[16:29])
    return w, h, depth, ctype, interlace


def frame_blob(rows, frame):
    """Return one 32x32 RGBA frame as bytes from a horizontal strip."""
    x0 = frame * FRAME_W * 4
    x1 = x0 + FRAME_W * 4
    return b"".join(row[x0:x1] for row in rows)


def mean_abs_diff(blob_a, blob_b):
    return sum(abs(a - b) for a, b in zip(blob_a, blob_b)) / float(len(blob_a))


def visible_bbox(blob):
    """Return the bbox of pixels with meaningful alpha as (min_x, max_x, min_y, max_y)."""
    min_x, max_x = FRAME_W, -1
    min_y, max_y = FRAME_H, -1
    for y in range(FRAME_H):
        row = blob[y * FRAME_W * 4:(y + 1) * FRAME_W * 4]
        for x in range(FRAME_W):
            if row[x * 4 + 3] >= 16:
                min_x = min(min_x, x)
                max_x = max(max_x, x)
                min_y = min(min_y, y)
                max_y = max(max_y, y)
    if max_x < min_x or max_y < min_y:
        return None
    return min_x, max_x, min_y, max_y


def luma_at(row, x):
    off = x * 4
    return (row[off] + row[off + 1] + row[off + 2]) / (3.0 * 255.0)


class Level3AmbientArt(unittest.TestCase):
    """Contract checks for ART-AMB-L3 deliverables."""

    def _check_rgba8(self, path, label):
        self.assertTrue(os.path.isfile(path), "missing " + label)
        w, h, depth, ctype, interlace = read_png_ihdr(path)
        self.assertEqual((depth, ctype, interlace), (8, 6, 0),
                         label + " must be 8-bit non-interlaced RGBA")
        rw, rh, rctype, rows = read_png(path)
        self.assertEqual((rw, rh, rctype), (w, h, 6), label + " IHDR/decoder mismatch")
        self.assertIsNotNone(rows, label + " rows failed to decode")
        return w, h, rows

    def test_sizes_and_format(self):
        self.assertTrue(os.path.isfile(BUILD_SCRIPT), "missing assets/level3/ambient/build.py")
        self.assertTrue(os.path.isfile(NOTES), "missing assets/level3/ambient/NOTES.md")
        with open(BUILD_SCRIPT, encoding="utf-8") as f:
            src = f.read()
        for token in ("ASSETS", "STYLE", "BUILDERS", "BLENDER_EEVEE_NEXT", "ORTHO", "SUPER"):
            self.assertIn(token, src, "build.py must define/use " + token)

        for name in STRIPS:
            filename = name + ".png"
            path = os.path.join(AMBIENT_DIR, filename)
            with self.subTest(asset=filename):
                w, h, rows = self._check_rgba8(path, filename)
                self.assertEqual((w, h), STRIP_SIZE, filename + " exact strip size")
                clear, solid = alpha_stats(rows, w)
                self.assertGreater(clear, 0.10, filename + " needs a transparent background")
                self.assertGreater(solid, 0.01, filename + " looks empty")
                corners = (rows[0][3], rows[0][-1], rows[-1][3], rows[-1][-1])
                for corner_alpha in corners:
                    self.assertLess(corner_alpha, 16, filename + " corners must be transparent")

                frames = [frame_blob(rows, frame) for frame in range(FRAME_COUNT)]
                self.assertEqual(len(set(frames)), FRAME_COUNT, filename + " frames must all differ")

                for frame, blob in enumerate(frames):
                    with self.subTest(asset=filename, frame=frame):
                        visible = sum(1 for alpha in blob[3::4] if alpha >= 16)
                        opaque = sum(1 for alpha in blob[3::4] if alpha >= 128)
                        self.assertGreaterEqual(visible, MIN_VISIBLE_PIXELS,
                                                filename + " frame %d subject is too faint" % frame)
                        self.assertGreaterEqual(opaque, MIN_OPAQUE_PIXELS,
                                                filename + " frame %d subject lacks a solid core" % frame)
                        bbox = visible_bbox(blob)
                        self.assertIsNotNone(bbox, filename + " frame %d is empty" % frame)
                        min_x, max_x, min_y, max_y = bbox
                        cx = (min_x + max_x) * 0.5 / float(FRAME_W)
                        cy = (min_y + max_y) * 0.5 / float(FRAME_H)
                        self.assertAlmostEqual(cx, 0.5, delta=CENTER_TOLERANCE,
                                               msg=filename + " frame %d not horizontally centred" % frame)
                        self.assertAlmostEqual(cy, 0.5, delta=CENTER_TOLERANCE,
                                               msg=filename + " frame %d not vertically centred" % frame)
                        self.assertGreaterEqual(min_x, 2, filename + " frame %d touches the left edge" % frame)
                        self.assertLessEqual(max_x, FRAME_W - 3, filename + " frame %d touches the right edge" % frame)
                        self.assertGreaterEqual(min_y, 2, filename + " frame %d touches the top edge" % frame)
                        self.assertLessEqual(max_y, FRAME_H - 3, filename + " frame %d touches the bottom edge" % frame)

                for frame in range(FRAME_COUNT):
                    consecutive = mean_abs_diff(frames[frame], frames[(frame + 1) % FRAME_COUNT])
                    self.assertGreater(
                        consecutive, MIN_CONSECUTIVE_DIFF,
                        filename + " frames %d/%d are too similar" % (frame, (frame + 1) % FRAME_COUNT),
                    )

                self.assertGreater(
                    mean_abs_diff(frames[0], frames[FRAME_COUNT // 2]), MIN_OPPOSED_DIFF,
                    filename + " halfway frame does not read as animation",
                )
                loop_diff = mean_abs_diff(frames[0], frames[-1])
                loop_similarity = 1.0 - loop_diff / 255.0
                self.assertLess(
                    loop_diff, MAX_LOOP_DIFF,
                    filename + " first/last loop transition is too abrupt (diff=%.2f)" % loop_diff,
                )
                self.assertGreaterEqual(
                    loop_similarity, MIN_LOOP_SIMILARITY,
                    filename + " first/last similarity %.3f below %.3f" % (loop_similarity, MIN_LOOP_SIMILARITY),
                )

        sheet_path = os.path.join(AMBIENT_DIR, "contact_sheet.png")
        sw, sh, srows = self._check_rgba8(sheet_path, "contact_sheet.png")
        self.assertEqual((sw, sh), CONTACT_SIZE, "contact_sheet exact size")
        self.assertTrue(all(alpha == 255 for row in srows for alpha in row[3::4]),
                        "contact_sheet must be fully opaque")
        top_luma = luma_at(srows[12], 12)
        bottom_luma = luma_at(srows[-12], 12)
        self.assertLess(top_luma, 0.16, "contact_sheet upper panel should be dark")
        self.assertGreater(bottom_luma, top_luma + 0.15,
                           "contact_sheet lower panel should be a lighter mid-grey")
        self.assertLess(bottom_luma, 0.72, "contact_sheet lower panel should stay mid-grey, not white")
        _, sheet_solid = alpha_stats(srows, sw)
        self.assertGreater(sheet_solid, 0.50, "contact_sheet looks empty")

    def test_notes_documentation(self):
        with open(NOTES, encoding="utf-8") as f:
            notes = f.read().lower()
        for token in ("ambient_a_strip", "ambient_b_strip", "ambient_c_strip", "loop", "blender"):
            self.assertIn(token, notes, "NOTES.md must document " + token)


def sizes_and_format():
    """Alias entry point for AC-001."""
    suite = unittest.TestSuite([Level3AmbientArt("test_sizes_and_format")])
    result = unittest.TestResult()
    suite.run(result)
    if not result.wasSuccessful():
        details = "\n".join(tb for _, tb in result.failures + result.errors)
        raise AssertionError(details)


if __name__ == "__main__":
    unittest.main()
