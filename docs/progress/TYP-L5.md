# TYP-L5 — Hive Forge typing segments

## Done

- Added `data/typing/segments/l5_time.tres` (`&"l5_time"`): TIME trigger at
  `35.0` s, duration `16.0`, `HEX` approach, the `hive_forge` word bank,
  roster `forge_drone` / `dart` / `weaver`, `max_live_words = 4`,
  `glyph_shot_rate = 1.0`.
- Added `data/typing/segments/l5_time2.tres` (`&"l5_time2"`): the second TIME
  trigger at `125.0` s, otherwise identical to `l5_time`.
- Added `data/typing/segments/l5_mid_boss.tres` (`&"l5_mid_boss"`):
  `MID_BOSS_PHASE`, `phase_index = 1` (the middle phase of Hive Guardian's two
  phases), duration `24.0`, `HEX`, same bank/roster, `max_live_words = 3`.
  Phase: `PISTON`, 4 new phrases (3-5 words, 18-40 chars, plain ASCII + one
  trailing period), `damage_per_word = 0.12`, `phrase_time = 18.0`,
  `words_per_phase = 3`, `fail_pattern = hive_guardian_a` (the boss's slow,
  non-aimed pattern).
- Added `data/typing/segments/l5_end_boss.tres` (`&"l5_end_boss"`):
  `BOSS_PHASE`, `phase_index = 2` (the last phase of Forge Core's three
  phases), duration `30.0`, `HEX`, same bank/roster, `max_live_words = 4`.
  Phase: `CORE_CIPHER`, 5 new phrases (3-6 words, 22-48 chars, plain ASCII +
  one trailing period), `damage_per_word = 0.10`, `phrase_time = 22.0`,
  `words_per_phase = 4`, `fail_pattern = forge_core_a` (the boss's mildest
  pattern).
- Edited `data/stages/stage_5.tres` minimally: added five `ext_resource`
  lines (the `TypingSegmentDef` script plus the four segment files) and one
  `typing_segments = Array[...]` line. No other stage value changed.
- Added `tests/typing/test_typing_level5.gd` with exactly the eight named
  tests. Godot's import pass generated `tests/typing/test_typing_level5.gd.uid`
  (kept).

## Test results seen

- `timeout 600 tools/run_tests.sh -gselect=test_typing_level5.gd`
  - 1 script, **8/8 tests passed**, 428 asserts.
- `timeout 900 tools/run_tests.sh` (whole suite)
  - 238 scripts, **944 tests: 943 passing, 1 pending/risky**, 36171 asserts.
  - The single pending test is the pre-existing
    `tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu`
    ("RenderingDevice is not available" in the headless sandbox). No failures
    and no new failures versus the baseline.

## Assumptions / notes

- Roster enemies were chosen from those the stage's own waves actually spawn
  (verified by the test): `forge_drone` (small, hp 1), `dart` (small) and
  `weaver` (medium, hp 3). No boss and no carrier is in the roster.
- "Middle phase" for Hive Guardian (two phases) is index 1; "last phase" for
  Forge Core (three phases) is index 2.
- "Mildest" fail pattern: Forge Core's `forge_core_a` (single slow 5-shot fan)
  over the fast aimed `forge_core_b` and the 18-shot radial `forge_core_c`;
  Hive Guardian's `hive_guardian_a` (slow non-aimed fan) over the fast aimed
  `hive_guardian_b`.
- All four phrases/phrase sets are new text written for this ticket in the
  Hive Forge theme; none is copied from the word bank's `phrases` list.
- The many untracked `assets/**/*.import` files and unrelated `.uid` files in
  `git status` are pre-existing import noise from earlier tickets, not part of
  this change. This ticket only creates/edits the files in its lease.
