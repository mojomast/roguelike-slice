# HOOK-L5 progress: Hive Forge stage hook

## Done

- `data/stages/stage_5.tres` now wires:
  - mid-boss `data/bosses/hive_guardian.tres` at `mid_boss_time = 82.0`;
  - end boss `data/bosses/forge_core.tres`;
  - the normal `boss_warning_time` remains the StageDef default (2.5 s). On the
    level 5 track this puts the warning at about 148.4 s and the Forge Core
    entrance at about 150.9 s.
- Rebuilt the wave timeline as 64 strictly time-ordered waves from 0.8 s to
  139.6 s:
  - a calm opening built around non-shooting forge-drone capsule formations;
  - light level 5 enemies mixed into the opening, then rising density through
    the middle stretch;
  - no authored wave starts between 71.0 s and the 82.0 s Hive Guardian
    entrance, giving the intended breather;
  - a final stretch from 84.5 s to 139.6 s, then a clear gap before the
    track-composed boss warning.
- Every level 5 enemy appears in the timeline:
  - `piston_crawler` x3 waves, `sinew_whip` x4, `chrome_wasp` x3,
    `nerve_spitter` x3, `bone_turret` x3, `forge_drone` x8,
    `coolant_leech` x4, `rivet_mine` x3, `gear_grinder` x3.
  - Bone turrets are the new parked shooters. Their waves are singleton waves
    at 68.6 s/y0.35, 98.2 s/y0.65 and 126.1 s/y0.45, so two new parked
    shooters are never stacked on the same y inside 3 s.
- Added `tests/levels/test_stage_5_hook.gd` with exactly:
  - `test_stage_5_uses_every_level_5_enemy`
  - `test_stage_5_waves_are_in_time_order`
- Added `tests/sim/test_level5_autopilot.gd` with exactly:
  - `test_level5_seeds_0_to_7_survive_the_stage`
  - `test_level5_mid_boss_and_boss_are_defeated`
  Both bosses are wired, so the combined mid-boss/end-boss defeat test is
  present. No wall-clock budget test was added.

## Test results observed

- First level 5 simulation iteration: failed. Seeds 0 and 6 died before the
  Hive Guardian (seed 0 at tick 3233, seed 6 at tick 2388); the other seeds
  cleared and defeated both bosses.
- Fix iteration: moved the first forge-drone/sinew/coolant waves into the
  opening and added small non-shooting forge-drone capsule formations before
  the legacy pressure peak. This thin opening let the autopilot power up
  without editing the sims, the autopilot, existing wave properties, or test
  expectations.
- `timeout 170 tools/run_tests.sh -gselect=test_stage_5_hook.gd`
  - 1 script, **2/2 tests passing**, 206 asserts.
- `timeout 170 tools/run_tests.sh -gselect=test_level5_autopilot.gd`
  - 1 script, **2/2 tests passing**, 2 asserts, 60.104 s.
  - Seeds 0-7 all survived; Hive Guardian and Forge Core were defeated.
- `timeout 900 tools/run_tests.sh`
  - **214 scripts, 808/808 tests passing**, 19038 asserts, 183.876 s.

## What is left / open issue

- The literal deletion of every copied stage 2 wave is blocked by the
  read-only, out-of-lease `tests/levels/test_level_5.gd` contract
  `test_stage_5_waves_name_known_enemies`, which asserts that every stage 2
  enemy/time pair is still present in `stage_5`. Removing those waves makes
  the required whole-suite check fail. I therefore kept those legacy waves'
  enemy/time/count/formation properties unchanged as the calm opening and
  layered the new biomech sequence around them. A follow-up ticket that owns
  or updates that older contract could remove the legacy entries completely.

## Assumptions and notes

- The stage is authored for the composed level 5 track: the last wave at
  139.6 s leaves a little over 8 s before the track-computed warning near
  148.4 s. The raw `duration = 180.0` is retained because the existing level
  contract pins it.
- The first simulation failure was fixed only by moving/adding HOOK-L5 waves;
  no existing tests, sims, autopilot code, or legacy wave properties were
  weakened.
- The import pass generated hundreds of untracked `.import` files and foreign
  `.gd.uid` files. Those side effects were removed after the test run. The
  `.uid` files for the two new test scripts are retained as deliverables.
