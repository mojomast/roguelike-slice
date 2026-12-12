# UI-GORE progress

## Done

- Added a `Gore` row to the pause menu's existing settings section
  (`src/ui/pause_menu.tscn`): a label plus an `OptionButton` (`GoreOption`) with
  Off / Low / Medium / High.
- `src/ui/pause_menu.gd` now populates the options from the exported
  `GORE_LABELS` const, syncs the selected index from
  `Settings.instance().gore_intensity` on open (and whenever settings change),
  and writes the index back to `gore_intensity` on selection. No Settings or gore
  code was touched; persistence is the existing `Settings` behaviour.
- The control sits in the settings `VBoxContainer` between Screen shake and
  Reduced motion, so Godot's normal up/down focus order includes it like its
  neighbours. `OptionButton` is focusable and handles keyboard/gamepad input.
- Added `tests/ui/test_pause_menu_gore.gd` with the three named tests:
  - `test_pause_menu_has_gore_control`
  - `test_gore_control_shows_current_intensity`
  - `test_changing_gore_control_updates_settings`

## Test results seen

- `timeout 600 tools/run_tests.sh -gselect=test_pause_menu_gore.gd`:
  1 script, 3 tests, 3 passing, 11 asserts.
- `timeout 600 tools/run_tests.sh -gselect=test_pause_menu.gd`:
  1 script, 5 tests, 5 passing, 22 asserts (existing tests unchanged).
- Autopilot: `godot ... -gtest=res://tests/player/test_autopilot_v2.gd`:
  1 script, 3 tests, 3 passing, 12 asserts.
- Sim: `godot ... -gtest=res://tests/sim/test_run_sim.gd`:
  1 script, 3 tests, 3 passing, 7 asserts.
- Full suite: `timeout 900 tools/run_tests.sh`:
  130 scripts, 472 tests, 472 passing, 11,683 asserts.
  (The run ends with the pre-existing ObjectDB/resource leak warnings at exit;
  they do not fail GUT.)

## Left

- Nothing for this ticket. Changes are left uncommitted.

## Assumptions

- The option index maps 1:1 to `Settings.gore_intensity` (0..3), so no
  translation table or extra clamp is needed beyond the existing setter clamp.
- Labels live in a single `GORE_LABELS` const and are added in `_ready`, so the
  scene file only defines the row/control structure.
- The import pass generated untracked `*.import` files under `assets/`; they are
  not part of this ticket and were left untouched/unstaged.
