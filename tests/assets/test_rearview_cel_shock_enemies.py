"""Acceptance tests for assets/rearview/cel_shock_enemies/."""
import unittest

from tests.assets import rearview_expansion as contracts


class CelShockEnemiesTests(contracts.Enemies, unittest.TestCase):
    level = "cel_shock"


if __name__ == "__main__":
    unittest.main()
