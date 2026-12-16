# Crimson Vein — level 3 rear camera

`build.py` constructs the art from indexed parametric surfaces, without external
textures, fonts or models. Its swatches follow `data/levels/palettes/blood_flesh.tres`:
clot shadows, arterial reds, rose tissue and bone. The wet highlights and amber
signals follow the level 3 enemy art. Colour is baked for unlit playback.

## Placement

One Blender unit is one world unit. The orthographic camera looks along +Y
from Y = −18. Centre each billboard on its lane and preserve aspect ratio.

- `tunnel_ring_a.png` and `tunnel_ring_b.png` are 1024×1024 transparent ribs
  viewed across 8.35 units. Alternate the braided artery and eight-cusp valve
  every 4 units. Nominal radius is 3.48 with about 3.0 units of open radius.
- `tunnel_far.png` is the opaque 1920×1080 backing plate. A 52 mm camera at
  Y = −9.5 looks through fourteen folds at four-unit intervals, with the vessel
  wall extending to Y = 54.
- `obstacle_pylon.png` and `obstacle_gate.png` are 512×512 RGBA, width 5.3.
  The slit pupil marks the blocked lane; the four-jawed gate has a clear centre.
- `route_sign_left.png` and `route_sign_right.png` are 512×256 RGBA, width 5.7.
  Two amber chevrons trail each pale arrow. No text is required.
- `tunnel_segment.glb` is a repeatable glTF 2.0 segment about 6.7 units across.
  Repeat along −Z in Godot every 4 units. The near rib owns the branching
  rails to the next slice; there is no duplicate far rib. Materials use only
  emission for Compatibility rendering.
- `contact_sheet.png` is a 1600×900 overview. Left: vista above an alternating
  six-ring mock with projected width proportional to 1/depth at 4, 8, 12, 16,
  20 and 24 units. Right: individual ribs and a 52 mm render of the re-imported
  GLB above both signs and both hazards.

## Rebuild from the repository root

```sh
blender -b --factory-startup -noaudio -P assets/rearview/crimson_vein/build.py
REARVIEW_SKIP_RENDER=1 python3 -m unittest tests.assets.test_rearview_crimson_vein -v
```

Use Blender 4.3.2. Cycles runs on CPU with four samples. Set `REARVIEW_OUT` to
redirect generated files; omit `REARVIEW_SKIP_RENDER` for a test rebuild.
