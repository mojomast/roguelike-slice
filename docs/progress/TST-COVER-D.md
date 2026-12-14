# TST-COVER-D — GlowSpriteBlock & RingBlock tests

## Done

Added `tests/vfx/test_glow_ring_blocks.gd` (plus its Godot-generated `.uid`).
No `src/` changes. Tests-only ticket.

`GlowSpriteBlock` and `RingBlock` were the only two `class_name` classes under
`src/` that no test referenced. The new file asserts only behaviour that is
really in the block sources:

- **test_glow_sprite_block_builds_with_defaults** — empty params build the
  default `orb_glow.tres` material, setup hides the block, `start()` arms and
  reveals it, default `scale_from=1`, `stretch=1`, bright default colour,
  `fade=out` starts opaque, 0.15s default duration finishes, `reset()` hides
  it again, and a started block frees cleanly.
- **test_glow_sprite_block_honours_params** — `def.material` override wins;
  `scale_from`, `stretch`, `scale_to`, `fade=in_out`, `color`, `loop`,
  `duration` all drive the visible state; `stop()` ends a looping block.
- **test_ring_block_builds_with_defaults** — setup hidden, `start()` arms and
  reveals, default 0.35s duration timing, `reset()` hides, clean free.
- **test_ring_block_honours_params** — `duration=0.5` timing (alive at 0.4s,
  finished after 0.5s) with `radius_from/radius_to/width/color/segments` set,
  then `reset()`.

Setup style mirrors `tests/vfx/test_emitter_block.gd` /
`tests/vfx/test_vfx_coverage_a.gd`: build a `VfxBlockDef`, call
`block.setup(bdef, VfxProfile.for_method("forward_plus"))`,
`add_child_autofree(block)`, drive with `start()` / `tick()`.

## Test results (all headless, Godot 4.8, GUT 9.7.1)

Each run via `timeout 600 tools/run_tests.sh -gselect=<file>.gd`:

| File | Tests | Passing |
|---|---|---|
| test_glow_ring_blocks.gd (new) | 4 | 4 (44 asserts) |
| test_emitter_block.gd | 4 | 4 |
| test_beam_core.gd | 3 | 3 |
| test_boss_beam_plasma.gd | 2 | 2 |
| test_camera_rig_settings.gd | 2 | 2 |
| test_flash_event.gd | 3 | 3 |
| test_heat_haze.gd | 3 | 3 |
| test_lightning.gd | 2 | 2 |
| test_line_trail.gd | 1 | 1 |
| test_smoke_puff_wired.gd | 4 | 4 |
| test_trails.gd | 3 | 3 |
| test_typing_cues.gd | 6 | 6 |
| test_vfx_coverage_a.gd | 13 | 13 |
| test_vfx_defs.gd | 6 | 6 |
| test_vfx_profile.gd | 4 | 4 |
| test_vfx_role_colors.gd | 3 | 3 |
| tests/skins/test_asset_contract.gd | 4 | 4 |
| tests/levels/test_level_one_art.gd | 16 | 16 |

All runs reported `---- All tests passed! ----`. The two contract tests pass
unchanged; no new sprite keys or data were added by this ticket.

Full suite not run in the sandbox per the velocity test rule; GitHub CI
(ubuntu, windows) is the full-suite gate.

## Left / assumptions

- Nothing left. `assets/**/*.import` files appeared because the first test run
  performed the project import pass; they are Godot-generated untracked
  artifacts, not part of this ticket, and are not in the lease.
- Assumption: asserting private-by-convention state indirectly via
  `scale` / `modulate` / `is_finished()` is preferred over reading `_duration`,
  so the tests stay behaviour-based.
