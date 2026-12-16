"""Acceptance checks for the EVO-ART-3A rear-view enemy sprites.

From the repository root:
    timeout 900 python3 -m unittest tests.assets.test_rearview_enemies -v

The test uses only the Python standard library. By default it re-renders the
PNG set into a temporary directory with Blender. Set REARVIEW_SKIP_RENDER=1 to
validate the committed PNGs directly on a machine without Blender.
"""
import math
import os
import shutil
import struct
import subprocess
import tempfile
import unittest

from tests.assets.audition_check import read_png

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
ENEMY_DIR = os.path.join(ROOT, "assets", "rearview", "enemies")
BUILD_SCRIPT = os.path.join(ENEMY_DIR, "build.py")
ENEMY_FILES = (
    "drone_a.png",
    "drone_b.png",
    "interceptor.png",
    "turret_pod.png",
)
PROJECTILE_FILES = (
    "shot_reflectable.png",
    "shot_unreflectable.png",
)
ENEMY_SIZE = (512, 512)
PROJECTILE_SIZE = (128, 128)
CONTACT_FILE = "contact_sheet.png"
CONTACT_SIZE = (1280, 720)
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
    centroid = (0.0, 0.0)
    if total_alpha:
        centroid = (weighted_x / total_alpha, weighted_y / total_alpha)
    return {
        "maximum": maximum,
        "coverage": covered / float(width * height),
        "centroid": centroid,
    }


def alpha_mask(rows, width, height, threshold=32):
    mask = set()
    for y, row in enumerate(rows):
        for x in range(width):
            if row[x * 4 + 3] > threshold:
                mask.add((x, y))
    return mask


def radial_profile(rows, width, height, bins=64, threshold=32):
    """Maximum alpha silhouette radius by angle, with no colour information."""
    cx = (width - 1) * 0.5
    cy = (height - 1) * 0.5
    profile = [0.0] * bins
    for y, row in enumerate(rows):
        for x in range(width):
            if row[x * 4 + 3] <= threshold:
                continue
            dx = (x - cx) / (width * 0.5)
            dy = (y - cy) / (height * 0.5)
            radius = math.sqrt(dx * dx + dy * dy)
            angle = math.atan2(dy, dx)
            index = int(((angle + math.pi) / math.tau) * bins) % bins
            profile[index] = max(profile[index], radius)
    occupied = [value for value in profile if value > 0.0]
    if len(occupied) < bins * 0.75:
        raise AssertionError("sprite does not have a continuous radial silhouette")
    smoothed = []
    for index in range(bins):
        smoothed.append((profile[(index - 1) % bins] + profile[index] * 2.0 +
                         profile[(index + 1) % bins]) * 0.25)
    return smoothed


def radial_cv(profile):
    mean = sum(profile) / float(len(profile))
    variance = sum((value - mean) ** 2 for value in profile) / float(len(profile))
    return math.sqrt(variance) / mean


def significant_peaks(profile):
    low = min(profile)
    high = max(profile)
    if high - low < 0.04:
        return 0
    cutoff = low + (high - low) * 0.45
    count = 0
    for index, value in enumerate(profile):
        left = profile[(index - 1) % len(profile)]
        right = profile[(index + 1) % len(profile)]
        if value >= cutoff and value >= left and value >= right and (value > left or value > right):
            count += 1
    return count


def mask_iou(first, second):
    union = first | second
    if not union:
        return 0.0
    return len(first & second) / float(len(union))


class RearviewEnemies(unittest.TestCase):
    """EVO-ART-3A contract checks."""

    out_dir = None

    @classmethod
    def setUpClass(cls):
        if os.environ.get("REARVIEW_SKIP_RENDER") == "1":
            cls.out_dir = ENEMY_DIR
            return
        blender = os.environ.get("BLENDER") or shutil.which("blender")
        if not blender:
            raise AssertionError("blender not found; set BLENDER or REARVIEW_SKIP_RENDER=1")
        cls._tmp = tempfile.mkdtemp(prefix="rearview-enemies-")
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

    def test_all_enemy_sprites_exist_with_size_and_alpha(self):
        for extra in ("build.py", "NOTES.md"):
            self.assertTrue(os.path.isfile(os.path.join(ENEMY_DIR, extra)), "missing " + extra)

        enemy_masks = []
        for filename in ENEMY_FILES:
            with self.subTest(asset=filename):
                path = self.asset_path(filename)
                self.assertTrue(os.path.isfile(path), "missing assets/rearview/enemies/" + filename)
                size, rows = load_rgba(path)
                self.assertEqual(size, ENEMY_SIZE, filename + " exact pixel size")
                width, height = size
                corners = (rows[0][3], rows[0][-1], rows[-1][3], rows[-1][-1])
                for alpha in corners:
                    self.assertLess(alpha, 16, filename + " corners must be transparent")
                metrics = alpha_metrics(rows, width, height)
                self.assertGreater(metrics["maximum"], 220,
                                   filename + " needs solid opaque body pixels")
                self.assertGreater(metrics["coverage"], 0.025,
                                   filename + " needs a substantial readable silhouette")
                self.assertLess(metrics["coverage"], 0.72,
                                filename + " must preserve a transparent background")
                centre_x, centre_y = metrics["centroid"]
                self.assertLess(abs(centre_x - (width - 1) * 0.5), 48.0,
                                filename + " enemy mass must stay horizontally centred")
                self.assertLess(abs(centre_y - (height - 1) * 0.5), 68.0,
                                filename + " enemy mass must stay vertically centred")
                enemy_masks.append(alpha_mask(rows, width, height))

        for index in range(len(enemy_masks)):
            for other in range(index + 1, len(enemy_masks)):
                overlap = mask_iou(enemy_masks[index], enemy_masks[other])
                self.assertLess(overlap, 0.86,
                                ENEMY_FILES[index] + " and " + ENEMY_FILES[other] +
                                " need distinct silhouettes")

        for filename in PROJECTILE_FILES:
            with self.subTest(asset=filename):
                path = self.asset_path(filename)
                self.assertTrue(os.path.isfile(path), "missing assets/rearview/enemies/" + filename)
                size, rows = load_rgba(path)
                self.assertEqual(size, PROJECTILE_SIZE, filename + " exact pixel size")
                width, height = size
                corners = (rows[0][3], rows[0][-1], rows[-1][3], rows[-1][-1])
                for alpha in corners:
                    self.assertLess(alpha, 16, filename + " corners must be transparent")
                metrics = alpha_metrics(rows, width, height)
                self.assertGreater(metrics["maximum"], 220,
                                   filename + " needs a hot opaque core/outline")
                self.assertGreater(metrics["coverage"], 0.04,
                                   filename + " needs a readable projectile silhouette")
                self.assertLess(metrics["coverage"], 0.80,
                                filename + " must preserve a transparent background")

        contact_path = self.asset_path(CONTACT_FILE)
        self.assertTrue(os.path.isfile(contact_path), "missing assets/rearview/enemies/" + CONTACT_FILE)
        contact_size, contact_rows = load_rgba(contact_path)
        self.assertEqual(contact_size, CONTACT_SIZE, CONTACT_FILE + " exact pixel size")
        self.assertEqual(contact_rows[0][3], 255, CONTACT_FILE + " must be an opaque review sheet")
        self.assertEqual(contact_rows[-1][-1], 255, CONTACT_FILE + " must be an opaque review sheet")

    def test_projectile_classes_differ_in_shape_not_only_colour(self):
        reflect_size, reflect_rows = load_rgba(self.asset_path("shot_reflectable.png"))
        hazard_size, hazard_rows = load_rgba(self.asset_path("shot_unreflectable.png"))
        self.assertEqual(reflect_size, PROJECTILE_SIZE)
        self.assertEqual(hazard_size, PROJECTILE_SIZE)
        width, height = PROJECTILE_SIZE

        # These measurements intentionally discard hue and use the alpha
        # silhouette alone, so the classes cannot pass merely by being different
        # colours.
        reflect_profile = radial_profile(reflect_rows, width, height)
        hazard_profile = radial_profile(hazard_rows, width, height)
        reflect_cv = radial_cv(reflect_profile)
        hazard_cv = radial_cv(hazard_profile)
        self.assertLess(reflect_cv, 0.055,
                        "reflectable shot outer shape must read as round (cv %.4f)" % reflect_cv)
        self.assertGreater(hazard_cv, 0.11,
                           "unreflectable shot outer shape must read as spiky/angular (cv %.4f)" % hazard_cv)
        self.assertGreater(hazard_cv, reflect_cv * 2.0,
                           "shape radial variance must separate the classes (%.4f vs %.4f)" %
                           (hazard_cv, reflect_cv))

        reflect_peaks = significant_peaks(reflect_profile)
        hazard_peaks = significant_peaks(hazard_profile)
        self.assertLessEqual(reflect_peaks, 3,
                             "round reflectable shot must not read as spiky (%d peaks)" % reflect_peaks)
        self.assertGreaterEqual(hazard_peaks, 6,
                                "unreflectable shot needs multiple readable spikes (%d peaks)" % hazard_peaks)

        reflect_mask = alpha_mask(reflect_rows, width, height)
        hazard_mask = alpha_mask(hazard_rows, width, height)
        overlap = mask_iou(reflect_mask, hazard_mask)
        self.assertLess(overlap, 0.72,
                        "colour-independent alpha silhouettes overlap too much (IoU %.3f)" % overlap)


if __name__ == "__main__":
    unittest.main()
