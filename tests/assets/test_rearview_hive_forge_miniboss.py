"""Acceptance tests for assets/rearview/hive_forge_miniboss/."""
import unittest

from tests.assets import rearview_expansion as contracts


class HiveForgeMinibossTests(contracts.Miniboss, unittest.TestCase):
    level = "hive_forge"


if __name__ == "__main__":
    unittest.main()
