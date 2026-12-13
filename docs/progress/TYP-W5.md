# TYP-W5: Extra themed typing word banks (ocean_floor, thunderstorm)

## Done

- Added two data-only banks under `data/typing/words/`, copied from the exact
  `.tres` layout of `neon_reef.tres` (WordBankDef script, `id`, `theme`,
  `words`, `phrases`, empty `ability_words`):
  - `ocean_floor.tres` (`id = &"ocean_floor"`, theme `deep space`): orbits,
    probes, comets and silence.
  - `thunderstorm.tres` (`id = &"thunderstorm"`, theme `haunted diner`):
    booths, neon signs, coffee and ghosts.
- Every word and phrase was written for this ticket. No external or copied
  word list, no code and no other data file was touched.
- Added `tests/typing/test_word_banks_extra_e.gd` with exactly the four named
  contract tests from the ticket, re-implementing the themed-bank minimums as
  constants at the top of the file.
- Godot created `tests/typing/test_word_banks_extra_e.gd.uid` during the import
  pass; it is kept.

## Bank sizes

| Bank | Words | 3-5 | 4-6 | 6-9 | 8-12 | First letters | Phrases |
|---|---|---|---|---|---|---|---|
| ocean_floor | 165 | 70 | 82 | 81 | 53 | 24 | 35 |
| thunderstorm | 148 | 59 | 64 | 79 | 47 | 23 | 35 |

Both banks exceed every minimum in `tests/typing/test_word_banks.gd`: 140
words, 20 words in each of the 3-5/4-6/6-9/8-12 bands, 18 distinct first
letters, and 30 phrases of two to eight words.

## Not wired up yet

These two banks are not referenced by any typing segment or level yet; they are
content only and must be pointed at by a future segment ticket.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_word_banks_extra_e.gd`
  - 4/4 passing, 1309 asserts.
- `timeout 900 tools/run_tests.sh`
  - 279 scripts, 1130 tests: 1127 passing, 3 pending (pre-existing
    `tests/gpu_fx/test_neon_storm.gd` cases whose reason is
    "RenderingDevice is not available"), 0 failing, 46079 asserts.
  - The existing `tests/typing/test_word_banks.gd` still passes unchanged;
    the new banks are not in its fixed `BANK_PATHS` list.

## Assumptions / notes

- `test_extra_banks_share_no_phrase_with_other_banks` enumerates every `.tres`
  under `data/typing/words/` except the two new banks, normalises phrases
  (trim + lowercase) and asserts there is no shared phrase. The two new banks
  also share no phrase with each other.
- Phrase word counting is whitespace-based, matching `WordBankDef`, so
  punctuation stays attached to its token.
- The import pass generated many untracked `.import`/`.uid` files for existing
  assets. They were removed so the working tree contains only the files this
  ticket owns (plus its `.uid`).
