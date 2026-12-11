"""Acceptance test for assets/level1/fx/. From the repo root:
    timeout 1500 python3 -m unittest tests.assets.test_level1_fx -v
"""
import unittest

from tests.assets.level1_check import Level1Case


class Level1Fx(Level1Case):
    AREA = "fx"


if __name__ == "__main__":
    unittest.main()
