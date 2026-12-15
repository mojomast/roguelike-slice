# EVO-CAM-1 progress

## Done

- Added `docs/evolution/REARVIEW_SPIKE.md`, comparing logical 2.5D sprites, a
  full 3D gameplay scene, and a hybrid renderer across all requested criteria.
  The recommendation is C (3D environment with projected gameplay entities),
  with A as the same-simulation low-end/web fallback. The document defines the
  versioned RearViewMode snapshot boundary and its exactly-once return latch.
- Added standalone, headless-safe `RailSpace`, `DepthProjector`, and
  `RailCollision` RefCounted modules. No scene, autoload, project setting,
  input, data, art, or existing-source edits were made.
- `RailSpace` provides fixed-capacity packed entity arrays, deterministic
  swap-removal, fixed 60 Hz steps, caller-supplied absolute time and seeded RNG,
  overflow/duplicate rejection, and snapshots.
- `DepthProjector` provides horizontal-FOV or explicit focal-length projection,
  normalized horizon, positive-Y-up unprojection, near-plane and frustum
  culling, radius-aware visibility, projected radii/rectangles, and stable
  far-to-near sorting with ascending-id ties.
- `RailCollision` provides sphere/sphere, box/box, and sphere/box logical
  queries with configurable depth slabs.
- Added exactly the four named GUT tests and kept the Godot-generated `.uid`
  files for all five new GDScript files.

## Test results

| Command | Result |
|---|---|
| `timeout 600 tools/run_tests.sh -gselect=test_depth_projector.gd` | 1 script, 2/2 tests passed, 41 asserts. |
| `timeout 600 tools/run_tests.sh -gselect=test_rail_collision.gd` | 1 script, 2/2 tests passed, 731 asserts. |
| `timeout 2400 tools/run_tests.sh` | 533 scripts, 2259 passing tests, 4 pending/risky, 116598 asserts, no failures, 1102.83s. |

The full run explicitly reported both projector tests and both collision/simulation
tests as 2/2 passing in their files. The four pending/risky entries were three
RenderingDevice-unavailable checks in `tests/gpu_fx/test_neon_storm.gd` and the
intentional chronological-stage-data pending check in
`tests/stage/test_stage_data_hygiene.gd`.

The full run also reported 6 warnings, 2 deprecated calls, and shutdown warnings
about 111 ObjectDB instances and 10 resources still in use. There were no
rear-view script errors or failing assertions in that run.

One iteration failure occurred in the new collision test: its first version used
`assert_ge`, which GUT 9.7.1 does not provide. Replacing it with `assert_gte`
fixed the parse error; the rerun passed all 731 asserts. No existing test was
edited or weakened.

The import pass generated five unrelated untracked PNG `.import` sidecars under
`docs/progress`. Those generated files were removed. The final lease audit found
only `docs/evolution/`, `docs/progress/EVO-CAM-1.md`, `src/rearview/`, and
`tests/rearview/` additions.

## Left for later tickets

- EVO-CAM-2 owns the playable RearViewMode scene, environment, presenters, and
  transition. This ticket deliberately contains no scene or wiring.
- The coordinator's WIRE ticket owns snapshot construction/application and the
  exactly-once signal connection into the designated run/weapon/combat owners.
- Validate DepthProjector against Camera3D at known points, film Forward+ and
  Compatibility captures, and measure CPU/entity/draw/frame budgets before
  enabling C on web. A remains the fallback if that budget is missed.
- Add snapshot schema serialization only when the WIRE contract fixes the
  authoritative run fields; no live run state is inferred or modified here.

## Assumptions

- Logical x is lateral, logical y is positive up, and logical z is depth ahead
  of the ship. Screen y is positive down.
- FOV means horizontal FOV. An explicit focal length is measured in logical
  screen pixels; horizon is a normalized viewport-height fraction.
- Painter order is far-to-near. Equal depth sorts by ascending integer id, and a
  complete tie retains input order.
- `RailSpace.step` accepts only `FIXED_DT` (within its declared epsilon); the
  caller owns scheduling and supplies absolute time and a seeded RNG.
- Collision is deliberately 2.5D: x/y footprints plus depth extents expanded by
  the configured tolerance, not PhysicsServer3D collision. Touching counts.
- Perspective overlap between different depth planes is not itself a hit;
  same-depth projected overlap is the parity contract covered by the tests.
