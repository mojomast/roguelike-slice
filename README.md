<div align="center">

# Shotty Pew Pew 2

**A Gradius-style shoot 'em up where your power bar is a deck and every gun you pick up fuses into the one you're holding.**

[![tests](https://github.com/mojomast/roguelike-slice/actions/workflows/tests.yml/badge.svg)](https://github.com/mojomast/roguelike-slice/actions/workflows/tests.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![Godot 4.8](https://img.shields.io/badge/Godot-4.8--stable-478cbf?logo=godotengine&logoColor=white)](https://godotengine.org/)
[![Built by AI agents](https://img.shields.io/badge/built%20by-AI%20agents-ff4fd8)](https://github.com/mojomast/gamedevrizz)

<img src="docs/media/hero.gif" alt="Level 1, Neon Reef: the ship trades fire with the Core Warden boss" width="720">

*Level 1, Neon Reef: the Core Warden fight, recorded from a seeded autopilot run.*

</div>

Shotty Pew Pew 2 is a horizontal shmup roguelite built in Godot 4.8. You fly
five sectors, each in its own art style. Between them you draft rule-bending
cards that rewrite the classic Gradius power bar, spend scrap in shops, collect
relics whose tags stack into synergies, and pick your route across a branching
sector map. Stack the right weapons and they ignite named fusions like
THUNDERCLAP, PRISM CANNON or the extremely unbalanced OMEGA SHOTTY.

> The GitHub repository is still named `roguelike-slice` from its first days
> as a vertical slice. The game was also called "Capsule Drive" early on.

## Contents

- [Features](#features)
- [Screenshots](#screenshots)
- [How a run works](#how-a-run-works)
- [Controls](#controls)
- [Accessibility](#accessibility)
- [Play or download](#play-or-download)
- [Build from source](#build-from-source)
- [Run the tests](#run-the-tests)
- [Architecture](#architecture)
- [How it was built](#how-it-was-built)
- [Documentation](#documentation)
- [Credits and license](#credits-and-license)

## Features

- **The power bar is your deck.** Capsules walk the cursor along SPEED /
  MISSILE / DOUBLE / LASER / OPTION / ?, as in Gradius. Between sectors you draft
  rule-benders that change the bar itself: LASER can become a piercing rail gun,
  DOUBLE can become chain lightning, the cursor can jump two boxes or stay put
  after a buy, and Options can orbit and eat bullets.
- **The Fusion Core.** Weapons you power past aren't thrown away. They melt into
  your current gun, so a laser that absorbed a Double sprays shrapnel on every
  hit. There are 30 named fusion recipes built from 7 essences, and elites drop
  Essence Orbs that add new ones mid-run. The full recipe book is in
  [docs/FUSION.md](docs/FUSION.md).
- **Five sectors, five art styles.** Neon Reef (neon synthwave), Iron Lattice
  (hard-surface pixel), Crimson Vein (blood and flesh), Cel Shock (toon cel) and
  Hive Forge (biomech). Each has its own stage, parallax backgrounds, HUD
  art and layout, mid-boss, end boss, stage music and boss music, and levels 1 and 3-5
  also stream a full-length scrolling terrain track.
- **Combat tools.** On top of fire, dash and bombs, you can parry (a timing
  window that eats a bullet, and reflects some kinds back as your own shot),
  hold a charge shot for a volley, and hold lock-on to mark enemies in a reticle
  and fire one shot per lock on release. A heat gauge takes those extra shots
  and locks your main gun while it cools. Bombs and parries clear enemy bullets
  with a cancel burst.
- **Loadouts and smarter drafts.** Pick a starting loadout on the title:
  Standard, Vanguard (rail shot, one option, Pulse Drive) or Salvo (missiles,
  two options), or none for the classic start. Shop, draft and boon offers skip
  cards you just saw and, once your build has a direction, cards that don't fit
  its tags. A new best run saves your flight path, and the next run shows it as
  a ghost.
- **Smarter bosses and waves.** Bosses telegraph their volleys and beams. Some
  cycle weak points open (6 s) and sealed, and the core stays armoured until
  those parts are destroyed. Squads fly in column and V formations, spawns are
  moved off the ship and the space it's flying into, and a pacing curve can
  bring a squad in up to 1.25 s early (or add a small wing of two light enemies)
  when a hot stretch would otherwise sit empty.
- **Arcade run structure.** Losing your last life opens a 10-second continue
  offer (up to 3 per run) that restores 3 lives and replays the sector. Using
  one marks the run unranked on the local board. Score extends grant extra
  lives at 10,000 points and then every 30,000 (up to 4). Once per run, a clean
  sector or one where you collected 10 medals unlocks a 15-second bonus medal
  rush. Each sector also draws two seeded side objectives, such as "Down 25
  hostiles" or "Boss down in 90s", that pay score.
- **Run building.** A branching sector map with shop, elite salvage, boon and
  rest stops; a scrap economy with rerolls; relics with tag synergies; sector
  modifiers; and over 100 upgrade cards.
- **Typing segments.** Parts of every level and boss fight turn into a typing
  game: the ship docks, glyph shots drift in, and you type words to destroy
  them. "Type Pew" mode plays a whole level that way.
- **Reasons to run again.** The Fusion Codex records every recipe you find, Pew
  Pressure is an 8-step ladder of opt-in difficulty conditions, the Daily Run
  gives everyone the same seed, and the game keeps local high scores, a
  bestiary, 12 achievements and shareable seed codes.
- **Neon Storm.** A field of energy motes streams past the ship and blows
  outward on every explosion. It runs on a CPU MultiMesh backend everywhere,
  with a GPU compute backend on the Forward+ renderer.
- **Feel and juice.** Glow, beams, shockwaves, hit-stop, screen shake, bullet
  cancels, grazing, a kill feed, dissolving enemies, an optional gore layer,
  gamepad rumble, music that ducks under boss stingers, and an original
  chiptune soundtrack.
- **A bot that plays.** `--autoplay` flies whole runs on a fixed seed, which
  the tests use for full-run checks and which is handy for filming.

## Screenshots

| | |
|---|---|
| ![Title screen](docs/media/title.jpg) | ![Level 1, Neon Reef](docs/media/l1_neon_reef.jpg) |
| **Title screen** with Pew Pressure and run options | **Neon Reef** (level 1, neon synthwave) |
| ![Level 2, Iron Lattice](docs/media/l2_iron_lattice.jpg) | ![Level 3, Crimson Vein](docs/media/l3_crimson_vein.jpg) |
| **Iron Lattice** (level 2, hard-surface pixel) | **Crimson Vein** (level 3, blood and flesh) |
| ![Level 4, Cel Shock](docs/media/l4_cel_shock.jpg) | ![Level 5, Hive Forge](docs/media/l5_hive_forge.jpg) |
| **Cel Shock** (level 4, toon cel) | **Hive Forge** (level 5, biomech) |
| ![Drafting a rule-bender](docs/media/draft.jpg) | ![Choosing the next route](docs/media/route.jpg) |
| **Draft a rule-bender** after each sector | **Choose the next route** on the sector map |
| ![The shop](docs/media/shop.jpg) | ![A typing segment](docs/media/typing.jpg) |
| **Shop**: spend scrap, reroll the stock | **Typing segment** in Crimson Vein |
| ![The Core Warden](docs/media/l1_core_warden.jpg) | ![Run results](docs/media/results.jpg) |
| **Core Warden**, the level 1 boss | **Results** at the end of a run |

Screenshots were captured on Dec 13, 2026 from seeded runs on main. Art on
later levels has been tuned since, so the current build can look a little
different.

## How a run works

1. **Pick your options on the title screen.** Choose a starting loadout, a Pew
   Pressure level, the Daily Run, or Type Pew mode, then start.
2. **Fly a sector.** Waves scroll in from the right over the level's backdrop.
   Shoot wrecks for capsules and scrap, graze bullets to build power, and spend
   capsules on the power bar. Losing a life costs your power-ups, as in Gradius,
   but wrecks drop salvage capsules so you can come back. Score extends add
   lives, and the HUD flashes EXTEND when you earn one. Lose your last life and
   you get a 10-second continue offer: Enter accepts, Esc or the countdown
   declines.
3. **Beat the mid-boss and the end boss.** Each level has both:

   | Level | Name | Art style | Mid-boss | End boss |
   |---|---|---|---|---|
   | 1 | Neon Reef | neon synthwave | Gatekeeper | Core Warden |
   | 2 | Iron Lattice | hard-surface pixel | Gatekeeper | Dreadnought |
   | 3 | Crimson Vein | blood and flesh | Clot Colossus | Heart of the Vein |
   | 4 | Cel Shock | toon cel | Windup Giant | Ink Tyrant |
   | 5 | Hive Forge | biomech | Hive Guardian | Forge Core |

4. **Watch the clock on bosses.** Like Big Core, an end boss warps out if it
   survives 75 seconds. The sector still counts as cleared, but you get no boss
   loot. If the final boss escapes, the run is lost; a boss escape never offers
   a continue.
5. **Type when the game asks.** Typing segments trigger at set times and during
   boss fights. Settings can turn them off or change their difficulty.
6. **Build between sectors.** If the sector qualifies, you first get the
   one-time bonus medal rush (Enter cashes out). Then draft one of three cards (the first draft always
   offers a weapon-rewiring card), then pick a branch on the sector map. A stop
   can be a shop, elite salvage (bonus scrap, then a shop), a boon offer, or a
   rest stop that gives you an extra ship. Relics fill a limited set of
   slots, and matching tags unlock synergy bonuses.
7. **Win, then keep going.** Clearing the fifth sector wins the run. A human
   run then continues into endless waves until the ship is lost. The results
   screen shows your stats, the side objectives you claimed, any achievements
   you earned, and whether the run was unranked because you continued.

## Controls

Bindings are registered in code in [`src/core/input_setup.gd`](src/core/input_setup.gd).

| Action | Keyboard | Gamepad |
|---|---|---|
| Move | Arrow keys or WASD | Left stick or d-pad |
| Fire (auto-fire is on by default) | Z, J or Space | A |
| Buy the highlighted power-up | X, K or Shift | B or RB |
| Dash | C | LB |
| Bomb | V | X |
| Parry | Q | Right-stick click |
| Charge shot (hold, release to fire) | F | Left trigger |
| Lock-on (hold to mark, release to fire) | E | Right trigger |
| Pick a draft card | 1, 2 or 3 | |
| Confirm or start a new run | Enter | Start |
| Retry the same seed | R | Y |
| Accept a continue / cash out the bonus rush | Enter | Start |
| Decline a continue | Esc or P | Back |
| Pause and settings | Esc or P | Back |
| Title: stage select | S | LB |
| Title: cycle difficulty | [ or ] | |
| Fullscreen | F11 | |
| Film mode (hide debug text) | F2 | |
| Next / previous art style | F3 / F4 | |
| CRT scanlines | F6 | |

On the title screen, Left and Right change the Pew Pressure level, [ and ]
cycle the difficulty (Story, Easy, Normal, Hard), D toggles the Daily Run,
T toggles Type Pew mode, L cycles the starting loadout and C opens the Fusion
Codex. S, LB or the STAGES button opens the stage select. Regions 1-4 start
a run there and then play the rest of those four in order, wrapping around,
with region 5 last. Region 5 is shown locked. On the select screen, Q and E
or the shoulder buttons switch the Briefing, Recon and Boss pages. The
difficulty chosen on the title (or with [ and ] on the select screen) is the
difficulty of that run.
A run that starts after region 1 is ranked only when it clears all five
sectors; region 1 keeps the usual board rule. Normal is the standard game.
Story and Easy are casual runs: they are
marked on the results screen and left off the ranked and daily boards. The
same difficulty control is in the pause menu's Settings, and it applies the
next time a run starts.

## Accessibility

**ACCESS** on the title screen has:

- **Colour assist** for protanopia, deuteranopia or tritanopia
- **High-contrast bullets**
- **Game speed** from 50% to 100%
- **Fire toggles** instead of holding
- **Reduce flashes**, which cuts screen flashes entirely
- **Large HUD** and tutorial hints
- **Captions** for boss, hit, pickup, bomb and sector-clear cues (off by default)

The pause menu's **Settings** has the run **Difficulty** (Story, Easy, Normal,
Hard), master, SFX and music volume, a screen shake slider, **Reduced motion**
(no flashes, zoom or chroma), gore intensity (off to high), CRT scanlines,
auto-fire, and typing difficulty, speed, text size and an on/off switch for
typing segments. Difficulty is saved in the settings file. Normal leaves the
game as it ships. Story and Easy slow enemy shots and fire, soften hits and
add a little scrap; Story also starts with extra lives and one extra continue.
Hard is a modest step up and stacks with Pew Pressure.

A photosensitivity flash limiter is always on. It caps how many full-screen
flashes can land in any rolling window and how sharply brightness can jump
between them.

## Play or download

Builds will be published on the
[GitHub Releases page](https://github.com/mojomast/roguelike-slice/releases).
[docs/RELEASING.md](docs/RELEASING.md) covers how releases are made. A browser
build is being looked at but isn't promised yet.

Until then, run it from source. On Windows that takes one click.

## Build from source

You need [Godot 4.8-stable](https://godotengine.org/download) (the version is
pinned in `tools/godot_version.txt`) and Git.

```sh
git clone https://github.com/mojomast/roguelike-slice.git
cd roguelike-slice
```

**Windows:** double-click **`play.bat`**. On first run it downloads a portable
Godot 4.8 (about 70 MB) into `.godot-bin/` and launches the game. If Godot 4.8
is already on your PATH or in `%GODOT%`, it uses that.

- `edit.bat` opens the project in the Godot editor (F5 runs it).
- `film.bat` opens at 1920x1080 in film mode for screen capture. Add
  `-Autoplay -Seed 7` for a repeatable bot run, `-Movie captures\run.avi` to
  record a locked-60 fps video, `-Level level_3` to start on a level, or
  `-Compat` for the OpenGL fallback renderer.

**Linux and macOS:**

```sh
godot --headless --path . --import    # first time, or after pulling new assets
godot --path .                        # play
godot --path . -- --autoplay --seed=7 # watch the bot play
```

Game options go after `--`:

| Option | Effect |
|---|---|
| `--seed=N` | Fixed run seed |
| `--autoplay` | The bot plays (it stops after the fifth-sector win unless you add `--endless`) |
| `--level=level_N` | Start at a level from `data/levels/` |
| `--daily` | Today's Daily Run |
| `--typepew` | Type Pew mode |
| `--pressure=N` | Start at Pew Pressure N |
| `--film` | Hide debug text |
| `--skin=<style>` | Audition an art style from `assets/skins/` or `assets/auditions/` |
| `--skip-intro` | Skip the boot cinematic |

The export presets in `export_presets.cfg` are used for release builds; see
[docs/RELEASING.md](docs/RELEASING.md).

## Run the tests

The game logic is covered by [GUT](https://github.com/bitwes/Gut) tests that
run headless at a fixed step, with no GPU, audio device or network.

```sh
tools/run_tests.sh                          # whole suite (Windows: tools\run_tests.bat)
tools/run_tests.sh -gselect=test_run_sim.gd # one file
```

GitHub Actions runs the full suite on Ubuntu and Windows for every pull
request (`.github/workflows/tests.yml`). The tests include content contracts
(every sprite key is in the asset contract, every VFX id and sound hook exists,
every upgrade uses known rule keys) and seeded autopilot runs that must clear
whole sectors.

The art pipeline has its own Python `unittest` checks for sizes,
transparency and layout. CI doesn't run them:

```sh
LEVEL1_SKIP_RENDER=1 python3 -m unittest discover -s tests/assets -t . -p 'test_*.py'
```

`LEVEL1_SKIP_RENDER=1` checks the committed images. Without it the
determinism checks re-render the art, which needs Blender 4.5.
[docs/TESTING.md](docs/TESTING.md) has the conventions and helpers.

## Architecture

Everything is data first. Levels, stages, enemies, bosses, bullet patterns,
weapons, upgrades, fusion recipes, music cues and VFX are `.tres` resources
under `data/`, so most new content is a new file rather than new code. Systems
talk through one signal hub (`EventBus`), the simulation runs at a fixed step,
and all randomness comes from seeded RNGs, so a seed plus the inputs replays
exactly.

| Folder | What lives there |
|---|---|
| `src/core/` | `EventBus`, `GameWorld` (the fixed-step orchestrator), `RunController` (the run state machine), `RunState`, seeded RNG, scoring, settings, accessibility options, profile and meta progress |
| `src/run/` | Between-sector meta: sector graph, scrap economy and shop, relics glue, events, endless mode, achievements |
| `src/stage/` | Stage director (waves, warnings, bosses) and the streamed level track |
| `src/levels/` | `LevelDef`: stage, art set, palette, VFX tint, backgrounds and music for each level |
| `src/player/` | Player controller, human input, the autopilot, options and shield |
| `src/weapons/` | Weapon system (shot, beam, rail, chain, missile), the power bar and the Fusion Core |
| `src/bullets/` | MultiMesh bullet fields with pooled struct-of-arrays storage, and pattern runners |
| `src/combat/` | Hit queries in a private physics space, combat feel, combos, grazing, bombs, status effects, rumble |
| `src/enemies/`, `src/boss/` | Enemies composed from data and behaviours; multi-phase bosses with attack scheduling |
| `src/pickups/`, `src/upgrades/` | Capsules, medals and Essence Orbs; upgrade cards, rule sets, relics and boons |
| `src/typing/` | The typing engine, directors and lock-on view |
| `src/vfx/`, `src/gpu_fx/` | The pooled VFX library, post stack and flash limiter; the Neon Storm field |
| `src/skins/` | Art sets and the key map from art names to game sprite keys |
| `src/audio/` | SFX director with ducking, and the data-driven music director |
| `src/ui/` | HUD, kill feed, draft picker, sector map, shop panel, pause menu, title, results and meta screens |

[ARCHITECTURE.md](ARCHITECTURE.md) is the design source of truth: frame and data
flow, composition, data formats, the VFX library, renderer profiles, levels and
skins, and the Neon Storm plan.
[docs/MODULES.md](docs/MODULES.md) lists the standalone modules and where each
is wired.

## How it was built

Shotty Pew Pew 2 was designed by Kyle Durepos and built by a team of AI coding
agents in under three days. The first commit landed on Dec 11, 2026. A
coordinating agent turned the design into small tickets with file-ownership
contracts and named tests. Parallel worker agents then wrote the code, rendered
the art from Blender build scripts and composed the music as code, and every
change landed through a pull request gated by CI on two operating systems.

The whole workflow, from brainstorming the idea and planning the build to
running worker swarms and the lessons learned, is written up in
**[gamedevrizz](https://github.com/mojomast/gamedevrizz)**, with this game as
the worked example. [AGENTS.md](AGENTS.md) holds the rules every worker follows
in this repo, and [BACKLOG.md](BACKLOG.md) holds the tickets.

**By the numbers** (from git and GitHub on Dec 14, 2026):

| | |
|---|---|
| Commits | 1,038 |
| Merged pull requests | 486 |
| GDScript | 297 source files and 490 test files, about 94k lines |
| GUT test functions | about 2,000 |
| Content | 5 levels, 85 enemy definitions, 16 boss definitions, 110 upgrade cards, 30 fusion recipes |
| Assets | 806 PNG images, 57 OGG music and sound files |

## Documentation

Start with [docs/README.md](docs/README.md), the index of every guide. The
most useful ones:

- [ARCHITECTURE.md](ARCHITECTURE.md): the design and module map
- [docs/LEVELS.md](docs/LEVELS.md): how levels work, and all five levels
- [docs/ADDING_CONTENT.md](docs/ADDING_CONTENT.md): adding enemies, weapons, cards and more as data
- [docs/ASSET_CONTRACT.md](docs/ASSET_CONTRACT.md): what the art must look like and where it goes
- [docs/FUSION.md](docs/FUSION.md), [docs/META.md](docs/META.md) and [docs/TYPING.md](docs/TYPING.md): the game's main systems
- [docs/TESTING.md](docs/TESTING.md): running and writing tests

## Credits and license

- **Design and direction:** Kyle Durepos
- **Code, art and music:** AI coding agents working from tickets in this
  repo; see [How it was built](#how-it-was-built)
- **Engine:** [Godot Engine](https://godotengine.org/) (MIT)
- **Tests:** [GUT](https://github.com/bitwes/Gut) (MIT, `addons/gut/LICENSE.md`)
- **Fonts:** Bungee and Chakra Petch (SIL Open Font License 1.1, `assets/fonts/`)

The code is released under the [MIT License](LICENSE), copyright (c) 2026
Kyle Durepos.
