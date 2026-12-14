# Level 3 ui_hud notes: Crimson Vein

Bespoke blood/flesh HUD art for `level_3`. The set uses the same file names,
pixel sizes and functional layout as `assets/level1/ui_hud/` so the existing HUD
layout can resolve the keys without data or code changes.

## Files

| file | size | intent |
|---|---:|---|
| `hud_frame.png` | 1920x1080 | Transparent-centre screen overlay. Maroon/bruise vessel panels, arterial-red sinew rims, wet-pink capillaries, small nodules and restrained bone glints. |
| `hud_power_bar.png` | 768x64 | Six empty Gradius-style slots in dark bruise membrane with bone/maroon rails. |
| `hud_power_slot_lit.png` | 128x64 | One highlighted slot, hot crimson with concentric wet-pink pulse rings and a bone-red rim. |
| `hud_life_icon.png` | 32x32 | Tiny right-facing blood-cell ship: crimson hull, darker central dimple, wet nose highlight and pale sinew rim. |
| `hud_boss_bar_frame.png` | 1024x48 | Long vein-like boss-health frame with a dark track, arterial rim and small ivory tick glints. |
| `hud_boss_bar_fill.png` | 64x32 | Horizontally tiling crimson fill segment with pulse streaks and a bright centre vein. |
| `contact_sheet.png` | 1600x900 | Review sheet: the frame composited over the level 3 parallax background, plus every isolated piece. |

## Layout compatibility

The build reads the level 1 HUD PNGs only as layout references. Their RGB pixels
are not copied; the level 3 repaint preserves their alpha support so the
transparent play area, inset positions, boss-fill area and all six power-slot
positions line up exactly. Reference brightness is used only to distinguish
opaque inset fill from emissive structural strokes. In particular:

- the centre of `hud_frame.png` remains fully transparent;
- opaque score, lives and power inset panels are kept dark for text readability;
- the power bar remains six 128x64 cells inside the 768x64 strip;
- `hud_boss_bar_fill.png` has identical first and last pixel columns for clean
  horizontal tiling.

## Palette and rendering

Palette constants live in the `STYLE` block at the top of `build.py`: black-red
voids, deep arterial red, maroon, bruise purple, membrane red, wet pink and
bone ivory. The organic detail is deterministic trigonometric capillary noise
plus fixed-seed hash noise; there are no external textures, network access or
Blender scene assets.

Rebuild from the repository root:

```sh
python3 assets/level3/ui_hud/build.py
```

System Python re-executes the script once through the installed headless
Blender Python only to use its bundled numpy. Set `LEVEL3HUD_OUT` to redirect
all output files to another directory. The PNG writer uses filter zero and a
fixed compression level, so repeated builds are byte-for-byte deterministic.
