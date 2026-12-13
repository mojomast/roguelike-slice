"""Acceptance tests for Level 2 hard-surface pixel VFX strips (assets/level2/).

From the repo root:
    timeout 900 python3 -m unittest tests.assets.test_level2_vfx -v
"""
import os
import re
import struct
import unittest

from tests.assets.audition_check import read_png

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
LEVEL2_DIR = os.path.join(ROOT, "assets", "level2")
SKIN_TRES = os.path.join(ROOT, "data", "art", "hardsurface_pixel.tres")
LEVEL1_KEYS_TRES = os.path.join(ROOT, "data", "art", "level1_keys.tres")

# (key, filename, expected_frames, expected_size)
EXPECTED_VFX = (
    ("explosion_small", "explosion_small_strip8.png", 8, (512, 64)),
    ("explosion_large", "explosion_large_strip10.png", 10, (1280, 128)),
    ("impact_spark", "impact_spark_strip4.png", 4, (128, 32)),
    ("smoke_puff", "smoke_puff_strip6.png", 6, (384, 64)),
    ("shockwave_ring", "shockwave_ring_strip6.png", 6, (768, 128)),
    ("muzzle_flash", "muzzle_flash_strip3.png", 3, (96, 32)),
)

CORNER_ALPHA_MAX = 16


def read_png_ihdr(path):
    """Return (width, height, bit_depth, color_type) from a PNG IHDR chunk."""
    with open(path, "rb") as f:
        data = f.read(33)
    if data[:8] != b"\x89PNG\r\n\x1a\n" or data[12:16] != b"IHDR":
        raise ValueError("not a valid PNG: " + path)
    w, h, depth, ctype, _, _, _ = struct.unpack(">IIBBBBB", data[16:29])
    return w, h, depth, ctype


def parse_search_dirs(tres_path):
    """Extract PackedStringArray entries from search_dirs in a .tres file."""
    with open(tres_path, encoding="utf-8") as f:
        text = f.read()
    m = re.search(r"search_dirs\s*=\s*PackedStringArray\(([^)]*)\)", text)
    if not m:
        return []
    return re.findall(r'"([^"]+)"', m.group(1))


def parse_frame_counts(tres_path):
    """Extract frame_counts dictionary {key: int} from a .tres ArtKeyMap."""
    with open(tres_path, encoding="utf-8") as f:
        text = f.read()
    m = re.search(r"frame_counts\s*=\s*\{([^}]*)\}", text, re.S)
    if not m:
        return {}
    counts = {}
    for key, val in re.findall(r'"([^"]+)"\s*:\s*(\d+)', m.group(1)):
        counts[key] = int(val)
    return counts


def frame_alpha_sum(rows, x0, fw):
    """Sum the alpha channel over all pixels in a horizontal frame slice."""
    total = 0
    for row in rows:
        for x in range(x0, x0 + fw):
            total += row[x * 4 + 3]
    return total


class Level2Vfx(unittest.TestCase):
    """Contract checks for ART-L2VFX deliverables."""

    def _load_rgba8(self, filename):
        path = os.path.join(LEVEL2_DIR, filename)
        self.assertTrue(os.path.isfile(path), "missing assets/level2/" + filename)
        w, h, depth, ctype = read_png_ihdr(path)
        self.assertEqual(ctype, 6, filename + " must be RGBA (PNG color type 6)")
        self.assertEqual(depth, 8, filename + " must be 8-bit per channel")
        rw, rh, rctype, rows = read_png(path)
        self.assertEqual((rw, rh, rctype), (w, h, 6))
        self.assertIsNotNone(rows, filename + " must be non-interlaced RGBA")
        return w, h, rows

    def test_sizes_and_format(self):
        for key, filename, frames, expected_size in EXPECTED_VFX:
            with self.subTest(asset=filename):
                w, h, rows = self._load_rgba8(filename)
                self.assertEqual((w, h), expected_size, filename + " exact pixel size")
                self.assertEqual(w % frames, 0, filename + " width must divide evenly by frames")

                # Overall PNG corners must be transparent
                corners = (rows[0][3], rows[0][-1], rows[-1][3], rows[-1][-1])
                for corner_alpha in corners:
                    self.assertLess(corner_alpha, CORNER_ALPHA_MAX, filename + " corners must be transparent")

                fw = w // frames
                alpha_sums = []
                for idx in range(frames):
                    x0 = idx * fw
                    x1 = x0 + fw - 1
                    f_corners = (
                        rows[0][x0 * 4 + 3],
                        rows[0][x1 * 4 + 3],
                        rows[-1][x0 * 4 + 3],
                        rows[-1][x1 * 4 + 3],
                    )
                    for ca in f_corners:
                        self.assertLess(
                            ca,
                            CORNER_ALPHA_MAX,
                            f"{filename} frame {idx} corners must be transparent",
                        )
                    asum = frame_alpha_sum(rows, x0, fw)
                    self.assertGreater(asum, 0, f"{filename} frame {idx} must be non-empty")
                    alpha_sums.append(asum)

                peak = max(alpha_sums)
                self.assertLess(
                    alpha_sums[-1],
                    peak,
                    f"{filename} last frame alpha sum ({alpha_sums[-1]}) must be lower than peak ({peak})",
                )
                self.assertLess(
                    alpha_sums[0],
                    peak,
                    f"{filename} frame 0 alpha sum ({alpha_sums[0]}) should grow to peak ({peak})",
                )

        # Contact sheet and build script
        sw, sh, _ = self._load_rgba8("vfx_contact.png")
        self.assertGreaterEqual(sw, 1280, "vfx_contact width")
        self.assertGreaterEqual(sh, 720, "vfx_contact height")
        self.assertLessEqual(sw * sh, 4096 * 4096, "vfx_contact area limit")
        self.assertTrue(
            os.path.isfile(os.path.join(LEVEL2_DIR, "build_vfx.py")),
            "missing assets/level2/build_vfx.py",
        )

    def test_keys_resolve(self):
        self.assertTrue(os.path.isfile(LEVEL1_KEYS_TRES), "missing data/art/level1_keys.tres")
        self.assertTrue(os.path.isfile(SKIN_TRES), "missing data/art/hardsurface_pixel.tres")

        l1_frames = parse_frame_counts(LEVEL1_KEYS_TRES)
        search_dirs = parse_search_dirs(SKIN_TRES)
        self.assertGreaterEqual(len(search_dirs), 1, "hardsurface_pixel.tres must list search_dirs")
        self.assertEqual(
            search_dirs[0],
            "res://assets/level2",
            "hardsurface_pixel.tres must search res://assets/level2 first",
        )

        level2_files = sorted(os.listdir(LEVEL2_DIR))
        for key, filename, expected_frames, _ in EXPECTED_VFX:
            with self.subTest(key=key):
                self.assertIn(key, l1_frames, f"{key} missing from data/art/level1_keys.tres frame_counts")
                # Match SkinDef._resolve_stem logic: <key>_strip<N>.png
                matches = [
                    f for f in level2_files
                    if f.startswith(key + "_strip") and f.endswith(".png") and not f.endswith("_n.png")
                ]
                self.assertEqual(matches, [filename], f"{key} must resolve to {filename} in assets/level2")
                strip_str = filename[len(key + "_strip") : -len(".png")]
                self.assertTrue(strip_str.isdigit(), f"{filename} strip suffix must be an integer")
                strip_n = int(strip_str)
                self.assertEqual(strip_n, expected_frames, f"{filename} strip count mismatch")
                self.assertEqual(
                    strip_n,
                    l1_frames[key],
                    f"{filename} strip count ({strip_n}) must match data/art/level1_keys.tres ({l1_frames[key]})",
                )


if __name__ == "__main__":
    unittest.main()
