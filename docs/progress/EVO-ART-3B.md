# EVO-ART-3B progress note

## Done

- Added `assets/rearview/miniboss/build.py`, a deterministic Blender 4.5
  procedural builder for the original Neon Reef rear-camera miniboss.
- Rendered the three 1024x1024 RGBA poses:
  - `miniboss_idle.png`
  - `miniboss_windup.png`
  - `miniboss_damaged.png`
- Rendered `miniboss_weakpoint.png`, a 256x256 RGBA glowing weak-point overlay.
- Rendered `contact_sheet.png`, showing the guardian frames, weak-point overlay,
  and the rear-view player ship for scale.
- Added `assets/rearview/miniboss/NOTES.md` with the design, palette, camera,
  re-render and test commands.
- Added `tests/assets/test_rearview_miniboss.py` with exactly the two ticketed
  test functions:
  - `test_miniboss_frames_exist_with_size_and_alpha`
  - `test_windup_frame_is_readably_different_from_idle`

## Test results observed

Normal Blender rebuild path:

```text
timeout 900 python3 -m unittest tests.assets.test_rearview_miniboss -v

test_miniboss_frames_exist_with_size_and_alpha ... ok
test_windup_frame_is_readably_different_from_idle ... ok

Ran 2 tests in 25.510s
OK
```

Committed-PNG validation path:

```text
REARVIEW_SKIP_RENDER=1 timeout 900 python3 -m unittest tests.assets.test_rearview_miniboss -v

test_miniboss_frames_exist_with_size_and_alpha ... ok
test_windup_frame_is_readably_different_from_idle ... ok

Ran 2 tests in 3.653s
OK
```

Measured local render metrics used while tuning: windup differs from idle by
about 14.3% of silhouette mask pixels, and its weighted centre luminance is
about 162 versus 93 for idle.

## Left / blockers

- Nothing known. The two named acceptance tests pass both through the Blender
  rebuild path and through `REARVIEW_SKIP_RENDER=1` on the committed PNGs.
- The GUT suite was not run, per the ticket instruction; GitHub CI is expected
  to run the broader suite.

## Assumptions

- The weak-point overlay is intended as an additive/transparent targeting
  reticle rather than a physically opaque sprite, so it has no opaque backing.
- The contact sheet has no text labels, matching the neighbouring rear-view
  contact-sheet style; layout and framing communicate the pose ordering and
  player-ship scale.
- The guardian is original procedural neon synthwave art derived from this
  project's own level 1 and rear-view style, not from any outside game's art.
