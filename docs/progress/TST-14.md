# TST-14: Pattern data lint

## Done

- Added `tests/bullets/test_pattern_data_lint.gd` (+ Godot-generated
  `tests/bullets/test_pattern_data_lint.gd.uid`) with exactly:
  - `test_every_pattern_has_positive_counts_and_speeds` (AC-001)
  - `test_pattern_bullet_defs_load`
  - `test_pattern_ids_are_unique_and_every_pattern_is_used`
- The tests load every `data/patterns/*.tres` as a `PatternDef` and check:
  - `count >= 1`, `speed > 0`, `bursts >= 1`; when `bursts > 1` the looping
    interval `burst_gap` must be `> 0`;
  - every pattern's `bullet` is non-null and its `id` is not empty (inline
    `SubResource` BulletDefs included);
  - pattern ids are non-empty and unique, and every pattern file is referenced
    by content that fires it.
- The usage scan reads `data/enemies`, `data/bosses`, `data/typing` and
  `data/weapons`. It finds 102 pattern files, 0 duplicate ids, 0 unused.
- Test-only change: no production code, data or assets were edited.

## Test results

- Named file: `timeout 600 tools/run_tests.sh -gselect=test_pattern_data_lint.gd`
  - 3/3 tests passed, 1155 asserts, 0 failures.
- Whole suite: `timeout 900 tools/run_tests.sh`
  - exit code 0; 267 scripts, 1100 tests, 1099 passing, 1 pending
    (`tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu`,
    "RenderingDevice is not available" in headless), 43457 asserts, 0 failures.
  - Godot still prints its usual exit-time ObjectDB/resource-leak warnings; no
    test failed.

## Assumptions / notes

- `PatternDef` has no `interval` or `cooldown` field (the emitter owns
  `interval`). The per-volley looping field on the pattern is `burst_gap`, so
  the "looping interval > 0" check applies only when `bursts > 1`.
- The ticket describes usage as enemies, bosses or typing segments. Current
  data also has 14 `player_*` patterns referenced only from `data/weapons`
  (player weapons with inline or shared patterns); scanning weapons as well
  keeps the "every pattern is used" assertion meaningful and it passes. No
  pattern is actually unused, so no assertion had to be dropped.
- The first import pass generated untracked `*.import` and unrelated `.uid`
  side files under `assets/` and `src/`; they were removed, leaving only the
  three assigned files.

## Left

- Nothing outstanding for the ticket.
