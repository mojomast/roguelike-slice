"""Acceptance tests for assets/rearview/hive_forge_route/."""
import unittest

from tests.assets import rearview_expansion as contracts


class HiveForgeRouteTests(contracts.Route, unittest.TestCase):
    level = "hive_forge"
    baseline = (157, 145, 116)


if __name__ == "__main__":
    unittest.main()
