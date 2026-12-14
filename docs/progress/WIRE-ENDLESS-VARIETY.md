# WIRE-ENDLESS-VARIETY progress

## Done

- Added `src/run/endless_pool.gd` (`class_name EndlessPool`, static funcs only,
  no scene access):
  - `pick_enemy_ids(wave_index, rng_value)`: 1-based waves. Waves 1-2 return an
    empty array (the existing grunt-only path). Wave 3 adds the swarm variants,
    wave 6 the heavies, wave 9 the elites. Unlocked tiers are round-robined so a
    small wave still meets one of each tier; each tier is rotated by the 0..1
    roll so the pick is deterministic per roll.
  - `pick_boss_path(wave_index)`: boss waves are every 5th wave. Every second
    boss wave (10th, 20th, ...) returns
    `res://data/bosses/twin_lattice.tres`; other waves return `""` so the
    caller keeps the stage boss.
  - `all_ids()`: every variant id the pool can return.
- Wired `src/run/run_meta.gd`:
  - `start_endless` seeds a dedicated meta `RandomNumberGenerator` with
    `SeededRng.derive(run_seed, "endless-variety")`; the gameplay `SeededRng`
    stream used by sectors is never touched and the global RNG is never used.
  - `_spawn_wave` keeps the existing count/position logic, picks ids once per
    wave from `EndlessPool`, loads each `EnemyDef` from
    `res://data/enemies/<id>.tres`, and falls back to the stage grunt when the
    id list is empty or a file is missing.
  - Boss requests go through `_spawn_endless_boss`, which honours
    `EndlessPool.pick_boss_path` and falls back to the stage boss (and then to a
    wave spawn) when needed.
  - Normal campaign runs are unchanged: all new work sits behind endless-only
    paths.
- Added `tests/run/test_endless_pool.gd` with the five named tests:
  `test_early_waves_are_grunt_only`,
  `test_later_waves_unlock_variants_in_order`,
  `test_every_pool_id_has_an_enemy_file`,
  `test_second_boss_wave_picks_twin_lattice`,
  `test_pick_is_deterministic`.

## Test results (all `timeout 600 tools/run_tests.sh -gselect=...`)

| File | Tests | Result |
|---|---|---|
| tests/run/test_endless_pool.gd | 5 | all pass (136 asserts) |
| tests/run/test_endless_director.gd | 4 | all pass |
| tests/run/test_run_loop_wiring.gd | 7 | all pass (2 pre-existing benign `!is_inside_tree()` teardown errors) |
| tests/skins/test_asset_contract.gd | 4 | all pass |
| tests/levels/test_level_one_art.gd | 16 | all pass |
| tests/boss/test_boss_parts.gd | 4 | all pass |

The full GUT suite was not run locally (velocity rule); GitHub CI on ubuntu and
windows is the full-suite gate.

## Assumptions

- `EndlessPool` wave numbers are 1-based (`EndlessDirector.wave_index + 1`),
  matching the ticket wording "waves 1-2", "wave 3", "wave 6", "wave 9".
- An empty `pick_enemy_ids` result means "grunt only", so the pool does not need
  to know the stage-specific grunt id.
- `pick_boss_path` returns `""` to mean "keep the stage boss"; only the Twin
  Lattice override is a path.
- Variants come from existing enemy data, so no new sprite keys were introduced;
  the asset contract and level-1 art tests still pass unchanged.

## Left

- Nothing outstanding in this ticket's files. Full-suite CI is the remaining
  acceptance gate.
