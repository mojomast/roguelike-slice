# ENM-9: Pulsar enemy (data only)

## Done

- Added `data/enemies/pulsar.tres`: id `pulsar`, display name "Pulsar",
  `STOP_AND_GO` move with `stop_x = 1000` (right third of the 1280-wide
  bounds), `hold_time = 6.0`, entry/exit velocity -240 px/s, hp 5.0 (5x a
  dart's 1), hitbox radius 22, points 600, `fire_interval = 2.2`,
  `fire_delay = 1.2`, `telegraph = 0.7`, `death_vfx = explode_medium`.
- Added `data/patterns/pulsar_ring.tres`: `RING`, 16 bullets, 140 px/s, using
  the existing `enemy_round` bullet.
- Added `tests/enemies/test_pulsar.gd` with exactly the three named tests:
  - `test_pulsar_loads_and_builds`
  - `test_pulsar_fires_full_rings`
  - `test_pulsar_parks_on_screen`
- No code changes: `EnemyFactory`, `Emitter`, `Mover` and `PatternRunner`
  already support this shape from data.

## Sprite key note

The intended art key is **`enemy_pulsar`**, which a parallel art worker is
still drawing. It is not in `docs/ASSET_CONTRACT.md` yet, so using it would
fail `tests/skins/test_asset_contract.gd` (and level-one art resolution).
Per the ticket, `sprite_key` is set to the closest existing key,
**`enemy_spinner`** (a 60x60 parked ring/spiral emitter), until the real art
lands. Switch it to `enemy_pulsar` in a follow-up when the contract lists the
key.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_pulsar.gd`
  - 1 script, 3 tests, 3 passing, 41 asserts.
- `timeout 900 tools/run_tests.sh`
  - 98 scripts, 370 tests, 370 passing, 8244 asserts.
  - Green, including the asset-contract and level-one art tests.

## Assumptions / notes

- "About 2.2 s" is `fire_interval = 2.2`; the first ring arrives after the
  1.2 s delay plus the 0.7 s telegraph glow (`EnemyFactory` connects
  `Emitter.telegraphed` to the sprite flash).
- The ring is fired while parked; the Emitter only fires while the enemy is
  on screen, and the 6 s hold gives roughly two-to-three full rings before it
  leaves.
- The test run's import pass creates untracked `assets/level*/**/*.import`
  files; they were removed afterward so only the ENM-9 files remain in the
  working tree. The `.uid` Godot generated for the new test is kept.
