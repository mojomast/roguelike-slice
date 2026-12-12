# HOOK-2A: hook mine and sniper enemies into stages (data only)

## Done

- **stage_1 (`Neon Reef`, duration 46 s).** Appended three mine waves and one
  sniper pair after t = 28 s; no existing sub-resource was edited, only two
  `ext_resource` lines and four new `sub_resource` blocks were added:
  - `30.5 s`: 3 mines, 0.7 s interval, y = 0.35.
  - `34.0 s`: 3 mines, 0.7 s interval, y = 0.65.
  - `37.5 s`: 2 snipers, 1.2 s interval, y = 0.25, `mirrorable = false`.
  - `44.0 s`: 2 mines, 0.7 s interval, y = 0.5.
  - All wave times are below `duration = 46.0`; the boss is unchanged
    (`core_warden`, same `boss` reference).
- **stage_2 (`Iron Lattice`, duration 48 s).** Appended four mixed waves
  (2 mine, 2 sniper) among the walker/hatch/carrier waves:
  - `18.0 s`: 3 mines, y = 0.65.
  - `23.5 s`: 2 snipers, y = 0.30, `mirrorable = false`.
  - `26.5 s`: 3 mines, y = 0.55.
  - `37.0 s`: 2 snipers, y = 0.65, `mirrorable = false`.
  - Every wave is at least 2 s from either carrier wave (15.5 s and 33.0 s),
    both carrier waves remain, all times are below `duration = 48.0`, and the
    Core Warden boss reference is untouched.
- **Tests.** Added `tests/levels/test_stage_new_enemies.gd` with exactly the
  three named tests:
  - `test_stage_1_uses_mine_and_sniper_late`
  - `test_stage_2_uses_sniper_and_mine`
  - `test_new_waves_are_inside_stage_duration`
  Godot generated `tests/levels/test_stage_new_enemies.gd.uid`; it is kept.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_stage_new_enemies.gd`
  - 1 script, 3 tests, 3 passing, 3433 asserts.
- `timeout 700 tools/run_tests.sh -gselect=test_autopilot_v2.gd`
  - 3 tests passing (seeds 0..7 full runs + determinism), 12 asserts.
- `timeout 900 tools/run_tests.sh`
  - 93 scripts, 355 tests, 355 passing, 7840 asserts, ~190 s.
  - Run after the final data tweak; all whole-run sims (seeds 0..7, three
    sectors each) stayed green.

## Assumptions / notes

- **New waves are appended to the `waves` array, not re-sorted in the file.**
  `StageDirector.build_schedule` sorts by spawn time, so the authored file
  order is irrelevant to play. The duration test therefore validates the
  built schedule (sorted, non-negative, every new mine/sniper entry before
  `stage.duration`) across seeds 0/1/3/7 and ranks 0/1 rather than raw array
  order, which is "append-only" by ticket rule.
- **Population cap.** stage_1 mine groups are 3/3/2 and their 40 px/s drift
  is slow, so with the pre-existing late turret pair (2) and sniper pair (2)
  the peak concurrent count stays around 12 or below; the bot kills mines as
  they drift in. stage_2 adds 2-3 members per wave, also under the same cap.
- **Sim coverage.** `tests/helpers/run_sim.gd` plays `stage_1.tres` for every
  sector, so the autopilot seeds 0..7 exercise the stage_1 additions directly.
  stage_2's additions are validated structurally plus by the existing
  `test_level_2.gd` "known enemies / ends with Core Warden" contract.
- **Import side effect.** The test import pass creates untracked
  `assets/level1`/`assets/level2` `*.import` files; they were deleted after
  the runs so only the assigned files remain changed.
- Files left uncommitted; only the assigned paths changed.
