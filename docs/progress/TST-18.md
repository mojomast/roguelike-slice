# TST-18: UI coverage file A

## Done

Added `tests/ui/test_ui_coverage_a.gd` (+ Godot-generated `.uid`) with 9 tests
(34 asserts) for the headless-safe `src/ui` scripts that had no dedicated
behavioural tests. No production code, data, assets or existing tests changed.

Contained `test_coverage_file_loads_and_runs` (asserts true) plus these covered
scripts:

- `src/ui/edge_glow.gd` (`EdgeGlow`) - the only `src/ui` script whose
  `class_name` and filename appear in no test.
  - `test_edge_glow_additive_material_is_additive_and_unshaded`
  - `test_edge_glow_draw_is_a_noop_for_invisible_or_hairline_bands`
- `src/ui/glyph_sheet.gd` (`GlyphSheet`) - only referenced incidentally by
  `tests/levels/test_level_one_art.gd` (which is gated on level-1 art); no
  standalone unit test of its defaults, index fallback or width maths.
  - `test_glyph_sheet_defaults`
  - `test_glyph_sheet_glyph_index_falls_back_to_upper_case`
  - `test_glyph_sheet_text_width_scales_with_cell_and_tracking`
  - `test_glyph_sheet_from_key_is_null_for_empty_or_unknown_keys`
- `src/ui/hud_layout_def.gd` (`HudLayoutDef`) - only used as a typed data
  holder in `tests/skins/test_asset_contract.gd`; no behavioural test.
  - `test_hud_layout_def_defaults_match_the_procedural_hud`
  - `test_hud_layout_def_duplicate_round_trips_fields`

Discovery method: for every `.gd` under `src/ui/` (including `typing/`), grep
`tests/` for its `class_name` or filename. Only `EdgeGlow` had zero hits.
`GlyphSheet` and `HudLayoutDef` had only the incidental references above, so
they were added as the next-lowest-coverage pure/headless-safe scripts.

## Skipped uncovered/partly covered scripts

- `DangerOverlay`, `FeverOverlay`, `BloodMeter`, `ScorePopups`, `Hud`,
  `DraftPicker`, `PauseMenu`, `EndScreen`, `TitleScreen`, `IntroCinematic`,
  `RunOptionsPanel`, `FusionHud`, `CodexPanel`, `SectorMap`,
  `TypingGlyphLayout`, `TypingTicker`, `TypingWordTags` - each already has a
  dedicated or behavioural test referencing it (e.g. `test_danger_overlay.gd`,
  `test_title_sequence.gd` covers `IntroCinematic`/`FusionHud`,
  `tests/core/test_sector_map.gd` instantiates `SectorMap`, `test_typing_ui.gd`
  covers the typing widgets).
- `SectorMap` was not unit-tested here because its `@onready` scene nodes and
  tween-driven offer flow need the packed scene/tree; the existing core test
  already covers its integration.

## Test results

- Named file: `timeout 600 tools/run_tests.sh -gselect=test_ui_coverage_a.gd`
  - 1 script, 9 tests, 9 passing, 0 failing, 34 asserts, 0.43 s.
- Whole suite: `timeout 900 tools/run_tests.sh`
  - 271 scripts, 1115 tests, 1114 passing, 0 failing, 1 pending, 44075
    asserts, 280.49 s.
  - The pending test is the pre-existing
    `tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu`
    ("RenderingDevice is not available") and is unrelated to this ticket.
  - Godot's usual exit-time ObjectDB/resource leak warnings remain.

## Assumptions / notes

- No assertion was dropped: all assertions pass on current data. No behaviour
  looked like a bug in the covered scripts.
- `EdgeGlow.draw()` is only asserted on its early-out paths (transparent colour
  or hairline thickness) because `draw_polygon` is only legal inside
  `NOTIFICATION_DRAW`; the real geometry is already exercised visually by the
  fever/danger overlays. The test also confirms the pooled point/colour arrays
  stay at 4 entries.
- Whole-suite totals include the new file. The first import pass created
  untracked `assets/**/*.import` side files; they are outside this ticket's
  lease and were left untouched. Only the three assigned files are part of
  this change.

## Left

Nothing.
