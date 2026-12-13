# ABIL-1: AbilityCooldowns

## Done

- Added `src/player/ability_cooldowns.gd` (`class_name AbilityCooldowns`,
  `extends RefCounted`): standalone cooldown/charge tracker for active abilities.
  - `define(id, cooldown_s, max_charges = 1)` registers at full charges.
  - `try_use(id)` spends one charge; unknown ids and empty pools return `false`
    with no logging.
  - `tick(dt)` refills at most one charge per cooldown period, even for a long
    `dt`, and never overfills.
  - `remaining(id)`, `charges(id)`, `set_cooldown_reduction(frac)` (clamped to
    `[0, MAX_CDR]`), `reset_all()`, `to_dict()` / `from_dict()`.
  - Deterministic: no clock, RNG or node access; time is passed into `tick`.
- Added `tests/player/test_ability_cooldowns.gd` with exactly the four named
  tests, plus the Godot-generated `.uid` files for both new scripts.

## Test results

Targeted (`tools/run_tests.sh -gselect=test_ability_cooldowns.gd`):

- 1 script, 4 tests, 4 passing, 29 asserts.

Whole suite (`timeout 900 tools/run_tests.sh`):

- 288 scripts, 1149 tests, 1146 passing, 3 risky/pending (the pre-existing
  `tests/gpu_fx/test_neon_storm.gd` tests that need a RenderingDevice), 49102
  asserts. No failures.

## Assumptions

- `MAX_CDR = 0.5` (50% maximum cooldown reduction) and `MIN_COOLDOWN = 0.01`
  guard bad data; both are consts at the top of the file.
- Redefining an id replaces its definition and refills its charges.
- Charge progress (`timer`) survives a `try_use` that spends a regenerated
  charge, so partial recharge time is not lost.
- `to_dict()` carries definitions as well as state so `from_dict()` can rebuild
  a standalone tracker.
- No existing file was edited; no wiring, autoload, scene or project changes
  (left for the WIRE ticket).

## Left

- Nothing for ABIL-1. Behaviour remains unwired until the WIRE ticket.
