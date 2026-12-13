# Shotty Pew Pew 2 (roguelike-slice)

*Formerly "Capsule Drive".*

**Every gun you pick up fuses into the one you're holding.** Buy DOUBLE, then
LASER, and the Double isn't thrown away: it melts into the Fusion Core, so your
laser now sprays shrapnel on every hit. Add missiles and the shrapnel explodes.
Stack the right essences and you get named fusions like THUNDERCLAP, PRISM
CANNON or the extremely unbalanced OMEGA SHOTTY. See
[docs/FUSION.md](docs/FUSION.md) for the full recipe book.

**Why play again?**
- Elites drop **Essence Orbs** that fuse new essences into your core, so every
  run reaches different recipes.
- The **Fusion Codex** tracks every recipe you've discovered.
- **Pew Pressure** is an 8-step ladder of opt-in conditions for bigger scores.
- The **Daily Run** gives everyone the same seed and gift card each day.
- Personal bests are kept for every mode.
- The **Neon Storm** streams energy motes past the ship and blows them outward on
  every explosion. It runs on a CPU MultiMesh backend on every machine, with a
  GPU compute backend for Forward+ (see ARCHITECTURE.md §10).

See [docs/META.md](docs/META.md) and
[docs/REPLAYABILITY_RESEARCH.md](docs/REPLAYABILITY_RESEARCH.md).

Boot the game for a skippable intro cinematic and the new animated title
sequence (`--skip-intro` jumps straight to the title).

**A Gradius-style shooter where the power bar is your deck.** Capsules walk the
cursor along SPEED / MISSILE / DOUBLE / LASER / OPTION / ?, as usual. Between
sectors, though, you draft rule-benders that rewrite the bar itself. LASER can
become a piercing rail gun, DOUBLE can become chain lightning, the cursor can jump
two boxes or stay put after you buy, and Options can orbit and eat bullets. The
game is built in Godot 4.8, with neon glow, beams, shockwaves and screen-shake.

A normal run is five sectors, one for each level from Neon Reef through Hive
Forge, with rising rank. Levels are data (`data/levels/*.tres`). Between sectors
you draft a rule-bender, pick a branch, and then hit a shop, a boon, or a rest
stop. Scrap from wrecks pays for the shop. After the final boss is killed, a
human run keeps going into endless waves until the ship is lost. If that boss
warps out, the run is a loss and endless does not start. `--autoplay` ends on
the fifth-sector win unless you also pass `--endless`. The bot can fly a whole
run for filming.

## Play (Windows, one click)

Double-click **`play.bat`**. On first run it downloads portable Godot 4.8 (about
70 MB) into `.godot-bin/`, then launches the game. If Godot 4.8 is already on your
PATH or in `%GODOT%`, it uses that instead.

- **`film.bat`** opens at 1920x1080 in film mode (no debug text) for OBS Window
  Capture. You can add these options:

  | Option | Effect |
  |---|---|
  | `-Autoplay -Seed 7` | The bot plays a repeatable run |
  | `-Movie captures\run.avi` | Records a locked-60fps video with Godot Movie Maker |
  | `-Level level_1` | Starts at a level from `data/levels/` |
  | `-Skin <style>` | Auditions an art style from `assets/auditions/` or `assets/skins/` |
  | `-Compat` | Uses the OpenGL fallback renderer |

- **`edit.bat`** opens the project in the Godot editor (F5 runs it).

**Controls.**

| Action | Keys |
|---|---|
| Move | arrows or WASD |
| Fire (auto-fire is on) | Z, J or Space |
| Buy the highlighted power-up | X, K or Shift |
| Draft a card | 1, 2 or 3 |
| Pause | Esc |
| Retry the seed | R |
| New run | Enter |
| Switch art style | F3 / F4 |
| CRT pass | F6 |
| Film mode | F2 |
| Fullscreen | F11 |

**On Linux or macOS,** run `godot --path .`. Add `-- --autoplay --seed=7` for the
bot.

## Typing mode

Typing mode turns stretches of a level or boss fight into a typing game: the ship
docks, glyph shots drift in, and you type words instead of flying. Typed letters
match the live targets, finished words score, and combos climb five tiers that grant
shields, ability words and multiplier boosts. Its four-stop difficulty ladder (Super
Easy, Easy, Medium, Hard) is separate from Pew Pressure, and `Settings` can turn
segments on or off; a stage opts in through `StageDef.typing_segments`.

- **How to start it.** "Type Pew" is a third run mode next to normal and Daily.
  Press `T` on the title run options panel, or pass `--typepew` on the command
  line. The whole level then plays as typing, with every wave becoming a word
  carrier.
- **Where it lives.** The engine, directors, approaches and lock-on view are in
  `src/typing/`. Segment content is in `data/typing/segments/` (alongside
  `data/typing/difficulty/`, `words/`, `rewards/` and `cards/`). The GUT tests are
  in `tests/typing/`.
- **Read more.** [docs/TYPING.md](docs/TYPING.md) is the developer guide.

## Test

`tools\run_tests.bat` (Windows) or `tools/run_tests.sh` (Linux/macOS) runs the GUT
suite headless. CI runs the same suite on Ubuntu and Windows
(`.github/workflows/tests.yml`).

## Docs

- [ARCHITECTURE.md](ARCHITECTURE.md) covers:
  - the twist and the module map;
  - data flow, composition and data formats;
  - the VFX library, renderer profiles and skins;
  - "Extending the game";
  - the cloud-GPU feature plan.
- [AGENTS.md](AGENTS.md) covers how to run and test, conventions, and rules for
  parallel AI workers.
- [BACKLOG.md](BACKLOG.md) lists independent tickets with contracts, disjoint file
  ownership and model routing.
- [docs/ASSET_CONTRACT.md](docs/ASSET_CONTRACT.md) tells art workers what to render.
- [docs/SHMUP_RESEARCH.md](docs/SHMUP_RESEARCH.md) and
  [docs/VFX_RESEARCH.md](docs/VFX_RESEARCH.md) hold the research behind the design.

Code is MIT (see LICENSE). Fonts are under the SIL OFL (`assets/fonts/`). GUT is MIT
(`addons/gut/LICENSE.md`).
