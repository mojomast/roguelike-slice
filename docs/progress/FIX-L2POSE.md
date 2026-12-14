# FIX-L2POSE: Level 2 boss phase poses

## Done

- `data/art/audition_keys.tres` now lists the two level 2 boss hull strips:
  - `frame_counts`: `boss_gatekeeper = 3`, `boss_dreadnought = 3`
  - `loop_frames`: `boss_gatekeeper = 1`, `boss_dreadnought = 1`
  No other entry in the file changed.
- `tests/skins/test_level2_boss_poses.gd` gained the three contract tests:
  - `test_gatekeeper_resolves_three_pose_frames`
  - `test_dreadnought_resolves_three_pose_frames`
  - `test_level2_keys_match_level1_keys_for_l2_bosses`
  The pose tests load `data/art/hardsurface_pixel.tres` like the other skin
  tests, resolve the key, and check the resolved `frames`/`loop` plus the frame
  size against the real PNG: `frame width == image width / 3`
  (1152x256 -> 3 x 384x256, 1536x256 -> 3 x 512x256). The key-map test compares
  both boss entries against `data/art/level1_keys.tres`.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_level2_boss_poses.gd`
  - 1 script, 4 tests, 4 passing, 81 asserts.
  - This includes the pre-existing ART-POSE2 test in the same file, which was
    left untouched (existing tests are read-only).
- `timeout 2400 tools/run_tests.sh` (whole suite, one run)
  - Exit code 0.
  - 435 scripts, 1834 tests, 1831 passing, 3 pending, 93604 asserts,
    about 2181 s.
  - The 3 pending tests are `tests/gpu_fx/test_neon_storm.gd` waiting on a
    RenderingDevice (headless sandbox), not failures.
  - `tests/skins/test_level2_boss_poses.gd` passed 4/4 inside the suite,
    including the three FIX-L2POSE names above.

## Assumptions / notes

- `tests/skins/test_level2_boss_poses.gd` already existed from ART-POSE2 and
  held one differently named test. Because the ticket names the file but not
  that test, its function was kept verbatim and the three FIX-L2POSE tests were
  appended. Removing it would have weakened existing coverage.
- `docs/LEVELS.md` is not in this ticket's lease, so it was not edited. The two
  stale rows are:
  - "Level 2 resolves one frame, not three" (Boss phase poses section).
  - "Level 2 boss art" under Open items.
  Both can now be replaced with a note that `audition_keys.tres` lists
  `boss_gatekeeper`/`boss_dreadnought` as 3-frame strips looping one frame per
  pose, matching `level1_keys.tres`.
- Running `tools/run_tests.sh` performs the project import pass, which leaves
  untracked generated `*.import` / `*.uid` files elsewhere in the tree. They are
  not part of `git diff HEAD` and none were added by hand.
