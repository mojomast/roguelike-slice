# EVO-ENC-1

## Done

- Added `EncounterPacingDef`, an exported Resource containing all six phase
  durations and intensity targets, spawn-scale bounds, immediate-threat and
  free-space safety limits, dead-period timing, and fast-clear performance
  tuning.
- Added `data/encounter/default_pacing.tres` with the default pacing values.
- Added `EncounterMetrics`, a headless-safe RefCounted metrics buffer fed by
  plain per-tick values. It tracks hostile and threatening projectiles, time
  since damage, enemy population, free movement area, kills, and active hazards.
  A fixed 1,024-sample ring bounds memory; rolling aggregates are time-weighted
  and support variable positive dt without wall-clock or RNG access.
- Added `EncounterDirector`, a pure RefCounted state machine with deterministic
  INTRO -> BUILD_UP -> PRESSURE -> PEAK -> RECOVERY -> REWARD cycling. It returns
  exactly `phase`, `intensity`, `spawn_scale`, `allow_spawn`, and `reasons` from
  `tick(dt, metrics)`.
- Intensity rises through combat phases, recovery and reward suppress new
  spawns, and the current immediate-threat count or free movement area can engage
  the safety valve. The valve rejects spawning and reduces `spawn_scale` on every
  unsafe tick, including fixed-difficulty and Daily modes.
- Empty combat stretches beyond the configured threshold produce a `dead_period`
  reason and set the public detector flag. RECOVERY and REWARD reset and exempt
  the detector.
- Sustained fast clears after the warm-up and recent-damage grace compress only
  combat-phase durations, down to the configured scale. Fixed-difficulty and
  Daily locks ignore this performance term. The module exposes no enemy-HP
  channel and never inflates HP.
- Added exactly the four requested GUT test functions and all four Godot-generated
  script UID files. No existing source, test, data, scene, registration,
  autoload, input-map, or project file was edited. Everything is uncommitted.

## Test results

### Targeted

Command:

```sh
timeout 600 tools/run_tests.sh -gselect=test_encounter_director.gd
```

Final result: **passed**, 1 script, **4/4 tests**, **526 assertions**, 0.513 s.

- `test_phases_cycle_intro_buildup_pressure_peak_recovery_reward`: verifies the
  complete phase order and wrap, rising combat intensity, bounded output, and
  recovery/reward spawn suppression.
- `test_safety_valve_prevents_impossible_density`: verifies threat and free-space
  triggers, scale reduction, recovery when safe, and identical safety behavior
  in normal, fixed, and Daily modes.
- `test_dead_periods_are_detected`: verifies threshold crossing, reset on enemy
  activity, recovery/reward exemptions, and the bounded metrics ring.
- `test_director_is_deterministic_and_respects_fixed_locks`: verifies identical
  scripted replays, fixed/Daily output equivalence despite different kill rates,
  faster combat completion for strong clears, and the absence of an HP output.

The first targeted run passed 3/4 tests with 525/526 assertions. The sole failure
was in this ticket's new test harness: it compared the next cycle's INTRO
intensity with the previous cycle's PEAK. Resetting the harness's monotonic
comparison at RECOVERY fixed that assertion; production code was unchanged.

### Whole suite

Command:

```sh
timeout 2400 tools/run_tests.sh
```

Result: **no failures**: **540 scripts**, **2,284 tests**, **2,280 passing**,
**4 pending/risky**, **117,600 assertions**, 808.069 s. The pending entries were
the three existing RenderingDevice-unavailable Neon Storm checks and the existing
stage-3 chronological-wave check. GUT reported six warnings and two deprecations;
Godot also emitted its suite-level ObjectDB/resource cleanup diagnostics. No test
failed and no new pending test was introduced.

Godot's import pass generated five unrelated untracked PNG `.import` sidecars
under `docs/progress/`; these were removed after the test runs so the final
lease contains only the requested deliverables.

## Left for the WIRE ticket

- Feed current values into `EncounterMetrics` from the owning world/stage
  systems, call the director at fixed dt, and honor `allow_spawn` before any new
  ordinary encounter spawn.
- Apply `spawn_scale` exactly once to the intended spawn clock and compose it
  with `ResolvedDifficulty` without double-multiplying performance factors or
  introducing enemy-HP scaling.
- Pass the fixed-difficulty and Daily flags at configuration time. Safety and
  dead-period detection intentionally remain active under those locks.
- StageDirector, GameWorld, RunController, WeaponSystem, CombatKit, project
  settings, and all other integration surfaces remain untouched by this ticket.

## Assumptions

- Immediate threats mean projectiles inside the supplied player threat radius
  plus active hazards. Total hostile projectiles inform rolling metrics and the
  dead-period detector but do not trigger the safety valve by themselves.
- A dead period requires both zero enemy population and zero hostile projectiles
  for at least `dead_period_s` during INTRO, BUILD_UP, PRESSURE, or PEAK. A zero
  threshold disables the detector.
- RECOVERY and REWARD are protected low-intensity phases with no new spawns;
  their durations are never shortened by clear performance.
- INTRO holds its target intensity. BUILD_UP, PRESSURE, and PEAK interpolate from
  the preceding combat target to their own target; RECOVERY and REWARD apply
  their targets directly, forcing an immediate downshift at the recovery boundary.
- Fast-clear strength uses rolling kills per second after `performance_warmup_s`
  and only while `seconds_since_player_damage` meets `recent_damage_grace_s`.
  Fixed and Daily modes neutralize this term, not the independent safety valve.
- Metrics ignore non-positive dt. Rolling averages use included sample duration,
  and rolling kill counts are clipped proportionally at the requested window edge.
- Existing tests were read-only; none blocked this work.
