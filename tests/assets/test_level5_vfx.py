"""Acceptance tests for Level 5 Hive Forge (biomech) VFX strips (ART-L5VFX, stdlib only).

Run from the repo root:
    timeout 900 python3 -m unittest tests.assets.test_level5_vfx -v
"""
import importlib.util
import os
import re
import shutil
import struct
import subprocess
import sys
import tempfile
import unittest

from tests.assets.audition_check import alpha_stats, read_png

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
LEVEL5_DIR = os.path.join(ROOT, "assets", "level5")
BUILD_SCRIPT = os.path.join(LEVEL5_DIR, "build_vfx.py")
LEVEL1_KEYS_TRES = os.path.join(ROOT, "data", "art", "level1_keys.tres")

RENDER_TIMEOUT_S = 600

# key -> (filename, expected_size, expected_frames)
EXPECTED_STRIPS = {
    "explosion_small": ("explosion_small_strip8.png", (512, 64), 8),
    "explosion_large": ("explosion_large_strip10.png", (1280, 128), 10),
    "impact_spark": ("impact_spark_strip4.png", (128, 32), 4),
    "smoke_puff": ("smoke_puff_strip6.png", (384, 64), 6),
    "shockwave_ring": ("shockwave_ring_strip6.png", (768, 128), 6),
    "muzzle_flash": ("muzzle_flash_strip3.png", (96, 32), 3),
}
CONTACT_SHEET_FILENAME = "vfx_contact.png"

CORNER_ALPHA_MAX = 15
VISIBLE_ALPHA_MIN = 16
CENTER_TOLERANCE = 0.20


def _read_png_ihdr(path):
    """Return (width, height, bit_depth, color_type) from a PNG IHDR chunk."""
    with open(path, "rb") as f:
        header = f.read(33)
    if header[:8] != b"\x89PNG\r\n\x1a\n" or header[12:16] != b"IHDR":
        raise ValueError("not a valid PNG: " + path)
    w, h, depth, ctype, _, _, _ = struct.unpack(">IIBBBBB", header[16:29])
    return w, h, depth, ctype


def _parse_frame_counts(tres_path):
    """Parse the frame_counts dictionary from data/art/level1_keys.tres."""
    with open(tres_path, encoding="utf-8") as f:
        text = f.read()
    m = re.search(r"frame_counts\s*=\s*\{([^}]*)\}", text, re.DOTALL)
    if not m:
        raise AssertionError("frame_counts block not found in " + tres_path)
    counts = {}
    for key, val in re.findall(r'"([^"]+)"\s*:\s*(\d+)', m.group(1)):
        counts[key] = int(val)
    return counts


def _scan_dir_for_strip(base_dir, stem):
    """Mirror SkinDef._resolve_stem for <stem>_strip<N>.png under base_dir."""
    if not os.path.isdir(base_dir):
        return None, 0
    files = {}
    for dirpath, dirnames, filenames in os.walk(base_dir):
        dirnames[:] = sorted(
            d for d in dirnames if not d.startswith(".") and not d.startswith("_")
        )
        for fname in sorted(filenames):
            if fname.endswith(".png") and fname not in files:
                files[fname] = os.path.join(dirpath, fname)
    prefix = stem + "_strip"
    for fname in sorted(files.keys()):
        if fname.startswith(prefix) and not fname.endswith("_n.png"):
            suffix = fname[len(prefix):-len(".png")]
            if suffix.isdigit() and int(suffix) > 0:
                return files[fname], int(suffix)
    return None, 0


def _frame_metrics(rows, w, h, frames):
    """Compute per-frame (alpha_sum, visible_px, corners, centroid) for a horizontal strip."""
    fw = w // frames
    metrics = []
    for f in range(frames):
        x0 = f * fw
        asum = 0
        visible = 0
        wx = 0.0
        wy = 0.0
        corners = (
            rows[0][x0 * 4 + 3],
            rows[0][(x0 + fw - 1) * 4 + 3],
            rows[h - 1][x0 * 4 + 3],
            rows[h - 1][(x0 + fw - 1) * 4 + 3],
        )
        for y in range(h):
            row = rows[y]
            for x in range(fw):
                a = row[(x0 + x) * 4 + 3]
                if a:
                    asum += a
                    wx += a * (x + 0.5) / float(fw)
                    wy += a * (y + 0.5) / float(h)
                    if a >= VISIBLE_ALPHA_MIN:
                        visible += 1
        cx = wx / float(asum) if asum > 0 else 0.5
        cy = wy / float(asum) if asum > 0 else 0.5
        metrics.append((asum, visible, corners, (cx, cy)))
    return metrics


def _build_command():
    """Return command list to execute assets/level5/build_vfx.py."""
    if importlib.util.find_spec("numpy") is not None:
        return [sys.executable, BUILD_SCRIPT]
    blender = os.environ.get("BLENDER") or shutil.which("blender")
    if not blender:
        raise AssertionError("neither numpy in python3 nor blender found (set BLENDER)")
    return [blender, "-b", "--factory-startup", "-noaudio", "-P", BUILD_SCRIPT]


class Level5Vfx(unittest.TestCase):
    """Contract checks for ART-L5VFX Hive Forge biomech VFX strips."""

    @classmethod
    def setUpClass(cls):
        if os.environ.get("LEVEL5_SKIP_RENDER") == "1":
            cls.out = LEVEL5_DIR
            cls._tmp = None
            return
        if not os.path.isfile(BUILD_SCRIPT):
            raise AssertionError("missing " + BUILD_SCRIPT)
        cls._tmp = tempfile.mkdtemp(prefix="level5-vfx-")
        cls.out = cls._tmp
        proc = subprocess.run(
            _build_command(),
            cwd=ROOT,
            env=dict(os.environ, LEVEL5_OUT=cls._tmp),
            capture_output=True,
            text=True,
            timeout=RENDER_TIMEOUT_S,
        )
        log = proc.stdout[-4000:] + proc.stderr[-4000:]
        if proc.returncode != 0 or "Traceback" in proc.stdout + proc.stderr:
            raise AssertionError("build_vfx.py failed (rc=%s):\n%s" % (proc.returncode, log))

    @classmethod
    def tearDownClass(cls):
        if getattr(cls, "_tmp", None):
            shutil.rmtree(cls._tmp, ignore_errors=True)

    def _load_rgba8(self, path, label):
        self.assertTrue(os.path.isfile(path), "missing " + path)
        w, h, depth, ctype = _read_png_ihdr(path)
        self.assertEqual(ctype, 6, label + " must be RGBA (PNG color type 6)")
        self.assertEqual(depth, 8, label + " must be 8-bit per channel")
        rw, rh, rctype, rows = read_png(path)
        self.assertEqual((rw, rh, rctype), (w, h, 6), label + " IHDR/decode mismatch")
        self.assertIsNotNone(rows, label + " must be non-interlaced 8-bit RGBA")
        return w, h, rows

    def _assert_strip_contract(self, path, key, expected_size, expected_frames):
        w, h, rows = self._load_rgba8(path, key)
        self.assertEqual((w, h), expected_size, key + " exact pixel size")
        self.assertEqual(w % expected_frames, 0, key + " width divisible by frames")

        # Full strip corners must be transparent
        for corner in (rows[0][3], rows[0][-1], rows[-1][3], rows[-1][-1]):
            self.assertLessEqual(corner, CORNER_ALPHA_MAX, key + " strip corners must be transparent")

        metrics = _frame_metrics(rows, w, h, expected_frames)
        alpha_sums = [m[0] for m in metrics]
        for idx, (asum, visible, corners, (cx, cy)) in enumerate(metrics):
            for c_val in corners:
                self.assertLessEqual(
                    c_val,
                    CORNER_ALPHA_MAX,
                    f"{key} frame {idx} corners must be transparent (got {corners})",
                )
            self.assertGreater(asum, 0, f"{key} frame {idx} is empty")
            self.assertGreater(visible, 0, f"{key} frame {idx} has no visible pixels")
            self.assertLessEqual(
                abs(cx - 0.5),
                CENTER_TOLERANCE,
                f"{key} frame {idx} not centred horizontally (cx={cx:.3f})",
            )
            self.assertLessEqual(
                abs(cy - 0.5),
                CENTER_TOLERANCE,
                f"{key} frame {idx} not centred vertically (cy={cy:.3f})",
            )

        peak_alpha = max(alpha_sums)
        self.assertLess(
            alpha_sums[0],
            peak_alpha,
            f"{key} frame 0 alpha sum ({alpha_sums[0]}) should be smaller than peak ({peak_alpha})",
        )
        self.assertLess(
            alpha_sums[-1],
            peak_alpha,
            f"{key} last frame alpha sum ({alpha_sums[-1]}) must be lower than peak ({peak_alpha})",
        )

    def test_sizes_and_format(self):
        self.assertTrue(os.path.isfile(BUILD_SCRIPT), "missing " + BUILD_SCRIPT)
        with open(BUILD_SCRIPT, encoding="utf-8") as f:
            src = f.read()
        for token in ("STYLE", "BUILDERS", "SEED"):
            self.assertIn(token, src, "build_vfx.py must define " + token)

        for key, (filename, expected_size, expected_frames) in EXPECTED_STRIPS.items():
            with self.subTest(asset=key):
                path = os.path.join(self.out, filename)
                self._assert_strip_contract(path, key, expected_size, expected_frames)

        sheet_path = os.path.join(self.out, CONTACT_SHEET_FILENAME)
        sw, sh, rows = self._load_rgba8(sheet_path, CONTACT_SHEET_FILENAME)
        self.assertGreaterEqual(sw, 640, "vfx_contact width too small")
        self.assertGreaterEqual(sh, 300, "vfx_contact height too small")
        self.assertLessEqual(sw * sh, 4096 * 4096, "vfx_contact area limit")
        _, solid = alpha_stats(rows, sw)
        self.assertGreater(solid, 0.5, "vfx_contact should be filled")

    def test_keys_resolve(self):
        self.assertTrue(os.path.isdir(LEVEL5_DIR), "missing assets/level5 directory")
        self.assertTrue(os.path.isfile(LEVEL1_KEYS_TRES), "missing data/art/level1_keys.tres")
        tres_counts = _parse_frame_counts(LEVEL1_KEYS_TRES)

        for key, (filename, expected_size, expected_frames) in EXPECTED_STRIPS.items():
            with self.subTest(key=key):
                self.assertIn(key, tres_counts, f"{key} missing from level1_keys.tres frame_counts")
                self.assertEqual(
                    tres_counts[key],
                    expected_frames,
                    f"{key} strip count {expected_frames} != level1_keys.tres {tres_counts[key]}",
                )
                resolved, strip_count = _scan_dir_for_strip(LEVEL5_DIR, key)
                self.assertIsNotNone(
                    resolved,
                    f"{key} did not resolve as {filename} under res://assets/level5",
                )
                expected_path = os.path.join(LEVEL5_DIR, filename)
                self.assertEqual(os.path.abspath(resolved), os.path.abspath(expected_path))
                self.assertEqual(
                    strip_count,
                    tres_counts[key],
                    f"{key} resolved strip count {strip_count} != level1_keys.tres {tres_counts[key]}",
                )
                self._assert_strip_contract(resolved, key, expected_size, strip_count)

        committed_sheet = os.path.join(LEVEL5_DIR, CONTACT_SHEET_FILENAME)
        sw, sh, _ = self._load_rgba8(committed_sheet, CONTACT_SHEET_FILENAME)
        self.assertGreaterEqual(sw, 640, "committed vfx_contact width too small")
        self.assertGreaterEqual(sh, 300, "committed vfx_contact height too small")


def sizes_and_format():
    """Alias entry point for AC-001."""
    Level5Vfx.setUpClass()
    try:
        suite = unittest.TestSuite([Level5Vfx("test_sizes_and_format")])
        result = unittest.TestResult()
        suite.run(result)
        if not result.wasSuccessful():
            details = "\n".join(tb for _, tb in result.failures + result.errors)
            raise AssertionError(details)
    finally:
        Level5Vfx.tearDownClass()


def keys_resolve():
    """Alias entry point for AC-002."""
    suite = unittest.TestSuite([Level5Vfx("test_keys_resolve")])
    result = unittest.TestResult()
    suite.run(result)
    if not result.wasSuccessful():
        details = "\n".join(tb for _, tb in result.failures + result.errors)
        raise AssertionError(details)


if __name__ == "__main__":
    unittest.main()
