# ENM-25: Neutrophil and Thrombus blood enemies

## Done

Data-only blood enemies, not wired into any stage:

- `data/enemies/neutrophil.tres` — quick HOMING_Y darter (velocity -420,0,
  homing_rate 1.2) that carries `neutrophil_spit` every 1.6 s after a 0.5 s
  delay. hp 1.2 (1.2x a dart), 150 points.
- `data/patterns/neutrophil_spit.tres` — FAN of 2 aimed `enemy_needle` bullets,
  10 deg spread, speed 500 (fast).
- `data/enemies/thrombus.tres` — LINEAR crawler at -65 px/s, no patterns and no
  emitter, hp 6.0 (6x a dart), 600 points, 28 px hitbox, `explode_medium`
  death VFX.
- `tests/enemies/test_blood_enemies_b43.gd` — the three named contract tests:
  `test_b43_blood_enemies_load_and_build`,
  `test_neutrophil_spits_a_fast_aimed_pair`,
  `test_thrombus_is_a_slow_heavy_blocker`.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_blood_enemies_b43.gd`
  — 3 tests, 3 passing, 72 asserts, 0 failing.
- `timeout 900 tools/run_tests.sh` — 176 scripts, 690 tests, 690 passing,
  0 failing, 15733 asserts, ~63 s.
- Also checked `-gselect=test_asset_contract.gd` (4 tests) and
  `-gselect=test_level_one_art.gd` (4 tests): both pass after the sprite-key
  fallback below.

## Sprite keys and assumptions

The intended keys are `enemy_neutrophil` and `enemy_thrombus`. The parallel
art has not landed, and `docs/ASSET_CONTRACT.md` is not in this ticket's lease,
so `tests/skins/test_asset_contract.gd` rejected the undocumented keys
(failure log: "contract documents enemy_neutrophil / enemy_thrombus").
Per the ticket's sprite-key rule, the shipped defs use the closest existing
documented keys until the art lands:

- Neutrophil: `sprite_key = "enemy_plasma_cell"` (intended `enemy_neutrophil`)
- Thrombus: `sprite_key = "enemy_clotter"` (intended `enemy_thrombus`)

When the art bee lands the two new keys, a follow-up ticket can rename the
sprite keys and add their rows to `docs/ASSET_CONTRACT.md`; no gameplay change
is needed.

Other assumptions: HOMING_Y (not DASH) reads as the "shallow curve"; the
neutrophil curve uses homing_rate 1.2 so it steers without snapping onto the
player's lane. Thrombus points (600) are above 2x the Clotter's 250 to read as
"worth a lot of score".

## Left

Nothing for the ticket contract. Only the intended sprite-key swap remains,
blocked on the art contract file not being in this lease.

## Files changed

- `data/enemies/neutrophil.tres`
- `data/enemies/thrombus.tres`
- `data/patterns/neutrophil_spit.tres`
- `tests/enemies/test_blood_enemies_b43.gd`
- `tests/enemies/test_blood_enemies_b43.gd.uid`
- `docs/progress/ENM-25.md`
