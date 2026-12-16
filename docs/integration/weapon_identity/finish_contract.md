# WI-FINISH — complete the playable identity program

Owner authorization: 2026-12-16, use Astra subagents, finish remaining work and
open a PR. Another agent owns merging previously unmerged branches. This program
starts from verified `9bfdddc7` in a separate worktree/branch; it does not perform
that merge. The previous no-dispatch direction is superseded for this work.

The expansion contract remains the design, with current implementation evidence
in SCORECARD and WI-EFFECT-AUTHORITY. Preserve classic seeded runs, immutable
launch ownership, existing damage/reward authorities, one executor/composer,
save defaults, 1.65 swap bonus, bounded pools, typing/tunnel/accessibility, and
all platform support. No bulk admission until side/rail capability checks pass.

## Work ownership

Each worker uses an isolated worktree and commits only its owned files. No worker
pushes, merges main, dispatches more workers or edits another lease. Handoffs go
in the named progress note with exact tests/results and integration requirements.
All authors are Astra per the user; tests are verification, not independent
different-model review. Review status must remain explicit in the PR.

### WI-LIFECYCLE — shared runtime and behavior completion

Own `src/weapons/archetypes/` except `archetype_def.gd` and
`archetype_library.gd`; owns all twelve behavior files and `pending_behaviour.gd`.
May add helper scripts/UIDs in that folder. Own new
`tests/weapons/archetypes/test_identity_lifecycle.gd`, new
`tests/integration/test_identity_context_controls.gd`, and
`docs/progress/WI-LIFECYCLE.md`. Existing tests stay read-only.

Finish parked timers, restore/reservation reconciliation, transition/death/close
cleanup and cancellation, and real contextual prism deploy/split and anchor
deploy/collapse controls through existing charge/fire APIs. A restored behavior
must neither replay damage nor silently lose legitimate stored state. Use one
clear player control convention, documented in the handoff. Every identity must
produce real useful behavior through shared executor routes; passive identities
must keep ordinary weapons firing. Catalog admission flags remain off until the
parent integrates P2. Publish all adapter additions in the progress note before
depending on them. Named checks include every identity park/restore/transition,
no stale-output/release replay, contextual real fire/charge input and bounded
damage. Run archetype tests and integration tests.

### WI-RAIL-EXPANSION — matching rail authority

Own `src/rearview/{rail_archetype_space,rail_weapons,rail_weapon_space,
campaign_flight,rear_view_mode,rail_weapon_pool,rail_arsenal_view}.gd`, new
`src/rearview/rail_archetype_operations.gd`, `rail_graze_model.gd` and UIDs,
new `tests/rearview/test_archetype_rail_operations.gd` (+UID), and
`docs/progress/WI-RAIL-EXPANSION.md`. Existing tests stay read-only.

Implement the existing ArchetypeSpace operation/fact contract with real rail
pools, damage, movement, healing, capture/hold/release, unique hostile grazes,
region queries and cause-owned presentation. Reuse shared behaviors; no second
mechanic clock. Preserve weakpoint windows, reflect semantics, immutable launch
ownership and stock gun continuity. All eight P2 named checks in
`expansion_contract.md` apply; run the complete rearview folder. Do not admit
identities or modify the shared catalog. Lifecycle owner may publish additive
API requests; communicate through progress files and parent integration.

### WI-AUDIO-COMPLETE — all-family live layered audio

Own `src/audio/weapon_audio_profile.gd`, `audio_director.gd`, `sfx_mix.gd`, new
audio helper scripts/UIDs, `src/audio/audition/`, new
`tests/audio/test_identity_audio_lifecycle.gd` (+UID), and
`docs/progress/WI-AUDIO-COMPLETE.md`. May amend
`tests/audio/test_audition_plan.gd` only for authored variation/layer vocabulary
parity; retain coverage/strength. Other existing tests stay read-only.

Consume the parent-approved EventBus `weapon_audio_requested(cue: Dictionary)`
fact. Required fields: `archetype_id`, `phase`; optional `slot`, `revision`,
`signature`, `perfect`, `element_ids`, `modifier_ids`. Phases include build,
attack, impact, charge_start, charge_sustain, charge_threshold, release, cancel,
reflect, evolution, synergy and overdrive. No gameplay mutation/RNG in audio.
Resolve actual authored files, mix bounded layers through the existing global
24-voice budget/protected warning tiers, own charge sustain until explicit
cancel/release or existing lifecycle boundaries, deduplicate stage events,
and preserve accepted one-shot pitch/variation determinism. Full live build
metadata and executor emission belong to runtime/parent. Add GDScript audition
parity with corrected Python recipes. Named checks: all twelve live cues load,
real director layered mix stays bounded/protects warnings, sustain stops at all
boundaries without release, denied cues do not advance randomness, variations
and layer mappings match authored manifest. Run complete audio tests. Record
listening separately; metadata/tests do not establish human listening.

### WI-MODIFIER-COMPLETE — transformative composition and lethal ownership

Own `src/weapons/modifiers/`, `src/weapons/layers/`,
`src/rearview/rail_weapon_layers.gd`, `rail_weapon_layer_fx.gd`, new
`tests/weapons/modifiers/test_identity_transformations.gd`, new
`tests/rearview/test_modifier_lethal_ownership.gd` (+UIDs), and
`docs/progress/WI-MODIFIER-COMPLETE.md`. Existing tests stay read-only.

Complete authored family transformation execution and immutable old-slot lethal
trigger ownership in side/rail using accepted real contacts, not global death
signals. Preserve raw inventory, selected caps/tradeoffs and per-ID authored
effects. Publish narrow executor/WeaponSystem/GameWorld hooks for parent to
connect; do not edit shared files. Prove selected transformations change
observable firing/geometry/damage behavior in both spaces, parked/replaced shots
retain launch plan, and lethal triggers apply exactly once with no additional
Fusion or 1.65 grant. Run modifier/layer and relevant rearview checks. Document
remaining integration calls explicitly.

## Parent integration and next wave

Parent owns ARCHITECTURE, BACKLOG, program/QUEUE/SCORECARD, FREEPLAY and finish
progress; shared `event_bus.gd`, `game_world.gd`, `run_controller.gd`,
`run_state.gd`, `world_context.gd`, WeaponSystem/Fire/Build/Rack, upgrade defs/
registry, archetype def/library, acquisition/evolution policy, data definitions/
cards, lab configuration/editor, run variety, UI showcase, art key aliases and
site content counts. Parent wires narrow worker hooks and authorizes further
leases in this contract before edits. P3/P4 and P5 follow successful side/rail
integration; no fake fixture-only acquisition as completion.

Parent may amend exact catalog/admission assumptions in
`tests/weapons/archetypes/test_archetype_executor.gd`,
`tests/weapons/archetypes/test_archetype_library.gd`,
`tests/freeplay/test_weapon_lab_config.gd`, and
`tools/site/test_extract_data.py` for intentionally admitted content, preserving
or strengthening all underlying checks. Additional obsolete assertions require
a written amendment before edits. New P3/P4/P5 tests are the filenames and
behaviors in expansion_contract §§7 P3–P5.

Parent content helpers additionally own `src/run/build_family_selection.gd`,
`tools/finish_identity_content.gd` (+UIDs), six authored transformation upgrade
cards, `tests/run/test_build_family_selection.gd`, and
`tests/freeplay/test_identity_lab_evolutions.gd` (+UIDs). Transformation cards
carry optional `UpgradeDef.modifier_id`; classic draft sampling excludes this
new program content just as it excludes identities. Evolution choices install
real cards only after actual selected-family eligibility, in both campaign and
lab; synthetic/ineligible restore selections must not grant evolved mechanics.

Parent also owns `src/ui/draft_picker.gd` for guarding an ineligible slot before
the picker locks/closes, with new `tests/ui/test_evolution_draft_slots.gd` (+UID).
The evolution offer may be eligible for B while A is selected; Tab must allow
the valid install rather than consuming an invalid choice.

### WI-MODIFIER-WIRING — upstream accepted-fact integration

After WI-MODIFIER-COMPLETE, the same Astra author owns
`src/weapons/weapon_system_fire.gd`, `src/core/game_world.gd`,
`src/combat/combat_kit.gd`, `src/rearview/rail_weapon_fire.gd`,
`src/rearview/rail_weapon_motion.gd`, new
`tests/integration/test_live_modifier_facts.gd` (+UID), and
`docs/progress/WI-MODIFIER-WIRING.md`. Parent pauses edits to these files until
handoff. Implement the narrow lethal/beam/perfect-reflection hooks in the prior
handoff using real authority edges and launch-time frozen plans. Do not edit
the lifecycle worker's WeaponContactFacts or the rail worker's RailWeapons:
publish exact remaining integration requests in the progress note. Named checks
exercise real input/parry, actual beam pulses and root lethality through
GameWorld and native rail helpers, then touched folders. Existing tests stay
read-only. No unattributed global death subscription and no doubled trigger.

### WI-CONTEXT-WIRING — live weapon input and build audio metadata

After WI-LIFECYCLE and WI-RAIL-EXPANSION handoff, the same Astra author owns
`src/weapons/weapon_system.gd`, `src/rearview/rail_weapons.gd`,
its authored `tests/integration/test_identity_context_controls.gd` (+UID), new
`tests/integration/test_live_identity_charge.gd` (+UID), and
`docs/progress/WI-CONTEXT-WIRING.md`. Parent pauses WeaponSystem edits until
handoff. Wire both spaces' consuming charge independently from replacement main fire,
accepted hold/start/stage/release/cancellation, and immutable resolved build
audio metadata using the lifecycle handoff. Preserve compatibility charge and
stock-fire behavior for augments. WeaponSystemFire remains with modifier wiring;
publish exact remaining ordinary-fire and contact calls for that owner.
New tests drive the real PlayerIntent/WeaponSystem path through charge, short
tap, heat denial, modal cancellation and passive ordinary fire. Pending content
may be injected only to test the upstream seam; parent reruns with admission.

Admission verification passed before enabling content: combined archetype/rail
checks **155/155, 13,450 assertions** (`wi-finish-parity.log`). Parent now owns
the catalog's admission flags and moving the eight pending definitions to the
live directory. Authorized existing-test amendments additionally include the
literal Blood Bloom resource path in
`tests/integration/test_weapon_contact_facts.gd`; catalog and lab tests named
above now assert twelve live/zero pending definitions and real eligible
evolution cards rather than the former synthetic provider examples. Their
behavioral assertions remain intact or stronger.

The existing `test_archetype_effect_authority.gd` catalog assertion is also
authorized to move from two admitted to twelve after the P1/P2 pass; preserve
all route/operation/unknown-refusal coverage. Initial expanded verification
exposed only this obsolete admission assertion before timing out during the
large RunVariety seed sweep; repeated immutable catalog loads are now cached.

### WI-LIVE-SEAMS — final upstream integration

The modifier author may now integrate its handoff across WeaponSystem/Fire,
WeaponContactFacts, ArchetypeExecutor/Requests, both ArchetypeSpace adapters,
RailWeapons/Fire/Motion/Pool, CombatKit and GameWorld. Other authors have handed
off these files and parent pauses them. Preserve one frozen launch-plan field,
one accepted lethal edge per root, real beam cadence, namespaced reflection
banking and native motion ownership. Update the existing authored live-modifier
tests and add `tests/integration/test_identity_live_seams.gd` (+UID), with real
parent producer/audio and old-slot root checks. Progress: WI-LIVE-SEAMS.md.
No data/admission/UI/policy changes; parent owns those. ARCHITECTURE receives
the final API summary from this author before PR.

### WI-ACQUISITION-FINAL — real cards, lab and evolution acceptance

Lifecycle author next owns parent-created `src/run/{archetype_admission,
archetype_evolution_policy,build_family_selection,run_variety}.gd`,
`src/weapons/weapon_build.gd`, `src/upgrades/{upgrade_def,upgrade_registry}.gd`,
`src/core/{run_state,run_controller}.gd`, lab config/build editor, BuildShowcase
and DraftPicker. Parent pauses these files. Own all new P3/P4 tests named in the
expansion contract plus `test_identity_lab_evolutions.gd`,
`test_evolution_draft_slots.gd` and WI-ACQUISITION-FINAL.md. Fix actual acquisition
gaps; no synthetic evolved builds as evidence. Old RunVariety's empty-build
coverage test may be amended to count every eligible base/modifier card, with
an additional fixed-seed eligibility matrix proving every evolution appears
only for a correctly equipped selected-family build. Existing non-content
assertions remain. The previously named catalog/lab test amendments remain
authorized. Do not edit shared live-seam files or balance data.

### WI-DEMOS — six reproducible live identity demonstrations

Rail author next owns new `tests/integration/test_six_identity_demonstrations.gd`,
new reusable `tools/weapon_identity_demonstrations.gd` (+UIDs), optional helper
scripts under `tests/helpers/identity_demo*` (+UIDs), and
`docs/progress/WI-DEMOS.md`. Use real admitted lab/config/cards and player intent,
real targets/projectile/reflection/damage authority, no injected behavior or
unearned evolution flags. Six P5 recipes in expansion_contract apply. Record
seed/control/acquisition/effect evidence, including side and rail at least once.
Produce deterministic machine-readable reports and a reusable rendered-demo
entry if practical. Source/runtime bugs outside lease go to parent with a
minimal reproduction. Headless demonstrations do not claim human playtesting.

### WI-CAMPAIGN — uninterrupted acquired/evolved campaign evidence

Audio author next owns new
`tests/integration/test_uninterrupted_evolved_campaign.gd`, helper/scripts
`tools/weapon_identity_campaign_acceptance*.gd` (+UIDs), optional
`tests/helpers/identity_campaign*` (+UIDs), and `docs/progress/WI-CAMPAIGN.md`.
Drive the real main/RunController offers, input, route, tunnel, typing and boss
path using a deterministic pilot. No scripted wins, injected offer/cards,
invulnerability, direct damage or extra starting upgrades. Obtain two evolved
identities in normal play, preserve them through tunnel/swap/save/restore, and
record real boss victory; endless continuation is allowed when more draft
opportunities are required. If a real acquisition/progression bottleneck makes
the contract unreachable, publish causal evidence and the exact producer hook
needed rather than fabricating progress. Capture original baseline-compatible
metrics separately. No production code/asset edits. Parent owns fixes/CI.

### WI-CONTINUE-SHAPE — campaign-discovered lifetime correction

The live-seams author owns `src/components/hitbox.gd`, new
`tests/components/test_hitbox_retirement.gd` and UID, and
`docs/progress/WI-CONTINUE-SHAPE.md`. Seed-40 campaign acceptance found Continue
applying player radius to an already freed shape. Correct the bounded detach /
resize / reattach lifetime without changing combat or campaign rules. Named
tests must prove detach invalidates handles, resizing while detached is safe,
and reattach creates a collidable shape with the latest radius. Reproduce the
real death/Continue path if feasible using a new authored integration test;
RunController and GameWorld remain read-only. Run components and relevant
player/core/integration tests. No existing-test edits or hidden error suppression.

### WI-CLASSIC-SHOP — preserve seeded classic economy

Parent owns `src/run/run_meta.gd`, new
`tests/run/test_identity_shop_policy.gd` (+UID), and the WI-FINISH progress note.
The existing read-only autopilot contract failed seed 1 after content admission;
inspection found the six new modifier cards in classic shop sampling even though
classic drafts exclude them. Keep live campaign transformations available while
classic seeded stock/prices/rerolls match the pre-transformation catalog. Named
checks compare actual generated offers and rerolls against that catalog, then
rerun the unchanged autopilot seed sweep. No existing-test assertion changes.
The same parent shop lease covers real transformation purchase installation and
duplicate/stale-offer rejection before spending scrap: RunState's build install
can reject a card, so shop payment must validate the active slot first.

Parent also owns new comparison artifacts
`docs/integration/weapon_identity/finish_seed{7,7_repeat,11,23}.json` and
`finish_measurements.md`. Run the unchanged observer on the integrated branch
with fresh profiles and compare the frozen reports without rewriting them.
Keep stock-autoplay coverage limits, rail overkill bounds and host timing caveats
explicit; distinguish this from the evolved intentional-player campaign.
Parent may also commit `finish_campaign_seed40.json` from the completed final
campaign driver after the full-family restoration check passes.
Parent owns `docs/integration/weapon_identity/evidence/` for small encoded
screenshots and their import sidecars, so the PR can link observed UI/effect
evidence. Full movies stay in ignored captures with hashes and reproduction
commands in the progress notes.

### WI-IDENTITY-VISUAL — close demonstrated presentation gaps

The demonstration author owns `src/vfx/archetype_weapon_view.gd`, new helpers
under `src/vfx/archetype_*` (+UIDs), the presentation calls only in
`src/weapons/archetypes/horizontal_archetype_space.gd`, new
`tests/vfx/test_identity_effect_presentation.gd` (+UID), and
`docs/progress/WI-IDENTITY-VISUAL.md`. Rendered demos exposed compression,
prism rays and side discharges with insufficient visible identity. Draw bounded,
cause-owned geometry from accepted events, preserving true regions and target
positions. Improve distinguishing constructs where the same primitive hides
their function. No gameplay, damage, clock, audio, asset-folder or seed changes.
Respect Palette, reduced motion and flash reduction. Named checks cover bounded
records, accepted geometry, retirement and accessibility; rerun the six demos
and compare metrics byte-for-byte, then render representative frames.

### WI-FAMILY-RESTORE — preserve the complete selected build

Acquisition author owns `src/core/{run_snapshot,run_state,run_controller}.gd`,
`src/run/build_family_selection.gd`, `src/weapons/{weapon_build,weapon_system}.gd`,
`src/weapons/layers/{weave_mods,weave_presenter}.gd`, new
`tests/integration/test_identity_family_restore.gd` (+UID), and
`docs/progress/WI-FAMILY-RESTORE.md`. The completed seed-40 campaign preserved
required evolution families but lost an incidental trigger family on slot B
immediately after restore. Reproduce and correct the inventory/cache/snapshot
boundary without changing live acquired composition. Validate complete selected
families and resolved per-id counts for active and parked builds, old snapshots,
post-tunnel save, and no mutation of the other slot. The existing authored
`test_uninterrupted_evolved_campaign.gd` may be strengthened to assert complete
family equality; its helper may add bounded observation fields. All original
victory/acquisition/input assertions stay. Rerun targeted/touched tests and
the actual campaign before handoff; no gameplay or balance tuning.

Parent owns `.github/workflows/tests.yml` solely to increase the full-suite
timeout from 40 to 60 minutes: the old Windows suite took 33 minutes and the
new uninterrupted campaign adds more than seven minutes on the measured host.
Coverage remains intact on both platforms.
Parent also owns `tools/release/web_smoke.mjs` to make its browser gameplay
check confirm the new opening weapon modal. Chromium digit events must use
`Digit1` rather than `Key1`; verify decoded screenshots show actual flight and
firing, not just a nonempty canvas with the modal still open. Existing console
and export-path checks remain.

## Completion

All twelve identities and authored evolutions obtainable in campaign/lab;
side/rail operational parity; contextual controls, transformative modifiers and
audio lifecycle wired; six reproducible real-input demos and an uninterrupted
campaign with acquisition/evolution/tunnel/boss/save evidence. Record rendered,
audio-listening, simulation and human evidence distinctly. Run targeted/touched
folders then full clean-profile GUT, audio/site tools and platform CI. Compare
the frozen baseline with reproducible final-run measurements before balance
changes. Open a PR against main with exact evidence and honest review/human
status; do not publish the release draft or merge another agent's work.
