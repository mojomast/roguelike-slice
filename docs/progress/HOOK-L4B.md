# HOOK-L4B progress

## Done

- `data/stages/stage_4.tres` now uses all six set D/E enemies in the existing Cel Shock wave timeline. No waves were added, no wave times moved, and the mid-boss, boss, boss warning, duration and stage metadata are unchanged.
- Replacements, all in place of existing waves:
  - 55.0 s: `pencil_dart` replaces `rubber_drone` (count 5)
  - 58.5 s: `sticker_swarm` replaces `comic_bubble` (count 3)
  - 72.0 s: `eraser_block` replaces `paint_can` (count 1)
  - 106.0 s: `glue_gunner` replaces `paint_can` (count 1)
  - 122.0 s: `scribble_wisp` replaces `jelly_blob` (count 5)
  - 126.0 s: `origami_crane` replaces `windup_toy` (count 4)
- The total authored enemy count is exactly unchanged at 158 (the pre-ticket count; 142.2-173.8 is the +/-10% acceptance band).
- Added `tests/levels/test_stage_4_sets_de.gd` with exactly the required test functions. Besides checking the six ids and density, the presence test checks the Cel Shock stretch's time order and that wave-level parked shooters do not share a lane within 3 s.
- No autopilot, sim, existing test, asset, level, music or art file was edited.

## Test results observed

- `timeout 600 tools/run_tests.sh -gselect=test_stage_4_sets_de.gd`: 2/2 tests passed, 110 asserts.
- `timeout 170 tools/run_tests.sh -gselect=test_stage_4_hook.gd`: 2/2 tests passed, 136 asserts.
- `timeout 170 tools/run_tests.sh -gselect=test_level4_autopilot.gd`: 2/2 tests passed. Seeds 0-7 survived, and both Windup Giant and Ink Tyrant were defeated. No seed needed a wave retreat or thinning pass.
- `timeout 170 tools/run_tests.sh -gselect=test_autopilot_v2.gd`: 3/3 tests passed, 12 asserts.
- `timeout 170 tools/run_tests.sh -gselect=test_run_sim.gd`: 3/3 tests passed, 7 asserts.
- `timeout 900 tools/run_tests.sh`: exit code 0; 230 scripts, 877 tests, 876 passing, 1 risky/pending (`test_neon_storm.gd` pending because RenderingDevice is unavailable headless), 29,294 asserts, 156.08 s.

## Left

- Nothing known for HOOK-L4B.

## Assumptions and notes

- "Parked shooters" was interpreted at wave level as enemies with `MoveDef.Kind.STOP_AND_GO` plus at least one firing pattern. The new parked waves are far apart in time and lane from the existing paint/stamp waves.
- The first Godot import generated unassigned `.import` and `.uid` cache files for pre-existing assets/sources because this checkout had not been imported yet. Those generated files were removed after the suite run; only the assigned new test `.gd` and `.gd.uid` remain untracked. The `.godot/` directory is ignored and was not included.
