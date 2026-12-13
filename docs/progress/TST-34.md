# TST-34 - upgrade data lint

## Done
- Added `tests/data/test_upgrade_data_lint.gd` (+ `.uid`) with exactly:
  - `test_every_upgrade_def_loads_with_a_unique_id`
  - `test_every_upgrade_has_text_and_a_valid_rarity`
  - `test_every_modifier_def_loads`
- Read-only lint over `data/upgrades/*.tres` (110 files) and
  `data/modifiers/*.tres` (41 files). No data or existing files were edited.
- `KNOWN_ISSUES` is declared and empty; a failing shipped file would be listed
  here instead of editing data.

## Results
- Targeted run (`-gselect=test_upgrade_data_lint.gd`): 3/3 passing, 1307 asserts,
  0 failures.
- Whole suite (`timeout 900 tools/run_tests.sh`): 402 scripts, 1707 tests,
  1704 passing, 3 risky/pending (the pre-existing Neon Storm GPU tests that call
  `pending("RenderingDevice is not available")`), 88008 asserts, 0 failures.
- The suite also reports Godot shutdown warnings (94 leaked ObjectDB instances,
  8 resources in use); they are not assertion failures and are unrelated to this
  test file, which only loads resources.

## KNOWN_ISSUES
- Empty: every shipped upgrade and modifier passes the contract.

## Left
- Nothing. Wiring into CI is not needed: `tools/run_tests.sh` picks up
  `tests/data/test_*.gd` automatically.

## Assumptions
- Upgrade files are listed from `res://data/upgrades` with `DirAccess` and loaded
  individually (rather than `ResourceDirectory.load_all`, which silently skips
  unloadable files) so a failed load is reported by name.
- The definition classes are `UpgradeDef` and `ModifierDef`, the same classes the
  existing upgrade and content-data tests use.
- Rarity validity means membership in `UpgradeDef.Rarity.values()`.
- `UpgradeDef` has no `cost` or `weight` field today, so the non-negative check
  is a no-op; it inspects `get_property_list()` and will cover those fields if a
  later ticket adds them.
- Modifier ids are also checked for uniqueness (beyond the ticket text) because
  they are looked up by id at runtime.
