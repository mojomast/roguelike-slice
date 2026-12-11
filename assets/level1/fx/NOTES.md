# Level 1 FX notes

- `explosion_small.png`: eight flipbook cells from white flash through magenta/orange shards to embers.
- `explosion_large.png`: ten larger cells with the same fireball language plus an expanding cyan/violet ring.
- `impact_spark.png`: four compact cyan burst frames for bullet and collision impacts.
- `smoke_puff.png`: six translucent violet smoke cells that expand, curl and dissipate.
- `shockwave_ring.png`: six thin neon ring cells expanding from a bright centre flash.
- `hit_flash.png`: one white-cyan starburst with magenta accents for direct hits.
- Rebuild everything from the repository root with `blender -b -P assets/level1/fx/build.py`.
- The art direction lives in `STYLE`: palette and render settings come from the shared neon style, while `STYLE["fx"]` controls seeds, radii, counts, band widths, smoke alpha and contact-sheet layout.
- Change `STYLE["fx"]["seed"]` or an asset salt for a different deterministic arrangement; change `max_radius`, particle and shard counts for density and scale.
- Rendering uses Eevee at four samples with transparent film and takes roughly 15 seconds on this machine.
