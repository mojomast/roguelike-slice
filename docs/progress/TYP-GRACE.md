# TYP-GRACE progress

## What changed

- `src/stage/stage_def.gd`: added `@export var typing_grace_time: float = 0.0`
  with a doc comment (seconds of stage clock at stage start where no hybrid
  TIME segment or boss typing phase may start).
- `data/stages/stage_1.tres`: set `typing_grace_time = 60.0` in the
  `[resource]` block only. No other stage sets it, so they keep `0.0`.
- `data/typing/segments/l1_time.tres`: moved `at_time` from `8.0` to `60.0`
  (duration still `12.0`).
- `src/typing/typing_director.gd`:
  - New `_in_start_grace()` helper: true when not a Type Pew run and
    `_stage_clock < _stage.typing_grace_time`. Type Pew always returns false.
  - `_take_due_segment()` returns `null` while the grace is active and does
    **not** advance `_next_segment`, so due TIME segments stay pending and
    start normally once the grace has elapsed.
  - `_take_due_boss_segment()` computes `gate_closed = _in_start_grace()`.
    It still marks each matching phase `_boss_triggered[key] = true` and then
    returns `null` while the gate is closed, exactly like the disabled-setting
    path, so the boss plays a normal shooter fight and is never held.
  - A `typing_grace_time` of `0.0` makes `_in_start_grace()` false on the first
    tick, so behaviour is identical to before for every other stage.
- `tests/typing/test_typing_level1.gd`: only
  `test_time_segments_fit_before_the_mid_boss` changed. It now asserts
  `stage.typing_grace_time >= 60.0` and that every TIME segment starts at or
  after the grace, keeping the `>= 5.0` check. The old "ends 15 s before the
  stage" and "first segment finishes before the mid boss" checks are gone.
- `tests/typing/test_typing_grace.gd`: new contract test with the six named
  tests.
- `docs/TYPING.md`: added a short "Grace period" section.

## Behaviour on stage 1 after the change

- No hybrid TIME segment starts before 60 s of stage clock. `l1_time` starts at
  60 s.
- The mid-boss typing phase reaches its phase around 23 s, inside the grace.
  The director marks it consumed and does not start typing, so the Gatekeeper
  is never put into `BossBrain.typing_hold` before 60 s and plays a normal
  fight. The end-boss phase is after the grace and still types.
- Type Pew is exempt: its runtime wave segment and boss phases ignore the
  grace.
- Nothing in stage 1 is still typing before 60 s.

## Test results (commands run)

- `timeout 600 tools/run_tests.sh -gselect=test_typing_grace.gd`:
  6/6 passed (28 asserts).
- `timeout 600 tools/run_tests.sh -gselect=test_typing_level1.gd`:
  8/8 passed (91 asserts).
- `timeout 900 tools/run_tests.sh` (whole suite):
  scripts 394, tests 1682, passing 1676, failing 3, risky/pending 3.

## Blocked read-only tests (not in this lease)

The whole suite is **not** green. Three pre-existing, read-only tests now fail
purely because TYP-GRACE changes level-1 timing/balance. They were confirmed
passing on `HEAD` before this change (baseline check) and are not in the
assigned file list, so per the hard rules they were not edited, skipped or
weakened. Suggested owner follow-ups:

1. `tests/sim/test_typing_sim.gd::test_level1_first_segment_is_safe_at_every_difficulty`
   - The test loads `level_1`, duplicates `stage_1`, then forces the first TIME
     segment to `at_time = 1.0` and replaces `stage.typing_segments`. The
     duplicated stage still carries `typing_grace_time = 60.0`, so the segment
     stays pending until 60 s while the test only steps 2400 ticks (40 s).
     Result: 0 segment endings, 0 words for every difficulty/seed.
   - Owner fix: set `stage.typing_grace_time = 0.0` on the duplicated stage in
     that test (or jump the stage clock past the grace).
2. `tests/sim/test_level1_autopilot.gd::test_level1_seeds_0_to_7_survive_the_stage`
3. `tests/sim/test_level1_autopilot.gd::test_level1_mid_boss_and_boss_are_defeated`
   - The autopilot used the 8 s TIME segment and the mid-boss typing hold as a
     breather. With the 8 s segment deferred to 60 s and the Gatekeeper phase
     consumed inside the grace (normal fight, per the spec), seeds 2 and 6 lose
     all lives (`seed 2: outcome=false lives=0 deaths=3 kills=86 ticks=4484`,
     `seed 6: outcome=false lives=0 deaths=3 kills=126 ticks=8017`). This is the
     intended behaviour change, but the autopilot balance guard needs retuning.

No other new failures were observed.

## Assumptions

- The grace is measured on the TypingDirector's per-stage `_stage_clock`, which
  resets in `_configure_stage_if_needed` and is not advanced by Type Pew's wave
  clock.
- `typing_grace_time = 0.0` is the documented "off" value and leaves all other
  stages byte-for-byte behaviour identical.
- Post-grace boss phases continue to use the existing hold/damage path.
