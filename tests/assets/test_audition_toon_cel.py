"""Acceptance test for the toon_cel Blender audition. Run from the repo root:
    timeout 1500 python3 -m unittest tests.assets.test_audition_toon_cel -v
"""
import unittest

from tests.assets.audition_check import AuditionCase


class AuditionToonCel(AuditionCase):
    STYLE = "toon_cel"


if __name__ == "__main__":
    unittest.main()
