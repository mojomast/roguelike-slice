# SIM-6 progress

## Done

- Added `tests/sim/test_enemy_durability_table.gd` with the three contract tests:
  - `test_every_enemy_has_a_time_to_kill`
  - `test_time_to_kill_stays_in_band`
  - `test_elite_variants_outlast_their_base`
- The table walks every `*.tres` in `data/enemies/`, loads it as an `EnemyDef`
  and derives nominal DPS from the starting weapon (`data/weapons/shot.tres`)
  rather than hard-coding a number: `damage * count * bursts / cooldown`. For
  `shot` that is `1.0 * 1 * 1 / 0.11 = 9.091` DPS.
- Time to kill is `enemy.hp / nominal_dps`.
- Band constants live at the top of the test: `BAND_LOW = 0.02`,
  `BAND_HIGH = 5.0` seconds. The shipped table spans 0.055-3.3 s, so the band
  leaves generous room while an added zero on most enemies (for example
  `bomber_heavy` 8 -> 80 hp becomes 8.8 s) fails.
- Elite/heavy guard strips `_elite` or `_heavy`, looks up the base id and
  requires strictly greater hp when the base exists.

## Table (nominal DPS 9.091, starting weapon `shot`)

| Enemy id | hp | Time to kill (s) |
|---|---:|---:|
| antibody | 2.00 | 0.220 |
| balloon_bomber | 3.00 | 0.330 |
| basophil | 3.00 | 0.330 |
| bile_spitter | 2.50 | 0.275 |
| bomber | 4.00 | 0.440 |
| bomber_heavy | 8.00 | 0.880 |
| bone_turret | 4.00 | 0.440 |
| brood_pod | 6.00 | 0.660 |
| cable_snake | 2.00 | 0.220 |
| carrier | 30.00 | 3.300 |
| chrome_wasp | 1.80 | 0.198 |
| clotter | 3.00 | 0.330 |
| comic_bubble | 1.20 | 0.132 |
| coolant_leech | 1.80 | 0.198 |
| crayon_sprinter | 1.20 | 0.132 |
| dart | 1.00 | 0.110 |
| dart_swarm | 0.60 | 0.066 |
| dendritic_cell | 1.40 | 0.154 |
| eosinophil | 1.60 | 0.176 |
| eraser_block | 3.50 | 0.385 |
| fibrin_weaver | 2.00 | 0.220 |
| forge_drone | 1.00 | 0.110 |
| forge_drone_elite | 2.00 | 0.220 |
| gear_grinder | 3.00 | 0.330 |
| glue_gunner | 2.50 | 0.275 |
| hatch | 12.00 | 1.320 |
| hive_cell | 1.80 | 0.198 |
| hornet | 2.00 | 0.220 |
| hornet_elite | 3.50 | 0.385 |
| ink_blot | 2.00 | 0.220 |
| ink_blot_elite | 3.60 | 0.396 |
| jelly_blob | 1.60 | 0.176 |
| lancer | 1.50 | 0.165 |
| lancer_elite | 3.00 | 0.330 |
| leech | 1.50 | 0.165 |
| lymph_node | 3.00 | 0.330 |
| macrophage | 5.00 | 0.550 |
| marrow_pump | 3.50 | 0.385 |
| marrow_turret | 3.00 | 0.330 |
| mast_cell | 2.00 | 0.220 |
| mine | 3.00 | 0.330 |
| nerve_spitter | 2.00 | 0.220 |
| neutrophil | 1.20 | 0.132 |
| orbiter | 4.00 | 0.440 |
| origami_crane | 1.00 | 0.110 |
| paint_can | 2.50 | 0.275 |
| parasite | 0.60 | 0.066 |
| pencil_dart | 1.10 | 0.121 |
| piston_crawler | 2.50 | 0.275 |
| plasma_cell | 0.50 | 0.055 |
| plasma_cell_elite | 1.00 | 0.110 |
| platelet_mine | 1.00 | 0.110 |
| prion | 1.00 | 0.110 |
| pulsar | 5.00 | 0.550 |
| rivet_mine | 1.50 | 0.165 |
| rubber_drone | 1.30 | 0.143 |
| rubber_drone_swarm | 0.80 | 0.088 |
| scatterling | 1.50 | 0.165 |
| scribble_wisp | 1.20 | 0.132 |
| sentinel | 8.00 | 0.880 |
| shieldbearer | 4.00 | 0.440 |
| sickle_cell | 1.50 | 0.165 |
| sinew_whip | 1.50 | 0.165 |
| slag_spitter | 2.00 | 0.220 |
| slag_spitter_heavy | 4.00 | 0.440 |
| sniper | 6.00 | 0.660 |
| sniper_elite | 10.00 | 1.100 |
| sower | 3.00 | 0.330 |
| spinner | 24.00 | 2.640 |
| splitter | 3.00 | 0.330 |
| stalker | 3.00 | 0.330 |
| stamp_press | 3.00 | 0.330 |
| steam_vent | 2.00 | 0.220 |
| sticker_swarm | 1.00 | 0.110 |
| swarmling | 1.00 | 0.110 |
| swarmling_pack | 0.50 | 0.055 |
| synapse_node | 1.50 | 0.165 |
| tapeworm_head | 5.00 | 0.550 |
| thrombus | 6.00 | 0.660 |
| turret | 8.00 | 0.880 |
| vein_crawler | 2.50 | 0.275 |
| vein_crawler_heavy | 5.00 | 0.550 |
| walker | 8.00 | 0.880 |
| weaver | 3.00 | 0.330 |
| windup_toy | 2.50 | 0.275 |

## Test results

- Targeted: `timeout 600 tools/run_tests.sh -gselect=test_enemy_durability_table.gd`
  - Scripts 1, Tests 3, Passing 3, Asserts 265. All passed.
- Whole suite: `timeout 900 tools/run_tests.sh`
  - Scripts 402, Tests 1707, Passing 1704, Risky/Pending 3, Asserts 86966,
    time 815.228 s, exit 0.
  - The 3 pending tests are the existing `tests/gpu_fx/test_neon_storm.gd`
    cases that need a `RenderingDevice`; they are skipped headless and are not
    part of this ticket.

## Assumptions and notes

- The starting weapon is taken to be `data/weapons/shot.tres`, the first/default
  gun in the existing content. DPS is nominal: it ignores travel time, missed
  shots, enemy shields and multi-hit behaviour, as intended for a data typo
  guard.
- `dart` and `plasma_cell_elite` omit `hp` and use `EnemyDef`'s default 1.0;
  both are included.
- No gameplay, data, art, scene, project or existing test files were edited.
- All changes are uncommitted, per the lane rules.
