# ENM-5: Splitter enemy and DeathSpawn component

## Done

- Added `src/components/death_spawn.gd` (`DeathSpawn`). It connects to the
  sibling `Health.died` signal and releases `count` children once from the
  enemy's death position, fanned vertically around the death point by
  `spread`. Children go through the same world path as `Spawner`: a test
  `spawn_handler` if set, then the GameWorld host's `_spawn_enemy`, then the
  `WorldContext.spawn_root` fallback that attaches hitboxes and registers the
  child in `world.enemies`. `done` flips true on the first death, so the split
  never repeats.
- Recursion guard: after a child is built, if its `Entity.def` is the same
  `EnemyDef` as the owner, the child's `DeathSpawn` child is removed (and
  `refresh_components()` is called), so a def that spawns itself cannot split
  forever.
- Added `EnemyDef.death_spawn: EnemyDef` (default `null`),
  `death_spawn_count: int` (default 0) and `death_spawn_spread: float`
  (default 24 px) in `src/enemies/enemy_def.gd`.
- `EnemyFactory.build` adds a `DeathSpawn` only when `death_spawn` is non-null
  and `death_spawn_count > 0`. It sits after `DeathBurst` and before
  `Spawner`. Enemies without the fields keep the exact component set and
  order they had before.
- Added `data/enemies/splitter.tres`: id `splitter`, hp 3.0 (three darts),
  slow straight `LINEAR` mover at -90 px/s, no own fire patterns, points 250,
  `death_spawn = dart.tres`, count 3, spread 24, `death_vfx =
  explode_medium`.
- Added `tests/enemies/test_splitter.gd` with exactly the three named tests.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_splitter.gd`
  - 1 script, 3 tests, 3 passing, 55 asserts.
- `timeout 900 tools/run_tests.sh`
  - 93 scripts, 355 tests, 355 passing, 4474 asserts.
  - Includes `test_asset_contract.gd` and `test_level_one_art.gd`.

## Assumptions / notes

- **Art key is a fallback.** The intended key is `enemy_splitter`, but that
  key is not in `docs/ASSET_CONTRACT.md` or the level 1 art set yet, and
  `docs/ASSET_CONTRACT.md` is not in this ticket's lease. To keep
  `test_asset_contract.gd` and `test_level_one_art.gd` green, the def uses the
  closest existing medium-enemy key, `enemy_mine`. Switch `sprite_key` to
  `enemy_splitter` once the art and contract entry land.
- **Death timing matches the existing death path.** Like `DeathBurst` and
  `DropOnDeath`, `DeathSpawn` needs one `tick` to learn the `WorldContext`; a
  splitter killed before its first tick would have no world to spawn into.
  Normal play and the tests always tick first.
- The test run's import pass creates untracked `assets/**/*.import` files;
  they were removed afterward so only the ENM-5 files remain in the working
  tree. The `.uid` files Godot generated for the two new `.gd` files are kept.
