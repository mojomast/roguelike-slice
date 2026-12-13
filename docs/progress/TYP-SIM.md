# TYP-SIM progress

## Done

- Added `tests/sim/test_typing_sim.gd` with the three required test functions.
- Each run builds a real `GameWorld` with `RunState` and `Autopilot`, duplicates the level's `StageDef` and first TIME `TypingSegmentDef`, sets only the duplicate's `at_time` to 1.0, and retains only that duplicated segment.
- Covered seeds 0-7 on level 1 and seeds 0-3 on levels 2-5 at Super Easy, Easy, Medium, and Hard: 96 cached safety runs.
- Asserted one ending from the expected segment, ending at its authored duration within one fixed tick, unchanged lives and deaths, and at least three completed words.
- Replayed level 1 seed 0 at every difficulty with a fresh world and compared the complete emitted stats dictionaries: four additional runs, 100 simulations total per full file run.
- Restored typing difficulty, segment enablement, and speed scale after every test. Speed scale is fixed at 1.0 during the simulations.
- Added detailed death traces to failures so any regression identifies the tick, director state, glyph count, and remaining carrier distances.

## Final balance constants

- Added `TypingDirector.BOT_MIN_WPM = 24.0`.
- Bot WPM is now `max(profile.target_wpm * BOT_SKILL, BOT_MIN_WPM) * typing_speed_scale` in the Autopilot-only setup path.
- `BOT_SKILL` remains 1.8. Easy, Medium, and Hard therefore retain their previous default bot speeds; the floor changes only Super Easy at the default speed scale.
- Human typing behavior is unchanged.
- `BASE_APPROACH_SPEED`, spawn pacing, glyph-shot rates, and bot mistake rates are unchanged.
- All four difficulty resources and `typing_autopilot.gd` are unchanged. Existing read-only typing tests pin the difficulty values.

## Final simulation averages

Averages are from the final full-file run's 96 cached safety runs, 24 runs per difficulty. Deterministic replay runs are excluded.

| Difficulty | Average words | Average mistakes |
|---|---:|---:|
| Super Easy | 5.833 | 0.000 |
| Easy | 8.458 | 1.083 |
| Medium | 11.542 | 1.500 |
| Hard | 13.542 | 6.583 |

Level 1 / levels 2-5 word averages were 5.000 / 6.250 (Super Easy), 7.125 / 9.125 (Easy), 9.125 / 12.750 (Medium), and 10.875 / 14.875 (Hard).

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_typing_sim.gd`
  - 3/3 tests passed, 106 assertions.
  - GUT time 11.172 seconds; measured wall time including the import pass 15.702 seconds, below the 90-second file budget.
- `timeout 600 tools/run_tests.sh -gselect=test_level3_autopilot.gd`
  - 3/3 tests passed, 4 assertions, after the final scoped balance change.
- `timeout 900 tools/run_tests.sh`
  - 248 scripts, 1,027 tests: 1,026 passing, 0 failing, 1 pending.
  - 38,644 assertions passed.
  - GUT time 201.617 seconds.
  - The pending test is the existing RenderingDevice-unavailable headless case in `test_neon_storm.gd`.

## Failed iterations and resolution

- With the original 18 WPM Super Easy bot, level 5 seeds 0 and 3 each lost one life to a late carrier impact. Other level/difficulty/seed combinations passed.
- Raising the global `BOT_SKILL` to 2.4 made the typing sim pass but changed Medium whole-run balance and caused two existing level 3 autopilot failures on seed 3.
- Restoring `BOT_SKILL` and adding the bot-only 24 WPM floor fixed the Super Easy carrier impacts without changing the other difficulties. The focused level 3 tests and final whole suite both passed afterward.

## Left and assumptions

- No remaining TYP-SIM work.
- Boss typing phases remain out of scope.
- "First TIME segment" means the first segment with `Trigger.TIME` in the stage's authored `typing_segments` order.
- Original level, stage, segment, difficulty, and track resources are never mutated; all timing changes exist only on per-run duplicates.

## Coordinator follow-up (MR.INDIA)

Rebased on the carriers-spawn-at-the-view-edge change, the sim exposed that edge spawns arrive sooner than the old 700 px circle. Tuning that keeps the sim green:

- Carrier spawn ellipse is 700 x 420 (just outside the view), and approach speed is scaled by spawn distance / 700 so every carrier takes the same time to arrive (`TypingDirector.SPAWN_REFERENCE_DISTANCE`).
- `BOT_MIN_WPM` is 44 (bot only; Super Easy and Easy bots type at 44 WPM). Human typing is unchanged.
