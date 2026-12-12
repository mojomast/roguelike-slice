# ENM-17: Scatterling

## What is done

- Added `data/enemies/scatterling.tres`, a data-only `EnemyDef`:
  - `sprite_key = "enemy_weaver"` (intended key is `enemy_scatterling`).
  - `hp = 1.5` (1.5x the dart's 1.0), `points = 120`, hitbox radius 14.
  - SINE move: velocity.x -200, amplitude 60, frequency 1.0 (crosses the
    screen while weaving).
  - No regular `patterns` and no emitter; the ring is a death pattern.
- Added `data/patterns/scatterling_ring.tres`: one slow `RING` of 8
  `enemy_round` bullets at speed 120.
- Wired the ring through `EnemyDef.death_pattern`. `EnemyDef` already supports
  the field and `EnemyFactory` adds the existing `DeathBurst` component, so the
  ring fires **on death** (no new code was needed).
- Added `tests/enemies/test_scatterling.gd` with exactly:
  - `test_scatterling_loads_and_builds`
  - `test_scatterling_weaves_in_a_sine`
  - `test_scatterling_releases_a_slow_ring`
- Godot created `tests/enemies/test_scatterling.gd.uid`; it is kept.

## Test results

- `tools/run_tests.sh -gselect=test_scatterling.gd`: 3/3 passed, 42 asserts.
- `tools/run_tests.sh` (whole suite): 125 scripts, 451 tests,
  450 passing, 1 pending (pre-existing HOOK-5A pending test), 10741 asserts.
  No failures.

## Not wired into any stage

No stage/level files were touched, per the ticket.

## Assumptions / notes

- **Decision: death ring.** `EnemyDef.death_pattern` already exists, so the
  Scatterling releases its 8-bullet ring when it dies, not at mid-screen.
- **Sprite key stand-in.** The intended key is `enemy_scatterling`, but that key
  is not yet in `docs/ASSET_CONTRACT.md` and has no art, so the contract test
  (`tests/skins/test_asset_contract.gd`) and level-1 art test would fail. Per the
  ticket's stand-in rule, `sprite_key` uses the closest existing documented key,
  `enemy_weaver` (a sine-wave flyer). Swap it back to `enemy_scatterling` once the
  parallel art lands and the contract lists the key.
- All numbers live in the `.tres` files; no code changes and no new addons.
