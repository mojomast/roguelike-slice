# TST-7: Stage 2-5 data lint

## Done

- Added `tests/levels/test_stage_data_lint.gd` (plus the Godot-generated
  `.gd.uid`) with 12 contract tests over `data/stages/stage_2.tres` through
  `stage_5.tres`. No production code, data, assets or existing tests changed.
- Checks, all driven from each stage's `.tres` data:
  - `test_stage5_waves_are_time_ordered` — the stage 5 wave array is in
    non-decreasing time order (AC-001).
  - `test_stageN_waves_name_real_enemies` (N = 2..5) — every wave is present,
    names a non-null enemy def with a non-empty id, and has `count >= 1`.
  - `test_stageN_no_parked_shooters_stack` (N = 2..5) — no two waves of the
    same parked shooter sit within 3 s on the same y. A parked shooter is
    derived from the enemy data: `MoveDef.Kind.SCROLL` (rides the terrain,
    turrets) or `MoveDef.Kind.STOP_AND_GO` (parks at `stop_x`), and it must
    declare at least one firing pattern. `gear_grinder` is STOP_AND_GO but
    patternless (a contact hazard), so it is not treated as a shooter.
  - `test_stageN_boss_times_fit_duration` (N = 2, 4, 5) — the last wave time
    and `mid_boss_time` are both positive/inside `duration` when a mid-boss is
    configured.

## Test results seen

- Focused:
  `timeout 600 tools/run_tests.sh -gselect=test_stage_data_lint.gd`
  -> 1 script, 12/12 tests passed, 994 asserts, 0.405 s.
- Whole suite: `timeout 900 tools/run_tests.sh`
  -> 259 scripts, 1068 tests, 1067 passing, 1 risky/pending
  (`tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu`, pending
  because RenderingDevice is unavailable headless — pre-existing), 0 failures,
  40334 asserts, 178.458 s.

## Assertions intentionally left out (current data)

The ticket says not to change data and to keep a failing assertion out of the
diff. Four named assertions fail on the shipped `.tres` data, so they are not
in the test file. All of them are the raw-array order check
(`waves[i].time >= waves[i-1].time`); the runtime `StageDirector.build_schedule`
sorts waves by time, so play is unaffected. Failing indices/times:

- `stage_2` order: index 16 (`mine` at 18.0 s after wave 15 at 43.5 s);
  index 20 (`bomber` at 8.6 s after 37.0 s); index 24 (`stalker` at 11.2 s
  after 42.3 s); index 27 (`hornet` at 28.4 s after 45.5 s). Stages 2-4 append
  their optional extra waves after the original block.
- `stage_3` order: same four indices as stage 2 (16, 20, 24, 27) with the same
  times, for the same reason.
- `stage_4` order: same four indices as stage 2 (16, 20, 24, 27) with the same
  times, for the same reason.
- `stage_3` boss times: last wave is index 47 (`blood_14`, 97.0 s) but
  `duration` is 48.0 s. Stage 3's long blood stretch is authored past the raw
  duration; its composed level track supplies the real length, so this is a
  raw-data mismatch rather than a play bug.

The other 12 named checks pass on the current data, including all four
`waves_name_real_enemies`, all four `no_parked_shooters_stack`, stage 5 order,
and stages 2/4/5 boss times.

## Left

Nothing for TST-7. The omitted assertions need a data ticket if the raw stage
timelines are ever expected to stay sorted and inside their own `duration`.

## Assumptions

- "Parked/turret-style" is read from `MoveDef.Kind` data, not hard-coded ids:
  SCROLL or STOP_AND_GO plus at least one pattern. This follows the precedent
  in `docs/progress/HOOK-L4B.md` and also covers SCROLL turrets.
- "Within 3 s" is inclusive (`<= 3.0`), matching the existing lane-clearance
  test in `tests/levels/test_stage_4_sets_de.gd`.
- The first Godot import generated untracked `.import`/`.uid` files for
  pre-existing assets and scripts; they were removed after the runs. Only the
  assigned test `.gd`, its `.gd.uid` and this note are left untracked, and
  nothing was committed.

## Update on current main (MR.INDIA)

After HOOK-L4C2 merged, `stage_4` has two `stamp_press` waves on the same lane (y 0.50) at 22.50 s and 25.00 s, inside the 3 s window. `test_stage4_no_parked_shooters_stack` is therefore left out of the diff, like the other failing assertions above. A data-only follow-up should move one of the two waves.
