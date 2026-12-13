# EVENT-1 — Random run events (data-only)

## Done

- `src/run/run_event.gd` — `RunEvent` (extends `Resource`): `id`, `title`,
  `body`, `min_sector`, `max_sector`, `weight`, and `choices: Array[Dictionary]`
  of `{label, outcome}`. Helpers: `in_sector(sector)` and `is_valid()`.
- `src/run/event_library.gd` — `EventLibrary` (extends `RefCounted`, static):
  - `all()` builds 14 events from the in-code `EVENT_TABLE` (no `.tres`).
  - `pick(seed, sector, seen_ids)` filters by the inclusive sector window and
    `seen_ids`, then uses a `SeededRng` derived from
    `seed` + `"run_event:<sector>"` for a weighted pick; returns `null` when no
    eligible event remains.
  - `resolve(event, choice_index)` clamps the index and reward values, coerces
    rule deltas to the `RuleSet.DEFAULTS` type (bool / string / float / int),
    drops unknown rule keys into `ignored`, and returns
    `{choice_index, label, text, rule_deltas, scrap, lives, score, ignored}`.
- `tests/run/test_event_library.gd` — four contract tests with the exact names
  from the ticket. No existing test or production file was edited; no wiring,
  registration, scene, project settings, data, art or addons changed.

## Test results seen

- `timeout 600 tools/run_tests.sh -gselect=test_event_library.gd`
  — 4/4 tests passed, 1216 asserts, 0 script errors.
- `timeout 900 tools/run_tests.sh`
  — 288 scripts, 1149 tests: 1146 passing, 3 pending (the pre-existing
  `tests/gpu_fx/test_neon_storm.gd` cases that need a RenderingDevice in
  headless), exit code 0.

## Assumptions

- Sectors are 0-based (`RunState.sector` starts at 0), so sector windows use
  `0..RunState.TOTAL_SECTORS - 1`; the library treats both bounds as inclusive.
- `weight` is a positive integer in the data table; non-positive weights are
  skipped defensively.
- `lives` is a delta and may be negative; it is clamped to
  `[-MAX_LIVES, MAX_LIVES]`. `scrap` and `score` clamp to non-negative rewards.
- Rule deltas reuse `RuleSet.apply` semantics: numbers add (multiply for
  `RuleSet.MULTIPLY_KEYS`), booleans OR, strings replace.
- Wiring the picked event into the run flow / UI is a later WIRE ticket; this
  ticket only ships the standalone data and pure helpers.

## Left

- Nothing for EVENT-1. Events are not yet surfaced in a run (out of scope).
