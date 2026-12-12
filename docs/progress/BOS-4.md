# BOS-4: Dreadnought

## Done

- `data/bosses/dreadnought.tres` (new): a data-only long battleship built by
  `BossFactory`. Core pool **384 HP** (~1.2x the Core Warden's 320 HP); points
  60000. Long hull (`480x180`) with four armoured hull plates that leave the
  front core lane open. Entrance/retreat/death choreography follows the other
  bosses (1.3 s entrance, 1.2 s retreat, 1.6 s staged death with 8 bursts).
- Three phases:
  - **Broadside** (100%): three destructible turrets fire aimed bursts.
  - **Flak** (below 66%): `dread_flak` slow rings plus the existing
    `boss_stream` aimed lines.
  - **Finale** (below 30%): `dread_finale` fast rotating spiral with gaps.
- Three destructible turret parts: `turret_fore`, `turret_aft`,
  `turret_stern`. All are destructible. `turret_fore` and `turret_aft` carry
  `exposes_core = true`, so the core stays shielded until those two are
  destroyed, matching the spec's "shielded until two are destroyed". The stern
  turret does not shield the core and can still be shot down afterwards.
- `data/patterns/dread_broadside.tres` (new): aimed violet fan, 3 bullets,
  34 deg spread, 175 px/s, three bursts 0.16 s apart.
- `data/patterns/dread_flak.tres` (new): 16-bullet ring, slow 90 px/s, 7 deg
  spin, rank-scaled count.
- `data/patterns/dread_finale.tres` (new): 7-bullet ring at 235 px/s with 19 deg
  spin per volley, so the gaps rotate quickly.
- `tests/boss/test_dreadnought.gd` (new): exactly the three named tests.
  - `test_dreadnought_builds_from_def`: id, three phases, three parts, two
    exposing turrets, ~1.2x Core Warden HP, factory build, armoured starting
    core, phase pattern ids and Finale threshold.
  - `test_dreadnought_phases_progress_with_damage`: entrance finishes, damage
    crosses 66% and 30% and the brain enters Flak and Finale.
  - `test_dreadnought_parts_are_destructible`: part damage is independent of
    the boss pool, all three turrets can be destroyed, and the core opens once
    both shield turrets are gone.
- Godot generated `tests/boss/test_dreadnought.gd.uid`; it is kept.

## Sprite key / art note

The spec's intended hull key is **`boss_dreadnought`**, but that key is not yet
in `docs/ASSET_CONTRACT.md` or any art set, and those files are outside this
ticket's lease. To keep `tests/skins/test_asset_contract.gd` and
`tests/levels/test_level_one_art.gd` green, the shipped `sprite_key` is the
closest existing key, `boss_core_warden`. The core uses the requested existing
key `boss_core_warden_core`. A follow-up art/contract ticket should add
`boss_dreadnought` and switch this `.tres` to it.

## Test results

- `tools/run_tests.sh -gselect=test_dreadnought.gd`: **3/3 tests, 33 asserts**.
- Full `tools/run_tests.sh`: **96 scripts, 364 tests, 364 passing, 0 failing,
  8145 asserts**. `tests/sim/*`, the autopilot seed runs and the asset-contract
  / level-art tests are inside that suite and stay green.

## Left / assumptions

- **Not wired into any stage** (per the ticket; a later ticket places it).
- `boss_core_warden` is a placeholder hull key until the art contract gains
  `boss_dreadnought`; see the art note above.
- HP is interpreted as the core pool (384), so the full fight with three 70 HP
  turrets is 594 HP. The Core Warden comparison is against its 320 HP core.
- Only two of the three turrets expose the core because `BossBrain` opens the
  core when every `exposes_core` part is gone; the spec wants two turrets to
  break the shield while the third remains destructible.
