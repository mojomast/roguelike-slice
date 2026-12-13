# ENM-V45: level 4/5 enemy variants (data only)

## Done

- Added four data-only `EnemyDef` resources, none wired into a stage:
  - `data/enemies/ink_blot_elite.tres` (level 4): reuses `enemy_clotter`,
    hp 2.0 -> 3.6 (+80%), points 175 -> 275, fire_interval 2.6 -> 2.08
    (~25% faster), larger hitbox and a violet tint.
  - `data/enemies/rubber_drone_swarm.tres` (level 4): reuses
    `enemy_swarmling`, hp 1.3 -> 0.8, velocity 240 -> 300 px/s with a
    slightly wider/faster weave, points 100 -> 125, warmer tint.
  - `data/enemies/forge_drone_elite.tres` (level 5): reuses
    `enemy_swarmling`, hp 1.0 -> 2.0 (+100%), points 50 -> 125, gains the
    existing `coolant_leech_shot` volley at a 1.8 s interval, larger body
    and orange tint.
  - `data/enemies/slag_spitter_heavy.tres` (level 5): reuses
    `enemy_vein_crawler`, hp 2.0 -> 4.0 (+100%), points 200 -> 320,
    fire_interval 2.6 -> 3.4 (slower), velocity 150 -> 125 px/s, larger
    body and a darker tint.
- No new art keys: every variant keeps its base enemy's documented
  `sprite_key`; `tint` and `size` separate them from the base.
- Added `tests/enemies/test_enemy_variants_l45.gd` with exactly:
  - `test_variants_load_with_documented_keys`
  - `test_variants_are_stronger_or_faster_than_base`
- Did not touch stage data, existing enemies, patterns, or existing tests.

## Test results

- Target file:
  `timeout 600 tools/run_tests.sh -gselect=test_enemy_variants_l45.gd`
  - 1 script, 2 tests, 2 passing, 142 asserts.
- Whole suite: `timeout 900 tools/run_tests.sh`
  - 264 scripts, 1080 tests, 1079 passing, 1 pending/risky
    (`tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu`,
    `RenderingDevice is not available`; unrelated and pre-existing).
  - 40728 asserts.

## Assumptions

- "Elite: +50-100% hp, +25% fire rate" is applied relative to each base
  enemy. `forge_drone` has no volley, so its elite gained a level-5
  pattern (`coolant_leech_shot`) as the "tweaked pattern selection"
  instead of only an interval change.
- "Swarm: lower hp, faster move" overrides the general "higher hp" line
  for `rubber_drone_swarm`; it still scores more than its base.
- The sprite keys stay with the base art so no new ASSET_CONTRACT row is
  needed.

## Left

- A later ticket wires these variants into stage waves and, if it spawns
  them from a level's own art folder, checks the level-4/5 art coverage
  for the reused keys.
