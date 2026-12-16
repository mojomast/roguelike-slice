# EVO-ART-3C progress note

## Done

- Created `assets/rearview/neon_reef_branch/build.py`, a deterministic Blender
  4.5 build for original Neon Reef branch scenery. It uses the shared level 1
  neon palette, the same rear-view orthographic/perspective camera conventions
  as `assets/rearview/neon_reef/build.py`, fixed procedural geometry only, and
  no random numbers, external art, fonts, models or network input.
- Rendered all leased 1024x1024 RGBA scenery PNGs:
  - `conduit_ring_a.png`: twelve-sided electrical conduit coil with bus rails,
    cable bundles, clamps and white jump arcs around a transparent flight lane.
  - `conduit_ring_b.png`: wide hexagonal busbar gate with vertical conductor
    rails, side chevrons and arcing cable cascades around a transparent lane.
  - `conduit_far.png`: opaque perspective vista down the dense angular storm
    conduit, with receding rings, cable trunks and jump arcs.
  - `upper_sky_far.png`: opaque open neon-sky vista with a violet atmospheric
    gradient, banded sun, sparse buoys, cloud strata and open flight lanes.
  - `upper_cloud_layer.png`: sparse transparent parallax cloud layer with
    overlapping neon cloud lobes, wind streaks and ion sparks.
  - `fork_gate.png`: solid split gate with clearly different transparent left
    (angular storm conduit) and right (round atmospheric) openings.
- Rendered `contact_sheet.png` at 1600x900. It places the committed main Neon
  Reef tunnel beside the storm-conduit route, upper-atmospheric route,
  billboards, clouds and fork.
- Wrote `assets/rearview/neon_reef_branch/NOTES.md` with output descriptions,
  camera/scale conventions, palette notes, tuning locations and the exact
  re-render command.
- Wrote `tests/assets/test_rearview_neon_reef_branch.py` with exactly the two
  ticket-named test methods. The test uses only the Python standard library
  plus the existing stdlib PNG decoder in `tests/assets/audition_check.py`.

## Test results seen

From the repository root:

```sh
timeout 900 python3 -m unittest tests.assets.test_rearview_neon_reef_branch -v
```

Result: **OK, 2/2 tests passed in 34.999 s**. This mode re-rendered the whole
set with Blender into a temporary directory and validated that output.

Also checked the committed PNGs without Blender using:

```sh
REARVIEW_SKIP_RENDER=1 timeout 900 python3 -m unittest tests.assets.test_rearview_neon_reef_branch -v
```

Result: **OK, 2/2 tests passed in 8.078 s**.

The second test compares hue-independent alpha silhouette signatures and
luminance read. Observed silhouette IoU values during tuning were about 0.686
for storm-conduit billboards versus main-tunnel billboards, 0.214 for upper
clouds versus main tunnel and 0.273 for upper clouds versus storm conduit, all
below the test ceilings. The opaque vista luminance check also passes: the
upper sky is much darker and more open than the dense main/storm tunnels, while
the post-processed storm vista is darker than the main tunnel despite its hot
arcs.

## Left

- No gameplay wiring is in this ticket. Use of these files by the rear-camera
  route-choice sequence remains for the Program G/H integration tickets.
- A human art-direction review of `contact_sheet.png` is still desirable; the
  automated checks cover size, alpha, silhouette separation and brightness
  separation, not taste.

## Assumptions

- `contact_sheet.png` is a review/comparison image rather than route scenery,
  so it follows the main Neon Reef sheet convention at 1600x900; the six
  scenery deliverables are exactly 1024x1024.
- `data/routes/` was not present in this checkout, so route identity was taken
  from the ticket text and the Program G/H notes in `docs/evolution/`.
- The contact sheet may read the committed main Neon Reef PNGs for comparison,
  but the build never modifies anything outside
  `assets/rearview/neon_reef_branch/`.
- The transparent openings in `fork_gate.png` are intended as flight-lane art
  holes, matching the transparent-centre convention of the main tunnel rings.
