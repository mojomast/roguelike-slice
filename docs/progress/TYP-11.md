# TYP-11: GLYPH SHOTS field

## Done

- Added `src/typing/glyph_shot_field.gd` (`class_name GlyphShotField
  extends RefCounted`), pure logic, no drawing/input/Time/OS calls.
  - Signals: `arrived(id, letter)`, `deflected(id, letter, at)`,
    `returned(id, owner_id)`.
  - Consts: `MAX_SHOTS = 24`, `DEFLECT_RADIUS = 150.0`, `ARRIVE_RADIUS = 28.0`,
    `RETURN_SPEED_MULT = 2.0`; `case_sensitive` defaults to false.
  - `spawn`, `step`, `try_deflect`, `has_letter`, `shots`, `count`, `clear`,
    and static `pick_letter(rng, live_letters)`.
  - Deflection picks the nearest live non-reflected matching shot (ties go to
    the lowest id because iteration is in spawn order) and sends it back at its
    original spawn point.
  - `pick_letter` samples uniformly over unused lowercase a-z via `SeededRng`.
- Added `tests/typing/test_glyph_shots.gd` with exactly the nine named tests.
- Godot generated `.uid` files for both new `.gd` files (kept).

## Test results

- `tools/run_tests.sh -gselect=test_glyph_shots.gd`: 9/9 tests passed, 86
  asserts.
- Full suite `tools/run_tests.sh`: 226 scripts, 873 tests, 872 passing, 1
  pending/risky. The single pending test is the pre-existing
  `tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu`
  ("RenderingDevice is not available" in this headless environment). No new
  failures. Asserts: 28855.

## Not done / left

- Nothing for this ticket. Wiring glyph shots into TypingInput/TypingEngine and
  the camera/UI is a later ticket; `TypingEngine.feed(ch, deflected)` is the
  intended caller of `try_deflect`.

## Assumptions

- "Live shots" in the cap means all spawned-but-not-removed shots, reflected or
  not; `spawn` returns -1 once `MAX_SHOTS` are live.
- A shot that starts inside `ARRIVE_RADIUS` of its destination arrives on the
  first `step` (the arrival test is applied to the post-move position).
- `clear()` empties shots but leaves the id counter monotonic, so ids stay
  unique across a session for signal consumers.
- Letters keep their original case in `shots()`/signals; matching normalizes
  only for comparison.

## Files changed

- `src/typing/glyph_shot_field.gd` (+ `.uid`)
- `tests/typing/test_glyph_shots.gd` (+ `.uid`)
- `docs/progress/TYP-11.md`
