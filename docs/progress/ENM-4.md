# ENM-4: Mine enemy and DeathBurst component

## Done

- Added `src/components/death_burst.gd` (`DeathBurst`). It connects to the
  sibling `Health.died` signal and fires its exported `PatternDef` once from
  the enemy's position, through `PatternRunner.fire` (the same call `Emitter`
  uses), so there is no duplicate bullet code. The `WorldContext` is cached in
  `tick` exactly like `DropOnDeath`; `done` flips true on the first death and
  the volley can never repeat.
- Added `EnemyDef.death_pattern: PatternDef` (default `null`) in
  `src/enemies/enemy_def.gd`.
- `EnemyFactory.build` adds a `DeathBurst` child only when `death_pattern` is
  non-null. Enemies without it keep the exact component set and order they had
  before (the new block is a no-op for them).
- Added `data/patterns/mine_burst.tres`: `RING`, 8 bullets, 90 px/s
  (`enemy_round`).
- Added `data/enemies/mine.tres`: id `mine`, `sprite_key = "enemy_mine"`,
  hp 3, points 120, hitbox 16, `SINE` move drifting left at -40 px/s with an
  18 px / 0.6 Hz bob, no own fire `patterns`, `death_pattern = mine_burst`,
  `death_vfx = explode_medium`.
- Added `tests/enemies/test_mine.gd` with exactly the three named tests.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_mine.gd`
  - 1 script, 3 tests, 3 passing, 39 asserts.
- `timeout 900 tools/run_tests.sh`
  - 87 scripts, 338 tests, 338 passing, 4211 asserts.
  - Same run also covers the whole-run sims and `test_autopilot_v2.gd` seeds
    0..7; all green.

## Assumptions / notes

- **Art key is already real.** `assets/level1/enemies/enemy_mine.png` exists
  and `data/art/level1_keys.tres` already declares its strip/flash frames, and
  `docs/ASSET_CONTRACT.md` already lists `enemy_mine`. So `sprite_key` stays
  `enemy_mine`; no fallback key was needed.
- **Death-burst timing follows the existing death-signal path.** The component
  needs one `tick` to learn the world, like `DropOnDeath`; an enemy killed in
  the same frame it spawns (before its first tick) would have no world to fire
  into. Normal play and the tests always tick first.
- **Component order.** `DeathBurst` is inserted after the default components
  (and scene contents) and before `Spawner`, matching the additive style of
  `Spawner`.
- The test run's import pass creates untracked `assets/level1/**/*.import`
  files; they were removed afterward so only the ENM-4 files remain in the
  working tree. The `.uid` files Godot generated for the two new `.gd` files
  are kept.
