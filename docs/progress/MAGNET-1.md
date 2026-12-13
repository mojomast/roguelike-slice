# MAGNET-1: standalone pick-up magnet maths

## Done

- Added `src/pickups/magnet_model.gd` (`class_name MagnetModel`, `extends RefCounted`).
  Standalone, no Node tree and no clock: time and dt are passed in by the caller.
  - `velocity_for(pickup_pos, player_pos, radius, base_drift)` returns `base_drift`
    outside the radius and a pull toward the player inside it. Pull speed ramps
    linearly with closeness from `MIN_PULL` at the rim to `MAX_PULL` at the player.
  - `set_radius_bonus(frac)` clamps to `[0, MAX_BONUS]`; `effective_radius(base)`
    applies the bonus as `base * (1 + bonus)`.
  - `start_vacuum(duration_s)` and `tick(dt)`: while a vacuum is active every
    pickup is pulled at `MAX_PULL` toward the player regardless of radius or
    distance; the timer runs out through `tick`.
  - Tuning lives in consts at the top (`MIN_PULL`, `MAX_PULL`, `MAX_BONUS`).
- Added `tests/pickups/test_magnet_model.gd` with the four named tests.
- Left `src/pickups/pickup_field.gd` untouched; wiring is a later ticket.
- Generated `.uid` files kept for both new `.gd` files.

## Test results

- Targeted: `tools/run_tests.sh -gselect=test_magnet_model.gd`
  - Scripts 1, Tests 4, Passing 4, Failing 0, Asserts 14.
- Whole suite: `tools/run_tests.sh`
  - Scripts 310, Tests 1270, Passing 1267, Risky/Pending 3, Failing 0.
  - The 3 pending tests are the existing `tests/gpu_fx/test_neon_storm.gd`
    tests that need a `RenderingDevice`; headless has none. Not caused by this
    ticket.

## Assumptions

- `velocity_for`'s `radius` argument is the effective reach; callers pass
  `effective_radius(base)`. A zero or negative radius means no pull.
- Radius bonus is a fraction of the base reach, so `MAX_BONUS = 1.0` means at most
  double reach. Negative bonuses are clamped to 0.
- Vacuum ignores radius and base drift for any non-zero distance; at exactly the
  player's position it falls back to `base_drift` to avoid a zero-length
  direction.
- No data files, assets, scenes or project settings were changed (new files only).

## Left

- Wiring `MagnetModel` into `PickupField` (and the vacuum source) belongs to the
  later WIRE ticket.
