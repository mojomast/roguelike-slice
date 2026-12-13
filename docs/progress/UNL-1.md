# UNL-1: Meta unlock tracker

## Done

- Added `UnlockDef`, an exported `Resource` with id, title, description, stat,
  comparison operator and float threshold fields.
- Added `UnlockTracker`, a standalone `RefCounted` with registration, one-time
  evaluation, unlocked-id queries, clamped progress and dictionary state restore.
- Added eight starter unlock definitions through the in-code `DEFAULT_UNLOCKS`
  table. Default tracker construction turns those rows into `UnlockDef`
  resources; no `.tres` files or `Profile` changes are involved.
- Supports `>=`, `>` and `==`. Missing stats count as zero, unknown operators do
  not unlock, and an unlocked id stays unlocked when later stats decrease.
- Added `tests/core/test_unlock_tracker.gd` with exactly the four named tests:
  - `test_unlock_fires_once`
  - `test_condition_kinds`
  - `test_state_round_trip`
  - `test_progress_is_clamped`

## Test results

- Focused: `timeout 600 tools/run_tests.sh -gselect=test_unlock_tracker.gd`
  - 1 script, 4 tests, 4 passing, 0 failing, 17 assertions.
- Whole suite: `timeout 900 tools/run_tests.sh`
  - 288 scripts, 1,149 tests, 1,146 passing, 0 failing, 3 pending,
    49,090 assertions, 329.253 seconds.
  - The three pending tests are the existing RenderingDevice checks in
    `tests/gpu_fx/test_neon_storm.gd`.
  - Godot printed exit-time ObjectDB/resource-in-use warnings after the green
    summary; no test failed.

## Assumptions / notes

- `DEFAULT_UNLOCKS` is constant definition data rather than constant Resource
  instances, which GDScript cannot construct in a constant expression. The
  tracker builds resources from that table during construction. Passing `false`
  to the constructor creates an empty tracker for custom definitions and tests.
- Progress is `clampf(value / threshold, 0.0, 1.0)` until the condition is met.
  An already unlocked or currently satisfied definition reports 1.0; an unknown
  id reports 0.0. A non-positive unmet threshold reports 0.0 rather than dividing
  by zero.
- `to_dict()` stores the ordered ids under `unlocked`. `from_dict()` restores
  unlock state, not definitions; callers register custom definitions separately
  or use the default tracker. Loading replaces prior unlock state and ignores
  duplicate or empty saved ids.
- The test import generated untracked art import sidecars and unrelated UID
  files. Those out-of-lease generated files were removed after the test runs.
  The three UID files belonging to the new UNL-1 scripts remain.

## Left

- Nothing outstanding for UNL-1. Profile integration, persistence calls and UI
  presentation remain unwired for the later WIRE ticket.
