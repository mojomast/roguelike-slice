# FUS-3 progress — new fusion recipes (this run)

Data-only ticket: add new `FusionRecipeDef` `.tres` files for essence
combinations no shipped recipe uses, plus
`tests/weapons/test_fusion_new_recipes.gd`. No code, essence or existing recipe
touched.

## Done

- Added two recipes on previously uncovered combinations:
  - `ricochet_reactor` — **RICOCHET REACTOR**, kinetic + kinetic. Bonus
    Kinetic, potency x1.3, +15% fire rate, recursion 0.
  - `maelstrom` — **MAELSTROM**, wave + wave. Bonus Wave, potency x1.3,
    +5% fire rate, recursion 0.
- Both follow the shipped range: potency 1.3, fire rate 1.05–1.15, recursion 0,
  `overload = false`, `priority = 0`, and the default `fusion_aura` /
  `fusion_ignite` VFX ids. Distinct names, taglines and colours.
- Added `tests/weapons/test_fusion_new_recipes.gd` with exactly the three named
  tests:
  - `test_new_recipe_ids_are_unique_and_loadable`
  - `test_new_recipes_use_known_essences_and_unique_combos`
  - `test_new_recipes_ignite_when_ingredients_present`
- Godot generated `tests/weapons/test_fusion_new_recipes.gd.uid` (kept).
- Added one row per recipe to the recipe book in `docs/FUSION.md`.

## Why only two of the four requested recipes

The requested deliverable lists four `.tres` files. Adding the third and fourth
is impossible without breaking a read-only test:

`tests/ui/test_pause_menu_codex.gd::test_codex_fits_every_recipe_on_screen`
lays the Codex out in `CodexPanel.COLUMNS` (6) columns and asserts each card is
> 100 px tall:

```
card_h = (720 - 92 - 26 - 10 * (rows - 1)) / rows
```

- 30 recipes -> 5 rows -> card_h = 112.4 px (passes)
- 31 recipes -> 6 rows -> card_h = 92.0 px (fails)

There are 28 shipped recipes, so only two more fit. I dropped the minimum number
of new recipes (2) to keep that test green, exactly as the ticket instructs, and
did **not** edit the test, its layout constants, or any other existing test.
`new_recipe_c.tres` / `new_recipe_d.tres` were therefore not created.

## Combination audit (all 28 shipped recipes)

Essences: kinetic, split, beam, pierce, arc, blast, wave.

Two-essence combinations already taken (all 21 distinct pairs):
kinetic+split (SHOTTY PEW PEW), kinetic+pierce
(NEEDLE STORM), kinetic+arc (COILGUN), kinetic+blast (BOOMSTICK), kinetic+wave
(RED TIDE), split+beam (PRISM CANNON), split+pierce (RAILSTORM), split+arc
(FORK LIGHTNING), split+blast (DEATH BLOSSOM), split+wave (SHRAPNEL TIDE),
beam+pierce (BONE SAW), beam+arc (ARC LANCER), beam+blast (SOLAR FLARE),
beam+wave (HARMONIC LANCE), pierce+arc (GAUSS STORM), pierce+blast (LANCE
BURST), pierce+wave (SONIC SPEAR), arc+blast (THUNDERCLAP), arc+wave (TIDAL
SHOCK), blast+wave (HEMO PULSE).

Same-essence combinations already taken: split+split (STATIC RAIN), beam+beam
(TWIN SUN), pierce+pierce (RAIL OF GOD), arc+arc (OVERCURRENT), blast+blast
(SUPERNOVA).

Three-essence: wave+beam+blast (SINGULARITY), pierce+blast+arc (OMEGA SHOTTY).
Four-essence: kinetic+split+beam+blast (PEW PEW PROTOCOL).

Remaining uncovered combinations after the earlier FUS-1/FUS-2/FUS-3 batches:
kinetic+beam (distinct) and kinetic+kinetic, wave+wave (same-essence). A
kinetic+beam recipe cannot be added without disturbing
`tests/weapons/test_fusion.gd::test_ties_go_to_the_recipe_that_uses_the_held_gun`
(beam+kinetic+blast must resolve to SOLAR FLARE), so this ticket uses the two
uncovered same-essence pairs, which the shipped set already treats as valid
(OVERCURRENT, RAIL OF GOD, SUPERNOVA, TWIN SUN, STATIC RAIN).

## Test results (this run)

- `tools/run_tests.sh -gselect=test_fusion_new_recipes.gd`: 3/3 passed,
  191 asserts.
- `tools/run_tests.sh -gselect=test_pause_menu_codex.gd`: 3/3 passed (confirms
  30 recipes still fits).
- Full suite `timeout 900 tools/run_tests.sh`: 262 scripts, 1066 tests,
  1065 passing, 1 pending (`test_neon_storm.gd::test_impulse_semantics_match_cpu`,
  pending because no RenderingDevice — identical to the pre-change baseline),
  39,927 asserts. No failures.
- Baseline before changes: 261 scripts, 1063 tests, 1062 passing, same 1
  pending. Net +3 new passing tests.

## Left

- Two of the four requested recipe files are intentionally omitted (see above).

## Assumptions

- "Same-essence pair" counts as an ingredient combination, matching the shipped
  recipes (OVERCURRENT, RAIL OF GOD, SUPERNOVA, TWIN SUN, STATIC RAIN).
- No new overload recipe was added, so no `priority` bump was needed.
- Only the assigned files were created/edited. The import pass produced
  untracked `.import`/`.uid` artifacts for pre-existing assets; they are not
  part of this change.
