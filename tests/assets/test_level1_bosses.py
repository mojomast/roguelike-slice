"""Acceptance test for assets/level1/bosses/. From the repo root:
    timeout 1500 python3 -m unittest tests.assets.test_level1_bosses -v
"""
import unittest

from tests.assets.level1_check import Level1Case


class Level1Bosses(Level1Case):
    AREA = "bosses"


if __name__ == "__main__":
    unittest.main()
