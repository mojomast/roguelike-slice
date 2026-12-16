# WI-EXPANSION — remaining ten live archetypes contract

Status: read-only planning contract, 2026-12-16. It follows the pinned
`runtime_contract.md` and shared executor first proof (Mirror Engine + Solar
Lance); it does not revise that accepted API or claim the first proof is already
campaign-verified. Sources inspected: the current shared executor, spaces,
behaviours, data, side/rail combat authorities, `PROGRAM.md`, `QUEUE.md`,
`SCORECARD.md`, `runtime_audit.md`, `modifier_audit.md` and current handoff notes.
No code, assets, tests, saves, balance values, engine or cache are changed by
this note.

## 1. Reconciliation summary

The ten remaining behaviours all have source scripts, standalone behaviour
tests, pending/live definitions and authored audio production metadata. They do
**not** have live execution, acquisition or evolution paths:

- **Graviton Well** and **Chrono Fracture** have definitions in
  `data/archetypes/` but no acquisition cards, no live executor route and no
  evolution configuration.
- **Thunder Cathedral, Blood Bloom, Orbital Foundry, Phase Guillotine,
  Singularity Driver, Storm Harvester, Prismatic Choir and Void Anchors** have
  definitions only in `data/archetypes_pending/`. `PendingBehaviour` loads that
  pending path directly, and `ArchetypeLibrary.DEFAULT_DIR` never sees them.
- `ArchetypeExecutor._make_behaviour()` only constructs Mirror Engine and Solar
  Lance. `_configure()` only calls those two evolution setters and only uses the
  first saved evolution id. `_reconcile_secondaries()` only understands those
  two behaviours.
- The first-proof executor is intentionally narrow: `_route_event()` applies
  damage only to `solar_lance` events with a target id; `_spawn()` supports only
  Mirror shard kinds and Solar beam/sunline kinds; cause reservation/expiry and
  semantic sound hooks are keyed to those two identities. Every other accepted
  `EffectEvent` currently falls through and is dropped, while non-supported
  spawn outputs are refused by both spaces.
- `ArchetypeBehaviour` has no generic charge-release callback and no generic
  fact instances beyond reflection/tick. `ArchetypeSpace` provides coordinates,
  targets, removed-reflection rows, `spawn_output`, direct-target damage,
  presentation, cause erase and close. It provides no live projectile query,
  graze facts, accepted hit/kill position facts, area/segment query, target or
  projectile impulse, projectile capture/release/intercept, or player heal.

Therefore the source-only statement "twelve behaviour classes exist" is not
executability. The admission gate must be tied to the actual route, operation
and fact support listed below.

## 2. Per-archetype reconciliation

| Archetype | Actual behaviour outputs / required inputs | Currently unsupported | Evolution gaps |
|---|---|---|---|
| **Graviton Well** | Reads `targets` and live hostile `incoming` projectiles with `interaction`; charge stages accumulate up to 3 energy. Submits `charge_accumulate` (cosmetic), `pull_field` (cosmetic), `well_spawn` (secondary 1), `target_nudge`, `projectile_nudge`, `orbit_capture` (secondary 1), `orbit_hold`, `orbit_release`, `well_collapse` per-target damage and aggregate collapse/shockwave presentation, `collapse_vfx`. | No live hostile projectile rows (reflection queue is not live shots); no target/projectile impulse operation; no real capture/hold/release or pool ownership; no generic non-Solar charge release; no generic direct damage route for `well_collapse`; no field/well presentation owner or generic reservation release; no common evolution configuration. | `perihelion_engine` (orbit) and `tidal_cathedral` (linked pair) setters are never called. Tidal group collapse must remain one collapse event plus one aggregate visual, never double damage. |
| **Chrono Fracture** | Positive `on_fire` records a bounded history and emits `echo_shot` outputs plus `chrono_echo_spawn` generation-1 events; reads `damage`, `charge_stage`, `target_id`, `echo`/`is_echo`; `on_kill` advances a replay for Last Tuesday on accepted echo kills. | No generic non-Solar charge release/stage; executor fire context lacks real active damage, charge stage and resolved target id; `echo_shot` is not a supported spawn kind; no reservation/retirement linking the output to `chrono_echo_spawn`; no accepted echo-kill feeding `on_kill`; no generic history/outbox reconcile. | `palimpsest_protocol` and `last_tuesday_paradox` are not configured. Echoes must not be recorded again, report Fusion/Weave procs, or receive another swap bonus. |
| **Thunder Cathedral** | `on_hit` accepts non-self electric accepted hits and stores links; `on_reflect` marks links for reprise; `on_tick` submits direct `arc`/`reprise` damage events from live target positions. | Pending definition not admitted; no accepted electric hit fact from other sources/modifiers; generic perfect-reflection event currently hardcodes Mirror Engine identity; `arc`/`reprise` direct damage events are not routed; no link presentation. | `long_hymn` (longer links) and `reprise` (reflect discharge) are not applied or acquired. |
| **Blood Bloom** | Marks non-self accepted hits; `on_kill` captures death position; `on_tick` submits `bloom` direct damage events and optional `nectar` heal; style uses `gore_enabled`. | No accepted kill **position** in the contact fact/result; no heal operation or accepted heal result; pending events are dropped; no mark/bloom presentation or `gore_enabled` context; pending definition not admitted. | `pollen_front` (radius) and `nectar` (bounded heal) have no real acquisition or configuration. Heal must clamp through player health authority and emit no reward/score. |
| **Orbital Foundry** | Counts accepted non-self positive hits into bounded constructs; `on_tick` emits `orbit_strike` direct damage or `intercept` for nearby live `incoming` shot ids; positions are derived, not serialized. | No live hostile projectile rows/ids; no authoritative intercept removal operation; pending direct damage route absent; no construct positions presentation; no accepted hit fact from other sources beyond executor's own contact path; pending def not admitted. | `bulwark` (guard radius) and `vanguard` (forward rank) are not configured/acquired. Constructs park without ticking. |
| **Phase Guillotine** | `on_tick` compares `position` with `previous_position` and `dashing`, queues timed segments, submits `plane` area/segment events (target 0, `start`, `end`, `width`) after 12 ticks; evolution can reverse/ widen. | No authoritative previous-position/dashing context; no segment/area damage operation; pending definition not admitted; no plane telegraph/presentation; reset boundaries across bind/swap/tunnel/death/restore are undefined. | `aftercut` (return cut) and `dash_edge` (dash width) are not configured/acquired. |
| **Singularity Driver** | `on_charge_stage` holds absolute maximum energy up to 100; `on_fire` submits one `compression` event with aim/pos/energy (optional target id) and retains a fraction with evolution. | No generic charge-release path for non-Solar `TRANSFORMS`; `target_id` is not supplied; target 0 needs an authoritative forward-line/area query or explicit target resolution; direct damage route absent; pending def not admitted. | `critical_mass` and `remnant` are not configured/acquired. Repeated stage reports must not increment energy; restore must not re-arm. |
| **Storm Harvester** | `on_tick` needs unique hostile near-miss graze facts with edge-to-edge gap (perfect band) and submits direct `lightning` plus optional `shockwave` area event; tracks capped graze IDs. | Side graze returns only a count (not ids/gap rows); rail has no graze model at all; pending def not admitted; no area query for `shockwave`; no live/projectile field distinction. | `razor_air` (perfect bonus) and `thunderclap` (shockwave) are not configured/acquired. Direct hits and own shots must never count as grazes. |
| **Prismatic Choir** | `on_fire` deploys with `deploy=true` or splits an ordinary energy shot at each in-range prism into two `split_ray` events (`split=true`, `target_id=0`, position/aim/element); prisms expire/drift. | No live player `deploy` input path or `split`/`energy` source classification from authoritative shot ancestry; no split-ray spawn/child-projectile operation; pending def not admitted; no prism presentation/area resolution. | `drifting_glass` and `spectrum` (solar conversion) are not configured/acquired. Children must retain `split=true` and never recurse through prisms. |
| **Void Anchors** | `on_fire` deploys anchors or (`collapse=true`) submits radial `collapse` area events and clears anchors; `on_tick` submits `void_field` direct events along links once per target per pulse. | No real contextual `collapse` input; no radial area damage operation or once-per-pulse target contract; pending def not admitted; no anchor/link presentation; pending events dropped. | `triangulation` (closing edge) and `implosion` (collapse radius) are not configured/acquired. Shared endpoints must not double-damage a target. |

All ten pending definitions share the same admission issue: they are absent from
`ArchetypeLibrary.load_dir()` and can only be acquired after live route and
operation support exists. None may be exposed in draft offers or the Weapon Lab
merely because its behaviour class or data file exists.

## 3. Authoritative facts contract

Facts are bounded, immutable, deterministic and ordered by `(tick, sequence)`.
They come from the existing gameplay authorities, never from VFX, HUD text,
cosmetic ticks, generic `enemy_destroyed`, or inferred collision geometry.
`EffectBudget` remains the admission gate; unknown routes/operations refuse
explicitly rather than silently dropping accepted work.

Required fact inputs (schema fields may be carried in typed dictionaries or
extended `EffectEvent`/context rows, but field names and semantics must match):

- **Accepted hit/kill fact**: `source_id`, `archetype_id`, `effect_id`,
  `generation/ancestry`, `slot`, `target_id`, `damage_kind`, submitted damage,
  effective `damage`, `overkill`, `accepted`, `killed`, authoritative
  `contact_pos`/`death_pos`, `tick`. Only accepted non-zero HP loss emits
  `on_hit`; only a real accepted kill emits `on_kill`. Armor/weakpoint/dead/
  invulnerable/typing-hold rejection emits neither. Hit callbacks fan out to the
  owning slot and to explicitly eligible fact consumers (including future
  modifier families) once per accepted cause.
- **Perfect/ordinary reflection fact**: actual removed projectile id,
  position/velocity/class/radius, `hostile`, authoritative perfect window,
  `tick`; one delivery per removed id. Preserve the first-proof horizontal and
  rail perfect-boundary semantics. Reflection is not inferred from cancels,
  collision sparks or generic parry signals.
- **Charge fact**: authoritative stage edge, held time/perfect/overheld,
  release payload and cancel reason from `ChargeWiring`/side and rail. `USES`
  archetypes observe stages without swallowing ordinary fire; `TRANSFORMS`
  archetypes consume an actual release exactly once and never fall through to
  the legacy compatibility volley or staged stock shot. Cancel/swap/pause/
  modal/typing/tunnel/death/close resets or parks state without firing; restore
  never emits a release.
- **Graze fact**: actual unique-lifetime hostile projectile id, edge-to-edge
  gap, position/radius, perfect band and `tick`, once per projectile lifetime.
  Side must derive it from the real graze marking path (the existing
  projectile serial/`BulletField.graze` state, not a second proximity scan);
  rail must gain a matching authoritative graze model over real rail shots
  with direct-hit exclusion. Graze facts do not themselves grant score or
  capsules; existing reward paths remain unchanged.
- **Movement/context facts**: current and previous player position in the same
  coordinate basis as `origin()`, authoritative dash state, and reset markers on
  bind, swap, tunnel entry/return, death, sector boundary and restore. No giant
  segment may be stitched across a transition or teleport. Also supply current
  charge stage/damage/target id to fire context, `player_radius` from the real
  hull, `gore_enabled` as presentation-only settings state, and `deploy`/
  `collapse` from real contextual player intent (not test-only dictionary
  flags).
- **Live hostile projectile rows**: bounded (`<=64`) stable-ordered rows with
  `id`, `pos`, `vel`, `interaction`, `radius`, `hostile`, projectile class/kind;
  snapshot read-only. They are distinct from the drained reflected-removal
  queue used by Mirror. `incoming` remains the accepted removed-reflection
  queue for first-proof compatibility; live rows use a separate context key
  (for example `projectiles`) and the ten behaviour files adopt it with
  backwards-compatible fallback for their standalone fixtures.
- **Outcome facts returned by space operations**: `{accepted, applied,
  effective, overkill, killed, target_id, reason}` as appropriate. The adapter
  never calls `on_hit`/`on_kill`/`on_reflect` itself; the executor routes all
  accepted outcomes once with original slot/source/ancestry and bounded contact
  drain.

## 4. Bounded adapter operation API

Keep the pinned `ArchetypeSpace` methods and first-proof signatures stable.
Add one coherent operation surface implemented by both horizontal and rail
adapters; no adapter may implement an archetype mechanic or mutate gameplay
outside the listed authority:

1. **Read queries**: existing `targets()`, existing `take_incoming()` (removed
   reflection facts), plus bounded `projectiles()` for live hostile rows,
   `take_graze_facts()`, and `context_facts()`/context fields for movement,
   player radius, settings style and charge/fire metadata.
2. **Damage/heal**:
   - existing direct `apply_damage(event)` for explicit target ids; generalize
     it beyond Solar.
   - `apply_region_damage(event)` for radial/segment/bounded line events:
     resolves eligible targets inside the authoritative shape, applies damage
     through the single damage authority with armor/weakpoint/typing rules,
     returns per-target accepted results and never applies an aggregate visual
     total. Segment/radius/width schema is explicit on the event.
   - `heal_player(event)` clamps through side `Health` or rail health state and
     returns accepted/restored amount; no score/capsule/reward.
3. **Impulse and projectile ownership**: `apply_target_impulse(id, delta)`,
   `nudge_projectile(id, delta_vel)`, `remove_projectile(id, reason)` (intercept),
   and bounded `capture_projectile`/`release_projectile`/`hold_projectile`
   operations for Graviton orbit lifecycles. Every operation returns the actual
   applied/removal result from real enemy motion or side/rail projectile pools.
   Failed/absent/immune targets return rejected; no presentation-only capture.
4. **Spawn/presentation lifecycle**: extend `spawn_output` with typed, bounded
   output kinds for attributed projectiles/rays/beams/fields/planes/echoes, and
   add `sync_construct(id, descriptor)` / `erase_construct(id, reason)` (or an
   equivalent presentation-only construct record) for wells, orbits, constructs,
   prisms, anchors and plane telegraphs. Behaviour state remains authoritative;
   adapters own only pooled presentation records and release them by owning
   cause/slot on expiry, pool refusal, swap/park, transition and close.
5. **Ownership and bounds**: each cause records its originating space/slot;
   expiry/cleanup retires only in the owning space. Preserve `MAX_CAUSES=64`,
   target/projectile rows 64, 48 accepted events/tick, 64 secondaries, depth 3,
   deferred cap 64, 128 history; per-op caps follow behaviour constants
   (Graviton 4 wells/6 orbits/40 nudges, Chrono 32 outputs, Orbital 4 constructs,
   Prismatic 3 prisms, Void 3 anchors, Phase 10 planes). No new per-shot node,
   BulletDef, Fusion report, Weave shot or global entity; rail uses existing
   pools and the executor calls the same operation names in both spaces.

Transient presentation and pending causes are never serialized; restore
reconciles reservations from authoritative behaviour state and never emits
events or replays damage.

## 5. Data-driven executor dispatch

Replace per-identity branches in `ArchetypeExecutor` with a single validated
**runtime catalog/dispatch table** (proposed
`src/weapons/archetypes/archetype_runtime_catalog.gd`):

- Maps `archetype_id -> behaviour factory`, required capabilities and evolution
  configuration mode (single-id versus set semantics), validated against the
  loaded `ArchetypeDef`.
- Maps `(archetype_id, effect_id)` to a route descriptor:
  `op` (direct damage, region damage, heal, intercept, spawn projectile/beam,
  impulse, capture/hold/release, cosmetic present, construct sync/erase),
  reservation/release policy, optional semantic sound hook and validation/caps.
- Unknown ids/effect ids/operations are explicit refusals with diagnostics; no
  `if archetype_id == ...` dispatch remains for mechanics, reservation, expiry,
  impact hooks or sound names.
- Output drain behavior (`outputs` drains vs clear) and secondary reconciliation
  are declared per behaviour/capability, not inferred from a class check.
- Generic evolution configuration passes validated saved ids to each behaviour;
  requirements are checked before selection; invalid/unknown ids are ignored
  with diagnostics; restore never emits effects. All evolution ids configured,
  not only `evolution_ids[0]`; preserve Mirror/Solar single-id and
  Graviton/Chrono/Pending set semantics.

## 6. Evolution, acquisition and admission dependencies

- **Definition admission**: only after P1/P2 route/operation tests pass may the
  eight pending `.tres` definitions move into `data/archetypes/` (with any
  needed `PendingBehaviour` load-path cleanup). `ArchetypeLibrary` must load
  twelve validated definitions; `WeaponBuild.set_archetype` and candidate
  offers must consult the same executable admission gate (live `ArchetypeDef` +
  runtime catalog + required operations), so a definition without a route or
  space capability can never be acquired or shown in the lab.
- **Real identity cards**: add non-stackable `UpgradeDef` cards
  `data/upgrades/archetype_<id>.tres` for all ten (matching the existing
  Mirror/Solar pattern, tags `weapon`/`archetype`, `archetype_id`, no RuleSet
  effects). They are loaded by `UpgradeRegistry` and saved as ordinary card ids;
  no synthetic ids. Seeded normal drafts must offer eligible identities across
  fixed seed batches while preserving Mirror/Solar proof offers and ordinary
  cards; autopilot/bench fixtures must not become the only acquisition path.
- **Evolutions**: add optional `evolution_id` to `UpgradeDef` and real
  `data/upgrades/archetype_<archetype>_<evolution>.tres` cards (one per
  definition entry; 20 for the ten remaining plus the 4 Mirror/Solar entries if
  all twelve evolutions are admitted together). `WeaponBuild` installs an
  evolution only when the matching archetype is owned and the `requires` family
  set is actually selected in the resolved build composition (from
  WI-COMPOSE's resolved plan/picks, not raw inventory or test flags), records
  the evolution id and real card id, bumps identity revision and retains
  restore validation. Unknown/unsupported requirements are not offered or are
  ignored on old saves; no evolved effect may appear in preview/restore without
  the real card; old snapshots default to no evolutions. Lab uses the same
  definitions, cards and requirement checks; pending defs remain excluded until
  admission.
- **Dependencies**: P1/P2 operation and fact contracts; WI-COMPOSE selected
  family plan for evolution requirements; WI-ACCESS live opening/draft/save/lab
  wiring; WI-AUDIO runtime profile/layer hooks for ten families (existing audio
  production coverage is not runtime wiring); parent-owned test-contract
  amendments for the old 4/8 catalog assertions in
  `tests/weapons/archetypes/test_archetype_executor.gd` and pending/lab
  assertions in `tests/freeplay/test_weapon_lab_config.gd` (these existing tests
  must not be silently edited by a worker).
- **Frozen constraints**: no new EventBus signal/autoload unless parent leases
  it; preserve `SNAPSHOT_VERSION=1`, old-save defaults, 1.65 single swap bonus,
  Fusion separation, existing reward/score paths, frozen baseline and all
  existing non-archetype tests.

## 7. Minimal implementation packages

The packages are ordered; do not dispatch bulk content admission before the
shared authority and operation contract is real.

### P1 — `WI-EFFECT-AUTHORITY` (minimum coherent next package after Mirror/Solar passes)

Shared executor generic dispatch + authoritative facts + horizontal operation
surface. It makes the dispatch table real but does not claim twelve live
archetypes or campaign acceptance.

New files (+ `.uid`):
- `src/weapons/archetypes/archetype_runtime_catalog.gd`
- `tests/weapons/archetypes/test_archetype_effect_authority.gd`
- `tests/integration/test_archetype_side_operations.gd`

Owned edits:
- `src/weapons/archetypes/{archetype_behaviour,archetype_executor,archetype_space,horizontal_archetype_space,effect_event,effect_budget}.gd`
- `src/weapons/weapon_system.gd`
- `src/core/game_world.gd`
- `src/bullets/{bullet_field,bullet_pool}.gd`

Named tests:
- `test_archetype_effect_authority.gd`: route catalog covers all twelve without
  executor identity branches; generic direct/region/heal/intercept/presentation
  routing applies once; generic charge stage/release/cancel; generic reflection
  and graze fact delivery; generic evolution configuration; generic
  reservation/deferred/restore/reconcile with unknown routes refused.
- `test_archetype_side_operations.gd`: real side projectile/graze facts from
  stable serials; real impulse/capture/release/intercept; real armor/weakpoint/
  heal/no-reward behavior; movement/dash context reset boundaries; real
  Graviton/Chrono side behaviour routes produce attributed damage without
  Fusion/Weave/extra swap grants.

### P2 — `WI-RAIL-EXPANSION`

Same operation/fact contract on the rail adapter; no second executor, clock,
behaviour or composer.

New files (+ `.uid`):
- `src/rearview/rail_graze_model.gd`
- `tests/rearview/test_archetype_rail_operations.gd`

Owned edits:
- `src/rearview/{rail_archetype_space,rail_weapons,rail_weapon_space,campaign_flight,rear_view_mode,rail_weapon_pool}.gd`

Named tests:
- `test_rail_and_side_same_route_operations_return_same_accepted_facts`
- `test_rail_live_projectiles_impulse_capture_release_and_intercept_use_pool_authority`
- `test_rail_graze_facts_are_unique_edge_clearance_and_exclude_direct_hits`
- `test_rail_region_damage_respects_guardian_weakpoint_and_effective_damage`
- `test_rail_heal_clamps_current_health_without_reward`
- `test_rail_movement_dash_and_charge_facts_survive_or_reset_at_boundaries`
- `test_rail_constructs_prisms_anchors_wells_present_and_retire_by_space_owner`
- `test_rail_public_space_contact_routes_hit_kill_to_original_slot_without_duplicate`

### P3 — `WI-ADMIT-10`

Admit the ten identities through live routes, definitions and real cards, and
expose the executable admission gate to draft/lab consumers.

New files (+ `.uid`):
- `src/run/archetype_admission.gd`
- `tests/weapons/archetypes/test_archetype_admission.gd`
- Moved/added definitions: `data/archetypes/{blood_bloom,orbital_foundry,phase_guillotine,prismatic_choir,singularity_driver,storm_harvester,thunder_cathedral,void_anchors}.tres` (removed from `data/archetypes_pending/` only with the parent test-contract amendment)
- Identity cards: `data/upgrades/archetype_{graviton_well,chrono_fracture,thunder_cathedral,blood_bloom,orbital_foundry,phase_guillotine,singularity_driver,storm_harvester,prismatic_choir,void_anchors}.tres`

Owned edits:
- `src/weapons/archetypes/pending_behaviour.gd`
- `src/weapons/archetypes/behaviours/{graviton_well,chrono_fracture,thunder_cathedral,blood_bloom,orbital_foundry,phase_guillotine,singularity_driver,storm_harvester,prismatic_choir,void_anchors}_behaviour.gd` (context key/source adaptation and any minimal admission glue; no mechanic rewrite)
- `src/run/run_variety.gd` (seeded live identity opportunities; preserve proof offers/RNG contracts)

Named tests:
- `test_ten_remaining_archetypes_are_admitted_with_live_routes_and_identity_cards`
- `test_all_ten_acquire_into_active_and_parked_rack_slots_through_real_drafts`
- `test_admission_gate_refuses_pending_or_unrouted_identity_offers`
- `test_seeded_normal_drafts_offer_every_remaining_identity_across_fixed_seed_batch`
- `test_ten_remaining_survive_save_load_and_tunnel_round_trip_without_duplicate_effects`
- `test_lab_admission_gate_matches_live_routes_and_refuses_pending`
- Existing owner-approved amendments required: the two old pending/catalog
  assertions named in §6; no other existing test edited.

### P4 — `WI-EVOLUTION-ACQUIRE`

Real evolution selection, requirement checks, persistence and seeded campaign
offers for all admitted evolutions, using the real family plan from WI-COMPOSE.

New files (+ `.uid`):
- `src/run/archetype_evolution_policy.gd`
- `data/upgrades/archetype_<archetype>_<evolution>.tres` for all evolution ids
  in the twelve definitions (20 remaining-ten entries plus Mirror/Solar's 4 if
  admitted in the same package)
- `tests/run/test_archetype_evolution_policy.gd`
- `tests/weapons/archetypes/test_archetype_evolutions.gd`
- `tests/integration/test_archetype_evolution_campaign.gd`

Owned edits:
- `src/upgrades/upgrade_def.gd` (optional `evolution_id`)
- `src/weapons/weapon_build.gd`
- `src/weapons/archetypes/archetype_def.gd` (requirement lookup/validation helper)
- `src/core/run_controller.gd` (active/parked draft install uses build install semantics; no double apply)
- `src/run/run_variety.gd` (seeded evolution opportunities after real eligibility)
- `src/ui/build_showcase.gd` (evolution requirement/preview text)

Named tests:
- `test_every_evolution_has_a_real_registry_card_and_no_synthetic_id`
- `test_evolution_offer_requires_owned_matching_archetype_and_selected_family_plan`
- `test_evolution_policy_is_seeded_reproducible_without_consuming_run_or_global_rng`
- `test_every_definition_configures_its_evolutions_with_single_or_set_semantics`
- `test_unknown_or_ineligible_evolution_is_rejected_and_old_saves_load_without_it`
- `test_evolution_cards_restore_through_registry_and_survive_swap_and_save`
- `test_real_campaign_acquires_evolution_from_drafts_and_changes_behavior_after_tunnel`

### P5 — `WI-IDENTITY-DEMOS` (acceptance gate, not fixture proof)

New integration files (+ `.uid`):
- `tests/integration/test_six_identity_demonstrations.gd`
- `tests/integration/test_uninterrupted_evolved_campaign.gd`

Named tests / recipes:
1. `test_demo_mirror_reflection_charge_overdrive` — real parry capture,
   staged charge, Overdrive-consuming counter, attributed damage.
2. `test_demo_singularity_gravity_electric_collapse` — real charge accumulation,
   compression release, electric/gravity interaction/collapse on live targets.
3. `test_demo_engineer_constructs_and_prisms` — Orbital Foundry constructs
   (guard/strike) and Prismatic Choir prism deploy/split in real play.
4. `test_demo_ghost_movement_and_echoes` — Phase Guillotine movement cuts and
   Chrono Fracture replay/stamp behavior through real movement/charge inputs.
5. `test_demo_infection_biological_cascade` — Blood Bloom marks, accepted
   kills, bounded bloom spread and Nectar heal.
6. `test_demo_risk_taker_graze_and_discharge` — Storm Harvester real graze
   facts, lightning discharge and shockwave.
7. `test_uninterrupted_campaign_acquires_two_evolved_archetypes_through_route_tunnel_boss`
   — real main-campaign start/offer/draft/choice, two slots, real requirement
   picks and evolution card, physical route, tunnel + return, real boss kill,
   save/load and no fixture injection.

Each demo must record seed, acquisition path, inputs/controls, route/tunnel/boss
outcome and accepted damage/effect evidence. Headless fixtures, unit tests and
audio metadata cannot supply rendered visual, listening or human-play evidence;
those remain separate parent/human verification.

## 8. Minimum next step

After Mirror/Solar passes its current parent verification, dispatch only
**P1 (`WI-EFFECT-AUTHORITY`)** plus, once P1's API is pinned, **P2
(`WI-RAIL-EXPANSION`)**. Do not bulk-admit the eight pending definitions or wire
evolution content until both spaces expose the same operation/fact contract and
P1/P2 named tests pass. P3/P4 can then progress in parallel behind their stated
dependencies; P5 remains blocked until P1–P4, WI-COMPOSE requirements, real
acquisition/access integration and audio runtime hooks are proven.
