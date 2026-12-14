# Level 4 backgrounds: Cel Shock

`build.py` procedurally draws four horizontally tileable parallax layers at
960x540, then nearest-neighbour upscales them exactly 2x to 1920x1080 RGBA.
It uses only the Python standard library and fixed integer seeds; no Blender,
PIL, numpy, GPU, network, or wall-clock input is involved. Rebuild with:

```sh
python3 assets/level4/backgrounds/build.py
```

Set `LEVEL4_BG_OUT` to redirect the generated PNGs for a reproducibility check.

## Palette

The palette follows the level 4 toon/cel enemies, bosses, ambient strips and
boss backdrop: near-black ink (`ink`, `ink_soft`), saturated cyan, magenta,
purple/violet and yellow, with cream highlights. The dusk sky uses four hard
cel bands from deep violet through purple and magenta to a warm yellow-orange
horizon. All palette entries, layout measurements, layer sizes and fixed seeds
are constants near the top of `build.py`.

## Layer intent

- `bg_l4a_sky.png` — opaque flat cel-shaded dusk sky in four hard bands, with
  comic-style outlined sparkles in cyan, yellow and lavender.
- `bg_l4a_far.png` — low-contrast rounded cartoon skyline silhouettes with
  domed rooftops, antennae, sparse warm windows and thick dark ink outlines.
  The area above the skyline is transparent.
- `bg_l4a_mid.png` — chunky two-tone cel buildings with bold ink contours,
  halftone-dot shadow sides, lit windows, water tanks, billboards and sagging
  power lines.
- `bg_l4a_near.png` — sparse dark near-field rooftop edges, cables and small
  hanging signs confined to the top and bottom edge bands. The central 60% of
  the screen is fully transparent for gameplay.

All four layers are horizontally periodic. Wrapped drawing primitives draw one
period to either side of the canvas, periodic cables use integer sine
frequencies, and the builder normalizes the final low-resolution column from
column zero before upscaling, making the shipped edge columns byte-identical.

## Wiring for the later WIRE ticket

This ticket does not edit `data/levels/level_4.tres` or `data/art/`. A later
wiring ticket should replace the three placeholder `backgrounds` entries in
`data/levels/level_4.tres` with four entries using these keys:

| Key | Suggested role | Suggested speed |
|---|---|---:|
| `bg_l4a_sky` | rearmost opaque dusk sky | 6.0-8.0 |
| `bg_l4a_far` | distant rounded skyline | 16.0-20.0 |
| `bg_l4a_mid` | main buildings/signs layer | 32.0-36.0 |
| `bg_l4a_near` | fast sparse foreground layer | 62.0-72.0 |

The existing level 4 layer speeds are 8/24/62 for three layers. If preserving
those endpoints, use sky 8.0, far about 18.0, mid about 34.0, and near 62.0 or
72.0. Keep suitable placeholder fallbacks (`bg_layer_0`, `bg_layer_1`,
`bg_layer_2`) on the rear three layers; the near layer need not declare one,
matching level 1's structure. Because `toon_cel.tres` has
`root_dir = assets/level4` and searches it recursively, the `bg_l4a_*`
filenames should resolve by key without key-map changes.

`contact_sheet.png` is a 1600x900 review sheet with the composite stack, all
four isolated layers, asset keys, format notes and palette swatches.
