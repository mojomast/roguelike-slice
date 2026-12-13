# LOCKON-1: Lock-on charge model

## Done

- `src/weapons/lock_on_model.gd` (`class_name LockOnModel`, `extends RefCounted`):
  a standalone, headless-safe R-Type / Rez style lock-on model.
  - `hold(dt, reticle_rect, targets) -> Array` charges every target whose `pos`
    is inside the reticle, buying one lock per `LOCK_INTERVAL_S` of dwell time,
    and returns the ids that gained a lock this step (one entry per new lock).
  - `locked() -> Array` returns `{id, count}` dictionaries in first-locked order.
  - `release() -> Array` returns one `{target_id}` shot dictionary per held lock
    and clears all locks and partial charge.
  - `forget(id)` drops the locks and charge for a dead target; unknown ids are
    harmless.
  - Caps are consts at the top: `LOCK_INTERVAL_S = 0.12`,
    `MAX_LOCKS = 8`, `LOCKS_PER_TARGET = 3`.
- `tests/weapons/test_lock_on_model.gd` with exactly the contract names:
  - `test_locks_build_while_target_in_reticle`
  - `test_max_locks_and_unique_targets`
  - `test_release_fires_one_shot_per_lock`
  - `test_forget_removes_dead_target`
- The `.uid` files Godot generated for the two new scripts are kept.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_lock_on_model.gd`:
  1 script, 4 / 4 tests passing, 31 asserts.
- `timeout 900 tools/run_tests.sh` (whole suite):
  310 scripts, 1270 tests, 1267 passing, 3 pending/risky
  (`tests/gpu_fx/test_neon_storm.gd`: RenderingDevice not available in the
  headless sandbox), 54458 asserts, 0 failures.

## Assumptions and notes

- Standalone only: no registration, autoload, scene or `project.godot` edits.
  A later WIRE ticket connects it to the player, reticle drawing and
  `WeaponSystem`.
- Time is passed in by the caller (`dt`); no clock or RNG is used, so every
  test is deterministic.
- Undocumented behaviour chosen here: held locks persist when a target leaves
  the reticle, but the partial charge toward the next lock is reset. This keeps
  the R-Type "stop aiming to drop the fresh charge" feel without losing locks
  on a target that briefly drifts out.
- Lock gain is applied in target-array order per `hold` call; `locked()`
  preserves first-lock order so release order is stable.
