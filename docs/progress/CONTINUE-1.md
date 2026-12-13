# CONTINUE-1: arcade continue-screen rules

## Done

- Added `src/run/continue_rules.gd` (`class_name ContinueRules`, `extends RefCounted`).
  Standalone, headless-safe, pure state + arithmetic. Time is always passed in;
  no `Time.get_ticks`, no global RNG.
- Added `tests/run/test_continue_rules.gd` with the four named contract tests.
- Added the `.uid` files Godot generated for both new scripts.

## API

- `on_game_over(now_s: float, score: int)` — opens the continue offer and starts
  the countdown; never spends a continue.
- `seconds_left(now_s: float) -> int` — whole seconds remaining, `COUNTDOWN_S`
  down to 0; 0 when no offer is open.
- `expired(now_s: float) -> bool` — true once `now_s - game_over_at >= COUNTDOWN_S`.
- `accept(now_s: float) -> Dictionary` — `{ok, lives, score, continues_used}`.
  Fails with `ok = false, lives = 0` when no offer is open, the countdown expired,
  or `MAX_CONTINUES` was already used. On success lives are `CONTINUE_LIVES`,
  the score resets to zero with the continue count (1-based) as its last digit,
  and `continues_used` increments.
- `disqualifies_leaderboard() -> bool` — true once any continue was used.
- `continues_used() -> int` — accessor for the used count.
- `reset_run()` — fresh, ranked state for a new run.

## Data

Constants at the top of the file: `COUNTDOWN_S = 10.0`, `CONTINUE_LIVES = 3`,
`MAX_CONTINUES = 3`, `MAX_SCORE_DIGIT = 9`. No scattered magic numbers.

## Test results

- Named file: `tools/run_tests.sh -gselect=test_continue_rules.gd`
  - 4/4 tests passed, 34 asserts, 0.401s.
  - All four named tests: `test_continue_restores_lives_and_resets_score`,
    `test_continues_limited_per_run`, `test_countdown_expires`,
    `test_continue_marks_run_unranked`.
- Whole suite: `timeout 900 tools/run_tests.sh`
  - 388 scripts, 1661 tests, 1658 passing, 85659 asserts, 693.199s.
  - 3 pending/risky: `tests/gpu_fx/test_neon_storm.gd` reports
    "RenderingDevice is not available" (headless, pre-existing; unrelated).

## Left / assumptions

- No wiring, autoload, scene or `project.godot` edits, per the ticket; a later
  WIRE ticket consumes `ContinueRules`.
- `expired()` reports `false` when no offer is open (accept() still refuses);
  expiry is defined at exactly `COUNTDOWN_S`.
- A refused `accept()` returns `lives = 0`; a successful one returns
  `CONTINUE_LIVES`.
- No existing tests were edited, skipped or weakened.
- `assets/**/*.import` files appeared as untracked from the first import pass;
  they are generated artifacts and were left alone per the retry note.
