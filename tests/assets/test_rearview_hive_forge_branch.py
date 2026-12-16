"""Acceptance tests for assets/rearview/hive_forge_branch/."""
import unittest

from tests.assets import rearview_expansion as contracts


class HiveForgeBranchTests(contracts.Branch, unittest.TestCase):
    level = "hive_forge"


if __name__ == "__main__":
    unittest.main()
