"""Acceptance tests for assets/rearview/crimson_vein_miniboss/."""
import unittest

from tests.assets import rearview_expansion as contracts


class CrimsonVeinMinibossTests(contracts.Miniboss, unittest.TestCase):
    level = "crimson_vein"


if __name__ == "__main__":
    unittest.main()
