# Level 1 track sky loop tiles (TRK-SKY / TRK-NEON)

Rendered 8 opaque, horizontally seamless 1920x1080 RGBA 8-bit sky LOOP tiles
for `data/levels/tracks/level_1_track.tres`, plus a 1884x788 `contact_sheet.png`
(2x4 grid of all 8 tiles above a continuous 8-tile panoramic strip in track
order).

## Neon revision pass (TRK-NEON)

- Replaced the brown/soot/rust gradients and smoke banks in `s03_foundry_intake`,
  `s04_foundry_stacks`, and `s05_coolant_trench` with deep night indigo/violet
  and dark indigo-teal bases, glowing magenta/cyan haze bands, and diagonal
  neon light shafts. Warm furnace amber appears only as sparse emissive ember
  sparks/streaks, never as brown fills or cloud banks.
- Deepened all 8 sky backing gradients so every tile sits comfortably below
  `0.30` mean HSV value (`0.224–0.276`) while keeping `horizon_z = -0.85` and
  neighbour brightness jumps `<= 0.04` for clean 384 px crossfades.

## Segments

- `s01_neon_gate/sky.png` (neon city): LVL-1 opening mood; deep night indigo to
  magenta haze, starfield, horizon ribbons, and striped synthwave sun.
- `s02_neon_boulevard/sky.png` (neon city): deeper neon city sky with layered
  violet/magenta haze, upper orbital moon/ring, periodic searchlight beams, and
  high data ribbons.
- `s03_foundry_intake/sky.png` (industrial): deep night indigo/violet gradient
  with magenta/violet haze strata, diagonal magenta/cyan light shafts, cyan
  contour traces, and sparse amber furnace glints.
- `s04_foundry_stacks/sky.png` (industrial): deep violet-indigo sky with
  magenta/cyan horizon plumes, dark indigo vapor banks, cyan wave contours,
  sparse amber spark streaks, and neon horizon ribbons.
- `s05_coolant_trench/sky.png` (industrial): deep night indigo-teal gradient
  with cyan coolant vapor bands, cyan/magenta light shafts, upper conduit grid,
  and cyan/magenta horizon ribbons bridging into the data storm.
- `s06_storm_front/sky.png` (data storm): dark night teal to storm cyan sky,
  subdued digital grid, rolling storm cloud contours, and upper data-rain
  traces in data green.
- `s07_storm_eye/sky.png` (data storm): storm eye vortex arcs high in the sky
  with a magenta/crimson warning haze along the horizon bridging into the boss
  arena.
- `s08_core_arena/sky.png` (boss arena): dark wine-black to crimson-magenta
  gradient with centered reactor halo rings and sparse embers designed to read
  cleanly when parked at the end clamp.

## Build and render details

- Build command: `blender -b --factory-startup -noaudio -P assets/level1/track/_build_sky/build.py`
  (supports `LEVEL1_OUT` override for isolated test runs).
- Engine: Blender 4.5 Eevee Next, ortho side camera, 2 TAA samples, `FOG_GLOW`
  compositor glare, `Standard` / `Medium High Contrast` / exposure `0.25` from
  `assets/level1/_shared/neon_style.py`.
- Total render time for all 8 tiles + contact sheet: ~58.7 seconds (~6-7 s per
  tile).
- Seamlessness and crossfades: all geometry is periodic across the 20-unit
  horizontal period, followed by a 24 px cosine seam blend and forced opaque
  alpha (`edge_diff == 0.0`, `solid == 1.0`). All 8 tiles have `0.0%` brown
  pixels and `0.224–0.276` mean HSV value.

## Deviations

- Used `samples = 2` (down from `neon_style.py` default `4`) for faster
  headless Eevee iteration; sky gradients and thin glow lines remain smooth at
  2 samples.
- Industrial sky fills follow the TRK-NEON synthwave direction (deep night
  indigo/violet with magenta/cyan emissive accents) rather than the first-pass
  soot-brown placeholder table.
