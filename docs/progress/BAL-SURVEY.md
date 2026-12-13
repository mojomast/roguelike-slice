# BAL-SURVEY: read-only balance survey, levels 1-5

## Done

- Read `AGENTS.md`, `tools/balance_report.gd`, `tests/sim/test_level3_autopilot.gd`,
  `docs/BALANCE.md`, and the available earlier balance notes. `docs/progress/BAL-4.md`
  and `docs/progress/BAL-5.md` do not exist; the relevant current note is
  `docs/progress/BAL-4K2.md`.
- Ran `tools/balance_report.gd` on current main for every level 1-5, seeds 0-7.
  The report tool successfully ran all five levels, so the autopilot-sim fallback
  was not needed.
- Complemented the report with a temporary read-only event probe using the same
  fixed-step `GameWorld` + `Autopilot` harness. The probe recorded boss spawn,
  phase, defeat and player-death times. It was deleted after use; no production,
  data, test or asset file was changed.
- Ran the whole suite once at the end. Result: **263 scripts, 1,078 tests,
  1,077 passing, 1 pending, 0 failing, 40,530 asserts, 196.735 s**. The pending
  test is the existing GPU-only `tests/gpu_fx/test_neon_storm.gd` RenderingDevice
  check. No new named tests were requested by this read-only survey ticket, and
  its one-file lease did not permit a test file.

## Method and limits

Each row is one isolated sector at base rank with three starting lives, classic
power bar, base `RunState` rules, the Autopilot and a fixed 1/60 s step. This is
bot evidence, not a direct measurement of human difficulty.

- Times are absolute world seconds in that isolated level. Typing segments dock
  the ship at `(640, 360)` and freeze the stage director, so boss spawn times are
  later than the raw `mid_boss_time`/`duration` values in the stage resources.
- **Stage time reached** is the clear time when the sector finished. For the two
  unfinished level-5 rows it is the report's 240 s measurement cap. "Not defeated
  by cap" is therefore not proof of the world's separate 75 s boss escape.
- The boss defeat columns use `boss_defeated` events. A boss that was still alive
  when measurement stopped is marked as not defeated by cap.
- The report rows and event probe agree on lives, wins and clear ticks. The probe
  does not receive an attacker id from `player_died`, so source attribution is
  inferential: exact-centre deaths are docked typing hits; deaths whose positions
  track the ship rather than a projectile are treated as close-contact deaths;
  direct bullet hits are used only when the projectile position and pre-step gap
  support them. These labels are much better than raw totals but should still be
  read as approximate.
- An initial pre-import invocation failed because Godot had not yet generated the
  project's import/class metadata. After the documented import pass, every report
  command completed successfully.

## Level 1: Neon Reef

| Seed | Won | Lives left | Stage time reached (s) | Gatekeeper defeat (s) | Core Warden defeat (s) | Life-loss events |
|---:|---|---:|---:|---:|---:|---|
| 0 | yes | 3 | 191.42 | 58.87 | 188.82 | none |
| 1 | yes | 3 | 192.05 | 67.03 | 189.45 | none |
| 2 | yes | 2 | 192.55 | 68.85 | 189.95 | 62.18: weaver contact while docked in Gatekeeper's Sweep typing phase |
| 3 | yes | 3 | 192.13 | 61.77 | 189.53 | none |
| 4 | yes | 3 | 191.90 | 63.77 | 189.30 | none |
| 5 | yes | 3 | 191.48 | 65.13 | 188.88 | none |
| 6 | yes | 3 | 192.15 | 77.27 | 189.55 | none |
| 7 | yes | 3 | 192.35 | 61.38 | 189.75 | none |

Top three life-loss sources:

1. Gatekeeper Sweep typing-phase enemy contact, 62.18 s: **1 life** (seed 2).
2. No second source observed.
3. No third source observed.

Level summary: 8/8 clears, mean lives left **2.88**, mean time **192.00 s**.
Gatekeeper fight duration varied widely, 21.72-40.12 s; Core Warden was a short
11.67-12.80 s fight on every seed.

## Level 2: Iron Lattice

| Seed | Won | Lives left | Stage time reached (s) | Gatekeeper defeat (s) | Dreadnought defeat (s) | Life-loss events |
|---:|---|---:|---:|---:|---:|---|
| 0 | yes | 3 | 123.17 | 81.62 | 120.57 | none |
| 1 | yes | 3 | 126.82 | 80.42 | 124.22 | none |
| 2 | yes | 2 | 132.57 | 76.37 | 129.97 | 42.08: enemy_round bullet in the 41-43 s wave cluster |
| 3 | yes | 2 | 139.65 | 92.12 | 137.05 | 79.90: docked hit during Gatekeeper Sweep / Dreadnought Broadside overlap |
| 4 | yes | 3 | 117.53 | 86.60 | 114.93 | none |
| 5 | yes | 2 | 145.97 | 100.12 | 143.37 | 87.83: docked hit during Gatekeeper Sweep / Dreadnought Broadside overlap |
| 6 | yes | 3 | 139.33 | 73.98 | 136.73 | none |
| 7 | yes | 3 | 128.07 | 65.65 | 125.47 | none |

Top three life-loss sources:

1. Gatekeeper Sweep overlapping Dreadnought Broadside, 79.90-87.83 s:
   **2 lives** (seeds 3 and 5). Violet boss bullets stripped shields while the
   ship was docked; the lethal exact-centre hits occurred in the same overlap.
2. The 41-43 s wave cluster, especially the dart/lancer/hatch overlap:
   **1 life** (seed 2).
3. No third source observed.

Level summary: 8/8 clears, mean lives left **2.63**, mean time **131.64 s**.
Unlike the pre-BAL-4K2 survey, every seed now defeats both bosses. The remaining
spike is overlap: Gatekeeper lasted 17.00-51.47 s, while Dreadnought lasted
41.27-69.70 s. Seeds 3 and 5 had both bosses active together and also produced
the two slowest clears.

## Level 3: Crimson Vein

| Seed | Won | Lives left | Stage time reached (s) | Clot Colossus defeat (s) | Heart of the Vein defeat (s) | Life-loss events |
|---:|---|---:|---:|---:|---:|---|
| 0 | yes | 2 | 156.62 | 59.08 | 154.02 | 133.82: close contact in Heart of the Vein Arteries |
| 1 | yes | 3 | 149.85 | 64.38 | 147.25 | none |
| 2 | yes | 2 | 157.10 | 58.82 | 154.50 | 133.68: close contact in Heart of the Vein Arteries |
| 3 | yes | 3 | 151.15 | 60.92 | 148.55 | none |
| 4 | yes | 2 | 154.47 | 58.60 | 151.87 | 134.05: close contact in Heart of the Vein Arteries |
| 5 | yes | 3 | 150.12 | 71.92 | 147.52 | none |
| 6 | yes | 2 | 166.77 | 66.68 | 164.17 | 133.82: close contact in Heart of the Vein Arteries |
| 7 | yes | 2 | 152.20 | 56.53 | 149.60 | 133.42: close contact in Heart of the Vein Arteries |

Top three life-loss sources:

1. Heart of the Vein, Arteries phase close-contact window at 133.42-134.05 s:
   **5 lives** (seeds 0, 2, 4, 6 and 7). Needle bullets were nearby, but their
   pre-step gaps were too large for the lethal step; the death positions track
   the ship and the authored boss hull circles are within roughly one tick of it.
2. No second source observed.
3. No third source observed.

Level summary: 8/8 clears, mean lives left **2.38**, mean time **154.78 s**.
Clot Colossus lasted 7.88-23.27 s. Heart of the Vein lasted 18.78-35.70 s; the
longest fight (seed 6) followed the same contact/power-loss pattern.

## Level 4: Cel Shock

| Seed | Won | Lives left | Stage time reached (s) | Windup Giant defeat (s) | Ink Tyrant defeat (s) | Life-loss events |
|---:|---|---:|---:|---:|---:|---|
| 0 | yes | 2 | 227.47 | 105.17 | 224.87 | 196.33: close contact in Ink Tyrant Brush Burst |
| 1 | yes | 3 | 203.10 | 105.23 | 200.50 | none |
| 2 | yes | 3 | 203.15 | 105.30 | 200.55 | none |
| 3 | yes | 3 | 203.28 | 105.17 | 200.68 | none |
| 4 | yes | 2 | 225.88 | 105.10 | 223.28 | 196.37: close contact in Ink Tyrant Brush Burst |
| 5 | yes | 3 | 203.28 | 105.17 | 200.68 | none |
| 6 | yes | 3 | 203.03 | 105.23 | 200.43 | none |
| 7 | yes | 2 | 224.25 | 106.80 | 221.65 | 195.83: close contact in Ink Tyrant Brush Burst |

Top three life-loss sources:

1. Ink Tyrant, Brush Burst close-contact window at 195.83-196.37 s:
   **3 lives** (seeds 0, 4 and 7). As in level 3, needle bullets were visible but
   inconsistent with the lethal step; the death positions and boss hitbox geometry
   point to contact.
2. No second source observed.
3. No third source observed.

Level summary: 8/8 clears, mean lives left **2.63**, mean time **211.68 s**.
Windup Giant is extremely consistent at 6.95-8.65 s. Ink Tyrant is bimodal:
9.53-10.15 s on no-death seeds, but 30.75-33.97 s on the three seeds that lost a
life and reset power. That explains the 203 s versus 224-227 s clear-time split.

## Level 5: Hive Forge

| Seed | Won | Lives left | Stage time reached (s) | Hive Guardian defeat (s) | Forge Core defeat (s) | Life-loss events |
|---:|---|---:|---:|---:|---:|---|
| 0 | yes | 2 | 226.17 | 108.38 | 223.57 | 195.83: close contact in Forge Core Pistons |
| 1 | yes | 2 | 220.23 | 108.87 | 217.63 | 195.78: close contact in Forge Core Pistons |
| 2 | no | 1 | 239.77 cap | 110.80 | not defeated by cap | 34.50: enemy_needle bullet in the 30-35 s wave cluster; 163.02: docked typing hit in the second time segment |
| 3 | yes | 2 | 235.55 | 110.50 | 232.95 | 195.80: close contact in Forge Core Pistons |
| 4 | yes | 2 | 231.23 | 108.85 | 228.63 | 195.77: close contact in Forge Core Pistons |
| 5 | yes | 1 | 229.55 | 109.97 | 226.95 | 30.75: hornet contact in the 28-31 s wave cluster; 163.60: docked typing hit in the second time segment |
| 6 | yes | 2 | 221.08 | 108.38 | 218.48 | 195.78: close contact in Forge Core Pistons |
| 7 | no | 2 | 239.60 cap | 108.78 | 237.95 | 196.88: close contact in Forge Core Pistons |

Top three life-loss sources:

1. Forge Core, Pistons close-contact window at 195.77-196.88 s:
   **6 lives** (seeds 0, 1, 3, 4, 6 and 7). This is the single largest source in
   the whole survey.
2. Docked hits in the second TIME typing segment at 163.02-163.60 s:
   **2 lives** (seeds 2 and 5). Exact-centre lethal hits indicate glyph-shot or
   carrier impacts rather than terrain or ordinary enemy bullets.
3. The early 28-35 s wave cluster: **2 lives** (seed 2 needle bullet at 34.50 s,
   seed 5 hornet contact at 30.75 s).

Level summary: 6/8 clears inside the report cap, mean lives left **1.75**, mean
time over all capped rows **230.40 s**. Hive Guardian is consistent at
8.23-10.65 s. Forge Core is not: successful fights lasted 26.35-46.67 s, seed 2
was still in Furnace/Pistons progression and undefeated at the cap, and seed 7
was defeated so late (237.95 s) that the 2.6 s clear delay could not finish
before 240 s. Neither unfinished row proves a 75 s in-game escape; both are
measurement-cap failures caused by an overlong fight.

## Ranked imbalance candidates

These are read-only tuning candidates for later tickets, ordered by observed
lives lost first and measurement-cap boss failures second. They should be tried
one at a time, with the same seeds rerun after each probe. The boss-contact
values are based on bot evidence, so they should be treated as lower confidence
for human difficulty even though the pattern is extremely consistent.

1. **Level 5, Forge Core Pistons contact wall — 6 lives.** In
   `data/bosses/forge_core.tres`, subresource `Move_pistons`, change field
   `stop_x`: **1000.0 -> 1060.0**. This moves the active fight position 60 px
   farther right without changing HP, patterns or hitbox sizes; the front hull
   circles no longer begin exactly where the bot is flying at 195-197 s.
2. **Level 5, Forge Core overlong end fight — 2 of 8 rows hit the measurement
   cap.** In `data/bosses/forge_core.tres`, change field `hp`:
   **380.0 -> 320.0**. This is a 15.79% reduction and uses the existing
   Core Warden HP scale as a reference. It targets the seed-2/seed-7 cap failures
   rather than the contact spike; do not combine it blindly with candidate 1.
3. **Level 3, Heart of the Vein Arteries contact wall — 5 lives.** In
   `data/bosses/heart_of_the_vein.tres`, subresource `Move_arteries`, change
   field `stop_x`: **1000.0 -> 1060.0**. The deaths cluster in a 0.63 s absolute
   window on five seeds, all in this phase.
4. **Level 4, Ink Tyrant Brush Burst contact/power-reset loop — 3 lives and
   three 32-34 s boss fights versus about 10 s otherwise.** In
   `data/bosses/ink_tyrant.tres`, subresource `Move_brush`, change field
   `stop_x`: **1000.0 -> 1060.0**. This probes the contact cause without
   reducing boss HP or weakening the patterns.
5. **Level 2, Gatekeeper typing phase overlapping Dreadnought Broadside —
   2 lives and the two slowest level-2 clears.** In `data/bosses/dreadnought.tres`,
   subresource `Phase_broadside`, change field `fire_interval`:
   **1.4 -> 1.8 s**. This reduces incoming volley density by 22.22% while the
   ship is docked and unable to dodge, without changing either boss's health or
   the stage timeline.

Just outside the top five, the level-5 second TIME typing segment also caused
two exact-centre deaths (seeds 2 and 5). If candidate-ranked changes do not
address those rows, a bounded follow-up probe is `data/typing/segments/l5_time2.tres`,
field `glyph_shot_rate`: **1.0 -> 0.75**. It was not ranked above the level-2
overlap because the overlap also coincides with the worst level-2 boss-duration
outliers.

## Test results seen

- Five report commands of the form
  `timeout 240 godot --headless --path . -s tools/balance_report.gd -- --level=N --seeds=0-7`
  all exited 0 and printed eight rows each (40 rows total).
- The temporary event probe also completed all 40 level/seed combinations.
- `timeout 900 tools/run_tests.sh`: exit 0; **263 scripts, 1,078 tests,
  1,077 passing, 1 pending, 0 failing, 40,530 asserts**. The single pending test
  is pre-existing and environmental (`test_impulse_semantics_match_cpu` needs
  RenderingDevice). Godot additionally printed the already-known shutdown leak
  warnings after the passing totals.

## Left and assumptions

- No game content was changed. Every value in the ranked list is a proposed
  follow-up only.
- The survey is a base-power Autopilot measurement, not a full campaign draft
  survey and not a human difficulty measurement.
- Exact damage ownership is unavailable from current events. In particular, the
  close-contact labels rely on death-position and hitbox-geometry inference; a
  future measurement ticket would need an explicit cause/boss-hitbox diagnostic
  to make those labels exact.
- The 240 s report cap is shorter than the theoretical latest end-boss escape on
  levels 4-5. Consequently, cap failures are clear evidence of overlong fights
  but not evidence that the in-game 75 s boss escape fired.
