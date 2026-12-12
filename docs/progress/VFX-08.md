# VFX-08: Ribbon, line and afterimage trails

Status: done (code + contract tests). Remaining adoption work is outside this
ticket's files.

## Done

- `src/vfx/blocks/ribbon_trail_block.gd` (new): MultiMesh-backed ribbon. The
  block is discovered automatically as `ribbon_trail`. Point history is one
  preallocated `PackedVector2Array` ring (`capacity()` points), and the mesh
  buffer plus per-segment colour ramp are preallocated at build time. Recording
  and drawing after warm-up only writes into those arrays; `allocation_count()`
  stays fixed. Each trail is one `MultiMeshInstance2D` (one draw call), with a
  quad per segment, so 200+ missiles do not create a node per segment.
- `assets/vfx/shaders/ribbon.gdshader` (new): segment shader using the shared
  `vfx_common.gdshaderinc` and `blend.gdshaderinc` includes. It tapers across
  the ribbon and takes the per-segment MultiMesh colour for the length fade.
- `src/vfx/blocks/afterimage_block.gd` (new): block `afterimage`. Preallocates
  a pool of `Sprite2D` ghosts at build time, spawns one every `interval`
  seconds while active, and fades each over `lifetime`. It snapshots the
  target's `SkinnedSprite` entry/frame/size, or any `Sprite2D` texture/region,
  from `opts["sprite"]`, `opts["target"]`, or the attached instance target.
- `data/vfx/defs/missile_ribbon.tres` (new): `ribbon_trail`, additive cyan
  ribbon, `pool_size = 200`, `max_alive = 256` for mass missile volleys.
- `data/vfx/defs/ship_afterimage.tres` (new): `afterimage`, interval 0.035 s,
  0.3 s fade, 12 pooled ghosts, additive pale cyan.
- `tests/vfx/test_trails.gd` (new):
  - `test_ribbon_ring_buffer_wraps_without_alloc`
  - `test_afterimage_fades`
  - `test_new_trail_defs_use_known_blocks`
- `src/vfx/blocks/line_trail_block.gd` was read as the reference and left
  unchanged; the existing Line2D hero trails (missile smoke, option glow) still
  own that path.

## Test results

- `timeout 900 tools/run_tests.sh -gselect=test_trails.gd`
  - 1 script, 3 tests, 3 passing, 21 asserts.
- `timeout 900 tools/run_tests.sh` (whole suite)
  - 64 scripts, 249 tests, 249 passing, 2499 asserts, ~69.7 s.
  - Art contract tests (`test_level_one_art`, `test_asset_contract`) stayed
    green. No new sprite keys or image files were added.

## Player hookup (not in this ticket's files)

`src/player/` owns the speed trigger. One line while active:

```gdscript
var ghost := VFX.attach(&"ship_afterimage", self, {"sprite": $SkinnedSprite}) \
    if speed > threshold else 0
```

Keep the handle and call `VFX.stop(ghost)` when speed drops below the
threshold (or let it stop on death). The block also finds a `SkinnedSprite`
child of the attached target if `sprite` is omitted.

## Assumptions / notes

- "Sized for 200+ missiles" is implemented as `pool_size = 200`,
  `max_alive = 256`, one MultiMesh per trail, and a fixed per-trail ring; no
  per-segment nodes. Rendering is headless-safe; the test checks the CPU ring
  because headless Godot does not guarantee MultiMesh buffer readback.
- Afterimage ghosts are simple pooled `Sprite2D` copies with additive blending,
  as in `docs/VFX_RESEARCH.md` §2c. No new art keys are required: the block
  reuses the target's existing skin frames, and the ribbon is procedural.
- Proposed future key (not added): none. Any dedicated ship ghost texture would
  need an art-contract update by an art worker.
