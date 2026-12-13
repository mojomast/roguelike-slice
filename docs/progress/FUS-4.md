# FUS-4 progress — adaptive Codex capacity and two more fusion recipes

## Done

- **Adaptive Codex layout** (`src/ui/codex_panel.gd`).
  - Added `columns_for(count)` and `card_rects(recipes, view)`.
  - 30 or fewer recipes keep the original `COLUMNS = 6` grid and the exact
    old card rectangle math (no visual change).
  - 31–35 recipes use 7 columns; 36–40 use 8 columns. At 720p the card height
    stays 112.4 px in both tiers, above the 100 px readability floor.
  - `_draw` now uses `card_rects`, so the tested layout is the drawn layout.
- **Two new recipes** on previously unused essence combinations:
  - `ARC CASCADE` (`arc_cascade`): kinetic + kinetic, bonus arc.
  - `PRISM ENGINE` (`prism_engine`): wave + wave, bonus beam + split.
  - Both mirror the shipped two-essence pattern: potency 1.3–1.35, fire rate
    1.05–1.1, recursion 0, no overload, priority 0, existing `fusion_aura` /
    `fusion_ignite` VFX.
- **New tests** with exactly the named functions:
  - `tests/ui/test_codex_capacity.gd`
    - `test_codex_fits_up_to_40_recipes`
    - `test_codex_unchanged_for_30_recipes`
  - `tests/weapons/test_fusion_recipes_extra.gd`
    - `test_extra_recipes_load_and_have_unique_combos`
  - Kept the `.uid` files Godot generated for both new `.gd` files.

## Pair-selection note

The tree had 28 recipes, so 25 of the 28 unordered essence pairs (with
repetition) were already used. The only free pairs after FUS-3 were
`kinetic+kinetic`, `kinetic+beam` and `wave+wave`. `kinetic+beam` cannot be
added without breaking the read-only `test_fusion.gd` tie test (it would win
`[beam, kinetic, blast]` / `[kinetic, beam, blast]` at priority 0), so the two
new recipes use the two free same-essence pairs. Same-essence recipes are an
established pattern (OVERCURRENT, RAIL OF GOD, STATIC RAIN, SUPERNOVA,
TWIN SUN). After FUS-4 the library has 30 recipes, still inside the six-column
tier.

## Test results (what I ran)

- `tools/run_tests.sh -gselect=test_codex_capacity.gd`: 2/2 passed, 2,687 asserts.
- `tools/run_tests.sh -gselect=test_fusion_recipes_extra.gd`: 1/1 passed, 35 asserts.
- Existing read-only codex tests:
  - `test_run_options.gd`: 10/10 passed, 32 asserts (includes
    `test_codex_fits_every_recipe_on_screen` with the now-30-recipe set).
  - `test_pause_menu_codex.gd`: 3/3 passed, 13 asserts.
- Existing fusion tests: `test_fusion.gd` 19/19, `test_fusion_recipes_b41.gd`
  3/3.
- Full suite `timeout 900 tools/run_tests.sh`: 265 scripts, 1,081 tests,
  1,080 passing, 1 pending (`test_neon_storm.gd` needs a RenderingDevice;
  headless environment), 43,277 asserts. No failures.

## Left

Nothing. Both acceptance tests exist and pass; the full suite is green with no
failures. Only the files in the FUS-4 lease are changed or added.

## Assumptions

- "No recipe, old or new, uses" means the `requires` multiset; bonus essences
  may overlap and do not count as a combo collision.
- The adaptive tiers only need to cover 31–40; above 40 the eight-column grid
  is kept (not required by the ticket).
- Generated import/`.uid` artifacts from the first Godot run that were outside
  this lease were removed so the working tree contains only assigned files.

## Update on current main (MR.INDIA)

The two recipes (arc_cascade, prism_engine) were dropped from this change. FUS-3 had already taken wave,wave and kinetic,kinetic, the library has only one free essence pair left (kinetic,beam), and arc_cascade on that pair broke test_ties_go_to_the_recipe_that_uses_the_held_gun and made the full-run autopilot seeds fail (test_autopilot_v2 seed 6, level 5 seed 5). What remains is the adaptive Codex grid (CodexPanel.columns_for) and its capacity test; test_codex_fits_every_recipe_on_screen now derives the column count from it. Further recipes need three-essence combos.
