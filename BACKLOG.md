# BACKLOG: Shotty Pew Pew 2

Small, independent tickets. **No two open tickets own the same file**, so any
subset can run in parallel.

- **Contracts first.** Every ticket has a contract before code starts (AGENTS.md
  rule 2): the files it owns, what done looks like, and the named tests.
- **Done means proof.** The named tests pass under `tools/run_tests.*` and CI is
  green (rule 8).
- **No self-review.** The author's model never reviews its own ticket (rule 7).
- **New content files.** A ticket owns the new data files it names (for example
  `data/vfx/defs/ripple_*.tres`). The existing files in a data folder stay with the
  ticket listed as their owner.

**Routing tags** (current as of Dec 14, 2026; see AGENTS.md, Model routing):

| Tag | Use for |
|---|---|
| **SWE-2.1** | Art (Blender build scripts and renders) while Gemini Neon is out of quota, and wiring retries (at most 2 at once) |
| **Gemini Neon** | Art only, when its quota allows (at most 3 at once) |
| **DeepSeek Flash** | Code: enemy, boss, UI, VFX and wiring tickets, tests-only and docs tickets (Flash 4.1 via OpenCode Go) |
| **Kimi 3.1 Pro** | Balance, autopilot and sim tuning, hard refactors, cards that failed twice (Kimi's own API, at most 4 at once) |
| **Claude Sonnet 5.5** | Sparing use for tickets that need a stronger model (at most 2 at once) |

Opus is no longer used for tickets (rows below that name Opus were done before it was retired). A first failure retries once on
the same model; a second DeepSeek failure goes to Kimi 3.1 Pro (rule 9).
Kimi and SWE-2.1 bees never review each other's work.

**Status keys:** `todo`, `in-progress (<agent>)`, `review`, `done`, `held`, `partial`
(landed in the slice with the remaining scope listed). Progress notes go in
`docs/progress/<ID>.md`.

### REL-INTEGRATION · review · DeepSeek Flash

Merge the four outstanding PRs, preserve existing evolution implementations,
prepare 2.1.0 release metadata/artifacts, and deploy the redesigned site from the
merged build. File ownership and named checks: `docs/progress/REL-INTEGRATION.md`.
REL-SITE owns the website under its separate contract and progress note.

### REL-CEL-TYPING · review · DeepSeek Flash

Investigate the player's Cel Shock report: typing damage continues while its
interface is absent. Release blocker; exact lease and acceptance checks are in
`docs/progress/REL-CEL-TYPING.md`. Preserve current Weapon Identity work.

### WI-PROGRAM · in-progress · Kimi 3.1 Pro

Operation Weapon Identity continues the deferred EVO-WIRE-ARCH, family
composition, layered audio and measured encounter/balance work on merged Bullet
Ballet. Program, exact worker leases and evidence scorecard:
`docs/integration/weapon_identity/{PROGRAM,QUEUE,SCORECARD}.md`.
Completed audits: WI-RUNTIME-AUDIT, WI-MOD-AUDIT, WI-AUDIO-AUDIT. Active leases
and review gates are maintained in QUEUE.md; no concurrent shared-runtime edits.

### AUDIO-GAIN · review · Astra (user continuation)

Fix intermittent music volume drift reported after typing sessions. Own the
audio gain composition boundary and regression checks for overlapping ducks,
settings changes and repeated typing transitions. Exact files and checks:
`docs/progress/AUDIO-GAIN.md`.

### LAB-TOOLS · review · Astra (user continuation)

Add lock-aware random builds, visible damage numbers, and manual enemy spawning
to the Weapon Lab. Exact ownership and acceptance contract:
`docs/progress/LAB-TOOLS.md`. This follows WI-FINISH without changing its PR.

### WI-FREEPLAY · in-progress · DeepSeek Flash

Player-facing freeplay Weapon Lab: configure two builds, experiment with guns,
Fusion/Weave/cards, shoot real targets and reflect real shots, reset and return
without affecting campaign saves. Exact files and named checks:
`docs/integration/weapon_identity/freeplay_contract.md`.

### WI-ACQUIRE · in-progress · DeepSeek Flash

Opening weapon choice and recurring real weapon offers, full executable catalog
coverage, clear immediate equip to A/B. Exact files and named checks:
`docs/integration/weapon_identity/acquisition_contract.md`.

### WI-ACCESS · in-progress · Astra (user reassignment)

Live entry/equip/persistence integration for WI-FREEPLAY and WI-ACQUIRE after
WI-RUNTIME released core ownership. Shared-file lease and real-main tests are
specified in those contracts; standalone UI/policy tests are not completion.

### WI-EFFECT-AUTHORITY · in-progress · Astra (user reassignment)

Shared declarative effect dispatch and bounded authoritative side operations,
following the verified Mirror/Solar/live-access proof. Exact files and named
checks: `docs/progress/WI-EFFECT-AUTHORITY.md` and expansion contract P1. Pending
identities are admitted only after rail capability parity and real acquisition.

### WI-CONSOLIDATE · delivered / review-pending · Astra (user reassignment)

Integrated regressions fixed; WI program branch committed and pushed. Full
Ubuntu/Windows CI on `0bfdef8f`: 2,643 passing / 144,755 assertions per platform,
zero failures and four existing pending; static-site CI passed. Independent
review and broader expansion acceptance remain open. Exact lease and checks:
`docs/progress/WI-CONSOLIDATE.md`.

### WI-FINISH · review · Astra (user reassignment, Astra subagents)

Complete remaining identity lifecycle/rail parity, content/evolutions,
transformative modifiers/audio and real campaign/demo acceptance. Another agent
owns merging earlier work. Exact isolated worker leases and completion checks:
`docs/integration/weapon_identity/finish_contract.md`.

Implementation and real-input acceptance are integrated, including complete
two-build save restoration. Parent's final combined acceptance passes 15/15
(297 assertions), including the uninterrupted five-region evolved campaign.
Full-suite/platform CI results are tracked in the PR; independent review and
human listening/playtesting remain separate. Evidence: `docs/progress/WI-FINISH.md`.

### LIVE-ENCOUNTERS · verify · Claude Sonnet 5.5

One integration ticket for live enemy sizes, boss geometry, continuous
post-mid-boss waves, interactive training, and Type Pew readability. The
[integration contract](docs/progress/LIVE-ENCOUNTERS.md) coordinates the
shared world/controller hooks and names the verification runs. Each
subsystem's `LIVE-*` note lists owned files and GUT contracts.

### BB-rail-weapons · review · Kimi 3.1 Pro

Consolidated into the existing Bullet Ballet draft PR. Native tunnel weapon
continuity, perspective scenery and actor/collision presentation. The
[contract and verification](docs/progress/BB-rail-weapons.md) name ownership,
tests and delegated runtime/scenery handoffs. All six weapon kinds use the live
loadout, authored patterns and bounded rail-space pools. Final CI is required
before this ticket moves to done.

**Shared contracts.** These are owned by exactly one ticket below. Anyone else who
needs a change writes a progress note asking that ticket's owner.

| File | Owner |
|---|---|
| `src/core/event_bus.gd` | RUN-1 |
| `src/core/game_world.gd` | LVL-2 |
| `src/components/world_context.gd` | LVL-2 |
| `src/core/main.tscn` | UI-1 |
| `src/upgrades/rule_set.gd` | UPG-1 |

## Index

| ID | Title | Route | Status |
|---|---|---|---|
| LVL-1 | Adopt the full level 1 neon set from assets/level1 | DeepSeek Flash | done |
| LVL-2 | Full-length horizontally scrolling level tracks | Opus | done |
| LVL-3 | Level 3: blood (Crimson Vein) | DeepSeek Flash | done (#123, plus the blood stage, enemies, bosses and gore tickets below) |
| LVL-4 | Level 4: Cel Shock (toon), 8 segments, enemies, bosses, hooks | DeepSeek Flash, Gemini Neon, SWE-2.1 | partial (level, track art, all 15 enemies with their own keys, bosses, HOOK-L4/HOOK-L4B, WIRE-11 cores, POSE45 poses, hit effects, bespoke parallax (WIRE-L4BG) and DATA-HYG merged; only the track set pieces remain) |
| LVL-5 | Level 5: Hive Forge (biomech), 8 segments, enemies, bosses, hooks | DeepSeek Flash, Gemini Neon, SWE-2.1 | partial (level, track art, all 15 enemies with their own keys, bosses, HOOK-L5/HOOK-L5B2, STG-L5OPEN, WIRE-11 cores, POSE45 poses, hit effects and bespoke parallax (WIRE-L5BG) merged; only the track set pieces remain) |
| LVL-6 | Level 2: hard-surface pixel | SWE-2.1 | done (LVL-6B: nearest filtering via SkinDef.texture_filter) |
| STG-2 | Scrolling cave terrain that kills on contact | Gemini Neon | done (folded into LVL-2) |
| STG-3 | New formations: snake line, V and rear pincer | SWE-2.1 | done |
| ENM-1 | Carrier enemy and a Spawner component | SWE-2.1 | done |
| ENM-2 | Ground hatch and walker enemies (bespoke scenes) | SWE-2.1 | done |
| BOS-1 | Second boss "Twin Lattice" with destructible parts | Gemini Neon | done |
| BOS-2 | Boss entrance, retreat and death choreography | SWE-2.1 | done |
| PWR-1 | Alternate power bars as starting decks | SWE-2.1 | done |
| PWR-2 | Option formations: fixed, rotate, spread | SWE-2.1 | done |
| WPN-1 | Ripple laser and charge shot | SWE-2.1 | done |
| WPN-2 | Missile variants: two-way, photon torpedo, spread bomb | SWE-2.1 | done |
| UPG-1 | Ten more rule-benders (new rule keys) | Opus | done |
| UPG-2 | Draft reroll, skip and banish | SWE-2.1 | done |
| RUN-1 | Branching sector map between stages | Opus | done |
| UI-1 | Pause and settings menu with reduced motion | SWE-2.1 | done |
| UI-2 | Score popups and chain callouts | DeepSeek Flash | done |
| AUD-1 | Music intensity layers (on top of AUD-2's MusicDirector) | SWE-2.1 | partial (engine side done; real stems need the offline chip-synth render) |
| AUD-2 | Chiptune soundtrack and data-driven MusicDirector | Opus | done |
| SKN-1 | Skin validator for art auditions | DeepSeek Flash | done |
| BOT-1 | Autopilot v2: every seed clears | SWE-2.1 | done |
| REL-1 | Windows export preset and release workflow | DeepSeek Flash | done |
| VFX-01 | Pooled spawner and data model | Opus spec, then SWE-2.1 | done |
| VFX-02 | Shared shader include library | SWE-2.1 | done |
| VFX-03 | Glow, renderer profiles and level tints | DeepSeek Flash | done |
| VFX-04 | Shake, hit-stop and zoom punch | SWE-2.1 | done |
| VFX-05 | Emitter, flipbook, glow sprite and light pop blocks | SWE-2.1 | done |
| VFX-06 | Beam core block with beam, orb and plasma shaders | Gemini Neon | done |
| VFX-07 | Lightning arc and chain targeting | SWE-2.1 | done |
| VFX-08 | Ribbon, line and afterimage trails | SWE-2.1 | done |
| VFX-09 | BulletField (MultiMesh and PhysicsServer2D) with tracer shader | Gemini Neon | done |
| VFX-10 | Post stack: distortion, shockwave, heat haze, chroma, CRT | SWE-2.1 | done |
| VFX-11 | Hit flash, dissolve and shield ripple | DeepSeek Flash | done |
| VFX-12 | Weapon and explosion VfxDef set | DeepSeek Flash | done |
| VFX-13 | VFX gallery and performance overlay | SWE-2.1 | done |
| VFX-14 | Event binder | SWE-2.1 | done |
| VFX-15 | Cloud GPU: "Neon Storm" compute field with CPU fallback | Kimi 3.1 Pro, SWE-2.1 review | partial (GPU path, shader, bench, tests and review merged; T4 capture and review fixes open) |
| ENM-3 | Sniper enemy (parks, telegraphs, one fast aimed shot) | DeepSeek Flash | done (#57) |
| ENM-4 | Mine enemy and DeathBurst component (EnemyDef.death_pattern) | DeepSeek Flash | done (#58) |
| SCR-1 | Overflow power-ups score through ScoreKeeper | DeepSeek Flash | done (#60) |
| UPG-3 | Trade-off cards: gamblers_bar, siege_mode, hot_wire | DeepSeek Flash | done (#59) |
| WPN-3 | Scatter weapon and scatter_rounds card | DeepSeek Flash | done (#64) |
| BOS-3 | Gatekeeper mid-boss (data) | DeepSeek Flash | done (#61); sprite key fixed to boss_gatekeeper here |
| ART-L2 | Level 2 enemy art: carrier, mine, sniper, Gatekeeper (fixes magenta carrier) | Gemini Neon | done (#62) |
| ART-L1X | Level 1 neon extras: sniper, Gatekeeper | Gemini Neon | done (#63) |
| HOOK-2A | Sniper and mine waves in stage_1 and stage_2 | DeepSeek Flash | done (#66) |
| HOOK-2B | Mid-boss mechanism (StageDef.mid_boss, default off) | DeepSeek Flash | done (#65) |
| HOOK-3 | Gatekeeper as mid-boss in stage waves (after HOOK-2B) | DeepSeek Flash | done (#72; stage_2 only) |
| ENM-5 | Splitter enemy and DeathSpawn component | DeepSeek Flash | done (#68); sprite key fixed to enemy_splitter here |
| OPT-1 | Seek option formation and seeker_drones card | DeepSeek Flash | done (#67) |
| UPG-4 | Spin-Up rule-bender (spin_up_max, spin_up_time) | DeepSeek Flash | done (#69) |
| ART-SPL | Splitter art for level 1 and level 2 | Gemini Neon | done (#70) |
| ENM-6 | Lancer enemy and MoveDef.Kind.DASH | DeepSeek Flash | done (#73) |
| ENM-7 | Bomber enemy (data) | DeepSeek Flash | done (#75) |
| WPN-4 | Helix weapon (BulletDef wave motion) and helix_coil card | DeepSeek Flash | done (#77) |
| UPG-5 | Second Wind rule-bender (shield_regen_time) | DeepSeek Flash | done (#79) |
| BOS-4 | Dreadnought boss (data) | DeepSeek Flash | done (#80) |
| ART-B13N / ART-B13P | Lancer, bomber, Dreadnought art (level 1 neon, level 2 pixel) | Gemini Neon | done (#74, #76) |
| ENM-8 | Shieldbearer enemy and EnemyDef.front_shield_arc | DeepSeek Flash | done (#78) |
| ART-SHB | Shieldbearer and medal art | Gemini Neon | done (#81) |
| PICK-1 | Medal pickups with a Raiden-style chain | DeepSeek Flash | done (#82) |
| RUN-2 | Seeded elite enemies that scale with rank | DeepSeek Flash | done (#83) |
| HOOK-4 | Splitter, Lancer, Bomber, Shieldbearer waves; Gatekeeper mid-boss in stage_1; Dreadnought ends stage_2 | DeepSeek Flash | done (split into HOOK-5A #102 and HOOK-5B #100, then #110) |
| ENM-9 | Pulsar enemy (ring bursts) | DeepSeek Flash | done (#87) |
| WPN-5 | Mine Layer missile variant and card | DeepSeek Flash | done (#88) |
| UPG-6 | Bank Shot rule-bender (shot_bounces) | DeepSeek Flash | done (#94) |
| RUN-3 | Sector modifiers on the route map | DeepSeek Flash | done (#93) |
| ART-ICONS | Neon icons for the 8 new cards | Gemini Neon | done (#85) |
| ART-PUL | Pulsar art (both styles) | Gemini Neon | done (#86) |
| ENM-10 | Stalker enemy (tracks the player, aimed bursts) | DeepSeek Flash | done (#89) |
| WPN-6 | Wave Shot main-shot variant + card | DeepSeek Flash | done (#90) |
| BOS-5 | Overseer boss (data only, not in a stage yet) | DeepSeek Flash | done (#92) |
| ART-B16N | Neon Stalker and Overseer art | Gemini Neon | done (#95) |
| ENM-11 | Swarmling fodder enemy | DeepSeek Flash | done (#96) |
| ART-B16P | Pixel Stalker and Overseer art | Gemini Neon | done (#97) |
| UPG-7 | Bullet Eater, Steady Hands, Hive Mind cards | DeepSeek Flash | done (#98) |
| ART-SWM | Swarmling sprites (neon + pixel) | Gemini Neon | done (#99) |
| HOOK-5B | Bomber, Shieldbearer, Lancer, Splitter waves in stage 2 | DeepSeek Flash | done (#100) |
| ART-ICONS2 | 6 more card icons | Gemini Neon | done (#101) |
| HOOK-5A | Splitter and Lancer waves plus Gatekeeper mid-boss in stage 1 | DeepSeek Flash | done (#102) |
| ART-BOMB | Bomb pickup sprite (neon + pixel) | Gemini Neon | done (#103) |
| PICK-2 | Bomb pickup (clears enemy bullets, chips enemies) | DeepSeek Flash | done (#104) |
| ENM-12 | Hornet enemy (spray, then dash) | DeepSeek Flash | done (#105) |
| ART-HRN | Hornet sprites (neon + pixel) | Gemini Neon | done (#106) |
| WPN-7 | Rear Guard double-slot variant + card | DeepSeek Flash | done (#107) |
| ENM-13 | Sower enemy (lingering seed hazards) | DeepSeek Flash | done (#108) |
| ENM-14 | Brood Pod enemy (releases swarmlings) | DeepSeek Flash | done (#109) |
| ART-B20 | Sower and Brood Pod sprites (neon + pixel) | Gemini Neon | done (#111) |
| ART-ICON-RG | Rear Guard card icon | Gemini Neon | done (#112) |
| RUN-5 | Carriers and spinners can drop the bomb pickup | DeepSeek Flash | done (#114) |
| BOS-6 | Hive Mother mid-boss (data only) | DeepSeek Flash | done (#115) |
| ENM-15 | Orbiter enemy (rotating cross) | DeepSeek Flash | done (#116) |
| ART-B22 | Hive Mother and Orbiter sprites (neon + pixel) | Gemini Neon | done (#117) |
| BAL-1 | Splitter and lancer waves back in stage 1, every autopilot run still wins | MR.INDIA (wiring and balance) | done (#118) |
| HOOK-6 | Stage 2 gets stalker, pulsar, hornet and swarmling waves | DeepSeek Flash | done (#119) |
| ENM-16 | Sentinel enemy (data only) | DeepSeek Flash | done (#120) |
| ART-SEN | Sentinel sprite in both level styles | Gemini Neon | done (#121) |
| GORE-1 | Blood splatter and gibs for the blood level, gore intensity setting, F9 gore counts | DeepSeek Flash | done (#122) |
| ART-ICONS3 | Card icons for Side Winder, Heavy Rounds, Thrill Seeker and Combo Keeper | Gemini Neon | done (#125) |
| WPN-8 | Side Winder double-slot variant (data only) | DeepSeek Flash | done (#126) |
| UPG-8 | Heavy Rounds, Thrill Seeker and Combo Keeper cards (data only) | DeepSeek Flash | done (#127) |
| ENM-17 | Scatterling enemy (data only) | DeepSeek Flash | done (#128) |
| BOS-7 | Seraph Engine end boss (data only) | DeepSeek Flash | done (#129) |
| ART-B23 | Scatterling sprite in both level styles | Gemini Neon | done (#130) |
| ART-BOS7 | Seraph Engine boss sprite in both level styles | Gemini Neon | done (#131) |
| ART-L3A | Blood level full-length backgrounds, segments 1-3 | Gemini Neon | done (#132) |
| ART-L3B | Blood level full-length backgrounds, segments 4-6 | Gemini Neon | done (#133) |
| ENM-18 | Leech, Clotter and Vein Crawler blood enemies (data only) | DeepSeek Flash | done (#134) |
| ART-L3E | Leech, Clotter and Vein Crawler sprites | Gemini Neon | done (#135) |
| GORE-1B | Bigger, longer, brighter blood and gibs so they read on the red level | DeepSeek Flash | done (#136) |
| BOS-8 | Heart of the Vein, blood level end boss (data only) | DeepSeek Flash | done (#137) |
| ART-BOS8 | Heart of the Vein boss sprite | Gemini Neon | done (#139) |
| ART-GORE | Gore texture kit for the blood level (splats, drips, gibs, pool, vignette) | Gemini Neon | done (#140) |
| HOOK-7 | Stage 2 gets an Orbiter and a Sentinel wave (mirrored into stage 3) | DeepSeek Flash | done (#141) |
| UI-GORE | Gore intensity control in the pause menu | DeepSeek Flash | done (#142) |
| BOS-9 | Clot Colossus blood mid-boss (data only) | DeepSeek Flash | done (#143) |
| ART-L3FX | Blood level set pieces | Gemini Neon | done (#144) |
| ART-ICON-SB | Split Beam mutation card icon | Gemini Neon | done (#145) |
| GORE-2/GORE-3 | Blood decals, drips, damage vignette and blood fluid, wired in | DeepSeek Flash | done (#146) |
| ENM-19 | Marrow Turret and Plasma Cell blood enemies (data only) | DeepSeek Flash | done (#147) |
| GORE-4 | Gore budget stress test for the blood level (tests only) | DeepSeek Flash | done (#148) |
| ART-BOS9 | Clot Colossus mid-boss sprite | Gemini Neon | done (#149) |
| ART-L3E2 | Marrow Turret and Plasma Cell sprites | Gemini Neon | done (#150) |
| WPN-9 | Split Beam laser-slot variant (data only) | DeepSeek Flash | done (#151) |
| ENM-20 | Bile Spitter and Platelet Mine blood enemies (data only) | DeepSeek Flash | done (#152) |
| ART-L3E3 | Bile Spitter and Platelet Mine sprites | Gemini Neon | done (#153) |
| RUN-6 | Hemorrhage and Thick Blood sector modifiers (data only) | DeepSeek Flash | done (#154) |
| ART-ICON-BN | Blood Needle mutation card icon | Gemini Neon | done (#155) |
| WPN-10 | Blood Needle main-shot variant (data only) | DeepSeek Flash | done (#156) |
| HOOK-8 | Stage 3 becomes the blood stage (blood enemies, Clot Colossus mid-boss, Heart of the Vein boss, real sprite keys) | DeepSeek Flash | done (#157) |
| ENM-21 | Antibody and Tapeworm Head blood enemies (data only) | DeepSeek Flash | done (#158) |
| FUS-1 | Four new Fusion Core recipes (Needle Storm, Hemo Pulse, Shrapnel Tide, Arc Lancer) | DeepSeek Flash | done (#159) |
| FUS-2 | Four more Fusion Core recipes (Coilgun, Sonic Spear, Fork Lightning, Twin Sun) | DeepSeek Flash | done (#160) |
| ART-FUS-ICONS | Essence Amp, Fusion Reactor and Unstable Core card icons | Gemini Neon | done (#161) |
| ART-ICON-B33 | Transfusion and Blood Rush card icons | Gemini Neon | done (#162) |
| UPG-10 | Transfusion and Blood Rush cards (data only) | DeepSeek Flash | done (#163) |
| ART-L3E4 | Antibody and Tapeworm Head sprites | Gemini Neon | done (#164) |
| GORE-5 | Boss kills and phase changes erupt with blood on the blood level | DeepSeek Flash | done (#165) |
| VFX-L3 | Heartbeat screen pulse for the blood level | DeepSeek Flash | done (#166) |
| ART-L3BOSSBG | Blood level boss-fight backdrop (3 layers, art only) | Gemini Neon | done (#167) |
| UPG-11 | Clotting Factor and Adrenaline cards (data only) | DeepSeek Flash | done (#168) |
| WIRE-2 | Heartbeat pulse under the Gore node; Fusion card aliases use the new icons | MR.INDIA (wiring and balance) | done (#169) |
| ENM-22 | Sickle Cell and Parasite blood enemies (data only) | DeepSeek Flash | done (#170) |
| ART-L3E5 | Sickle Cell and Parasite sprites | Gemini Neon | done (#171) |
| BOS-10 | Leech Queen blood mid-boss (data only) | DeepSeek Flash | done (#172) |
| ART-BOS10 | Leech Queen mid-boss sprite | Gemini Neon | done (#173) |
| ART-ICON-B35 | Clot Bomb, Adrenaline and Clotting Factor card icons | Gemini Neon | done (#174) |
| SPP-1 | Shotty Pew Pew 2: rename, title sequence, intro cinematic and Fusion Core weapon mixing | Kyle (own branch) | done (#138) |
| SPP-2 | Replayability (Codex, Pew Pressure, Daily Run), elites + Essence Orbs, graphics and sound overhaul | Kyle (own branch) | done (#175) |
| UPG-9 | Blood Pact, Second Skin and Magnet Core cards (data only) | Kimi 3.1 Pro | done (#176) |
| WPN-11 | Clot Bomb weapon and card (data only) | DeepSeek Flash | done (#177) |
| WIRE-3 | Clot Bomb, Clotting Factor and Adrenaline cards use their new icons | MR.INDIA (wiring and balance) | done (#178) |
| RUN-7 | Glass Cannon and Overtime run modifiers (data only) | DeepSeek Flash | done (#179) |
| ACH-1 | GoreStats tracker for blood spilled and gibs | DeepSeek Flash | done (#180) |
| ART-L3BUL | Blood level enemy bullets | Gemini Neon | done (#181) |
| ART-L3PICK | Blood level capsule, medal and bomb pickups | Gemini Neon | done (#182) |
| WIRE-4 | Results screen shows blood spilled and gibs | MR.INDIA (wiring and balance) | done (#183) |
| HOOK-9 | Fill the blood level quiet stretch with blood-only enemies | DeepSeek Flash | done (#184) |
| WIRE-5 | Fusion Codex button in the pause menu (reuses the SPP-2 codex) | MR.INDIA (wiring and balance) | done (#185) |
| ENM-23 | Fibrin Weaver and Macrophage blood enemies (data only) | DeepSeek Flash | done (#186) |
| ART-L3E6 | Fibrin Weaver and Macrophage sprites | Gemini Neon | done (#187) |
| WPN-12 | Synapse Chain arc weapon and card (data only) | DeepSeek Flash | done (#188) |
| ART-ICON-B38 | Synapse Chain, Hemoglobin and Vasodilator card icons | Gemini Neon | done (#189) |
| BAL-L3 | Level 3 autopilot balance guard (tests only) | MR.INDIA (wiring and balance) | done (#190) |
| WIRE-6 | Synapse Chain card uses its own icon | MR.INDIA (wiring and balance) | done (#191) |
| ENM-24 | Lymph Node and Prion blood enemies (data only) | DeepSeek Flash | done (#192) |
| ART-L3E7 | Lymph Node and Prion sprites | Gemini Neon | done (#193) |
| BOS-11 | Plaque Titan blood mid-boss (data only) | DeepSeek Flash | done (#194) |
| ART-BOS11 | Plaque Titan mid-boss sprite | Gemini Neon | done (#195) |
| RUN-9 | Clotting Time and Bloodlust run modifiers (data only) | DeepSeek Flash | done (#196) |
| HUD-1 | BloodMeter widget (not yet in a scene) | SWE-2.1 | done (#197) |
| ART-ICON-B40 | Hemo Lance card icon | Gemini Neon | done (#198) |
| ART-ICON-B41 | Platelet Plating, Hemostasis and Marrow Driver card icons | Gemini Neon | done (#199) |

---

## Stages

### LVL-1: Adopt the full level 1 neon set from assets/level1 (DeepSeek Flash)

Done. Level 1 now draws the hero, enemies, bosses, projectiles, effects, pickups,
both parallax sets (`bg_l1a_*`, and `bg_l1b_*` from the boss warning on), the HUD
frame and widgets, the glyph score fonts and the draft cards from `assets/level1/`.
`neon_synthwave_audition.tres` is the fallback set. Layout fractions live in
`data/ui/hud_neon_synthwave.tres` (`HudLayoutDef`). Strip metadata (poses, idle
loops, hit flash) is in `data/art/level1_keys.tres`. The shell also gained flipbook
and sprite beam VFX blocks, plus `VfxBlockDef.skip_if_art`. Note for REL-1: the
glyph fonts read `*_map.json` sidecars, so the export filter needs `*.json`.

- **Owns:**
  - `data/art/neon_synthwave.tres`, `data/art/protagonist_neon.tres`,
    `data/art/audition_keys.tres`
  - `data/levels/level_1.tres`, `data/levels/palettes/neon_synthwave.tres`
  - `data/vfx/tints/neon_synthwave.tres`
  - `tests/levels/test_level_one_art.gd` (new)
- **Done when:**
  - Every key in docs/ASSET_CONTRACT.md and every level 1 background resolves from
    `assets/level1/`, not the audition fallback.
  - `fit_scale`, `key_scales`, background tints and the palette are tuned so enemy
    bullets read over every layer.
  - If the art workers add a foreground layer, `bg_layer_front` shows.
  - A seed-7 autoplay capture is attached to the PR.
- **Tests (`pending()` while `assets/level1/` is absent):**
  - `test_every_contract_key_resolves_from_level1`
  - `test_backgrounds_resolve_from_level1`
  - `test_protagonist_ship_comes_from_level1`

### LVL-2: Full-length horizontally scrolling level tracks (Opus)

Done. A level can point at a `LevelTrackDef`
(`data/levels/tracks/*.tres`): an ordered list of `SegmentDef`s, each with its
own parallax layers, optional terrain strip, set pieces, waves, stage event and
music cue. The `TrackStreamer` loads segments ahead of the camera and frees the
ones behind, with overlapping chunks that crossfade. The boss arena eases the
scroll to a stop when the boss spawns. Levels without a track keep the tiled
`ParallaxBackdrop`. Level 1 is 8 segments of 2048 px (16384 px, about 3 minutes),
running neon city, industrial, data storm, then the Core Warden arena, on
labelled placeholder art until the renders land. The render spec is
`docs/art/LEVEL_TRACK_SPEC.md`. Notes are in `docs/progress/LVL-2.md`.

- **Owns:**
  - `src/stage/track/` (new), `src/stage/parallax_backdrop.gd`
  - `src/levels/level_def.gd`, `src/core/game_world.gd`,
    `src/components/world_context.gd`
  - `data/levels/tracks/` (new), `docs/art/LEVEL_TRACK_SPEC.md` (new),
    `tools/print_track_spec.gd` (new)
  - `tests/stage/test_level_track.gd`, `tests/stage/test_track_streamer.gd`,
    `tests/stage/test_track_world.gd` (new)
- **Done when:**
  - Level 1 plays its full track end to end with placeholder art, and real art
    drops in by path with no data edits.
  - All existing tests stay green on both CI runners.
- **Tests:** track loading, segment order and distance math, streaming load
  and unload, the boss scroll lock, the no-track fallback, terrain (the STG-2
  tests below), set pieces, segment music, and the spec document.

### LVL-6: Level 2: hard-surface pixel (SWE-2.1)

Art from `assets/level2/` (art workers), falling back to
`assets/auditions/hardsurface_pixel`.

- **Owns:**
  - `data/levels/level_2.tres`
  - `data/art/hardsurface_pixel.tres`
  - `data/levels/palettes/hardsurface_pixel.tres`
  - `data/vfx/tints/hardsurface_pixel.tres`
  - `data/stages/stage_2.tres`
  - `tests/levels/test_level_2.gd` (new)
- **Done when:**
  - `order = 2`, so sector 2 plays it.
  - Its stage uses only existing enemy ids, runs at least 14 waves, and ends with
    the Core Warden.
  - The art set uses `pixel_scale` (no fitting) with nearest filtering noted in the
    progress note. The protagonist stays neon.
  - The VFX tint warms effects toward orange.
- **Tests:**
  - `test_level_2_validates`
  - `test_level_2_follows_level_1`
  - `test_level_2_keeps_neon_protagonist`
  - `test_stage_2_waves_name_known_enemies`

### LVL-3: Level 3: blood (Crimson Vein) (SWE-2.1)

Data only. The visceral flesh-and-blood biome replaces the old low-poly plan.
Art lands later from the parallel Neon tickets; until then the track draws its
procedural placeholders and the art set falls back to level 2, then level 1.

- **Owns:**
  - `data/levels/level_3.tres`
  - `data/art/blood_flesh.tres`
  - `data/levels/palettes/blood_flesh.tres`
  - `data/vfx/tints/blood_flesh.tres`
  - `data/stages/stage_3.tres`
  - `data/levels/tracks/level_3_track.tres`
  - `tests/levels/test_level_3.gd` (new)
  - `BACKLOG.md`, `docs/progress/LVL-3.md`
- **Done when:**
  - `order = 3`, display name "Crimson Vein", art rooted at `assets/level3/`
    with a fallback chain to the level 2 then level 1 sets so every sprite key
    still resolves.
  - The skin palette is crimson, maroon, bone and bile-amber; the VFX tint is
    warm red with glow slightly lower than neon and carries the `blood`,
    `blood_dark` and `bile` colour roles (the `blood` key turns gore on).
  - `stage_3` is an exact copy of `stage_2`'s waves, duration and boss, because
    blood enemies are hooked in later and every seeded autopilot run must keep
    winning.
  - `level_3_track` has six visual-only segments with no waves and no colliding
    terrain, and full-length horizontal layer art per segment:
    `s01_vein_gate` "Vein Gate", `s02_artery_tunnel` "Artery Tunnel",
    `s03_heart_chamber` "Heart Chamber", `s04_marrow_falls` "Marrow Falls",
    `s05_clot_fields` "Clot Fields", `s06_womb_arena` "Womb Arena" (boss arena).
    Each segment has a deep red/maroon sky, flesh-pink silhouettes and a hot
    crimson accent.
- **Tests:**
  - `test_level_3_validates`
  - `test_level_3_follows_level_2`
  - `test_level_3_keeps_neon_protagonist`
  - `test_stage_3_waves_name_known_enemies`
  - `test_level_3_tint_enables_blood_role`
  - `test_level_3_track_has_six_blood_segments`

### LVL-4: Level 4: Cel Shock (DeepSeek Flash)

**Status: partial.** Merged: the `LVL-4` data set (level, art set, palette,
tint, 180 s stage, eight-segment track), all eight 2048 px track segments with
`sky`/`far`/`mid`/`near` art (`ART-L4A-D`), the 15 toon stage enemies, each with
its own `enemy_<id>` key (`ENM-L4A-C`, `ENM-L4D/E`; none still borrows a key, and
the reused `dart`, `weaver` and `spinner` keep their own earlier keys), the
Windup Giant mid-boss and Ink Tyrant end boss with their own hull and core sprites
(`BOS-L4M/E`,
`ART-BOS-L4M/E`, `WIRE-11`, `POSE45`), the toon enemy bullets and
capsule/medal/bomb pickups (`ART-L4BUL`, `ART-L4PICK`), `HOOK-L4` and
`HOOK-L4B` (a 54-wave toon timeline from 1.5 s to 145 s, mid-boss at 80 s, end
boss in the arena; the level 4 sims win seeds 0-7), and the bespoke four-layer
parallax (`WIRE-L4BG`). `HOOK-L4B` places the six sets D/E enemies; `DATA-HYG`
removed the unused stage 2 `ext_resource`s. Still open: the track carries no
set pieces.

**Done tonight:** `WIRE-L4BG` (bespoke parallax), `HOOK-L4B` (sets D/E
enemies placed), `DATA-HYG` (unused stage 2 enemy `ext_resource`s removed).

The neon ship stays the protagonist. The original contract follows.

- **Owns (LVL-4, data only):**
  - `data/levels/level_4.tres`
  - `data/art/toon_cel.tres`
  - `data/levels/palettes/toon_cel.tres`
  - `data/vfx/tints/toon_cel.tres`
  - `data/stages/stage_4.tres`
  - `data/levels/tracks/level_4_track.tres`
  - `tests/levels/test_level_4.gd` (new), `docs/progress/LVL-4.md`
- **Done when:**
  - `order = 4`, display name "Cel Shock", art rooted at `assets/level4/` with a
    fallback chain through the earlier levels so every sprite key still resolves.
  - Bold, saturated cel palette: thick black outlines, flat colour fills, hot pink, sunny yellow, cyan and violet; the VFX tint is bright and punchy with the glow kept low.
  - `stage_4` starts as a copy of `stage_2`'s waves with `duration` about 180 s (the
    hook ticket replaces the waves later), so every seeded autopilot run keeps winning.
  - `level_4_track` has eight visual-only segments (no waves, no colliding terrain),
    each with `sky`, `far`, `mid` and `near` layers at the same pixel size and
    parallax roles as `assets/level1/track` (check the size there; the plan is eight
    segments of about 2048 px of scroll width each):
    - `s01_ink_gate` "Ink Gate"
    - `s02_cel_boulevard` "Cel Boulevard"
    - `s03_comic_city` "Comic City"
    - `s04_candy_chasm` "Candy Chasm"
    - `s05_balloon_sky` "Balloon Sky"
    - `s06_paint_factory` "Paint Factory"
    - `s07_pop_canyon` "Pop Canyon"
    - `s08_toon_arena` "Toon Arena (boss arena)"
- **Tests:** `test_level_4_validates`, `test_level_4_keeps_neon_protagonist`,
  `test_level_4_track_has_eight_segments`, `test_stage_4_waves_name_known_enemies`.

**Level 4 tickets** (each owns only its new files):

| Ticket | What | Route |
|---|---|---|
| ART-L4A | Backgrounds, segments 1-2 (`sky`/`far`/`mid`/`near` PNGs, one `build.py`, contact sheet, unittest) | Gemini Neon |
| ART-L4B | Backgrounds, segments 3-4 | SWE-2.1 (Blender) |
| ART-L4C | Backgrounds, segments 5-6 | Gemini Neon |
| ART-L4D | Backgrounds, segments 7-8 (boss arena) | SWE-2.1 (Blender) |
| ENM-L4A, ENM-L4B | Six toon enemies (bouncy rubber drones, ink blots, windup toys, paint cans, comic bubbles, balloon bombers) (data only, three enemies each, not wired) | DeepSeek Flash |
| ART-L4E1, ART-L4E2 | Sprites for those six enemies | Gemini Neon (E1) and SWE-2.1 Blender (E2) |
| BOS-L4M, ART-BOS-L4M | Toon mid-boss (a giant windup robot) | DeepSeek Flash, Gemini Neon |
| BOS-L4E, ART-BOS-L4E | Toon end boss (a runaway cartoon steamroller circus) | DeepSeek Flash, Gemini Neon |
| HOOK-L4 | Replace stage_4's copied waves with the new enemy set and place the mid-boss and end boss; every autopilot seed keeps winning | SWE-2.1 |

Look: a flat-shaded toon world with heavy ink outlines, cel shading, saturated fills and halftone dots. The neon ship stays as it is.

### LVL-5: Level 5: Hive Forge (DeepSeek Flash)

**Status: partial.** Merged: the `LVL-5` data set (level, art set, palette,
tint, 180 s stage, eight-segment track), all eight 2048 px track segments with
`sky`/`far`/`mid`/`near` art (`ART-L5A-D`), all 15 biomech stage enemies, each
with its own `enemy_<id>` key (`ENM-L5A-C`, `ENM-L5D/E`; none still borrows a
key, and the reused `dart` and `weaver` keep their own earlier keys), the Hive
Guardian mid-boss and Forge Core end boss with their own hull and core sprites
(`BOS-L5M/E`, `ART-BOS-L5M/E`, `WIRE-11`, `POSE45`), the biomech enemy bullets
and capsule/medal/bomb pickups (`ART-L5BUL`, `ART-L5PICK`), `HOOK-L5`,
`HOOK-L5B2` and `STG-L5OPEN` (a 64-wave timeline from 0.8 s to 139.6 s, Hive
Guardian at 82 s, Forge Core at the end; the level 5 sims win seeds 0-7), and
the bespoke four-layer parallax (`WIRE-L5BG`). `STG-L5OPEN` replaces the copied
stage 2 opening enemies with Hive Forge waves, leaving only `weaver` (36 s) and
`dart` (41 s) for the typing roster. Still open: the track carries no set
pieces.

**Done tonight:** `WIRE-L5BG` (bespoke parallax), `STG-L5OPEN` (opening enemies
swapped to the Hive Forge set), `HOOK-L5B2` (sets D/E enemies placed).

The neon ship stays the protagonist. The original contract follows.

- **Owns (LVL-5, data only):**
  - `data/levels/level_5.tres`
  - `data/art/biomech.tres`
  - `data/levels/palettes/biomech.tres`
  - `data/vfx/tints/biomech.tres`
  - `data/stages/stage_5.tres`
  - `data/levels/tracks/level_5_track.tres`
  - `tests/levels/test_level_5.gd` (new), `docs/progress/LVL-5.md`
- **Done when:**
  - `order = 5`, display name "Hive Forge", art rooted at `assets/level5/` with a
    fallback chain through the earlier levels so every sprite key still resolves.
  - A flesh-and-metal palette (bone, wet sinew, chrome, oxidised copper) with a green-amber VFX tint. The run length (sector count) stays RUN-1's call.
  - `stage_5` starts as a copy of `stage_2`'s waves with `duration` about 180 s (the
    hook ticket replaces the waves later), so every seeded autopilot run keeps winning.
  - `level_5_track` has eight visual-only segments (no waves, no colliding terrain),
    each with `sky`, `far`, `mid` and `near` layers at the same pixel size and
    parallax roles as `assets/level1/track` (check the size there; the plan is eight
    segments of about 2048 px of scroll width each):
    - `s01_bone_gate` "Bone Gate"
    - `s02_sinew_corridor` "Sinew Corridor"
    - `s03_piston_heart` "Piston Heart"
    - `s04_coolant_veins` "Coolant Veins"
    - `s05_hive_forge` "Hive Forge"
    - `s06_neural_spire` "Neural Spire"
    - `s07_chrome_gullet` "Chrome Gullet"
    - `s08_core_arena` "Core Arena (boss arena)"
- **Tests:** `test_level_5_validates`, `test_level_5_keeps_neon_protagonist`,
  `test_level_5_track_has_eight_segments`, `test_stage_5_waves_name_known_enemies`.

**Level 5 tickets** (each owns only its new files):

| Ticket | What | Route |
|---|---|---|
| ART-L5A | Backgrounds, segments 1-2 (`sky`/`far`/`mid`/`near` PNGs, one `build.py`, contact sheet, unittest) | Gemini Neon |
| ART-L5B | Backgrounds, segments 3-4 | SWE-2.1 (Blender) |
| ART-L5C | Backgrounds, segments 5-6 | Gemini Neon |
| ART-L5D | Backgrounds, segments 7-8 (boss arena) | SWE-2.1 (Blender) |
| ENM-L5A, ENM-L5B | Six biomechanical enemies (piston crawlers, sinew whips, chrome wasps, nerve spitters, bone turrets, forge drones) (data only, three enemies each, not wired) | DeepSeek Flash |
| ART-L5E1, ART-L5E2 | Sprites for those six enemies | Gemini Neon (E1) and SWE-2.1 Blender (E2) |
| BOS-L5M, ART-BOS-L5M | Biomech mid-boss (a piston-limbed hive guardian) | DeepSeek Flash, Gemini Neon |
| BOS-L5E, ART-BOS-L5E | Biomech end boss (the forge heart) | DeepSeek Flash, Gemini Neon |
| HOOK-L5 | Replace stage_5's copied waves with the new enemy set and place the mid-boss and end boss; every autopilot seed keeps winning | SWE-2.1 |

Look: a biomechanical world of ribbed bone and sinew fused with chrome pistons, steam and green-amber glow. The neon ship stays as it is.

### STG-2: Scrolling cave terrain that kills on contact (Gemini Neon)

Done as part of LVL-2. Terrain lives on track segments (`SegmentDef.terrain`)
instead of `StageDef.terrain`, so ceilings and floors vary per segment and are
drawn by the track streamer. Collision is a polyline query, not CombatSpace
segments. The named tests live in `tests/stage/test_level_track.gd` and
`tests/stage/test_track_world.gd`.

This is Gradius's ceiling and floor caves. It touches the shared world contract,
so write a short spec in `docs/progress/STG-2.md` first.

- **Owns:**
  - `src/stage/terrain_strip.gd` (new)
  - `src/stage/stage_def.gd`
  - `src/core/game_world.gd`
  - `src/components/world_context.gd`
  - `tests/stage/test_terrain_strip.gd` (new)
- **Done when:**
  - `StageDef.terrain` (an optional `TerrainStrip` resource) describes ceiling and
    floor heights as a polyline that scrolls with the stage.
  - The terrain is drawn as two Polygon2D bands and registered as static segments
    in CombatSpace.
  - The player dies on contact, and player bullets stop on terrain.
  - `WorldContext.terrain_height_at(x) -> Vector2` is exposed for the autopilot and
    ground enemies.
- **Tests:**
  - `test_terrain_scrolls_with_stage_time`
  - `test_player_dies_touching_floor`
  - `test_player_shots_stop_on_terrain`
  - `test_height_query_matches_polyline`
  - `tests/sim/test_run_sim.gd` stays green.

### STG-3: New formations: snake line, V and rear pincer (SWE-2.1)

- **Owns:**
  - `src/stage/wave_def.gd`
  - `src/stage/stage_director.gd`
  - `tests/stage/test_formations.gd` (new)
- **Done when:**
  - `WaveDef.Formation` gains `SNAKE` (members follow the leader's path with a delay,
    like Gradius "Fan" squads), `V`, and `PINCER` (half the wave enters from behind
    the player, from the left edge, with a warning arrow emitted via
    `EventBus.vfx_requested(&"telegraph", ...)`).
  - Existing stage data keeps working unchanged.
- **Tests:**
  - `test_snake_members_trail_the_leader`
  - `test_v_formation_is_symmetric`
  - `test_pincer_spawns_half_from_left`
  - `test_existing_formations_unchanged`

## Batches 11 and 12: new elements

Small, data-driven tickets. Each one owns its files and named tests; details live in
`docs/progress/<ID>.md`.

- **ENM-3 Sniper:** `data/enemies/sniper.tres`, `data/patterns/sniper_shot.tres`. Art key `enemy_sniper`.
- **ENM-4 Mine:** `src/components/death_burst.gd`, `EnemyDef.death_pattern`, `data/enemies/mine.tres`.
- **SCR-1:** `PowerUpReceiver.overflow_scored` reaches `ScoreKeeper`.
- **UPG-3 / WPN-3:** data-only cards and the Scatter weapon. Each new card needs a
  `card_icon_<id>` alias in `data/art/level1_keys.tres`.
- **BOS-3 Gatekeeper:** `data/bosses/gatekeeper.tres` plus three `gatekeeper_*` patterns. Art key `boss_gatekeeper`.
- **ART-L2 / ART-L1X:** `assets/level2/` and `assets/level1/extras/`.
- **HOOK-2A:** sniper and mine waves appended to `stage_1` and `stage_2`. The bosses stay unchanged.
- **HOOK-2B:** `StageDef.mid_boss` and `mid_boss_time`. Defeating a mid-boss does not clear the stage.
- **HOOK-3 (done #72):** the Gatekeeper is stage_2's mid-boss (stage 2 only).
- **ENM-5 Splitter:** `src/components/death_spawn.gd`. On death it bursts into three darts.
- **OPT-1:** `option_formation = "seek"`: options hunt nearby enemies on a leash.
- **UPG-4 Spin-Up:** the fire rate ramps up while you hold fire.
- **Batch 13 (done):** Lancer (dash mover), Bomber, Helix weapon, Second Wind, Dreadnought boss, plus their art.

## Enemies

### ENM-1: Carrier enemy and a Spawner component (SWE-2.1)

- **Owns:**
  - `src/components/spawner.gd` (new)
  - `src/enemies/enemy_def.gd`
  - `src/enemies/enemy_factory.gd`
  - `data/enemies/carrier.tres` (new)
  - `tests/enemies/test_carrier.gd` (new)
- **Done when:**
  - The `Spawner` component releases `count` child enemies (by id) every `interval`
    through `WorldContext.spawn_requested` (or an existing spawn handler), capped by
    `max_alive`.
  - `EnemyDef` gains `spawn_id`, `spawn_interval` and `spawn_max`, and the factory
    adds a Spawner when `spawn_id` is set.
  - The carrier is slow and tanky (HP around 30), releases darts, and always drops a
    capsule.
- **Tests:**
  - `test_carrier_releases_darts_on_interval`
  - `test_spawner_respects_max_alive`
  - `test_spawner_stops_when_carrier_dies`
  - `test_factory_skips_spawner_without_spawn_id`

### ENM-2: Ground hatch and walker enemies (bespoke scenes) (SWE-2.1)

- **Owns:**
  - `src/components/ground_walker.gd` (new)
  - `src/enemies/scenes/walker.tscn` (new)
  - `src/enemies/scenes/hatch.tscn` (new)
  - `data/enemies/walker.tres`, `data/enemies/hatch.tres` (new)
  - `data/patterns/hatch_*.tres` (new)
  - `tests/components/test_ground_walker.gd` (new)
- **Done when:**
  - Both enemies use the existing `EnemyDef.scene` path (factory line 10) to build a
    bespoke scene from components.
  - The walker hugs the floor (y = 640 until STG-2 lands, then
    `terrain_height_at`) and hops gaps.
  - The hatch opens, fires an aimed fan, and closes.
  - Sprite keys `enemy_walker` and `enemy_hatch` are proposed for
    docs/ASSET_CONTRACT.md in the progress note.
- **Tests:**
  - `test_walker_stays_on_floor`
  - `test_walker_turns_toward_player`
  - `test_hatch_only_fires_when_open`
  - `test_scenes_use_shared_components`

## Bosses

### BOS-1: Second boss "Twin Lattice" with destructible parts (Gemini Neon)

- **Owns:**
  - `src/boss/boss_part.gd` (new)
  - `src/boss/boss_def.gd`
  - `src/boss/boss_factory.gd`
  - `data/bosses/twin_lattice.tres` (new)
  - `data/patterns/lattice_*.tres` (new)
  - `tests/boss/test_boss_parts.gd` (new)
- **Done when:**
  - `BossDef.parts` lists `BossPartDef`s (offset, hp, hitbox, patterns, an armour
    flag, and an `exposes_core` flag).
  - Destroying a part removes its guns, plays its death VFX, and can expose the core.
  - Twin Lattice has two arms that must fall before its core is hittable.
  - The Core Warden still works with no parts.
- **Tests:**
  - `test_part_takes_damage_independently`
  - `test_core_armored_until_exposing_parts_die`
  - `test_destroyed_part_stops_firing`
  - `test_core_warden_unchanged`

### BOS-2: Boss entrance, retreat and death choreography (SWE-2.1)

- **Owns:**
  - `src/boss/boss_brain.gd`
  - `src/boss/boss_phase_def.gd`
  - `tests/boss/test_boss_choreo.gd` (new)
- **Done when:**
  - Bosses glide in from off-screen and are invulnerable during the entrance.
  - The time-limit escape (`boss_escaped`) plays a retreat move instead of vanishing.
  - Death runs a staged chain of explosions over about 1.5 s before
    `boss_defeated`.
  - All three steps are data on `BossPhaseDef` or `BossDef`. Entrance and death
    timings are exported fields on `BossPhaseDef` (field 0 is entrance).
- **Tests:**
  - `test_boss_invulnerable_during_entrance`
  - `test_retreat_moves_offscreen_before_free`
  - `test_death_chain_emits_multiple_explosions`
  - `test_defeat_signal_after_chain`

## Power bar and weapons

### PWR-1: Alternate power bars as starting decks (SWE-2.1)

- **Owns:**
  - `src/weapons/power_bar_def.gd`
  - `src/weapons/power_slot_def.gd`
  - `data/power_bar/vanguard.tres`, `data/power_bar/salvo.tres` (new)
  - `tests/weapons/test_power_bar_decks.gd` (new)
- **Done when:**
  - Two more bars ship.
    - **Vanguard:** SPEED / DOUBLE / LASER / OPTION / FORCE FIELD / !, with no
      missile slot.
    - **Salvo:** SPEED / MISSILE / MISSILE+ / SPREAD / OPTION / ?.
  - `PowerBarDef` gains `display_name`, `description` and `unlock_hint`.
  - Every bar validates: unique slot ids, known weapon rules, and between 4 and 7
    slots. RUN-1 decides how a deck is picked.
- **Tests:**
  - `test_every_bar_validates`
  - `test_vanguard_has_no_missile`
  - `test_salvo_buys_missile_twice`

### PWR-2: Option formations: fixed, rotate, spread (SWE-2.1)

- **Owns:**
  - `src/player/option_trail.gd`
  - `tests/player/test_option_formations.gd` (new)
- **Done when:**
  - The `option_formation` rule ("trail" | "orbit" | "fixed" | "spread") is honoured.
    "trail" and "orbit" already exist; "fixed" holds positions above and below the
    ship; "spread" fans the options in angle.
  - Holding the power button for more than 0.5 s with no capsule cycles the
    formation.
  - Formation switches tween over 0.25 s.
- **Tests:**
  - `test_fixed_formation_keeps_offsets`
  - `test_spread_options_fire_angled`
  - `test_hold_power_cycles_formation`
  - `test_existing_trail_and_orbit_unchanged`

### WPN-1: Ripple laser and charge shot (SWE-2.1)

- **Owns:**
  - `src/weapons/weapon_system.gd`
  - `src/weapons/weapon_def.gd`
  - `data/weapons/ripple.tres` (new)
  - `data/vfx/defs/ripple_*.tres` (new)
  - `tests/weapons/test_ripple.gd` (new)
- **Done when:**
  - A new `RIPPLE` kind fires expanding rings that widen as they travel (as in
    Gradius II) and damage everything they overlap once.
  - A `charge_time` field on WeaponDef lets any projectile weapon fire a charged
    shot on release, with the charge glow built from VFX blocks.
  - A rule-bender wiring LASER to ripple is proposed to UPG-1.
- **Tests:**
  - `test_ripple_ring_grows_with_distance`
  - `test_ripple_hits_each_enemy_once`
  - `test_charge_shot_needs_full_charge`
  - `test_weapon_library` and `test_weapon_system` stay green.

### WPN-2: Missile variants: two-way, photon torpedo, spread bomb (SWE-2.1)

- **Owns:**
  - `src/weapons/missile_swarm.gd`
  - `data/weapons/missile_two_way.tres`, `missile_photon.tres`, `missile_spread.tres`
    (new)
  - `data/vfx/defs/missile_photon_*.tres` (new)
  - `tests/weapons/test_missile_variants.gd` (new)
- **Done when:**
  - `missile_swarm` supports `pattern` values `down` (current), `two_way` (up and
    down), `photon` (heavy, slow, pierces once) and `spread` (bursts into six
    fragments on impact).
  - Each variant has a smoke or plasma trail and an impact effect by id.
- **Tests:**
  - `test_two_way_launches_up_and_down`
  - `test_photon_pierces_once`
  - `test_spread_bomb_fragments_on_impact`
  - `test_every_missile_variant_names_existing_vfx`

## Roguelike layer

### UPG-1: Ten more rule-benders (new rule keys) (Opus)

New keys cross the power bar, the receiver and the rules, so write the spec first.

- **Owns:**
  - `src/upgrades/rule_set.gd`
  - `src/weapons/power_bar.gd`
  - `src/components/power_up_receiver.gd`
  - `data/upgrades/*.tres` (new files only)
  - `tests/upgrades/test_new_rule_keys.gd` (new)
- **Done when:** ten new cards ship, each using at least one new rule key. For
  example:
  - `cursor_wraps_back` (the cursor bounces instead of wrapping)
  - `slot_merge` (two adjacent slots become one with both effects)
  - `capsule_overflow_score` (capsules past ? become points)
  - `option_inherits_weapon_rule`
  - `missile_on_buy` (every buy fires a missile salvo)
  - `speed_is_damage`

  Every card has a description that states the bend plainly.
- **Tests:**
  - `test_every_new_key_has_a_default`
  - `test_cursor_wraps_back_bounces`
  - `test_slot_merge_combines_effects`
  - `test_overflow_capsules_score`
  - `test_upgrade_registry` stays green.

### UPG-2: Draft reroll, skip and banish (SWE-2.1)

- **Owns:**
  - `src/upgrades/upgrade_registry.gd`
  - `src/ui/draft_picker.gd`
  - `src/ui/draft_picker.tscn`
  - `tests/ui/test_draft_reroll.gd` (new)
- **Done when:**
  - The draft offers **Reroll** (once per draft, seeded), **Skip** (+1 life shard;
    three shards make a ship) and **Banish** (the card never appears again this run).
  - Keyboard: R reroll, S skip, B then 1/2/3 to banish.
  - The autopilot never skips (its pick logic is unchanged).
- **Tests:**
  - `test_reroll_is_seeded_and_once`
  - `test_banished_card_never_offered`
  - `test_skip_grants_shard`
  - `test_picker_buttons_emit_intents`

### RUN-1: Branching sector map between stages (Opus)

- **Owns:**
  - `src/core/run_controller.gd`
  - `src/core/run_state.gd`
  - `src/core/event_bus.gd`
  - `src/ui/sector_map.gd`, `src/ui/sector_map.tscn` (new; instantiated by
    RunController, not placed in main.tscn)
  - `tests/core/test_sector_map.gd` (new)
- **Done when:**
  - After each draft, the player chooses between two routes, for example
    *Hot sector* (rank +1, rarer cards) or *Salvage run* (more capsules, fewer
    points).
  - Routes come from a seeded map of 3 columns by 2–3 nodes. Levels come from
    `LevelLibrary` (a route may pick between two levels of the same depth), and the
    starting deck from PWR-1 bars (first run defaults to classic).
  - New signals are `route_offered` and `route_chosen`.
  - Autoplay picks the first route.
- **Tests:**
  - `test_map_is_seeded`
  - `test_route_choice_changes_rank`
  - `test_autoplay_picks_first_route`
  - `tests/sim/test_run_sim.gd` stays green.

## UI, audio, skins, bot, release

### UI-1: Pause and settings menu with reduced motion (SWE-2.1)

- **Owns:**
  - `src/ui/pause_menu.gd`, `src/ui/pause_menu.tscn` (new)
  - `src/core/settings.gd` (new)
  - `src/core/main.tscn`
  - `tests/ui/test_pause_menu.gd` (new)
- **Done when:**
  - The menu opens on the existing `EventBus.pause_toggled(true)`, which
    RunController already emits on Esc. It offers Resume / Restart seed / Settings /
    Quit, and runs with `process_mode = ALWAYS`.
  - Settings covers master and SFX volume, screen shake (0–100%), reduced motion
    (no flashes, no zoom punch, no chroma), CRT, and auto-fire.
  - `Settings` persists to `user://settings.cfg` and emits `changed`.
  - VFX-04 and VFX-10 read reduced motion from `Settings`.
- **Tests:**
  - `test_menu_opens_on_pause_toggled`
  - `test_resume_unpauses_tree`
  - `test_settings_round_trip_to_disk`
  - `test_menu_navigates_with_keyboard`

### UI-2: Score popups and chain callouts (DeepSeek Flash)

- **Owns:**
  - `src/ui/hud.gd`
  - `src/ui/score_popups.gd` (new)
  - `tests/ui/test_score_popups.gd` (new)
- **Done when:**
  - `enemy_destroyed(id, position, points)` shows a pooled popup with the points
    times the chain at that position.
  - Chain milestones (10, 25, 50) show a centred callout.
  - Popups are hidden in film mode only if Settings says so.
  - No allocation per kill after warm-up.
- **Tests:**
  - `test_popup_shows_points_at_kill_position`
  - `test_popups_are_pooled`
  - `test_chain_callout_at_milestones`
  - `test_hud` stays green.

### AUD-2: Chiptune soundtrack and data-driven MusicDirector (Opus)

- **Owns:**
  - `src/audio/music_def.gd`, `src/audio/soundtrack_def.gd`, `src/audio/music_director.gd` (new)
  - `src/audio/audio.tscn` (adds the `Music` node)
  - `src/levels/level_def.gd` (adds `music` and `boss_music` only), `data/levels/level_1.tres` (`music` only)
  - `data/music/` (new), `assets/music/` (new), `tools/music/` (new), `docs/MUSIC.md` (new)
  - `tests/audio/test_music_director.gd` (new)
- **Done when:**
  - 14 cues rendered with an offline chip-synth renderer chip engines: title, one stage loop per art style
    (neon synthwave, hard-surface pixel, low-poly flat, toon cel, biomech), boss,
    card draft, game-over sting and loop, stage clear, victory, boss warning, power-up.
  - Loops are cut to whole bars and loop seamlessly; levels pick their loop through
    `LevelDef.music`; the MusicDirector follows the EventBus (title, sector start,
    boss warning and spawn, sector clear, draft, run end) and ducks on death.
- **Tests:** `tests/audio/test_music_director.gd` (`test_loop_is_seamless_length`,
  `test_death_ducks_music`, `test_boss_warning_queues_boss_music` and the rest).

### AUD-1: Music intensity layers (SWE-2.1)

AUD-2 landed the MusicDirector and full cues. This ticket adds stems on top:
split a stage loop into layers (pad, bass, drums, lead) rendered from the same
score and fade them with the EventBus. Rescoped by AUD-2; the original contract
follows.

#### Original contract

- **Owns:**
  - `src/audio/music_director.gd` (new)
  - `src/audio/audio.tscn`
  - `tests/audio/test_music_director.gd` (new)
- **Done when:**
  - The music is a procedural synthwave loop (same synth approach as `SfxSynth`)
    with layers: pad, then bass, then drums, then lead.
  - The layers follow the EventBus: the sector start brings in bass, a boss warning
    brings in drums, the boss phase brings in the lead, and death ducks everything
    for 1 s.
  - Music is on its own bus and respects Settings volume once UI-1 lands.
- **Tests:**
  - `test_layers_follow_boss_warning`
  - `test_death_ducks_music`
  - `test_loop_is_seamless_length`

### SKN-1: Skin validator for art auditions (DeepSeek Flash)

- **Owns:**
  - `tools/validate_skin.gd` (new)
  - `src/skins/skin_library.gd`
  - `tests/skins/test_skin_validator.gd` (new)
- **Done when:**
  - `godot --headless -s res://tools/validate_skin.gd -- --style=<folder>` (or
    `--level=<id>`, which checks that level's art set across its search dirs and
    reports which folder each key came from) prints a report against
    docs/ASSET_CONTRACT.md: missing keys, wrong aspect, wrong strip frame width,
    missing alpha, and backgrounds that don't tile (left and right columns differ).
  - It exits non-zero on errors and never writes into `assets/auditions/`.
  - `SkinLibrary.report(style) -> Dictionary` holds the logic.
- **Tests:**
  - `test_missing_keys_reported`
  - `test_strip_frame_width_checked`
  - `test_non_tiling_background_flagged`
  - `test_validator_is_read_only`

### BOT-1: Autopilot v2: every seed clears (SWE-2.1)

- **Owns:**
  - `src/player/autopilot.gd`
  - `tests/player/test_autopilot_v2.gd` (new)
- **Done when:**
  - The bot reads boss beam telegraphs, avoids terrain (once STG-2 lands), and
    prefers synergistic draft picks (weapon card first, then option and power
    cards).
  - Seeds 0–7 all win the three-sector run (today seeds 1 and 3 lose in sector 3).
  - It stays deterministic.
- **Tests:**
  - `test_bot_dodges_telegraphed_beam`
  - `test_seeds_zero_to_seven_win`
  - `test_bot_is_deterministic`

### REL-1: Windows export preset and release workflow (DeepSeek Flash)

- **Owns:**
  - `export_presets.cfg` (new)
  - `tools/export.ps1` (new)
  - `.github/workflows/release.yml` (new)
- **Done when:**
  - `tools\export.ps1` builds `build/CapsuleDrive.exe` (Windows Desktop,
    embedded PCK).
  - A tag `v*` runs the release workflow on `windows-latest`. It downloads Godot
    4.8 and its export templates from the public Godot release, exports, smoke-runs
    `CapsuleDrive.exe --headless --quit-after 120 -- --autoplay --seed=7`, and
    attaches the zip to the release.
  - No signing secrets are in the repo.
- **Tests:** a workflow step asserts that the exe exists and that the smoke run
  exits 0. `tools/run_tests.*` stays green.

---

## VFX library (folded in from docs/VFX_RESEARCH.md §7)

Rows marked **done** are maintained by their owner files. **Partial** tickets list
only the remaining scope.

### VFX-01: Pooled spawner and data model (Opus spec, then SWE-2.1): done

- **Owns:**
  - `src/vfx/vfx_bus.gd`, `vfx_pool.gd`, `vfx_instance.gd`
  - `src/vfx/defs/*.gd`
  - `tests/vfx/test_vfx_bus.gd`
- **Landed:**
  - Prewarmed pools, generation-tagged handles, stale handles are no-ops.
  - Steal-oldest at `max_alive`.
  - `attach` and `set_param`, and stop with linger.
- **Remaining:** none; `test_thousand_plays_allocate_nothing` exists in
  `tests/vfx/test_vfx_pool_alloc.gd`.

### VFX-02: Shared shader include library (SWE-2.1): done

- **Owns:**
  - `assets/vfx/shaders/lib/*.gdshaderinc`
  - `tests/vfx/test_shader_lib.gd`
- **Landed:** `vfx_common`, `noise`, `sdf2d`, `palette`, `blend`, `uv_fx` and
  `distortion`, plus a probe-compile test. The swatch page belongs to VFX-13.

### VFX-03: Glow, renderer profiles and level tints (DeepSeek Flash): done

- **Owns:**
  - `data/vfx/profiles/*.tres`
  - `src/vfx/glow_setup.gd`, `src/vfx/vfx_profile.gd`, `src/vfx/vfx_tint_profile.gd`
  - `tests/vfx/test_vfx_profile.gd`, `tests/vfx/test_vfx_tint.gd`
- **Landed:**
  - Canvas-background WorldEnvironment glow, HDR 2D on Forward+, and a
    threshold-glow Compatibility profile with caps.
  - Per-level `VfxTintProfile`: a colour multiplier, over-bright and glow tuning.
- **Remaining:** none; the colour-role remap landed in VFX-03B
  (`test_vfx_tint_roles.gd`, `test_vfx_role_colors.gd`).

### VFX-04: Shake, hit-stop and zoom punch (SWE-2.1): done

- **Owns:**
  - `src/vfx/camera/camera_rig.gd`, `src/vfx/hitstop.gd`
  - `src/vfx/blocks/shake_event_block.gd`, `hitstop_event_block.gd`,
    `zoom_punch_block.gd`
  - `tests/vfx/test_hitstop.gd`, `tests/vfx/test_camera_rig.gd`
- **Landed:**
  - Trauma shake with noise.
  - Zoom punch.
  - Deterministic tick-skipping hit-stop. This is a deviation: no
    `Engine.time_scale` (see ARCHITECTURE.md §6.6).
- **Remaining:** none; VFX-04B scales shake and zoom by `Settings` and disables
  zoom punch under reduced motion (`test_camera_rig_settings.gd`).

### VFX-05: Emitter, flipbook, glow sprite and light pop blocks (SWE-2.1): done

- **Owns:**
  - `src/vfx/blocks/emitter_block.gd`, `glow_sprite_block.gd`, `light_pop_block.gd`,
    `flipbook_block.gd` (new)
  - `src/vfx/vfx_textures.gd`
  - `tests/vfx/test_emitter_block.gd` (new)
- **Landed:** CPU and GPU particle emitters with `restart()`, the additive HDR glow
  sprite, pooled light pops with a global cap, and the flipbook block (sprite-sheet
  explosions).
- **Remaining:** none. The four contract tests in `tests/vfx/test_emitter_block.gd`
  pass.

### VFX-06: Beam core block with beam, orb and plasma shaders (Gemini Neon): done

- **Owns:**
  - `src/vfx/blocks/beam_core_block.gd`
  - `assets/vfx/shaders/beam_core.gdshader`, `orb.gdshader`, `plasma.gdshader` (new)
  - `assets/vfx/materials/beam_*.tres`, `orb_*.tres`
  - `tests/vfx/test_beam_core.gd` (new)
- **Landed:**
  - Continuous laser and instant rail with afterimage.
  - Enemy beam with a warning beam.
  - Orb and flare glows.
- **Remaining:** none; pulse, wavy and charge beam modes and the plasma boss beam
  landed in VFX-06B (`test_beam_core.gd`, `test_boss_beam_plasma.gd`).

### VFX-07: Lightning arc and chain targeting (SWE-2.1): done

- **Owns:**
  - `src/vfx/blocks/lightning_arc_block.gd`
  - `assets/vfx/shaders/lightning.gdshader`
  - `assets/vfx/materials/lightning_arc.tres`
  - `tests/vfx/test_lightning.gd`
- **Landed:** seeded midpoint displacement with forks. Chain targeting lives in
  WeaponSystem (no repeat targets, hop cap), tested in `test_weapon_system.gd`.

### VFX-08: Ribbon, line and afterimage trails (SWE-2.1): done

- **Owns:**
  - `src/vfx/blocks/line_trail_block.gd`, `ribbon_trail_block.gd` (new),
    `afterimage_block.gd` (new)
  - `assets/vfx/shaders/ribbon.gdshader` (new)
  - `tests/vfx/test_line_trail.gd`, `tests/vfx/test_trails.gd` (new)
- **Landed:** the missile smoke trail with a hot core, option glow trails, the
  MultiMesh ribbon trail sized for 200+ missiles (`missile_ribbon`), and the ship
  afterimage (`ship_afterimage`, also wired at Speed 2+ in
  `player_controller.gd`).
- **Remaining:** none. The three `tests/vfx/test_trails.gd` contracts pass.

### VFX-09: BulletField with tracer shader (Gemini Neon): done

- **Owns:**
  - `src/bullets/bullet_field.gd`, `src/bullets/bullet_pool.gd`
  - `assets/vfx/shaders/bullet_tracer.gdshader`, `bullet_orb.gdshader`
  - `assets/vfx/materials/bullet_*.tres`
  - `tests/bullets/test_bullet_field.gd`
- **Landed:**
  - One MultiMesh per BulletDef.
  - One PhysicsServer2D area per team with a shape per bullet.
  - Sorted hit queries, graze, and cancel. This is a deviation: it lives in
    `src/bullets/` (ARCHITECTURE.md §6.6).
- **Remaining:** none.

### VFX-10: Post stack: distortion, shockwave, heat haze, chroma, CRT (SWE-2.1): done

- **Owns:**
  - `src/vfx/post/post_stack.gd`
  - `assets/vfx/shaders/post_*.gdshader`, `heat_haze.gdshader` (new)
  - `src/vfx/blocks/distortion_event_block.gd`, `post_pulse_block.gd`
  - `tests/vfx/test_post_stack.gd`
- **Landed:**
  - The fixed order distortion, grade, CRT, with two BackBufferCopy nodes.
  - Ring and line warps through uniform arrays.
  - Chroma and flash pulses, and the F6 CRT toggle.
- **Remaining:** none; heat haze and the reduced-motion flash guard landed in
  VFX-10B (`test_heat_haze.gd`, `test_heat_haze_hookup.gd`).

### VFX-11: Hit flash, dissolve and shield ripple (DeepSeek Flash): done

- **Owns:**
  - `assets/vfx/shaders/hit_flash.gdshader`, `shield.gdshader`,
    `dissolve.gdshader` (new)
  - `assets/vfx/materials/hit_flash.tres`, `shield.tres`
  - `src/vfx/blocks/flash_event_block.gd` (new)
  - `tests/vfx/test_flash_event.gd` (new)
- **Landed:** an instance-uniform hit flash on every SkinnedSprite (one shared
  material), the shield bubble shader with eight independent ripples, the
  `flash_event` and `dissolve` blocks with one shared dissolve material, and the
  `enemy_dissolve` VfxDef.
- **Remaining:** none; `data/vfx/event_map.tres` binds `enemy_destroyed` ->
  `enemy_dissolve` (a round dissolve burst, VFX-DISSOLVE-R).

### VFX-12: Weapon and explosion VfxDef set (DeepSeek Flash): done

- **Owns:**
  - `data/vfx/defs/*.tres` (the existing 33)
  - `data/vfx/event_map.tres`
  - `tests/vfx/test_vfx_defs.gd`
- **Landed:**
  - The muzzle, impact, laser, rail, chain, missile trail and explosion (small,
    medium, missile, boss) sets.
  - Shockwaves, telegraphs, and power-up and death sets.
  - A contract test that validates every def and every id named in data or code.
  - This is a deviation: weapon effects are ids on `WeaponDef`, with no
    `data/vfx/weapons/`.

### VFX-13: VFX gallery and performance overlay (SWE-2.1): done

Done in VFX-13 and VFX-13B: the gallery, the F9 overlay, and the `main.tscn` /
`GameWorld.bullets` hookup. Both contract tests pass.

- **Owns:**
  - `tools/vfx_gallery.tscn`, `tools/vfx_gallery.gd` (new)
  - `src/vfx/debug/vfx_overlay.gd` (new)
  - `tests/vfx/test_vfx_overlay.gd` (new)
- **Done when:**
  - `godot --path . res://tools/vfx_gallery.tscn` cycles every VfxDef on a grid,
    and a shader swatch page renders each include.
  - F9 toggles an overlay with draw calls, frame time p95, live VFX per pool, live
    bullets and particles against the VFX_RESEARCH §5 budgets.
  - `film.bat`-style capture works on both renderers.
- **Tests:**
  - `test_overlay_reads_pool_counts`
  - `test_gallery_lists_every_def`

### VFX-14: Event binder (SWE-2.1): done

- **Owns:**
  - `src/vfx/vfx_event_binder.gd`, `src/vfx/vfx_event_map.gd`
  - `tests/vfx/test_event_binder.gd`
- **Landed:** an EventBus signal to VfxDef map in data (`event_map.tres`).
- **Remaining:** none; `test_gameplay_never_instances_vfx_nodes` exists in
  `tests/vfx/test_vfx_architecture.gd` (its scan also skips `src/gpu_fx/`).

### VFX-15: Cloud GPU: "Neon Storm" compute field with CPU fallback (Kimi 3.1 Pro, reviewed by SWE-2.1)

**Status: partial (reviewed).** Merged: `src/gpu_fx/gpu_field_compute.gd` with the
`neon_storm.glsl` compute shader, the GPU/CPU backend selection and 1,200-mote
fallback in `gpu_field.gd`, the fixed-size impulse ring, `tools/gpu_bench.*`, and
the three `tests/gpu_fx/test_neon_storm.gd` contracts. The headless suite passes
and `docs/progress/VFX-15-REVIEW.md` records an independent review with no
API-level blocker. Still open: the T4 1080p run, `captures/gpu_bench.json` and the
CPU/GPU capture pair; the hardware-only `test_impulse_semantics_match_cpu` (it
pends without a `RenderingDevice`); and the review's should-fix items S2 (GPU
render time is never enabled), S3 (vsync-limited pass metric), S4 (status and
parity tests cannot catch a supported-but-failed init), S5/S6 (explicit barrier,
single-buffered uniform), S7 (GPU/CPU visual parity) and S8 (the Compatibility
bench overwrites the GPU JSON). The full plan is in ARCHITECTURE.md section 10.

- **Owns:**
  - `src/gpu_fx/*`
  - `assets/vfx/shaders/compute/neon_storm.glsl` (new)
  - `tools/gpu_bench.tscn`, `tools/gpu_bench.gd` (new)
  - `tests/gpu_fx/*`
  - Stretch: `src/bullets/bullet_field_gpu.gd` (new, visual-only enemy bullet
    rendering through Texture2DRD).
- **Done when:**
  - `GpuField` runs 50,000+ motes through a RenderingDevice compute shader drawn via
    Texture2DRD, with no CPU readback.
  - Explosion impulses match the CPU backend's semantics.
  - `gpu_implemented()` returns true.
  - The CPU fallback is unchanged on Compatibility and headless.
  - On a T4 at 1080p, p95 frame time is at most 16.7 ms (`captures/gpu_bench.json`), and
    both CPU and GPU captures are attached to the PR (the T4 run is the pending step).
- **Tests (headless):**
  - `test_falls_back_to_cpu_without_rendering_device`
  - `test_impulse_semantics_match_cpu` (pending without RD)
  - `test_status_reports_backend`
  - The existing `tests/gpu_fx/test_gpu_field.gd` stays green.

### SPP-1: Shotty Pew Pew 2: rename, title sequence, intro cinematic, Fusion Core foundation (Opus): done (#138)

User-requested in one PR (#138). Progress note: `docs/progress/SPP-1.md`. Design:
`docs/FUSION.md`. Merged; the index above records the PR as done.

- **Owns:**
  - `src/weapons/fusion/*` (new), `data/fusion/**` (new)
  - `src/ui/title_screen.gd`, `src/ui/title_screen.tscn`, `src/ui/intro_cinematic.gd` (new),
    `src/ui/fusion_hud.gd` (new)
  - `data/vfx/defs/fusion_*.tres` (new), `assets/vfx/materials/fusion_beam_*.tres` (new)
  - `data/upgrades/fusion_reactor.tres`, `essence_amp.tres`, `unstable_core.tres` (new)
  - `tests/weapons/test_fusion.gd`, `tests/ui/test_title_sequence.gd` (new)
  - Shared contracts touched: `src/core/event_bus.gd` (`fusion_changed`,
    `fusion_ignited`), `src/upgrades/rule_set.gd` (`fusion_slots`,
    `fusion_potency`, `fusion_recursion`), `src/core/game_world.gd` (projectile
    hits reported to `WeaponSystem.on_projectile_hit`).
  - Small hooks: `weapon_system.gd`, `weapon_def.gd` (`essence`),
    `missile_swarm.gd` (`hit_reported`), `player_controller.gd`
    (`on_power_lost`), `hud.gd` (adds `FusionHud`), `cli_args.gd`
    (`--skip-intro`), `data/weapons/*.tres` (`essence`), `data/art/level1_keys.tres`
    (card icon aliases for the three new cards).
- **Done when:** the game is called Shotty Pew Pew 2 everywhere a player sees it;
  the boot cinematic plays once and skips on any key; the title logo slams in;
  absorbing guns fuses their essences into on-hit payloads and named recipes
  ignite with VFX and a HUD banner; the full suite is green.
- **Tests:** `tests/weapons/test_fusion.gd` (19), `tests/ui/test_title_sequence.gd` (7);
  `test_autopilot_v2.gd::test_seeds_zero_to_seven_win` stays green.

### SPP-2: Polish, replayability, graphics and sound pass (Opus): done (#175)

User-requested in one PR (#175). It was built by four parallel workers, each in its
own worktree with a disjoint file set, and integrated by the coordinator. The
research behind it is in `docs/REPLAYABILITY_RESEARCH.md`. Progress note:
`docs/progress/SPP-2.md`. Merged; the index above records the PR as done.

- **Owns:**
  - **Meta:** `src/core/profile.gd`, `src/core/run_options.gd`,
    `data/pressure/*`, `src/ui/run_options_panel.gd`, `src/ui/codex_panel.gd`,
    and changes to `run_controller.gd`, `run_state.gd`, `cli_args.gd`,
    `title_screen.gd` and `end_screen.*`. Doc: `docs/META.md`.
  - **Elites and Essence Orbs:** `stage_director.gd` (`elite_spawn_requested`),
    `game_world.gd`, `enemy_factory.gd`, `pickup_field.gd`,
    `src/pickups/essence_orb.gd`, the infusion changes to `fusion_core.gd` and
    `fusion_presenter.gd`, `fusion_hud.gd`, and the `elite_*` and `essence_*`
    VFX defs.
  - **Graphics:** `PlayerShotTint` in `bullet_field.gd`,
    `src/ui/fever_overlay.gd`, `danger_overlay.gd`, `edge_glow.gd`, `hud.gd`,
    the layered weapon and explosion VFX defs, `shield_hit`, the muzzle tint in
    `weapon_system.gd`, and the speed afterimage in `player_controller.gd`.
  - **Sound:** `tools/sfx/*`, `assets/audio/*.ogg` (37 hooks),
    `audio_director.gd`, `sfx_mix.gd`, `sfx_synth.gd`, and the fusion VFX sound
    blocks. Doc: `docs/AUDIO_SFX.md`.
  - **Shared contracts touched:**
    - `event_bus.gd`: five signals (see ARCHITECTURE.md §2).
    - `AudioDirector.hook_names()`: 15 hooks.
    - `StageDirector`: the `elite_spawn_requested` signal.
- **Done when:**
  - Elites spawn and drop Essence Orbs.
  - The profile, Pew Pressure, the Daily Run and the Codex persist and show on
    the title and end screens.
  - Every hook has a rendered sound.
  - The overlays and the tinted fire react to play.
  - The full suite is green and the bot still clears seeds 0-7.
- **Tests:**
  - Meta: `test_profile`, `test_pressure`, `test_run_options`.
  - Elites and orbs: `test_essence_orbs`, `test_elite_spawning`.
  - Graphics: `test_player_bullet_tint`, `test_fever_overlay`,
    `test_danger_overlay`.
  - Sound: `test_sfx_bank`.
