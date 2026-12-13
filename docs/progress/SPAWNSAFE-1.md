# SPAWNSAFE-1 — Fair enemy spawn points

## Done

- `src/stage/spawn_safety.gd`: new standalone `class_name SpawnSafety`
  (`extends RefCounted`, all static, no Node tree, no autoload/scene edits).
  - API: `pick(rng: RandomNumberGenerator, arena: Rect2, player_pos: Vector2,
    player_vel: Vector2, count: int, min_dist: float = MIN_DIST) -> Array[Vector2]`
    and `is_safe(point, arena, player_pos, player_vel, min_dist) -> bool`.
  - Every accepted point is inside `arena` shrunk by `EDGE_MARGIN` on each side,
    at least `min_dist` from the player and from the player's
    `player_pos + player_vel * LOOKAHEAD_S` future position, and at least
    `SEPARATION` from the other points already picked.
  - At most `MAX_TRIES` candidate draws per requested point. When none
    qualifies it falls back to the arena corner farthest from the player,
    preferring a corner that also keeps `SEPARATION` from earlier fallbacks
    (ties keep corner order, so the fallback is deterministic).
  - All tuning lives in consts at the top: `MIN_DIST` 140, `EDGE_MARGIN` 48,
    `LOOKAHEAD_S` 0.75, `SEPARATION` 90, `MAX_TRIES` 24.
  - Determinism: the only randomness is `rng.randf_range`; no global RNG, no
    `Time.get_ticks`, no `randomize()`. Degenerate/undersized arenas clamp the
    margin and keep a non-negative inner size.
- `tests/stage/test_spawn_safety.gd`: the four named contract tests.
  - `test_spawns_respect_min_distance_from_player`
  - `test_spawns_stay_inside_arena`
  - `test_fallback_when_no_safe_point`
  - `test_pick_is_deterministic_for_seed`
- `.uid` files for both new `.gd` files were produced by the Godot import pass
  and are kept for the diff.

## Test results

- Targeted:
  `timeout 600 tools/run_tests.sh -gselect=test_spawn_safety.gd`
  -> 1 script, 4/4 tests passed, 99 asserts, 0.414 s.
- Whole suite: `timeout 900 tools/run_tests.sh`
  -> 310 scripts, 1270 tests, 1267 passing, 3 pending/risky (the Neon Storm
  GPU tests report `RenderingDevice is not available` headless), 0 failures,
  54526 asserts, 556 s. `tests/stage/test_spawn_safety.gd` ran 4/4 with
  0 failures. The JUnit report shows `failures="0"` for every suite.

## Assumptions / notes

- `is_safe` checks arena margin plus the two distance rules. Point-to-point
  `SEPARATION` is enforced by `pick`, since it needs the already-chosen set.
- The fallback is intentionally allowed to violate the distance rules; it is
  the "nothing qualifies" answer. Its first point is always the corner
  farthest from the player, as specified.
- `EDGE_MARGIN` uses an inclusive bounds check so fallback corners exactly on
  the shrunk edge count as inside.
- SPAWNSAFE-1 is wiring-free by contract: nothing creates or calls
  `SpawnSafety` yet; a later WIRE ticket owns that.
- No existing files were edited. No art, data, scene or project settings were
  touched. No new dependencies.
