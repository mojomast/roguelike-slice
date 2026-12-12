# ENM-3: Sniper enemy (data only)

## What is done

- Added `data/enemies/sniper.tres` (`EnemyDef`, id `sniper`):
  - `hp = 6.0`, `hitbox_radius = 14.0`, `points = 250`, `size = Vector2(44, 44)`.
  - `move` is a `STOP_AND_GO` (kind 3) at `-200 px/s`, parking at
    `stop_x = 1120` (right side of the 1280-wide playfield), holding 8 s, then
    exiting at `-220 px/s`.
  - `telegraph = 0.8`, `fire_interval = 2.4`, `fire_delay = 1.2`.
  - `death_vfx = explode_small`.
  - Drop table copied from the turret's small profile: `chance = 0.35`, one
    weight, default `capsule` pickup.
- Added `data/patterns/sniper_shot.tres` (`PatternDef`, id `sniper_shot`):
  one `SINGLE` bullet, `aimed = true`, `speed = 520`, using the existing
  `enemy_needle` bullet.
- Added `tests/enemies/test_sniper.gd` with exactly the three named tests:
  - `test_sniper_loads_and_builds`
  - `test_sniper_telegraphs_before_firing`
  - `test_sniper_shot_is_aimed_and_fast`
- Godot generated `tests/enemies/test_sniper.gd.uid`; it is kept in the diff.

No code changes were needed: `EnemyFactory`, `Mover` and `Emitter` already
support stop-at movement, telegraphing and aimed single shots.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_sniper.gd`
  - 1 script, 3 tests, 3 passing, 35 asserts.
- `timeout 900 tools/run_tests.sh`
  - 87 scripts, 338 tests, 338 passing, 4208 asserts.
- The import pass created untracked `assets/level1/**/*.import` files as a
  side effect; they were deleted again so the working tree only contains the
  ENM-3 files.

## What is left

- Nothing in this ticket. The sniper is not yet referenced by a wave/level
  (follow-up stage-content ticket).

## Assumptions / notes

- **Sprite key fallback.** The intended key is `enemy_sniper`, but that key is
  not yet in `docs/ASSET_CONTRACT.md` or `assets/level1`, so using it would
  fail `tests/skins/test_asset_contract.gd` (and level-one art checks).
  The def therefore uses the closest existing key, `enemy_weaver` (an aimed
  flyer, same 44x44 logical size). Once the art and contract entry land,
  switch `sprite_key` to `enemy_sniper`; the tests only require a non-empty
  key and are unaffected by the swap.
- **Bullet shape.** `sniper_shot` reuses the existing `enemy_needle` bullet
  (fast, elongated) so no new bullet def/asset key is introduced.
- Files left uncommitted; only the ENM-3 assigned paths changed.
