# FUS-2 — Four new two-essence fusion recipes (data only)

## Done
- Added four `FusionRecipeDef` resources, modelled on `boomstick.tres`:
  - `data/fusion/recipes/coilgun.tres` — COILGUN, requires `kinetic` + `arc`,
    potency 1.3, fire_rate 1.15.
  - `data/fusion/recipes/sonic_spear.tres` — SONIC SPEAR, requires `pierce` + `wave`,
    potency 1.35, fire_rate 1.05.
  - `data/fusion/recipes/fork_lightning.tres` — FORK LIGHTNING, requires `split` + `arc`,
    potency 1.25, fire_rate 1.2.
  - `data/fusion/recipes/twin_sun.tres` — TWIN SUN, requires `beam` + `beam`,
    potency 1.45, fire_rate 0.95.
- All four: `recursion = 0`, `overload = false`, `priority = 0`,
  `proc_gap_mult = 1.0`, no bonus essences, existing VFX ids only
  (`fusion_aura`, `fusion_ignite`). No code or shared-contract changes.
- Added `tests/weapons/test_fusion_recipes_b33.gd` (+ Godot-generated `.uid`) with the
  three named tests.

## Tests seen
- `tools/run_tests.sh -gselect=test_fusion_recipes_b33.gd`: 3/3 tests, 102 asserts, pass.
- `tests/player/test_autopilot_v2.gd`: 3/3 tests, 12 asserts, pass (seeds 0..7).
- `tests/sim/test_run_sim.gd`: 3/3 tests, 7 asserts, pass (seed-7 weapon draft).
- Full suite `tools/run_tests.sh`: 517/517 tests across 138 scripts, 12,594 asserts, pass.

## Assumptions
- Picked unused essence pairs (kinetic+arc, pierce+wave, split+arc, beam+beam); avoided
  the parallel worker's ids/pairs (needle_storm, hemo_pulse, shrapnel_tide, arc_lancer).
- Kept all multipliers inside the 1.2–1.5 potency / 0.9–1.2 fire-rate band from the spec.
- Existing recipes are left untouched; the new pairs did not overlap any shipped
  recipe, so resolution of old recipes is unchanged (covered by the regression test).

## Left
- Nothing outstanding. Full suite is green.

## Notes
- The import pass generated untracked `*.import` sidecars under `assets/level*`; they are
  import artifacts, not my changes, and are left untouched because `assets/` is out of
  scope for this ticket. They are untracked and not part of `git diff HEAD`.
