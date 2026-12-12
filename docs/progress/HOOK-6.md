# HOOK-6: newest stage_2 enemy waves (hornet resource missing)

## Done

- **`data/stages/stage_2.tres`** appends three waves after the HOOK-5B
  timeline. The twenty-four existing waves are untouched (no time, enemy,
  count, interval, lane or array-order changes). Only new `ext_resource`
  lines, three new `sub_resource` blocks and three extra array entries were
  added.
  - `stalker` at `11.2 s`, 2 members, `interval = 0.8`, `y = 0.3`.
  - `pulsar` at `22.5 s`, 1 member, centre lane (`y = 0.5`).
  - `swarmling` at `45.5 s`, 7 members, short `interval = 0.12`, `y = 0.7`.
  - All starts are inside the 48 s stage, outside the Gatekeeper window
    (`31.5..40.0 s`) and at least `2.0 s` from both carrier waves
    (`15.5 s`, `33.0 s`). The new waves do not overlap each other. The set
    straddles the mid-boss (stalker and pulsar before, swarmling after).
- **`tests/levels/test_stage_2_b21_hookup.gd`** (new) with exactly the three
  named tests:
  - `test_stage_2_uses_b15_b19_enemies`: one wave each of stalker, pulsar
    and swarmling; counts and the swarmling's short interval match the
    spec; every new wave is inside the stage and the set spans both sides
    of the Gatekeeper.
  - `test_stage_2_b21_waves_avoid_mid_boss`: every new wave's spawn-to-last
    span stays clear of `31.5..40.0 s`, keeps `2.0 s` from both carriers and
    does not overlap another new wave.
  - `test_stage_2_b18_waves_unchanged`: the first twenty-four waves match
    the post-HOOK-5B id/time/count signature in authoring order and the new
    waves are appended after them.
- Godot generated `tests/levels/test_stage_2_b21_hookup.gd.uid`; it is kept.

## Blocker: the B19 `hornet` enemy does not exist in this checkout

The ticket asks for a fourth wave of `hornet` (count 2) and says to read
`data/enemies/hornet.tres` read-only. That file is **not present**:
`data/enemies/` contains bomber, carrier, dart, hatch, lancer, mine,
pulsar, shieldbearer, sniper, spinner, splitter, stalker, swarmling,
turret, walker and weaver only, and a repo-wide search finds no `hornet`
reference (no enemy def, no sprite key, no art). There is also no B19 art
test or progress note, unlike B15/B16/B17.

Creating `data/enemies/hornet.tres` is outside this ticket's lease, and an
inline `EnemyDef` inside `stage_2.tres` is not a legal substitute because
the read-only `tests/levels/test_level_2.gd`
(`test_stage_2_waves_name_known_enemies`) requires every stage_2 wave's
`enemy.id` to exist in `data/enemies`; an inline `hornet` id fails it.
Under the worker rules (never edit an existing test you do not own, stay in
the lease) the hornet wave cannot be added here.

**Proposed follow-up ticket** (owner of `data/enemies/hornet.tres` and its
art): add the hornet `EnemyDef` plus its art key, then append its count-2
wave to stage_2 in a clear gap (for example `19.6 s`, outside the
Gatekeeper window and `2.0 s` from the carriers) and add `hornet` to the
`NEW_IDS` list and count checks in this test file.

## Test results (this sandbox)

- `timeout 600 tools/run_tests.sh -gselect=test_stage_2_b21_hookup.gd`
  -> 1 script, 3 tests: **3 passing, 0 failing, 136 asserts**, exit code 0.
- `timeout 600 godot --headless --path . -s addons/gut/gut_cmdln.gd
  -gconfig= -gtest=res://tests/player/test_autopilot_v2.gd,res://tests/sim/test_run_sim.gd -gexit`
  -> 2 scripts, 6 tests: **6 passing, 0 failing, 19 asserts**, exit code 0.
  This covers autopilot seeds 0..7 and the seed-7 weapon-draft run.
- Final `timeout 900 tools/run_tests.sh` -> **119 scripts, 433 tests,
  430 passing, 3 pending (the pre-existing HOOK-3, HOOK-5A and HOOK-5B
  pendings), 0 failing, 10769 asserts**, exit code 0. All sim, autopilot,
  boss, level and stage suites stay green.

## Assumptions / left

- "Never during the Gatekeeper window" is checked against the whole
  spawn-to-last-member span, not only the wave start, so a hold-and-fire
  enemy cannot bleed into the mid-boss either.
- `RunSim` still plays `stage_1.tres`, so stage_2's new waves cannot change
  the autopilot seed outcomes; the sims were run anyway and stay green.
- The B18 snapshot is the twenty-four waves present after HOOK-5B.
- The import pass creates untracked `assets/**/*.import` files; they were
  removed after the runs, so only this ticket's files remain changed.
- **Left:** the hornet wave, pending `data/enemies/hornet.tres`; see the
  blocker above.
- Files are left uncommitted for the launcher (`git diff HEAD`).

## Addendum (MR.INDIA, landing)
The bee ran on a base before hornet.tres existed, so it skipped the hornet wave. Added one hornet wave (count 2, 28.4 s, y 0.2) before the Gatekeeper window; rebased on main 8f684a1 (with RUN-5 bomb drops). Full GUT suite 450/450 including all autopilot sims.
