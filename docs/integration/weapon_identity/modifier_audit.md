# WI-MOD-AUDIT — live modifier/composition contract

Source audit at `3fa0b009616b94841800a673b160b78c43ddbd61` (descendant of
`136fbc7b`). This is a read-only inspection of implementation and data, not a
claim that the existing modifier modules are live. No engine or tests were run.

## Decision

**Use `WeaveVolley` as the one composition/arming boundary for both views, but
do not wire the current `FamilyComposer.compose()` straight into it.** Add one
pure resolver below that boundary, cache its immutable result once per build
revision, and pass that same result to side and rail firing. Replace the max/OR
planner once; do not add a second rail composer.

The two live call pairs are exact:

- side: `LayerSim.on_shot()` calls `WeaveVolley.plan(stack)` and
  `WeaveVolley.arm(...)` (`src/weapons/layers/layer_sim.gd:62-76`);
- rail: `RailWeaponLayers.volley()` calls the same two functions
  (`src/rearview/rail_weapon_layers.gd:31-80`).

`WeaveVolley.arm` should remain the common 2D logical-shot adapter. Rail already
lifts its result into native rail coordinates; it must not reinterpret family
rules. `WeaponSystem`, `WeaponBuild`, `WeaponRack`, `RunSnapshot`, and the
rail/campaign lifecycle need small parent-owned hooks listed below, not a
concurrent rewrite by WI-COMPOSE.

## What is live now

### Max-merge loses identity

`WeaveVolley.plan` (`src/weapons/layers/weave_volley.gd:7-62`) independently
maxes pattern count/speed/life/radius/spread, ORs motion bits, sums some
behavior counters, maxes homing, and turns return/phase into booleans. It then
clamps count to 5, split to 3, and chain to 4. `LayerStack` keeps two patterns,
four behaviors, three elements, and three triggers, replacing old entries at
caps (`layer_stack.gd:43-64`). Consequences visible in source/data:

- `wave` already clamps eight shots to five, so `wave + fork` can be identical;
- radial arming ignores spread (`weave_volley.gd:68-73`), so extra spread copies
  can change the plan's spread without changing any shot;
- `boomerang + return` is the same as boomerang; homing copies have no effect;
- two split or chain copies already reach their execution cap, erasing later
  copies;
- independently taking maxima can create a profile authored on no single layer.

The detailed older analysis in `docs/evolution/WEAVE_CONVERGENCE.md` agrees with
the current source. This is a live gameplay issue, not just a presentation
issue: normal runs use `LayerBalance.LIVE_SCALE = 0.12`, and both views execute
these plans.

### Family modules are source-only

There are no production callers of `FamilyComposer` or `ModifierCatalog` outside
their own tests. `WeaponBuild` stores upgrades, fusion and weave banks, but no
archetype, selected modifier, family revision, or mechanic state
(`src/weapons/weapon_build.gd:6-18`). `WeaponSystem` executes WeaponDefs,
Fusion, and Weave, not `ArchetypeBehaviour`. The five family resources contain
text, compatibility, audio keys and visual keys, but no execution `params`.
Thus the 35 new modifier names and the interactions below are **proposed
contracts, not existing gameplay**.

### Fusion and weave are separate damage paths

Side Fusion reports normal gun/projectile/missile/beam/rail/chain hits to
`FusionPayloads`; side weave damage goes through `LayerSimFx.hurt` and does not
report Fusion. Rail preserves this separation: `RailWeapons.hurt` reports Fusion
only when `depth >= 0`, while `RailWeaponLayers.hurt` uses the default `depth=-1`
(`rail_weapons.gd:242-254`, `rail_weapon_layers.gd:131-138`). Keep it that way.
A modifier must not make a woven child, reaction, or generic trigger produce a
new depth-0 Fusion report.

Fusion retains its own authoritative configuration: essence counts/order,
recipe potency/fire-rate/recursion/proc gap, 128 queued reports, 40 procs per
flush and 24 rings (`fusion_payloads.gd:13-20,63-113`; rail equivalent
`rail_weapon_fusion.gd:27-72`). Family composition must not also write these
channels. In particular, do not apply a composed `damage` multiplier to the
WeaponDef and then again to weave/Fusion payloads.

## Blockers in the existing composer/catalog

These must be fixed or bypassed deliberately in the adapter; they are not
reasons to fork side/rail behavior.

1. **Output schema is insufficient for live arming.** `FamilyComposer` emits no
   `split`, `phase`, `returning`, or `helix`, all consumed by `WeaveVolley.arm`.
   Its defaults/caps also differ: radius 10 versus live 12, count cap 12 versus
   live 5, chain cap 6 versus live 4 (`family_composer.gd:33-59`).
2. **Aggregated effect params would change authored behavior.** Live execution
   reads each LayerDef separately: burn/poison/bleed have distinct DPS and
   durations, shock has its own burst/count, void is amplification, and every
   trigger keeps its own count/radius/scaling (`layer_sim_fx.gd:9-53`;
   `rail_weapon_layer_fx.gd:46-99`). A single `element_params.damage_scale` or
   `trigger_params.radius` cannot replace those values.
3. **Dropped/capped picks still affect aggregate params.** `_bounded_ids`
   selects the visible IDs, but `_sum_additive` receives all original picks
   (`family_composer.gd:154-173`). Extra copies beyond the stack cap likewise
   still enter the sum. Do not execute these aggregates.
4. **Reaction data is duplicated.** `REACTION_TABLE` mirrors 15 resources rather
   than reading `LayerLibrary.reaction_for`; live damage/radius/spawn must stay
   with `ReactionDef`, not this ID-only copy.
5. **Catalog and composer limits differ.** Shipped new modifier selections allow
   two elements and two triggers (`ModifierFamilyDef.DEFAULT_SLOT_LIMITS` and
   the five `.tres` files), while the composer and legacy LayerStack allow
   three. Preserve new-pick limit 2 at acquisition and legacy-stack limit 3 at
   migration; do not silently discard an old third layer.
6. **Compatibility is not a composer invariant.** `FamilyComposer.compose` does
   not call `ModifierCatalog.can_add` or `compatible_with_archetype`. The parent
   selection/migration hook must validate picks before resolution and reject
   conflicts explicitly, rather than relying on lexicographic winners.
7. **The signature is not a complete revision key.** It contains sorted
   `family:id` tokens, including losing picks, but no base stats or param values
   (`family_composer.gd:124-180`). Cache by build/content revision plus the
   canonical params and compatibility version, not by this signature alone.
8. **Legacy mapping creates real tradeoffs.** The catalog maps patterns and
   pierce/bounce/split/chain/fork/return into one delivery slot. Existing named
   stacks can therefore no longer execute every raw layer. That is the intended
   family-slot tradeoff only if selection is explicit and player-visible; an
   alphabetical `_winner` is not an acceptable silent migration.
9. **No chance rolls may appear incidentally.** The composer supports `chance`,
   but shipped LayerDefs do not. Preserve deterministic counters and thresholds;
   any future chance mechanic needs a named seeded stream and a separate ticket.

## Required single-boundary design

### Pure resolution API

Keep existing callers source-compatible while adding an explicit resolved-plan
path:

```gdscript
WeaveVolley.resolve(stack: LayerStack, picks: Array[Dictionary], revision: int) -> Dictionary
WeaveVolley.plan(stack: LayerStack) -> Dictionary  # legacy/manual fallback
WeaveVolley.arm(...)  # same logical shot contract
```

`resolve` is the **only** place that calls `FamilyComposer.compose`. Its result
is an immutable superset of the current plan, including:

- all current arming fields: `count/speed/life/radius/spread/motion/pierce/
  bounces/homing/split/chain/helix/returning/phase`;
- selected `delivery/movement/transformation` IDs;
- per-ID `elements`, `triggers`, `element_stacks`, `trigger_stacks` and resolved
  reaction IDs/defs (IDs in snapshots, resources only at execution);
- a complete revision/resolution key and presentation signature;
- a `damage_scale` applied only by woven-shot creation, default 1. No Fusion,
  RuleSet, swap, score, healing, or reward multipliers.

`WeavePresenter` resolves when its Fusion/modifier/build revision changes, not
on every volley. `note_shot` passes the cached plan to `LayerSim.on_shot` via a
small optional-argument hook. Rail receives the same stack/plan from the parent
on bind and after a real swap; `RailWeaponLayers.volley` consumes it rather than
calling `FamilyComposer` or rebuilding a plan. Direct tests/manual LayerSim use
may call `plan(stack)`, which derives the documented legacy selection and shares
the same resolver. There must be no rail-specific composition implementation.

### Legacy normalization preserves authored numbers

Use a small pure bridge (suggested `legacy_layer_bridge.gd`) from LayerDef and
LayerStack counts to composer picks. For old snapshots with no explicit family
selection, assign deterministic chronological priorities from saved
`LayerStack.order`: the primary/first acquired delivery wins, and the first
acquired movement wins. Keep all raw layers/counts in LayerStack v1 for display,
named-recipe history and future explicit replacement. New acquisitions must use
`ModifierCatalog` and require an explicit replacement when a single-slot family
is full; never let canonical ID sorting choose the player's gun.

For the selected legacy layers, normalize back to live semantics:

- delivery starts from that LayerDef, not a max with the base or another pick;
- its authored `count + copies - 1` and
  `spread_deg * (1 + 0.12 * extra_copies)` survive, then use live cap 5;
- speed/life/radius come from the selected layer, with live base defaults only
  for genuinely absent fields;
- the chosen movement replaces motion rather than OR-ing it; selected behavior
  counters remain `def.count * copies`, split caps at 3, chain at 4, homing uses
  `max(def.speed, 4)`, and return/phase remain explicit booleans;
- a movement-mapped pattern (wave/helix/boomerang) must also supply its authored
  delivery profile; otherwise these guns collapse to the generic base;
- elements/triggers keep per-ID LayerDef execution and current
  `1 + 0.35 * (copies - 1)` scaling. Do not execute aggregate params;
- reactions come from LayerStack/LayerLibrary and ReactionDef values;
- `LayerBalance.LIVE_SCALE`, `VOLLEY_GAP`, pool and recursion caps stay
  unchanged. Composer-wide caps are not balance replacements.

This deliberately changes max-merged volleys into selected-family volleys. It
must not silently change raw saved inventory, copy counts, reaction recipes,
Fusion recipes, or the new catalog's two-element/two-trigger acquisition limit.
HUD copy should distinguish **owned recipe parts** from the **selected delivery
and movement**, so a legacy named combo label is not mistaken for simultaneous
execution of every part.

### Immutable in-flight ownership

A resolved plan is not enough: side `LayerSim` currently stores one mutable
`_stack`, and `LayerSimFx._copy_scale`, `_tag_burst`, and `note_kill` consult it
(`layer_sim.gd:29,62-87`; `layer_sim_fx.gd:50-53,243-250`). After a later shot or
swap, an older side shot can therefore borrow newer copy scaling. Rail already
stores `p.stack` on each shot and copies it to children
(`rail_weapon_layers.gd:54,172-182`).

Give every side `WeaveShot` the same immutable composition/stack-count snapshot
(or resolved-plan reference) at arming. Element/trigger copy scale must read the
shot's snapshot, never `sim._stack`. Children inherit that snapshot while
retaining their existing depth and reset behavior. Already-fired shots and looks
survive a swap unchanged; parked builds do not tick. New on-kill mechanics must
use attributed source events, not the presenter's latest global stack.

## Swap and Fusion invariants (BB regression fence)

`WeaponRack.ELEMENT_BOOST` is **1.65** and applies to the first spawned woven
volley after a successful swap (`weapon_rack.gd:7-17`). The existing handoff is:

1. `RunController` calls the single `WeaponRack.commit_swap` transaction, rebinds
   rules, then copies `rack.bonus_volleys` to `WeaponSystem.swap_volleys`
   (`run_controller.gd:635-659`).
2. Side `WeavePresenter.note_shot` reads that counter and decrements only after
   at least one woven shot spawned (`weave_presenter.gd:50-70`).
3. Rail's `swap_volleys` property is only a proxy to the same side counter; rail
   decrements after a spawned volley (`rail_weapons.gd:46-52`;
   `rail_weapon_layers.gd:77-80`).

Do not add a family, archetype, or `on_weapon_swap` grant to this counter. A swap
trigger observes an accepted transaction; it cannot call `commit_swap`, refill
bonus_volleys, replay Fusion absorption, or grant score/charge repeatedly.
Unspent grants survive tunnel return; a grant spent in rail is gone on return.
A→B→A swaps must park the current resolved summary/stack, not the tunnel-entry
one. Existing regression names to preserve are
`test_tunnel_swap_bonus_is_spent_once_across_return`,
`test_tunnel_round_trip_swaps_park_the_current_build_summary`, and
`test_element_boost_lands_on_the_volley`.

FusionCore adoption/observation remains the only absorption path. Camera entry,
restore, plan resolution, audio-profile resolution, and modifier triggers must
not call `infuse`, `observe` a second time, or configure Fusion a second time
with family multipliers.

## Snapshot and cross-slot state contract

Keep `RunSnapshot.SNAPSHOT_VERSION = 1` and `LayerStack.to_dict() = {v:1,layers}`
unchanged. Existing unknown-key tolerance and old single-slot restore remain
valid (`run_snapshot.gd:90-151`; `layer_stack.gd:151-177`). Parent-owned optional
per-WeaponBuild fields should be additive, JSON-safe and absent by default:

- `archetype_id`, selected evolution IDs, explicit modifier picks and a family
  selection/compatibility revision;
- deterministic per-slot mechanic state (energy/stores/schedules/counters), with
  a small version inside that state;
- no cached plan, resource, node, target reference, EventBus connection, VFX or
  audio handle in a save.

Missing keys mean no archetype/modifiers, zero mechanic stores, legacy
chronological selection, and zero swap bonus/cooldown as today. Unknown or
conflicting new IDs are ignored with a validation diagnostic; they must not turn
into lexicographically selected upgrades. Preserve the raw legacy layer list and
counts exactly. Restoring never emits swap, kill, charge, reward, absorption or
VFX facts.

Ownership rules:

| State | Sole owner/lifetime |
|---|---|
| selected archetype/modifiers/evolutions | its WeaponBuild; changes bump build revision |
| charge/graze/reflection banks, delayed payloads, replay queues | owning build's serialized mechanic state; never cloned at camera entry |
| constructs/wells/anchors/prisms | owning build; parked state does not tick, active adapter uses same state |
| active slot/cooldown/bonus transaction | WeaponRack/RunController; Rail only advances the active rack clock |
| first-volley 1.65 counter | live WeaponSystem counter, as above |
| Fusion absorbed/infused banks | active FusionCore, parked by existing rack transaction |
| resolved plan/look/element and trigger stack counts | immutable snapshot on each in-flight shot |
| enemy DOT/mark/reaction racks | active side LayerSim or rail-local adapter; target-ID scoped and cleared on death/close, not copied between spaces |
| proc/event budget and semantic event sequence | one active runtime executor per fixed tick, shared by side/rail adapter |
| audio/VFX handles | presentation owner only; cancel/retire on swap, modal, close and restore as appropriate |

Charge, perfect reflect, graze, shield break and combo tier are authoritative
mechanic inputs supplied by the runtime owner. Do not infer them from impact VFX,
generic hits, bullet cancels or `enemy_destroyed`. Existing source has no live
archetype EffectBudget consumer and no unambiguous EventBus perfect-reflect or
shield-break fact, so those hooks are prerequisites, not implementation details
to fake in WI-COMPOSE.

## Twelve requested synergy families

These are bounded interaction designs aligned with the twelve archetypes and
their actual `compatible_families`. They are not claims of shipped behavior.
Each needs authored execution params and a player-readable tradeoff before
admission. “Child” always means generation +1 with ancestry; it never starts a
new root proc.

| Family | Interaction and tradeoff | Loop/ownership guard |
|---|---|---|
| **Thunder Cathedral — Conductor Reprise** | `electrical + on_perfect_reflection`: electric hits establish bounded conductors; a perfect reflect discharges each live link once. Reprise trades immediate on-hit output for timing/positioning. | Conductor IDs and 90-tick expiry belong to the build; reprise children cannot establish conductors. Never also select conflicting `reflect_to_charge`. |
| **Graviton Well — Tidal Amplifier** | `gravity_affected + void + explosions_to_fields`: wells bend shots and gather targets; void marks amplify the eventual collapse/field. More setup time and weaker immediate delivery. | One void amp per target, not once per pull/tick/well; collapse is one event per well group. Well/orbit caps remain authoritative. |
| **Solar Lance — Corona Pulses** | `thermal + on_charge_threshold + beam_to_pulses`: staged thresholds emit bounded pulses and a committed overload leaves the authored sunline. Trades sustained tracking for staged timing/cooldown. | One threshold edge from ChargeWiring, not per damage tick; sunline generation 1 cannot threshold, ignite Fusion, or create another sunline. |
| **Mirror Engine — Counterbank** | `echoed + seeking + on_perfect_reflection + movement_to_energy`: captured classes release a bounded seeking counter volley; perfect reflect improves the stored counter, while shot motion banks next-volley energy. Trades immediate fire for capture/setup. | Capture store and motion bank are separate caps. A reflection resolves once; counter/echo shots cannot be recaptured or generate movement energy recursively. Do not combine with `reflect_to_charge`. |
| **Blood Bloom — Necrotic Garden** | `biological + on_destruction + explosions_to_fields`: marked deaths bloom into a short infection field; evolution may trade damage for bounded healing. | Actual accepted kill only, one bloom per marked victim; field children neither mark nor kill-trigger recursively. Healing caps at authoritative health and emits no reward. |
| **Orbital Foundry — Bulwark Circuit** | `electrical + on_weapon_swap + explosions_to_fields`: entering the foundry arms one bounded construct discharge; constructs choose guard or strike. Trades a swap tempo for setup and defense. | One event after a successful swap, never on bind/restore/cooldown refusal. Constructs park without firing; their children cannot rearm swaps or duplicate the 1.65 grant. |
| **Phase Guillotine — Razor Momentum** | `temporal + on_graze + movement_to_energy`: real movement segments arm delayed cuts and grazes accelerate the next cut. Trades stationary DPS for movement/risk. | Distance/time capped once per actual movement segment and once per hostile projectile graze ID; a cut cannot create graze or movement energy. |
| **Singularity Driver — Critical Delay** | `void + on_charge_threshold + excess_to_delayed`: attained charge stages fill compression; release converts it to compression damage and banks only actual overkill for one delayed blast. | Stage is absolute/max, never increment-on-repeat; no re-arm from restored snapshots. Delayed blast has fixed ancestry/depth and cannot bank its own overkill or multiply void again. |
| **Storm Harvester — Razor Discharge** | `electrical + on_graze + movement_to_energy`: distinct hostile near-misses charge one electric discharge; perfect graze evolution adds bounded energy. | Hostile incoming IDs only, direct hits excluded, each ID once. Discharge/own shots never count as graze; store resets only on actual discharge or authored lifecycle rule. |
| **Chrono Fracture — Palimpsest Delay** | `echoed + on_charge_threshold + excess_to_delayed`: a charged attack stamps one reduced-damage replay and excess becomes a delayed echo. Trades immediate output for bounded history/timing. | Generic `echoed` and native Chrono replay share one scheduler; never emit both for one root. Echo/overkill children carry `echo=true`, generation +1 and are never recorded again. |
| **Prismatic Choir — Spectrum Fields** | `plasma + on_hit + explosions_to_fields`: ordinary energy roots split at deployed prisms and accepted split hits leave a bounded plasma field. Trades raw root damage for deployment geometry. | Children retain `split=true` and never pass through another prism; one field per accepted root/prism contact, no per-target-per-frame trigger. Prism cap 3 remains. |
| **Void Anchors — Triangulated Collapse** | `void + on_charge_threshold + explosions_to_fields`: threshold command collapses the deployed network into lingering fields; evolution closes the triangle. Trades flexible fire for anchor placement/command timing. | Shared endpoints damage a target once per pulse; void amp is not multiplied per edge. Collapse clears the network once and cannot issue another threshold. |

Conflicts in shipped data remain authoritative: continuous/beam_to_pulses,
returning/teleporting, returning/excess_to_delayed,
deployable/projectiles_to_orbiters, gravity_affected/movement_to_energy,
cryogenic/thermal, temporal/void, and
on_perfect_reflection/reflect_to_charge cannot be combined. The table
intentionally does not bypass archetype family restrictions.

## Small proof set

Do not build twelve shallow “event happened” suites. Start with six meaningful
tests in new files; later campaign acceptance supplies human-visible evidence.

1. **`test_selected_family_plan_preserves_authored_copy_scaling_and_beats_max_merge`**
   (new `tests/weapons/modifiers/test_live_family_composition.gd`): use
   wave+spread copies+fork, and a burn/poison/shock+explode/lightning mix.
   Assert explicit selected delivery/movement, live count/split/chain caps,
   per-ID DPS/duration/count/radius and 0.35 copy scaling. Assert changing a
   selected family changes behavior even at cap, while losing raw picks remain
   saved.
2. **`test_side_and_rail_consume_identical_resolved_plan_and_inflight_stacks`**
   (new `tests/rearview/test_family_composition.gd`): resolve once, fire the
   same build in both adapters, compare logical plan/armed fields and element
   stacks before coordinate conversion. Swap and fire another build; old shots
   must retain their original copy multipliers/look and new shots the new plan.
3. **`test_mirror_and_singularity_inputs_spend_each_bank_once_in_both_spaces`**
   (new `tests/weapons/modifiers/test_modifier_interactions.gd`): repeated
   perfect-reflect/stage callbacks cannot farm; Mirror capture and Singularity
   charge each release once, and a tunnel round trip neither resets nor clones
   their stores. Include the conflicting reflect transformation refusal.
4. **`test_bloom_echo_and_reprise_children_cannot_create_reward_or_proc_loops`**
   (same interaction test): lethal attributed roots produce bounded generation-1
   children; no second kill trigger, Chrono record, conductor, Fusion depth-0
   report, graze, charge, score or capsule reward results. Assert ordered
   ancestry and effective damage, not just nonnegative damage.
5. **`test_swap_boost_and_fusion_potency_apply_once_across_side_rail_return`**:
   use an actual rack transaction and a Fusion recipe with potency. Verify 1.65
   on one spawned woven volley only, unspent/spent return cases, recipe potency
   once, no extra absorption, and A→B→A resolved summaries. This complements,
   not replaces, the BB tests named above.
6. **`test_old_and_new_snapshots_restore_selection_state_without_emitting`**:
   exact LayerStack v1 round trip including a third legacy element/trigger;
   pre-family RunSnapshot loads slot A/empty B; new picks/mechanic state round
   trip; unknown/conflicting picks get documented defaults; capture/restore
   emits no gameplay or presentation events and does not re-spend banks.

Run these with existing `test_family_composer.gd`, `test_modifier_catalog.gd`,
`test_weave.gd`, `test_fusion.gd`, `test_weapon_rack.gd`, and all
`tests/rearview/test_rail_weapons.gd` regressions. Parent additionally runs the
real campaign/tunnel integration and full suite. A pure unit pass is not rail or
campaign acceptance.

## Event, entity, audio and VFX bounds

### Gameplay

- New interactions use the parent executor and `EffectBudget`: depth 3,
  48 accepted events/tick, 64 active secondaries, 128 history. `EffectBudget`
  currently does not cap its own deferred array (`effect_budget.gd:53-68,90-96`),
  so the executor must bound pending input (suggested 64) and preserve
  `(tick,sequence)` order. Cosmetics drop before gameplay.
- Existing limits remain independent hard fences: weave 48 projectiles,
  24 damage events/tick, depth 3, four hops; Fusion 128 reports, 40 procs/flush,
  24 rings; rail 256 bullets, 48 missiles, 24 rings, 48 weave shots,
  128 transient effects, eight options, one charge record. Do not sum these into
  a claim of one global cap until the parent actually shares admission.
- Budget-deferred gameplay contacts retain their contact/plan/ancestry and do
  not consume hit, pierce, trigger, bank or reward state until accepted. Preserve
  the BB rail regression for exhausted budgets.
- Root damage accepted by the existing damage authority is the only source for
  overkill/kill facts. Score, drops, capsules, charge and heal are never inferred
  from submitted damage or cosmetic output.

### Audio

Resolve a bounded semantic profile per composition revision; no per-projectile
modifier sounds. Emit each accepted family/threshold cue once from one semantic
fact, then let `AudioDirector` exclusively apply its 24-player pool,
VoiceBudget/SfxMix admission, per-hook gaps and warning/danger precedence
(`audio_director.gd:13-45,142-185`). Charge stage audio must not be emitted by
both ChargeWiring and the generic trigger. Rail and side consume the same fact,
not separate sound decisions. Sustained loops have explicit owners and stop on
release, swap, modal/typing, transition close, death and restore; refused or
pending events make no sound until accepted. The modifier resource
`audio_accent` keys are not proof of loaded hooks or listening quality.

### VFX

Reuse resolved WeaveLook and existing VfxDef/rail primitive paths. One bounded
accent per accepted synergy proc, not per pellet/option/chain segment. Rail uses
its 128-effect pool and existing 48-shot/24-ring limits; side uses each VfxDef's
pool/max_alive. No new node per modifier or projectile. Existing shots retain
launch-build look after swaps. `visual_key` rows are future keys until matching
VfxDef/art contract resources exist; never call them blindly as VFX ids.
Cosmetics never advance RNG, event depth, energy, score or gameplay state.

## Minimal implementation lease and parent hooks

### WI-COMPOSE may own

Keep this package limited to pure composition plus the two existing volley
consumers:

- `src/weapons/modifiers/family_composer.gd`
- `src/weapons/modifiers/modifier_catalog.gd`
- `src/weapons/modifiers/modifier_family_def.gd`
- new `src/weapons/modifiers/legacy_layer_bridge.gd` + `.uid`
- new `src/weapons/modifiers/resolved_weave.gd` + `.uid` (small immutable value;
  a Dictionary is also acceptable instead of a class)
- `src/weapons/layers/weave_volley.gd`
- `src/weapons/layers/weave_presenter.gd`
- `src/weapons/layers/layer_sim.gd` and `layer_sim_fx.gd`, only optional cached
  plan input and per-shot stack-count ownership
- `src/weapons/layers/weave_shot.gd`, only immutable composition metadata
- `src/rearview/rail_weapon_layers.gd`, only resolved-plan/look consumption
- execution `params`/tradeoff rows in the five `data/modifier_families/*.tres`
  after the runtime event schema is pinned; no IDs, conflicts or slot-limit
  changes as a drive-by
- the three new test files named above + `.uid`s

Do **not** edit `weapon_system*.gd`, `weapon_build.gd`, `weapon_rack.gd`,
`run_snapshot.gd`, `run_controller.gd`, `game_world.gd`, `event_bus.gd`,
`rail_weapons.gd`, campaign/typing files, existing tests, Fusion resources, or
balance values in this package.

### Parent/runtime owner supplies, in dependency order

1. Per-slot selected modifiers/archetype/evolutions and versioned mechanic state
   in WeaponBuild/snapshot, plus one revision that changes for every selection
   or params change. Defaults and validation follow the contract above.
2. A cached resolved-plan provider on WeaponSystem and a RailWeapons bind/swap
   handoff carrying the **same** stack/plan/state references. No rail rebuild or
   second compose call. The rail clock continues only for the active rack.
3. One active effect executor/budget and narrow space adapters for accepted
   damage/target queries/impulses. Root attribution, ancestry, deferred-contact
   behavior and actual-kill/overkill facts live here, not in FamilyComposer.
4. Authoritative charge-stage, perfect-reflect, graze-ID, shield-break, combo and
   successful-swap inputs, with modal/typing/pause cancellation and no replay on
   restore. Add shared EventBus signals only through the shared-contract owner.
5. Acquisition/UI explicit single-slot replacement and compatibility reasons;
   semantic audio/VFX profile resolution and lifecycle. Parent integrates real
   campaign proof after the unchanged baseline.

This split lets WI-COMPOSE land the shared live-volley behavior without racing
the runtime owner for WeaponSystem/Build/Rack or save files. Generic trigger and
transformation execution should wait for hooks 3–5; the first compose merge can
be limited to legacy family resolution, immutable plans, side/rail differential
checks and snapshot compatibility.
