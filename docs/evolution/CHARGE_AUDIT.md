# Charge audit — EVO-CHG-1

## Scope and headline

This audits the player-facing charge paths in the current Shotty Pew Pew 2 tree.
There are three gameplay/presentation accumulators where one would be expected:
WeaponSystem's `charge_time` path, WeaponSystem's visual accent, and CombatKit's
dedicated hold ability. Lock-on also uses the word "charge", but it is target
dwell rather than another weapon-charge implementation.

No shipped file in `data/weapons/*.tres` sets `charge_time`; every shipped weapon
therefore uses the exported default of zero (`src/weapons/weapon_def.gd:47-55`).
The full-charge WeaponSystem path is currently dormant in normal play and is
exercised by tests that mutate a WeaponDef at runtime. `ripple.tres` and
`ripple_prism.tres` each set only `charge_vfx` (`data/weapons/ripple.tres:20`,
`data/weapons/ripple_prism.tres:20`), which does not enable charging.

## Current paths

### 1. WeaponSystem full-charge weapons

- A WeaponDef opts in with `charge_time > 0`; beams are explicitly excluded
  (`src/weapons/weapon_system.gd:224-225`). Damage, pattern count and spread are
  separate WeaponDef fields (`src/weapons/weapon_def.gd:47-55`).
- PlayerController passes the same `intent.fire` to WeaponSystem for keyboard,
  pad, auto-fire and autopilot (`src/player/player_controller.gd:83-105`). There
  is no dedicated-charge argument in this call.
- While fire is held, a supported gun charges instead of making its ordinary
  shot (`src/weapons/weapon_system.gd:137-150`). `_tick_charge` clamps the real
  timer to `charge_time`, starts the WeaponDef's charge VFX, and scales dt into a
  separate `ChargeShotModel` (`src/weapons/weapon_system.gd:228-239`).
- Releasing fire before full charge fires nothing. A full release calls the
  model for `last_charge_payload`, but the actual shot still uses
  `charge_damage_mult`, `charge_pattern_mult` and `charge_spread_deg` from the
  WeaponDef (`src/weapons/weapon_system.gd:242-252`). The model's tier damage,
  width and pierce values do not drive that shot.
- A missing, unsupported or different gun id cancels the charge on the next
  update (`src/weapons/weapon_system.gd:133-134`). Cancellation stops VFX and
  clears both timers (`src/weapons/weapon_system.gd:255-262`).
- Heat is checked when the charged shot releases, not while it accumulates
  (`src/weapons/weapon_system.gd:136-145`, `src/weapons/weapon_system.gd:250-252`).
  An overheated player can therefore finish a charge and then lose the release.

### 2. ChargeShotModel and the visual-only accent

`ChargeShotModel` is a standalone four-tier accumulator with thresholds
0.0/0.4/0.8/1.2 seconds, a 0.25-second overcharge window and a 0.75 damage
penalty (`src/weapons/modules/charge_shot_model.gd:10-24`). `hold()` clamps at
1.45 seconds, `release()` returns one tier row, and `cancel()` drops the hold
(`src/weapons/modules/charge_shot_model.gd:30-55`). Its header still says it is
not wired into WeaponSystem (`src/weapons/modules/charge_shot_model.gd:3-6`), but
WeaponSystem owns two instances (`src/weapons/weapon_system.gd:41-47`).

For a non-beam gun without `charge_time`, held fire advances `accent_model` in
parallel with ordinary cooldown shots (`src/weapons/weapon_system.gd:137-155`,
`src/weapons/weapon_system.gd:265-282`). At 1.2 seconds it automatically releases
only the presentation payload, increments `accent_releases`, stops a hard-coded
`ripple_charge` effect, and starts again if fire remains held. It never calls
`_fire`, so it adds no shot (`src/weapons/weapon_system.gd:265-282`). Releasing
fire, selecting a beam, or selecting a real charge gun drops the accent
(`src/weapons/weapon_system.gd:266-290`). The ordinary weapon's own `charge_vfx`
is not used by this accent path.

The scaled model in the real charge path is also presentational/telemetry-only.
Because WeaponSystem clamps its own timer at full charge while the scaled model
continues into overcharge, `last_charge_payload` can receive the model's 0.75
penalty without changing the actual WeaponDef-driven damage
(`src/weapons/weapon_system.gd:235-252`,
`src/weapons/modules/charge_shot_model.gd:41-47`).

### 3. CombatKit dedicated hold ability

- `charge` is F on keyboard and left trigger on a pad; fire is Z/J/Space or A,
  and parry is Q or R3 (`src/core/input_setup.gd:6-18`,
  `src/core/input_setup.gd:32-55`). HumanIntent reads charge as a raw held action,
  independently of fire and its accessibility latch
  (`src/player/human_intent.gd:33-48`). PlayerIntent leaves it false by default
  (`src/player/player_intent.gd:14-18`).
- CombatFeel forwards intent to CombatKit before PlayerController updates the
  WeaponSystem (`src/combat/combat_feel.gd:139-142`,
  `src/player/player_controller.gd:87-105`). CombatKit handles lock-on and charge
  independently in the same call (`src/combat/combat_kit.gd:69-74`).
- `HoldAction` uses a 0.7-second hold and 0.6-second cooldown
  (`src/core/hold_action.gd:7-10`). It completes once when the held time crosses
  the threshold; release is not required to fire, and another hold requires a
  release (`src/core/hold_action.gd:30-54`, `src/core/hold_action.gd:71-80`).
- Completion immediately spawns up to three fixed `player_shot` bullets at 980
  px/s with 0.12-radian spacing (`src/combat/combat_kit.gd:8-12`,
  `src/combat/combat_kit.gd:137-157`). This is not the active WeaponDef pattern,
  does not use WeaponSystem cooldowns or options, and has its own
  `charge_shots`/`charge_bullets` counters.
- Each bullet calls `HeatGauge.try_fire`, so a complete stock volley adds 0.3
  heat and a hot gauge can truncate it (`src/combat/combat_kit.gd:143-157`,
  `src/weapons/heat_gauge.gd:11-19`, `src/weapons/heat_gauge.gd:46-56`). The same
  heat locks the primary gun through `primary_allowed`
  (`src/combat/combat_kit.gd:44-47`, `src/core/game_world.gd:202-208`). Heat cools
  on the fixed CombatFeel tick (`src/combat/combat_feel.gd:123-127`).

### Related but separate charge terminology

LockOnModel accumulates per-target dwell at 0.12 seconds per lock, with per-target
and global caps (`src/weapons/lock_on_model.gd:17-30`). Releasing lock-on spends
those locks on aimed shots and also feeds heat (`src/combat/combat_kit.gd:160-199`).
It should remain a separate target-selection mechanic, not become a charge stage.

BeamCoreBlock's `charge_time` is only an elapsed-time shader ramp, with an optional
explicit progress override (`src/vfx/blocks/beam_core_block.gd:30-40`,
`src/vfx/blocks/beam_core_block.gd:121-141`). It is not gameplay authority.

## Interaction audit

### Auto-fire, manual fire, controller and accessibility

Auto-fire defaults on (`src/core/settings.gd:14-29`). HumanIntent computes
`fire = physical fire or auto` (`src/player/human_intent.gd:30-41`), so a real
`charge_time` gun with auto-fire normally never sees the false edge required by
`_release_charge`; it charges and remains silent. The dedicated CombatKit ability
still works because it reads F/LT separately, and ordinary auto-fire continues in
parallel unless heat locks it.

With auto-fire off, holding fire both charges a supported WeaponDef and runs the
visual accent on other guns. A short release cancels a real partial charge; only a
full release fires (`src/weapons/weapon_system.gd:242-252`). CombatKit remains an
independent second charge action on the same controller.

The hold-to-fire accessibility option replaces physical fire with a latched
effective fire when settings are followed (`src/player/human_intent.gd:36-40`,
`src/core/accessibility_options.gd:249-255`). Auto-fire still overrides that latch.
Consequently, a charge weapon releases when the latch turns off, not necessarily
when the physical button opens. F/LT charge has no equivalent toggle and remains
hold-to-use. Rumble/HUD/audio currently have no stage-change event from either
WeaponSystem model; only the final VFX and counters are available.

### Weapon swap

Tab/L3 becomes an edge-triggered swap intent (`src/player/human_intent.gd:33-46`),
and PlayerController emits `weapon_swap_requested`
(`src/player/player_controller.gd:87-88`, `src/core/event_bus.gd:86-89`).
RunController immediately commits the rack and applies the other slot's rules
(`src/core/run_controller.gd:548-572`; `src/weapons/weapon_rack.gd:41-63`). It does
not explicitly cancel either charge implementation.

WeaponSystem later notices a changed/unsupported gun id and drops its partial
charge (`src/weapons/weapon_system.gd:133-134`). If both slots resolve the same
charge-capable gun id, that check does not fire and the charge crosses the swap.
CombatKit's HoldAction has no weapon identity and is untouched by a swap. The
autopilot never swaps (`docs/progress/DUAL-LOADOUT.md:7-12`).

### Typing, modal states and pause

Typing leaves the original pilot in control during its grace period, then installs
a neutral all-false intent at docking (`src/typing/typing_director.gd:67-70`,
`src/typing/typing_director.gd:688-708`,
`src/typing/typing_director.gd:337-350`). No explicit charge cancellation occurs.
A partial WeaponSystem charge drops harmlessly on the first neutral tick, but a
full one can take the release branch and fire as typing begins
(`src/weapons/weapon_system.gd:149-150`, `src/weapons/weapon_system.gd:242-252`).
CombatKit sees a released F/LT action and decays/reset its HoldAction; it does not
emit a charge cancellation reason.

Shop, boon, continue and results paths set `world.running = false`; for example,
the meta prompt does so alongside `set_modal_open(true)`
(`src/core/run_controller.gd:919-938`). GameWorld then stops stepping
(`src/core/game_world.gd:321-323`). `set_modal_open` gates and drains typing input,
not weapon charge (`src/typing/typing_director.gd:278-292`). Existing charge state
therefore freezes rather than cancels and can resume or release after the panel.
Pause similarly toggles the SceneTree pause without notifying WeaponSystem or
CombatKit (`src/core/run_controller.gd:1385-1394`).

### Heat and firing order

CombatKit can add charge-volley heat before WeaponSystem updates in the same player
tick (`src/player/player_controller.gd:87-105`). That can immediately suppress the
ordinary primary stream through the `heat_check` installed by GameWorld
(`src/core/game_world.gd:202-208`). In contrast, WeaponSystem's own charge ignores
heat until release, and the visual accent ignores it entirely. Three bullets in a
CombatKit volley are separately heat-gated, whereas a WeaponSystem charged volley
is one heat check and adds no heat itself (`src/combat/combat_kit.gd:143-157`,
`src/weapons/weapon_system.gd:242-252`).

### Autopilot and saves

Autopilot returns `PlayerIntent.make(..., true, ...)` and never sets `charge` or
`swap` (`src/player/autopilot.gd:34-60`; `src/player/player_intent.gd:14-18`). Thus
it uses continuous fire, never uses CombatKit charge, and never charges under the
recommended dedicated-input semantics. Charge is transient combat state and must
not be added to run snapshots; a loaded sector should always begin idle.

## Conflicts and duplication

1. **Auto-fire can prevent the WeaponSystem release edge.** The same effective
   fire bool is both hold and release authority (`src/player/human_intent.gd:36-41`,
   `src/weapons/weapon_system.gd:137-150`).
2. **Three different timings coexist.** ChargeShotModel tops out at 1.2 seconds,
   CombatKit fires at 0.7 seconds, and WeaponDef chooses another `charge_time`
   (`src/weapons/modules/charge_shot_model.gd:10-17`,
   `src/core/hold_action.gd:7-10`, `src/weapons/weapon_def.gd:47-55`).
3. **Two outputs disagree in the real charge path.** The model reports tiers and
   overcharge damage, but WeaponSystem fires only the WeaponDef multipliers
   (`src/weapons/weapon_system.gd:242-252`).
4. **The visual accent duplicates accumulation without gameplay meaning.** It
   auto-cycles every 1.2 seconds while the CombatKit ability independently fills
   at 0.7 seconds on another input (`src/weapons/weapon_system.gd:265-282`,
   `src/core/hold_action.gd:30-54`).
5. **Swap cancellation is incidental, not contractual.** Same-id swaps can retain
   WeaponSystem charge and every swap retains CombatKit hold state
   (`src/core/run_controller.gd:548-572`, `src/weapons/weapon_system.gd:133-134`).
6. **Typing can turn docking into a release, while modal/pause freezes state.**
   Neither lifecycle owns an explicit no-release cancel
   (`src/typing/typing_director.gd:337-350`, `src/core/run_controller.gd:919-938`,
   `src/core/run_controller.gd:1385-1394`).
7. **Heat semantics differ by path.** CombatKit spends per projectile and gates
   the primary; WeaponSystem charge only checks at release and does not spend;
   accent charge does neither (`src/combat/combat_kit.gd:143-157`,
   `src/weapons/weapon_system.gd:242-282`).
8. **The shared model's documentation is stale.** It claims not to be wired even
   though two live WeaponSystem fields instantiate it
   (`src/weapons/modules/charge_shot_model.gd:3-6`,
   `src/weapons/weapon_system.gd:41-47`).
9. **Shipped data does not exercise the real WeaponSystem branch.** Keeping that
   branch as the only charge abstraction would leave the actual F/LT mechanic
   separate and would make the new tiers effectively dead content.

## Recommended unified semantics

`ChargeStageModel` is the sole staged hold/release authority. It is pure and
headless-safe; the future wiring owner feeds fixed dt and effective intent, and
owns actual bullets, heat, VFX, HUD, audio and rumble. It returns
`stage_changed`/`charge_cancelled` events rather than emitting globals. The
resource's `ready_signal` controls stage-cue event delivery without changing the
simulation.

| Stage | Held time | Damage | Projectile mult | Pierce add | Radius mult | Heat cost |
|---|---:|---:|---:|---:|---:|---:|
| 0 | below 0.25 s | 1.0 | 1 | 0 | 1.0 | 0.0 |
| 1 | 0.25 s | 1.6 | 1 | 0 | 1.15 | 0.1 |
| 2 | 0.70 s | 2.6 | 3 | 1 | 1.4 | 0.3 |
| 3 / overload | 1.40 s | 4.2 | 4 | 2 | 1.8 | 0.45 |

The overload perfect-release window is inclusive of 1.52 seconds with the default
0.12-second window. Holding later drops to stage 2, marks the payload `overheld`,
and adds deterministic heat at 0.15/s, capped at 0.45. It never climbs back to
overload during that hold. `power` aliases the released stage's damage multiplier;
`heat_cost` includes both the stage cost and overhold penalty.

### Inputs

- **Auto-fire mode:** the existing tier-0 WeaponSystem stream keeps its cooldown,
  options, fusion and weave behavior. Only dedicated F/LT charge accumulates.
  Releasing F/LT at stage 1 or later emits the staged ability; an earlier release
  adds no extra tier-0 shot and never suppresses auto-fire. Manual fire input does
  not secretly start a second charge.
- **Manual mode:** effective held fire (including the accessibility latch)
  accumulates charge and ordinary cooldown shots wait. Releasing fire emits the
  payload, including a tier-0 tap. Dedicated charge is ignored in this mode so
  there cannot be two competing release edges.
- **Controller:** keep A as fire and LT as dedicated charge. R3 parry and RT
  lock-on remain independent. No input-map change is part of this ticket.
- **Swap:** call `cancel(&"swap")` before committing the rack, even when both
  slots contain the same WeaponDef id. Never carry held time, perfect timing or
  overhold heat between loadouts.
- **Typing/modal/pause:** call `cancel(&"typing")`, `cancel(&"modal")` or
  `cancel(&"pause")` before the state takes ownership. Cancellation returns an
  event but never a release payload and never spends heat. A later hold starts at
  tier 0; resume must not reinterpret the transition as a release.
- **Accessibility:** auto mode leaves the fire latch irrelevant to charging;
  manual mode consumes the same effective fire edge the player already uses.
  Stage events give HUD, sound and rumble one cue source, so a player does not
  have to rely on the orb alone. A separate charge-toggle preference would need
  its own accessibility ticket and must not be inferred here.

### Mapping the CombatKit ability

The current 0.7-second ability is compatibility **stage 2**. Its three fixed
projectiles and 0.3 total heat match the default stage-2 projectile count and heat
cost above. During migration, retain its 0.12-radian spread and 980 px/s bullet in
the CombatKit adapter, but drive completion from stage release rather than
HoldAction's automatic threshold callback. Stage 1 and overload are new, explicit
content rather than hidden extra cycles of HoldAction.

WeaponSystem should eventually execute the staged payload through the active
WeaponDef so options, fusion, weave and normal hit reporting have one owner. The
migration adapter may preserve the legacy fixed bullet temporarily. Heat must be
spent once according to the adapter contract: either the existing three
`try_fire` calls for the legacy volley or the returned total cost, never both.

## Migration plan

1. **Standalone model (this ticket).** Add ChargeStageDef, ChargeStageModel,
   `data/charge/default_stages.tres` and pure contract tests. Do not change live
   input, WeaponSystem, CombatKit, snapshots or shipped weapons.
2. **Compatibility-first wiring.** In the designated WIRE ticket, add the model
   beside the old path. WeaponDefs without an assigned ChargeStageDef keep the
   existing behavior, including tests that inject `charge_time`. A legacy single
   threshold can adapt `charge_time`, `charge_damage_mult` and
   `charge_pattern_mult`; do not delete those fields in the wiring change.
3. **Explicit lifecycle cancellation.** Cancel before rack commit, typing dock,
   modal ownership and pause. Do not wait for a gun-id comparison or a neutral
   intent to produce an implicit release. Stop the old accent as a gameplay
   candidate; presentation should follow the unified model's stage events.
4. **Human CombatKit adapter.** Route F/LT through the stage model and map the
   legacy volley to stage 2. Preserve `charge_shots`, tutorial and heat contract
   checks during the adapter phase. Manual/auto selection comes from effective
   settings, not from a second input listener.
5. **Autopilot guardrail.** When the intent source is Autopilot, keep the legacy
   tier-0 WeaponSystem call path and never tick a staged charge. Its charge and
   swap fields already remain false. Do not enable a default `charge_time` on any
   shipped weapon as part of migration. This keeps pinned seeds, kill order and
   replay/sim results unchanged rather than merely expecting them to stay close.
6. **Save compatibility.** Add no snapshot field and no snapshot version bump.
   Save/load, sector transitions and retry begin with an idle model. Old saves
   therefore restore exactly the same weapons, heat and upgrades, with no stale
   held time or overload penalty.
7. **Cut over content deliberately.** Only a later content ticket assigns stage
   resources to shipped guns and updates help/training copy. Remove the legacy
   adapter only after all `charge_time` content and its integration contracts have
   an explicit migration.
8. **Verification at each wiring step.** Run the four EVO-CHG-1 contracts, the
   existing WeaponSystem/CombatKit integration tests and the whole GUT suite.
   Replay every pinned autopilot simulation twice and compare its existing score,
   kill and tick outputs before and after wiring; any difference blocks cutover.
