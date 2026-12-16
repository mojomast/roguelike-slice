# WI-BASELINE — resolved difficulty and economy audit

Source revision audited: program base `3fa0b009` (descendant of `136fbc7b`), frozen **before the Cel Shock Continue/bonus typing-modal UI fix** (`b2fe7656` on the release base). Later production changes are excluded. This is a read-only audit; no gameplay/default/data changes were made. Line references are to that revision.

## Live resolution order

`RunController.start_run` captures the selected difficulty and calls `world.setup_run`, then applies difficulty extras (`src/core/run_controller.gd:278-317,1308-1328`). `RunFlowHelpers.create_run` applies Pew Pressure to `RunState`; `RunState.rules` then layers active-route rules and conditional effects (`src/core/run_flow_helpers.gd:50-59`; `src/core/run_state.gd:137-166`). `_begin_sector` applies the current route `ModifierDef`, relics, and starts the world (`src/core/run_controller.gd:672-695`; `src/core/run_flow_helpers.gd:72-83`). `RuleSet.apply` adds numeric effects except `MULTIPLY_KEYS`, which multiply; booleans OR and strings replace (`src/upgrades/rule_set.gd:68-96`).

Every unpaused side-world tick, `GameWorld.step` performs this sequence (`src/core/game_world.gd:351-454`):

1. Advance `DifficultyBridge` and calculate Overkill Heat from the **current** rules and active weave.
2. Build `ResolvedDifficulty` from selected level, dynamic/steady accessibility, director intensity, build offense and daily flag (`src/core/difficulty_profile_probe.gd:11-24`).
3. Preserve the legacy values if the generic resolver's preview cap would change them (`difficulty_profile_probe.gd:27-40`). At the shipped ranges the live values already fit the caps.
4. Write resolved bullet speed, drops, enemy HP, spawn rate, enemy fire rate, damage taken, invulnerability and telegraph channels into `WorldContext`/`StageDirector`.
5. Update rank, typing, director, weapons, collisions and bosses.

The resolver's general `pressure` input supports dictionary channels, but the **live** `DifficultyProfileProbe.build_inputs` does not pass pressure. Pressure instead reaches gameplay through `RunState.rules` (bullet speed, drops, damage, rank, lives, etc.). This distinction prevents accidentally applying pressure twice in future experiments.

## Exact channel math

Definitions below use `clamp(x,a,b)` and `lerp(a,b,t)`.

### Overkill Heat (always on)

Source: `src/core/overkill_heat.gd:11-35`; inputs assembled at `src/core/game_world.gd:479-495`.

```text
extra = extra_weave_copies + max(0, distinct_weave_layers - 12)
offense O = max(0, damage_mult) * max(0, fire_rate_mult) * (1 + 0.12 * extra)
H = clamp(1 + max(0, O - 1) * 0.08, 1, 1.35)       # enemy HP scale
S = clamp(1 + max(0, H - 1) * 0.20, 1, 1.08)       # spawn heat
```

`_scale_threat_hp` applies H when an enemy/boss/part spawns, multiplying both max HP and current HP; it is not retroactive HP matching (`game_world.gd:498-509,533-543,589-610`). Baseline data's unfortunately named `build_power_last` is the resolver's **enemy-HP build scale** (`ResolvedDifficulty.breakdown.enemy_hp.build_power`), i.e. H, not O or measured DPS.

### Selected DifficultyLevel

Source: `src/core/difficulty_level.gd:12-43,64-111`; bridge reads at `src/core/difficulty_bridge.gd:54-91`.

| Channel | Story | Easy | Normal | Hard |
|---|---:|---:|---:|---:|
| Enemy bullet speed | 0.60 | 0.75 | 1.00 | 1.18 |
| Enemy fire/stage spawn scale | 0.60 | 0.75 | 1.00 | 1.15 |
| Damage taken per hit | 0.25 | 0.50 | 1.00 | 1.15 |
| Extra starting lives | +4 | 0 | 0 | 0 |
| Respawn invulnerability scale | 1.80 | 1.50 | 1.00 | 0.85 |
| Telegraph rank bias | -0.55 | -0.30 | 0 | +0.20 |
| Telegraph seconds scale | 1.40 | 1.22 | 1.00 | 0.88 |
| Scrap multiplier | 1.50 | 1.25 | 1.00 | 0.85 |
| Bonus continues | +1 | 0 | 0 | 0 |

Normal is the identity and ranked threshold (`difficulty_level.gd:100-111`). Starting lives, scrap and continue extras are applied by `RunController`, not by `ResolvedDifficulty`. Partial-life damage is accumulated in `GameWorld._player_hit`; Normal/Hard take the original one-hit life path (`game_world.gd:978-1017`). Telegraph rank is clamped+bias+clamped for non-Normal; Normal passes raw rank unchanged (`difficulty_level.gd:105-111`).

### Dynamic DifficultyDirector (opt-in, off by default)

Source: `src/core/difficulty_director.gd:9-36,47-140`; defaults at `src/core/accessibility_options.gd:26-29`. `DifficultyBridge.configure` disables it when steady difficulty is locked (`difficulty_bridge.gd:17-29`). Daily also disables dynamic adaptation in `ResolvedDifficulty` (`resolved_difficulty.gd:68-76`).

An 8 s rolling window carries kill `+0.20`, graze `+0.02`, and damage `-0.25`. Clean time adds `min(0.30, clean_seconds * 0.05)`. A death subtracts 0.35 intensity immediately and prevents a rise for 4 s. Target intensity is clamped to `[0,1]`; each tick approaches it by `1-exp(-3*dt)`. Outputs are:

```text
Dspawn = lerp(1.0, 1.8, I)
Dbullet = lerp(1.0, 1.3, I)
Ddrop = lerp(0.0, 0.25, I)
```

When disabled, tick clears history and all three outputs are identity (`difficulty_director.gd:79-116`). Baseline configuration confirms `dynamic_difficulty=false`, `steady_difficulty=false`, `difficulty=normal`.

### Resolved multipliers/additives and caps

Source: `src/core/resolved_difficulty.gd:4-60,63-178`. For multiplicative channels:

```text
spawn_rate = authored * level_fire * pressure_spawn * S * Dspawn
enemy_hp = authored * 1 * pressure_hp * H * 1
bullet_speed = authored * level_bullet * pressure_bullet * 1 * Dbullet
fire_rate = authored * level_fire * pressure_fire * 1 * 1
damage_taken = authored * level_damage * pressure_damage * 1 * 1
invulnerability = authored * level_invuln * pressure_invuln * 1 * 1
telegraph_scale = authored * level_telegraph * pressure_telegraph * 1 * 1
game_speed = authored * 1 * pressure_game_speed * 1 * 1
```

`drops` and `telegraph_bias` add authored + selected-level + pressure + performance terms instead of multiplying. Accessibility overrides replace the subtotal before final clamping. Caps/minima are: spawn `[0,2.25]`; enemy HP `[0,1.35]`; bullet speed `[0,2.5]`; fire rate `[0,1.5]`; damage `[0,1.15]`; invulnerability `[0,1.8]`; telegraph scale `[0,1.4]`; telegraph bias `[-1,0.2]`; drops `[-1,1]`; game speed `[0.5,1]`.

The live call supplies no authored-sector dictionary, accessibility channel overrides, or pressure dictionary, so those terms are identities. The game-speed channel is resolved but not consumed by `GameWorld`; the actual accessibility speed is applied by `MetaShell._apply_speed` through `Engine.time_scale` (`src/ui/meta_shell.gd:1158-1165`). Baseline uses the default 1.0.

### Where the final values are consumed

- **Rank:** `R = (sector_rank + 0.08 * total_power_levels) * rules.rank_rate` (`game_world.gd:474-476`). Route rank deltas affect `sector_rank` (`run_state.gd:127-131`).
- **Wave clock:** `_spawn_time += dt * max(resolved_spawn_rate,0)` (`src/stage/stage_director.gd:402-405`). Multi-member waves add `floor(R*0.75)` members (`stage_director.gd:223-237`). Elite chance is `clamp(0.04*R,0,0.12)` (`stage_director.gd:34-37,120-123`).
- **Enemy fire:** ordinary emitter interval is `interval / ((1 + 0.15*R) * resolved_fire_rate)` (`src/components/emitter.gd:57-70`). Boss attack clock advances by `dt*resolved_fire_rate`; its legacy interval helper divides by the same scale (`src/boss/boss_brain.gd:498-525`).
- **Bullet speed:** `rules.bullet_speed_mult * resolved_bullet_speed` (`emitter.gd:83-89`; also `src/enemies/behavior_driver.gd:176`).
- **Enemy HP:** H at spawn, described above.
- **Drops:** `rules.capsule_drop_bonus + resolved_drops` (`src/components/drop_on_death.gd:20-39`; typing kill equivalent at `game_world.gd:730-733`).
- **Damage/invulnerability/telegraphs:** the resolved context channels described above.

### Pew Pressure ladder

`RunOptions.conditions` cumulatively applies levels 1..N (`src/core/run_options.gd:71-88`). Exact shipped effects (`data/pressure/*.tres`): P1 bullet speed ×1.12; P2 rank rate ×1.25; P3 capsule drop bonus −0.08; P4 chain window −0.3 s; P5 shield hits −1; P6 player damage ×0.85; P7 player hitbox ×1.25; P8 extra lives −1. Each also multiplies score by 1.15. Daily and Type Pew force effective pressure 0 (`run_options.gd:35-44`). Baseline is pressure 0, non-daily, normal campaign (not Type Pew).

## Pacing is separate from resolved difficulty

`StageDirector.start` creates a seeded `IntensityCurve` plan using `clamp(R,0,1)` (`stage_director.gd:75-109`; `src/run/intensity_curve.gd:48-89`). `SectorPacing` only pulls a wave forward when the field is empty during build/peak, the next gap exceeds 4 s, and the spawn clock is at most 1.25 s ahead; it leaves a 0.4 s beat. It can request one filler wing per upcoming long hot gap (`src/stage/sector_pacing.gd:7-59`). `GameWorld` caps fallback filler at two groups per sector and only light HP≤2 enemies without compound deaths (`game_world.gd:124-126,557-586`). Borrowed lead is repaid at squad/mid-boss boundaries (`stage_director.gd:343-364,410-447`). Post-mid-boss live cadence is a separate wall-clock fallback pool (`stage_director.gd:154-208,382-393,448-458`). Director time does not advance during active typing (`game_world.gd:395-418`), and campaign tunnel ticks return before director/world clocks advance (`game_world.gd:351-355`).

## Weave, swap, graze and Overdrive economy

- Normal play enables woven shots at **0.12 weapon-damage scale**, not zero and not the `--weave-live` 1.0 audition (`src/weapons/layers/layer_balance.gd:9-32`). Volleys have a 0.18 s gap; caps include 48 projectiles, recursion 3, chain 4, 24 procs/tick and five volley projectiles (`layer_balance.gd:9-20`; `src/weapons/layers/weave_presenter.gd:42-70`).
- One capsule ladder layer is granted per five collected capsules. The default 12-id ladder repeats and stacks on later passes; upgrade-derived layers/mods are separate banks (`src/weapons/layers/weave_mods.gd:25-36,100-161`). `WeaveVolley` uses max/OR composition and clamps count to five; it is not `FamilyComposer` (`src/weapons/layers/weave_volley.gd:7-62`; convergence consequences in `docs/evolution/WEAVE_CONVERGENCE.md`).
- A real rack swap has a 0.45 s cooldown, cancels charge, captures/restores weave/fusion banks and grants one woven volley at 1.65 element boost (`src/weapons/weapon_rack.gd:7-18,33-66`; `weave_presenter.gd:50-70`). Counting `weapon_swap_requested` alone would overcount requests; baseline counts active-rack changes separately.
- Score grazes pay `40 * n * score_mult` without chain multiplication; kills pay base × `min(8,1+0.2*chain)` × score mult and cancels pay 10 × chain × score mult (`src/core/score_keeper.gd:6-47`). `graze_cursor_every` can advance the power cursor but defaults to 0 (`rule_set.gd:12`; `game_world.gd:945-952`).
- Overdrive capacity is 100. Ordinary/elite kills credit 1/10 while alive and unfinished; vulnerable near misses credit 4 within 4 px and 2 otherwise in the pending band; reflected parries credit 15 perfect/8 normal (`src/combat/pew_overdrive.gd:6-47`; `game_world.gd:740-744,928-959`). Active discharge gives no further credit. Activation requires full meter and intent, lasts 240 ticks, converts at most 64 (six/tick) in a 44 px forward field, and releases `7 + min(16,converted+absorbed)` doubled player-shot bullets (`pew_overdrive.gd:38-47,60-130`). Active player projectile damage is ×1.5 and graze score count ×2 (`game_world.gd:867-870,945-949`). Death, run setup, sector transition with active Overdrive and zero-health tunnel return reset it (`game_world.gd:192-197,331-332,1003-1006,1030-1035`). Finale follows the primary fusion essence with Mirror fallback (`pew_overdrive.gd:12-16,38-46`).

The stock side `Autopilot.read` returns movement/fire/power only (`src/player/autopilot.gd:34-60`), so side parry, dedicated charge, swap and Overdrive zeros are expected **coverage limits of this policy**, not evidence that those mechanics are absent. `WeaponSystem.update` explicitly bypasses staged charge for the bot (`src/weapons/weapon_system.gd:177-205`). Campaign tunnel input has its own charge/parry autopilot (`src/rearview/campaign_tunnel.gd:92-107`), which is why rail charge/reflection can be nonzero in the same run.

## Economy measured by the harness

`RunMeta` uses real kill loot, sector clear scrap, sized-kill scrap, route beats, shops/rest/boons, relics and the actual bot resolver (`src/run/run_meta.gd:82-130,147-199,272-311,487-499`). `ScrapEconomy` applies the selected-level multiplier on positive earnings, tracks paid prices, and pays shop-close interest `floor(scrap*0.1)` capped at 4 (`src/run/scrap_economy.gd:44-54,92-123`). Baseline records wallet/reason totals, purchases and prices, route beats, boons, relics, power activations and draft/route choices. It does not fabricate per-card DPS, audio audibility, weapon attribution, human choices or rendered frame timings.
