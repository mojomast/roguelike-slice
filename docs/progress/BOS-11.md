# BOS-11: Plaque Titan mid-boss

## Done

- `data/bosses/plaque_titan.tres` (new): a **data-only** third mid-boss for the
  blood level (not wired into any stage), modelled on `clot_colossus.tres` /
  `leech_queen.tres`.
  - Core pool **110 HP** plus one **34 HP** armour plate, so the full fight is
    **144 HP**, the same total as the Clot Colossus and the Gatekeeper.
  - Hull **256x224**, the Clot Colossus footprint, well under the Core Warden.
  - Two phases: **Shards** (opening) and **Slam** (`starts_below = 0.5`).
  - One destructible armour plate (`plaque_armour_plate`) at the core offset,
    with its own 34 HP pool and hurtbox. It sets `exposes_core`, so the core is
    armoured while the plate lives and opens once it is destroyed.
  - Two hull gun offsets (one high, one low) so the shard fans come from
    alternating sides of the calcified mass.
  - Entrance / retreat / staged-death choreography follows the other bosses
    (1.2 s entrance, 1.2 s retreat, 1.5 s death chain, 7 bursts).
- `data/patterns/plaque_titan_shards.tres` (new): wide slow `enemy_needle` fan,
  9 shard bullets, 110 deg spread, 100 px/s, aimed left, two bursts 0.22 s
  apart.
- `data/patterns/plaque_titan_slam.tres` (new): heavy **aimed** five-way
  `enemy_big` volley at 250 px/s, 30 deg spread, two bursts 0.18 s apart, mild
  rank scaling. It is added to the hull volley in phase 2.
- `tests/boss/test_plaque_titan.gd` (new): exactly the three named tests.
  - `test_plaque_titan_builds_from_def` (AC-001): id/name, two phases, one
    armour plate, HP close to the Gatekeeper, phase names and pattern ids, wide
    slow shard fan, heavy aimed slam volley, high/low hull guns, and a factory
    build with a core hurtbox plus the plate's own health.
  - `test_plaque_titan_has_two_phases` (AC-002): entrance finishes, then damage
    crosses 50% and the brain enters Slam; Slam keeps Shards and adds the aimed
    slam, fires faster, and stays to the end.
  - `test_plaque_titan_has_a_destructible_armour_part` (AC-003): the plate has
    an attached hurtbox and its own pool, does not count as fixed armour, guards
    the core while alive, and detaches/opens the core when destroyed without
    touching the core pool.
- Godot generated `tests/boss/test_plaque_titan.gd.uid`; it is kept.

## Sprite key / art note

The spec's intended hull key is **`boss_plaque_titan`**. It is not in
`docs/ASSET_CONTRACT.md`, `SkinLibrary` or `data/art/`, and those files are
outside this ticket's lease (the same situation recorded in BOS-9 and BOS-10).
Shipping it would fail `tests/skins/test_asset_contract.gd`. The shipped
`sprite_key` is the closest documented blood hull, **`boss_clot_colossus`**.
The core uses the required `boss_core_warden_core`. A later art/contract ticket
should add `boss_plaque_titan` and switch this `.tres` to it.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_plaque_titan.gd`:
  **3/3 tests, 57 asserts**.
- Full `timeout 900 tools/run_tests.sh`: **167 scripts, 663 tests, 663 passing,
  0 failing, 15268 asserts**. The run reported the usual 52 leaked ObjectDB
  instances / 7 resources at exit, which does not fail the suite.
- Generated `*.import` files from the headless import pass were removed so only
  the six assigned deliverables remain untracked/changed.

## Left / assumptions

- **Not wired into a stage** (per the ticket; a later ticket places it).
- `boss_clot_colossus` is the placeholder hull art key until the contract gains
  `boss_plaque_titan`; see the art note above.
- Phase thresholds key off the core pool, as every other boss does; the armour
  plate's HP is extra total health and never part of the threshold.
- The armour plate has no guns (it is a plate), so all attacks come from the
  hull guns, matching the phase descriptions.
