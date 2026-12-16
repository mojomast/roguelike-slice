"""Acceptance tests for assets/rearview/crimson_vein_enemies/."""
import unittest

from tests.assets import rearview_expansion as contracts


class CrimsonVeinEnemiesTests(contracts.Enemies, unittest.TestCase):
    level = "crimson_vein"


if __name__ == "__main__":
    unittest.main()
