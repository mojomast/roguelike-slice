# EVO-WIRE-CHG

## Done

- Added `ChargeWiring`, a small fixed-step adapter around one `ChargeStageModel`.
  It selects auto/manual semantics, emits `stage_changed` and `charge_cancelled`
  signals, blocks recharging until release after cancellation or automatic legacy
  completion, and never adds snapshot state.
- Wired optional dedicated-charge, auto/manual and autopilot context into
  `WeaponSystem`. Existing callers and WeaponDefs without an assigned
  `ChargeStageDef` retain the legacy `charge_time`, accent and tier-0 paths.
  Stage definitions can be assigned per live WeaponSystem with
  `set_charge_stages`, or through the `charge_stage_def` / `charge_stages`
  resource metadata keys; no shipped weapon or data file was changed.
- Auto-fire keeps the ordinary stream while dedicated F/LT charges. A
  stage-equipped WeaponDef executes its staged payload through
  `WeaponSystemFire`, including damage, projectile count, radius and pierce.
  Manual fire on a stage-equipped WeaponDef waits for release, emits tier-0 taps,
  and ignores dedicated charge.
- Adapted CombatKit's fixed volley to a stage-2 `ChargeStageModel` release. The
  compatibility adapter retains three projectiles, 0.12-radian spacing, 980 px/s,
  the existing one-shot hold behavior and the three legacy `HeatGauge.try_fire`
  calls. It does not also spend the returned stage heat. Stage-equipped
  WeaponSystem releases instead use one explicit stage-heat spend.
- Added `cancel_charge(reason)` on WeaponSystem and CombatKit. WeaponRack invokes
  its bound cancellation callback after cooldown validation and before any rack
  state changes, including same-id swaps. Cancellation emits no release and
  spends no heat.
- Autopilot skips staged-model ticking and uses the legacy WeaponSystem path,
  including when a test forces dedicated charge input. No charge or snapshot
  fields were added to saves.
- Added exactly the five requested tests in
  `tests/weapons/charge/test_charge_wiring.gd`.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_charge_wiring.gd`
  - Passed: 1 script, 5/5 tests, 82 assertions, 0.639 seconds.
- `timeout 2400 tools/run_tests.sh`
  - Passed with no failures: 547 scripts, 2,303 tests, 2,299 passing tests, 4
    pending/risky tests, 117,658 assertions, 1024.624 seconds.
  - The pending entries are the three existing RenderingDevice-unavailable Neon
    Storm tests and the existing stage-3 chronological-wave pending test.
  - `tests/tutorial/test_training_checks.gd` passed 11/11, the original charge
    model contracts passed 4/4, and the new wiring contracts passed 5/5.
  - The suite printed its existing engine/leak warnings and six GUT warnings;
    these did not fail the run and are outside this ticket.
- No existing test or pinned simulation value was edited. The full suite's
  autopilot, determinism, tutorial, combat and integration pins passed unchanged,
  so there is no pin-update request.

## Follow-up wiring outside this lease

These callers must invoke `world.feel.kit.cancel_charge(reason)` (or the
controller WeaponSystem's equivalent entry point) before taking input ownership:

- Typing dock: `src/typing/typing_director.gd::_begin_segment`, before activating
  typing input and before the neutral intent can turn a held charge into a
  release, with reason `&"typing"`.
- Modal ownership: `src/core/run_controller.gd::_set_typing_modal`, before
  `set_modal_open(true)`, with reason `&"modal"`. The follow-up must cancel even
  when `world.typing` is null so the existing early return cannot skip it. This
  central point covers the shop, boon, continue and results callers that already
  route through it; any future modal that does not route through it needs the
  same call.
- Pause: `src/core/run_controller.gd::_unhandled_input`, on the transition into
  pause and before changing `get_tree().paused`, with reason `&"pause"`.
- `src/core/game_world.gd` was not edited. The coordinator's follow-up may add a
  single forwarding method there if it wants lifecycle callers to avoid naming
  CombatKit directly, but the three calls above are the required behavior.

HUD pips, rumble and audio cues remain follow-up presentation work driven by the
new helper signals. Deliberate stage-resource assignment to shipped weapons is a
later content ticket.

## Assumptions

- The existing tutorial and integration contracts hold F/LT through 0.7 seconds
  without releasing. To keep those tests and live behavior unchanged, the
  no-ChargeStageDef CombatKit adapter automatically calls the staged model's
  `release()` at stage 2, then requires a physical release before another hold.
  Earlier physical releases can emit stage 1. Stage-equipped WeaponDefs do not
  use this automatic completion and retain overload timing.
- The audit explicitly permits either the three legacy heat calls or one returned
  heat-cost spend. CombatKit uses the former to preserve hot-gauge truncation;
  active-WeaponDef staged payloads use the latter. Cancellation uses neither.
- Legacy `ChargeShotModel` fields and the visual accent remain for WeaponDefs
  without staged definitions because existing integration tests pin them. The
  accent is disabled for a stage-equipped WeaponDef.
- Godot's import pass generated unrelated untracked `.import` files under assets
  and progress-image folders; those artifacts were removed so the diff remains
  inside the lease.
