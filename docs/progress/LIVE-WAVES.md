# LIVE-WAVES: post-mid-boss encounter continuity

## Contract

### Owned files

- `docs/progress/LIVE-WAVES.md`
- `src/stage/stage_def.gd`
- `src/stage/stage_director.gd`
- `src/stage/track/level_track_def.gd`
- `src/core/game_world.gd` (only the mid-boss/director clock hook required by this ticket)
- `data/stages/stage_1.tres`
- `data/stages/stage_2.tres`
- `data/stages/stage_3.tres`
- `data/stages/stage_4.tres`
- `data/stages/stage_5.tres`
- `tests/stage/test_live_waves.gd` (new)

### Done when

- Track-composed stages extend their ordinary encounter schedule through the
  end-boss approach without changing the authored/composed duration.
- Defeating a mid-boss pulls the next scheduled encounter forward when necessary,
  without shifting the remainder of the timeline.
- In every shipped level, using the stage actually composed by `GameWorld` (including
  track-derived duration), seeds 0-7 leave no spawn gap greater than 4 seconds from
  the first mid-boss through the actual `boss_requested` event. Both normal and elite
  spawn signals count, every extra mid-boss is included, and the test does not rely
  on the director's +6 second forced drain.
- In a real `GameWorld` run, ordinary enemies resume within 3 seconds after the
  mid-boss dies.
- Existing stage and simulation tests remain green; no existing test file is edited.

### Named tests

- `test_each_level_has_live_encounters_from_mid_boss_to_end_boss`
- `test_real_world_resumes_within_three_seconds_after_mid_boss`

## Progress

- Contract written before implementation.
- Diagnosis:
  - `LevelTrackDef.compose_stage()` extends the director duration to the boss arena
    but previously left the source/segment wave schedule ending earlier. The
    coordinator's live seed-7 level-1 capture measured 13.02 seconds from the
    last spawn to the boss.
  - `SectorPacing` could pull one squad forward and then repay its borrowed clock,
    widening the following visible interval after the mid-boss.
  - The two-group opportunistic filler was deliberately bounded and could not
    cover a multi-region composed tail.
- Implementation:
  - `StageDef.max_live_wave_gap` opts a schedule into deterministic post-mid-boss
    continuity. Tracks default their composed stage to 3 seconds; untracked level
    2 opts in directly.
  - `StageDirector` runs a separate wall-clock safety cadence using single-enemy
    copies of the earliest post-mid-boss squads. The final target accounts for
    the warning, so the gap is measured through actual `boss_requested`, not
    merely warning start.
  - The safety cadence is independent of the authored spawn clock, so Story/Easy
    slowdowns and dynamic-difficulty/Hard speedups cannot compress the tail early
    or stretch a gap. A live tail starts its warning on schedule rather than
    taking the legacy +6 second field drain.
  - Pacing lead is repaid when the first mid-boss arrives and no new lead is
    borrowed afterwards. On a mid-boss kill, only the next squad may be pulled to
    at most 3 seconds away; that lead is repaid immediately after it spawns.
  - No director, track, or typing clock is paused, and no stage/track duration is
    changed. An undefeated boss therefore retains the existing timeout path.
- Verification so far:
  - `test_live_waves.gd`: 2/2 passed, 8,218 assertions across shipped composed
    directors, seeds 0-7, normal and changing Story/Easy/DDA/Hard spawn rates,
    both spawn signals, actual boss requests, extra mid-bosses, and the real
    `GameWorld` resume hook.
  - `test_stage_schedule_audit.gd`: 2/2 passed.
- Remaining: integrated simulation/full-suite verification by the coordinator.

## Handoff

- Cherry-pick the local detached-HEAD commit reported with this handoff.
- The coordinator owns integrated soak/captures plus any matching
  `ARCHITECTURE.md` / `BACKLOG.md` wording.
