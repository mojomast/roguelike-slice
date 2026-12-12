# ENM-8: Shieldbearer enemy and modular front shield

## Done

- Added two optional `EnemyDef` exports in `src/enemies/enemy_def.gd`:
  - `front_shield_arc: float = 0.0` — total front arc in degrees;
    0 means no shield, so every existing enemy behaves exactly as before.
  - `front_shield_spark: StringName = &"hit_spark"` — effect played where a
    shot is absorbed.
- Added the shield rule to `GameWorld._resolve_player_shots` via
  `_absorb_front_shield(e, hb)` in `src/core/game_world.gd`. Before a hitbox
  resolves normal bullet hits, player bullets overlapping that hitbox are
  tested:
  - the approach direction is `-normalize(bullet.velocity)`, so it works for
    any projectile (shots, missiles, lasers) without per-weapon code;
  - enemies face left (`ENEMY_FACING = Vector2.LEFT`), matching the existing
    sprite/mover convention;
  - a shot whose approach direction lies within `front_shield_arc * 0.5` of
    the facing is removed from the player pool and `front_shield_spark` plays
    at its position — no damage;
  - shots outside the arc are left for the ordinary `take_hits` path, so they
    damage normally.
- Added `data/enemies/shieldbearer.tres`: id `shieldbearer`, `STOP_AND_GO`
  flyer (stops at x=1000, holds 6 s, bobs at 24 px / 0.35 Hz, exits at
  -110 px/s), hp 4.0 (4x a dart), hitbox radius 20, points 350,
  `front_shield_arc = 100`, `fire_interval = 1.6` with the slow aimed
  `weaver_aimed` pattern, `death_vfx = explode_medium`.
- Added `tests/enemies/test_shieldbearer.gd` with exactly the three named
  tests; Godot generated `test_shieldbearer.gd.uid`, which is kept.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_shieldbearer.gd`
  - 1 script, 3 tests, 3 passing, 23 asserts.
- `timeout 900 tools/run_tests.sh`
  - 98 scripts, 370 tests, 370 passing, 8226 asserts.
  - Includes `test_asset_contract.gd` and `test_level_one_art.gd`.
- The import pass creates untracked `assets/**/*.import` files; they were
  removed afterwards so only the ENM-8 files remain in the working tree.

## Assumptions / notes

- **Art key is a fallback.** The intended key is `enemy_shieldbearer`, but it
  is not in `docs/ASSET_CONTRACT.md` or the level 1 art set yet, and
  `docs/ASSET_CONTRACT.md` is outside this ticket's lease. To keep
  `test_asset_contract.gd` and `test_level_one_art.gd` green the def uses the
  closest existing medium-enemy key, `enemy_mine`. Switch `sprite_key` to
  `enemy_shieldbearer` once the parallel art lands in the contract.
- **Direction is taken from bullet velocity.** `BulletField.take_hits` returns
  only position and damage, and `src/bullets/` is outside this lease, so the
  shield scan reads the public `BulletPool.vel` array directly. This is why
  missiles and lasers obey the same rule: only their travel direction matters.
- **One concern.** No changes were made to spawn tables, stages or art; the
  Shieldbearer is content ready to be placed by a later stage ticket.
