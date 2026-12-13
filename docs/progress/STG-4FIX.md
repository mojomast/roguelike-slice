# STG-4FIX: separate the Cel Shock parked shooters

## Done

- Moved the 22.5 s `stamp_press` wave (`Resource_pulsar_a`) in
  `data/stages/stage_4.tres` from lane `y = 0.5` to `y = 0.65`. The 25.0 s
  `stamp_press` (`Resource_w09`) stays on `y = 0.5`.
- Only that wave's `y` field changed. Enemy (`stamp_press`), `count = 1`,
  the 54-wave total, the wave order and every wave time are unchanged.
- No legacy slot (first 30 waves) changed time, enemy, count or formation, so
  the stage-2 slot pins in `tests/levels/test_level_4.gd` still hold.
- Typing roster enemies `dart`, `weaver` and `spinner` are still in stage 4's
  waves (98.0 s, 114.0 s, 139.0 s), so the `l4_time` / `l4_time2` roster pins
  in `tests/typing/test_typing_level4.gd` still hold without touching
  `tests/typing/*` or `data/typing/*`.
- Added `tests/levels/test_stage_4_lanes.gd` with the named test
  `test_stage_4_no_parked_shooters_share_a_lane_within_3s`. It treats an enemy
  as a parked shooter when its `MoveDef.kind` is `STOP_AND_GO` and it declares
  at least one pattern, then fails if any two such waves in `stage_4` are
  within 3.0 s and share the same authored `y`. Against the old data this test
  fails on 20.2 s vs 22.5 s and 22.5 s vs 25.0 s (all `y = 0.5`); with the
  change it passes.
- Godot generated `tests/levels/test_stage_4_lanes.gd.uid`; it is kept with the
  new test.

## Test results seen

- `timeout 600 tools/run_tests.sh -gselect=test_stage_4_lanes.gd`:
  1/1 passed, 61 asserts.
- `timeout 600 tools/run_tests.sh -gselect=test_level4_autopilot.gd`:
  2/2 passed (seeds 0-7 survive; mid boss and boss defeated).
- `timeout 600 tools/run_tests.sh -gselect=test_typing_level4.gd`:
  8/8 passed, 231 asserts (roster pins green).
- `timeout 600 tools/run_tests.sh -gselect=test_level_4.gd`:
  6/6 passed, 833 asserts (legacy slot pins green).
- `timeout 600 tools/run_tests.sh -gselect=test_stage_4_sets_de.gd`:
  2/2 passed, 110 asserts.
- `timeout 900 tools/run_tests.sh` (whole suite): 264 scripts, 1079 tests,
  1078 passing, 1 pending (`tests/gpu_fx/test_neon_storm.gd` skips because no
  RenderingDevice is available), 40591 asserts, 180.3 s.

## Left

Nothing. The ASpec AC-001 test exists and passes, and the full suite is green
apart from the pre-existing headless GPU skip.

## Assumptions

- "Parked shooter" is the same definition already used by
  `tests/levels/test_stage_4_sets_de.gd`: `MoveDef.Kind.STOP_AND_GO` with a
  non-empty pattern list. `test_stage_data_lint.gd` does not exist on current
  main, so the defs are read through `EnemyDef.move`.
- The lane test compares authored `y` values and, like the existing sets D/E
  test, does not model the director's optional vertical mirroring.
- `y = 0.65` is free in the 3 s windows around 20.2 s and 25.0 s; the nearest
  other parked shooter on that lane (`eraser_block` at 47.7 s) is far outside
  the window.
