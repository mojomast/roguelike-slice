# TYP-W2 progress

## Status: done

Added two self-written typing word banks as data-only resources and a contract
test that keeps them up to the same minimums as the other themed banks.

## What changed

- `data/typing/words/deep_space.tres` — id `deep_space`, theme `deep space`
  (orbits, probes, comets, silence). 151 words, 35 phrases, no ability words.
  Band counts: 3-5 = 59, 4-6 = 66, 6-9 = 74, 8-12 = 49; 22 distinct first
  letters.
- `data/typing/words/haunted_diner.tres` — id `haunted_diner`, theme
  `haunted diner` (booths, neon signs, coffee, ghosts). 160 words, 35 phrases,
  no ability words. Band counts: 3-5 = 82, 4-6 = 90, 6-9 = 70, 8-12 = 42;
  21 distinct first letters.
- `tests/typing/test_word_banks_extra_b.gd` (+ `.uid`) — the named TYP-W2
  tests, with the minimums re-implemented as constants:
  `MIN_THEMED_WORDS = 140`, `MIN_BAND_WORDS = 20`,
  `MIN_FIRST_LETTERS = 18`, `MIN_PHRASES = 30`, bands 3-5 / 4-6 / 6-9 / 8-12,
  phrases of 2-8 words.
- Both banks copy the exact `.tres` layout of `neon_reef.tres`
  (`WordBankDef` script, `id`, `theme`, `words`, `phrases`, empty
  `ability_words`). Every word and phrase was written for this ticket; nothing
  was copied from the existing banks.

## Named tests

- `test_extra_banks_load_with_ids`
- `test_extra_banks_meet_the_themed_bank_minimums`
- `test_extra_banks_words_are_lowercase_ascii_and_unique`
- `test_extra_banks_share_no_phrase_with_other_banks`

The last test compares each new bank against all seven shipped banks and
against its sibling, so the two new banks also share no phrase with each other.

## Test results seen

- `timeout 600 tools/run_tests.sh -gselect=test_word_banks_extra_b.gd`
  — 1 script, 4 tests, 4 passing, 951 asserts.
- `timeout 900 tools/run_tests.sh`
  — 279 scripts, 1130 tests, 1127 passing, 3 pending (risky), 0 failures,
  45721 asserts. The 3 pending tests are the existing GPU-only
  `tests/gpu_fx/test_neon_storm.gd` cases ("RenderingDevice is not
  available"); they are skipped by the headless environment, not by this
  ticket.
- `test_results/junit.xml` confirms the new suite: 4 tests, 0 failures,
  0 skipped.

## What is left

- The new banks are **not referenced by any typing segment yet**; they are
  data-only and inert until a later content ticket adds them to segments
  (out of scope for TYP-W2; do not edit segments here).
- No code, existing bank, segment or existing test was changed.

## Assumptions and notes

- Words stay plain lowercase a-z tokens (no digits, hyphens or spaces), as the
  existing themed-bank rules require.
- Phrases keep normal capitalisation and punctuation, matching the existing
  banks; the engine normalises them for lower difficulties.
- The mandatory test run performed the Godot import pass and generated many
  untracked `.import` sidecars under `assets/` plus a few unrelated `.uid`
  files. Those are outside this ticket's lease, so they were removed again
  after the suite finished; `git status` now lists only the five files above.
  Godot re-imports automatically on the next run.
