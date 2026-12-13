# CAPTION-1 progress

## Done

- Added `src/ui/caption_queue.gd` (`class_name CaptionQueue extends RefCounted`).
  Pure, headless-safe caption scheduling with no drawing and no scene tree:
  - `push(text_key, priority = 0, speaker = "")`
  - `tick(now_s)` advances time; `current(now_s)` returns `{text_key, speaker}`
    or `{}`.
  - A push above the current priority interrupts it and the interrupted caption
    is dropped; equal/lower priority waits. Queued higher-priority captions are
    placed ahead of lower-priority ones.
  - Duration is `min(MAX_S, MIN_S + PER_CHAR_S * text length)`; exposed as the
    static `duration_for(text_key)` for callers and tests.
  - Re-pushing a text key within `DEDUPE_S` of the last accepted push is ignored.
  - `clear()` drops the current caption, the queue, and the dedupe history.
  - Time is always passed in; no `Time.get_ticks`, no `randomize()`, no RNG.
- Added `tests/ui/test_caption_queue.gd` with exactly the named tests:
  `test_captions_queue_and_show_in_order`, `test_priority_caption_interrupts`,
  `test_duration_scales_with_text_length`, `test_duplicates_are_ignored`.
- Godot generated the `.uid` files for both new scripts and they are kept.

## Test results

`timeout 600 tools/run_tests.sh -gselect=test_caption_queue.gd`:
4 tests, 4 passing, 0 failing, 19 asserts.

`timeout 900 tools/run_tests.sh` (whole suite):
325 scripts, 1403 tests, 1400 passing, 0 failing, 3 pending/risky
(the pre-existing `tests/gpu_fx/test_neon_storm.gd` cases that require a
`RenderingDevice`), 57757 asserts.

## Left / assumptions

- Wiring (feeding caption pushes from audio/boss events and displaying
  `current()` in the HUD) is out of scope for this ticket; a later WIRE ticket
  owns it.
- Constants live at the top of `caption_queue.gd` as defaults. `DEDUPE_S`
  compares against the last accepted push for the same text key.
- `push()` has no timestamp parameter, so callers must call `tick(now_s)` as
  time advances; pushes use the queue's last ticked time. This keeps the
  module deterministic and matches the ticket API.
- No existing tests were edited. Only the assigned files were created; no
  tracked file was modified (`git status` shows no tracked modifications).
