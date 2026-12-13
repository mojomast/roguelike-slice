# COMBO-1 — ComboMeter

## What is done

- `src/combat/combo_meter.gd`: standalone `ComboMeter` (`class_name`, extends
  `RefCounted`). Kill-streak model with the ticket API:
  - `register_kill(now_s, base_points) -> int` extends the streak, remembers the
    best streak, and returns `base_points` scaled by `multiplier_for(combo)`
    after this kill. A kill that lands after the idle window restarts the
    streak at 1.
  - `tick(now_s)` drops the streak to zero once `IDLE_WINDOW_S` has elapsed
    since the last kill (caller supplies the clock).
  - `register_hit_taken()` breaks the streak immediately.
  - `multiplier_for(n)` stepwise tiers `1.0 / 1.5 / 2.0 / 3.0 / 4.0` at
    0 / 5 / 12 / 22 / 35 kills, capped at `MAX_MULT = 4.0`.
  - `best_combo()`, `to_dict()` / `from_dict()` for save/restore.
  - All tuning lives in consts at the top (`IDLE_WINDOW_S`, `MAX_MULT`,
    `TIER_KILLS`, `TIER_MULTS`). No engine clock, no RNG, no Node tree, no
    EventBus or registration edits (WIRE ticket does that).
- `tests/combat/test_combo_meter.gd`: the four named tests.
- `.uid` files created by the Godot import pass for both new `.gd` files.

## Test results

`timeout 600 tools/run_tests.sh -gselect=test_combo_meter.gd`:

- Scripts 1, Tests 4, Passing 4, Asserts 29, 0 failures.

`timeout 900 tools/run_tests.sh` (whole suite):

- Scripts 288, Tests 1149, Passing 1146, Pending/Risky 3, Asserts 49102,
  0 failures. The 3 pending are `tests/gpu_fx/test_neon_storm.gd`
  ("RenderingDevice is not available"), which is the headless baseline, not
  caused by this ticket.

## Assumptions

- `register_kill` applies the multiplier of the streak *including* the kill
  just registered (same convention as `ScoreKeeper.add_kill`), i.e. the fifth
  kill pays 1.5x.
- `register_kill` also expires a stale streak itself, so callers that forget to
  call `tick` between kills still start a fresh streak instead of a frozen one.
- `best_combo()` is a lifetime best for the meter instance and survives both
  decay and hits.
- `to_dict()` keys: `combo`, `best`, `points`, `last_kill_s`.

## What is left

Nothing for COMBO-1. Wiring into the run/HUD/score flow is a later WIRE ticket
(no existing file was edited here).
