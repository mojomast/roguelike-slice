"""Acceptance tests for Level 1 track far (0.25) and mid (0.50) STRIP layers.

Run from the repo root:
    timeout 1500 python3 -m unittest tests.assets.test_level1_track_farmid -v
"""
import os
import struct
import unittest

from tests.assets.audition_check import alpha_stats, read_png

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
TRACK_DIR = os.path.join(ROOT, "assets", "level1", "track")
BUILD_DIR = os.path.join(TRACK_DIR, "_build_farmid")

SEGMENTS = (
    "s01_neon_gate",
    "s02_neon_boulevard",
    "s03_foundry_intake",
    "s04_foundry_stacks",
    "s05_coolant_trench",
    "s06_storm_front",
    "s07_storm_eye",
    "s08_core_arena",
)

EXPECTED_SIZES = {
    "far": {
        seg: ((2400, 1080) if seg == "s08_core_arena" else (960, 1080))
        for seg in SEGMENTS
    },
    "mid": {
        seg: ((2688, 1080) if seg == "s08_core_arena" else (1728, 1080))
        for seg in SEGMENTS
    },
}

OVERLAP_ART_PX = 192
LANE_Y_TOP = 180   # 120 logical * 1.5
LANE_Y_BOT = 900   # 600 logical * 1.5
LANE_MAX_VAL_U8 = 180  # ~70.6% of 255


def _ihdr_info(path):
    with open(path, "rb") as f:
        header = f.read(33)
    if header[:8] != b"\x89PNG\r\n\x1a\n" or header[12:16] != b"IHDR":
        raise ValueError("invalid PNG IHDR: " + path)
    w, h, depth, ctype, _comp, _filt, interlace = struct.unpack(">IIBBBBB", header[16:29])
    return w, h, depth, ctype, interlace


class Level1TrackFarMidTests(unittest.TestCase):
    def _chunk_path(self, seg, layer):
        return os.path.join(TRACK_DIR, seg, layer + ".png")

    def test_sizes_and_format(self):
        # Verify build script, notes, and contact sheet exist and follow conventions
        build_py = os.path.join(BUILD_DIR, "build.py")
        notes_md = os.path.join(BUILD_DIR, "NOTES.md")
        sheet_png = os.path.join(BUILD_DIR, "contact_sheet.png")
        for req in (build_py, notes_md, sheet_png):
            self.assertTrue(os.path.isfile(req), "missing " + req)

        with open(build_py, encoding="utf-8") as f:
            src = f.read()
        for token in ("level1_assets", "neon_style", "STYLE", "BUILDERS", "LEVEL1_OUT"):
            self.assertIn(token, src, "build.py must reference " + token)

        sw, sh, sdepth, sctype, sinterlace = _ihdr_info(sheet_png)
        self.assertEqual((sdepth, sctype, sinterlace), (8, 6, 0), "contact_sheet must be 8-bit RGBA")
        self.assertGreaterEqual(sw, 1280)
        self.assertGreaterEqual(sh, 720)
        self.assertLessEqual(sw * sh, 4096 * 4096)

        # Verify every owned far and mid PNG
        for layer in ("far", "mid"):
            for seg in SEGMENTS:
                path = self._chunk_path(seg, layer)
                rel = f"{seg}/{layer}.png"
                with self.subTest(asset=rel):
                    self.assertTrue(os.path.isfile(path), "missing " + rel)
                    iw, ih, depth, ctype, interlace = _ihdr_info(path)
                    self.assertEqual((iw, ih), EXPECTED_SIZES[layer][seg], rel + " size")
                    self.assertEqual(depth, 8, rel + " must be 8-bit")
                    self.assertEqual(ctype, 6, rel + " must be RGBA (color type 6)")
                    self.assertEqual(interlace, 0, rel + " must be non-interlaced")

                    w, h, rctype, rows = read_png(path)
                    self.assertEqual((w, h, rctype), (iw, ih, 6))
                    self.assertIsNotNone(rows)

                    clear, _solid = alpha_stats(rows, w)
                    self.assertGreater(clear, 0.15, rel + " must be transparent above silhouettes")
                    self.assertLess(clear, 0.95, rel + " looks empty")
                    # Top row must be transparent sky
                    self.assertLess(max(rows[0][3::4]), 16, rel + " top row must be transparent")

                    # Bullet-lane readability: visible pixels in y 180..900 stay below ~70% value
                    max_lane_val = 0
                    for y in range(LANE_Y_TOP, LANE_Y_BOT):
                        row = rows[y]
                        for i in range(0, len(row), 4):
                            if row[i + 3] > 16:
                                v = max(row[i], row[i + 1], row[i + 2])
                                if v > max_lane_val:
                                    max_lane_val = v
                    self.assertLessEqual(
                        max_lane_val,
                        LANE_MAX_VAL_U8,
                        f"{rel} bullet lane max value {max_lane_val} exceeds cap {LANE_MAX_VAL_U8}",
                    )

    def test_edges_match(self):
        overlap_bytes = OVERLAP_ART_PX * 4
        for layer in ("far", "mid"):
            prev_seg = None
            prev_w = 0
            prev_rows = None
            for seg in SEGMENTS:
                w, h, ctype, rows = read_png(self._chunk_path(seg, layer))
                self.assertEqual(ctype, 6)
                if prev_rows is not None:
                    with self.subTest(layer=layer, seam=f"{prev_seg}->{seg}"):
                        self.assertEqual(len(rows), len(prev_rows))
                        left_offset = (prev_w - OVERLAP_ART_PX) * 4
                        mismatched = 0
                        for y in range(h):
                            if prev_rows[y][left_offset:] != rows[y][:overlap_bytes]:
                                mismatched += 1
                        self.assertEqual(
                            mismatched,
                            0,
                            f"{layer} seam {prev_seg} -> {seg} has {mismatched} mismatched rows across 192px overlap",
                        )
                prev_seg, prev_w, prev_rows = seg, w, rows


if __name__ == "__main__":
    unittest.main()
