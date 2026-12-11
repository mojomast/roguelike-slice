"""Acceptance test for assets/level1/enemies/. From the repo root:
    timeout 1500 python3 -m unittest tests.assets.test_level1_enemies -v
"""
import unittest

from tests.assets.level1_check import Level1Case


class Level1Enemies(Level1Case):
    AREA = "enemies"


if __name__ == "__main__":
    unittest.main()
