# TST-3C: Level 3 art coverage guard

## Done

- Added `tests/skins/test_level3_art_coverage.gd` (GUT, test-only; no production code,
  data or assets changed). Godot created its `.uid` during the import pass.
- The tests walk level 3 dynamically, using `LevelLibrary.by_id(&"level_3")` ->
  `LevelDef.stage` -> bosses/waves -> `EnemyDef`, so new data is covered without
  editing the test.
- `test_level3_boss_keys_resolve_in_level_dir`: collects `sprite_key` and
  `core_sprite_key` for the stage boss, mid-boss and any extra mid-bosses. Every
  collected key must resolve through the level's `blood_flesh` art set; keys not in
  the documented exception list must resolve under `res://assets/level3`.
- `test_level3_enemy_keys_report`: walks every enemy the level can spawn, following
  `death_spawn` and `EnemyDef.spawn_id` children recursively (with cycle protection).
  Every `sprite_key` must resolve through `blood_flesh` to some file. Keys that
  resolve outside `res://assets/level3` are collected, printed and `push_warning`ed,
  but do not fail the test, as specified.

## Boss key exception

`boss_core_warden_core` (the core key shared by both level 3 bosses) does not exist
under `res://assets/level3`. It resolves through the art set's `fallback`
(`neon_synthwave`) to:

- `res://assets/level1/bosses/boss_final_core.png`

Per the ticket, its level-dir assertion is kept out and listed here. It is in the
`BOSS_KEYS_NOT_IN_LEVEL_DIR` const at the top of the test. Hull keys
`boss_heart_of_the_vein` and `boss_clot_colossus` both resolve under
`res://assets/level3`.

## Enemy keys reported outside the level dir

17 enemy sprite keys resolve through `search_dirs` (`res://assets/level2`) or the
fallback (level 1), not directly under `res://assets/level3`. These are warnings,
not failures:

`enemy_weaver`, `enemy_carrier`, `enemy_dart`, `enemy_turret`, `enemy_mine`,
`enemy_sniper`, `enemy_bomber`, `enemy_shieldbearer`, `enemy_splitter`,
`enemy_lancer`, `enemy_stalker`, `enemy_pulsar`, `enemy_hornet`, `enemy_orbiter`,
`enemy_sentinel`, `enemy_swarmling`, `enemy_brood_pod`.

All of them resolve to an existing file, so the enemy assertion passes.

## Test results

- Targeted: `timeout 600 tools/run_tests.sh -gselect=test_level3_art_coverage.gd`
  - Scripts 1, tests 2, passing 2, asserts 63, exit 0.
- Whole suite: `timeout 900 tools/run_tests.sh`
  - Scripts 243, tests 960, passing 959, risky/pending 1
    (`test_impulse_semantics_match_cpu` pending because `RenderingDevice` is not
    available headless), asserts 36218, exit 0.
  - The run also reported the pre-existing exit warnings about leaked ObjectDB
    instances and resources still in use; they did not change the exit code.

## Left / assumptions

- No production code, data or assets were touched. Existing tests were not edited.
- The boss level-dir assertion intentionally excludes the shared core key because
  the art set is designed to fall back for it. Add the key to
  `BOSS_KEYS_NOT_IN_LEVEL_DIR` only if a future art drop intentionally moves it out
  of `assets/level3`.
- Running Godot's import pass created many untracked `.import` files and `.uid`
  files for pre-existing assets/scripts in this sandbox; only the test file and its
  `.uid` are part of this ticket's deliverable. Generated artifacts were removed
  after the final run so the working tree contains only the assigned files.
