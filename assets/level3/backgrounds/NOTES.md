# Level 3 backgrounds: Crimson Vein

Four deterministic 1920x1080 RGBA parallax layers for the tiled, non-track
fallback backdrop. They share one horizontal period: the first and last pixel
columns match exactly, so each layer can repeat without a seam.

## Palette

The palette follows the level 3 blood/flesh enemies and bosses: black-red voids,
deep arterial red, maroon tissue, bruise purple membranes, wet pink highlights
and restrained bone-ivory glints. The exact RGB constants are in the `STYLE`
block at the top of `build.py`; there are no scattered palette literals in the
layer builders.

## Layer intent

- `bg_l3a_sky.png` — opaque deep arterial red-black gradient. Broad vertical
  plasma curtains drift behind a sparse handful of dark crimson motes (no bone
  or white speckle). This layer supplies the ambient red glow but stays dark
  enough for enemy bullets.
- `bg_l3a_far.png` — low-contrast distant vessel-wall silhouettes and crossing
  capillary webs. Most structure is in and below the horizon band; upper shapes
  remain very translucent so the sky reads through them.
- `bg_l3a_mid.png` — ribbed upper and lower vessel walls, four valve mouths,
  translucent diagonal membrane sheets, wet pink ridges and sparse ivory
  specular glints. The centre remains substantially transparent, while the
  membranes give the parallax a pulsing organic interior.
- `bg_l3a_near.png` — sparse foreground vessel lips and dark sinew strands at
  the top and bottom edges only. The middle 60% of the frame (y=20% through
  y=80%) is exactly transparent to preserve the gameplay lane.

## Rebuilding

From the repository root:

```sh
python3 assets/level3/backgrounds/build.py
```

System Python re-executes the script through the installed headless Blender
Python only to use its bundled numpy; no Blender scene, network access or external
art input is involved. All randomness comes from fixed seeds in `STYLE["seeds"]`.
Set `LEVEL3BG_OUT` to write the same files to another directory. The build also
writes `contact_sheet.png` (1600x900), with the composite, a detail crop and all
four isolated layers labelled.

## Wiring notes for the later WIRE ticket

Do not wire these files from this art ticket. A later data ticket should replace
the generic level 3 `backgrounds` entries in `data/levels/level_3.tres` with keys
matching these PNG basenames. Suggested speeds, following the level 1 spacing
but staying close to level 3's current slower feel:

| key | suggested speed | suggested tint |
|---|---:|---|
| `bg_l3a_sky` | 6.0 | neutral or slightly purple-red, alpha 1.0 |
| `bg_l3a_far` | 14.0 | dim crimson/bruise, alpha about 0.9 |
| `bg_l3a_mid` | 30.0 | muted arterial red, alpha about 0.88 |
| `bg_l3a_near` | 68.0 | dark maroon, alpha about 0.82 |

Because the art already carries blood/flesh colour, tints should multiply only
lightly; strong red tints will crush the bruise-purple and bone-ivory accents.
