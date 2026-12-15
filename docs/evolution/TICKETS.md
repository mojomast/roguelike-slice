# Ticket breakdown

Routing: **DS** = DeepSeek Flash via OpenCode Go (bounded modules, resources, content, UI, fixtures, audio tooling);
**K** = Kimi k3.1-pro via Kimi's own API (composition, balance/simulation, math, camera/projection, refactors; max 4 at once);
**SWE** = Devin SWE 2.1 Blender workers (original art, ship perspectives, environments, effects; max 2 at once).
Gemini Neon art bees return after their quota resets (~2026-12-18); Claude is reserved for tickets that fail twice.
Every ticket has an exclusive file lease; parallel tickets never share a file. Reviews never use the authoring model.

## Wave 1 (dispatched 2026-12-15, base 570b4b8)
| Ticket | Model | Program | Lease (summary) | Depends on |
|---|---|---|---|---|
| EVO-REFL-1 | DS | C | `src/combat/projectile_class.gd` (new), `parry_window.gd`, `combat_kit.gd`, `src/bullets/bullet_def.gd`, `data/bullets/enemy_*.tres`, 2 new tests | — |
| EVO-AUD-1 | DS | E | `tools/sfx/weapon_composer.py`, `weapon_recipes.json`, `test_weapon_composer.py` (new) | — |
| EVO-ARCH-1 | K | A/B | `src/weapons/archetypes/*` (new), `data/archetypes/*.tres` (4 proof archetypes), tests | — |
| EVO-CHG-1 | K | D | `docs/evolution/CHARGE_AUDIT.md`, `src/weapons/charge/*` (new), `data/charge/default_stages.tres`, test | — |
| EVO-DIFF-1 | K | F | `docs/evolution/DIFFICULTY_AUDIT.md`, `src/core/resolved_difficulty.gd` (new), test | — |
| EVO-CAM-1 | K | H | `docs/evolution/REARVIEW_SPIKE.md`, `src/rearview/{rail_space,depth_projector,rail_collision}.gd` (new), tests | — |
| EVO-ART-1 | SWE | H | `assets/rearview/ship/*` (rear, bank, pitch poses, thruster glow), asset test | — |
| EVO-ART-2 | SWE | H | `assets/rearview/neon_reef/*` (tunnel rings, vista, obstacles, route signs, tunnel .glb), asset test | — |

## Wave 1b (queued for the next free slots)
| Ticket | Model | Program | Lease | Depends on |
|---|---|---|---|---|
| EVO-AUD-2 | DS | E | `src/audio/voice_budget.gd` + test | — |
| EVO-TYP-1 | DS | I | `src/typing/typing_combat_rules.gd` + test | — |
| EVO-BR-1 | DS | G | `src/stage/track/route_{branch_def,option_def,branch_validator}.gd`, `data/routes/neon_reef_fork_a.tres` + test | — |
| EVO-SIM-1 | K | J | `src/sim/policies/{sim_policy,dual_weapon_policy}.gd`, `tools/campaign_report_policies.gd` + test | — (needs a Kimi slot) |

## Wave 2 (after contracts land)
| Ticket | Model | Program | Scope | Depends on |
|---|---|---|---|---|
| EVO-REFL-2 | DS | C | Projectile class visuals: outline/shape/animation per class (shader param + data) | REFL-1 |
| EVO-REFL-3 | DS | C | Perfect reflection feedback: hit-stop, metallic cue hook, charge/energy gain, bounded chain multiplier | REFL-1 |
| EVO-INP-1 | DS | C | Parry rebinding + accessible alternative binding, input glyphs | REFL-1 |
| EVO-ENC-REFL | DS | C/F | Authored reflection-teaching formations with clear wind-ups (data only) | REFL-1 |
| EVO-WPN-MIRROR / SOLAR / GRAV / CHRONO | K (first), DS (rest) | A | One behaviour per proof archetype on the ArchetypeBehaviour contract | ARCH-1, REFL-1, CHG-1 |
| EVO-WIRE-ARCH | K | A | Attach archetypes to WeaponBuild slots, drafting and shop offers (single owner of weapon_system*) | ARCH-1 + one archetype |
| EVO-WIRE-CHG | K | D | Replace the three charge paths with ChargeStageModel; HUD pip, rumble, audio cues | CHG-1 |
| EVO-MOD-1..n | DS | B | Modifier family definitions and compatibility table (data + small modules) | ARCH-1 |
| EVO-AUD-3 | DS | E | Render archetype/modifier audio assets from recipes into assets/audio/weapons/ | AUD-1 |
| EVO-AUD-4 | DS | E | Audio audition harness scene (weapon, modifiers, charge stages, dense combat, voice/clip meters, export) | AUD-1, AUD-2 |
| EVO-WIRE-AUD | K | E | VoiceBudget inside AudioDirector/SfxMix | AUD-2 |
| EVO-WIRE-DIFF | K | F | Identity-preserving wiring of ResolvedDifficulty into GameWorld; debug overlay | DIFF-1 |
| EVO-ENC-1 | K | F | Encounter director (intro/build-up/pressure/peak/recovery/reward) with density and safety metrics | DIFF-1 |
| EVO-ENM-1..n | DS + SWE | F | New enemy families (dispersing groups, rotating barriers, weak-point movers, support units) | ENC-1 |
| EVO-RISK-1 | DS | F | Optional risk escalation (elite routes, cursed rewards, contracts, caches) | DIFF-1 |
| EVO-BR-2 | K | G | Wire one complete branching Neon Reef level (streaming, checkpoints, autoplay, run history) | BR-1 |
| EVO-CAM-2 | K | H | RearViewMode scene + dev entry point, snapshot adapter, transition with invulnerability | CAM-1, ART-1, ART-2 |
| EVO-CAM-3 | K/DS | H | Neon Reef rear sequence content: 3 formations, obstacle run, reflect + charge chance, route choice, miniboss | CAM-2 |
| EVO-ART-3..n | SWE | H/G | Rear-view enemies and miniboss, branch-specific scenery | ART-1/2 |
| EVO-TYP-2 | K | I | Wire typing combat rules into TypingDirector (single owner), biome vocab | TYP-1 |
| EVO-SIM-2 | K | J | Remaining policies (reflection, charge, graze, economy, route selectors) + balance report | SIM-1 |
| EVO-SIM-3 | K | J | Larger seed sweeps off the PR path; before/after balance reports | SIM-2 |

Integration order: REFL-1 → (REFL-2/3, INP-1) ; ARCH-1 + CHG-1 → WIRE-CHG → archetypes → WIRE-ARCH ;
AUD-1/2 → AUD-3/4 → WIRE-AUD ; DIFF-1 → WIRE-DIFF → ENC-1 ; BR-1 → BR-2 ; CAM-1 + ART-1/2 → CAM-2 → CAM-3 ;
SIM-1 → SIM-2 → SIM-3 (re-run after each major balance revision).
