# EVO-MOD-2 — WeaveVolley max-merge convergence (Program B / D6)

## Done

- Wrote `docs/evolution/WEAVE_CONVERGENCE.md` with file:line evidence for the
  current `WeaveVolley.plan` max/OR merge (`weave_volley.gd:22-62`,
  `:68-73`, `:94-107`, `layer_stack.gd:43-64`) and three worked examples:
  1. `wave` vs `wave + fork` (count clamp makes fork invisible);
  2. `wave + spread x1` vs `wave + spread x3` (radial motion ignores spread);
  3. `boomerang` vs `boomerang + return`, homing/split/chain copy erasure.
  It also explains what the family-slot composer changes, with a worked
  composed profile.
- Added `src/weapons/modifiers/family_composer.gd` (`class_name FamilyComposer`,
  standalone `RefCounted`, static `compose(base: Dictionary,
  picks: Array[Dictionary]) -> Dictionary`):
  - Families and slot caps as consts at the top: one `delivery`, one
    `movement`, up to 3 `element`, up to 3 `trigger`, one `transformation`.
  - Delivery and movement replace the base profile instead of max-merging;
    motion bits are replaced rather than OR-ed.
  - Elements combine into bounded id/reaction lists (reaction table mirrors
    `data/layers/reactions/`); element and trigger numeric params add with
    per-key caps; transformation numeric params multiply with per-key caps.
  - Deterministic canonical pick ordering, priority + canonical tie-break for
    single-slot families, no RNG/clock/engine-order dependence.
  - Result carries a sorted `family:id` `signature` (duplicates preserved).
- Added `tests/weapons/modifiers/test_family_composer.gd` with exactly the
  three named test functions:
  - `test_family_slot_composition_keeps_builds_distinct`
  - `test_composition_is_order_independent_and_deterministic`
  - `test_maxed_builds_do_not_converge_to_one_profile`
  The tests cover replacement vs max merge, reaction derivation, caps/bounds,
  duplicate stacks, priority/tie determinism, order permutations and distinct
  maxed profiles.

## Test results seen

- Targeted run:
  `timeout 600 tools/run_tests.sh -gselect=test_family_composer.gd`
  -> 1 script, 3 tests, 3 passing, 343 asserts, "All tests passed!".
- Whole suite:
  `timeout 2400 tools/run_tests.sh`
  -> exit 0; 540 scripts, 2283 tests, 2279 passing, 4 pre-existing
  pending/risky (3 `tests/gpu_fx/test_neon_storm.gd` RenderingDevice cases and
  `tests/stage/test_stage_data_hygiene.gd::test_stage3_waves_chronological`),
  including `test_family_composer.gd` 3/3 passed. No new failures.

## Left

- Wiring into `WeaveVolley` / `LayerStack` / `WeaponSystem` is intentionally
  out of scope for EVO-MOD-2 (new files only; a later WIRE ticket owns the
  integration and the mapping of legacy weave layers to families).

## Assumptions

- Pick dictionaries use `{family, id, params}` with family names from C4
  (`delivery`, `movement`, `element`, `trigger`, `transformation`). Optional
  `params.priority` chooses between competing picks in a single-slot family;
  ties resolve to the lexicographically greatest canonical `family|id|params`
  key, so input order does not matter.
- Delivery params are `count`, `speed`, `life`, `radius`, `spread` (replace).
  Movement params are `motion`, `pierce`, `bounces`, `chain`, `homing`,
  `speed_mult` (replace). Element/trigger additive keys are `damage_scale`,
  `duration`, `chance`, `count`, `radius`. Transformation keys are stat
  multipliers `damage`, `speed`, `life`, `radius`, `spread`, `count`.
- Reaction pair table is duplicated as const data because module tickets may
  not touch data files; it matches the 15 shipped reaction `.tres` files.
- Signature lists all valid picked tokens including duplicates and picks that
  were later capped/dropped, so different pick sets never share a signature.

## Files

- `src/weapons/modifiers/family_composer.gd` (+ `.uid`)
- `tests/weapons/modifiers/test_family_composer.gd` (+ `.uid`)
- `docs/evolution/WEAVE_CONVERGENCE.md`
- `docs/progress/EVO-MOD-2.md`
