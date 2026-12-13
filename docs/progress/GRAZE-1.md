# GRAZE-1 — GrazeTracker (Capsule Drive)

## Done

- `src/combat/graze_tracker.gd`: new `GrazeTracker` (`class_name`, extends
  `RefCounted`). Standalone, pure geometry — no physics nodes, no scene tree,
  no `Time`/global RNG. API:
  - `check(player_pos, hit_radius, bullets) -> Array` returns the newly grazed
    bullet ids (sorted) from `{id: int, pos: Vector2}` entries. Band is
    `hit_radius <= distance <= hit_radius + GRAZE_MARGIN`; anything inside
    `hit_radius` is a hit and never grazes; each id grazes once until
    `forget(id)`.
  - `meter() -> float` (0..1), fills `GRAZE_FILL` per new graze and drains
    `DRAIN_PER_S` per second in `tick(dt)`.
  - `is_full()` / `try_spend()`: spends only a full meter (and empties it).
  - `to_dict()` / `from_dict(data)` for save/restore (meter + remembered ids).
  - Tuning lives in consts at the top (`GRAZE_MARGIN`, `GRAZE_FILL`,
    `DRAIN_PER_S`, `FULL_EPSILON`); no magic numbers in the logic.
- `tests/combat/test_graze_tracker.gd`: the four named contract tests:
  - `test_near_miss_counts_once_per_bullet`
  - `test_hit_is_not_a_graze`
  - `test_graze_meter_fills_and_drains`
  - `test_forget_allows_regraze`
- `.uid` files for both new `.gd` files were created by Godot's import pass
  and are kept for the diff.

## Test results

- Targeted: `timeout 600 tools/run_tests.sh -gselect=test_graze_tracker.gd`
  -> 1 script, 4/4 tests passed, 20 asserts.
- Whole suite: `timeout 900 tools/run_tests.sh`
  -> 310 scripts, 1270 tests, 1267 passing, 0 failing, 3 skipped/pending,
  54447 asserts, 587.59 s. The 3 pending are the pre-existing headless
  `tests/gpu_fx/test_neon_storm.gd` cases (`RenderingDevice is not available`),
  unrelated to this ticket. JUnit root reports `failures=0`.

## Assumptions / notes

- `check()` compares squared distances, so it does no per-bullet `sqrt`; the
  radius is clamped to `>= 0`.
- Meter drain applies on every `tick(dt)` and clamps at 0, so a held full meter
  must be spent promptly; `try_spend()` uses a small `FULL_EPSILON` so float
  accumulation does not hide a full bar.
- `from_dict()` is an instance method that restores into the receiver
  (`var t := GrazeTracker.new(); t.from_dict(snapshot)`), mirroring `to_dict()`.
- Remembered ids are unbounded until `forget(id)`; the caller owns recycling
  (call `forget` when a bullet leaves play).
- No existing files were edited; no registration/autoload/scene/project edits
  (WIRE ticket owns that). No art, data or asset files touched.

## Left

Nothing for GRAZE-1. Wiring into player/combat and the HUD meter belongs to a
later WIRE ticket.
