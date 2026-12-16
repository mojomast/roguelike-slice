"""Acceptance checks for the EVO-ART-3B rear-view miniboss sprites.

From the repository root:
    timeout 900 python3 -m unittest tests.assets.test_rearview_miniboss -v

The test uses only the Python standard library. By default it re-renders the
PNG set into a temporary directory with Blender. Set REARVIEW_SKIP_RENDER=1 to
validate the committed PNGs directly on a machine without Blender.
"""
import os
import shutil
import struct
import subprocess
import tempfile
import unittest

from tests.assets.audition_check import read_png

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
MINIBOSS_DIR = os.path.join(ROOT, "assets", "rearview", "miniboss")
BUILD_SCRIPT = os.path.join(MINIBOSS_DIR, "build.py")
POSE_FILES = (
    "miniboss_idle.png",
    "miniboss_windup.png",
    "miniboss_damaged.png",
)
POSE_SIZE = (1024, 1024)
WEAKPOINT_FILE = "miniboss_weakpoint.png"
WEAKPOINT_SIZE = (256, 256)
CONTACT_FILE = "contact_sheet.png"
CONTACT_SIZE = (1600, 900)
RENDER_TIMEOUT_S = 840


def png_header(path):
    with open(path, "rb") as handle:
        data = handle.read(33)
    if data[:8] != b"\x89PNG\r\n\x1a\n" or data[12:16] != b"IHDR":
        raise AssertionError(path + " is not a PNG")
    return struct.unpack(">IIBBBBB", data[16:29])


def load_rgba(path):
    width, height, depth, colour_type, _, _, interlace = png_header(path)
    if depth != 8:
        raise AssertionError(path + " must be 8-bit per channel")
    if colour_type != 6:
        raise AssertionError(path + " must be RGBA PNG colour type 6")
    if interlace != 0:
        raise AssertionError(path + " must be non-interlaced")
    png_width, png_height, read_colour_type, rows = read_png(path)
    if (png_width, png_height, read_colour_type) != (width, height, colour_type) or rows is None:
        raise AssertionError(path + " must decode as non-interlaced 8-bit RGBA")
    return (width, height), rows


def alpha_metrics(rows, width, height):
    transparent = 0
    opaque = 0
    covered = 0
    maximum = 0
    for row in rows:
        for x in range(width):
            alpha = row[x * 4 + 3]
            maximum = max(maximum, alpha)
            if alpha == 0:
                transparent += 1
            if alpha >= 250:
                opaque += 1
            if alpha > 32:
                covered += 1
    total = float(width * height)
    return {
        "transparent": transparent / total,
        "opaque": opaque / total,
        "coverage": covered / total,
        "maximum": maximum,
    }


def silhouette_difference(first_rows, second_rows, width, height):
    different = 0
    for y in range(height):
        first = first_rows[y]
        second = second_rows[y]
        for x in range(width):
            if (first[x * 4 + 3] > 32) != (second[x * 4 + 3] > 32):
                different += 1
    return different / float(width * height)


def weighted_centre_luminance(rows, width, height):
    x0 = width * 11 // 32
    x1 = width * 21 // 32
    y0 = height * 11 // 32
    y1 = height * 21 // 32
    total = 0.0
    count = 0
    for y in range(y0, y1):
        row = rows[y]
        for x in range(x0, x1):
            start = x * 4
            red, green, blue, alpha = row[start:start + 4]
            total += (red * 0.2126 + green * 0.7152 + blue * 0.0722) * (alpha / 255.0)
            count += 1
    return total / float(count)


class RearviewMiniboss(unittest.TestCase):
    """EVO-ART-3B contract checks."""

    out_dir = None

    @classmethod
    def setUpClass(cls):
        if os.environ.get("REARVIEW_SKIP_RENDER") == "1":
            cls.out_dir = MINIBOSS_DIR
            return
        blender = os.environ.get("BLENDER") or shutil.which("blender")
        if not blender:
            raise AssertionError("blender not found; set BLENDER or REARVIEW_SKIP_RENDER=1")
        cls._tmp = tempfile.mkdtemp(prefix="rearview-miniboss-")
        cls.out_dir = cls._tmp
        env = dict(os.environ, REARVIEW_OUT=cls._tmp)
        proc = subprocess.run(
            [blender, "-b", "--factory-startup", "-noaudio", "-P", BUILD_SCRIPT],
            cwd=ROOT,
            env=env,
            capture_output=True,
            text=True,
            timeout=RENDER_TIMEOUT_S,
        )
        log = proc.stdout[-4000:] + proc.stderr[-4000:]
        if proc.returncode != 0 or "Traceback" in proc.stdout + proc.stderr:
            raise AssertionError("build.py failed (rc=%s):\n%s" % (proc.returncode, log))

    @classmethod
    def tearDownClass(cls):
        tmp = getattr(cls, "_tmp", None)
        if tmp:
            shutil.rmtree(tmp, ignore_errors=True)

    def asset_path(self, filename):
        return os.path.join(self.out_dir, filename)

    def test_miniboss_frames_exist_with_size_and_alpha(self):
        for extra in ("build.py", "NOTES.md"):
            self.assertTrue(os.path.isfile(os.path.join(MINIBOSS_DIR, extra)), "missing " + extra)
        for filename in POSE_FILES:
            with self.subTest(asset=filename):
                path = self.asset_path(filename)
                self.assertTrue(os.path.isfile(path), "missing assets/rearview/miniboss/" + filename)
                size, rows = load_rgba(path)
                self.assertEqual(size, POSE_SIZE, filename + " exact pixel size")
                width, height = size
                corners = (rows[0][3], rows[0][-1], rows[-1][3], rows[-1][-1])
                for alpha in corners:
                    self.assertLess(alpha, 16, filename + " corners must be transparent")
                metrics = alpha_metrics(rows, width, height)
                self.assertGreater(metrics["maximum"], 220,
                                   filename + " needs solid opaque armour and core pixels")
                self.assertGreater(metrics["coverage"], 0.18,
                                   filename + " needs a substantial tunnel-filling silhouette")
                self.assertLess(metrics["coverage"], 0.78,
                                filename + " must preserve transparent space around the guardian")
                self.assertGreater(metrics["transparent"], 0.10,
                                   filename + " needs a transparent background")
                centre_alpha = rows[height // 2][(width // 2) * 4 + 3]
                self.assertGreater(centre_alpha, 100, filename + " centre core must be readable")

        weakpoint_path = self.asset_path(WEAKPOINT_FILE)
        self.assertTrue(os.path.isfile(weakpoint_path), "missing assets/rearview/miniboss/" + WEAKPOINT_FILE)
        size, rows = load_rgba(weakpoint_path)
        self.assertEqual(size, WEAKPOINT_SIZE, WEAKPOINT_FILE + " exact pixel size")
        metrics = alpha_metrics(rows, size[0], size[1])
        self.assertGreater(metrics["maximum"], 200, WEAKPOINT_FILE + " needs a hot weak-point centre")
        self.assertGreater(metrics["coverage"], 0.08, WEAKPOINT_FILE + " needs visible reticle marks")
        self.assertGreater(metrics["transparent"], 0.25, WEAKPOINT_FILE + " must remain an overlay")
        self.assertLess(rows[0][3], 16, WEAKPOINT_FILE + " corners must be transparent")

        contact_path = self.asset_path(CONTACT_FILE)
        self.assertTrue(os.path.isfile(contact_path), "missing assets/rearview/miniboss/" + CONTACT_FILE)
        size, rows = load_rgba(contact_path)
        self.assertEqual(size, CONTACT_SIZE, CONTACT_FILE + " exact pixel size")
        metrics = alpha_metrics(rows, size[0], size[1])
        self.assertGreater(metrics["opaque"], 0.95, CONTACT_FILE + " must be an opaque review sheet")

    def test_windup_frame_is_readably_different_from_idle(self):
        idle_size, idle_rows = load_rgba(self.asset_path("miniboss_idle.png"))
        windup_size, windup_rows = load_rgba(self.asset_path("miniboss_windup.png"))
        self.assertEqual(idle_size, windup_size, "idle and windup must be comparable same-size frames")
        width, height = idle_size

        silhouette_delta = silhouette_difference(idle_rows, windup_rows, width, height)
        idle_luminance = weighted_centre_luminance(idle_rows, width, height)
        windup_luminance = weighted_centre_luminance(windup_rows, width, height)
        luminance_delta = windup_luminance - idle_luminance
        self.assertTrue(
            silhouette_delta > 0.04 or luminance_delta > 12.0,
            "windup telegraph is not readable enough (silhouette %.4f, luminance %.3f)" %
            (silhouette_delta, luminance_delta),
        )
        self.assertGreater(windup_luminance, idle_luminance,
                           "windup charging core should brighten relative to idle")


if __name__ == "__main__":
    unittest.main()
