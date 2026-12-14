# ART-L4BG progress: Level 4 Cel Shock backgrounds

## Done

- Added `assets/level4/backgrounds/build.py`, a deterministic standard-library
  Python builder. It draws at 960x540 and nearest-neighbour upscales to exact
  1920x1080 RGBA PNGs. It uses fixed integer seeds and `LEVEL4_BG_OUT` for
  reproducibility checks; no Blender, PIL, numpy, network, GPU or wall-clock
  input is used.
- Rendered the four requested layers:
  - `bg_l4a_sky.png`: opaque dusk sky in four hard cel bands with outlined
    comic sparkles.
  - `bg_l4a_far.png`: low-contrast rounded skyline silhouettes with domed
    rooftops, antennae, sparse windows and thick ink outlines.
  - `bg_l4a_mid.png`: chunky cyan/magenta/purple/yellow buildings with bold
    ink outlines, two-tone cel shading, halftone shadow dots, billboards,
    water tanks and power lines.
  - `bg_l4a_near.png`: sparse foreground cables, rooftop edges and signs at
    the top and bottom edges only.
- Added `assets/level4/backgrounds/NOTES.md` with palette, layer intent,
  tiling notes and suggested keys/speeds for the later wiring ticket.
- Added `assets/level4/backgrounds/contact_sheet.png` (1600x900) showing the
  composite stack, each isolated layer, key names, format notes and palette
  swatches.
- Added `tests/assets/test_level4_backgrounds.py` with the exact contract test
  names requested by the ticket.

## Test results seen

Command run from the repository root:

```sh
timeout 900 python3 -m unittest tests.assets.test_level4_backgrounds -v
```

Result: **4 tests ran, 4 passed, 0 failed** in 6.671 s.

- `test_sizes_and_modes` — ok
- `test_layers_tile_horizontally` — ok
- `test_near_layer_keeps_middle_clear` — ok
- `test_build_is_deterministic` — ok

Additional measured properties from the test run/art inspection: all layer
edge-column differences are 0.0, the sky is fully opaque, and the near layer's
central 60% playfield band is 100% transparent.

## Left / not done intentionally

- Did not edit `data/levels/level_4.tres`, `data/art/toon_cel.tres` or any
  other data/art file; wiring is explicitly left for the later WIRE ticket.
- Did not run the GUT suite, per the ticket instruction. GitHub CI runs it on
  the PR.

## Assumptions

- The spec sentence saying "level 5 backdrop set" was treated as a typo: the
  ticket id, level name, assigned files and deliverables all require the Level
  4 `bg_l4a_*` set.
- The 2x nearest-neighbour build structure mirrors the approved Level 2
  background pipeline while using a bespoke toon/cel composition and palette.
