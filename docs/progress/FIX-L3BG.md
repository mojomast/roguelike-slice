# FIX-L3BG: Crimson Vein backdrop visible in level 3

## Root cause

`bg_l3a_*` already resolved to `assets/level3/backgrounds/`. `ArtKeyMap.candidates`
tries the key first and only then the `level1_keys` alias (`bg_l3a_*` →
`bg_l1a_*`). The neon fallback is used only when the art set's own folders
have no file. Suspects (a) and (c) are not what the capture showed.

Level 3 plays `level_3_track`. `ParallaxBackdrop._apply` hid every tiled layer
whenever a `TrackStreamer` was active, and the track drew its own sky/far/mid/near
instead. Those PNGs are opaque vector neon: tall pink pillars, wavy lines, and
frames along the top and bottom. That is the whole backdrop in normal play.
The layer tints on the painted tiles are near white, so they were never the
thing hiding the art. They were simply not drawn.

## Fix

`LevelTrackDef.keep_tiled_backdrop` (levels 3 and 5). The painted tiles stay
up, on the track's absolute Z scale so they sit behind set pieces and ships.
The track does not draw its sky/far/mid/near parallax or its flat sky fill.
Set pieces still scroll. Gameplay and RNG are unchanged.

## Level 2 and level 5

- Level 2 has no track. `bg_l2a_*` already resolves to
  `assets/level2/backgrounds/`. No visual change. Check frame:
  `docs/progress/fix-l2bg-check.png`.
- Level 5 had the same cover: the track's vector layers replaced `bg_l5a_*`.
  Same flag, same fix. Levels 1 and 4 still let the track replace the tiles.

## Frames

Headless Godot cannot read a viewport (dummy renderer). These are 1280x720
frames from the same backdrop node under X11 + llvmpipe, with the flag forced
off (before) and on (after). Set pieces stay in the corner on purpose.

- `docs/progress/fix-l3bg-before.png`
- `docs/progress/fix-l3bg-after.png`
- `docs/progress/fix-l5bg-before.png`
- `docs/progress/fix-l5bg-after.png`

## Tests

`tests/levels/test_level3_backdrop_art.gd` (new). Also
`tools/run_tests.sh -gdir=res://tests/stage,res://tests/levels`: 237 passed,
1 pre-existing pending (`test_stage3_waves_chronological`).
