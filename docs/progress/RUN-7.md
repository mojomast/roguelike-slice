# RUN-7: Glass Cannon and Overtime sector modifiers

## Done

- Added two data-only sector modifiers under `data/modifiers/`, using only
  existing `RuleSet.DEFAULTS` keys (no new keys, no code changes):
  - `glass_cannon.tres`: `damage_mult` 1.25 (harder hits), `hitbox_mult` 1.15
    (bigger player hitbox = weaker defence), `score_mult` 1.25.
  - `overtime.tres`: `rank_rate` 1.15 (faster rank growth), `score_mult` 1.3.
- Added `tests/run/test_modifiers_b35.gd` with exactly the contract test names:
  - `test_b35_modifiers_load_and_validate`
  - `test_glass_cannon_uses_existing_rule_keys`
  - `test_overtime_uses_existing_rule_keys`
- Godot generated `tests/run/test_modifiers_b35.gd.uid` (kept in the diff).

## Test results

- `tests/player/test_autopilot_v2.gd`: 3/3 tests passed (seeds 0..7 all win).
- `tests/sim/test_run_sim.gd`: 3/3 tests passed (seed-7 weapon draft wins).
- `test_modifiers_b35.gd` + `test_sector_modifiers.gd` + `test_blood_modifiers.gd`:
  9/9 tests passed (549 asserts).
- Full suite `timeout 900 tools/run_tests.sh`: 149 scripts, 554 tests, 554 passing,
  13272 asserts, 0 failures (82.2s).

## Left / assumptions

- Nothing left for RUN-7.
- `hitbox_mult > 1.0` is interpreted as "weaker defence" (a larger player hitbox).
- Numbers are moderate and both modifiers use existing multiply keys only.
- Import-generated untracked `assets/**/*.import` files were removed after the
  test run so the working tree only carries the RUN-7 deliverables.
