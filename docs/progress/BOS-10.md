# BOS-10: Leech Queen mid-boss

## Done

- `data/bosses/leech_queen.tres` (new): a **data-only** second mid-boss for the
  blood level (not wired into any stage), modelled on `clot_colossus.tres` /
  `hive_mother.tres`.
  - Core pool **110 HP** plus two **17 HP** brood sacs, so the full fight is
    **144 HP**, the same total as the Clot Colossus and the Gatekeeper.
  - Hull **256x224**, the Clot Colossus footprint, well under the Core Warden.
  - Two phases: **Spit** (opening) and **Brood** (`starts_below = 0.5`).
  - Two destructible brood-sac parts (`brood_sac_top`, `brood_sac_bottom`),
    each with its own 17 HP pool and hurtbox. They do not shield the core, so
    the weak point is always reachable.
  - Two hull gun offsets (one high, one low) so the Spit fans come from
    alternating sides of the bloated mass.
  - Entrance / retreat / staged-death choreography follows the other bosses
    (1.2 s entrance, 1.2 s retreat, 1.5 s death chain, 7 bursts).
- `data/patterns/leech_queen_spit.tres` (new): wide slow `enemy_violet` fan,
  9 blood-drop bullets, 110 deg spread, 95 px/s, aimed left, two bursts
  0.22 s apart.
- `data/patterns/leech_queen_brood.tres` (new): fast **aimed** three-way
  `enemy_round` burst at 250 px/s, three bursts 0.09 s apart, mild rank
  scaling. It is the Brood sacs' attack and is added to the hull volley in
  phase 2.
- `tests/boss/test_leech_queen.gd` (new): exactly the three named tests.
  - `test_leech_queen_builds_from_def` (AC-001): id/name, two phases, two
    brood sacs, HP close to the Gatekeeper, phase names and pattern ids, wide
    slow Spit fan, high/low hull guns, fast aimed burst sacs, and a factory
    build with a core hurtbox plus per-sac health.
  - `test_leech_queen_has_two_phases` (AC-002): entrance finishes, then damage
    crosses 50% and the brain enters Brood; Brood keeps Spit and adds the
    aimed burst, fires faster, and stays to the end.
  - `test_leech_queen_parts_are_destructible` (AC-003): both sacs have attached
    hurtboxes and their own pools; killing one detaches its hurtbox, leaves the
    core pool untouched, and the other sac alive.
- Godot generated `tests/boss/test_leech_queen.gd.uid`; it is kept.

## Sprite key / art note

The intended hull key from the spec is **`boss_leech_queen`**. It is not in
`docs/ASSET_CONTRACT.md`, `SkinLibrary` or `data/art/`, and those files are
outside this ticket's lease (same situation as BOS-9's `boss_clot_colossus`),
so shipping it would fail `tests/skins/test_asset_contract.gd`. The shipped
`sprite_key` is the closest existing key, **`boss_hive_mother`** (the same
224 px mothership-with-egg-sacs hull, documented and resolved from
`assets/level1`). The core uses the required `boss_core_warden_core`. A later
art/contract ticket should add `boss_leech_queen` and switch this `.tres` to it.

## Test results

- `tools/run_tests.sh -gselect=test_leech_queen.gd`: **3/3 tests, 63 asserts**.
- Full `tools/run_tests.sh`: **149 scripts, 554 tests, 554 passing, 0 failing,
  13294 asserts**. The full run reported the usual 52 leaked ObjectDB
  instances / 7 resources at exit, which does not fail the suite.

## Left / assumptions

- **Not wired into a stage** (per the ticket; a later ticket places it).
- `boss_hive_mother` is the placeholder hull art key until the contract gains
  `boss_leech_queen`; see the art note above.
- `BossPartDef` has no phase gate and `BossPart` guns always fire while alive.
  The brood sacs therefore fire their aimed bursts from the start (as the Hive
  Mother's sacs and Clot Colossus's sacs do); the 50% threshold genuinely
  **adds** the burst to the hull's volley (`leech_queen_spit` +
  `leech_queen_brood`) and speeds the cadence from 1.4 s to 0.9 s, so phase 2
  still reads as "adds fast aimed bursts" without a new code path.
- Phase thresholds key off the core pool, as every other boss does; part HP is
  extra total health, not part of the threshold.
