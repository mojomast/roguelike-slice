# EVO-BR-2A — Route runtime and branch-aware autoplay

## Done
- Added `RouteRuntime`, a standalone `RefCounted` driven by global track distance
  and player y. It converts the branch's entry-local signage and trigger distances
  through `LevelTrackDef.start_of()`, previews equal-height vertical lanes without
  locking before the trigger, and locks the trigger lane exactly once.
- The lock is available through both `option_locked` and the one-shot
  `consume_option_lock()` poll. `step()` returns signage, preview/locked choice,
  extra layers, resolved enemy waves, and resolved rejoin segment for the later
  integration owner.
- Added checkpoint round-tripping for distance, signage, lane preview, locked
  option, sector, pending poll event, lock count, and fallback seed. Restoring a
  locked checkpoint does not emit another lock. History entries contain exactly
  `branch_id`, `option_id`, `sector`, and `checkpoint_id`.
- Added `RouteAutoplay` with `default`, `aggressive`, and `defensive` policies.
  Aggressive prefers elite-marked options, then options with rewards; defensive
  minimizes the number of hazard tags; ties retain authored option order. The
  returned y is the selected option's lane centre.
- Added `tests/stage/test_route_runtime.gd` with the three required test names.
  All three drive real `TrackRuntime` instances over the level 1 track and the
  authored Neon Reef fork.

## Test results
- `timeout 600 tools/run_tests.sh -gselect=test_route_runtime.gd`: 1 script,
  3/3 tests passing, 52 asserts, 0 failures.
- `timeout 2400 tools/run_tests.sh`: 542 scripts, 2289 tests, 2285 passing,
  4 pending/risky, 117387 asserts, 0 failures. The pending tests are the three
  RenderingDevice-unavailable GPU tests and the existing stage 3 chronological
  hygiene skip.

## Left
- No GameWorld, RunController, autopilot, streaming, checkpoint-store, UI, or run
  history wiring, by ticket design. The coordinator's later BR-WIRE ticket owns
  composition and persistence integration.

## Assumptions
- `track_distance_px` is the camera-left global terrain distance exposed by
  `TrackRuntime.distance`; branch distances remain local to the entry segment.
- Lanes evenly divide the logical viewport from y=0 inclusive to y=720 exclusive.
  Out-of-range or non-finite y has no clear lane and uses the seeded `SeededRng`
  fallback. Valid lane selection consumes no randomness.
- Signage remains visible at and after its lead distance, including after lock.
- Aggressive/defensive policy ties are resolved by authored option order so no RNG
  is needed. Hazard counts support `+`, comma, pipe, and semicolon separators;
  empty, `none`, `clear`, and `safe` tags count as no hazard.
- `sector` defaults to zero and can be supplied as the optional fourth constructor
  argument or assigned before checkpoint/history generation.
