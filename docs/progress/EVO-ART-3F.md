# EVO-ART-3F progress: rearview Neon Reef maintenance tunnel

## Done

- Added `assets/rearview/neon_reef_tunnel/build.py`, a deterministic Blender 4.5
  headless procedural build with no external art, textures, fonts, network input
  or randomness.
- Kept the main Neon Reef rearview camera language: the ring billboards use the
  same 8.35-unit orthographic width, and the vista uses the same 52 mm camera at
  Y=-9.5. The palette comes from `assets/level1/_shared/neon_style.py` with only
  darker local dim/panel entries.
- Rendered all required PNGs:
  - `maint_ring_a.png` and `maint_ring_b.png`, 1024x1024 RGBA narrow industrial
    pressure/bulkhead rings with pipes, grates, service plates, valve/flange detail
    and warning chevrons;
  - `maint_far.png`, 1024x1024 opaque RGBA vista down the tighter service tunnel;
  - `maint_hazard_vent.png`, 512x512 RGBA tall steam-burst hazard;
  - `maint_hazard_laser_grid.png`, 512x512 RGBA crossing lattice hazard;
  - `contact_sheet.png`, 1600x900 comparison sheet with the main tunnel beside the
    maintenance tunnel and both hazards.
- Added `assets/rearview/neon_reef_tunnel/NOTES.md` with camera, palette, scale,
  tuning and re-render instructions.
- Added `tests/assets/test_rearview_neon_reef_tunnel.py`, stdlib-only, with the
  exact required test names:
  - `test_maintenance_tunnel_art_exists_with_size_and_alpha`
  - `test_tunnel_hazards_read_by_shape`
- The test validates dimensions, RGBA format, the 1.5 MB per-PNG cap, transparent
  corners/centres where required, tighter transparent centre runs than the main
  tunnel rings, lower measured brightness than the main tunnel art, opaque vista
  and contact sheet, distinct vent/laser silhouette aspects, and the laser grid's
  separated horizontal/vertical beam bands.

## Test results observed

Exact required command, full Blender rebuild into a temporary directory:

```sh
timeout 900 python3 -m unittest tests.assets.test_rearview_neon_reef_tunnel -v
```

Result: both tests passed, `OK`, 2 tests in 36.785 seconds.

Committed-file/no-Blender mode:

```sh
timeout 900 env REARVIEW_SKIP_RENDER=1 python3 -m unittest tests.assets.test_rearview_neon_reef_tunnel -v
```

Result: both tests passed, `OK`, 2 tests in 6.741 seconds.

Representative measured values from the final committed PNGs:

- centre transparency run: maintenance ring A 457 px vs main ring A 676 px;
  maintenance ring B 410 px vs main ring B 671 px;
- alpha-weighted mean luminance: maintenance ring A 13.178 vs main ring A 16.086;
  maintenance ring B 7.813 vs main ring B 11.581;
- far vista luminance: maintenance 40.292 vs main tunnel 142.771;
- laser-grid shape test found five horizontal and five vertical projection bands;
- largest PNG is `contact_sheet.png` at about 1.32 MB, below the 1.5 MB cap.

## Left / blockers

Nothing left. No blockers. The GUT suite was not run, per the ticket instruction;
only the named Python unittest was run.

## Assumptions

- The ticket's "1024x1024 RGBA" requirement applies to `maint_ring_a`,
  `maint_ring_b` and `maint_far`; the two hazard sprites are 512x512 as stated.
- `contact_sheet.png` may be 1600x900, matching the neighbouring rearview art
  sheets, because no contact-sheet dimensions were specified.
- Reading the already-committed main Neon Reef PNGs for the required comparison
  contact sheet and relative brightness/tightness checks is appropriate; no files
  outside the assigned lease were modified.
- The angular/scalloped steam treatment is intentional neon-synthwave stylisation:
  the vent reads first as a tall plume rising from a grate, while the laser hazard
  reads first as a rectangular crossing-beam lattice.
