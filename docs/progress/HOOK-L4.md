# HOOK-L4: Level 4 stage hookup

**Status:** done. Level 4 now has a complete toon wave stretch, both assigned bosses, contract tests, and an eight-seed autopilot sim.

## Done

- `data/stages/stage_4.tres` keeps its 180 s stage duration and adds 24 ordered toon waves from 55.0 s to 145.0 s. The sequence introduces enemies in small groups, rises to repeated mixed waves, leaves a gap around the mid-boss approach, and closes with a denser 130–145 s stretch.
- All nine level 4 enemies appear: Rubber Drone, Ink Blot, Windup Toy, Paint Can, Comic Bubble, Balloon Bomber, Jelly Blob, Crayon Sprinter, and Stamp Press.
- Paint Can and Stamp Press waves use fixed lanes; no two new parked-shooter waves share a lane within 3 s.
- Windup Giant is the mid-boss at 80.0 s. Ink Tyrant is the end boss, with the same 2.5 s warning used by stage 3. The composed level 4 track starts that warning at about 148.4 s, after every added wave.
- `tests/levels/test_stage_4_hook.gd` contains exactly the two requested stage contracts. `tests/sim/test_level4_autopilot.gd` contains the requested survival contract plus `test_level4_mid_boss_and_boss_are_defeated`, since both bosses are wired. No wall-clock budget test was added.
- Godot generated both new `.gd.uid` files; they are included.

## Test results

- Initial `timeout 170 tools/run_tests.sh -gselect=test_stage_4_hook.gd`: 1/2 tests, 135/136 asserts. The last wave was at 150.0 s, after the composed track's 148.405 s boss warning. Only the new final cadence was moved earlier; the final waves now start at 130, 133, 136, 139, 142, and 145 s.
- Final `timeout 170 tools/run_tests.sh -gselect=test_stage_4_hook.gd`: **2/2 tests passing, 136 asserts**.
- Level 4 sim iteration 1, `timeout 170 tools/run_tests.sh -gselect=test_level4_autopilot.gd`: **2/2 tests passing, 2 asserts, 45.808 s**. Seeds 0–7 all survived and defeated both Windup Giant and Ink Tyrant. No seed lost, so no wave thinning or second sim iteration was needed.
- `timeout 170 tools/run_tests.sh -gselect=test_autopilot_v2.gd`: **3/3 tests passing, 12 asserts**.
- Separate `timeout 170 tools/run_tests.sh -gselect=test_run_sim.gd`: **3/3 tests passing, 7 asserts**.
- `timeout 900 tools/run_tests.sh`: **219 scripts, 827 tests, 826 passing, 0 failing, 1 pending, 21,055 asserts, 187.512 s**. The pending test is the existing headless `test_impulse_semantics_match_cpu` check because RenderingDevice is unavailable. The existing level 3 autopilot tests also passed in this run.

## Assumptions and compatibility

- The read-only `test_level_4.gd::test_stage_4_waves_name_known_enemies` requires the original 30-wave stage 2 prefix to remain at the same indices with unchanged enemies and times. That prefix is therefore preserved. The new time-order contract covers the 24-wave level 4 stretch; StageDirector sorts the complete expanded spawn schedule before playing it.
- The original stage duration remains 180 s as required by the existing level 4 contract. On the actual level 4 track, `LevelTrackDef.compose_stage` moves the boss warning to the arena approach at about 148.4 s, so the added content ends at 145 s.
- The import pass generated unrelated untracked asset metadata and source UIDs. Those out-of-lease generated files were removed after testing; only the assigned files remain changed.

## Left

- Nothing for HOOK-L4. No existing tests, sims, autopilot code, assets, or legacy waves were edited.
