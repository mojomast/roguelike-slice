# Program F difficulty audit

## Scope and reading

This audit traces the live Shotty Pew Pew 2 path, not just the four values in
`DifficultyLevel`. Line numbers refer to the current source. A multiplier is
called **global** when `GameWorld` or the compiled sector rules apply it to a
whole encounter, and **local** when an enemy, pattern, route event, or boss owns
it. That distinction matters for the worst-case tables: rank and stackable
upgrades do not provide a finite campaign-wide maximum.

The new `ResolvedDifficulty` is a pure profile calculator only. It is not wired
into this audit's source paths; the later WIRE ticket must preserve the current
order where identity behaviour is required and must pass local rank/size factors
through `authored_sector` if those factors are to be covered by the new caps.

## Current resolution order

The main per-tick path is:

```text
performance intensity = DifficultyDirector.intensity(), in [0, 1]
performance spawn = lerp(1.0, 1.8, intensity)
performance bullet = lerp(1.0, 1.3, intensity)
performance drop = lerp(0.0, 0.25, intensity)

build offense = max(0, damage) * max(0, fire rate)
                * (1 + 0.12 * (extra copies + max(0, layers - 12)))
enemy HP heat = clamp(1 + max(0, offense - 1) * 0.08, 1, 1.35)
spawn heat = clamp(1 + max(0, enemy HP heat - 1) * 0.20, 1, 1.08)

spawn clock rate = performance spawn * DifficultyLevel.fire_rate(level)
                   * spawn heat
ctx.enemy_hp_scale = enemy HP heat
ctx.bullet_speed_scale = performance bullet * DifficultyLevel.bullet_speed(level)
ctx.enemy_fire_scale = DifficultyLevel.fire_rate(level)
ctx.damage_taken_scale = DifficultyLevel.damage_taken(level)
ctx.invuln_scale = DifficultyLevel.invuln_scale(level)
ctx.telegraph_bias = DifficultyLevel.telegraph_bias(level)
ctx.telegraph_scale = DifficultyLevel.telegraph_scale(level)
ctx.drop_bonus_scale = performance drop
```

Sources: `src/core/difficulty_director.gd:47-49,94-116`,
`src/core/difficulty_bridge.gd:54-91`, `src/core/overkill_heat.gd:23-35`, and
`src/core/game_world.gd:326-348,427-442`. `DifficultyDirector` is disabled by
default, and disabled output is exactly spawn/bullet 1 and drop 0
(`src/core/difficulty_director.gd:79-85,101-116`).

The stage then advances `_spawn_time` by `dt * max(spawn_rate, 0)` at
`src/stage/stage_director.gd:402-405`. Enemy bullets additionally multiply the
compiled rule value at the actual emission site:
`rules.bullet_speed_mult * ctx.bullet_speed_scale`
(`src/components/emitter.gd:81-89` and
`src/enemies/behavior_driver.gd:170-178`).

### Does spawn using the fire-rate table look intentional?

Yes, although the API name is misleading. `DifficultyLevel.FIRE_RATE` explicitly
says "Enemy fire rate and stage spawn density" at
`src/core/difficulty_level.gd:23-25`; `DifficultyBridge.spawn_rate()` deliberately
reads that table at `src/core/difficulty_bridge.gd:54-59`, and the original mode
notes name both fire and spawn density. This should not be silently "fixed" as a
copy/paste bug. A resolved profile should expose separate `spawn_rate` and
`fire_rate` channels even though today's level factor is shared.

## Channel-by-channel multipliers

### Spawn rate and encounter density

| Source | Computation and stacking |
|---|---|
| Dynamic performance | `1.0 -> 1.8` by intensity, `src/core/difficulty_director.gd:30-36,101-105`. Multiplies the level and heat values. |
| Selected level | Story/Easy/Normal/Hard = `0.60 / 0.75 / 1.0 / 1.15`, `src/core/difficulty_level.gd:25,68-69`. Used through `DifficultyBridge.spawn_rate()`. |
| Build power | HP heat is converted to spawn heat, `src/core/overkill_heat.gd:29-35`; GameWorld multiplies it last at `src/core/game_world.gd:341-342,440-442`. The nominal spawn cap is 1.08, but HP heat is capped at 1.35 first, so the live path's reachable heat maximum is **1.07**. |
| Sector pacing | Not a scalar multiplier. Hot, empty gaps add up to a 1.25 s lead to the spawn clock (`src/stage/sector_pacing.gd:7-15,35-47`), called at `src/stage/stage_director.gd:410-417`. The lead is later repaid. |
| Rank and authored waves | Rank adds `floor(rank * 0.75)` members to multi-member waves at `src/stage/stage_director.gd:223-237`. Elite chance is `clamp(0.04 * rank, 0, 0.12)` at lines 120-122 and 294-295. Rank itself is `(sector + 0.08 * power) * rules.rank_rate` at `src/core/game_world.gd:422-424`. |
| Live fallback | Wall-clock gaps can dispatch extra single-enemy squads independently of the scaled authored clock, `src/stage/stage_director.gd:154-208,382-393,448-450`. |
| Pressure, route, upgrades, relics, events | Pressure 2 multiplies `rank_rate` by 1.25 (`data/pressure/p2_angry_swarm.tres:14-16`). Sector modifiers reach 1.20, route Hot Sector adds one rank, and other upgrade/event/relic rules use the same multiplicative `RuleSet` path (`src/upgrades/rule_set.gd:68-95`, `src/core/run_state.gd:127-159`, `src/core/run_flow_helpers.gd:72-83`). These change density indirectly rather than multiplying `director.spawn_rate`. |

`IntensityCurve` shortens build/breather durations and raises planned intensity
at higher normalized difficulty (`src/run/intensity_curve.gd:51-89,115-148`),
but `SectorPacing` currently uses the beat **kind**, not the sampled intensity,
when deciding catch-up (`src/stage/sector_pacing.gd:26-47,62-71`). It therefore
must not be multiplied into spawn rate a second time.

### Enemy HP

| Source | Computation and stacking |
|---|---|
| Build power | `OverkillHeat.hp_scale()` gives 1.0 through 1.35, `src/core/overkill_heat.gd:14-17,29-31`. GameWorld multiplies current max HP and refills HP on spawned enemies and recursive boss parts at `src/core/game_world.gd:427-456`. Selected level and dynamic performance do not directly scale HP. |
| Stage elite | `EnemyFactory.ELITE_HP_MULT = 1.8`, assigned from base definition HP at `src/enemies/enemy_factory.gd:7-9,107-114`; heat is applied after the factory, so elite HP reaches base * 1.8 * 1.35 = **2.43x**. |
| Size tier | Non-elite brute/elite-tier/giant resources use HP multipliers 2.0/1.8/5.0. Factory assignment is at `src/enemies/enemy_factory.gd:120-129`; a sized elite keeps the stage-elite HP instead of multiplying both. A non-elite giant followed by heat reaches **6.75x** base HP. Tier eligibility is checked before GameWorld's heat multiplication. |
| Weak points and armour | `BossPressure.core_damage_scale()` and hitbox armour change damage received, not max HP (`src/boss/boss_pressure.gd:112-128`, `src/boss/boss_factory.gd:45-60`). They must not be folded into the HP multiplier. |

### Enemy bullet speed

The final ordinary pattern speed is:

```text
PatternDef.speed * (1 + PatternDef.rank_speed * rank)
* compiled_rules.bullet_speed_mult
* performance bullet
* DifficultyLevel.bullet_speed(level)
```

See `src/bullets/pattern_def.gd:45-50`,
`src/bullets/pattern_runner.gd:9-22,83-102`,
`src/components/emitter.gd:86-89`, and
`src/enemies/behavior_driver.gd:170-178`. The level table is
`0.60 / 0.75 / 1.0 / 1.18` (`src/core/difficulty_level.gd:20-22`).
`speed_step` is also multiplied by the same global speed factor at
`src/bullets/pattern_runner.gd:20-22`.

The compiled rule can itself contain several multiplied sources:

- Pressure 1: 1.12 (`data/pressure/p1_hot_barrels.tres:14-16`).
- Bounty Corridor route: 1.12 (`src/core/run_state.gd:41-47,151-159`).
- Largest shipped sector-modifier value: Grudge Match 1.25
  (`data/modifiers/grudge_match.tres:11-14`), applied after the route by
  `src/core/run_flow_helpers.gd:72-83`.
- A conditional run event can add another 1.05 multiplier
  (`src/run/event_library.gd:118`, `src/upgrades/effects/effect_engine.gd:72-85,120-131`).
- Endless multiplies the then-current base by a soft-capped factor approaching
  2.4 (`src/run/endless_director.gd:31-41,111-116,162-167` and
  `src/run/run_meta.gd:546-554`).
- Bullet Time and some sector modifiers reduce the rule value. They use the same
  product, not a separate accessibility override.

There is no combined cap across rule, performance, level, and pattern-rank
factors today. Rank has no global upper bound in the main path.

### Enemy fire rate

| Source | Computation and stacking |
|---|---|
| Selected level | The shared FIRE_RATE table is `0.60 / 0.75 / 1.0 / 1.15`. Ordinary emitters use `pace = (1 + 0.15 * rank) * enemy_fire_scale` and `interval / pace` (`src/components/emitter.gd:51-75`). Boss intervals divide by the scale at `src/boss/boss_brain.gd:500-505`, and the boss attack clock receives `dt * enemy_fire_scale` at lines 508-523. |
| Rank | Ordinary emitters use `1 + 0.15 * rank`; pressure/route/upgrades can raise rank through `rank_rate`. Pattern bullet count also grows separately through `rank_count` (`src/bullets/pattern_def.gd:30-32,45-46`). |
| Enemy size tempo | Entity tempo multiplies component dt (`src/components/entity.gd:20-23,38-43`). Size tempo, anger, and meal buff multiply at `src/components/enemy_size.gd:67-76,108-110`; authored values live in `src/enemies/enemy_size_def.gd:17-20,69-76,93-98` and `data/enemy_sizes/*.tres`. This scales movement and fire together. |
| Boss scheduler enrage | Below 0.3 HP, generic attack cooldowns tick at double rate (`src/boss/attack_scheduler.gd:4-7,70-75`). Shipped `BossAttackClock` attacks use cooldown 0 and an authored phase gap, so this does **not** double those volleys (`src/boss/boss_attack_clock.gd:68-108`). |
| Behaviour-owned shots | Sniper Orbit owns its timer (`src/enemies/behaviors/sniper_orbit_behavior.gd:18-21,50-54`). When it has no Emitter, `BehaviorDriver` fires directly and the selected-level fire scale is not applied (`src/enemies/behavior_driver.gd:160-178`). Entity tempo still applies when present. |

Boss clocks are not generally double-scaled in the live game: GameWorld enables
`drive_behaviors` (`src/core/game_world.gd:148`), which makes emitters scripted,
so the scaled attack clock owns the cadence. A bare/non-scripted boss fixture
can instead configure an already-scaled interval and then scale it again in
`Emitter.tick`; wiring should preserve that distinction.

Initial emitter delay and in-volley `burst_gap` are not divided by
`enemy_fire_scale` (`src/components/emitter.gd:38-48,56-78,94-97`). Consequently
"fire rate" is not one uniform multiplier over every delay.

### Damage taken and player invulnerability

- Damage taken is selected-level only: `0.25 / 0.50 / 1.0 / 1.15`
  (`src/core/difficulty_level.gd:26-28,72-73`), copied at
  `src/core/game_world.gd:343-346`. Below 1 it accumulates life chips; at 1 or
  above the hit kills the current ship (`src/core/game_world.gd:908-937`). Hard's
  1.15 therefore has the same unshielded one-hit result as Normal's 1.0. Shields
  absorb the hit before this scale at `src/core/game_world.gd:908-915` and
  `src/player/player_controller.gd:150-159`.
- Respawn invulnerability multiplies `RESPAWN_INVULN` by
  `1.80 / 1.50 / 1.0 / 0.85` (`src/core/difficulty_level.gd:31-32`,
  `src/player/player_controller.gd:181-194`). A non-lethal life chip also grants
  `RESPAWN_INVULN * invuln_scale * 0.35` (`src/core/game_world.gd:924-930`).
- Dash and bomb invulnerability use their own windows and do not read
  `ctx.invuln_scale` (`src/combat/combat_feel.gd:139-155`). Pressure 7's larger
  hitbox and shield/life modifiers are related defensive difficulty, but are not
  damage-taken or invulnerability multipliers.

### Telegraphs

There are three related but non-identical mechanisms:

1. `DifficultyLevel.telegraph_difficulty(rank, level)` clamps rank, adds the
   level bias `-0.55 / -0.30 / 0 / +0.20`, and clamps again except that Normal
   returns raw rank (`src/core/difficulty_level.gd:33-36,100-111`). BossPressure
   passes that value to TelegraphPlanner at `src/boss/boss_brain.gd:438-440`.
   Planner lead lerps from the attack's base lead toward a 0.35 s floor at
   `src/boss/telegraph_planner.gd:7-23,47-62`; staggering can only lengthen it.
2. Emitter and beam warning seconds multiply by
   `1.40 / 1.22 / 1.0 / 0.88` at `src/boss/boss_brain.gd:422-426,460-472`.
   Ordinary enemy emitter telegraphs do not read this scale.
3. BossAttackClock derives windup from the authored phase telegraph at
   `src/boss/boss_attack_clock.gd:68-96`; live `clock_dt` is fire-scaled at
   `src/boss/boss_brain.gd:520-523`. This is not the same calculation as
   `telegraph_scale`, so scheduler windup, emitter flash timing, planner
   warnings, and beam warnings are not one unified channel today.

Pincer warning lead is fixed at 0.8 s (`src/stage/stage_director.gd:24-26,287-293`).
Ordinary enemy behaviour telegraphs and boss entrance invulnerability are also
outside the selected-level telegraph scale.

### Drops and related rewards

Capsule chance is **additive**, not a multiplier:

```text
roll chance = clamp(DropTable.chance
                    + rules.capsule_drop_bonus
                    + ctx.drop_bonus_scale, 0, 1)
```

See `src/components/drop_table.gd:16-25`,
`src/components/drop_on_death.gd:27-39`, and the typing-kill equivalent at
`src/core/game_world.gd:677-680`. Sources add as follows:

- Dynamic performance: 0 through +0.25 (`src/core/difficulty_director.gd:113-116`).
- Pressure 3: -0.08 (`data/pressure/p3_butterfingers.tres:14-16`).
- Salvage Run route: +0.25 (`src/core/run_state.gd:30-37`).
- Sector modifiers: shipped values from -0.20 to +0.20; stackable upgrades,
  relics, synergies, and conditional events use the same additive rule key
  (`src/upgrades/rule_set.gd:6-12,81-96`). Stackable capsule upgrades mean there
  is no finite pre-clamp campaign maximum.

If the first roll misses, a separate child-RNG roll at 0.55 can request a bonus
roll with +1.0 chance (`src/components/drop_on_death.gd:8-12,30-39`). Formation
clears and the fixed supply beat can also create capsules independently
(`src/core/game_world.gd:405-419,671-676`). These are extra drop paths, not
multipliers on DropTable.chance.

Scrap is a separate reward multiplier: Story/Easy/Normal/Hard =
`1.50 / 1.25 / 1.0 / 0.85` (`src/core/difficulty_level.gd:40-41,92-97`),
installed at `src/core/run_controller.gd:1221-1224` and rounded per earning at
`src/run/scrap_economy.gd:44-52`. Story also adds four lives and one continue;
those bonuses are not drop-rate multipliers.

## Bounded worst-case products today

This table uses the worst **bounded main-path global stack** independently for
each channel: maximum performance intensity, reachable build heat, Pressure 8,
the largest relevant route and one sector modifier. It excludes rank/pattern
factors, stackable upgrades and relics, conditional events, Endless, and local
size/tempo factors; those are multiplied afterwards where noted and some are
unbounded. Route choices for bullet speed and drops differ, so this is a
per-channel envelope, not one simultaneously selectable route.

| Selected level | Spawn clock: 1.8 * level fire * 1.07 | Global HP heat | Bullet speed: 1.12 pressure * 1.12 route * 1.25 modifier * 1.3 performance * level speed | Level fire before rank/tempo | Damage taken | Respawn invuln scale | Telegraph scale | Drop bonus: -0.08 + 0.25 route + 0.20 modifier + 0.25 performance |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Story | 1.1556 | 1.35 | 1.223040 | 0.60 | 0.25 | 1.80 | 1.40 | +0.62 |
| Easy | 1.4445 | 1.35 | 1.528800 | 0.75 | 0.50 | 1.50 | 1.22 | +0.62 |
| Normal | 1.9260 | 1.35 | 2.038400 | 1.00 | 1.00 | 1.00 | 1.00 | +0.62 |
| Hard | **2.2149** | **1.35** | **2.405312** | **1.15** | **1.15** | **0.85** | **0.88** | **+0.62** |

Additional envelopes outside that table:

- Non-elite giant HP reaches 6.75x base after heat; stage-elite HP reaches
  2.43x. Boss/global heat alone stays at 1.35x.
- A conditional bullet event multiplies the bullet column by 1.05; Endless can
  asymptotically multiply it by 2.4; pattern rank then multiplies by
  `1 + rank_speed * rank`.
- Ordinary emitter fire includes `1 + 0.15 * rank` and entity tempo. Neither is
  represented by the level-fire column.
- Drop chance still clamps to [0, 1]. Positive capsule upgrades can make the
  additive bonus arbitrarily large before that clamp, while the +0.62 row is the
  bounded pressure/route/modifier/performance portion only.
- TelegraphPlanner has a 0.35 s lead floor and a bias range of -0.55 to +0.20;
  warning seconds and planner difficulty cannot be compared as one product.

There is no global combined cap in the live composition today. Existing caps
are local: director intensity/output, OverkillHeat, elite chance, drop
probability, planner lead, and option validation.

## Steady/fixed lock and Daily equivalence

| Input or system | Fixed/steady today | Daily today |
|---|---|---|
| Dynamic performance | `DifficultyBridge.configure(dynamic, steady)` disables the director when steady is true (`src/core/difficulty_bridge.gd:17-18`). Spawn/bullet return to level-only and drop bonus to 0. | **Not disabled by Daily.** GameWorld reads only the accessibility dynamic/steady options at `src/core/game_world.gd:221-226`; no Daily flag reaches it. |
| Selected level | Still applies. Steady is not Story/Normal and does not clear level scales. | Still applies. Story/Easy are excluded from ranked/daily boards, but the run can use their gameplay scales (`docs/META.md:36-47`). |
| Build heat | Still applies; it is recomputed independently at `src/core/game_world.gd:427-442`. | Still applies, including heat produced by the deterministic Daily gift and later build choices. |
| Pew Pressure | Still applies. | Forced to 0 by `RunOptions.effective_pressure()` at `src/core/run_options.gd:35-38`. |
| Seed and gift | No special equivalence. | Date-derived seed and deterministic gift at `src/core/run_flow_helpers.gd:38-59` and `src/core/run_options.gd:108-143`. |
| Rank, routes, modifiers, upgrades | Still apply. | Seeded offers are stable for the same decisions, but player route/draft/combat decisions and accessibility settings can diverge. |
| Game speed | Accessibility `game_speed` remains independent. It is clamped to 0.5..1 at `src/core/accessibility_options.gd:30-31,92-99` and applied as `Engine.time_scale = game_speed * jit.scale()` at `src/ui/meta_shell.gd:1154-1161`. | Also independent today, so equal seeds do not imply equal real-time or simulation advancement. |

Therefore the current steady lock is narrower than a full "fixed difficulty"
lock, and current Daily equivalence is only pressure/seed/gift equivalence. The
new resolver deliberately treats both `fixed_lock` and `daily` as disabling
performance adaptation, as required by Program F. Wiring Daily to that rule will
be an observable behaviour change and needs an explicit integration test.

## Resolved profile and cap policy

`src/core/resolved_difficulty.gd` separates the inputs as follows:

- `authored_sector`: per-channel external/base values; multiplicative identities
  are 1, additive `drops` and `telegraph_bias` identities are 0.
- `selected_level`: the existing numeric DifficultyLevel id.
- `pressure`: either a Pew Pressure number or an already-compiled dictionary of
  channel values. Dictionary input also accepts `bullet_speed_mult` and
  `capsule_drop_bonus` aliases. Daily neutralizes numeric/selected pressure.
- `build_power`: the offense float returned by `OverkillHeat.offense()`.
- `encounter_intensity`: normalized director intensity in [0, 1].
- `recent_performance`: a normalized intensity delta, or a dictionary with
  `intensity_delta`; zero reproduces today's already-computed director intensity.
- `accessibility`: `dynamic_difficulty`, optional `steady_difficulty`, and
  per-channel absolute `overrides` (direct channel keys are accepted too).
- `fixed_lock` and `daily`: top-level booleans. Either forces performance
  intensity to zero. Fixed does not clear selected level, pressure, or heat;
  Daily additionally neutralizes pressure to match `RunOptions`.

Every channel returns a top-level final value and a `breakdown[channel]` record
with each source, pre-override subtotal, override marker/value, minimum, cap,
and final value. Multiplicative and additive channels are marked explicitly.
Accessibility is the last arithmetic stage, followed only by the final safety
clamp. Thus an override wins over every stacked source but cannot escape the
published global bounds.

The cap constants cover spawn rate, enemy HP, bullet speed, fire rate, damage
taken, invulnerability, telegraph scale, telegraph bias, drop bonus, and game
speed. The first eight correspond to the channels above; drop bonus and bias
are additive, and game speed exposes the existing accessibility range. The
bounds are deliberately centralized rather than scattered through consumers.

## Recommendations

1. **Wire one resolver, once per rules/difficulty change.** Keep pure resolution
   out of Emitter, BossBrain, DropTable, and StageDirector. Consumers should read
   the resolved channel, not re-multiply performance or selected-level factors.
2. **Preserve current identities first.** Table-drive Normal/steady/default
   snapshots before changing Daily behaviour. In particular, keep the current
   multiplication order for spawn and bullet speed and keep additive drops
   separate from multiplicative channels.
3. **Make the shared fire/spawn table an explicit compatibility decision.** If a
   future spawn-specific table is introduced, migrate through data and update
   balance pins; do not change `DifficultyBridge.spawn_rate()` in isolation.
4. **Define the lock contract before wiring.** Program F disables performance
   for fixed and Daily. Decide separately whether fixed should also freeze rank,
   heat, route modifiers, and game speed; today's steady lock does not.
5. **Unify boss timing semantics.** A later ticket should reconcile scheduler
   windup, `telegraph_scale`, planner bias, beam active duration, and
   non-scripted fallback fire scaling. Add tests for Sniper Orbit and burst/initial
   delays before claiming one universal fire-rate multiplier.
6. **Keep local content visible in breakdowns.** Rank, pattern count/speed,
   elite/size HP, size tempo, endless escalation, and conditional rules should
   enter as named inputs. Otherwise a global cap appears safe while a local
   multiplier bypasses it.
7. **Retune from measured evidence, not products alone.** The bounded Hard
   envelope is already above 2.2 on the spawn clock and 2.4 on bullet speed
   before rank/event/endless factors. Use the sector/campaign methods in
   `docs/BALANCE.md`, and validate Story/Easy accessibility overrides separately
   from ranked Normal/Hard balance.
