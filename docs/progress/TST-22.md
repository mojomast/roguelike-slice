# TST-22: content data lint

## Done

Added `tests/upgrades/test_content_data_lint.gd` (test-only, no production,
data or asset edits) with exactly the five named tests:

- `test_upgrade_ids_are_unique_and_match_filenames` — reads every
  `data/upgrades/*.tres` as `UpgradeDef`, asserts a non-empty unique `id` and
  that `id` equals the file stem.
- `test_modifier_ids_are_unique_and_match_filenames` — same checks over
  `data/modifiers/*.tres` as `ModifierDef`.
- `test_fusion_recipe_inputs_and_outputs_exist` — reads
  `data/fusion/recipes/*.tres` as `FusionRecipeDef`; asserts each recipe id is
  unique, matches its filename and is a known recipe output. Every
  `requires`/`bonus_essences` entry must exist in `data/fusion/essences` and
  resolve to an essence used by a `data/weapons/*.tres` `WeaponDef` or to an
  essence a recipe adds as a bonus output. No two recipes may share the same
  required-essence multiset (duplicate input pair).
- `test_every_content_item_has_nonempty_name_and_description` — upgrades and
  modifiers need non-empty `display_name` and `description`; recipes need
  non-empty `display_name` and `tagline`.
- `test_content_numeric_fields_are_finite_and_in_sane_ranges` — every numeric
  upgrade/modifier effect must be finite, and keys whose name contains
  `cooldown` or `cost` may not be negative. Recipe `potency_mult`,
  `fire_rate_mult` and `proc_gap_mult` must be finite, positive and within a
  documented sane cap; `recursion` and `priority` are range-checked.

Content caps live as consts at the top of the file (`MAX_FUSION_MULT`,
`MAX_RECIPE_RECURSION`, `MAX_RECIPE_PRIORITY`); no scattered magic numbers.

## Test results (ran locally)

- Targeted: `timeout 600 tools/run_tests.sh -gselect=test_content_data_lint.gd`
  — 1 script, **5/5 tests passing**, 1328 asserts, exit 0.
- Whole suite: `timeout 900 tools/run_tests.sh` — **274 scripts, 1122 tests,
  1119 passing, 3 pending/risky** (the three GPU Neon Storm tests pending
  because no `RenderingDevice` is available headless), 45,798 asserts, exit 0.
- No data problems were found, so no assertion had to be left out.

## Assumptions

- The ticket wording says fusion recipe "input weapon id and output id", but
  the shipped `FusionRecipeDef` has no input/output weapon fields: recipes are
  a multiset of **essence** ids (`requires`) plus `bonus_essences`, and the
  recipe's own `id` is the named fusion output. The test lints the real fields
  and verifies inputs resolve to real essences used by weapons or granted as
  fusion bonus outputs, and that the recipe id is a known fusion output.
- "Description" for a fusion recipe is its `tagline` (the recipe's descriptive
  text field).
- All five named assertions currently pass against the shipped data.

## Left / issues

Nothing outstanding. Changes are uncommitted; only the two assigned test files
plus this note were added.
