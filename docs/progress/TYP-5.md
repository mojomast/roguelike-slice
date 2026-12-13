# TYP-5 — Typing-mode word UI

## Done
- `src/ui/typing/typing_glyph_layout.gd`: `TypingGlyphLayout`, all-static pure
  glyph layout (`TYPED` / `NEXT` / `REMAINING`), baseline origins advanced by
  `Font.get_char_size`, plus `width()` for centring.
- `src/ui/typing/typing_ticker.gd`: `TypingTicker`, a bottom-centre glass bar
  bound to a `TypingEngine` (rebinds disconnect the previous engine). Shows the
  locked word and up to two queued words, with cue timers for
  `letter` / `mistake` / `word` / `phrase` / `combo`, a decaying 3 px mistake
  shake (suppressed by `reduced_motion`), and `text_scale`.
- `src/ui/typing/typing_word_tags.gd`: `TypingWordTags`, pills for up to six
  carriers, untargeted alpha 0.7, locked tag drawn last with four-corner lock
  reticle (PNG when present, drawn lines otherwise).
- `tests/ui/test_typing_ui.gd` with exactly the nine named tests; it builds real
  `TypingEngine` instances from `res://data/typing/difficulty/medium.tres` and
  never renders a frame.
- Godot generated the `.uid` files for the four new scripts and the test file.

## Test results seen
- `tools/run_tests.sh -gselect=test_typing_ui.gd`:
  **9/9 passing, 87 asserts**.
- `tools/run_tests.sh` (full suite): **226 scripts, 873 tests,
  872 passing, 1 pending/risky, 28856 asserts, exit 0**. The one pending test
  is `tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu`
  ("RenderingDevice is not available"), which is the existing headless GPU
  skip, not a new failure.

## Assumptions
- The layout is left-aligned from x = 0; `width()` returns the full span
  (last origin + last advance) so the ticker and tags can centre a word.
- `size` in each layout entry is the scaled `get_char_size` cell; scaling
  multiplies both the advance and the cell size, so width grows linearly.
- The ticker advances cues on `_process` in game; tests disable processing and
  call `tick(dt)` explicitly.
- `tag_alpha()` reports the untargeted alpha for any id that is not the locked
  one; unknown ids are not otherwise special-cased.
- The shake uses a cosine envelope so a freshly started mistake cue has a
  non-zero offset that then decays to zero with the cue timer.

## Left
- Nothing; all nine named tests and the full suite pass.
