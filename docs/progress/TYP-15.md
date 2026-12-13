# TYP-15: Typing settings in the pause / settings menu

## What is done

- `src/ui/pause_menu.tscn` gained a `Typing` section inside `SettingsPanel`,
  placed after `AutoFireToggle` and before `BackButton`:
  - `TypingHeading` label (display font, size 22).
  - `TypingDifficultyRow`: `%TypingDifficultyOption` OptionButton, filled in
    code with Super Easy / Easy / Medium / Hard.
  - `%TypingSegmentsToggle` CheckButton ("Typing segments (type instead of
    flying)").
  - `TypingSpeedRow`: `%TypingSpeedSlider` (0.5..1.5, step 0.05) plus the
    `%TypingSpeedValue` percentage label.
  - `TypingTextRow`: `%TypingTextSlider` (1.0..1.5, step 0.05) plus the
    `%TypingTextValue` percentage label.
  The panel keeps its 560 px width and grows vertically; no existing control
  was resized, moved or changed.
- `src/ui/pause_menu.gd` follows the gore-row pattern exactly:
  - `const TYPING_LABELS: Array[String] = ["Super Easy", "Easy", "Medium", "Hard"]`,
    added to the OptionButton in `_ready`.
  - `item_selected` / `toggled` / `value_changed` handlers write
    `Settings.typing_difficulty`, `Settings.typing_segments_enabled`,
    `Settings.typing_speed_scale` and `Settings.typing_text_scale`.
  - `_sync_controls()` pushes the settings back into all four controls and the
    two percentage labels whenever the menu opens, settings change, or the
    pause menu is shown.
  - Percentage text is `roundi(value * 100)`, so 0.75 shows "75%" and 1.25
    shows "125%".
- New `tests/ui/test_pause_typing.gd` with exactly the six contract tests. It
  points `Settings.instance().path` at a temp config, snapshots and restores
  all typing values plus the original path, and instantiates the scene the same
  way `test_pause_menu_gore.gd` does.

## Test results seen

- `timeout 600 tools/run_tests.sh -gselect=test_pause_typing.gd`:
  **6/6 passed** (37 asserts).
- `timeout 600 tools/run_tests.sh -gselect=test_pause_menu.gd`: **5/5 passed**
  (22 asserts), so the existing pause menu behaviour is unchanged.
- Full suite `timeout 900 tools/run_tests.sh`: **890 tests, 889 passing, 1
  pending, 0 failing**, exit 0, 229 scripts, 29 022 asserts (126.7 s). The one
  pending test is the pre-existing `tests/gpu_fx/test_neon_storm.gd::
  test_impulse_semantics_match_cpu`, which parks itself because
  `RenderingDevice is not available` in the headless sandbox. The suite had
  884 tests before this ticket; this ticket adds 6.

## What is left

- Nothing on the code side. Only the assigned files changed.

## Assumptions

- "percentage label like the volume rows" means a right-aligned row label that
  shows the slider's percentage; the existing volume rows label their units
  only, so the new rows both label units and show the live value.
- The typing difficulty ladder names mirror `TypingSettings.DIFFICULTY_NAMES`
  and `Settings.typing_difficulty` (0..3); the labels are copied into a local
  const to keep the menu independent of the typing system, and the test checks
  both lists stay equal.
- The Typing section is disabled/enabled only through the settings data; no
  gameplay code was touched.
