# WI-FREEPLAY — implementation handoff

Contract: `docs/integration/weapon_identity/freeplay_contract.md` and QUEUE.md.
Lease respected: only new `src/freeplay/*`, new `tests/freeplay/*`, this note
and `docs/FREEPLAY.md`. No edits to core/UI/WeaponBuild/WeaponSystem/existing
tests, no commits/pushes/subagents, no Godot/import engine run (parent generates
UID files and runs targeted GUT/CI).

## Published integration API (WI-ACCESS / parent)

All classes are typed GDScript; no node paths or untyped dynamic method
guessing. `WeaponLabConfig.BuildConfig` is the typed build draft used by the
panel, session and parent.

```gdscript
# WeaponLabConfig (RefCounted): catalog + validated two-build config.
var config := WeaponLabConfig.new()   # default builds[0].primary=rail, [1].primary=arc
WeaponLabConfig.weapon_catalog()      # every live WeaponDef from WeaponLibrary
WeaponLabConfig.missile_catalog()     # live MISSILE-kind WeaponDefs
WeaponLabConfig.essence_catalog()     # live FusionLibrary essences
WeaponLabConfig.layer_catalog()       # live LayerLibrary layers + kind/stack caps
WeaponLabConfig.upgrade_catalog()     # live UpgradeDef cards; unsupported archetype cards omitted
WeaponLabConfig.archetype_catalog()   # [] until a live installer provider is set
WeaponLabConfig.set_archetype_provider(callable)  # () -> Array[Dictionary] installed rows only
WeaponLabConfig.clear_archetype_provider()
WeaponLabConfig.validate_build(build) -> Array[String]
WeaponLabConfig.join_errors(errors, separator := "\n") -> String
config.builds[slot].duplicate_config()
config.builds[slot].rules() -> RuleSet   # production cards + sandbox-only primary/missile patches
config.builds[slot].effective_caps() -> Dictionary
config.builds[slot].summary_label() -> String
WeaponLabConfig.weave_preview(build) -> LayerStack
WeaponLabConfig.build_from_config(build, slot) -> WeaponBuild
config.validate() / config.duplicate_config()

# WeaponLabSession (Node, PROCESS_MODE_ALWAYS): add as child of UI/host, then:
var ok: bool = session.attach(world, run, host_control) # world/run injected by parent
session.open_editor() / close_editor() / editor_open() -> bool
session.apply_build(slot, config.builds[slot]) -> Array[String] # [] = applied; closes editor
session.swap_active() -> bool               # real WeaponRack.commit_swap transaction
session.reset_arena()                       # clears transient shots/targets, keeps builds+banks
session.set_scenario(&"durable" | &"group" | &"reflect") -> bool
session.set_safe_mode(enabled: bool)        # default true
session.active_rules() -> RuleSet           # patched rules for active build
session.is_attached() -> bool
session.detach()                            # restores step hook/intent/practice/running/rack/mirror
session.config: WeaponLabConfig
session.safe_mode: bool                     # default true
session.scenario: StringName                # default &"durable"
session.handle_swap_requests := true        # set false if parent routes swap itself
session.build_replaced_handler: Callable    # optional (slot, previous, next) runtime hook
session.panel: WeaponLabPanel
session.targets: WeaponLabTargets           # public range controller (no _targets alias)
session.targets_controller() -> WeaponLabTargets
session.exit_requested                      # EXIT LAB intent -> parent return_to_title + detach
```

### Required parent wiring / ordering

1. Keep the isolated-training/lab lifecycle: fresh temporary `RunState`
   (`meta = null`, `arcade = null`, `variety_seed = -1`), `practice = true`,
   no track/typing/campaign schedule, fixed production ticks. Emit
   `EventBus.run_started` **before** `session.attach` (or at least before
   `WeaveMods` banks are loaded) because `WeaveMods._on_run_started` calls
   `clear_all()`.
2. Typical sequence:
   `world.setup_run(layout, run.rules(), 3, HumanIntent.new(), false, true)`;
   `world.weapon_rack = run.rack`;
   `world.controller.weapons.bind_rack(run.rack, run.run_seed)`;
   `world.begin_sector(stage, run.rules(), run.sector_rng(), 0, null, 0)`;
   add `WeaponLabSession` under UI host; `session.attach(world, run, ui_host)`;
   optionally `session.open_editor()` (or start in play with editor closed).
3. While attached the session owns:
   - `world.step_hook` (bounded target/scenario tick; restored on detach),
   - `world.controller.intent_source` (`LabIntentFilter`: editor neutral-intent
     block + safe-mode vulnerability gate; restored on detach),
   - `EventBus.weapon_swap_requested` (unless `handle_swap_requests = false`),
   - `EventBus.weave_changed` (active build summary line),
   - `world._practice` (defensive true while attached; restored),
   - `world.running`/physics processing and `SceneTree.paused` while editor is
     open (previous values restored on close/detach; closing editor never
     touches another owner's typing modal and never exits lab).
4. Parent must guard all persistence: especially
   `RunController._on_fusion_ignited` (`fusion_discovered`/profile discovery),
   `_record_run`, `_append_history`, `_end_run`, `MetaShell.save_snapshot`, and
   route R/restart/Esc to the lab's own reset/edit semantics while active. The
   lab never writes snapshots/profile/history/unlocks/replay.
5. On `session.exit_requested` (panel EXIT LAB or parent quit path): call
   `session.detach()` synchronously before/with `return_to_title()`; clear
   `EventBus.weapon_lab_active_changed(false)` from the parent. The session does
   not call `RunController.return_to_title` itself.
6. Parent owns the title/pause signals already added by WI-ACCESS-UI:
   `weapon_lab_requested`, `weapon_lab_edit_requested`,
   `weapon_lab_active_changed(active)` (see `access_integration_notes.md`).
   Call `session.open_editor()` on `weapon_lab_edit_requested`.
7. If parent handles Tab itself instead of the session, set
   `session.handle_swap_requests = false` before emitting swap and call
   `session.swap_active()` once (avoid double `commit_swap`).

### Explicit typed archetype provider hook (pending install API)

Current legacy `WeaponDef`s (28) are all catalogued and executable now. Pending
`data/archetypes_pending` definitions are never read or presented. The runtime
executor files on disk as of this handoff (`archetype_executor.gd`,
`weapon_system.gd`) implement Mirror/Solar behaviours but expose no public typed
install/catalog API yet. Therefore `archetype_catalog()` is empty, no archetype
row is shown in the editor, `archetype_*` upgrade cards are filtered from
`upgrade_catalog()`, and any `archetype_id` fails validation with
`unsupported archetype`. When WI-RUNTIME/parent publishes the live
runtime-supported install catalog, call:

```gdscript
WeaponLabConfig.set_archetype_provider(func() -> Array[Dictionary]:
    # only rows whose executor behaviour is installed and playable:
    # {id, display_name, description, evolutions: [{id, display_name, description}]}
)
```

Then the editor shows the typed ARCHETYPE/EVOLUTION fields, supported
`archetype_*` cards appear in upgrade cards, and `build_from_config` calls
`WeaponBuild.set_archetype(id, evolution_ids)`.

## Review corrections (WI-FREEPLAY-REVIEW findings 1–4)

1. **Targets declaration/API.** `WeaponLabSession.targets` is the single public
   `WeaponLabTargets` field; all accidental `_targets` references were removed,
   and `targets_controller()` returns `targets`.
2. **Wrapped auto_fire default.** `LabIntentFilter.auto_fire` now defaults
   **false** and follows the wrapped source: `HumanIntent` uses
   `follow_settings ? Settings.instance().auto_fire : human.auto_fire`; any other
   object contributes `bool(get("auto_fire"))` only when the property exists,
   otherwise manual (`false`). A deterministic `Pilot` without `auto_fire` is no
   longer promoted to autofire; added
   `test_wrapped_pilot_without_auto_fire_property_stays_manual` (with explicit
   charge stages, held fire stays in manual hold and produces no tier-0 stream).
3. **Build object replacement notification.** Replacing a slot still creates a
   fresh `WeaponBuild` without forging `identity_revision`. The session now has
   the typed `build_replaced_handler: Callable = Callable()` hook invoked as
   `(slot: int, previous: WeaponBuild, next: WeaponBuild) -> void` **after**
   `run.rack.slots[slot]` points at `next`, for both active and parked applies
   (initial `attach` installs fresh lab slots without replacement notices).
   Until the runtime owner publishes the API below, the handler is unset and no
   dynamic method guessing occurs; legacy WeaponDefs have no executor state.
4. **Active and parked replacement lifecycle.**
   - Active apply: handler fires for slot, then `_sync_live` rebinds rules/bar/
     Fusion/Weave, cancels charge, clears player/enemy bullets, missiles,
     ripples, payloads and Weave shots. New tests
     `test_active_slot_replacement_notifies_hook_and_clears_transients` checks
     the hook, equal numeric identity revisions on distinct build objects, and
     cleared transient state.
   - Parked apply: handler fires for parked slot; the active build object,
     live primary gun and existing active bullets are preserved; live charge/
     beams/accent are dropped (`_stop_live_charge`) before resuming; panel Apply
     closes the editor and unpauses; a later swap activates the fresh parked
     build without another replacement notice. New test
     `test_parked_slot_replacement_notifies_hook_and_keeps_active_gun`.
   - Parent wiring once available:
     `session.build_replaced_handler = Callable(world.controller.weapons, "replace_build")`.

### Exact runtime-owner API requested (not edited from this lease)

The current `ArchetypeExecutor._configure(slot)` skips when
`_configured_revisions[slot] == build.identity_revision` and
`_configured_ids[slot] == build.archetype_id`; a fresh object with equal
identity fields is therefore indistinguishable, and parked replacement cannot
retire that slot's old behaviour/captures/causes. Please publish (in
`runtime_contract.md` / runtime files):

```gdscript
# src/weapons/archetypes/archetype_executor.gd
## Explicit replacement for one slot's build object. Called AFTER
## rack.slots[slot] has been assigned `next`. Must be a no-op when
## slot is out of range or previous == next.
func replace_build(slot: int, previous: WeaponBuild, next: WeaponBuild) -> void

# src/weapons/weapon_system.gd (typed proxy for callers/session)
func replace_build(slot: int, previous: WeaponBuild, next: WeaponBuild) -> void:
	archetype_executor.replace_build(slot, previous, next)
```

Required semantics of `ArchetypeExecutor.replace_build`:

- Retire every entry in `_causes` owned by `slot` (`retire_cause(cause_id,
  &"build_replaced")`: releases its budget secondary reservation and erases
  its presentation). If live attributed bullets from that slot must be removed
  too, expose/use a bullet-field owner retirement for that slot (today
  `BulletField.remove_where` can be used by the runtime owner; do not remove
  the other slot's bullets).
- Drop pending owned output/state for `slot` only: park/release the old
  behaviour with `&"build_replaced"` (do not call hard-reset `on_swap` on the
  other slot), clear old pending outputs/charge stage/context for that slot,
  and drop `_behaviours[slot]` (or force a fresh instance) so the next
  `_configure(slot)` constructs a new behaviour from `next`, applies `next`'s
  evolutions, restores `next.mechanic_state` only when `_needs_restore` is set,
  and resets the slot's configuration cache (ideally track build object
  identity in addition to revision/id). Re-seed only that slot's RNG from the
  rack's bound run seed if replacement means a new run-state identity.
- Preserve the other slot's behaviour, evolution state, causes, captures and
  continuous output, the shared rack mechanic clock, shared budget history and
  `space.close` ownership. Do not change `previous.identity_revision`.
- `WeaponSystem.cancel_charge(&"swap")`/park semantics remain unchanged;
  replacement is distinct from a normal rack swap.

## Implementation notes

- **No synthetic campaign ids:** primary/missile are applied through temporary
  `UpgradeDef` patches fed to `RuleSet.apply` inside `rules_for`; they never
  enter `WeaponBuild.upgrade_ids` or any save. `build_from_config` references
  shared `UpgradeDef` resources read-only and copies all id arrays.
- **Per-slot ownership:** applying replaces only `run.rack.slots[slot]` with a
  fresh `WeaponBuild`, then `WeaponRack.rebind(run)`. Parking/active other slot
  and shared resources are untouched. Active applies sync rules, bar main/
  missile levels, `FusionCore.adopt/observe`, `WeaveMods` bank, `upgrades_changed`
  and presenter cache, then clear transient shots.
- **Real swap:** Tab emits `EventBus.weapon_swap_requested` from
  `PlayerController` -> session calls `WeaponRack.commit_swap`, rebinds, binds
  rack with run seed, applies entering rules/bar, observes the entering Fusion
  identity after `adopt`, clears only the Weave presentation cache (old shots
  keep their resolved plans), and re-emits `upgrades_changed`. Fusion/Weave
  selections persist per slot across swaps without duplicate layer/bank
  ownership. While the editor is open the explicit SWAP ACTIVE button uses the
  same real swap transaction (paused cooldown reset only for that explicit
  compare click); Tab only moves focus and never swaps.
- **Wrapped intent fidelity:** `LabIntentFilter` mirrors `auto_fire` from the
  wrapped source (`HumanIntent` settings/manual flag or an explicit `auto_fire`
  property); a property-less deterministic pilot remains manual. It copies all
  `PlayerIntent` fields unchanged so F/E/Tab/Q/Z etc keep working.
- **Safe mode / real parry:** safe mode keeps the ship invulnerable to ordinary
  hits, but when a real parry window is armed (or about to arm this tick) and a
  cancellable bullet is within `CombatKit.PARRY_REACH`, the filter opens the
  real vulnerable contact path for that tick and gives a temporary one-point
  shield guard against a stray same-tick hit; the next non-open tick removes
  it. `GameWorld`/`CombatKit.resolve_parry` produces genuine parry/reflect/
  perfect facts and return shots. Turning safe mode off restores normal
  vulnerability. Editor open cancels charge/beams and consumes key/joy input;
  close re-synchronises `HumanIntent` held-key state and clears buffers, then
  arms a per-action release gate: any gameplay action still physically held at
  close stays suppressed until released, so held Tab/F/Space cannot become
  fresh swap/charge/fire input on the first tick after editing.
- **Bounded range:** durable target (1), respawn group (3, independent timers),
  reflect scenario (1 durable target + up to 3 real `ProjectileClass.REFLECTABLE`
  `enemy_round` bullets). Targets are real `Entity`/`Health`/`Hitbox` enemies via
  `GameWorld.spawn_extra` with held mover and contact damage disabled. Reset
  clears bullets/missiles/ripples/beams/Fusion payloads/Weave shots/charge and
  respawns the scenario, keeping builds/banks/active slot.
- **UI:** programmatic 1280x720 overlay matching `WeaponLabPanel` section rects
  (header/editor/detail/footer, all checked inside view and non-overlapping via
  `WeaponLabPanel.layout_fits()`). Editor rows open an inline scrollable option
  list (`WeaponLabBuildEditor`); single fields close on choice, multi fields
  stay open with `[x]` markers and cap messages. Keyboard (1/2, arrows/WASD,
  Enter/Space, Esc, Tab focus), raw gamepad d-pad/A/B/Y (project `ui_accept`/
  `ui_down` are keyboard-only) and mouse buttons/backdrop are supported.
  Dropdown backdrop/outside clicks close the dropdown without triggering
  Apply/Swap/Reset/Exit; Esc closes dropdown first, then editor (never exits
  lab). EXIT LAB is the only exit intent.

## Files added (no UID files generated by this worker)

- `src/freeplay/weapon_lab_config.gd`
- `src/freeplay/weapon_lab_targets.gd`
- `src/freeplay/weapon_lab_session.gd`
- `src/freeplay/weapon_lab_build_editor.gd`
- `src/freeplay/weapon_lab_panel.gd`
- `tests/freeplay/test_weapon_lab_config.gd`
- `tests/freeplay/test_weapon_lab_session.gd`
- `tests/freeplay/test_weapon_lab_panel.gd`
- `docs/FREEPLAY.md`
- `docs/progress/WI-FREEPLAY.md` (this note)

## Named checks present

Config (`tests/freeplay/test_weapon_lab_config.gd`):
`test_catalog_enumerates_every_live_weapon_def`,
`test_pending_and_uninstalled_archetypes_are_never_offered`,
`test_live_archetype_provider_is_the_only_operational_source`,
`test_default_builds_are_rail_and_arc`,
`test_invalid_ids_fail_predictably`,
`test_caps_follow_effective_rules_and_cards`,
`test_sandbox_rule_patches_never_enter_build_upgrade_ids`,
`test_build_from_config_copies_selections_and_preview_matches`,
`test_weave_layer_caps_and_standalone_layer_toggle`.

Session (`tests/freeplay/test_weapon_lab_session.gd`):
`test_attach_defaults_to_rail_a_and_arc_b_and_durable_target`,
`test_invalid_apply_fails_without_touching_config_or_live_gun`,
`test_apply_does_not_mutate_shared_resources_or_the_parked_slot`,
`test_two_visibly_different_primaries_fire_and_swap_through_the_rack`,
`test_fusion_and_weave_selections_survive_swap_without_duplicates`,
`test_reset_clears_transient_shots_and_keeps_selected_builds`,
`test_range_ticks_stay_bounded_across_scenarios_and_resets`,
`test_safe_mode_lets_incoming_shots_pass_without_killing`,
`test_incoming_shots_can_be_really_parried_through_vulnerable_contact`,
`test_editor_blocks_live_input_until_closed`,
`test_editor_closing_keeps_charge_cancelled_and_apply_resumes`,
`test_exit_request_is_explicit_and_detach_restores_world_hooks`,
`test_held_gameplay_input_at_editor_close_is_gated_until_released`,
`test_active_slot_replacement_notifies_hook_and_clears_transients`,
`test_parked_slot_replacement_notifies_hook_and_keeps_active_gun`,
`test_wrapped_pilot_without_auto_fire_property_stays_manual`,
`test_wrapped_source_with_explicit_auto_fire_property_keeps_it`.

Panel (`tests/freeplay/test_weapon_lab_panel.gd`):
`test_panel_layout_fits_1280x720_and_starts_with_rail_and_arc`,
`test_edit_a_b_buttons_are_separate_from_swap_active`,
`test_keyboard_pad_and_mouse_edit_the_pending_draft_then_apply`,
`test_dropdown_caps_and_validation_gate_apply`,
`test_closing_dropdowns_and_editor_never_fires_swaps_restarts_or_exits`,
`test_keyboard_and_gamepad_focus_survives_dropdowns`,
`test_scenario_safe_and_reset_buttons_emit_intents_only`.

## Verification boundary — source complete, engine pending

All source, docs and tests above are complete as a source handoff, including
the bounded WI-FREEPLAY-REVIEW corrections (targets declaration, wrapped
`auto_fire` manual default, active/parked replacement hook + tests, runtime
`replace_build` API proposal). Static gdtoolkit parsing of all eight new `.gd`
files succeeds. This worker did **not** run Godot, import, GUT, rendered UI
inspection or human play, per lease. Parent must: generate .uid files for the
new `.gd` files; run
`tools/run_tests.sh -gselect=test_weapon_lab_config.gd`,
`-gselect=test_weapon_lab_session.gd`, `-gselect=test_weapon_lab_panel.gd`,
then affected weapons/core/ui/tutorial suites; integrate WI-ACCESS real-main
title entry/profile isolation/return-to-campaign tests; inspect the rendered
1280x720 editor; and perform real human freeplay experimentation. Any engine
parse/runtime or test failure should be reported back to this worktree; no
completion claim is made beyond source + tests + handoff.
