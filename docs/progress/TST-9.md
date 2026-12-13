# TST-9: Data id / resource lint tests

## Status: done

## What is done

Added `tests/core/test_data_ids_lint.gd` with the three named contract tests.
Test-only change: no production code, data or assets touched.

- `test_ids_are_unique_within_each_data_dir`
  - Loads every `.tres` in `data/enemies`, `data/bosses`, `data/upgrades`,
    `data/modifiers`, `data/fusion/essences`, `data/fusion/recipes`,
    `data/weapons` and `data/pressure` through `ResourceDirectory.load_all`.
  - Asserts every top-level resource has a non-empty `id`, no id repeats inside
    its directory, and the id matches `^[a-z][a-z0-9_]*$` (snake_case).
  - Only the top-level resource id is read; nested sub-resource ids on boss
    phases/parts and weapon patterns are intentionally not checked.
- `test_fusion_recipes_reference_existing_essences`
  - Builds the set of essence ids from `data/fusion/essences`, then asserts every
    entry in each recipe's `requires` and `bonus_essences` exists in that set.
- `test_no_resource_in_data_fails_to_load`
  - Recursively walks `res://data` with `DirAccess` and loads every `.tres`,
    asserting the result is a non-null `Resource`.

## Results seen

- `timeout 600 tools/run_tests.sh -gselect=test_data_ids_lint.gd`
  - 3/3 tests passing, 1356 asserts, no failures.
- `timeout 900 tools/run_tests.sh` (whole suite)
  - 262 scripts, 1066 tests: 1065 passing, 1 pending/risky, 0 failing.
  - 41068 asserts.
  - The single pending test is the pre-existing
    `tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu`
    (RenderingDevice unavailable headless), unrelated to this ticket.

The import pass generated many untracked `.import`/`.uid` artifacts outside this
ticket's lease; they were removed so only the assigned files remain changed.

## What is left

Nothing.

## Assumptions

- "snake_case" means lowercase ASCII words/numbers joined by underscores and not
  starting with a digit (`^[a-z][a-z0-9_]*$`). Current data already satisfies it,
  so no assertion was omitted.
- Duplicate check is per directory listed in the ticket, not across directories.
- `data/pressure` resources use `UpgradeDef`; their snake_case ids
  (`pressure_N_...`) already pass.
- Nested sub-resource `id`s (boss parts/phases and bullet patterns) are not
  content ids and are not part of the per-directory top-level duplicate check.
