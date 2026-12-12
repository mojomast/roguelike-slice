# ENM-24: Lymph Node and Prion (data only)

## Done

- `data/enemies/lymph_node.tres`: a slow, swollen holdout. HOVER movement
  (velocity -140 px/s, stop_x 1120, amplitude 12, frequency 0.5) parks it
  around its stop point with only a small wobble. hp 3.0 (3x a dart), hitbox
  radius 19, 200 points, `enemy_clotter` placeholder art, `explode_small`
  death VFX. One pattern slot, `fire_interval` 2.5 s and `fire_delay` 1.6 s.
- `data/patterns/lymph_burst.tres`: a slow eight-bullet RING (120 px/s) using
  the existing `enemy_round` bullet.
- `data/enemies/prion.tres`: a tiny fast folded-protein shard (26x22, hitbox
  radius 7), hp 1.0 (a dart), 60 points, no bullets and no death volley. SINE
  movement at -320 px/s with amplitude 20 and frequency 1.6, so pairs spawned
  together keep a constant vertical gap and weave on the same phase.
- `tests/enemies/test_blood_enemies_b40.gd`: the three named contract tests.
- Neither enemy is referenced by any stage or level data; they ship as data
  only, and no files outside the lease were touched.

## Sprite keys

The intended art keys are `enemy_lymph_node` and `enemy_prion`, but neither is
documented in `docs/ASSET_CONTRACT.md` (not in this ticket's lease) and the art
has not landed yet. `tests/skins/test_asset_contract.gd` and
`tests/levels/test_level_one_art.gd` would therefore fail on an
undocumented/unresolved key. Per the ticket note, both defs point at the
closest existing keys for now:

- Lymph Node: `enemy_clotter` (intended `enemy_lymph_node`).
- Prion: `enemy_swarmling` (intended `enemy_prion`).

Swap them once the parallel art ticket documents and draws the new keys.

## Test results

- Targeted: `timeout 600 tools/run_tests.sh -gselect=test_blood_enemies_b40.gd`
  -> 3/3 tests passed, 84 asserts, 0.398 s.
- Full suite: `timeout 900 tools/run_tests.sh`
  -> 167 scripts, 663 tests, 663 passing, 15,315 asserts, 0 failing (71.78 s).
- The suite still prints its usual "ObjectDB instances leaked / resources still
  in use at exit" warnings; no test failures.

## Assumptions

- "hp ~3x a dart" and "about a dart" mean multiples of `DART.hp` (1.0), so the
  Lymph Node is 3.0 and the Prion is 1.0.
- "stationary-ish" is the existing HOVER mover with a small amplitude, which
  holds the node near stop_x without new movement code (`move_def.gd` is
  outside the lease).
- "gentle sine" is the existing SINE mover with a low amplitude and a moderate
  frequency; both members of a pair share the phase, so the loose spacing is a
  spawn-time offset.
- The import pass generated untracked `*.import` files for existing art and
  `test_results/`. They are Godot/test metadata, not authored changes, and are
  not part of this ticket.

## Left

- Wire both defs into a level 3 stage once an ENM stage-hookup ticket exists.
- Replace the placeholder sprite keys when the new art is documented and drawn.
