# FIX-SHOPHUD: prompt no longer collides with the HUD

## Done

- Added one EventBus signal, `prompt_open_changed(open: bool)`, emitted by
  `RunMetaPanel.show_prompt()` / `close_prompt()`. No shared scene or
  `run_controller.gd` edits.
- `Hud` now tracks the open prompt and the results screen (`state_changed`
  `"ended"`), and `_draw_feel()` returns early while either is up. The pure
  helper `Hud.feel_readouts_visible(prompt_open, results_open)` holds the rule.
- `RunMetaPanel` keeps the wallet at `WALLET_PLAY_POS` (24, 108) during play and
  moves it to `WALLET_PROMPT_POS` (24, 24), above the prompt title block (which
  starts at y 70), while a prompt is open. Both positions are top-of-file consts.
- Added `tests/ui/test_shop_hud_overlap.gd` with the three named tests plus its
  Godot-generated `.uid`.

## Test results (seen in this sandbox)

- `tests/ui/test_shop_hud_overlap.gd` — 3 tests, 3 passing, 12 asserts.
- `tests/ui/test_shop_card_desc.gd` — 4 tests, 4 passing, 233 asserts.
- `tests/ui/test_shop_card_layout.gd` — 2 tests, 2 passing, 4 asserts.
- `tests/run/test_run_loop_wiring.gd` — 7 tests, 7 passing, 84 asserts
  (Godot reports a benign ObjectDB leak warning at exit).
- `tests/ui/test_hud.gd` — 4 tests, 4 passing, 7 asserts.
- `tests/ui/test_hud_readability.gd` — 4 tests, 4 passing, 14 asserts.
- `tests/ui/test_hud_blood_meter.gd` — 3 tests, 3 passing, 12 asserts.

All were run individually with `timeout 600 tools/run_tests.sh -gselect=<file>`.
The full GUT suite was not run in this sandbox (test rule: CI is the full gate).

## Assumptions

- "Results screen open" maps to `EventBus.state_changed("ended")`, which the
  end screen already uses. The HUD stays visible in that state but now suppresses
  the combo/dash readouts that would sit under the results panel.
- Only `RunMetaPanel` opens the between-sector prompt, so it is the sole emitter
  of `prompt_open_changed`.
- The wallet only needs to clear the title/body labels; the top-left slot above
  the title is clear of the card row and buttons at every tested resolution.

## Left

- GitHub CI (ubuntu, windows) full-suite run is the remaining gate (AC-099).
