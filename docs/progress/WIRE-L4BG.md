# WIRE-L4BG: wire level 4's bespoke Cel Shock parallax

## Done

- `data/levels/level_4.tres`: replaced the three generic placeholder
  `backgrounds` sub-resources with four bespoke ones, back to front:
  - `bg_l4a_sky`, placeholder `bg_layer_0`, speed 6.0, tint
    `Color(0.85, 0.85, 0.9, 1)`
  - `bg_l4a_far`, placeholder `bg_layer_1`, speed 16.0, tint
    `Color(0.7, 0.7, 0.8, 0.85)`
  - `bg_l4a_mid`, placeholder `bg_layer_2`, speed 34.0, tint
    `Color(0.55, 0.55, 0.65, 0.7)` (dimmed hard to keep bullets readable)
  - `bg_l4a_near`, default placeholder, speed 72.0, tint
    `Color(1, 1, 1, 0.95)`
  - Old `Resource_bg_far/mid/near` sub-resources removed. `boss_backgrounds`
    (`bg_l1b_far/mid/near`), track, music, stage, palette, hero and every
    other field are unchanged.
- `docs/ASSET_CONTRACT.md`: added four `bg_l4a_*` rows to the background
  layers table (same format as the `bg_l1a_*` rows; no `bg_l2a_*` rows exist).
- `data/art/level1_keys.tres`: added aliases `bg_l4a_sky/far/mid/near` ->
  `bg_l1a_sky/far/mid/near` so the level 1 set resolves the keys through its
  own art (needed by the contract and level 1 art tests). `toon_cel.tres` has
  `root_dir = res://assets/level4` and `SkinDef` scans folders recursively, so
  the level 4 set resolves `bg_l4a_*` from `assets/level4/backgrounds/`
  directly, with the key itself winning over the alias.
- `tests/levels/test_level4_backgrounds_wired.gd` (+ `.uid`): the four named
  tests. Textures resolve to 1920x1080 PNGs through the level art set.

## Tests run (this sandbox, `tools/run_tests.sh -gselect=<file>`)

| Test file | Result |
|---|---|
| `test_level4_backgrounds_wired.gd` | 4/4 passing, 44 asserts |
| `test_asset_contract.gd` | 4/4 passing, 453 asserts |
| `test_level_one_art.gd` | 16/16 passing, 518 asserts |
| `test_level_4.gd` | 6/6 passing, 833 asserts |
| `test_background_layer_def.gd` | 2/2 passing, 289 asserts |
| `test_boss_backdrops_l45.gd` | 3/3 passing, 107 asserts |
| `test_levels_4_5_data_lint.gd` | 4/4 passing, 1298 asserts |
| `test_level_2.gd` | 4/4 passing |
| `test_level_3.gd` | 8/8 passing |
| `test_level_def_integrity.gd` | 4/4 passing |
| `test_level_art.gd` | 9/9 passing |
| `test_level2_boss_backdrop.gd` | 2/2 passing |
| `test_skins.gd` | 5/5 passing |
| `test_level45_art_coverage.gd` | 2/2 passing |
| `test_skin_validator.gd` | 4/4 passing |
| `test_parallax_backdrop.gd` | 3/3 passing |
| `test_track_boss_backdrop.gd` | 4/4 passing |
| `test_level4_autopilot.gd` | 2/2 passing |
| `test_run_loop_wiring.gd` | 7/7 passing |

Full suite not run locally (velocity rule): GitHub CI is the full-suite gate.

## Left / assumptions

- Nothing left. The art set finds the files under `backgrounds/` recursively,
  so no `data/art` key-map or search-dir change was needed for level 4.
- The near layer keeps the default placeholder id (`bg_layer_0`) instead of
  declaring none, matching level 1's near layer and the background test that
  requires a non-empty placeholder.
- The first Godot import pass generated untracked `*.import` sidecars in
  `assets/` (outside this ticket's lease); they were not edited by hand and are
  not part of this change. The new test `.uid` is kept.
