# EVO-WPN-SOLAR

## Done

- Added standalone, headless-safe `SolarLanceBehaviour` with no runtime wiring or
  edits to existing source, data, scenes, input maps, project settings or tests.
- Implemented a sustained beam driven by `on_charge_stage`: charge geometry and
  damage use `ChargeStageDef`, committed aim has a capped angular speed, and an
  overload release locks aim and imposes a cooldown.
- Beam spawn requests expose length, width, direction, damage-per-tick, tick
  interval and TTL. Scripted targets are checked against the same segment
  geometry, and damage is submitted with source/archetype/target attribution.
- Implemented both evolutions from the real `data/archetypes/solar_lance.tres`:
  - Heliocentric Oath creates a bounded, short-lived generation-1 sunline that
    repeats 25% damage without deriving another trigger chain.
  - Corona Requiem uses its authored commitment duration and widens once after
    an attributed kill during overload, including the authored width cap.
- Added bounded pending outputs, active/pending sunlines, inspected targets and
  incoming projectiles, and per-tick budget submissions. `counters()` exposes
  live gauges only. Swap-out clears state and releases live sunline reservations.
- Added JSON-safe snapshot/restore, including pending spawn requests. Numeric
  event/request boundaries use a 0.000001 quantum so restored outputs reproduce
  the original dictionaries exactly after full-precision JSON serialization.
- Added the four exact requested GUT tests and the Godot-generated `.uid` files
  for both new GDScripts.

## Test results observed

- `timeout 600 tools/run_tests.sh -gselect=test_solar_lance_behaviour.gd`
  - Final targeted run: 4/4 tests passed, 845 assertions, 0.476 seconds.
  - Covers deterministic replay from scripted contexts, base overload geometry
    and attributed hits, capped aim tracking, both authored evolutions, 512
    targets plus 512 incoming projectiles and 256 kill callbacks per flood tick,
    collection/budget caps, JSON snapshot continuation and clean swap-out.
- `timeout 2400 tools/run_tests.sh`
  - Passed with exit code 0: 537 scripts, 2,276 tests, 2,272 passing tests,
    116,948 assertions, 4 pending/risky tests and no failures in 755.867 seconds.
  - The full run also executed all four Solar Lance tests successfully.
  - Pending entries are the three RenderingDevice-unavailable Neon Storm checks
    and the existing stage-3 chronological-wave check. The suite printed its
    existing six GUT warnings, two deprecation notices and unrelated engine
    cleanup/leak warnings; none came from the Solar Lance test file.

## Left

- No runtime wiring by design. The coordinator's WIRE ticket owns selecting an
  evolution, feeding fixed-step contexts and charge stages, draining budget
  events, applying spawn requests, and forwarding attributed kills.
- The WIRE layer must preserve the external `EffectBudget` secondary reservation
  alongside a behaviour snapshot when restoring into a live runtime. The snapshot
  test mirrors that existing reservation explicitly before comparing continuations.

## Assumptions

- The actual archetype resource is authoritative: its two evolutions are
  Heliocentric Oath and Corona Requiem.
- Full commitment means the positive overload stage reported by the configured
  `ChargeStageDef`; overhold decay to a lower stage therefore cannot trigger
  overload-only evolution effects.
- `outputs()` is a draining API. Beam origins follow subsequent context positions,
  while a committed overload keeps its release aim. Heliocentric sunlines retain
  their release geometry.
- Incoming projectile classifications are inspected only as a bounded context
  gauge because Solar Lance has `reflect_affinity = NONE`; it does not cancel,
  reflect or mutate incoming projectiles.
- No existing test blocked this ticket. All changes remain uncommitted.
