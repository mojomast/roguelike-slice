# ENM-21: Antibody and Tapeworm Head blood enemies

## Done

- Added two data-only blood-level enemies; neither is referenced by a stage.
  - `data/enemies/antibody.tres`: Y-shaped hunter, hp 2.0 (2x a Dart's default
    1.0), `MoveDef.Kind.HOMING_Y` at -100 px/s with a slow homing rate of 1.0,
    fires `antibody_dart.tres` every 2.2 s after a 0.9 s delay.
  - `data/enemies/tapeworm_head.tres`: hp 5.0 (5x a Dart), no patterns, wide
    `MoveDef.Kind.SINE` weave (amplitude 80, frequency 0.5 Hz, -120 px/s), and
    a `DropTable` that always rolls a medal (`medal_chance = 1.0`, no capsule
    chance).
- Added `data/patterns/antibody_dart.tres`: one aimed needle bullet at 320 px/s.
- Added the three named contract tests in
  `tests/enemies/test_blood_enemies_b32.gd`:
  - `test_b32_blood_enemies_load_and_build`
  - `test_antibody_homes_and_fires_darts`
  - `test_tapeworm_head_is_tough_and_weaves`

## Test results

- Selected run: `timeout 600 tools/run_tests.sh -gselect=test_blood_enemies_b32.gd`
  - 1 script, 3 tests, 3 passing, 77 asserts.
- Whole suite: `timeout 900 tools/run_tests.sh`
  - 138 scripts, 517 tests, 517 passing, 12576 asserts, exit 0.

## Assumptions / notes

- Intended sprite keys are `enemy_antibody` and `enemy_tapeworm_head` (parallel
  art work), but those keys are not yet in `docs/ASSET_CONTRACT.md`, which
  `tests/skins/test_asset_contract.gd` enforces against every enemy `.tres`.
  Per the ticket's fallback rule, the shipped data uses the closest existing
  keys: `enemy_stalker` for the Antibody and `enemy_weaver` for the Tapeworm
  Head. Swap the two `sprite_key` values once the contract lists the intended
  keys and the art lands.
- "Rewards a medal like other tough enemies" was implemented through the
  existing opt-in `DropTable.medal_chance`; a guaranteed roll was chosen so the
  tough head visibly pays out.
- The first import pass created untracked `*.import` files for pre-existing
  `assets/` art. They are not part of this ticket and were left untracked.
