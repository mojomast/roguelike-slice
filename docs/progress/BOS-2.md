# BOS-2: Boss entrance, retreat and death choreography

## Done

- `src/boss/boss_phase_def.gd` now carries the choreography as exported data
  (defaults, so existing `data/bosses/*.tres` load unchanged):
  - `entrance_time` (default 1.2 s)
  - `retreat_time` (default 1.2 s)
  - `death_time` (default 1.5 s)
  - `death_explosions` (default 6)
  - `death_vfx_ids` (default small/medium explode ids)
- `src/boss/boss_brain.gd` gained a small `Mode` state machine
  (`ENTRANCE -> FIGHT -> RETREAT|DYING -> GONE`):
  - Entrance starts on the first tick and arms the weak-point `Hitbox` so the
    boss cannot be damaged while gliding in. Armor is removed when the timer
    ends. Using the hitbox keeps the existing direct `Health.damage` test
    (`tests/boss/test_boss.gd`) valid.
  - `begin_retreat(world)` disables emitters, clears beams/hazards, computes a
    velocity that carries the boss fully past `world.bounds.end.x`, and emits
    `retreat_finished` only after it is off-screen. The entity is not freed by
    the brain (the owner does that).
  - `begin_death(world)` disables attacks and schedules `death_explosions`
    bursts spread over `death_time`, using existing explode VFX ids, then the
    final `BossDef.death_vfx`. `death_finished` and `boss_defeated` fire only
    after the chain finishes.
  - `is_entering/is_retreating/is_dying/is_invulnerable`, `entrance_left`,
    `retreat_done`, `death_done` and `explosions_emitted` are public so the
    owner (and tests) can drive/observe the choreography.
- `tests/boss/test_boss_choreo.gd` adds the four named tests.

## Test results

- `tools/run_tests.sh -gselect=test_boss_choreo.gd`: 4/4 tests, 25 asserts.
- Full `tools/run_tests.sh`: 58 scripts, 229 tests, 229 passing, 0 failing,
  2256 asserts.
- Whole-run sims (`tests/sim`) stay green.

## Notes / assumptions

- `GameWorld` owns the 75 s escape and the immediate `_kill` path but is not in
  this ticket's lease, so it cannot be edited here. The choreography is exposed
  as `BossBrain.begin_retreat()` / `begin_death()` for the owner to call; the
  named tests drive those entry points directly. A follow-up ticket that owns
  `game_world.gd` should route the time-limit escape and boss death through
  them (and stop emitting `boss_defeated` itself) to get the full on-screen
  timing.
- An entrance of 1.6 s changed the seed-7 autopilot run in sector 2 (life
  loss). The default was tuned down to 1.2 s; all sims then pass again while
  the entrance still lasts long enough to matter. The value is data, not
  hard-coded in gameplay code.
- Death-chain offsets use a deterministic angle per burst (no gameplay RNG).
