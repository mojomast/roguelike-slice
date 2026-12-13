# SIM-2: real-level determinism audit

## Done

- Added `tests/sim/test_level_determinism.gd` with all six requested tests:
  `test_level1_is_deterministic` through `test_level5_is_deterministic`, and
  `test_different_seeds_diverge`.
- Each level replays seed 3 with fresh `GameWorld` and `RunState` instances.
  Fingerprints compare ticks, kills, score, lives, ordered boss spawn names,
  and a rolling hash of `(tick, spawned enemy id)` from both director spawn
  signals.
- Runs use the classic power bar and the existing per-level tick budgets, and
  stop at the first boss defeat or 120 seconds of game time, whichever comes
  first. A naturally finished sector also stops its run.
- The seed-divergence check compares seeds 3 and 4 on level 1.
- No production code, data, or assets changed. No assertion was omitted.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_level_determinism.gd`
  - 1 script, 6 tests, 6 passing, 6 assertions, 28.58 seconds.
- `timeout 900 tools/run_tests.sh`
  - 279 scripts, 1,132 tests, 1,129 passing, 3 pending, 44,774 assertions,
    296.979 seconds.
  - The three pending tests are the existing Neon Storm checks that require a
    RenderingDevice; the headless environment does not provide one.
  - The full-suite command exited successfully.

## Remaining work and assumptions

- No open issues. All five same-seed fingerprints matched, and seeds 3 and 4
  diverged on level 1.
- Stopping at the first boss defeat includes a mid-boss, as specified; this
  audit covers the run prefix through that event rather than requiring an end
  boss clear.
