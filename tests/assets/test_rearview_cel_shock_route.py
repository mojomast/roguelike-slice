"""Acceptance tests for assets/rearview/cel_shock_route/."""
import unittest

from tests.assets import rearview_expansion as contracts


class CelShockRouteTests(contracts.Route, unittest.TestCase):
    level = "cel_shock"
    baseline = (132, 94, 68)


if __name__ == "__main__":
    unittest.main()
