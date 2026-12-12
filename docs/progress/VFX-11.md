# VFX-11: Hit flash, dissolve and shield ripple

## Done

- `src/vfx/blocks/flash_event_block.gd` (new, auto-discovered as `flash_event`):
  flashes a target by setting the existing hit-flash **instance uniform**
  (`CanvasItem.set_instance_shader_parameter("flash", value)`). It never swaps
  or duplicates the shared `hit_flash.tres` material. Target comes from
  `opts.target` (a `CanvasItem`), or, for an attached effect, from the
  `VfxInstance` follow target. Params: `duration`, `strength`.
- `src/vfx/blocks/dissolve_block.gd` (new, auto-discovered as `dissolve`):
  runs `progress` 0 -> 1 over `duration`, emits `completed` exactly once, and
  `is_finished()` becomes true at progress 1 so the pool can reclaim it.
  Draws a quad with the shared dissolve material and drives its `dissolve`
  instance uniform; the material is never duplicated. Params: `duration`,
  `color`, `size`.
- `assets/vfx/shaders/dissolve.gdshader` + `assets/vfx/materials/dissolve.tres`:
  noise-threshold dissolve (uses `noise.gdshaderinc`), with a hot burn edge.
  One shared material, per-node instance uniform.
- `data/vfx/defs/enemy_dissolve.tres`: a `VfxDef` using the `dissolve` block
  (0.55 s, 64 px quad, cool blue body) with the shared dissolve material.
- `assets/vfx/shaders/shield.gdshader`: ripple array is now `uniform vec4
  hits[8]` and the loop reads all eight slots. `assets/vfx/materials/shield.tres`
  now ships default parameters including an eight-slot zeroed `hits` array.
- `tests/vfx/test_flash_event.gd`: the three named tests
  `test_flash_uses_instance_uniform`, `test_dissolve_completes`,
  `test_shield_supports_eight_ripples`.

## Test results

Targeted run (`timeout 600 tools/run_tests.sh -gselect=test_flash_event.gd`):

```
Scripts 1, Tests 3, Passing 3, Asserts 35
---- All tests passed! ----
```

Whole suite (`timeout 900 tools/run_tests.sh`):

```
Scripts 64
Tests 249
Passing Tests 249
Asserts 2510
---- All tests passed! ----
```

The first run imported the project and generated `.import` files for
`assets/level1/`; those generated artifacts were removed again, so the working
tree contains only this ticket's files. The `.uid` files Godot created for the
new `.gd` and `.gdshader` files are kept.

## Left / follow-ups (outside this ticket's file lease)

- **Wire enemy death to dissolve** in `data/vfx/event_map.tres` (not owned by
  this ticket). Exact entry to add to `bindings`:

  ```
  "enemy_destroyed": "enemy_dissolve"
  ```

  `VfxEventBinder._on_event` finds the first `Vector2` argument, so
  `enemy_destroyed(enemy_id, position, points)` spawns the dissolve at the
  enemy position. This should be a separate ticket because it changes the
  shared event map.
- **Eight live ripples in the player shield.** The shader and material accept
  eight slots, but `src/player/shield_view.gd` still allocates four
  (`_hits: Array[Vector4]` and `_next % 4`). That file is outside this
  ticket's lease; a follow-up should grow it to eight so the oldest slot is
  reused after eight simultaneous hits.
- No new sprite/art keys were added. The dissolve uses a procedural white
  texture and the existing shader library; no `assets/levelN/` or audition art
  was touched.

## Assumptions

- "Flash its target" is satisfied by driving the existing `hit_flash` instance
  uniform on the target `CanvasItem`; callers pass `{"target": sprite}` to
  `VFX.play`/`VFX.attach` or attach the effect directly to the sprite.
- "Reports completion" means both the `completed` signal and `is_finished()`,
  which the existing `VfxInstance` lifetime logic already consumes.
- The dissolve draws its own tinted quad (the enemy silhouette source is art,
  and no new art keys are allowed); wiring it to a sprite can be done later by
  letting the dissolve material sample that sprite's texture.
