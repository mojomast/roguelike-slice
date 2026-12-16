# EVO-WPN-GRAV: Graviton Well behaviour

## Done

- Added `src/weapons/archetypes/behaviours/graviton_well_behaviour.gd`
  (`GravitonWellBehaviour extends ArchetypeBehaviour`).
- Implemented the base A02 anomaly: `on_fire` spawns bounded temporary wells
  (position, radius, strength, ttl), `on_tick(dt, ctx)` ages/expires them and
  emits per-target and compatible-projectile velocity nudges in `outputs()`.
  Pull strength decays linearly with distance and nothing in the world is
  mutated by the behaviour.
- Expired wells collapse into attributed `EffectEvent` damage submitted through
  `EffectBudget`; damage scales with the number of targets in radius so dense
  groups gain much more than a lone target. Events carry `archetype_id`,
  `source_id`, `effect_id`, `target_id`, damage and `damage_kind`.
- Implemented both evolutions from the real `data/archetypes/graviton_well.tres`
  definition:
  - `perihelion_engine`: compatible projectiles within the well are captured
    (bounded by the def's `orbit_cap`) and orbit once for `orbit_seconds`
    before release with `release_damage_scale` attributed damage.
  - `tidal_cathedral`: two linked wells are spawned around the fire position
    within `link_range`, share the `corridor_seconds` lifetime, and produce one
    collapse resolution at the midpoint plus an outward `shockwave` output
    scaled by `collapse_damage_scale`.
- Honours `charge_affinity` (`USES`) via `on_charge_stage`: stages accumulate
  bounded charge energy (up to 3) that scales the next well's radius, strength
  and collapse damage.
- Documented the narrow behaviour context contract at the top of the file. The
  caller-supplied `rng` is accepted but not consumed; all ordering and math are
  deterministic without wall clocks or global RNG.
- Every collection/counter has a documented constant cap (`caps()` /
  `counters()`), and submissions are additionally bounded by `EffectBudget`.
- `snapshot()` returns JSON-safe data (version key `v: 1`) with float values on
  a 1e-6 grid so default JSON stringify/parse round-trips exactly; `restore()`
  reproduces subsequent outputs. `on_swap`/`on_swap(false)` clears all runtime
  state, pending outputs and releases reserved secondaries.
- Added `tests/weapons/archetypes/behaviours/test_graviton_well_behaviour.gd`
  with the four exact named tests:
  `test_base_mechanic_runs_headless_and_is_deterministic`,
  `test_both_evolutions_change_the_outputs`,
  `test_bounds_hold_under_a_flood_of_events`,
  `test_snapshot_round_trips_and_swap_is_clean`.
- Godot generated `.uid` files for both new `.gd` files; both are kept.
- No existing source, data, scene, autoload, input or test file was edited.

## Test results observed

- `timeout 600 tools/run_tests.sh -gselect=test_graviton_well_behaviour.gd`
  - Passed: 4/4 tests, 4,340 assertions, 1.024 seconds.
- `timeout 2400 tools/run_tests.sh`
  - Exit code 0; no failures: 537 scripts, 2,276 tests, 2,272 passing,
    4 pending/risky, 120,443 assertions, 837.755 seconds.
  - The 4 pending entries are the existing three RenderingDevice-unavailable
    Neon Storm tests and the documented stage-3 chronological-wave pending test.
  - Existing unrelated engine cleanup warnings were printed; no new failures.

## Left

- No runtime wiring by design (new files only). A later coordinator WIRE ticket
  owns applying `outputs()` spawn/nudge requests and feeding targets, incoming
  projectiles, fixed dt and `EffectBudget.begin_tick/drain`.
- Behaviour presentation/VFX assets and audio are outside this ticket.

## Assumptions

- `outputs()` drains and returns pending requests since the previous call; this
  matches the wire-side model of applying each tick's outputs once. Pending
  requests are included in snapshots and bounded to 128.
- "Compatible incoming projectiles" means `ProjectileClass.can_cancel` or
  `can_absorb` (CANCELLABLE, REFLECTABLE, ABSORBABLE); UNREFLECTABLE and
  SPECIAL projectiles are ignored.
- On collapse, "attributed damage per target" is emitted per affected target
  (bounded to 32 targets) with a density multiplier `1 + 0.5 * (count - 1)`;
  Tidal Cathedral's "one collapse event" is one collapse resolution for the
  linked pair (one collapse output plus one shockwave output) rather than two
  independent well collapses.
- Floating-point gameplay values are quantised to 1e-6 at state updates so
  snapshot/restore is exact through Godot's default JSON text round-trip.
- The real `ArchetypeLibrary`-loaded `graviton_well` definition is used in all
  tests; evolution ids and params come from its `evolutions` rows.
