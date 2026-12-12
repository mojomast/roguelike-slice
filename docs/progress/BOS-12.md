# BOS-12: Aneurysm mid-boss

## Done

- `data/bosses/aneurysm.tres` (new): a **data-only** fourth blood-level
  mid-boss (not wired into any stage), modelled on `clot_colossus.tres` /
  `leech_queen.tres`.
  - Core pool **110 HP** plus one **34 HP** vessel weak point, so the full
    fight is **144 HP**, the same total as the Clot Colossus / Leech Queen /
    Gatekeeper.
  - Hull **256x224**, the Clot Colossus footprint, under the Core Warden.
  - Two phases: **Drip** (opening) and **Burst** (`starts_below = 0.5`).
  - One destructible `vessel_weak_point` part with its own hurtbox and HP pool,
    flagged `exposes_core = true` so it is the weak point guarding the core.
  - Two hull gun offsets (one high, one low), matching the other blood
    mid-bosses.
  - Entrance / retreat / staged-death choreography follows the other bosses
    (1.2 s entrance, 1.2 s retreat, 1.5 s death chain, 7 bursts).
- `data/patterns/aneurysm_drip.tres` (new): slow **aimed** three-way arc of
  big `enemy_big` blobs, 70 deg spread, 95 px/s, two bursts 0.3 s apart.
- `data/patterns/aneurysm_burst.tres` (new): a 12-bullet `enemy_round` ring at
  125 px/s, added by phase 2.
- `tests/boss/test_aneurysm.gd` (new): exactly the three named tests.
  - `test_aneurysm_builds_from_def` (AC-001): id/name, two phases, one vessel
    part, HP close to the Clot Colossus, phase names and pattern ids, aimed
    slow drip arc, dense ring burst, two hull guns, and a factory build with a
    core hurtbox plus the vessel's own pool.
  - `test_aneurysm_has_two_phases` (AC-002): entrance finishes, then damage
    crosses 50% and the brain enters Burst; Burst keeps the drip, adds the
    ring, fires faster, and stays to the end.
  - `test_aneurysm_has_a_destructible_vessel_part` (AC-003): the vessel has an
    attached hurtbox and its own pool, is not armoured, exposes the core, and
    dying detaches its hurtbox without touching the core pool.
- Godot generated `tests/boss/test_aneurysm.gd.uid`; it is kept.

## Sprite key / art note

The intended hull key from the spec is **`boss_aneurysm`**. It does not exist
in `docs/ASSET_CONTRACT.md`, `SkinLibrary` or `data/art/`, and those files are
outside this ticket's lease, so shipping it fails
`tests/skins/test_asset_contract.gd` and `tests/levels/test_level_one_art.gd`.
Following the BOS-9 / BOS-10 precedent, the shipped `sprite_key` is the closest
existing documented blood-boss hull, **`boss_clot_colossus`** (the same
256x224 hull, resolved from `assets/level1`). The core uses the required
`boss_core_warden_core`. A later art/contract ticket should add `boss_aneurysm`
and switch this `.tres` to it.

## Test results

- `tools/run_tests.sh -gselect=test_aneurysm.gd`: **1 script, 3 tests,
  3 passing, 51 asserts**.
- Full `tools/run_tests.sh`: **178 scripts, 696 tests, 696 passing, 0 failing,
  15807 asserts**. The run reported the usual 61 leaked ObjectDB instances /
  7 resources at exit, which does not fail the suite.

## Left / assumptions

- **Not wired into a stage** (per the ticket; a later ticket places it).
- `boss_clot_colossus` is the placeholder hull art key until the contract gains
  `boss_aneurysm`; see the art note above.
- The vessel is always live and fires the drip, like the other mid-boss sacs.
  The 50% threshold **adds** the ring to the hull volley (`aneurysm_drip` +
  `aneurysm_burst`) and speeds the cadence from 1.3 s to 0.9 s, so phase 2
  still reads as "adds a ring burst".
- Phase thresholds key off the core pool, as every other boss does; the vessel
  HP is extra total health, not part of the threshold.
