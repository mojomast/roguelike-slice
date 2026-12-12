# Progress — TRK-FARMID

## What is done
- Implemented procedural headless Blender build script `assets/level1/track/_build_farmid/build.py`:
  - Inherits the shared Level 1 neon synthwave style (`assets/level1/_shared/neon_style.py` and `level1_assets.py`, `STYLE = copy.deepcopy(neon_style.STYLE)`).
  - Supports `LEVEL1_OUT` environment override for clean isolated renders.
  - Renders each STRIP layer as one continuous panorama in its own scroll space (`far` 0.25: `7776x1080` across 2 padded horizontal tiles of `4144x1080`; `mid` 0.50: `13440x1080` across 4 padded horizontal tiles of `3616x1080`, `128 px` glare bleed per side), stitches with `numpy`, caps bullet-lane (`y 120..600` logical) value at `0.68` (< 70%) for shot readability, and slices into all 8 segment chunks with exact `192 art px` pixel-identical neighbour overlaps.
  - Covers all four biomes smoothly inside each continuous panorama: neon city (`s01`-`s02`, continuous with LVL-1 opening), industrial foundry (`s03`-`s05`), data storm (`s06`-`s07`, with upper-sky glitch bands and forked lightning), and boss arena (`s08`, symmetrical Core Citadel framing the parked end-clamp viewport).
- Rendered all 16 required PNGs (`s01_neon_gate` through `s08_core_arena`, both `far.png` and `mid.png`), plus `assets/level1/track/_build_farmid/contact_sheet.png` (`1920x1080`) and `assets/level1/track/_build_farmid/NOTES.md`.
  - Render time: `82 s` wall clock, peak Blender memory `~185 MB`.
- Wrote `tests/assets/test_level1_track_farmid.py` validating exact pixel sizes, 8-bit RGBA format, transparency above silhouettes, bullet-lane brightness cap, `contact_sheet.png` + build script conventions, and bit-for-bit `192 art px` edge matching across all 14 neighbour seams (`far` and `mid`).

## Test results observed
1. `timeout 1500 python3 -m unittest tests.assets.test_level1_track_farmid -v` — **PASSED** (`2/2` tests, `37.8s`):
   - `test_sizes_and_format`: PASS (all 16 PNGs + `contact_sheet.png` + `build.py` + `NOTES.md`)
   - `test_edges_match`: PASS (0 mismatched rows across all 192px overlaps for `far` and `mid`)
2. `timeout 900 tools/run_tests.sh` — **295/296 PASSED, 1 FAILED** (`61.1s`):
   - **Blocker in read-only existing test**: `tests/stage/test_track_streamer.gd::test_missing_art_draws_a_labelled_placeholder` (lines 91-92) failed with:
     `Expected [(res://assets/level1/track/s01_neon_gate/far.png):<CompressedTexture2D#...>] to be NULL`
   - **Why**: That existing test checks `s.strip_chunk(0, &"far")` on the real `level_1_track.tres`, assuming `res://assets/level1/track/s01_neon_gate/far.png` does not exist yet. Because `TRK-FARMID` delivers `s01_neon_gate/far.png`, Godot now streams the real texture as designed instead of a placeholder.
   - **Action taken**: Per worker rules ("Existing tests are read-only: never edit, skip or weaken them; if one blocks you, stop and say why in `docs/progress/TRK-FARMID.md`"), `tests/stage/test_track_streamer.gd` was left untouched.
   - **Proposed follow-up fix**: Update `test_missing_art_draws_a_labelled_placeholder` in a separate ticket to pass a synthetic `LevelTrackDef` whose `art_root` points to a nonexistent path (mirroring `test_existing_art_is_streamed_in`), so placeholder coverage remains valid once real Level 1 track art lands.

## What is left
- Follow-up ticket to decouple `tests/stage/test_track_streamer.gd::test_missing_art_draws_a_labelled_placeholder` from `res://assets/level1/track/s01_neon_gate/far.png` so GUT is 296/296 green once `TRK-FARMID` merges.

## Assumptions
- `LEVEL1_OUT` overrides the track root directory (writing `<LEVEL1_OUT>/<seg>/{far,mid}.png` and `<LEVEL1_OUT>/_build_farmid/contact_sheet.png`).
- Untracked Godot `*.import` files generated during headless test runs were removed so only the 21 assigned files appear in the working tree.
