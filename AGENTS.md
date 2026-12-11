# AGENTS.md: working on Ouroboros

Guidance for every AI worker (and human) touching this repo. Read
ARCHITECTURE.md for the design, and BACKLOG.md for the ticket you own.

## Quick start

| Task | Windows | Linux / macOS |
|---|---|---|
| Play | double-click `play.bat` | `godot --path .` |
| Film (1080p, no debug text) | `film.bat` (add `-Autoplay -Seed 5` for bot B-roll) | `godot --path . --resolution 1920x1080 -- --film` |
| Open editor | `edit.bat` | `godot --path . --editor` |
| Run all tests | `tools\run_tests.bat` | `tools/run_tests.sh` |
| Run one test file | `tools\run_tests.bat -gselect=test_round_sim.gd` | `tools/run_tests.sh -gselect=test_round_sim.gd` |

- Engine: **Godot 4.8-stable**, pinned in `tools/godot_version.txt`. The scripts find
  Godot via `$GODOT`, then `.godot-bin/`, then `godot` on PATH, otherwise they
  download the portable build into `.godot-bin/` (gitignored).
- Game command-line flags go after `--`: `--seed=N`, `--autoplay` (bot plays,
  auto-picks, auto-restarts), `--film` (hide debug text).
- In-game keys: arrows/WASD steer, 1/2/3 pick a card, Esc pause, R retry the seed,
  Enter new run, F11 fullscreen, F2 film mode.
- After pulling new assets, or if class names are "not found", run an import pass:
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
  write a progress note. A ticket may delete a test only when its contract names it
  (for example GPU-1 deletes `test_gpu_fx_stub.gd`).
- **No new addons without a reason** written in the PR description and ARCHITECTURE.md.
  GUT is the only addon.
- **No secrets, hosts, IPs, tokens or private URLs in the repo.** Public download URLs
  (Godot releases, Google Fonts) are fine. Credentials go in CI secrets or the
  environment, never in files.
- Stay inside the files your ticket owns. If you need a change elsewhere, write a
  progress note proposing a new ticket.

## Model routing

Every ticket in BACKLOG.md carries one routing tag:

| Tag | Use for | Kind |
|---|---|---|
| **Opus** | Specs, contracts, and cross-system review. | Strong planning model |
| **Gemini Neon** | Whole-codebase or multi-file architecture work, and the cloud-GPU feature. | Strong planning model |
| **SWE-2.1** | Small tickets owned by one system. | Fast implementation model |
| **DeepSeek Flash** | Routine edits, tests, and retries. | Fast implementation model |

Tier ladder for rule 9, from lowest to highest: **DeepSeek Flash -> SWE-2.1 ->
Gemini Neon -> Opus**. Escalate one step after two failed tries. Reviews (rule 7)
go to a different model than the author, by default Opus for anything that
touches two or more systems.

## Folder ownership

One system per folder. A ticket names the exact files it owns.

| Folder | System | Scene |
|---|---|---|
| `src/core/` | Core loop, run state, seeded RNG, EventBus, autopilot | `main.tscn` |
| `src/mapgen/` | Arena generation (pure) | none |
| `src/enemies/` | Enemy data and AI (pure) | none |
| `src/modifiers/`, `data/modifiers/` | Rule keys, modifier resources, registry | none |
| `src/board/` | Board rendering | `board_view.tscn` |
| `src/ui/` | HUD, picker, title, end screen, theme | one `.tscn` each |
| `src/effects/` | Juice: shake, particles, popups, flash | `effects.tscn` |
| `src/audio/` | Sound hooks and synthesis | `audio.tscn` |
| `src/gpu_fx/` | Cloud-GPU feature boundary | `gpu_fx.tscn` |
| `tests/` | Tests. Each test file is owned by the ticket that created it. | none |

`src/core/event_bus.gd` and `src/core/main.tscn` are shared contracts. Changing
them (a new signal, a new top-level node) needs a ticket that names them, plus
an ARCHITECTURE.md update.

## Code conventions

- GDScript with static types everywhere (`var x: int`, `-> void`). Use `class_name`
  for anything another file uses.
- Pure logic (`RoundSim`, `RunState`, `ArenaGenerator`, `EnemyAI`, `RuleSet`) extends
  `RefCounted`. It has no nodes, no `get_tree()` and no global RNG, and is fully
  testable headless.
- **All gameplay randomness** comes from `SeededRng` derived from the run seed with a
  unique salt. Never use `randi()` or `randf()` in game logic.
- The sim reports what happened as event dictionaries. `RunController` relays them
  to typed `EventBus` signals. Views read the sim but never mutate it.
- Signals: past tense for facts (`food_eaten`), `_requested`/`_chosen` for UI
  intents. Document direction in `event_bus.gd`.
- Comments explain constraints and intent, not what the next line does.
- Indent with tabs (Godot default), keep files under ~300 lines, and use
  `snake_case` files and `PascalCase` classes.
- Colours come from `Palette`, and cell/world conversion from `GridMetrics`.

### Adding a modifier (no code needed)

1. Create `data/modifiers/<id>.tres` with `script = modifier_def.gd`, a unique
   `id`, a name, a description, a rarity, a colour and a glyph, plus `effects`
   using keys from `RuleSet.DEFAULTS`.
2. Run the tests. `test_modifiers.gd` validates every shipped modifier.
3. A new rule key means a ticket that owns `rule_set.gd` and `round_sim.gd`.

### Tests

- GUT tests go in `tests/unit/test_<topic>.gd` and extend `GutTest`. Name tests after
  the behaviour (`test_wraparound_rule_wraps_instead_of_dying`).
- Use `tests/helpers/sim_factory.gd` for hand-made arenas.
  Don't depend on generator output for rule tests.
- Tests must pass headless and must not need a GPU, audio device or network.

## Git

- Branch per ticket: `<agent-prefix>/<ticket-id>-<slug>`. PRs go against `main`.
- Commit messages are imperative ("Add Dasher enemy AI"). Keep commits small and
  logical.
- Don't commit `.godot/`, `.godot-bin/`, `captures/` or `test_results/`. Do commit
  `.uid` files and `*.import` files.
