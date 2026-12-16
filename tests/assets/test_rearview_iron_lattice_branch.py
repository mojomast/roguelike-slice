"""Acceptance tests for assets/rearview/iron_lattice_branch/."""
import unittest

from tests.assets import rearview_expansion as contracts


class IronLatticeBranchTests(contracts.Branch, unittest.TestCase):
    level = "iron_lattice"


if __name__ == "__main__":
    unittest.main()
