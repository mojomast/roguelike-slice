"""Acceptance tests for assets/rearview/crimson_vein_branch/."""
import unittest

from tests.assets import rearview_expansion as contracts


class CrimsonVeinBranchTests(contracts.Branch, unittest.TestCase):
    level = "crimson_vein"


if __name__ == "__main__":
    unittest.main()
