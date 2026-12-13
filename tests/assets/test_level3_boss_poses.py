"""Acceptance tests for Level 3 multi-pose boss strips (ART-POSE3, stdlib only).

Checks:
  - Exact strip sizes, RGBA 8-bit, transparent corners on every pose
  - Pose 0 matches `git show HEAD:<path>` (mean abs diff <= POSE0_MAX_MAD)
  - Later poses differ meaningfully from pose 0 (and from each other)
  - assets/level1/extras/<key>.png is byte-identical to assets/level3/<key>.png
  - assets/level3/boss_poses_contact.png exists and is valid RGBA 8-bit
  - data/art/level1_keys.tres frame_counts and loop_frames match pose counts
  - Both blood_flesh.tres and neon_synthwave.tres resolve every boss key

Run from the repository root:
    timeout 900 python3 -m unittest tests.assets.test_level3_boss_poses -v
"""
import os
import re
import struct
import subprocess
import tempfile
import unittest

from tests.assets.audition_check import read_png

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
L3_DIR = os.path.join(ROOT, "assets", "level3")
L1_EXTRAS_DIR = os.path.join(ROOT, "assets", "level1", "extras")
KEYS_TRES = os.path.join(ROOT, "data", "art", "level1_keys.tres")
BLOOD_SKIN_TRES = os.path.join(ROOT, "data", "art", "blood_flesh.tres")
NEON_SKIN_TRES = os.path.join(ROOT, "data", "art", "neon_synthwave.tres")
CONTACT_PATH = os.path.join(L3_DIR, "boss_poses_contact.png")

BOSS_POSES = (
    ("boss_clot_colossus", (256, 224), 2),
    ("boss_leech_queen", (288, 224), 2),
    ("boss_plaque_titan", (300, 240), 2),
    ("boss_aneurysm", (280, 250), 2),
    ("boss_heart_of_the_vein", (352, 320), 3),
)

POSE0_MAX_MAD = 2.0
LATER_POSE_MIN_OPAQUE_MAD = 5.0
OPAQUE_ALPHA_MIN = 32
CORNER_ALPHA_MAX = 0


def _read_png_ihdr(path):
    """Return (width, height, bit_depth, color_type) from a PNG IHDR chunk."""
    with open(path, "rb") as f:
        header = f.read(33)
    if header[:8] != b"\x89PNG\r\n\x1a\n" or header[12:16] != b"IHDR":
        raise ValueError("invalid PNG header: " + path)
    w, h, depth, ctype, _, _, _ = struct.unpack(">IIBBBBB", header[16:29])
    return w, h, depth, ctype


def _slice_pose(rows, frame_w, pose_index):
    """Return list of row slices (bytes) for pose `pose_index`."""
    x0 = pose_index * frame_w * 4
    x1 = x0 + frame_w * 4
    return [row[x0:x1] for row in rows]


def _mean_abs_diff_all(rows_a, rows_b):
    total = 0
    count = 0
    for ra, rb in zip(rows_a, rows_b):
        for a, b in zip(ra, rb):
            total += abs(a - b)
        count += len(ra)
    return total / float(max(1, count))


def _mean_abs_diff_opaque_rgb(rows_a, rows_b):
    total = 0
    count = 0
    for ra, rb in zip(rows_a, rows_b):
        for i in range(0, len(ra), 4):
            if ra[i + 3] >= OPAQUE_ALPHA_MIN or rb[i + 3] >= OPAQUE_ALPHA_MIN:
                total += abs(ra[i] - rb[i]) + abs(ra[i + 1] - rb[i + 1]) + abs(ra[i + 2] - rb[i + 2])
                count += 3
    return total / float(max(1, count))


def _read_git_head_png(rel_path):
    """Read (w, h, rows) for the PNG stored at HEAD:<rel_path>."""
    raw = subprocess.check_output(["git", "show", f"HEAD:{rel_path}"], cwd=ROOT)
    with tempfile.NamedTemporaryFile(suffix=".png", delete=False) as tf:
        tf.write(raw)
        tmp_path = tf.name
    try:
        w, h, ctype, rows = read_png(tmp_path)
    finally:
        os.unlink(tmp_path)
    if ctype != 6 or rows is None:
        raise ValueError(f"HEAD:{rel_path} is not RGBA")
    return w, h, rows


def _parse_tres_int_dict(text, field_name):
    """Parse a Godot .tres dictionary of string -> int entries."""
    m = re.search(rf"^{re.escape(field_name)}\s*=\s*\{{(.*?)\n\}}", text, re.M | re.S)
    if not m:
        return {}
    out = {}
    for entry in re.finditer(r'"([^"]+)"\s*:\s*(\d+)', m.group(1)):
        out[entry.group(1)] = int(entry.group(2))
    return out


def _parse_skin_folders(tres_path):
    with open(tres_path, "r", encoding="utf-8") as f:
        text = f.read()
    folders = []
    m = re.search(r'^root_dir\s*=\s*"([^"]*)"', text, re.M)
    if m and m.group(1):
        folders.append(m.group(1))
    m = re.search(r"^search_dirs\s*=\s*PackedStringArray\(([^)]*)\)", text, re.M)
    if m:
        folders.extend(re.findall(r'"([^"]+)"', m.group(1)))
    return folders


class Level3BossPosesArt(unittest.TestCase):
    def _check_rgba8(self, path, label):
        self.assertTrue(os.path.isfile(path), f"missing {label}: {path}")
        w, h, depth, ctype = _read_png_ihdr(path)
        self.assertEqual(depth, 8, f"{label} must be 8-bit PNG")
        self.assertEqual(ctype, 6, f"{label} must be RGBA (color_type=6)")
        rw, rh, rctype, rows = read_png(path)
        self.assertEqual((rw, rh, rctype), (w, h, 6))
        self.assertIsNotNone(rows, f"{label} failed to decode RGBA rows")
        return w, h, rows

    def test_sizes_and_format(self):
        for key, (fw, fh), poses in BOSS_POSES:
            expected_size = (fw * poses, fh)
            rel_l3 = f"assets/level3/{key}.png"
            l3_path = os.path.join(L3_DIR, f"{key}.png")
            extras_path = os.path.join(L1_EXTRAS_DIR, f"{key}.png")

            with self.subTest(boss=key):
                w, h, rows = self._check_rgba8(l3_path, rel_l3)
                self.assertEqual((w, h), expected_size, f"{key} strip size")

                # Byte-identical copy in assets/level1/extras/
                self.assertTrue(os.path.isfile(extras_path), f"missing extras copy: {extras_path}")
                with open(l3_path, "rb") as fa, open(extras_path, "rb") as fb:
                    self.assertEqual(fa.read(), fb.read(), f"{key} extras copy must be byte-identical")

                # Transparent corners on every pose
                pose_slices = [_slice_pose(rows, fw, i) for i in range(poses)]
                for p_idx, p_rows in enumerate(pose_slices):
                    corners = (
                        p_rows[0][3],
                        p_rows[0][(fw - 1) * 4 + 3],
                        p_rows[fh - 1][3],
                        p_rows[fh - 1][(fw - 1) * 4 + 3],
                    )
                    self.assertTrue(
                        all(a <= CORNER_ALPHA_MAX for a in corners),
                        f"{key} pose {p_idx} corners not transparent: {corners}",
                    )

                # Pose 0 close to git show HEAD:<path>
                hw, hh, hrows = _read_git_head_png(rel_l3)
                head_pose0 = hrows if hw == fw else _slice_pose(hrows, fw, 0)
                self.assertEqual(hh, fh, f"HEAD:{rel_l3} height mismatch")
                mad0 = _mean_abs_diff_all(pose_slices[0], head_pose0)
                self.assertLessEqual(
                    mad0, POSE0_MAX_MAD, f"{key} pose 0 drifted from HEAD (MAD={mad0:.3f})"
                )

                # Later poses differ meaningfully from pose 0 and from each other
                for i in range(1, poses):
                    mad_i = _mean_abs_diff_opaque_rgb(pose_slices[0], pose_slices[i])
                    self.assertGreaterEqual(
                        mad_i,
                        LATER_POSE_MIN_OPAQUE_MAD,
                        f"{key} pose {i} too similar to pose 0 (opaque MAD={mad_i:.2f})",
                    )
                if poses > 2:
                    mad_12 = _mean_abs_diff_opaque_rgb(pose_slices[1], pose_slices[2])
                    self.assertGreaterEqual(
                        mad_12,
                        LATER_POSE_MIN_OPAQUE_MAD,
                        f"{key} pose 2 too similar to pose 1 (opaque MAD={mad_12:.2f})",
                    )

        # Contact sheet check
        cw, ch, _ = self._check_rgba8(CONTACT_PATH, "boss_poses_contact.png")
        self.assertGreaterEqual(cw, 1056, "contact sheet should fit 3-pose heart strip")
        self.assertGreaterEqual(ch, 1000, "contact sheet should fit all 5 boss rows")

    def test_keys_resolve(self):
        self.assertTrue(os.path.isfile(KEYS_TRES), f"missing {KEYS_TRES}")
        with open(KEYS_TRES, "r", encoding="utf-8") as f:
            keys_text = f.read()

        frame_counts = _parse_tres_int_dict(keys_text, "frame_counts")
        loop_frames = _parse_tres_int_dict(keys_text, "loop_frames")

        for key, _, poses in BOSS_POSES:
            with self.subTest(key=key):
                self.assertEqual(
                    frame_counts.get(key),
                    poses,
                    f"frame_counts[{key}] must equal {poses}",
                )
                self.assertEqual(
                    loop_frames.get(key),
                    1,
                    f"loop_frames[{key}] must equal 1",
                )

        # Both skins reference level1_keys.tres and expose the boss PNGs
        for skin_name, tres_path, expected_dir, disk_dir in (
            ("blood_flesh", BLOOD_SKIN_TRES, "res://assets/level3", L3_DIR),
            ("neon_synthwave", NEON_SKIN_TRES, "res://assets/level1/extras", L1_EXTRAS_DIR),
        ):
            with open(tres_path, "r", encoding="utf-8") as f:
                skin_text = f.read()
            self.assertIn(
                "res://data/art/level1_keys.tres",
                skin_text,
                f"{skin_name} must use level1_keys.tres",
            )
            folders = _parse_skin_folders(tres_path)
            self.assertIn(expected_dir, folders, f"{skin_name} missing {expected_dir}")
            for key, (fw, fh), poses in BOSS_POSES:
                png_path = os.path.join(disk_dir, f"{key}.png")
                w, h, _ = self._check_rgba8(png_path, f"{skin_name}:{key}")
                self.assertEqual((w, h), (fw * poses, fh))


def sizes_and_format():
    """Alias entry point for AC-001."""
    suite = unittest.TestSuite([Level3BossPosesArt("test_sizes_and_format")])
    result = unittest.TestResult()
    suite.run(result)
    if not result.wasSuccessful():
        details = "\n".join(tb for _, tb in result.failures + result.errors)
        raise AssertionError(details)


def keys_resolve():
    """Alias entry point for AC-002."""
    suite = unittest.TestSuite([Level3BossPosesArt("test_keys_resolve")])
    result = unittest.TestResult()
    suite.run(result)
    if not result.wasSuccessful():
        details = "\n".join(tb for _, tb in result.failures + result.errors)
        raise AssertionError(details)


if __name__ == "__main__":
    unittest.main()
