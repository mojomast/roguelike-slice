# BOS-6: Hive Mother mid-boss

## Done

- `data/bosses/hive_mother.tres` (new): a **data-only** mid-boss (not wired
  into any stage), modelled on `gatekeeper.tres` / `overseer.tres`.
  - Core pool **112 HP** plus two **16 HP** egg sacs, so the full fight is
    **144 HP**, the same total as the Gatekeeper (110 + 17 + 17).
  - Hull **288x224**, between the Gatekeeper (200x150) and the full Core
    Warden (300x220) in footprint.
  - Two phases: **Spores** (opening) and **Lash** (`starts_below = 0.5`).
  - Two destructible egg-sac parts (`sac_top`, `sac_bottom`), each firing the
    existing small aimed `weaver_aimed` pattern. They do not shield the core,
    so the core is always reachable.
  - Entrance / retreat / staged-death choreography follows the other bosses
    (1.2 s entrance, 1.2 s retreat, 1.5 s death chain, 7 bursts).
- `data/patterns/hive_spores.tres` (new): slow wide ring of 18
  `enemy_violet` orbs at 90 px/s, with a 9 deg spin between volleys so each
  ring is offset and leaves gaps; two bursts per trigger.
- `data/patterns/hive_lash.tres` (new): fast aimed three-way line of
  `enemy_needle` shots (16 deg spread, 340 px/s, two bursts).
- Phase Lash alternates `hive_lash` with the existing `boss_spiral` short
  spiral (the emitter cycles the phase's pattern array in order).
- `tests/boss/test_hive_mother.gd` (new): exactly the three named tests.
  - `test_hive_mother_builds_from_def`: id/name, two phases, two egg sacs,
    HP close to the Gatekeeper, phase patterns, ring/aimed/fast pattern
    shape checks, factory build and per-sac aimed guns.
  - `test_hive_mother_phases_progress_with_damage`: entrance finishes, damage
    crosses 50% and the brain enters Lash; there is no third phase.
  - `test_hive_mother_is_mid_boss_sized`: hull is about 288x224, a smaller
    footprint than the Core Warden and a little larger than the Gatekeeper.
- Godot generated `tests/boss/test_hive_mother.gd.uid`; it is kept in the
  diff.

## Sprite key / art note

The spec's intended hull key is **`boss_hive_mother`**. It is not yet in
`docs/ASSET_CONTRACT.md` or `data/art/`, and those files are outside this
ticket's lease, so shipping it would fail `tests/skins/test_asset_contract.gd`
and `tests/levels/test_level_one_art.gd`. The shipped `sprite_key` is the
closest existing mid-boss key, **`boss_gatekeeper`** (documented, resolves
from `assets/level1/extras`). The core uses the required
`boss_core_warden_core`. A later art/contract ticket should add
`boss_hive_mother` and switch this `.tres` to it.

## Test results

- `tools/run_tests.sh -gselect=test_hive_mother.gd`: **3/3 tests, 42 asserts**.
- Full `tools/run_tests.sh`: **119 scripts, 433 tests, 430 passing, 3
  pre-existing pending/risky, 0 failing, 10427 asserts**. The three pending
  tests are the existing HOOK-3 / HOOK-5A / HOOK-5B stage-hookup holds and are
  unrelated to this data-only boss.

## Left / assumptions

- **Not wired into a stage** (per the ticket; a later ticket places it).
- `boss_gatekeeper` is the placeholder hull art key until the contract gains
  `boss_hive_mother`; see the art note above.
- Only two new pattern files were in the lease, so the Lash phase's "short
  spiral" half reuses the existing `boss_spiral` pattern rather than a new
  `hive_*` spiral file.
- Total HP counts the core plus both egg sacs (112 + 16 + 16 = 144), matching
  the Gatekeeper's total. Phase thresholds key off the core pool, as every
  other boss does.
