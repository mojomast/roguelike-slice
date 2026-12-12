# TST-3 — Levels 4 and 5 data lint

## Done

- Added `tests/levels/test_levels_4_5_data_lint.gd` with exactly the four named
  contract tests:
  - `test_level_4_5_stages_reference_existing_enemies_and_bosses`
  - `test_level_4_5_enemy_patterns_exist`
  - `test_level_4_5_boss_parts_and_phases_are_valid`
  - `test_level_4_5_track_segments_name_distinct_layers`
- Coverage:
  - **(a)** For `stage_4` and `stage_5`, every wave enemy, the boss and the
    mid-boss load from disk and build through `EnemyFactory` / `BossFactory`
    with the expected id (and every destructible boss part is built).
  - **(b)** Every level 4/5 enemy whose `.tres` exists is loaded and every
    pattern it declares (`patterns` plus `death_pattern`) is present, has an
    id, a bullet with an id, a positive count/speed, and an on-disk resource
    path. Missing enemy files are skipped as the ticket allows.
  - **(c)** `windup_giant`, `ink_tyrant`, `hive_guardian` and `forge_core` each
    have at least two phases (first at full health); every phase has a display
    name, move, positive fire interval and valid patterns; every destructible
    part has an id, hp, hitbox radius, art key/size, positive fire interval and
    valid patterns.
  - **(d)** Both `level_4_track` and `level_5_track` have eight segments that
    validate and name four layers with distinct names and distinct texture
    paths (resolved through `LevelTrackDef.layers_of` / `art_path`).
- Added the Godot-generated `tests/levels/test_levels_4_5_data_lint.gd.uid`.
- No production code, data, assets or existing tests were touched.

## Test results

- Targeted: `timeout 600 tools/run_tests.sh -gselect=test_levels_4_5_data_lint.gd`
  -> 1 script, 4/4 tests passed, 1075 asserts.
- Whole suite: `timeout 900 tools/run_tests.sh`
  -> 213 scripts, 808/808 tests passed, 19803 asserts.

No data was found broken, so no `pending()` assertions were needed.

## Assumptions / notes

- Contact enemies in the level 4/5 set (`windup_toy`, `crayon_sprinter`,
  `forge_drone`, `gear_grinder`) intentionally declare no patterns; their
  existing tests assert the empty list, so the lint accepts an empty pattern
  list and validates every pattern that is actually declared.
- `stage_4`/`stage_5` currently reference `dreadnought` (boss) and `gatekeeper`
  (mid-boss); these are built by test (a). The four level 4/5 bosses named in
  the ticket are linted directly from `data/bosses/` in test (c).
- Sprite files are deliberately not asserted: the art tickets own that.

## Left

Nothing for TST-3.
