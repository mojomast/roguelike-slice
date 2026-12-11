"""Acceptance test for the biomech Blender audition. Run from the repo root:
    timeout 1500 python3 -m unittest tests.assets.test_audition_biomech -v
"""
import unittest

from tests.assets.audition_check import AuditionCase


class AuditionBiomech(AuditionCase):
    STYLE = "biomech"


if __name__ == "__main__":
    unittest.main()
