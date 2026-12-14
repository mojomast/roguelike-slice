# ART-L5BG progress: Level 5 Hive Forge backgrounds

## Done

- Added `assets/level5/backgrounds/build.py`, a deterministic headless-Blender
  Python/numpy generator with fixed seeds. It writes PNGs directly and supports
  `LEVEL5_BACKGROUNDS_OUT` for redirected test renders.
- Rendered the four bespoke parallax layers, each exactly 1920x1080 RGBA8:
  - `bg_l5a_sky.png`: opaque soot/hive-amber gradient, low forge glows, faint
    honeycomb murk and sparse ember streaks.
  - `bg_l5a_far.png`: low-contrast foundry tower and chitin-spire skyline with
    dim hexagonal furnace windows; the upper sky remains almost entirely clear.
  - `bg_l5a_mid.png`: hex-cell scaffold lattice, ribbed bio-pipes, suspension
    cables and glowing furnace vents in shadow/chitin/amber tones.
  - `bg_l5a_near.png`: sparse dark rib and cable framing at the top and bottom
    only; the central 60% (y=216..863) has zero visible pixels.
- Added the 1600x900 `contact_sheet.png` with the composite, all four individual
  layers, key/speed suggestions, palette swatches and a seam preview.
- Added `assets/level5/backgrounds/NOTES.md` with palette, layer intent and the
  exact keys/suggested speeds for the later wiring ticket.
- Added `tests/assets/test_level5_backgrounds.py` with the required test names:
  `test_sizes_and_modes`, `test_layers_tile_horizontally`,
  `test_near_layer_keeps_middle_clear`, and `test_build_is_deterministic`.

## Test results seen

Command run from the repository root:

```sh
timeout 900 python3 -m unittest tests.assets.test_level5_backgrounds -v
```

Result: **OK — 4 tests ran, 4 passed, 0 failed, 0 errors** in 120.672 seconds.

The determinism test ran the build twice into separate temporary directories and
compared SHA-256 digests for all four layers plus the contact sheet. The GUT
suite was intentionally not run, per the ticket instruction.

Representative measurements from the generated files:

| File | Edge diff | Transparent fraction |
|---|---:|---:|
| `bg_l5a_sky.png` | 0.109 | 0.000 (opaque sky) |
| `bg_l5a_far.png` | 0.044 | 0.541 |
| `bg_l5a_mid.png` | 0.030 | 0.354 |
| `bg_l5a_near.png` | 0.240 | 0.858 |

## Left / not done

- No wiring was done. `data/levels/level_5.tres`, `data/art/biomech.tres` and
  all other data/art files are untouched by design.
- A later WIRE ticket should replace the generic `bg_layer_0..2` fallback keys
  with `bg_l5a_sky`, `bg_l5a_far`, `bg_l5a_mid` and `bg_l5a_near` and audition
  the suggested speeds/tints in game.

## Assumptions

- The backdrop is for the normal level parallax set only; boss backdrop art in
  `assets/level5/boss_bg/` is already owned by a separate ticket and was not
  changed.
- The contact-sheet labels use the generator's small built-in bitmap font so the
  build remains deterministic and dependency-free.
- Cosmetic randomness is fixed-seed procedural layout inside the art generator;
  it does not interact with gameplay RNG or determinism.
