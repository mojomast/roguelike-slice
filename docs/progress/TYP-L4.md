# TYP-L4: Cel Shock typing segments

## Done

- Authored four `TypingSegmentDef` resources under `data/typing/segments/`:
  - `l4_time.tres` - TIME at 35.0s, 16s, PANELS, Cel Shock bank, 3-enemy roster,
    4 live words, 1.0 glyph shots/s.
  - `l4_time2.tres` - the second TIME slot at 120.0s with the same settings.
  - `l4_mid_boss.tres` - MID_BOSS_PHASE on Windup Giant phase index 1, 24s,
    PANELS, WIND_DOWN phase with 4 original phrases (damage 0.12, 18s, 3 words,
    fail pattern `windup_giant_a`).
  - `l4_end_boss.tres` - BOSS_PHASE on Ink Tyrant last phase (index 2), 30s,
    PANELS, REDACTION phase with 5 original phrases (damage 0.10, 22s, 4 words,
    fail pattern `ink_tyrant_a`).
- Rosters use `dart`, `weaver`, and `spinner`, all small/medium enemies that
  appear in `stage_4` waves and are not carriers or bosses.
- Wired the four segments into `data/stages/stage_4.tres` with five added
  `ext_resource` lines and one `typing_segments` array line; no other stage value
  changed.
- Added `tests/typing/test_typing_level4.gd` with exactly the eight contracted
  test functions.

## Test results

- `tools/run_tests.sh -gselect=test_typing_level4.gd`: 8/8 passed, 231 asserts.
- `tools/run_tests.sh` (whole suite): 944 tests, 943 passing, 1 pending/risky
  (`tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu` skips
  because `RenderingDevice` is unavailable headless). 35,974 asserts, exit 0.
  No new failures; the pending GPU test is environmental and pre-existing.

## Assumptions

- Windup Giant has two phases, so there is no strict middle. "Middle phase" is
  taken as `floor(count / 2)` = index 1 (`Overdrive`), which is also the only
  phase after the opener.
- "Mildest" boss pattern is read as the slow, wide non-aimed spread the boss
  already opens with: `windup_giant_a` for the mid boss and `ink_tyrant_a` for
  the end boss. Neither boss file was edited.
- Phrase lengths were checked as plain ASCII letters/spaces with exactly one
  trailing period, 3-5 words / 18-40 chars for WIND_DOWN and 3-6 words /
  22-48 chars for REDACTION.
- Running the required Godot import pass created many untracked `*.import` files
  under `assets/`; they were not edited or staged and are outside this ticket's
  assignments.

## Left

- Nothing outstanding for the contracted behaviour.
