# WI-RUNTIME direct executor/space contract

Status: **pinned for WI-RAIL integration**, 2026-12-16. This is the first-proof
Mirror Engine + Solar Lance API. It adds no EventBus signals and no autoload.
The executor and behaviours remain the only mechanic implementations; a space
adapter supplies coordinates, targets, actual inputs, damage and bounded output
ownership.

## Ownership and fixed-step order

`WeaponSystem` owns one `ArchetypeExecutor`. It has one behaviour handle and one
seeded `RandomNumberGenerator` per `WeaponBuild`, one shared `EffectBudget`, and
bounded cause records. `WeaponRack` remains the only swap transaction and owns
the serializable monotonic mechanic tick/time. A same-rack swap, save, rebind or
perspective change does not reconstruct a behaviour or reset that clock. Binding
a genuinely different rack is an ownership boundary: old transient behaviour,
cause, context, budget state and the old rack's snapshot callback are closed or
detached before the new rack is restored. RNG states serialize as decimal
strings for lossless int64 JSON round trips; early numeric v1 values remain
accepted.

Each active fixed tick:

1. `ArchetypeExecutor.begin_tick(dt, active_slot)` advances the rack clock once,
   begins the shared budget tick, builds the current context and calls only the
   active behaviour's `on_tick`. Actual removed-reflection rows are supplied
   here; a perfect row calls `on_reflect` once after capture.
2. The live charge/main-fire paths call `note_charge_stage`, `release_charge`
   and/or `fire_main`. Solar consumes a real staged release before the legacy
   compatibility volley. Cancel always restores stage zero without firing.
3. `end_tick` drains each behaviour output exactly once (and calls
   `clear_outputs` where that behaviour requires it), then routes accepted
   budget events in stable `(tick, sequence)` order. A bounded contact drain
   handles accepted hit/kill callbacks. Deferred events retain their original
   slot and attribution.
4. A space switch changes only the adapter. `park_active` cancels continuous
   Solar output without calling the behaviours' hard-reset `on_swap`; Mirror's
   store and both slot identities survive.

Behaviour-caused bullets/effects do not report ordinary Fusion or Weave procs.
Global damage/Overdrive and hitbox multipliers are applied once by the existing
horizontal damage authority. Mirror's aggregate volley event and Solar's spawn
requests are never additional direct hits.

## `ArchetypeSpace` (direct calls, no signals)

The small shared base is `src/weapons/archetypes/archetype_space.gd`.
`HorizontalArchetypeSpace` implements it now; `RailArchetypeSpace` implements
the same methods with its Vector3/rail-unit conversion kept inside that adapter.

```gdscript
func origin() -> Vector2
func aim() -> Vector2
func source_id() -> int
func tick(dt: float) -> void
func targets() -> Array[Dictionary]
func take_incoming() -> Array[Dictionary]
func spawn_output(output: Dictionary, event: EffectEvent, cause_id: int) -> bool
func apply_damage(event: EffectEvent) -> Dictionary
func present(event: EffectEvent) -> void
func erase_output(cause_id: int, reason: StringName) -> void
func close(reason: StringName) -> void
```

- `targets()` is bounded to 64 rows, in stable encounter order. Each row has
  `id:int`, `pos:Vector2`, `hp:float`; horizontal uses hitbox instance id and
  sorts by entity serial then hitbox id. Rail retains its stable rail ids.
- `take_incoming()` drains the adapter's bounded queue of **actually removed
  reflected projectile facts**, not every live hostile bullet. Rows retain a
  unique-lifetime `id`, `pos`, `vel`, `interaction`, `radius`, `hostile`,
  `perfect` and authoritative `tick`. Ordinary rows capture; perfect rows also
  trigger `on_reflect` once. Duplicate ids never capture or cue twice.
- `spawn_output` publishes one behaviour request with its attributed event and
  executor-unique positive `cause_id`. It returns false on pool/cap refusal.
  Mirror counters use existing projectile pools and per-shot damage/cause
  metadata through `spawn_attributed`; the original four-argument
  `BulletField.spawn` signature is unchanged for subclass overrides. Solar
  beam/sunline requests are presentation for damage already
  submitted by the behaviour, never another damage query.
- `apply_damage` returns
  `{accepted:bool, killed:bool, contact:bool, damage:float, overkill:float,
  target_id:int}`. `damage` is effective accepted HP loss, not submitted
  overkill. Rejected armor/weakpoint/dead/invulnerable contacts return
  `accepted=false`. The adapter does not call hit/kill callbacks itself.
- `present` consumes only accepted cosmetic/accounting facts. It cannot roll
  gameplay RNG, apply damage or grant rewards.
- `erase_output` removes the adapter's presentation for a cause. `close` is
  idempotent and releases every adapter-owned continuous record/pool reference.

## Executor surface used by side and rail owners

```gdscript
func bind_rack(rack: WeaponRack, run_seed: int) -> void
func bind_space(space: ArchetypeSpace) -> void
func replace_build(slot: int, previous: WeaponBuild, next: WeaponBuild) -> void
func begin_tick(dt: float, active_slot: int) -> void
func note_charge_stage(stage: int) -> void
func release_charge(payload: Dictionary, allowed: bool = true) -> bool
func fire_main() -> bool
func end_tick() -> void
func park_active(reason: StringName) -> void
func cancel_charge(reason: StringName) -> void
func retire_cause(cause_id: int, reason: StringName) -> void
func note_projectile_contact(cause: Dictionary, hitbox: Hitbox, at: Vector2,
        rules: RuleSet, overdrive: bool) -> Dictionary
func note_accepted_contact(slot: int, event: EffectEvent, result: Dictionary) -> void
func close(reason: StringName) -> void
func snapshot() -> Dictionary
func restore(data: Dictionary) -> void
```

`release_charge` returns true only when the active identity consumes the release
(Solar in this package). `allowed=false` resets to stage zero without firing.
`fire_main` returns whether an archetype consumed the stock primary volley.
`retire_cause` releases exactly that cause's remaining reservation and erases
its presentation; spawn failure and pool expiry both use it. Solar's behaviour
retains ownership of its normal sunline expiry reservation, so executor cause
records for Solar never release that reservation a second time.

`replace_build` is called **after** `rack.slots[slot]` is assigned a new object;
`WeaponSystem.replace_build` is the identical proxy. A same-object call is a
no-op. Otherwise, even when id and revisions compare equal, the old slot's
behaviour is parked, its live causes and ready/deferred events are retired,
and the new object is configured/restored. The other slot, active slot index,
clock and space are preserved. Per-slot owner generations prevent stale pool or
space contacts from invoking the replacement behaviour. `WeaponRack` swaps do
not use this method and retain their existing state.

`note_accepted_contact` is the typed public entry for a space that has already
applied and accepted damage. It does not apply damage again; it enriches the
fact with effective damage/overkill and routes hit/kill/audio callbacks only
when the event's owner generation is still current. The private `_note_contact`
alias remains temporarily for source compatibility and applies the same guard.

`note_projectile_contact` is the horizontal pool-hit entry point. It applies
`rules.f("damage_mult")`, the 1.5 active-Overdrive multiplier and hitbox
multiplier once through `GameWorld`, then routes accepted hit/kill facts to the
owning slot even if that slot is now parked. Direct beam contacts use the same
result/callback path through `apply_damage`.

## Build/rack/save and WI-COMPOSE boundary

Each `WeaponBuild` serializes optional `archetype_id`, ordered `evolution_ids`,
versioned `mechanic_state`, and explicit `modifier_picks`. Missing/unknown data
loads as no archetype, no evolution/modifiers and empty mechanic state. Runtime
handles, nodes, target references, resources and presentation/audio handles are
never serialized. `identity_revision` changes only for identity/evolution
configuration; `revision` also changes for modifier/composition changes.

For the later WI-COMPOSE provider, the runtime exposes per-build
`family_plan_input()` (`revision`, identity/evolutions and picks) and a
nonserialized `cache_family_plan()` / `cached_family_plan()` pair. `WeaponSystem`
delegates those same three methods to the active build and exposes
`active_build_revision()`, so rail and audio need no second composition cache.
This package does **not** call `FamilyComposer`, alter WeaveVolley max-merge, or
add a second swap bonus.

`RunSnapshot` adds optional `weapon_executor` (clock, budget, cause/deferred
state) next to the existing two build rows. Capture refreshes that executor
state **before** serializing either representation, and restore treats its
per-slot state array as authoritative. `SNAPSHOT_VERSION` remains 1. The save
implementation is `src/core/run_snapshot.gd`; `src/rearview/run_snapshot.gd` is
the separate single-use tunnel return payload and is not edited here.

## Semantic sound hooks for the first proof

These are existing `EventBus.sound_requested(hook, pitch)` requests, emitted
only for accepted facts and bounded per cause/event. They are names for the
audio runtime/profile owner to resolve; this package does not create players,
new EventBus signals or sustain loops.

| Hook | Fact |
|---|---|
| `archetype_mirror_engine_capture` | One actual reflected projectile entered Mirror's store; pitch 1.15 for perfect, otherwise 1.0 |
| `archetype_mirror_engine_counter` | One accepted counter-volley spawn reservation |
| `archetype_mirror_engine_impact` | Accepted Mirror-caused damage contact, coalesced per tick |
| `archetype_solar_lance_release` | Accepted Solar beam spawn request |
| `archetype_solar_lance_overload` | Accepted stage-3 Solar beam spawn request (replaces, not adds to, release) |
| `archetype_solar_lance_impact` | Accepted Solar damage contact, coalesced per damage tick |

Existing `charge_threshold` remains the ChargeWiring threshold cue and is not
duplicated by the executor. Cancellation makes no release/counter request.

## First-proof bounds

Shared EffectBudget remains 48 accepted events/tick, 64 live secondaries,
depth 3 and 128 history. Incoming and target rows cap at 64; pending causes cap
at 64; behaviour output caps remain authoritative. Horizontal uses the existing
1024-player-bullet pool and a fixed 16-record archetype beam/capture view. No
per-shot nodes, BulletDefs, Fusion reports, Weave shots or new global entities
are created.
