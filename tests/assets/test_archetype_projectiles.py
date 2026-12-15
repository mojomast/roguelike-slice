"""Acceptance checks for the evolution proof-archetype side-view projectiles.

From the repository root:
    timeout 900 python3 -m unittest tests.assets.test_archetype_projectiles -v

The test is stdlib-only.  By default it re-renders into a temporary directory
with Blender; set REARVIEW_SKIP_RENDER=1 to validate the committed PNGs without
requiring Blender.
"""
import os
import shutil
import subprocess
import tempfile
import unittest

from tests.assets.audition_check import read_png

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
PROJECTILE_DIR = os.path.join(ROOT, "assets", "level1", "projectiles")
BUILD_SCRIPT = os.path.join(PROJECTILE_DIR, "arch_build.py")
RENDER_TIMEOUT_S = 900
MAX_PNG_BYTES = 1536 * 1024

ASSETS = {
    "arch_mirror_shard.png": {"size": (64, 64), "min_coverage": 0.08},
    "arch_solar_lance_beam.png": {"size": (256, 32), "min_coverage": 0.20},
    "arch_solar_lance_charge.png": {"size": (128, 128), "min_coverage": 0.12},
    "arch_graviton_well.png": {"size": (256, 256), "min_coverage": 0.20},
    "arch_chrono_echo.png": {"size": (96, 48), "min_coverage": 0.10},
}
CONTACT_SIZE = (1280, 720)
NORMALIZED_SILHOUETTE = 32
MIN_PAIRWISE_SILHOUETTE_XOR = 0.12


def alpha_rows(rows, width, height):
    return [[rows[y][x * 4 + 3] for x in range(width)] for y in range(height)]


def coverage_and_bbox(alpha, width, height, threshold=16):
    xs = []
    ys = []
    covered = 0
    for y in range(height):
        for x in range(width):
            if alpha[y][x] > threshold:
                covered += 1
                xs.append(x)
                ys.append(y)
    coverage = covered / float(width * height)
    if not xs:
        return coverage, None
    return coverage, (min(xs), max(xs), min(ys), max(ys))


def cropped_normalised_mask(alpha, width, height, threshold=32):
    _, bbox = coverage_and_bbox(alpha, width, height, threshold)
    if bbox is None:
        raise AssertionError("sprite has no visible alpha above the silhouette threshold")
    x0, x1, y0, y1 = bbox
    bw = x1 - x0 + 1
    bh = y1 - y0 + 1
    result = []
    side = NORMALIZED_SILHOUETTE
    for yy in range(side):
        sy = y0 + int(yy * bh / side)
        for xx in range(side):
            sx = x0 + int(xx * bw / side)
            result.append(1 if alpha[sy][sx] > threshold else 0)
    return result, bbox


def edge_difference(rows, width):
    total = 0
    count = 0
    maximum = 0
    for row in rows:
        for channel in range(4):
            diff = abs(row[channel] - row[(width - 1) * 4 + channel])
            total += diff
            count += 1
            maximum = max(maximum, diff)
    return total / float(count), maximum


class ArchetypeProjectiles(unittest.TestCase):
    """EVO-ART-3G contract checks."""

    out_dir = PROJECTILE_DIR

    @classmethod
    def setUpClass(cls):
        if os.environ.get("REARVIEW_SKIP_RENDER") == "1":
            cls.out_dir = PROJECTILE_DIR
            return
        blender = os.environ.get("BLENDER") or shutil.which("blender")
        if not blender:
            raise AssertionError("blender not found; set BLENDER or REARVIEW_SKIP_RENDER=1")
        cls._tmp = tempfile.mkdtemp(prefix="arch-projectiles-")
        cls.out_dir = cls._tmp
        env = dict(os.environ, ARCH_OUT=cls._tmp)
        proc = subprocess.run(
            [blender, "-b", "--factory-startup", "-noaudio", "-P", BUILD_SCRIPT],
            cwd=ROOT,
            env=env,
            capture_output=True,
            text=True,
            timeout=RENDER_TIMEOUT_S,
        )
        output = proc.stdout[-4000:] + proc.stderr[-4000:]
        if proc.returncode != 0 or "Traceback" in proc.stdout + proc.stderr:
            raise AssertionError("arch_build.py failed (rc=%s):\n%s" % (proc.returncode, output))

    @classmethod
    def tearDownClass(cls):
        tmp = getattr(cls, "_tmp", None)
        if tmp:
            shutil.rmtree(tmp, ignore_errors=True)

    def _load(self, filename):
        path = os.path.join(self.out_dir, filename)
        self.assertTrue(os.path.isfile(path), "missing assets/level1/projectiles/" + filename)
        width, height, color_type, rows = read_png(path)
        self.assertEqual(color_type, 6, filename + " must be RGBA PNG colour type 6")
        self.assertIsNotNone(rows, filename + " must decode as 8/16-bit non-interlaced RGBA")
        return path, width, height, rows

    def test_archetype_projectile_sprites_exist_with_size_and_alpha(self):
        self.assertTrue(os.path.isfile(BUILD_SCRIPT), "missing arch_build.py")
        self.assertTrue(
            os.path.isfile(os.path.join(PROJECTILE_DIR, "ARCH_NOTES.md")),
            "missing ARCH_NOTES.md",
        )

        decoded = {}
        for filename, spec in ASSETS.items():
            with self.subTest(asset=filename):
                path, width, height, rows = self._load(filename)
                self.assertEqual((width, height), spec["size"], filename + " exact pixel size")
                self.assertLess(os.path.getsize(path), MAX_PNG_BYTES, filename + " must stay under 1.5 MB")
                alpha = alpha_rows(rows, width, height)
                decoded[filename] = (alpha, width, height)

                corners = (alpha[0][0], alpha[0][width - 1], alpha[height - 1][0], alpha[height - 1][width - 1])
                for corner_alpha in corners:
                    self.assertLess(corner_alpha, 16, filename + " corners must be transparent")
                coverage, bbox = coverage_and_bbox(alpha, width, height)
                self.assertGreater(
                    coverage,
                    spec["min_coverage"],
                    filename + " alpha coverage %.3f is too low" % coverage,
                )
                self.assertGreater(max(max(row) for row in alpha), 200, filename + " needs a solid readable core")
                self.assertIsNotNone(bbox, filename + " must not be empty")

        mirror_alpha, mirror_w, mirror_h = decoded["arch_mirror_shard.png"]
        mirror_coverage, mirror_bbox = coverage_and_bbox(mirror_alpha, mirror_w, mirror_h)
        self.assertGreater(
            mirror_coverage,
            0.08,
            "arch_mirror_shard.png alpha coverage %.3f must exceed 0.08" % mirror_coverage,
        )
        x0, x1, y0, y1 = mirror_bbox
        mirror_aspect = (x1 - x0 + 1) / float(y1 - y0 + 1)
        self.assertLess(
            abs(mirror_aspect - 1.0),
            0.65,
            "arch_mirror_shard.png bounding-box aspect %.3f must read as compact, not a sliver" % mirror_aspect,
        )

        beam_path, beam_w, beam_h, beam_rows = self._load("arch_solar_lance_beam.png")
        mean_edge, max_edge = edge_difference(beam_rows, beam_w)
        self.assertEqual(mean_edge, 0.0, "solar lance beam left/right RGBA edge columns must tile exactly")
        self.assertEqual(max_edge, 0.0, "solar lance beam left/right RGBA edge columns must tile exactly")

        contact_path, contact_w, contact_h, contact_rows = self._load("arch_contact_sheet.png")
        self.assertEqual((contact_w, contact_h), CONTACT_SIZE, "arch_contact_sheet.png exact pixel size")
        self.assertEqual(contact_rows[0][3], 255, "contact sheet must be opaque")
        self.assertEqual(contact_rows[-1][-1], 255, "contact sheet must be opaque")
        self.assertLess(os.path.getsize(contact_path), MAX_PNG_BYTES, "contact sheet must stay under 1.5 MB")

    def test_four_archetypes_have_distinct_side_view_silhouettes(self):
        silhouettes = {}
        aspects = {}
        occupancies = {}
        for filename in ASSETS:
            _, width, height, rows = self._load(filename)
            alpha = alpha_rows(rows, width, height)
            mask, bbox = cropped_normalised_mask(alpha, width, height)
            silhouettes[filename] = mask
            x0, x1, y0, y1 = bbox
            aspects[filename] = (x1 - x0 + 1) / float(y1 - y0 + 1)
            occupancies[filename] = sum(mask) / float(len(mask))

        names = list(ASSETS)
        for first_index, first in enumerate(names):
            for second in names[first_index + 1:]:
                with self.subTest(pair=(first, second)):
                    differing = sum(
                        1 for a, b in zip(silhouettes[first], silhouettes[second]) if a != b
                    ) / float(len(silhouettes[first]))
                    self.assertGreater(
                        differing,
                        MIN_PAIRWISE_SILHOUETTE_XOR,
                        "%s and %s silhouettes are too similar (normalised XOR %.3f)" %
                        (first, second, differing),
                    )

        # Guard the specific visual identities too: the beam is a long continuous lane,
        # the echo is a broken long bolt, and the other three read as compact objects.
        self.assertGreater(aspects["arch_solar_lance_beam.png"], 5.0)
        self.assertGreater(aspects["arch_chrono_echo.png"], 2.0)
        self.assertLess(aspects["arch_chrono_echo.png"], aspects["arch_solar_lance_beam.png"])
        for compact in ("arch_mirror_shard.png", "arch_solar_lance_charge.png", "arch_graviton_well.png"):
            self.assertLess(aspects[compact], 1.8, compact + " should remain compact in side view")
        self.assertLess(
            occupancies["arch_graviton_well.png"],
            occupancies["arch_mirror_shard.png"],
            "graviton well should read as a hollow annular anomaly rather than a solid crystal",
        )


if __name__ == "__main__":
    unittest.main()
