# RUN-2: seeded elite enemies

## Done

- `src/stage/stage_director.gd`
  - Added `ELITE_BASE_CHANCE = 0.08` and `ELITE_CHANCE_CAP = 0.25`, plus
    `elite_chance_for_rank()` (`clampf(base * rank, 0, cap)`; rank 0 = 0).
  - `build_schedule()` creates a child RNG with `rng.child("elite")` and rolls
    one elite chance per spawn. The parent RNG still only feeds the existing
    jitter draw and the mirror draw, so old schedules are unchanged.
  - A flagged spawn entry carries `elite = true`; non-elites omit the key and
    read as false through `entry.get("elite", false)`.
  - Bosses are untouched: `build_schedule()` only expands wave spawns, and the
    boss/mid-boss requests never pass through it.
- `src/enemies/enemy_factory.gd`
  - `build(def, at, mirror = false, elite = false)`.
  - Elite: `hp * 1.8`, `points * 2.5` (rounded to int), and the sprite tint is
    multiplied by `ELITE_TINT` (warm gold `Color(1.0, 0.84, 0.42)`).
  - Nothing else changes: hitbox, emitter patterns, drop table, mover and
    death behaviour come from the same `EnemyDef`.
- `tests/stage/test_elites.gd` (new, with the `.uid` Godot generated):
  - `test_no_elites_at_rank_zero`
  - `test_elite_rate_grows_with_rank_and_is_seeded`
  - `test_elite_has_more_hp_and_score_and_tint`

## Test results (ran locally)

- `timeout 600 tools/run_tests.sh -gselect=test_elites.gd`
  - 3/3 tests passed, 473 asserts.
- `timeout 900 tools/run_tests.sh`
  - 98 scripts, 370/370 tests passed, 8662 asserts, ~62.7 s.
  - The engine still prints its usual exit-time ObjectDB/resource leak warning;
    no test failures.

## Left / assumptions

- `src/core/game_world.gd` is not in this ticket's file lease. Its
  `_spawn_enemy()` handler still calls `EnemyFactory.build(def, at, mirror)`
  with the default `elite = false`, so the schedule's elite flag is not yet
  forwarded through the `spawn_requested` signal to the factory. `build()` is
  ready for that optional argument; wiring it (a signal argument or an
  owner-approved equivalent) needs a ticket that owns `game_world.gd`.
  Adding a sixth `spawn_requested` argument here would also break the
  read-only tests that connect five-argument lambdas.
- The elite roll is per spawn, including pincer rear members and rank-added
  extra members.
- Verified determinism: after `build_schedule()` the parent RNG produces the
  same values as a reference RNG advanced only by the old jitter/mirror draws,
  so `rng.child("elite")` does not perturb existing schedules.
