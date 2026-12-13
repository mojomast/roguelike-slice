# TYP-SIM2: Boss typing simulation

## Done

- Added `tests/sim/test_typing_boss_sim.gd` with exactly the three named tests:
  - `test_mid_boss_typing_phases_are_safe_at_every_difficulty`
  - `test_end_boss_typing_phases_are_safe_at_every_difficulty`
  - `test_typing_boss_sim_is_deterministic`
- Covered levels 1 through 5, both mid-boss and end-boss segments, all four
  typing difficulties, and seeds 0 and 1. This is 40 mid-boss runs plus 40
  end-boss runs; no seeds or combinations were reduced or skipped.
- Every run builds a real `GameWorld` with `Autopilot`, spawns the level's
  actual `BossDef`, forces the authored phase through the same direct-damage
  approach as the boss runtime tests, and steps until
  `EventBus.typing_segment_ended` or the 3600-tick cap.
- The matrix checks segment start/end identity and count, unchanged lives and
  death stats during the segment, at least one completed damage/phrase word,
  and a boss health reduction after the segment starts.
- The determinism test replays level 1 mid boss, seed 0, Medium, and compares
  the emitted ending stats dictionaries exactly.
- Runs are cached by level, boss kind, difficulty, and seed.
- `src/typing/typing_director.gd` and `src/typing/typing_autopilot.gd` are
  unchanged because every combination passed without tuning.

## Final constants

No constants changed. In particular, `BOT_SKILL` remains 1.8, `BOT_MIN_WPM`
remains 44.0, and the medium-or-easier/hard mistake rates remain 0.02/0.06.

## Per-difficulty averages

Each mid or end column covers 10 runs. Overall covers 20 runs and excludes the
separate determinism replay.

| Difficulty | Mid words | Mid mistakes | End words | End mistakes | Overall words | Overall mistakes |
|---|---:|---:|---:|---:|---:|---:|
| 0 Super Easy | 3.000 | 0.000 | 3.400 | 0.000 | 3.200 | 0.000 |
| 1 Easy | 3.000 | 0.000 | 3.400 | 0.000 | 3.200 | 0.000 |
| 2 Medium | 3.000 | 0.000 | 3.400 | 0.000 | 3.200 | 0.000 |
| 3 Hard | 3.000 | 1.000 | 3.400 | 1.000 | 3.200 | 1.000 |

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_typing_boss_sim.gd`
  - 1 script, 3 tests, 3 passing, 0 failing, 165 asserts.
  - GUT time 4.695 s; the file's measured simulation wall time was 4345 ms,
    below the 120 s budget.
- `timeout 900 tools/run_tests.sh`
  - 254 scripts, 1052 tests, 1051 passing, 0 failing, 1 pending/risky,
    39248 asserts, 167.213 s.
  - The new file again passed 3/3 and measured 4202 ms of simulation wall time.
  - The pending test is the pre-existing GPU-only
    `tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu`;
    no RenderingDevice is available headlessly.
  - Godot printed its usual exit-time ObjectDB/resource leak warnings; no test
    failed.

## Assumptions

- A minimal synthetic `StageDef` isolates the authored boss segment while the
  boss itself and the segment resource remain the real per-level data.
- Phase-forcing damage happens before the measured segment starts. Lives,
  deaths, and boss health are baselined at `typing_segment_started`, so the
  assertions cover only the typing segment itself.
- Completed targets classified as `damage` by the director count as phrase
  words; bonus words do not satisfy that assertion by themselves.
- Import-generated untracked asset sidecars and unrelated `.uid` files were
  removed. Only the new test, its `.uid`, and this progress note remain.

## Open issues

None. No combination was assert-skipped.

## Left

Nothing outstanding for TYP-SIM2.
