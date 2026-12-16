# EVO-CAM-2 progress

## Done

- Added a versioned, deep-copied rear-section snapshot with all requested run-state
  groups, validation, `to_dict()`, deliberate score/health result updates, and a
  quiet exactly-once `take_result()` latch.
- Added the fixed-step rear transition: IDLE / ENTER / ACTIVE / EXIT / DONE,
  eased camera blend, bank/pitch pose names, one authority transfer at each
  boundary, transition and post-transition invulnerability, and shortened
  reduced-motion crossfades.
- Added the standalone `RearViewMode` scene. It uses `RailSpace`,
  `DepthProjector`, and `RailCollision`; accepts x/y intent; exposes a projected
  reticle; advances forward travel and seeded placeholder entities at 60 Hz;
  changes only score and health in the returned snapshot; and returns its result
  once. It has no `GameWorld`, `RunController`, weapon-system, autoload, wall-clock,
  or global-RNG access.
- Added the headless-no-op `RearViewPresenter`. The A path draws the far vista,
  six projected tunnel rings, placeholder entities, ship poses, and reticle.
  Supported non-headless renderers can instead compose `tunnel_segment.glb` in a
  SubViewport; unavailable renderers/assets use the same projected 2D fallback.
- Added a self-contained looping dev scene with a sample snapshot and keyboard
  flight controls. Run it from the repository root with:

  ```sh
  godot --path . res://src/rearview/rear_view_dev.tscn
  ```

## Test results seen

| Command | Result |
|---|---|
| `timeout 600 tools/run_tests.sh -gselect=test_run_snapshot.gd` | Both new tests passed, 2/2; the same selection also ran the existing core snapshot tests, 4/4 passed. 53 asserts total. |
| `timeout 600 tools/run_tests.sh -gselect=test_rear_transition.gd` | 1 script, 3/3 tests passed, 40 asserts. |
| `timeout 600 tools/run_tests.sh -gselect=test_rear_view_mode.gd` | 1 script, 2/2 tests passed, 3129 asserts. |
| `timeout 2400 tools/run_tests.sh` | 542 scripts, 2287 tests, 2283 passing, 4 known pending/risky, 120274 asserts, JUnit `failures="0"`, 746.568s. |

The full run explicitly passed all five rear-view scripts, including every new
acceptance test. Its four pending entries were the three established
RenderingDevice-unavailable checks and the intentional stage-3 chronological
data pending check. It also retained the existing shutdown diagnostics about
111 ObjectDB instances and 10 resources; no rear-view script errors or failing
assertions occurred.

One iteration found that the original lateral lane limits could project the
reticle outside the viewport; the limits were tightened to the visible flight
region before the final passing runs. The seven requested test methods exist
with exactly their ticket names. The mode
checks compare complete simulation dictionaries and RNG states at fixed ticks,
verify the headless presenter is disabled, reject a non-fixed step without state
changes, run a complete 30-second section plus transitions, and compare every
returned field except score and health.

## Existing-test blocker and resolution

The ticket requires `class_name RunSnapshot`, but
`src/core/run_snapshot.gd` already registers that exact global class for run
persistence, and `tests/core/test_run_snapshot.gd` depends on its static API.
Godot 4.8 cannot load two scripts with the same global name: depending on the
class-cache choice it reported missing legacy methods or
`Class "RunSnapshot" hides a global script class` when the new script was
preloaded. Inheritance and delegation were also tried and could not avoid the
duplicate-global parser error.

No existing source or test was edited. The new snapshot therefore remains a
`RefCounted` script without a duplicate `class_name`; every new consumer uses
`preload("res://src/rearview/run_snapshot.gd")`. This keeps the new contract and
all existing tests working, but the ticket's literal global-class naming
requirement is unresolved. A coordinator WIRE ticket must reconcile that name
with the owner of the existing core snapshot before registering a global class.

## Assumptions

- Snapshot schema 1 uses `weapon_slots`, `fusion`, `health`, `score`,
  `inventory`, `persistent_modifiers`, `run_seed`, `cooldowns`, and
  `music_position`; additional identity/nested fields are preserved verbatim.
- Dictionary scores update `total` and `unbanked_mode_score`; numeric scores are
  also supported. Placeholder damage updates only `health.current` and never
  spends lives, inventory, cooldowns, fusion, or weapon state.
- Duration input is clamped to 30-60 seconds. The duration measures active rail
  play and excludes ENTER/EXIT camera time.
- Intent y is positive up, matching `RailSpace`. The dev scene converts keyboard
  up/down to that convention. The reticle stays on the ship's forward ray.
- The supplied seed belongs only to the mode-local placeholder RNG. Its state is
  deliberately not written back because this ticket permits only score and
  health to differ on return.
- Reduced motion is an explicit mode/transition property; no global settings are
  read during simulation.

## Left for later tickets

- The coordinator WIRE ticket owns real snapshot construction/application,
  control-authority hookup, accessibility-option plumbing, level triggering, and
  resolution of the snapshot global-name conflict described above.
- Camera3D parity captures, Forward+/Compatibility visual comparisons, and the
  performance measurements listed in `REARVIEW_SPIKE.md` remain validation work;
  no performance claim is made here.
