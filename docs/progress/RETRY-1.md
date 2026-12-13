# RETRY-1 progress

## Status: done

New standalone module only; no existing file was edited.

## What is done

- `src/core/hold_action.gd` (`class_name HoldAction`, `extends RefCounted`):
  hold-to-confirm input model with no `Input` or clock access.
  - `_init(hold_s: float = HOLD_S, cooldown_s: float = COOLDOWN_S)`.
  - `update(pressed: bool, now_s: float) -> bool` returns `true` exactly once on
    the update that reaches `hold_s`.
  - `progress(now_s: float) -> float` returns a 0..1 radial fill; after an early
    release it decays linearly over `DECAY_S` instead of snapping to zero.
  - After a completion the action must be released and `cooldown_s` must pass
    before a fresh press can start another hold.
  - Tunables are consts at the top (`HOLD_S`, `COOLDOWN_S`, `DECAY_S`) with
    per-instance duration fields; time is always a parameter.
- `tests/core/test_hold_action.gd` with the four contracted test functions:
  - `test_hold_completes_after_duration`
  - `test_release_resets_progress`
  - `test_cooldown_blocks_repeat`
  - `test_progress_decays_after_release`
- `.uid` files created by Godot's import pass for both new scripts.

## Test results seen

- `tools/run_tests.sh -gselect=test_hold_action.gd`:
  `4/4 passed`, 39 asserts, script count 1.
- Full suite `tools/run_tests.sh`:
  `Scripts 333`, `Tests 1435`, `Passing 1432`, `Risky/Pending 3`, `Asserts 73064`.
  0 failing. The 3 pending tests are the pre-existing
  `tests/gpu_fx/test_neon_storm.gd` cases that skip when RenderingDevice is
  unavailable in the headless sandbox.

## What is left

- Wiring only: a later WIRE ticket must call `update()`/`progress()` from the
  retry/quit UI with a monotonic time source. Not in this ticket's lease.

## Assumptions

- Cooldown is measured from the completion time and a re-trigger needs a new
  press edge after both the release and the cooldown; holding through the
  cooldown does not auto-repeat.
- `progress()` returns 1.0 while the button is still held after completion, then
  decays after release.
- Tests pass explicit times and never call `Time.get_ticks*` or `randomize()`.

## Diff hygiene

Only the four new source/test files (plus their `.uid`) and this note are
untracked/changed. Godot's import pass generated untracked `.import`/`.uid`
files for existing assets during testing; those were removed so the tree carries
only the ticket deliverables. Changes are uncommitted.
