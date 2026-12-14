# TST-36 - hermetic meta shell tests

## Done

- `tests/ui/test_meta_shell.gd` now calls `_reset_shared_state()` from both
  `before_each()` and `after_each()`.
- The reset removes `RunController.HISTORY_TEST_PATH` and recursively clears
  `MetaShell.SCRATCH_DIR`, using `DirAccess.remove_absolute()` with globalized
  paths. Missing files and directories are ignored.
- Added exactly `test_history_file_is_reset_between_runs`. It uses
  `RunHistory.add()` and `save()` to write `RunHistory.MAX_RECORDS` (50)
  records, invokes the same reset helper, and verifies that a fresh load has
  zero records.
- No existing assertion or source file was changed. Godot-generated untracked
  `.import` and `.uid` artifacts outside the lease were removed after testing.

## Test results

Three consecutive runs of
`timeout 600 tools/run_tests.sh -gselect=test_meta_shell.gd` passed. Every run
included the named test's explicit 50-record pre-fill/reset cycle:

| Run | Tests | Passing | Asserts | Failures | Time |
| --- | ---: | ---: | ---: | ---: | ---: |
| 1 | 4 | 4 | 63 | 0 | 2.213 s |
| 2 | 4 | 4 | 63 | 0 | 1.779 s |
| 3 | 4 | 4 | 63 | 0 | 2.066 s |

The targeted runs emitted the existing shutdown warning about 11 leaked
ObjectDB instances; there were no assertion failures.

The single whole-suite attempt used `timeout 2400 tools/run_tests.sh`. It hit
the 40-minute timeout while running
`tests/stage/test_track_world.gd::test_full_track_sector_ends_with_the_boss_in_the_arena`.
The log contained 2,437 lines and no failure markers or final GUT summary.
Completed scripts before the cutoff reported passes, including all level
autopilot, determinism, modifier/upgrade smoke, and run simulation guards.
This was a timeout, not a whole-suite pass. Per the instruction to run the
whole suite only once, it was not rerun.

## Left / open issues

- AC-001 is implemented and passes locally.
- AC-002 remains unverified because the sole whole-suite attempt exceeded its
  2,400-second limit before reaching a final result. No existing test failure
  was observed.

## Assumptions

- `RunController.HISTORY_TEST_PATH` is the shared file used by the main scene's
  `rc.history_path` under GUT, so clearing that constant's path resets the file
  exercised by `test_main_scene_reaches_scores_bestiary_hints_replay_and_resume`.
- Clearing all contents of `MetaShell.SCRATCH_DIR`, rather than only
  `leaderboard.json`, prevents other scratch state from leaking between tests.
- Recursively removing scratch subdirectories is safe because this directory is
  test scratch space; the scratch root itself is retained.
