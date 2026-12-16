"""Acceptance tests for assets/rearview/iron_lattice_miniboss/."""
import unittest

from tests.assets import rearview_expansion as contracts


class IronLatticeMinibossTests(contracts.Miniboss, unittest.TestCase):
    level = "iron_lattice"


if __name__ == "__main__":
    unittest.main()
