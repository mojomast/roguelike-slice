# WI-LIVE-SEAMS — integration author

Lease: finish_contract.md, base `58aa3a03`. Helper reserved before coding:
`src/weapons/archetypes/identity_launch.gd` (+UID). This supersedes remaining
hook requests in WI-MODIFIER-WIRING, WI-CONTEXT-WIRING and WI-RAIL-EXPANSION.

## Architecture handoff for parent

* The frozen `WeavePresenter.resolved_plan` reference is `plan` on native and
  archetype runtime causes. `IdentityLaunch` keeps per-slot and bounded
  owner-tick references for the executor, outside EffectEvent serialization.
  Output pools and capture/release metadata retain the same reference through
  delayed contact. Existing replacement retirement and generation guards apply.
  Native side shots, missiles and ripples all use `WeaponContactFacts.apply`
  at the live HP edge. Native rail uses only `RailWeapons.hurt(..., launch)`;
  `_fire_launch` stamps rows, `motion_launch` scopes fragment inheritance to
  the moving row, and acquisition/retirement clear composition metadata.
* `ArchetypeExecutor.note_accepted_contact(..., launch = {})` routes an accepted
  positive generation-zero lethal result once through the originating space's
  `note_root_kill`. Its `native_position` is a runtime result field, Vector2
  from `GameWorld.damage_archetype`, Vector3 from `RailArchetypeSpace.apply_damage`.
  The optional direct GameWorld launch-plan entry remains for standalone root
  callers; executor paths pass no plan to that immediate entry. Ordinary roots
  report executor contacts without the extra launch argument because their
  respective native damage authorities already forwarded any lethal contact.
  Woven lethals keep the existing LayerSim/RailWeaponLayers edge. No second
  Fusion report, global death subscription, bonus, clock or budget.
* `WeaveCharge.beam_dt` admits one native sample per positive firing interval,
  before origin iteration, using integrated damage. Rail perfect refunds consume
  the deduplicated namespaced reflection after projectile removal, before the
  capture queue, preserving the existing campaign score. A tunnel entered before
  any side tick now binds the real presenter even for modifier-only builds.
* An installed nonempty named combo change queues one `synergy` fact at the
  active build tick, following the build audio edge. `modifier_ids[0]` selects
  the authored combo variation. Per-slot deduplication survives changing space.
  `AudioDirector` remains the only consumer producing the Overdrive finale from
  `overdrive_finished`. No activation or duplicate finish producer was added.

## Verification and failures

Godot 4.8 stable, tools/run_tests.sh, isolated `XDG_DATA_HOME` under
`/tmp/opencode/wi-seams-user`:

* `-gselect=test_live_modifier_facts.gd`: **4/4, 47 assertions**. Initial old
  fixture assumed no inherited gun cooldown and stepped the horizontal world
  while a native rail cause owned contact. It now waits for real input fire and
  resolves tunnel contacts before resuming horizontal time.
* `-gselect=test_identity_live_seams.gd`: **5/5, 78 assertions**, including both
  missile and ripple parameters. Initial test used one capture instead of the
  full six needed by Silver Eventide, and exposed the first-tunnel modifier-only
  presenter binding bug. Final tests use six actual perfect parries per view,
  evolved Mirror Lance launch and lethal contact after a swap, exact ring count
  and plan identity, real beam primary and named combo producer cues, rail bank
  spend/refusal with +100, delayed native contacts and pool teardown. Production
  admission and controllers throughout; no behaviour injection.

### Fresh-profile folder check

`ce3b46a9`, `XDG_DATA_HOME=/tmp/opencode/wi-live-seams-final-user`,
`tools/run_tests.sh -gdir=res://tests/weapons,res://tests/rearview,res://tests/core,res://tests/integration,res://tests/audio,res://tests/combat`:
**811/811 passed**, 173 scripts, 30,746 assertions, 148.756 s, exit 0.
`/tmp/opencode/wi-seams-folders.log` includes both named scripts; no script,
parse, compile, failed-load or skipped diagnostics. Godot still reports the
known two ObjectDB instances and one resource in use at shutdown. Scoped
`git diff --check` passed. Parent owns the architecture edit, independent
review, campaign, human listening and platform CI evidence.
