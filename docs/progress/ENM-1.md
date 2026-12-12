# ENM-1: Carrier enemy and Spawner component

## Done

- Added `Spawner` (`src/components/spawner.gd`): releases `count` children of
  `enemy_id` every `interval`, capped by `max_alive` (0 = no cap). It stops on
  owner `Health.died` and also guards on `Entity.dead`. Children go through the
  host world's spawn path when one is reachable, and a `spawn_handler`
  `Callable` (signature `(EnemyDef, Vector2, bool) -> Entity`) is available for
  tests and custom hosts.
- `EnemyDef` gained `spawn_id`, `spawn_interval` and `spawn_max` (all off by
  default). `EnemyFactory` adds a `Spawner` only when `spawn_id` is set.
- Added `data/enemies/carrier.tres`: HP 30, slow linear move (-70 px/s), points
  600, always drops a capsule, releases `dart` every 2.5 s with at most 4 alive.
  The sprite reuses the existing `enemy_carrier` key (already documented in
  `docs/ASSET_CONTRACT.md` and present in `assets/level1`), scaled up through
  the logical `size`; no new art key or asset file was requested.
- Added `tests/enemies/test_carrier.gd` with the four named contract tests.

## Tests seen

- `tools/run_tests.sh -gselect=test_carrier.gd`: 4/4 passed, 22 asserts.
- `tools/run_tests.sh` (whole suite): 58 scripts, 229 tests, 229 passing,
  2264 asserts, 0 failing.

## Assumptions and notes

- `WorldContext` has no enemy spawn callable, and it is a shared contract file
  outside this ticket's lease, so it was not edited. The Spawner resolves the
  GameWorld spawn method through `WorldContext.spawn_root.get_parent()` when
  that host exposes `_spawn_enemy`; otherwise it registers a factory-built
  child directly in `WorldContext.enemies` (attaching hitboxes to the combat
  space). A future architecture ticket could promote a public
  `WorldContext.spawn_handler` callable, matching `damage_handler` /
  `pickup_handler`.
- `enemy_carrier` was already in the asset contract and level 1 art set, so no
  new key proposal is needed. If a later ticket wants bespoke carrier art, it
  already exists at the contract key.
- Godot's import pass created untracked `.import` files under `assets/level1`;
  those were removed so the working tree only contains this ticket's files.
