# Ouroboros (roguelike-slice)

**It's Snake. Every run breaks the rules.** A roguelike vertical slice in Godot 4.8:
short timed rounds of Snake scored as `chips x mult`, with a "mutation" drafted between
rounds that rewrites a rule. Walls turn into portals, biting your tail scores instead
of killing you, and fruit explodes.

## Play (Windows, one click)

Double-click **`play.bat`**. On first run it downloads portable Godot 4.8 (about 70 MB)
into `.godot-bin/`, then launches the game. If Godot 4.8 is already on your PATH or in
`%GODOT%`, it uses that instead.

- **`film.bat`** opens at 1920x1080 in film mode (no debug text) for OBS Window Capture.
  `film.bat -Autoplay -Seed 5` lets the bot play a repeatable run for B-roll.
- **`edit.bat`** opens the project in the Godot editor (F5 runs it).

Controls: arrows/WASD steer · 1/2/3 pick a mutation · Esc pause · R retry seed ·
Enter new run · F11 fullscreen · F2 film mode.

On Linux/macOS: `godot --path .` (add `-- --autoplay --seed=5` for the bot).

## Test

`tools\run_tests.bat` (Windows) or `tools/run_tests.sh` (Linux/macOS) runs the GUT suite
headless. CI runs the same suite on Ubuntu and Windows (`.github/workflows/tests.yml`).

## Docs

- [ARCHITECTURE.md](ARCHITECTURE.md): engine choice, concept, module map, data flow,
  cloud GPU feature plan, roadmap
- [AGENTS.md](AGENTS.md): conventions, how to run and test, rules for parallel AI workers
- [BACKLOG.md](BACKLOG.md): independent tickets with contracts and model routing

Code is MIT (see LICENSE). Fonts are under the SIL OFL (`assets/fonts/`). GUT is MIT
(`addons/gut/LICENSE.md`).
