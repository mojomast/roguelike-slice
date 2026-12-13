# TYP-4: Typing-mode settings

## Done

- `src/core/settings.gd`:
  - Added typing consts at the top of the settings const block:
    `DEFAULT_TYPING_DIFFICULTY := 2`, `TYPING_DIFFICULTY_MAX := 3`,
    `DEFAULT_TYPING_SEGMENTS := true`, `DEFAULT_TYPING_SPEED := 1.0`,
    `DEFAULT_TYPING_TEXT_SCALE := 1.0`.
  - Added `typing_difficulty: int` (0..3), `typing_segments_enabled: bool`,
    `typing_speed_scale: float` (0.5..1.5) and `typing_text_scale: float`
    (1.0..1.5), each using the same setter/clamp/`_mark_changed` pattern as
    `gore_intensity` and `screen_shake`.
  - Persisted all four in `save()` and read them back in `load()` under
    `typing_difficulty`, `typing_segments`, `typing_speed`, `typing_text_scale`.
- `src/typing/typing_settings.gd` (`class_name TypingSettings`):
  - `DIFFICULTY_IDS = [super_easy, easy, medium, hard]`.
  - `profile_for(index)` clamps the index and loads the matching
    `res://data/typing/difficulty/<id>.tres`, returning null only when missing.
  - `profile(settings = null)` resolves `Settings.instance()` and reads
    `typing_difficulty`.
  - `difficulty_name(index)` returns the display names, clamped.
- `tests/typing/test_typing_settings.gd` with the six contract tests. It points
  `Settings.instance()` at `user://test_typing_settings.cfg` in `before_each`,
  restores the old values and path in `after_each`, and removes the temp file.

## Tests

- `timeout 600 tools/run_tests.sh -gselect=test_typing_settings.gd`:
  1 script, 6 tests, 6 passing, 50 asserts.
- `timeout 900 tools/run_tests.sh`: 226 scripts, 870 tests, 869 passing,
  1 pending/risky (`test_neon_storm.gd` needs a RenderingDevice, unavailable
  headless), 0 failing. No new failures versus the 841+ baseline.

## Assumptions / left

- Typing settings are UI-only data for now; TYP-4 only persists them and maps
  them to profiles. Wiring them into level/boss segment spawning and the
  TypingEngine is a later ticket.
- The first test run generated many untracked `assets/**/*.import` files from
  Godot's import pass; they are outside this ticket's lease and were left alone.
