"""Acceptance tests for Level 3 (Crimson Vein) VFX strips (ART-L3VFX, stdlib only).

Run from the repo root:
    timeout 900 python3 -m unittest tests.assets.test_level3_vfx -v
"""
import os
import re
import shutil
import struct
import subprocess
import tempfile
import unittest

from tests.assets.audition_check import alpha_stats, read_png

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
LEVEL3_DIR = os.path.join(ROOT, "assets", "level3")
BUILD_SCRIPT = os.path.join(LEVEL3_DIR, "build_vfx.py")
LEVEL1_KEYS_TRES = os.path.join(ROOT, "data", "art", "level1_keys.tres")

RENDER_TIMEOUT_S = 600

EXPECTED_STRIPS = {
    "explosion_small": {"filename": "explosion_small_strip8.png", "size": (512, 64), "frames": 8},
    "explosion_large": {"filename": "explosion_large_strip10.png", "size": (1280, 128), "frames": 10},
    "impact_spark": {"filename": "impact_spark_strip4.png", "size": (128, 32), "frames": 4},
    "smoke_puff": {"filename": "smoke_puff_strip6.png", "size": (384, 64), "frames": 6},
    "shockwave_ring": {"filename": "shockwave_ring_strip6.png", "size": (768, 128), "frames": 6},
    "muzzle_flash": {"filename": "muzzle_flash_strip3.png", "size": (96, 32), "frames": 3},
}
CONTACT_SHEET_FILENAME = "vfx_contact.png"

CORNER_ALPHA_MAX = 15


def _read_png_ihdr(path):
    """Return (width, height, bit_depth, color_type) from a PNG IHDR chunk."""
    with open(path, "rb") as f:
        header = f.read(33)
    if header[:8] != b"\x89PNG\r\n\x1a\n" or header[12:16] != b"IHDR":
        raise ValueError("not a valid PNG: " + path)
    w, h, depth, ctype, _, _, _ = struct.unpack(">IIBBBBB", header[16:29])
    return w, h, depth, ctype


def _parse_level1_frame_counts(tres_path):
    """Parse `frame_counts = { ... }` from data/art/level1_keys.tres."""
    with open(tres_path, encoding="utf-8") as f:
        text = f.read()
    m = re.search(r"frame_counts\s*=\s*\{([^}]*)\}", text, re.S)
    if not m:
        raise ValueError("frame_counts block not found in " + tres_path)
    out = {}
    for km in re.finditer(r'"([^"]+)"\s*:\s*(\d+)', m.group(1)):
        out[km.group(1)] = int(km.group(2))
    return out


def _scan_dir_for_strip(base_dir, stem):
    """Mirror SkinDef._resolve_stem search for <stem>_strip<N>.png under base_dir."""
    if not os.path.isdir(base_dir):
        return None, 0
    found = {}
    for dirpath, dirnames, filenames in os.walk(base_dir):
        dirnames[:] = sorted(
            d for d in dirnames if not d.startswith(".") and not d.startswith("_")
        )
        for fname in sorted(filenames):
            if fname.endswith(".png") and fname not in found:
                found[fname] = os.path.join(dirpath, fname)
    for fname in sorted(found.keys()):
        if fname.startswith(stem + "_strip") and not fname.endswith("_n.png"):
            suffix = fname[len(stem + "_strip"):-len(".png")]
            if suffix.isdigit() and int(suffix) > 0:
                return found[fname], int(suffix)
    return None, 0


def _frame_alpha_sums(rows, width, frames):
    """Return per-frame alpha sum and per-frame corner max alpha."""
    fw = width // frames
    sums = []
    corner_maxes = []
    for idx in range(frames):
        x0 = idx * fw
        x1 = x0 + fw - 1
        s = 0
        for row in rows:
            for x in range(x0, x1 + 1):
                s += row[x * 4 + 3]
        sums.append(s)
        c = (
            rows[0][x0 * 4 + 3],
            rows[0][x1 * 4 + 3],
            rows[-1][x0 * 4 + 3],
            rows[-1][x1 * 4 + 3],
        )
        corner_maxes.append(max(c))
    return sums, corner_maxes


class Level3Vfx(unittest.TestCase):
    """Contract checks for ART-L3VFX Level 3 blood-VFX flipbook strips."""

    @classmethod
    def setUpClass(cls):
        if os.environ.get("LEVEL3_SKIP_RENDER") == "1":
            cls.out = LEVEL3_DIR
            cls._tmp = None
            return
        if not os.path.isfile(BUILD_SCRIPT):
            raise AssertionError("missing " + BUILD_SCRIPT)
        blender = os.environ.get("BLENDER") or shutil.which("blender")
        if not blender:
            raise AssertionError("blender not found (set BLENDER)")
        cls._tmp = tempfile.mkdtemp(prefix="level3-vfx-")
        cls.out = cls._tmp
        proc = subprocess.run(
            [blender, "-b", "--factory-startup", "-noaudio", "-P", BUILD_SCRIPT],
            cwd=ROOT,
            env=dict(os.environ, LEVEL3_OUT=cls._tmp),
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

    def _assert_strip_contract(self, path, key, spec):
        w, h, rows = self._load_rgba8(path, key)
        self.assertEqual((w, h), spec["size"], key + " exact pixel size")
        frames = spec["frames"]
        self.assertEqual(w % frames, 0, key + " width must be divisible by frame count")

        clear, solid = alpha_stats(rows, w)
        self.assertGreater(clear, 0.05, key + " needs a transparent background")
        self.assertGreater(1.0 - clear, 0.02, key + " looks empty")

        # Overall strip corners transparent
        for corner in (rows[0][3], rows[0][-1], rows[-1][3], rows[-1][-1]):
            self.assertLessEqual(corner, CORNER_ALPHA_MAX, key + " corners must be transparent")

        # Per-frame checks: non-empty, transparent corners, last frame < peak frame
        sums, corner_maxes = _frame_alpha_sums(rows, w, frames)
        for idx, (fsum, cmax) in enumerate(zip(sums, corner_maxes)):
            self.assertGreater(fsum, 0, f"{key} frame {idx} must be non-empty")
            self.assertLessEqual(
                cmax,
                CORNER_ALPHA_MAX,
                f"{key} frame {idx} corners must be transparent (max={cmax})",
            )
        peak = max(sums)
        self.assertLess(
            sums[-1],
            peak,
            f"{key} last frame alpha sum ({sums[-1]}) must be lower than peak ({peak})",
        )

    def test_sizes_and_format(self):
        self.assertTrue(os.path.isfile(BUILD_SCRIPT), "missing " + BUILD_SCRIPT)
        with open(BUILD_SCRIPT, encoding="utf-8") as f:
            src = f.read()
        for token in ("STYLE", "BUILDERS", "SEED", "ASSETS"):
            self.assertIn(token, src, "build_vfx.py must define " + token)

        for key, spec in EXPECTED_STRIPS.items():
            with self.subTest(asset=key):
                path = os.path.join(self.out, spec["filename"])
                self._assert_strip_contract(path, key, spec)

        sheet_path = os.path.join(self.out, CONTACT_SHEET_FILENAME)
        sw, sh, rows = self._load_rgba8(sheet_path, CONTACT_SHEET_FILENAME)
        self.assertGreaterEqual(sw, 640, "vfx_contact width too small")
        self.assertGreaterEqual(sh, 480, "vfx_contact height too small")
        self.assertLessEqual(sw * sh, 4096 * 4096, "vfx_contact area limit")
        _, solid = alpha_stats(rows, sw)
        self.assertGreater(solid, 0.5, "vfx_contact should be filled")

    def test_keys_resolve(self):
        self.assertTrue(os.path.isdir(LEVEL3_DIR), "missing assets/level3 directory")
        self.assertTrue(os.path.isfile(LEVEL1_KEYS_TRES), "missing " + LEVEL1_KEYS_TRES)
        tres_counts = _parse_level1_frame_counts(LEVEL1_KEYS_TRES)

        for key, spec in EXPECTED_STRIPS.items():
            with self.subTest(key=key):
                self.assertIn(key, tres_counts, f"{key} missing from level1_keys.tres frame_counts")
                resolved_path, strip_count = _scan_dir_for_strip(LEVEL3_DIR, key)
                self.assertIsNotNone(
                    resolved_path,
                    f"{key} did not resolve as {key}_strip<N>.png under res://assets/level3",
                )
                expected_path = os.path.join(LEVEL3_DIR, spec["filename"])
                self.assertEqual(os.path.abspath(resolved_path), os.path.abspath(expected_path))
                self.assertEqual(
                    strip_count,
                    tres_counts[key],
                    f"{key} strip count ({strip_count}) != level1_keys.tres ({tres_counts[key]})",
                )
                self.assertEqual(strip_count, spec["frames"])
                self._assert_strip_contract(resolved_path, key, spec)

        committed_sheet = os.path.join(LEVEL3_DIR, CONTACT_SHEET_FILENAME)
        sw, sh, _ = self._load_rgba8(committed_sheet, CONTACT_SHEET_FILENAME)
        self.assertGreaterEqual(sw, 640, "committed vfx_contact width too small")
        self.assertGreaterEqual(sh, 480, "committed vfx_contact height too small")


def sizes_and_format():
    """Alias entry point for AC-001."""
    Level3Vfx.setUpClass()
    try:
        suite = unittest.TestSuite([Level3Vfx("test_sizes_and_format")])
        result = unittest.TestResult()
        suite.run(result)
        if not result.wasSuccessful():
            details = "\n".join(tb for _, tb in result.failures + result.errors)
            raise AssertionError(details)
    finally:
        Level3Vfx.tearDownClass()


def keys_resolve():
    """Alias entry point for AC-002."""
    suite = unittest.TestSuite([Level3Vfx("test_keys_resolve")])
    result = unittest.TestResult()
    suite.run(result)
    if not result.wasSuccessful():
        details = "\n".join(tb for _, tb in result.failures + result.errors)
        raise AssertionError(details)


if __name__ == "__main__":
    unittest.main()
