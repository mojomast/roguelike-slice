# HOOK-L5B progress

## Done

- Wired all six set D/E enemies into `data/stages/stage_5.tres`:
  - `hive_cell` replaces the 65.8 s chrome-wasp wave, thinned to 1 member.
  - `cable_snake` replaces the 87.0 s sinew-whip wave, thinned to 2 members.
  - `steam_vent` replaces the 95.4 s piston-crawler wave (2 members).
  - `marrow_pump` replaces the 98.2 s bone-turret wave (1 member).
  - `slag_spitter` replaces the 114.9 s coolant-leech wave, thinned to 2 members.
  - `synapse_node` replaces the 126.1 s bone-turret wave (1 member).
- Kept the Hive Guardian at 82.0 s, the Forge Core end boss, the wave count of 64, and strict wave-time order.
- Kept every copied stage-2 enemy/time pair required by `tests/levels/test_level_5.gd`.
- Moved the 22.5 s pulsar from y 0.5 to y 0.35 so the authored timeline no longer stacks same-lane parked shooters within 3 seconds.
- Baseline authored enemy count was 185. The final count is 180, a 2.7 percent reduction and inside the required ±10 percent band.
- Added `tests/levels/test_stage_5_sets_de.gd` with exactly the two named contract tests.

## Test results seen

- `timeout 170 tools/run_tests.sh -gselect=test_stage_5_sets_de.gd`: 2/2 tests passed, 268 asserts.
- `timeout 170 tools/run_tests.sh -gselect=test_stage_5_hook.gd`: 2/2 tests passed, 206 asserts.
- `timeout 170 tools/run_tests.sh -gselect=test_level_5.gd`: 4/4 tests passed, 377 asserts.
- `timeout 170 tools/run_tests.sh -gselect=test_level5_autopilot.gd`: 2/2 tests passed; seeds 0-7 survived and defeated both bosses.
- `timeout 170 tools/run_tests.sh -gselect=test_autopilot_v2.gd`: 3/3 tests passed.
- `timeout 170 tools/run_tests.sh -gselect=test_run_sim.gd`: 3/3 tests passed.
- `timeout 900 tools/run_tests.sh`: exit code 0; 234 scripts, 906 tests, 905 passing, 1 pending/risky (`test_impulse_semantics_match_cpu`, pending because RenderingDevice is unavailable), 29,755 asserts, 221.552 s.

## Iteration notes

- An intermediate arrangement passed the level-5 sim once, but moving the two early replacements into forge-only waves made seed 6 lose with 3 deaths at about 157 s. I did not edit the sim, autopilot, or existing tests. The final arrangement keeps the copied early waves in place, moves the pulsar lane high for the parked-shooter spacing rule, and thins only the newly assigned hive/cable/slag waves; after that the level-5 sim passed all seeds.
- The first full-suite attempt exposed the existing stage-2-copy contract in `tests/levels/test_level_5.gd`; the early pulsar and sniper waves were restored rather than editing that test.

## Assumptions

- "Parked shooters" means armed enemies whose movement kind is `STOP_AND_GO` or `HOVER`; the check compares distinct authored waves. The final file also has no same-lane cluster within 3 seconds even if `SCROLL` riders are included.
- Density means the sum of authored `WaveDef.count` values, not death-spawned children or boss adds.

## Left

- Nothing known. The one full-suite pending test is environmental and unrelated.
