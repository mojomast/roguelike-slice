# TYP-14A progress

## Status

Implementation and the 13 named contract tests are complete and pass. The whole
suite has one expected docs-contract failure caused by a file outside this
ticket's lease; details below.

## Done

- `src/typing/typing_mechanic_rules.gd`
  - `TypingMechanicRules.rules_for()` returns a fresh dictionary with exactly
    the nine required keys, starting from the neutral NONE row and applying only
    the per-mechanic overrides.
  - `phrase_time_at()` breathes with `beat_amplitude`/`beat_period`, is
    deterministic, and clamps to at least 1 second.
  - `words_needed()`, `phrase_words()` and `bonus_word_for()` implement the
    pure helper math (passes, trailing-period stripping, wrapping 3-4 letter
    bonus-word picks).
- `src/typing/typing_boss_phase.gd`
  - `TypingBossPhase` stores a `TypingPhaseDef`, resolves its rules through
    `TypingMechanicRules`, and tracks elapsed phrase time, accumulated
    `timer_bonus`, damage words and bonus words.
  - Timer, timeout latch, restart, done, capped damage and phrase cycling are
    implemented with no nodes, RNG, globals or time calls.
- `tests/typing/test_typing_boss_logic.gd` contains exactly the 13 named test
  functions from the ticket.
- Generated `.uid` files for the three new `.gd` files are kept.

## Test results

- Named file: `timeout 600 tools/run_tests.sh -gselect=test_typing_boss_logic.gd`
  - 13/13 tests passed, 304 asserts.
- Whole suite: `timeout 900 tools/run_tests.sh`
  - 239 scripts, 960 tests, 958 passing, 1 failing, 1 pending.
  - The only failure is
    `tests/typing/test_typing_docs.gd::test_typing_doc_exists_and_names_every_module`,
    which asserts that `docs/TYPING.md` names every top-level module under
    `src/typing/`. The two new modules (`typing_mechanic_rules.gd` and
    `typing_boss_phase.gd`) are not listed there.
  - `docs/TYPING.md` is not in this ticket's assigned files. The hard rule for
    this ticket forbids editing any file outside the lease, so the doc was left
    untouched. This is the one blocker: adding a module-map row for each new
    file in a docs-owned ticket (or extending TYP-14A's lease to include
    `docs/TYPING.md`) makes the suite fully green.
  - The one pending test is the existing GPU test
    (`tests/gpu_fx/test_neon_storm.gd`) reporting `RenderingDevice is not
    available`; it is environment-only and predates this change.

## Assumptions

- `bonus_done()` records combo-only bonus words: it does not advance damage,
  completion or the timer.
- The current phrase advances by one damage word, wrapping through
  `phase.phrases` across passes.
- `restart_phrase()` clears elapsed time and the timeout latch but keeps damage
  words and the accumulated `timer_bonus` (typed progress is preserved).
- `phrase_time_at()` treats a non-positive `beat_period` as no oscillation so
  the pure math never divides by zero.

## Left

- Doc module-map rows for the two new files, owned outside this ticket.
