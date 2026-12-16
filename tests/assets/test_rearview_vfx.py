"""Acceptance checks for the EVO-ART-3 rear-camera combat VFX.

From the repository root:
    timeout 900 python3 -m unittest tests.assets.test_rearview_vfx -v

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
VFX_DIR = os.path.join(ROOT, "assets", "rearview", "vfx")
BUILD_SCRIPT = os.path.join(VFX_DIR, "build.py")
RENDER_TIMEOUT_S = 600
PNG_SIZE_MAX = 1500 * 1024

EXPECTED_PNGS = {
    "reflect_flash.png": (256, 256),
    "perfect_reflect_flash.png": (256, 256),
    "charge_orb_1.png": (256, 256),
    "charge_orb_2.png": (256, 256),
    "charge_orb_3.png": (256, 256),
    "explosion_small.png": (256, 256),
    "explosion_large.png": (512, 512),
    "player_shot.png": (64, 128),
    "reticle.png": (128, 128),
    "lock_on.png": (128, 128),
    "contact_sheet.png": (1600, 900),
}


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
    maximum = 0
    weighted_radius = 0.0
    centre_x = (width - 1) * 0.5
    centre_y = (height - 1) * 0.5
    scale = max(width, height) * 0.5
    for y, row in enumerate(rows):
        for x in range(width):
            alpha = row[x * 4 + 3]
            total_alpha += alpha
            maximum = max(maximum, alpha)
            if alpha > 32:
                covered += 1
            weighted_radius += alpha * math.sqrt((x - centre_x) ** 2 + (y - centre_y) ** 2) / scale
    return {
        "sum": total_alpha,
        "maximum": maximum,
        "covered": covered,
        "coverage": covered / float(width * height),
        "weighted_radius": weighted_radius / total_alpha if total_alpha else 0.0,
    }


def mean_absolute_difference(first, second):
    return sum(abs(a - b) for a, b in zip(first, second)) / float(len(first))


def circular_mean_alpha(rows, width, height, radius, samples=72):
    centre_x = (width - 1) * 0.5
    centre_y = (height - 1) * 0.5
    total = 0
    for index in range(samples):
        angle = math.tau * index / samples
        x = int(round(centre_x + math.cos(angle) * radius))
        y = int(round(centre_y + math.sin(angle) * radius))
        total += rows[y][x * 4 + 3]
    return total / float(samples)


def additive_falloff_count(rows, width):
    count = 0
    for row in rows:
        for x in range(width):
            red, green, blue, alpha = row[x * 4:x * 4 + 4]
            if 8 < alpha < 230 and max(red, green, blue) >= alpha:
                count += 1
    return count


class RearviewVfx(unittest.TestCase):
    """EVO-ART-3 contract checks."""

    out_dir = None

    @classmethod
    def setUpClass(cls):
        if os.environ.get("REARVIEW_SKIP_RENDER") == "1":
            cls.out_dir = VFX_DIR
            return
        blender = os.environ.get("BLENDER") or shutil.which("blender")
        if not blender:
            raise AssertionError("blender not found; set BLENDER or REARVIEW_SKIP_RENDER=1")
        cls._tmp = tempfile.mkdtemp(prefix="rearview-vfx-")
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

    def test_all_vfx_sprites_exist_with_size_and_alpha(self):
        for extra in ("build.py", "NOTES.md"):
            self.assertTrue(os.path.isfile(os.path.join(VFX_DIR, extra)), "missing assets/rearview/vfx/" + extra)

        for filename, expected_size in EXPECTED_PNGS.items():
            with self.subTest(asset=filename):
                path = self.asset_path(filename)
                self.assertTrue(os.path.isfile(path), "missing assets/rearview/vfx/" + filename)
                self.assertLess(os.path.getsize(path), PNG_SIZE_MAX,
                                filename + " must stay under the 1.5 MB art budget")
                size, rows, _ = load_rgba(path)
                self.assertEqual(size, expected_size, filename + " exact pixel size")
                width, height = size
                metrics = alpha_metrics(rows, width, height)

                if filename == "contact_sheet.png":
                    self.assertEqual(rows[0][3], 255, filename + " must be an opaque review sheet")
                    self.assertEqual(rows[0][-1], 255, filename + " must be an opaque review sheet")
                    self.assertEqual(rows[-1][3], 255, filename + " must be an opaque review sheet")
                    self.assertEqual(rows[-1][-1], 255, filename + " must be an opaque review sheet")
                    self.assertGreater(metrics["coverage"], 0.99,
                                       filename + " must show the effects over a full tunnel backdrop")
                    continue

                corners = (rows[0][3], rows[0][-1], rows[-1][3], rows[-1][-1])
                for alpha in corners:
                    self.assertLess(alpha, 16, filename + " corners must be transparent")
                self.assertGreater(metrics["maximum"], 220,
                                   filename + " needs a hot, near-opaque core or line work")
                self.assertGreater(metrics["coverage"], 0.025,
                                   filename + " needs a substantial readable shape")
                self.assertLess(metrics["coverage"], 0.75,
                                filename + " must preserve open transparent space")
                self.assertGreater(additive_falloff_count(rows, width), 64,
                                   filename + " soft falloff should retain bright RGB for additive use")

        # The forward bolt points up-screen (down-tunnel), with its narrow hot
        # tip near the top rather than reading as an undirected vertical streak.
        _, shot_rows, _ = load_rgba(self.asset_path("player_shot.png"))
        shot_width, shot_height = EXPECTED_PNGS["player_shot.png"]
        centre_x = shot_width // 2
        nose_alpha = shot_rows[shot_height // 8][centre_x * 4 + 3]
        tail_alpha = shot_rows[shot_height * 7 // 8][centre_x * 4 + 3]
        self.assertGreater(nose_alpha, 80, "player_shot nose must be visible")
        self.assertGreater(tail_alpha, 20, "player_shot needs a trailing luminous tail")

    def test_perfect_reflect_and_charge_stages_read_distinctly(self):
        _, reflect_rows, reflect = load_rgba(self.asset_path("reflect_flash.png"))
        _, perfect_rows, perfect = load_rgba(self.asset_path("perfect_reflect_flash.png"))
        reflect_metrics = alpha_metrics(reflect_rows, 256, 256)
        perfect_metrics = alpha_metrics(perfect_rows, 256, 256)

        self.assertGreater(mean_absolute_difference(reflect, perfect), 12.0,
                           "perfect reflect must differ in shape, not only colour")
        self.assertGreater(perfect_metrics["sum"], int(reflect_metrics["sum"] * 1.30),
                           "perfect reflect must read as the clearly brighter version")
        self.assertGreater(perfect_metrics["weighted_radius"] - reflect_metrics["weighted_radius"], 0.08,
                           "perfect reflect should project farther outward")

        # Four circular mean-alpha crests correspond to the perfect flash's
        # four concentric rings at normalized radii .23, .40, .58 and .76.
        ring_radii = (28, 50, 73, 96)
        for radius in ring_radii:
            with self.subTest(perfect_ring_radius=radius):
                perfect_ring = circular_mean_alpha(perfect_rows, 256, 256, radius)
                reflect_ring = circular_mean_alpha(reflect_rows, 256, 256, radius)
                self.assertGreater(perfect_ring, 100.0,
                                   "perfect reflect circular ring at radius %d is too weak" % radius)
                self.assertGreater(perfect_ring, reflect_ring + 35.0,
                                   "ring at radius %d must distinguish perfect reflect" % radius)
        self.assertLess(circular_mean_alpha(reflect_rows, 256, 256, 96), 40.0,
                        "ordinary reflect should not have the perfect outer ring")

        charge = []
        charge_bytes = []
        for filename in ("charge_orb_1.png", "charge_orb_2.png", "charge_orb_3.png"):
            _, rows, raw = load_rgba(self.asset_path(filename))
            charge.append(alpha_metrics(rows, 256, 256))
            charge_bytes.append(raw)

        for index in range(2):
            with self.subTest(charge_transition=(index + 1, index + 2)):
                self.assertGreater(charge[index + 1]["sum"], int(charge[index]["sum"] * 1.55),
                                   "charge stage %d must carry substantially more energy" % (index + 2))
                self.assertGreater(charge[index + 1]["weighted_radius"] - charge[index]["weighted_radius"], 0.08,
                                   "charge stage %d must visibly grow outward" % (index + 2))
                difference = mean_absolute_difference(charge_bytes[index], charge_bytes[index + 1])
                self.assertGreater(difference, 8.0,
                                   "charge stages %d and %d must have distinct shapes (mean diff %.3f)"
                                   % (index + 1, index + 2, difference))
        self.assertGreater(charge[2]["maximum"], charge[0]["maximum"],
                           "the final charge stage needs the hottest core")


if __name__ == "__main__":
    unittest.main()
