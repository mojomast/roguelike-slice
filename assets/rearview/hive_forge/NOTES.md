# Hive Forge · Level 5 rear camera

The tunnel carries the Hive Guardian's ivory ribs and red sinew into the Forge
Core's piston housings. Green marrow lights follow the inner track; amber marks
hot collars and the fork chevrons. `SWATCH` in `build.py` takes its core, text,
capsule and danger colours from `data/levels/palettes/biomech.tres` as rounded
display RGB. All geometry and shading are procedural. No source files, fonts,
textures or network access are needed.

## Placement

One Blender unit is one game world unit. Billboards are orthographic, viewed
from Y = −18 along +Y with Z up. Keep the original aspect ratios and alpha.

- `tunnel_ring_a.png` (swept teeth) and `tunnel_ring_b.png` (octagonal clutch)
  are 1024×1024, camera width 8.35, nominal radius 3.48 and open radius about
  3.0. Alternate them at four-unit intervals.
- `tunnel_far.png` is an opaque 1920×1080 backing plate. A 52 mm lens from
  Y = −9.5 looks down fourteen ribs toward the furnace at Y = 54.
- `obstacle_pylon.png` and `obstacle_gate.png` are 512×512, camera width 5.3.
  The pump blocks a lane; the six-jaw gate has a clear central flight hole.
- `route_sign_left.png` and `route_sign_right.png` are 512×256, camera width
  5.7. Each uses a white arrow and two trailing chevrons without text.
- `tunnel_segment.glb` is the repeatable 3D alternative: a near rib and eight
  forward rail assemblies, about 6.7 units across. Repeat at intervals of 4
  along glTF −Z. The single batched mesh uses `segment_*_emissive` materials.
- `contact_sheet.png` (1600×900) shows the vista above a six-billboard mock
  at left. It projects A/B/A/B/A/B at 4, 8, 12, 16, 20 and 24 units with
  inverse-depth sizing. The right panels show all six cutouts and a 52 mm
  perspective render of the exported GLB re-imported into an empty scene.

## Build and check

From the repository root, using Blender 4.3.2:

```sh
blender -b --factory-startup -noaudio -P assets/rearview/hive_forge/build.py
REARVIEW_SKIP_RENDER=1 python3 -m unittest tests.assets.test_rearview_hive_forge -v
```

The build uses four-sample CPU Cycles, linked copies in the vista, fixed-seed
sparks and NumPy glow. Set `REARVIEW_OUT` to redirect generated files. Omit
`REARVIEW_SKIP_RENDER` to have the test rebuild in a temporary directory.
