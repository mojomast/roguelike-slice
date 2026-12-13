# WIRE-BRAINS — enemy and boss brains in a real run

## Done

Behaviours, boss attack scheduling, generated bullet patterns and the
difficulty director now run inside `GameWorld`. Enemy fixtures that build a
bare `WorldContext` still see the authored `MoveDef` and emitter, because
`drive_behaviors` stays false until `GameWorld` turns it on.

- `BehaviorDriver` (`src/enemies/behavior_driver.gd`) is added by
  `EnemyFactory` when an `EnemyDef` sets `behavior_id` or `generated_pattern`.
- Assignments, all in the enemy `.tres`:
  - lancer `charge` (idle 0.15, telegraph 0.45, dash 700, distance 1600)
  - sniper `strafe` (speed 55, lane 48), added on top of stop-and-go
  - swarmling `flock` (max speed 320, no bounds so the pack flies off)
  - bomber `curve_dive` (1.7s, peels off at 70% so it does not camp)
  - shieldbearer `regroup` (retreats right once under half health)
  - crayon sprinter `sniper_orbit` (radius 320, fires for 3s, then leaves)
- Generated volleys in `data/patterns/gen_*.tres`, swapped onto the live
  emitter only while `drive_behaviors` is on: pulsar rose, hornet spiral,
  chrome wasp sine column, orbiter gapped fan, sentinel lissajous, crayon
  gapped ring. The authored `patterns` array is unchanged.
- `BossAttackClock` turns each boss phase into `AttackScheduler` attacks.
  `gap_s` (default 0) keeps the authored fire interval. Hull emitters are
  scripted; part guns and typing-hold volleys are not.
- `DifficultyBridge` reads `AccessibilityOptions`. Dynamic difficulty ships
  off so the authored timeline stays put (a rate above 1 pulls level 3's
  post-duration waves into the stage). `steady_difficulty` forces identity
  multipliers even when dynamic is on. Kills, grazes, shield hits and deaths
  are noted from `GameWorld` directly.
- `BulletField.queue_spawn` holds generator shots until their delay.

## Skipped

- Weak-point model: no such class. `BossFactory` / `BossBrain` already build
  the core hitbox, armor and entrance.
- `GroundWalker` and `HatchGate`: already on the walker and hatch scenes,
  which stages 2, 4 and 5 spawn. The new runtime test locks that path.
- `EnemyBehavior`: base class used by charge and strafe, not its own id.

## Tests

- New: `tests/enemies/test_brain_runtime.gd`,
  `tests/boss/test_boss_attack_clock_runtime.gd`,
  `tests/bullets/test_pattern_generator_runtime.gd`,
  `tests/core/test_difficulty_runtime.gd`.
- Full suite before the default-off flip: 378 scripts, 1616 tests,
  1612 passing, 1 failing (`test_stage3_late_waves_are_reachable` under
  dynamic spawn rate), 3 pending (Neon Storm, no RenderingDevice).
- After shipping dynamic difficulty off: that audit passes, and
  `test_difficulty_runtime.gd` passes. Autopilot sims, boss duels, typing
  boss runtime, pattern and enemy lints were already green with the
  behaviours wired.

## Left

- A menu toggle for `dynamic_difficulty` / `steady_difficulty` belongs to
  the menu owner. The keys persist in `user://accessibility.cfg`.
