# ENM-L5B: level 5 enemies, batch B

## Done

Three data-only level 5 enemy types, not wired into any stage:

- `data/enemies/nerve_spitter.tres` — Nerve Spitter. `HOMING_Y` move
  (velocity `(-170, 0)`, weak `homing_rate = 0.9`), hp `2.0` (2x dart),
  fires `nerve_spitter_shot` every `1.8 s` after a `0.9 s` delay.
- `data/enemies/bone_turret.tres` — Bone Turret. `STOP_AND_GO` parks at
  `stop_x = 1080`, hp `4.0` (4x dart), fires `bone_turret_shot` every
  `2.8 s` after a `1.2 s` delay with a `0.4 s` telegraph.
- `data/enemies/forge_drone.tres` — Forge Drone. `LINEAR` straight left at
  `(-260, 0)`, hp `1.0` (1x dart), no patterns, no emitter.

Patterns (both use `data/bullets/enemy_needle.tres`):

- `data/patterns/nerve_spitter_shot.tres` — aimed 2-bullet fan, 10 degrees,
  speed `240`.
- `data/patterns/bone_turret_shot.tres` — slow aimed 3-way fan, 30 degrees,
  speed `150`.

No existing enemy id is reused.

## Tests

`tests/enemies/test_level5_enemies_b.gd` (extends `GutTest`) contains exactly the
named tests:

- `test_level5_b_enemies_load_and_build`
- `test_nerve_spitter_is_defined`
- `test_forge_drone_is_defined`

Results seen locally:

- `timeout 600 tools/run_tests.sh -gselect=test_level5_enemies_b.gd`:
  1 script, 3 tests passing, 87 asserts.
- `timeout 900 tools/run_tests.sh`: 181 scripts, 705 tests passing, 16007
  asserts, "All tests passed!" (Godot 4.8.stable).

## Assumptions / notes

- The parallel art keys `enemy_nerve_spitter`, `enemy_bone_turret` and
  `enemy_forge_drone` do not exist in `assets/level1` yet and are not listed in
  `docs/ASSET_CONTRACT.md`, so shipping them would fail
  `tests/skins/test_asset_contract.gd` and `tests/levels/test_level_one_art.gd`.
  Per the ticket, I pointed `sprite_key` at the closest existing keys:
  - Nerve Spitter: intended `enemy_nerve_spitter`, temporarily `enemy_stalker`.
  - Bone Turret: intended `enemy_bone_turret`, temporarily `enemy_marrow_turret`.
  - Forge Drone: intended `enemy_forge_drone`, temporarily `enemy_swarmling`.
  Swap these back when the art lands (data-only edit, tests only assert the key
  is non-empty).
- HP ratios are written against `dart.tres` (`hp = 1.0`), matching the ticket's
  "2x / 4x / 1x a dart" wording.
- Only the granted files were added; the test import pass generated untracked
  `*.import` / `*.uid` files for pre-existing assets, which were removed so the
  diff stays inside the lease. `tests/enemies/test_level5_enemies_b.gd.uid` for
  the new test is kept.
