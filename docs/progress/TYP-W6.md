# TYP-W6: extra self-written typing word banks

## Status: done

## What shipped

- `data/typing/words/night_market.tres` (`id night_market`, theme "deep space":
  orbits, probes, comets, silence). 153 unique lowercase words, 21 distinct first
  letters, 38 phrases.
- `data/typing/words/clock_tower.tres` (`id clock_tower`, theme "haunted diner":
  booths, neon signs, coffee, ghosts). 205 unique lowercase words, 21 distinct
  first letters, 38 phrases.
- `tests/typing/test_word_banks_extra_f.gd` with the four named tests:
  - `test_extra_banks_load_with_ids`
  - `test_extra_banks_meet_the_themed_bank_minimums`
  - `test_extra_banks_words_are_lowercase_ascii_and_unique`
  - `test_extra_banks_share_no_phrase_with_other_banks`
  - `tests/typing/test_word_banks_extra_f.gd.uid` (created by the Godot import pass).

Both `.tres` files use the exact `neon_reef.tres` layout: `WordBankDef` script,
`id`, `theme`, `words`, `phrases`, empty `ability_words`. Every word and phrase was
written for this ticket; nothing was copied from another bank.

## Test results (observed locally)

- Targeted: `timeout 600 tools/run_tests.sh -gselect=test_word_banks_extra_f.gd`
  -> 1 script, 4 tests, 4 passing, 1477 asserts.
- Whole suite: `timeout 900 tools/run_tests.sh`
  -> 279 scripts, 1130 tests, 1127 passing, 3 pending/risky (pre-existing
  `tests/gpu_fx/test_neon_storm.gd` cases that need a RenderingDevice, absent in
  the headless test environment), 46247 asserts, 0 failures.

## Notes / assumptions

- The two banks are **not referenced by any typing segment yet**. This ticket adds
  data and a contract test only; wiring them into segments is a separate ticket.
- No existing bank, segment, test or code was edited. Only the assigned files are
  new/modified; `git diff HEAD` shows no tracked-file changes (all deliverables are
  new files).
- Minimums are duplicated as top-of-file constants in the new test as the ticket
  requires, mirroring `tests/typing/test_word_banks.gd`.
- The phrase-sharing test compares the two new banks against the seven shipped
  banks and against each other.
