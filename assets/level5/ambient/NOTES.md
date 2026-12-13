# Level 5 ambient particles

Procedural Blender art for Hive Forge foreground ambience. The three strips are
eight looping 32x32 frames packed horizontally at exactly 256x32 RGBA:

- `ambient_a_strip.png` — a small slow ember mote with a dark silhouette rim.
- `ambient_b_strip.png` — a medium bone-ash fleck turning gently with amber and teal glints.
- `ambient_c_strip.png` — a rarer amber hive spore with membrane facets, a hot core and a soft glow.

The palette follows the level's existing amber honeycomb, charred gunmetal,
bone ash and coolant-teal materials. Motion, pulse, rotation and core orbit are
closed sine/cosine loops, so frame 7 leads smoothly back into frame 0.

Rebuild from the repository root:

```sh
blender -b --factory-startup -noaudio -P assets/level5/ambient/build.py
```

The script uses only Blender's Workbench renderer, an orthographic camera,
transparent film and deterministic numpy compositing. It uses no network,
addons, external textures or scene/data edits. `contact_sheet.png` is 1600x900
and shows every strip at 1x and nearest-neighbour 4x over dark and mid-grey
panels.
