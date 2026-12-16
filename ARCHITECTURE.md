# Shotty Pew Pew 2: Architecture

A Gradius-style horizontal shooter with a Balatro-style roguelike twist, built in
Godot 4.8 (GDScript). The game was first called "Capsule Drive" and was renamed
**Shotty Pew Pew 2** with the Fusion Core weapon-mixing system
([docs/FUSION.md](docs/FUSION.md)). This document is the design source of truth. Change it in the
same PR as any change to module boundaries, EventBus signals, data formats, or the
GPU feature contract.

Research behind the decisions:

- [docs/SHMUP_RESEARCH.md](docs/SHMUP_RESEARCH.md) covers genre conventions, the
  power bar, readability and roguelike hooks.
- [docs/VFX_RESEARCH.md](docs/VFX_RESEARCH.md) covers effects, glow, bullets at
  scale, renderer limits and the cloud-GPU options.
- [docs/ASSET_CONTRACT.md](docs/ASSET_CONTRACT.md) is the sprite contract for art
  workers.

## 1. The twist

**The Gradius power bar is your deck.** Capsules still walk a cursor along
SPEED / MISSILE / DOUBLE / LASER / OPTION / ?, but between sectors you draft
rule-benders that rewrite the bar itself. Your LASER slot can become a piercing
rail gun, DOUBLE can become chain lightning, capsules can jump two boxes, buying can
leave the cursor in place, and Options can orbit and eat bullets.

**What the slice plays like:**

1. Five sectors, one per level, remix with rising rank. Level 1 is "Neon Reef",
   drawn in the neon synthwave style: a wireframe sun, grids and a glowing wire
   ship, with formations of darts, weaving gunships, floor turrets and
   spiral-spraying spinners. Later levels swap in other art styles through data (§8).
   Between sectors the player drafts a card, picks a branch, then spends scrap
   in a shop or takes a boon. A human run continues into endless waves after
   the final boss is killed. If that boss warps out, the run is a loss.
2. Each sector ends with the **Core Warden**: a three-phase boss with an exposed
   core, armoured hull, bullet spirals, and telegraphed screen-wide beams.
3. After each sector you pick one of three upgrade cards. The first draft always
   offers a weapon-rewiring card, so every run shows a visibly different weapon.
4. Losing a life costs your power-ups, as in Gradius. Wrecks drop salvage capsules
   so a comeback is possible, and the boss warps out after 75 s, as Big Core does.
5. `--autoplay` runs a bot that dodges, collects, buys power-ups and drafts, for
   filming and soak tests.

**Why Godot 4 rather than Unity:**

- Scenes and resources are text, so many AI workers can edit in parallel.
- Headless GUT tests run on Windows, Linux and CI.
- Builds are native on Windows with no licence server.
- Movie Maker (`--write-movie`) records frame-perfect captures.

## 2. Module map

One system per folder. Every folder has its own tests under `tests/<folder>/`.

| Folder | System | Talks to others through |
|---|---|---|
| `src/core/` | `EventBus` (signals only), `GameWorld` (fixed-step orchestrator), `RunController` (state machine), `RunState`, `SeededRng`, `ScoreKeeper`, `CliArgs`, `InputSetup`, `Palette`, `ResourceDirectory`, `Profile` (persistent meta progress, owned by RunController; see docs/META.md), `RunOptions` (Pew Pressure and Daily Run helpers), `main.tscn` | EventBus |
| `src/combat/` | `CombatSpace`: a private PhysicsServer2D space for all hit queries, with no nodes; `CombatFeel` (hit-stop, shake, kill streak), `ComboMeter`, `GrazeTracker`, `StatusEffects` (burn, slow, shock), `RumbleDriver` (gamepad rumble) | API (owned by GameWorld) |
| `src/components/` | Composable parts: `Entity`, `Health`, `Hitbox`, `Mover`(+`MoveDef`), `Emitter`, `DropTable`/`DropOnDeath`, `PowerUpReceiver`, `WorldContext` | `WorldContext` passed to `tick()` |
| `src/bullets/` | `BulletField` (one MultiMesh per BulletDef, struct-of-arrays pools), `BulletPool`, `BulletDef`, `PatternDef`, `PatternRunner`, `PlayerShotTint` (cosmetic recipe tint on player bullets) | API through WorldContext |
| `src/weapons/` | `WeaponDef`, `WeaponLibrary`, `WeaponSystem` (shot, beam, rail, chain, missile), `MissileSwarm`, `PowerBar`(+defs), `fusion/` (`EssenceDef`, `FusionRecipeDef`, `FusionLibrary`, `FusionCore`, `FusionPayloads`, `FusionPresenter`; see docs/FUSION.md), `layers/` (`LayerDef`, `ReactionDef`, `WeaveComboDef`, `LayerStack`, `LayerSim`, `LayerSimFx`, `WeaveVolley`, `WeavePresenter`; see docs/WEAVE.md) | VFX ids, EventBus `fusion_changed`/`fusion_ignited`/`weave_changed` |
| `src/player/` | `player.tscn`, `PlayerController`, `OptionTrail`, `ShieldView`, `HumanIntent`, `Autopilot` | components + EventBus |
| `src/enemies/` | `EnemyDef`, `EnemyFactory` (composes components from data) | data |
| `src/boss/` | `BossDef`, `BossPhaseDef`, `BossFactory`, `BossBrain` (phases, telegraphed beams) | WorldContext, VFX ids |
| `src/stage/` | `StageDef`, `WaveDef`, `StageDirector` (schedule, then warning, then boss; `spawn_requested` for plain spawns, `elite_spawn_requested` for entries that rolled elite), `ParallaxBackdrop`, `track/` (`LevelTrackDef`, `SegmentDef`, `TrackRuntime`, `TrackStreamer`) | signals to GameWorld, EventBus |
| `src/pickups/` | `PickupField` (capsules, medals, bombs, magnet; `essence_<id>` Essence Orbs dropped by elites), `EssenceOrb` (procedurally drawn orb) | EventBus |
| `src/upgrades/` | `UpgradeDef`, `RuleSet` (rule keys and stacking), `UpgradeRegistry` (draft rolls) | data |
| `src/vfx/` | The **VFX library**: `VFX` autoload (`VfxBus`), pools, instances, blocks, defs, profiles, `GlowSetup`, `PostStack`, `CameraRig`, `HitStop`, `VfxEventBinder` | EventBus + `VFX.play(id)` |
| `src/levels/` | `LevelDef` (stage + art set + protagonist + palette + VFX tint + backgrounds), `LevelPalette`, `BackgroundLayerDef`, `LevelLibrary` (play order, `activate()`) | EventBus `level_changed` |
| `src/typing/` | Typing mode: `TypingEngine` (pure target/lock/combo/scoring), `TypingDirector` and `TypingCarrier`, difficulty/word-bank/segment/reward defs, glyph-shot field, boss phase rules, `approach/` paths and the lock-on `view/` | WorldContext + EventBus |
| `src/skins/` | Art sets: `SkinDef` (ordered recursive folder search), `ArtKeyMap` (art workers' names to game keys), `SkinLibrary` (protagonist, then level art or audition override), `SkinManager`, `SkinnedSprite`, placeholder art and backdrops | EventBus `skin_changed` |
| `src/audio/` | `AudioDirector` (named hooks on a runtime SFX bus; voice caps, pitch jitter, throttling; loads the offline-rendered `assets/audio/<hook>.ogg` from `tools/sfx/`, see docs/AUDIO_SFX.md), `SfxMix` (per-hook mix tables), `SfxSynth` (fallbacks), `MusicDirector` (data-driven music: `MusicDef` cues in `data/music/`, `SoundtrackDef`, per-level `LevelDef.music`; see docs/MUSIC.md) | EventBus `sound_requested`, run/boss/draft events |
| `src/ui/` | `Hud` (+`FusionHud`, `WeaveHud`, `FeverOverlay`, `DangerOverlay`, `EdgeGlow`, `KillFeed`, `HudLayoutDef` per-level HUD frames), `PauseMenu` (settings), `MetaShell`/`MetaOverlay` (scores, bestiary, seed codes, accessibility and credits screens), `DraftPicker`, `TitleScreen` (animated title sequence, + `RunOptionsPanel` and `CodexPanel`), `IntroCinematic` (boot cinematic, built in code), `EndScreen`, `RunMetaPanel` (scrap shop and boon prompt), `RunArcadePanel` (continue and bonus prompts), `HowToPlay`, `TutorialBanner`, theme | EventBus only |
| `src/tutorial/` | `TutorialFlow` (step checks), `TutorialCatalog` (prompts and How to Play copy), `InputGlyphs` (keyboard and pad labels from `InputSetup`), `TutorialRange` and `TutorialDrills` (isolated live practice) | EventBus, `GameWorld.step_hook` |
| `src/run/` | Between-sector meta: `SectorGraph`, `ScrapEconomy`, `ShopInventory`, `EndlessDirector`, `ModifierDef` (sector modifiers), `AchievementTracker`, `RunMeta` (the glue RunController calls), and `RunArcade` (continues, score extends, the bonus medal rush, side objectives) | called by RunController |
| `src/gpu_fx/` | `GpuField` "Neon Storm" (CPU MultiMesh backend, plus the `GpuFieldCompute` RenderingDevice compute backend), `FrameStats` | EventBus `field_impulse` |
| `data/` | All content as `.tres`: levels, art sets, bullets, patterns, weapons, power bar, enemies, stages, bosses, upgrades, VFX defs, profiles, tints, event map | loaded by id |
| `data/typing/` | Typing mode content: `difficulty/` profiles, `words/` banks, `rewards/` tiers, `segments/` segments and `cards/` typing draft cards | loaded by id |
| `data/fusion/` | Fusion Core content: `essences/` payload defs and `recipes/` named fusion recipes (see docs/FUSION.md) | loaded by id |
| `data/layers/` | Weave layers: `patterns/`, `behaviors/`, `elements/`, `triggers/`, `reactions/`, `combos/`, weapon `binds/`, `essence_binds/`, `mods/` (see docs/WEAVE.md) | loaded by id |
| `assets/vfx/` | Shaders (`lib/` include set), ShaderMaterials (the "looks"), textures | referenced by data |
| `assets/level1/` | The level 1 (neon synthwave) art set, built by art workers in any sub-folder layout | read through `data/art/neon_synthwave.tres` |
| `assets/auditions/` | Art workers' style auditions. **Code workers never touch it.** | read by SkinLibrary |

Some standalone modules (for example `EventLibrary` and
`WaveComposer`) are built and tested but not called from the game yet.
[docs/MODULES.md](docs/MODULES.md) lists them under "Built but not wired yet".

There are two autoloads, `EventBus` and `VFX`. Everything else is a scene node or a
pure `RefCounted`.

Music bus gain is composed by the autoload-free `MusicGain`: Settings supplies
the slider's base level, AudioDirector supplies its DuckPlanner attenuation and
MusicDirector supplies its timed death attenuation. Each director replaces and
releases only its own contribution, including on teardown. Settings retains
mute control. Neither director snapshots or adds deltas to the mixed bus, so
overlapping cues, typing transitions and settings reapplication cannot accumulate
gain or restore a stale volume.

WI-FINISH adds `EventBus.weapon_audio_requested(cue)` as the shared side/rail
weapon semantic fact boundary into AudioDirector. The bounded cue carries an
archetype/phase and optional slot/build revision, selected element/modifier ids
and perfectness. Gameplay emits facts; the audio owner resolves authored layers,
sustain lifecycle and existing protected voice budgets without gameplay feedback.

**SPP-2 EventBus additions** (documented in `src/core/event_bus.gd`):
`extend_granted` (ExtendRules extra lives), `fusion_discovered` (Profile, first-ever ignition of a recipe), `essence_infused`
(an Essence Orb entered the core), `run_options_changed` (title -> RunController:
Pew Pressure level and Daily Run for the next start and retries), `new_best`
(per-mode personal best), `elite_spawned`, `combo_changed` (CombatFeel kill streak;
the score chain stays on ScoreKeeper), `ability_charges_changed` (dash and bomb
charges), `blood_milestone_unlocked` (a gore milestone name, only while gore
is on) and `graze_meter_changed` (GrazeTracker reserve, 0..1; a 1 is the fill
flash before the meter spends). Pew Pressure conditions are
UpgradeDefs in `data/pressure/`, applied by `RunState.rules()` on top of the
drafted upgrades. Pressure 0 leaves the rules untouched. The Profile never feeds
gameplay except through that explicit choice, and `--autoplay` runs leave it
read-only.

## 3. Frame and data flow

**BB-campaign.** RunController opts normal campaign sectors into an additional
themed TIME insert on a private StageDef copy. CampaignTunnel arms from that
insert's time, independent of the typing toggle. It consumes the same pilot
on fixed ticks while GameWorld suspends side movement, damage, cooldowns,
typing and wave time. RearViewMode owns the temporary rail simulation and
returns only score and health through the single-use snapshot. The original
rack, rules and entities stay live. Practice, Type Pew and daily runs retain
their own schedules. CampaignFlight compiles the Neon Reef sequence and the
four regional variants; the renderer reads each region through its own SkinDef.
The campaign transition frames the side ship with CameraRig and broadcasts
`tunnel_camera_changed` to scale the HUD independently of the projected rings.
Reduced motion uses the short fade; abort and return release camera ownership.

**BB-rail-weapons.** Campaign tunnels bind a local `RailWeapons` adapter to the
live receiver/rules/rack. All six WeaponDef kinds run in rail coordinates; the
adapter consumes existing PatternRunner plans, fusion definitions and woven
layer composition. One uniform conversion (40 logical pixels per rail unit)
maps range, speed and collision size. Only the active rack's swap clock advances;
side-world time and side projectile/weapon clocks remain suspended. Swaps use
the existing intent signal. `CampaignFlight.damage_target` owns health, kills
and score, and the guardian rejects damage outside its weakpoint window.
Pooled weapon records expose read-only projected primitives to
`RailArsenalView`, with the existing BulletDef/SkinLibrary art and VfxDef colors.
Projected woven shots use the same WeaveBatch shader, WeaveStrokes and signatures
as side view. Missile trails retain bounded sampled paths after impact; unique
cosmetic pool serials prevent recycled missiles from inheriting old tails.
`RailScenery` draws textured perspective bays and route architecture;
`RailActorRules` shares hollow gate/column extents with `RailActorView`.
The elevated chase projection applies to hulls, sights, actors and weapons
together. Pause clears charge; return/abort releases every local weapon pool.
Tests: `tests/rearview/test_rail_weapons.gd`, `test_rail_scenery.gd`, and
`test_campaign_tunnels.gd`.

**Bullet Ballet.** GameWorld owns one PewOverdrive per run. Fixed-step intent,
kill, graze and manual parry facts charge it. A full-meter activation is a
recorded player input. Resolution runs after parry and before hostile hits;
the effect grants no blanket invulnerability. `overdrive_changed` and
`overdrive_finished` send meter/finisher facts to presentation. `ballet_cancelled`
reports a bounded sample plus the actual score delta, and `death_spotlight`
reports the fatal contact. Presentation never feeds scoring or simulation.

```
Input / Autopilot --intent--> PlayerController
                                   |
GameWorld._physics_process (60 Hz fixed) -> step(1/60):
   HitStop.consume()?  -> skip the tick (deterministic freeze)
   StageDirector.tick  -> spawn_requested / boss_requested -> EnemyFactory / BossFactory
   player.tick         -> movement, WeaponSystem.update (fusion observe -> fire/report hits
                          -> FusionPayloads.flush), OptionTrail, power buys
   enemies.tick        -> Mover, Emitter (PatternRunner -> BulletField), BehaviorDriver,
                          BossBrain (BossAttackClock -> AttackScheduler)
   BulletField.step    -> integrate, cull, write MultiMesh transforms, sync areas
   resolve player shots   (BulletField.take_hits per enemy Hitbox, CombatSpace;
                          each hit is reported to WeaponSystem.on_projectile_hit)
   resolve player hits    (score graze, GrazeTracker band, enemy bullets, body contact, boss beams)
   PickupField.tick       (drift, magnet, collect -> PowerBar.collect)
   cull, ScoreKeeper.tick, CombatFeel.tick (combo, status, ability cooldowns, graze drain), boss time limit
        |
        +--> EventBus facts: enemy_destroyed, player_died, power_activated, score_changed ...
        +--> VFX.play(id) / EventBus.vfx_requested -> VfxBus -> pooled VfxInstance
                    blocks: particles, glow, light, ring, beam, lightning, trail,
                            distortion -> PostStack, shake -> CameraRig,
                            hitstop -> HitStop, post_pulse -> PostStack, sound -> AudioDirector
RunController: LevelLibrary.for_sector(n) -> activate(level) (art, palette, VFX tint, backdrop)
               -> GameWorld.begin_sector(level.stage)
RunController listens to GameWorld.sector_finished -> optional bonus rush -> draft (DraftPicker) -> next sector or end screen
A life-loss opens ContinueRules (score reset, capped, unranked). A boss escape never does: the final boss must be killed to win.
Score thresholds grant ExtendRules lives. SideObjectives are drawn per sector and their rewards are listed on the results screen.
HUD, audio and VFX react to EventBus only. They never call gameplay.
```

**Determinism.**

- The simulation advances only in `GameWorld.step(dt)` at a fixed 1/60 s.
- Randomness comes from `SeededRng` streams derived from the run seed with salts
  (`sector:N`, `director`, `draft`).
- Physics query results are sorted by `(collider_id, shape)`.
- Hit-stop skips whole ticks instead of scaling time, and the VFX blocks that
  request it start synchronously inside `play()`.
- Cosmetic systems (particles, camera, post, Neon Storm) run in `_process` and never
  feed back into the simulation.
- `tests/sim/test_run_sim.gd` replays a sector twice and compares score, kills and
  ticks.

### Encounter timing and live practice

`LevelTrackDef.compose_stage` can extend a stage to the end of its track.
Authored waves use the difficulty-adjusted spawn clock. For stages opting in
with `max_live_wave_gap`, a separate `live-cadence` stream schedules light
reinforcements against director time from the first mid-boss to the final
warning. `GameWorld` notifies the director on a mid-boss kill. This does not
advance the track, shorten the level or pay out a new formation bonus.
Director time excludes pauses and time owned by a typing interlude.

`TypingDirector` converts Type Pew formations to word carriers, spreading
overlapping starts onto open spokes. `TypingFlight` projects distant
approaches, steers the presentation and leads the camera without moving the
damage dock. The last glyph-deflection radius is drawn at actual world
distances. Tags use the viewport transform; the ticker follows the lock or
the next actionable target. Reduced motion suppresses pan, bank and recoil.

Training uses a temporary run, a safe practice stage and the same fixed-step
systems as play. `TutorialRange` holds normal spawns while drills check real
outcomes. Lesson completion belongs to the profile, not to the run's seed,
score or inventory. Normal runs use contextual hints, not this stage.

Timed typing segments remain queued while a boss or mid-boss is alive: their
docking flow does not hold boss guns or movement. Boss-phase typing retains its
own triggers and hold logic. The timed segment becomes eligible after the boss
retires, without consuming or reseeding its pending entry.

### Weapon Lab and acquisition

Classic runs (`variety_seed < 0`) exclude archetype and transformation cards before weighted draft
sampling, including rarity-boosted routes. This preserves their pre-identity
seeded card sequence. Live campaigns use RunVariety's identity-capable pool.

The player-requested Weapon Lab reuses the isolated-run lifecycle and live
WeaponSystem/Rack/Fusion/Weave. `src/freeplay/` owns configuration, range targets
and its editor. RunController owns session entry, fixed-step attachment and
cleanup. It injects world/run references; the editor emits local intents.
Cross-subsystem menu requests are `weapon_lab_requested` (title -> core) and
`weapon_lab_edit_requested` (pause -> core). Core reports
`weapon_lab_active_changed(active)` to enable the pause edit affordance.
There is no new autoload or duplicate weapon simulation. Sandbox activity must
not write Continue, discoveries, history, scores or campaign equipment. The
editor suspends combat and owns an input-release gate when returning to play.

Weapon Lab experimentation tools remain within `src/freeplay/`.
`WeaponLabRandomizer` uses an isolated seeded stream per edited slot and the
existing config validator, preserving per-component editor locks without
mutating installed builds. `WeaponLabRangeControls` emits local spawn/clear/
display intents to the session. `WeaponLabSpawner` owns bounded production
enemies in the empty-range scenario. `WeaponLabDamageNumbers` observes their
accepted Health signals in a bounded cosmetic display; the session attaches,
ticks, pauses and clears it with the existing range lifecycle. No new autoload,
campaign signal or damage authority is introduced.

Campaign acquisition uses a sorted live weapon catalog and a private seeded
offer policy under `src/run/`. Opening and recurring offers communicate an
immediate A/B equip choice. Saved equipment must resolve through production
catalog ids, including after swapping and tunnel return. Pending archetype
definitions are not automatically eligible. Exact implementation leases and
real-main acceptance checks are in `docs/integration/weapon_identity/`:
`freeplay_contract.md`, `acquisition_contract.md`, `access_integration_notes.md`.
Runtime acquisition and isolated lab acceptance are recorded in WI-ACCESS;
the expanded identity/evolution campaign gates are tracked in WI-FINISH.

`WeaponAccessFlow` owns the acquisition modal and its single-use continuation.
Its private policy streams leave draft RNG untouched. Optional `primary_id` and
`secondary_id` on each WeaponBuild select production WeaponDefs in the common
WeaponSystem resolver used by side and rail. Successful main-bar purchases clear
only the active primary override; unrelated purchases preserve selected missiles.
RunSnapshot also retains opening/recurring offer progress. Lab entry now attaches
the production session from RunController, with training isolation active through
cleanup. Acceptance tests are `test_live_weapon_acquisition.gd` and
`test_weapon_lab_entry.gd`; the latter has an initial 4-test / 67-assertion pass.

The live acquisition/lab affected run passed 1,437 tests / 88,782 assertions;
the subsequent actual-keyboard/gamepad entry check passed 5 tests / 79 assertions.
The acquisition overlay has a separate layer above the sector banner. Rendered
UI evidence and remaining acceptance gates are in `docs/progress/WI-ACCESS.md`.

### Weapon Identity runtime boundary

`WeaponBuild` owns archetype/evolution identity, explicit modifier selections
and serializable mechanic state. `WeaponRack` owns one monotonic mechanic clock,
the swap transaction and executor snapshot boundary. The `WeaponSystem`-owned
`ArchetypeExecutor` runs the same behaviour instances across horizontal and rail
adapters, accepts real charge/reflection facts, and routes bounded outputs back
through each space's damage authority. Accepted contacts, effective damage and
kills retain the original slot/cause after swapping; rejected guardian contacts
are not hits. Optional projectile metadata uses a separate attributed spawn API
so existing `BulletField.spawn` subclasses remain compatible.

The version-1 Continue format gains optional per-slot identity/equipment and a
versioned executor payload. Unknown optional identity fields keep legacy runs
loadable. Runtime handles and scene references are excluded; random generator
state must cross JSON without numeric precision loss. A snapshot captures live
mechanic state before serializing its slots. Replacing a build object is a
separate lifecycle boundary from parking the same build during a swap.

Optional per-slot power-bar inputs retain the observed main rule and main/missile
levels independently of explicit catalog equipment. Continue restores those
inputs, the saved deck and Fusion banks without replaying purchases; older rows
default to base shot and no bar missile. Live and cold family reconstruction use
the same draft/mod order and cap eviction. Cached family plans additionally
validate their inventory/selection signature, so capsule or bank changes cannot
leave a revision-matching but stale plan. Whole-campaign save checks compare
both slots' complete selected families and exact per-id counts.

`ArchetypeRuntimeCatalog` declares factories, evolution mode, charge ownership,
event/output operations, reservation lifetime and semantic sound policy.
`ArchetypeAdmission` checks the live definition and executable routes against
the supported side/rail operation vocabulary. All twelve identities passed the
operation gate and are admitted; an unknown definition or unsupported route
cannot silently enter a campaign. Unknown routes record an explicit refusal. Deferred
work is capped at 64; a cause retains its originating adapter through a weak
reference so retirement cannot delete a new perspective's output.

Horizontal operation requests resolve live Hitbox ids and lifetime-stable hostile
projectile serials. Region damage calls the existing damage authority once per
entity; heal clamps Health without score/life grants; capture/intercept remove
real hostile pool rows without cancellation rewards. Mover owns bounded external
impulses consumed by its normal fixed-step tick. Near-miss facts are copied only
from GameWorld's existing graze-marking boundary and exclude direct contact;
resetting a perspective resets the previous-position sample. The rail adapter
implements the same operations against CampaignFlight's damage/health and
projectile pools; it preserves guardian weakpoint rejection and never invents
reward events. Rail graze facts use lifetime ids and exclude direct hits.
Operation/lifecycle evidence is indexed by WI-FINISH.

Accepted side contacts also feed ArchetypeWeaponView's bounded cosmetic trace
pool: real ray/region geometry and positive HP-loss positions distinguish
compression, prism splits, lightning and shockwaves. These 16 traces (up to
eight markers each) cannot consume gameplay/construct reservations or refuse
damage. Existing view ticks age them; cause retirement and context clear remove
them. Reduced motion and flash reduction freeze ornament motion and dim strokes.

Real registry cards carry optional `UpgradeDef.evolution_id` and `modifier_id`.
`ArchetypeEvolutionPolicy` checks the matching equipped identity and families
selected by the shared resolved composition, rather than raw inventory.
`WeaponBuild` owns installation and restores only valid, owned evolution cards;
the old snapshot version still defaults missing fields safely. Lab configuration
and campaign offers use this same policy. The draft picker tests the selected
A/B slot before consuming a choice, so an evolution offered for B can be installed
after switching from an ineligible A. Content is twelve identity cards, 24
evolution cards and six transformation cards within the 158-card registry.

Ordinary side weapons also carry immutable launch-slot/owner facts. PatternRunner
uses the attributed BulletField entry points, including delayed generated shots;
missile fragments and ripples retain their launch metadata. WeaponContactFacts
observes HP loss around the existing WorldContext damage call, so rejected armor,
invulnerability and typing-held contacts cannot create archetype hit/kill facts.
These facts do not rescale damage or grant another Fusion/Weave/swap proc. The
catalog marks passive identities as augments so their ordinary gun still fires.
Graviton request outputs use catalog operations through ArchetypeRequests, with
capture-refusal rollback and cause-owned presentation/held-projectile retirement.

`WeaveVolley` is the shared FamilyComposer resolution boundary. Presenter/build
caches use the same canonical selection key; in-flight shots retain immutable
resolved plans. Accepted per-id element/trigger copy counts are separate from
raw saved inventory, and side/rail effects read that same selection. Fusion
damage, existing weave scale and the single rack swap bonus keep their own
established ownership. `IdentityLaunch` retains the frozen plan on native and
archetype causes outside serialized EffectEvent state. Native side roots use
WeaponContactFacts' accepted HP edge; native rail roots use RailWeapons.hurt.
Generation-zero archetype lethals route through the cause's originating space
exactly once; woven lethals retain their existing LayerSim/RailWeaponLayers edge.
Delayed missiles, fragments and ripples keep their initiating plan after swaps.
Pool acquisition and retirement clear composition metadata.

Native pulse beams sample integrated primary damage once per accepted interval,
before iterating origins. Perfect rail refunds consume deduplicated namespaced
reflection facts after real projectile removal and preserve campaign rewards.
A changed named combo announces one queued synergy fact after the active build
audio edge; Overdrive's existing finish event owns its sole finale cue. See
`docs/progress/WI-LIVE-SEAMS.md` for the accepted-root integration checks.

AudioDirector now consumes the shared `weapon_audio_requested` facts for all
twelve families. Build metadata carries slot/revision/signature plus selected
element/modifier ids; charge facts own a cancellable sustain lease. Accepted
attack/contact/reflection/evolution/synergy facts choose authored layers through
the existing protected 24-voice budget. Legacy Mirror/Solar hooks are deduplicated
against coincident semantic events. Cancellation retires loops without a release;
old launch metadata prevents a shot from adopting a newly equipped sound profile.
No audio randomness feeds gameplay. Runtime and audition coverage are separate
from listening evidence. Contracts and current evidence live in
`docs/integration/weapon_identity/{runtime_contract,composition_contract,SCORECARD}.md`.

## 4. Composition

An `Entity` (Node2D) ticks every child that has `tick(dt, world: WorldContext)`.
Behaviour is the sum of its children:

| Component | Role |
|---|---|
| `Health` | HP, an invulnerability timer, and the `damaged` and `died` signals |
| `Hitbox` | A circle in the CombatSpace: team, `armored`, `damage_mult`, `contact_damage` |
| `Mover` | Runs a `MoveDef`: LINEAR, SINE, HOMING_Y, STOP_AND_GO, SCROLL or HOVER. A behaviour can hold it. |
| `Emitter` | Cycles `PatternDef`s on an interval, with telegraph and spin. Rank speeds it up. A generated pattern or the boss attack clock can take over the interval. |
| `BehaviorDriver` | On a real run, plays the `EnemyDef.behavior_id`. Charge moves the body in time with its dash. Strafe, flock, curve dive, regroup and sniper orbit offset the sprite so the authored flight path stays put. |
| `DropOnDeath` | Rolls a `DropTable` when Health dies |
| `PowerUpReceiver` | Owns the player's `PowerBar` and announces it |
| `SkinnedSprite` | Draws the skin texture or a placeholder. Hit flash goes through the shared `hit_flash` material. |

- `EnemyFactory` and `BossFactory` compose entities from data.
- `player.tscn` is the same parts plus `PlayerController`, `WeaponSystem`,
  `OptionTrail` and `ShieldView`.
- Components read the world only through `WorldContext`: bullets, combat, rules,
  rng, rank, player position, hazards, and damage/pickup handlers. They never use
  node paths.

**Size and collision.** `GameWorld` draws `EnemySizePick` from a sector-local
`enemy-size` stream. The tier resources in `data/enemy_sizes/` control
growth, tempo, caps and rewards. `Entity.tempo` scales component time together;
`EnemySize` updates the body and collision radii on fixed ticks. The world
owns removing consumed allies via `WorldContext.devour_handler`, so they do
not also count as player kills. `RunController` banks size scrap.

Boss definitions retain local 1× geometry. Use `BossDef`'s scaled helpers
for the hull, core and emitters; parts use the same `body_scale`. Tune
`arena_front_x`, the phase sweep and `muzzle_safe_radius` together. The
arena contract checks all phases and the HUD reads phase markers from data.

## 5. Data-driven content

| Resource | Folder | Key fields |
|---|---|---|
| `BulletDef` | `data/bullets/` | radius, visual_size, sprite_key, colour, material, damage, accel, turn_rate, hit_vfx |
| `PatternDef` | `data/patterns/` | shape (SINGLE/FAN/RING/RANDOM_SPREAD), count, spread, speed, aimed, spin, bursts, rank scaling |
| `WeaponDef` | `data/weapons/` | kind (PROJECTILE/BEAM/RAIL/CHAIN/MISSILE), damage, cooldown, width, hops, missile stats, **essence** (Fusion Core), and **VFX ids** (muzzle/beam/impact/trail) |
| `EssenceDef` | `data/fusion/essences/` | payload kind (RICOCHET/SHRAPNEL/LANCE/OVERCHARGE/ARC/BLAST/RING), damage scale, count, reach, colour, glyph, VFX ids |
| `FusionRecipeDef` | `data/fusion/recipes/` | required essences (multiset), potency, fire rate, recursion, proc gap, bonus essences, overload flag, aura/ignite VFX |
| `LayerDef` | `data/layers/patterns|behaviors|elements|triggers/` | kind, glyph, blurb (tutorial line), mode, motion, stack cap, count, speed, duration, radius, damage scale |
| `ReactionDef` | `data/layers/reactions/` | element pair, damage scale, radius, spawned children |
| `WeaveComboDef` | `data/layers/combos/` | required layer ids, display name, tagline. Names a mix; it does not gate it |
| `LayerBindDef` / `LayerModDef` | `data/layers/binds|essence_binds|mods/` | weapon or essence to layers; a mod slots layers, optionally when an upgrade is drafted |
| `PowerBarDef` + `PowerSlotDef` | `data/power_bar/` | slots, max level or max rule, exclusive group, `weapon_rule` (which rule key names the weapon) |
| `EnemyDef` + `MoveDef` + `DropTable` | `data/enemies/` | hp, hitbox, points, move, patterns, fire interval, telegraph, drop, death/hit VFX |
| `StageDef` + `WaveDef` | `data/stages/` | waves (time, enemy, count, formation, y, spacing, formation_drop), duration, boss, parallax speeds/tints |
| `BossDef` + `BossPhaseDef` | `data/bosses/` | hull circles, core offset, guns, phases (thresholds, move, patterns, beams) |
| `UpgradeDef` | `data/upgrades/` | rarity, tags (`weapon`, `power`), `effects` (rule key to value) |
| `VfxDef` + `VfxBlockDef` | `data/vfx/defs/` | ordered blocks with params, delays, materials and compat overrides; pool size, max alive, lifetime |
| `VfxProfile` | `data/vfx/profiles/` | per-renderer glow, HDR, particle backend, light/shockwave caps, beam width |
| `VfxEventMap` | `data/vfx/event_map.tres` | EventBus signal to VFX id (deaths, power-ups, capsules, cancels...) |
| `LevelDef` + `BackgroundLayerDef` | `data/levels/` | order, stage, art set, protagonist, palette, VFX tint, parallax layers |
| `LevelPalette` | `data/levels/palettes/` | clear colour, player/enemy/boss/UI colours (applied to `Palette`) |
| `VfxTintProfile` | `data/vfx/tints/` | effect colour multiplier, over-bright, glow intensity/strength/bloom |
| `SkinDef` (art set) + `ArtKeyMap` | `data/art/`, or `skin.tres` in a style folder | search dirs, key map, only_keys, fit_to_size, fit_scale, key_scales, anim fps |

**Rules (`RuleSet`).**

- Every upgrade is a dictionary of rule keys. Numbers add, keys in `MULTIPLY_KEYS`
  multiply, booleans OR, and strings replace.
- The power bar asks rules for its weapon wiring (`double_weapon`, `laser_weapon`,
  `missile_weapon`), option cap, cursor step and death penalty.
- So "Rail Driver" is the single entry `laser_weapon = "rail"`, with no special
  case in code.
- The Fusion Core reads `fusion_slots` (absorbed guns held), `fusion_potency`
  (payload damage, multiplies) and `fusion_recursion` (extra chain-reaction
  depth on top of the recipe's).
- The weave (docs/WEAVE.md) reads those same absorbed guns as orthogonal
  layers. `LayerBalance.LIVE_SCALE` is 0.12, so the extra volley is on in a
  normal run; `--weave-live` forces full scale.

## 6. VFX architecture

This follows docs/VFX_RESEARCH.md section 3, with the deviations listed in
section 6.6 below.

### 6.1 One pooled spawner

```gdscript
var h := VFX.play(&"explode_medium", pos, {"rotation": r, "intensity": 1.0})
var trail := VFX.attach(&"missile_trail", missile)
VFX.set_param(beam_handle, &"length", hit_distance)
VFX.stop(trail)   # lingers for def.lifetime so smoke fades out
```

- Handles are generation-tagged ints: `(slot+1)*65536 + generation`. A stale handle
  is a no-op.
- Each `VfxDef` has a `VfxPool`. It prewarms `pool_size` instances, grows to
  `max_alive`, then steals the oldest instance.
- Instances build their blocks once and reset them on reuse, so nothing is
  allocated per play after warm-up.
- Gameplay only ever names an effect id. `EventBus.vfx_requested(id, pos, rot)`
  works from anywhere, and `VfxEventBinder` + `event_map.tres` attach effects to
  world events with no gameplay code at all.

### 6.2 Blocks

Effects are lists of small blocks in `src/vfx/blocks/`. `VfxBlocks` discovers them
by filename: `<name>_block.gd` registers block `<name>`. So a new block is one new
file, and parallel tickets never edit a shared registry. Each block declares
`KNOWN_PARAMS`, and `VfxBlocks.validate` rejects typos.

| Block | Does |
|---|---|
| `emitter` | Particles. Built as CPUParticles2D and converted to GPUParticles2D when the profile allows. One-shots replay with `restart()`. |
| `glow_sprite` | Additive HDR quad using the orb and flare shaders: muzzle flashes, explosion cores |
| `light_pop` | Pooled PointLight2D with an energy curve, capped by `profile.max_lights` |
| `ring` | Expanding shockwave ring (drawn) |
| `beam_core` | Continuous or instant beam quad, using the `beam_core.gdshader` materials for laser, rail and enemy beams |
| `lightning_arc` | Seeded midpoint-displacement bolts with forks, rerolled every few frames |
| `line_trail` | Smoke trail plus a hot core (missiles), and option glow |
| `distortion_event` | Pushes a ring or line warp into the PostStack |
| `shake_event`, `zoom_punch` | Drive the CameraRig |
| `hitstop_event` | Deterministic tick freeze (delay must be 0) |
| `post_pulse` | Chromatic aberration and flash pulse in the grade pass |
| `sound` | `EventBus.sound_requested(hook, pitch)` |

**Signature weapon looks in the slice:**

| Weapon or event | Blocks it uses |
|---|---|
| Laser (beam) | `beam_core`, plus a looping muzzle glow and impact sparks |
| Rail gun | Instant `beam_core` with an afterimage, line distortion, light pop, shake and a chroma pulse |
| Chain lightning | `lightning_arc` with forks, plus a light pop and impact zaps |
| Missile | A `line_trail` of smoke with a hot core, ending in an explosion with a shockwave ring and distortion |
| Explosions | Flare, sparks, smoke, rings, shockwave distortion, a light, shake. The boss explosion adds hit-stop, zoom punch and a chroma/flash pulse. |

### 6.3 Glow

- `GlowSetup` (a WorldEnvironment) sets Background = Canvas and
  `background_canvas_max_layer = 1`, with glow on and the threshold and intensity
  taken from the profile. `use_hdr_2d` comes from the profile too.
- Everything meant to bloom is drawn over-bright: bullets are tinted by
  `VfxBus.overbright()`, and VFX colours go above 1.0.
- The HUD lives on CanvasLayer 10, above the glow layer, so text stays crisp.

### 6.4 Bullets

- `BulletField` keeps one struct-of-arrays pool per team.
- Each BulletDef gets one MultiMeshInstance2D with 12 floats per instance:
  Transform2D plus colour.
- Every live bullet is shape *i* of a single shared PhysicsServer2D area per team.
  `take_hits`, `graze` and `cancel_in_radius` query the CombatSpace directly and
  return sorted results.
- Beams and rails use `raycast` and `overlap_segment` on the same space.

### 6.5 Post stack

`PostStack` is a single CanvasLayer at layer 1, so it sits inside the glow and below
the HUD. It has one fixed order:

1. **distortion:** up to 4 shockwave rings and 2 line warps, held in uniform arrays,
   with chromatic edges. Hidden when idle.
2. BackBufferCopy.
3. **grade:** chromatic pulse, flash and vignette.
4. BackBufferCopy.
5. **crt:** scanlines and curvature. Toggle with F6; off by default.

`tests/vfx/test_post_stack.gd` checks the order and the BackBufferCopy count.

### 6.6 Deviations from the research doc, and why

- **Hit-stop skips simulation ticks instead of setting `Engine.time_scale`.** This
  keeps the fixed-step simulation deterministic, and the camera and particles keep
  animating in real time.
- **The bullet field lives in `src/bullets/`, not `src/vfx/bullets/`.** Bullets are
  gameplay (collision, damage, graze), and the one-system-per-folder rule puts them
  in their own folder. The look still comes from VFX materials.
- **No `WeaponVfxDef` resource.** `WeaponDef` names its VFX ids directly (muzzle,
  beam, impact, trail). That's one less indirection, and the effect is still swapped
  in data.
- **Distortion is a screen-space shader with ring and line uniform arrays**, not a
  SubViewport offset buffer. It's cheaper, works on both renderers, and there's
  room to upgrade later (ticket VFX-10).

## 7. Renderer profiles (Forward+ vs Compatibility)

WebGL takes a private copy of the Compatibility profile. It skips persistent
glow, refraction, typing desaturation and idle grading copies. Hit pulses
still go through the flash limiter. No browser-specific simulation rate,
spawn or collision changes are made.

The profile is picked at start from `RenderingServer.get_current_rendering_method()`.
Machines without Vulkan or D3D12 fall back to OpenGL automatically
(`rendering_device/fallback_to_opengl3=true`). Run `film.bat -Compat` to see it.

| Thing | Forward+ profile | Compatibility profile |
|---|---|---|
| HDR 2D | on, glow threshold 1.0 | off (not supported), threshold 0.8 so bright colours still glow |
| Particles | GPUParticles2D | CPUParticles2D (no GPU trails or sub-emitters on Compat) |
| Particle amount ratio | 1.0 | 0.7 |
| Over-bright multiplier | 1.8 | 1.25 |
| Lights / shockwaves | 8 / 4 | 4 / 2 |
| Beam width | x1.0 | x1.25 (glow is weaker) |
| CRT pass | available | disabled |
| Neon Storm GPU backend | allowed once implemented | CPU backend |

Any block can carry a `compat_override` VfxBlockDef that replaces it on
Compatibility.

## 8. Levels, art sets and skins

**A level is data.** `data/levels/<id>.tres` (`LevelDef`) names:

| Field | What it points to |
|---|---|
| `stage` | The `StageDef` it plays (waves, boss) |
| `art` | Its **art set** (`SkinDef` in `data/art/`) for enemies, bosses, bullets, pickups and backgrounds |
| `protagonist` | The hero's art set. The neon ship is the same in every level. |
| `palette` | A `LevelPalette`: clear colour, placeholder art, UI and VFX accents |
| `vfx_tint` | A `VfxTintProfile`: a colour multiplier on every effect, over-bright and glow tuning |
| `backgrounds` | `BackgroundLayerDef`s back to front: art key, speed, tint, front flag |

`LevelLibrary` loads levels in `order`. `for_sector(n)` plays one level per sector
and repeats the last one when they run out; `--level=<id>` picks the starting
level. When a level changes, `RunController` calls `LevelLibrary.activate()`, the
single place a look is applied:

1. Art sets go to `SkinLibrary`.
2. Colours go to `Palette`. Its fields are static vars overwritten from the
   `LevelPalette`, so every existing `Palette.X` reader follows the level.
3. The tint goes to the VFX autoload. Its `modulate` covers every pooled
   instance, and `GlowSetup` re-tunes on `level_changed`.
4. The clear colour goes to the renderer.
5. `level_changed` and `skin_changed` fire, so sprites, bullets, the backdrop and
   the HUD update live.

**Art sets.** A `SkinDef` searches `search_dirs` **in order and recursively**, and
the first file with a matching name wins. That's how level 1 reads
`res://assets/level1` (art workers fill it in whatever sub-folder layout they like)
and falls back to `res://assets/auditions/neon_synthwave` for anything that hasn't
landed yet.

- **Names.** An `ArtKeyMap` translates art workers' names to game keys
  (`enemy_drone` → `enemy_dart`, `boss_core` → `boss_core_warden`). The exact key
  always wins.
- **Size.** `fit_to_size` scales each sprite into its logical size, keeping its
  aspect ratio, times `fit_scale` and per-key `key_scales`. Styles rendered at
  different resolutions all line up with the hitboxes.
- **Loading.** PNGs that Godot hasn't imported, such as folders behind a
  `.gdignore`, are read straight from disk while running from the project.
  Exported builds need the art imported (a promoted level folder is).

**Lookup order** (`SkinLibrary.lookup(key)`):

1. The protagonist set, for the keys it lists in `only_keys` (`player_ship`,
   `option`, `bullet_player`, `bullet_missile`).
2. The active style. That's the level's art set by default; F3/F4 or `--skin`
   pick a style folder to audition.
3. Otherwise `PlaceholderArt` draws a vector stand-in.

**Backgrounds.** `ParallaxBackdrop` builds one `Parallax2D` per
`BackgroundLayerDef` and scales any 16:9 texture to 1280x720 plus overscan. If no
layer has art, generated placeholder layers stand in. If some do, the missing
layers are hidden, so real art and placeholders never mix.

**Level tracks.** A level with a `LevelTrackDef` scrolls through full-length art
instead of repeating tiles. `keep_tiled_backdrop` leaves the level's painted
tiles on screen and skips the track's own sky/far/mid/near parallax, which is
how levels 3 and 5 keep their bespoke backdrops (those vector layers are
opaque and would cover the painting). Set pieces and terrain still scroll.
The track is an ordered list of `SegmentDef`s, each
with its own layers, optional terrain, set pieces, waves, stage event and music
cue. `TrackRuntime` keeps the distance clock, enters segments, fires set pieces
and locks the scroll for the boss. `TrackStreamer` (inside `ParallaxBackdrop`)
loads chunks ahead of the camera, frees the ones behind, and crossfades them
across a 64 px overlap. Missing files draw captioned placeholders. The art spec
is `docs/art/LEVEL_TRACK_SPEC.md`.

**Style auditions.**

- Every folder under `assets/skins/` and `assets/auditions/` is a style. Folders
  whose names start with `_` are skipped, and the shared audition key map is
  applied.
- `SkinManager` handles F3/F4 and `--skin=<style>`.
- `assets/auditions/` is read-only for code.

## 9. Extending the game

Each recipe is data first. Run the named tests afterwards.

**A weapon.**

1. Create `data/weapons/<id>.tres` (`WeaponDef`). Pick a `kind` and set damage,
   cooldown and width.
2. Point `muzzle_vfx`, `beam_vfx`, `impact_vfx` and `trail_vfx` at VFX ids.
3. Make it reachable: an upgrade with `"<slot>_weapon": "<id>"` (for example
   `double_weapon`), or a new slot in `data/power_bar/classic.tres`.
4. A new firing behaviour needs a new `WeaponDef.Kind` plus a branch in
   `WeaponSystem`, under a ticket that owns `src/weapons/`.
5. Set its `essence` so it fuses (docs/FUSION.md).
6. Tests: `tests/weapons/test_weapon_library.gd` (VFX ids exist, every kind is used),
   `test_weapon_system.gd` and `test_fusion.gd`.

**A fusion recipe.** Data only: add `data/fusion/recipes/<id>.tres`
(`FusionRecipeDef`) with `requires`, a name, a tagline and the knobs. Tests:
`tests/weapons/test_fusion.gd`.

**A weave layer.** Data only: add a `LayerDef` under `data/layers/patterns/`,
`behaviors/`, `elements/` or `triggers/`. Set `blurb` (the tutorial line),
`mode` / `motion` and the numbers. A new pattern with `motion` 0 is a fan of
`count` shots. A new behavior reuses a mode (pierce, bounce, homing, split,
chain, return, phase, fork). Pair elements with a `ReactionDef`. Name a mix
with a `WeaveComboDef`; unnamed mixes still fire. Point a weapon at the layer
with `data/layers/binds/<weapon>.tres`. Tests: `tests/weapons/test_weave.gd`.

**An enemy.**

1. Create `data/enemies/<id>.tres` (`EnemyDef`) with a `MoveDef`, patterns from
   `data/patterns/`, a fire interval, a telegraph and a drop table.
2. Set `sprite_key = "enemy_<id>"`, and add the key to docs/ASSET_CONTRACT.md (the
   contract test enforces this).
3. Put it in a stage wave.
4. For bespoke behaviour, set `behavior_id` and `behavior_params` on the
   `EnemyDef` (charge, strafe, flock, curve_dive, regroup, sniper_orbit), or
   add a component in `src/components/` and set `EnemyDef.scene`. A
   `generated_pattern` swaps the volley for a PatternGenerators shape during
   a real run. `DifficultyDirector` scales spawn rate, bullet speed and drops
   when accessibility dynamic difficulty is on. That option ships off so the
   authored timeline stays put; steady difficulty locks the scales at 1.
   `OverkillHeat` is separate and always on: it raises enemy HP and spawn
   rate only after the gun's damage, fire rate and weave copies pull ahead
   of baseline, and it caps both so a strong build stays ahead. A fresh ship
   still fights the authored numbers.
   `DifficultyLevel` (Story / Easy / Normal / Hard, stored on `Settings`) is a
   separate player setting. Normal is the identity. The other levels multiply
   through `DifficultyBridge` and do not replace Pew Pressure or the director.
5. Tests: `tests/enemies/test_enemy_factory.gd`.

**A stage.**

1. Create `data/stages/<id>.tres`: waves on a timeline, duration and boss.
2. Point a level's `stage` at it (see "A level").
3. Tests: `tests/stage/test_stage_director.gd`.

**A level (new art style).** No code needed.

1. Art workers render into `assets/level<N>/` (any sub-folders), using contract
   keys or names from an `ArtKeyMap`.
2. Create `data/art/<style>.tres` (`SkinDef`): `search_dirs` (the level folder
   first, optionally an audition folder as fallback), `key_map`, `fit_to_size`,
   `fit_scale` and `key_scales`.
3. Create `data/levels/palettes/<style>.tres` (`LevelPalette`) and
   `data/vfx/tints/<style>.tres` (`VfxTintProfile`).
4. Create `data/levels/level_<N>.tres` (`LevelDef`) with `order = N`, a stage, the
   art set, `protagonist = data/art/protagonist_neon.tres`, the palette, the tint,
   and `backgrounds` (key, speed, tint, front).
5. Film it: `film.bat -Autoplay -Seed 7 -Level level_<N>`.
6. Tests: `tests/levels/test_level_library.gd` (every level validates and uses the
   neon protagonist) and `tests/skins/test_asset_contract.gd` (background keys are
   documented).

**An upgrade.**

1. Create `data/upgrades/<id>.tres` (`UpgradeDef`) with `effects` built from keys in
   `RuleSet.DEFAULTS`.
2. Tag it `weapon` if it rewires a slot, or `power` if it bends the bar.
3. A brand-new rule key means adding it to `RuleSet.DEFAULTS` and reading it where
   it matters (one ticket that owns both).
4. Tests: `tests/upgrades/test_upgrade_registry.gd` (known keys, descriptions).

**An effect.**

1. Reuse a material in `assets/vfx/materials/` or duplicate one. A new `.gdshader`
   must `#include` from `assets/vfx/shaders/lib/` and expose uniforms.
2. Compose `data/vfx/defs/<id>.tres` (`VfxDef`) from blocks with params and delays.
   Set `pool_size` and `max_alive`, and add `compat_override` where needed (§7).
3. Bind it by id: a weapon field, an enemy `death_vfx`, `event_map.tres`, or
   `VFX.play(&"<id>", pos)`.
4. Tests: `tests/vfx/test_vfx_defs.gd`. This checks that every def validates and
   that every id named in data or code exists.

**A skin (audition).** Render the keys in docs/ASSET_CONTRACT.md into
`assets/auditions/<style>/` (art branch) or `assets/skins/<style>/`. Then run
`film.bat -Autoplay -Seed 7 -Skin <style>`. No code or data changes are needed.

## 10. Cloud-GPU feature: "Neon Storm" compute particle field

**What it is.**

- A field of 50,000+ energy motes streaming past at parallax depths, blown outward
  by every explosion (`EventBus.field_impulse(pos, strength, radius)`), with heat
  colour from velocity.
- On a GPU, a RenderingDevice compute shader advances the motes in a storage buffer
  and writes a `Texture2DRD` that the canvas draws directly, with no CPU readback.
- It's purely cosmetic, so it never touches the simulation or determinism.

**What exists now (honest status).**

- `src/gpu_fx/gpu_field.gd` defines the interface: `impulse()`, `capacity()`,
  `live_count()`, `get_status()`, `gpu_supported()`, `gpu_implemented()`.
- It has a **working CPU backend**: 1,200 motes in packed arrays drawn with one
  MultiMesh. That's what everyone sees when no RenderingDevice is available, and
  it is the Compatibility and headless path.
- `gpu_field_compute.gd` owns the RenderingDevice, buffers, pipeline and
  `Texture2DRD` for the compute path, with the shader at
  `assets/vfx/shaders/compute/neon_storm.glsl`. `gpu_implemented()` is true when
  the renderer and a RenderingDevice allow it; `GpuField` stays on the CPU
  backend otherwise.
- `tests/gpu_fx/test_neon_storm.gd` pins the CPU fallback and the compute impulse
  semantics; the compute test `pending()`s when no RenderingDevice is available.
- `FrameStats` provides p50, p95 and average measurement.

**Contract for the GPU backend (VFX-15).**

1. Files to add:
   - `src/gpu_fx/gpu_field_compute.gd`, which owns the RenderingDevice, buffers,
     pipeline and Texture2DRD.
   - `assets/vfx/shaders/compute/neon_storm.glsl` (`#[compute]`, 64 threads per
     group, buffers for pos/vel/depth plus an impulse uniform array).
   - `tools/gpu_bench.tscn` and `tools/gpu_bench.gd`.
   - `tests/gpu_fx/test_gpu_field_compute.gd`.
2. `GpuField` picks GPU only when `gpu_supported()` (Forward+ or Mobile, a
   RenderingDevice, not headless) **and** the compute backend initialises.
   Otherwise it uses the CPU backend unchanged.
3. Impulse semantics match the CPU backend: radial push with
   `k = (1 - d²/r²) * strength * 420 * (0.5 + depth)`, damping `1 - 2.5*dt`, the
   same wrap and drift.
4. Up to 16 impulses are batched per frame into a uniform array.

**Build and verify on a cloud GPU (for example an NVIDIA T4, Linux).**

1. Confirm the GPU and Vulkan:
   - `nvidia-smi` shows the T4.
   - `vulkaninfo --summary` lists it with the NVIDIA driver.
2. Give Godot a display on the GPU. Vulkan presentation needs an X server driven by
   the NVIDIA driver; Xvfb can't present Vulkan.
   - `sudo nvidia-xconfig --use-display-device=None --virtual=1920x1080 --allow-empty-initial-configuration`
   - `sudo Xorg :0 &`
   - `export DISPLAY=:0`
   - Check: `vulkaninfo | grep deviceName` shows the T4.
3. Get the pinned engine: `tools/run_tests.sh` downloads Godot 4.8 into
   `.godot-bin/`, or set `$GODOT`.
4. Import and run the headless suite (CPU fallback parity, which must stay green):
   `tools/run_tests.sh`.
5. Check that the GPU path is taken:
   - Run `$GODOT --path . --rendering-method forward_plus res://tools/gpu_bench.tscn -- --count=50000 --seconds=20`.
   - It prints `get_status()` and must report `backend: GPU`, `gpu_implemented: true`
     and `capacity >= 50000`.
6. Measure performance. The bench writes `captures/gpu_bench.json` (FrameStats
   summary, plus `RenderingServer.get_frame_setup_time_cpu()` and the GPU frame time
   from `RenderingServer.viewport_get_measured_render_time_gpu`).
   - **Pass:** p95 frame time ≤ 16.7 ms at 1920x1080 with 50,000 motes and one
     impulse per frame.
   - Run the same bench with `--rendering-method gl_compatibility`. It must fall back
     to CPU with no errors.
7. Film it:
   - `$GODOT --path . --resolution 1920x1080 --write-movie captures/neon_storm.avi --fixed-fps 60 -- --autoplay --seed=7 --film`
   - Then compare a CPU capture taken with `--rendering-method gl_compatibility`.
8. Attach both captures and the JSON to the PR. CI stays headless; the compute test
   `pending()`s when no RenderingDevice is available.

## 11. Testing

- GUT 9.7.1, headless, with the same command locally and in CI on Ubuntu and
  Windows: `tools/run_tests.sh` or `tools\run_tests.bat`.
- `tests/<system>/` mirrors `src/<system>/`, and each test file is owned by the
  ticket that created it.
- Contract tests catch content mistakes before they reach the camera:
  - every VfxDef validates;
  - every VFX id in data or code exists;
  - every sound hook exists;
  - every sprite key is in the asset contract;
  - upgrade effects use known rule keys.
- `tests/sim/test_run_sim.gd` (with `tests/helpers/run_sim.gd`) plays whole sectors
  at fixed step with the Autopilot. It checks determinism, that sector 1 gets
  cleared, and that a full five-sector run is won with a weapon draft.

## 12. Roadmap

As of Dec 14, 2026 the slice is feature-complete for a first release: five
levels (§8), each with its own stage, mid-boss, end boss, backgrounds, HUD set
and music (levels 1 and 3-5 also stream a terrain track); the branching sector map with shop, elite salvage, boon and rest stops;
relics with tag synergies; typing segments; Pew Pressure and the Daily Run;
achievements, credits and accessibility options; and the Neon Storm field with
its CPU fallback (§10). The work left is wrap-up rather than new systems:

1. Balance passes across all five sectors (docs/BALANCE.md).
2. Desktop release builds (Windows and Linux) from the export presets and the
   tag-driven release workflow (docs/RELEASING.md). A browser build is being
   evaluated and is not promised yet.
3. Measuring the Neon Storm compute backend on a real GPU machine (VFX-15).

BACKLOG.md is the live list of tickets and their status.
