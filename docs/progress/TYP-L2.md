# TYP-L2: Iron Lattice typing segments

## Done

- Authored three `TypingSegmentDef` resources for stage 2 (`Iron Lattice`):
  - `data/typing/segments/l2_time.tres`: `TIME`, `at_time = 14`, `duration = 15`,
    `LATTICE`, `iron_lattice` bank, roster `dart`/`weaver`/`turret`,
    `max_live_words = 4`, `glyph_shot_rate = 1.0`.
  - `data/typing/segments/l2_mid_boss.tres`: `MID_BOSS_PHASE` on Gatekeeper's
    middle phase (`phase_index = 1`), `duration = 24`, `LATTICE`, same bank and
    roster, `max_live_words = 3`, phase mechanic `CIPHER` with 4 new phrases,
    `damage_per_word = 0.12`, `phrase_time = 18`, `words_per_phase = 3`,
    `fail_pattern = gatekeeper_lock` (Gatekeeper's mildest pattern).
  - `data/typing/segments/l2_end_boss.tres`: `BOSS_PHASE` on Dreadnought's last
    phase (`phase_index = 2`), `duration = 30`, `LATTICE`, same bank and roster,
    `max_live_words = 4`, phase mechanic `BROADSIDE` with 5 new phrases,
    `damage_per_word = 0.10`, `phrase_time = 22`, `words_per_phase = 4`,
    `fail_pattern = dread_broadside` (Dreadnought's mildest pattern).
- Attached the three segments to `data/stages/stage_2.tres` through
  `typing_segments`; no other stage value was changed.
- Added `tests/typing/test_typing_level2.gd` with exactly the eight named test
  functions (plus private helpers).

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_typing_level2.gd`:
  8/8 passed, 371 asserts.
- `timeout 900 tools/run_tests.sh` (whole suite):
  238 scripts, 944 tests, 943 passing, 1 pending
  (`test_neon_storm.gd::test_impulse_semantics_match_cpu`, pending because
  RenderingDevice is unavailable headless), 0 failures. The pending test is a
  pre-existing environment skip, not a new failure.

## Assumptions

- Roster uses `dart`, `weaver` and `turret`: all are small/medium enemies that
  appear in stage 2's own waves and are not bosses or the carrier.
- "Middle phase" is `phases.size() / 2` (index 1 of 3); "last phase" is
  `phases.size() - 1` (index 2 of 3).
- Failed-pattern choices: `gatekeeper_lock` and `dread_broadside`, the lowest
  fire-rate patterns each boss already references.
- Phrase text is original, ASCII letters/spaces with one trailing period, and
  stays inside the ticket's word and character ranges.

## Left

- Nothing outstanding; contract tests and the full suite pass.
