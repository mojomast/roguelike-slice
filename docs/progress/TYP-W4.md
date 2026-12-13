# TYP-W4: two extra themed word and phrase banks

## Done

- Added two self-written, data-only typing banks under `data/typing/words/`,
  copying the exact `.tres` layout of `neon_reef.tres` (`WordBankDef` script,
  `id`, `theme`, `words`, `phrases`, empty `ability_words`):
  - `retro_computing.tres`: id `retro_computing`, theme `deep space`
    (orbits, probes, comets, silence). 167 words, 35 phrases.
  - `garden_party.tres`: id `garden_party`, theme `haunted diner`
    (booths, neon signs, coffee, ghosts). 227 words, 35 phrases.
- Every word and phrase was written for this ticket; no external word list was
  copied. Words are unique lowercase a-z tokens. No profanity, slurs, real
  people or brand names.
- Added `tests/typing/test_word_banks_extra_d.gd` with exactly the four named
  tests: `test_extra_banks_load_with_ids`,
  `test_extra_banks_meet_themed_bank_minimums`,
  `test_extra_banks_words_are_lowercase_ascii_and_unique`,
  `test_extra_banks_share_no_phrase_with_other_banks`. The minimums are
  constants at the top of the file and are re-implemented there rather than
  borrowed from `test_word_banks.gd`.
- Godot created `tests/typing/test_word_banks_extra_d.gd.uid` during the import
  pass; it is kept with the new test.
- Neither bank is referenced by any typing segment yet. Wiring them into a
  segment is left to a later ticket that owns the segment data.

## Bank sizes

| Bank | Words | 3-5 | 4-6 | 6-9 | 8-12 | First letters | Phrases |
|---|---|---|---|---|---|---|---|
| retro_computing | 167 | 58 | 71 | 96 | 43 | 24 | 35 |
| garden_party | 227 | 107 | 122 | 107 | 56 | 25 | 35 |

Both exceed the themed-bank minimums: at least 140 words, at least 20 words in
each length band, at least 18 distinct first letters, at least 30 phrases of two
to eight words.

## Tests

- Targeted: `timeout 600 tools/run_tests.sh -gselect=test_word_banks_extra_d.gd`
  -> 4/4 passed, 1840 asserts.
- Whole suite: `timeout 900 tools/run_tests.sh` -> exit 0, 279 scripts,
  1130 tests, 1127 passing, 3 pending (pre-existing `test_neon_storm.gd` GPU
  tests that require a RenderingDevice), 46610 asserts.

## Assumptions and notes

- The ticket fixes the ids and themes as given: the bank id `retro_computing`
  carries the theme `deep space`, and `garden_party` carries `haunted diner`.
- Existing banks, segments, tests and code were not edited.
- The first import pass created untracked `*.import` files for existing art and
  `.uid` files for some pre-existing scripts; those are generated outside this
  ticket's lease and are not part of the change.
