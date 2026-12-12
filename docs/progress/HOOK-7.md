# HOOK-7: stage_2 orbiter + sentinel hookup

## Done

- **`data/stages/stage_2.tres`** appends one orbiter and one sentinel wave.
  Only new `ext_resource` lines, two new `sub_resource` blocks and two extra
  array entries were added; the twenty-eight existing waves keep their enemy,
  time, count, interval, lane, formation and array order.
  - `orbiter` at `47.5 s`, count `1`, `y = 0.35`.
  - `sentinel` at `47.7 s`, count `1`, `y = 0.65`.
  - Both are inside the 48 s stage, outside the Gatekeeper window
    (`31.5..40.0 s`) and at least `2.0 s` clear of every earlier wave start.
- **`tests/levels/test_stage_2_b26_hookup.gd`** (new) with exactly the three
  named tests:
  - `test_stage_2_adds_one_orbiter_wave`: one orbiter wave, count `1`, inside
    the stage, outside the Gatekeeper window and `2.0 s` from every earlier
    wave start.
  - `test_stage_2_adds_one_sentinel_wave`: same contract for the sentinel.
  - `test_stage_2_b26_waves_avoid_mid_boss`: exactly two B26 waves, append-only
    (the earlier timeline is still shorter than the wave list), both avoids the
    Gatekeeper window and both clear of every earlier wave start.
- Godot generated `tests/levels/test_stage_2_b26_hookup.gd.uid`
  (`uid://crx77rkn1rrss`); it is kept.

## Free-time analysis (assumption)

The current stage_2 timeline (28 waves, the last at `45.5 s`) leaves no gap of
`4.0 s` or more between authored wave starts once the Gatekeeper window
(`31.5..40.0 s`) is excluded. With a symmetric `2.0 s` clearance from every
existing wave start, the only free start window is `[47.5, 48.0)`. Both B26
waves therefore share that window (`47.5` and `47.7`), `0.2 s` apart. Enforcing
the literal `2.0 s` spacing between the two *new* waves as well is impossible
without moving or editing an existing wave, so clearance is checked against
the earlier authored timeline (all non-B26 waves). Chosen values are
const/spec data, not scattered code numbers.

## Test results (this sandbox)

- `timeout 600 tools/run_tests.sh -gselect=test_stage_2_b26_hookup.gd`
  -> 1 script, 3 tests: **3 passing, 0 failing, 132 asserts**, exit code 0.
- Whole suite `timeout 900 tools/run_tests.sh`
  -> 130 scripts, 472 tests, **471 passing, 1 failing**, 11861/11862 asserts,
  100.7 s, exit code 1. The only failure is the pre-existing read-only parity
  assertion described below; all autopilot and sim suites are green:
  - `tests/player/test_autopilot_v2.gd`: 3/3, 12 asserts (seeds 0..7 all win,
    deterministic).
  - `tests/sim/test_run_sim.gd`: 3/3, 7 asserts (seed-7 full run wins with the
    weapon draft).
- Re-ran the two sim files separately (not chained):
  - `timeout 170 godot --headless --path . -s addons/gut/gut_cmdln.gd
    -gconfig= -gtest=res://tests/player/test_autopilot_v2.gd -gexit`
    -> 3/3 passing, 12 asserts, 67.8 s.
  - `timeout 170 godot --headless --path . -s addons/gut/gut_cmdln.gd
    -gconfig= -gtest=res://tests/sim/test_run_sim.gd -gexit`
    -> 3/3 passing, 7 asserts, 15.4 s.

## Blocker: stage_3 is an exact clone of stage_2

`tests/levels/test_level_3.gd::test_stage_3_waves_name_known_enemies` (line 92,
read-only, not owned by this ticket) hard-asserts:

```gdscript
assert_eq(stage.waves.size(), STAGE_2.waves.size(), "stage_3 copies stage_2's waves")
```

`data/stages/stage_3.tres` is authored as an exact copy of stage_2 (see
`docs/progress/LVL-3.md`). Appending two waves to stage_2 makes the counts
`30` (stage_2) vs `28` (stage_3), so that assertion fails:

```
[Failed]: [28] expected to equal [30]: stage_3 copies stage_2's waves
```

`data/stages/stage_3.tres` is **not** in this ticket's lease, so it was not
touched. The named HOOK-7 tests pass; the whole suite has exactly this one
failure.

**Proposed follow-up (owner of `data/stages/stage_3.tres`):** append the same
orbiter (`47.5 s`, count 1) and sentinel (`47.7 s`, count 1) waves to stage_3
(or relax the clone parity test deliberately), then the suite returns to green.
No test was edited, skipped or weakened.

## Assumptions / left

- The literal `2.0 s` spacing between the two new waves cannot be met without
  editing an earlier wave; see the free-time analysis above.
- `RunSim` plays `stage_1.tres`, so stage_2's new waves cannot change the
  seeded autopilot outcomes; they were still exercised by the full suite and
  stay green.
- The import pass created untracked `assets/**/*.import` files; they were
  removed after the runs, so only this ticket's assigned files remain changed.
- Files are left uncommitted for the launcher (`git diff HEAD`).
- **Left:** stage_3 parity, pending the follow-up above.
