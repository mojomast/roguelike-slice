# BONUS-1 — BonusStageRules (timed medal rush)

## Status: done

## What is done

- Added `src/run/bonus_stage_rules.gd` (`class_name BonusStageRules`,
  `extends RefCounted`): standalone, headless-safe rules for a short optional
  timed medal-rush between sectors. No Node tree, no clock, no RNG, no
  EventBus. Time is always passed in by the caller.
- Data lives in top-of-file consts: `DURATION_S`, `MEDAL_GOAL`, `PAYOUT_MULT`,
  `PERFECT_BONUS`.
- API implemented exactly as specced:
  - `eligible(sector_stats)` — true for a no-hit sector, or a sector with at
    least `MEDAL_GOAL` medals; false once the run has spent its bonus.
  - `start(now_s, spawned)` — opens the rush, records the spawned medal count
    and spends the once-per-run trigger. Returns whether it started.
  - `collect(value)` — tallies a medal value only while the rush is open.
  - `finished(now_s)` — true at/after `DURATION_S`; closes the rush.
  - `payout()` — `collected * PAYOUT_MULT` plus `PERFECT_BONUS` when every
    spawned medal was collected.
  - `used_this_run()` / `reset_run()`.
- Added `tests/run/test_bonus_stage_rules.gd` with the four named tests:
  - `test_bonus_unlocks_on_no_miss_sector`
  - `test_bonus_timer_and_payout`
  - `test_bonus_only_once_per_run`
  - `test_perfect_bonus`

## Test results

- Targeted: `timeout 600 tools/run_tests.sh -gselect=test_bonus_stage_rules.gd`
  → 1 script, 4 tests, 4 passing, 29 asserts.
- Whole suite: `timeout 900 tools/run_tests.sh`
  → 342 scripts, 1473 tests, 1470 passing, 3 pending/risky
  (`tests/gpu_fx/test_neon_storm.gd`, all "RenderingDevice is not available" —
  pre-existing headless skip), 76836 asserts, 0 failures.

## What is left

- Wiring is intentionally out of scope (a later WIRE ticket): no registration,
  autoload, scene or `project.godot` edits, per the NEW FILES ONLY lease.

## Assumptions

- "Once per run" is enforced by `start()` and reflected by `eligible()`: after
  the bonus is used, no sector is offered it again until `reset_run()`.
- `collect(value)` accepts the medal's point value; `perfect` compares the
  number of collected medals (`collect()` calls) against the `spawned` count
  passed to `start()`.
- `payout()` is callable at any time; callers normally read it after
  `finished()`.
