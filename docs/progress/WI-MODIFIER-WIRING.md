# WI-MODIFIER-WIRING — upstream author handoff

Lease: `finish_contract.md` at `7bcba2e2`, following WI-MODIFIER-COMPLETE.

## Delivered

* `WeaponSystemFire.launch_cause` retains the resolved plan by reference on
  ordinary causes with kill hooks. `apply_root` observes the actual live HP to
  dead transition across `WeaponSystem.apply_weapon_damage` for side beams,
  railguns, chain hits and `GameWorld` projectile hits. The regular damage,
  Fusion, scoring and executor routes still run once. Missile and ripple causes
  are stamped too; their final delivery calls are outside this lease (below).
* Native rail ordinary bullets, missiles, fragments and ripples carry the
  original `weave_plan` and look. Beams, rays, chains and delayed contacts use
  `RailWeaponFire.apply_root` around `r.hurt` and require an accepted removal
  with positive previous target HP. Fusion helpers have no plan. Mine expiry
  forwards its launch composition. No global kill subscription.
* Both real beam loops integrate `WeaveCharge.beam_dt` once before the origins
  loop. Between pulses there is no beam, status, spark or damage. Rendering and
  game clocks continue at fixed step. The side parry banks only an accepted
  perfect hostile reflection, suppresses the outgoing counter and capture
  callback, and retains cancel, score, chain, hitstop and overdrive feedback.

## Required parent / concurrent owner hooks

1. **Side missile/ripple delivery** (`weapon_system.gd`): introduce
   `func _apply_launch_damage(world: WorldContext, hb: Hitbox, amount: float, at: Vector2, cause: Dictionary) -> void:`
   delegating to `WeaponSystemFire.apply_root(self, world, hb, amount, at, cause)`.
   Bind `missiles.damage_applier = _apply_launch_damage` and use that same
   method at the ripple hit (formerly line 522). Leave `apply_weapon_damage`
   calling `WeaponContactFacts.apply` as it does now: the wrapper calls this
   lower-level method. Do not also forward lethal facts from WeaponContactFacts
   or `note_accepted_contact`; that would duplicate the edge. If the runtime
   owner moves capture into `WeaponContactFacts.launch`, keep the top-level
   `cause["weave_plan"]` frozen reference, outside the serializable event.
2. **Archetype root delivery**: executor/space owner retains `weave_plan` on
   the runtime cause at launch from `side.weave_view.resolved_plan(side.weave)`
   (in rail `RailWeaponFire.launch_plan(r)`). Carry the same reference through
   delayed contact routing, outside EffectEvent serialization. In horizontal
   space pass it as the new optional third argument of
   `GameWorld.damage_archetype(hitbox, event, launch_plan)`. GameWorld checks
   generation 0 and actual lethal acceptance. In rail space, after real
   `apply_damage`, only for generation 0 with accepted and killed, call
   `r.layers.note_accepted_kill(r, at, launch_plan, result.overkill, launch_look)`
   once. No second call at executor drain. Woven/ordinary paths already handle
   their own roots. Remove the old `layers.note_kill(self, at)` compatibility
   notification in `RailWeapons.hurt`; it currently does nothing.
3. **Rail reflection**: prepend `if RailWeaponFire.bank_reflection(_r, fact): return`
   in the bound `RailArchetypeSpace.record_reflection` after validating `_r`.
   `CampaignFlight.step` continues paying +100 after that callback. This keeps
   the existing callback owner and close/unbind checks. Reset `p.weave_plan = {}`
   at `RailWeaponPool.acquire`/release for future external pool writers. All
   leased fire paths explicitly initialize the field, including untyped charge
   rounds and Fusion ripples.
4. Parent updates `ARCHITECTURE.md` for the optional GameWorld launch-plan
   argument. Combined campaign/CI and independent review remain parent gates.

## Checks

Godot 4.8 stable, `XDG_DATA_HOME=/tmp/opencode/wi-modifier-user`.
`tools/run_tests.sh -gselect=test_live_modifier_facts.gd`: **4/4, 44 assertions**.
The initial run's side beam expectation missed the normal first burn tick;
the final assertion accounts for the side post-fire vs rail pre-fire status
order and verifies identical HP after rail's first burn tick. The other tests
use live parry/fire intent and score, two successive volleys, side and native
rail ordinary projectile lethals after slot replacement, and direct archetype
authority rejection, child and root damage. Executor launch capture and rail
parry callback are not claimed as live until owners connect them above.

`tools/run_tests.sh -gdir=res://tests/weapons,res://tests/rearview,res://tests/combat,res://tests/core,res://tests/integration`:
**666/666 passed** across 146 scripts, 24,442 assertions, exit 0. No script,
parse or skipped-test diagnostics in `/tmp/opencode/wi-wiring-folders.log`.
The existing Godot shutdown resource-in-use diagnostic remains. No existing
test conflicts or amendments. Implementation commit `a497a94b`.
