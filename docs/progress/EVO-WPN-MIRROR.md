# EVO-WPN-MIRROR

## Done

- Added standalone, `RefCounted` `MirrorEngineBehaviour`, configured by the real
  `ArchetypeLibrary` Mirror Engine definition and an optional evolution id.
- `on_tick` captures only `REFLECTABLE` and `ABSORBABLE` incoming projectiles,
  sorted by projectile id and deduplicated within the bounded id history.
  `CANCELLABLE`, `UNREFLECTABLE`, `SPECIAL` and unknown classes are not captured.
- `on_fire` submits one attributed gameplay `EffectEvent` per volley. Accepted
  volleys expose bounded spawn requests through `outputs()`; capture cues are
  cosmetic-only events. A release that cannot fit the event, secondary or output
  budget leaves the store intact for a later attempt.
- Perfect `on_reflect` multiplies current stored energy by 1.5, with total stored
  energy capped at 64. Charge affinity is honoured: stages 0/1/2/3 give newly
  captured projectiles 1.0/1.5/2.0/3.0 times the base energy.
- Implemented both authored evolutions using their `.tres` params:
  - `parallax_choir`: capture cap 8, up to 3 offset echoes at 0.35 damage scale,
    one per distinct captured projectile interaction family;
  - `silver_eventide`: capture cap 6, and only a full store transforms into one
    piercing mirror lance at 1.4 damage scale and width 28.
- Bounded the capture store to 8, incoming scratch rows to 64 per tick, tracked
  ids to 64, pending outputs to 64 and echoes to 3. The shared `EffectBudget`
  retains its own event, secondary, depth and history limits.
- Added JSON-safe `snapshot()` / `restore()` with version 1 data, including the
  store, deduplication ids, charge stage and pending outputs. Vector2 output
  positions and velocities are encoded as numeric arrays. `on_swap(false)`
  clears all transient state and pending outputs.
- Added exactly the four requested GUT tests and Godot-generated `.uid` files for
  both new scripts. No existing source, data, scene, project or test file changed.

## Test results observed

- `timeout 600 tools/run_tests.sh -gselect=test_mirror_engine_behaviour.gd`
  - Final run: 4/4 tests passed, 494 assertions, 0.425 seconds.
  - The base test runs the same scripted context twice with seed 8128 and compares
    outputs, submitted events and counters.
  - Evolution checks use the real library-loaded definition and verify distinct
    echoes and the full-store piercing lance numerically.
  - The bounds check supplies 1,075 projectiles, including a 100-projectile tick,
    and checks behaviour and budget caps after every tick.
  - The persistence test performs a full-precision JSON stringify/parse restore,
    including undrained outputs, then compares the next volley and clean swap-out.
- `timeout 2400 tools/run_tests.sh`
  - Passed with no failures: 537 scripts, 2,276 tests, 2,272 passing tests,
    116,597 assertions, 4 pending/risky tests, 815.064 seconds.
  - Pending entries are the three existing RenderingDevice-unavailable Neon Storm
    tests and the documented stage-3 chronological-wave check.
  - The suite printed its existing unrelated warnings, six GUT warnings and exit
    cleanup/leak warnings; the Mirror Engine tests passed without warnings.
- Godot's import created unrelated untracked `.png.import` files beside existing
  progress images. Those generated side files were removed; they are not part of
  this change.

## Left

- Runtime integration belongs to the coordinator's WIRE ticket: feed fixed-tick
  contexts, drain accepted budget events, apply and expire spawn requests, and
  call `release_secondaries()` as those spawned entities expire.
- Presentation, audio, live projectile removal on capture and mapping the generic
  spawn `kind` values to concrete weapon payloads are intentionally unwired.
- Balance tuning beyond the authored evolution params remains for the balance lab.

## Assumptions

- The narrow incoming context has no separate family key, so a projectile family
  is its `ProjectileClass` interaction label (`reflectable` or `absorbable`).
- Charge boosts energy at capture time; changing charge stage does not
  retroactively rescale projectiles already in the store. Perfect reflection does
  scale the current store and remains bounded across repeated events.
- Silver Eventide releases a normal counter-volley when its store is non-empty but
  not full; the lance transformation occurs exactly at its authored capture cap.
- `outputs()` is a draining read. The caller owns the `EffectBudget`, the seeded
  RNG and accepted secondary lifetimes; none is duplicated or serialized by the
  behaviour. The definition and selected evolution are configuration, not world
  state, although the evolution id is also preserved in snapshots.
- Full-precision JSON is used for exact floating-point output round-trips.

No existing test blocked this ticket. All changes remain uncommitted and are
limited to the assigned files.
