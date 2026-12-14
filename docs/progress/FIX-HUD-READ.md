# FIX-HUD-READ

## Done

- The debug footer now defaults to hidden and is drawn only when film mode is off and `debug_hud` is enabled. The HUD recognises the exact `--debug-hud` user argument.
- Boss titles now render at 20 px on a dark backing plate with alpha 0.6. Bitmap titles have a 2 px dark shadow; font titles have a 2 px dark outline. Empty titles still draw nothing.
- Added `Hud.boss_title_plate_rect`, which sizes the plate around the measured title with padding and clamps its width to the boss-bar bounds with margin.
- Added all four required tests in `tests/ui/test_hud_readability.gd` and retained its Godot-generated `.uid` file.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_hud_readability.gd`: 1 script, 4 tests, 4 passing, 14 assertions.
- `timeout 2400 tools/run_tests.sh`: 435 scripts, 1,830 tests, 1,827 passing, 3 risky/pending, 93,583 assertions, 1,937.513 seconds. No tests failed. The three pending tests are Neon Storm GPU checks skipped because RenderingDevice is unavailable headlessly.
- The whole-suite run also passed `test_hud_readability.gd` with 4/4 tests.
- Godot reported exit-only ObjectDB/resource cleanup warnings after the passing summary; these did not correspond to a test failure.

## Left

- Nothing. The final diff check covers only the assigned files.

## Assumptions

- `src/core/cli_args.gd` is outside this ticket's lease, so the HUD reads Godot's post-`--` user arguments directly for the new flag. Existing CLI parsing is unchanged.
- The existing bitmap-title position below the bar and font-title position above the bar are preserved; both remain clear of the bar fill.
- No existing tests or autopilot content were changed.
