# BOSSBAR-1: BossBarModel

## What is done

- Added `src/ui/boss_bar_model.gd` (`class_name BossBarModel extends RefCounted`),
  a drawing-free, node-free, headless-safe data model for the segmented boss
  health bar.
  - `configure(max_hp, phase_thresholds: Array[float], segments = SEGMENTS)`
    resets to full HP, clamps and sorts thresholds, and sets the segment count.
  - `set_hp(hp, now_s)` clamps HP into `[0, max_hp]`; a drop starts the trail
    hold, a heal snaps the trail up when it would otherwise sit below the bar.
  - `fraction()` returns live HP as a 0..1 fraction.
  - `trail_fraction(now_s)` holds the pre-hit value for `TRAIL_HOLD_S`, then
    eases toward `fraction()` at `TRAIL_RATE` per second, never undershooting.
  - `markers()` returns a copy of the phase thresholds as ascending fractions.
  - `segment_fill(i)` returns 0..1 for segment `i` (left-to-right); indices
    outside the bar return 0.
  - `is_dead()` is true at zero HP.
- Added `tests/ui/test_boss_bar_model.gd` with exactly the contracted tests:
  - `test_damage_trail_lags_then_catches_up`
  - `test_phase_markers_from_thresholds`
  - `test_segments_and_fraction`
  - `test_overheal_is_clamped`
- Godot's import pass generated the two `.uid` files for the new scripts; they
  are left in place.

## Test results observed

- Focused run: `timeout 600 tools/run_tests.sh -gselect=test_boss_bar_model.gd`
  -> 4/4 passing, 49 asserts, `---- All tests passed! ----`.
- Whole suite: `timeout 900 tools/run_tests.sh`
  -> 333 scripts, 1435 tests, 1432 passing, 3 pending (the pre-existing
  `tests/gpu_fx/test_neon_storm.gd` tests that need a RenderingDevice), 0
  failures, 0 errors, 73074 asserts. `tests/ui/test_boss_bar_model.gd` appears in
  the JUnit report with `tests="4" failures="0"`.

## Assumptions / design notes

- Time is always supplied by the caller (`now_s`), so the model never reads the
  clock and tests stay deterministic.
- Trail easing is advanced lazily on `set_hp` / `trail_fraction` calls. Queries
  are expected at increasing `now_s`; repeated calls at the same time are no-ops.
- Thresholds are treated as bar fractions of max HP. They are clamped to 0..1
  and returned sorted ascending; callers may pass them in any order (the HUD
  currently uses `[0.6, 0.25]`).
- Default segment count is `SEGMENTS = 4`; the shipped constants
  `TRAIL_HOLD_S = 0.35` and `TRAIL_RATE = 0.9` sit at the top of the file.
- No existing files were edited. This ticket adds no registration, autoload,
  scene or `project.godot` wiring; a later WIRE ticket does that.

## What is left

- None for BOSSBAR-1. Wiring `BossBarModel` into `Hud._draw_boss_bar` /
  `EventBus.boss_health_changed` is out of scope (WIRE ticket).

## Not touched

- `assets/`, `data/`, tests other than the new one, and any file outside the
  assigned lease.
