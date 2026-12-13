# TST-12: modifier and upgrade smoke runs

## Done

- Added `tests/sim/test_modifier_upgrade_smoke.gd` and its Godot-generated
  `.uid` file.
- `test_every_modifier_survives_a_short_autopilot_run` loads every shipped
  `ModifierDef` (11 cases), creates the run through `RunFlowHelpers.create_run`
  with default `RunOptions`, rolls the seeded route modifiers with
  `ModifierDef.assign_to_map`, applies the target modifier through
  `RunController.rules_with_modifier`, and fixed-steps level 1 on seed 0 for
  20 seconds (1200 ticks) with the same headless `Autopilot`/`GameWorld` style
  used by the run simulations.
- `test_every_upgrade_can_be_applied_and_a_short_run_completes` loads every
  shipped upgrade through `UpgradeRegistry` (78 cases), applies it through
  `RunFlowHelpers.apply_upgrade_choice`, carries over any gained extra lives
  the same way `RunController` does, and runs the same fixed 1200-tick level 1
  slice on seed 0.
- Each case checks that an enemy appeared in the horizon and that lives, score,
  player `Health.hp` and shield hp are neither NaN nor negative. Failures are
  collected per content id so one bad card or modifier would name every failing
  case in one run.
- No production code or data was changed.

## Test results

- Focused file: `timeout 600 tools/run_tests.sh -gselect=test_modifier_upgrade_smoke.gd`
  - 1 script, 2/2 tests passing, 4 asserts.
  - GUT-reported runtime: **37.232 s**, under the 60 s file budget.
  - The first invocation also performed the cold project import; the shell wall
    time for that invocation was 104.727 s, dominated by import/startup rather
    than the test file.
- Whole suite: `timeout 900 tools/run_tests.sh`
  - 264 scripts, 1080 tests, **1079 passing**, 1 risky/pending, 40534 asserts.
  - The pending test is the environment-dependent GPU test
    `tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu`
    (`RenderingDevice is not available`); there were no failures and the command
    exited 0.
  - GUT-reported suite runtime: 278.909 s; shell wall time including the cold
    import was 349.272 s.
  - In the whole-suite JUnit output, this file's suite time was 46.749 s
    (modifier test 5.182 s, upgrade test 41.568 s), still under the 60 s file
    budget.
- Godot printed exit-time ObjectDB/resource leak warnings after the suite, as
  it does for this project; no test failure was associated with them.

## Excluded cases

- None. All 11 modifiers and all 78 upgrades completed the smoke slice without
  a failing value check.

## Assumptions / notes

- A single seed-0 route map cannot contain every shipped modifier, so the test
  still performs the real seeded `ModifierDef.assign_to_map` run-start step but
  applies the target modifier with `RunController.rules_with_modifier`, which is
  the same rule-copy helper `RunController` uses when a modified route is
  chosen. It does not patch rule fields directly.
- Upgrades are applied through `RunFlowHelpers.apply_upgrade_choice` rather than
  by appending to `RunState.upgrades` directly.
- "hp" is checked as both the player entity's `Health.hp` and the consumable
  `PlayerController.shield_hp`; ordinary player deaths are handled by the
  controller rather than by lowering `Health.hp`.
- Typing segments are pinned off only inside this test file and restored after
  each test. This keeps the smoke slice in the shooter systems being guarded
  and independent of the local settings file.
- The level 1 slice uses `data/levels/level_1.tres`, including its stage and
  track. Twenty seconds is the fixed cap; it covers the early authored waves
  without entering the mid-boss or running a full level.
- The test runs generated untracked `*.import` and unrelated `.uid` side files
  during Godot's import pass. They were removed afterwards; the working tree
  contains only this ticket's assigned files.

## Left

- Nothing outstanding for TST-12.
