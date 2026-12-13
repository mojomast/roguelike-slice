# TST-L12: level 1 and 2 autopilot guards

## Done

- Added `tests/sim/test_level1_autopilot.gd`, mirroring the level 3-5 real-level
  autopilot guards. It caches one simulated run per seed and contains:
  - `test_level1_seeds_0_to_7_survive_the_stage`
  - `test_level1_mid_boss_and_boss_are_defeated`
- Added `tests/sim/test_level2_autopilot.gd`, mirroring the same survival guard.
  It contains:
  - `test_level2_seeds_0_to_7_survive_the_stage`
- Kept the Godot-generated `.uid` files for both new test scripts.
- No production code or data was changed.

## Test results seen

- `timeout 600 tools/run_tests.sh -gselect=test_level1_autopilot.gd`:
  1 script, 2 tests, 2 passing, 2 asserts, 88.794 s, exit 0.
- First `timeout 600 tools/run_tests.sh -gselect=test_level2_autopilot.gd`:
  1 script, 2 tests, 1 passing, 1 failing, exit 1. Details below.
- Final `timeout 600 tools/run_tests.sh -gselect=test_level2_autopilot.gd`:
  1 script, 1 test, 1 passing, 1 assert, 44.402 s, exit 0.
- Full suite `timeout 900 tools/run_tests.sh`: 235 scripts, 907 tests,
  906 passing, 1 risky/pending (`test_impulse_semantics_match_cpu`, pending
  because RenderingDevice is unavailable), 29472 asserts, 361.931 s, exit 0.

## Excluded failing guard

`test_level2_mid_boss_and_boss_are_defeated` was kept out of the diff as the
ticket requires, because Dreadnought is not always defeated before the boss time
limit. No gameplay or data tuning was attempted. The failing observations were:

| Seed | Result | Cause seen | Ticks |
|---|---|---|---|
| 2 | `outcome=true lives=2 deaths=1 kills=95` | `Gatekeeper` spawned and was defeated; `Dreadnought` spawned but was not defeated before the sector cleared, consistent with the 75 s boss time-limit escape | 8048 |
| 4 | `outcome=true lives=3 deaths=0 kills=74` | `Gatekeeper` spawned and was defeated; `Dreadnought` spawned but was not defeated before the sector cleared, consistent with the 75 s boss time-limit escape | 8048 |
| 5 | `outcome=true lives=1 deaths=2 kills=93` | `Gatekeeper` spawned and was defeated; `Dreadnought` spawned but was not defeated before the sector cleared, consistent with the 75 s boss time-limit escape | 8048 |

The level 2 survival guard passes all seeds 0-7.

## Left

- Nothing for the accepted survival guards.
- A future gameplay/balance ticket may decide whether the autopilot should be
  able to defeat Dreadnought within the boss time limit on every seed; this
  ticket explicitly did not tune that behaviour.

## Assumptions

- Level 1's track places the boss near 159 s, so `MAX_TICKS` is 250 s: boss
  arrival plus the world's 75 s boss limit and wave-clearing slack.
- Level 2 has no `LevelTrackDef`; its stage duration is 48 s and its boss warning
  is 2.5 s, so the boss arrives near 51 s. `MAX_TICKS` is 140 s for the same
  reason.
- "Keep the failing test out of the diff" was applied only to the failing level 2
  boss-defeat test function. The passing level 2 survival test and both passing
  level 1 tests remain in the diff.
