"""Acceptance tests for assets/rearview/neon_reef_branch/ (stdlib only).

Runs the Blender build into a temporary folder unless REARVIEW_SKIP_RENDER=1,
in which case it checks the committed files:
    timeout 900 python3 -m unittest tests.assets.test_rearview_neon_reef_branch -v
"""
import os
import shutil
import subprocess
import tempfile
import unittest

from tests.assets.audition_check import read_png

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
ASSET_DIR = os.path.join(ROOT, "assets", "rearview", "neon_reef_branch")
MAIN_REEF_DIR = os.path.join(ROOT, "assets", "rearview", "neon_reef")
RENDER_TIMEOUT_S = 840

SCENERY_SIZE = (1024, 1024)
EXPECTED_PNGS = {
    "conduit_ring_a.png": SCENERY_SIZE,
    "conduit_ring_b.png": SCENERY_SIZE,
    "conduit_far.png": SCENERY_SIZE,
    "upper_sky_far.png": SCENERY_SIZE,
    "upper_cloud_layer.png": SCENERY_SIZE,
    "fork_gate.png": SCENERY_SIZE,
    "contact_sheet.png": (1600, 900),
}


def load_png(path):
    width, height, ctype, rows = read_png(path)
    if ctype != 6 or rows is None:
        raise AssertionError(path + " must decode as non-interlaced RGBA PNG")
    return width, height, rows


def alpha_metrics(rows, width, height):
    transparent = opaque = covered = 0
    alpha_sum = 0
    for row in rows:
        for x in range(width):
            alpha = row[x * 4 + 3]
            alpha_sum += alpha
            if alpha == 0:
                transparent += 1
            elif alpha >= 250:
                opaque += 1
            if alpha > 32:
                covered += 1
    total = width * height
    return {
        "transparent": transparent / float(total),
        "opaque": opaque / float(total),
        "covered": covered / float(total),
        "alpha_sum": alpha_sum,
    }


def visible_luminance(rows, width):
    weighted = 0.0
    alpha_total = 0.0
    for row in rows:
        for x in range(width):
            start = x * 4
            alpha = row[start + 3]
            luma = (row[start] * 0.2126 + row[start + 1] * 0.7152 + row[start + 2] * 0.0722)
            weighted += luma * alpha
            alpha_total += alpha
    return weighted / max(1.0, alpha_total)


def mean_luminance(rows, width):
    total = 0.0
    count = 0
    for row in rows:
        for x in range(width):
            start = x * 4
            total += row[start] * 0.2126 + row[start + 1] * 0.7152 + row[start + 2] * 0.0722
            count += 1
    return total / float(count)


def alpha_signature(rows, width, height, grid=32):
    """Max-pooled binary alpha silhouette, independent of hue."""
    cell_w = width // grid
    cell_h = height // grid
    signature = []
    for gy in range(grid):
        line = []
        for gx in range(grid):
            hit = 0
            for y in range(gy * cell_h, (gy + 1) * cell_h, 2):
                row = rows[y]
                for x in range(gx * cell_w, (gx + 1) * cell_w, 2):
                    if row[x * 4 + 3] > 32:
                        hit = 1
                        break
                if hit:
                    break
            line.append(hit)
        signature.append(tuple(line))
    return tuple(signature)


def iou(first, second):
    intersection = union = 0
    for row_a, row_b in zip(first, second):
        for a, b in zip(row_a, row_b):
            intersection += 1 if a and b else 0
            union += 1 if a or b else 0
    return intersection / float(max(1, union))


class RearviewNeonReefBranchTests(unittest.TestCase):
    """EVO-ART-3C contract checks for the Neon Reef fork scenery."""

    @classmethod
    def setUpClass(cls):
        cls.out = ASSET_DIR
        cls._tmp = None
        if os.environ.get("REARVIEW_SKIP_RENDER") == "1":
            return
        script = os.path.join(ASSET_DIR, "build.py")
        if not os.path.isfile(script):
            raise AssertionError("missing " + script)
        blender = os.environ.get("BLENDER") or shutil.which("blender")
        if not blender:
            raise AssertionError("blender not found (set BLENDER or REARVIEW_SKIP_RENDER=1)")
        cls._tmp = tempfile.mkdtemp(prefix="rearview-neon-reef-branch-")
        cls.out = cls._tmp
        proc = subprocess.run(
            [blender, "-b", "--factory-startup", "-noaudio", "-P", script],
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
        if cls._tmp:
            shutil.rmtree(cls._tmp, ignore_errors=True)

    def png_rows(self, filename, directory=None):
        path = os.path.join(directory or self.out, filename)
        self.assertTrue(os.path.isfile(path), "missing " + filename)
        return load_png(path)

    def test_branch_scenery_exists_with_size_and_alpha(self):
        for extra in ("build.py", "NOTES.md"):
            self.assertTrue(os.path.isfile(os.path.join(ASSET_DIR, extra)), "missing " + extra)
        decoded = {}
        for filename, expected_size in EXPECTED_PNGS.items():
            with self.subTest(asset=filename):
                width, height, rows = self.png_rows(filename)
                self.assertEqual((width, height), expected_size, filename + " exact size")
                decoded[filename] = rows
                metrics = alpha_metrics(rows, width, height)
                corners = (rows[0][3], rows[0][-1], rows[-1][3], rows[-1][-1])
                if filename in ("conduit_far.png", "upper_sky_far.png", "contact_sheet.png"):
                    self.assertGreater(metrics["opaque"], 0.97, filename + " must be an opaque vista/sheet")
                else:
                    self.assertLess(max(corners), 16, filename + " corners must be transparent")
                    self.assertGreater(metrics["transparent"], 0.12, filename + " needs open transparent space")
                    self.assertGreater(metrics["covered"], 0.025, filename + " shape looks empty")
        width = SCENERY_SIZE[0]
        height = SCENERY_SIZE[1]
        for filename in ("conduit_ring_a.png", "conduit_ring_b.png"):
            rows = decoded[filename]
            centre_alpha = rows[height // 2][(width // 2) * 4 + 3]
            self.assertEqual(centre_alpha, 0, filename + " must preserve a transparent flight centre")
        fork = decoded["fork_gate.png"]
        for x_fraction in (0.25, 0.75):
            x = int(width * x_fraction)
            opening_alpha = fork[height // 2][x * 4 + 3]
            self.assertEqual(opening_alpha, 0,
                             "fork_gate must keep both left and right route openings transparent")
        divider_alpha = fork[height // 2][(width // 2) * 4 + 3]
        self.assertGreater(divider_alpha, 100, "fork_gate needs a solid readable centre divider")
        cloud_metrics = alpha_metrics(decoded["upper_cloud_layer.png"], width, height)
        self.assertGreater(cloud_metrics["transparent"], 0.30,
                           "upper_cloud_layer must be a sparse transparent parallax layer")
        self.assertNotEqual(decoded["conduit_ring_a.png"], decoded["conduit_ring_b.png"],
                            "the two conduit ring variants must not be identical")

    def test_two_routes_read_differently_from_the_main_tunnel(self):
        main_a = self.png_rows("tunnel_ring_a.png", MAIN_REEF_DIR)[2]
        main_b = self.png_rows("tunnel_ring_b.png", MAIN_REEF_DIR)[2]
        conduit_a = self.png_rows("conduit_ring_a.png")[2]
        conduit_b = self.png_rows("conduit_ring_b.png")[2]
        clouds = self.png_rows("upper_cloud_layer.png")[2]

        width = height = 1024
        main_mask = tuple(tuple(a or b for a, b in zip(row_a, row_b))
                          for row_a, row_b in zip(alpha_signature(main_a, width, height),
                                                   alpha_signature(main_b, width, height)))
        conduit_mask = tuple(tuple(a or b for a, b in zip(row_a, row_b))
                             for row_a, row_b in zip(alpha_signature(conduit_a, width, height),
                                                      alpha_signature(conduit_b, width, height)))
        cloud_mask = alpha_signature(clouds, width, height)
        conduit_main_iou = iou(conduit_mask, main_mask)
        upper_main_iou = iou(cloud_mask, main_mask)
        upper_conduit_iou = iou(cloud_mask, conduit_mask)
        self.assertLess(conduit_main_iou, 0.86,
                        "storm conduit billboard silhouette is too close to the main tunnel (IoU %.3f)" % conduit_main_iou)
        self.assertLess(upper_main_iou, 0.48,
                        "upper route cloud silhouette is too close to the main tunnel (IoU %.3f)" % upper_main_iou)
        self.assertLess(upper_conduit_iou, 0.48,
                        "upper route and storm conduit silhouettes are too similar (IoU %.3f)" % upper_conduit_iou)

        main_visible = (visible_luminance(main_a, width) + visible_luminance(main_b, width)) * 0.5
        conduit_visible = (visible_luminance(conduit_a, width) + visible_luminance(conduit_b, width)) * 0.5
        cloud_visible = visible_luminance(clouds, width)
        vista_pairs = (
            ("main", mean_luminance(self.png_rows("tunnel_far.png", MAIN_REEF_DIR)[2], 1920)),
            ("storm", mean_luminance(self.png_rows("conduit_far.png")[2], width)),
            ("upper", mean_luminance(self.png_rows("upper_sky_far.png")[2], width)),
        )
        values = dict(vista_pairs)
        self.assertGreater(abs(values["storm"] - values["main"]) / max(1.0, values["main"]), 0.08,
                           "storm conduit vista brightness must differ from the main tunnel")
        self.assertGreater(abs(values["upper"] - values["main"]) / max(1.0, values["main"]), 0.08,
                           "upper atmospheric vista brightness must differ from the main tunnel")
        self.assertGreater(abs(values["upper"] - values["storm"]) / max(1.0, values["storm"]), 0.08,
                           "the two branch vistas must not share the same brightness read")
        billboard_pairs = (
            ("storm/main", abs(conduit_visible - main_visible) / max(1.0, main_visible)),
            ("upper/main", abs(cloud_visible - main_visible) / max(1.0, main_visible)),
            ("upper/storm", abs(cloud_visible - conduit_visible) / max(1.0, conduit_visible)),
        )
        for label, relative_difference in billboard_pairs:
            with self.subTest(brightness_pair=label):
                self.assertGreater(relative_difference, 0.08,
                                   label + " billboard brightness read is too similar (%.3f)" % relative_difference)


if __name__ == "__main__":
    unittest.main()
