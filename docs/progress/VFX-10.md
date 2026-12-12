# VFX-10: Post stack: distortion, shockwave, heat haze, chroma, CRT

## Done

- `assets/vfx/shaders/heat_haze.gdshader` (+ `.uid`): screen-space heat-haze
  post shader using `fbm` from `assets/vfx/shaders/lib/noise.gdshaderinc`.
  Samples `hint_screen_texture` over up to 8 rectangular UV regions
  (`region_rects[8]`, `region_params[8]`, `region_count`, `haze_time`,
  `aspect`) with smooth edge feathering and aspect-corrected scrolling noise.
- `src/vfx/post/post_stack.gd`:
  - Added `&"heat_haze"` as the first pass in `PostStack.ORDER`
    (`&"heat_haze"`, `&"distortion"`, `&"grade"`, `&"crt"`), with a
    `BackBufferCopy` between passes so `pass_order()` and
    `backbuffer_copy_count()` remain consistent with `PostStack.ORDER`.
  - Added `@export_range(0, MAX_HAZE_SLOTS) var max_haze_regions: int = DEFAULT_MAX_HAZE_REGIONS`
    (default `4`, hard shader cap `MAX_HAZE_SLOTS = 8`) and region registry API
    (`register_heat_haze`, `update_heat_haze`, `unregister_heat_haze`,
    `clear_heat_haze`, `active_haze_regions`, `haze_region_cap`, plus
    `PostStack.active()` lookup for blocks).
  - Keeps the `heat_haze` pass hidden (`visible = false`, `region_count = 0`)
    when idle, and disables the `CopyBefore_distortion` `BackBufferCopy` unless
    both `heat_haze` and `distortion` are visible, so idle haze costs nothing.
  - Kept `Settings.reduced_motion()` guards on chroma/flash pulses (and zeroes
    any in-flight pulse if reduced motion is enabled mid-pulse), and also
    suppresses the `heat_haze` pass while `Settings.reduced_motion()` is true.
- `src/vfx/blocks/heat_haze_block.gd` (+ `.uid`): auto-discovered `heat_haze`
  `VfxBlock` declaring `KNOWN_PARAMS` (`size`, `offset`, `strength`, `speed`,
  `scale`, `feather`, `duration`, `screen_space`). Registers a screen/world rect
  with the active `PostStack`, updates it each tick (and on `set_param` for
  `size`, `length`, `width`, `strength`, `rect`), and unregisters on `stop()`,
  `reset()`, `duration` expiry, or `_exit_tree()`.
- `tests/vfx/test_heat_haze.gd` (+ `.uid`): added the three contract tests:
  - `test_heat_haze_region_hidden_when_idle`
  - `test_reduced_motion_blocks_flash`
  - `test_heat_haze_respects_region_cap`

## Test results

Targeted runs:

- `timeout 600 tools/run_tests.sh -gselect=test_heat_haze.gd`:
  `Scripts 1, Tests 3, Passing Tests 3, Asserts 22` — All tests passed.
- `timeout 600 tools/run_tests.sh -gselect=test_post_stack.gd`:
  `Scripts 1, Tests 3, Passing Tests 3, Asserts 7` — All tests passed.

Full suite (`timeout 900 tools/run_tests.sh`):

```
Scripts              73
Tests               299
Passing Tests       299
Asserts            3166
Time              103.143s
---- All tests passed! ----
```

Godot's initial `--import` generated untracked `*.png.import` files under
`assets/level1/`; those out-of-lease generated files were removed so only this
ticket's assigned files (including `.uid` files for the new `.gd` and
`.gdshader` files) remain in the working tree.

## Left / follow-ups (outside this ticket's file lease)

- **Attach `heat_haze` blocks to beam and boss-engine `VfxDef` assets** under
  `data/vfx/defs/` (e.g., `laser_beam.tres` or a boss thruster effect). Those
  `.tres` files are outside this ticket's lease and can be wired in a content
  ticket using the new `heat_haze` block (`size`, `offset`, `strength`).
- No new sprite/art keys were added; heat haze is 100% procedural in
  `heat_haze.gdshader`.

## Assumptions

- Because `src/core/event_bus.gd` is a shared contract outside this ticket's
  lease, `HeatHazeBlock` registers directly with the live `PostStack` via
  `PostStack.active()` (or an optional `opts.post_stack` override).
- When `register_heat_haze` exceeds `max_haze_regions`, the oldest region is
  evicted (matching `PostStack`'s existing ring/line queue policy), and
  lowering `max_haze_regions` at runtime trims excess regions on the next
  `advance()`.
- Under `Settings.reduced_motion()`, registered haze regions remain tracked so
  they can resume cleanly if the player disables reduced motion, while the
  `heat_haze` pass stays hidden (`visible = false`, `region_count = 0`).
