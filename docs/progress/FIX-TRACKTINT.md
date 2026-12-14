# FIX-TRACKTINT: level 4 and 5 track readability

## Done

- Data-only tint pass on the streamed track layers of levels 4 and 5. The tiled
  `bg_l4a` / `bg_l5a` backdrop layers are untouched; gameplay, terrain, waves,
  set pieces, segment ids and colours are unchanged.
- `data/levels/tracks/level_4_track.tres`: the four shared
  `default_layers` sub-resources now carry
  - `sky = Color(0.85, 0.85, 0.9, 1)`
  - `far = Color(0.75, 0.75, 0.85, 0.9)`
  - `mid = Color(0.6, 0.6, 0.7, 0.75)`
  - `near = Color(0.8, 0.8, 0.85, 0.9)`
- `data/levels/tracks/level_5_track.tres`:
  - `sky = Color(0.9, 0.9, 0.9, 1)`
  - `far = Color(0.8, 0.8, 0.8, 0.9)`
  - `mid = Color(0.55, 0.55, 0.55, 0.7)`
  - `near = Color(0.7, 0.7, 0.7, 0.85)`
- Level 4's per-segment `layers =` lists reuse those same four sub-resources,
  so the tint applies there too. Level 5's segments list no layers and inherit
  `default_layers`. No segment aliases its own layer list or tint, so nothing
  else needed changing (checked every `layers =` line in both files).
- Added `tests/stage/test_track_tint_readability.gd` (and its Godot-generated
  `.uid`) with exactly the three named tests:
  - `test_level4_and_5_mid_layers_dimmed`
  - `test_sky_and_near_still_visible`
  - `test_level3_tints_unchanged`
- No sprite keys were added, so `docs/ASSET_CONTRACT.md` and the level 1 art
  aliases need no change (the contract tests were run anyway, see below).

## Test results

All run with `timeout 600 tools/run_tests.sh -gselect=<file>.gd`, Godot
4.8.stable, headless:

| Test file | Scripts | Tests | Passing | Asserts |
|---|---|---|---|---|
| `test_track_tint_readability.gd` (new) | 1 | 3 | 3 | 237 |
| `test_level_track.gd` | 1 | 14 | 14 | 188 |
| `test_track_world.gd` | 1 | 7 | 7 | 23 |
| `test_track_boss_backdrop.gd` | 1 | 4 | 4 | 40 |
| `test_track_streamer.gd` | 1 | 7 | 7 | 114 |
| `test_level_4.gd` | 1 | 6 | 6 | 833 |
| `test_level_5.gd` | 1 | 4 | 4 | 377 |
| `test_level_3.gd` | 1 | 8 | 8 | 755 |
| `test_boss_backdrops_l45.gd` | 1 | 3 | 3 | 110 |
| `test_levels_4_5_data_lint.gd` | 1 | 4 | 4 | 1298 |
| `test_asset_contract.gd` | 1 | 4 | 4 | 456 |
| `test_level_one_art.gd` | 1 | 16 | 16 | 530 |

80 tests, 80 passing, 0 failures. The full GUT suite was not run in this
sandbox per the velocity rule; GitHub CI is the full-suite gate.

## Left

- Nothing for this ticket. CI (ubuntu + windows) remains the AC-099 gate.
- The first Godot import pass in a fresh sandbox generates hundreds of
  untracked `*.import` files and a few `*.uid` files for existing scripts that
  the repo does not track. Those were removed again after testing; only this
  ticket's files are left in the working tree (uncommitted).

## Assumptions

- `SegmentLayerDef.tint` multiplies the layer art: `TrackChunk` sets
  `self_modulate = layer.tint` and `TrackLoopLayer` uses `tint` (with alpha
  scaled by its crossfade) when drawing, so these colours dim and fade the
  layers as intended.
- The threshold in the test (`mid` alpha <= 0.75 and max channel <= 0.7,
  `far` alpha <= 0.9, nothing below alpha 0.6 / channel 0.4) matches the spec
  values, with a small margin so the data can be nudged later without
  weakening the readability guarantee.
- Tint is cosmetic only; no gameplay, spawn, scoring or RNG stream changes, so
  existing pinned-seed tests (`test_autopilot_v2`, `test_run_sim`, ...) are
  unaffected.
