# SIM-R12: five-level RunSim coverage

## Done

- `tests/helpers/run_sim.gd` gained an opt-in `levels_mode` (default `false`).
  When true, each sector selects its stage and track with
  `LevelLibrary.for_sector(run.sector)` and passes `run.sector_rank()` as the
  sector index, mirroring `RunController._use_level` / `_begin_sector`.
  `stage_ids` records the stage id each attempted sector began on.
- Default mode still calls `begin_sector(STAGE, ..., run.sector, track)` exactly
  as before. The returned run summary is unchanged; `stage_ids` is an extra
  property on the helper, not a new summary key.
- `tests/sim/test_five_level_sim.gd` has the three named contract tests:
  - `test_levels_mode_plays_each_level_once`
  - `test_default_mode_still_plays_stage_1`
  - `test_levels_mode_seed_0_reaches_sector_3`

## Results seen

- Selected run: `timeout 900 tools/run_tests.sh -gselect=test_five_level_sim.gd`
  - 3 tests, 3 passing, 3 asserts.
  - File time: 98.7 s (first iteration with three separate runs was 149 s;
    the level-order and reached-sector tests now share one cached five-level
    run, and the default-mode guard uses two sectors).
- Levels mode seed 0: cleared 5, outcome true, stage ids
  `stage_1, stage_2, stage_3, stage_4, stage_5`, 40987 ticks.
- Default mode seed 0, two sectors: stage ids `stage_1, stage_1`.
- Seed 0 reached sector 3 (fourth sector) and cleared all five, so no balance
  tuning was needed or done.

## Whole suite

- Command: `timeout 4200 tools/run_tests.sh` (the 2400 s wrapper was reached
  mid typing-sim on the first attempt, with no failure reported; the larger
  wrapper let the same suite finish).
- Result: all tests passed.
  - Scripts: 436
  - Tests: 1834
  - Passing: 1831
  - Risky/Pending: 3 (GPU-only `tests/gpu_fx/test_neon_storm.gd`; headless
    `RenderingDevice is not available`)
  - Asserts: 93585
  - Time: 2180.9 s
  - `tests/sim/test_five_level_sim.gd`: 3/3 passed in the suite run.
  - The pre-existing exit warnings (94 ObjectDB instances, 8 resources) are
    unchanged from the baseline described in the integration reconciliation.

## Assumptions

- "Exactly as production" means the same `LevelLibrary.for_sector` mapping and
  `sector_rank()` index. Levels mode intentionally does not replicate the route
  level id (`run.current_level_id()`), because the ticket names
  `LevelLibrary.for_sector(sector)` as the mapping under test.
- The default-mode guard uses two sectors rather than five to stay well under
  the 120 s file budget; the existing whole-run sims continue to cover the
  five-sector default path.

## Left

- None.
