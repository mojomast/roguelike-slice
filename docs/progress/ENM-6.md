# ENM-6: Lancer enemy and MoveDef.Kind.DASH

## Done

- Appended `MoveDef.Kind.DASH` at the END of the enum (value 6); existing kinds
  keep their numbers.
- Added `MoveDef.dash_speed` (default 700) and `MoveDef.dash_delay` (default 0.6)
  as exported fields.
- Implemented DASH in `Mover`: flies in to `stop_x` like STOP_AND_GO, holds for
  `dash_delay`, locks a unit direction toward `world.player_pos` at the end of
  the hold, then charges in a straight line at `dash_speed` (keeps moving until
  the world culls it off screen).
- Added `data/enemies/lancer.tres`: hp 1.5 (1.5x a dart), DASH move, points 200,
  hitbox radius 14, no bullet patterns, no drop.
- Added `tests/enemies/test_lancer.gd` with exactly the three contract tests:
  - `test_dash_kind_telegraphs_then_charges`
  - `test_existing_move_kinds_unchanged`
  - `test_lancer_loads_and_builds`

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_lancer.gd`
  - 1 script, 3/3 tests passed, 47 asserts.
- `timeout 900 tools/run_tests.sh`
  - 96 scripts, 364/364 tests passed, 8164 asserts.

## Sprite key

Intended key is `enemy_lancer`, but that art has not landed and no art file may
be added in this ticket. To keep `tests/skins/test_asset_contract.gd` (and the
level-one art contract) green, the def temporarily uses the closest existing
key, `enemy_dart`. Switch `sprite_key` to `enemy_lancer` when the art arrives.

## Assumptions

- "The enemy's telegraph shows" is the stationary hold at `stop_x` for
  `dash_delay`. The lancer has no bullet patterns, so it builds without an
  `Emitter`; `EnemyDef.telegraph` is not used (it only drives the Emitter).
- Direction is locked once, at the tick the hold expires, and never re-aims.
- The dash does not stop on its own; `GameWorld._cull()` removes it after it
  leaves the screen, matching other charging enemies.

## Left

- Replace `enemy_dart` with `enemy_lancer` once the art worker ships the sprite
  and the asset contract lists it.
