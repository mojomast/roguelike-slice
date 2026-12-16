"""Acceptance checks for the EVO-ART-3E rear-view weapon identity sprites.

From the repository root:
    timeout 900 python3 -m unittest tests.assets.test_rearview_weapon_fx -v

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
ASSET_DIR = os.path.join(ROOT, "assets", "rearview", "weapons")
BUILD_SCRIPT = os.path.join(ASSET_DIR, "build.py")
RENDER_TIMEOUT_S = 600
MAX_PNG_BYTES = 1536000

EXPECTED_PNGS = {
    "mirror_engine_orbit.png": (256, 256),
    "solar_lance_beam.png": (128, 512),
    "solar_lance_beam_end.png": (256, 256),
    "graviton_well_core.png": (256, 256),
    "graviton_well_ring.png": (512, 512),
    "chrono_fracture_echo.png": (256, 256),
    "contact_sheet.png": (1280, 720),
}

ARCHETYPE_REPRESENTATIVES = {
    "mirror_engine": "mirror_engine_orbit.png",
    "solar_lance": "solar_lance_beam.png",
    "graviton_well": "graviton_well_ring.png",
    "chrono_fracture": "chrono_fracture_echo.png",
}

COVERAGE_LIMITS = {
    "mirror_engine_orbit.png": (0.020, 0.40),
    "solar_lance_beam.png": (0.12, 0.75),
    "solar_lance_beam_end.png": (0.060, 0.65),
    "graviton_well_core.png": (0.060, 0.65),
    "graviton_well_ring.png": (0.020, 0.50),
    "chrono_fracture_echo.png": (0.012, 0.45),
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
    return width, height, rows


def alpha_metrics(rows, width, height):
    total = width * height
    covered = 0
    maximum = 0
    transparent = 0
    for row in rows:
        for alpha in row[3::4]:
            maximum = max(maximum, alpha)
            if alpha > 32:
                covered += 1
            if alpha == 0:
                transparent += 1
    return {
        "coverage": covered / float(total),
        "transparent": transparent / float(total),
        "maximum": maximum,
    }


def mean_absolute_difference(first, second):
    return sum(abs(a - b) for a, b in zip(first, second)) / float(len(first))


def normalized_silhouette(rows, width, height, canvas=64, threshold=64, margin=6):
    points = []
    for y, row in enumerate(rows):
        for x in range(width):
            if row[x * 4 + 3] >= threshold:
                points.append((x, y))
    if not points:
        return set()
    min_x = min(point[0] for point in points)
    max_x = max(point[0] for point in points)
    min_y = min(point[1] for point in points)
    max_y = max(point[1] for point in points)
    bounds_width = max_x - min_x + 1
    bounds_height = max_y - min_y + 1
    scale = min((canvas - margin * 2) / float(bounds_width),
                (canvas - margin * 2) / float(bounds_height))
    out_width = max(1, int(round(bounds_width * scale)))
    out_height = max(1, int(round(bounds_height * scale)))
    offset_x = (canvas - out_width) // 2
    offset_y = (canvas - out_height) // 2

    solid = set()
    for y in range(out_height):
        source_y = min(bounds_height - 1, int(y / scale))
        row = rows[min_y + source_y]
        for x in range(out_width):
            source_x = min(bounds_width - 1, int(x / scale))
            if row[(min_x + source_x) * 4 + 3] >= threshold:
                solid.add((offset_x + x, offset_y + y))
    return solid


def jaccard(first, second):
    union = len(first | second)
    if union == 0:
        return 0.0
    return len(first & second) / float(union)


class RearviewWeaponFx(unittest.TestCase):
    """EVO-ART-3E contract checks."""

    out_dir = None

    @classmethod
    def setUpClass(cls):
        if os.environ.get("REARVIEW_SKIP_RENDER") == "1":
            cls.out_dir = ASSET_DIR
            return
        blender = os.environ.get("BLENDER") or shutil.which("blender")
        if not blender:
            raise AssertionError("blender not found; set BLENDER or REARVIEW_SKIP_RENDER=1")
        cls._tmp = tempfile.mkdtemp(prefix="rearview-weapon-fx-")
        cls.out_dir = cls._tmp
        proc = subprocess.run(
            [blender, "-b", "--factory-startup", "-noaudio", "-P", BUILD_SCRIPT],
            cwd=ROOT,
            env=dict(os.environ, REARVIEW_OUT=cls._tmp),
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

    def test_weapon_fx_sprites_exist_with_size_and_alpha(self):
        self.assertTrue(os.path.isfile(BUILD_SCRIPT), "missing assets/rearview/weapons/build.py")
        self.assertTrue(os.path.isfile(os.path.join(ASSET_DIR, "NOTES.md")),
                        "missing assets/rearview/weapons/NOTES.md")
        decoded = {}
        for filename, expected_size in EXPECTED_PNGS.items():
            with self.subTest(asset=filename):
                path = self.asset_path(filename)
                self.assertTrue(os.path.isfile(path), "missing assets/rearview/weapons/" + filename)
                self.assertLess(os.path.getsize(path), MAX_PNG_BYTES,
                                filename + " must remain under 1.5 MB")
                width, height, rows = load_rgba(path)
                self.assertEqual((width, height), expected_size, filename + " exact pixel size")
                decoded[filename] = (width, height, rows)

                corners = (rows[0][3], rows[0][-1], rows[-1][3], rows[-1][-1])
                metrics = alpha_metrics(rows, width, height)
                if filename == "contact_sheet.png":
                    self.assertEqual(min(corners), 255, filename + " must be an opaque review sheet")
                    self.assertGreater(metrics["coverage"], 0.99, filename + " must be opaque")
                else:
                    self.assertLess(max(corners), 16, filename + " corners must be transparent")
                    self.assertGreater(metrics["maximum"], 170,
                                       filename + " needs a bright opaque or nearly opaque core")
                    lower, upper = COVERAGE_LIMITS[filename]
                    self.assertGreater(metrics["coverage"], lower,
                                       filename + " needs a readable effect silhouette")
                    self.assertLess(metrics["coverage"], upper,
                                    filename + " must preserve transparent space")
                    self.assertGreater(metrics["transparent"], 0.20,
                                       filename + " needs a substantial transparent background")

        width, height, beam_rows = decoded["solar_lance_beam.png"]
        edge_difference = mean_absolute_difference(beam_rows[0], beam_rows[-1])
        alpha_difference = sum(abs(beam_rows[0][x * 4 + 3] - beam_rows[-1][x * 4 + 3])
                               for x in range(width)) / float(width)
        self.assertLess(edge_difference, 4.0,
                        "solar_lance_beam top and bottom rows must tile smoothly (mean diff %.3f)" %
                        edge_difference)
        self.assertLess(alpha_difference, 2.0,
                        "solar_lance_beam alpha must tile smoothly (mean alpha diff %.3f)" %
                        alpha_difference)

        ring_width, ring_height, ring_rows = decoded["graviton_well_ring.png"]
        ring_centre_alpha = ring_rows[ring_height // 2][(ring_width // 2) * 4 + 3]
        self.assertLess(ring_centre_alpha, 16, "graviton_well_ring centre must remain transparent")
        mirror_width, mirror_height, mirror_rows = decoded["mirror_engine_orbit.png"]
        mirror_centre_alpha = mirror_rows[mirror_height // 2][(mirror_width // 2) * 4 + 3]
        self.assertLess(mirror_centre_alpha, 16, "mirror_engine_orbit centre must remain transparent")

    def test_four_archetypes_have_distinct_silhouettes(self):
        masks = {}
        for archetype, filename in ARCHETYPE_REPRESENTATIVES.items():
            with self.subTest(archetype=archetype):
                width, height, rows = load_rgba(self.asset_path(filename))
                mask = normalized_silhouette(rows, width, height)
                self.assertGreater(len(mask), 80,
                                   archetype + " silhouette is too small or faint to compare")
                self.assertLess(len(mask), 64 * 64 // 2,
                                archetype + " silhouette fills too much of the comparison canvas")
                masks[archetype] = mask

        archetypes = sorted(masks)
        for index, first_name in enumerate(archetypes):
            for second_name in archetypes[index + 1:]:
                with self.subTest(pair=(first_name, second_name)):
                    overlap = jaccard(masks[first_name], masks[second_name])
                    self.assertLess(
                        overlap, 0.30,
                        "%s and %s silhouettes are too similar (Jaccard %.3f)" %
                        (first_name, second_name, overlap))


if __name__ == "__main__":
    unittest.main()
