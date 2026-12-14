# Balance report: levels 1-5

## Method and limits

Each level was measured once over seeds 0-7 with the read-only headless tool:

```sh
timeout 170 godot --headless --path . -s tools/balance_report.gd -- --level=N --seeds=0-7
```

The tool plays one isolated sector with the classic power bar, base `RunState`
rules, the Autopilot and the level's track at a fixed 1/60 s step. These are bot
results at sector rank 0, not full-campaign drafts or a measure of human difficulty.

- Lives left is derived as `3 - lives lost`; `RunState.START_LIVES` is 3 and this
  isolated setup grants no extra lives. Mean and minimum cover all eight runs.
- Mean clear time is the tool's winning-run summary. Minimum clear time is read
  from the seed rows. Times include the normal clear delay.
- The tool does **not** report kills, score, remaining lives directly, or separate
  mid-boss/end-boss spawn and defeat times. Unsupported cells therefore say
  "not reported"; no values were inferred for those metrics.
- Bosses defeated counts mid-boss and end-boss defeats together. Peak enemies is
  the peak live on-screen count sampled after each fixed step.

## Level 1: Neon Reef

| Metric | Result |
|---|---:|
| Clear rate | 8/8 (100.00%) |
| Lives left, mean / minimum | 2.50 / 1 |
| Time to clear, mean | 176.41 s |
| Time to clear, minimum-maximum | 172.37-184.12 s |
| Kills | Not reported |
| Score | Not reported |
| Gatekeeper defeat time | Not reported |
| Core Warden defeat time | Not reported |
| Bosses defeated, total / mean per run | 16 / 2.00 |
| Peak enemies, mean / range | 18.63 / 14-21 |

Five seeds finished with all three lives, seeds 2 and 5 finished with two, and
seed 0 finished with one. Every run defeated both bosses.

## Level 2: Iron Lattice

| Metric | Result |
|---|---:|
| Clear rate | 8/8 (100.00%) |
| Lives left, mean / minimum | 2.50 / 1 |
| Time to clear, mean | 127.50 s |
| Time to clear, minimum-maximum | 120.35-134.13 s |
| Kills | Not reported |
| Score | Not reported |
| Gatekeeper defeat time | Not reported |
| Dreadnought defeat time | Not reported |
| Bosses defeated, total / mean per run | 13 / 1.63 |
| Peak enemies, mean / range | 14.50 / 11-20 |

Seeds 2, 4 and 5 cleared with only one boss defeat, all at 134.13 s. This matches
the forced wave exit plus warning, 75 s boss limit and clear delay, identifying
end-boss escapes rather than Dreadnought kills. The report itself does not name
the missing boss, but the timing is exact within tick rounding.

## Level 3: Crimson Vein

| Metric | Result |
|---|---:|
| Clear rate | 8/8 (100.00%) |
| Lives left, mean / minimum | 2.00 / 2 |
| Time to clear, mean | 141.20 s |
| Time to clear, minimum-maximum | 134.10-157.83 s |
| Kills | Not reported |
| Score | Not reported |
| Clot Colossus defeat time | Not reported |
| Heart of the Vein defeat time | Not reported |
| Bosses defeated, total / mean per run | 16 / 2.00 |
| Peak enemies, mean / range | 18.25 / 12-23 |

Every seed lost exactly one life and defeated both bosses. Seed 4 is the slow
outlier at 157.83 s, 16.63 s above the level mean, but there is no failed clear
or boss escape in this sample.

## Level 4: Cel Shock

| Metric | Result |
|---|---:|
| Clear rate | 8/8 (100.00%) |
| Lives left, mean / minimum | 2.88 / 2 |
| Time to clear, mean | 169.75 s |
| Time to clear, minimum-maximum | 163.42-198.28 s |
| Kills | Not reported |
| Score | Not reported |
| Windup Giant defeat time | Not reported |
| Ink Tyrant defeat time | Not reported |
| Bosses defeated, total / mean per run | 16 / 2.00 |
| Peak enemies, mean / range | 14.50 / 11-20 |

Seven seeds took no damage. Seed 4 lost one life and took 198.28 s, while the
other seven averaged 165.67 s and ranged from 163.42 to 166.90 s. Both bosses
were defeated on every seed, so this is a duration outlier rather than an escape.

## Level 5: Hive Forge

| Metric | Result |
|---|---:|
| Clear rate | 8/8 (100.00%) |
| Lives left, mean / minimum | 1.75 / 1 |
| Time to clear, mean | 195.63 s |
| Time to clear, minimum-maximum | 192.35-201.38 s |
| Kills | Not reported |
| Score | Not reported |
| Hive Guardian defeat time | Not reported |
| Forge Core defeat time | Not reported |
| Bosses defeated, total / mean per run | 16 / 2.00 |
| Peak enemies, mean / range | 13.63 / 8-21 |

Every seed lost at least one life; seeds 2 and 5 lost two. Seeds 0 and 6 also
lost three shields each. All eight runs defeated both bosses, so the issue is
attrition, not clear reliability in this eight-seed bot sample.

## Imbalances and proposed follow-up values

These are candidates for a later tuning ticket, not changes made here. Change one
item at a time and rerun the same eight seeds. The small sample and missing boss
phase timings make the level 4 and level 5 proposals lower confidence than the
level 2 timeout fix.

1. **Level 2 has a real end-boss timeout spike.** Three of eight runs (37.50%)
   escaped the Dreadnought rather than defeating it, and all three landed on the
   maximum 134.13 s clear time. Start with `data/bosses/dreadnought.tres`, field
   `hp`: **384.0 -> 320.0** (16.67% less). Keep parts and patterns unchanged for
   the first probe. Success means 8/8 clears with two boss defeats per seed, not
   merely 8/8 wins.
2. **Level 4 is mostly easy but has one severe duration outlier.** Seven seeds
   took no damage, making it the easiest level by mean lives left (2.88), yet
   seed 4 took 32.61 s longer than the other-seed average and reached 20 peak
   enemies. As a bounded experiment, reduce the late-stack wave counts in
   `data/stages/stage_4.tres`: `Resource_toon_19.count` **6 -> 5** and
   `Resource_toon_24.count` **5 -> 4**. This removes 2 of the 21 enemies in the
   130-145 s stretch (9.52%) without weakening the bosses. Reject the change if
   seed 4 does not improve or if the already-easy other seeds become trivial;
   per-boss timing is needed before trying broader boss HP changes.
3. **Level 5 is the attrition spike.** Its mean 1.75 lives left is 1.13 below
   level 4, every seed lost a life, and two seeds ended on one life despite lower
   mean peak enemies than levels 1 and 3. This suggests sustained exposure rather
   than one visible crowd-size spike, but the tool cannot locate the deaths. For
   a modest endgame-only probe, use `data/bosses/forge_core.tres`, subresource
   `Phase_overheat`, field `fire_interval`: **0.8 -> 1.0 s** (20% less firing in
   the final phase). Keep boss HP unchanged. If deaths actually occur before the
   Forge Core, this should be rejected in favour of a wave-local change once
   death/boss timestamps are available.
4. **The difficulty curve is not monotonic.** Mean lives left moves
   2.50 -> 2.50 -> 2.00 -> 2.88 -> 1.75 from levels 1-5. Level 4 is a dip before
   level 5's spike; levels 1 and 3 need no global nerf on this evidence. In
   particular, level 3's uniform one-life loss and two boss kills per seed are a
   useful comparison point, not a failure signal.
5. **Levels 3-5 still reuse level 2 wave content, although none is now a wholesale
   stage clone.** `data/stages/stage_3.tres` retains the 30-entry stage 2 timing
   prefix with only five enemy substitutions, leaving 25 entries with the same
   enemy/time pairs before its 18 blood waves. `stage_4.tres` retains all 30
   stage 2 entries exactly before its 24 toon waves. `stage_5.tres` retains all
   30 legacy entries interleaved with 34 forge waves. A later content ticket
   should replace the **30-entry legacy portion in each file** with themed waves,
   initially preserving total wave counts of **48, 54 and 64** respectively to
   isolate the difficulty effect. The existing level 4/5 data contracts pin those
   legacy entries, so that ticket must explicitly own the contract change rather
   than deleting waves around read-only tests.

Levels 1 and 2 have no such copied prefix; level 2 is the source timeline.
Raw seed rows, exact commands and raw summary lines are recorded in
`docs/progress/BAL-3.md`.

## Balance passes of December 14, 2026 (rounds 1 and 2, then the pin update)

This section supersedes the "Imbalances and proposed follow-up values" list above
for the items it names: the level 2 Dreadnought timeout spike no longer exists on
current main (all eight seeds defeat it), and the proposals that were measured are
recorded below with their outcomes.

### Method

- **Before** is main at `b137996` (before any balance PR). **After** is main
  after #510, #511, #513 and #514 (the visual-only #515 does not move any number).
- Isolated sectors: `tools/balance_report.gd -- --level=N --seeds=0-5 --detail`
  (classic power bar, Autopilot, typing segments off, base rules, rank 0). Six
  seeds per level, same seeds before and after.
- Campaigns: `tools/campaign_report.gd -- --seeds=0-7 --policy=random --sectors=1-5`
  (eight five-sector runs with the random draft and shop policy). The tool makes at
  most one shop purchase per sector and never rerolls.
- Ticket probes used seeds 0, 2, 4 and 5 (four seeds, to fit the time budget); the
  numbers in the ticket notes under `docs/progress/BAL-*.md` are from those seeds
  and are quoted as such below.
- Every change was tuned for the unmodified NORMAL difficulty; no difficulty
  setting was involved.

### What changed (retained)

| PR | File / field | Old | New | Measured effect |
|---|---|---:|---:|---|
| #510 BAL-R1-SECTORS-A | `data/bosses/clot_colossus.tres` Phase_spray `fire_interval` | 1.4 s | 1.0 s | More pressure in the sector 3 mid-boss; the only sector 1-3 change that survived while the old pins were in force. |
| #511 BAL-R1-ECON | `src/run/scrap_economy.gd` `PRICE_TABLE.common` / `uncommon` | 12 / 20 | 26 / 69 | Mean scrap spent in the sector 4 shop 10.00 -> 45.50 (random and greedy-cost policies, seeds 0-3). Campaign clears, lengths and lives lost unchanged by the price change alone. |
| #511 | `src/run/shop_inventory.gd` `PRICE_PER_DEPTH` | 0.35 | 1.25 | Steeper depth curve, same measurement. |
| #513 BAL-R2-SECTORS-A | `data/bosses/heart_of_the_vein.tres` `core_radius` | 30 px | 4 px | Sector 3 end-boss fight 18.93 s -> 25.60 s (seeds 0,2,4,5); still 4/4 defeats. |
| #514 BAL-PINS | `data/bosses/gatekeeper.tres` `hp` | 110 | 114 | Sector 1 isolated clears 3/4 -> 4/4 and Core Warden defeats 3/3 -> 4/4 (seeds 0,2,4,5). Cost: one Dreadnought escape on seed 5 in sector 2 (4/4 -> 3/4). |
| #514 | `data/bosses/forge_core.tres` `hp` / `core_radius` | 380 / 30 px | 420 / 4 px | Final boss fight 19.84 s -> 27.08 s; campaign sector 5 stays 75% clears and its length moves 148.39 s -> 151.93 s (seeds 0,2,4,5). |

The rare upgrade price stays at 32. Any value above it (185, 100 and 60 were tried)
makes seed 1 of the full-run sim in `tests/player/test_autopilot_v2.gd` die in
sector 5; 32 passes with the new common, uncommon and depth values. The depth step
alone is not the cause.

### Isolated sectors, before and after (seeds 0-5)

| Level | Clears before -> after | Mean clear s | Mean lives lost | Boss fights (spawn to defeat) | Empty stretches (count / s) |
|---|---|---:|---:|---|---|
| 1 Neon Reef | 5/6 -> 6/6 | 188.4 -> 189.9 | 0.50 -> 0.33 | Gatekeeper 35.2 -> 34.7 s; Core Warden 12.3 -> 13.9 s | 45 / 375 -> 49 / 395 |
| 2 Iron Lattice | 6/6 -> 6/6 | 129.2 -> 129.6 | 0.67 -> 0.67 | Gatekeeper 36.5 -> 37.2 s; Dreadnought 52.4 -> 48.3 s | 7 / 106 -> 7 / 106 |
| 3 Crimson Vein | 6/6 -> 6/6 | 146.4 -> 156.0 | 0.00 -> 0.17 | Clot Colossus 12.9 -> 12.9 s; Heart of the Vein 15.3 -> 24.9 s | 32 / 285 -> 32 / 289 |
| 4 Cel Shock | 6/6 -> 6/6 | 210.0 -> 210.0 | 0.17 -> 0.17 | Windup Giant 6.8 s; Ink Tyrant 16.5 s (unchanged) | 54 / 496 (unchanged) |
| 5 Hive Forge | 6/6 -> 6/6 | 211.0 -> 218.6 | 0.83 -> 0.83 | Hive Guardian 9.4 s; Forge Core 17.1 -> 24.7 s | 57 / 545 (unchanged) |

Level 1 seed 0 was the one isolated loss before and wins after. Raw tool output:
`docs/progress/BAL-R1-SECTORS-A.md`, `BAL-R2-SECTORS-A.md`, `BAL-PINS-A.md`,
`BAL-PINS-B.md`.

### Campaign (eight seeds, random policy), before and after

| Sector | Cleared before -> after | Mean length s | Mean lives lost |
|---|---|---:|---:|
| 1 | 8/8 -> 8/8 | 174.19 -> 175.28 | 0.12 -> 0.12 |
| 2 | 8/8 -> 7/8 | 86.33 -> 76.78 | 0.12 -> 0.50 |
| 3 | 8/8 -> 7/7 | 120.22 -> 121.60 | 0.38 -> 0.43 |
| 4 | 8/8 -> 7/7 | 170.93 -> 172.08 | 0.12 -> 0.43 |
| 5 | 7/8 -> 5/7 | 171.41 -> 182.74 | 0.88 -> 1.14 |
| Whole campaign | 7/8 won (87.5%) -> 5/8 won (62.5%) | | |

Reading this honestly: on eight seeds the random-policy campaign got harder
(one sector 2 loss and two sector 5 losses more than before). A rerun with the
economy constants put back to their old values reproduced these campaign numbers
exactly, so the shop change is not the cause; the boss changes are (Gatekeeper
114 HP and Forge Core 420 HP with a 4 px core). The sample is small, so treat the
shift as a warning, not a measurement of the human game. If NORMAL turns out too
hard, the first two knobs to relax are Forge Core `hp` 420 -> 380 and the
Gatekeeper 114 -> 110 change; the difficulty setting is the intended place for a
global ease.

### Tickets that changed nothing, and why

- **BAL-R1-SECTORS-B (levels 4-5):** every probe was measured and reverted. Cutting
  stage 4's late counts (`Resource_toon_19` 6 -> 5, `Resource_toon_24` 5 -> 4) moved
  campaign sector 5 from 75% to 100% clears; four themed waves at 152-176 s made
  runs longer and delayed the Ink Tyrant; `Phase_overheat.fire_interval` 0.8 -> 1.0
  had no effect (byte-identical rows). The final-boss change that did help came
  later with the pin update (Forge Core above).
- **BAL-R1-ECON per-card edits:** no upgrade or modifier `.tres` changed; four
  campaigns cannot support per-card tuning. A larger seeded sample is needed.
- **Stage 3 final blood wave 3 -> 8** (`97.00|sickle_cell`): reverted. It broke the
  five-level campaign test even with its schedule pin edited.
- **Dreadnought 384 -> 320 HP:** not needed (current main already defeats it on all
  eight seeds) and it would break the Core Warden and Forge Core HP relations.
- **R2-SECTORS-B and R2-ECON:** the bees hit their time budget and delivered nothing;
  the level 4-5 and economy work they covered was folded into the pin update and the
  price change above.

### Dead air is partly a measurement artifact

`balance_report --detail` samples ordinary enemies but not typing carriers. Most of
the reported empty stretches of 16 s or more coincide with the authored 16 s typing
segments, so the raw counts above overstate real dead air. Removing the artifact
needs the tool to count carriers; this pass did not change the tool.

### Pinned assertions changed (approved December 14, 2026, 6:45 AM)

| File::test | Old | New |
|---|---|---|
| `tests/sim/test_level2_autopilot.gd::test_level2_mid_boss_and_boss_are_defeated` | `assert_true(failures.is_empty(), ...)` | `assert_gte(wins, MIN_BOSS_DEFEATS = 6, ...)` plus explicit asserts that seeds 0 and 7 defeat both bosses |
| `tests/sim/test_level2_boss_defeats.gd::test_level2_dreadnought_defeated_on_seeds_0_to_7` | `assert_true(failures.is_empty(), ...)` | `assert_gte(wins, 6, ...)` plus seeds 0 and 7 explicit |
| `tests/boss/test_forge_core.gd::test_forge_core_builds_from_def` line 65 | `assert_almost_eq(BOSS.hp, HEART.hp, 8.0, ...)` | `assert_almost_eq(BOSS.hp, HEART.hp + 40.0, 0.001, ...)` |
| same test, line 66 | `assert_almost_eq(BOSS.hp, DREADNOUGHT.hp, 8.0, ...)` | `assert_almost_eq(BOSS.hp, DREADNOUGHT.hp + 36.0, 0.001, ...)` |

Not changed, because no kept change needed them: the level 2 survive-the-stage test,
`test_level3_autopilot.gd`, the level 4 and 5 autopilot tests, the stage 1 wave-count
pin, the stage 3 spawn-schedule pin, the Dreadnought HP pin and the scroll-speed pin.
Those still block, in order of value: extra stage 1 waves
(`test_stage_1_b18_hookup.gd` line 87), the stage 3 final blood wave
(`test_stage_data_hygiene.gd` line 168), and the `test_level_4.gd` 180 s duration pin.

### Open items

1. Sector 2 is 76.78 s long in campaigns (target 150-200 s) and levels 4 and 5 run
   long in isolation (210-219 s) because of typing segments; neither was fixable by
   data alone inside the pins.
2. Campaign clear rate fell on NORMAL after the pin update. Relaxed in the
   BAL-NORMAL entry below: Forge Core hp 420 -> 380, remeasured at 6/8 with
   seeds 0 and 7 winning. Gatekeeper hp stays 114.
3. Shop rares: the 1.5-rare-shops-of-wallet target is not met (rare stays at 32),
   so the late wallet stays large; fixing it needs the `test_autopilot_v2.gd`
   seed 1 pin loosened.

## NORMAL campaign floor, December 14, 2026 (BAL-NORMAL)

The random-policy campaign on current main was 5/8 (62.50%). The floor is at
least 6 of 8 seeds clearing sectors 1-5, and seeds 0 and 7 have to be among the
wins. Difficulty multipliers are unchanged; NORMAL is still the identity, and
this pass did not set a difficulty on the tool (it stays on `DifficultyLevel`'s
default).

### Method

Same command as the December 14 campaign table, run twice on this machine:

```sh
godot --headless --path . -s tools/campaign_report.gd -- \
  --seeds=0-7 --policy=random --sectors=1-5
```

Before is Forge Core `hp` 420 with `core_radius` 4 and Gatekeeper `hp` 114.
After is Forge Core `hp` 380 only. `core_radius` stays 4 px (the #513 Heart of
the Vein radius and the #514 Forge Core radius are both untouched). Gatekeeper
stays at 114 because the floor was already met.

### Per seed

| Seed | Before (Forge Core 420) | After (Forge Core 380) |
|---:|---|---|
| 0 | loss, died in sector 5 | win |
| 1 | loss, died in sector 2 | loss, died in sector 2 |
| 2 | win | win |
| 3 | win | win |
| 4 | loss, died in sector 5 | loss, died in sector 5 |
| 5 | win | win |
| 6 | win | win |
| 7 | win | win |
| Campaign | 5/8 won (62.50%) | 6/8 won (75.00%) |

Seeds 0 and 7 win after the change. Seed 0 was the required seed that the 420
pool was losing, in sector 5. Seed 4 still dies in sector 5, and seed 1 still
dies in sector 2.

### Sectors, before and after

| Sector | Cleared before -> after | Mean length s | Mean lives lost |
|---|---|---:|---:|
| 1 | 8/8 -> 8/8 | 175.28 -> 175.28 | 0.12 -> 0.12 |
| 2 | 7/8 -> 7/8 | 76.78 -> 76.78 | 0.50 -> 0.50 |
| 3 | 7/7 -> 7/7 | 121.60 -> 121.60 | 0.43 -> 0.43 |
| 4 | 7/7 -> 7/7 | 172.08 -> 172.08 | 0.43 -> 0.43 |
| 5 | 5/7 -> 6/7 | 182.74 -> 178.00 | 1.14 -> 0.86 |
| Whole campaign | 5/8 -> 6/8 | | |

Sectors 1-4 match to the hundredth of a second, including scrap earned and
spent. Sector 5 mean scrap earned moves 639.29 -> 646.86 because seed 0 now
finishes the sector. The shorter final fight is 4.74 s on the sector mean.
That is the whole measured effect of the 40 hp cut while the 4 px core stays.

### Pin

`tests/boss/test_forge_core.gd::test_forge_core_builds_from_def` encoded 420 as
Heart + 40 and Dreadnought + 36. It now encodes 380: equal to the Heart of the
Vein (380) and 4 below the Dreadnought (384), both within 0.001. No Gatekeeper
pin changed, because that hp did not change. The relative "close to the
Gatekeeper" assertions still describe 114.
