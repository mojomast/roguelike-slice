# TELE-1 Progress Note: RunTelemetry in-memory recorder

## Done

- Added `src/core/run_telemetry.gd` (`class_name RunTelemetry`,
  `extends RefCounted`), a headless-safe in-memory playtest recorder.
  - `record(kind, sector, t_s, data)` appends a copied event dictionary.
    `MAX_EVENTS` (4096, overridable via `_init`) caps the log and drops the
    oldest event first.
  - `summary()` folds `kill`, `damage`, `graze`, `death`, `capsule`, `score`,
    `sector_start` and `sector_end` into per-sector rows with `kills`,
    `damage_taken`, `grazes`, `deaths`, `capsules`, `duration_s` and
    `score_gain`. Unknown kinds are stored but ignored by `summary()`.
  - `duration_s` runs from `sector_start` to `sector_end`; an open sector is
    closed at its last event time in the summary.
  - `to_csv()` emits the fixed header
    `sector,kills,damage_taken,grazes,deaths,capsules,duration_s,score_gain`
    with floats at six decimals and rows sorted by ascending sector, so repeat
    exports are byte-identical.
  - `to_dict()` / static `from_dict()` round-trip the cap and events.
  - `save_csv(path)` is the only file-system touch and only runs when a caller
    explicitly invokes it. The module never connects to `EventBus`.
- Added `tests/core/test_run_telemetry.gd` with exactly the named tests:
  `test_events_aggregate_per_sector`, `test_csv_export_is_stable`,
  `test_event_cap_drops_oldest`, `test_unknown_kinds_are_ignored_in_summary`.
- Kept `RunTelemetry` standalone: no autoload, scene, `project.godot` or other
  registration edits. A later WIRE ticket owns the wiring.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_run_telemetry.gd`:
  4/4 tests passed, 23 asserts.
- `timeout 900 tools/run_tests.sh`: exit code 0. 288 scripts, 1149 tests,
  1146 passing, 0 failing, 3 pending, 49096 asserts. The 3 pending tests are
  the pre-existing headless `RenderingDevice is not available` cases in
  `tests/gpu_fx/test_neon_storm.gd`.

## Left

- None for TELE-1. EventBus wiring and run lifecycle call sites belong to the
  later WIRE ticket.

## Assumptions / notes

- `to_csv()` exports the per-sector summary (the balance output), while raw
  events survive through `to_dict()` / `from_dict()`.
- Count-like kinds (`kill`, `graze`, `death`, `capsule`) accept an optional
  `data.count` and default to 1. `damage` and `score` read `data.amount` (or
  `data.points`), defaulting to 1.0 when absent.
- Godot's import pass generated untracked `.import` / `.uid` cache files for
  pre-existing assets and scripts; they were removed after the passing suite so
  only the assigned files remain changed. The new scripts' `.uid` files are
  kept.
