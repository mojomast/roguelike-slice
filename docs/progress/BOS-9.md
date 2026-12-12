# BOS-9: Clot Colossus mid-boss

## Done

- `data/bosses/clot_colossus.tres` (new): a **data-only** mid-boss for the
  blood level (not wired into any stage), modelled on `gatekeeper.tres` /
  `hive_mother.tres`.
  - Core pool **110 HP** plus two **17 HP** clot sacs, so the full fight is
    **144 HP**, the same total as the Gatekeeper (110 + 17 + 17).
  - Hull **256x224**, a hulking footprint between the mid-bosses and the full
    Core Warden.
  - Two phases: **Spray** (opening) and **Globs** (`starts_below = 0.55`).
  - Two destructible clot-sac parts (`clot_sac_top`, `clot_sac_bottom`), each
    firing the new six-bullet `clot_globs` ring. They do not shield the core,
    so the weak point is always reachable.
  - Two hull gun offsets (one high, one low) so the Spray fans come from
    alternating sides of the mass.
  - Entrance / retreat / staged-death choreography follows the other bosses
    (1.2 s entrance, 1.2 s retreat, 1.5 s death chain, 7 bursts).
- `data/patterns/clot_spray.tres` (new): wide slow `enemy_violet` fan,
  7 blood-drop bullets, 100 deg spread, 105 px/s, aimed left, two bursts
  0.24 s apart.
- `data/patterns/clot_globs.tres` (new): ring of 6 big `enemy_big` globs at
  85 px/s, two bursts 0.3 s apart. A small six-bullet ring is the closest
  data-only read of "each glob bursts into a ring"; there is no split-on-hit
  bullet field in `BulletDef`, and adding one is outside this data lease.
- `tests/boss/test_clot_colossus.gd` (new): exactly the three named tests.
  - `test_clot_colossus_builds_from_def`: id/name, two phases, two clot sacs,
    HP close to the Gatekeeper, phase names and pattern ids, wide slow spray
    fan, high/low hull guns, big slow six-bullet glob rings on both sacs, and
    a factory build with a core hurtbox plus per-sac health.
  - `test_clot_colossus_phases_progress_with_damage`: entrance finishes, then
    damage crosses 55% and the brain enters Globs; there is no third phase.
  - `test_clot_colossus_is_mid_boss_sized`: hull is about 256x224, a smaller
    footprint than the Core Warden and a hulking build next to the Gatekeeper.
- Godot generated `tests/boss/test_clot_colossus.gd.uid`; it is kept.

## Sprite key / art note

The intended hull key from the spec is **`boss_clot_colossus`**. It is not in
`docs/ASSET_CONTRACT.md`, `SkinLibrary` or `data/art/`, and those files are
outside this ticket's lease, so shipping it would fail
`tests/skins/test_asset_contract.gd` and `tests/levels/test_level_one_art.gd`.
The shipped `sprite_key` is the closest existing key, **`boss_hive_mother`**
(the same 224 px hull height, documented and resolved from `assets/level1`).
The core uses the required `boss_core_warden_core`. A later art/contract
ticket should add `boss_clot_colossus` and switch this `.tres` to it.

## Test results

- `tools/run_tests.sh -gselect=test_clot_colossus.gd`: **3/3 tests, 46 asserts**.
- Full `tools/run_tests.sh`: **130 scripts, 472 tests, 472 passing, 0 failing,
  11725 asserts**. The full run reported the usual 52 leaked ObjectDB
  instances / 7 resources at exit, which does not fail the suite.

## Left / assumptions

- **Not wired into a stage** (per the ticket; a later ticket places it).
- `boss_hive_mother` is the placeholder hull art key until the contract gains
  `boss_clot_colossus`; see the art note above.
- Clot sacs fire their glob rings in both phases, matching the Hive Mother's
  always-on egg-sac guns. The hull guns are silent in Globs (empty phase
  pattern list), so that phase's threat comes from the two sacs.
- "Alternating sides" is encoded as two vertically offset hull guns (high and
  low) spraying the same wide fan, rather than a new alternation mechanism.
- Total HP counts the core plus both sacs (110 + 17 + 17 = 144), matching the
  Gatekeeper's total. Phase thresholds key off the core pool, as every other
  boss does.
