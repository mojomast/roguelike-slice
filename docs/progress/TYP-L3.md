# TYP-L3: Crimson Vein typing segments

## Done

- Authored three `TypingSegmentDef` resources for stage 3:
  - `data/typing/segments/l3_time.tres` — TIME at 14 s, 15 s long, VEINS,
    crimson_vein bank, 4 live words, 1.0 glyph rate, roster
    plasma_cell + weaver + clotter (all in the stage's own waves).
  - `data/typing/segments/l3_mid_boss.tres` — MID_BOSS_PHASE, phase 1 of the
    Clot Colossus, 24 s, CLOT_BURST phase with 4 new phrases, 0.12 damage per
    word, 18 s per phrase, 3 words per phase, fail pattern `clot_spray`.
  - `data/typing/segments/l3_end_boss.tres` — BOSS_PHASE, last phase (2) of the
    Heart of the Vein, 30 s, HEARTBEAT phase with 5 new phrases, 0.10 damage
    per word, 22 s per phrase, 4 words per phase, fail pattern `heart_pulse`.
- Attached the three segments to `data/stages/stage_3.tres` via
  `typing_segments`; the only stage edits are four `ext_resource` lines and the
  one array line.
- Wrote `tests/typing/test_typing_level3.gd` with exactly the eight named test
  functions.
- `.uid` created by Godot for the new test script (`tests/typing/test_typing_level3.gd.uid`).

## Test results

- `tools/run_tests.sh -gselect=test_typing_level3.gd`: 8/8 passed, 373 asserts.
- `tools/run_tests.sh` (whole suite): 238 scripts, 944 tests, 943 passing,
  1 pending/risky (`tests/gpu_fx/test_neon_storm.gd` —
  `test_impulse_semantics_match_cpu` pending because RenderingDevice is not
  available headless; not caused by this ticket), 36116 asserts, exit 0.

## Assumptions

- Clot Colossus has two phases (`Spray`, `Globs`). "Middle phase" is read as
  the second/later half, index 1 (`Globs`); the end boss's "last phase" is
  index 2 (`Bleed-out`).
- "Mildest pattern" is read as the boss's opening pattern: `clot_spray` for
  the mid boss and `heart_pulse` for the end boss. Both are existing
  `ExtResource`s in the respective boss files and are used by the boss's own
  phases.
- Only one TIME segment is specified (14 s), so no `l3_time2` was added.
  With duration 15 it ends at 29 s, before `mid_boss_time` 31.5 s.

## Left

Nothing; the ticket is complete and the whole suite is green.
