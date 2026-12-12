# ENM-L4B: Level 4 enemies, batch B

## Done

Three new data-only enemy types, none wired into a stage:

- `data/enemies/paint_can.tres` — Paint Can. Parks at `stop_x` (STOP_AND_GO,
  8 s hold) and fires a seven-bullet aimed splat fan every 3 s. hp 2.5 darts.
- `data/enemies/comic_bubble.tres` — Comic Bubble. Slow sine drift, no gun,
  and an eight-bullet ring death burst (`death_pattern`). hp 1.2 darts.
- `data/enemies/balloon_bomber.tres` — Balloon Bomber. Slow linear drift, fires
  a slow aimed bomb spread every 3.2 s, hp 3 darts.
- `data/patterns/paint_can_shot.tres` — FAN, count 7, spread 70 deg, speed 165,
  aimed, inline green `paint_splat` bullet (`bullet_enemy_round` art key).
- `data/patterns/comic_bubble_shot.tres` — RING, count 8, speed 120.
- `tests/enemies/test_level4_enemies_b.gd` plus the Godot-generated `.uid`.

## Test results

- Targeted: `timeout 600 tools/run_tests.sh -gselect=test_level4_enemies_b.gd`
  → 3/3 tests, 85 asserts, all passing.
- Whole suite: `timeout 900 tools/run_tests.sh`
  → 181 scripts, 705 tests, 705 passing, 16004 asserts.

## Sprite keys

The parallel art bee owns the new art, and `docs/ASSET_CONTRACT.md` (not in this
ticket's lease) cannot list new keys yet, so the shipped keys point at the
closest existing art to keep the asset-contract test green:

| Enemy | Shipped `sprite_key` | Intended key |
|---|---|---|
| Paint Can | `enemy_turret` | `enemy_paint_can` |
| Comic Bubble | `enemy_clotter` | `enemy_comic_bubble` |
| Balloon Bomber | `enemy_bomber` | `enemy_balloon_bomber` |

Swap the keys (and add the keys to the contract) when the art lands.

## Assumptions

- Only two pattern files were in the lease, so Balloon Bomber reuses
  `paint_can_shot` as its slow aimed bomb spread (the spec allows reuse). Its
  3.2 s interval and 95 px/s drift keep it distinct from the parked Paint Can.
- `death_pattern` is supported by `EnemyDef`/`EnemyFactory` (DeathBurst), so
  Comic Bubble uses it instead of a live Emitter.

## Left

- Real level 4 art for the three keys, then update `sprite_key` values (and the
  asset contract in the art ticket).
- Stage wiring is deliberately out of scope (data only, per ticket).
