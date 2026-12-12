# BOS-L4E: Ink Tyrant (level 4 end boss, data only)

## Done

- `data/bosses/ink_tyrant.tres` (new): the toon level's **end boss**, a towering
  cartoon ink-blot tyrant with a brush-stroke crown and two paint cannons, built
  by `BossFactory` and **not wired into any stage**.
  - Core pool **380 HP** (Heart of the Vein 380, Dreadnought 384), points 60000.
  - Hull **352x320**, four armoured ink lobes around the crimson core
    (offset `(-40, 0)`, radius 30). The core is never shielded.
  - Three phases, each adding to the previous one:
    - **Ink Wash** (100%): one slow, wide 9-blob fan every **1.2 s**
      (`ink_tyrant_a`).
    - **Brush Burst** (below 66%): adds `ink_tyrant_b`, aimed three-bullet
      bursts fired twice per trigger; interval **1.35 s**.
    - **Overpaint** (below 33%): adds `ink_tyrant_c`, the dense spinning ring,
      on top of the wash and the bursts; interval **0.85 s**.
  - Two destructible paint-cannon parts (`paint_cannon_top`,
    `paint_cannon_bottom`, 60 HP each) at `(-30, -120)` and `(-30, 120)`.
    Each fires its own aimed burst; destroying one stops that part's guns and
    never drains the tyrant's pool. Neither part shields the core.
  - Entrance / retreat / staged-death choreography follows the other bosses
    (1.4 s entrance, 1.2 s retreat, 1.8 s death chain, 8 bursts).
- `data/patterns/ink_tyrant_a.tres` (new): slow wide `enemy_big` fan
  (9 bullets, 96 deg, 120 px/s, heading left), rank-scaled count.
- `data/patterns/ink_tyrant_b.tres` (new): aimed `enemy_needle` three-bullet
  line, 14 deg spread, 350 px/s, two bursts per trigger.
- `data/patterns/ink_tyrant_c.tres` (new): dense 18-bullet `enemy_round` ring
  at 185 px/s with a 20 deg spin per volley, so the gaps sweep; rank-scaled
  count.
- `tests/boss/test_ink_tyrant.gd` (new): exactly the three named tests.
  - `test_ink_tyrant_builds_from_def` (AC-001): id/name, three phases, two
    parts, HP near the Heart/Dreadnought, ~352x320 hull, sprite/core keys,
    phase pattern ids and thresholds, wash / aimed burst / dense ring shapes,
    factory build, open core.
  - `test_ink_tyrant_has_three_phases` (AC-002): entrance finishes, then
    damage crosses 66% and 33% and the brain enters Brush Burst and Overpaint;
    each phase adds patterns and it stays in Overpaint below that.
  - `test_ink_tyrant_has_two_destructible_parts` (AC-003): a cannon takes
    damage independently, never feeds the boss pool, fires while alive, stops
    firing once destroyed, and the core stays reachable.
- Godot generated `tests/boss/test_ink_tyrant.gd.uid`; it is kept.

## Sprite key / art note

The spec's intended hull key is **`boss_ink_tyrant`**. It is not in
`docs/ASSET_CONTRACT.md` or any art set yet, and the contract file is outside
this ticket's lease, so shipping that key would fail
`tests/skins/test_asset_contract.gd` (it walks every `data/bosses/*.tres`).
Following the BOS-8 precedent, the shipped `sprite_key` is the closest existing
documented large-boss key, **`boss_overseer`** (320x320). The core uses the
required **`boss_core_warden_core`**. ART-BOS-L4E (or HOOK-L4) should add
`boss_ink_tyrant` to the asset contract and art sets, then switch `sprite_key`
in `ink_tyrant.tres` and the placeholder assertion in
`test_ink_tyrant_builds_from_def`.

## Test results

- `tools/run_tests.sh -gselect=test_ink_tyrant.gd`: **3/3 tests, 84 asserts**.
- Full `tools/run_tests.sh`: **193 scripts, 742 tests, 742 passing, 0 failing,
  0 pending, 16710 asserts**.

## Left / assumptions

- **Not wired into any stage** (per the ticket; HOOK-L4 places it).
- Placeholder hull art key `boss_overseer` until the contract gains
  `boss_ink_tyrant`; see the art note above.
- Phase thresholds key off the core pool, as every other boss does. Total
  structure HP is 380 core + 2 x 60 cannons.
- Bullets reuse existing types: `enemy_big` (wash), `enemy_needle` (bursts)
  and `enemy_round` (ring); no new bullet type was in the lease.
- Part art reuses the documented `enemy_turret` key at 64x64.
