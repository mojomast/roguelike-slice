# TYP-3: Typing input capture and typing autopilot

## Done

- Added `src/typing/typing_input.gd` (`TypingInput`, `Node`):
  - `active`, `max_buffer` (default 32, drops oldest tokens).
  - `_unhandled_key_input` delegates to public, scene-tree-free
    `handle_event(event) -> bool`; consumed events call
    `get_viewport().set_input_as_handled()` when inside the tree.
  - Accepts pressed, non-echo `InputEventKey` only; ignores ctrl/alt/meta;
    Escape is never consumed; Backspace buffers `"\b"`; everything else uses
    `event.unicode` for printable ASCII 32..126.
  - `drain()` returns and clears the buffered `PackedStringArray`.
  - Comment records that IME stays off, so dead keys arrive composed.
- Added `src/typing/typing_autopilot.gd` (`TypingAutopilot`, `RefCounted`):
  - `setup(rng, wpm, mistake_rate)` and `chars_for_tick(text, dt)`.
  - 5 chars/word, so chars per second = wpm * 5 / 60; fractional time carries
    across ticks.
  - Seeded mistakes emit a wrong lowercase letter and leave the expected
    character unconsumed, retrying it on a later tick.
- Added `tests/typing/test_typing_input.gd` with exactly the nine named tests.
- Godot generated the matching `.uid` files for the three new scripts.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_typing_input.gd`
  - 9/9 tests passed, 85 asserts, no orphans.
- `timeout 900 tools/run_tests.sh`
  - 217 scripts, 828 tests, 827 passing, 1 pending/risky, 19732 asserts.
  - The single pending test is the pre-existing `test_neon_storm.gd` case that
    reports "RenderingDevice is not available"; no new failures.

## Assumptions

- `TypingAutopilot` keeps a cursor per text; a changed `next_text` resets the
  cursor to the start of the new text while preserving fractional time.
- A mistake consumes no input time credit for the expected character (that
  credit stays in the accumulator) and only one mistake is emitted per tick,
  which keeps the loop bounded.
- Backspace is recognised by keycode (or physical keycode), not unicode, so it
  works regardless of layout.
- Escape is checked before printable input because its unicode code point is
  outside the accepted range anyway; returning false is explicit for clarity.

## Left

- Wiring `TypingInput` and `TypingAutopilot` into `GameWorld`, levels and bosses
  belongs to later TYP tickets.
