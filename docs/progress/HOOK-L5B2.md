# HOOK-L5B2: Hive Forge sets D and E

## Done

- `data/stages/stage_5.tres` now wires the six newer level 5 enemies into the
  forge stretch (waves at or after 54.8 s), one for one, so every wave time and
  the total enemy count stay unchanged:
  - 68.6 s: bone_turret -> `steam_vent` (count 1, ground lane y 0.94)
  - 84.5 s: gear_grinder -> `hive_cell` (count 1)
  - 98.2 s: bone_turret -> `marrow_pump` (count 1)
  - 100.8 s: nerve_spitter -> `cable_snake` (count 2)
  - 109.2 s: gear_grinder -> `synapse_node` (count 1)
  - 120.5 s: piston_crawler -> `slag_spitter` (count 2)
- The nine pre-existing Hive Forge enemies are all still present, every stage_2
  wave and its time is untouched, and the existing mid-boss (Hive Guardian at
  82 s) and end boss (Forge Core) are unchanged.
- Density is exactly the pre-ticket count: **185** enemies in 64 waves.
- `tests/levels/test_stage_5_sets_de.gd` adds exactly:
  - `test_stage_5_uses_sets_d_and_e` (all six ids present, forge waves in time
    order, parked shooters never share a lane within 3 s)
  - `test_stage_5_density_is_unchanged` (+-10% of the 185 baseline)
- Godot generated `tests/levels/test_stage_5_sets_de.gd.uid` and it is kept.

## Test results seen

- `test_stage_5_sets_de.gd`: 2/2 passed, 126 asserts.
- `test_typing_level5.gd`: 8/8; `test_stage_5_hook.gd`: 2/2;
  `test_level_5.gd`: 4/4; `test_levels_4_5_data_lint.gd`: 4/4.
- `test_level5_autopilot.gd` (seeds 0-7): 2/2 passed.
- `test_autopilot_v2.gd`: 3/3 passed.
- `test_run_sim.gd`: 3/3 passed.
- Full suite `timeout 900 tools/run_tests.sh`: **254 scripts, 1051 tests,
  1050 passing, 1 pending** (`test_neon_storm` needs a RenderingDevice), 39227
  asserts, 177.4 s (final run; an earlier full run was 182.8 s, also green).

## Rebalancing note

The first composition put all six new enemies in larger count-2/count-3 slots;
seed 2 still finished the sector but could not kill the Forge Core before the
boss timer. I moved four of the six into existing count-1 waves (steam_vent,
hive_cell, marrow_pump, synapse_node) and kept cable_snake/slag_spitter at
count 2. Total count stayed 185 and seeds 0-7 pass again.

## Assumptions / limits

- No `tests/typing/*` or `data/typing/*` file was edited; the typing roster
  enemies (forge_drone, dart, weaver) remain in the stage waves.
- Only `data/stages/stage_5.tres`, the new test plus its `.uid`, and this note
  were authored. The import pass created unrelated untracked `.import`/`.uid`
  side files that are not part of this ticket's diff.
