# VFX-04B progress: camera rig screen shake and reduced motion settings

## Done
- `src/vfx/camera/camera_rig.gd`:
  - Added top-level constants `REDUCED_MOTION_SHAKE_CAP := 0.0`, `ZOOM_DECAY_PER_SECOND := 0.5`, and `NOISE_SAMPLE_RATE := 30.0`.
  - Scaled incoming trauma in `add_trauma()` by `Settings.shake_scale()` (clamped to `0..1`, capped by `REDUCED_MOTION_SHAKE_CAP` when `reduced_motion` or `Settings.reduced_motion()` is active) and removed the redundant `Settings.shake_scale()` multiplication in `advance()` so trauma scaling is applied once rather than cubed.
  - Scaled `zoom_punch()` by `Settings.shake_scale()` and disabled zoom punch completely whenever `reduced_motion` or `Settings.reduced_motion()` is active (also clearing `_zoom_kick` in `advance()` if reduced motion is enabled or `Settings.shake_scale() <= 0.0`).
  - Kept all reads going through `Settings.shake_scale()` and `Settings.reduced_motion()` so headless tests without a `Settings` node default to full strength (`1.0`, reduced motion `false`).
- `src/vfx/blocks/shake_event_block.gd`:
  - Added `DEFAULT_TRAUMA := 0.3` and short-circuited `_start()` when `Settings.shake_scale() <= 0.0` or when `Settings.reduced_motion()` is active and `CameraRig.REDUCED_MOTION_SHAKE_CAP <= 0.0`.
- `src/vfx/blocks/zoom_punch_block.gd`:
  - Added `DEFAULT_AMOUNT := 0.04` and short-circuited `_start()` when `Settings.reduced_motion()` is active or `Settings.shake_scale() <= 0.0`.
- `tests/vfx/test_camera_rig_settings.gd` + `tests/vfx/test_camera_rig_settings.gd.uid`:
  - Added `test_reduced_motion_disables_zoom_punch` (verifies default zoom punch, direct and signal zoom punch suppression under reduced motion, `ZoomPunchBlock` suppression, and trauma capping by `CameraRig.REDUCED_MOTION_SHAKE_CAP`).
  - Added `test_screen_shake_setting_scales_trauma` (verifies `1.0`, `0.5`, and `0.0` `Settings.screen_shake` multipliers on trauma, offset, zoom punch, and `ShakeEventBlock`).

## Test results
- `timeout 110 tools/run_tests.sh -gselect=test_camera_rig_settings.gd`: 1 script, 2/2 tests passed, 12 asserts.
- `timeout 900 tools/run_tests.sh`: 80 scripts, 317/317 tests passed, 3862 asserts (including `tests/vfx/test_camera_rig.gd` 2/2, `tests/vfx/test_hitstop.gd` 1/1, `tests/vfx/test_camera_rig_settings.gd` 2/2, and `tests/integration/test_feature_hookup.gd`).

## Left
- None.

## Assumptions / notes
- `REDUCED_MOTION_SHAKE_CAP` is set to `0.0` because existing read-only integration test `tests/integration/test_feature_hookup.gd::test_reduced_motion_disables_shake_and_punch` asserts `cam.offset.length() == 0.0` (tolerance `0.001`) when `reduced_motion_enabled = true`. Keeping it as a top-level constant preserves data-driven tuning while keeping the full suite green.
- `ShakeEventBlock` and `ZoomPunchBlock` do not multiply by `Settings.shake_scale()` themselves; `CameraRig` is the single place that applies the scale so VFX-triggered events are not double-scaled.
