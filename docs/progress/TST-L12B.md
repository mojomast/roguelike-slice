# TST-L12B: level 1 and 2 autopilot guards

## Done

- Added `tests/sim/test_level1_autopilot.gd` with:
  - `test_level1_seeds_0_to_7_survive_the_stage`
  - `test_level1_mid_boss_and_boss_are_defeated`
- Added `tests/sim/test_level2_autopilot.gd` with:
  - `test_level2_seeds_0_to_7_survive_the_stage`
  - `test_level2_mid_boss_and_boss_are_defeated`
- Both files mirror the level 3-5 autopilot simulations, cache one run per seed, and listen for boss spawn/defeat events.
- Level 1 checks Gatekeeper and Core Warden on the real `level_1` track. Its cap is 280 simulated seconds: the track boss arrives near 159 s, the world boss limit is 75 s, and the time plus mid-boss typing holds add about 40 s before the clear delay.
- Level 2 checks Gatekeeper and Dreadnought on the real `level_2` stage. Its cap is 200 simulated seconds, covering the 48 s wave phase, warning, typing holds, enemy-drain grace, the 75 s world boss limit and the clear delay.
- No production code or data was changed.

## Test results seen

- `timeout 600 tools/run_tests.sh -gselect=test_level1_autopilot.gd`
  - 1 script, 2 tests, 2 passing, 2 asserts, 38.578 s.
- `timeout 600 tools/run_tests.sh -gselect=test_level2_autopilot.gd`
  - 1 script, 2 tests, 2 passing, 2 asserts, 20.527 s.
- `timeout 900 tools/run_tests.sh`
  - 264 scripts, 1072 tests, 1071 passing, 1 risky/pending, 40478 asserts, 241.735 s.
  - The one pending test is the existing `tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu`, pending because RenderingDevice is unavailable headless. The command exited 0.
  - Both new files ran inside the suite and each reported 2/2 passing.

## Failures and omissions

None. Every seed 0-7 survived both real levels, and both named bosses were defeated on every seed, so no test had to be kept out of the diff.

## Left / assumptions

- Nothing is left for this ticket.
- The level 2 cap treats the stage timeline as the boss-arrival budget because `level_2.tres` has no `track` resource.
- Generated import sidecars outside the assigned files were removed after the test run; only the two new test `.uid` files remain.
