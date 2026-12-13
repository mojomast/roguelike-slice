# PAT-1 progress

## Done

- Appended `WALL` and `ARMS` to `PatternDef.Shape` without changing existing enum values.
- Added exported `wall_width` (240.0), `gap_index` (-1), and `arm_count` (3) defaults.
- Implemented perpendicular WALL formations with optional zero-based gap indices.
- Implemented ARMS with even 360-degree spacing, accumulated spin, and round-robin distribution that always fires `count` bullets.
- Added all four named tests in `tests/bullets/test_pattern_new_shapes.gd` and retained its Godot UID file.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_pattern_new_shapes.gd`: 1 script, 4 tests, 4 passing, 0 failing, 44 assertions.
- `timeout 900 tools/run_tests.sh`: 274 scripts, 1121 tests, 1118 passing, 0 failing, 3 pending, 44514 assertions. The pending tests require an unavailable RenderingDevice.

## Left

Nothing.

## Assumptions

- `wall_width` is the total distance between the first and last bullet positions; a single bullet is centred.
- `gap_index` is zero-based and leaves the other bullets at their original line positions.
- When `count` is not divisible by `arm_count`, round-robin assignment keeps arm sizes within one bullet of each other.
- Non-positive `arm_count` values fall back to one arm to avoid an invalid heading calculation.
