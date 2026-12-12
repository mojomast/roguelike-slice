# Level 2 Hard-Surface Pixel Enemies (`assets/level2/`)

## Rendered Assets

All assets are procedural Blender 4.5 renders (`BLENDER_EEVEE_NEXT`, 1 sample, transparent film, orthographic side camera facing `+X`, `pixel_scale = 0.25` nearest-neighbour 4x pixel blocks), importing `STYLE`, materials, lighting, and mesh/render helpers directly from `assets/auditions/hardsurface_pixel/build.py`.

| File | Size (px) | Description |
|---|---:|---|
| `enemy_carrier.png` | 128x64 | Bulky gunmetal/steel armored transport with red dorsal/ventral carapace, twin rear thrusters, forward bridge slit, and a recessed glowing hangar bay with gantry ribs and deck lights. |
| `enemy_mine.png` | 64x64 | Spiked space mine with gunmetal/dark armored sphere, red bezel, glowing central proximity eye, and 8 radial spikes (cardinal spikes tipped in enemy red / warm orange). |
| `enemy_sniper.png` | 96x48 | Compact angular gunmetal/red rear chassis with targeting optic and an elongated rail-sniper barrel with cooling collars, warm orange charge slit, and hot muzzle tip. |
| `boss_gatekeeper.png` | 384x256 | Gate-like mid-boss with heavy rear bulkhead, upper and lower armored gate pods with twin forward cannons and capacitor nodes, and a central shuttered glowing core slit. |
| `contact_sheet.png` | 1440x860 | Review sheet showing all four sprites at 1x and zoomed nearest-neighbour scales on dark framed panels. |

## Render Time

- Command: `blender -b --factory-startup -noaudio -P assets/level2/build.py`
- Total wall-clock time: ~15.8 s (warm shader cache) / ~32.1 s (cold shader compile).

## Deviations

- None from `assets/auditions/hardsurface_pixel/STYLE.md`. `build.py` imports `STYLE` and helpers from `assets/auditions/hardsurface_pixel/build.py` without modifying any audition file, and sets `hs.OUT_DIR` to `LEVEL2_OUT` (defaulting to `assets/level2/`) so temporary render files stay inside the output directory.
- Added `bpy.context.view_layer.update()` before `hs.ortho_side_camera()` so rotated cone spikes on `enemy_mine` have up-to-date world bounding boxes during automatic camera framing.
