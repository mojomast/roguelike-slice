"""Acceptance tests for assets/rearview/crimson_vein_route/."""
import unittest

from tests.assets import rearview_expansion as contracts


class CrimsonVeinRouteTests(contracts.Route, unittest.TestCase):
    level = "crimson_vein"
    baseline = (75, 87, 28)


if __name__ == "__main__":
    unittest.main()
