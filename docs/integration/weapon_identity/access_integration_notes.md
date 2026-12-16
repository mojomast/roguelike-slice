# WI-ACCESS integration findings

Read-only source findings for the implementer after WI-RUNTIME releases core.
These supplement, not replace, freeplay_contract and acquisition_contract.

## Reuse the real isolated run

`RunController._start_training` provides most of the correct sandbox lifecycle:
fresh RunState, `training_session=true` before run_started, no RunMeta/RunArcade,
real GameWorld.setup_run/begin_sector, no track, no typing, fixed-step hook.
Boss practice additionally binds world.weapon_rack and WeaponSystem.bind_rack.
The lab needs both sets of properties, but must not create a TutorialRange or
mark tutorial lessons complete. Preserve the user's selected deck, pressure,
daily/typing options and pending stage selection across return.

`GameWorld.step_hook` is the existing way to hold normal stage waves while
the range advances on fixed ticks. Lab targets must use the production entity
health/collision system; incoming bullets use BulletField and real CombatKit.
TutorialDrills documents an important constraint: blanket invulnerability skips
the parry contact path. Safe mode must allow the genuine parry and recover from
mistakes without a game over, rather than manufacturing reflected projectiles.

## Persistence and lifecycle traps

- MetaShell.save_snapshot and bestiary updates already guard training_session.
- MetaShell._on_run_started checks training before deleting Continue; set the
  isolation flag first and keep it true through exit cleanup.
- RunController._on_fusion_ignited only guards autoplay/state/practice, not
  training_session: it can discover/save fusions from a lab unless corrected.
- _record_run/_append_history/_end_run similarly need an explicit lab guard.
- A lab reset must not use normal start_run or it will enter campaign and can
  delete Continue. Route R/restart to the lab's reset while lab is active.
- Return-to-title/start-training/start-campaign must synchronously clear the
  lab's step hook/input ownership and stop live loops before releasing nodes.
- Do not leave WeaveMods.mirror pointing at a discarded build after edits/reset.
- Apply must cancel old charge, retire old transient shots/effects by their
  owner, load the selected build banks and notify the real weapon rebind.
- Input.is_action_pressed polling survives GUI event consumption. Freeze the
  world and install a release gate when closing setup so held Tab/F/Space cannot
  immediately become gameplay input. Pausing alone is not proof of isolation.

## Entry signals to implement under the UI sublease

- `weapon_lab_requested()` — title UI -> RunController, start isolated lab.
- `weapon_lab_edit_requested()` — pause UI -> RunController, reopen setup.
- `weapon_lab_active_changed(active: bool)` — RunController -> pause UI,
  enables EDIT BUILD only while a lab session owns the world.

The lab panel has its own local intent signals and receives injected config;
these three bus signals are only the cross-subsystem menu boundary. Keep core
state `playing` for HUD/control compatibility. Editor owns pause/modal state;
closing it must never clear another owner's modal or resume a paused campaign.

## Campaign acquisition

WeaponLibrary currently has 28 ordinary WeaponDefs. Selection must distinguish
missiles/secondary guns from primary PROJECTILE/BEAM/RAIL/CHAIN/RIPPLE kinds.
The power bar's main selection reads active group then shot_weapon fallback.
Simply installing a replacement LASER card is insufficient for immediate equip,
and two slots may require different bar groups even though purchases are shared.
Resolve this at the per-build equipment boundary with an explicit persisted id
and production WeaponSystem/rail consumption, not by hiding a one-frame bar
override or creating unknown synthetic saved upgrade ids.

Initial UI/policy/source work is not live acceptance. Real-main integration
tests, rendered menu checks and the named save/transition proofs are required.
