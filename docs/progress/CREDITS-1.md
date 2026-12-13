# CREDITS-1 — CreditsModel

## Done

- Added `src/ui/credits_model.gd` (`class_name CreditsModel extends RefCounted`):
  - `parse(text)` reads `# Section` headings and one-name-per-line entries,
    ignoring blank lines; names before the first heading go in an implicit
    untitled section and emit no heading line.
  - `sections() -> Array[Dictionary]` of `{title, names}`.
  - `total_lines()` counts drawable heading + name lines.
  - `tick(dt)` scrolls a floating top-line offset at
    `SCROLL_LINES_PER_S` (const, 2.0 lines/s), multiplied by
    `FAST_MULTIPLIER` (const, 4.0) while `set_fast(true)`.
  - `visible_lines(window) -> Array[Dictionary]` of `{text, is_heading}`
    starting at `floor(offset)`.
  - `skip()` jumps to the final line and marks finished; `is_finished()`
    is true once the last line reaches the top (or right after skip, or
    for empty text).
- Added `tests/ui/test_credits_model.gd` with the four named tests:
  `test_sections_parse_from_text`, `test_scroll_position_and_visible_lines`,
  `test_skip_and_finish`, `test_fast_scroll_speeds_up`.

No existing file was edited. Godot's import pass created the `.uid` files for
the two new scripts plus many pre-existing-but-untracked `.import`/`.uid`
artifacts elsewhere in the tree; none of those were modified by hand.

## Test results

- Targeted: `timeout 600 tools/run_tests.sh -gselect=test_credits_model.gd`
  → 4/4 passing, 30 asserts, 0.406s.
- Whole suite: `timeout 900 tools/run_tests.sh`
  → 310 scripts, 1270 tests, **1267 passing**, 3 pending/risky
  (`tests/gpu_fx/test_neon_storm.gd`, "RenderingDevice is not available",
  expected headless), 54457 asserts, 696.6s, no failures.

## Assumptions

- `is_finished()` means the last line is at the top of the window; `skip()`
  therefore leaves the last line visible while reporting finished.
- `tick` never scrolls past the final line (offset clamped).
- Scrolling is line-based, not pixel-based; drawing is out of scope for this
  ticket (a later WIRE ticket consumes `visible_lines`).
- No time source or RNG used, so the model is deterministic and headless.

## Left

- Wiring the model into a credits screen/key flow is a later WIRE ticket
  (no scene, autoload or `project.godot` edits here).
