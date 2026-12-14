# ART-L3BG progress: level 3 Crimson Vein backgrounds

## Done

- Added a deterministic procedural renderer at `assets/level3/backgrounds/build.py`.
  It uses fixed seeds, numpy raster generation and a stdlib PNG writer. When run
  with system Python it re-executes itself once through the installed headless
  Blender Python solely for bundled numpy; it does not use the network or any
  external art input.
- Rendered the four required 1920x1080 8-bit RGBA layers:
  - `bg_l3a_sky.png`: opaque arterial red-black plasma gradient with faint motes.
  - `bg_l3a_far.png`: translucent distant vessel silhouettes and capillary webs.
  - `bg_l3a_mid.png`: ribbed vessel walls, valve mouths, membrane sheets and wet glints.
  - `bg_l3a_near.png`: sparse dark sinew strands and vessel lips restricted to the
    top and bottom edges.
- The near layer has zero alpha through the middle 60% of the screen (20%-80%).
- All four layers have exactly matching first/last RGBA edge columns for horizontal tiling.
- Added the labelled 1600x900 `contact_sheet.png` with composite, detail crop,
  palette swatches and isolated layer panels.
- Added `assets/level3/backgrounds/NOTES.md` with palette, layer intent, rebuild
  instructions and advisory keys/speeds/tints for the later wiring ticket.
- Added `tests/assets/test_level3_backgrounds.py` with exactly the four required
  test names.

## Test results observed

Command run from the repository root:

```sh
timeout 900 python3 -m unittest tests.assets.test_level3_backgrounds -v
```

Result: **Ran 4 tests in 38.661s — OK**.

- `test_build_is_deterministic` — passed
- `test_layers_tile_horizontally` — passed
- `test_near_layer_keeps_middle_clear` — passed
- `test_sizes_and_modes` — passed

Counts: 4 run, 4 passed, 0 failed, 0 errors, 0 skipped.

No GUT suite was run, per the ticket restriction.

## Left / not in scope

- `data/levels/level_3.tres` and `data/art/blood_flesh.tres` were not edited.
  Wiring `bg_l3a_sky`, `bg_l3a_far`, `bg_l3a_mid` and `bg_l3a_near` remains for
  the separate WIRE ticket. Suggested speeds and conservative tints are recorded
  in `assets/level3/backgrounds/NOTES.md`.
- No known blockers or open implementation issues.

## Assumptions

- `assets/level2/backgrounds/` does not exist in this checkout, so the structure
  was mirrored from `assets/level1/backgrounds/` as instructed, while using the
  level 3 blood/flesh palette from the existing enemy and boss builders.
- The tiled backdrop is a fallback/audition layer set even though level 3 also
  has track art; no level data behaviour was changed.
- The contact sheet is an art-review artifact, not a runtime asset key.
