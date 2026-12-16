# WI-COMPOSE — implementation handoff

Status: **shared live composition implemented; parent Godot/GUT/CI validation
pending**. Contract and stable runtime/rail APIs:
`docs/integration/weapon_identity/composition_contract.md`.

## Independent-review MUSTFIX response

Addressed `WI-COMPOSE-REVIEW.md` without core/runtime-owner edits:

1. **Canonical legacy key.** `WeaveVolley.selection_key()` now tags empty picks
   `legacy` and nonempty picks `explicit:<canonical params>`; both resolver and
   presenter use it (`weave_volley.gd:48-62`, `weave_presenter.gd:91,130`). The
   resolver no longer keys an empty-picks plan by the substituted bridge picks.
   The real rack regression now performs A/B/A and uses `assert_same` for the
   returned plan and a repeated lookup
   (`tests/rearview/test_family_composition.gd:189-199`).
2. **Accepted copies, not raw selected execution.** Plans preserve raw
   `stack_counts` but add separate `element_copy_counts` and
   `trigger_copy_counts`. Empty/legacy picks derive these from raw inventory;
   nonempty picks copy the composer's bounded stacks
   (`weave_volley.gd:39-46`). `ResolvedWeave.copy_count()` is the shared policy
   (`resolved_weave.gd:15-27`), used by side `LayerSimFx` and the narrowly leased
   `RailWeaponLayerFx`. Ordinary rail elements/triggers pass launch composition;
   `p.stack` remains raw launch inventory.
3. **Reduced-copy differential.** The new
   `test_explicit_selected_copies_below_raw_inventory_drive_side_and_rail_damage`
   selects one burn/explode copy from three owned copies. It checks exact 2.8
   accepted trigger damage and 3.2 live burn DPS in both spaces, actual shots and
   contact damage, and unchanged three-copy raw inventory.
4. **Kill ownership remains unclaimed.** The damage fixtures are nonlethal amount
   sinks. Side latest-plan and rail current-stack `note_kill` paths are explicitly
   documented as unproven. `composition_contract.md` now proposes a direct
   accepted-lethal-cause payload carrying immutable launch composition for
   WI-RUNTIME/WI-RAIL. No core edit, inferred kill fact or ownership claim was
   added.

Static GDScript parser/lint evidence is below; parent must execute these new
assertions on the combined runtime snapshot.

## Done

- Made `WeaveVolley.resolve()` the single FamilyComposer-backed boundary for
  legacy/manual, side-presenter and native-rail volleys. `plan()` remains the
  compatible legacy entry point; `arm()` keeps the existing logical-shot API.
- Added `LegacyLayerBridge`: raw v1 LayerStack order becomes chronological
  priority (first acquired delivery/movement wins), never an alphabetical active
  winner. Movement-mapped patterns supply their own delivery profile when no
  separate delivery exists. Raw inventory and `LayerStack.to_dict()` are not
  changed.
- Preserved selected LayerDef delivery values, copy-adjusted count/spread,
  behavior counters and the existing live caps (5 shots, split 3, chain 4).
  Elements/triggers execute independently from LayerLibrary/ReactionDef with
  per-ID `1 + 0.35 * (copies - 1)` scaling; informational aggregate params no
  longer include dropped IDs or excess copies.
- Expanded composer output with the previously missing live arming fields and
  per-ID parameter maps. Reaction lookup now uses `LayerLibrary.reaction_for`
  rather than the duplicate ID table.
- Added deeply read-only resolved plans and a `WeavePresenter` cache keyed by
  stack content, canonical pick params and build revision. The presenter reads
  the concurrent runtime owner's actual `WeaponBuild.revision`,
  `modifier_picks`, `cached_family_plan()` and `cache_family_plan()` directly.
  Modifier-only revisions also re-announce the existing weave summary.
- `WeavePresenter.note_shot` uses the cached plan. `RailWeaponLayers.volley`
  accepts an optional resolved plan and otherwise consumes that same side
  presenter cache against `r.weave`; there is no rail composer or second clock.
- Every side `WeaveShot` owns its launch plan. Element/trigger scaling, DOT
  racks, reactions, split children and trigger children receive that immutable
  composition instead of borrowing the newest `_stack`. Rail continues to use
  its established `p.stack` snapshot and child inheritance.
- Existing weave summaries retain owned combo/glyphs and append
  `[Active: delivery + movement]`. LIVE_SCALE 0.12, volley gap, pool/proc caps,
  Fusion separation and the single 1.65 swap counter are unchanged.
- Added the two audit-named differential files and UIDs:
  - `tests/weapons/modifiers/test_live_family_composition.gd`:
    `test_selected_family_plan_preserves_authored_copy_scaling_and_beats_max_merge`
    and an old/new in-flight ownership test. These fire real side shots, check
    five-shot capped builds with different authored speed/life, actual contact
    damage/reaction/DOT values, raw v1 round trip, and child copy ownership.
  - `tests/rearview/test_family_composition.gd`:
    `test_side_and_rail_consume_identical_resolved_plan_and_inflight_stacks`.
    It uses actual `WeavePresenter.note_shot`, a real `WeaponRack.commit_swap`,
    and the production rail fallback with no explicit plan argument. Old and new
    five-shot volleys stay live, retain old/new burn multipliers, and produce
    actual accepted side and rail damage.

## Parent engine feedback — first combined wrapper

Parent log `/tmp/opencode/wi-runtime-compose-first.log:153-158` collected the new
side file and reported 1/2 passing: the in-flight ownership test passed, while
the selected-family test failed at former line 91 with lightning aggregate count
**actual 8 vs incorrectly expected 9**. This was an assertion error, not a live
count defect: `FamilyComposer.TRIGGER_ADD_CAPS.count` intentionally caps the
informational aggregate at 8. The owned test now expects 8 and separately checks
the authored live lightning count of 3, three accepted copies, and the live 1.7
copy multiplier. No production balance/cap was changed.

The same log starts with `RailWeaponPattern` failing to override the runtime
owner's current `BulletField.spawn(BulletDef, Vector2, Vector2, int, float,
Dictionary) -> bool` signature, cascading through rail script loading. Parent has
routed that repair to the runtime owner. No rail failure diagnosis or pass is
claimed here, and no other owner's file was edited. Cache-key and selected-count
source corrections remain pending the meaningful combined differential rerun.

## Static validation performed

No Godot engine, import or GUT process was started while the parent leases the
engines. Using the cached GDScript 4.8 toolkit only:

- `gdparse` passed for every modified/new GDScript and both new tests.
- `gdlint` passed with `Success: no problems found` for the same scoped files.
- Scoped `git diff --check` passed.
- Source review found no existing test assertion that explicitly requires the
  old max/OR planner or exact presenter summary text. No existing test was
  edited, and no precise obsolete assertion is currently known. This is not a
  substitute for the parent run.

## Parent checks required

Run the two new files, then the existing composer/catalog, weave, Fusion, rack,
charge, rearview/rail and full suites. In particular:

- `tests/weapons/modifiers/test_live_family_composition.gd`
- `tests/rearview/test_family_composition.gd`
- `tests/weapons/modifiers/test_family_composer.gd`
- `tests/weapons/modifiers/test_modifier_catalog.gd`
- `tests/weapons/test_weave.gd`
- `tests/weapons/test_fusion.gd`
- `tests/weapons/test_weapon_rack.gd`
- `tests/rearview/test_rail_weapons.gd`

Return any parse/type/test failure with the exact assertion; do not edit an
existing expectation without a parent contract decision. Parent also owns real
campaign/tunnel evidence and CI.

## Explicitly left / boundaries

- `src/rearview/rail_weapons.gd` remains unedited under the lease. Its direct
  rail `weave_changed` emission still labels only `weave.compact()`. The exact
  one-line WI-RAIL handoff to `WeaveVolley.summary(...)` is documented in the
  composition contract. Side announcements and the tested rack handoff already
  include the active family.
- Generic trigger/transformation execution and the twelve named synergy rows
  remain deferred until authoritative accepted-fact/effect-executor inputs
  exist. No modifier-family data or fake event handlers were added.
- No WeaponBuild/Rack/System/RunController/GameWorld, existing test, Fusion,
  modifier data, campaign/typing, balance, audio or baseline file was edited by
  this worker. Concurrent runtime changes were read only for API alignment.
- No commit, push or subagent was used. Other uncommitted audio/runtime/
  baseline/program work is preserved.
