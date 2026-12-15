# EVO-ART-1 progress: rear-view neon protagonist

## Done

- Added `assets/rearview/ship/build.py`, a deterministic Blender 4.5 builder for
  the same neon synthwave protagonist from a rear camera. It imports the shared
  level 1 neon palette helper and keeps the camera, pose angles, silhouette
  stations, wing planforms and render settings in data blocks near the top.
- Rendered all assigned PNGs:
  - `ship_rear.png`
  - `ship_bank_left.png`
  - `ship_bank_right.png`
  - `ship_pitch_up.png`
  - `ship_pitch_down.png`
  - `ship_thruster_glow.png`
  - `contact_sheet.png`
- Added `assets/rearview/ship/NOTES.md` with camera, lighting, palette and
  re-render instructions.
- Added `tests/assets/test_rearview_ship.py` with exactly the two named
  acceptance tests. The test renders into a temporary directory by default and
  honours `REARVIEW_SKIP_RENDER=1` for committed-PNG validation without Blender.

## Test results seen

Required command, final code and assets:

```text
$ timeout 900 python3 -m unittest tests.assets.test_rearview_ship -v
test_all_poses_exist_with_same_size_and_alpha ... ok
test_bank_poses_mirror_and_differ_from_neutral ... ok

Ran 2 tests in 51.055s
OK
```

Committed-PNG no-Blender path:

```text
$ REARVIEW_SKIP_RENDER=1 timeout 900 python3 -m unittest tests.assets.test_rearview_ship -v
test_all_poses_exist_with_same_size_and_alpha ... ok
test_bank_poses_mirror_and_differ_from_neutral ... ok

Ran 2 tests in 1.653s
OK
```

Additional measurement from the final committed bank pair: horizontally
flipping `ship_bank_left.png` and comparing it with `ship_bank_right.png` gave a
mean absolute RGBA difference of about 1.45 per channel, while each bank pose
differed from neutral by about 24.1. The pair is therefore visually mirrored
but the roll is unmistakable.

## Assumptions and observations

- The flat side-view sprite's large upper/lower wing silhouette was interpreted
  as thin vertical fin/wing planes, while lateral rear-swept wings were added to
  make the craft readable from behind. The longitudinal stations still use the
  side sprite's dart-like nose/tail proportions, and the fin peaks retain its
  tall upper/lower silhouette.
- The slight top-down rear camera intentionally makes the pitch-down pose read
  flatter than the pitch-up pose; the two poses are opposite 15 degree rotations
  of the same model.
- `ship_thruster_glow.png` is a standalone additive-style radial sprite rather
  than baked exhaust bloom on the ship poses, so the gameplay mode can composite
  it at the two nozzle positions.
- Blender 4.5 prints a harmless `RNA_float_set: NodeSocket.default_value not
  found.` warning when its compositor glare node is used in this environment.
  The renders still complete with exit code 0 and the tests pass.

## Left

- Nothing for this art ticket. Gameplay wiring for a rear-camera mode belongs to
  a separate gameplay ticket.
