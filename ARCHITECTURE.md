# Ouroboros: Architecture

A roguelike twist on Snake, built in Godot 4.8 (GDScript). This document is
the design source of truth. Change it in the same PR as any change to module
boundaries, signals, or the GPU feature contract.

## 1. Engine: why Godot 4 over Unity

| Concern | Godot 4.8 | Unity 6 |
|---|---|---|
| **Iteration** | Editor is a ~70 MB download, opens in seconds, and hot-reloads GDScript while the game runs. No compile or domain-reload wait. | Multi-GB install. Every C# change pays for an assembly reload, often several seconds, and that compounds over hundreds of tweaks. |
| **Filmability on Windows** | Native Windows build. One `play.bat` fetches a portable engine and launches. Plain window for OBS Window Capture, `--resolution 1920x1080`, F11 fullscreen, and an F2 film mode that hides debug text. `--autoplay --seed=N` gives repeatable B-roll. | Also native, but filming needs a built player or the editor Game view, plus Hub, licence sign-in and editor chrome around the capture. |
| **Agent-friendliness** | Scenes (`.tscn`), resources (`.tres`), project settings and scripts are short, line-based text. Many AI workers can edit different files in parallel and diffs review cleanly. | YAML scenes and prefabs full of GUIDs/fileIDs, `.meta` churn and serialized blobs. Merges are fragile, and agents can't edit scenes reliably without the editor. |
| **Testing** | `godot --headless` runs GUT tests with no GPU or display, the same command on Windows, Linux and CI. The game logic is pure GDScript, so it's testable without scenes. | Test Runner needs the editor (batchmode) and a licence activation in CI. It's slower to boot and heavier to containerise. |
| **Long-term growth** | MIT licence, no runtime fees, no seat licences or sign-in to keep the project alive after the demo. Exports to Windows, Linux, macOS, web and mobile. Engine source is available if we ever need to patch it. | Proprietary, with licence tiers and a history of pricing-policy changes. |
| **Cloud GPU fit** | The same binary runs headless for tests (dummy renderer) or on a T4 with Vulkan (Forward+) for rendering, capture (Movie Maker mode) and frame timing. No licence server. | Needs licence activation on each cloud machine. GPU builds and captures are possible but heavier. |

Kyle already ships Godot games, so the team has the conventions, export
templates and muscle memory already.

**Renderer:** Forward+ (Vulkan / D3D12) is the project default for HDR 2D glow on
Kyle's Windows machine and for the GPU feature. `rendering_device/fallback_to_opengl3=true`
means any machine without Vulkan/D3D12, including GPU-less CI and VMs, automatically
runs the Compatibility (OpenGL 3) renderer. The core look (shapes, particles, tweens)
is renderer-agnostic, and only bloom intensity differs.

## 2. Concept options

The brief: take a genre everyone recognises in one second and roguelike it the way
Balatro did poker. Each run should stack modifiers that visibly bend the familiar
rules. It must read in a 30 to 60 second vertical clip with no narration.

| | A. **Ouroboros** (Snake) | B. **Brick Heist** (Breakout) | C. **Minefield Gambit** (Minesweeper) |
|---|---|---|---|
| Pitch | Snake in short timed rounds. Score is `chips x mult` per fruit, and between rounds you draft a "mutation" that rewrites a rule of Snake. | Breakout where bricks drop relics, and the ball and paddle rules mutate per floor. | Minesweeper boards as rooms. Clues and mines get modifiers (lying numbers, moving mines). |
| 1-second recognition | Instant: everyone has played Snake. | Instant. | Instant for most viewers. |
| Rule bends visible on screen | Very: walls become portals, biting yourself cuts your tail, fruit explodes, a magnet field pulls fruit. Each one changes the snake's motion. | Good, but the genre space is crowded (Ball x Pit, many Breakout-likes), so it's harder to stand out. | Weak on video. Changes are numbers and logic, so they're slow to read and cerebral. |
| Pacing for a clip | Constant motion, near-misses, combos, a 20 s round clock. | Good. | Slow: thinking time dominates. |
| Scope for a slice | Small: one grid sim, one scoring formula. | Medium: physics tuning. | Small, but juice is hard. |

**Chosen: A, Ouroboros.** It has the strongest one-second read and the most
*visible* rule bends. Every pick changes how the snake moves on screen, which is
exactly what a short clip needs. The name is itself a modifier: draft "Ouroboros"
and biting your own tail stops being death and starts scoring.

## 3. The game (vertical slice)

- **Run:** 5 rounds. A random seed (shown on screen, replayable) drives every
  layout, fruit spawn and upgrade offer.
- **Round:** reach the target score before the clock runs out (20 s, +2 s per round).
  The round clears the instant you hit the target, so pacing stays snappy. Crashing
  or running out of time ends the run.
- **Scoring (the Balatro hook):** each fruit scores `chips x mult`, shown live on the
  HUD as a blue chips box times a red mult box.
  - chips = `base_chips + chips_per_food + chips_per_segment x length`
  - mult = `base_mult + mult_per_food + combo`, then x `golden_mult` for golden fruit
  - combo counts consecutive fruit eaten within `combo_window` seconds.
- **Between rounds:** pick 1 of 3 mutations (rarity-weighted, seeded). 16 ship in
  `data/modifiers/`, each a `.tres` that changes rule keys:
  Wraparound, Ouroboros, Twin Feast, Golden Hour, Adrenaline, Long Body, Shed Skin,
  Phase Scales, Venom Tail, Magnet Jaw, Combo Clock, Glutton, Time Dilation,
  Fruit Bomb, Heavy Fruit, Fever. Active rule bends are drawn on the board (portal
  border, ghost aura, magnet ring, venom tail, fruit fuses...).
- **Escalation:** targets 60 / 150 / 300 / 520 / 850, tick rate 7.0 to 9.4 per second,
  more wall clusters, enemies 0 to 4 (Chasers home in on the head, Patrollers sweep
  lines).
- **Win/lose:** an end screen with stats and mutations, R to retry the same seed,
  Enter for a new seed.
- **Balance check:** a naive bot (`Autopilot`, which always takes the first card)
  clears round 1 on every seed tested and wins about 20% of runs (`test_autopilot.gd`).
  A human who drafts deliberately should win more often.

## 4. Module map and ownership

Each folder is one system with one owner per change. Systems never hold
references to each other's nodes. They talk through `EventBus` signals or pure
data classes from `src/core` and `src/modifiers`.

| System | Folder | Scene (one per worker) | Key files | Depends on |
|---|---|---|---|---|
| Core loop & run state | `src/core/` | `main.tscn` | `run_controller.gd` (state machine, fixed tick), `run_state.gd` (run, difficulty curve), `round_sim.gd` (pure Snake sim), `seeded_rng.gd`, `event_bus.gd` (autoload), `autopilot.gd`, `headless_run.gd`, `input_setup.gd`, `grid_metrics.gd`, `palette.gd` | mapgen, modifiers, enemies (pure classes) |
| Map generation | `src/mapgen/` | none (pure) | `arena_generator.gd`, `arena_layout.gd` | core (`SeededRng`, `GridMetrics`) |
| Enemy AI | `src/enemies/` | none (pure) | `enemy.gd`, `enemy_ai.gd` | core (`GridMetrics`, `SeededRng`) |
| Modifiers & upgrades | `src/modifiers/`, `data/modifiers/` | none (data) | `modifier_def.gd` (Resource), `rule_set.gd` (rule keys + stacking), `modifier_registry.gd` (loads folder, seeded offers) | core (`SeededRng`) |
| Board rendering | `src/board/` | `board_view.tscn` | `board_view.gd` | EventBus, reads `RoundSim` |
| UI & HUD | `src/ui/` | `hud.tscn`, `upgrade_picker.tscn`, `title_screen.tscn`, `end_screen.tscn` | matching `.gd`, `theme/ui_theme.tres` | EventBus |
| Effects (juice) | `src/effects/` | `effects.tscn` (Camera2D, glow WorldEnvironment, flash layer) | `effects.gd`, `shock_ring.gd` | EventBus |
| Audio | `src/audio/` | `audio.tscn` | `audio_director.gd` (event -> hook), `sfx_synth.gd` (procedural blips) | EventBus |
| GPU feature | `src/gpu_fx/` | `gpu_fx.tscn` | `gpu_fx.gd` (interface + honest stub), `frame_stats.gd` | EventBus |
| Tests | `tests/` | none | `unit/test_*.gd`, `helpers/` | everything (read-only) |

**Autoloads:** exactly one, `EventBus` (signals only, no state). Adding another
needs an ARCHITECTURE.md change.

## 5. Data flow

```mermaid
flowchart LR
  subgraph Pure["Pure logic (no nodes, unit-tested)"]
    RS[RunState] -->|build_round| GEN[ArenaGenerator]
    RS -->|RuleSet.from_modifiers| RULES[RuleSet]
    REG[ModifierRegistry<br/>data/modifiers/*.tres] -->|roll_offer| RS
    GEN --> SIM[RoundSim]
    RULES --> SIM
    AI[EnemyAI] --> SIM
  end
  RC[RunController<br/>state machine + fixed tick] -->|step / queue_turn| SIM
  SIM -->|event dicts| RC
  RC -->|signals| BUS((EventBus))
  BUS --> BOARD[BoardView]
  BUS --> HUD[HUD / Picker / Title / End]
  BUS --> FX[Effects]
  BUS --> AUD[AudioDirector]
  BUS --> GPU[GpuFx]
  HUD -->|start_requested / upgrade_chosen / restart_requested| BUS
  BUS --> RC
```

1. `RunController` owns the `RunState` and the current `RoundSim`. Each frame it
   accumulates time and calls `sim.step()` once per tick (`tick_dt` comes from round
   speed x `speed_scale`).
2. `step()` returns event dictionaries (`food_eaten`, `snake_died`, `tail_cut`, ...).
   The controller relays each one as a typed `EventBus` signal and emits
   `sim_stepped(sim)`.
3. View systems redraw or react. They may read the sim but never write to it.
4. UI requests (`start_requested`, `upgrade_chosen`, `restart_requested`) flow back
   through `EventBus` to the controller.

**Determinism:** every random choice comes from a `SeededRng` derived from the run
seed with a salt (`arena:<round>`, `sim:<round>`, `offers`). Same seed plus same
inputs gives the same run. `test_headless_run_is_deterministic` guards this. Cosmetic
randomness (shake noise, sound pitch jitter) may use global RNG because it never
feeds back into game state.

**States:** `title -> intro -> playing -> cleared -> shop -> intro ... -> ended`,
or `playing -> dying -> ended`.

## 6. Cloud GPU feature: "Neon Overdrive"

**What it is:** a GPU-only presentation layer for the social clip, plus the
automated proof that it runs well:

1. **Full-screen post-processing** over the 2D canvas: HDR bloom boost, chromatic
   aberration and scanline vignette driven by combo intensity, plus screen-space
   **shockwave distortion** rings (up to 8 at once) on explosions and deaths.
2. **GPU particles at scale:** `GPUParticles2D` bursts of 2k to 20k particles per
   event (by quality level) with trails, replacing the CPU bursts visually when active.
3. **Seeded render capture:** a script that plays a full autoplay run at 1080p60 on
   the T4, records a video for the social clip, and measures frame times against a
   budget.

**Why it needs the cloud GPU:** none of this can be verified on a GPU-less VM or CI.
Headless Godot uses a dummy renderer, and the Compatibility fallback has neither
the HDR 2D pipeline nor the fill rate.

### What exists now (this PR)

- `src/gpu_fx/gpu_fx.gd` (`class_name GpuFx`) is the **module boundary and
  interface**: `is_implemented()`, `set_quality(Quality)`, `shockwave(pos, strength)`,
  `burst(pos, color, count)`, `set_intensity(value)`, `is_active()`, `get_status()`,
  `renderer_supported()`. It already wires EventBus events to those hooks, gated
  on `is_active()`.
- **The stub does nothing fake.** `is_implemented()` returns false, the hooks are
  no-ops, it creates no nodes, and `get_status()` reports the real renderer and
  adapter plus the reason it is inactive.
- `gpu_fx.tscn` is instanced in `main.tscn`, so gameplay never depends on it.
- `src/gpu_fx/frame_stats.gd` (`FrameStats`) is real and tested: p50/p95/p99,
  plus a `within_budget(p95_ms)` check.
- `--autoplay --seed=N` (in `RunController`) plays a deterministic run with the
  `Autopilot`. `HeadlessRun.play(seed)` is the CPU reference for the same run.
- Tests: `test_gpu_fx_contract.gd` (any implementation must pass it unchanged),
  `test_gpu_fx_stub.gd` (pins the stub, which the GPU ticket deletes), and `test_frame_stats.gd`.

### What the GPU session must build

Tickets GPU-1 and GPU-2 in BACKLOG.md, implemented on the T4 machine.

0. **Prove the machine first:** start Xvfb (`Xvfb :99 -screen 0 1920x1080x24 &`,
   `export DISPLAY=:99`), then `vulkaninfo --summary` must list the Tesla T4. Running
   `godot --path . --rendering-driver vulkan --quit-after 120` must log
   `Vulkan ... NVIDIA Tesla T4` and **not** "switching to OpenGL 3".
1. `src/gpu_fx/neon_overdrive.gd` (`extends GpuFx`): override all hooks.
   Post-FX goes on its own `CanvasLayer` with a full-rect `ColorRect` using
   `src/gpu_fx/overdrive.gdshader` (`hint_screen_texture`; shockwave centres and
   ages passed as uniform arrays). Particles come from a pool of `GPUParticles2D`
   with `ParticleProcessMaterial`. Quality levels: LOW 2k, HIGH 8k, ULTRA 20k
   particles per burst, and shockwave/aberration off at LOW.
2. Point `gpu_fx.tscn` at the subclass, default quality HIGH, and delete
   `tests/unit/test_gpu_fx_stub.gd`.
3. `tools/gpu_capture.gd` + `tools/gpu_verify.sh`: for seed 5 at 1920x1080,
   (a) a **realtime pass** records per-frame ms into `FrameStats` and writes
   `captures/seed5_stats.json`; (b) a **Movie Maker pass**
   (`--write-movie captures/seed5.avi --fixed-fps 60 -- --autoplay --seed=5 --film`)
   produces the clip; (c) an **A/B frame diff** renders the same frame index with
   quality OFF and HIGH and writes PNGs.

### How to verify (all must hold, recorded in the PR)

| Check | Pass condition |
|---|---|
| Contract | `tools/run_tests.sh` is green on the T4 machine and in CI. `test_gpu_fx_contract.gd` is unchanged. |
| Active on GPU | `get_status()` on the T4 gives `implemented=true, active=true, rendering_method=forward_plus`, with `adapter` containing `T4`. |
| Honest off-GPU | In CI/headless, `active=false` with a non-empty `reason`, and the game still runs. |
| Frame budget | Realtime pass, 1080p, full seed-5 autoplay run: **HIGH p95 <= 8.3 ms** and **ULTRA p95 <= 16.7 ms** (`FrameStats.within_budget`). |
| Visibly different | A/B diff around a shockwave frame: mean absolute pixel difference > 4% in the 256 px box around the event. Both PNGs attached to the PR. |
| Clip | `captures/seed5.avi` (or an mp4 transcode) attached. It plays a full run with bursts and shockwaves visible. |
| Review | A different model reviews against this section (ticket GPU-3). |

## 7. Testing

- GUT 9.7.1 is vendored in `addons/gut`. Tests live in `tests/unit/test_*.gd`.
- `tools/run_tests.sh` (Linux/macOS), `tools/run_tests.ps1` or `tools/run_tests.bat`
  (Windows), and `.github/workflows/tests.yml` (Ubuntu + Windows) all run the same
  headless command.
- Coverage: RNG, generator invariants (connectivity, spawn safety, symmetry,
  density), every sim rule, modifier stacking and data validity, enemy AI, run
  state, the full controller state machine, UI reactions to signals, audio hooks,
  the GPU contract and stub, and bot-played balance runs.

## 8. Roadmap

1. **Foundation (this PR):** playable slice, tests, CI, docs, GPU boundary.
2. **Parallel backlog (BACKLOG.md):** 19 independent tickets across core, mapgen,
   enemies, UI, juice, audio and GPU.
3. **GPU session:** Neon Overdrive and the capture pipeline on the T4, then
   produce the social clip from `captures/`.
4. **Content:** final-round curses, more mutations (aiming for 40), synergies
   between mutations, more enemy types and arena prefabs, and endless mode.
5. **Ship-readiness:** Windows export preset and itch.io build, settings
   persistence, controller UX, accessibility (colour-blind palette, reduced shake).
