# TST-15: core coverage for settings, palette, event bus and run options

Status: done. Test-only change; no production, data or asset edits.

## What was added

| File | Tests | Asserts |
|---|---|---|
| `tests/core/test_settings.gd` | 7 | 48 |
| `tests/core/test_palette.gd` | 6 | 222 |
| `tests/core/test_event_bus.gd` | 1 (covers all 65 declared signals) | 131 |
| `tests/core/test_run_options.gd` | 12 | 71 |

Named contract tests:

- `test_settings_defaults_are_in_range` (AC-001)
- `test_event_bus_signals_emit_with_declared_args` (AC-002)

## Coverage notes

- **Settings.** Defaults are checked against the documented ranges; every float,
  int and scale setter is checked for clamping; `changed` fires once per real
  change and stays quiet on a no-op; a save/load round trip restores every field.
  All IO goes through `Settings.path` pointed at
  `user://test_settings_tst15.cfg`, so the player's real `user://settings.cfg`
  is never read or written. A missing file returns an error and leaves the
  in-memory values alone.
- **Palette.** Defaults matched against `LevelPalette.new()` field-by-field; all
  19 named roles are opaque (`alpha == 1.0`) and pairwise distinct; `apply(p)`
  maps custom colours; `apply(null)` restores defaults; `glow()` scales RGB and
  preserves alpha. `before_each`/`after_each` reset the static palette so other
  suites see the neutral defaults.
- **EventBus.** Reads only the signals declared in `event_bus.gd`
  (`Script.get_script_signal_list()`), then uses GUT `watch_signals` to prove
  each one connects and records an emission with exactly its declared argument
  count. Sample arguments are generated from each signal's declared types. The
  VFX autoload's real `vfx_requested` listener is temporarily disconnected and
  restored, so the contract test does not spawn an effect with placeholder args.
- **RunOptions.** Defaults, constructor pressure clamp, Daily/Type-Pew
  precedence, effective pressure, `mode`/`mode_for`/`mode_label`,
  `max_selectable`, `pretty_date`, FNV-1a (including the known `"abc"` value and
  32-bit range), Daily seed stability/range, and pressure-zero neutral scoring.

## Results observed

- `tools/run_tests.sh -gselect=test_settings.gd`: 7/7 passed, 48 asserts.
- `tools/run_tests.sh -gselect=test_palette.gd`: 6/6 passed, 222 asserts.
- `tools/run_tests.sh -gselect=test_event_bus.gd`: 1/1 passed, 131 asserts.
- `tools/run_tests.sh -gselect=test_run_options.gd`: 12/12 new tests passed
  (GUT also matched the existing `tests/ui/test_run_options.gd`, 10/10).
- `timeout 900 tools/run_tests.sh` (whole suite): 1123 tests, 1122 passing,
  1 pending, 0 failures, 42760 asserts, ~220 s. The pending test is the
  pre-existing `tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu`
  ("RenderingDevice is not available" in headless); it is unrelated to this
  ticket.

## Assumptions / notes

- No behaviour looked like a production bug, so no assertions were dropped.
- `Settings` exposes `path` (documented as the test override), which is the
  injection hook used for save/load.
- The event bus test mutes only the `vfx_requested` listener, restoring the exact
  callables afterwards; all other signal listeners were left untouched.
- The import pass in `tools/run_tests.sh` creates untracked `*.import` and `*.uid`
  artifacts for pre-existing files. They were removed after the final run so the
  working tree only carries this ticket's deliverables.

## Left to do

Nothing.
