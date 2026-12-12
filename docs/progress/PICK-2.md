# PICK-2: Bomb pickup

## Done

- `PickupField` knows a new id `&"bomb"` with its own art key `pickup_bomb`
  and a red-orange fallback tint (`BOMB_TINT`), following the existing
  `MEDAL_SPRITE_KEY` / `MEDAL_TINT` pattern. Capsules, medals and every other
  pickup keep their previous spawn path and behaviour; a bomb that scrolls
  off-screen simply despawns (no chain reset).
- `GameWorld._on_pickup` detonates a collected bomb:
  - `bullets.cancel_all(BulletField.Team.ENEMY)` cancels every enemy bullet.
    The cancel count is banked with `ScoreKeeper.add_cancel` and announced on
    `EventBus.bullets_cancelled`, exactly like the existing kill/player-death
    cancels. Player shots are untouched.
  - Every enemy on screen (`ctx.on_screen`, the 1280x720 bounds) loses
    `BOMB_DAMAGE` (6.0) through `_on_damage`, so bosses chip down and salvage
    through the normal damage path. The first damageable hitbox per entity is
    used, so a multi-hitbox boss still takes exactly 6 per bomb.
  - Off-screen enemies are skipped.
- `docs/ASSET_CONTRACT.md` gained a `pickup_bomb` row (32x32, 64x64 at 2x)
  directly after `pickup_medal`.
- `data/art/level1_keys.tres` gained one alias at the end of the aliases map:
  `pickup_bomb -> powerup_capsule` (an existing small level-1 pickup image).
- Nothing drops bombs yet: no `DropTable` or stage/level data changed, so
  existing drops and RNG streams are unchanged.

## Tests

- `tests/pickups/test_bomb_pickup.gd` with exactly the three named tests:
  - `test_bomb_pickup_spawns_with_its_key`
  - `test_bomb_clears_enemy_bullets`
  - `test_bomb_damages_enemies_on_screen` (also covers the boss taking 6 and
    an off-screen enemy being untouched)
- Selected run: 1 script, 3 tests, 3 passing, 15 asserts
  (`timeout 600 tools/run_tests.sh -gselect=test_bomb_pickup.gd`, exit 0).
- Whole suite: 111 scripts, 409 tests, 408 passing, 1 pre-existing pending
  (`tests/levels/test_mid_boss_stages.gd`, documented in HOOK-3),
  9387 asserts, exit 0 (`timeout 900 tools/run_tests.sh`).

## Assumptions / notes

- A collected bomb still counts as a normal pickup for
  `stats.capsules` / the power-bar cursor, then detonates. The ticket only
  specified the bomb effects, so the generic collection path was left intact
  rather than special-casing power gain.
- "On screen" uses the existing `WorldContext.bounds` (1280x720), matching the
  culling/on-screen helpers used elsewhere.
- Damage is exactly `BOMB_DAMAGE` per entity; the bomb does not apply the
  player-shot damage multipliers or core weak-point multiplier.
- The import pass creates many pre-existing `assets/**/*.import` files that
  are outside this ticket's lease; they were left untracked. The new
  `tests/pickups/test_bomb_pickup.gd.uid` was kept.
