# ENM-27: Mast Cell and Dendritic Cell (data only)

## Done

- `data/enemies/mast_cell.tres`: a round purple cell (72x72, hitbox radius 20)
  packed with granules. HOVER movement (velocity -170 px/s, stop_x 1160,
  amplitude 8, frequency 0.4) parks it at its station with only a small wobble.
  hp 2.0 (2x a dart), 150 points, `explode_small` death VFX. One pattern slot,
  `fire_interval` 3.0 s and `fire_delay` 1.2 s.
- `data/patterns/mast_cell_burst.tres`: a slow eight-bullet RING (118 px/s)
  using the existing `enemy_round` bullet.
- `data/enemies/dendritic_cell.tres`: a spiny star cell (58x58, hitbox radius
  15) that homes weakly toward the player's lane. HOMING_Y movement at
  -160 px/s with `homing_rate` 0.35 (about 21 px/s of vertical steering). hp
  1.4 (1.4x a dart), 90 points, no bullets, no death volley, `explode_small`
  death VFX.
- `tests/enemies/test_blood_enemies_b44b.gd`: the three named contract tests.
- Neither enemy is referenced by any stage or level data; they ship as data
  only.

## Sprite keys

The intended art keys are `enemy_mast_cell` and `enemy_dendritic_cell`, but
neither is documented in `docs/ASSET_CONTRACT.md` (not in this ticket's lease)
and the parallel art has not landed yet. `tests/skins/test_asset_contract.gd`
and `tests/levels/test_level_one_art.gd` would therefore fail on an
undocumented/unresolved key. Per the ticket note, both defs point at the
closest existing keys for now:

- Mast Cell: `enemy_pulsar` (round emitter drone; intended `enemy_mast_cell`),
  tinted purple.
- Dendritic Cell: `enemy_orbiter` (four-armed star shape; intended
  `enemy_dendritic_cell`), tinted pink.

Swap them once the parallel art ticket documents and draws the new keys.

## Test results

- Targeted: `timeout 600 tools/run_tests.sh -gselect=test_blood_enemies_b44b.gd`
  -> 3/3 tests passed, 95 asserts, 0.405 s.
- Full suite: `timeout 900 tools/run_tests.sh`
  -> 178 scripts, 696 tests, 696 passing, 15,871 asserts, 0 failing
  (133.885 s).
- The suite still prints its usual "ObjectDB instances leaked / resources still
  in use at exit" warnings; no test failures.

## Assumptions

- "hp ~2x a dart" and "~1.4x a dart" mean multiples of `DART.hp` (1.0), so the
  Mast Cell is 2.0 and the Dendritic Cell is 1.4.
- "holds station" is the existing HOVER mover with a small amplitude, which
  keeps the cell near stop_x without new movement code (`move_def.gd` is
  outside the lease).
- "homes weakly" is the existing HOMING_Y mover with a low `homing_rate`; the
  cell drifts left at its data speed while steering only its y toward the
  player.
- "~3 s" is `fire_interval = 3.0`, matching the ring cadence asserted by the
  test.
- The first test run generated untracked `*.import` files for existing art and
  `test_results/`. They are Godot/test metadata, not authored changes, and are
  not part of this ticket.

## Left

- Wire both defs into a level 3 stage once an ENM stage-hookup ticket exists.
- Replace the placeholder sprite keys when the new art is documented and drawn.
