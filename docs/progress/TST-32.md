# TST-32 - pressure data lint

## Done
- Added `tests/data/test_pressure_data_lint.gd` (+ `.uid`) with exactly:
  - `test_pressure_defs_load_with_matching_ids_and_glyphs`
  - `test_every_pressure_trades_risk_for_score`
  - `test_pressure_descriptions_match_effect_numbers`
- No data or existing files were edited.

## Results
- Targeted run (`-gselect=test_pressure_data_lint.gd`): 3/3 passing, 135 asserts.
- Whole suite (`tools/run_tests.sh`): 1660 tests, 1657 passing, 3 risky/pending, 85760 asserts, 0 failures.
  The 3 pending tests are in existing files, not this one.

## KNOWN_ISSUES
- Empty: all 8 pressure cards (p1..p8) pass every check.

## Left
- Nothing.

## Assumptions
- Seconds in descriptions are matched as `<number> s` with a word boundary.
- An effect key counts as "read" if `"key"` or `&"key"` appears in any `.gd` under `res://src/`.
- The no-gaps check on N is skipped only if KNOWN_ISSUES is non-empty.
