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
