# Level 2 ambient particles (`assets/level2/ambient/`)

Procedural foreground specks for **Iron Lattice**, in the hard-surface pixel language of the existing level 2 set: blue-grey steel, dark navy outlines, rust browns, warm hazard orange, and small hot amber accents. They are meant to sit behind or in front of gameplay as quiet drifting debris, not as bullets or pickups.

| File | Size | Description |
|---|---:|---|
| `ambient_a_strip.png` | 256x32 | Eight 32x32 frames of small slow metal motes in a loose orbiting cluster; deliberately subtle. |
| `ambient_b_strip.png` | 256x32 | Eight frames of a medium rust flake with a continuous gentle spin, chipped steel edge and soft flicker. |
| `ambient_c_strip.png` | 256x32 | Eight frames of a rarer hot bolt/rivet accent with a restrained amber glow and two tiny ember grains. |
| `contact_sheet.png` | 1600x900 | Review sheet with each full strip at 1x and 4x nearest-neighbour over dark and mid-grey panels. |

All strips are RGBA PNGs with transparent backgrounds. Every motion uses a cyclic phase over the eight frames, so frame 7 flows back into frame 0. Silhouettes use dark outer pixels plus warm or icy highlights to remain readable on both bright and dark backdrops.

Rebuild from the repository root:

```sh
blender -b -P assets/level2/ambient/build.py
```

The script is deterministic and self-contained: it configures a transparent low-sample Eevee orthographic particle stage, then composites the pixel-art frames with numpy inside Blender's Python. It uses no network, addons, external textures, or source images. `LEVEL2_AMBIENT_OUT` can redirect output for tests or review.
