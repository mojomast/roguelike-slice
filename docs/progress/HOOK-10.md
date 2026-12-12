# HOOK-10 progress

## Done

- Wired `data/enemies/fibrin_weaver.tres` and `data/enemies/macrophage.tres` into `data/stages/stage_3.tres` as ext_resources `30_fibrin` and `31_macro`.
- Added four count-one waves, inserted in time order inside the HOOK-9 blood stretch:
  - `Resource_blood_15`: fibrin weaver at 57.2 s, y 0.34
  - `Resource_blood_16`: fibrin weaver at 67.6 s, y 0.66
  - `Resource_blood_17`: macrophage at 87.2 s, y 0.50
  - `Resource_blood_18`: fibrin weaver at 92.0 s, y 0.42
- The macrophage is 6.8 s away from the nearest tapeworm-head wave, clearing the required 3 s separation even after the director's +/-0.4 s timing jitter.
- Added `tests/levels/test_stage_3_hook10.gd` with exactly the three named acceptance tests. No existing test, wave, sim, or autopilot file was edited.

## Test results observed

- `timeout 170 tools/run_tests.sh -gselect=test_stage_3_hook10.gd`: 3/3 tests passed, 38 asserts.
- `timeout 170 tools/run_tests.sh -gselect=test_stage_3_hook9.gd`: 3/3 tests passed, 30 asserts.
- `timeout 170 godot --headless --path . -s addons/gut/gut_cmdln.gd -gconfig= -gtest=res://tests/player/test_autopilot_v2.gd -gexit`: 3/3 tests passed, 12 asserts; seeds 0-7 won on the first data iteration.
- `timeout 170 godot --headless --path . -s addons/gut/gut_cmdln.gd -gconfig= -gtest=res://tests/sim/test_run_sim.gd -gexit`: 3/3 tests passed, 7 asserts; the seed-7 weapon-draft run won.
- `timeout 900 tools/run_tests.sh`: 176 scripts, 690/690 tests passed, 15,692 asserts.

Godot still prints its pre-existing shutdown leak/resource warnings after the full suite, but the suite exits 0 and all tests pass.

## Left

- Nothing left for HOOK-10.

## Assumptions

- “Before the Heart warning” means before the composed track stage's `duration`, because `LevelTrackDef.compose_stage()` sets that value from `boss_warning_time()`. The new waves all arrive by 92.0 s, before the warning.
- Count-one fibrin waves were chosen to avoid rank-based extra members and keep the stretch playable while satisfying the requested 4-6 new WaveDefs.
