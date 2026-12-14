# FIX-TYPEMODAL progress

## Done

- `TypingDirector` now owns `modal_open`, `set_modal_open(value)` and the pure
  `typing_ui_visible(active, modal_open)` helper. `_sync_ui_state()` hides the
  canvas layer, ticker, word tags and glyph-shot view whenever a modal is open or
  the tree is paused, and `set_modal_open()` re-syncs immediately (tick stops when
  `world.running` goes false).
- The director listens to `EventBus.pause_toggled` so the typing overlay hides as
  soon as the pause menu opens and returns when it closes.
- `TypingInput` has `modal_open`; `handle_event()` refuses keys while it is set,
  so 1-3, R and Enter reach the shop/boon/results panels unhandled. Queueing is
  also cleared through the director when the gate opens.
- `RunController` opens the gate in `_open_prompt()` and `_end_run()`, closes it
  in `_close_prompt()` and on a fresh/resumed run start. Every call goes through
  `_set_typing_modal()`, which guards `world` and `world.typing`, so non-typing
  runs are unchanged.
- Added `tests/typing/test_typing_modal_hide.gd` with the four contract tests:
  `test_typing_ui_visible_formula`,
  `test_set_modal_open_hides_ticker_and_tags`,
  `test_modal_open_ignores_typing_keys`,
  `test_end_run_sets_modal_open`.

## Test results

- `test_typing_modal_hide.gd`: 4 tests, 4 passed, 24 asserts.
- `test_typing_director.gd`: 11 tests, 11 passed, 67 asserts.
- `test_typing_integration.gd`: 10 tests, 10 passed, 66 asserts.
- `test_typing_input.gd`: 9 tests, 9 passed, 85 asserts.
- `test_typing_ui.gd`: 9 tests, 9 passed, 87 asserts.
- `test_pause_typing.gd`: 6 tests, 6 passed, 37 asserts.
- Whole suite (`timeout 2400 tools/run_tests.sh`): 435 scripts, 1830 tests,
  1827 passing, 0 failing, 3 risky/pending (GPU Neon Storm tests skip because
  RenderingDevice is unavailable headless), 93593 asserts, 2128 s.

## Assumptions / notes

- The results screen uses `_end_run()`, which now sets `modal_open = true`; this
  test drives the real main scene and RunController rather than a stub.
- No typing timing, scoring, segment scheduling, autopilot behaviour or layer
  numbers were changed (`UI_LAYER` stays 25).
- Existing tests were not edited. Godot's import pass emits untracked
  `*.import` files for art in this sandbox; they are removed before hand-off so
  only the assigned files remain in the diff.
