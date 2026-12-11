"""Acceptance test for assets/level1/projectiles/. From the repo root:
    timeout 1500 python3 -m unittest tests.assets.test_level1_projectiles -v
"""
import unittest

from tests.assets.level1_check import Level1Case


class Level1Projectiles(Level1Case):
    AREA = "projectiles"


if __name__ == "__main__":
    unittest.main()
