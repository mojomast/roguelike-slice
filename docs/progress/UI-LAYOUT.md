# UI-LAYOUT progress

Layout-only pass on the in-game HUD, shop, typing bar, pause settings and title.
The logical view stays 1280x720 (`canvas_items`, aspect keep). 1280x720, 1600x900
and 1920x1080 are that same layout scaled uniformly, so a logical overlap is an
overlap at every one of those windows.

## Done

- Power bar slots follow the shared 768x64 registration (centres 89.6 + i * 117.76)
  in `src/ui/hud_slots.gd`. Icon and label are one centred group inside the inner
  plate. A name that fits only without its icon drops the icon; a name that still
  does not fit is ellipsized. Level pips stay inside the cell.
- Combo, dash and bomb share one line in the gap above the boss bar
  (`Hud.feel_readout_rect`). The blood meter sits under the kill feed.
- Sector objectives hide while a shop, boon, continue or bonus prompt is open,
  and come back when that prompt closes. A refresh during the shop does not
  show them again.
- Shop wallet moves to the gap between the sector block and the score, clipped,
  while a prompt is open. The card column ends above the power bar so REROLL
  and CONTINUE clear it.
- Typing ticker sits above the caption plate, which sits above the power bar.
  A long locked word plus its queue scales down to the bar.
- Pause settings scroll inside the view. Title, difficulty and BACK stay on
  screen at 1280x720. Settings type is 16px with tighter button padding so the
  column fits.
- Title tagline shrinks until its ink ends before the right-hand menu. The seed
  field is wide enough for "seed or share code". Menu and loadout buttons clip
  instead of growing into the logo.
- Options panel: pressure subtitle stops before the difficulty chip, TYPE PEW /
  difficulty / [T] are separate rects, and the codex button sits below the best
  line inside the panel.

## Tests

`tests/ui/test_ui_layout.gd` (new). `tools/run_tests.sh -gdir=res://tests/ui`
190/190 passed, plus `test_run_arcade_wiring.gd` and `test_run_loop_wiring.gd`.

## Left

Nothing in this ticket. Results / game-over screens were not edited.
