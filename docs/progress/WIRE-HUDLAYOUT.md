# WIRE-HUDLAYOUT progress

## Done

- Added `data/ui/hud_hardsurface_pixel.tres`, `data/ui/hud_blood_flesh.tres`,
  `data/ui/hud_toon_cel.tres` and `data/ui/hud_biomech.tres`: each is a copy of
  `data/ui/hud_neon_synthwave.tres` (same rects, `frame_key = "hud_frame"`,
  `power_bar_art_slots` 6 via the shared default, `power_bar_plate` at the
  level 1 value, and the same `frame_tint` because no level's `ui_hud/NOTES.md`
  asks for a tint change).
- Added `hud = ExtResource(...)` plus one new `ext_resource` line to
  `data/levels/level_2.tres` .. `level_5.tres`. Nothing else in those files
  changed, so levels 2-5 now draw their bespoke HUD frame, power bar and boss
  bar without changing gameplay.
- Added `tests/levels/test_level_hud_layouts.gd` with the three named tests:
  - `test_levels_1_to_5_declare_a_hud_layout`
  - `test_each_level_frame_resolves_to_its_own_ui_hud`
  - `test_level_layouts_keep_level1_rects`
- Godot created `tests/levels/test_level_hud_layouts.gd.uid` during the import
  pass; kept with the new test.

## Test results (all run with `timeout 600 tools/run_tests.sh -gselect=<file>`)

| test file | result |
|---|---|
| `tests/levels/test_level_hud_layouts.gd` | 3/3 passed |
| `tests/skins/test_level_hud_sets.gd` | 2/2 passed |
| `tests/ui/test_hud.gd` | 4/4 passed |
| `tests/ui/test_hud_blood_meter.gd` | 3/3 passed |
| `tests/ui/test_hud_readability.gd` | 4/4 passed |
| `tests/ui/test_shop_hud_overlap.gd` | 3/3 passed |
| `tests/levels/test_level_2.gd` | 4/4 passed |
| `tests/levels/test_level_3.gd` | 8/8 passed |
| `tests/levels/test_level_4.gd` | 6/6 passed |
| `tests/levels/test_level_5.gd` | 4/4 passed |
| `tests/levels/test_level_library.gd` | 7/7 passed |
| `tests/levels/test_level_def_integrity.gd` | 4/4 passed |
| `tests/run/test_run_loop_wiring.gd` | 7/7 passed |
| `tests/skins/test_asset_contract.gd` | 4/4 passed |
| `tests/levels/test_level_one_art.gd` | 16/16 passed |

`test_run_loop_wiring.gd` prints two `Condition "!is_inside_tree()" is true`
engine errors while still reporting 7/7 passed; the same messages appear
without this ticket's data changes (no code touched), so they are pre-existing
and benign for this UI-only change.

The key rule did not need a new sprite key: `hud_frame` was already documented
in `docs/ASSET_CONTRACT.md` and already resolves from the level 1 art set, so
no alias was added.

## Left / assumptions

- Nothing left. No shared contract, code, tests or assets were modified.
- Assumption: `power_bar_art_slots` may stay at the `HudLayoutDef` default (6),
  matching `hud_neon_synthwave.tres`, since the ticket asks for a copy of that
  file rather than explicit overrides.
- Full GUT suite was not run in this sandbox per the test rule; GitHub CI is the
  full-suite gate.
