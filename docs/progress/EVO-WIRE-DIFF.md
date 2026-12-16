# EVO-WIRE-DIFF — resolved difficulty GameWorld wiring

## Done

- `GameWorld.step()` now builds resolver inputs through
  `DifficultyProfileProbe.build_inputs(...)`, calls
  `ResolvedDifficulty.resolve(...)` once per advanced tick, and stores the complete
  profile and source-by-source breakdown in `ctx.resolved_difficulty`.
- Spawn rate, enemy HP, bullet speed, enemy fire rate, damage taken,
  invulnerability, telegraph scale/bias, and capsule drop bonus now come from that
  profile. Spawn heat is included in the resolved spawn channel and is not
  multiplied a second time.
- The director's already-computed intensity is passed as `encounter_intensity`
  with a zero `recent_performance` delta. This preserves the old formulas rather
  than adapting twice. Rule/pressure/route modifiers remain downstream in their
  existing consumers and are not fed back into the GameWorld-owned channels.
- Daily mode is observed from the existing CLI option and
  `EventBus.run_options_changed`. Daily and steady/fixed profiles suppress
  performance adaptation while retaining selected-level scales and build heat.
  Daily with dynamic difficulty explicitly enabled therefore now follows C7;
  default Daily behaviour is unchanged because dynamic difficulty is off by
  default.
- `DifficultyProfileProbe.ProfileContext` extends `WorldContext` only to add the
  typed `resolved_difficulty: Dictionary` field. This was necessary because
  `src/components/world_context.gd` is outside this ticket's lease. All existing
  context behaviour remains inherited.
- Added cap-only identity protection. If a combined resolver bound would change a
  legacy value, the applied/top-level value and breakdown `final` stay at the
  legacy number and the resolver's bounded number is recorded as
  `breakdown[channel].capped_preview`.
- Added `tests/core/test_resolved_difficulty_wiring.gd` with exactly the three
  requested test functions. Godot generated the two requested new `.uid` files.
  Everything is uncommitted.

## Cap audit

No currently reachable GameWorld-owned value needs the observe-only fallback.
The relevant extrema are:

| Channel | Current GameWorld-owned extreme | Resolver bound | Result |
|---|---:|---:|---|
| Spawn rate | 2.2149 | 2.25 | Below cap |
| Enemy HP | 1.35 | 1.35 | Equal to cap; unchanged |
| Bullet speed, before existing downstream rule multipliers | 1.534 | 2.50 | Below cap |
| Fire rate | 1.15 | 1.50 | Below cap |
| Damage taken | 1.15 | 1.15 | Equal to cap; unchanged |
| Invulnerability | 1.80 | 1.80 | Equal to cap; unchanged |
| Telegraph scale | 1.40 | 1.40 | Equal to cap; unchanged |
| Telegraph bias | 0.20 | 0.20 | Equal to cap; unchanged |
| Performance drop bonus | 0.25 | 1.00 | Below cap |
| Game speed | 1.00 | 1.00 | Equal to cap; unchanged |

Thus there are no live `capped_preview` channels or changed balance numbers to
list. The wiring test also uses a synthetic spawn subtotal of 4.4298 to verify
that the legacy 4.4298 remains applied while `capped_preview` records 2.25. That
synthetic input is not shipped balance.

## Tests observed

### Targeted

```sh
timeout 600 tools/run_tests.sh -gselect=test_resolved_difficulty_wiring.gd
```

Result: **passed**, 1 script, **3/3 tests**, **207 assertions**, 0.474 s on the
final targeted run.

- `test_wired_profile_matches_previous_values_for_default_runs`: 45 assertions;
  Story, Easy, Normal, Hard, dynamic adaptation, build heat, and default Daily
  values match the legacy bridge/heat formulas within 1e-6.
- `test_breakdown_is_observable_on_the_world_context`: 135 assertions; every
  resolved channel and breakdown source is visible, applied values match the
  profile, and the synthetic cap preview preserves legacy behaviour.
- `test_daily_and_fixed_modes_ignore_performance_adaptation_when_wired`: 27
  assertions; an adapted control rises, while fixed and Daily profiles zero
  effective performance intensity and preserve level/build channels.

### Whole suite

```sh
timeout 2400 tools/run_tests.sh
```

Result: **passed with the existing four pending/risky entries**, exit code 0;
**540 scripts**, **2,283 tests**, **2,279 passing**, **4 pending/risky**,
**0 failing**, **117,280 assertions**, 985.656 s. The JUnit report records all
three new wiring tests as passing. The pending entries are the three
RenderingDevice-unavailable Neon Storm checks and the existing stage 3
chronological-reorder check. Existing GUT warnings and engine cleanup/leak
diagnostics were also emitted; there were no test failures.

The import pass regenerated five unrelated PNG `.import` sidecars under
`docs/progress/`; those generated artifacts were removed. No existing test or
source outside the lease was edited.

## Left

- HUD/debug-overlay rendering and report formatting can consume
  `ctx.resolved_difficulty` in their own owning tickets; no UI file belongs to
  this lease.
- Moving downstream rule/route/pressure factors into `authored_sector` requires
  consumer migration so those factors are not multiplied twice. Local rank,
  pattern, elite/size, tempo, conditional-event, and Endless factors likewise
  remain for their explicit integration tickets.
- No balance retune or cap-policy change is included.

## Assumptions

- The profile describes the values GameWorld itself applies per tick. Existing
  downstream multipliers remain visible in their current consumers until their
  wiring tickets migrate them.
- Fixed difficulty means the existing steady-difficulty accessibility lock. It
  does not remove selected-level scales or OverkillHeat.
- Daily suppression of an explicitly enabled dynamic director is the intended C7
  integration change identified by DIFFICULTY_AUDIT; all default and pinned-sim
  paths remain identity-preserving.
- `game_speed` stays in the observable profile but is not applied by GameWorld,
  matching the existing ownership of that accessibility setting.
- Existing tests were read-only; none blocked this work.
