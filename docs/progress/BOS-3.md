# BOS-3: Gatekeeper mid-boss

## Done

- `data/bosses/gatekeeper.tres` (new): a data-only mid-boss modelled on
  `twin_lattice.tres`.
  - Core pool **110 HP**, two **17 HP** gate parts, so the full fight is
    **144 HP**, about **45%** of the Core Warden's 320 HP pool.
  - Smaller hull (`200x150`) with two armoured hull circles that leave the
    glowing core reachable.
  - Three phases: **Lock** (slow aimed bursts, gates alive), **Sweep**
    (rotating stream from 62% HP), **Overdrive** (ring + existing aimed fan
    below 25% HP).
  - Two destructible gate parts (`gate_top`, `gate_bottom`), both
    `exposes_core`, so the core opens only after both are shot.
  - Entrance/retreat/death choreography follows the other bosses
    (1.1 s entrance, 1.1 s retreat, 1.4 s staged death with 6 bursts).
- `data/patterns/gatekeeper_lock.tres` (new): aimed violet fan, 3 bullets,
  40 deg spread, 155 px/s, two bursts 0.18 s apart.
- `data/patterns/gatekeeper_sweep.tres` (new): needle stream, 210 px/s, four
  bursts, 14 deg spin per volley so it sweeps across the lane.
- `data/patterns/gatekeeper_overdrive.tres` (new): 16-bullet round ring at
  200 px/s with a 6 deg spin. The Overdrive phase pairs it with the existing
  `boss_fan_big` aimed fan.
- `tests/boss/test_gatekeeper.gd` (new): exactly the three named tests.
  - `test_gatekeeper_builds_from_def`: factory build, id, 3 phases, 2 gate
    parts, total HP ~45% of the Core Warden, armoured starting core, phase
    patterns and the 25% Overdrive threshold.
  - `test_gatekeeper_phases_progress_with_damage`: entrance finishes, then
    damage crosses 62% and 25% and the brain enters Sweep and Overdrive.
  - `test_gatekeeper_dies_and_drops`: spawned through `GameWorld`, both gates
    shot open the core, damage sheds salvage capsules, depleting the core
    kills the boss, emits `boss_defeated` and clears the sector.
- Godot generated `tests/boss/test_gatekeeper.gd.uid`; it is kept.

## Sprite key / art note

The spec names **`boss_gatekeeper`** as the intended sprite key, but that key
is not yet in `docs/ASSET_CONTRACT.md`, `SkinLibrary`, or
`data/art/level1_keys.tres`, and those files are outside this ticket's lease.
The level-1 art set does contain a two-pose `boss_mid` (crab/turret mid-boss)
but there is no engine key mapping for it yet. To keep
`test_asset_contract.gd` and `test_level_one_art.gd` green, the shipped
`sprite_key` is the closest existing key, `boss_core_warden` (the core uses
`boss_core_warden_core`). A follow-up art/contract ticket should add
`boss_gatekeeper` (mapped to `boss_mid`) and then switch this `.tres` to it.

## Test results

- `tools/run_tests.sh -gselect=test_gatekeeper.gd`: **3/3 tests, 29 asserts**.
- Full `tools/run_tests.sh`: **87 scripts, 338 tests, 338 passing, 0 failing,
  4197 asserts**. `tests/sim/*` and the autopilot seed 0..7 runs are inside
  that suite and stay green.
- The boss is not referenced by any stage, so run determinism and existing
  boss content are unchanged.

## Left / assumptions

- **Not wired into a stage** (per the ticket; a later ticket places it).
- `boss_core_warden` is a placeholder sprite key until the art contract gains
  `boss_gatekeeper`; see the art note above.
- Total HP is counted as core + both gate parts (110 + 17 + 17 = 144), which
  is 45% of the Core Warden's 320 HP. Phases still key off the core pool, as
  every other boss does.
- Gate parts reuse the existing `enemy_spinner` part art key, matching the
  Twin Lattice's destructible-part convention.
