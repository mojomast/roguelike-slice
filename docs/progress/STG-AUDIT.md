# STG-AUDIT: stage schedule audit

## Done

- Added `tests/stage/test_stage_schedule_audit.gd` with the two named audit
  tests. Godot created `tests/stage/test_stage_schedule_audit.gd.uid` during
  the import pass.
- `test_stages_2_to_5_build_schedule_is_time_ordered` expands stages 2-5
  through `StageDirector.build_schedule` at rank 0 and checks that:
  - every authored wave member produces one scheduled spawn;
  - the resulting spawn times are non-decreasing, despite the raw wave arrays
    containing out-of-order entries.
- `test_stage3_late_waves_are_reachable` runs the level 3 `GameWorld` with
  the normal `Autopilot`, seed 0 and `level_3_track`, following
  `test_level3_autopilot.gd`. It listens to the director's ordinary and elite
  spawn signals and asserts that a wave enemy whose type appears only after
  the source stage's 48 s duration really spawns.
- Test-only change: no production code, data, levels, music, art or existing
  tests were edited.

## What the audit found

The late level 3 waves are reachable. They are not dead data.

`stage_3.tres` itself says `duration = 48.0`, but a real level 3 run passes
`level_3_track` into `GameWorld.begin_sector`. The track composes a copy of
the stage and replaces the duration with the track's boss-warning time. For
level 3 that composed duration is about 105.29 s: the boss arena starts after
five 2048 px segments (10240 px), the scroll speed is 95 px/s, and the 2.5 s
boss warning is subtracted.

In the seed-0 autopilot probe used while writing the test:

- the composed schedule had 148 entries and a last scheduled spawn at about
  98.35 director-seconds;
- the enemy types unique to post-48 s waves were `parasite`,
  `fibrin_weaver`, `tapeworm_head` and `macrophage`;
- the first observed late-only spawn was `parasite` at about 55.07
  director-seconds;
- the level 3 opening typing segment freezes the director clock, so this
  occurs later in wall-clock simulation time than 55 s.

Because even the last scheduled spawn is well before the 105.29 s warning,
no data-only fix is needed for oddity (2). The apparent mismatch comes from
the tracked-level composition rule, not from unreachable waves.

## Test results

- Targeted: `timeout 600 tools/run_tests.sh -gselect=test_stage_schedule_audit.gd`
  - exit 0; 1 script, 2 tests, 2 passing, 581 asserts, 2.162 s.
- Whole suite: `timeout 900 tools/run_tests.sh`
  - exit 0; 264 scripts, 1080 tests, 1079 passing, 1 risky/pending,
    41111 asserts, 194.91 s.
  - The pending test is the pre-existing GPU-only
    `tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu`
    (`RenderingDevice is not available` in the headless environment), unrelated
    to this ticket.
  - The run also printed the existing shutdown warnings about leaked ObjectDB
    instances and resources still in use; they did not affect the exit code.

## Left / assumptions

- Nothing is left from this ticket.
- The ordering assertion uses rank 0 because the ticket requires equality with
  the authored wave-member count; positive rank can add extra members by design.
- The reachability test detects post-48 s waves through enemy types that occur
  only in that late stretch, so it cannot confuse them with earlier uses of the
  same enemy type.
- Running Godot's import pass generated untracked `.import` files and `.uid`
  files for pre-existing assets/scripts in this sandbox. Those generated files
  are not part of the ticket and were removed after the final test run; only
  the three assigned deliverables remain in the diff.
