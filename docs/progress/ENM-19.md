# ENM-19 progress: blood-level enemy data (Marrow Turret, Plasma Cell)

## Done

- **`data/enemies/marrow_turret.tres`** (`EnemyDef`):
  - `id = &"marrow_turret"`, display name `"Marrow Turret"`.
  - Ground/ceiling turret like `turret.tres`: `move.kind = SCROLL` (`kind = 4`),
    size `44x40`, hitbox radius `18`, points `200`.
  - `hp = 3.0` (about 3x a dart's `1.0`).
  - Fires `marrow_shards.tres` every `1.6 s` (`fire_delay = 0.8`,
    `telegraph = 0.3`), `explode_medium` death VFX, no drop.
- **`data/patterns/marrow_shards.tres`** (`PatternDef`):
  - `id = &"marrow_shards"`, `FAN`, `count = 3`, `spread_deg = 26.0`.
  - Fast bone shards: `speed = 340.0`, `aimed = true`, uses the existing
    `data/bullets/enemy_needle.tres` tracer.
- **`data/enemies/plasma_cell.tres`** (`EnemyDef`):
  - `id = &"plasma_cell"`, display name `"Plasma Cell"`.
  - Tiny fast fodder: size `24x24`, hitbox radius `7`, points `25`.
  - `hp = 0.5` (below a dart), no patterns (no Emitter), no drop.
  - `SINE` weave with `velocity.x = -360`, `amplitude = 48`,
    `frequency = 2.8` so cells arrive faster and wider than swarmlings.
- Both defs are **data only**; no stage waves were changed.
- **`tests/enemies/test_blood_enemies_b30.gd`** (and Godot-generated `.uid`)
  with exactly the named contract tests:
  - `test_b30_blood_enemies_load_and_build`
  - `test_marrow_turret_fires_bone_shards`
  - `test_plasma_cells_come_in_fast_groups`

## Sprite keys and the parallel art

The intended keys are `enemy_marrow_turret` and `enemy_plasma_cell`, but they
are not yet in `docs/ASSET_CONTRACT.md` (not owned by this ticket), so a new key
would fail `tests/skins/test_asset_contract.gd::test_contract_lists_every_key_in_use`
and possibly `tests/levels/test_level_one_art.gd`. Following the ticket's
fallback note, the shipped `.tres` files use the closest existing keys:

- Marrow Turret -> `enemy_turret` (same turret silhouette).
- Plasma Cell -> `enemy_swarmling` (tiny weaving fodder).

Switch each `sprite_key` to the intended key once the art bee lands the sprites
and the contract lists them.

## Test results observed

- `timeout 900 tools/run_tests.sh -gselect=test_blood_enemies_b30.gd`
  - 1 script, **3/3 tests passing**, 71 asserts.
- `timeout 900 tools/run_tests.sh`
  - **130 scripts, 472/472 tests passing**, 11770 asserts (70.9 s).
- Godot emitted the usual end-of-run leak/resource warnings after the suite;
  no test failed.

## What is left

- Art: render `enemy_marrow_turret` and `enemy_plasma_cell`, add them to
  `docs/ASSET_CONTRACT.md`, then update the two `sprite_key` values.
- Stage hookup: this ticket intentionally does not place either enemy in
  `stage_3`; that belongs to a later wave/hookup ticket.

## Assumptions and notes

- No existing test blocked this ticket and none were edited.
- The Marrow Turret keeps `turret.tres`'s scrolling move without a non-zero
  velocity, so it simply rides the stage scroll; the test starts it at
  `x = 1000` and confirms two volleys before it leaves the screen.
- All generated `assets/**/*.import` sidecars from the first import pass were
  removed afterwards, leaving only the assigned files in `git status`.
