# HITSTOP-1 progress

## Done

- Added `src/vfx/juice_curves.gd` (`class_name JuiceCurves`, `extends RefCounted`, all static):
  - `hitstop_seconds(damage, is_crit, reduced_motion)` — scaled per point of damage,
    crit multiplier, capped by `MAX_HITSTOP_S`.
  - `shake_amplitude(trauma, reduced_motion)` — trauma squared times
    `MAX_SHAKE_AMPLITUDE`.
  - `shake_offset(trauma, t, seed, reduced_motion)` — deterministic hash-based
    offset (no `randf`, no `Time` / `randomize`), smooth value-noise sampling at
    `NOISE_SAMPLE_RATE`.
  - `decay_trauma(trauma, dt, reduced_motion)` — linear decay at
    `TRAUMA_DECAY_PER_SECOND`, clamped at zero.
  - Every function accepts `reduced_motion` and scales its output to
    `REDUCED_MOTION_SCALE` (0.0) when true.
  - All tuning lives in consts at the top of the file.
- Added `tests/vfx/test_juice_curves.gd` with the four named tests:
  - `test_hitstop_scales_with_damage_and_caps`
  - `test_screenshake_decays_to_zero`
  - `test_juice_respects_reduced_motion`
  - `test_shake_offset_is_deterministic`
- Godot's import pass generated `src/vfx/juice_curves.gd.uid` and
  `tests/vfx/test_juice_curves.gd.uid`.

## Test results

`timeout 600 tools/run_tests.sh -gselect=test_juice_curves.gd`
- 1 script, 4 tests, 4 passing, 0 failing, 102 asserts.

`timeout 900 tools/run_tests.sh` (whole suite, exit code 0)
- 288 scripts, 1149 tests, 1146 passing, 3 pending/risky, 49175 asserts.
- The 3 pending tests are `tests/gpu_fx/test_neon_storm.gd`, skipped because
  RenderingDevice is not available in the headless sandbox. Unrelated to this ticket.

## Left / assumptions

- Wiring into `CameraRig` / hit-stop consumers is out of scope for this NEW FILES
  ONLY ticket; a later WIRE ticket should call these pure functions and pass
  `Settings.reduced_motion()`.
- `REDUCED_MOTION_SCALE` is 0.0 (motion fully suppressed), matching the existing
  `CameraRig.REDUCED_MOTION_SHAKE_CAP` contract; it is a single const if a
  near-zero-but-nonzero value is wanted later.
- No existing files were edited, no content/asset data added, no tests changed.

## Files

- `src/vfx/juice_curves.gd` (new)
- `src/vfx/juice_curves.gd.uid` (new)
- `tests/vfx/test_juice_curves.gd` (new)
- `tests/vfx/test_juice_curves.gd.uid` (new)
- `docs/progress/HITSTOP-1.md` (new)
