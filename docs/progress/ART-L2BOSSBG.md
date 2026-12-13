# ART-L2BOSSBG progress note

## Done

- Added `assets/level2/boss_bg/build.py`, a deterministic procedural Blender 4.5
  builder for the Level 2 "Iron Lattice" boss-fight backdrop.
- Rendered the owned deliverables:
  - `assets/level2/boss_bg/far.png` (1920x1080)
  - `assets/level2/boss_bg/mid.png` (1920x1080)
  - `assets/level2/boss_bg/near.png` (1920x1080)
  - `assets/level2/boss_bg/contact_sheet.png` (1920x1080)
- Added `tests/assets/test_level2_boss_bg.py`. The contract check is implemented
  as `sizes_and_format` and exposed to unittest as `test_sizes_and_format`.

## Design and render notes

- The builder imports the existing hard-surface pixel helpers from
  `assets/auditions/hardsurface_pixel/build.py` and the shared neon reference
  style; it does not edit either helper or any shared asset list.
- Rendering is Blender `BLENDER_EEVEE_NEXT`, one sample, transparent film,
  orthographic side camera, using the hard-surface audition's 0.25 pixel scale
  and nearest-neighbour upscale to crisp 4x pixel blocks.
- All geometry is procedural boxes, prisms and low-sided cylinders. No network,
  addons, external textures, or image textures are used.
- The horizontal period is 24 world units. Geometry is duplicated at `-24`, `0`
  and `+24`, and the final edge column is copied in post so the PNG edges tile
  exactly (`edge_diff = 0.0` for all three layers in the local checks).
- The far layer is a dark armoured dreadnought-dock/hangar wall: segmented
  armour bays, recessed dock doors, upper crane rails, orange warning-stripe
  accents, and small red alarm lenses.
- The mid layer is closer industrial architecture: three large split bulkhead
  doors, gantries, catwalk fragments, lattice columns, hazard stripes and lamps.
- The near layer is confined to the top and bottom foreground: pressure pipes,
  clamps, blocky columns, diagonal struts and stair-stepped cable bundles. The
  central 60% playfield measured 100% transparent.
- The central bullet lane is clamped in post to keep the backdrop dark enough
  for bullet readability.
- Contact sheet layout follows the other boss backdrop sheets: far, mid, near,
  and a composite over a dark backing, with transparent gutters.
- Build command used:
  `blender -b --factory-startup -noaudio -P assets/level2/boss_bg/build.py`
- Render wall-clock time was 265.96 s total. Scene construction dominated the
  runtime; the actual Eevee sample renders were about 17.76 s (far), 2.20 s
  (mid), and 2.84 s (near).

## Measured PNG facts seen locally

| PNG | clear fraction | opaque fraction | edge diff | subject centre |
|---|---:|---:|---:|---|
| far | 0.493 | 0.507 | 0.0 | (0.499, 0.487) |
| mid | 0.655 | 0.345 | 0.0 | (0.499, 0.500) |
| near | 0.848 | 0.152 | 0.0 | (0.499, 0.498) |
| contact_sheet | 0.102 | 0.898 | 0.0 | (0.500, 0.500) |

All four PNGs are 1920x1080, 8-bit RGBA, non-interlaced. The top scanline of
each parallax layer is transparent.

## Test results

- `timeout 1500 python3 -m unittest tests.assets.test_level2_boss_bg -v`
  - Ran 1 test, 1 passed, 0 failed (`OK`).
- `timeout 900 tools/run_tests.sh`
  - Scripts: 287
  - Tests: 1145
  - Passing tests: 1142
  - Risky/pending: 3 (all Neon Storm RenderingDevice-unavailable pendings)
  - Asserts: 49073
  - Exit code: 0

## Left / assumptions

- Nothing is left for this ticket.
- `data/levels/level_2.tres` and `data/art/hardsurface_pixel.tres` were not
  edited, per the ticket; MR.INDIA owns the `LevelDef.boss_backgrounds` wiring.
- Godot's import pass generated `.import` and `.uid` side-effect files while the
  suite ran. Those generated artefacts were removed afterwards; no Godot
  `.import` files are part of this ticket's changes.
- The exact-name unittest contract is represented by `sizes_and_format`, with
  `test_sizes_and_format` aliasing it so Python unittest discovery executes it.
