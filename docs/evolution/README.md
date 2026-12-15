# Shotty Pew Pew 2 — Gameplay Evolution Program

Owner directive of 2026-12-15. Goal: a highly replayable arcade shooter roguelike where players build
outrageous, mechanically distinct weapon builds, stay challenged while powerful, and recognise the game
by its gameplay and sound. Baseline: main `570b4b8`.

The primary measure of weapon diversity is **how differently players behave** with different builds.

## Documents
| File | Contents |
|---|---|
| [CONTRACTS.md](CONTRACTS.md) | Architecture decisions and shared contracts, integration-surface owners |
| [RESEARCH.md](RESEARCH.md) | Research notes, sources and the conclusions we apply |
| [DEFECTS.md](DEFECTS.md) | Confirmed integration defects with file and line evidence |
| [TICKETS.md](TICKETS.md) | Ticket breakdown, model routing, file leases and dependencies |
| [STATUS.md](STATUS.md) | Per-feature verification state (the only place status is claimed) |
| CHARGE_AUDIT.md, DIFFICULTY_AUDIT.md, REARVIEW_SPIKE.md | Written by the EVO-CHG-1, EVO-DIFF-1 and EVO-CAM-1 tickets |

## Programs
| Id | Program | First proof |
|---|---|---|
| A | Radically distinct weapon archetypes (A01–A12) | Mirror Engine, Solar Lance, Graviton Well, Chrono Fracture |
| B | Modifier families and emergent synergies (Weave extension) | Bounded event budget, delivery/movement families that stop WeaveVolley's max-merge convergence |
| C | Reflection as a core mechanic | Shipped projectiles reflect via an explicit classification |
| D | Charge overhaul | One staged charge model (0.25 / 0.7 / 1.4 s + overload) |
| E | Weapon audio design | 12-layer offline composer, voice budget, audition harness |
| F | Challenge and balance | One resolved difficulty profile with combined caps; encounter director |
| G | Branching paths within levels | One complete branching Neon Reef level |
| H | Original 2.5D rear-camera flight mode | One 30–60 s Neon Reef sequence with seamless return |
| I | Typing gameplay evolution | Reflect / charge / chain / branch typing rules |
| J | Simulation and balance lab | Policies that use production APIs, including a dual-weapon swapper |

## Verification states
Every feature in STATUS.md carries exactly one of: PLANNED, IMPLEMENTED, UNIT VERIFIED, WIRED,
INTEGRATION VERIFIED, GRAPHICALLY VERIFIED, PLAYTESTED. A state is only raised with evidence
(commit SHA, test id, report path, screenshot, recording or audio demo). Automated checks cannot establish
audio quality; audio needs a listening review.

## Non-negotiables
Deterministic seeded gameplay; saves preserved (explicit version migration when needed); Windows, Linux and web
builds keep working (no threads, no RenderingDevice-only paths on web); no engine rewrite; GameWorld,
RunController, WeaponSystem and CombatKit each have one designated owner per wave; releases need the owner.
