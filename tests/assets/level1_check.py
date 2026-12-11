"""Acceptance checks for assets/level1/<area>/ (stdlib only).

Runs `blender -b -P assets/level1/<area>/build.py` (20-minute timeout) with
LEVEL1_OUT pointing at a temp folder, then checks every row of the area in
assets/level1/_shared/level1_assets.py. BLENDER overrides the binary;
LEVEL1_SKIP_RENDER=1 checks the committed files instead of re-rendering.
"""
import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest

from tests.assets.audition_check import alpha_stats, edge_diff, read_png

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
L1 = os.path.join(ROOT, "assets", "level1")
sys.path.insert(0, os.path.join(L1, "_shared"))
import level1_assets  # noqa: E402

RENDER_TIMEOUT_S = 1200


def cell_frames(rows, w, frames):
    fw = w // frames
    return [b"".join(r[i * fw * 4:(i + 1) * fw * 4] for r in rows) for i in range(frames)]


class Level1Case(unittest.TestCase):
    """Subclass with AREA = "<area>"."""

    AREA = None

    @classmethod
    def setUpClass(cls):
        if cls.AREA is None:
            raise unittest.SkipTest("base class")
        cls.area_dir = os.path.join(L1, cls.AREA)
        script = os.path.join(cls.area_dir, "build.py")
        if os.environ.get("LEVEL1_SKIP_RENDER") == "1":
            cls.out = cls.area_dir
            return
        if not os.path.isfile(script):
            raise AssertionError("missing " + script)
        blender = os.environ.get("BLENDER") or shutil.which("blender")
        if not blender:
            raise AssertionError("blender not found (set BLENDER)")
        cls._tmp = tempfile.mkdtemp(prefix="level1-" + cls.AREA + "-")
        cls.out = cls._tmp
        proc = subprocess.run(
            [blender, "-b", "--factory-startup", "-noaudio", "-P", script],
            cwd=ROOT, env=dict(os.environ, LEVEL1_OUT=cls._tmp),
            capture_output=True, text=True, timeout=RENDER_TIMEOUT_S)
        log = proc.stdout[-4000:] + proc.stderr[-4000:]
        if proc.returncode != 0 or "Traceback" in proc.stdout + proc.stderr:
            raise AssertionError("build.py failed (rc=%s):\n%s" % (proc.returncode, log))

    @classmethod
    def tearDownClass(cls):
        if getattr(cls, "_tmp", None):
            shutil.rmtree(cls._tmp, ignore_errors=True)

    def _png(self, name):
        path = os.path.join(self.out, level1_assets.filename(name))
        self.assertTrue(os.path.isfile(path), "missing " + level1_assets.filename(name))
        w, h, ctype, rows = read_png(path)
        self.assertEqual(ctype, 6, name + " must be RGBA (PNG color type 6)")
        self.assertIsNotNone(rows, name + " must be 8/16-bit non-interlaced RGBA")
        return w, h, rows

    def _rows_of(self, kind):
        return [(n, s) for n, s in level1_assets.assets(self.AREA).items() if s["kind"] == kind]

    def test_area_files(self):
        for extra in level1_assets.REQUIRED_EXTRA_FILES:
            self.assertTrue(os.path.isfile(os.path.join(self.area_dir, extra)), "missing " + extra)
        with open(os.path.join(self.area_dir, "build.py"), encoding="utf-8") as f:
            src = f.read()
        for token in ("level1_assets", "neon_style", "STYLE", "BUILDERS"):
            self.assertIn(token, src, "build.py must use " + token)

    def test_sprites_and_strips(self):
        for kind in ("sprite", "strip"):
            for name, spec in self._rows_of(kind):
                with self.subTest(asset=name):
                    w, h, rows = self._png(name)
                    self.assertEqual((w, h), spec["size"], name + " size")
                    clear, solid = alpha_stats(rows, w)
                    self.assertGreater(clear, 0.05, name + " needs a transparent background")
                    self.assertGreater(solid, 0.01, name + " looks empty")
                    for corner in (rows[0][3], rows[0][-1], rows[-1][3], rows[-1][-1]):
                        self.assertLess(corner, 16, name + " corners must be transparent")
                    if kind == "strip":
                        frames = cell_frames(rows, w, spec["frames"])
                        self.assertEqual(len(set(frames)), len(frames), name + " has identical frames")
                        for i, fr in enumerate(frames):
                            self.assertTrue(any(a > 0 for a in fr[3::4]), "%s frame %d is empty" % (name, i))

    def test_backgrounds_and_beams(self):
        for kind in ("background", "beam"):
            for name, spec in self._rows_of(kind):
                with self.subTest(asset=name):
                    w, h, rows = self._png(name)
                    self.assertEqual((w, h), spec["size"], name + " size")
                    clear, solid = alpha_stats(rows, w)
                    self.assertGreater(solid, 0.01, name + " looks empty")
                    if kind == "background" and not spec.get("opaque_ok"):
                        self.assertGreater(clear, 0.10, name + " must be partly transparent")
                    self.assertLess(edge_diff(rows), 6.0, name + " must tile horizontally")

    def test_overlays(self):
        for name, spec in self._rows_of("overlay"):
            with self.subTest(asset=name):
                w, h, rows = self._png(name)
                self.assertEqual((w, h), spec["size"])
                clear, solid = alpha_stats(rows, w)
                self.assertGreater(clear, 0.30, name + " centre must be see-through")
                self.assertGreater(solid, 0.02, name + " looks empty")
                self.assertLess(rows[h // 2][(w // 2) * 4 + 3], 16, name + " centre pixel must be transparent")

    def test_fonts(self):
        for name, spec in self._rows_of("font"):
            with self.subTest(asset=name):
                w, h, rows = self._png(name)
                self.assertEqual((w, h), spec["size"])
                path = os.path.join(self.out, name + "_map.json")
                self.assertTrue(os.path.isfile(path), "missing " + name + "_map.json")
                with open(path, encoding="utf-8") as f:
                    m = json.load(f)
                for key in level1_assets.FONT_MAP_KEYS:
                    self.assertIn(key, m)
                self.assertEqual(tuple(m["cell"]), spec["cell"])
                self.assertEqual(m["chars"], spec["chars"])
                cw, ch = spec["cell"]
                self.assertEqual(m["cols"], w // cw)
                for i in range(len(spec["chars"])):
                    cx, cy = (i % m["cols"]) * cw, (i // m["cols"]) * ch
                    alphas = [rows[y][(x * 4) + 3] for y in range(cy, cy + ch) for x in range(cx, cx + cw)]
                    self.assertTrue(any(a > 128 for a in alphas), "glyph %r is empty" % spec["chars"][i])

    def test_normal_maps(self):
        for name, spec in self._rows_of("normal"):
            with self.subTest(asset=name):
                w, h, _ = self._png(name)
                self.assertEqual((w, h), spec["size"])

    def test_contact_sheet(self):
        w, h, _ = self._png("contact_sheet")
        mw, mh = level1_assets.CONTACT_SHEET["size"]
        self.assertGreaterEqual(w, mw)
        self.assertGreaterEqual(h, mh)
        self.assertLessEqual(w * h, 4096 * 4096)
