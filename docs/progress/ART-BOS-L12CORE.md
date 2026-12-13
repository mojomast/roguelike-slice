# ART-BOS-L12CORE progress note

## Done

- Added `assets/level2/build_boss_cores_ore.py`, a procedural Blender build for
  the four boss weak-point core pulse strips.
- Rendered these 318x53 RGBA PNG strips, each six centred 53x53 frames, into
  `assets/level1/extras/`:
  - `boss_gatekeeper_core.png` — cyan vertical keyhole iris with magenta gate
    clamps; the shutters and iris widen at the pulse peak.
  - `boss_dreadnought_core.png` — amber-orange circular reactor in red/steel
    armour with rivets and a rotating pressure fan.
  - `boss_seraph_engine_core.png` — blue-white celestial pupil and radiant star
    inside twin gold seraph halo rings.
  - `boss_hive_mother_core.png` — chartreuse organic egg-cell with orbiting
    embryo nuclei inside a magenta brood membrane.
- Wrote `assets/level2/boss_cores_ore_contact.png` (1248x1120), with all six
  frames at 1x and 3x composited over crops of the matching boss sprite.
- Added `tests/assets/test_boss_cores_ore.py` with the owned acceptance test
  `test_sizes_and_format` covering exact dimensions, RGBA/8-bit format,
  transparent background and corners, non-empty centred subjects, bright core
  pixels, frame-to-frame differences, and brightening toward pulse frame 3.

## Render notes

- Blender 4.5 headless, `--factory-startup`, no network, addons or external
  textures.
- Workbench renderer with flat material colour, transparent film, low render
  anti-aliasing (`5`) and an orthographic side camera. The emission-node
  materials remain in the generated scene data, but Workbench uses their
  `diffuse_color` so the tiny sprites stay crisp and deterministic.
- Geometry is procedural: extruded XZ plates, torus rings, flattened UV spheres
  and radial bolts. Nothing is hand-painted or image-textured.
- Each strip is built as six adjacent pulse cells and rendered once at 318x53;
  this keeps the frame boundaries exact while avoiding repeated fixed render
  setup cost.
- The pulse phase is `0.5 - 0.5 * cos(2*pi*frame/6)`, so frame 0 is the trough,
  frame 3 the peak, and the loop wraps smoothly.
- Contact crop centres were measured from the first pose of each boss strip:
  Gatekeeper (210,128), Dreadnought (267,136), Seraph Engine (198,144), Hive
  Mother (166,112).
- Fixed script seed/area constants are present; no random sampling is used, so
  output is deterministic.

## Test results

- `timeout 1500 python3 -m unittest tests.assets.test_boss_cores_ore -v`
  - PASS, 1 test run, 0 failures, 0 errors.
- `timeout 900 tools/run_tests.sh`
  - PASS, exit code 0.
  - GUT totals: 287 scripts, 1145 tests, 1142 passing, 3 pending/risky,
    49073 assertions, 391.257 s.
  - The 3 pending tests are the existing `tests/gpu_fx/test_neon_storm.gd`
    RenderingDevice-dependent checks; there were no failures or errors.
- Determinism spot check: the Blender build was run twice in a row and the
  SHA-256 hashes of all five output PNGs were unchanged.

## Left / assumptions

- Wiring the new keys into data files is intentionally not done; the ticket says
  wiring belongs to a separate ticket.
- The missing `assets/level1/extras/boss_core_warden_core.png` reference in the
  ticket was treated as referring to the established 318x53 six-frame core-strip
  format already used by the other boss core files.
