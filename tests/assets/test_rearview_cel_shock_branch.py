"""Acceptance tests for assets/rearview/cel_shock_branch/."""
import unittest

from tests.assets import rearview_expansion as contracts


class CelShockBranchTests(contracts.Branch, unittest.TestCase):
    level = "cel_shock"


if __name__ == "__main__":
    unittest.main()
