# TYP-6: Typing segment data model

## Done

- `src/typing/typing_phase_def.gd` — `TypingPhaseDef` with the eleven-mechanic
  `Mechanic` enum and the exported phase tuning (`phrases`, `damage_per_word`,
  `phrase_time`, `fail_pattern`, `words_per_phase`).
- `src/typing/typing_segment_def.gd` — `TypingSegmentDef` with `Trigger`
  (TIME, MID_BOSS_PHASE, BOSS_PHASE) and `Approach` (LANES, LATTICE, VEINS,
  PANELS, HEX) enums, the exported segment fields, and `validate()`:
  duration > 0; word_bank set; max_live_words in 1..6; TIME needs
  `at_time >= 0` and a non-empty roster; boss triggers need `phase_index >= 0`
  and a phase whose mechanic is not NONE (roster may be empty).
- `src/stage/stage_def.gd` — one added line: documented
  `typing_segments: Array[TypingSegmentDef]` export. Nothing else touched.
- `tests/typing/test_typing_segments.gd` — the seven named contract tests, using
  `res://data/typing/words/neon_reef.tres`, `res://data/enemies/dart.tres` and
  `res://data/patterns/boss_ring.tres` for the roundtrip fixture.

## Test results seen

- `timeout 600 tools/run_tests.sh -gselect=test_typing_segments.gd` — 7/7 passed,
  91 asserts.
- `timeout 900 tools/run_tests.sh` — 226 scripts, 871 tests, 870 passing,
  1 pending/risky, 28860 asserts, 141.6s. The single pending test is the
  pre-existing `tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu`
  (RenderingDevice unavailable in the headless sandbox), not a TYP-6 failure.

## Left

Nothing for this ticket. No segment `.tres` content was added; content tickets
own `data/typing/segments/`.

## Assumptions

- `validate()` treats `phase == null` on a boss trigger the same as a NONE
  mechanic (both are "no phase"), and does not require a phase for TIME segments.
- `duration` and `max_live_words` rules apply to every trigger.
- The only tracked edit is `src/stage/stage_def.gd`; the new `.gd`/`.uid` files
  and this note are untracked additions. The project's import pass (run inside
  `tools/run_tests.sh`) generated `.import` sidecars for art outside this lease;
  they were produced by Godot, not edited by hand.
