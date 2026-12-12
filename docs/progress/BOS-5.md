# BOS-5: Overseer

## Done

- `data/bosses/overseer.tres` (new): a data-only floating eye-fortress built by
  `BossFactory`, not wired into any stage.
  - Core pool **352 HP** (1.1x the Core Warden's 320 HP); points 36000.
  - Hull **320x320** with four armoured corner plates that leave the central
    eye core (offset `(0, 0)`, radius 30) reachable.
  - Three phases: **Gaze** (100%, wide aimed fans plus one sweeping beam every
    4 s), **Cross** (below 62%, rotating cross pattern, `beam_count = 2`) and
    **Storm** (below 30%, dense slow rings plus `beam_count = 3` with a 200 px
    beam spacing, so the gaps are much wider than the 32 px beams).
  - Two destructible side pods (`pod_top`, `pod_bottom`, 44 HP each) at
    `(0, -128)` and `(0, 128)`. Both fire their own small aimed needle shots
    (`boss_stream`) and are independently destructible. They do not shield the
    core (the spec does not ask for a shielded core).
  - Entrance/retreat/death choreography follows the other bosses (1.3 s
    entrance, 1.2 s retreat, 1.7 s staged death with 8 bursts).
- `data/patterns/overseer_fan.tres` (new): aimed violet fan, 5 bullets,
  76 deg spread, 170 px/s, three bursts 0.12 s apart, rank-scaled count.
- `data/patterns/overseer_cross.tres` (new): 4-spoke round-bullet cross,
  165 px/s, 6 deg spin per volley, two bursts, rank-scaled count.
- `data/patterns/overseer_storm.tres` (new): 18-bullet slow ring at 110 px/s,
  8 deg spin per volley, rank-scaled count. Slow speed and the 200 px beam
  spacing keep the Storm read-able.
- `tests/boss/test_overseer.gd` (new): exactly the three named tests.
  - `test_overseer_builds_from_def`: id/name, three phases (Gaze, Cross,
    Storm), two pods, ~1.1x Core Warden HP, ~320x320 hull, phase pattern ids,
    beam counts 1/2/3 and Storm gap spacing, factory build, core hurtbox and
    the unshielded core, and each pod's independent aimed guns.
  - `test_overseer_phases_progress_with_damage`: entrance finishes, then
    damage crosses 62% and 30% and the brain enters Cross and Storm.
  - `test_overseer_uses_beams`: every phase has a beam interval; a simulated
    volley fires 1 beam in Gaze, 2 in Cross and 3 in Storm.
- Godot generated `tests/boss/test_overseer.gd.uid`; it is kept.

## Sprite key / art note

The spec's intended keys are **`boss_overseer`** (hull) and
**`boss_overseer_core`** (core). Neither key is in `docs/ASSET_CONTRACT.md`,
`SkinLibrary` or any level/audition art set yet, and those files are outside
this ticket's lease. Shipping them today would fail
`tests/skins/test_asset_contract.gd` and `tests/levels/test_level_one_art.gd`.

To keep the suite green, the shipped `.tres` uses the closest existing art
keys: `boss_gatekeeper` (a mid-boss with destructible pods, already documented
and present in `assets/level1/extras/`) and `boss_core_warden_core` (the shared
glowing core). A follow-up art/contract ticket should add `boss_overseer` and
`boss_overseer_core`, then switch the two fields in `overseer.tres`.

## Test results

- `tools/run_tests.sh -gselect=test_overseer.gd`: **3/3 tests, 49 asserts**.
- Full `tools/run_tests.sh`: **107 scripts, 397 tests, 396 passing, 0 failing,
  1 pending, 9222 asserts**. The single pending test is the pre-existing
  `tests/levels/test_mid_boss_stages.gd::test_stage_1_has_gatekeeper_mid_boss`
  blocker documented in `docs/progress/HOOK-3.md`, not part of this ticket.
  `tests/sim/*`, the autopilot seed runs, the asset-contract and level-art
  tests are all inside that suite and stay green.

## Left / assumptions

- **Not wired into any stage** (per the ticket; a later ticket places it).
- Placeholder hull/core art keys until the art contract gains `boss_overseer`
  and `boss_overseer_core`; see the art note above.
- HP is the core pool (352). The two pods add 88 HP of independent structure.
- Phase thresholds are 100% / 62% / 30%. Beam intervals are 4.0 s (Gaze),
  4.6 s (Cross) and 4.2 s (Storm), all with the shared ~0.9 s warning.
- The two pods fire in every phase once built; the spec calls them "phase 1"
  pods because they are introduced with Gaze and remain shootable afterwards,
  matching the Dreadnought's persistent turret convention.
