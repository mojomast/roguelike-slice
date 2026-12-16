# WI-CONTEXT-WIRING — author handoff

Lease: `finish_contract.md` WI-CONTEXT-WIRING. Astra author; independent review pending.

## Coordination with WI-MODIFIER-WIRING / parent

- WeaponSystem and RailWeapons own `note_primary_fire` for accepted native
  non-beam primary volleys. Do not call it again for options, auxiliary guns,
  child hits or woven volleys. Beam owner: after the `beam_dt` gate accepts a
  positive **damage** dt and before looping origins, call
  `system.archetype_executor.note_primary_fire(w.damage * damage_dt, true)` or
  `r.world.controller.weapons.archetype_executor.note_primary_fire(w.damage * damage_dt, true)`
  exactly once. Never pass full DPS per frame or use spark/visual cooldown.
- This lease removes `layers.note_kill` and forwards confirmed native rail
  root lethals in `RailWeapons.hurt` using immutable `launch.plan` and `look`.
  Do not repeat this in RailWeaponFire/Motion. Keep `r.motion_launch = p.launch`
  around the actual projectile step per WI-RAIL-EXPANSION. Woven lethals are
  already owned by `RailWeaponLayers.hurt`.
- For horizontal native roots, `WeaponSystem.weapon_cause` carries the frozen
  `plan`. Parent / contact owner: at the existing accepted HP edge in
  `WeaponContactFacts.apply`, on a real kill with `cause.has("plan")`, forward
  `system.weave_sim.note_accepted_kill(world, at, cause.plan, maxf(0.0, amount - before))`
  **once**, where world is WorldContext. Reuse the initiating plan. Coordinate
  with WI-MODIFIER-WIRING if it provides a different accepted-edge callback.

- `WeaponSystemFire.fire_staged` is already followed by a primary notification
  on the non-consuming staged branch. Compatibility charge volleys keep their
  original heat/bullet authority. `RailWeapons._fire_native` stamps its own
  native causes. Preserve these calls when integrating the fire author.
- The shared executor's **own** lethal roots are separate from native launch
  facts. If extending their procs, retain the original resolved plan outside
  the serializable EffectEvent and dispatch only at that authority's accepted
  HP edge. Do not infer an owner's plan from the active slot at impact. Parent
  should also call `executor.note_audio_phase(&"overdrive")` on an accepted
  activation and `executor.note_audio_phase(&"synergy")` on an actual new
  synergy, not on polling or preview.

## Implemented

`WeaponSystem.tick_charge_input` is now shared by the side and rail owners of
ChargeWiring. Both use the dedicated key with default transforming stages even
in manual-fire mode. Hold start precedes threshold, short releases cancel,
the held-input gate survives modal cancellation, and internally cancelled
weapon/mode changes and bot changes end the hold. Each space spends through its
own heat authority before a transforming release; heat denial cancels without
fallback. Stock passive fire and the legacy auto-completed compatibility volley
remain available. Power loss also cancels the upstream hold. Ordinary non-beam
launch notifications are at primary cadence, excluding missiles and option
loops, with one damage sample for projectile/rail splits. The original context
test no longer manually supplies the successful side shot sample.

Both adapters use `side.weave_view.resolved_plan(layers)`. Metadata contains
`presentation_signature`, bounded elements, the actual delivery/movement/
transformation winners and bounded triggers. The audio snapshot is republished
on plan change. The immutable launch plan remains on native causes outside the
serializable event payload. Native rail lethals use the real HP edge, launch
plan/look and overkill. Woven and unowned contacts keep their own paths.

## Verification and failure history

Godot 4.8 stable `/tmp/opencode/g48/Godot_v4.8-stable_linux.x86_64`;
`XDG_DATA_HOME=/tmp/opencode/wi-lifecycle-user`, in `pew-wi-lifecycle` at
base `5e083e1a`, `bash tools/run_tests.sh`:

- `-gselect=test_identity_context_controls.gd`: **4/4, 50 assertions**, log
  `/tmp/opencode/wi-context-controls.log`.
- `-gselect=test_live_identity_charge.gd`: initial **5/6**. The first attack
  cue had the pre-Fusion signature while the actual shot carried the refreshed
  launch stack. Moved metadata publication after the real presenter update
  and before executor facts. Rerun **6/6, 51 assertions**; log
  `/tmp/opencode/wi-context-live2.log`. Includes actual PlayerController and
  CombatKit intent, native rail input, manual and automatic modes, short tap,
  modal and heat refusal, stock gun continuity and frozen-plan selection.
- `-gdir=res://tests/weapons,res://tests/integration,res://tests/rearview`:
  **441/441, 18,830 assertions, 90 scripts, 44.484 s**. Both named scripts
  executed. `/tmp/opencode/wi-context-full.log` has no script, parse, compile,
  load or GUT errors. Existing shutdown report only: two ObjectDB instances,
  one resource still in use. `git diff --check` passed.

Pending installs use the P1/P2 seam until admission. Parent should rerun these
checks after combining the fire/motion and admission changes. No claim of clean
platform CI, campaign acquisition, listening or independent review here.
