# TYP-2: Word and phrase banks for typing mode

## Done

- Added `src/typing/word_bank_def.gd` (`WordBankDef`, a `Resource`) with the
  exported `id`, `theme`, `words`, `phrases` and `ability_words` fields, plus:
  - `pick(rng, min_len, max_len, exclude_first = PackedStringArray())`:
    deterministic uniform choice among in-band words whose first letter is not
    excluded; `""` when nothing matches.
  - `pick_phrase(rng, min_words, max_words)`: deterministic uniform choice among
    phrases with a whitespace word count in the inclusive range; `""` if none.
  - `words_in_band(min_len, max_len)`: in-band words in bank order.
  - `exclude_first` matching is case-insensitive (an `"S"` entry excludes words
    starting with `s`).
- Added seven data banks under `data/typing/words/`:
  `common.tres`, `neon_reef.tres`, `iron_lattice.tres`, `crimson_vein.tres`,
  `cel_shock.tres`, `hive_forge.tres`, `abilities.tres`.
  Every word and phrase was written for this ticket; no external word list was
  copied. No profanity, slurs, real people or brand names.
- Added `tests/typing/test_word_banks.gd` with exactly the seven named contract
  tests from the ticket.
- Godot created `src/typing/word_bank_def.gd.uid` and
  `tests/typing/test_word_banks.gd.uid` during the import pass; both are kept.

## Bank sizes

Themed banks (all six exceed 140 words, 20 per band and 18 first letters):

| Bank | Words | 3-5 | 4-6 | 6-9 | 8-12 | First letters | Phrases |
|---|---|---|---|---|---|---|---|
| common | 718 | 533 | 520 | 161 | 58 | 24 | 40 |
| neon_reef | 194 | 59 | 79 | 120 | 86 | 22 | 35 |
| iron_lattice | 181 | 76 | 93 | 84 | 56 | 22 | 35 |
| crimson_vein | 145 | 51 | 57 | 81 | 69 | 19 | 35 |
| cel_shock | 164 | 59 | 79 | 84 | 56 | 23 | 35 |
| hive_forge | 156 | 75 | 90 | 71 | 48 | 20 | 35 |

`abilities.tres` has no plain words, no phrases, and exactly
`["purge", "mend", "slow", "lance", "echo", "surge"]` in `ability_words`.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_word_banks.gd`
  - 7/7 passing, 6943 asserts.
- `timeout 900 tools/run_tests.sh`
  - 217 scripts, 826 tests: 825 passing, 1 pending (pre-existing
    `tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu`,
    "RenderingDevice is not available"), 0 failing, 26590 asserts.
  - The prior baseline was 809+ passing; this run adds 7 passing tests and no
    new failures.

## Assumptions / notes

- `common.tres` is deliberately a broad shared bank so the same resource can
  serve any level that does not supply a theme. It is much larger than the
  minimum.
- Phrase word counting is whitespace-based, matching the engine contract
  ("2-8 words each"); punctuation stays attached to its token.
- The import pass generated many untracked `.import`/`.uid` files for existing
  assets. They were removed so the working tree contains only the files listed
  for this ticket; the tracked tree is unchanged.
- No GameWorld wiring was added; this ticket is the self-contained data and
  resource layer that later typing-mode tickets consume.
