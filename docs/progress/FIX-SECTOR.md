# FIX-SECTOR

## Done

- Moved the normal-sector `EventBus.sector_started` emission after `RunController` enters `State.PLAYING`; `GameWorld.begin_sector` still runs first. The endless path retains that ordering and is covered by a regression test.
- Added `GameWorld.sector_number` to retain the effective difficulty rank and the optional trailing `p_sector := -1` parameter to `begin_sector`. `sector_index` uses the real run sector when supplied, otherwise it retains the legacy `index` value. Difficulty still uses `sector_number`, so route rank changes and legacy callers behave as before.
- Passed `run.sector` from both normal and endless `RunController` sector starts. `TypingDirector` is unchanged and continues to detect sector changes through `sector_index`.
- Added the two contracted integration test files with all five named tests and their Godot UID files.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_sector_start_order.gd`: 1 script, 2/2 tests passed, 2 assertions.
- `timeout 600 tools/run_tests.sh -gselect=test_sector_rank_vs_index.gd`: 1 script, 3/3 tests passed, 10 assertions.
- `timeout 600 tools/run_tests.sh -gselect=test_run_loop_wiring.gd`: 7/7 tests passed, 84 assertions.
- `timeout 600 tools/run_tests.sh -gselect=test_sector_map.gd`: 3/3 tests passed, 48 assertions.
- `timeout 600 tools/run_tests.sh -gselect=test_typing_director.gd`: 11/11 tests passed, 67 assertions.
- `timeout 600 tools/run_tests.sh -gselect=test_type_pew_mode.gd`: 10/10 tests passed, 56 assertions.
- `timeout 900 tools/run_tests.sh -gselect=test_run_sim.gd`: 3/3 tests passed, 7 assertions, including the full five-sector autopilot run.
- `timeout 2400 tools/run_tests.sh`: 436 scripts, 1,831 tests, 1,828 passing, 0 failures, 93,581 assertions, 2,202.256 seconds. Three Neon Storm tests were pending because `RenderingDevice` is unavailable headless. The JUnit summary reports `failures="0"`.

## Left

- Nothing. No existing tests or autopilot seeds failed, and no existing test files were changed.

## Assumptions

- `sector_number` stores the `index` difficulty rank, including route modifiers such as Hot Sector. `sector_index` is the sector identity used by typing when `p_sector` is supplied; omitting `p_sector` preserves the old behavior exactly.
- The three headless GPU pendings are environmental skips, not failures.
