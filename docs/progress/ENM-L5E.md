# ENM-L5E — Level 5 enemy trio E (data only)

## Done

- Added three data-only level 5 enemies, none wired into a stage:
  - `data/enemies/marrow_pump.tres` — "Marrow Pump" (id `marrow_pump`): parks
    with `STOP_AND_GO` and pulses a 5-bullet ring every 3.0 s. HP 3.5x a dart.
  - `data/enemies/slag_spitter.tres` — "Slag Spitter" (id `slag_spitter`):
    crawls on a slow low sine and spits a slow aimed 3-way every 2.6 s. HP 2x a
    dart. Its `enemy_curve` bullets arc via `turn_rate`.
  - `data/enemies/synapse_node.tres` — "Synapse Node" (id `synapse_node`):
    hovers in a small circle and fires a fast aimed single shot every 1.9 s.
    HP 1.5x a dart. Reuses `sniper_shot.tres`.
- Added the two requested patterns:
  - `data/patterns/marrow_pump_shot.tres` — `RING`, 5 bullets, speed 125.
  - `data/patterns/slag_spitter_shot.tres` — aimed `FAN`, 3 bullets,
    spread 30 degrees, speed 155, using the arcing `enemy_curve` bullet.
- Added `tests/enemies/test_level5_enemies_e.gd` with exactly the named tests:
  - `test_level5_e_enemies_load_and_build`
  - `test_marrow_pump_is_defined`
  - `test_synapse_node_is_defined`
- No existing tests, asset, data/art, level, music or out-of-lease file edited.

## Test results

- Targeted: `timeout 600 tools/run_tests.sh -gselect=test_level5_enemies_e.gd`
  - 3/3 tests passed, 121 asserts.
- Whole suite: `timeout 900 tools/run_tests.sh`
  - 215 scripts, 813 tests: 812 passing, 1 pending/risky
    (`tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu`,
    "RenderingDevice is not available" — pre-existing GPU-only pending test),
    19038 asserts. No failures.

## Assumptions / notes

- **Sprite keys are borrowed.** The intended keys are `enemy_marrow_pump`,
  `enemy_slag_spitter` and `enemy_synapse_node`. They are not yet in
  `docs/ASSET_CONTRACT.md` (out of this ticket's lease), and
  `tests/skins/test_asset_contract.gd` requires every key in use to be
  documented. Following the ENM-L5A precedent and the ticket's sprite-key note,
  the defs borrow the closest shipped keys until the art and contract entry
  land:
  - Marrow Pump -> `enemy_marrow_turret`
  - Slag Spitter -> `enemy_vein_crawler`
  - Synapse Node -> `enemy_orbiter`
- The Slag Spitter is data-only, so "crawler" is expressed as a slow low sine
  flight; it has no bespoke ground scene. Wiring it to a floor is a later
  stage ticket.
- Synapse Node uses `HOVER`, whose existing movement recipe gives the requested
  small circling drift.
- Godot's first import pass created untracked `*.import` files under existing
  asset folders; those are import artifacts outside this lease and are not part
  of the intended diff.

## Left

- Art bee: draw the three intended sprite keys.
- A contract/stage ticket to document the keys and place these enemies in a
  level 5 stage.
