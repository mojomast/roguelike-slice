# Level 1 track sky loop tiles (TRK-SKY)

Rendered 8 opaque, horizontally seamless 1920x1080 RGBA 8-bit sky LOOP tiles
for `data/levels/tracks/level_1_track.tres`, plus a 1884x788 `contact_sheet.png`
(2x4 grid of all 8 tiles above a continuous 8-tile panoramic strip in track
order).

## Segments

- `s01_neon_gate/sky.png` (neon city): LVL-1 opening mood; deep indigo to
  magenta haze, starfield, horizon ribbons, and striped synthwave sun toned to
  keep the bullet lane readable.
- `s02_neon_boulevard/sky.png` (neon city): deeper neon city sky with layered
  violet/magenta haze, upper orbital moon/ring, periodic searchlight beams, and
  high data ribbons.
- `s03_foundry_intake/sky.png` (industrial): soot brown to furnace orange
  gradient, layered smog strata, contour traces, and drifting warm embers.
- `s04_foundry_stacks/sky.png` (industrial): hotter furnace plumes rising from
  the horizon, billowing dark/warm smoke banks, and rising ember streaks.
- `s05_coolant_trench/sky.png` (industrial): industrial furnace mist blended
  with cool teal coolant vapor bands and subtle upper conduit grid to bridge
  into the data storm.
- `s06_storm_front/sky.png` (data storm): night teal to storm cyan sky,
  subdued digital grid, rolling storm cloud contours, and upper data-rain
  traces in data green.
- `s07_storm_eye/sky.png` (data storm): storm eye vortex arcs high in the sky
  with a subtle crimson warning haze along the horizon bridging into the boss
  arena.
- `s08_core_arena/sky.png` (boss arena): wine black to crimson gradient with
  centered dark-crimson reactor halo rings and sparse embers designed to read
  cleanly when the scroll eases to a stop at the end clamp.

## Build and render details

- Build command: `blender -b --factory-startup -noaudio -P assets/level1/track/_build_sky/build.py`
  (supports `LEVEL1_OUT` override for isolated test runs).
- Engine: Blender 4.5 Eevee Next, ortho side camera, 2 TAA samples, `FOG_GLOW`
  compositor glare, `Standard` / `Medium High Contrast` / exposure `0.25` from
  `assets/level1/_shared/neon_style.py`.
- Total render time for all 8 tiles + contact sheet: ~71 seconds (~8-9 s per
  tile).
- Seamlessness and crossfades: all geometry is periodic across the 20-unit
  horizontal period, followed by a 24 px cosine seam blend and forced opaque
  alpha (`edge_diff == 0.0`, `solid == 1.0`). All 8 tiles share `horizon_z = -0.85`
  and keep bullet-lane mean HSV value in `0.41-0.49` (well below 70%) with
  neighbour brightness deltas <= `0.06`.

## Deviations

- Used `samples = 2` (down from `neon_style.py` default `4`) for faster
  headless Eevee iteration; sky gradients and thin glow lines remain smooth at
  2 samples.
- Linear gradient stop values are calibrated lower than the placeholder RGB
  table in `LEVEL_TRACK_SPEC.md` so that after Blender's `Standard` +
  `Medium High Contrast` + `+0.25` exposure transform, the final sRGB pixels
  match the biome mood while staying below 70% value in the bullet lane.
