"""Acceptance tests for Level 1 track terrain (s03-s06) and set pieces.

From the repo root:
    timeout 1500 python3 -m unittest tests.assets.test_level1_track_terrain -v
"""
import os
import struct
import unittest

from tests.assets.audition_check import alpha_stats, read_png

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
TRACK_DIR = os.path.join(ROOT, "assets", "level1", "track")
BUILD_DIR = os.path.join(TRACK_DIR, "_build_terrain")

OVERLAP_ART_PX = 192

TERRAIN_FILES = (
    ("s03_foundry_intake/terrain.png", (3264, 1080)),
    ("s04_foundry_stacks/terrain.png", (3264, 1080)),
    ("s05_coolant_trench/terrain.png", (3264, 1080)),
    ("s06_storm_front/terrain.png", (3264, 1080)),
)

SET_PIECE_FILES = (
    ("s01_neon_gate/billboard.png", (360, 144)),
    ("s02_neon_boulevard/holo_tower.png", (180, 300)),
    ("s04_foundry_stacks/vent_turret.png", (144, 60)),
    ("s04_foundry_stacks/stack_light.png", (120, 90)),
    ("s05_coolant_trench/coolant_valve.png", (225, 72)),
    ("s06_storm_front/storm_pylon.png", (135, 225)),
)


def read_png_ihdr(path):
    """Return (width, height, bit_depth, color_type) from a PNG IHDR chunk."""
    with open(path, "rb") as f:
        data = f.read(33)
    if data[:8] != b"\x89PNG\r\n\x1a\n" or data[12:16] != b"IHDR":
        raise ValueError("not a valid PNG: " + path)
    w, h, depth, ctype, _, _, _ = struct.unpack(">IIBBBBB", data[16:29])
    return w, h, depth, ctype


class Level1TrackTerrain(unittest.TestCase):
    """Contract checks for TRK-TERRAIN deliverables."""

    def _load_rgba8(self, rel_path):
        path = os.path.join(TRACK_DIR, rel_path)
        self.assertTrue(os.path.isfile(path), "missing " + rel_path)
        w, h, depth, ctype = read_png_ihdr(path)
        self.assertEqual(ctype, 6, rel_path + " must be RGBA (PNG color type 6)")
        self.assertEqual(depth, 8, rel_path + " must be 8-bit per channel")
        rw, rh, rctype, rows = read_png(path)
        self.assertEqual((rw, rh, rctype), (w, h, 6))
        self.assertIsNotNone(rows, rel_path + " must be non-interlaced RGBA")
        return w, h, rows

    def test_sizes_and_format(self):
        # 1. Opaque terrain strips (s03-s06)
        for rel, expected_size in TERRAIN_FILES:
            with self.subTest(asset=rel):
                w, h, rows = self._load_rgba8(rel)
                self.assertEqual((w, h), expected_size, rel + " exact pixel size")
                clear, solid = alpha_stats(rows, w)
                self.assertEqual(clear, 0.0, rel + " terrain must be opaque")
                self.assertGreaterEqual(solid, 0.999, rel + " terrain must be opaque")

        # 2. Transparent set-piece sprites (1.5x SetPieceDef.size)
        for rel, expected_size in SET_PIECE_FILES:
            with self.subTest(asset=rel):
                w, h, rows = self._load_rgba8(rel)
                self.assertEqual((w, h), expected_size, rel + " exact pixel size")
                clear, solid = alpha_stats(rows, w)
                self.assertGreater(clear, 0.05, rel + " must have transparent background")
                self.assertGreater(solid, 0.01, rel + " looks empty")
                corners = (rows[0][3], rows[0][-1], rows[-1][3], rows[-1][-1])
                for corner_alpha in corners:
                    self.assertLess(corner_alpha, 16, rel + " corners must be transparent")

        # 3. Contact sheet & build artifacts
        sheet_rel = "_build_terrain/contact_sheet.png"
        sw, sh, _ = self._load_rgba8(sheet_rel)
        self.assertGreaterEqual(sw, 1280, "contact_sheet width")
        self.assertGreaterEqual(sh, 720, "contact_sheet height")
        self.assertLessEqual(sw * sh, 4096 * 4096, "contact_sheet area limit")

        for extra in ("build.py", "NOTES.md"):
            self.assertTrue(
                os.path.isfile(os.path.join(BUILD_DIR, extra)),
                "missing _build_terrain/" + extra,
            )

    def test_edges_match(self):
        """Neighbouring terrain chunks (s03->s04->s05->s06) share 192 art px of pixel-identical content."""
        loaded = []
        for rel, _ in TERRAIN_FILES:
            w, h, rows = self._load_rgba8(rel)
            loaded.append((rel, w, h, rows))

        overlap_bytes = OVERLAP_ART_PX * 4
        for idx in range(len(loaded) - 1):
            rel_a, wa, ha, rows_a = loaded[idx]
            rel_b, wb, hb, rows_b = loaded[idx + 1]
            with self.subTest(pair=f"{rel_a} -> {rel_b}"):
                self.assertEqual(ha, hb, "heights must match across boundary")
                mismatches = 0
                for y in range(ha):
                    right_a = rows_a[y][-overlap_bytes:]
                    left_b = rows_b[y][:overlap_bytes]
                    if right_a != left_b:
                        mismatches += 1
                self.assertEqual(
                    mismatches,
                    0,
                    f"{rel_a} right {OVERLAP_ART_PX} px != {rel_b} left {OVERLAP_ART_PX} px ({mismatches} rows differ)",
                )


if __name__ == "__main__":
    unittest.main()
