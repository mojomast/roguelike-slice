# ENM-L4D — Level 4 enemies D (data only)

## Done

Three new level 4 enemy types, not referenced by any stage or level data:

| Enemy | File | Behaviour |
|---|---|---|
| Pencil Dart | `data/enemies/pencil_dart.tres` | `MoveDef.Kind.HOMING_Y`: fast left dive that levels out on the player's lane, one aimed shot on the pass, hp 1.1 × dart |
| Sticker Swarm | `data/enemies/sticker_swarm.tres` | slow `MoveDef.Kind.SINE` drift left in a loose weave, no bullets, hp 1.0 × dart |
| Eraser Block | `data/enemies/eraser_block.tres` | `MoveDef.Kind.STOP_AND_GO`: parks mid-screen and fires a slow three-way fan every 3.2 s, hp 3.5 × dart |

Supporting patterns:

- `data/patterns/pencil_dart_shot.tres` — `SINGLE`, count 1, speed 380, aimed, `enemy_needle`.
- `data/patterns/sticker_swarm_shot.tres` — `FAN`, count 3, spread 28°, speed 150, aimed, `enemy_round`.

All ids are new and do not reuse an existing enemy or pattern id. Every number lives
in the `.tres` files; no gameplay code was added or changed.

## Pattern allocation (assumption)

The spec gives the Sticker Swarm no bullets but still asks for
`sticker_swarm_shot.tres` for the shooters, and says the third enemy may reuse one.
The Pencil Dart has its own single aimed shot. The Eraser Block needs a slow
three-way fan and there is no `eraser_block_shot.tres` in the lease, so it reuses
`sticker_swarm_shot.tres` for its fan. The Sticker Swarm itself stays bulletless
(`patterns` empty, no Emitter), as specified.

## Sprite keys (assumption)

The intended keys are `enemy_pencil_dart`, `enemy_sticker_swarm` and
`enemy_eraser_block`, but they are not yet listed in `docs/ASSET_CONTRACT.md`
(owned by another ticket), so `tests/skins/test_asset_contract.gd` would fail on
them. Until the art/contract lands, the defs point at the closest existing
documented keys, following the ENM-L4A precedent:

| Enemy | Intended key | Temporary key |
|---|---|---|
| Pencil Dart | `enemy_pencil_dart` | `enemy_dart` |
| Sticker Swarm | `enemy_sticker_swarm` | `enemy_swarmling` |
| Eraser Block | `enemy_eraser_block` | `enemy_marrow_turret` |

Swap these three `sprite_key` values once the new keys are in the contract and the
art exists. No other change should be needed.

## Test results

- Targeted: `timeout 600 tools/run_tests.sh -gselect=test_level4_enemies_d.gd`
  — 3/3 tests passed, 94 asserts.
- Whole suite: `timeout 900 tools/run_tests.sh`
  — 201 scripts, 770/770 tests passed, 17523 asserts, all green.

Godot reported its usual shutdown leak warnings (63 ObjectDB instances / 8 resources)
after the suite; no test failed.

Tests live in `tests/enemies/test_level4_enemies_d.gd` (plus the generated `.uid`)
with the three contract-named functions:

- `test_level4_d_enemies_load_and_build`
- `test_pencil_dart_is_defined`
- `test_eraser_block_is_defined`

## Left / notes

- Enemies are not wired into a stage (by design).
- Replace the temporary sprite keys when the parallel art bee's keys and the asset
  contract entry land.
- No existing files, tests, assets or data outside the lease were edited.
