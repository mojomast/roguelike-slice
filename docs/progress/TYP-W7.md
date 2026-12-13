# TYP-W7: extra typing word banks (arctic station, space elevator)

## Status: done

## What changed

Data-only additions under `data/typing/words/`, no code changes and no segment
references.

- `data/typing/words/arctic_station.tres` — id `arctic_station`, theme
  `deep space` (orbits, probes, comets, silence). 149 words, 37 phrases,
  empty `ability_words`. Word bands: 3-5 = 62, 4-6 = 78, 6-9 = 85,
  8-12 = 30. 20 distinct first letters.
- `data/typing/words/space_elevator.tres` — id `space_elevator`, theme
  `haunted diner` (booths, neon signs, coffee, ghosts). 199 words, 37 phrases,
  empty `ability_words`. Word bands: 3-5 = 100, 4-6 = 128, 6-9 = 84,
  8-12 = 31. 22 distinct first letters.
- `tests/typing/test_word_banks_extra_g.gd` (+ generated `.uid`) — 4 named
  contract tests:
  - `test_extra_banks_load_with_ids`
  - `test_extra_banks_meet_the_themed_bank_minimums`
  - `test_extra_banks_words_are_lowercase_ascii_and_unique`
  - `test_extra_banks_share_no_phrase_with_other_banks`

Both `.tres` files copy the exact layout of `neon_reef.tres`: `WordBankDef`
script ext_resource, `id`, `theme`, `words`, `phrases`, empty
`ability_words`. All words and phrases were written for this ticket; no list
was copied from another bank. The minimums in the test are re-declared as
constants at the top (`MIN_WORDS`, `MIN_BAND_WORDS`, `MIN_FIRST_LETTERS`,
`MIN_PHRASES`, `BAND_MINS`, `BAND_MAXS`, `PHRASE_MIN_WORDS`,
`PHRASE_MAX_WORDS`).

## Test results

- Targeted: `timeout 600 tools/run_tests.sh -gselect=test_word_banks_extra_g.gd`
  → 1 script, 4 tests, 4 passing, 2156 asserts, 0 failures.
- Whole suite: `timeout 900 tools/run_tests.sh`
  → 279 scripts, 1130 tests, 1127 passing, 3 pending/risky, 46926 asserts,
  junit reports 0 failures. The 3 pending tests are the pre-existing
  `tests/gpu_fx/test_neon_storm.gd` cases that report "RenderingDevice is not
  available" in the headless environment; they are unrelated to this ticket.
- `git diff HEAD --name-only` lists exactly the five assigned new paths (marked
  intent-to-add, not committed). `.godot/` and `test_results/` are not part of
  the diff.

## Not done / notes

- The new banks are not referenced by any typing segment yet. Wiring them into
  `data/typing/segments/` (or wherever segments select banks) is a separate
  ticket that owns those files.
- Theme strings follow the spec exactly (`deep space`, `haunted diner`), even
  though the file ids and themes are deliberately mismatched in flavour.
- `test_extra_banks_share_no_phrase_with_other_banks` enumerates every
  `data/typing/words/*.tres` at runtime, so it also guards against future
  phrase collisions; it skips the bank under test and compares the rest.

## Assumptions

- "At least 140 words" and the band/phrase minimums are the same thresholds
  used by `tests/typing/test_word_banks.gd`; the new test encodes them as its
  own constants rather than importing the existing test.
- Phrases keep normal capitals and punctuation, matching the shipped banks;
  only words are constrained to lowercase a-z.
