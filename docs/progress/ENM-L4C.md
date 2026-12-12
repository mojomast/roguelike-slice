# ENM-L4C: Level 4 enemies C (Jelly Blob, Crayon Sprinter, Stamp Press)

**Status:** done. Data only, not wired into any stage.

## What is done

- `data/enemies/jelly_blob.tres` — "Jelly Blob": `SINE` drift left
  (velocity -150, amplitude 44, frequency 1.1), hp 1.6, fires the slow aimed
  `jelly_blob_shot` single every 2.2 s after a 1.0 s delay.
- `data/enemies/crayon_sprinter.tres` — "Crayon Sprinter": `HOMING_Y` sprint
  left at -330 px/s that curves toward the player's lane, hp 1.2, no bullets.
- `data/enemies/stamp_press.tres` — "Stamp Press": `STOP_AND_GO` at x 1180,
  hp 3.0, fires the five-bullet `crayon_sprinter_shot` fan every 3.0 s.
- `data/patterns/jelly_blob_shot.tres` — SINGLE, aimed, speed 190, bullet
  `enemy_round`.
- `data/patterns/crayon_sprinter_shot.tres` — FAN, count 5, 48 deg spread,
  speed 210, aimed, bullet `enemy_violet`. The Stamp Press is the shooter
  that uses it; the Crayon Sprinter itself is bulletless per the spec.
- `tests/enemies/test_level4_enemies_c.gd` — the three named tests:
  `test_level4_c_enemies_load_and_build`, `test_jelly_blob_is_defined`,
  `test_stamp_press_is_defined` (plus its `.uid`).

## Placeholder sprite keys (assumption)

The intended keys are `enemy_jelly_blob`, `enemy_crayon_sprinter` and
`enemy_stamp_press`. No art or asset-contract entry exists for them yet, and
`docs/ASSET_CONTRACT.md` is outside this ticket's lease, so the defs point at
the closest existing documented keys:

| Enemy | Intended key | Temporary key |
|---|---|---|
| Jelly Blob | `enemy_jelly_blob` | `enemy_clotter` |
| Crayon Sprinter | `enemy_crayon_sprinter` | `enemy_lancer` |
| Stamp Press | `enemy_stamp_press` | `enemy_turret` |

Swap these three `sprite_key` values once the parallel art bee lands the
sprite keys and the contract lists them.

## Tests run

- `timeout 600 tools/run_tests.sh -gselect=test_level4_enemies_c.gd`
  -> 3/3 tests passing, 84 asserts.
- `timeout 900 tools/run_tests.sh`
  -> 195 scripts, 748 tests passing, 16924 asserts, 0 failing
  (baseline before this ticket: 745 tests; the three new ones raise it to 748).

## Left / notes

- Not wired into `data/levels/level_4` or any stage; HOOK-L4 owns that.
- No drop tables, death patterns or death spawns were added; the spec did not
  ask for them.
