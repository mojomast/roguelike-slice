# Level 1 enemies

- `enemy_drone`: round patrol core with a spinning outer rotor and pulsing lamps.
- `enemy_gunship`: heavy attack craft with twin forward guns, flapping fins and engine flare.
- `enemy_dart`: thin high-speed arrowhead with flexing rear fins and a short hot trail.
- `enemy_turret`: ground/ceiling pod whose barrel rotates between idle poses.
- `enemy_mine`: floating spike ball with a swelling orange core and rotating spike spokes.
- `enemy_carrier`: slow capital ship with a lit hangar bay, engine flames and forward guns.
- Every strip is idle A, idle B, then a whitened hit-flash frame; all ships face +X.
- Tune shared colours, glow, wire widths and render settings in the `STYLE` copy near the top.
- Enemy-only framing, hit strength and contact-sheet placement live in `STYLE["enemy"]`.
- Geometry proportions are in the small `add_<enemy>()` functions; rebuild with Blender headless.
- Current full build is about 30 seconds warm and under a minute cold on two CPU cores.
