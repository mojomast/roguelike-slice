# First playable reconciliation

Reconciles the independent integration review (done against main `2d8c1cf`) with
the live state of the repository. Maintained as a durable artifact: update the
status column as work lands rather than rewriting the file.

- Reconciled against: main `2d8c1cfebe729a18d34b867cd7ccc415de3eca44` (Dec 13, 2026, after PR #405).
  The review was taken on the same commit, so every finding below was rechecked, not assumed.
- Latest finished CI on main: run for `09453f9` (PR #404), GUT 1622 passing on Ubuntu and Windows.
- Update 13:40 ET: main is now `cf9b582` (PR #406 ACHV/KILLFEED/PHASETRK/LOCKON/RUMBLE/CREDITS and
  #407 CAPTION/HEAT merged). The facts below were rechecked on `cf9b582`; none of the listed files changed.
- In flight: PR #408 (WIRE-RH), PR #409 (wiring effort 2, enemy and boss brains), b78m (per-level
  boss music) and b78 (WIRE-BHV, WIRE-PATGEN, WIRE-JOK plus standalone modules).
- Four wiring efforts own these areas until their PRs land: (1) run loop and `TOTAL_SECTORS = 5`,
  (2) enemy and boss AI, (3) player feel and combat, (4) menus and meta screens. Effort 2 opened PR #409 (`cursor/wire-enemy-brains-862d`): it wires
  Charge, Strafe, Flock, CurveDive, Regroup and SniperOrbit behaviours, PatternGenerators through
  PatternRunner, AttackScheduler through BossAttackClock and DifficultyDirector through
  DifficultyBridge (dynamic difficulty off by default). It merges cleanly onto `cf9b582`. Efforts 1, 3
  and 4 had no PR yet. Integration tickets below are test-only and must be
  re-verified on top of the combined wiring before they land.

Status vocabulary: ALREADY SATISFIED, COVERED BY ACTIVE WORK, COVERED BY QUEUED WORK,
PARTIALLY COVERED, NEW WORK REQUIRED, DEFERRED WITH REASON.

## Verified facts on main 2d8c1cf

| Check | Finding | Evidence |
|---|---|---|
| Sector count | `RunState.TOTAL_SECTORS := 3`. A normal run plays levels 1 to 3; Cel Shock and Hive Forge are not reached in a default run. | `src/core/run_state.gd` line 8 |
| Sim helper | `tests/helpers/run_sim.gd` still preloads only `data/stages/stage_1.tres` and calls `begin_sector(STAGE, ...)` for every sector. Multi-sector sims replay Neon Reef. | `tests/helpers/run_sim.gd` const STAGE, `play_sector()` |
| Signal order | `_begin_sector()` emits `EventBus.sector_started` before `_set_state(State.PLAYING)`. Current listeners (HUD, ParallaxBackdrop, MusicDirector) do not read controller state, so no live bug, but any new listener that checks `state == PLAYING` will see the previous state. | `src/core/run_controller.gd` `_begin_sector()` |
| Rank vs index | `world.begin_sector(..., run.sector_rank(), ...)` passes difficulty rank as `index`; GameWorld stores it as `sector_index`. Consumers: the rank formula (intended) and `TypingDirector._configure_stage_if_needed()`, which uses it as a progression key to re-arm typing segments. | `run_controller.gd`, `game_world.gd` line 184 and 276, `typing_director.gd` line 422 |
| Boss escape | `GameWorld._boss_escape()` (after `BOSS_TIME_LIMIT = 75.0` s) emits `boss_escaped` and calls `_finish(true, ...)`. The sector counts as won; on the final sector the run ends as a victory and `Profile.record_run(..., won = true)` runs. `boss_defeated` is not emitted, so defeat-only listeners (gore stats, heartbeat, HUD) are not triggered. | `game_world.gd` `_boss_escape()`, `run_controller.gd` `_on_sector_finished()`, `_end_run()` |
| Levels | level_1 Neon Reef (stage_1, boss Core Warden, mid Gatekeeper), level_2 Iron Lattice (stage_2, Dreadnought, mid Gatekeeper), level_3 Crimson Vein (stage_3, Heart of the Vein, mid Clot Colossus), level_4 Cel Shock (stage_4, Ink Tyrant, mid Windup Giant), level_5 Hive Forge (stage_5, Forge Core, mid Hive Guardian). Five distinct end bosses. | `data/levels/level_*.tres`, `data/stages/stage_*.tres` |
| Level tracks | Tracks exist for levels 1, 3, 4, 5. **Level 2 has no `track`.** | `data/levels/level_2.tres` |
| Boss backdrops | Levels 1, 3, 4, 5 set `boss_backgrounds`. Level 2 does not yet (WIRE-16 running). | same |
| HUD | Only level 1 sets `hud`. Levels 2 to 5 fall back. HUD-L2..L5 art is in progress. | same |
| Stage music | **Level 3 (Crimson Vein) uses `stage_hardsurface_pixel`**, the level 2 track. No blood/flesh stage cue exists in `data/music`. | `data/levels/level_3.tres` ext_resource 8_music |
| Boss music | No level sets `boss_music`; all fall back to shared `data/music/boss.tres`. Per-level boss cues are queued (b78m plus WIRE-MUSBOSS). | `music_director.gd` `boss_music()` |
| Typing default | `Settings.DEFAULT_TYPING_SEGMENTS := true`; `data/typing/segments/l1_time.tres` has `at_time = 8.0`, `duration = 12.0`. A first-time player is switched to typing 8 s into level 1. | `src/core/settings.gd` line 37 |
| ObjectDB leak | Still present: `WARNING: 94 ObjectDB instances were leaked at exit` and `ERROR: 8 resources still in use at exit` on both Ubuntu and Windows GUT jobs (main `09453f9`). Both lines print after the GUT totals, i.e. at test-runner shutdown. Origin (tests vs runtime) not yet isolated. | CI run for `09453f9`, "Run tests" step |
| Save schema | `Profile` has no schema version field. `RunSnapshot` has `SNAPSHOT_VERSION := 1` but is not referenced by the running game (standalone). | `src/core/profile.gd`, `src/core/run_snapshot.gd` |
| Run-building systems | Standalone (not referenced from the main scene or an autoload): ScrapEconomy, ShopInventory, RelicInventory, BoonOffer, EffectEngine, ConditionalEffect, DraftBalancer, SectorGraph, RunSnapshot, RunHistory, UnlockTracker. No joker module on main yet (JOK-1 and WIRE-JOK are queued in b78). | `docs/integration/module_inventory.json` |

## Update 13:51 ET (main `b328f07`, after PR #408 WIRE-RH)

Wiring PRs open (none merged yet):

| PR | Effort | Wires (static, vs main) | Mergeable on main |
|---|---|---|---|
| #409 `cursor/wire-enemy-brains-862d` | 2 enemy and boss AI | 11: AttackScheduler, PatternGenerators, DifficultyDirector, AccessibilityOptions, EnemyBehavior plus Charge, CurveDive, Flock, Regroup, SniperOrbit, Strafe | yes |
| #411 | 1 run loop, 5 sectors, endless | 11: SectorGraph, ScrapEconomy, ShopInventory, BoonOffer, RelicInventory, LootRoller, RarityRoller, UnlockDef, UnlockTracker, CheckpointPlanner, EndlessDirector | **no**: conflicts in `src/core/run_controller.gd` |
| #410 | 4 menus and meta | 11: LocalLeaderboard, SeedCode, DailySeed, RunSnapshot, InputRecording, RunTelemetry, AccessibilityOptions, StringTable, Bestiary, HintScheduler, MinimapModel | **no**: conflicts in `src/ui/end_screen.gd` |

Projected after all three: 32 more modules wired, about 32 of 263 left standalone (static).
Effort 3 (player feel and combat) has no PR yet.

New integration findings:

| ID | Kind | Finding | Action |
|---|---|---|---|
| R-09 | Merge conflict (demonstrated) | #411 and #410 no longer merge onto main after #408 (WIRE-RH) touched `run_controller.gd` and `end_screen.gd`. | Rebase both onto current main before landing. |
| R-10 | Double wiring | #410 wires RunHistory and RunStatsModel on the end screen, which #408 (WIRE-RH) already wired. AccessibilityOptions is wired by both #409 and #410. | Keep one wiring point each when resolving the rebase. |
| R-11 | Policy conflict (static) | In #411, a final sector that ends with `sector_finished(true)` (which today includes a boss escape) enters endless for human runs, and `meta.on_sector_cleared` runs before that, so a final-boss escape would record the campaign as cleared. That contradicts D-1. | REM-BOSSESC must end the run as a loss before endless or `on_sector_cleared` on a final escape. |
| R-12 | Coverage gap | #411's headless sim still clears five sectors of stage_1; `tests/helpers/run_sim.gd` is unchanged. | INT-01 covers the production five-level path. |

## Recommendation classification

### Section 4 audit

| Item | Status | Linked work / reason |
|---|---|---|
| 4A five-sector progression | PARTIALLY COVERED | TOTAL_SECTORS=5 owned by wiring effort 1. Five level resources exist and `LevelLibrary.for_sector` maps sectors 0..4 to levels 1..5. Sim helper still single-stage. New: INT-01 (production flow). Existing `run_sim.gd` kept as a regression helper. |
| 4B run lifecycle and reset | NEW WORK REQUIRED | No test restarts a run in-process. New: INT-02. |
| 4C effect composition | PARTIALLY COVERED | Route modifier patch is rebuilt per call and never written back (`rules_with_modifier`). EffectEngine and ConditionalEffect are standalone. New: INT-04. |
| 4D transition and signal ordering | NEW WORK REQUIRED | Order confirmed (see facts). No exactly-once test. New: INT-03, test-first; no ordering change until it is in place. |
| 4E progression vs difficulty | NEW WORK REQUIRED | Confirmed rank is passed as `sector_index`; TypingDirector keys on it. Folded into INT-03 (rank-modifying route case). A rename is remediation R-03, held for wiring effort 1. |
| 4F boss outcomes | NEW WORK REQUIRED + OWNER DECISION | Escape = sector win, final escape = run victory. New: INT-09 documents current behaviour. Policy decision D-1. |
| 4G save compatibility | PARTIALLY COVERED | `tests/core/test_profile.gd`, `test_run_snapshot.gd` exist. No profile version; snapshot not wired; sector-boundary checkpoint not supported in runtime. New: INT-06. Checkpoint continuation DEFERRED (not wired; menus/meta area). |

### Section 5 tickets

| Ticket | Status | Plan |
|---|---|---|
| INT-01 production campaign flow (Kimi) | NEW WORK REQUIRED | Brief B79-INT-01. Lands only after wiring effort 1 (TOTAL_SECTORS=5). |
| INT-02 restart isolation (Kimi) | NEW WORK REQUIRED | Brief B79-INT-02. |
| INT-03 transition ordering (DeepSeek) | NEW WORK REQUIRED | Brief B79-INT-03, includes 4E rank case. |
| INT-04 effect composition (Kimi) | NEW WORK REQUIRED | Brief B79-INT-04. |
| INT-05 economy integration (DeepSeek) | DEFERRED WITH REASON (un-defer when #411 lands) | ScrapEconomy and ShopInventory are not wired on main (wired by #411); unit tests exist (`tests/run/test_scrap_economy.gd`, `test_shop_inventory.gd`). Integration test written once the shop is reachable. |
| INT-06 profile compatibility (DeepSeek) | NEW WORK REQUIRED | Brief B79-INT-06 (fixtures, missing fields, malformed data). |
| INT-07 seed replay (Kimi) | PARTIALLY COVERED | `tests/sim/test_level_determinism.gd` covers per-level determinism. Campaign-level replay follows INT-01's harness. |
| INT-08 level presentation (DeepSeek) | NEW WORK REQUIRED | Brief B79-INT-08, with a shrinking known-gaps list (L2 track/HUD/boss backdrop, L3 borrowed stage music, missing boss_music). TST-31 (music data lint, running) covers data only. |
| INT-09 boss outcome integrity (Kimi) | NEW WORK REQUIRED | Brief B79-INT-09. Asserts current policy; flips with D-1. |
| INT-10 pause integrity (DeepSeek) | NEW WORK REQUIRED | Brief B79-INT-10. |
| INT-11 campaign balance sweep (Kimi) | PARTIALLY COVERED | SIM-1..SIM-5 exist (SIM-5 running) but all use `run_sim.gd` on stage_1. New multi-level sweep follows INT-01. |
| INT-12 module wiring inventory (DeepSeek) | COVERED BY ACTIVE WORK | Seeded by this reconciliation: `tools/integration/module_inventory.py`, `docs/integration/module_inventory.json` and `.md`. DOC-12 (`docs/MODULES.md`, running) is the human-facing companion. |

### Sections 6 to 13

| Section | Status | Notes |
|---|---|---|
| 6 architecture guardrails | PARTIALLY COVERED | Minimal autoloads already (EventBus, VFX only). Levels data-driven. New brief fields (owner, lifetime, reset trigger, persistence, integration point, acceptance) adopted for INT briefs onward. |
| 7 wiring inventory | COVERED BY ACTIVE WORK | See `module_inventory.md`. On `cf9b582`: 260 modules, 66 standalone, 194 statically reachable, 48 directly integration-tested, 0 graphically verified. Projected with PR #409 merged: 263 modules, 55 standalone, 208 reachable (11 modules move to WIRED). |
| 8 gameplay quality and archetypes | DEFERRED WITH REASON | Shop, relics, jokers and the effect engine are not reachable in play yet, so CHAIN REACTION, PRECISION ENGINE and SCRAP EMPIRE cannot be measured. Revisit after the wiring efforts and INT-11. |
| 9 art, audio, readability | PARTIALLY COVERED | Gaps listed in facts. HUD-L2..L5, WIRE-16 (L2 boss backdrop), b78m and WIRE-MUSBOSS in flight. Graphical checks need a human or a GPU run; headless tests are not evidence. |
| 10 typing and onboarding | NEW WORK REQUIRED + OWNER DECISION | Typing at 8 s in L1 by default confirmed. Decision D-2. |
| 11 performance and lifetime | PARTIALLY COVERED | Leak lines still present (facts). INT-02 measures object counts across restarts. Frame-time measurements need graphical hardware: DEFERRED. |
| 12 release readiness | PARTIALLY COVERED | Windows export plus short smoke run exists in CI. Extended release validation (cold launch, five-sector autoplay, both renderers, exit status) is new work after INT-01. README, ARCHITECTURE.md and GLOSSARY.md still describe a three-sector Neon Reef slice: docs refresh ticket after TOTAL_SECTORS=5 lands. |
| 13 scorecard | COVERED BY ACTIVE WORK | `docs/integration/first_playable_scorecard.md`. |

## Integration defects and risks found

| ID | Kind | Finding | Remediation | Hold |
|---|---|---|---|---|
| R-01 | Defect (content) | Crimson Vein plays Iron Lattice's stage music. | New blood/flesh stage cue plus a level_3 data change. | Not a cloud-agent area; art/music ticket. |
| R-02 | Defect (content) | Level 2 has no track, no boss backdrop and no HUD; levels 3 to 5 have no HUD; no level has boss_music. | WIRE-16 (running), HUD-L2..L5, b78m and WIRE-MUSBOSS (queued). | Covered by existing work. |
| R-03 | Latent defect | Difficulty rank is stored as `GameWorld.sector_index` and used by TypingDirector as a progression key. A rank-lowering route on a repeated stage would skip re-arming typing segments. | Pass the real sector index separately from rank. | HELD: touches run_controller.gd and game_world.gd (wiring effort 1). |
| R-04 | Policy gap | Boss escape counts as a sector win and a final escape counts as a run victory recorded in the profile. | REM-BOSSESC implements D-1. | HELD: game_world.gd and run_controller.gd. |
| R-05 | Risk | `sector_started` fires before `State.PLAYING`. | Add INT-03 first; only reorder if a listener needs it. | HELD: run_controller.gd. |
| R-06 | Risk | 94 ObjectDB instances and 8 resources leaked at GUT exit. | INT-02 object-count measurement, then a targeted fix. | None. |
| R-08 | Integration conflict (demonstrated) | b78's WIRE-BHV (mover.gd, move_def.gd) and WIRE-PATGEN (pattern_def.gd, pattern_runner.gd) wire the same behaviours and generators that PR #409 wires. On `cf9b582` + #409, `git apply --check` fails for both patches; WIRE-JOK still applies. Landing both would also wire the same modules twice. | If #409 lands, drop or rebuild WIRE-BHV and WIRE-PATGEN from b78; keep WIRE-JOK. | MI-100 batch decision. |
| R-07 | Gap | Profile has no schema version. | Add version plus migration after INT-06 fixtures exist. | HELD: profile.gd (menus/meta). |

## Owner decisions

- D-1 Boss escape policy (DECIDED by the owner, Dec 13, 2026, 1:41 PM ET): a boss escape clears the
  sector but grants no boss rewards (no boss drops, no kill-only achievements or progression). The
  final boss must be killed to win; a final-boss escape is a run loss. Implementation: REM-BOSSESC
  (Kimi, reviewed by a non-Kimi model), held until the run-loop wiring PR lands. INT-09 asserts this
  policy, with the final-escape check pending until REM-BOSSESC lands.
- D-2 Typing default (DECIDED by the owner, Dec 13, 2026, 1:41 PM ET): typing stays on by default and
  all typing work is kept; the first level 1 typing segment moves from 8 s to about 60 s. Note: stage_1
  is 46 s of timeline with the mid-boss at 23 s, and the level 1 mid-boss typing phase triggers when
  the mid-boss spawns, so moving `l1_time` alone does not delay the first typing to 60 s and breaks
  the existing "first TIME segment clears before the mid-boss" test. Implementation is pending a
  scoping choice (see the integration log).
