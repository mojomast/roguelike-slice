"""Acceptance test for the neon_synthwave Blender audition. Run from the repo root:
    timeout 1500 python3 -m unittest tests.assets.test_audition_neon_synthwave -v
"""
import unittest

from tests.assets.audition_check import AuditionCase


class AuditionNeonSynthwave(AuditionCase):
    STYLE = "neon_synthwave"


if __name__ == "__main__":
    unittest.main()
