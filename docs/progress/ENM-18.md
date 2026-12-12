# ENM-18 Progress Note

## What is done

Added three data-only blood enemies for level 3, plus their two patterns. None of
them is referenced by a stage, wave or level file.

- `data/enemies/leech.tres`
  - id `leech`, display name `Leech`, 1.5x a dart's HP, small 30x24 body with a
    9 px hitbox, 75 points.
  - `MoveDef.Kind.SINE`: velocity `(-210, 14)`, amplitude 16, frequency 3.0, so a
    tight fast weave with a slow baseline drift.
  - No patterns and no death burst, so `EnemyFactory` builds no `Emitter`.
- `data/enemies/clotter.tres`
  - id `clotter`, display name `Clotter`, 3x a dart's HP, 64x56 swollen sac.
  - `MoveDef.Kind.STOP_AND_GO` parks at x=980 and holds for 2 s, then leaves.
  - Fires `clotter_burst.tres` with a short telegraph.
- `data/patterns/clotter_burst.tres`
  - id `clotter_burst`, a 10-bullet `RING` at 105 px/s (slow), using
    `data/bullets/enemy_round.tres`.
- `data/enemies/vein_crawler.tres`
  - id `vein_crawler`, display name `Vein Crawler`, 2.5x a dart's HP, 300 points.
  - Carries a self-contained `GroundWalker` scene (floor_y 640, walk_speed 60),
    a 2.5 HP health component, a 14 px hitbox and an `Emitter`.
  - Fires `crawler_spit.tres` every 1.8 s after a 0.7 s delay.
- `data/patterns/crawler_spit.tres`
  - id `crawler_spit`, two aimed `FAN` bullets 12 degrees apart at 240 px/s,
    one short burst per trigger, using `data/bullets/enemy_needle.tres`.
- `tests/enemies/test_blood_enemies.gd`
  - `test_blood_enemies_load_and_build` (AC-001)
  - `test_leech_drifts_toward_the_player` (AC-002)
  - `test_clotter_bursts_into_a_ring` (AC-003)
  - `test_vein_crawler_walks_and_spits` (AC-004)

## Sprite keys (art fallback)

The intended keys are `enemy_leech`, `enemy_clotter` and `enemy_vein_crawler`.
They are not in `docs/ASSET_CONTRACT.md` yet and the parallel art ticket has not
landed them, so leaving them in data would fail the read-only asset-contract and
level-1 art tests. Per the ticket note, the data uses the closest existing keys
for now:

| Intended key | Temporary key | Why |
|---|---|---|
| `enemy_leech` | `enemy_swarmling` | small, fast SINE fodder |
| `enemy_clotter` | `enemy_brood_pod` | slow, swollen pod |
| `enemy_vein_crawler` | `enemy_turret` | floor turret/walker body |

When the art lands, change only the three `sprite_key` lines and document the keys
in `docs/ASSET_CONTRACT.md`.

## Assumptions and constraints

- **Leech lane drift.** Data-only `MoveDef` has no combined sine-plus-homing kind:
  `SINE` weaves around a drifting baseline (`velocity.y`), while `HOMING_Y` seeks
  the player but does not weave. Because this ticket may only touch data, the
  leech uses `SINE` with a small positive `velocity.y` (14 px/s). It keeps the
  tight weave and drifts toward a player below its spawn line; AC-002 proves the
  weave returns to its baseline and only the drift closes the gap. A true
  two-direction lane seek needs a new `MoveDef` kind in a separate ticket.
- **Vein Crawler scene.** `walker.tres` gets its floor behaviour from
  `src/enemies/scenes/walker.tscn`, but that scene hard-codes 8 HP, and the
  existing factory leaves scene HP alone. Reusing it would fail the read-only
  `tests/enemies/test_enemy_factory.gd` check that `health().max_hp == def.hp`
  (the ticket wants 2.5). Since no new scene file is in the lease, the crawler's
  bespoke scene is embedded as a `PackedScene` sub-resource inside
  `vein_crawler.tres`. It uses only shared components (`Entity`, `SkinnedSprite`,
  `Health`, `Hitbox`, `GroundWalker`, `Emitter`) and keeps the def as the single
  source of truth for hp, hitbox radius and points.
- The crawler walks the `GroundWalker` floor. `GroundWalker` supports floor
  terrain and gap hops; ceiling walking is not a current component feature.
- No new dependencies, addons, assets, data/levels or shared code were touched.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_blood_enemies.gd`
  - **PASS**: 1 script, **4/4 tests**, 107 asserts, 0.383 s.
- `timeout 900 tools/run_tests.sh`
  - **PASS**: 128 scripts, **461/461 tests**, 11,496 asserts, 67.887 s
    (Godot 4.8.stable, GUT 9.7.1).

## What is left

- Nothing in code/data. When the blood art lands, swap the three temporary
  `sprite_key` values for `enemy_leech`, `enemy_clotter` and
  `enemy_vein_crawler`, and document them in `docs/ASSET_CONTRACT.md`.
- Level 3 itself still has to wire these defs into waves (separate ticket).
