# BOSSAI-1: AttackScheduler

## Done

- Added the standalone, headless-safe `AttackScheduler` RefCounted module.
- Added weighted attack selection with HP windows, per-attack cooldowns, a two-fire repeat cap when alternatives exist, windup/fire states, enrage cooldown scaling, and phase changes that clear queued attacks.
- Added the four required GUT tests: `test_weighted_choice_avoids_repeats`, `test_enrage_shortens_cooldowns`, `test_phase_change_resets_queue`, and `test_deterministic_for_seed`.
- Left BossBrain and all wiring unchanged for the later WIRE ticket.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_attack_scheduler.gd`: 1 script, 4 tests, 4 passing, 498 assertions.
- `timeout 900 tools/run_tests.sh`: 288 scripts, 1,149 tests, 1,146 passing, 3 pending, 49,571 assertions. The pending tests require a RenderingDevice, which is unavailable in the headless environment. The command exited successfully.
- The first targeted run had 1/4 passing tests and 14/21 passing assertions. The pending queue aliased attack dictionaries in the phase data, so clearing it erased fired attacks. The queue now holds a duplicate and is reset by replacement; the rerun passed.

## Left

- No BOSSAI-1 implementation or test work remains.
- Integration with BossBrain is intentionally out of scope.

## Assumptions

- `MAX_REPEATS` is 2, enrage begins strictly below 0.3 HP ratio, and `ENRAGE_COOLDOWN_MULT` is 0.5.
- Setup selects the first phase automatically. `set_phase` resets the pending windup, cooldowns, and repeat history for the new phase.
- Enrage accelerates existing and future cooldown timers, so crossing the threshold shortens an already-running cooldown.
- HP windows are inclusive. Zero-windup attacks fire on their selection tick; otherwise the selected attack is reported as `windup` until one `fire` tick.
- `idle` means no attack is eligible, and its `attack_id` is an empty string.
