# WI-COMPOSE — live family composition contract

Status: implementation handoff for the exact WI-COMPOSE lease in
`modifier_audit.md` §399–425. This package does not implement generic modifier
trigger/transformation execution or edit modifier-family data. Those require the
runtime owner's accepted-fact and effect-executor contracts.

## Owned files

- `src/weapons/modifiers/{family_composer,modifier_catalog,modifier_family_def}.gd`
- new `src/weapons/modifiers/{legacy_layer_bridge,resolved_weave}.gd` and UIDs
- `src/weapons/layers/{weave_volley,weave_presenter,layer_sim,layer_sim_fx,weave_shot}.gd`
- `src/rearview/rail_weapon_layers.gd` (resolved-plan consumption only)
- `src/rearview/rail_weapon_layer_fx.gd` (selected-plan copy counts only, per
  the narrow independent-review lease extension)
- new `tests/weapons/modifiers/test_live_family_composition.gd` and UID
- new `tests/rearview/test_family_composition.gd` and UID
- `docs/progress/WI-COMPOSE.md` and this file

No existing test, runtime-owner file, `rail_weapons.gd`, modifier data, Fusion
resource, balance value, campaign/typing file or shared core file is editable by
this package.

## Stable resolved-plan API

```gdscript
# Pure shared resolution. Empty picks select legacy layers chronologically.
WeaveVolley.resolve(stack: LayerStack, picks: Array[Dictionary] = [], revision: int = -1) -> Dictionary
WeaveVolley.plan(stack: LayerStack) -> Dictionary # legacy/manual entry, same resolver
WeaveVolley.selection_key(picks: Array[Dictionary]) -> String
WeaveVolley.summary(stack: LayerStack, resolved: Dictionary) -> String

# WeavePresenter caches the immutable plan by content + family/build revision.
WeavePresenter.resolved_plan(layers: LayerStack = null, revision: int = -1) -> Dictionary
WeavePresenter.set_family_selection(picks: Array[Dictionary], revision: int) -> void

# Existing calls remain valid; a parent may supply the already resolved object.
LayerSim.on_shot(origin, stack, damage, scale, resolved: Dictionary = {}) -> int
RailWeaponLayers.volley(r, weapon, origin, resolved: Dictionary = {}) -> void
```

The returned Dictionary and its nested collections are read-only. It contains
all existing `arm` fields, `delivery`, `movement`, `transformation`, per-ID
`elements`/`triggers` and stack counts, reaction IDs, raw inventory `stack_counts`,
accepted `element_copy_counts`/`trigger_copy_counts`, `damage_scale` (woven shots
only), `revision`, `resolution_key`, and `presentation_signature`.
`WeaveVolley.arm` reads elements/triggers from this plan, not the latest mutable
sim stack.

The cache-key policy is shared by presenter and resolver: empty explicit picks
produce `legacy`; nonempty picks produce `explicit:` plus canonical params. Raw
stack signature covers every legacy bridge input, so empty picks are not expanded
just for cache lookup. This keeps A/B/A object identity stable. Explicit accepted
copy maps come from bounded composer stacks; legacy maps derive from raw
inventory. `ResolvedWeave.copy_count()` is the sole side/rail gameplay lookup.
Raw inventory remains preserved for saves, recipes and display, not selected
execution counts.

`WeavePresenter.note_shot` always uses its cached plan. The current rail
fallback obtains that same side-presenter cache with `r.weave`; it does not
compose through a rail-specific planner. A later direct rail handoff can pass
the optional final argument without changing pool, coordinate or clock code.

## WI-RUNTIME hook

`WeavePresenter` now reads the active `system.rack.current()` automatically. It
uses the runtime owner's `revision` and `modifier_picks`, and reuses/populates
`cached_family_plan()` / `cache_family_plan()` only when the full stack+params+
revision key matches. Real rack swaps therefore need no additional System/Rack/
Build edit. `set_family_selection` remains the explicit provider for standalone
builds/tests; missing picks are the supported legacy path. This package adds no
clock, executor, save field or gameplay event. Raw LayerStack v1 data remains
authoritative inventory; cached plans are never serialized.

## WI-RAIL hook

On bind/swap, pass the side presenter's existing plan as the optional fourth
argument to `RailWeaponLayers.volley`, or retain the implemented fallback. Rail
continues to retain `p.stack` as raw launch inventory and carries the immutable
plan for accepted element/trigger copy counts. `RailWeaponLayerFx.copy_scale`
takes an optional composition; ordinary contacts pass it through elements and
triggers. Do not construct another presenter, composer, executor or clock in
rail.

The remaining one-line label handoff belongs to WI-RAIL because
`rail_weapons.gd` is outside this lease: its direct `weave_changed` emission
still uses `weave.compact()`. Change that argument to
`WeaveVolley.summary(weave, side.weave_view.resolved_plan(weave))` so the rail
swap announcement also includes the active delivery/movement. The live side
announcement and the new differential's rack handoff already use the active
summary.

## Resolution and ownership invariants

- Legacy single-slot selection uses descending acquisition chronology from
  `LayerStack.order` (first acquired wins), never alphabetical winner selection.
  Losing raw picks remain in `LayerStack.to_dict()` and the owned-recipe summary.
- A movement-mapped pattern also supplies its authored delivery profile when no
  separate delivery exists. Selected delivery/count/speed/life/radius/spread and
  selected behavior counters replace max/OR merging. Live count 5, split 3,
  chain 4, recursion, pool and damage-event caps remain unchanged.
- Element and trigger LayerDefs execute independently with their authored DPS,
  duration, count and radius and `1 + 0.35 * (accepted copies - 1)` scaling.
  Nonempty modifier selections use bounded accepted copies even when raw
  inventory owns more. Reactions continue through `LayerLibrary.reaction_for` /
  `ReactionDef`.
- Dropped/capped picks cannot contribute to aggregate composer params. Aggregate
  fields are informational; live execution uses per-ID defs and stacks.
- Every side shot owns its resolved plan. Split/reaction/trigger children inherit
  that immutable metadata as applicable, so later shots and swaps cannot change
  old copy scaling or reaction membership. Rail retains its `p.stack` snapshot.
- Existing summaries retain the owned combo/glyphs and append a visible active
  delivery/movement selection.
- `LayerBalance.LIVE_SCALE` remains 0.12, `VOLLEY_GAP` and all caps stay put.
  Family composition never configures Fusion or grants another swap volley;
  `WeaponRack.ELEMENT_BOOST` remains the single 1.65 first-volley handoff.

## Accepted lethal-cause handoff (proposal, not implemented)

Current `LayerSim.note_kill` still uses the latest plan and rail `note_kill`
uses the current raw stack. The new tests' damage sinks only accumulate accepted
amounts; they do not prove lethality or old-slot on-kill ownership.

WI-RUNTIME/WI-RAIL should route a direct fact only after their damage authority
accepts a lethal woven contact. No new EventBus signal is requested. Proposed
cause payload:

```gdscript
{
  "accepted": true, "killed": true, "tick": int,
  "source_id": int, "slot": int, "cause_id": int,
  "at": Vector2, # rail supplies its native Vector3 contact instead
  "composition": immutable_resolved_plan,
}
```

The existing executor cause already owns source/slot/cause identity. Preserve
the launch plan on that cause and offer narrow direct entries such as
`WeavePresenter.note_accepted_kill(system, cause, world)` and
`RailWeaponLayers.note_accepted_kill(r, cause)`. Those entries should execute
`on_kill` triggers only with `cause.composition`, never the active slot's latest
plan/stack. Unattributed generic `enemy_destroyed` events must not be promoted
to proof of old-slot ownership. This handoff requires runtime/rail implementation
and a genuinely lethal regression before kill ownership can be claimed.

## Named checks

1. `tests/weapons/modifiers/test_live_family_composition.gd`:
   `test_selected_family_plan_preserves_authored_copy_scaling_and_beats_max_merge`
   plus real side-shot/damage, chronological fallback, raw-save and old-shot
   ownership assertions.
2. `tests/rearview/test_family_composition.gd`:
   `test_side_and_rail_consume_identical_resolved_plan_and_inflight_stacks`
   with actual side and rail shots/counts/damage, contrasting swaps, retained
   old-shot metadata and exact A/B/A cached object identity; and
   `test_explicit_selected_copies_below_raw_inventory_drive_side_and_rail_damage`
   with one accepted burn/explode copy selected from three raw copies, exact
   trigger damage and live DOT DPS in both spaces.
3. Parent runs existing family composer/catalog, weave, Fusion, rack, charge,
   rearview/rail and full suites. Any obsolete existing assertion is reported
   precisely rather than edited here.

No Godot/import process is run by this worker while the parent leases engines.
Implementation completion is a source handoff, not a claim that GUT/CI passed.
