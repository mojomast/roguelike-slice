"""Acceptance test for assets/level1/ui_cards/. From the repo root:
    timeout 1500 python3 -m unittest tests.assets.test_level1_ui_cards -v
"""
import unittest

from tests.assets.level1_check import Level1Case


class Level1UiCards(Level1Case):
    AREA = "ui_cards"


if __name__ == "__main__":
    unittest.main()
