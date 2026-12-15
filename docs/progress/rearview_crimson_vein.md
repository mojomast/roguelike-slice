# Rearview Crimson Vein

Rendered all eleven deliverables in `assets/rearview/crimson_vein/` with Blender
4.3.2 on CPU. The contact sheet shows the re-imported GLB, six projected ribs at
depths 4–24, the artery vista, both signs and both hazards. Rebuild and placement
instructions are in `NOTES.md`.

The first curved rail ends overshot the tile planes because their tangent frames
tilted. Fixed both end frames and verified the final 300,700-byte GLB spans
exactly −4 to 0 on Z.

`REARVIEW_SKIP_RENDER=1 python3 -B -m unittest tests.assets.test_rearview_crimson_vein -v`
passed both tests. No outstanding asset blockers. Independent review and CI remain
with the parent ticket.
