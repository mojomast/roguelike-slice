# BAL-R2-SECTORS-A progress

## Status

**Complete.** One data-only change is retained: `heart_of_the_vein.tres` `core_radius` **30.0 -> 4.0 px**. It extends the sector-3 end-boss fight past 25 seconds and improves isolated and campaign duration without changing clear rate, lives, empty-stretch metrics, boss defeats, or campaign wins. Every other probe was reverted. Final verification is 147 passing tests plus one pre-existing pending test, with zero failures.

## Method and round-1 carryover

Current main already contains round 1. In particular, `clot_colossus.tres` keeps `Phase_spray.fire_interval = 1.0`; round 2 does not undo it. The rejected probes listed in `BAL-R1-SECTORS-A.md` and `BAL-R1-SECTORS-B.md` are not repeated.

The project was imported once with `timeout 600 godot --headless --path . --import`. `tools/content_report.gd` then loaded 446 resources and confirmed the stage enemy rosters. Every isolated probe uses the same four seeds, **0, 2, 4, 5**, the classic power bar, base rules and one level per invocation:

```sh
timeout 600 godot --headless --path . -s tools/balance_report.gd -- --level=1 --seeds=0,2,4,5 --detail
timeout 600 godot --headless --path . -s tools/balance_report.gd -- --level=2 --seeds=0,2,4,5 --detail
timeout 600 godot --headless --path . -s tools/balance_report.gd -- --level=3 --seeds=0,2,4,5 --detail
```

The campaign comparison uses the same seeds and the seeded `random` policy:

```sh
timeout 600 godot --headless --path . -s tools/campaign_report.gd -- --seeds=0,2,4,5 --sectors=1-3
```

Isolated lives left is `3 - mean lives lost`. Empty stretches are the detail tool's `>= 4 s, no boss` samples; the tool samples normal enemies but not typing carriers. Mean clear time includes the normal clear delay. End-boss fight time below is `mean defeat - mean spawn`, including the authored entrance.

## BEFORE: round-1 end, real tool output

### Sector 1 BEFORE

```text
Balance report: level_1
| Seed | Won | Ticks | Clear (s) | Lives lost | Damage taken | Shield lost | Bosses defeated | Peak enemies |
|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|
| 0 | false | 7792 | 129.87 | 3 | 3 | 0 | 1 | 17 |
| 2 | true | 11332 | 188.87 | 0 | 0 | 0 | 2 | 19 |
| 4 | true | 11249 | 187.48 | 0 | 0 | 0 | 2 | 19 |
| 5 | true | 11342 | 189.03 | 0 | 0 | 0 | 2 | 16 |
SUMMARY runs=4 wins=3 win_rate=75.0% mean_clear_s=188.46 max_clear_s=189.03
Runs: 4 | Total kills: 692 | Mean kills: 173.0 | Total score: 435655 | Mean score: 108913.75
Empty stretches: Count 28 | Total length 234.0 s
Core Warden: mean spawn 173.45 s | mean defeat 185.86 s | defeated/spawned 3/3
Gatekeeper: mean spawn 23.02 s | mean defeat 61.33 s | defeated/spawned 4/4
```

### Sector 2 BEFORE

```text
Balance report: level_2
| Seed | Won | Ticks | Clear (s) | Lives lost | Damage taken | Shield lost | Bosses defeated | Peak enemies |
|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|
| 0 | true | 7995 | 133.25 | 0 | 0 | 0 | 2 | 20 |
| 2 | true | 8167 | 136.12 | 2 | 2 | 0 | 2 | 20 |
| 4 | true | 7265 | 121.08 | 0 | 0 | 0 | 2 | 23 |
| 5 | true | 8689 | 144.82 | 1 | 1 | 0 | 2 | 21 |
SUMMARY runs=4 wins=4 win_rate=100.0% mean_clear_s=133.82 max_clear_s=144.82
Runs: 4 | Total kills: 387 | Mean kills: 96.75 | Total score: 624295 | Mean score: 156073.75
Empty stretches: Count 5 | Total length 72.0 s
Dreadnought: mean spawn 74.59 s | mean defeat 131.22 s | defeated/spawned 4/4
Gatekeeper: mean spawn 48.65 s | mean defeat 87.45 s | defeated/spawned 4/4
```

Every seed has the same 16-33 s reported empty stretch while the opening typing segment holds the wave clock. There is no Dreadnought timeout in this sample; all four seeds defeat both bosses. The old 384 -> 320 HP candidate is therefore not retried.

### Sector 3 BEFORE

```text
Balance report: level_3
| Seed | Won | Ticks | Clear (s) | Lives lost | Damage taken | Shield lost | Bosses defeated | Peak enemies |
|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|
| 0 | true | 8861 | 147.68 | 0 | 0 | 0 | 2 | 10 |
| 2 | true | 9592 | 159.87 | 1 | 1 | 0 | 2 | 10 |
| 4 | true | 8686 | 144.77 | 0 | 0 | 0 | 2 | 9 |
| 5 | true | 8860 | 147.67 | 0 | 0 | 0 | 2 | 9 |
SUMMARY runs=4 wins=4 win_rate=100.0% mean_clear_s=150.0 max_clear_s=159.87
Runs: 4 | Total kills: 624 | Mean kills: 156.0 | Total score: 706539 | Mean score: 176634.75
Lives lost by cause: enemy:heart_of_the_vein = 1
Empty stretches: Count 21 | Total length 194.0 s
Heart of the Vein: mean spawn 128.47 s | mean defeat 147.40 s | defeated/spawned 4/4
Clot Colossus: mean spawn 48.65 s | mean defeat 61.77 s | defeated/spawned 4/4
```

### Campaign BEFORE

```text
Campaigns: 4 played, 4 won (100.00%)
| Sector | Attempts | Cleared | Clear rate | Mean length (s) | Mean lives lost |
|---:|---:|---:|---:|---:|---:|
| 1 | 4 | 4 | 100.00% | 175.45 | 0.25 |
| 2 | 4 | 4 | 100.00% | 72.61 | 0.00 |
| 3 | 4 | 4 | 100.00% | 118.44 | 0.25 |
```

### BEFORE goal summary

| Metric | Sector 1 | Sector 2 | Sector 3 |
|---|---:|---:|---:|
| Clear rate | 75.00% | 100.00% | 100.00% |
| Mean clear seconds | 188.46 | 133.82 | 150.00 |
| Mean lives left | 2.25 | 2.25 | 2.75 |
| Empty count / seconds | 28 / 234 | 5 / 72 | 21 / 194 |
| End-boss defeats | 3/3 | 4/4 | 4/4 |
| Mid-boss defeats | 4/4 | 4/4 | 4/4 |
| End-boss spawn-to-defeat seconds | 12.41 | 56.63 | 18.93 |

## Tuning log

### Retained change

| File | Field | Old | New | Evidence |
|---|---|---:|---:|---|
| `data/bosses/heart_of_the_vein.tres` | `core_radius` | 30.0 px | 4.0 px | Sector 3 keeps 4/4 clears, 4/4 Heart defeats and 4/4 Clot defeats, loses the same one life total, keeps the same empty metrics, and extends the Heart fight from 18.93 to 25.60 s. Campaign sector 3 lengthens from 118.44 to 133.24 s with no clear-rate or life-loss regression. |

The smaller radius also scales the authored core sprite through the existing `BossFactory`; no sprite key, mechanic, HP pool, pattern, enemy, source file, or test changed.

### Rejected probes and refinements

| Probe | Old -> new | Real measured result and decision |
|---|---|---|
| Heart core radius | 30 -> 24 px | Mean clear 150.00 -> 150.59 s; fight 18.93 -> 19.52 s. Same one life and 21 / 194 empty metrics. Refined because it missed the 25 s target. |
| Heart core radius | 24 -> 18 px | Mean 151.74 s; fight 20.67 s. Same lives and empty metrics. Refined. |
| Heart core radius | 18 -> 12 px | Mean 154.06 s; fight 22.99 s. Same lives and empty metrics. Refined. |
| Heart core radius | 12 -> 10 px | Mean 154.37 s; fight 23.30 s. Same lives and empty metrics. Passed the boss-duel probe at this value; refined. |
| Heart core radius | 10 -> 8 px | Mean 155.29 s; fight 24.22 s. Same lives, score and empty metrics. Refined. |
| Heart core radius | 8 -> 6 px | Mean 155.71 s; fight 24.64 s. Same lives, score and empty metrics. Refined once more to the retained 4 px value. |
| Heart `core_damage_mult` at the original 30 px radius | 1.0 -> 0.75 | **Rejected.** Mean clear fell to 148.17 s, fight shortened to 17.10 s, and seed 2's life loss disappeared (one life total -> zero). Longer effective HP changed the fight's damage/dodge sequence rather than helping the targets. |
| Stage 3 final blood wave `Resource_blood_14.interval` | 0.6 -> 2.0 s | **Rejected.** With the 10 px Heart probe active, clear stayed 154.37 s and empty stayed 21 / 194, while score fell 706579 -> 706279. The pinned time/enemy/count schedule was unchanged, but the probe had no useful density effect. |
| Core Warden core radius | 24 -> 12 px | Isolated mean 188.46 -> 191.36 s and fight 12.41 -> 15.31 s, with the same 75% clear rate and empty metrics. **Rejected on campaign regression:** campaigns fell 4/4 -> 3/4, sector 1 lives lost rose 0.25 -> 0.50, and sector 2 clear rate fell 100% -> 75%. Removing Dreadnought's candidate left this campaign output identical, isolating the regression to the sector-1 change/carryover. |
| Dreadnought core radius | 26 -> 18 px | Mean 133.82 -> 133.78 s; no useful effect. Reverted. |
| Dreadnought exposing-turret hitboxes | 48 -> 40 px each | **Rejected.** Mean rose to 138.25 s, but seed 5 escaped the Dreadnought: end-boss defeats 4/4 -> 3/4 and that seed's total boss defeats 2 -> 1. Exact pinned assertion is recorded below. |
| Dreadnought exposing-turret hitboxes | 48 -> 44 px each | All four seeds still defeated both bosses and mean rose only to 134.65 s. Score fell 624295 -> 624255 and maximum clear shortened 144.82 -> 143.27 s. Not retained: the 0.83 s isolated gain did not address the 150 s goal, and campaign output was identical with and without this candidate while the Core Warden probe was active. |

The Dreadnought 384 -> 320 HP candidate, turret-HP increase, Gatekeeper-HP increase, Heart-HP increase, Heart entrance/death-time probes, stage typing-grace change, and final-wave time/count probes were already rejected in round 1 and were not repeated.

## AFTER: round-2 end, real tool output

The only final data difference is the retained Heart radius. Final sector 1 and 2 measurements reproduced BEFORE exactly.

### Sector 1 AFTER

```text
Balance report: level_1
| Seed | Won | Ticks | Clear (s) | Lives lost | Damage taken | Shield lost | Bosses defeated | Peak enemies |
|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|
| 0 | false | 7792 | 129.87 | 3 | 3 | 0 | 1 | 17 |
| 2 | true | 11332 | 188.87 | 0 | 0 | 0 | 2 | 19 |
| 4 | true | 11249 | 187.48 | 0 | 0 | 0 | 2 | 19 |
| 5 | true | 11342 | 189.03 | 0 | 0 | 0 | 2 | 16 |
SUMMARY runs=4 wins=3 win_rate=75.0% mean_clear_s=188.46 max_clear_s=189.03
Runs: 4 | Total kills: 692 | Mean kills: 173.0 | Total score: 435655 | Mean score: 108913.75
Empty stretches: Count 28 | Total length 234.0 s
Core Warden: mean spawn 173.45 s | mean defeat 185.86 s | defeated/spawned 3/3
Gatekeeper: mean spawn 23.02 s | mean defeat 61.33 s | defeated/spawned 4/4
```

### Sector 2 AFTER

```text
Balance report: level_2
| Seed | Won | Ticks | Clear (s) | Lives lost | Damage taken | Shield lost | Bosses defeated | Peak enemies |
|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|
| 0 | true | 7995 | 133.25 | 0 | 0 | 0 | 2 | 20 |
| 2 | true | 8167 | 136.12 | 2 | 2 | 0 | 2 | 20 |
| 4 | true | 7265 | 121.08 | 0 | 0 | 0 | 2 | 23 |
| 5 | true | 8689 | 144.82 | 1 | 1 | 0 | 2 | 21 |
SUMMARY runs=4 wins=4 win_rate=100.0% mean_clear_s=133.82 max_clear_s=144.82
Runs: 4 | Total kills: 387 | Mean kills: 96.75 | Total score: 624295 | Mean score: 156073.75
Empty stretches: Count 5 | Total length 72.0 s
Dreadnought: mean spawn 74.59 s | mean defeat 131.22 s | defeated/spawned 4/4
Gatekeeper: mean spawn 48.65 s | mean defeat 87.45 s | defeated/spawned 4/4
```

### Sector 3 AFTER

```text
Balance report: level_3
| Seed | Won | Ticks | Clear (s) | Lives lost | Damage taken | Shield lost | Bosses defeated | Peak enemies |
|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|
| 0 | true | 9174 | 152.9 | 0 | 0 | 0 | 2 | 10 |
| 2 | true | 10119 | 168.65 | 1 | 1 | 0 | 2 | 10 |
| 4 | true | 9104 | 151.73 | 0 | 0 | 0 | 2 | 9 |
| 5 | true | 9204 | 153.4 | 0 | 0 | 0 | 2 | 9 |
SUMMARY runs=4 wins=4 win_rate=100.0% mean_clear_s=156.67 max_clear_s=168.65
Runs: 4 | Total kills: 630 | Mean kills: 157.5 | Total score: 706619 | Mean score: 176654.75
Lives lost by cause: enemy:heart_of_the_vein = 1
Empty stretches: Count 21 | Total length 194.0 s
Heart of the Vein: mean spawn 128.47 s | mean defeat 154.07 s | defeated/spawned 4/4
Clot Colossus: mean spawn 48.65 s | mean defeat 61.77 s | defeated/spawned 4/4
```

### Campaign AFTER

```text
Campaigns: 4 played, 4 won (100.00%)
| Sector | Attempts | Cleared | Clear rate | Mean length (s) | Mean lives lost |
|---:|---:|---:|---:|---:|---:|
| 1 | 4 | 4 | 100.00% | 175.45 | 0.25 |
| 2 | 4 | 4 | 100.00% | 72.61 | 0.00 |
| 3 | 4 | 4 | 100.00% | 133.24 | 0.25 |
```

## BEFORE -> AFTER comparison and goal status

| Metric | Sector 1 | Sector 2 | Sector 3 |
|---|---:|---:|---:|
| Clear rate BEFORE -> AFTER | 75.00% -> 75.00% | 100.00% -> 100.00% | 100.00% -> 100.00% |
| Mean clear seconds BEFORE -> AFTER | 188.46 -> 188.46 | 133.82 -> 133.82 | 150.00 -> 156.67 |
| Mean lives left BEFORE -> AFTER | 2.25 -> 2.25 | 2.25 -> 2.25 | 2.75 -> 2.75 |
| Empty count / seconds BEFORE -> AFTER | 28 / 234 -> 28 / 234 | 5 / 72 -> 5 / 72 | 21 / 194 -> 21 / 194 |
| Total kills BEFORE -> AFTER | 692 -> 692 | 387 -> 387 | 624 -> 630 |
| Total score BEFORE -> AFTER | 435655 -> 435655 | 624295 -> 624295 | 706539 -> 706619 |
| End-boss defeats BEFORE -> AFTER | 3/3 -> 3/3 | 4/4 -> 4/4 | 4/4 -> 4/4 |
| Mid-boss defeats BEFORE -> AFTER | 4/4 -> 4/4 | 4/4 -> 4/4 | 4/4 -> 4/4 |
| End-boss fight seconds BEFORE -> AFTER | 12.41 -> 12.41 | 56.63 -> 56.63 | 18.93 -> 25.60 |
| Campaign mean length BEFORE -> AFTER | 175.45 -> 175.45 | 72.61 -> 72.61 | 118.44 -> 133.24 |
| Campaign mean lives lost BEFORE -> AFTER | 0.25 -> 0.25 | 0.00 -> 0.00 | 0.25 -> 0.25 |

- **End-boss target:** sector 3 now exceeds 25 s and remains beatable on every sampled seed. Sector 2 was already above 25 s. Sector 1 remains below 25 s because its helpful radius probe regressed the campaign and was reverted.
- **Run length:** isolated sectors 1 and 3 are inside 150-200 s. Sector 2 remains below 150 s in both isolated and campaign measurements; campaign sector 3 also remains below the band despite improving to 133.24 s.
- **Escalation:** isolated mean lives left is 2.25 -> 2.25 -> 2.75 across sectors 1-3, so no later sector is easier by more than 0.5 mean lives.
- **Clear rate:** sector 1 is in the 70-95% band. Sectors 2 and 3 remain at 100% because their read-only eight-seed contracts require every seed to survive and defeat both bosses.
- **Dead air:** unmet and unchanged in the final diff. The failed interval probe did not alter the samples. The shared 16-33 s gap in sectors 2/3 is an opening typing segment, and this tool does not count typing carriers as normal enemies; adding normal waves from that metric alone is not justified.
- **No other regression:** the retained diff preserves campaign wins, every sector's clear rate and lives, all boss defeats, and all focused tests. Sector-3 kills/score increase slightly.

## Exact read-only blockers and constraints

No existing test was edited, skipped, or weakened.

1. **Dreadnought exposing-turret hitboxes 48 -> 40 px**
   - File/test: `tests/sim/test_level2_boss_defeats.gd::test_level2_dreadnought_defeated_on_seeds_0_to_7`.
   - Assertion: `assert_true(failures.is_empty(), "\n".join(failures))`.
   - Old/new measurement: Dreadnought defeats **4/4 -> 3/4** on seeds 0, 2, 4, 5; seed 5 escaped, so its total boss count was **2 -> 1**. The invalid configuration was reverted before the final eight-seed test, which passes 1/1.

2. **Stage 1 wave additions**
   - File/test: `tests/levels/test_stage_1_b18_hookup.gd::test_stage_1_existing_waves_unchanged`.
   - Assertion: `assert_eq(STAGE.waves.size(), EXISTING_WAVES.size() + appended, "only the new splitter/lancer waves (if any) were appended")`.
   - Current count is 22 (20 pinned entries plus splitter/lancer); any added wave makes 23 and fails. No stage-1 wave edit was applied. The sector-1 scroll-speed alternative is separately pinned at 90.0 by `tests/stage/test_track_world.gd::test_scroll_locks_when_the_boss_spawns`.

3. **Stage 3 spawn-schedule edits**
   - File/test: `tests/stage/test_stage_data_hygiene.gd::test_stage_spawn_schedule_unchanged`.
   - Assertion: `assert_eq(_schedule_signature(stage3), STAGE_3_SCHEDULE, "stage_3 sorted (time, enemy, count) spawn schedule is unchanged")`.
   - Adding a wave or changing a wave's time/enemy/count fails this exact snapshot. Only an interval probe was attempted; it was reverted for having no benefit. The final file is byte-identical to BEFORE.

4. **Stage 2 additions and duration changes have cross-level effects**
   - `tests/levels/test_level_3.gd::test_stage_3_wave_times_and_counts_match_stage_2_prefix` checks every stage-2 index's time, count, interval, formation, lane, spacing, snake fields, mirroring and drop rule. A stage-2 addition therefore requires a matching stage-3 prefix insertion, which blocker 3 forbids.
   - The same file's `test_stage_3_waves_name_known_enemies` requires every extra blood wave to be later than `STAGE_2.duration`. Raising stage 2/3 duration to 55 s or more also invalidates the first extra wave at 55 s; a smaller increase adds empty time without solving the 150 s target. No such change was retained.

5. **HP relationships constrain the simple end-boss HP lever**
   - `tests/boss/test_dreadnought.gd::test_dreadnought_builds_from_def`: `assert_almost_eq(BOSS.hp, WARDEN.hp * 1.2, 5.0, "about 1.2x the Core Warden's pool")`.
   - `tests/boss/test_heart_of_the_vein.gd::test_heart_builds_from_def`: `assert_almost_eq(BOSS.hp, DREADNOUGHT.hp, 8.0, "its pool is close to the Dreadnought's")`.
   - These also link later-boss contracts to the same pools. Large Core Warden or Heart HP edits are therefore not independent data changes within this lease. Round 1's small HP probes were not repeated.

6. **Clear-rate target versus pinned tests**
   - `tests/sim/test_level2_autopilot.gd` and `test_level2_boss_defeats.gd` require all eight seeds to survive and defeat Dreadnought.
   - `tests/sim/test_level3_autopilot.gd::test_level3_seeds_0_to_7_survive_the_blood_stage` and `test_level3_mid_boss_and_boss_are_defeated` require all eight seeds and both bosses.
   - The 70-95% goal and intentionally failing one of those same pinned seeds are incompatible. The read-only tests take precedence.

## Focused tests

Every row was run separately as `timeout 600 tools/run_tests.sh -gselect=<file>.gd`. The full GUT suite was **not** run locally. Final totals: **36 invocations, 37 scripts, 148 tests, 7,564 asserts; 147 passed, 1 pre-existing pending, 0 failed.**

| Test file | Tests | Asserts | Final result |
|---|---:|---:|---|
| `test_level1_autopilot.gd` | 2 | 2 | 2/2 passed |
| `test_level2_autopilot.gd` | 2 | 2 | 2/2 passed |
| `test_level2_boss_defeats.gd` | 1 | 1 | 1/1 passed |
| `test_level3_autopilot.gd` | 3 | 4 | 3/3 passed, including the time budget |
| `test_boss_duels.gd` | 10 | 56 | 10/10 passed |
| `test_enemy_durability_table.gd` | 3 | 265 | 3/3 passed |
| `test_heart_of_the_vein.gd` | 3 | 81 | 3/3 passed |
| `test_heart_of_the_vein_probe.gd` | 1 | 3 | 1/1 passed |
| `test_core_sprites_l3.gd` | 2 | 56 | 2/2 passed |
| `test_forge_core.gd` | 3 | 83 | 3/3 passed |
| `test_ink_tyrant.gd` | 3 | 84 | 3/3 passed |
| `test_clot_colossus.gd` | 3 | 46 | 3/3 passed |
| `test_dreadnought.gd` | 3 | 33 | 3/3 passed |
| `test_gatekeeper.gd` | 3 | 29 | 3/3 passed |
| `test_leech_queen.gd` | 3 | 63 | 3/3 passed |
| `test_aneurysm.gd` | 3 | 51 | 3/3 passed |
| `test_boss_data_lint.gd` | 7 across 2 scripts | 1319 | 7/7 passed |
| `test_boss.gd` | 4 | 10 | 4/4 passed |
| `test_boss_parts.gd` | 4 | 23 | 4/4 passed |
| `test_level_3.gd` | 8 | 755 | 8/8 passed |
| `test_stage_3_hook9.gd` | 3 | 30 | 3/3 passed |
| `test_stage_3_hook10.gd` | 3 | 38 | 3/3 passed |
| `test_stage_data_lint.gd` | 11 | 993 | 11/11 passed |
| `test_stage_data_hygiene.gd` | 3 | 43 | 2 passed, 1 pre-existing pending; 0 failed |
| `test_stage_schedule_audit.gd` | 2 | 581 | 2/2 passed |
| `test_level_def_integrity.gd` | 4 | 92 | 4/4 passed |
| `test_typing_level3.gd` | 8 | 373 | 8/8 passed |
| `test_typing_boss_sim.gd` | 3 | 165 | 3/3 passed |
| `test_typing_sim.gd` | 3 | 106 | 3/3 passed |
| `test_run_sim.gd` | 3 | 7 | 3/3 passed |
| `test_level_determinism.gd` | 6 | 6 | 6/6 passed |
| `test_five_level_sim.gd` | 3 | 3 | 3/3 passed |
| `test_asset_contract.gd` | 4 | 968 | 4/4 passed |
| `test_level_one_art.gd` | 16 | 1042 | 16/16 passed, including `test_every_contract_key_resolves_from_level1` |
| `test_level3_boss_poses.gd` | 1 | 96 | 1/1 passed |
| `test_level3_backgrounds_wired.gd` | 4 | 55 | 4/4 passed |

## Left and assumptions

- Sector 2's sub-150 s duration and all three sectors' reported dead air remain. Their safe fixes need a contract-aware follow-up that owns the pinned schedule/track/typing contracts; the available data-only probes either had no useful effect or regressed clears, lives, score, boss defeats, or campaign results.
- Sector 1's end-boss fight remains below 25 s. With its 173.45 s mean spawn and the normal clear delay, a >=25 s fight also pushes winning runs beyond the 200 s ceiling unless the track brings the boss earlier; the track and its pinned 90 px/s scroll speed are outside this lease.
- No new sprite key or named new test function was requested, so no asset-contract edit or new test file was needed. No stage file, other boss file, enemy def, source, art, asset, level, music, test, or `.uid` file changed in the final diff.
- Changes are uncommitted and `.godot/` is ignored. `git diff --check` passes.
- AC-099 remains the GitHub CI full-suite gate on Ubuntu and Windows; it was not run in this sandbox, as required.
