# Rearview Cel Shock — sticker press

Original Level 4 art. The swatches in `build.py` follow `data/levels/palettes/toon_cel.tres`;
the heavy outlines, dot screens, scowling props and hard shadow cuts follow the
stationery enemies in `assets/level4/`. All geometry is procedural, including the
print details. No external textures, fonts, models or network inputs.

## Placement

One Blender unit is one world unit. All billboard cameras face +Y from Y = -18.
Preserve image aspect ratios and centre pivots.

- `tunnel_ring_a.png` and `tunnel_ring_b.png` are 1024×1024 RGBA billboards:
  a cyan cloud wreath with gold stars and a pink impact burst. Camera width
  8.35; nominal rim radius 3.48, inner radius 3.04 before ink. Keep the
  transparent corners and flight openings. Alternate every 4 units.
- `tunnel_far.png` is an opaque 1920×1080 dusk skyline behind 14 receding ribs.
  The 52 mm camera at (0, -9.5, 0) looks at (0, 28, 0); scenery ends at Y = 54.
- `obstacle_pylon.png` and `obstacle_gate.png` are 512×512 RGBA, camera width
  5.30. The paint marker blocks the lane; fly through the gate's open jaws.
- `route_sign_left.png` and `route_sign_right.png` are mirrored 512×256 RGBA
  forks with two chevrons and a gold arrow, camera width 5.70.
- `tunnel_segment.glb` is a repeatable glTF 2.0 octagon, approximately 6.7 units
  across. Place every 4 units along glTF -Z. Each module owns its near rib and
  eight forward rails. The `segment_*_emissive` materials need no scene lights.
- `contact_sheet.png` (1600×900) shows the vista and a six-billboard mock at
  depths 4, 8, 12, 16, 20 and 24 (projected width = 303 × 8.35 / depth), all
  six sprites, and the re-imported GLB from (6.8, -7.2, 4.7) at 52 mm.

## Rebuild from the repository root

```sh
blender -b --factory-startup -noaudio -P assets/rearview/cel_shock/build.py
REARVIEW_SKIP_RENDER=1 python3 -m unittest tests.assets.test_rearview_cel_shock -v
```

Blender 4.3.2, Cycles CPU, four samples, batched flat-emission meshes. Set
`REARVIEW_OUT` to redirect the generator. Omit `REARVIEW_SKIP_RENDER` to have
the test rebuild in a temporary folder (`BLENDER` can name the executable).
