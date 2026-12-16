# WI-RUNTIME — implementation handoff

## Contract and lease

Implementing runtime_audit.md §9 WI-RUNTIME with the QUEUE amendment: real
Mirror/Solar draft acquisition, independent two-slot builds and swaps, one
bounded executor in horizontal play, actual reflection/charge/damage facts,
old-save defaults and meaningful new integration tests. No EventBus signals,
new autoload, FamilyComposer/Weave max-merge change, commits, pushes, subagents
or Godot/import processes. Parent owns ARCHITECTURE/BACKLOG/SCORECARD and the
first engine pass.

Published the rail-facing direct API early in
`docs/integration/weapon_identity/runtime_contract.md`.

Small lease clarifications found during source inspection:

- Added `src/weapons/archetypes/archetype_space.gd` + UID as the minimal shared
  direct adapter base. This avoids making the rail adapter inherit or emulate
  the horizontal class and does not add a second mechanic implementation.
- The run/save file is confirmed as `src/core/run_snapshot.gd`.
  `src/rearview/run_snapshot.gd` is the unrelated single-use tunnel return
  payload and remains with WI-RAIL.

## Preserved concurrent work

`src/core/run_controller.gd` already contains the reviewed Cel Shock fix from
`b2fe7656`: `_begin_sector()` calls `_set_typing_modal(false)`. Keep that call.
Other workers' BACKLOG, audio production, baseline and audit files are read-only
to this package. WI-COMPOSE owns the cached family resolver implementation;
this package exposes only the build-revision/cache input boundary documented in
the runtime contract.

## Implemented

- Read required architecture/backlog, BB integration/campaign/rail/audio
  reports, PROGRAM/QUEUE and runtime/modifier/audio audits.
- Added non-stackable Mirror/Solar UpgradeDefs with `weapon`/`archetype` tags
  and no RuleSet effects. Normal varied drafts inject Mirror in sector 0 and
  Solar in sector 1 after the existing seeded draws, preserving the first
  weapon card and RNG consumption. Active and parked draft installs set only
  the selected build; Tab still uses the single real rack swap transaction.
- `WeaponBuild` now owns validated archetype/evolution ids, modifier picks,
  versioned mechanic state, identity/composition revisions and a nonserialized
  family-plan cache. Old saves default to empty identity/state. `WeaponSystem`
  exposes the active revision/plan input/cache for WI-COMPOSE without changing
  WeaveVolley or its max-merge behavior.
- `WeaponRack` owns the monotonic fixed mechanic clock and save handler.
  `src/core/run_snapshot.gd` adds optional executor state at version 1.
  Restoring reconciles reservations against serialized pending work rather
  than transient bullets, and a WeakRef prevents the rack/executor callback
  from forming a RefCounted ownership cycle.
- Added `ArchetypeExecutor`, `ArchetypeSpace`, `HorizontalArchetypeSpace` and
  `ArchetypeWeaponView`. One executor configures existing Mirror/Solar
  behaviours per slot, drains their differing output APIs, routes accepted
  budget events, tracks 64 attributed causes and keeps deferred events on
  their original tick/slot. Only the active behaviour ticks.
- The primary archetype replaces the stock main volley rather than adding a
  second gun. Existing missiles and swap-boost/Fusion/Weave paths for ordinary
  weapons are unchanged. Archetype shots/effects make no Fusion or Weave
  reports and no additional swap grant.
- BulletPool adds lifetime serials, per-shot damage/cause metadata and
  exactly-once retirement on every removal path. `CombatKit.resolve_parry`
  reports only the actually removed reflected projectile, including its stable
  id/class/position/velocity/perfect tick. Mirror captures that row once and
  releases attributed counters through the existing player pool.
- ChargeWiring stages reach the active behaviour. Solar consumes the real
  staged release before the legacy compatibility volley, spends staged heat
  once, can reach stage 3, and returns to stage 0 after release/cancel.
  Swap/modal/typing/pause/tunnel/sector cancellation emits no release. Parking
  cancels Solar continuous output without invoking either behaviour's
  hard-reset `on_swap`; Mirror storage and one clock survive.
- Horizontal targets use sorted real Hitboxes. Direct Solar and pooled Mirror
  contacts share `GameWorld.damage_archetype`, which applies global/Overdrive/
  hitbox multipliers once and returns accepted HP loss/kill/contact/overkill.
  Mirror aggregate volleys and Solar spawn requests never deal a second hit.
  Accepted hit/kill callbacks retain the original slot/source/effect ancestry.
- Presentation is bounded: existing BulletField MultiMeshes for Mirror shards
  and one fixed 16-record Node2D for Solar beams/charge/capture accents using
  SkinLibrary keys. Mirror causes retire from their actual side/rail pool, not
  from a clock while that pool is suspended.
- Published the stable direct adapter/executor API, snapshot schema, composition
  boundary and semantic sound hook names in `runtime_contract.md`. No EventBus
  signals or audio players/loops were added.

## Named tests added (7 + 7, plus six review regressions)

- `tests/weapons/archetypes/test_archetype_executor.gd`: all seven audit §9
  executor names, including real Mirror/Solar output routing, damage-once,
  deterministic deferral/release, swap/clock and JSON snapshot behavior.
- `tests/integration/test_weapon_identity_campaign.gd`: all seven campaign
  names. The fixtures use actual main.tscn draft signals, parked install, rack
  swap, timed parry, CombatSpace projectile HP loss, staged overload HP loss,
  cancel paths, outer save/restore and campaign tunnel entry/return.

## Verification performed here

- Godot 4.8 syntax parser (`/tmp/opencode/rail-gdtoolkit/bin/gdparse` with its
  PYTHONPATH): all owned source files and both new test files parse cleanly.
- `git diff --check` over this lease: clean.
- gdlint over the new/owned archetype modules/tests: only the pre-existing
  `EffectBudget.submit` max-returns warning remains; new line-length findings
  were corrected.
- Confirmed all 14 required test function names exist and all new scripts/tests
  have UID sidecars.

**No Godot engine, import or GUT process was run, per dispatch. No test is
claimed passing yet.** No commits, pushes or subagents were used.

## Independent-review correction pass

Addressed `WI-RUNTIME-REVIEW.md` and the first wrapper log without expanding
scope or editing other owners' rail/composer/audio/freeplay files:

- `RunSnapshot.capture` now refreshes executor state before serializing build
  rows; restore uses the executor state array authoritatively. Added a real
  two-successive-save regression with a changed Mirror store.
- RNG state is decimal text in JSON, preserving int64 exactly and the next
  random draw; early numeric values still load. Added a >53-bit state/replay
  regression.
- Classic `WeaponBuild`s restore explicit modifier picks even with no
  archetype. Added a classic round-trip regression.
- A genuinely different rack now closes/replaces all transient runtime state
  and detaches its old save callback before restore, even if revisions match.
  Same-rack rebinds remain lossless. Added a different-rack/same-rack regression.
- Restored the original four-argument `BulletField.spawn` signature. Attributed
  output uses `spawn_attributed` plus a private helper, so the existing
  `RailWeaponPattern.spawn` override matches again. Ordinary bullet add/remove/
  hit paths no longer clone empty cause dictionaries.
- The campaign fixture no longer makes the pilot invulnerable (which correctly
  skipped parry), so the actual reflected-shot path executes.
- Verified unchanged `MirrorEngineBehaviour._add_echoes`: two captures from two
  families correctly produce two counters + two echoes. Updated the fixture to
  four outputs/reservations and changed strict float time equality to a small
  tolerance. No behaviour module or existing test was edited.

The composer line-91 failure remains with WI-COMPOSE. Audio hook warnings in
this wrapper came from excluding the active audio lease; the documented
semantic contract is unchanged. No engine/import/cache work was performed in
this correction pass; parent owns the rerun. Post-correction gdparse passes,
focused gdlint is clean, and `git diff --check` passes.

Follow-up consumer boundary: added `ArchetypeExecutor.replace_build` and the
`WeaponSystem.replace_build` proxy for WI-FREEPLAY's post-assignment callback.
Equal-id/equal-revision replacement now retires only the old slot's live causes
and ready/deferred events, then restores the new object without resetting the
clock/space or other slot. Same-object calls are no-ops. Owner generations stop
late contacts from proccing the replacement, and horizontal retirement removes
stale live bullets. Active/parked regressions include deferred facts and the
public `note_accepted_contact` API now used as the typed rail handoff; the old
private alias retains its guard for compatibility. Contract and six total
review regressions are included. No consumer files were edited.

**Core lease released for WI-ACCESS equip/lab lifecycle.** WI-RUNTIME retains
only the archetype executor and its new-test correction lease for parent-reported
failures. Static parsing, focused lint and diff checks are clean; parent owns the
engine rerun.

## Parent / remaining proof

1. Parent runs the centralized import and first-pass targeted tests, returns
   failures, then runs existing archetype/rack/charge/reflection/rearview/audio/
   snapshot/sim suites and CI. Engine caches remain exclusive to their owners.
2. WI-RAIL binds this same executor through `RailArchetypeSpace`; this package
   does not claim rail execution or full campaign acceptance yet. The campaign
   test checks store/clock continuity through the existing tunnel path without
   pretending that adapter has landed.
3. WI-AUDIO resolves the documented semantic hooks through AudioDirector and
   owns bounded profiles/loop retirement. Listening and human play evidence
   remain unknown until observed.
4. Full twelve-archetype content/evolution admission, measured balance and the
   uninterrupted acquisition/route/tunnel/boss demonstration remain program
   work, not claims of this first-pair package.
