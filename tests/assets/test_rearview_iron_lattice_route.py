"""Acceptance tests for assets/rearview/iron_lattice_route/."""
import unittest

from tests.assets import rearview_expansion as contracts


class IronLatticeRouteTests(contracts.Route, unittest.TestCase):
    level = "iron_lattice"
    baseline = (79, 81, 71)


if __name__ == "__main__":
    unittest.main()
