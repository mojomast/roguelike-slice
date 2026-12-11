"""Acceptance test for assets/level1/ui_hud/. From the repo root:
    timeout 1500 python3 -m unittest tests.assets.test_level1_ui_hud -v
"""
import unittest

from tests.assets.level1_check import Level1Case


class Level1UiHud(Level1Case):
    AREA = "ui_hud"


if __name__ == "__main__":
    unittest.main()
