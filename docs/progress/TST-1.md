# TST-1 progress: deterministic card draftability tests

## Done

- Replaced the probabilistic seed sweeps in `test_upgrades_b11.gd`,
  `test_upgrades_b17.gd`, `test_upgrades_b23.gd` and `test_upgrades_b26.gd`.
  All four existing test function names are unchanged.
- Each `CARD_ID` is now checked directly for registry membership and a positive
  rarity weight.
- For each card, the test builds an exact three-card eligible set containing that
  card, banishes every other registry entry, and calls the production
  `UpgradeRegistry.roll_offer` once with no owned cards and `count = 3`. It asserts
  that the full three-card offer is returned and contains the target card, then
  clears the temporary banishes before checking the next card.
- Using `roll_offer` preserves its actual eligibility behaviour: empty `owned`
  keeps non-stackable cards eligible, banishes filter the forced pool, default tag
  handling is unchanged, and drawing still uses `rarity_weight()`. `UpgradeDef`
  and `UpgradeRegistry` currently define no separate requirements field.
- No seed sweep remains, and no `src/` or `data/` change is retained.

## Failure proof

- Temporarily changed `data/upgrades/hot_wire.tres` from `id = &"hot_wire"` to
  `id = &"hot_wire_removed_for_tst_1"`, removing the expected id from the pool.
- `timeout 170 tools/run_tests.sh -gselect=test_upgrades_b11.gd -gunit_test_name=test_new_cards_are_draftable`
  failed as intended: 0/1 tests passed, 10/11 assertions passed, with
  `hot_wire is registered` reported at the new registration assertion.
- Restored `id = &"hot_wire"` immediately. A scoped `git diff --exit-code` on
  `data/upgrades/hot_wire.tres` confirmed no retained data change.
- Re-ran `timeout 170 tools/run_tests.sh -gselect=test_upgrades_b11.gd` after the
  revert: 3/3 tests passed, 52 assertions.

## Verification

- `timeout 170 godot --headless --path . --import`: passed.
- `timeout 170 tools/run_tests.sh -gselect=test_upgrades_b11.gd`: 3/3 tests
  passed, 52 assertions.
- `timeout 170 tools/run_tests.sh -gselect=test_upgrades_b17.gd`: 3/3 tests
  passed, 60 assertions.
- `timeout 170 tools/run_tests.sh -gselect=test_upgrades_b23.gd`: 3/3 tests
  passed, 57 assertions.
- `timeout 170 tools/run_tests.sh -gselect=test_upgrades_b26.gd`: 3/3 tests
  passed, 54 assertions.
- `timeout 900 tools/run_tests.sh`: passed; 177 scripts, 693 tests, 693 passing,
  15,797 assertions in 137.647 seconds. The engine also reported its existing
  shutdown leak diagnostics after the successful GUT summary; the command exited
  successfully.

## Left

- None.
