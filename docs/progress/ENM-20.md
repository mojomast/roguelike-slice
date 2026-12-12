# ENM-20: two more blood-level enemy types (data only)

## Done

- `data/enemies/bile_spitter.tres`: slow drifting sac (SINE, velocity -60 px/s,
  amplitude 24, frequency 0.5), hp 2.5 (2.5x a dart), fires
  `data/patterns/bile_glob.tres` every 2.0 s after a 1.0 s delay with a 0.4 s
  telegraph. 250 points, hitbox radius 22, `explode_medium` death VFX.
- `data/patterns/bile_glob.tres`: aimed FAN of 2 slow (150 px/s) globs with a
  narrow 16 degree spread. The glob is an inline `BulletDef` (radius 8, visual
  30x30) tinted amber `Color(1, 0.72, 0.18, 1)`; placeholder key
  `bullet_enemy_big`.
- `data/enemies/platelet_mine.tres`: slow floating mine like `mine.tres`
  (SINE, velocity -40 px/s, amplitude 18, frequency 0.6), hp 1.0 (one dart),
  100 points, hitbox radius 16, `explode_small` death VFX.
- `data/patterns/platelet_burst.tres`: 8-way RING of small `enemy_violet`
  bullets at 85 px/s, fired once on death through `DeathBurst`.
- `tests/enemies/test_blood_enemies_b31.gd`: the three named contract tests.
- Neither enemy is referenced by any stage or level data; they ship as data only.

## Sprite keys

The intended art keys are `enemy_bile_spitter` and `enemy_platelet_mine`, but
neither is documented in `docs/ASSET_CONTRACT.md` (not in this ticket's lease)
and the art has not landed yet, so `tests/skins/test_asset_contract.gd` would
fail on an undocumented key. Per the ticket note, both defs point at the closest
existing keys for now:

- Bile Spitter: `enemy_brood_pod` (intended `enemy_bile_spitter`).
- Platelet Mine: `enemy_mine` (intended `enemy_platelet_mine`).

Swap them once the parallel art ticket documents and draws the new keys.

## Test results

- Targeted: `timeout 600 tools/run_tests.sh -gselect=test_blood_enemies_b31.gd`
  -> 3/3 tests passed, 88 asserts.
- Full suite: `timeout 900 tools/run_tests.sh`
  -> 135 scripts, 488 tests, 488 passing, 12,163 asserts, 0 failing (72.63 s).
- Godot still prints the usual "ObjectDB instances leaked / resources still in
  use at exit" warnings that the suite already had; no test failures.

## Assumptions

- "hp ~2.5x a dart" means `DART.hp` (1.0), so Bile Spitter hp is 2.5.
- "hp about a dart" means Platelet Mine hp is 1.0.
- The glob's amber colour is data on the inline bullet; no new bullet file was
  in the lease, so it lives inside `bile_glob.tres`.
- The import pass generated untracked `*.import` files for the existing
  `assets/` art. They are Godot import metadata, not authored changes, and were
  left untouched.
