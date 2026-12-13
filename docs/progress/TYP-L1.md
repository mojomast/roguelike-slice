# TYP-L1 progress

## Done

- Authored three `TypingSegmentDef` resources for level 1 (Neon Reef):
  - `data/typing/segments/l1_time.tres` — TIME at 8.0s, duration 12.0s, LANES,
    neon_reef bank, 3-enemy roster (dart, weaver, turret), max_live_words 4,
    glyph_shot_rate 1.0.
  - `data/typing/segments/l1_mid_boss.tres` — MID_BOSS_PHASE on the Gatekeeper's
    middle phase (index 1), duration 24.0s, max_live_words 3, PASSCODE phase with
    4 phrases, damage_per_word 0.12, phrase_time 18.0, words_per_phase 3,
    fail_pattern `gatekeeper_lock.tres` (mildest pattern already in the boss file).
  - `data/typing/segments/l1_end_boss.tres` — BOSS_PHASE on the Core Warden's
    last phase (index 2), duration 30.0s, max_live_words 4, OVERRIDE_RING phase
    with 5 phrases, damage_per_word 0.10, phrase_time 22.0, words_per_phase 4,
    fail_pattern `boss_ring.tres` (mildest pattern already in the boss file).
- Attached the three segments to `data/stages/stage_1.tres` via
  `typing_segments`; no other stage value changed (5 added lines).
- Added `tests/typing/test_typing_level1.gd` with exactly the eight named
  contract tests.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_typing_level1.gd`
  - 8/8 passing, 91 asserts.
- `timeout 900 tools/run_tests.sh`
  - 238 scripts, 944 tests, 943 passing, 1 pending (`test_neon_storm.gd`
    `test_impulse_semantics_match_cpu`: RenderingDevice unavailable headless).
  - No failures.

## Assumptions

- Roster: dart, weaver and turret all appear in stage_1's own waves and are small
  or medium enemies. No carrier or boss is used.
- Gatekeeper phases are Lock (0), Sweep (1), Overdrive (2), so the middle phase
  is index 1. Core Warden phases are Sentinel (0), Vortex (1), Overload (2), so
  the last phase is index 2.
- "Mildest" fail patterns: `gatekeeper_lock` for the Gatekeeper (aimed, low fire
  rate) and `boss_ring` for the Core Warden (slowest non-aimed stream). Both are
  existing ExtResources in their boss `.tres` files.
- Only one TIME segment was specified (no second time), so no `l1_time2.tres`
  was created.
- Phrase text is original, plain ASCII letters/spaces with one trailing period,
  inside the requested word-count and character bounds.

## Left

- Nothing; the ticket's named tests and the full suite pass.
