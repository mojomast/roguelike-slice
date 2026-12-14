# Shotty Pew Pew 2 documentation

Every guide in the repo, grouped by what you're trying to do. The code and data
are the source of truth. When a page disagrees with them, trust the code and
fix the page in the same pull request.

## Start here

| Page | What it covers |
|---|---|
| [README](../README.md) | What the game is, controls, building and testing |
| [ARCHITECTURE.md](../ARCHITECTURE.md) | The design source of truth: the twist, module map, frame and data flow, data formats, VFX, renderers, levels and skins, Neon Storm |
| [AGENTS.md](../AGENTS.md) | Quick start, worker rules, model routing and folder ownership for AI workers and humans |
| [GLOSSARY.md](GLOSSARY.md) | The game's own terms, each with the file that defines it |

## Game systems

| Page | What it covers |
|---|---|
| [LEVELS.md](LEVELS.md) | How a level is put together, a reference for all five levels, shared art, open items and how to add a level |
| [FUSION.md](FUSION.md) | The Fusion Core weapon-mixing system and its recipe book |
| [META.md](META.md) | Meta progression: the profile, Pew Pressure, the Daily Run, the title screen, the codex and the shell screens |
| [TYPING.md](TYPING.md) | Typing mode: the engine, directors, segments, data and how to extend it |
| [GORE.md](GORE.md) | The optional blood VFX layer and its settings |
| [MODULES.md](MODULES.md) | Standalone modules: where each is wired, and which are built but not wired yet |
| [BALANCE.md](BALANCE.md) | Balance measurements and tuning for levels 1-5 |

## Content and art

| Page | What it covers |
|---|---|
| [ADDING_CONTENT.md](ADDING_CONTENT.md) | Recipes for adding enemies, upgrades, run modifiers, fusion recipes, weapons, typing word banks and stage waves as data |
| [ASSET_CONTRACT.md](ASSET_CONTRACT.md) | The sprite contract for art workers: every sprite key, its size and where it goes |
| [art/LEVEL_TRACK_SPEC.md](art/LEVEL_TRACK_SPEC.md) | What a full-length scrolling level track needs from the renderers |
| [MUSIC.md](MUSIC.md) | The chiptune soundtrack: cues, how the music is written as code, and licensing |
| [AUDIO_SFX.md](AUDIO_SFX.md) | Sound effect hooks and how the OGGs are generated offline |

## Testing and shipping

| Page | What it covers |
|---|---|
| [TESTING.md](TESTING.md) | Running the GUT suite and the Python asset checks, folder layout, helpers and conventions |
| [RELEASING.md](RELEASING.md) | How release builds are made and published |
| [BACKLOG.md](../BACKLOG.md) | Every ticket with its contract, owner, routing and status |

## Research and history

| Page | What it covers |
|---|---|
| [SHMUP_RESEARCH.md](SHMUP_RESEARCH.md) | Genre research behind the design: the power bar, readability, roguelite hooks |
| [VFX_RESEARCH.md](VFX_RESEARCH.md) | Research on effects, glow, bullets at scale, renderer limits and cloud-GPU options |
| [REPLAYABILITY_RESEARCH.md](REPLAYABILITY_RESEARCH.md) | What roguelite research suggested, and the feature each idea became |
| [integration/](integration/) | The first-playable integration review: scorecard, reconciliation and the module wiring inventory |
| [progress/](progress/) | One progress note per ticket: what was done, what's left and what failed |

## How the game was built

The workflow behind this repo (brainstorming the idea, planning the build,
running parallel AI workers and what we learned) is written up in
[gamedevrizz](https://github.com/mojomast/gamedevrizz), with Shotty Pew Pew 2 as
the worked example.
