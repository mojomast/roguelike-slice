# RUN-3 progress: sector modifiers

## Done

- Added `src/run/modifier_def.gd` (`ModifierDef` Resource): `id`, `display_name`,
  `description`, `color`, `effects`, plus helpers to load/validate, assign
  modifiers to a sector map, and read a route's modifier.
- Added the three data files under `data/modifiers/`:
  - `bullet_storm`: `bullet_speed_mult 1.2`, `score_mult 1.3`
  - `gold_rush`: `capsule_drop_bonus 0.15`, `score_mult 0.8`
  - `heavy_armor`: `damage_mult 0.85`, `rank_rate 0.8`, `score_mult 1.2`
- `RunController` now rolls a route -> modifier mapping once per run when
  `start_run()` builds the `RunState`. The roll uses a child RNG of the run seed
  (`SeededRng.derive(run_seed, "sector_modifiers")`), so the existing map and
  draft RNG streams are untouched.
- Only route columns from sector 2 onward (column index >= 1) are eligible; each
  eligible option has a 50% chance of carrying one modifier. Sector 1 is never
  modified.
- `RunController._begin_sector()` applies the chosen route's modifier on top of
  `run.rules()` via `RunController.rules_with_modifier()`, which returns a fresh
  `RuleSet` copy. The modifier is never added to the run/upgrade list, so it
  lasts for that sector only. Draft-skip routes and normal route picks share the
  same path.
- `SectorMap` route cards show a short coloured modifier tag line (and a tooltip
  with the description) when the route carries one.
- Added `tests/run/test_sector_modifiers.gd` with exactly the three named tests:
  - `test_modifier_defs_load_and_validate`
  - `test_modifier_effects_stack_on_sector_rules`
  - `test_modifier_choice_is_seeded_and_optional`

## Test results

- Targeted: `timeout 600 tools/run_tests.sh -gselect=test_sector_modifiers.gd`
  - 3 / 3 tests passed, 446 asserts.
- Whole suite: `timeout 900 tools/run_tests.sh`
  - Exit code 0.
  - 107 scripts, 397 tests, 396 passing, 1 pending/risky.
  - The one pending test is the pre-existing `tests/levels/test_mid_boss_stages.gd`
    `test_stage_1_has_gatekeeper_mid_boss` (documented in `docs/progress/HOOK-3.md`),
    unrelated to RUN-3.

## Assumptions / notes

- `src/core/run_state.gd` is read-only for this ticket, so the modifier is carried
  by the existing `RunState.RouteNode` through `set_meta(ModifierDef.META_KEY, def)`
  and mirrored in `RunController.route_modifiers` (route id -> `ModifierDef`).
  `ModifierDef.of_route()` is the typed accessor.
- "From sector 2 on" is implemented as route columns `>= ModifierDef.FIRST_MODIFIER_COLUMN`
  (column 1, because columns are 0-based).
- Modifier effects use the existing `RuleSet` add/multiply semantics; no new rule
  keys were introduced.
- Running the Godot import pass creates untracked `.import` sidecars under
  `assets/`; they were removed after the test run so only assigned files remain
  changed. New `.uid` files for the two new scripts are kept.
