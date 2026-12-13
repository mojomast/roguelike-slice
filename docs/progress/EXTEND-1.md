# EXTEND-1: ExtendRules

## Done

- Added `src/run/extend_rules.gd` (`class_name ExtendRules extends RefCounted`),
  a standalone classic score-based extra-life ladder with no scene tree,
  signals, autoload access, RNG or time calls.
- Defaults are constants at the top of the file: `FIRST_AT = 10000`,
  `EVERY_AT = 30000`, `MAX_EXTENDS = 4`, `MAX_LIVES = 9`.
- API implemented as specified:
  - `configure(first, every, max_extends, max_lives)` sets the ladder and
    clears run progress.
  - `on_score(total, lives) -> int` awards lives for every newly crossed
    threshold, capped by remaining extends and by room up to `max_lives`.
  - `next_threshold() -> int` reports the next score total (or `-1` once the
    run-wide extend allowance is spent).
  - `awarded() -> int`, `reset_run()`, `to_dict()` / `from_dict()`.
- Added `tests/run/test_extend_rules.gd` with exactly the named tests:
  - `test_score_extends_at_thresholds`
  - `test_extends_capped_per_run`
  - `test_lives_never_exceed_max`
  - `test_multiple_thresholds_in_one_jump`
- No existing file was edited. Only the five leased paths were created.

## Test results

- Targeted: `timeout 600 tools/run_tests.sh -gselect=test_extend_rules.gd`
  - 1 script, 4 tests, 4 passing, 0 failing, 38 asserts.
- Whole suite: `timeout 900 tools/run_tests.sh` (exit 0)
  - 347 scripts, 1495 tests, 1492 passing, 0 failing, 3 pending (the
    pre-existing Neon Storm GPU tests skip because no RenderingDevice is
    available), 77477 asserts.
  - Godot printed the usual exit-time ObjectDB/resource warnings after the
    green summary; no test failed.

## Assumptions / notes

- Thresholds are consumed when crossed even if no life can be granted because
  the player is at `max_lives`; a full stock cannot bank extends for later.
  The next *new* threshold can award again once there is room.
- `MAX_EXTENDS` is a hard per-run allowance. Once `awarded()` reaches it,
  `on_score()` returns 0 and `next_threshold()` returns `-1`.
- `configure()` clamps a non-positive `every` to 1 and negative inputs to 0 so
  threshold arithmetic is always safe.
- `from_dict()` is tolerant like `RunHistory.from_dict()`: non-dictionary input
  or missing keys restore defaults instead of raising.
- The first Godot import generated untracked `assets/**/*.png.import` sidecars
  and `.uid` files for pre-existing scripts. These are out of lease, so they
  were removed; only the two new `.uid` files are kept.

## Left

- Nothing outstanding for EXTEND-1. Wiring ExtendRules into `RunController`,
  `RunState` and the HUD is intentionally deferred to a later WIRE ticket.
