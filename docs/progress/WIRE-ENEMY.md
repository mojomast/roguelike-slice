# WIRE-ENEMY — phase, telegraph, weak points, formations, spawns, pacing

## Done

Bosses and waves now call the six standalone modules during a sector.

- `BossPressure` (`src/boss/boss_pressure.gd`) sits on `BossBrain`.
  - `PhaseTracker` steps one HP threshold per tick, including a hit that
    skips a band. Enrage is armed at 75s and plays the phase VFX once.
  - `TelegraphPlanner` builds a warning for each phase volley and for a
    beam. The warning plays when its lead elapses; shot timing is unchanged.
  - `WeakPointModel` cycles exposing parts (open 6s, sealed 0.28s, staggered).
    The cycle is live on the brain. Shots keep the part's authored armour,
    because blanking a turret pushed the dreadnought past its escape on the
    level 2 autopilot. The core stays armoured until those parts are
    destroyed, and `core_damage_scale()` reports `ARMORED_MULT` until then.
    Direct core hits (typing words, tests) stay at full strength so a phase
    can still be forced.
- `FormationLayout` places column and odd-V squads from `FormationSlots`.
  The offsets match the authored shapes (column centered, V depth 0.8).
  Line streams and sine snakes use a zero-spacing slot so every member
  still enters on the leader; the interval and the sine do the trailing.
  `FOLLOW_DELAY_S` is 0.08s, which would stack a snake, so the body path
  stays the shared sine.
- `SpawnGuard` runs `SpawnSafety` on in-bounds spawns. A point on the
  player (or in their lookahead) is replaced. Off-screen entrances, including
  the right-edge stream and a rear pincer, stay on the schedule.
- `SectorPacing` plans an `IntensityCurve` for the stage. While the field
  is empty during a build or a peak, a gap of at least 4s may pull the
  next squad up to 1.25s ahead of the wall. The borrowed lead is repaid
  when that squad finishes, so later waves stay on their authored times.
  Shorter beats, breathers and the boss lead do not move.
  A hot gap that is still longer than 4s spawns one V wing (two light
  enemies, at most two wings per sector) through `FormationSlots` and
  `SpawnSafety`. Typing runs leave the clock alone.

## Tests

- `tests/stage/test_wave_runtime.gd`
- `tests/boss/test_boss_pressure.gd`

## Left

- Snake followers are not path-sampled. A follow delay that matches the
  wave interval would need a `FormationSlots` change, which this wiring
  does not own.
- Filler wings only repeat an enemy that already spawned with hp ≤ 2 and
  no death spawn, so a late unique enemy is not pulled forward.
