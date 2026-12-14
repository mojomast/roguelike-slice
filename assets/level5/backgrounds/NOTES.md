# Level 5 backgrounds: Hive Forge

Procedural parallax backdrop set for `level_5` in the biomech style. The art is
written by `build.py` with fixed seeds and no network or external assets.

Rebuild from the repository root:

```sh
blender -b --factory-startup -noaudio -P assets/level5/backgrounds/build.py
```

`LEVEL5_BACKGROUNDS_OUT` may point at another directory for test renders. All
four gameplay layers are exactly 1920x1080, 8-bit RGBA PNG, and horizontally
tileable. `contact_sheet.png` is 1600x900 and shows the composite, each layer
alone, the palette and a seam check.

## Palette

- **Soot black** (`#050807`, `#0A120E`): deep background, near silhouettes and
  pipe shadow.
- **Chitin brown-green** (`#13221C` through `#5B7052`): towers, scaffold ribs,
  cable highlights and shell-like framing.
- **Dim bone** (`#746F52`): worn ivory edges and mechanical clamps.
- **Molten amber / honey** (`#8E5B17`, `#E0911F`, `#FFBE41`): forge glow,
  furnace cores, active hex cells and sparse embers.
- **Bile green** (`#63AD70`): dim bioluminescent scaffold rims and signal pods.

The hues follow the level 5 enemy and boss sets: dark metal/chitin bodies,
green-blue biological highlights, ivory bone and warm amber furnace cores.

## Layer intent

| File | Intent |
|---|---|
| `bg_l5a_sky.png` | Opaque soot-black to hive-amber vertical gradient. Distant forge glows sit low on the horizon, faint honeycomb shadows fill the upper hive, and sparse embers drift through the murk. |
| `bg_l5a_far.png` | Transparent low-contrast skyline of honeycomb foundry towers and tapered chitin spires. The sky above the skyline remains mostly open; only dim windows and ridge lights read through the haze. |
| `bg_l5a_mid.png` | Transparent mid-distance scaffold: repeating hex cells, ribbed vertical bio-pipes, sagging cables and a row of molten furnace vents. Uses three tonal families (shadow, chitin rim, amber core) so it reads without overpowering bullets. |
| `bg_l5a_near.png` | Sparse fast foreground frame. Thick dark ribs, cables and hanging tendrils occur only in the top and bottom edge bands; the central 60% of the screen is completely transparent. |

## Wiring notes for the later WIRE ticket

Do **not** treat this file as wiring: `data/levels/level_5.tres` and
`data/art/biomech.tres` are intentionally untouched here. The wiring ticket
should replace the generic fallback keys with these exact art keys:

| Layer slot | Key | Suggested speed |
|---|---|---:|
| sky / rear opaque layer | `bg_l5a_sky` | 6.0 |
| far silhouette | `bg_l5a_far` | 14.0 |
| mid scaffold | `bg_l5a_mid` | 32.0 |
| near foreground | `bg_l5a_near` | 70.0 |

Suggested starting tints, to be auditioned in-game rather than treated as a
contract: sky `Color(0.72, 0.78, 0.66, 1)`, far `Color(0.58, 0.72, 0.56, 0.92)`,
mid `Color(0.68, 0.82, 0.58, 0.90)`, near `Color(0.72, 0.76, 0.50, 0.86)`.
The near layer should remain a normal background layer (not `front`) unless the
wire ticket deliberately chooses a foreground framing pass.
