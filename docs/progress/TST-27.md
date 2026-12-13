# TST-27: UI coverage B (late-alphabet gap)

## What is done

- Inventoried every script under `src/ui/` (including `src/ui/typing/`) and grepped
  `tests/` for each script's `class_name` and file name.
- Exactly one script had no test reference: `src/ui/edge_glow.gd` (`EdgeGlow`).
  Everything else (including `src/ui/typing/*` and the late-alphabet screens such
  as `title_screen.gd`, `sector_map.gd`, `score_popups.gd`, `pause_menu.gd`,
  `run_options_panel.gd`) already has at least one existing test that names its
  class or file, so it was skipped per the ticket (TST-18 owns the alphabetical
  sweep from the start).
- Added `tests/ui/test_ui_coverage_b.gd` with 5 focused, headless-safe tests:
  - `test_coverage_file_loads_and_runs` (trivial non-empty smoke test)
  - `test_edge_glow_starts_with_a_four_point_buffer`
  - `test_edge_glow_additive_material_is_additive_and_unshaded`
  - `test_edge_glow_draw_skips_invisible_colour_and_hairline`
  - `test_edge_glow_draws_mitred_bands_inside_the_rect` (runs a real `_draw`
    through a small test-only `Node2D` probe and checks the mitred corner
    geometry current behaviour produces)
- Godot generated `tests/ui/test_ui_coverage_b.gd.uid`, kept in the diff.

## Scripts covered

| Script | Tests |
|---|---|
| `src/ui/edge_glow.gd` (`EdgeGlow`) | 4 behaviour tests + the smoke test |

## Uncovered scripts skipped and why

Only `edge_glow.gd` was uncovered. Every other `src/ui/**/*.gd` is already
referenced by an existing test, so none were added. Nothing was skipped for
window/GPU/audio reasons: no remaining uncovered script required them.

## Test results seen

- Targeted: `timeout 600 tools/run_tests.sh -gselect=test_ui_coverage_b.gd`
  - 1 script, 5 tests, 5 passing, 14 asserts.
- Whole suite: `timeout 900 tools/run_tests.sh`
  - 279 scripts, 1131 tests, 1128 passing, 3 pending/risky, 44782 asserts.
  - The 3 pending tests are the pre-existing `tests/gpu_fx/test_neon_storm.gd`
    tests that report `RenderingDevice is not available` in this headless,
    GPU-less environment. No failures.

## Notes / assumptions

- No production code, data, assets or existing tests were changed.
- Some EdgeGlow assertions on current behaviour were intentionally not written
  because they look like design choices rather than strong invariants (e.g. the
  exact additive material defaults beyond blend/light mode) or would need a GPU
  to observe pixels; the geometry test covers the pure draw math instead.
- The import pass created many untracked `.import` files under `assets/` and
  `.uid` files for existing scripts. Those are generated artifacts outside this
  ticket's lease and were removed, leaving only the assigned files.
