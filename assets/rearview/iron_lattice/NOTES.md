# Iron Lattice · level 2 rear-view art

`build.py` stamps original geometry from a small sRGB ramp based on
`data/levels/palettes/hardsurface_pixel.tres`. The red armour, cold steel,
recessed amber lights and hard pixel edges follow `assets/level2/` and the
nearest filtering in `data/art/hardsurface_pixel.tres`. Cycles renders at
half resolution and Blender's bundled NumPy doubles each pixel. No external
textures, fonts, models or network access are used.

* `tunnel_ring_a.png` and `tunnel_ring_b.png` are 1024² RGBA billboards:
  a segmented armour collar and a braced octagon with four wide locking shoes.
* `tunnel_far.png` is the opaque 1920×1080 furnace approach, looking along
  +Y from Y = −9.5 with a 52 mm lens.
* `obstacle_pylon.png` and `obstacle_gate.png` are 512² RGBA hazards. The
  square gate is hollow. `route_sign_left.png` and `route_sign_right.png`
  are 512×256 RGBA arrow boards.
* `tunnel_segment.glb` is a 6.7-wide, 4-long emissive glTF 2.0 bay. Its
  longitudinal rails span Blender Y = 0 to 4 (glTF −Z); repeat every 4 units.
* `contact_sheet.png` (1600×900) shows the vista and depth stack above the
  individual ribs, export mesh preview, hazards and signs.

One Blender unit equals one rear-view world unit. Orthographic widths are
8.35 for rings, 5.3 for obstacles and 5.7 for signs. The ribs extend to
roughly 3.48 with about 3.0 clear. Alternate A/B at depths 4, 8, 12, 16,
20 and 24, scaling inversely with distance as in the sheet.

From the repository root (set `REARVIEW_OUT` to redirect output):

```sh
blender -b --factory-startup -noaudio -P assets/rearview/iron_lattice/build.py
REARVIEW_SKIP_RENDER=1 python3 -B -m unittest tests.assets.test_rearview_iron_lattice -v
```
