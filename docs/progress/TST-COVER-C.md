# TST-COVER-C — tests for six uncovered classes

Done. Tests only; no `src/` edits, no data or asset changes.

## What was added

- `tests/core/test_difficulty_bridge.gd`
  - `test_off_by_default`
  - `test_steady_locks_dynamic_off`
  - `test_begin_sector_keeps_enabled_flag_and_resets_director`
- `tests/ui/test_meta_minimap_widget.gd`
  - `test_draws_without_error_for_a_small_graph`
- `tests/skins/test_placeholder_art_backdrops.gd`
  - `test_every_known_art_key_makes_a_texture`
  - `test_backdrop_layers_cover_bg_layer_0_to_3`
  - `test_unknown_key_returns_a_fallback_not_null`
- `tests/enemies/test_enemy_behavior_base.gd`
  - `test_base_behavior_is_inert`
- `tests/ui/test_meta_overlay_pages.gd`
  - `test_open_scores_and_bestiary_pages_show_text`

Each new script has the `.uid` Godot generated on import.

## Behaviour asserted (read from source, not guessed)

- `DifficultyBridge` starts with `director.enabled == false`; `configure(dynamic, steady)`
  enables only `dynamic and not steady`; `begin_sector()` swaps in a fresh
  `DifficultyDirector` and carries the current `enabled` flag over. Identity
  outputs are `spawn_rate == 1.0`, `bullet_speed == 1.0`, `drop_bonus == 0.0`.
- `MetaMinimap` draws a configured `MinimapModel` (rect border, fog cells,
  markers, player) via a probe subclass that counts real `_draw` callbacks,
  stays safe with `model == null`, and frees cleanly.
- `PlaceholderBackdrops.texture()` returns a non-null `W x H` (640x360) texture
  for all of `SkinLibrary.CORE_KEYS`, `SkinLibrary.STYLE_BG_KEYS` and the keys
  `PlaceholderArt` handles. `bg_layer_0..3` each produce a full layer, and an
  unknown key returns the documented blank full-size fallback image.
- `EnemyBehavior` (base) is inert: `setup()` accepts any params, `reset()` and
  `_configure()` are no-ops, and `step()` always returns
  `{velocity: ZERO, fire: false, done: false}`.
- `MetaOverlay` opens the scores and bestiary pages on a real `MetaShell`
  (temp paths wired the same way as `tests/ui/test_meta_shell.gd`), sets a title
  and non-empty body text, hides the page on close, and the shell frees cleanly.

## Results seen

New files:

| Command | Tests | Passing | Asserts |
|---|---|---|---|
| `timeout 600 tools/run_tests.sh -gselect=test_difficulty_bridge.gd` | 3 | 3 | 15 |
| `timeout 600 tools/run_tests.sh -gselect=test_meta_minimap_widget.gd` | 1 | 1 | 6 |
| `timeout 600 tools/run_tests.sh -gselect=test_placeholder_art_backdrops.gd` | 3 | 3 | 73 |
| `timeout 600 tools/run_tests.sh -gselect=test_enemy_behavior_base.gd` | 1 | 1 | 5 |
| `timeout 600 tools/run_tests.sh -gselect=test_meta_overlay_pages.gd` | 1 | 1 | 13 |

Contract / neighbouring tests:

| Command | Tests | Passing |
|---|---|---|
| `-gselect=test_asset_contract.gd` | 4 | 4 |
| `-gselect=test_level_one_art.gd` | 16 | 16 |
| `-gselect=test_difficulty_director.gd` | 4 | 4 |
| `-gselect=test_minimap_model.gd` | 4 | 4 |
| `-gselect=test_meta_shell.gd` | 4 | 4 |
| `-gselect=test_enemy_behaviors_a.gd` | 4 | 4 |
| `-gselect=test_skins.gd` | 5 | 5 |

Directory sweep (one `-gselect=<file>.gd` invocation per script, not the full
suite): every `.gd` in `tests/core/` (39), `tests/ui/` (37), `tests/skins/`
(14) and `tests/enemies/` (49) passed. No failures, no pending tests.

## Left / assumptions

- Nothing left. All named tests exist and pass.
- The minimap draw check relies on headless Godot still running
  `NOTIFICATION_DRAW` (the existing `tests/ui/test_ui_coverage_b.gd` pattern);
  the probe confirms the callback ran rather than faking a draw.
- The scores/bestiary page test uses empty saved state, so it checks the
  empty-state body text plus the section headings.
- No new sprite keys were introduced, so `docs/ASSET_CONTRACT.md` and
  `data/art/level1_keys.tres` are untouched.
