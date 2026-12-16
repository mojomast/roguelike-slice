# WI-RAIL contract

Route: Kimi 3.1 Pro. Parent independently reviews. Executor API is pinned in
`docs/integration/weapon_identity/runtime_contract.md`. Reuse that one live
executor and its build/clock/budget; rail supplies only space/input/output.

Own new `src/rearview/rail_archetype_space.gd`,
`tests/rearview/test_archetype_rail.gd` and UIDs, and this note. Own edits to
`src/rearview/{rail_weapons,rail_weapon_motion,rail_weapon_pool,campaign_flight}.gd`
only as specified in runtime_audit.md's WI-RAIL lease. No core/executor/composer
or other rail file edits without an exact followup lease.

Done: Mirror/Solar use actual reflected-shot facts and charge, existing rail
pools, weakpoint-aware damage authority, bounded presentation and correct cause
retirement. Bind/close/swap/return must preserve one clock and slot ownership;
no duplicate compatibility volley, damage or 1.65 swap bonus. Include the
composition contract's one-line active-family summary handoff in rail_weapons.

Named tests are runtime_audit.md lines 463–471: ordered side/rail Solar events,
Mirror pooled counters with attribution, guardian rejection, actual reflection
perfect boundary, single charge consumption, close/transition retirement and
swap/return ownership. Also preserve existing rearview/charge/rack suites.
No engine/import/cache execution, commits/push or subagents. Parent runs tests.
Report proposed changes to shared executor methods through this file, not by
duplicating a mechanic in the adapter. Rendered/runtime acceptance is separate.

## Source implementation handoff — 2026-12-16

Status: **bounded adapter and named regressions written; parent combined-snapshot
Godot/GUT validation pending.** Only the leased rail files, the two new files and
their UIDs, and this note were changed. The composer-owned
`rail_weapon_layer_fx.gd` / `rail_weapon_layers.gd`, core, WeaponSystem and
executor were not edited. No EventBus API was added.

### Implemented

- `RailArchetypeSpace` projects the behaviour's Vector2 context into a bind-fixed
  muzzle/reticle basis, retains stable sorted rail target ids, bounds target and
  reflection rows, and namespaces reflected ids across tunnel re-entry. Mirror
  counters use the existing 256-record bullet pool; Solar requests use the
  existing 128-record effect pool. There is no second executor, behaviour,
  composer, damage world, clock or compatibility volley.
- `RailWeapons` binds the existing `WeaponSystem.archetype_executor` to the rail
  adapter, advances its rack-owned clock once per active fixed tick, forwards
  real rail charge stages/releases and main fire, and drains work after native
  motion/contact. Solar consumes its staged heat/release before the generic
  charge path. Behaviour-caused shots skip Fusion/Weave reports and do not spend
  or grant another 1.65 swap volley.
- Rail pool records now carry optional cause metadata and a once-only retirement
  callback. Expiry, contact removal, transition/pause continuous-output parking,
  close and pool clear release their local reservations. Closing rail clears
  only rail-owned pool causes; suspended horizontal causes are not closed by the
  rail adapter. Bind parks continuous horizontal output before changing spaces;
  Mirror's store and the shared mechanic clock survive.
- `CampaignFlight` now reports the actually despawned reflectable shot with its
  rail position/velocity, class, radius, source, tick and real fixed-tick perfect
  flag. Ages 0–4 are inside the 0.08 s boundary at 60 Hz; age 5 is ordinary.
  The adapter converts that fact to the pinned Vector2 schema and deduplicates
  its lifetime id. `damage_target` tracks effective HP loss rather than overkill.
- Archetype damage goes through `CampaignFlight.damage_target`, including its
  guardian weakpoint rejection, kill and score authority. The adapter returns
  accepted/effective damage and overkill, without a second Fusion/status path.
- The rail `weave_changed` label now uses the required one-line
  `WeaveVolley.summary(weave, side.weave_view.resolved_plan(weave))` handoff.

### Named regressions authored

`tests/rearview/test_archetype_rail.gd` contains all seven contract names:

- `test_rail_and_horizontal_solar_emit_same_ordered_effect_sequence`
- `test_rail_mirror_counters_use_existing_pool_and_damage_attribution`
- `test_guardian_rejects_archetype_damage_outside_weakpoint`
- `test_real_rail_reflection_fact_captures_once_and_marks_perfect_boundary`
- `test_rail_charge_consumes_solar_release_once_without_generic_volley`
- `test_transition_close_cancels_continuous_output_and_releases_secondaries`
  (also checks explicit pause retirement)
- `test_swap_and_return_do_not_duplicate_causes_or_spend_swap_bonus_twice`

The fixtures use the real executor/behaviours, native rail pools and
CampaignFlight authority, plus a real horizontal world for the ordering
comparison. No expected result has been recorded as a runtime pass.

### Proposal for the runtime owner (no shared edit made)

The pinned public surface has only the horizontal, Hitbox-typed
`note_projectile_contact`. Rail therefore currently clones the attributed event,
uses `RailArchetypeSpace.apply_damage`, and calls the executor's existing
`_note_contact(slot, event, result)` so accepted hit/kill callbacks still reach
the original parked slot and its bounded contact drain. Please promote that same
implementation to a small public space-contact entry point, for example
`note_space_contact(cause: Dictionary, target_id: int, contact: Variant)
-> Dictionary`, rather than adding a rail-specific mechanic or making the
adapter invoke behaviour callbacks itself.

For a follow-up hardening lease, consider recording the originating space in
executor cause metadata. Shared-clock expiry while rail is active can currently
retire a suspended horizontal cause through whichever adapter is bound now;
the rail close path deliberately avoids this by retiring only records in its
own pools. This is not resolved by duplicating cause tracking in rail.

### Evidence and parent checks

Source evidence only: scoped `git diff --check` passed. **No Godot engine,
import, cache, GUT or other test execution was performed by this worker.** No
parse pass, test pass, CI result, rendered acceptance, listening approval or
human-play evidence is claimed.

Parent should run the combined snapshot: the seven tests above, existing
archetype/executor/campaign integration tests, rearview/rail, family
composition, charge, rack, reflection, snapshot and sim suites. Return exact
parser/type/assertion failures for correction; independent review and real
campaign/tunnel capture remain required.

## Independent-review coordinate remediation — 2026-12-16

Addressed all three MUSTFIX geometry findings in `WI-RAIL-REVIEW.md` without
editing the executor, behaviours, core or composer files:

- The behaviour frame is now fixed at adapter bind: entry hull is the position
  origin and entry forward/lateral vectors are the only 2D basis. Player and
  target positions are absolute in that frame, not recentred every tick.
  `aim()` projects the current reticle offset into that same fixed basis, so a
  moved reticle is no longer hidden by a freshly aligned `Vector2.RIGHT` input.
- Removed adapter-owned Solar steering. After behaviour input and before the
  executor's event drain, `RailArchetypeSpace.sync()` reads the active Solar
  behaviour's existing live beam row without allocating a snapshot or changing
  it. The primary primitive and cached native segment are lifted from that exact
  line state. Thus the shared behaviour alone
  owns the 1.25 rad/s turn limit, overload lock, widths and cooldown. Primary
  beams follow the hull through their behaviour position; admitted sunlines keep
  their absolute launch positions and stationary native primitives.
- `apply_damage` now vetoes Solar contacts against the corresponding native 3D
  segment before calling CampaignFlight. The check uses the target centre and
  authored beam width, matching the behaviour's centre test rather than secretly
  adding a collider-radius overlap. A target flattened onto the 2D ray but off it
  on the dropped native axis is rejected. Base-beam events use the same cached
  segment as the rendered primitive; sunline events must intersect an actual
  live stationary sunline primitive. Mirror continues through its native pooled
  swept-contact path and guardian acceptance still belongs to CampaignFlight.

Added source regressions (not executed here):

- `test_solar_reticle_motion_preserves_turn_rate_and_primitive_damage_geometry`:
  a sharply moved reticle produces only five fixed-step Solar turns by the first
  damage tick. The on-limited-ray target takes the authored stage-1 damage, the
  full-new-reticle target does not, and the rendered direction equals the
  behaviour/native segment.
- `test_solar_vertical_miss_and_moved_hull_keep_sunline_world_fixed`: after
  moving hull and reticle, the primary follows the hull with overload aim still
  locked, the original sunline stays fixed and damages its original centreline,
  while a target four units above that ray takes no damage.
- `test_real_campaign_tunnel_enter_step_return_preserves_clock_and_shot_ownership`:
  drives the real main scene/director into CampaignTunnel, steps the actual
  transition and rail simulation, swaps Mirror to a stock slot, shortens only
  the session duration, and returns through production finish/abort. It checks
  suspended side time, executor/store/clock continuity and released rail state,
  then fires the returned stock slot through real `GameWorld`/`WeaponSystem`
  steps. The first actual side weave volley owns 1.65; later real volleys can
  retain only those original boosted shot objects and cannot spend another
  bonus. This supplements rather than replaces the narrower manual adapter
  fixture.

The public accepted-contact/build-replacement work remains with the runtime
owner as coordinated by the parent. For that same API followup, a public
read-only current-line accessor could replace the adapter's read-only
`SolarLanceBehaviour._beam` access; using the serialized snapshot would allocate
and encode/decode every fixed tick and is deliberately avoided. No shared source
was edited for this remediation. Still no engine/import/cache/test execution or
runtime-pass claim.
