"""Acceptance tests for assets/rearview/cel_shock_miniboss/."""
import unittest

from tests.assets import rearview_expansion as contracts


class CelShockMinibossTests(contracts.Miniboss, unittest.TestCase):
    level = "cel_shock"


if __name__ == "__main__":
    unittest.main()
