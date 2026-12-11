"""Acceptance test for assets/level1/pickups/. From the repo root:
    timeout 1500 python3 -m unittest tests.assets.test_level1_pickups -v
"""
import unittest

from tests.assets.level1_check import Level1Case


class Level1Pickups(Level1Case):
    AREA = "pickups"


if __name__ == "__main__":
    unittest.main()
