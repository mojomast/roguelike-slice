"""Acceptance test for the lowpoly_flat Blender audition. Run from the repo root:
    timeout 1500 python3 -m unittest tests.assets.test_audition_lowpoly_flat -v
"""
import unittest

from tests.assets.audition_check import AuditionCase


class AuditionLowpolyFlat(AuditionCase):
    STYLE = "lowpoly_flat"


if __name__ == "__main__":
    unittest.main()
