"""Neon synthwave art-direction acceptance tests for Level 1 track (TRK-NEON).

Reads the committed track PNGs without re-rendering:
    timeout 600 python3 -m unittest tests.assets.test_level1_track_neon -v
"""
import math
import os
import unittest

from tests.assets.audition_check import read_png

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
TRACK_DIR = os.path.join(ROOT, "assets", "level1", "track")

SEGMENTS = (
    "s01_neon_gate",
    "s02_neon_boulevard",
    "s03_foundry_intake",
    "s04_foundry_stacks",
    "s05_coolant_trench",
    "s06_storm_front",
    "s07_storm_eye",
    "s08_core_arena",
)

TERRAIN_SEGMENTS = (
    "s03_foundry_intake",
    "s04_foundry_stacks",
    "s05_coolant_trench",
    "s06_storm_front",
)

INDUSTRIAL_SEGMENTS = (
    "s03_foundry_intake",
    "s04_foundry_stacks",
    "s05_coolant_trench",
)

SET_PIECES = (
    "s01_neon_gate/billboard.png",
    "s02_neon_boulevard/holo_tower.png",
    "s04_foundry_stacks/vent_turret.png",
    "s04_foundry_stacks/stack_light.png",
    "s05_coolant_trench/coolant_valve.png",
    "s06_storm_front/storm_pylon.png",
)

# Thresholds from TRK-NEON contract
ALPHA_OPAQUE_MIN = 17
BROWN_HUE_MIN_DEG = 15.0
BROWN_HUE_MAX_DEG = 45.0
BROWN_MEAN_SAT_MAX = 0.25
BROWN_PX_SAT_MIN = 0.30
BROWN_PX_VAL_MIN = 0.15
BROWN_PX_VAL_MAX = 0.70
BROWN_PX_SHARE_MAX = 0.08

DARK_BASE_MEAN_VAL_MAX = 0.30

NEON_VAL_MIN = 0.80
NEON_MAGENTA_HUE = (280.0, 330.0)
NEON_CYAN_HUE = (170.0, 200.0)
NEON_EDGE_SHARE_MIN = 0.005  # 0.5%

LARGE_IMAGE_PIXELS = 200_000
LARGE_IMAGE_STRIDE = 4


def _all_track_pngs():
    files = []
    for seg in SEGMENTS:
        for layer in ("sky", "far", "mid", "near"):
            files.append(f"{seg}/{layer}.png")
    for seg in TERRAIN_SEGMENTS:
        files.append(f"{seg}/terrain.png")
    files.extend(SET_PIECES)
    return tuple(files)


def _hsv_metrics(path):
    """Return HSV statistics over sampled pixels of an RGBA8 PNG."""
    w, h, ctype, rows = read_png(path)
    if ctype != 6 or rows is None:
        raise AssertionError(f"{path} must be non-interlaced 8-bit RGBA")
    step = LARGE_IMAGE_STRIDE if (w * h) > LARGE_IMAGE_PIXELS else 1

    total_px = 0
    opaque_px = 0
    sum_val = 0.0
    sum_sat = 0.0
    sum_sin = 0.0
    sum_cos = 0.0
    brown_px = 0
    neon_px = 0

    inv255 = 1.0 / 255.0
    deg_to_rad = math.pi / 180.0
    mag_lo, mag_hi = NEON_MAGENTA_HUE
    cya_lo, cya_hi = NEON_CYAN_HUE

    for y in range(0, h, step):
        row = rows[y]
        for x in range(0, w, step):
            total_px += 1
            off = x * 4
            if row[off + 3] < ALPHA_OPAQUE_MIN:
                continue
            opaque_px += 1
            r = row[off]
            g = row[off + 1]
            b = row[off + 2]
            mx = r if r >= g and r >= b else (g if g >= b else b)
            mn = r if r <= g and r <= b else (g if g <= b else b)
            v = mx * inv255
            df = mx - mn
            s = (df / mx) if mx > 0 else 0.0
            if df == 0:
                hd = 0.0
            elif mx == r:
                hd = (60.0 * ((g - b) / df)) % 360.0
            elif mx == g:
                hd = (60.0 * ((b - r) / df) + 120.0) % 360.0
            else:
                hd = (60.0 * ((r - g) / df) + 240.0) % 360.0

            sum_val += v
            sum_sat += s
            rad = hd * deg_to_rad
            sum_sin += math.sin(rad)
            sum_cos += math.cos(rad)

            if (
                BROWN_HUE_MIN_DEG <= hd <= BROWN_HUE_MAX_DEG
                and s > BROWN_PX_SAT_MIN
                and BROWN_PX_VAL_MIN <= v <= BROWN_PX_VAL_MAX
            ):
                brown_px += 1

            if v > NEON_VAL_MIN and (
                (mag_lo <= hd <= mag_hi) or (cya_lo <= hd <= cya_hi)
            ):
                neon_px += 1

    if opaque_px == 0:
        raise AssertionError(f"{path} has no opaque pixels")

    mean_hue = math.degrees(math.atan2(sum_sin / opaque_px, sum_cos / opaque_px)) % 360.0
    mean_sat = sum_sat / opaque_px
    mean_val = sum_val / opaque_px
    brown_share = brown_px / opaque_px
    neon_share_all = neon_px / max(1, total_px)
    neon_share_opaque = neon_px / opaque_px
    return {
        "mean_hue": mean_hue,
        "mean_sat": mean_sat,
        "mean_val": mean_val,
        "brown_share": brown_share,
        "neon_share_all": neon_share_all,
        "neon_share_opaque": neon_share_opaque,
    }


class Level1TrackNeonTests(unittest.TestCase):
    """Validates TRK-NEON synthwave palette, dark bases, and neon edge glow."""

    @classmethod
    def setUpClass(cls):
        cls.stats = {}
        for rel in _all_track_pngs():
            path = os.path.join(TRACK_DIR, rel)
            if not os.path.isfile(path):
                raise AssertionError("missing track PNG: " + rel)
            cls.stats[rel] = _hsv_metrics(path)

    def test_no_brown_fills(self):
        """Every track PNG must avoid brown/tan/rust fills and fog."""
        for rel, st in self.stats.items():
            with self.subTest(asset=rel):
                is_brown_mean = (
                    BROWN_HUE_MIN_DEG <= st["mean_hue"] <= BROWN_HUE_MAX_DEG
                    and st["mean_sat"] > BROWN_MEAN_SAT_MAX
                )
                self.assertFalse(
                    is_brown_mean,
                    f"{rel} mean hue {st['mean_hue']:.1f} deg with sat {st['mean_sat']:.2f} reads brown",
                )
                self.assertLess(
                    st["brown_share"],
                    BROWN_PX_SHARE_MAX,
                    f"{rel} has {st['brown_share'] * 100:.2f}% brown pixels (must be < 8%)",
                )

    def test_dark_bases(self):
        """All sky and terrain PNGs must have dark bases (mean value < 0.3)."""
        targets = [f"{seg}/sky.png" for seg in SEGMENTS] + [
            f"{seg}/terrain.png" for seg in TERRAIN_SEGMENTS
        ]
        for rel in targets:
            with self.subTest(asset=rel):
                mv = self.stats[rel]["mean_val"]
                self.assertLess(
                    mv,
                    DARK_BASE_MEAN_VAL_MAX,
                    f"{rel} mean value {mv:.3f} must be < {DARK_BASE_MEAN_VAL_MAX}",
                )

    def test_neon_edges(self):
        """Each strip/terrain chunk for s03-s05 must have >= 0.5% bright magenta/cyan pixels."""
        for seg in INDUSTRIAL_SEGMENTS:
            for layer in ("far", "mid", "near", "terrain"):
                rel = f"{seg}/{layer}.png"
                with self.subTest(asset=rel):
                    share = self.stats[rel]["neon_share_all"]
                    self.assertGreaterEqual(
                        share,
                        NEON_EDGE_SHARE_MIN,
                        f"{rel} bright magenta/cyan share {share * 100:.2f}% is below 0.5%",
                    )


if __name__ == "__main__":
    unittest.main()
