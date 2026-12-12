# UPG-11 progress

## Done
- Added `data/upgrades/clotting_factor.tres` (Uncommon, untagged): `shield_hits: 1`,
  `speed_bonus: -1` ("tougher but slower") using only existing RuleSet keys.
- Added `data/upgrades/adrenaline.tres` (Rare, untagged): `damage_mult: 1.5`,
  `fire_rate_mult: 1.5`, `hitbox_mult: 1.4` (big offense, real cost) using only
  existing RuleSet keys.
- Added one alias line each to `data/art/level1_keys.tres` directly after the
  `card_icon_side_winder` line:
  `card_icon_clotting_factor -> mut_heavy_rounds`,
  `card_icon_adrenaline -> mut_thrill_seeker`.
- Wrote `tests/upgrades/test_blood_cards_b34.gd` with the three named contract
  tests (`test_b34_cards_load_and_validate`,
  `test_clotting_factor_uses_existing_rule_keys`,
  `test_adrenaline_uses_existing_rule_keys`).

## Test results seen
- `tools/run_tests.sh -gselect=test_blood_cards_b34.gd`: 3/3 tests, 35 asserts, pass.
- `test_autopilot_v2.gd`: 3/3 tests, 12 asserts, pass (seeds 0..7 win).
- `test_run_sim.gd`: 3/3 tests, 7 asserts, pass (seed-7 weapon draft wins).
- Full suite: see below.

## Assumptions
- No new rule keys or code; both cards are pure data.
- Negative `speed_bonus` is an existing supported pattern (int added to the speed
  cap) and works as the "slower" cost.
- Import pass generated many untracked `assets/**/*.import` files; these are not
  part of this ticket and were left uncommitted/untouched.

- Full suite `timeout 900 tools/run_tests.sh`: 146 scripts, 545 tests, 545 passing,
  13057 asserts, all pass (Godot reports 52 leaked ObjectDB instances / 7 resources
  at exit; pre-existing engine teardown noise, no test failures).

## Left
- Nothing; contract tests and full suite are green.
