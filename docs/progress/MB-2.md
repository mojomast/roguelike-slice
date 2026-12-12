# MB-2: Additional timed mid-bosses

## Done

- Added `StageDef.extra_mid_bosses: Array[BossDef]` and `extra_mid_boss_times: PackedFloat32Array`, both empty by default. `StageDef` has no validate helper, so none was added.
- `StageDirector.start()` builds a schedule from the paired entries, sorts it by time, preserves data order for equal times, and resets its cursor alongside the original mid-boss state.
- During `Phase.WAVES`, each scheduled extra emits the existing `mid_boss_requested` signal once when its time is reached. The original `mid_boss` / `mid_boss_time` path is unchanged.
- Added `tests/stage/test_extra_mid_bosses.gd` with exactly the three named tests, covering trigger time, sorted one-shot delivery and restart reset, and unchanged behaviour for a stage with only the original mid-boss.
- No stage resources, level resources, art, `game_world.gd`, autopilot code, simulations, or existing tests were changed.

## Test results

| Check | Result |
|---|---|
| `timeout 170 tools/run_tests.sh -gselect=test_extra_mid_bosses.gd` | 3/3 tests passed, 26 assertions |
| `test_mid_boss.gd` plus `test_mid_boss_stages.gd` | 6/6 tests passed, 159 assertions |
| `tests/player/test_autopilot_v2.gd` | 3/3 tests passed, 12 assertions; seeds 0–7 win |
| `tests/sim/test_run_sim.gd` | 3/3 tests passed, 7 assertions; seed-7 weapon-draft run wins |
| `timeout 900 tools/run_tests.sh` | 167 scripts, 663/663 tests passed, 15,230 assertions |

No tests failed. Godot emitted ObjectDB/resource shutdown warnings after some runs, but every GUT run completed successfully with all tests passing.

## Left

- MR.INDIA owns wiring the Leech Queen into level 3 afterwards; no content wiring is part of MB-2.
- No implementation or test work remains for this ticket.

## Assumptions

- Boss and time arrays pair by index. Only indices present in both arrays are scheduled, and null boss entries are ignored.
- Equal times retain their original array order.
- Extras are wave-phase events; an extra whose time is not reached before the director leaves `Phase.WAVES` does not fire later.
