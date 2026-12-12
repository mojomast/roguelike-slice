# Level 1 track terrain & set pieces (TRK-TERRAIN / TRK-NEON)

## Neon revision pass (TRK-NEON)

- Replaced burnt-iron brown rock in `s03`–`s06` with near-black indigo rock (`iron_dark`/`iron_mid`/`iron_light` in deep night indigo and dark night-indigo slate for `s06`), bringing terrain mean HSV value to `0.169–0.209` (`< 0.30`) with `0.0%` brown pixels.
- Upgraded collision edges to a bright **hot magenta** emissive rim on ceiling edges and **electric cyan** emissive rim on floor edges (`edge_wire_radius = 0.030`, ~5.8 art px core + Fog Glow), backed by a ~16 px soft neon glow band into the rock and sparse glowing circuit ticks along both edge bands (`2.8%–5.5%` bright magenta/cyan pixels).
- Rebuilt `vent_turret`, `stack_light`, and `coolant_valve` as dark indigo metal bodies with cyan/magenta neon trim and sparse glowing amber furnace vents (eliminating tan/brown boxes), while keeping `billboard`, `holo_tower`, and `storm_pylon` faithful to the first pass.

## Rendered assets

### Continuous terrain strip (`s03`–`s06`, 3264×1080 RGBA 8-bit, opaque)
- `s03_foundry_intake/terrain.png`: near-black indigo rock with low-contrast armor panels, neon violet ribs, magenta ceiling rim, cyan floor rim, and glowing circuit ticks.
- `s04_foundry_stacks/terrain.png`: dark indigo foundry plating following the pillar polylines from `level_1_track.tres`, with magenta/cyan emissive collision rims and recessed neon slits.
- `s05_coolant_trench/terrain.png`: narrow dark-indigo corridor with bright electric cyan coolant conduits embedded in the rock bands, magenta ceiling edge, and cyan floor edge.
- `s06_storm_front/terrain.png`: dark night-indigo slate rock with magenta/cyan/storm-cyan lit edges as the ceiling and floor ramp out by logical x = 900.

All four terrain chunks are rendered from one continuous 3D Blender scene (`12480×1080` assembled from 4 seamless tiles with 96 px bleed) and sliced at 3072 px steps so every neighbouring pair (`s03`→`s04`, `s04`→`s05`, `s05`→`s06`) shares **192 art px of byte-for-byte identical overlap**. Rock geometry is painted 24 art px past the collision polylines parsed directly from `data/levels/tracks/level_1_track.tres`, with lit edge detail sitting directly on the polygon edge.

### Set-piece sprites (RGBA 8-bit, transparent background, 1.5× `SetPieceDef.size`)
- `s01_neon_gate/billboard.png` (`360×144`): synthwave holographic billboard frame over the neon gate with cyan/magenta neon trim, chevron emblem and scan-wave bars.
- `s02_neon_boulevard/holo_tower.png` (`180×300`): tall neon rooftop transmission spire with stepped base, cross-braced shaft, stacked cyan/magenta holo rings and top beacon.
- `s04_foundry_stacks/vent_turret.png` (`144×60`): dark indigo armored floor vent housing (housing only, no turret) with cyan louver slats, magenta outer rim, and glowing amber warning slits.
- `s04_foundry_stacks/stack_light.png` (`120×90`): dark indigo flared smokestack crown with cyan cooling ribs, magenta crown rim, glowing amber furnace exhaust slits, and twin magenta beacons.
- `s05_coolant_trench/coolant_valve.png` (`225×72`): dark indigo ceiling-mounted coolant pressure manifold with electric cyan sight-glass/outlines and hot magenta spoked valve wheel.
- `s06_storm_front/storm_pylon.png` (`135×225`): fractured dark data pylon with tilted upper crown and arcing data-green energy filaments across the break.

### Overview
- `_build_terrain/contact_sheet.png` (`1920×1080`): downscaled overview of all four terrain chunks, a continuous stitched `s03`–`s06` strip, and all six set-piece sprites left-to-right in track order.

## Build & render time
- Command: `blender -b --factory-startup -noaudio -P assets/level1/track/_build_terrain/build.py`
- Renderer: Blender 4.5.17 LTS, `BLENDER_EEVEE_NEXT`, 2 samples, raytracing/shadows disabled (pure procedural emission + compositor `FOG_GLOW`), fixed RNG seed (`20261211`).
- Full build time (4 terrain tiles + 4 sliced chunks + 6 set pieces + contact sheet): **~36 seconds** in the headless sandbox.
- `LEVEL1_OUT` environment variable overrides the output root directory.

## Deviations
- Industrial rock and set-piece bodies follow the TRK-NEON synthwave direction (near-black indigo rock with magenta ceiling and cyan floor emissive rims) rather than the first-pass burnt-iron placeholder palette.
