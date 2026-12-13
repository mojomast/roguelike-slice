# WEAKPT-1 - WeakPointModel

## Done

- Added `src/boss/weak_point_model.gd` (`class_name WeakPointModel extends RefCounted`):
  standalone boss weak-point bookkeeping with no Node tree, no scene and no
  reliance on engine time or global RNG.
- Added `tests/boss/test_weak_point_model.gd` with the four contracted tests:
  - `test_only_exposed_points_take_damage`
  - `test_destroying_all_points_breaks_armor`
  - `test_exposure_cycles_on_timer`
  - `test_round_trips_through_dict`
- Godot generated `src/boss/weak_point_model.gd.uid` and
  `tests/boss/test_weak_point_model.gd.uid`; both are kept for the diff.
- No existing file was edited. Wiring into BossBrain/scenes is left for the
  later WIRE ticket.

## Test results

- Named file:
  `timeout 600 tools/run_tests.sh -gselect=test_weak_point_model.gd`
  - 1 script, **4 tests, 4 passing, 0 failing, 59 asserts**.
- Whole suite: `timeout 900 tools/run_tests.sh`
  - **333 scripts, 1435 tests, 1432 passing, 0 failing, 3 pending/risky,
    73084 asserts**, about 749 s.
  - The 3 pending are the existing `tests/gpu_fx/test_neon_storm.gd` cases that
    need a RenderingDevice, which the headless sandbox does not expose. No
    failures in `test_results/junit.xml` (`failures="0"`).
  - GUT reports `ObjectDB instances leaked` and `resources still in use` at
    exit, as the existing suite already does; no test failure is attached.

## API and decisions

- `add_point(id, hp, open_s, closed_s, phase_offset_s = 0.0)` registers one
  point. Empty or duplicate ids are ignored. Non-positive hp starts destroyed
  but still counts toward armour.
- Exposure is derived from `now_s` plus the per-point offset:
  `fposmod(now_s + phase_offset_s, open_s + closed_s) < open_s`. A point is
  sealed while destroyed. `open_s == 0` means never exposed; `closed_s == 0`
  means always exposed.
- `tick(now_s)` refreshes each point's cached exposure flag. `is_exposed` and
  `hit` derive exposure from the passed `now_s`, so they are deterministic and
  safe to call without a preceding tick.
- `hit` returns the damage actually dealt, clamped to the remaining hp, and 0
  for sealed, destroyed or unknown points. Negative damage is treated as 0.
- `destroyed()` returns a copy of the ids in destruction order.
- `armor_broken()` is true when every registered point is destroyed. An empty
  model counts as broken (there is no armour to hold), so
  `damage_multiplier()` reads 1.0; with live points it reads `ARMORED_MULT`.
- `ARMORED_MULT` is the single top-level constant `0.25`. The ticket named the
  constant but not a value; 0.25 matches the quarter-damage feel of an armoured
  Gradius core and is the only place to tune it.
- `to_dict()` serialises point fields (id, max_hp, hp, open/closed spans,
  phase offset, destroyed) plus the destruction order. `from_dict()` rebuilds
  the model in place, skips malformed rows, clamps hp and keeps destroyed order
  so a round trip preserves `destroyed()` exactly.
- Time and RNG are caller-supplied parameters; no `Time.get_ticks`/`randomize`.

## Assumptions / notes

- Running the mandated suite import generated unrelated untracked `.import` and
  `.uid` side files for existing assets/scripts. They are build artefacts, not
  deliverables, and no commit was made.
- Model is unregistered with the game on purpose; the WIRE ticket owns the
  registration and the damage-path hookup.
