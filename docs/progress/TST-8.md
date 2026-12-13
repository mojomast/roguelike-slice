# TST-8: boss data lint

## Done

Added `tests/bosses/test_boss_data_lint.gd` (plus its Godot-generated `.uid`).
It loads every `data/bosses/*.tres` through `ResourceDirectory.load_all` and
runs the four named tests:

- `test_every_boss_has_positive_hp_and_phases`: every boss loads as a
  `BossDef`, names a non-empty id, has `hp > 0`, and declares at least one
  phase.
- `test_boss_phase_patterns_exist`: every phase is present, every declared
  phase pattern is non-null, names an id, names a bullet, and its external
  resource path exists.
- `test_boss_phase_thresholds_are_ordered`: every phase's `starts_below` is in
  `(0, 1]`, the derived HP boundary lies inside `(0, hp]`, phase 0 starts at
  1.0, and each later phase is strictly below the previous one.
- `test_boss_keys_are_nonempty_and_documented`: `sprite_key` and
  `core_sprite_key` are non-empty and each key text appears in
  `docs/ASSET_CONTRACT.md`.

No production code, data, art or existing tests were changed.

## Test results

- Targeted: `timeout 600 tools/run_tests.sh -gselect=test_boss_data_lint.gd`
  - 1 script, 4 tests, 4 passing, 0 failing, 671 asserts.
- Whole suite: `timeout 900 tools/run_tests.sh`
  - 262 scripts, 1067 tests, 1066 passing, 1 pending/risky, 0 failing,
    40383 asserts.
  - The single pending test is the pre-existing
    `tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu`
    (RenderingDevice is not available headless); the run reported "All tests
    passed" / exit 0.

## Assumptions / excluded assertions

- The current data has one phase with an empty `patterns` list:
  `clot_colossus.tres` -> phase "Globs". That boss fires through its
  destructible clot sacs, which carry their own patterns, so an empty phase
  pattern list is legitimate. I therefore did not add a "every phase declares
  at least one pattern" assertion; the test instead validates every pattern a
  phase does declare (present, id, bullet, resource path loadable). This is
  documented in the test header.
- `starts_below` is a normalized HP fraction in `BossPhaseDef`, so "inside the
  HP range" is checked both as `(0, 1]` and as `starts_below * hp` in
  `(0, hp]`.
- Sprite keys are checked as substrings of the contract text, matching the
  ticket wording ("each appears in docs/ASSET_CONTRACT.md text"); the stricter
  backtick-prefixed check already lives in `tests/skins/test_asset_contract.gd`.

## Left

Nothing outstanding for TST-8.
