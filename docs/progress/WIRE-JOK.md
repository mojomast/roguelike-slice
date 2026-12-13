# WIRE-JOK: RunState conditional effect wiring

## Done

- Added a private, lazy `EffectEngine` to `RunState`. It remains null when the feature is unused, including when `notify_effect` or `tick_effects` is called before registration.
- Added `add_conditional_effect(def)`, `notify_effect(trigger, ctx)`, and `tick_effects(dt)` pass-throughs. Registration returns the engine's validation result, and notification returns its activation count.
- `rules()` applies active effect deltas after drafted upgrades, Pressure conditions, and route effects. Registered but inactive or expired effects do not invoke `apply_to_rules()` and do not change the compiled rules.
- Added `tests/core/test_run_state_effects.gd` with exactly the four requested tests. Literal pre-change dictionaries pin both default rules and Pressure 3 rules; the activation test also checks that effects apply after an existing upgrade.
- No EventBus signals were connected, no existing modules or tests were edited, and default runs do not allocate an engine.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_run_state_effects.gd`: **4/4 tests passed, 21 asserts**, 1 script, 0.646 seconds.
- `timeout 900 tools/run_tests.sh`: **1,492/1,492 runnable tests passed**, 347 scripts, 77,460 asserts, 600.822 seconds. The total was 1,495 tests with the three existing `tests/gpu_fx/test_neon_storm.gd` checks pending because RenderingDevice is unavailable. Godot printed shutdown ObjectDB/resource warnings after the passing summary.
- The import pass generated unrelated untracked asset metadata and existing-script UID files; those generated files were removed so only the leased files remain.

## Future RunController hooks

The follow-up integration should build condition context from the live world (`chain`, `shield_hits`, `lives`, and HP values where available), ignore callbacks unless a run is playing, and connect these handlers from `RunController._ready()`:

| Trigger | RunController hook and event |
|---|---|
| `ON_KILL` | Add `_on_enemy_destroyed(enemy_id, position, points)` for `EventBus.enemy_destroyed`; call `run.notify_effect(ON_KILL, ctx)`. This covers both ordinary and typing kills. |
| `ON_GRAZE` | Add `_on_grazed(position, total)` for `EventBus.grazed`; call `run.notify_effect(ON_GRAZE, ctx)`. |
| `ON_HIT_TAKEN` | Add `_on_shield_hit(position)` for `EventBus.shield_hit` and `_on_player_died(position, lives_left)` for `EventBus.player_died`; both call `run.notify_effect(ON_HIT_TAKEN, ctx)` with the post-hit state. |
| `ON_CAPSULE` | Add `_on_pickup_collected(pickup_id, position)` for `EventBus.pickup_collected`; call `run.notify_effect(ON_CAPSULE, ctx)` only when `pickup_id == &"capsule"`, not for medals, bombs, or Essence Orbs. |
| `EVERY_N_SECONDS` | No notification is needed. A future `_on_world_stepped(dt)` hook driven by the fixed-step world tick should call `run.tick_effects(dt)` while playing; variable-rate `RunController._process(delta)` should not drive simulation effects or hit-stop-sensitive timers. |

## Assumptions

- The engine is runtime-only RunState state; snapshot serialization is unchanged because this ticket does not define persistence for conditional definitions or live stacks.
- Callers own trigger context and fixed-step ticking. RunState does not read `GameWorld`, `RunController`, or EventBus.
- Rules are rebuilt on every call as before, so activation and expiration are reflected on the next `rules()` call without mutating a previously returned `RuleSet`.

## Left

- Nothing in this wiring ticket. Live signal connections, context assembly, and fixed-step world-to-controller forwarding belong to the follow-up integration ticket.
