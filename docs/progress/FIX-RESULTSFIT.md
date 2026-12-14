# FIX-RESULTSFIT progress

## Done

- `src/ui/end_screen.tscn`: the variable block (`Stats`, `Mods`, `Discoveries`,
  plus the runtime `Detail`, `ShareCode` and `History` children) now lives inside
  a `%Scroll` `ScrollContainer` (`vertical_scroll_mode = auto`, horizontal
  disabled) with a `Content` `VBoxContainer`. `Title`, `Mode`, `NewBest`,
  `Subtitle` and `Buttons` stay outside the scroll area, so they are always laid
  out. Every unique-name node and `%Name` access is unchanged.
- `src/ui/end_screen.gd`:
  - `PANEL_MAX_FRAC := 0.92`, `MIN_SCROLL_PX := 120` consts at the top.
  - `static func scroll_max_height(viewport_h, fixed_h) -> float` =
    `max(MIN_SCROLL_PX, viewport_h * PANEL_MAX_FRAC - fixed_h)`.
  - `static func summary_lines(stats, detail_keys) -> PackedStringArray` builds
    the variable text and skips any key already listed by
    `RunStatsModel.build_rows`. Scrap, relics, endless waves, checkpoint,
    unlocks and the gore lines remain.
  - `_update_scroll_height()` computes the fixed header/button/margin height
    from each visible sibling's combined minimum size (plus VBox separation and
    the panel stylebox vertical margins) and sets `%Scroll`'s
    `custom_minimum_size.y`. It runs on run end, in `_show_new_best`, and on the
    viewport's `size_changed`.
  - The gore lines are folded into the same summary builder instead of being
    appended separately; `gore_lines` is unchanged for its existing test.
- `tests/ui/test_end_screen_fit.gd` with exactly the named tests:
  - `test_scroll_max_height_formula`
  - `test_results_panel_fits_1600x900` (SubViewport 1600x900, long stats dict,
    asserts the Title and both Buttons global rects are enclosed by the
    viewport)
  - `test_core_stats_not_listed_twice`
- `tests/ui/test_end_screen_fit.gd.uid` created by the Godot import pass.

## Existing-test conflict (kept old behaviour)

`tests/ui/test_screens.gd::test_end_screen_summarises_the_run` asserts
`"123456"` in `stats_label.text`, and
`tests/ui/test_meta_shell.gd::test_main_scene_reaches_scores_bestiary_hints_replay_and_resume`
asserts `"5000"` in `stats_label.text` (while `detail` shows `"5,000"`). Both
want the old `Stats` core rows even though `RunStatsModel` repeats them in
`Detail`. Tests are read-only, so `_on_run_ended` keeps the legacy full list by
calling `summary_lines(summary_view, PackedStringArray())`; the de-duplicated
behaviour is exposed through `summary_lines(stats, detail_keys)` and covered by
`test_core_stats_not_listed_twice`. The fit fix does not depend on de-duping,
because the whole variable block scrolls.

## Verification

- `tools/run_tests.sh -gselect=test_end_screen_fit.gd` - 3/3 passed, 16 asserts.
- `tools/run_tests.sh -gselect=test_end_screen_gore.gd` - 3/3 passed.
- `tools/run_tests.sh -gselect=test_end_screen_history.gd` - 4/4 passed.
- `tools/run_tests.sh -gselect=test_screens.gd` - 3/3 passed.
- `tools/run_tests.sh -gselect=test_meta_shell.gd` - 3/3 passed.
- Whole suite: `timeout 2400 tools/run_tests.sh` - exit 0, 408 scripts,
  1738 tests, 1735 passing, 3 pending/risky (the pre-existing Neon Storm
  RenderingDevice tests, "RenderingDevice is not available" headless), 86963
  asserts, 2318 s.
- Probe at 1600x900: panel height 828 (= 0.92 * 900), scroll 569 px against
  682 px of content, Title at y=48 and buttons ending at y=852, both inside the
  900 px viewport.

## Assumptions / notes

- The 0.92 budget plus the panel's own vertical margins keeps the panel inside
  the viewport; the scroll area gets the remainder after visible title, mode,
  new-best flair, subtitle and buttons.
- Running the suite's import pass created untracked `*.import` files under
  `assets/` and `.uid` files for some unrelated source files in this sandbox.
  They are generated artifacts, are not in `git diff HEAD`, and were not
  edited by this ticket (the assets tree is off-limits).
- Left to do: nothing, pending the final full-suite run.
