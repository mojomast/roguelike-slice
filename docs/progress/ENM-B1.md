# ENM-B1: ZIGZAG and ORBIT movement

## Done

- Appended `MoveDef.Kind.ZIGZAG` (7) and `MoveDef.Kind.ORBIT` (8), preserving the numeric values of `LINEAR` through `DASH` (0–6).
- Added an analytic triangle-wave ZIGZAG with horizontal velocity, optional vertical lane drift, amplitude, frequency, and mirror support.
- Added ORBIT entry to `stop_x`, analytic circular motion around `(stop_x, base_y)`, a timed hold, and exit at `exit_velocity`.
- Added the four required GUT tests and the Godot UID for the new test script.
- Added no enemy data and changed no existing tests or assets.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_mover_new_kinds.gd`: **4/4 tests passed**, 320 assertions, 1 script.
- `timeout 900 tools/run_tests.sh`: **1,081 tests passed**, 1 pending, 40,850 assertions, 264 scripts. The pending test is the existing `test_impulse_semantics_match_cpu`, which requires an unavailable RenderingDevice. The command exited successfully.
- `git diff --check`: passed.

## Assumptions

- Frequency is measured in cycles per second, matching SINE and the other existing movement kinds.
- ZIGZAG begins at its base lane and initially moves upward, matching SINE's phase convention; `velocity.y` drifts that lane as it does for SINE.
- ORBIT's centre is `(stop_x, base_y)`, where `base_y` is captured on the first tick. Its first orbit sample is on the right-hand side of the circle, and `mirror` reverses its vertical direction.

## Left

Nothing. All requested implementation, tests, and full-suite verification are complete.
