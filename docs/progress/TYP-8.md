# TYP-8: LOCK-ON IRIS typing viewport

## Done

- `src/vfx/camera/camera_rig.gd` (minimal edit): added `base_zoom := 1.0` and
  `base_offset := Vector2.ZERO`. `advance()` now writes
  `zoom = Vector2.ONE * (base_zoom + _zoom_kick)` and adds `base_offset` to the
  shake offset. Defaults leave the existing camera behaviour unchanged; the
  existing `tests/vfx/test_camera_rig*.gd` and
  `tests/integration/test_feature_hookup.gd` camera checks still pass.
- `src/typing/view/typing_view.gd` (`TypingView`, `Node`): render-only lock-on
  iris. `setup(camera, overlay_parent)` is idempotent and builds one
  `CanvasLayer` (layer 20) with top/bottom letterbox bars, an iris vignette and
  a full-screen desaturate `ColorRect`. Bars use `letterbox_bar.png` (bottom
  flipped) and the iris uses `iris_vignette.png`, both guarded by
  `ResourceLoader.exists` with `ColorRect` fallbacks. `enter()`, `exit()` and
  `tick(dt)` animate a smoothstep progress over `ENTER_TIME`/`EXIT_TIME` and
  write only camera `base_zoom`/`base_offset`; `progress()`, `is_active()`,
  `bg_speed_factor()` and `bar_offsets()` expose the animation state.
  `reduced_motion` skips the zoom push, iris and desaturation while still
  sliding the bars and dropping the background speed.
- `src/typing/view/typing_desaturate.gdshader`: screen-texture canvas shader
  that mixes the screen colour with its luminance by `amount`; uses
  `hint_screen_texture`, so it works in Forward+ and Compatibility.
- `tests/typing/test_typing_view.gd`: the seven named contract tests, using a
  scene-tree-free `CameraRig` with manual `advance()` and an
  `add_child_autofree` overlay parent.
- Godot generated `src/typing/view/typing_view.gd.uid` and
  `tests/typing/test_typing_view.gd.uid`; both are kept in the diff.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_typing_view.gd`
  - 7/7 tests passed, 59 asserts, no failures.
- `timeout 900 tools/run_tests.sh`
  - 226 scripts, 871 tests: 870 passing, 1 pending/risky, 28828 asserts.
  - The single pending test is the pre-existing
    `tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu`
    ("RenderingDevice is not available"); no new failures.

## Left

- Wiring `TypingView` into the typing segment lifecycle, the parallax backdrop
  and the level/boss scenes belongs to later TYP tickets. This ticket only adds
  the render layer and its contract tests.

## Assumptions

- The iris alpha and the desaturate shader `amount` both use
  `eased * DESATURATE_AMOUNT` (peak 0.6), matching the ticket wording.
- The camera does not pan: `base_offset` is written as
  `(CENTER - camera.position) * 0.0` because the ship docks to the screen
  centre in the simulation.
- `reduced_motion` is the view's own flag, not `Settings.reduced_motion()`;
  wiring the setting is left to the segment controller.
- Bar positions derive from the overlay's current viewport height, falling
  back to the 1280x720 playfield when the overlay is not yet in the tree.
- The import pass generated many unrelated untracked `.import`/`.uid` files;
  they were removed so the working tree contains only this ticket's files.
