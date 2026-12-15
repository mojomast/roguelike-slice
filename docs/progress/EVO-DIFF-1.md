# EVO-DIFF-1 — resolved difficulty audit and profile

## Done

- Added `docs/evolution/DIFFICULTY_AUDIT.md`. It traces spawn rate, enemy HP,
  bullet speed, fire rate, damage taken, invulnerability, telegraphs, capsule
  drops, and related scrap rewards to their current source lines. It covers
  DifficultyDirector, DifficultyLevel, OverkillHeat, Pew Pressure, routes,
  sector modifiers, upgrades/relics/events, SectorPacing/IntensityCurve, rank,
  sized enemies, live waves, Endless, and the boss attack scheduler.
- The audit includes reachable worst-case main-path products for all four
  selected levels, distinguishes bounded global products from local/unbounded
  factors, compares steady/fixed and Daily behaviour, and records that the
  bridge's use of the fire-rate table for spawning is documented and appears
  intentional.
- Added pure, static, headless-safe `ResolvedDifficulty.resolve(inputs)` in
  `src/core/resolved_difficulty.gd`. It has no scene, clock, RNG, thread,
  RenderingDevice, or file dependency.
- The resolver returns spawn rate, enemy HP, bullet speed, fire rate, damage
  taken, invulnerability, telegraph scale, telegraph bias, drop bonus, and game
  speed. Every channel has a source-by-source breakdown, pre-accessibility
  subtotal, override marker/value, minimum, cap, and final value.
- Current DifficultyLevel, DifficultyDirector, and OverkillHeat formulas are
  reused for the identity path. Global constants cap every final channel after
  all stacked inputs and accessibility overrides.
- `fixed_lock`, accessibility `steady_difficulty`, and `daily` suppress
  performance adaptation. Fixed retains pressure and build heat; Daily also
  neutralizes pressure, matching `RunOptions.effective_pressure()`.
- Added `tests/core/test_resolved_difficulty.gd` with exactly the four requested
  test functions. Godot's import generated the two requested `.uid` files.
- No existing source, scene, setting, data, asset, registration, or test file was
  edited. No wiring was added. Everything is uncommitted.

## Tests observed

### Targeted

Command:

```sh
timeout 600 tools/run_tests.sh -gselect=test_resolved_difficulty.gd
```

Result: **passed**, 1 script, **4/4 tests**, **198 assertions**, 0.422 s.

- `test_identity_inputs_reproduce_current_game_world_values`: table-driven
  Story, Easy, Normal, and Hard cases, including pressure, build heat, dynamic
  intensity, additive drops, and both telegraph channels.
- `test_combined_multiplier_respects_global_caps`: extreme stacked values engage
  every upper cap; extreme overrides also engage every lower bound.
- `test_fixed_and_daily_modes_ignore_performance_adaptation`: both modes zero
  the effective performance intensity while preserving their respective
  pressure/build behaviour.
- `test_accessibility_overrides_apply_last`: every channel resolves to its
  absolute accessibility override while its breakdown retains the unchanged
  pre-accessibility subtotal.

### Whole suite

Command:

```sh
timeout 2400 tools/run_tests.sh
```

Result: **passed**, exit code 0; **532 scripts**, **2,263 tests**, **2,259
passing**, **4 pending/risky**, **0 failing**, **116,024 assertions**, 1099.153 s.
The four pending entries were three RenderingDevice-unavailable Neon Storm
checks and the existing stage 3 chronological-reorder pending check. The run
also emitted GUT warnings and engine cleanup/leak diagnostics; there were no
test failures and the targeted resolver run emitted none.

The import step created five unrelated untracked PNG `.import` sidecars under
`docs/progress/`; those generated artifacts were removed. The final lease check
contains only the six requested deliverables.

## Left for the WIRE ticket

- Wire GameWorld/RunController and consumers to one resolved profile without
  multiplying any resolved factor a second time. GameWorld, RunController,
  WeaponSystem, and CombatKit remain untouched by this ticket.
- Decide how to pass local rank, pattern, elite/size, tempo, conditional-event,
  and Endless factors through `authored_sector`; otherwise those local factors
  remain outside the new global caps, as the audit explicitly warns.
- Treat Daily suppression of dynamic performance as an observable integration
  change and add a runtime equivalence test when wiring it. Current live Daily
  only forces pressure 0 and a deterministic seed/gift.
- Reconcile boss scheduler windup, telegraph scale, planner bias, beam duration,
  Sniper Orbit timing, and non-scripted fallback fire scaling separately; this
  ticket only audits them.

## Assumptions

- `authored_sector` contains channel multipliers/additive values, not raw HP or
  pixels/second. Multiplicative identities are 1; `drops` and `telegraph_bias`
  identities are 0.
- `build_power` is the offense float already returned by
  `OverkillHeat.offense()`, so weapon/rule inspection stays outside this pure
  module.
- `encounter_intensity` is the current normalized director intensity.
  `recent_performance` is either a normalized delta or a dictionary containing
  `intensity_delta`; zero exactly reproduces an already-computed current
  director intensity. Dynamic adaptation remains opt-in through accessibility.
- `pressure` accepts either the Pew Pressure ladder number or an
  already-compiled channel dictionary. `bullet_speed_mult` and
  `capsule_drop_bonus` aliases allow direct RuleSet-derived input.
- Accessibility overrides are absolute channel values and are the last
  arithmetic stage. The final safety clamp follows them so no source, including
  accessibility, can exceed a published global bound.
- The profile models global resolved channels. Authored drop probability still
  clamps separately in DropTable, and entity/pattern-local factors must be
  supplied as inputs if they are intended to share the same final cap.
- Existing tests were read-only; none blocked this work.
