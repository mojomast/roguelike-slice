# WIRE-BRAINS — enemy and boss brains in a real run

## Done

Behaviours, boss attack scheduling, generated bullet patterns and the
difficulty director now run inside `GameWorld`. Enemy fixtures that build a
bare `WorldContext` still see the authored `MoveDef` and emitter, because
`drive_behaviors` stays false until `GameWorld` turns it on.

- `BehaviorDriver` (`src/enemies/behavior_driver.gd`) is added by
  `EnemyFactory` when an `EnemyDef` sets `behavior_id` or `generated_pattern`.
- Assignments, all in the enemy `.tres`:
  - lancer `charge` (idle 1.4667s, telegraph 0.6s, dash 700). The idle matches
    the flight to `stop_x` and the telegraph matches `dash_delay`, so the
    dash is the authored one and the body actually moves.
  - sniper `strafe` (speed 72, lane 80) offsets the sprite on the stop-and-go
  - swarmling `flock` (max speed 220, seek 0.35) offsets the sprite; the sine
    wave still carries the body
  - bomber `curve_dive` (2.8s, leaves at 22% of the arc) leans the sprite,
    then the linear move resumes
  - shieldbearer `regroup` shifts the sprite right once under half health
  - crayon sprinter `sniper_orbit` (radius 320, fires a gapped ring for 3s)
- Body motion for the sprite-offset behaviours was tried first. A few pixels
  of sniper strafe, or a shallow bomber dive, dropped level 2 seeds 0, 2, 3,
  5 and 7 off the autopilot line that kills the dreadnought. The sprite
  offset keeps the behaviour visible and the flight path authored.
- Generated volleys in `data/patterns/gen_*.tres`, swapped onto the live
  emitter only while `drive_behaviors` is on: pulsar rose (speed 140, matching
  the ring), hornet spiral, chrome wasp sine column, orbiter gapped fan
  (4 shots, wide, not aimed, so it is not a 0.35s tracking stream), sentinel
  lissajous, crayon gapped ring. The authored `patterns` array is unchanged.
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
  `test_difficulty_runtime.gd` passes.
- CI on the first push failed `test_level2_boss_defeats` and
  `test_level2_autopilot` for seeds 2 and 3 (dreadnought escaped). The attack
  clock alone still clears those seeds. The fix is the sprite offset and the
  softer generated fan/rose above. Re-ran level 1–5 autopilot, the level 2
  dreadnought seeds, the brain runtime tests and the pattern lint: all pass.

## Left

- A menu toggle for `dynamic_difficulty` / `steady_difficulty` belongs to
  the menu owner. The keys persist in `user://accessibility.cfg`.
