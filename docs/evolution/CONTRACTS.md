# Architecture contracts

Status: PROPOSED (2026-12-15). Contracts are implemented by the EVO-* tickets in TICKETS.md and change only
through a ticket that names the contract.

## C0. Integration-surface ownership
| Surface | Wave-1 owner | Rule |
|---|---|---|
| `src/core/game_world.gd` | coordinator WIRE tickets only | No module ticket edits it |
| `src/core/run_controller.gd` | coordinator WIRE tickets only | |
| `src/weapons/weapon_system.gd`, `weapon_system_fire.gd` | EVO-WIRE-CHG (after EVO-CHG-1) | |
| `src/combat/combat_kit.gd`, `parry_window.gd` | EVO-REFL-1 | Later reflection tickets queue behind it |
| `src/player/autopilot.gd` | nobody in wave 1 | Sim policies live in `src/sim/policies/` |
Module tickets are **new files only**; wiring happens in small WIRE tickets that touch one surface each.

## C1. Projectile interaction classification (Program C)
`ProjectileClass.Kind { CANCELLABLE, REFLECTABLE, ABSORBABLE, UNREFLECTABLE, SPECIAL }`, stored as
`BulletDef.interaction` (default CANCELLABLE so old resources load unchanged). Reflect/absorb/cancel decisions
read the class, never the bullet id. The legacy name list in ParryWindow stays only as a fallback.
Each class gets a distinct shape/outline/animation cue; colour is secondary (accessibility).

## C2. Weapon archetypes (Program A)
`ArchetypeDef` (data: identity, positioning incentive, weakness, skill opportunity, element, delivery,
silhouette and audio keys, charge/reflect affinity, compatible and incompatible families, ≥2 evolutions) +
`ArchetypeBehaviour` (bounded runtime hooks: on_fire, on_tick, on_hit, on_kill, on_reflect, on_charge_stage,
on_swap, snapshot/restore). Behaviours get a narrow context, not GameWorld. An archetype attaches to a
WeaponBuild slot, so the dual rack, Weave, Fusion, drafting, shops and the power bar keep working.

## C3. Effect budget (Program B protections)
All secondary effects go through `EffectBudget`: max trigger depth (3), per-tick event budget (48, overflow
deferred in (tick, sequence) order), max active secondaries (64), bounded history (128), explicit source and
damage attribution, stable effect identity, refusal of self-trigger cycles, cosmetic events dropped before
gameplay events under load. Counters feed the balance lab.

## C4. Modifier families (Program B)
Families: DELIVERY, MOVEMENT, ELEMENT, TRIGGER, TRANSFORMATION. Today `WeaveVolley` merges layers with
max(count, speed, life, radius, spread) and ORs motion bits (`src/weapons/layers/weave_volley.gd` lines 4–30),
so builds converge on "the biggest of everything". New families compose by **family slot** (one delivery,
one movement, n elements, triggers, at most one transformation per weapon) with explicit compatibility
rules surfaced to the player. Existing Weave layers map onto families without save changes.

## C5. Charge (Program D)
One `ChargeStageModel`: data-driven thresholds (0.25 / 0.7 / 1.4 s experimental), optional overload with a
perfect-release window and overhold decay (holding forever is never dominant), cancel without release on
swap / modal / typing / pause, auto-fire vs manual semantics. Emits stage events for ship animation,
local energy VFX, audio layers, rumble and a compact HUD pip. Replaces the three current paths after
EVO-CHG-1's audit (see DEFECTS.md D3).

## C6. Weapon audio (Program E)
Offline, editable recipes render 12 layers per weapon (attack, body, element, accent, charge start/sustain/
threshold, release, impact, tail, reflect, overload) with several variations each. Runtime plays a bounded
subset through `VoiceBudget` priorities (warnings > player danger > reflect/charge-complete > primary identity >
modifier events > routine impacts > cosmetics) with short-window coalescing. Audio RNG is separate from
gameplay RNG.

## C7. Resolved difficulty (Program F)
`ResolvedDifficulty.resolve(inputs)` separates authored sector difficulty, selected difficulty, optional
pressure, build power, encounter intensity, recent performance and accessibility, applies one combined cap per
channel, ignores performance adaptation under fixed locks and daily runs, and exposes a breakdown for the HUD
debug overlay and reports. First wiring must be identity-preserving (pinned sims unchanged).

## C8. Route branches (Program G)
`RouteBranchDef` / `RouteOptionDef` resources on top of LevelTrackDef segments: entry, trigger, options,
objective, reward, presentation, encounter set, rejoin, checkpoint id, signage lead. A validator enforces
reachability, safe transitions and "differs in at least two dimensions". Choice comes from flight position;
the deterministic seed only drives content inside an option. Route decisions go into run history.

## C9. Rear-camera mode (Program H)
Dedicated `RearViewMode` scene with an explicit adapter: it receives an authoritative run snapshot (weapon
slots, fusion, health, score, inventory, persistent modifiers, seed, cooldowns, music position) and hands it
back exactly once. Logical rail space (x lateral, y vertical, z depth), one deterministic fixed-step sim,
projection only for presentation, collision in logical space proven to match the screen. Transition grants
invulnerability while the camera is ambiguous; reduced-motion option uses a cut/fade. Approach decided by
EVO-CAM-1 (A/B/C comparison in REARVIEW_SPIKE.md).

## C10. Simulation policies (Program J)
`SimPolicy` implementations drive the production game through the same APIs as the player (draft slot
choice, WeaponRack swap, parry, charge, route choice). No test-only damage or invulnerability in balance runs.
The baseline policy reproduces today's autopilot so pinned tests stay meaningful.
