# BHV-3: FlockBehavior (boids steering for swarm enemies)

## Status: DONE

## What is done
- Added `src/enemies/behaviors/flock_behavior.gd`:
  - `class_name FlockBehavior extends RefCounted`, static `step_all`.
  - Signature: `step_all(agents: Array, target: Vector2, params: Dictionary, dt: float) -> Array`.
  - Boids steering: separation, alignment, cohesion and seek-target, each with a
    weight; all weights, radii and caps live in the `PARAMS` const.
  - Optional soft-wall steering through `params["bounds"]` (`Rect2`) with an inward
    force scaled by `bounds_margin` and `bounds_weight`.
  - Caps the agent count at `MAX_AGENTS` (40); O(n^2) neighbour loop.
  - Returns brand-new `{"pos", "vel"}` dictionaries and never mutates the input.
  - Pure and deterministic: no `Time`, no RNG, time and randomness are caller
    parameters (the caller owns the seeded RNG).
- Added `tests/enemies/test_flock_behavior.gd` with exactly these tests:
  - `test_flock_separates_and_cohesion_pulls`
  - `test_flock_respects_max_speed`
  - `test_flock_is_deterministic`
  - `test_empty_and_single_agent`
- Godot generated `.uid` files for both new scripts (kept).

## Test results
- Targeted: `timeout 600 tools/run_tests.sh -gselect=test_flock_behavior.gd`
  - Scripts 1, Tests 4, Passing 4, Asserts 45, 0 failures.
- Whole suite: `timeout 900 tools/run_tests.sh`
  - Scripts 288, Tests 1149, Passing 1146, Risky/Pending 3, Asserts 49118.
  - The 3 pending are the pre-existing `tests/gpu_fx/test_neon_storm.gd` cases
    that skip when no RenderingDevice is available (headless). No failures.

## Assumptions
- Defaults are tuned placeholders (separation weight 1.8, alignment 0.8,
  cohesion 0.6, seek 1.0; radii 40/140; max speed 160; max accel 600). Callers can
  override any key through the `params` dictionary.
- `max_accel` was added as a cap on the summed steering force so behaviour stays
  stable; it is a `PARAMS` key like the rest.
- `bounds` is optional. When omitted, no wall steering is applied.
- Agents are plain dictionaries; callers project the new `pos`/`vel` back onto
  enemies. No node tree, autoload, scene or project registration is touched.

## What is left
- Wiring `FlockBehavior` into enemy movement / `EnemyDef` is out of scope for this
  NEW-FILES-ONLY ticket; a later WIRE ticket owns that connection.
- No existing files were edited; only the assigned new files and this note changed.
