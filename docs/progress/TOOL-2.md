# TOOL-2 progress

## Done

- Added `tools/sim_sweep_lib.gd` (`RefCounted`, static helpers, no scene tree):
  - `parse_args(args: PackedStringArray) -> Dictionary` with defaults
    `levels = [1, 2, 3, 4, 5]` and `seeds = 8`.
  - Accepts `--levels=1,2,3` and `--seeds=<count>`; rejects unknown arguments,
    empty/non-numeric level lists, negative seed counts and unknown levels with
    an `error` entry in the returned dictionary.
  - `format_rows(rows: Array) -> String` prints the Markdown run table and the
    per-level summary (clears, mean lives left, mean ticks).
- Added `tools/sim_sweep.gd` (`extends SceneTree`): parses args through the lib,
  then runs the Autopilot on a headless `GameWorld` for each requested level and
  seed `0..N-1`, exactly like `tests/sim/test_level3_autopilot.gd` (fixed
  `GameWorld.DT` steps, `RunState`, `Autopilot`, `level.track`). It prints one
  row per run plus the summary and writes no files.
- Added `tests/tools/test_sim_sweep_lib.gd` with the four contract tests:
  `test_parse_args_defaults`, `test_parse_args_levels_and_seeds`,
  `test_parse_args_rejects_unknown_level`, `test_format_rows_is_markdown`.
  The tests do not run a sweep.
- Added the Godot-generated `.uid` files for the three new `.gd` files.

## Test results seen

- Targeted run:
  `timeout 600 tools/run_tests.sh -gselect=test_sim_sweep_lib.gd`
  - 1 script, 4 tests, 4 passing, 18 asserts.
- Whole suite: `timeout 900 tools/run_tests.sh`
  - 279 scripts, 1130 tests, 1127 passing, 3 pending/risky, 44786 asserts.
  - Exit success; the 3 pending tests are the existing GPU-only
    `tests/gpu_fx/test_neon_storm.gd` cases ("RenderingDevice is not available").
- Tool smoke test (not part of the suite):
  `timeout 300 godot --headless --path . -s tools/sim_sweep.gd -- --levels=1 --seeds=1`
  - Printed the Markdown table and summary; level 1 seed 0 won with 11485 ticks.

## Assumptions

- `--seeds=N` is a count (seeds `0..N-1`), matching the ticket command
  `--seeds=4`; it is not a seed list.
- Known levels are the shipped `level_1`..`level_5` set, kept as a const in the
  lib so `parse_args` can reject an unknown level without loading resources.
- Per-level means are over all runs for that level (wins and losses), and
  `clears` is the number of wins. This differs from `balance_report.gd`, whose
  mean clear time ignores losses.
- The sweep cap is 240 s of simulated time (`60 * 240` ticks), matching
  `tools/balance_report.gd`, because the slower later levels can clear after
  180 s. Level 3 still finishes well inside the cap.

## Files touched

- `tools/sim_sweep.gd`, `tools/sim_sweep.gd.uid`
- `tools/sim_sweep_lib.gd`, `tools/sim_sweep_lib.gd.uid`
- `tests/tools/test_sim_sweep_lib.gd`, `tests/tools/test_sim_sweep_lib.gd.uid`
- `docs/progress/TOOL-2.md`

## Left

- Nothing in this ticket. A full 5-level, 8-seed sweep was deliberately not run
  during tests; the tool was smoke-tested with one level and one seed.
