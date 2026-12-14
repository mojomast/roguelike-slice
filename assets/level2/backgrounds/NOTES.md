# Level 2 backgrounds: Iron Lattice

`build.py` procedurally draws four horizontally tileable parallax layers at
960x540, then nearest-neighbour upscales them exactly 2x to 1920x1080 RGBA.
It uses only the Python standard library and fixed integer seeds; no Blender,
GPU, network, or wall-clock input is involved. Rebuild with:

```sh
python3 assets/level2/backgrounds/build.py
```

Set `LEVEL2_BG_OUT` to redirect the generated PNGs for a reproducibility check.

## Palette

The palette follows the level 2 hard-surface pixel enemies: cold gunmetal and
steel blues (`sky_*`, `far_*`, `steel_*`) over a deep steel-blue sky, with
sparse amber/orange warning lamps (`amber`, `amber_hot`, `amber_dim`) matching
the enemy muzzle/charge lights. All palette entries and layout measurements are
constants near the top of `build.py`.

## Layer intent

- `bg_l2a_sky.png` — opaque deep steel-blue vertical gradient, distant haze,
  and a few faint stars. It is deliberately quiet so gameplay projectiles stay
  readable.
- `bg_l2a_far.png` — low-contrast riveted girder towers and lattice crane
  silhouettes over a distant industrial skyline. Most of the area above the
  skyline remains transparent.
- `bg_l2a_mid.png` — crisp 2-3 tone lattice trusses, masts, catwalks, hanging
  chains, braces, rivets, and sparse amber warning lights.
- `bg_l2a_near.png` — sparse dark near-field girder struts, cable runs, hooks,
  and beams confined to the top and bottom edge bands. The central 60% of the
  screen is fully transparent for gameplay.

All four layers are horizontally periodic. The builder also normalizes the
final low-resolution column from column zero before upscaling, making the edge
columns byte-identical in the shipped PNGs.

## Wiring for the later WIRE ticket

This ticket does not edit `data/levels/level_2.tres` or `data/art/`. A later
wiring ticket should replace the three placeholder `backgrounds` entries in
`data/levels/level_2.tres` with four entries using these keys:

| Key | Suggested role | Suggested speed |
|---|---|---:|
| `bg_l2a_sky` | rearmost opaque sky | 6.0-8.0 |
| `bg_l2a_far` | distant silhouette layer | 16.0-20.0 |
| `bg_l2a_mid` | main truss/catwalk layer | 32.0-36.0 |
| `bg_l2a_near` | fast sparse foreground layer | 62.0-72.0 |

The existing level 2 layer speeds are 8/24/62 for three layers. If preserving
those endpoints, use sky 8.0, far about 18.0, mid about 34.0, and near 62.0 or
72.0. Keep the existing `placeholder` values as fallbacks (`bg_layer_0`,
`bg_layer_1`, `bg_layer_2`) where appropriate; the near layer need not declare
a placeholder, matching level 1's structure. Because `hardsurface_pixel.tres`
searches `assets/level2` recursively, the `bg_l2a_*` filenames resolve by key
without key-map changes.

`contact_sheet.png` is a 1600x900 review sheet with the composite stack, all
four isolated layers, asset keys, format notes, and palette swatches.
