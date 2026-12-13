# TST-20 Progress Note: VFX/GPU-FX coverage gap A

## Done

Added `tests/vfx/test_vfx_coverage_a.gd` with 13 tests (plus its Godot-generated
`.uid`). Test-only change: no production code, data or assets edited.

Coverage scan: for every `.gd` under `src/vfx/` and `src/gpu_fx/`, grepped
`tests/` for the file's `class_name` and its base file name. The following had
no reference:

- `src/vfx/blocks/distortion_event_block.gd`
- `src/vfx/blocks/glow_sprite_block.gd`
- `src/vfx/blocks/hitstop_event_block.gd`
- `src/vfx/blocks/post_pulse_block.gd`
- `src/vfx/blocks/ring_block.gd`
- `src/vfx/blocks/sound_block.gd`
- `src/vfx/vfx_pool.gd`
- `src/vfx/vfx_textures.gd`

Scripts covered in this file (6):

- `DistortionEventBlock` - default ring shape/position/payload, intensity
  scaling and `target_pos` line warp.
- `HitstopEventBlock` - default 3 ticks and the `ticks` param.
- `SoundBlock` - hook/pitch signal payload and deterministic positional pitch
  jitter.
- `PostPulseBlock` - default chroma/flash/duration and reduced-motion
  suppression.
- `VfxPool` - prewarm, release/reuse without reallocating, generation/serial
  bumps, and stealing the oldest live instance at `max_alive`.
- `VfxTextures` - cached 1x1 white texture, named texture sizes (spark, ring,
  smoke), and the unknown-name radial fallback.

Uncovered scripts deliberately skipped (2):

- `GlowSpriteBlock` - depends on a preloaded shader material and its visible
  behaviour is drawing/scale/modulate through a canvas item; no pure
  headless-safe contract beyond that.
- `RingBlock` - its state is only `elapsed` vs `_duration`; the meaningful
  behaviour is `_draw()` arc geometry, which needs a drawing surface.

All `src/gpu_fx/` scripts already had test references (`test_neon_storm.gd`),
and the GPU path is unavailable headless, so none were added here.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_vfx_coverage_a.gd`:
  1 script, 13/13 tests passed, 49 asserts.
- `timeout 900 tools/run_tests.sh` (whole suite):
  271 scripts, 1119 tests, 1118 passing, 1 pending, 44090 asserts,
  exit code 0.
  The single pending test is the pre-existing headless case
  `tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu`
  ("RenderingDevice is not available"), unrelated to this ticket. The run
  printed Godot's usual exit-time ObjectDB/resource leak warnings; exit code
  stayed 0.

## Left

- None for TST-20.

## Assumptions / notes

- `test_post_pulse_event_block_respects_reduced_motion` toggles the shared
  `Settings.instance().reduced_motion_enabled` in memory and restores the
  original value in `after_each`; nothing is saved to disk.
- Possible current-behaviour bug kept out of the assertions: in
  `VfxPool.acquire()`, if the oldest `alive` instance is not active (for
  example acquired but never played), `release()` returns early, so
  `alive.erase()` is skipped and the instance is appended twice. The tested
  path only steals instances that were `play()`ed, which is how `VfxBus` uses
  the pool.
- The test run's import pass generated `.import` and `.uid` files for
  pre-existing assets/scripts outside this ticket's lease. They remain
  untracked and were not modified or committed; only the three files listed
  below are part of this change.
