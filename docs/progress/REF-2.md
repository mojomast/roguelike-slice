# REF-2 progress

## Done

- Extracted bullet steering/acceleration, sine-wave displacement, vertical
  bounce-edge selection/reflection, and lifetime/bounds tests from
  `src/bullets/bullet_field.gd` into static helpers in
  `src/bullets/bullet_field_math.gd`.
- `BulletField.step()` and `_bounce_off_edges()` now call those helpers without
  changing public methods, signals, exported fields, or the pooled-array storage
  layout. The hot loop still writes only into the existing packed arrays and
  adds no per-frame temporary objects.
- Added `tests/core/test_ref_2.gd` with four direct tests of the extracted
  maths helpers.
- Kept the Godot-generated `.uid` files for the two new `.gd` files.

## Test results observed

- `timeout 600 tools/run_tests.sh -gselect=test_ref_2.gd`
  - 1 script, 4 tests, 4 passing, 13 assertions.
- `timeout 900 tools/run_tests.sh`
  - 178 scripts, 697 tests, 697 passing, 15,762 assertions.
  - Suite time: 152.092 s.
  - Included the autopilot simulation contracts: `tests/sim/test_run_sim.gd`
    passed, and `tests/sim/test_level3_autopilot.gd` passed for seeds 0-7,
    including its wall-clock performance budget test.

## Left / assumptions

- Nothing left for REF-2.
- The extraction is intended as move-only behaviour preservation; no gameplay
  tuning or public API changes were made.
- Godot's first import pass generated unrelated untracked `.import` and `.uid`
  artifacts outside the lease. Those generated artifacts were removed after the
  test run so the working diff contains only the assigned files.
