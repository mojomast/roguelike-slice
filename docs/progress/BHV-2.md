# BHV-2: three standalone enemy behaviours

## Done

- Added three pure state machines under `src/enemies/behaviors/`, each
  `extends RefCounted` and free of node-tree, time, RNG and asset access:
  - `SniperOrbitBehavior`: circles the player at `preferred_radius` with
    `orbit_period`, fires a `fire` intent every `fire_interval` seconds.
  - `CurveDiveBehavior`: quadratic Bezier from the spawn position through
    `control_offset` to the player position captured on the first step; `done`
    once it has entered and then left the bounds.
  - `RegroupBehavior`: when `hp_ratio` crosses below `hurt_threshold`, retreats
    to `retreat_pos` at `base_speed * speed_multiplier`, then returns to its
    birth position at `base_speed`. It never heals or writes `hp_ratio`.
- Added `tests/enemies/test_enemy_behaviors_b.gd` with exactly the contract
  names:
  - `test_sniper_orbit_keeps_distance`
  - `test_curve_dive_reaches_target`
  - `test_regroup_retreats_when_hurt`
  - `test_behaviors_are_deterministic_b`
- No existing file, scene, autoload, `project.godot`, `data/` or `assets/` file
  was edited. The `.uid` files Godot generated for the four new scripts are part
  of the deliverables.

## Contract for the later WIRE ticket

Each class exposes:

```gdscript
func step(ctx: Object, dt: float) -> Dictionary
# returns {"velocity": Vector2, "fire": bool, "done": bool}
```

- `velocity` is px/s. A driver should do `position += velocity * dt`.
- `fire` is an intent for one aimed shot this tick; the behaviour never spawns
  bullets, so the shot pattern/speed stays in data.
- `done` means the behaviour wants the entity removed/spent.
- `ctx` is read through `Object.get()`, so a RefCounted context (the planned
  `EnemyBehavior` context) or any object with matching properties works. Fields
  used:
  - `position: Vector2` (required by all three)
  - `player_pos: Vector2` (sniper, curve dive)
  - `bounds: Rect2` (curve dive; absent means an effectively infinite rect)
  - `hp_ratio: float` and `retreat_pos: Vector2` (regroup)
- Constructors and public vars are data-driven (defaults are consts at the top
  of each file). Nothing is registered as a global resource or scene.
- All three also expose `reset()`; `RegroupBehavior` exposes `state()` and the
  `State { ADVANCE, RETREAT, RETURN }` enum for drivers/tests.
- Determinism: no `Time`, no `randi()`/`randf()`, no hidden state besides the
  step inputs, so the same `ctx`/`dt` sequence yields the same trace.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_enemy_behaviors_b.gd`:
  4 / 4 tests passing, 635 asserts.
- `timeout 900 tools/run_tests.sh` (whole suite):
  288 scripts, 1149 tests: 1146 passing, 3 pending, 49708 asserts.
  The three pending tests are the existing `tests/gpu_fx/test_neon_storm.gd`
  RenderingDevice checks, which pend in this headless environment. No failures.

## What is left / assumptions

- WIRE ticket: reparent these to `EnemyBehavior` (BHV-1) if that contract keeps
  `step(ctx, dt) -> {velocity, fire, done}`, then select them from enemy data and
  feed their `velocity`/`fire`/`done` into the entity mover/emitter/despawner.
  These files deliberately do not import or edit `enemy_behavior.gd`.
- Curve dive freezes its target on the first step rather than reading a spawn
  flag, assuming the driver calls it on the spawn tick. `done` requires the
  curve to have been inside the bounds once, so an off-screen spawn is not
  reported done immediately.
- Sniper orbit snaps onto the exact circle each tick (velocity derived from the
  desired point and `dt`), so it holds the radius even after a disturbance. It
  fires its first shot after one full `fire_interval`, not on the spawn tick.
- Regroup's retreat trigger is edge-latched: since it heals nothing, staying
  below the threshold does not restart the retreat after it has returned.
  `cruise_velocity` defaults to zero because formation movement is expected to
  come from the future wire-up; drivers may set it.
- No new art or placeholder sprite keys are needed; the behaviours are
  logic-only.
