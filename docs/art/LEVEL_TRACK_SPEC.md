# Level track art spec (LVL-2)

This is what the Blender renderers must deliver for a full-length scrolling
level. The game streams these files per segment. Until a file exists, the game
draws a captioned procedural placeholder ("PLACEHOLDER s03_foundry_intake /
mid"), so files can land one at a time and the track plays end to end
throughout.

The data lives in `data/levels/tracks/<level>_track.tres` (`LevelTrackDef`,
which holds an ordered list of `SegmentDef`). Regenerate the file table for any
track with:

```
godot --headless --path . -s tools/print_track_spec.gd -- res://data/levels/tracks/level_1_track.tres
```

`tests/stage/test_level_track.gd` fails if this document stops listing every
path and size that the track data asks for.

## Coordinates and scale

- The playfield is 1280x720 logical px. Art is rendered at **1.5x**, so
  **1080 art px = 720 logical px**. Every pixel size below is in art px.
- Track distance is measured on the terrain plane (scroll factor 1.0). The
  camera's left edge travels from 0 to `length - 1280`. Level 1 is 8 segments
  of 2048 logical px each, 16384 px in total, about 3 minutes at 90 px/s.
- A layer with scroll factor `f` moves `f` px for every 1 px of camera travel.
  Each layer is therefore a panorama in its own space, `f x` the length of the
  terrain plane. That is why `far` is narrow and `near` is wide. Because far
  layers move slowly, the next biome shows on the horizon before the
  foreground gets there. Paint for that.

## Files and paths

`res://assets/level1/track/<segment id>/<layer>.png`, where `<layer>` is a
layer name (`sky`, `far`, `mid`, `near`), `terrain`, or a set-piece id. The
art root is `LevelTrackDef.art_root`. Other levels use their own root.

| Layer | Scroll factor | Kind | Tiles horizontally | Tiles vertically | Transparency |
|---|---|---|---|---|---|
| `sky` | 0.10 | LOOP | yes, seamless left/right | no | opaque |
| `far` | 0.25 | STRIP | **never** | no | transparent above the silhouette |
| `mid` | 0.50 | STRIP | **never** | no | transparent above the silhouette |
| `near` | 0.75 | STRIP | **never** | no | transparent above the silhouette |
| `terrain` | 1.00 | terrain texture | **never** | no | opaque rock; only the ceiling/floor bands show |
| set pieces | 1.00 | sprite | no | no | transparent around the object |

No layer tiles vertically. Every layer image is **exactly 1080 px high** and
maps 1:1 onto the 720 logical px of the screen (y art = 1.5 × y logical).

### Sizes

- **STRIP chunk width** = `ceil(1.5 × (f × W + 2M))`, where `W` = segment
  width (2048) and `M` = overlap margin (64 logical px, 96 art px per side).
  - `far` is 960, `mid` 1728, `near` 2496, `terrain` 3264.
  - **The last segment is wider:** add `1.5 × (1 − f) × 1280`, so slow layers
    still fill the screen when the camera stops at the end of the track. For
    the arena that gives `far` 2400, `mid` 2688, `near` 2976; terrain stays
    3264.
- **LOOP (`sky`)**: one seamless tile, 1080 high and at least 1920 wide (one
  screen). Wider tiles are fine; it is tiled across the screen.
- **Set pieces**: `1.5 ×` the `SetPieceDef.size`, centred on `SetPieceDef.at`
  (segment-local logical px on the terrain plane).

### Level 1 file list

| File (under `res://assets/level1/track/`) | Pixels | Kind | Scroll factor | Draw |
|---|---|---|---|---|
| `s01_neon_gate/sky.png` | 1920+x1080 | loop | 0.1 | back |
| `s01_neon_gate/far.png` | 960x1080 | strip | 0.25 | back |
| `s01_neon_gate/mid.png` | 1728x1080 | strip | 0.5 | back |
| `s01_neon_gate/near.png` | 2496x1080 | strip | 0.75 | back |
| `s01_neon_gate/billboard.png` | 360x144 | set_piece | 1.0 | back |
| `s02_neon_boulevard/sky.png` | 1920+x1080 | loop | 0.1 | back |
| `s02_neon_boulevard/far.png` | 960x1080 | strip | 0.25 | back |
| `s02_neon_boulevard/mid.png` | 1728x1080 | strip | 0.5 | back |
| `s02_neon_boulevard/near.png` | 2496x1080 | strip | 0.75 | back |
| `s02_neon_boulevard/holo_tower.png` | 180x300 | set_piece | 1.0 | back |
| `s03_foundry_intake/sky.png` | 1920+x1080 | loop | 0.1 | back |
| `s03_foundry_intake/far.png` | 960x1080 | strip | 0.25 | back |
| `s03_foundry_intake/mid.png` | 1728x1080 | strip | 0.5 | back |
| `s03_foundry_intake/near.png` | 2496x1080 | strip | 0.75 | back |
| `s03_foundry_intake/terrain.png` | 3264x1080 | terrain | 1.0 | back |
| `s04_foundry_stacks/sky.png` | 1920+x1080 | loop | 0.1 | back |
| `s04_foundry_stacks/far.png` | 960x1080 | strip | 0.25 | back |
| `s04_foundry_stacks/mid.png` | 1728x1080 | strip | 0.5 | back |
| `s04_foundry_stacks/near.png` | 2496x1080 | strip | 0.75 | back |
| `s04_foundry_stacks/terrain.png` | 3264x1080 | terrain | 1.0 | back |
| `s04_foundry_stacks/vent_turret.png` | 144x60 | set_piece | 1.0 | back |
| `s04_foundry_stacks/stack_light.png` | 120x90 | set_piece | 1.0 | back |
| `s05_coolant_trench/sky.png` | 1920+x1080 | loop | 0.1 | back |
| `s05_coolant_trench/far.png` | 960x1080 | strip | 0.25 | back |
| `s05_coolant_trench/mid.png` | 1728x1080 | strip | 0.5 | back |
| `s05_coolant_trench/near.png` | 2496x1080 | strip | 0.75 | back |
| `s05_coolant_trench/terrain.png` | 3264x1080 | terrain | 1.0 | back |
| `s05_coolant_trench/coolant_valve.png` | 225x72 | set_piece | 1.0 | back |
| `s06_storm_front/sky.png` | 1920+x1080 | loop | 0.1 | back |
| `s06_storm_front/far.png` | 960x1080 | strip | 0.25 | back |
| `s06_storm_front/mid.png` | 1728x1080 | strip | 0.5 | back |
| `s06_storm_front/near.png` | 2496x1080 | strip | 0.75 | back |
| `s06_storm_front/terrain.png` | 3264x1080 | terrain | 1.0 | back |
| `s06_storm_front/storm_pylon.png` | 135x225 | set_piece | 1.0 | back |
| `s07_storm_eye/sky.png` | 1920+x1080 | loop | 0.1 | back |
| `s07_storm_eye/far.png` | 960x1080 | strip | 0.25 | back |
| `s07_storm_eye/mid.png` | 1728x1080 | strip | 0.5 | back |
| `s07_storm_eye/near.png` | 2496x1080 | strip | 0.75 | back |
| `s08_core_arena/sky.png` | 1920+x1080 | loop | 0.1 | back |
| `s08_core_arena/far.png` | 2400x1080 | strip | 0.25 | back |
| `s08_core_arena/mid.png` | 2688x1080 | strip | 0.5 | back |
| `s08_core_arena/near.png` | 2976x1080 | strip | 0.75 | back |

Segments s01, s02, s07 and s08 have no terrain strip, so they have no
`terrain.png`.

## Edge matching between segments

1. **Render each STRIP layer as one continuous panorama** of the whole level,
   in that layer's own space (`1.5 × f × 16384` art px wide, plus the
   last-segment extra), then slice it into chunks. Chunk `i` starts at art x
   `1.5 × (f × start_i − M)`, so neighbouring chunks share **192 art px**
   (2M) of identical pixels.
2. In game, chunk `i+1` is drawn over chunk `i` and **fades in across its left
   192 art px** (linear alpha, 0 to 1). The overlap must therefore hold
   pixel-identical content in both files. A biome change (neon to industrial)
   happens in the panorama itself, never at a slice line.
3. Horizon, skyline base and ground lines must meet across the overlap within
   **4 art px**. Lighting and fog colour must not jump there.
4. **Terrain** follows the same rule on the terrain plane: art x =
   `1.5 × (x + 64)` for segment-local x, chunk width `1.5 × (W + 128)`. The
   ceiling and floor heights in the data match **exactly** at segment
   boundaries (validation enforces this), and the art must too. The game masks
   the texture to the ceiling and floor polygons (art y = 1.5 × logical y), so
   paint rock about 24 px past the collision edge and leave the open lane
   whatever colour you like. Lit edge detail should sit on the polygon edge.
5. **Sky (LOOP)** does not slice. Each segment's tile must loop seamlessly with
   itself. The game crossfades between two segments' sky tiles over 384
   logical px of camera travel around the boundary, so keep the horizon height
   and overall brightness close between neighbours.

## Gameplay-safe areas

- The **open lane at y 300 to 420 logical (450 to 630 art px)** must never be
  blocked by terrain; the respawn point is at (170, 360). Terrain heights live
  in the data; art only dresses them.
- Keep far, mid and near layers low-contrast and below about 70% value where
  bullets fly (y 120 to 600 logical). Pink and magenta enemy bullets and cyan
  player shots must read over every layer.
- Set pieces with an enemy (`vent_turret`) mark where the turret pops out. The
  sprite is the housing, not the turret.

## Palette notes per biome

Values are the placeholder palette in the track data (linear 0 to 1 RGB);
match the mood rather than the exact numbers.

| Biome | Segments | Sky top to horizon | Silhouettes | Accent / emissive | Terrain |
|---|---|---|---|---|---|
| neon city | s01 to s02 | deep indigo (0.10, 0.04, 0.26) to magenta haze (0.62, 0.16, 0.56) | violet (0.22, 0.10, 0.42) | cyan neon (0.30, 0.95, 1.0) | none (open sky) |
| industrial | s03 to s05 | soot brown (0.14, 0.09, 0.08) to furnace orange (0.62, 0.32, 0.16) | rust (0.30, 0.18, 0.14) | sodium/furnace orange (1.0, 0.60, 0.20) | burnt iron (0.34, 0.20, 0.13) |
| data storm | s06 to s07 | night teal (0.04, 0.08, 0.18) to storm cyan (0.18, 0.44, 0.56) | slate (0.10, 0.22, 0.34) | data green (0.45, 1.0, 0.75) | wet slate (0.12, 0.26, 0.34) |
| boss arena | s08 | wine black (0.16, 0.02, 0.10) to crimson (0.58, 0.06, 0.26) | maroon (0.30, 0.06, 0.18) | hot pink (1.0, 0.35, 0.55) | none (open arena) |

- The neon city continues the LVL-1 neon set (`assets/level1/backgrounds`).
  s01 should read like the LVL-1 opening.
- The industrial stretch closes in: a terrain floor and ceiling appear in s03,
  get pillars in s04 and narrow in the s05 coolant trench.
- The data storm opens back up (terrain ramps out by x 900 in s06). Glitch
  bands and lightning belong in `far`/`mid`, not in the lane.
- The arena is static enough to fight over: the scroll eases to a stop when
  the Core Warden spawns, so `s08` art must look good parked at the end clamp
  (the camera's left edge at distance 15104).

## Format

- PNG, RGBA 8-bit, sRGB, no colour profile tricks. Straight (not
  premultiplied) alpha. The sky is opaque; every other layer has a transparent
  background.
- Exactly the pixel sizes above. Loop tiles must be at least 1920 wide and
  exactly 1080 high.
- Import defaults are fine (Lossless, mipmaps off). Godot picks the files up
  by path; no data edits are needed when art lands.
