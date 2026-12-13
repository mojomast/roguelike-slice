"""Acceptance tests for ART-POSE2 Level 2 multi-pose boss strips.

From the repo root:
    timeout 900 python3 -m unittest tests.assets.test_level2_boss_poses -v
"""
import os
import re
import struct
import subprocess
import tempfile
import unittest

from tests.assets.audition_check import alpha_stats, read_png

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
LEVEL2_DIR = os.path.join(ROOT, "assets", "level2")
L1_EXTRAS_DIR = os.path.join(ROOT, "assets", "level1", "extras")
LEVEL1_KEYS_TRES = os.path.join(ROOT, "data", "art", "level1_keys.tres")
ASSET_CONTRACT = os.path.join(ROOT, "docs", "ASSET_CONTRACT.md")

# (key, frame_w, frame_h, poses)
EXPECTED_BOSSES = (
    ("boss_gatekeeper", 384, 256, 3),
    ("boss_dreadnought", 512, 256, 3),
    ("boss_overseer", 320, 320, 3),
    ("boss_seraph_engine", 384, 288, 3),
    ("boss_hive_mother", 288, 224, 2),
)

POSE0_MAX_MAD = 1.0
POSE_DIFF_MIN_MAD = 0.5


def read_png_ihdr(path):
    """Return (width, height, bit_depth, color_type) from a PNG IHDR chunk."""
    with open(path, "rb") as f:
        data = f.read(33)
    if data[:8] != b"\x89PNG\r\n\x1a\n" or data[12:16] != b"IHDR":
        raise ValueError("not a valid PNG: " + path)
    w, h, depth, ctype, _, _, _ = struct.unpack(">IIBBBBB", data[16:29])
    return w, h, depth, ctype


def slice_pose(rows, fw, pose_index):
    """Extract one pose's RGBA row bytes from a horizontal strip."""
    start = pose_index * fw * 4
    end = start + fw * 4
    return [r[start:end] for r in rows]


def mean_abs_diff(rows_a, rows_b):
    """Mean absolute per-channel RGBA difference between two same-size images."""
    total = 0
    count = 0
    for ra, rb in zip(rows_a, rows_b):
        for va, vb in zip(ra, rb):
            total += abs(va - vb)
            count += 1
    return total / count if count else 0.0


def parse_tres_int_dict(tres_path, field_name):
    """Parse a Godot .tres Dictionary of string -> int for `field_name`."""
    with open(tres_path, encoding="utf-8") as f:
        text = f.read()
    m = re.search(rf"{re.escape(field_name)}\s*=\s*\{{([^}}]*)\}}", text, re.S)
    if not m:
        return {}
    return {k: int(v) for k, v in re.findall(r'"([^"]+)"\s*:\s*(\d+)', m.group(1))}


class Level2BossPoses(unittest.TestCase):
    """Contract checks for ART-POSE2 deliverables."""

    def _load_rgba8(self, path):
        self.assertTrue(os.path.isfile(path), "missing " + path)
        w, h, depth, ctype = read_png_ihdr(path)
        self.assertEqual(ctype, 6, path + " must be RGBA (PNG color type 6)")
        self.assertEqual(depth, 8, path + " must be 8-bit per channel")
        rw, rh, rctype, rows = read_png(path)
        self.assertEqual((rw, rh, rctype), (w, h, 6))
        self.assertIsNotNone(rows, path + " must be non-interlaced RGBA")
        return w, h, rows

    def test_sizes_and_format(self):
        for key, fw, fh, poses in EXPECTED_BOSSES:
            filename = key + ".png"
            l2_path = os.path.join(LEVEL2_DIR, filename)
            l1_path = os.path.join(L1_EXTRAS_DIR, filename)
            with self.subTest(boss=key):
                w, h, rows = self._load_rgba8(l2_path)
                self.assertEqual((w, h), (fw * poses, fh), f"{filename} exact strip size")

                # Extras copy must be byte-identical
                self.assertTrue(os.path.isfile(l1_path), f"missing extras copy {l1_path}")
                with open(l2_path, "rb") as f2, open(l1_path, "rb") as f1:
                    self.assertEqual(f2.read(), f1.read(), f"{filename} extras copy must be byte-identical")

                # Each pose has transparent corners and valid alpha coverage
                pose_slices = [slice_pose(rows, fw, i) for i in range(poses)]
                for i, prows in enumerate(pose_slices):
                    clear, solid = alpha_stats(prows, fw)
                    self.assertGreater(clear, 0.05, f"{key} pose {i} needs transparent background")
                    self.assertGreater(solid, 0.05, f"{key} pose {i} looks empty")
                    for ca in (prows[0][3], prows[0][-1], prows[-1][3], prows[-1][-1]):
                        self.assertLess(ca, 16, f"{key} pose {i} corners must be transparent")

                # Pose 0 must be close to git show HEAD:assets/level2/<boss>.png
                head_png = subprocess.check_output(
                    ["git", "show", f"HEAD:assets/level2/{filename}"],
                    cwd=ROOT,
                )
                with tempfile.NamedTemporaryFile(suffix=".png", delete=False) as tf:
                    tf.write(head_png)
                    tmp_path = tf.name
                try:
                    hw, hh, hct, hrows = read_png(tmp_path)
                finally:
                    os.unlink(tmp_path)
                self.assertEqual((hw, hh, hct), (fw, fh, 6), f"HEAD {filename} baseline")
                mad0 = mean_abs_diff(pose_slices[0], hrows)
                self.assertLess(mad0, POSE0_MAX_MAD, f"{key} pose 0 drifted from HEAD (MAD={mad0:.3f})")

                # Later poses must visibly differ from earlier poses
                for i in range(1, poses):
                    mad_prev = mean_abs_diff(pose_slices[i - 1], pose_slices[i])
                    self.assertGreater(
                        mad_prev,
                        POSE_DIFF_MIN_MAD,
                        f"{key} pose {i} should differ from pose {i - 1} (MAD={mad_prev:.3f})",
                    )
                    mad_base = mean_abs_diff(pose_slices[0], pose_slices[i])
                    self.assertGreater(
                        mad_base,
                        POSE_DIFF_MIN_MAD,
                        f"{key} pose {i} should differ from pose 0 (MAD={mad_base:.3f})",
                    )

        # Contact sheet and builder script
        contact_path = os.path.join(LEVEL2_DIR, "boss_poses_contact.png")
        cw, ch, _ = self._load_rgba8(contact_path)
        self.assertGreaterEqual(cw, 1280, "boss_poses_contact width")
        self.assertGreaterEqual(ch, 720, "boss_poses_contact height")
        self.assertLessEqual(cw * ch, 4096 * 4096, "boss_poses_contact area limit")

        build_path = os.path.join(LEVEL2_DIR, "build_boss_poses.py")
        self.assertTrue(os.path.isfile(build_path), "missing assets/level2/build_boss_poses.py")

    def test_keys_resolve(self):
        self.assertTrue(os.path.isfile(LEVEL1_KEYS_TRES), "missing data/art/level1_keys.tres")
        frame_counts = parse_tres_int_dict(LEVEL1_KEYS_TRES, "frame_counts")
        loop_frames = parse_tres_int_dict(LEVEL1_KEYS_TRES, "loop_frames")

        with open(ASSET_CONTRACT, encoding="utf-8") as f:
            contract_text = f.read()

        for key, fw, fh, poses in EXPECTED_BOSSES:
            with self.subTest(key=key):
                self.assertEqual(
                    frame_counts.get(key),
                    poses,
                    f"level1_keys.tres frame_counts[{key!r}] must equal {poses}",
                )
                self.assertEqual(
                    loop_frames.get(key),
                    1,
                    f"level1_keys.tres loop_frames[{key!r}] must equal 1",
                )
                self.assertTrue(
                    os.path.isfile(os.path.join(L1_EXTRAS_DIR, key + ".png")),
                    f"{key}.png missing in assets/level1/extras/",
                )
                self.assertIn(
                    f"{fw * poses}x{fh}",
                    contract_text,
                    f"ASSET_CONTRACT.md must document strip size {fw * poses}x{fh} for {key}",
                )


if __name__ == "__main__":
    unittest.main()
