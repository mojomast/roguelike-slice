# BAL-PINS-A progress

## Outcome

Retained one data-only balance change and the two approved pin updates it legitimately moves:

| File | Field | Old | New | Evidence |
|---|---|---:|---:|---|
| `data/bosses/gatekeeper.tres` | `hp` | 110.0 | 114.0 | Sector 1 moves from 3/4 to 4/4 wins and defeats all four Core Wardens; sector 2 mean clear rises from 133.82 to 135.59 s. The full eight-seed L2 tests have 8/8 survival and 7/8 Dreadnought defeats, with only seed 5 escaping; seeds 0 and 7 still win. |

No stage, enemy, source, asset, art, music, level, or other test file is changed in the final diff. Stage 3's `3 -> 8` sickle-cell probe improved its isolated empty-time metric but broke the read-only five-level campaign test and was reverted together with its temporary schedule-pin edit. Dreadnought turret, typing-grace, and stage-1 wave probes were also reverted. Core Warden HP remains unchanged because a meaningful increase would break read-only HP relations outside the approved pin list.

`docs/progress/BAL-R2-SECTORS-A.md` is not present in this checkout, so no result was inferred from it. Changes are uncommitted. There are no new `.gd` or `.uid` files and no `.godot/` diff.

## Method

The project was imported once with:

```sh
timeout 600 godot --headless --path . --import
```

Every isolated BEFORE and final AFTER measurement used seeds **0, 2, 4, 5**, one level per invocation:

```sh
timeout 600 godot --headless --path . -s tools/balance_report.gd -- --level=1 --seeds=0,2,4,5 --detail
timeout 600 godot --headless --path . -s tools/balance_report.gd -- --level=2 --seeds=0,2,4,5 --detail
timeout 600 godot --headless --path . -s tools/balance_report.gd -- --level=3 --seeds=0,2,4,5 --detail
```

The matching campaign commands were:

```sh
timeout 600 godot --headless --path . -s tools/campaign_report.gd -- --seeds=0,2,4,5 --sectors=1-5
```

Lives left is `3 - lives lost`, averaged over all four runs. Clear time includes the normal clear delay. Empty-stretch values are the detail tool's `>= 4 s, no boss` count and total seconds. The detail tool does not see typing carriers: the shared 16-33 s stretches in sectors 2 and 3, and the approximately 60-75 s stretches in sector 1, coincide with authored typing segments and were not treated as wave-fill targets.

The full GUT suite was deliberately **not** run locally. Every test row below came from its own `timeout 600 tools/run_tests.sh -gselect=<file>.gd` invocation.

## BEFORE: real isolated tool output

### Sector 1 BEFORE

```text
Balance report: level_1
| Seed | Won | Ticks | Clear (s) | Lives lost | Damage taken | Shield lost | Bosses defeated | Peak enemies |
|---:|---|---:|---:|---:|---:|---:|---:|---:|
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
|---:|---|---:|---:|---:|---:|---:|---:|---:|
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

### Sector 3 BEFORE

```text
Balance report: level_3
| Seed | Won | Ticks | Clear (s) | Lives lost | Damage taken | Shield lost | Bosses defeated | Peak enemies |
|---:|---|---:|---:|---:|---:|---:|---:|---:|
| 0 | true | 8861 | 147.68 | 0 | 0 | 0 | 2 | 10 |
| 2 | true | 9592 | 159.87 | 1 | 1 | 0 | 2 | 10 |
| 4 | true | 8686 | 144.77 | 0 | 0 | 0 | 2 | 9 |
| 5 | true | 8860 | 147.67 | 0 | 0 | 0 | 2 | 9 |
SUMMARY runs=4 wins=4 win_rate=100.0% mean_clear_s=150.0 max_clear_s=159.87
Runs: 4 | Total kills: 624 | Mean kills: 156.0 | Total score: 706539 | Mean score: 176634.75
Empty stretches: Count 21 | Total length 194.0 s
Heart of the Vein: mean spawn 128.47 s | mean defeat 147.4 s | defeated/spawned 4/4
Clot Colossus: mean spawn 48.65 s | mean defeat 61.77 s | defeated/spawned 4/4
```

### Campaign BEFORE

```text
Campaigns: 4 played, 3 won (75.00%)
| Sector | Attempts | Cleared | Clear rate | Mean length (s) | Mean lives lost |
|---:|---:|---:|---:|---:|---:|
| 1 | 4 | 4 | 100.00% | 175.45 | 0.25 |
| 2 | 4 | 4 | 100.00% | 72.61 | 0.00 |
| 3 | 4 | 4 | 100.00% | 118.44 | 0.25 |
| 4 | 4 | 4 | 100.00% | 174.79 | 0.25 |
| 5 | 4 | 3 | 75.00% | 170.91 | 1.00 |
```

## Probe log: real keep/revert decisions

| Probe | Old -> new | Measured result and decision |
|---|---|---|
| Stage 3 final sickle-cell wave | count 3 -> 8 | **Rejected and reverted.** Isolated rows stayed 4/4 wins and 2/2 boss defeats per seed, mean stayed 150.00 s, lives lost stayed 1, kills rose 624 -> 644, and empty time improved 194 -> 192 s. However `test_five_level_sim.gd` then failed `test_levels_mode_plays_each_level_once`: the seed-0 campaign ended after sector 4 with `lives=0`, `deaths=4`, and only four stage ids. With this probe removed and Gatekeeper retained, the same file passed 3/3 tests with 3 asserts. The temporary `STAGE_3_SCHEDULE` edit was reverted too. |
| Dreadnought turret HP, each of three parts | 70 -> 140 | **Rejected and reverted.** Fresh output was 3/4 wins, 150.43 s mean clear, and only **1/4 Dreadnought defeats**. Seed 0 escaped the boss, seed 5 died, and total lives lost rose 3 -> 5. This fails the mandatory seed-0 win and is below the 6/8 boss-defeat floor; no pin was loosened for it. |
| Stage 2 typing grace | absent/0 -> 32 s | **Rejected and reverted.** Empty metrics improved from 5 / 72 s to 1 / 4 s, but wins fell 4/4 -> 2/4, total lives lost rose 3 -> 10, and both boss-defeat totals fell to 2/4. Seeds 2 and 4 died without defeating either boss. This remains below the new survival floor. |
| Gatekeeper core HP | 110 -> 114 | **Retained.** Sector 1: wins 3/4 -> 4/4, mean 188.46 -> 190.78 s, Warden defeats 3/3 -> 4/4. Sector 2: wins stay 4/4, mean 133.82 -> 135.59 s, lives lost stay 3, Dreadnought defeats 4/4 -> 3/4 (seed 5 only). The old unmodified eight-seed tests then failed only their two boss-defeat assertions on seed 5; survival stayed 8/8. Campaign clear rates and the 0.5 lives-lost step constraint hold; remaining target misses are listed below. |
| Stage 1 early themed wave | no wave -> 3 weavers at 5.5 s | **Rejected and reverted.** Against the Gatekeeper probe, mean clear improved 190.78 -> 188.58 s and lives lost fell 2 -> 0, but empty time regressed 242 -> 272 s and mean Gatekeeper fight time shortened from 37.48 to 26.92 s. The intended dead-air improvement did not occur. |
| Stage 1 late waves | none applied | Not probed: `tests/stage/test_stage_director.gd::test_spawns_every_wave_then_warns_then_boss` requires every source-stage wave to spawn inside the 46 s source duration plus warning. Adding waves in the later track gaps would fail that read-only contract. Only the early-wave probe above was run. |
| Core Warden HP | 320 -> larger value toward 25 s | Not retained or probed into a failing state. `tests/boss/test_overseer.gd::test_overseer_builds_from_def` requires Overseer HP 352 to equal Warden HP * 1.1 within 2, and `test_gatekeeper.gd` also pins total HP to 45% of Warden HP. Neither is an approved pin edit. The Overseer relation alone limits Warden HP to about 323.64, far below a useful 25 s-fight increase. |

Probes rejected in earlier rounds for non-pin reasons were not repeated: Dreadnought core 384 -> 320, Clot spray refinements below 1.0 s, final blood-wave timing 97 -> 101.5 s, Heart fields, and level 4/5 probes.

## AFTER: real isolated tool output, final retained diff

### Sector 1 AFTER

```text
Balance report: level_1
| Seed | Won | Ticks | Clear (s) | Lives lost | Damage taken | Shield lost | Bosses defeated | Peak enemies |
|---:|---|---:|---:|---:|---:|---:|---:|---:|
| 0 | true | 11718 | 195.3 | 2 | 2 | 0 | 2 | 17 |
| 2 | true | 11329 | 188.82 | 0 | 0 | 0 | 2 | 19 |
| 4 | true | 11249 | 187.48 | 0 | 0 | 0 | 2 | 19 |
| 5 | true | 11491 | 191.52 | 0 | 1 | 1 | 2 | 16 |
SUMMARY runs=4 wins=4 win_rate=100.0% mean_clear_s=190.78 max_clear_s=195.3
Runs: 4 | Total kills: 728 | Mean kills: 182.0 | Total score: 520898 | Mean score: 130224.5
Empty stretches: Count 30 | Total length 242.0 s
Core Warden: mean spawn 173.45 s | mean defeat 188.18 s | defeated/spawned 4/4
Gatekeeper: mean spawn 23.02 s | mean defeat 60.5 s | defeated/spawned 4/4
```

### Sector 2 AFTER

```text
Balance report: level_2
| Seed | Won | Ticks | Clear (s) | Lives lost | Damage taken | Shield lost | Bosses defeated | Peak enemies |
|---:|---|---:|---:|---:|---:|---:|---:|---:|
| 0 | true | 8297 | 138.28 | 0 | 0 | 0 | 2 | 20 |
| 2 | true | 8138 | 135.63 | 2 | 2 | 0 | 2 | 20 |
| 4 | true | 7031 | 117.18 | 0 | 0 | 0 | 2 | 23 |
| 5 | true | 9076 | 151.27 | 1 | 1 | 0 | 1 | 21 |
SUMMARY runs=4 wins=4 win_rate=100.0% mean_clear_s=135.59 max_clear_s=151.27
Runs: 4 | Total kills: 386 | Mean kills: 96.5 | Total score: 527959 | Mean score: 131989.75
Empty stretches: Count 5 | Total length 72.0 s
Dreadnought: mean spawn 74.59 s | mean defeat 127.77 s | defeated/spawned 3/4
Gatekeeper: mean spawn 48.65 s | mean defeat 87.6 s | defeated/spawned 4/4
```

### Sector 3 AFTER

```text
Balance report: level_3
| Seed | Won | Ticks | Clear (s) | Lives lost | Damage taken | Shield lost | Bosses defeated | Peak enemies |
|---:|---|---:|---:|---:|---:|---:|---:|---:|
| 0 | true | 8861 | 147.68 | 0 | 0 | 0 | 2 | 10 |
| 2 | true | 9592 | 159.87 | 1 | 1 | 0 | 2 | 10 |
| 4 | true | 8686 | 144.77 | 0 | 0 | 0 | 2 | 9 |
| 5 | true | 8860 | 147.67 | 0 | 0 | 0 | 2 | 9 |
SUMMARY runs=4 wins=4 win_rate=100.0% mean_clear_s=150.0 max_clear_s=159.87
Runs: 4 | Total kills: 624 | Mean kills: 156.0 | Total score: 706539 | Mean score: 176634.75
Empty stretches: Count 21 | Total length 194.0 s
Heart of the Vein: mean spawn 128.47 s | mean defeat 147.4 s | defeated/spawned 4/4
Clot Colossus: mean spawn 48.65 s | mean defeat 61.77 s | defeated/spawned 4/4
```

### Campaign AFTER

```text
Campaigns: 4 played, 3 won (75.00%)
| Sector | Attempts | Cleared | Clear rate | Mean length (s) | Mean lives lost |
|---:|---:|---:|---:|---:|---:|
| 1 | 4 | 4 | 100.00% | 176.48 | 0.25 |
| 2 | 4 | 4 | 100.00% | 74.51 | 0.00 |
| 3 | 4 | 4 | 100.00% | 117.84 | 0.25 |
| 4 | 4 | 4 | 100.00% | 162.43 | 0.00 |
| 5 | 4 | 3 | 75.00% | 148.12 | 0.50 |
```

## BEFORE -> AFTER comparison and goal status

| Metric | Sector 1 | Sector 2 | Sector 3 |
|---|---:|---:|---:|
| Isolated clear rate | 75% -> 100% | 100% -> 100% | 100% -> 100% |
| Mean clear seconds | 188.46 -> 190.78 | 133.82 -> 135.59 | 150.00 -> 150.00 |
| Mean lives left | 2.25 -> 2.50 | 2.25 -> 2.25 | 2.75 -> 2.75 |
| Empty count / seconds | 28 / 234 -> 30 / 242 | 5 / 72 -> 5 / 72 | 21 / 194 -> 21 / 194 |
| End-boss defeats | 3/3 -> 4/4 | 4/4 -> 3/4 | 4/4 -> 4/4 |
| End-boss spawn -> mean defeat | 173.45 -> 185.86 (12.41 s) -> 188.18 (14.73 s) | 74.59 -> 131.22 (56.63 s) -> 127.77 (53.18 s, defeated runs only) | 128.47 -> 147.40 (18.93 s), unchanged |

- **Clear reliability:** the sector-1 seed-0 loss becomes a win with both bosses defeated. The full L2 tests remain 8/8 for survival and are 7/8 for Dreadnought defeats; seed 5 is the sole failure and seeds 0 and 7 win. The isolated 100% clear rates remain above the rough 70-95% tuning band and are recorded as a remaining goal miss, not hidden.
- **Run length:** sector 1 stays within 150-200 s; sector 2 improves but remains below 150 s; sector 3 stays at the floor. Campaign sectors 2 and 3 also remain below the band. Campaign sector 5 moves from 170.91 to 148.12 s, 1.88 s below the band, while its clear rate stays 75%.
- **Fight length:** Warden spawn-to-defeat rises from 12.41 to 14.73 s but remains below 25 s. Heart remains 18.93 s. Dreadnought remains a long fight on defeated runs, with seed 5 escaping under the approved 6/8 floor.
- **Escalation:** isolated mean lives left is 2.50 -> 2.25 -> 2.75, so sector 3 is easier than sector 2 by exactly 0.50, not more. Campaign mean lives lost is 0.25 -> 0.00 -> 0.25 -> 0.00 -> 0.50; every easier step is at most 0.25 and sector 5 remains harder than sector 4.
- **Dead air:** raw totals remain nonzero. The sector-1 total rises by 8 s, including the formerly early-ending seed 0 now playing to 195.30 s; typing-carrier blindness still accounts for the shared stretches described above. No wave change survived to address the remaining real gaps.
- **Hard contracts:** the retained Gatekeeper change passes all focused readers and the final five-level campaign test. The blood-8 probe did not and is absent.

## Final edited assertion audit

Only the two approved L2 boss-defeat assertions are changed. The survival assertion in `test_level2_autopilot.gd` remains the original all-eight-seeds check. Both loosened tests assert at least 6/8, then assert seeds 0 and 7 individually, and retain the failing-seed list in the floor failure message. `MIN_BOSS_DEFEATS = 6` and `REQUIRED_BOSS_WIN_SEEDS = [0, 7]` are named constants at the top of each file.

| File / test | Line(s) | Old text | New text | Reason |
|---|---:|---|---|---|
| `tests/sim/test_level2_autopilot.gd::test_level2_mid_boss_and_boss_are_defeated` | old 90; final 95-101 | `assert_true(failures.is_empty(), "\n".join(failures))` | `assert_gte(wins, MIN_BOSS_DEFEATS, "at least 6 of 8 seeds defeat both bosses; failing seeds:\n%s" % "\n".join(failures))`, followed by the required-seed loop whose assertion is `assert_true(defeated.has(MID_BOSS) and defeated.has(BOSS), "required seed %d defeats both bosses: %s" % [seed, _describe(result)])` | Gatekeeper 110 -> 114 moves the actual full-seed result to 7/8 with only seed 5 failing; 8/8 survival and required seeds 0 and 7 are preserved. |
| `tests/sim/test_level2_boss_defeats.gd::test_level2_dreadnought_defeated_on_seeds_0_to_7` | old 96; final 101-107 | `assert_true(failures.is_empty(), "\n".join(failures))` | `assert_gte(wins, MIN_BOSS_DEFEATS, "at least 6 of 8 seeds defeat Dreadnought; failing seeds:\n%s" % "\n".join(failures))`, followed by the required-seed loop whose assertion is `assert_true(defeated.has(BOSS), "required seed %d defeats Dreadnought: %s" % [seed, _describe(result)])` | Same measured seed-5 Dreadnought escape; the independent boss-defeat contract now checks the approved floor and mandatory wins. |

A temporary `STAGE_3_SCHEDULE` entry edit from `97.00|sickle_cell|3` to `97.00|sickle_cell|8` was reverted when the campaign regression was isolated. It is not a final assertion change.

## Final focused test results

**63 unique test files were run individually. Final state: no failing tests; one pre-existing pending test.** The failed old-pin L2 runs and the failed blood-8 campaign run are exploratory results documented above, not final-state results. Counts below are tests / asserts.

### Edited files and whole `tests/sim/` directory

| Test file | Tests / asserts | Final result |
|---|---:|---|
| `test_level2_autopilot.gd` | 2 / 4 | 2/2 passed |
| `test_level2_boss_defeats.gd` | 1 / 3 | 1/1 passed |
| `test_level3_autopilot.gd` | 3 / 4 | 3/3 passed |
| `test_level_determinism.gd` | 6 / 6 | 6/6 passed |
| `test_level4_autopilot.gd` | 2 / 2 | 2/2 passed |
| `test_level5_autopilot.gd` | 2 / 2 | 2/2 passed |
| `test_modifier_upgrade_smoke.gd` | 2 / 4 | 2/2 passed |
| `test_level1_autopilot.gd` | 2 / 2 | 2/2 passed |
| `test_input_fuzz.gd` | 6 / 209 | 6/6 passed |
| `test_boss_duels.gd` | 10 / 56 | 10/10 passed |
| `test_typing_boss_sim.gd` | 3 / 165 | 3/3 passed |
| `test_enemy_durability_table.gd` | 3 / 265 | 3/3 passed |
| `test_run_sim.gd` | 3 / 7 | 3/3 passed |
| `test_typing_sim.gd` | 3 / 106 | 3/3 passed |
| `test_weapon_dps_table.gd` | 3 / 86 | 3/3 passed |
| `test_five_level_sim.gd` | 3 / 3 | 3/3 passed with final Gatekeeper-only data |

### Whole `tests/stage/` directory

| Test file | Tests / asserts | Final result |
|---|---:|---|
| `test_elites.gd` | 3 / 485 | 3/3 passed |
| `test_level_track.gd` | 14 / 188 | 14/14 passed |
| `test_stage_director.gd` | 3 / 154 | 3/3 passed |
| `test_level_set_pieces.gd` | 4 / 256 | 4/4 passed |
| `test_elite_spawning.gd` | 5 / 29 | 5/5 passed |
| `test_stage_data_hygiene.gd` | 3 / 43 | 2 passed, 1 pre-existing pending; 0 failed |
| `test_wave_composer.gd` | 4 / 502 | 4/4 passed |
| `test_wave_runtime.gd` | 10 / 44 | 10/10 passed |
| `test_stage5_opening_enemies.gd` | 3 / 491 | 3/3 passed |
| `test_track_world.gd` | 7 / 23 | 7/7 passed |
| `test_parallax_backdrop.gd` | 3 / 10 | 3/3 passed |
| `test_extra_mid_bosses.gd` | 3 / 26 | 3/3 passed |
| `test_spawn_safety.gd` | 4 / 99 | 4/4 passed |
| `test_track_tint_readability.gd` | 3 / 237 | 3/3 passed |
| `test_mid_boss.gd` | 3 / 40 | 3/3 passed |
| `test_track_streamer.gd` | 7 / 114 | 7/7 passed |
| `test_track_boss_backdrop.gd` | 4 / 40 | 4/4 passed |
| `test_formations.gd` | 4 / 67 | 4/4 passed |
| `test_track_art_drain.gd` | 2 / 9 | 2/2 passed |
| `test_stage_schedule_audit.gd` | 2 / 581 | 2/2 passed |

### Direct boss, level, typing, skin, lint, and mandatory asset readers

| Test file | Tests / asserts | Final result |
|---|---:|---|
| `test_gatekeeper.gd` | 3 / 29 | 3/3 passed |
| `test_leech_queen.gd` | 3 / 63 | 3/3 passed |
| `test_clot_colossus.gd` | 3 / 46 | 3/3 passed |
| `test_windup_giant.gd` | 3 / 61 | 3/3 passed |
| `test_hive_guardian.gd` | 3 / 51 | 3/3 passed |
| `test_hive_mother.gd` | 3 / 42 | 3/3 passed |
| `test_plaque_titan.gd` | 3 / 57 | 3/3 passed |
| `test_boss_pressure.gd` | 3 / 18 | 3/3 passed |
| `test_typing_level1.gd` | 8 / 91 | 8/8 passed |
| `test_typing_level2.gd` | 8 / 371 | 8/8 passed |
| `test_typing_level3.gd` | 8 / 373 | 8/8 passed |
| `test_typing_boss_runtime.gd` | 11 / 83 | 11/11 passed |
| `test_typing_grace.gd` | 6 / 28 | 6/6 passed |
| `test_level_3.gd` | 8 / 755 | 8/8 passed |
| `test_stage_3_hook9.gd` | 3 / 30 | 3/3 passed |
| `test_stage_3_hook10.gd` | 3 / 38 | 3/3 passed |
| `test_stage_data_lint.gd` | 11 / 993 | 11/11 passed |
| `test_mid_boss_stages.gd` | 3 / 119 | 3/3 passed |
| `test_level2_boss_poses.gd` | 4 / 81 | 4/4 passed |
| `test_core_sprites_l12.gd` | 2 / 45 | 2/2 passed |
| `test_boss_data_lint.gd` | 7 / 1319 | 7/7 passed |
| `test_stage_1_b18_hookup.gd` | 3 / 219 | 3/3 passed |
| `test_dreadnought.gd` | 3 / 33 | 3/3 passed |
| `test_dreadnought_probe.gd` | 1 / 3 | 1/1 passed |
| `test_level_def_integrity.gd` | 4 / 92 | 4/4 passed |
| `test_asset_contract.gd` | 4 / 968 | 4/4 passed |
| `test_level_one_art.gd` | 16 / 1042 | 16/16 passed, including `test_every_contract_key_resolves_from_level1` |

## Left / assumptions

- Sector 2 remains shorter than 150 s; sectors 1-3 still have raw reported empty stretches; Warden and Heart fights remain below 25 s. The retained change is deliberately small rather than an unverified attempt to solve every target at once.
- Isolated clear rates are 100% after the change, above the rough 70-95% band. Campaign sector 5 is 148.12 s, just below the requested 150-200 s band, though its clear rate remains 75% and the lives-lost escalation constraint holds.
- No new sprite key was introduced. Both mandatory asset tests passed.
- AC-099 remains the GitHub CI Ubuntu and Windows full-suite gate. It was not run in this sandbox, as required; the 63 focused files above are not represented as a substitute for that gate.
