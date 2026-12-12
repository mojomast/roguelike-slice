# BAL-L3: blood-level autopilot balance guard

## Done

- Added `tests/sim/test_level3_autopilot.gd`, a test-only guard that plays
  `data/levels/level_3.tres` (its `stage_3` + `level_3_track`) alone, at base
  rank with no draft, using the existing fixed-step `GameWorld` + `Autopilot`
  headless pattern from `tests/helpers/run_sim.gd`.
- Seeds 0..7 are run once and cached for the two balance assertions.
- Boss defeats are read from `EventBus.boss_defeated`, so a warp-out does not
  count as a kill.
- No production, data, asset or existing-test files were changed.

## Named tests

- `test_level3_seeds_0_to_7_survive_the_blood_stage` — every seed finishes
  the sector with `outcome == true` and `lives > 0`.
- `test_level3_mid_boss_and_boss_are_defeated` — every seed logs both
  `"Clot Colossus"` and `"Heart of the Vein"` on `boss_defeated`.
- `test_level3_sim_runs_under_time_budget` — one fresh seed-0 run is timed
  with `Time.get_ticks_msec()` and must stay under `RUN_TIME_BUDGET_MS`
  (20 s; engine startup excluded).

## Results seen

- Targeted: `timeout 600 tools/run_tests.sh -gselect=test_level3_autopilot.gd`
  -> 3/3 tests, 4 asserts, 51.43 s wall (nine runs total: eight cached seeds
  plus one timed rerun).
- Whole suite: `timeout 900 tools/run_tests.sh` -> 149 scripts, 554/554 tests,
  13,228 asserts, 148.5 s.
- Per-seed outcome (lives / deaths / kills): 0: 2/1/87, 1: 2/1/89,
  2: 3/0/77, 3: 2/1/92, 4: 2/1/93, 5: 2/1/96, 6: 2/1/75, 7: 2/1/97.
  Both bosses were defeated on every seed; no seed failed or timed out.

## Assumptions

- "Survives the stage" means the sector completes without a game over; at
  most one death per seed is accepted as long as lives remain.
- "Level 3 alone" starts at base rank with a fresh run (three lives, no
  upgrades), matching how one sector is simulated elsewhere.
- The 180 s tick cap covers the track's ~95 s boss arrival plus the world's
  75 s boss time limit, but runs finish well before it.

## Left / notes

- Nothing left. The `.import` files created by Godot's import pass for
  pre-existing assets were left untracked and untouched; only the three
  assigned files are part of this ticket.
