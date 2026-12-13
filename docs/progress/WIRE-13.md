# WIRE-13: level 5 enemies use their own sprite keys

## What is done

- Changed only the `sprite_key` line in each of the fifteen level 5 enemy defs:
  `piston_crawler` -> `enemy_piston_crawler`, `sinew_whip` -> `enemy_sinew_whip`,
  `chrome_wasp` -> `enemy_chrome_wasp`, `nerve_spitter` -> `enemy_nerve_spitter`,
  `bone_turret` -> `enemy_bone_turret`, `forge_drone` -> `enemy_forge_drone`,
  `coolant_leech` -> `enemy_coolant_leech`, `rivet_mine` -> `enemy_rivet_mine`,
  `gear_grinder` -> `enemy_gear_grinder`, `steam_vent` -> `enemy_steam_vent`,
  `cable_snake` -> `enemy_cable_snake`, `hive_cell` -> `enemy_hive_cell`,
  `marrow_pump` -> `enemy_marrow_pump`, `slag_spitter` -> `enemy_slag_spitter`,
  `synapse_node` -> `enemy_synapse_node`. Stats, sizes, hitbox radii, movement
  and patterns are untouched.
- Added the fifteen new keys to `data/art/level1_keys.tres` `frame_counts`, each
  with a count of `1`. The build scripts declare every one of these images as a
  static `"kind": "sprite"` and the PNGs measure `48x44`, so they are single
  frames; no `loop_frames` entry is needed (a one-frame loop is already the
  default).
- Added fifteen enemy rows to the Enemies table in `docs/ASSET_CONTRACT.md`
  (logical `24x22`, PNG `48x44`, `1` frame, enemy name and level 5 biomech).
- Added `tests/enemies/test_level5_enemy_keys.gd` with exactly the two named
  tests:
  - `test_level5_enemies_use_their_own_keys` loads each def from its `.tres`
    and checks its `sprite_key` is `enemy_<id>`.
  - `test_level5_enemy_keys_resolve_in_level_dir` resolves each key through the
    `biomech` skin and checks the path is under `res://assets/level5`, ends in
    the key's own PNG name, does not come from any `search_dirs` folder or the
    fallback set, and uses the frame count declared in the key map.
- Kept the `.uid` Godot generated for the new test script.

## Test results seen

- Targeted: `timeout 600 tools/run_tests.sh -gselect=test_level5_enemy_keys.gd`
  - 1 script, 2/2 tests passing, 181 asserts.
- Whole suite: `timeout 900 tools/run_tests.sh`
  - 259 scripts, 1058 tests: 1055 passing, 2 failing (the blockers below),
    1 pending (`test_impulse_semantics_match_cpu`, RenderingDevice unavailable
    headless), 39,524/39,530 asserts.
  - Both failures are the existing out-of-lease tests that still pin the stand-in
    keys this ticket replaces; no other test regressed.

## What is left / blockers

Per the hard rule, existing tests that pin a stand-in key were not edited. These
six assertions now expect the retired borrowed keys and must be updated by hand
(only the expected value changes; do not weaken or skip the tests):

- `tests/enemies/test_level5_enemies_a.gd:61` expects `enemy_vein_crawler` for
  `piston_crawler`; now `enemy_piston_crawler`.
- `tests/enemies/test_level5_enemies_a.gd:62` expects `enemy_weaver` for
  `sinew_whip`; now `enemy_sinew_whip`.
- `tests/enemies/test_level5_enemies_a.gd:63` expects `enemy_hornet` for
  `chrome_wasp`; now `enemy_chrome_wasp`.
- `tests/enemies/test_level5_enemies_e.gd:68` expects `enemy_marrow_turret` for
  `marrow_pump`; now `enemy_marrow_pump`.
- `tests/enemies/test_level5_enemies_e.gd:69` expects `enemy_vein_crawler` for
  `slag_spitter`; now `enemy_slag_spitter`.
- `tests/enemies/test_level5_enemies_e.gd:70` expects `enemy_orbiter` for
  `synapse_node`; now `enemy_synapse_node`.

Nothing else is left; once those six expectations are updated the whole suite is
green (the single pending GPU test is a pre-existing headless infrastructure
skip).

## Assumptions

- The art is static for now: every level 5 enemy PNG is `48x44` and the build
  scripts call it `"kind": "sprite"`, so the real frame layout is one frame per
  key. `frame_counts` values of `1` make that explicit for the key map.
- The contract's "Logical size" column is `24x22` because the shipped PNG is
  `48x44`, i.e. 2x the logical size; the biomech set uses `fit_to_size`, so the
  per-def `size` fields are unchanged and still drive drawing and collision.
- Generated `.import` caches and foreign `.uid` files from the headless import
  pass were removed; only the new test script's `.uid` is retained.
