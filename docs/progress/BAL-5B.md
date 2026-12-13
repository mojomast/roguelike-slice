# BAL-5B: Level 5 Forge Core attrition

## Done

- Traced every shield hit and death on level 5 seeds 0-7 at fixed 60 Hz.
- Changed only two Forge Core phase-movement values:
  - `Move_furnace.amplitude`: `130.0 -> 0.0`
  - `Move_pistons.amplitude`: `165.0 -> 0.0`
- Left boss HP, all three bullet patterns, stage data, enemies, autopilot and existing tests unchanged.
- Added `test_forge_core_changed_values_are_pinned` for exactly those two values.
- Final balance report: 8/8 clears, both bosses defeated on every seed, four lives lost in total, mean 2.5 lives left, minimum 1 life left.

## Where the baseline hits occurred

I ran `godot --headless --path . -s tools/balance_report.gd -- --level=5 --seeds=0-7` before editing. A temporary diagnostic in the new owned test (subsequently replaced by the final pin test) recorded each `shield_hit` and `player_died`, the tick, active boss and `BossBrain` phase, recent emitter patterns, and `CombatSpace` body overlaps. Times below are simulation seconds. Each row is one hit.

| Seed | Time (s) | Outcome | Window and attributed cause |
|---:|---:|---|---|
| 0 | 195.78 | shield | Forge Core / Pistons: upper-left `Hull0` body contact |
| 0 | 195.80 | shield | Forge Core / Pistons: upper-left `Hull0` body contact |
| 0 | 195.82 | shield | Forge Core / Pistons: upper-left `Hull0` body contact |
| 0 | 195.83 | death | Forge Core / Pistons: upper-left `Hull0` body contact |
| 1 | 163.15 | shield | `l5_time2`: typing carrier impact |
| 1 | 164.10 | shield | `l5_time2`: typing carrier impact |
| 1 | 195.78 | death | Forge Core / Pistons: hull body contact |
| 2 | 34.50 | death | Wave window: `turret` / `turret_fan`, `enemy_needle` bullet |
| 2 | 163.02 | death | `l5_time2`: glyph-shot arrival |
| 3 | 165.12 | shield | `l5_time2`: typing carrier impact |
| 3 | 195.78 | shield | Forge Core / Pistons: hull body contact |
| 3 | 195.80 | death | Forge Core / Pistons: hull body contact |
| 4 | 195.72 | shield | Forge Core / Pistons: hull body contact |
| 4 | 195.73 | shield | Forge Core / Pistons: hull body contact |
| 4 | 195.75 | shield | Forge Core / Pistons: hull body contact |
| 4 | 195.77 | death | Forge Core / Pistons: hull body contact |
| 5 | 30.75 | death | Wave window: `hornet` body contact |
| 5 | 163.60 | death | `l5_time2`: glyph-shot arrival |
| 6 | 160.82 | shield | `l5_time2`: typing carrier impact |
| 6 | 162.97 | shield | `l5_time2`: typing carrier impact |
| 6 | 195.77 | shield | Forge Core / Pistons: hull body contact |
| 6 | 195.78 | death | Forge Core / Pistons: hull body contact |
| 7 | 196.88 | death | Forge Core / Pistons: hull body contact |

The 23 baseline damage events were 10 deaths plus 13 shield hits. Fourteen events, including six deaths, were Forge Core/Pistons hull contacts rather than bullet-pattern hits. The other nine events happened before Forge Core and are outside this ticket's lease.

## Before/after: `tools/balance_report.gd`

Lives left is `3 - lives_lost`. The report has a 240 s cap; the existing 280 s level-5 test also passed before the change, but with mean 1.75 lives left.

### Before

| Seed | Won at cap | Clear (s) | Lives left | Bosses defeated |
|---:|---|---:|---:|---:|
| 0 | yes | 226.17 | 2 | 2 |
| 1 | yes | 220.23 | 2 | 2 |
| 2 | no | 239.77 | 1 | 1 |
| 3 | yes | 235.55 | 2 | 2 |
| 4 | yes | 231.23 | 2 | 2 |
| 5 | yes | 229.55 | 1 | 2 |
| 6 | yes | 221.08 | 2 | 2 |
| 7 | no | 239.60 | 2 | 2 |
| **Summary** | **6/8** | **227.30 mean clear** | **1.75 mean; min 1** | **15/16** |

### After

| Seed | Won at cap | Clear (s) | Lives left | Bosses defeated |
|---:|---|---:|---:|---:|
| 0 | yes | 205.30 | 3 | 2 |
| 1 | yes | 205.30 | 3 | 2 |
| 2 | yes | 225.57 | 1 | 2 |
| 3 | yes | 205.30 | 3 | 2 |
| 4 | yes | 204.83 | 3 | 2 |
| 5 | yes | 215.22 | 1 | 2 |
| 6 | yes | 205.23 | 3 | 2 |
| 7 | yes | 206.87 | 3 | 2 |
| **Summary** | **8/8** | **209.20 mean clear; 225.57 max** | **2.50 mean; min 1** | **16/16** |

| Hit group | Before | After |
|---|---:|---:|
| Forge Core/Pistons hull contacts | 14 | 0 |
| Pre-Forge wave and typing hits | 9 | 9 |
| **Total damage events** | **23** | **9** |
| **Deaths** | **10** | **4** |

## Why this is the minimum effective data change

The autopilot tracks boss salvage while the Pistons weave carries the upper-left hull circle through its lane. Zero-amplitude Furnace and Pistons movement keeps the boss on a horizontal lane, removes that contact path, and lets low-power seed 2 damage the core consistently enough to finish inside the report cap. Bullet counts, speeds, fire intervals and HP therefore need no changes.

Rejected trials:

- Pistons amplitude `130.0` still produced the seed-0 hull-contact death, at 195.92 s.
- Pistons `stop_x = 1080.0` with the original amplitude still produced the death, at 195.90 s; the bot followed salvage into the same relative hull position.
- The earlier Overheat `fire_interval` change (`0.8 -> 1.0`) having no survival effect is consistent with the trace: the repeatable boss losses were Pistons body contacts, not Overheat bullets.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_forge_core_tuning.gd`: **1/1 test passed, 2 assertions**.
- Final balance command above: **8/8 clears, 16/16 boss defeats, mean 2.5 lives left**.
- `timeout 900 tools/run_tests.sh`: **262 scripts, 1,064 tests, 1,063 passing, 0 failures, 1 pending, 39,714 assertions**, in 160.52 s. The pending test is the existing RenderingDevice-only Neon Storm comparison in the headless environment. The level-5, autopilot-v2, run-sim, Forge Core and typing tests all passed in this run.

## Left and assumptions

- No open issues for BAL-5B.
- The four remaining deaths on seeds 2 and 5 occur before Forge Core; changing their wave or typing causes is outside this lease.
- Changes are intentionally uncommitted.
