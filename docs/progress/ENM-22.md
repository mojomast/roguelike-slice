# ENM-22: two more blood-level enemy types (data only)

## Done

- `data/enemies/sickle_cell.tres`: a curved crescent cell that drifts left on a
  slow, wide SINE arc (velocity -190 px/s, amplitude 72, frequency 0.6). hp 1.5
  (1.5x a dart), hitbox radius 12, 125 points, soft red tint, `explode_small`
  death VFX. It carries one pattern slot and fires every 2.0 s after a 0.8 s
  delay.
- `data/patterns/sickle_slash.tres`: aimed five-bullet FAN (36 degree spread)
  at 260 px/s using the existing curving `enemy_curve` bullet, so the volley
  opens into a short crescent.
- `data/enemies/parasite.tres`: tiny wriggling fodder (24x20, hitbox radius 7)
  with hp 0.6 (below a dart), 40 points and no bullets. It flies left at
  300 px/s and weakly homes vertically (HOMING_Y, rate 0.35, about 21 px/s).
  Large, loose swarms come from stage spawners, not from the def itself.
- `tests/enemies/test_blood_enemies_b35.gd`: the three named contract tests.
- Neither enemy is referenced by any stage or level data; they ship as data only.

## Sprite keys

The intended art keys are `enemy_sickle_cell` and `enemy_parasite`, but neither
is documented in `docs/ASSET_CONTRACT.md` (not in this ticket's lease) and the
art has not landed yet, so `tests/skins/test_asset_contract.gd` and
`tests/levels/test_level_one_art.gd` would fail on an undocumented/unresolved
key. Per the ticket note, both defs point at the closest existing keys for now:

- Sickle Cell: `enemy_hornet` (intended `enemy_sickle_cell`).
- Parasite: `enemy_swarmling` (intended `enemy_parasite`).

Swap them once the parallel art ticket documents and draws the new keys.

## Test results

- Targeted: `timeout 600 tools/run_tests.sh -gselect=test_blood_enemies_b35.gd`
  -> 3/3 tests passed, 97 asserts, 0.396 s.
- Full suite: `timeout 900 tools/run_tests.sh`
  -> 149 scripts, 554 tests, 554 passing, 13,348 asserts, 0 failing (75.50 s).
- The suite still prints its usual "ObjectDB instances leaked / resources still
  in use at exit" warnings; no test failures.

## Assumptions

- "hp ~1.5x a dart" means `DART.hp` (1.0), so Sickle Cell hp is 1.5.
- "drifts in an arc" is the existing SINE mover with a wide, slow amplitude;
  no new movement kind was needed (and `move_def.gd` is outside the lease).
- "homes weakly" is `HOMING_Y` with a low rate, which steers toward the
  player's lane without changing the leftward entry speed.
- The import pass generated untracked `*.import` files for existing art and
  `test_results/`. They are Godot/test metadata, not authored changes, and are
  not part of this ticket.

## Left

- Wire the two defs into a level 3 stage once an ENM stage-hookup ticket exists.
- Replace the placeholder sprite keys when the new art is documented and drawn.
