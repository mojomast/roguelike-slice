# Rearview Neon Reef maintenance tunnel art

Program H/G art for the maintenance-tunnel branch of the first rear-camera Neon
Reef route choice. Everything in this folder is original procedural art generated
by `build.py`; there are no external textures, fonts, models or network inputs.
The palette is inherited unchanged from `assets/level1/_shared/neon_style.py`,
with only darker dimmed/panel entries added locally, so the branch stays inside
Shotty Pew Pew 2's neon synthwave look.

## Files

- `maint_ring_a.png`: 1024x1024 RGBA circular pressure ring. A thick dark
  annulus carries pipe arcs, radial grate teeth, flange blocks and orange warning
  chevrons. The flight centre is transparent.
- `maint_ring_b.png`: 1024x1024 RGBA octagonal bulkhead ring. It uses panel
  seams, pipe runs, grate slats, service plates, a small valve wheel and warning
  chevrons. The flight centre is transparent.
- `maint_far.png`: 1024x1024 opaque vanishing-point vista down the narrow service
  tunnel. Repeating bulkheads, long pipe runs, clamp rails and cross-grates make
  it read more confined than the open reef tunnel.
- `maint_hazard_vent.png`: 512x512 RGBA steam-vent hazard. Its silhouette is a
  tall erupting plume rising from a grated floor vent, so the hazard reads by
  shape before colour.
- `maint_hazard_laser_grid.png`: 512x512 RGBA crossing-beam hazard. Its
  silhouette is a rectangular emitter frame with three vertical and three
  horizontal beams crossing in a lattice, distinct from the organic vent plume.
- `contact_sheet.png`: 1600x900 comparison sheet. The main Neon Reef tunnel is
  on the left; the maintenance tunnel, its two rings and the two hazards are on
  the right.

## Camera and scale

The billboard camera intentionally matches the main rearview tunnel:
orthographic width 8.35 Blender units, positioned on negative Y and aimed at the
ring centre. The vista camera also matches the main tunnel: a 52 mm perspective
camera at Y=-9.5 looking down the positive-Y tunnel. Keeping those cameras fixed
makes the art-direction difference come from the tunnel itself rather than a
framing trick.

The maintenance ring outer radius is 3.42 units, but the open inner radius is
only 1.92 units (versus the main tunnel's much wider open centre). Ring repeats
in the vista are closer together at 3.2 units. The rendered geometry uses more
dark panel mass, dimmer cyan/magenta/violet emission, dense grates and pipe
bundles; this is what makes the branch read tighter and darker in both silhouette
and measured brightness.

The hazard sprites use the same orthographic billboard width as the main tunnel
obstacles: 5.3 units. They are dressing billboards rather than physically matched
tunnel geometry, so gameplay may scale them to fit the narrow-corridor lane while
preserving transparency.

## Re-render

From the repository root:

```sh
blender -b --factory-startup -noaudio -P assets/rearview/neon_reef_tunnel/build.py
```

Set `REARVIEW_OUT` to redirect all generated files to another folder. The script
uses fixed procedural constants, Eevee at four samples and deterministic numpy
compositing. No random numbers, network access or external art are used.

Run the acceptance test from the repository root:

```sh
timeout 900 python3 -m unittest tests.assets.test_rearview_neon_reef_tunnel -v
```

The test normally rebuilds into a temporary directory. To check the committed
files without re-rendering or requiring Blender, use `REARVIEW_SKIP_RENDER=1`.

## Tuning

Camera, radii, ring spacing, clear-centre fraction, sample count, glow and sheet
size are grouped in the `STYLE["maintenance"]` block near the top of `build.py`.
Geometry-specific dimensions remain grouped inside their builder functions.
Keep future edits data-driven and do not fork the shared neon palette.
