# TST-25: typing coverage A

## What is done

Added `tests/typing/test_typing_coverage_a.gd` (21 tests, 113 asserts) and its
Godot-generated `.gd.uid`. Test-only change: no production script, data file,
scene or asset was edited.

The file covers six `src/typing/` scripts with focused tests of their current
behaviour:

| Script | Tests |
|---|---|
| `typing_difficulty_def.gd` | defaults, `MistakeRule` ordering, duplicate round trip |
| `typing_phase_def.gd` | defaults, `Mechanic` ordering, duplicate round trip |
| `typing_reward_def.gd` | defaults, `Kind` ordering, duplicate round trip |
| `typing_mechanic_rules.gd` | independent rule dictionaries, `bonus_word_for` band/wrap, `phrase_words` tokenising |
| `typing_carrier.gd` | setup reset, straight approach/speed scale, locked dimming, ability setup |
| `typing_autopilot.gd` | empty/zero-dt, wpm rate and text restart, full mistake rate, setup clamping |

`test_coverage_file_loads_and_runs` is the required non-empty smoke test.

## Coverage scan

The scan grepped every `src/typing/*.gd` (top level) for its `class_name` in
`tests/`. Every one of the 15 top-level classes is already referenced by at
least one existing test file, so there was no completely unreferenced script in
this snapshot. I therefore selected the six scripts with the thinnest direct
behavioural coverage (data-model defaults/round trips, pure helpers, and the
carrier/autopilot that were only exercised indirectly or through one or two
tests).

Skipped and why:

- `typing_engine.gd`, `glyph_shot_field.gd`, `typing_boss_phase.gd`,
  `typing_mechanic_rules.gd`'s rule table, `typing_rewards.gd`,
  `typing_segment_def.gd`, `typing_settings.gd`, `word_bank_def.gd`,
  `typing_input.gd`: already have focused tests for defaults, validation or
  behaviour in `tests/typing/`.
- `typing_director.gd`: needs a live `GameWorld`/scene tree; covered by the
  runtime/integration tests.
- `src/typing/approach/*.gd`: already covered by `test_typing_approach.gd`, and
  the ticket scopes them out unless trivially headless-safe.
- `src/typing/view/typing_view.gd`: window/camera viewport code, not
  headless-safe; skipped per the ticket.

## Current behaviour noted

`TypingMechanicRules.phrase_words` strips only a trailing period from each
token (for example `"Hold, the line."` becomes `["Hold,", "the", "line"]`). The
test asserts that current behaviour rather than treating it as a bug.

No assertion was removed because of failing current data; all written
assertions pass.

## Test results

- Targeted run: `timeout 900 tools/run_tests.sh -gselect=test_typing_coverage_a.gd`
  - 1 script, 21 tests, 21 passing, 113 asserts, 0 failures.
- Whole suite: `timeout 900 tools/run_tests.sh`
  - 279 scripts, 1147 tests, 1144 passing, 3 pending/risky
    (`tests/gpu_fx/test_neon_storm.gd` skips because headless has no
    `RenderingDevice`), 44881 asserts, junit `failures="0"`.
  - The 3 pending tests are the existing headless GPU guards, not new tests.

## Assumptions

- "Current behaviour" means the code in this working tree; tests pin defaults,
  enum ordering, duplicate round trips, clamping and movement math only.
- `TypingCarrier` instances are created off-tree via GUT `autofree`, so no
  `_ready`, input, rendering or audio path runs.
