"""Acceptance test for assets/level1/backgrounds/. From the repo root:
    timeout 1500 python3 -m unittest tests.assets.test_level1_backgrounds -v
"""
import unittest

from tests.assets.level1_check import Level1Case


class Level1Backgrounds(Level1Case):
    AREA = "backgrounds"


if __name__ == "__main__":
    unittest.main()
