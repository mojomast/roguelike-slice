# BOS-L5M: Hive Guardian (level 5 mid-boss, data only)

## Done

- `data/bosses/hive_guardian.tres`: `BossDef` for `&"hive_guardian"`,
  display name "Hive Guardian". Two phases, one destructible piston limb, two
  hull guns, hull sized 256x224 like the Clot Colossus and a 110 HP core pool
  (144 HP total with the piston, the same total as the Clot Colossus and the
  Gatekeeper).
- `data/patterns/hive_guardian_a.tres`: slow wide fan (7 bullets, 96 degree arc,
  108 px/s, two bursts) used by phase 1 "Hive Volley".
- `data/patterns/hive_guardian_b.tres`: fast aimed bursts (3 bullets, 250 px/s,
  three bursts, rank scaling) added by phase 2 "Overdrive" at 50% HP.
- The single piston limb (`piston_limb`, 34 HP) is a normal damageable
  `BossPartDef` that guards (`exposes_core = true`) and re-opens the core; it
  carries no guns.
- `tests/boss/test_hive_guardian.gd`: the three named contract tests.
  - `test_hive_guardian_builds_from_def` (AC-001): ids, sizes, HP compared to
    the Clot Colossus and Gatekeeper, opening pattern shape/width/speed, hull
    guns and the built `BossFactory` entity with its core hurtbox.
  - `test_hive_guardian_has_two_phases` (AC-002): entrance finishes in phase 1,
    damage to 50% crosses into Overdrive which keeps the wide fan and adds the
    aimed burst pattern, fires faster, and stays to the end.
  - `test_hive_guardian_has_a_destructible_part` (AC-003): the piston has an
    attached hurtbox, its own pool, is not fixed armour, guards the core, and
    detaches/opens the core when destroyed without touching the core pool.
- Godot generated `tests/boss/test_hive_guardian.gd.uid`; it is kept.

## Sprite key / art note

The spec's intended hull key is **`boss_hive_guardian`**. It is not in
`docs/ASSET_CONTRACT.md`, `SkinLibrary` or `data/art/`, and those files are
outside this ticket's lease (the same situation recorded in BOS-9, BOS-10 and
BOS-11). Shipping it would fail `tests/skins/test_asset_contract.gd`. The
shipped `sprite_key` is the closest documented hive hull, **`boss_hive_mother`**.
The core uses the required `boss_core_warden_core`. A later art/contract ticket
should add `boss_hive_guardian` and switch this `.tres` to it.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_hive_guardian.gd`:
  **3/3 tests, 51 asserts**.
- Full `timeout 900 tools/run_tests.sh`: **181 scripts, 705 tests, 705 passing,
  0 failing, 15937 asserts**. The usual leak warnings at exit (61 ObjectDB
  instances / 7 resources) do not fail the suite.
- Generated `*.import` files and unrelated `*.uid` files from the headless
  import pass were removed so only the assigned deliverables remain untracked.

## Left / assumptions

- **Not wired into any stage** (per the ticket; a later ticket places it).
- `boss_hive_mother` is the placeholder hull art key until the contract gains
  `boss_hive_guardian`; see the art note above.
- Phase thresholds key off the core pool, as every other boss does; the piston
  HP is extra total health and never part of the threshold.
- The piston limb is melee/flavour only (no `patterns`), so both phases' fire
  comes from the hull guns, matching the phase descriptions.
