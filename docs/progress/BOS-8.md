# BOS-8: Heart of the Vein (end boss, data only)

## Done

- `data/bosses/heart_of_the_vein.tres` (new): the blood level's **end boss**,
  a giant beating heart built by `BossFactory` and **not wired into any stage**.
  - Core pool **380 HP** (the Dreadnought is 384), points 60000.
  - Hull **352x320**, four armoured lobes that leave the crimson core
    (offset `(-40, 0)`, radius 30) reachable. The core is never shielded.
  - Three phases:
    - **Pulse** (100%): one slow heartbeat every **1.2 s** firing
      `heart_pulse`.
    - **Arteries** (below 66%): the phase and the three artery parts lash
      `heart_artery_lash` aimed three-bullet lines; the heart still pulses
      between lashes.
    - **Bleed-out** (below 30%): fast pulse rings (`fire_interval = 0.6`)
      alternating with the slow falling `heart_bleed` rain.
  - Three destructible artery parts (`artery_top`, `artery_bottom`,
    `artery_side`, 70 HP each, `exposes_core = false`) at `(-30, -120)`,
    `(-30, 120)` and `(110, 0)`. Each fires its own aimed lash; destroying one
    stops that part's guns and never drains the heart's pool.
  - Entrance / retreat / staged-death choreography follows the other bosses
    (1.4 s entrance, 1.2 s retreat, 1.8 s death chain, 8 bursts).
- `data/patterns/heart_pulse.tres` (new): 12-drop ring of `enemy_big` blood
  orbs at 125 px/s with a 15 deg spin per volley, so the gaps between drops
  move; rank-scaled count.
- `data/patterns/heart_artery_lash.tres` (new): aimed three-bullet `enemy_needle`
  line, 14 deg spread, 360 px/s.
- `data/patterns/heart_bleed.tres` (new): slow five-drop `enemy_violet` fan
  fired downward (90 deg, 95 px/s) from 240 px above the heart, reading as
  blood rain falling from the top.
- `tests/boss/test_heart_of_the_vein.gd` (new): exactly the three named tests.
  - `test_heart_builds_from_def` (AC-001): id/name, three phases, three artery
    parts, HP close to the Dreadnought, ~352x320 hull, phase pattern ids,
    pulse ring / aimed lash / downward paint rain shapes, factory build, open
    core and per-artery aimed guns.
  - `test_heart_has_three_phases` (AC-002): entrance finishes, then damage
    crosses 66% and 30% and the brain enters Arteries and Bleed-out; it stays
    in Bleed-out below that.
  - `test_heart_artery_parts_are_destructible` (AC-003): a part takes damage
    independently, never feeds the boss pool, fires while alive, and stops
    firing (no new bullets) once destroyed; the core stays open.
- Godot generated `tests/boss/test_heart_of_the_vein.gd.uid`; it is kept.

## Sprite key / art note

The spec's intended hull key is **`boss_heart_of_the_vein`**. It is not in
`docs/ASSET_CONTRACT.md` or any art set yet, and the contract/level-art files are
outside this ticket's lease, so shipping it would fail
`tests/skins/test_asset_contract.gd` and `tests/levels/test_level_one_art.gd`.
The shipped `sprite_key` is the closest existing documented key,
**`boss_overseer`** (320x320, the nearest round, large boss silhouette that
resolves from `assets/level1/extras`). The core uses the required
`boss_core_warden_core`. When `boss_heart_of_the_vein` lands in the asset
contract and the art sets, switch `sprite_key` in `heart_of_the_vein.tres` and
update the placeholder assertion in `test_heart_builds_from_def`.

## Test results

- `tools/run_tests.sh -gselect=test_heart_of_the_vein.gd`: **3/3 tests, 81
  asserts**.
- Full `tools/run_tests.sh`: **128 scripts, 460 tests, 460 passing, 0 failing,
  0 pending, 11436 asserts**.

## Left / assumptions

- **Not wired into any stage** (per the ticket; a later ticket places it).
- Placeholder hull art key `boss_overseer` until the contract gains
  `boss_heart_of_the_vein`; see the art note above.
- Total structure HP is 380 core + 3 x 70 arteries. Phase thresholds key off
  the core pool, as every other boss does.
- "Blood-drop" bullets reuse the existing red `enemy_big` orb (pulse) and
  `enemy_violet` (rain); no new bullet type was in the lease.
- Arteries do not shield the core (the spec does not ask for a shielded core),
  so the heart is always reachable, matching the Overseer's pods.
