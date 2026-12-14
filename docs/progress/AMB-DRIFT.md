# AMB-DRIFT progress

## Done

- Added `AmbientDrift`, a headless-safe `Node2D` pool of 18 sprites by default.
  It selects `ambient_a_strip`, `ambient_b_strip` and `ambient_c_strip` with
  70% / 25% / 5% relative weights, skipping unresolved or invalid entries and
  renormalising the remaining weights. No resolved keys means no sprites.
- Each mote gets a seeded key, position, start frame, speed, scale and bob
  phase. `advance(delta)` supplies all time input: motion is right-to-left,
  vertical motion is a slight sine bob, animation loops through eight frames at
  8 fps, and crossing the left edge wraps the mote to the right edge. There are
  no clock calls, `randomize()` calls, rendering-device dependencies or gameplay
  writes.
- Tunables are grouped at the top: count 18, speed 8-18 px/s, alpha 0.6, scale
  multiplier 0.75-1.5 (times the art set's pixel scale), bob amplitude 5 px and
  bob rate 0.6-1.4 radians/s. The speed maximum is below the slowest shipped
  mid-layer speed (22 px/s).
- Added `LevelDef.ambient_count` (default 18; zero disables spawning).
  `ParallaxBackdrop` owns exactly one `AmbientDrift`, builds it for tiled and
  tracked levels, and rebuilds its pool on setup, level changes and re-skins.
- `RunController` supplies the run seed. The backdrop derives a separate local
  cosmetic seed with `SeededRng.derive(run_seed, "ambient:<level_id>")`; it does
  not consume any gameplay RNG stream. Standalone/test backdrops use seed zero.
- Added the five required tests and both Godot-generated `.uid` files. No art,
  level data, art-set data, existing tests or asset-contract files were changed.

## Draw order

`AmbientDrift` stays on the existing world canvas rather than adding a
`CanvasLayer`. It uses absolute `z_index = -90`. Tiled non-front backgrounds are
at `-100` and above, and tracked backgrounds start at `-110`, so the motes draw
in front of the far background. Gameplay entities draw at zero or positive z,
track terrain is at `-20`, and the tracked boss overlay starts at `-50`, so the
motes remain behind terrain, overlays and gameplay entities. No parallax speeds,
tints or existing z-indices were altered.

## Art lookup assumption

The shipped files are named `ambient_<kind>_strip.png`, without the numeric
`_strip8` suffix that `SkinDef` normally uses to infer animation frames. Since
`data/art/` is outside this ticket's lease, `AmbientDrift.resolve()` duplicates a
resolved entry and applies the shipped eight-frame contract to its frame count,
frame size, loop and fps. It never mutates the art set's cached dictionary. The
tests verify all 15 level/key combinations resolve from their own level's
`ambient/` folder to a 256x32 texture with eight 32x32 frames.

## Test results

Godot 4.8-stable, headless. Every command was run separately with its named
`-gselect`; the full GUT suite was deliberately not run in this sandbox.

| Test file / command suffix | Result | Assertions |
|---|---:|---:|
| `test_ambient_drift.gd` | 5/5 passing | 248 |
| `test_parallax_backdrop.gd` | 3/3 passing | 10 |
| `test_track_boss_backdrop.gd` | 4/4 passing | 40 |
| `test_track_streamer.gd` | 7/7 passing | 114 |
| `test_track_world.gd` | 7/7 passing | 23 |
| `test_texture_filter.gd` | 4/4 passing | 23 |
| `test_level_one_art.gd` | 16/16 passing | 512 |
| `test_asset_contract.gd` | 4/4 passing | 450 |
| `test_background_layer_def.gd` | 2/2 passing | 281 |
| `test_boss_backdrops_l45.gd` | 3/3 passing | 104 |
| `test_level2_boss_backdrop.gd` | 2/2 passing | 44 |
| `test_level_library.gd` | 7/7 passing | 46 |
| `test_level_def_integrity.gd` | 4/4 passing | 92 |
| `test_level_2.gd` | 4/4 passing | 139 |
| `test_level_3.gd` | 8/8 passing | 755 |
| `test_level_4.gd` | 6/6 passing | 833 |
| `test_level_5.gd` | 4/4 passing | 376 |
| `test_level_palette.gd` | 3/3 passing | 786 |
| `test_level_art.gd` | 9/9 passing | 41 |
| `test_run_loop_wiring.gd` | 7/7 passing | 84 |
| `test_level1_autopilot.gd` | 2/2 passing | 2 |

Each row used `timeout 600 tools/run_tests.sh -gselect=<test file>`. Together:
21 selected scripts, 111/111 tests passing. The autopilot completed seeds 0-7 in
100.644 s. The final AmbientDrift run had no orphan warning.

AmbientDrift iteration history: the first run failed 0/5 (62/98 assertions)
because the unnumbered strip filenames resolved as one frame. After local entry
normalisation, two runs passed 5/5 with 213 assertions; the first of those
reported queued sprites as orphans, so rebuild cleanup was changed to immediate
`free()`. The final expanded run passed 5/5 with 248 assertions and no orphans.

Non-failing Godot `ObjectDB instances were leaked at exit` warnings were printed
by `test_track_boss_backdrop.gd` (9), `test_track_streamer.gd` (42),
`test_track_world.gd` (11), `test_run_loop_wiring.gd` (20) and
`test_level1_autopilot.gd` (11). Their GUT results were fully passing; the
AmbientDrift test itself emitted no such warning. No out-of-lease cleanup was
attempted.

## Left / assumptions

- Local ticket work is complete. AC-099 remains the external GitHub ubuntu and
  windows full-suite gate; it was not run locally by instruction and no network
  was used.
- The drift uses the backdrop's established 1280x720 logical view and 48 px edge
  margin. Cosmetic animation uses render deltas, while gameplay remains fixed
  step and deterministic.
- Import-generated untracked `.import` and unrelated `.uid` sidecars were removed
  after testing. Only assigned files remain changed, uncommitted.
