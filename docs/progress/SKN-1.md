# SKN-1 progress: skin validator for art auditions

## Done
- `SkinLibrary.report(style)` in `src/skins/skin_library.gd`. `style` may be a
  style id, a folder path, or a `SkinDef` (tests). It returns a `Dictionary`
  with `problems` (all `{key, path, problem}`), the category lists `missing`,
  `aspect`, `strip`, `alpha`, `tiling` (plus `missing_keys`, `wrong_aspect`,
  `wrong_strip_width`, `missing_alpha`, `non_tiling` aliases), `folders`
  (key -> folder it resolved from), `checked` and `errors`.
- `SkinLibrary.report_level(level_id)` loads `data/levels/<id>.tres`, walks the
  level's own and boss background keys through its art set, and records the
  resolving folder for every key.
- Checks against `docs/ASSET_CONTRACT.md`:
  - missing required keys (and required style/level background layers);
  - frame aspect against the contract logical sizes (aliased art files, one
    file serving several game keys, are exempt so one shape is not compared to
    two);
  - strip frame width: `image width / declared frames` must be whole;
  - missing alpha (skipped for `*_sky`, which may be opaque);
  - non-tiling backgrounds: left and right pixel columns must match.
- Contract data is in top-level consts (`CONTRACT_SIZES`, `CORE_KEYS`,
  `STYLE_BG_KEYS`, `OPTIONAL_KEYS`, `ASPECT_TOLERANCE`, `BG_ASPECT`).
- `tools/validate_skin.gd` (extends `SceneTree`) parses
  `-- --style=<folder>` or `-- --level=<id>`, prints a readable report, and
  exits 1 on errors / 0 when clean / 2 on bad usage. It only reads files.
- `tests/skins/test_skin_validator.gd`: the four named tests build fixtures in
  `user://test_skin_validator` and never touch `assets/`.

## Test results
- `timeout 600 tools/run_tests.sh -gselect=test_skin_validator.gd`:
  4/4 passed, 15 asserts.
- `timeout 900 tools/run_tests.sh`: 56 scripts, 219 tests, 219 passing,
  2177 asserts, all passed.
- `test_validator_is_read_only` snapshots the fixture directory's file list and
  mtimes before and after `report()`; nothing changes.

## CLI runs (read-only)
Audition folder `res://assets/auditions/neon_synthwave`:

```
Skin report: neon_synthwave
  14 keys checked, 7 error(s)
  Missing keys:
    option    missing
    boss_core_warden_core    missing
    capsule    missing
    bullet_missile    missing
    bullet_enemy_needle    missing
  Wrong aspect:
    bullet_player  res://assets/auditions/neon_synthwave/bullet_player.png  aspect 2.000, contract 3.333
  Missing alpha:
    bg_layer_0  res://assets/auditions/neon_synthwave/bg_layer_far.png  missing alpha
```

Level 1:

```
Skin report: level_1 (neon_synthwave)
  24 keys checked, 2 error(s)
  Wrong aspect:
    enemy_dart  res://assets/level1/enemies/enemy_dart.png  aspect 2.000, contract 1.571
    enemy_turret  res://assets/level1/enemies/enemy_turret.png  aspect 1.000, contract 1.100
```

Both runs exit 1 because real art differs from the contract sizes. Every level 1
key and background resolves from `res://assets/level1/**`; the report lists the
resolving folder per key. `bg_layer_front` is optional and not reported missing.

## Assumptions
- The contract's logical sizes are the aspect source. Art sets fit to size, so
  these are warnings rather than renderer failures.
- `bg_layer_3` (stage-default foreground) and `bg_layer_front` are optional.
- Effects, HUD, fonts and cards are not part of the required-key checklist, so
  this ticket validates the core sprite set and backgrounds only.
- Images are read with `Image.load_from_file`; nothing is imported or saved.

## Left
- Nothing for SKN-1.
