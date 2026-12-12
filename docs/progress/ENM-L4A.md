# ENM-L4A — Level 4 enemies A (data only)

## Done

Three new level 4 enemy types, not referenced by any stage or level data:

| Enemy | File | Behaviour |
|---|---|---|
| Rubber Drone | `data/enemies/rubber_drone.tres` | `MoveDef.Kind.SINE` bounce, aimed two-bullet fan every 2.0 s, hp 1.3 × dart |
| Ink Blot | `data/enemies/ink_blot.tres` | slow `MoveDef.Kind.LINEAR` drift left, aimed three-bullet fan every 2.6 s, hp 2.0 × dart |
| Windup Toy | `data/enemies/windup_toy.tres` | `MoveDef.Kind.DASH`: walks left to `stop_x`, one windup, then a single charge; no bullets, hp 2.5 × dart |

Supporting patterns:

- `data/patterns/rubber_drone_shot.tres` — `FAN`, count 2, spread 16°, speed 260, aimed, `enemy_needle`.
- `data/patterns/ink_blot_shot.tres` — `FAN`, count 3, spread 32°, speed 180, aimed, `enemy_round`.

All ids are new and do not reuse an existing enemy or pattern id. Every number lives
in the `.tres` files; no code was added or changed.

Tests: `tests/enemies/test_level4_enemies_a.gd` (plus the generated `.uid`), with the
three contract-named tests:

- `test_level4_a_enemies_load_and_build`
- `test_rubber_drone_is_defined`
- `test_windup_toy_is_defined`

## Sprite keys (assumption)

The intended keys are `enemy_rubber_drone`, `enemy_ink_blot` and `enemy_windup_toy`,
but they are not yet listed in `docs/ASSET_CONTRACT.md` (owned by another ticket), so
`tests/skins/test_asset_contract.gd` would fail on them. Until the art/contract lands,
the defs point at the closest existing documented keys:

| Enemy | Intended key | Temporary key |
|---|---|---|
| Rubber Drone | `enemy_rubber_drone` | `enemy_swarmling` |
| Ink Blot | `enemy_ink_blot` | `enemy_clotter` |
| Windup Toy | `enemy_windup_toy` | `enemy_dart` |

Swap these three `sprite_key` values once the new keys are in the contract and the art
exists. No other change should be needed.

## Test results

- Targeted: `timeout 600 tools/run_tests.sh -gselect=test_level4_enemies_a.gd`
  — 3/3 tests passed, 97 asserts.
- Whole suite: `timeout 900 tools/run_tests.sh`
  — 181 scripts, 705/705 tests passed, 16017 asserts, all green.

Godot reported its usual shutdown leak warnings (61 ObjectDB instances / 7 resources)
after the suite, the same environmental noise seen on a full run; no test failed.

## Left / notes

- Enemies are not wired into a stage (by design).
- Replace the temporary sprite keys when the parallel art bee's keys and the asset
  contract entry land.
- No existing files, tests, assets or data outside the lease were edited.
