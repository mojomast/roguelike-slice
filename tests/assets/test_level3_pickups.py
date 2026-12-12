"""Acceptance tests for Level 3 blood-level pickups (ART-L3PICK, stdlib only).

Checks capsule.png (44x22, 2-frame blink strip, 22x22 per frame),
pickup_medal.png (32x32), pickup_bomb.png (32x32), and pickups_contact.png
under assets/level3/, and verifies key resolution in data/art/blood_flesh.tres.

Run from the repo root:
    timeout 1500 python3 -m unittest tests.assets.test_level3_pickups -v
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
BUILD_SCRIPT = os.path.join(LEVEL3_DIR, "build_pickups.py")
L3_SKIN_TRES = os.path.join(ROOT, "data", "art", "blood_flesh.tres")

RENDER_TIMEOUT_S = 1200

EXPECTED_SPRITES = {
    "capsule": {"size": (44, 22), "frames": 2},
    "pickup_medal": {"size": (32, 32), "frames": 1},
    "pickup_bomb": {"size": (32, 32), "frames": 1},
}
CONTACT_SHEET_FILENAME = "pickups_contact.png"

SUBJECT_ALPHA_MIN = 32
CENTER_TOLERANCE = 0.15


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


def _count_red_dominant_pixels(rows, w):
    """Count visible pixels that read strongly red (R clearly above G and B)."""
    count = 0
    for row in rows:
        for x in range(w):
            off = x * 4
            r, g, b, a = row[off], row[off + 1], row[off + 2], row[off + 3]
            if a >= SUBJECT_ALPHA_MIN and r > g + 40 and r > b + 40:
                count += 1
    return count


def _parse_own_folders(tres_path):
    """Parse root_dir followed by search_dirs from a SkinDef .tres."""
    with open(tres_path, encoding="utf-8") as f:
        text = f.read()
    folders = []
    m_root = re.search(r'root_dir\s*=\s*"([^"]+)"', text)
    if m_root and m_root.group(1):
        folders.append(m_root.group(1))
    m_dirs = re.search(r"search_dirs\s*=\s*PackedStringArray\(([^)]*)\)", text)
    if m_dirs:
        folders.extend(re.findall(r'"([^"]+)"', m_dirs.group(1)))
    return folders


def _find_in_folders(folders, filename):
    """Mirror SkinDef._scan_dir search order across SkinDef folders."""
    for res_dir in folders:
        if not res_dir.startswith("res://"):
            continue
        base = os.path.join(ROOT, res_dir[len("res://"):])
        if not os.path.isdir(base):
            continue
        for dirpath, dirnames, filenames in os.walk(base):
            dirnames[:] = sorted(
                d for d in dirnames if not d.startswith(".") and not d.startswith("_")
            )
            if filename in filenames:
                return os.path.join(dirpath, filename)
    return None


class Level3Pickups(unittest.TestCase):
    """Contract checks for ART-L3PICK blood-level pickup sprites."""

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
        cls._tmp = tempfile.mkdtemp(prefix="level3-pickups-")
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
            raise AssertionError("build_pickups.py failed (rc=%s):\n%s" % (proc.returncode, log))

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

    def _assert_sprite_contract(self, path, name, spec):
        expected_size = spec["size"]
        frames = spec["frames"]
        w, h, rows = self._load_rgba8(path, name)
        self.assertEqual((w, h), expected_size, name + " exact pixel size")
        self.assertEqual(w % frames, 0, name + " width must divide evenly by frame count")
        fw = w // frames

        frame_slices = []
        for fi in range(frames):
            f_rows = _slice_frame_rows(rows, fi, fw) if frames > 1 else rows
            frame_slices.append(f_rows)
            label = f"{name}[frame {fi}]" if frames > 1 else name
            clear, solid = alpha_stats(f_rows, fw)
            self.assertGreater(clear, 0.05, label + " needs a transparent background")
            self.assertGreater(solid, 0.02, label + " looks empty")
            for corner in (f_rows[0][3], f_rows[0][-1], f_rows[-1][3], f_rows[-1][-1]):
                self.assertLess(corner, 16, label + " corners must be transparent")
            center = _subject_bbox_center(f_rows, fw, h)
            self.assertIsNotNone(center, label + " has no visible subject")
            cx, cy = center
            self.assertLessEqual(
                abs(cx - 0.5),
                CENTER_TOLERANCE,
                "%s subject not centred horizontally (cx=%.3f)" % (label, cx),
            )
            self.assertLessEqual(
                abs(cy - 0.5),
                CENTER_TOLERANCE,
                "%s subject not centred vertically (cy=%.3f)" % (label, cy),
            )

        if name == "capsule":
            # Blink strip must differ between frame 0 and frame 1
            self.assertNotEqual(
                b"".join(frame_slices[0]),
                b"".join(frame_slices[1]),
                "capsule blink frames 0 and 1 must visually differ",
            )
            # Capsule must not read as a red blood bullet
            red_px = _count_red_dominant_pixels(rows, w)
            self.assertEqual(
                red_px,
                0,
                f"capsule must not have red-dominant pixels (found {red_px})",
            )

    def test_sizes_and_format(self):
        self.assertTrue(os.path.isfile(BUILD_SCRIPT), "missing " + BUILD_SCRIPT)
        with open(BUILD_SCRIPT, encoding="utf-8") as f:
            src = f.read()
        for token in ("STYLE", "BUILDERS", "SEED", "build_enemies", "neon_style"):
            self.assertIn(token, src, "build_pickups.py must reference " + token)

        for key, spec in EXPECTED_SPRITES.items():
            with self.subTest(asset=key):
                path = os.path.join(self.out, key + ".png")
                self._assert_sprite_contract(path, key, spec)

        sheet_path = os.path.join(self.out, CONTACT_SHEET_FILENAME)
        sw, sh, rows = self._load_rgba8(sheet_path, CONTACT_SHEET_FILENAME)
        self.assertGreaterEqual(sw, 640, "pickups_contact width too small")
        self.assertGreaterEqual(sh, 300, "pickups_contact height too small")
        self.assertLessEqual(sw * sh, 4096 * 4096, "pickups_contact area limit")
        _, solid = alpha_stats(rows, sw)
        self.assertGreater(solid, 0.5, "pickups_contact should be filled")

    def test_keys_resolve(self):
        self.assertTrue(os.path.isdir(LEVEL3_DIR), "missing assets/level3 directory")
        self.assertTrue(os.path.isfile(L3_SKIN_TRES), "missing " + L3_SKIN_TRES)
        folders = _parse_own_folders(L3_SKIN_TRES)
        self.assertIn("res://assets/level3", folders, "blood_flesh.tres missing res://assets/level3")
        self.assertEqual(folders[0], "res://assets/level3", "res://assets/level3 must take priority")

        for key, spec in EXPECTED_SPRITES.items():
            filename = key + ".png"
            with self.subTest(key=key):
                resolved = _find_in_folders(folders, filename)
                self.assertIsNotNone(
                    resolved,
                    f"{key} did not resolve as {filename} under blood_flesh folders",
                )
                expected_path = os.path.join(LEVEL3_DIR, filename)
                self.assertEqual(
                    os.path.abspath(resolved),
                    os.path.abspath(expected_path),
                    f"{key} must resolve to assets/level3/{filename}",
                )
                self._assert_sprite_contract(resolved, key, spec)

        committed_sheet = os.path.join(LEVEL3_DIR, CONTACT_SHEET_FILENAME)
        sw, sh, _ = self._load_rgba8(committed_sheet, CONTACT_SHEET_FILENAME)
        self.assertGreaterEqual(sw, 640, "committed pickups_contact width too small")
        self.assertGreaterEqual(sh, 300, "committed pickups_contact height too small")


def sizes_and_format():
    """Alias entry point for AC-001."""
    Level3Pickups.setUpClass()
    try:
        suite = unittest.TestSuite([Level3Pickups("test_sizes_and_format")])
        result = unittest.TestResult()
        suite.run(result)
        if not result.wasSuccessful():
            details = "\n".join(tb for _, tb in result.failures + result.errors)
            raise AssertionError(details)
    finally:
        Level3Pickups.tearDownClass()


def keys_resolve():
    """Alias entry point for AC-002."""
    suite = unittest.TestSuite([Level3Pickups("test_keys_resolve")])
    result = unittest.TestResult()
    suite.run(result)
    if not result.wasSuccessful():
        details = "\n".join(tb for _, tb in result.failures + result.errors)
        raise AssertionError(details)


if __name__ == "__main__":
    unittest.main()
