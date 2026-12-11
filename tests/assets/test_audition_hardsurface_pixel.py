"""Acceptance test for the hardsurface_pixel Blender audition. Run from the repo root:
    timeout 1500 python3 -m unittest tests.assets.test_audition_hardsurface_pixel -v
"""
import unittest

from tests.assets.audition_check import AuditionCase


class AuditionHardsurfacePixel(AuditionCase):
    STYLE = "hardsurface_pixel"


if __name__ == "__main__":
    unittest.main()
