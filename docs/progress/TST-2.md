# TST-2: CPU fallback coverage for GpuField

## Done

Added `tests/gpu_fx/test_gpu_field_cpu_fallback.gd` (+ generated `.uid`) with the
six named tests, using only the public API on main (`capacity()`, `live_count()`,
`get_status()`, `impulse()`, `advance()`) plus the same `get("_pos")` /
`get("_vel")` state reads the existing `tests/gpu_fx/test_gpu_field.gd` already
uses. No production code changed.

Covered:

- `test_advance_with_zero_dt_changes_nothing` - positions and velocities are
  unchanged after `advance(0.0)`.
- `test_many_steps_stay_finite_and_within_capacity` - 600 steps at 1/60 keep
  every position and velocity finite and `live_count()` within `capacity()`.
- `test_degenerate_impulses_are_harmless` - strength 0 and radius 0 leave state
  unchanged and do not crash.
- `test_far_impulse_moves_nothing` - an impulse far outside the field changes no
  velocity and leaves the field identical to an untouched control after advancing.
- `test_same_inputs_give_same_state` - two fields built the same way and advanced
  with the same impulses end with identical positions/velocities.
- `test_status_reports_cpu_backend_headless` - status reports `CPU`, no GPU
  support/implementation headless, and keeps the keys the existing test relies on.

## Test results seen

- Focused run `tools/run_tests.sh -gselect=test_gpu_field_cpu_fallback.gd`:
  6/6 tests passing, 629 asserts, 1.8 s.
- Whole suite `tools/run_tests.sh`: 773/773 tests passing, 18017 asserts,
  153.5 s.
- One earlier whole-suite run failed only `tests/sim/test_level3_autopilot.gd`
  (`test_level3_sim_runs_under_time_budget`, 27.1 s vs a 20 s budget) under load;
  it passed 3/3 when rerun alone and the next full run was green. This is an
  existing timing-budget test and was not touched.

## Left

Nothing. Changes are left uncommitted (`git diff HEAD` / new files) per the
launcher contract.

## Assumptions

- Reading `_pos` / `_vel` via `get()` is acceptable because the existing GPU test
  does the same; no new public accessors were added, so VFX-15 can keep their CPU
  array layout private.
- The CPU backend is what runs in headless, so `gpu_supported()` being false is
  asserted as part of the honest-status check; only interface-level facts are
  asserted, not CPU algorithm trivia.
- The import pass generated untracked `.import`/`.uid` files for pre-existing
  assets/scripts; they are not part of this ticket and were left alone.
