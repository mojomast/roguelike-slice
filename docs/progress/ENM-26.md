# ENM-26 Progress Note

## What is done

Added two data-only blood enemies and one pattern. Neither enemy is referenced by
a stage, wave or level file.

- `data/enemies/eosinophil.tres`
  - id `eosinophil`, display name `Eosinophil`, 1.6x a dart's HP (dart default
    is 1.0), 100 points, 44x44 body with a 14 px hitbox.
  - Bright orange-pink tint.
  - `MoveDef.Kind.SINE`: velocity `(-170, 0)`, amplitude 46, frequency 1.1, a
    gentle wide weave.
  - Fires `eosinophil_granules.tres` every 2.4 s after a 1.0 s delay, with a
    0.3 s telegraph and `explode_small` death VFX.
- `data/enemies/basophil.tres`
  - id `basophil`, display name `Basophil`, 3x a dart's HP, 300 points, 64x56
    bloated body with a 22 px hitbox.
  - Dark blue-violet tint.
  - `MoveDef.Kind.LINEAR` at `(-110, 0)`: slow, straight drift left.
  - No patterns and no death burst, so `EnemyFactory` builds no `Emitter`.
  - `DropTable.medal_chance = 1.0`, matching other tough medal carriers, plus
    `explode_medium` death VFX.
- `data/patterns/eosinophil_granules.tres`
  - id `eosinophil_granules`, a 5-bullet `FAN` with a 50 degree spread at
    190 px/s, base heading left, using `data/bullets/enemy_round.tres` (the
    existing orange-pink round).
- `tests/enemies/test_blood_enemies_b44.gd`
  - `test_b44_blood_enemies_load_and_build` (AC-001)
  - `test_eosinophil_sprays_a_granule_fan` (AC-002)
  - `test_basophil_is_a_slow_tough_drifter` (AC-003)

## Sprite keys (art fallback)

The intended keys are `enemy_eosinophil` and `enemy_basophil`. They are not in
`docs/ASSET_CONTRACT.md` yet and the parallel art ticket has not landed them, so
leaving them in data would fail the read-only asset-contract test. Per the
ticket note, the data uses the closest existing keys for now:

| Intended key | Temporary key | Why |
|---|---|---|
| `enemy_eosinophil` | `enemy_plasma_cell` | blood-level round cell fodder |
| `enemy_basophil` | `enemy_clotter` | slow, swollen blood sac |

When the art lands, change only the two `sprite_key` lines and document the keys
in `docs/ASSET_CONTRACT.md`.

## Tests run

- `timeout 600 tools/run_tests.sh -gselect=test_blood_enemies_b44.gd`
  - 1 script, 3 tests, 3 passing, 67 asserts, 0 failing.
- `timeout 900 tools/run_tests.sh`
  - 178 scripts, 696 tests, 696 passing, 15,843 asserts, 0 failing.
  - Godot still reports its usual leaked ObjectDB instances/resources at exit;
    GUT exits green.

## What is left

- Wire nothing: this ticket is explicitly data only and out of stage content.
- When the art lands, restore the intended sprite keys above.
- Balance/pacing is untuned on purpose; numbers mirror the brief and nearby
  blood enemies.

## Assumptions

- Dart's default HP is 1.0, so "1.6x" and "3x a dart" mean 1.6 and 3.0.
- "A medal like other tough enemies" means a guaranteed medal drop
  (`medal_chance = 1.0`), matching `tapeworm_head`.
- The fan is not aimed: it is a fixed leftward spray, matching "sprays a
  five-bullet fan" and keeping it distinct from the aimed sniper/crawler shots.
