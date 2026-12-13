# TYP-10 — Typing approach paths

## Done
- `src/typing/approach/typing_approach.gd` — `TypingApproach` (RefCounted):
  `setup`, `position_at`, `distance_left`, `arrived`, `travel_time`, shared
  `_advance`, `waypoints`, seeded two-way pick and the `create` factory for
  `lanes` / `lattice` / `veins` / `panels` / `hex`.
- Five subclasses, one file each:
  - `ApproachLanes` — projects the spawn onto the nearest of eight 45-degree
    spokes through the target, then flies straight; exact analytic `travel_time`.
  - `ApproachLattice` — Manhattan staircase with `LEG = 90`, alternating axes,
    seed picks the first axis.
  - `ApproachVeins` — quadratic Bezier with a `0.25 * length` perpendicular
    bulge, seed picks the side; arc progress follows the `SURGE = 0.5`,
    `PERIOD = 1.2` heartbeat and maps through a 64-sample arc table.
  - `ApproachPanels` — `HOP = 0.8` s hops (60% smoothstep move, 40% rest) with a
    `sin(pi * phase) * 22` px arc during the moving part only.
  - `ApproachHex` — pointy-top hex grid (`HEX = 48`), target at a cell centre,
    spawn snapped to a centre, `HOP = 0.7` s hops (70% move), each hop landing
    exactly on a cell centre.
- `tests/typing/test_typing_approach.gd` with exactly the ten named tests.
- Progress note is this file. No existing test was edited.

## Test results seen
- `timeout 600 tools/run_tests.sh -gselect=test_typing_approach.gd`:
  **10/10 tests passing, 6094 asserts**.
- `timeout 900 tools/run_tests.sh`: **874 tests, 873 passing, 1 pending
  (Risky/Pending) and no failures**. The pending test is the pre-existing
  `tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu`
  ("RenderingDevice is not available" in this headless sandbox), not a TYP-10
  test. 34863 asserts.

## Assumptions / notes
- `spawn` and `target` are public fields on `TypingApproach` so the tests can
  assert where a path actually starts. Lanes store the projected spawn and hex
  stores the snapped cell centre, matching the spec (raw input keeps the path
  geometry honest).
- `travel_time` steps `position_at` at 1/60 s for the non-linear paths; lanes
  overrides it with the exact `(distance - ARRIVE_RADIUS) / speed` answer so the
  speed-multiplier test is precise. All answers clamp at 120 s.
- Panels finish on the ship instead of taking a short final hop once the
  remaining settled distance is inside `ARRIVE_RADIUS`; this keeps
  `distance_left` monotonic (an offset arc on a tiny final hop would otherwise
  momentarily increase Euclidean distance). Hop geometry for normal hops is
  unchanged.
- Seeds come from `SeededRng.derive` and `randi_range(0, 1)` (no global
  randomness, no `Time`/`OS`).
- Hex rounding uses cube coordinates; neighbours are chosen by the smallest
  Euclidean distance from the candidate cell centre to the target, which is
  monotonic per hop.
