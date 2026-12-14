# AGENTS.md: working on Shotty Pew Pew 2

Guidance for every AI worker (and human) touching this repo. Before you start:

- Read ARCHITECTURE.md for the design.
- Read docs/VFX_RESEARCH.md for anything visual.
- Read docs/ASSET_CONTRACT.md for anything art-related.
- Read BACKLOG.md for the ticket you own.

## Quick start

| Task | Windows | Linux / macOS |
|---|---|---|
| Play | double-click `play.bat` | `godot --path .` |
| Film (1080p, no debug text) | `film.bat` (add `-Autoplay -Seed 7` for bot B-roll) | `godot --path . --resolution 1920x1080 -- --film` |
| Record a locked-60fps video | `film.bat -Autoplay -Seed 7 -Movie captures\run.avi` | `godot --path . --resolution 1920x1080 --write-movie captures/run.avi --fixed-fps 60 -- --autoplay --seed=7 --film` |
| Film a specific level | `film.bat -Autoplay -Level level_1` | `godot --path . -- --autoplay --level=level_1` |
| Audition an art style | `film.bat -Autoplay -Skin <style>` | `godot --path . -- --skin=<style>` |
| Fallback renderer check | `film.bat -Compat` | `godot --path . --rendering-method gl_compatibility` |
| Open editor | `edit.bat` | `godot --path . --editor` |
| Run all tests | `tools\run_tests.bat` | `tools/run_tests.sh` |
| Run one test file | `tools\run_tests.bat -gselect=test_run_sim.gd` | `tools/run_tests.sh -gselect=test_run_sim.gd` |

- **Engine.** Godot 4.8-stable, pinned in `tools/godot_version.txt`. The scripts
  look for Godot in this order: `$GODOT`, then `.godot-bin/`, then `godot` on PATH.
  Failing all of those, they download the portable build into `.godot-bin/`
  (gitignored).
- **Game flags** go after `--`:
  - `--seed=N`
  - `--autoplay` (the bot flies, buys power-ups, drafts and restarts)
  - `--film` (hide debug text)
  - `--skin=<style>` (a folder in `assets/skins/` or `assets/auditions/`)
  - `--level=<id>` (start at a level from `data/levels/`, for example `level_1`)
  - `--skip-intro` (skip the boot cinematic; `--autoplay` and headless runs skip it too)
  - `--pressure=N` (start at Pew Pressure N and unlock the whole ladder; docs/META.md)
  - `--daily` (play today's Daily Run seed and gift)
- **Keys.**

  | Action | Keys |
  |---|---|
  | Move | arrows or WASD |
  | Fire (auto-fire is on) | Z, J or Space |
  | Buy the highlighted power-up | X, K or Shift |
  | Dash | C |
  | Bomb | V |
  | Parry | Q |
  | Charge shot (hold) | F |
  | Swap guns | Tab (pad L3) |
  | Lock-on (hold, release to fire) | E |
  | Pick a draft card | 1, 2 or 3 |
  | Pause | Esc or P |
  | Retry the seed | R |
  | New run | Enter |
  | Next / previous art style | F3 / F4 |
  | CRT pass | F6 |
  | Film mode | F2 |
  | Fullscreen | F11 |
  | Title: stage select | S |
  | Stage select: briefing / recon / boss | Q / E |
| Title: Pew Pressure down / up | Left / Right |
  | Title: cycle difficulty | [ / ] |
  | Title: toggle Daily Run | D |
  | Title: Fusion Codex | C (Esc closes) |
  | Title: cycle starting loadout | L |
| Title: cycle loadout | L |

  A gamepad works too: left stick or d-pad moves, A fires, B or RB buys the
  power-up, LB dashes, X bombs, right-stick click parries,
  the left trigger charges, the right trigger locks on, Start confirms, Y retries and Back pauses.
  Bindings are registered in code in `src/core/input_setup.gd`.
- **Import pass.** After pulling new assets, or if class names are "not found", run
  `godot --headless --path . --import`.

## Worker rules

These are mandatory.

1. **The planner writes the spec and high-level design, not line-by-line detail.**
2. **Every ticket has a contract before any code:** the files it owns, what done
   looks like, and the named tests that check it. No contract, no code.
3. **Agents hand work off through files** (the ticket, BACKLOG.md, a progress
   note), **not chat history.** Write progress notes in `docs/progress/<ticket-id>.md`
   covering what's done, what's left, what failed and why.
4. **Each worker owns one subsystem scene.** Split big scenes with *Save Branch As
   Scene*, and connect systems with signals (`EventBus`), never hard node paths into
   another system's scene.
5. **Never hand-edit `.tscn` or `.tres` merge conflicts.** Keep one side, then redo
   the other change in the editor (or regenerate it), and re-run tests.
6. **Commit `.uid` files**, and move or delete them together with their `.gd` files.
   Use the editor's FileSystem dock or `git mv` both files.
7. **Code is never reviewed by the agent or model that wrote it.**
8. **A done message is not proof. The contract tests are.** A ticket is done when its
   named tests exist, pass under `tools/run_tests.*`, and CI is green.
9. **A ticket moves up a model tier after two failed tries,** or when it turns out to
   span systems or scene owners.

Also:

- **One concern per change.** One ticket per branch/PR. Don't fold in drive-by
  refactors of another system.
- **Never edit tests you did not write.** If an existing test blocks you, stop and
  write a progress note. A ticket may change a test only when its contract names it.
- **No new addons without a reason** written in the PR description and ARCHITECTURE.md.
  GUT is the only addon.
- **No secrets, hosts, IPs, tokens or private URLs in the repo.** Public download URLs
  (Godot releases) are fine. Credentials go in CI secrets or the environment, never
  in files.
- **Never touch `assets/auditions/` or `assets/level<N>/`.** Art workers render
  there on their own branches. Code reads art only through `SkinLibrary` and the
  art sets in `data/art/`, and never hard-codes a PNG path.
- Stay inside the files your ticket owns. If you need a change elsewhere, write a
  progress note proposing a new ticket.

## Model routing

Every ticket in BACKLOG.md carries one routing tag. Current as of Dec 14, 2026:

| Tag | Use for | Limit |
|---|---|---|
| **SWE-2.1** | Art tickets (Blender build scripts, renders, contact sheets) while Gemini Neon is out of quota; also wiring retries. | 2 at once |
| **Gemini Neon** | Art only, when its quota allows. | 3 at once |
| **DeepSeek Flash** | Code: features, wiring, fixes, tests and docs. | shared cap |
| **Kimi 3.1 Pro** | Balance, autopilot and sim tuning, hard refactors, and tickets that failed twice on DeepSeek. | 4 at once |
| **Claude Sonnet 5.5** | Sparing use, only for tickets that need a stronger model. | 2 at once |

Rule 9: a first failure retries once on the same model; a second DeepSeek
failure moves the ticket to Kimi. Reviews (rule 7) always go to a different
model than the author, and Kimi and SWE-2.1 never review each other. Workers run
their targeted tests plus the tests in the folders they touch; GitHub CI on
Ubuntu and Windows runs the full suite.

## Folder ownership

One system per folder, each with its own tests in `tests/<folder>/`. A ticket names
the exact files it owns.

| Folder | System | Scene |
|---|---|---|
| `src/core/` | EventBus, GameWorld (fixed-step orchestrator), RunController, RunState, SeededRng, ScoreKeeper, CliArgs, InputSetup | `main.tscn` |
| `src/combat/` | CombatSpace (PhysicsServer2D hit queries) | none |
| `src/components/` | Entity, Health, Hitbox, Mover, Emitter, DropTable, PowerUpReceiver, WorldContext | none |
| `src/bullets/` | BulletField (MultiMesh per type), BulletDef, PatternDef, PatternRunner | none |
| `src/weapons/` | WeaponDef, WeaponSystem, MissileSwarm, PowerBar | none |
| `src/player/` | PlayerController, OptionTrail, ShieldView, HumanIntent, Autopilot | `player.tscn` |
| `src/enemies/` | EnemyDef, EnemyFactory | none |
| `src/boss/` | BossDef, BossPhaseDef, BossFactory, BossBrain | none |
| `src/stage/` | StageDef, WaveDef, StageDirector, ParallaxBackdrop | none |
| `src/pickups/` | PickupField (capsules) | none |
| `src/upgrades/` | UpgradeDef, RuleSet, UpgradeRegistry | none |
| `src/ui/` | HUD, draft picker, title, end screen, theme | one `.tscn` each |
| `src/vfx/` | VFX autoload, pools, blocks, defs, profiles, glow, post stack, camera, hit-stop, event binder | none (built in code) |
| `src/audio/` | AudioDirector, SfxSynth | `audio.tscn` |
| `src/levels/` | LevelDef, LevelPalette, BackgroundLayerDef, LevelLibrary | none |
| `src/typing/` | Typing mode: TypingEngine, TypingDirector, TypingCarrier, difficulty/word-bank/segment/reward defs, glyph shots, boss phase rules, approaches, lock-on view | none |
| `src/skins/` | Art sets (SkinDef, ArtKeyMap), SkinLibrary, SkinManager, SkinnedSprite, placeholders | none |
| `src/gpu_fx/` | Neon Storm field (cloud-GPU feature boundary), FrameStats | none |
| `data/<kind>/` | Content `.tres` (levels, art sets, palettes, tints...), owned per file by the ticket that adds it | none |
| `assets/vfx/` | Shaders (`shaders/lib/` include set), materials, textures | none |
| `assets/skins/` | Adopted art styles (per docs/ASSET_CONTRACT.md) | none |
| `assets/level<N>/` | **Art workers only.** Level art sets, read through `data/art/*.tres` | none |
| `assets/auditions/` | **Art workers only. Do not touch.** | none |
| `tests/<system>/` | Tests. Each test file is owned by the ticket that created it. | none |
| `tests/typing/` | Typing-mode tests: engine, word banks, segments, rewards, sims, Type Pew | none |
| `tests/gpu_fx/` | Neon Storm tests: CPU fallback and compute impulse semantics | none |

These are shared contracts:

- `src/core/event_bus.gd`
- `src/core/main.tscn`
- `src/core/game_world.gd`
- `src/components/world_context.gd`
- `src/upgrades/rule_set.gd` (`DEFAULTS`)
- `src/levels/level_def.gd` and `src/skins/skin_def.gd` (the level and art-set formats)

Changing one of them (a new signal, node or rule key) needs a ticket that names it,
plus an ARCHITECTURE.md update. New VFX blocks need no shared edit: `VfxBlocks`
discovers `src/vfx/blocks/<name>_block.gd` by filename.

There are two autoloads, `EventBus` (signals only) and `VFX` (`src/vfx/vfx_bus.gd`).
Don't add a third without an architecture ticket.

### Art folder conventions

- **Per-level art sets.** `assets/level1/` through `assets/level5/` are
  self-contained art sets (enemies, bosses, backgrounds, track art, UI, FX). Each
  level's `SkinDef` in `data/art/` searches its own folder recursively first, then
  any audition fallback; code reads art through `data/art/*.tres` and never through
  a hard-coded PNG path.
- **Boss backdrops.** Where a level has them, boss background layers live in
  `assets/level<N>/boss_bg/` as `far`, `mid` and `near` images (levels 3-5 today),
  loaded like any other art key.
- **VFX strips.** Animated effects are horizontal sheets named
  `<key>_strip<N>.png`, optionally with `<key>_strip<N>_n.png` normal maps (see
  `src/skins/skin_def.gd`). One strip is one skinned sprite; the frame count comes
  from the file name or `ArtKeyMap.frame_counts` (with `loop_frames` for multi-pose
  strips), so do not rename strips to change an animation length.

## Code conventions

- **Static types.** Use GDScript with static types everywhere (`var x: int`,
  `-> void`), and `class_name` for anything another file uses. Warnings are errors.
  A value inferred from a Variant (`var a := dict["k"]`) fails to load, so type it
  explicitly.
- **Composition over inheritance.** An enemy is an `Entity` plus components built
  from an `EnemyDef`. New behaviour is a new component or a new data field, not a
  subclass.
- **Data first.** Numbers, patterns, waves, effects and upgrades live in `.tres`
  under `data/`. Code names things by id (`VFX.play(&"explode_medium", pos)`) and
  never hard-codes asset paths.
- **Systems talk through EventBus signals only.** Components see the world only
  through the `WorldContext` passed to `tick(dt, world)`. Signals use past tense for
  facts (`enemy_destroyed`) and `_requested`/`_chosen` for intents. Document the
  direction in `event_bus.gd`.
- **Determinism.** Gameplay advances only in `GameWorld.step(dt)` at a fixed 1/60 s.
  All gameplay randomness comes from `SeededRng` with a unique salt; never call
  `randi()` or `randf()` in game logic. Cosmetic code (VFX, camera, Neon Storm) may
  use its own RNG but must never feed back into gameplay.
- **No per-frame allocation in hot paths.** Bullets, VFX and particles are pooled.
  Don't `instantiate()` or `queue_free()` per shot.
- Comments explain constraints and intent, not what the next line does.
- Indent with tabs (Godot default), keep files under ~300 lines, and use
  `snake_case` files and `PascalCase` classes. Colours come from `Palette`.

### Adding content (usually no code)

ARCHITECTURE.md §9 "Extending the game" has the full recipes for a weapon, an enemy,
a stage, an upgrade, an effect and a skin. The upgrade recipe is the short one:

1. Create `data/upgrades/<id>.tres` (`script = upgrade_def.gd`) with a unique `id`,
   a name, a description, a rarity, a colour, a glyph and tags (`weapon` or
   `power`), plus `effects` using keys from `RuleSet.DEFAULTS`.
2. Run the tests. `tests/upgrades/test_upgrade_registry.gd` validates every shipped
   upgrade.
3. A new rule key means a ticket that owns `rule_set.gd` and the system that reads
   the key.

### Tests

- **Where they go.** GUT tests go in `tests/<system>/test_<topic>.gd` and extend
  `GutTest`. Name tests after the behaviour
  (`test_rail_pierces_every_enemy_on_the_line`).
- **Whole-run checks.** Use `tests/helpers/run_sim.gd` to drive whole sectors with
  the Autopilot at fixed step. Use `tests/vfx/vfx_test_util.gd` for VFX fixtures.
- **Contract tests.** These guard content, so a bad `.tres` fails CI before it
  fails on camera:
  - every VfxDef validates, and every VFX id named in data or code exists;
  - every sound hook exists;
  - every sprite key is in the asset contract.
- **Environment.** Tests must pass headless and must not need a GPU, audio device or
  network.

## Git

- **Branches and PRs.** Use one branch per ticket, named
  `<agent-prefix>/<ticket-id>-<slug>`. PRs go against `main`.
- **Commits.** Write imperative messages ("Add carrier enemy spawner component").
  Keep commits small and logical.
- **What to commit.**
  - Don't commit `.godot/`, `.godot-bin/`, `captures/` or `test_results/`.
  - Do commit `.uid` and `*.import` files.
