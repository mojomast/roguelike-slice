"""Acceptance checks for the EVO-ART-1 rear-view protagonist sprites.

From the repository root:
    timeout 900 python3 -m unittest tests.assets.test_rearview_ship -v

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
SHIP_DIR = os.path.join(ROOT, "assets", "rearview", "ship")
BUILD_SCRIPT = os.path.join(SHIP_DIR, "build.py")
POSE_FILES = (
    "ship_rear.png",
    "ship_bank_left.png",
    "ship_bank_right.png",
    "ship_pitch_up.png",
    "ship_pitch_down.png",
)
POSE_SIZE = (512, 512)
GLOW_FILE = "ship_thruster_glow.png"
GLOW_SIZE = (256, 256)
CONTACT_FILE = "contact_sheet.png"
RENDER_TIMEOUT_S = 600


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
    return (width, height), rows, b"".join(rows)


def alpha_metrics(rows, width, height):
    total_alpha = 0
    covered = 0
    weighted_x = 0
    weighted_y = 0
    maximum = 0
    for y, row in enumerate(rows):
        for x in range(width):
            alpha = row[x * 4 + 3]
            total_alpha += alpha
            maximum = max(maximum, alpha)
            if alpha > 32:
                covered += 1
                weighted_x += x * alpha
                weighted_y += y * alpha
    if total_alpha:
        centroid = (weighted_x / total_alpha, weighted_y / total_alpha)
    else:
        centroid = (0.0, 0.0)
    return {
        "sum": total_alpha,
        "maximum": maximum,
        "covered": covered,
        "coverage": covered / float(width * height),
        "centroid": centroid,
    }


def mean_absolute_difference(first, second):
    return sum(abs(a - b) for a, b in zip(first, second)) / float(len(first))


def flip_horizontal(rows, width):
    flipped = []
    for row in rows:
        line = bytearray()
        for x in range(width - 1, -1, -1):
            start = x * 4
            line.extend(row[start:start + 4])
        flipped.append(bytes(line))
    return flipped


class RearviewShip(unittest.TestCase):
    """EVO-ART-1 contract checks."""

    out_dir = None

    @classmethod
    def setUpClass(cls):
        if os.environ.get("REARVIEW_SKIP_RENDER") == "1":
            cls.out_dir = SHIP_DIR
            return
        blender = os.environ.get("BLENDER") or shutil.which("blender")
        if not blender:
            raise AssertionError("blender not found; set BLENDER or REARVIEW_SKIP_RENDER=1")
        cls._tmp = tempfile.mkdtemp(prefix="rearview-ship-")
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

    def test_all_poses_exist_with_same_size_and_alpha(self):
        for filename in POSE_FILES:
            with self.subTest(asset=filename):
                path = self.asset_path(filename)
                self.assertTrue(os.path.isfile(path), "missing assets/rearview/ship/" + filename)
                size, rows, _ = load_rgba(path)
                self.assertEqual(size, POSE_SIZE, filename + " exact pixel size")
                width, height = size

                corners = (rows[0][3], rows[0][-1], rows[-1][3], rows[-1][-1])
                for alpha in corners:
                    self.assertLess(alpha, 16, filename + " corners must be transparent")

                metrics = alpha_metrics(rows, width, height)
                self.assertGreater(metrics["maximum"], 220,
                                   filename + " needs solid opaque hull pixels")
                self.assertGreater(metrics["coverage"], 0.025,
                                   filename + " needs a substantial readable ship silhouette")
                self.assertLess(metrics["coverage"], 0.70,
                                filename + " must preserve a transparent background")
                centre_x, centre_y = metrics["centroid"]
                self.assertLess(abs(centre_x - (width - 1) * 0.5), 42.0,
                                filename + " ship mass must stay horizontally centred")
                self.assertLess(abs(centre_y - (height - 1) * 0.5), 64.0,
                                filename + " ship mass must stay vertically centred")

        glow_path = self.asset_path(GLOW_FILE)
        self.assertTrue(os.path.isfile(glow_path), "missing assets/rearview/ship/" + GLOW_FILE)
        size, rows, _ = load_rgba(glow_path)
        self.assertEqual(size, GLOW_SIZE, GLOW_FILE + " exact pixel size")
        glow_metrics = alpha_metrics(rows, size[0], size[1])
        self.assertGreater(glow_metrics["maximum"], 220, GLOW_FILE + " needs a hot opaque core")
        self.assertGreater(glow_metrics["coverage"], 0.10, GLOW_FILE + " needs a usable glow disc")
        self.assertLess(rows[0][3], 16, GLOW_FILE + " corners must be transparent")

        contact_path = self.asset_path(CONTACT_FILE)
        self.assertTrue(os.path.isfile(contact_path), "missing assets/rearview/ship/" + CONTACT_FILE)
        contact_size, contact_rows, _ = load_rgba(contact_path)
        self.assertEqual(contact_size, (1280, 720), CONTACT_FILE + " exact pixel size")
        self.assertEqual(contact_rows[0][3], 255, CONTACT_FILE + " must be an opaque review sheet")
        self.assertEqual(contact_rows[-1][-1], 255, CONTACT_FILE + " must be an opaque review sheet")

    def test_bank_poses_mirror_and_differ_from_neutral(self):
        _, neutral_rows, neutral = load_rgba(self.asset_path("ship_rear.png"))
        _, left_rows, left = load_rgba(self.asset_path("ship_bank_left.png"))
        _, right_rows, right = load_rgba(self.asset_path("ship_bank_right.png"))

        left_neutral = mean_absolute_difference(left, neutral)
        right_neutral = mean_absolute_difference(right, neutral)
        self.assertGreater(left_neutral, 2.0,
                           "ship_bank_left must visibly differ from neutral (mean diff %.3f)" % left_neutral)
        self.assertGreater(right_neutral, 2.0,
                           "ship_bank_right must visibly differ from neutral (mean diff %.3f)" % right_neutral)

        mirrored_left = b"".join(flip_horizontal(left_rows, POSE_SIZE[0]))
        mirror_difference = mean_absolute_difference(mirrored_left, right)
        self.assertLess(mirror_difference, 18.0,
                        "bank poses must form a mirrored pair (mean diff %.3f)" % mirror_difference)

        width, height = POSE_SIZE
        left_metrics = alpha_metrics(left_rows, width, height)
        right_metrics = alpha_metrics(right_rows, width, height)
        left_centre = left_metrics["centroid"][0]
        right_centre = right_metrics["centroid"][0]
        self.assertAlmostEqual(left_centre + right_centre, width - 1, delta=9.0,
                               msg="bank pose alpha centroids should mirror around the image centre")


if __name__ == "__main__":
    unittest.main()
