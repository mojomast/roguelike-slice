# TST-24: smoke tests for developer tool scripts

## What is done

Added `tests/tools/test_tool_scripts_smoke.gd` (plus the Godot-generated `.uid`).
It only loads each tool script and checks its pure constants/defaults, so nothing
writes files and nothing needs a window, GPU or audio device.

Covered:

| Tool | Test | Checks |
|---|---|---|
| `tools/print_track_spec.gd` | `test_print_track_spec_loads` (AC-001) | `load()` returns a `Script`, `can_instantiate()` (parses cleanly) |
| `tools/print_track_spec.gd` | `test_print_track_spec_default_track_loads` | `DEFAULT` constant is non-empty, its `.tres` loads as `LevelTrackDef`, `art_spec()` is non-empty |
| `tools/validate_skin.gd` | `test_validate_skin_loads` | `load()` returns a `Script`, `can_instantiate()` |
| `tools/gpu_bench.gd` | `test_gpu_bench_loads` | `load()` returns a `Script`, `can_instantiate()` |
| `tools/gpu_bench.gd` | `test_gpu_bench_constants` | `BENCH_SIZE`, `WARMUP_FRAMES`, `FRAME_BUDGET_MS`, `GPU_OUTPUT_PATH`, `CPU_OUTPUT_PATH` values |

## Skipped (and why)

- `print_track_spec.gd` `_init`: sets up a `SceneTree`, reads CLI args and prints;
  not a static helper, and running it is the tool main flow.
- `validate_skin.gd` `_initialize` / `_print_report`: reads CLI args and calls
  `SkinLibrary.report*`, then quits; no static helper or constants to assert and
  running it needs a selected style/level.
- `gpu_bench.gd` `_ready` / `_process` / `_finish`: needs a renderer (`GpuField`,
  viewport render timing) and writes JSON under `res://captures/`. `_parse_args`
  is a non-static instance method that reads `OS.get_cmdline_user_args()`, so it
  is not exercised.
- No assertion was dropped: every check passed on current data.

## Results

- `timeout 600 tools/run_tests.sh -gselect=test_tool_scripts_smoke.gd`
  - 1 script, 5 tests, 5 passing, 16 asserts.
- `timeout 900 tools/run_tests.sh` (whole suite)
  - 279 scripts, 1131 tests, 1128 passing, 3 pending, 44784 asserts.
  - The 3 pending are the pre-existing `tests/gpu_fx/test_neon_storm.gd` GPU
    cases ("RenderingDevice is not available" headless), unrelated to this ticket.

## Assumptions / notes

- Test-only change: no production code, data or assets were edited.
- The mandatory import pass in `tools/run_tests.sh` generated untracked `.import`
  files under `assets/` and some `.uid` files for other workers' new files. They
  are not part of this ticket and are not in `git diff HEAD`; left untouched.
- Changes left uncommitted as required.

## Left

Nothing.
