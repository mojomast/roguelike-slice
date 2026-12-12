# VFX-10B: Heat haze hookup (laser beam + boss engine haze)

## Done

- `data/vfx/defs/laser_beam.tres`: attached a `heat_haze` `VfxBlockDef` (`size = Vector2(360, 48)`, `offset = Vector2(180, 0)`, `strength = 0.006`, `speed = 3.2`, `scale = 18.0`, `feather = 0.25`) to the player laser beam definition. The block registers a region with `PostStack` while the beam is live, tracks dynamic `length`/`width` updates via `HeatHazeBlock.set_param`, and unregisters on `stop()`/`reset()`.
- `data/vfx/defs/boss_engine_haze.tres`: added a new `VfxDef` (`id = &"boss_engine_haze"`, `lifetime = 60.0`, `pool_size = 1`, `max_alive = 1`, `priority = 2`, `tags = ["boss"]`) containing a `heat_haze` block positioned behind the boss engines on the right side of the viewport (`size = Vector2(220, 260)`, `offset = Vector2(460, 0)`, `strength = 0.01`, `speed = 2.6`, `scale = 12.0`, `feather = 0.25`).
- `data/vfx/event_map.tres`: bound `"boss_spawned": "boss_engine_haze"` so `VfxEventBinder` triggers `boss_engine_haze` when a boss spawns.
- `tests/vfx/test_heat_haze_hookup.gd` (+ `.uid`): added the three required contract tests:
  - `test_laser_beam_registers_heat_haze`
  - `test_boss_engine_haze_bound_to_boss_spawn`
  - `test_haze_off_under_reduced_motion`

## Test results

Targeted run (`timeout 600 tools/run_tests.sh -gselect=test_heat_haze_hookup.gd`):
- `Scripts 1, Tests 3, Passing Tests 3, Asserts 30` — All tests passed.

Full suite (`timeout 900 tools/run_tests.sh`):
- `Scripts 80, Tests 318, Passing Tests 318, Asserts 3888, Time 47.631s` — All tests passed.

Godot's initial `--import` generated untracked `*.png.import` files under `assets/level1/`; those out-of-lease generated files were removed so only this ticket's assigned files remain in the working tree.

## Left / follow-ups (outside this ticket's file lease)

- **Immediate release on `EventBus.boss_defeated` / `EventBus.boss_escaped`**: `src/vfx/vfx_event_binder.gd` and `src/vfx/vfx_event_map.gd` are read-only outside this ticket's lease and currently only support one-way `signal -> VFX.play(id, pos)` bindings (no stop-on-signal map). Within this lease, `boss_engine_haze` uses `max_alive = 1` and `lifetime = 60.0` so it auto-releases after the fight window or on `VFX.clear_all()`. A small follow-up ticket on `VfxEventBinder`/`VfxEventMap` (or `BossBrain`) can bind `boss_defeated`/`boss_escaped` to stop the handle immediately when a boss dies early.

## Assumptions

- `boss_spawned(boss_name: String)` carries no `Vector2`, so `VfxEventBinder` plays `boss_engine_haze` at viewport center `(640, 360)`; `offset = Vector2(460, 0)` places the haze region at `(1100, 360)` behind the boss engines.
- `boss_beam.tres` was not modified (owned by VFX-06B).
- Region cap (`PostStack.max_haze_regions`) and reduced motion (`Settings.reduced_motion()`) are enforced by the existing `HeatHazeBlock` and `PostStack` without code changes.
