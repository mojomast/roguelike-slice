# PHASETRK-1: PhaseTracker

## Done

- `src/boss/phase_tracker.gd` (new): `class_name PhaseTracker extends RefCounted`.
  Standalone boss phase bookkeeping; it never touches boss scenes or the
  `EventBus`.
  - `configure(thresholds: Array[float])`: descending HP fractions such as
    `[0.66, 0.33]`. Resets to phase 0, clears the enrage time, and sorts the
    thresholds descending defensively.
  - `update(hp_fraction: float, now_s: float) -> int`: returns the new phase
    index when it changes, else `-1`. Advances at most one threshold per call,
    so a hit that skips several thresholds plays every phase in order. HP
    increases never lower the phase. Sets the phase clock to `now_s` on a
    change.
  - `enrage_at(seconds: float)` / `is_enraged(now_s: float)`: enrage is
    disabled until `enrage_at` is called (`ENRAGE_DISABLED = -1.0`); at or
    after the limit `is_enraged` is true and stays true.
  - `current_phase() -> int` (0-based), `time_in_phase(now_s) -> float`.
  - `to_dict()` / `from_dict(data)`: plain-Dictionary save/restore of the
    thresholds, phase, phase start time and enrage time.
  - No time source, RNG or Node tree: the caller passes `now_s`, so it is
    headless-safe and deterministic.
- `tests/boss/test_phase_tracker.gd` (new): the four named tests
  (`test_phase_changes_at_hp_thresholds`, `test_phase_never_goes_backwards`,
  `test_enrage_after_time_limit`, `test_skipped_thresholds_advance_one_per_update`).

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_phase_tracker.gd`:
  **1 script, 4 tests, 4 passing, 0 failing, 24 asserts.**
- `timeout 900 tools/run_tests.sh` (whole suite):
  **310 scripts, 1270 tests, 1267 passing, 3 pending, 0 failing, 54451 asserts**
  (the 3 pending are the pre-existing GPU-only Neon Storm tests, which report
  "RenderingDevice is not available" headless).

## Assumptions

- Phase indexes are 0-based: phase 0 above the first threshold, phase `n`
  after crossing `thresholds[n - 1]`. `update` compares with `<=`, so HP
  exactly on a threshold starts that phase.
- `configure` is the reset entry point; it does not take a start time, so
  `time_in_phase` counts from 0 until the first phase change.
- Enrage is off unless `enrage_at` is called; a negative limit disables it.
- `from_dict` restores state as saved and does not re-sort thresholds (the
  saved dictionary is already normalised).
- No registration, autoload or scene edits: a later WIRE ticket owns wiring
  this into `BossBrain` / boss data.
- Running the mandated import pass created unrelated untracked `.import` and
  `.uid` files under `assets/` and other systems; they were left alone and
  are not part of this ticket.

## Left

- Wiring into `BossBrain`/boss scenes is out of lease (WIRE follow-up).
