"""Acceptance tests for Level 4 Cel Shock (toon) hit VFX strips (ART-L4VFX, stdlib only).

Checks all six flipbook strips under assets/level4/ plus vfx_contact.png:
  - explosion_small_strip8.png   (512x64,   8 frames of 64x64)
  - explosion_large_strip10.png  (1280x128, 10 frames of 128x128)
  - impact_spark_strip4.png      (128x32,   4 frames of 32x32)
  - smoke_puff_strip6.png        (384x64,   6 frames of 64x64)
  - shockwave_ring_strip6.png    (768x128,  6 frames of 128x128)
  - muzzle_flash_strip3.png      (96x32,    3 frames of 32x32)
  - vfx_contact.png              (enlarged contact sheet on dark background)

Run from the repo root:
    timeout 900 python3 -m unittest tests.assets.test_level4_vfx -v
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
LEVEL4_DIR = os.path.join(ROOT, "assets", "level4")
BUILD_SCRIPT = os.path.join(LEVEL4_DIR, "build_vfx.py")
LEVEL1_KEYS_TRES = os.path.join(ROOT, "data", "art", "level1_keys.tres")
TOON_CEL_TRES = os.path.join(ROOT, "data", "art", "toon_cel.tres")

RENDER_TIMEOUT_S = 600

EXPECTED_STRIPS = {
    "explosion_small": {
        "filename": "explosion_small_strip8.png",
        "size": (512, 64),
        "frames": 8,
    },
    "explosion_large": {
        "filename": "explosion_large_strip10.png",
        "size": (1280, 128),
        "frames": 10,
    },
    "impact_spark": {
        "filename": "impact_spark_strip4.png",
        "size": (128, 32),
        "frames": 4,
    },
    "smoke_puff": {
        "filename": "smoke_puff_strip6.png",
        "size": (384, 64),
        "frames": 6,
    },
    "shockwave_ring": {
        "filename": "shockwave_ring_strip6.png",
        "size": (768, 128),
        "frames": 6,
    },
    "muzzle_flash": {
        "filename": "muzzle_flash_strip3.png",
        "size": (96, 32),
        "frames": 3,
    },
}
CONTACT_SHEET_FILENAME = "vfx_contact.png"

SUBJECT_ALPHA_MIN = 16
CENTER_TOLERANCE = 0.18


def _read_png_ihdr(path):
    """Return (width, height, bit_depth, color_type) from a PNG IHDR chunk."""
    with open(path, "rb") as f:
        header = f.read(33)
    if header[:8] != b"\x89PNG\r\n\x1a\n" or header[12:16] != b"IHDR":
        raise ValueError("not a valid PNG: " + path)
    w, h, depth, ctype, _, _, _ = struct.unpack(">IIBBBBB", header[16:29])
    return w, h, depth, ctype


def _slice_frame_rows(rows, frame_index, frame_width):
    """Extract one horizontal frame slice from decoded RGBA scanlines."""
    start = frame_index * frame_width * 4
    end = start + frame_width * 4
    return [row[start:end] for row in rows]


def _frame_alpha_sum(frame_rows, fw):
    """Sum alpha values across all pixels of a single frame."""
    total = 0
    for row in frame_rows:
        for x in range(fw):
            total += row[x * 4 + 3]
    return total


def _subject_bbox_center(rows, w, h):
    """Return normalized (cx, cy) of the non-transparent subject bounding box."""
    min_x, max_x = w, -1
    min_y, max_y = h, -1
    for y, row in enumerate(rows):
        for x in range(w):
            if row[x * 4 + 3] >= SUBJECT_ALPHA_MIN:
                if x < min_x:
                    min_x = x
                if x > max_x:
                    max_x = x
                if y < min_y:
                    min_y = y
                if y > max_y:
                    max_y = y
    if max_x < min_x or max_y < min_y:
        return None
    return ((min_x + max_x) * 0.5 / float(w), (min_y + max_y) * 0.5 / float(h))


def _parse_frame_counts(tres_path):
    """Parse the frame_counts = { ... } dictionary from data/art/level1_keys.tres."""
    with open(tres_path, encoding="utf-8") as f:
        text = f.read()
    m = re.search(r"frame_counts\s*=\s*\{([^}]*)\}", text, re.S)
    if not m:
        raise AssertionError("frame_counts block not found in " + tres_path)
    counts = {}
    for km in re.finditer(r'"([^"]+)"\s*:\s*(\d+)', m.group(1)):
        counts[km.group(1)] = int(km.group(2))
    return counts


def _parse_root_dir(tres_path):
    """Parse root_dir = \"res://...\" from a SkinDef .tres file."""
    with open(tres_path, encoding="utf-8") as f:
        text = f.read()
    m = re.search(r'root_dir\s*=\s*"([^"]+)"', text)
    return m.group(1) if m else None


def _resolve_strip_in_dir(base_dir, stem):
    """Mirror SkinDef._resolve_stem for <stem>_strip<N>.png inside base_dir."""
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


class Level4Vfx(unittest.TestCase):
    """Contract checks for ART-L4VFX Cel Shock (toon) hit VFX strips."""

    @classmethod
    def setUpClass(cls):
        if os.environ.get("LEVEL4_SKIP_RENDER") == "1":
            cls.out = LEVEL4_DIR
            cls._tmp = None
            return
        if not os.path.isfile(BUILD_SCRIPT):
            raise AssertionError("missing " + BUILD_SCRIPT)
        blender = os.environ.get("BLENDER") or shutil.which("blender")
        if not blender:
            raise AssertionError("blender not found (set BLENDER)")
        cls._tmp = tempfile.mkdtemp(prefix="level4-vfx-")
        cls.out = cls._tmp
        proc = subprocess.run(
            [blender, "-b", "--factory-startup", "-noaudio", "-P", BUILD_SCRIPT],
            cwd=ROOT,
            env=dict(os.environ, LEVEL4_OUT=cls._tmp),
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

        n_frames = spec["frames"]
        self.assertEqual(w % n_frames, 0, key + " width must divide evenly by frame count")
        fw = w // n_frames

        # Strip outer corners must be transparent
        for corner in (rows[0][3], rows[0][-1], rows[-1][3], rows[-1][-1]):
            self.assertLess(corner, 16, key + " outer corners must be transparent")

        alpha_sums = []
        for fi in range(n_frames):
            f_rows = _slice_frame_rows(rows, fi, fw)
            # Per-frame corners must be transparent
            for corner in (f_rows[0][3], f_rows[0][-1], f_rows[-1][3], f_rows[-1][-1]):
                self.assertLess(
                    corner, 16, f"{key} frame {fi} corners must be transparent"
                )
            a_sum = _frame_alpha_sum(f_rows, fw)
            self.assertGreater(a_sum, 0, f"{key} frame {fi} must be non-empty")
            alpha_sums.append(a_sum)

            center = _subject_bbox_center(f_rows, fw, h)
            self.assertIsNotNone(center, f"{key} frame {fi} has no visible subject")
            cx, cy = center
            self.assertLessEqual(
                abs(cx - 0.5),
                CENTER_TOLERANCE,
                f"{key} frame {fi} subject not centred horizontally (cx={cx:.3f})",
            )
            self.assertLessEqual(
                abs(cy - 0.5),
                CENTER_TOLERANCE,
                f"{key} frame {fi} subject not centred vertically (cy={cy:.3f})",
            )

        peak_alpha = max(alpha_sums)
        self.assertLess(
            alpha_sums[-1],
            peak_alpha,
            f"{key} last frame alpha sum ({alpha_sums[-1]}) must be lower than peak ({peak_alpha})",
        )
        self.assertLess(
            alpha_sums[0],
            peak_alpha,
            f"{key} frame 0 alpha sum ({alpha_sums[0]}) should be smaller than peak ({peak_alpha})",
        )

    def test_sizes_and_format(self):
        self.assertTrue(os.path.isfile(BUILD_SCRIPT), "missing " + BUILD_SCRIPT)
        with open(BUILD_SCRIPT, encoding="utf-8") as f:
            src = f.read()
        for token in ("STYLE", "BUILDERS", "SEED"):
            self.assertIn(token, src, "build_vfx.py must define " + token)

        for key, spec in EXPECTED_STRIPS.items():
            with self.subTest(asset=key):
                path = os.path.join(self.out, spec["filename"])
                self._assert_strip_contract(path, key, spec)

        sheet_path = os.path.join(self.out, CONTACT_SHEET_FILENAME)
        sw, sh, rows = self._load_rgba8(sheet_path, CONTACT_SHEET_FILENAME)
        self.assertGreaterEqual(sw, 1024, "vfx_contact width too small")
        self.assertGreaterEqual(sh, 640, "vfx_contact height too small")
        self.assertLessEqual(sw * sh, 4096 * 4096, "vfx_contact area limit")
        _, solid = alpha_stats(rows, sw)
        self.assertGreater(solid, 0.5, "vfx_contact should be filled")

    def test_keys_resolve(self):
        self.assertTrue(os.path.isdir(LEVEL4_DIR), "missing assets/level4 directory")
        self.assertEqual(
            _parse_root_dir(TOON_CEL_TRES),
            "res://assets/level4",
            "toon_cel.tres root_dir must point to res://assets/level4",
        )
        frame_counts = _parse_frame_counts(LEVEL1_KEYS_TRES)

        for key, spec in EXPECTED_STRIPS.items():
            with self.subTest(key=key):
                self.assertIn(key, frame_counts, f"{key} missing from level1_keys.tres frame_counts")
                resolved_path, strip_count = _resolve_strip_in_dir(LEVEL4_DIR, key)
                self.assertIsNotNone(
                    resolved_path,
                    f"{key} did not resolve as {key}_strip<N>.png under assets/level4",
                )
                expected_path = os.path.join(LEVEL4_DIR, spec["filename"])
                self.assertEqual(os.path.abspath(resolved_path), os.path.abspath(expected_path))
                self.assertEqual(
                    strip_count,
                    frame_counts[key],
                    f"{key} filename strip count ({strip_count}) != level1_keys.tres ({frame_counts[key]})",
                )
                self._assert_strip_contract(resolved_path, key, spec)

        committed_sheet = os.path.join(LEVEL4_DIR, CONTACT_SHEET_FILENAME)
        sw, sh, _ = self._load_rgba8(committed_sheet, CONTACT_SHEET_FILENAME)
        self.assertGreaterEqual(sw, 1024, "committed vfx_contact width too small")
        self.assertGreaterEqual(sh, 640, "committed vfx_contact height too small")


def sizes_and_format():
    """Alias entry point for AC-001."""
    Level4Vfx.setUpClass()
    try:
        suite = unittest.TestSuite([Level4Vfx("test_sizes_and_format")])
        result = unittest.TestResult()
        suite.run(result)
        if not result.wasSuccessful():
            details = "\n".join(tb for _, tb in result.failures + result.errors)
            raise AssertionError(details)
    finally:
        Level4Vfx.tearDownClass()


def keys_resolve():
    """Alias entry point for AC-002."""
    suite = unittest.TestSuite([Level4Vfx("test_keys_resolve")])
    result = unittest.TestResult()
    suite.run(result)
    if not result.wasSuccessful():
        details = "\n".join(tb for _, tb in result.failures + result.errors)
        raise AssertionError(details)


if __name__ == "__main__":
    unittest.main()
