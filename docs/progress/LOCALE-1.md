# LOCALE-1 progress

## Done

- Added `src/core/string_table.gd` (`class_name StringTable extends RefCounted`),
  standalone and headless-safe (no Node tree, no autoload, no UI changes).
  - `add_locale(code, entries)` merges a locale; only String keys/values are kept.
  - `set_locale(code)` / `active_locale()` / `has_locale(code)`.
  - `tr_key(key, args)` falls back active locale -> `DEFAULT_LOCALE` -> key.
  - `{name}` placeholder substitution from `args`.
  - Plurals via `key#one` / `key#other` selected by the `count` arg; English
    `|n| == 1` rule plus the `PLURAL_RULES` const hook (rule ids `one_other`,
    `always_other`, or a Callable taking the count).
  - `missing_keys()` / `clear_missing_keys()` track keys that fell all the way
    through, first-seen order, deduplicated.
  - `coverage(code)` is the fraction of `DEFAULT_LOCALE` keys present in `code`;
    no default to compare against reports 1.0.
  - `load_json(path)` / `save_json(path)` with caller-supplied paths. JSON shape
    is locale -> key -> template String. Non-string values are rejected (skipped
    on load, `ERR_INVALID_DATA` on save).
- Added `tests/core/test_string_table.gd` with exactly the four named tests:
  - `test_lookup_falls_back_to_default_locale`
  - `test_format_placeholders_and_plurals`
  - `test_missing_keys_are_reported`
  - `test_coverage_ratio`
- Godot created `src/core/string_table.gd.uid` and
  `tests/core/test_string_table.gd.uid`; both kept.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_string_table.gd`
  - 1 script, 4 tests, 4 passing, 35 asserts.
- `timeout 900 tools/run_tests.sh`
  - 288 scripts, 1149 tests, 1146 passing, 3 pending (pre-existing GPU-only
    Neon Storm tests: "RenderingDevice is not available"), 0 failures,
    49108 asserts.

## Assumptions

- No JSON keys beyond locale -> key -> String; the default locale is `"en"`.
- Plural candidates are tried per locale: active locale first (`#<category>`,
  then `#other` for the `one` category, then the bare key), then the default
  locale with the same order, then the key itself.
- A key that falls back to the default locale is not "missing"; only a full
  fall-through is recorded.
- `load_json` merges into the current table instead of clearing it; invalid
  entries are skipped so one bad value cannot poison a locale.
- No files were modified: the tree only gains the files listed above.
  The first mandated test run's import pass also wrote untracked `.import` and
  `.uid` files for existing assets/scripts; they are not part of this ticket and
  are not tracked by git.

## Left

- None for LOCALE-1. Wiring into UI/content is a later ticket.
