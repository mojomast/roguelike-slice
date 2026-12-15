"""Acceptance tests for assets/rearview/iron_lattice_enemies/."""
import unittest

from tests.assets import rearview_expansion as contracts


class IronLatticeEnemiesTests(contracts.Enemies, unittest.TestCase):
    level = "iron_lattice"


if __name__ == "__main__":
    unittest.main()
