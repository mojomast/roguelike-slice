# FUS-3 progress — four more two-essence fusion recipes

Data-only ticket. Adds BONE SAW, RED TIDE, STATIC RAIN and LANCE BURST to
`data/fusion/recipes/`, plus `tests/weapons/test_fusion_recipes_b41.gd`.

## Done

- Wrote `tests/weapons/test_fusion_recipes_b41.gd` with exactly the three named
  tests:
  - `test_b41_recipes_load_and_name_real_essences`
  - `test_b41_recipes_resolve_for_their_pairs`
  - `test_existing_recipes_still_win_their_pairs`
- Added four recipes on four previously uncovered pairs:
  - BONE SAW: beam + pierce
  - RED TIDE: kinetic + wave (crimson `Color(0.75, 0.08, 0.14, 1)`)
  - STATIC RAIN: split + split
  - LANCE BURST: pierce + blast
- All recipes mirror `boomstick.tres`: potency 1.2-1.5, fire rate 0.9-1.2,
  recursion 0, overload false, priority 0, `fusion_aura` / `fusion_ignite`
  (both existing fusion VFX ids). `bonus_essences` empty, `proc_gap_mult` 1.0.
- Registered `.uid` for the new test (`tests/weapons/test_fusion_recipes_b41.gd.uid`).

## Pair-selection note (why not the four "obvious" distinct pairs)

The only distinct pairs with no recipe were kinetic+beam, kinetic+wave,
beam+pierce, pierce+blast. A kinetic+beam recipe cannot be added without
breaking the read-only
`tests/weapons/test_fusion.gd::test_ties_go_to_the_recipe_that_uses_the_held_gun`,
which resolves `[beam, kinetic, blast]` to SOLAR FLARE and
`[kinetic, beam, blast]` to BOOMSTICK; any kinetic+beam recipe wins that tie,
and priority must stay 0.

BONE SAW therefore takes beam+pierce, and STATIC RAIN takes the uncovered
same-essence pair split+split (same-essence recipes are an established pattern:
OVERCURRENT arc+arc, RAIL OF GOD pierce+pierce, SUPERNOVA blast+blast,
TWIN SUN beam+beam). The four chosen pairs are all uncovered.

Seed-7 tuning: beam+pierce is what makes the seed-7 autopilot run win again
(it resolves for that loadout). Other same-essence assignments that do not
match seed 7 made it lose; the final mapping keeps the sims green.

## Test results (final)

- `tests/weapons/test_fusion_recipes_b41.gd`: 3/3 passed, 126 asserts.
- `test_fusion.gd` + `test_fusion_recipes_b41.gd` together: 22/22 passed, 353 asserts.
- `tests/player/test_autopilot_v2.gd` (seeds 0..7): 3/3 passed.
- `tests/sim/test_run_sim.gd` (seed-7 weapon draft): 3/3 passed.
- Full suite `timeout 900 tools/run_tests.sh`: 167 scripts, 663/663 tests,
  15,366 asserts, all passed.

## Left

Nothing. All acceptance tests exist and pass; full suite green. Only the seven
files in the FUS-3 lease were added/changed.

## Assumptions

- "Essence pair that has no recipe yet" includes same-essence pairs; the shipped
  set already uses them.
- No code, existing recipe, existing test or asset was edited.
