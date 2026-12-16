# WI-RUNTIME-AUDIT — source and contract audit

Audit revision: `3fa0b009616b94841800a673b160b78c43ddbd61` on
`gameplay/weapon-identity`, a descendant of production `136fbc7b` (#573).
This is a read-only source audit. No engine, import, test runner, checkout,
reset, merge, commit or push was used. File and test evidence below is current
at that revision; historical pass counts are identified as reports, not rerun
here.

## 1. Verdict and branch reconciliation

The inventory is exactly **12 concrete behaviour scripts, four admitted
ArchetypeDefs and eight pending ArchetypeDefs**:

- `src/weapons/archetypes/behaviours/` contains 12 `*_behaviour.gd` files.
- `data/archetypes/` contains only `mirror_engine`, `solar_lance`,
  `graviton_well` and `chrono_fracture`.
- `data/archetypes_pending/` contains the other eight definitions.
- There are also 12 behaviour test files (four under
  `tests/weapons/archetypes/behaviours/`, eight directly under
  `tests/weapons/archetypes/`). `pending_case.gd` is a fixture, not a 13th test.

**None of the 12 behaviours has a production caller.** `WeaponSystem` executes
WeaponDefs, Fusion and Weave. `ArchetypeBehaviour`, `EffectBudget`, concrete
behaviours and `FamilyComposer` are referenced by their own tests, not by the
horizontal or rail gameplay path. The four admitted definitions are therefore
catalog content, not four playable guns; the eight pending definitions are not
loaded by `ArchetypeLibrary.DEFAULT_DIR` at all.

Relevant work is already merged into this base, so it must be reused rather
than reimplemented:

- `8604dc26` (catalog/effect contract), `a0533f1b` (Graviton), `4d4cbe53`
  (Mirror), `6a69a6cf` (Solar), `b266d6c6` (Chrono) and `c69afbdf` (eight
  pending behaviours) are all ancestors of HEAD.
- Mirror/Solar reconciliation commits `bc3f991a` and `20feb636` are also
  ancestors. Their remote topic branches add no unmerged runtime executor.
- `11715172` (native RailWeapons) is an ancestor of merged `136fbc7b`, which is
  an ancestor of this branch.
- The remaining local art, camera, launch and release/site branches do not
  contain a later archetype runtime. Local `main` is stale; `origin/main` is the
  production merge named above. The only HEAD delta from production is
  release/site work, not gameplay.

## 2. Evidence by archetype

Codes: **S** source exists; **T** named automated checks exist and have reported
pass evidence; **0** no current evidence; **U** unknown/not observed. “Unit”
below means standalone behaviour, not acquisition or live gameplay. The full
post-#573 CI report is 2,470 passing/four pending, but this audit did not rerun
it. Human means human play of the actual mechanic, not an artist inspecting a
contact sheet.

| Archetype | Definition / behaviour / unit | Acquisition and evolution | Horizontal / rail runtime | Visual evidence | Audio production / runtime / listening | Human |
|---|---|---|---|---|---|---|
| Mirror Engine | Normal S / S / T: `test_mirror_engine_behaviour.gd` (base, both evolutions, bounds, snapshot) | No acquisition. Both evolutions S+T only | 0 / 0 | Side `arch_mirror_shard.png`; rear `mirror_engine_orbit.png`; asset tests/contact sheets only, no live V | 14 rendered layers S+T / only Overdrive `finish_mirror_engine`, not behaviour / U | U |
| Solar Lance | Normal S / S / T: `test_solar_lance_behaviour.gd` (same four contracts) | No acquisition. Both evolutions S+T only | 0 / 0 | Side beam+charge and rear beam+end assets; no live V | 14 rendered layers S+T / Overdrive finale plus shared `charge_threshold`, not behaviour / U | U |
| Graviton Well | Normal S / S / T: `test_graviton_well_behaviour.gd` (same four contracts) | No acquisition. Both evolutions S+T only | 0 / 0 | Side well and rear core+ring assets; no live V | 14 rendered layers S+T / only Overdrive finale / U | U |
| Chrono Fracture | Normal S / S / T: `test_chrono_fracture_behaviour.gd` (same four contracts) | No acquisition. Both evolutions S+T only | 0 / 0 | Side `arch_chrono_echo.png`; rear echo; no live V | 14 rendered layers S+T / no recipe finale (generic synth `drive_finish`) / U | U |
| Thunder Cathedral | Pending S / S / T: `test_thunder_cathedral_behaviour.gd` (links/density, duration/reflection, cap/replay) | Pending admission; `long_hymn`, `reprise` S+T only | 0 / 0 | No archetype-specific live or source-art evidence found | 0 / 0 / U | U |
| Blood Bloom | Pending S / S / T: marks/default, radius/heal/gore, cap/replay | Pending; `pollen_front`, `nectar` S+T only | 0 / 0 | 0 | 0 / 0 / U | U |
| Orbital Foundry | Pending S / S / T: orbit/expiry, forward/guard, cap/replay | Pending; `bulwark`, `vanguard` S+T only | 0 / 0 | 0 | 0 / 0 / U | U |
| Phase Guillotine | Pending S / S / T: delayed movement, return/dash, cap/replay | Pending; `aftercut`, `dash_edge` S+T only | 0 / 0 | 0 | 0 / 0 / U | U |
| Singularity Driver | Pending S / S / T: charge/cap, thresholds/retention, replay, deferred ownership | Pending; `critical_mass`, `remnant` S+T only | 0 / 0 | 0 | 0 / 0 / U | U |
| Storm Harvester | Pending S / S / T: distinct grazes/replay, perfect/shockwave, tracking cap | Pending; `razor_air`, `thunderclap` S+T only | 0 / 0 | 0 | 0 / 0 / U | U |
| Prismatic Choir | Pending S / S / T: split/expiry, movement/conversion, cap/replay | Pending; `drifting_glass`, `spectrum` S+T only | 0 / 0 | 0 | 0 / 0 / U | U |
| Void Anchors | Pending S / S / T: links/expiry, triangle/collapse, cap/replay | Pending; `triangulation`, `implosion` S+T only | 0 / 0 | 0 | 0 / 0 / U | U |

The four older progress notes report 4/4 targeted tests each. The eight pending
notes explicitly leave catalog admission, gameplay integration and balance
open. `EVO-ART-3G` and `EVO-ART-3E` explicitly call their PNGs unwired source
art. `BB-audio` explicitly defers all archetype behaviour audio and records no
listening approval. Existing six-family rail footage is WeaponDef evidence,
not evidence for any row above.

## 3. Acquisition, rack and save: authoritative current path

### Current live path

1. `RunController._open_draft()` uses `RunState.roll_draft()`; a normal varied
   run goes through `RunVariety.roll_offer()`. The first offer has a `weapon`
   card, but no archetype is guaranteed because no archetype UpgradeDefs exist.
2. `DraftPicker.target_slot` starts on the active rack slot. Tab in the draft
   changes only the target slot; `1/2/3` emits the existing `upgrade_chosen`.
3. `RunController._on_upgrade_chosen()` calls `RunFlowHelpers.apply_upgrade_choice`
   for the active slot or `run.rack.install(slot, card)` for the parked slot.
4. `WeaponBuild` currently stores upgrades, fusion names, Weave recipe/banks,
   summary and capsule state. It has **no archetype id, evolution selection,
   modifier picks, behaviour instance or mechanic snapshot**.
5. `WeaponRack` owns two `WeaponBuild`s and is the sole live swap transaction.
   `commit_swap()` cancels charge, parks Fusion/Weave, flips `active`, restores
   the entering banks and grants one boosted volley. `WeaponRack.rebind()` then
   points RunState's upgrade arrays at the active build. Tab in play emits the
   existing `weapon_swap_requested`; RunController applies the swapped rules.
6. `RunSnapshot` saves `weapon_slots` and `active_weapon_slot` through
   `WeaponBuild.to_dict()`. Old snapshots without slots fall back to slot A.
   No behaviour clock, output queue or mechanic state can currently round-trip.

Useful existing contracts are `tests/weapons/test_weapon_rack.gd`,
`tests/core/test_run_snapshot.gd` and `tests/sim/test_dual_weapon_policy.gd`.
The draft/target-slot path must be reused; a debug assignment to a behaviour is
not an acquisition demonstration.

### Evolution is configuration only

Every def has two authored evolutions, but `ArchetypeDef.validate()` checks
shape, uniqueness and count only. `requires` is not evaluated by an acquisition
system. Setter semantics differ and must not be normalised accidentally:

- Mirror accepts one id and resets its whole store on `set_evolution()`.
- Solar accepts one id without resetting its beam.
- Graviton and Chrono accept sets of evolution ids.
- PendingBehaviour accepts a set; `_bonus()` returns the first enabled def row
  containing a key rather than adding values across evolutions.

Consequently, composition/evolution configuration must resolve once per build
revision, never by reapplying a setter per shot. There is no live evolution
choice or requirement check today.

## 4. Actual common context and where implementations differ

All concrete behaviours are `RefCounted`; none mutates GameWorld directly.
The effective common context is:

| Key | Current meaning and required adapter ordering |
|---|---|
| `position`, `aim` | Vector2 emitter and normalised aim; zero aim falls back to RIGHT. |
| `time`, `tick` | Caller-owned seconds and fixed tick. They must be monotonic across side/rail transitions. |
| `rng` | Caller-owned seeded `RandomNumberGenerator`; all 12 accept it and currently do not consume it. `SeededRng` itself is not a RandomNumberGenerator, so the executor must seed one explicitly. |
| `budget` | Shared `EffectBudget`; 48 events/tick, 64 reserved secondaries, depth 3 and 128 history by default. |
| `source_id` | Stable original player/source integer attribution, preserved through children. |
| `targets` | Bounded rows `{id, pos:Vector2, hp:float}` in stable encounter order. Horizontal should sort by entity serial then hitbox instance id; RailWeaponSpace already sorts rail ids. |
| `incoming` | Bounded rows `{id, pos, vel, interaction}`. IDs must remain unique for a projectile lifetime. Some consumers also read `radius` and `hostile`. |

Optional inputs actually read by one or more scripts are `damage`,
`charge_stage`, `echo`/`is_echo`, `previous_position`, `dashing`,
`player_radius`, `gore_enabled`, `target_id`, `deploy`, `split`, `energy` and
`collapse`. These belong in one optional-key schema, not twelve context types.
Most target tests use centers and authored radii; do not silently substitute a
collider-overlap query and call it the same behaviour.

### Output APIs are not uniform

- Mirror, Solar and Graviton `outputs()` **drain**.
- Chrono and PendingBehaviour `outputs()` **do not drain**; callers must invoke
  `clear_outputs()` after consumption.
- PendingBehaviour mirrors only immediately accepted `EffectEvent.to_dict()`
  rows. Deferred work exists only in the budget. Its output array must not also
  be applied after draining the budget or damage will double.
- The caller begins/drains the budget and owns secondary lifetimes. Mirror's
  `_context_budget()` also calls `begin_tick()` if the supplied tick differs;
  passing one executor tick consistently avoids duplicate tick resets.
- Behaviour snapshots contain selected configuration and pending outputs, but
  not the caller's complete budget. In particular Solar's note requires the
  live secondary reservation to be restored alongside its snapshot.

`EffectEvent` is the existing authoritative fact schema: source, archetype,
effect, generation, tick/sequence, target, damage/kind, secondary reservation,
cosmetic flag, ancestry and payload. It is not an EventBus signal. Existing
`player_fired` and `enemy_destroyed` signals lack this attribution and cannot
substitute for it.

## 5. Effect outputs and required consumers

There is no production effect consumer today. A unified router must distinguish
spawn reservations, direct damage and presentation; applying both an event and
same-named output as damage is incorrect.

| Archetype | Actual output/effect semantics an adapter must preserve |
|---|---|
| Mirror | `mirror_counter_volley` reserves the volley and carries aggregate damage for accounting, **not** a direct hit. `mirror_counter`, `mirror_echo`, `mirror_lance` outputs spawn attributed projectiles (`pos`, `vel`, `damage`, `ttl`, pierce/width). `mirror_capture` is cosmetic. Release reservations on projectile expiry or failed spawn. |
| Solar | `beam`/`sunline` budget events with a live target are the actual periodic damage. Spawn requests describe length, width, direction, DPS/tick, TTL and stage for the view. Do not apply request damage a second time. Sunline spawn reserves one secondary; expiry releases it. |
| Graviton | `well_spawn` creates/reserves a field. `target_nudge` and `projectile_nudge` request velocity changes. Orbit capture/hold/release controls incoming projectiles and releases a return; it is not a direct enemy hit. `well_collapse` target events apply per-target damage once; aggregate collapse/shockwave outputs are presentation and must not reapply their total damage. |
| Chrono | `echo_shot` outputs spawn delayed attributed projectiles. `chrono_echo_spawn` is the spawn/reservation fact, not an additional direct hit. Echo fire input is rejected; ancestry prevents recursive echo spawning. |
| Thunder Cathedral | `arc` and `reprise` are direct target damage events. Pending `outputs()` is only an accepted-event mirror. Conductor positions are sampled on the next tick. |
| Blood Bloom | `bloom` damages a marked neighbor; `nectar` is a player heal request, not damage to its numeric target. Payload `style` is presentation; gore defaults off. |
| Orbital Foundry | `orbit_strike` damages a target. `intercept` removes/blocks an incoming projectile id and does no target damage. Construct positions are derived from tick and player center. |
| Phase Guillotine | `plane` is an area segment query using `start`, `end` and `width`, after a 12-tick tell; target id zero is not a direct-hit target. |
| Singularity Driver | `compression` carries charge damage plus `pos`, `aim`, `energy`. Use the supplied target when present, otherwise the forward-line target query; do not invent a second damage pulse. |
| Storm Harvester | `lightning` damages the selected target; `shockwave` is a radial query around `pos` with target id zero. Graze IDs require stable projectile serials and edge-to-edge clearance. |
| Prismatic Choir | `split_ray` spawns two rays at each aligned prism with payload position/aim/element; target id zero means it is not direct damage. `split=true` prevents prism recursion. |
| Void Anchors | `void_field` damages each target at most once per pulse even at shared links. `collapse` is a radial query at each anchor; target id zero is not a victim. |

A small effect-kind router is sufficient; it is not 12 new runtime
implementations. WI-CONTENT must name an output-handler contract test for each
pending archetype before admitting it.

## 6. Charge, reflection, hits and cross-slot state

### Charge wiring that exists

`CombatKit.note_intent()` feeds one `ChargeWiring` in `WeaponSystem`. Direct
`stage_changed` and `charge_cancelled` signals already exist. Currently
`WeaponSystem._on_charge_stage()` only requests `charge_threshold` audio; no
behaviour receives the stage.

- Auto-fire keeps tier-0 shots and F/LT charges. A WeaponDef with an assigned
  `ChargeStageDef` releases through `WeaponSystemFire.fire_staged()` and spends
  stage heat once.
- Without an assigned definition, auto completion at stage 2 calls CombatKit's
  compatibility volley (three shots, 0.12 radians, 980 px/s and three legacy
  heat calls). Autopilot bypasses the staged model. This is not a Solar overload
  path and must not be presented as one.
- Swap, typing, modal, pause, tunnel and close cancellation already exists.
  `default_stages.tres` has thresholds 0.25/0.7/1.4 s, overload stage 3 and a
  0.12 s perfect release window. Manual mode uses fire hold/release; dedicated
  charge is ignored in that mode.

For Solar, the executor must be allowed to consume the real release payload
before the compatibility volley and must receive stage zero after release or
cancel. Otherwise Mirror's capture bonus remains stuck at its last stage and
Solar can never reach overload with the stock auto-completion adapter.

### Reflection facts that exist, and gaps

Horizontal `CombatKit.resolve_parry()` is authoritative: it selects the closest
cancellable bullet, calls `ParryWindow.try_parry()`, removes it, pays score and
spawns the normal/perfect return shot. `last_parry` contains
`ok/reflected/perfect`; `last_reflect` contains chain/rewards. Neither retains
the projectile id, interaction, position and velocity needed by Mirror.
BulletPool has no stable projectile serial; slot indices are swap-reused.

Rail `CampaignFlight.step()` independently removes one `shot_reflectable`
inside 2.6 units during `_parry_ticks`, scores 100 and sets `_reflected=true`.
It has no perfect flag and no outgoing projectile fact. Rail has no
`ProjectileClass` field on each shot, so the adapter must map
`shot_reflectable`/`shot_unreflectable` explicitly.

**No EventBus perfect-reflect signal exists.** Do not infer one from generic
cancels, Overdrive intercepts or kills. Add direct, tick-stamped facts at the
two authoritative removal sites. For the first proof, feed Mirror only the
actually removed reflected projectile. That preserves capture/removal
one-to-one semantics and avoids silently absorbing every incoming bullet while
leaving it lethal. A perfect fact calls `on_reflect`; ordinary reflection can
capture without the 1.5 perfect boost.

### Hits, kills and attribution

Horizontal damage goes through `GameWorld._on_damage()`/`_kill()`. Projectile
hits then call `WeaponSystem.on_projectile_hit()`, which only reports Fusion.
No accepted-damage result or attributed kill reaches an archetype. Rail damage
is exclusively `CampaignFlight.damage_target()` (including guardian weakpoint
rejection); `RailWeapons.hurt()` increments metrics and optionally reports
Fusion. Archetype secondary damage must not accidentally take the Fusion path.

A projectile launched by a behaviour needs per-shot cause metadata. BulletDef
alone cannot carry per-shot damage, source, effect id, generation or ancestry.
Likewise, a pooled rail primitive currently has damage/depth but no behaviour
cause. Add bounded per-slot cause metadata to the existing BulletPool and
RailWeaponPool; do not create a BulletDef for every floating damage value.

Routine swaps and camera transitions must not reconstruct behaviours. Keep one
runtime per WeaponBuild and one rack-scoped monotonic clock/budget owner.
`on_swap()` in the existing behaviours is a **hard reset** and its tests depend
on that. Do not call it as a park operation. Add a direct optional park callback
for continuous mechanics (Solar's held beam) while preserving Mirror's store;
launched shots retain their original slot/cause. Inactive behaviour clocks do
not advance. Charge holds and continuous presentation cancel on swap,
transition, abort and teardown without becoming releases.

## 7. Actual rail integration to reuse

`CampaignTunnel._enter()` cancels charge, snapshots rack/fusion/rules/health,
keeps the side world alive and binds one `RailWeapons` to that live world.
`GameWorld.step()` delegates to the tunnel before normal side ticking. Only the
rail advances rack cooldown and local weapon clocks. Return/abort calls
`RailWeapons.close()` and merges only score/health.

`RailWeapons` already supplies:

- `RailWeaponSpace` sorted targets, damageability, radii, swept crossings,
  nearest queries and the single 40 logical px = one rail unit conversion;
- bounded pools (256 bullets, 48 missiles, 24 ripples, 48 woven shots, 128
  effects, eight options and one charge; 513 published records total);
- shared PatternRunner, fusion/weave composition and WeaponDef execution;
- centralized `CampaignFlight.damage_target()` and guardian weakpoint rules;
- swap transaction continuity, one shared swap-bonus counter, charge cancel on
  pause/swap/transition/close, and primitive rendering through RailArsenalView.

It contains **no ArchetypeBehaviour instance or EffectBudget**. The reviewed
native WeaponDef parity results do not establish archetype support. The first
rail archetype adapter should map behaviour Vector2 outputs into the existing
muzzle/reticle basis, publish into those same pools and call the same damage
authority. It must not create a second rail world or another copy of Fusion,
Weave, damage, targeting or presentation systems. Full 2D VFX-graph parity and
power-held option cycling are pre-existing documented non-goals, not reasons
to clone the archetype executor.

## 8. Recommended minimal executor and adapters

Implement one `ArchetypeExecutor`, owned by the live WeaponSystem and shared by
side and rail, with small `HorizontalArchetypeSpace` and `RailArchetypeSpace`
adapters. No new autoload and no EventBus additions are needed.

### Ownership and clock

- `WeaponBuild`: `archetype_id`, ordered evolution ids, versioned
  `mechanic_state`, and a non-serialised behaviour handle. Install validates the
  ArchetypeDef and resets state only when identity genuinely changes.
- `WeaponRack`: remains the only swap transaction and owns the shared fixed
  tick/time used by the executor. Clock state is optional snapshot data with
  zero defaults for old saves. It does not reset on swap or tunnel entry.
- Executor: one behaviour instance per occupied slot, one shared EffectBudget,
  one seeded RNG per slot, pending accepted effects and secondary lifetimes.
  Only the active slot's behaviour advances; its identity/evolution/modifier
  revision is configured once.
- `RunSnapshot`: adds optional executor/clock/budget data and per-build
  mechanic state. Old snapshots default to no archetype and empty queues. Live
  sector projectile pools remain transient; restoration must reconcile pending
  outputs and secondary reservations rather than cloning them.

### Direct adapter boundary (methods, not invented signals)

The adapter supplies origin/aim, stable targets and actual incoming-removal
facts; accepts an EffectEvent for damage; spawns/publishes an output with its
cause; and retires that cause. Damage returns accepted/killed/contact
information so the executor can call `on_hit`/`on_kill` with the original
attribution. Rail performs the same operations in Vector3 and the 0.025 unit
conversion internally.

The fixed order is:

1. Advance the rack/executor clock once and call `EffectBudget.begin_tick()`.
2. Build the common context and call active `on_tick()`.
3. Forward actual main-volley `on_fire()` and charge-stage/release callbacks.
4. Drain outputs exactly once (calling `clear_outputs()` only where required),
  then apply accepted budget events in stable order.
5. After the contact phase, route accepted hits/kills back to their owning slot
  and drain any newly submitted work at the defined contact drain point.

Behaviour-caused shots skip ordinary Fusion/Weave procs unless a later explicit
composition rule admits them. Horizontal applies global damage/Overdrive and
hitbox multipliers once; rail applies rule damage once and leaves weakpoint
acceptance to CampaignFlight. Spawn failure releases reservations immediately;
expiry, close and abort release the rest. Cosmetics never consume gameplay RNG
or cause damage.

`FamilyComposer.compose()` remains a pure, tested but unused module. Do not
switch WeavePresenter to it in this package: that changes existing max-merge
semantics and needs WI-COMPOSE's mapping and differential budget tests. The
executor boundary must nevertheless accept a cached composed profile by build
revision so WI-COMPOSE does not require another runtime rewrite.

## 9. First genuinely playable proof: Mirror + Solar

Mirror and Solar are the best pair: complementary reflect/charge controls,
different output shapes (pooled counters vs sustained direct-damage beam), both
normal defs, thorough unit/snapshot coverage, side+rear source art, rendered
audio and existing Overdrive finales. They exercise the shared executor rather
than two variations of the same projectile path.

### Acquisition and controls in a normal run

Use two non-stackable UpgradeDefs with an explicit optional `archetype_id`
field, `weapon`/`archetype` tags and no RuleSet damage effect. Identity is build
metadata, not a global RuleSet string. `BuildShowcase` should describe the
identity instead of showing an empty rules diff.

- Sector 1 clear: the normal first draft offers Mirror. Select that card into
  active slot A; do not directly construct a behaviour in the test.
- Sector 2 tunnel/play: hold fire as usual. Q performs the real parry; a
  reflected projectile enters Mirror's bounded store, and the next main volley
  releases attributed counters. F/LT stages affect newly captured energy.
- Sector 2 clear: Tab in the draft targets slot B, then choose the offered Solar
  card. This exercises the existing parked-slot install path.
- In play, Tab performs the real rack swap. With auto-fire, hold/release F/LT
  through Solar thresholds; with manual fire, hold/release the fire control.
  Mirror remains available on the other slot. Existing pause/typing/modal/tunnel
  cancellation and Overdrive controls stay unchanged.

`RunVariety.roll_offer()` should inject Mirror at sector 0 and Solar at sector 1
using its existing replacement helper, preserving the existing first weapon
card and seeded RNG consumption. This is an early opportunity, not a guaranteed
bot pick. The existing autopilot charge bypass and lack of side parry mean a bot
run cannot prove these controls; integration tests must script real intent and
human/listening checks remain separate.

Base Mirror/Solar is milestone one. Evolution acquisition and requirement
checks remain a following content package; do not claim a playable evolution
from calling a setter in a unit fixture.

### Exact implementation leases

**WI-RUNTIME (one owner; source integration and acquisition).** New files plus
UIDs:

- `src/weapons/archetypes/archetype_executor.gd`
- `src/weapons/archetypes/horizontal_archetype_space.gd`
- `src/vfx/archetype_weapon_view.gd` (bounded side primitives; SkinLibrary keys,
  never hard-coded PNG paths)
- `tests/weapons/archetypes/test_archetype_executor.gd`
- `tests/integration/test_weapon_identity_campaign.gd`

Owned edits, limited to the wiring above:

- `src/weapons/{weapon_build,weapon_rack,weapon_system,weapon_system_fire}.gd`
- `src/weapons/archetypes/{archetype_behaviour,effect_event,effect_budget}.gd`
  (optional park callback and versioned executor snapshot support only)
- `src/weapons/archetypes/behaviours/solar_lance_behaviour.gd` (continuous-park
  behavior only; no second Solar implementation)
- `src/core/{run_controller,game_world,run_snapshot}.gd`
- `src/combat/combat_kit.gd` (actual reflected-projectile fact)
- `src/bullets/{bullet_field,bullet_pool}.gd` (stable serial, per-shot damage
  override and cause metadata; existing three-argument spawn behavior remains)
- `src/upgrades/upgrade_def.gd` (optional archetype id only)
- `src/run/run_variety.gd` (the two early offers)
- `src/ui/build_showcase.gd` (identity comparison text)
- New `data/upgrades/archetype_mirror_engine.tres` and
  `data/upgrades/archetype_solar_lance.tres`.

`src/core/event_bus.gd`, RuleSet and existing tests need no edit. Parent owns
the corresponding ARCHITECTURE/BACKLOG/SCORECARD integration updates.

**WI-RAIL (after the executor API is pinned).** New files plus UIDs:

- `src/rearview/rail_archetype_space.gd`
- `tests/rearview/test_archetype_rail.gd`

Owned edits:

- `src/rearview/{rail_weapons,rail_weapon_motion,rail_weapon_pool}.gd`
- `src/rearview/campaign_flight.gd` (tick-stamped reflected-shot fact and its
  actual perfect-window boundary)

Reuse RailWeaponSpace, RailWeaponFire primitives and CampaignFlight damage.
RailWeapons bind/close switches the same executor's adapter; it does not create
another executor or snapshot another build. No CampaignTunnel rewrite is
needed.

**WI-AUDIO (small dependency for distinct behaviour audio).** Own
`src/audio/audio_director.gd`, a new bounded
`src/audio/weapon_audio_profile.gd` + UID and new
`tests/audio/test_archetype_weapon_audio.gd` + UID. Resolve Mirror/Solar
profiles per build revision, load existing rendered layers, and use the
existing `sound_requested`/VoiceBudget path. First proof needs bounded
attack/capture, impact, release, reflect and threshold cues. Do not infer a
perfect cue without the direct fact. Any sustain loop must have explicit
swap/pause/tunnel/close retirement in AudioDirector; otherwise defer the loop
and use one-shots. This package supplies no listening approval by itself.

### Named new checks (not a claim that they pass)

`test_archetype_executor.gd`:

- `test_catalog_has_four_normal_and_eight_pending_definitions`
- `test_outputs_drain_or_clear_according_to_existing_behaviour_contract`
- `test_mirror_counter_event_spawns_without_applying_aggregate_damage`
- `test_solar_beam_event_and_spawn_request_damage_only_once`
- `test_deferred_events_and_secondary_release_are_deterministic`
- `test_swap_parks_mirror_store_cancels_solar_and_keeps_one_clock`
- `test_snapshot_defaults_and_round_trip_preserve_identity_evolution_and_budget`

`test_weapon_identity_campaign.gd`:

- `test_normal_first_two_drafts_offer_mirror_then_solar`
- `test_draft_installs_into_active_then_parked_slot_and_tab_swaps_real_rack`
- `test_real_perfect_parry_captures_once_and_counter_has_source_attribution`
- `test_solar_real_charge_release_reaches_overload_without_compatibility_volley`
- `test_charge_cancel_swap_typing_modal_and_pause_emit_no_release`
- `test_snapshot_restores_two_archetypes_without_duplicating_output`
- `test_normal_campaign_tunnel_round_trip_keeps_executor_store_and_clock`

`test_archetype_rail.gd`:

- `test_rail_and_horizontal_solar_emit_same_ordered_effect_sequence`
- `test_rail_mirror_counters_use_existing_pool_and_damage_attribution`
- `test_guardian_rejects_archetype_damage_outside_weakpoint`
- `test_real_rail_reflection_fact_captures_once_and_marks_perfect_boundary`
- `test_rail_charge_consumes_solar_release_once_without_generic_volley`
- `test_transition_close_cancels_continuous_output_and_releases_secondaries`
- `test_swap_and_return_do_not_duplicate_causes_or_spend_swap_bonus_twice`

`test_archetype_weapon_audio.gd`:

- `test_mirror_and_solar_cues_resolve_distinct_rendered_layers`
- `test_semantic_cues_are_bounded_by_audio_director_voice_budget`
- `test_cancel_swap_tunnel_and_close_retire_owned_audio`

Run these alongside existing archetype, rack, charge, reflection, rearview,
audio, snapshot and sim suites. Required non-unit evidence is a normal-start
capture showing both acquired identities, a real reflection, staged Solar
charge, draft, physical route, tunnel+return and a real boss, plus matched
listening and human play notes. Asset tests and headless integration cannot
supply V/A/H evidence.

## 10. Hand-off boundaries

Do not dispatch twelve behaviour rewrites or a parallel archetype-only rail
system. Dispatch the bounded executor first, then the rail and audio adapters
against its pinned direct API. WI-COMPOSE owns the later FamilyComposer switch;
WI-CONTENT owns the other eight admissions and their output-handler tests;
WI-ENCOUNTERS waits for the unchanged baseline. Human feel, balance, actual
visual output and listening remain unknown until separately observed.
