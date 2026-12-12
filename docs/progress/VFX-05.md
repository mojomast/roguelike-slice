# VFX-05 progress: emitter, flipbook, glow sprite and light pop blocks

## Done

- Added `tests/vfx/test_emitter_block.gd` with the four named contract tests:
  - `test_emitter_restarts_not_emit_particle`
  - `test_compat_uses_cpu_path`
  - `test_light_pop_respects_cap`
  - `test_flipbook_draws_nothing_without_key`
- `EmitterBlock` now treats the profile's `compat` flag as authoritative: a
  Compatibility profile always builds `CPUParticles2D`, even if
  `gpu_particles` was left enabled by a custom profile. One-shots still replay
  through `restart()` and the reused node is never replaced.
- Verified the existing flipbook block already plays the active art set's strip
  once and sets `running = false`, `visible = false` when the key is missing, so
  no code change was needed there.
- Verified the existing light pop cap behavior: `profile.max_lights` is the
  global budget, extra pops are skipped (not queued), and finishing a pop frees
  its slot for reuse. The cap is documented in `light_pop_block.gd`.
- No new art keys were added. The flipbook reuses art-set strips
  (`explosion_large`, `impact_spark`, etc.) and the emitter/light-pop blocks use
  the procedural textures in `VfxTextures`.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_emitter_block.gd`
  - 4/4 tests passed, 16 asserts.
- `timeout 900 tools/run_tests.sh`
  - 64 scripts, 250 tests, 250 passing, 2480 asserts, all tests passed.

## Left / assumptions

- Nothing left for this ticket.
- `VfxTextures` was already present and unchanged.
- The first test run recreates Godot's import cache (`.import` files under
  `assets/level1/`); those generated files were removed after testing and are
  not part of the diff.
