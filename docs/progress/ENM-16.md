# ENM-16: Sentinel enemy (data only)

## Done

- Added `data/enemies/sentinel.tres`: id `sentinel`, display name "Sentinel",
  hp 8.0 (8x a dart), hitbox radius 24, points 800, `explode_medium` death VFX.
  Move: `STOP_AND_GO` to `stop_x` 1000 (right third), `hold_time` 7.0 s with a
  slow vertical weave, then `exit_velocity` -220.
- Added `data/patterns/sentinel_triple.tres`: aimed `FAN`, count 3,
  `spread_deg` 30 (about 15 degrees between neighbours), speed 230,
  bullet `enemy_round`.
- Added `tests/enemies/test_sentinel.gd` with the three named contract tests:
  `test_sentinel_loads_and_builds`, `test_sentinel_hovers_in_place`,
  `test_sentinel_fires_aimed_triples`.
- Godot generated `tests/enemies/test_sentinel.gd.uid`; kept for the diff.
- Nothing is wired into a stage or level.

## Test results

- `tools/run_tests.sh -gselect=test_sentinel.gd`: 3/3 passing, 52 asserts.
- `tools/run_tests.sh` (whole suite): 123 scripts, 445 tests, 444 passing,
  1 pre-existing pending/risky test (`tests/levels/test_stage_1_b18_hookup.gd`,
  documented in HOOK-5A). No failures.

## Assumptions / notes

- HOVER never leaves its stop position, so the spec's fallback was used:
  `STOP_AND_GO` with a long 7 s hold and a slow weave, which parks in the
  right third and then exits left.
- Intended sprite key is `enemy_sentinel`, but there is no art yet and
  `docs/ASSET_CONTRACT.md` (not in this ticket's lease) does not list that key.
  To keep the asset-contract and level-1 art tests green, the shipped
  `sprite_key` is the closest existing key, `enemy_sniper`. Swap it to
  `enemy_sentinel` once the art and contract entry land.
- The pattern reuses the existing `data/bullets/enemy_round.tres` bullet.
- Generated `.import` files from the first import pass were removed; only the
  files above (plus the `.uid`) remain as changes.
