"""Acceptance tests for Level 4 and Level 5 multi-pose boss strips (ART-POSE45, stdlib only).

Run from the repo root:
    timeout 900 python3 -m unittest tests.assets.test_boss_poses_l45 -v
"""
import os
import re
import struct
import subprocess
import tempfile
import unittest

from tests.assets.audition_check import read_png

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
ASSETS_DIR = os.path.join(ROOT, "assets")
L1_EXTRAS_DIR = os.path.join(ASSETS_DIR, "level1", "extras")
LEVEL1_KEYS_TRES = os.path.join(ROOT, "data", "art", "level1_keys.tres")
ASSET_CONTRACT_MD = os.path.join(ROOT, "docs", "ASSET_CONTRACT.md")
CONTACT_SHEET_PATH = os.path.join(ASSETS_DIR, "poses_contact.png")

POSE0_MAX_MAD = 5.0
LATER_POSE_MIN_MAD = 0.5

BOSS_SPECS = (
    {
        "key": "boss_windup_giant",
        "rel_path": "assets/level4/boss_windup_giant.png",
        "frame_size": (280, 250),
        "strip_size": (560, 250),
        "poses": 2,
    },
    {
        "key": "boss_ink_tyrant",
        "rel_path": "assets/level4/boss_ink_tyrant.png",
        "frame_size": (360, 320),
        "strip_size": (1080, 320),
        "poses": 3,
    },
    {
        "key": "boss_hive_guardian",
        "rel_path": "assets/level5/boss_hive_guardian.png",
        "frame_size": (280, 250),
        "strip_size": (560, 250),
        "poses": 2,
    },
    {
        "key": "boss_forge_core",
        "rel_path": "assets/level5/boss_forge_core.png",
        "frame_size": (360, 320),
        "strip_size": (1080, 320),
        "poses": 3,
    },
)


def _read_png_ihdr(path):
    """Return (width, height, bit_depth, color_type) from a PNG IHDR chunk."""
    with open(path, "rb") as f:
        header = f.read(33)
    if header[:8] != b"\x89PNG\r\n\x1a\n" or header[12:16] != b"IHDR":
        raise ValueError("invalid PNG header: " + path)
    w, h, depth, ctype, _, _, _ = struct.unpack(">IIBBBBB", header[16:29])
    return w, h, depth, ctype


def _crop_pose(rows, frame_w, pose_idx):
    start = pose_idx * frame_w * 4
    end = (pose_idx + 1) * frame_w * 4
    return [row[start:end] for row in rows]


def _mean_abs_diff(rows_a, rows_b):
    total = 0
    count = 0
    for ra, rb in zip(rows_a, rows_b):
        for a, b in zip(ra, rb):
            total += abs(a - b)
            count += 1
    return total / max(1, count)


def _read_git_head_png(rel_path):
    data = subprocess.check_output(["git", "show", f"HEAD:{rel_path}"], cwd=ROOT)
    with tempfile.NamedTemporaryFile(suffix=".png", delete=False) as tf:
        tf.write(data)
        tmp_path = tf.name
    try:
        return read_png(tmp_path)
    finally:
        os.unlink(tmp_path)


def _parse_tres_int_dict(text, field_name):
    m = re.search(rf"^{re.escape(field_name)}\s*=\s*\{{(.*?)\n\}}", text, re.M | re.S)
    if not m:
        return {}
    out = {}
    for km in re.finditer(r'"([^"]+)"\s*:\s*(\d+)', m.group(1)):
        out[km.group(1)] = int(km.group(2))
    return out


class TestBossPosesL45(unittest.TestCase):
    def test_sizes_and_format(self):
        for spec in BOSS_SPECS:
            key = spec["key"]
            rel_path = spec["rel_path"]
            level_path = os.path.join(ROOT, rel_path)
            extras_path = os.path.join(L1_EXTRAS_DIR, f"{key}.png")
            fw, fh = spec["frame_size"]
            sw, sh = spec["strip_size"]
            n_poses = spec["poses"]

            with self.subTest(boss=key):
                self.assertTrue(os.path.isfile(level_path), f"missing {level_path}")
                self.assertTrue(os.path.isfile(extras_path), f"missing {extras_path}")

                # Byte-identical extras copy
                with open(level_path, "rb") as f_lvl, open(extras_path, "rb") as f_ext:
                    self.assertEqual(f_lvl.read(), f_ext.read(), f"extras copy mismatch for {key}")

                # Exact strip dimensions and RGBA 8-bit format
                w, h, depth, ctype = _read_png_ihdr(level_path)
                self.assertEqual((w, h), (sw, sh), f"{key} strip size mismatch")
                self.assertEqual(depth, 8, f"{key} must be 8-bit")
                self.assertEqual(ctype, 6, f"{key} must be RGBA (color_type=6)")

                rw, rh, rct, rows = read_png(level_path)
                self.assertEqual((rw, rh, rct), (sw, sh, 6))
                self.assertIsNotNone(rows)

                # Transparent corners on every pose cell
                for pose_idx in range(n_poses):
                    pose_rows = _crop_pose(rows, fw, pose_idx)
                    corners = (
                        pose_rows[0][3],
                        pose_rows[0][(fw - 1) * 4 + 3],
                        pose_rows[fh - 1][3],
                        pose_rows[fh - 1][(fw - 1) * 4 + 3],
                    )
                    self.assertEqual(
                        corners,
                        (0, 0, 0, 0),
                        f"{key} pose {pose_idx} corners must be transparent: {corners}",
                    )

                # Pose 0 matches HEAD art (cropped to frame_size)
                hw, hh, hct, hrows = _read_git_head_png(rel_path)
                self.assertEqual(hh, fh, f"HEAD {key} height mismatch")
                self.assertGreaterEqual(hw, fw, f"HEAD {key} width smaller than frame width")
                self.assertEqual(hct, 6)
                head_pose0 = _crop_pose(hrows, fw, 0)
                cur_pose0 = _crop_pose(rows, fw, 0)
                mad0 = _mean_abs_diff(cur_pose0, head_pose0)
                self.assertLessEqual(
                    mad0,
                    POSE0_MAX_MAD,
                    f"{key} pose 0 drifted from HEAD art (mad={mad0:.3f})",
                )

                # Later poses differ visibly from pose 0
                for pose_idx in range(1, n_poses):
                    later_rows = _crop_pose(rows, fw, pose_idx)
                    mad_later = _mean_abs_diff(cur_pose0, later_rows)
                    self.assertGreaterEqual(
                        mad_later,
                        LATER_POSE_MIN_MAD,
                        f"{key} pose {pose_idx} too similar to pose 0 (mad={mad_later:.3f})",
                    )

        # Contact sheet check
        self.assertTrue(os.path.isfile(CONTACT_SHEET_PATH), "missing assets/poses_contact.png")
        cw, ch, cdepth, ctype = _read_png_ihdr(CONTACT_SHEET_PATH)
        self.assertEqual(cdepth, 8)
        self.assertEqual(ctype, 6)
        self.assertGreaterEqual(cw, 1080)
        self.assertGreaterEqual(ch, 1140)

    def test_keys_resolve(self):
        with open(LEVEL1_KEYS_TRES, "r", encoding="utf-8") as f:
            tres_text = f.read()

        frame_counts = _parse_tres_int_dict(tres_text, "frame_counts")
        loop_frames = _parse_tres_int_dict(tres_text, "loop_frames")

        with open(ASSET_CONTRACT_MD, "r", encoding="utf-8") as f:
            contract_text = f.read()

        for spec in BOSS_SPECS:
            key = spec["key"]
            n_poses = spec["poses"]
            sw, sh = spec["strip_size"]
            with self.subTest(boss=key):
                self.assertEqual(
                    frame_counts.get(key),
                    n_poses,
                    f"level1_keys.tres frame_counts[{key}] must be {n_poses}",
                )
                self.assertEqual(
                    loop_frames.get(key),
                    1,
                    f"level1_keys.tres loop_frames[{key}] must be 1",
                )
                self.assertIn(f"`{key}`", contract_text)
                self.assertIn(f"{sw}x{sh}", contract_text)


if __name__ == "__main__":
    unittest.main()
