# Neon synthwave audition

Look: near-black space, glowing magenta/cyan/violet wireframe ships, translucent dark violet hulls, orange engine fire, grid horizons, banded suns, wire mountains, trusses, and foreground cable structures.
Palette and all render knobs live in the single `STYLE` dictionary near the top of `build.py`; change named palette entries, wire radii, emission strengths, glare, camera margins, or background rhythm there rather than editing builders.
Renderer: headless Eevee (`BLENDER_EEVEE_NEXT`) at 4 temporal samples, RGBA transparent film, low-quality compositor Fog Glow for bloom.
Sprites are orthographic side views facing +X. Wire edges are procedural curve tubes over procedural prism hulls; no textures, fonts, addons, or external files are used.
Backgrounds use geometry periodic over one 20-unit width and receive a one-pixel edge-match pass after rendering, so they tile horizontally.
The thruster strip renders four complete ship/flame variants in one orthographic pass, left to right.
`player_ship_n.png` is generated procedurally from the ship silhouette as a simple tangent-style normal map.
Run `blender -b -P assets/auditions/neon_synthwave/build.py` from the repository root; set `AUDITION_OUT` to redirect output.
Expected render time is a few minutes on two CPU cores, dominated by the three 1920x1080 background layers.
