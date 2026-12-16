# BB-rail-review — independent source review

Reviewed the working-tree changes against `a1e40ed4`, under the
`BB-rail-weapons` contract. Scope: `campaign_flight.gd`, `depth_projector.gd`,
`rear_view_mode.gd`, `rear_view_presenter.gd`, the new actor rules/view and
scenery, `combat.json`, and the campaign/scenery tests. Read the relevant
callers, collision helpers, transition and snapshot code for context.

This was a source-only independent review. No implementation or tests were
edited, no engine/test runs were performed, and no commits or PR-state changes
were made. `rail_weapon*` and `rail_arsenal_view.gd` are outside this review
while the parent integrates them. PR #573 remains draft.

## Findings

### R1 — P2: obstacle depth does not match its visible extrusion

**Location:** `src/rearview/rail_actor_view.gd:77-84`;
`src/rearview/rail_actor_rules.gd:9-14,19-23`.

The renderer places the front face at `at.z` and the rear face at
`at.z + 0.95`, ignoring the supplied `half.z`. Collision instead centers the
gate's 0.50-deep slab and the pylon's 0.56-deep slab on `at.z` (with the
collision helper's extra depth tolerance for pylons).

For a gate at `(0, 0, 3.2)`, its visible solid side extends through the player's
`z = 4` plane to `4.15`. Moving the ship to `(0.9, 0, 4)` puts it in that
visible side, but `contact()` returns false because `0.8 > 0.32 + 0.25`.
The gate is still live: obstacle pass-culling only occurs below `z = 2.92`.
This is reachable by moving out of the opening after the collision slab has
passed. Conversely, the front collision begins before the rendered front.

**Requested correction:** derive front/rear planes and collision bounds from
the same depth extent and center convention. Check movement into a frame's
side after its front has passed, as well as the initial approach. The new
shape test only checks zero depth separation and a far-away miss; it does not
cover the rendered extrusion.

### R2 — P2: gate outer corners damage a ship that clears the frame

**Location:** `src/rearview/rail_actor_rules.gd:24-28`.

The outer test expands both rectangle axes independently by `ship_radius`.
That treats the ship as a square at the outer corners, while the player is a
sphere and pylons use a closest-point circle/rectangle test.

Concrete authored case: the second conduit gate is centered at
`(0, -0.23, 4)`. A ship at `(1.43, 1.15, 4)` is within `PLAYER_LIMITS` and
passes both outer comparisons (`1.43` and `1.38` are below `1.44`), so the
function damages it. Its distance to the nearest frame corner is
`sqrt(0.31² + 0.26²) ≈ 0.405`, exceeding the ship radius `0.32`; it clears the
visible frame. This produces an invisible collision outside the gate corner.

**Requested correction:** test the sphere against the four solid frame bars,
or otherwise use a closest-point outer-bound test while retaining the hollow
opening. Cover diagonal outer-corner misses and genuine corner contacts;
the current test covers only the opening center and an axial frame hit.

### R3 — P2: the campaign autopilot can no longer parry any encounter

**Location:** `src/rearview/campaign_flight.gd:77-81`;
caller: `src/rearview/campaign_tunnel.gd:91-105`.

The new parry requires a rising edge, but the campaign autopilot sets
`intent.parry = true` on every tick, including entry. Its first press arms a
15-active-tick window and leaves `_parry_down` true for the entire flight.
That window expires before the first hostile shot is fired; every later
reflectable shot and the authored reflection opportunity therefore arrives
with no armed parry. Previously the held intent was accepted during that
opportunity.

**Requested correction:** make the campaign bot issue timed press/release
intents for incoming reflectable shots. Preserve the intended human
edge-trigger behavior. The campaign test pilot supplies no parry input, and
neither new test exercises this caller interaction. If the caller is outside
the parent's owned files, record the required ownership extension before
changing it.

## Camera/weapon integration follow-up

**P2 if retained in the integrated path:**
`src/rearview/campaign_flight.gd:265-266`, together with
`src/rearview/rear_view_mode.gd:94-99` and
`src/rearview/depth_projector.gd:46-59`.

The projector's new translation and its inverse agree, and scenery uses the
same camera offset. However, the currently present legacy `_fire()` scales
the reticle's world position about `(0, 0, 0)`. Once the camera is elevated,
that is not the ray through the displayed reticle. At depth `z`, the correct
reticle sightline has vertical coordinate
`camera_y + (reticle_y - camera_y) * z / RETICLE_DEPTH`; the old calculation
omits `camera_y * (1 - z / RETICLE_DEPTH)`.

For example, with neutral aim and the campaign camera, a radius-0.42 target
at `(0, 0.78, 5)` satisfies the new reticle's green-target check (about 83 px
from the reticle versus about 87 px allowed), but the legacy firing test
misses it (`0.78 > 0.42 + 0.15`). This is an integration checkpoint rather
than a verdict on the excluded replacement weapon code: confirm that the
replacement derives targeting from the elevated projector, then verify
reticle, muzzle path and hits at multiple depths. The new unit-style campaign
tests construct a mode without `begin()`, so those cases do not enable the
campaign camera offset.

## Other reviewed areas

- Gate front-face hole bounds and collision use the same `gate_opening`;
  the center remains passable. The findings above concern the outer corners
  and depth, not a filled center.
- Guardian target HP currently starts at 60 in `combat.json`, matching the
  displayed initial value. `damage_target()` rejects armored poses, updates
  guardian HP, removes a dead target, and prevents repeat rewards. Killing a
  winding-up attacker prevents its later shot through the live-slot check.
  Guardian killability with actual builds awaits weapon integration.
- Actor lookup entries are removed on explicit despawn and RailSpace culling.
  Effects are bounded and age out. The scenery releases its temporary view
  reference after drawing. Campaign return/abort queues the owning overlay
  for deletion and restores camera/HUD ownership; no new teardown defect was
  identified in this scope.
- Scenery's bay clipping, route-material selection and projection are
  internally consistent on source inspection. Actual rendering, transition
  appearance and frame cost remain unverified by this review.

## Handoff

Address R1–R3, recheck camera/weapon alignment after integration, and have the
parent run the contract checks and visual verification. This note reports
findings, not test results or release approval.
