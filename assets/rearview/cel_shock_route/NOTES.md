# Cel Shock — alternate route

Paint Factory: a canted frame and torn panel guarded by a dripping roller and ink splat.

Palette: `data/levels/palettes/toon_cel.tres`, ramped into shadow.
`build.py` supplies the original shapes to `../_route_studio.py`. No external
textures, models, fonts or network inputs. One Blender unit is one world unit.
Negative-Y camera, X/Z billboards, 8.35-unit ring width and 5.3-unit hazard width.

- `route_ring_a.png` and `route_ring_b.png`: transparent 1024² ribs with reduced clearance.
- `route_far.png`: opaque 1024² view through alternating sleeves, 52 mm from Y = −9.5.
- `hazard_a.png` and `hazard_b.png`: transparent 512² hazards in the order above.
- `contact_sheet.png`: 1600×900, route vista and ribs above, hazards below left.
  Main tunnel comparison below right uses the separate main-tunnel art at `d6957d4`.

The main tunnel is absent from this checkout; comparison with the integrated
set is pending. To reproduce the comparison, set `REARVIEW_MAIN_ROOT` to the
other checkout's `assets/rearview` directory for both commands. By default
these tools look for the sibling `cel_shock` folder. Without references the
sheet shows two depth studies and tests use conservative main luma baselines.
`REARVIEW_OUT` redirects output. Run from the repository root:

```sh
blender -b --factory-startup -noaudio -P assets/rearview/cel_shock_route/build.py
REARVIEW_SKIP_RENDER=1 python3 -B -m unittest tests.assets.test_rearview_cel_shock_route -v
```
