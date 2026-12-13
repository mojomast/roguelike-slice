# LDRBOARD-1: LocalLeaderboard

## Done

- Added `src/core/local_leaderboard.gd` (`class_name LocalLeaderboard`,
  `extends RefCounted`): a standalone per-mode top-N score table.
  - `submit(mode, entry) -> int` inserts a normalised
    `{score, seed, depth, timestamp, name}` row and returns its 1-based rank,
    or `-1` when it does not beat a full table.
  - `top(mode, n = MAX_ENTRIES) -> Array` returns copies, score descending,
    with the older timestamp winning a score tie.
  - `personal_best(mode) -> Dictionary` returns the leading row or `{}`.
  - `save_json(path)` / `load_json(path) -> bool` use injectable paths.
    Loads are transactional: a missing file, corrupt JSON, or a wrongly-typed
    payload returns `false` and leaves the in-memory tables untouched.
  - `sanitise_name(raw)` strips control characters and padding, caps at
    `NAME_MAX_LEN` (12), and falls back to `DEFAULT_NAME` when empty.
  - Data-driven knobs are constants at the top: `MAX_ENTRIES` (10),
    `NAME_MAX_LEN` (12), `DEFAULT_NAME` ("PILOT"), `FORMAT_VERSION`.
- Added `tests/core/test_local_leaderboard.gd` with exactly the named tests:
  - `test_scores_sorted_and_trimmed`
  - `test_ties_break_by_older_run`
  - `test_save_load_round_trip_rejects_corrupt`
  - `test_name_is_sanitised`
- Godot generated `src/core/local_leaderboard.gd.uid` and
  `tests/core/test_local_leaderboard.gd.uid`; both are kept for the diff.

No existing file was edited. No registration, autoload, scene or
`project.godot` change was made (a later WIRE ticket owns the wiring).

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_local_leaderboard.gd`
  - 4 tests, 4 passing, 0 failing, 34 asserts.
- `timeout 900 tools/run_tests.sh` (whole suite)
  - 288 scripts, 1149 tests: 1146 passing, 0 failing, 3 pending
    (`tests/gpu_fx/test_neon_storm.gd`, "RenderingDevice is not available"),
    49107 asserts.
  - The 3 pending GPU tests are environmental and pre-existing.

## Assumptions

- The ticket's read list names `src/core/run_history.gd`, but that file does not
  exist in this tree; the module mirrors the conventions of
  `src/core/profile.gd` and `src/core/score_keeper.gd` instead.
- "Rank" is 1-based; a row that would land after `MAX_ENTRIES` returns `-1`.
- Ties on score are ordered by ascending `timestamp` (older first); a new row
  with the same score and timestamp is placed after existing equal rows.
- Numeric entry fields default to `0` when missing or non-numeric on `submit`;
  on `load_json` they must be int or float (anything else rejects the payload).
- `load_json` replaces the whole table on success; it is not a merge.
- Names are sanitised on both submit and load, so on-disk data cannot bypass
  the 12-character cap.

## Left / not done

- Wiring into HUD/end-screen/Profile is out of scope; this ticket only ships
  the standalone module and its tests.
