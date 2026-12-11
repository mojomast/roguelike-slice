"""Acceptance checks for assets/auditions/<style>/ (stdlib only).

Runs `blender -b -P assets/auditions/<style>/build.py` (20-minute timeout) into
a temp folder via AUDITION_OUT, then checks every file from the shared asset
list: exists, PNG RGBA, exact size, transparency rules, tileable backgrounds.
Set BLENDER to the Blender binary if it is not on PATH. Set
AUDITION_SKIP_RENDER=1 to check the committed PNGs without re-rendering.
"""
import os
import shutil
import struct
import subprocess
import sys
import tempfile
import unittest
import zlib

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
AUD = os.path.join(ROOT, "assets", "auditions")
sys.path.insert(0, os.path.join(AUD, "_shared"))
import asset_list  # noqa: E402

RENDER_TIMEOUT_S = 1200


def read_png(path):
    """Return (width, height, color_type, rows) with rows as RGBA bytes."""
    with open(path, "rb") as f:
        data = f.read()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError("not a PNG: " + path)
    pos, idat, w = 8, [], None
    while pos < len(data):
        (n,) = struct.unpack(">I", data[pos:pos + 4])
        typ = data[pos + 4:pos + 8]
        body = data[pos + 8:pos + 8 + n]
        pos += 12 + n
        if typ == b"IHDR":
            w, h, depth, ctype, _, _, interlace = struct.unpack(">IIBBBBB", body)
        elif typ == b"IDAT":
            idat.append(body)
        elif typ == b"IEND":
            break
    if w is None:
        raise ValueError("no IHDR: " + path)
    if ctype != 6 or depth not in (8, 16) or interlace != 0:
        return w, h, ctype, None
    bpp = 4 * depth // 8
    stride = w * bpp
    raw = zlib.decompress(b"".join(idat))
    rows, prev = [], bytearray(stride)
    i = 0
    for _ in range(h):
        ft = raw[i]
        line = bytearray(raw[i + 1:i + 1 + stride])
        i += 1 + stride
        if ft == 1:
            for x in range(bpp, stride):
                line[x] = (line[x] + line[x - bpp]) & 255
        elif ft == 2:
            for x in range(stride):
                line[x] = (line[x] + prev[x]) & 255
        elif ft == 3:
            for x in range(stride):
                left = line[x - bpp] if x >= bpp else 0
                line[x] = (line[x] + ((left + prev[x]) >> 1)) & 255
        elif ft == 4:
            for x in range(stride):
                a = line[x - bpp] if x >= bpp else 0
                b = prev[x]
                c = prev[x - bpp] if x >= bpp else 0
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                pr = a if (pa <= pb and pa <= pc) else (b if pb <= pc else c)
                line[x] = (line[x] + pr) & 255
        if depth == 16:  # keep the high byte of each sample
            rows.append(bytes(line[0::2]))
        else:
            rows.append(bytes(line))
        prev = line
    return w, h, ctype, rows


def alpha_stats(rows, w):
    total = transparent = opaque = 0
    for r in rows:
        for a in r[3::4]:
            total += 1
            if a == 0:
                transparent += 1
            elif a >= 250:
                opaque += 1
    return transparent / total, opaque / total


def edge_diff(rows):
    """Mean absolute RGBA difference between first and last pixel columns."""
    s = n = 0
    for r in rows:
        for c in range(4):
            s += abs(r[c] - r[len(r) - 4 + c])
            n += 1
    return s / n


class AuditionCase(unittest.TestCase):
    """Subclass with STYLE = "<style>"."""

    STYLE = None
    out = None

    @classmethod
    def setUpClass(cls):
        if cls.STYLE is None:
            raise unittest.SkipTest("base class")
        cls.style_dir = os.path.join(AUD, cls.STYLE)
        script = os.path.join(cls.style_dir, "build.py")
        if os.environ.get("AUDITION_SKIP_RENDER") == "1":
            cls.out = cls.style_dir
            return
        if not os.path.isfile(script):
            raise AssertionError("missing " + script)
        blender = os.environ.get("BLENDER") or shutil.which("blender")
        if not blender:
            raise AssertionError("blender not found (set BLENDER)")
        cls._tmp = tempfile.mkdtemp(prefix="audition-" + cls.STYLE + "-")
        cls.out = cls._tmp
        env = dict(os.environ, AUDITION_OUT=cls._tmp)
        proc = subprocess.run(
            [blender, "-b", "--factory-startup", "-noaudio", "-P", script],
            cwd=ROOT, env=env, capture_output=True, text=True,
            timeout=RENDER_TIMEOUT_S)
        cls.log = proc.stdout[-4000:] + proc.stderr[-4000:]
        if proc.returncode != 0 or "Traceback" in proc.stdout + proc.stderr:
            raise AssertionError("build.py failed (rc=%s):\n%s" % (proc.returncode, cls.log))

    @classmethod
    def tearDownClass(cls):
        tmp = getattr(cls, "_tmp", None)
        if tmp:
            shutil.rmtree(tmp, ignore_errors=True)

    def _png(self, name):
        path = os.path.join(self.out, asset_list.filename(name))
        self.assertTrue(os.path.isfile(path), "missing " + asset_list.filename(name))
        w, h, ctype, rows = read_png(path)
        self.assertEqual(ctype, 6, name + " must be RGBA (PNG color type 6)")
        self.assertIsNotNone(rows, name + " must be 8/16-bit non-interlaced RGBA")
        return w, h, rows

    def test_style_files(self):
        for extra in asset_list.REQUIRED_EXTRA_FILES:
            p = os.path.join(self.style_dir, extra)
            self.assertTrue(os.path.isfile(p), "missing " + extra)
        with open(os.path.join(self.style_dir, "build.py"), encoding="utf-8") as f:
            src = f.read()
        self.assertIn("asset_list", src, "build.py must use the shared asset list")
        self.assertIn("STYLE", src, "build.py must have a STYLE config block")
        self.assertIn("BUILDERS", src, "build.py must register builders in BUILDERS")

    def test_sprites(self):
        for name, spec in asset_list.ASSETS.items():
            if spec["kind"] not in ("sprite", "strip"):
                continue
            with self.subTest(asset=name):
                w, h, rows = self._png(name)
                self.assertEqual((w, h), spec["size"], name + " size")
                clear, solid = alpha_stats(rows, w)
                self.assertGreater(clear, 0.05, name + " needs a transparent background")
                self.assertGreater(solid, 0.02, name + " looks empty")
                for corner in (rows[0][3], rows[0][-1], rows[-1][3], rows[-1][-1]):
                    self.assertLess(corner, 16, name + " corners must be transparent")

    def test_thruster_frames_differ(self):
        spec = asset_list.ASSETS["player_ship_thruster"]
        w, h, rows = self._png("player_ship_thruster")
        fw = w // spec["frames"]
        frames = [b"".join(r[i * fw * 4:(i + 1) * fw * 4] for r in rows)
                  for i in range(spec["frames"])]
        self.assertGreater(len(set(frames)), 1, "thruster frames are all identical")
        for f in frames:
            self.assertTrue(any(a > 0 for a in f[3::4]), "a thruster frame is empty")

    def test_backgrounds(self):
        for name in asset_list.BACKGROUND_ORDER:
            with self.subTest(asset=name):
                w, h, rows = self._png(name)
                self.assertEqual((w, h), asset_list.size(name), name + " size")
                clear, solid = alpha_stats(rows, w)
                self.assertGreater(solid, 0.01, name + " looks empty")
                if name != "bg_layer_far":
                    self.assertGreater(clear, 0.10, name + " must be partly transparent to show layers behind")
                self.assertLess(edge_diff(rows), 6.0, name + " must tile horizontally (edge columns differ)")

    def test_contact_sheet(self):
        w, h, rows = self._png("contact_sheet")
        mw, mh = asset_list.size("contact_sheet")
        self.assertGreaterEqual(w, mw)
        self.assertGreaterEqual(h, mh)
        self.assertLessEqual(w * h, 4096 * 4096)

    def test_optional_normal_map(self):
        for name in asset_list.OPTIONAL:
            path = os.path.join(self.out, asset_list.filename(name))
            if os.path.isfile(path):
                with self.subTest(asset=name):
                    w, h, _ = self._png(name)
                    self.assertEqual((w, h), asset_list.size(name))
