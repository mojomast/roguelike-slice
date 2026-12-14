# BAL-PINS-B progress

## Status

Complete. The retained change is limited to Forge Core HP 380 -> 420 and core radius 30 -> 4 px, plus the two approved HP-relation assertions. Forge Core's mean fight is 27.08 s, campaign sector 5 stays at 75% clears and enters the target length band at 151.93 s, and both unedited level 4/5 eight-seed autopilot contracts pass 2/2.

## Contract and method

Owned data is limited to the leased stage 4/5 and level 4/5 boss resources. The 30 legacy wave entries remain unchanged, stage 4 counts will not be lowered, and the eight-seed level 4/5 autopilot files are read-only. Each isolated measurement uses seeds 0, 2, 4 and 5, one level per invocation:

```sh
timeout 600 godot --headless --path . -s tools/balance_report.gd -- --level=4 --seeds=0,2,4,5 --detail
timeout 600 godot --headless --path . -s tools/balance_report.gd -- --level=5 --seeds=0,2,4,5 --detail
timeout 600 godot --headless --path . -s tools/campaign_report.gd -- --seeds=0,2,4,5 --sectors=1-5
```

The detail tool does not count typing carriers, so reported empty stretches during authored typing segments are not treated as dead-air evidence. The full GUT suite will not be run locally; each required file will be selected separately.

## BEFORE: real tool output

### Level 4

```text
Balance report: level_4
| Seed | Won | Ticks | Clear (s) | Lives lost | Damage taken | Shield lost | Bosses defeated | Peak enemies |
|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|
| 0 | true | 12308 | 205.13 | 0 | 0 | 0 | 2 | 13 |
| 2 | true | 12324 | 205.4 | 0 | 0 | 0 | 2 | 11 |
| 4 | true | 12588 | 209.8 | 0 | 0 | 0 | 2 | 10 |
| 5 | true | 12500 | 208.33 | 0 | 0 | 0 | 2 | 7 |
SUMMARY runs=4 wins=4 win_rate=100.0% mean_clear_s=207.17 max_clear_s=209.8
Runs: 4 | Total kills: 750 | Mean kills: 187.5 | Total score: 816377 | Mean score: 204094.25
Empty stretches: Count 37 | Total length 339.0 s
Ink Tyrant: mean spawn 190.9 s | mean defeat 204.57 s | defeated/spawned 4/4
Windup Giant: mean spawn 98.15 s | mean defeat 104.98 s | defeated/spawned 4/4
```

Ink Tyrant spawn-to-defeat is 13.67 s. Level 4 has no isolated life loss in this sample.

### Level 5

```text
Balance report: level_5
| Seed | Won | Ticks | Clear (s) | Lives lost | Damage taken | Shield lost | Bosses defeated | Peak enemies |
|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|
| 0 | true | 12429 | 207.15 | 1 | 1 | 0 | 2 | 7 |
| 2 | true | 13474 | 224.57 | 1 | 1 | 0 | 2 | 9 |
| 4 | true | 12308 | 205.13 | 1 | 1 | 0 | 2 | 11 |
| 5 | true | 13083 | 218.05 | 1 | 1 | 0 | 2 | 6 |
SUMMARY runs=4 wins=4 win_rate=100.0% mean_clear_s=213.72 max_clear_s=224.57
Runs: 4 | Total kills: 852 | Mean kills: 213.0 | Total score: 685740 | Mean score: 171435.0
Lives lost by cause: enemy:chrome_wasp = 2; unknown = 2
Empty stretches: Count 36 | Total length 345.0 s
Forge Core: mean spawn 191.28 s | mean defeat 211.12 s | defeated/spawned 4/4
Hive Guardian: mean spawn 100.15 s | mean defeat 109.49 s | defeated/spawned 4/4
```

Forge Core spawn-to-defeat is 19.84 s, below the 25 s target. The report attributes the four deaths to `chrome_wasp` or `unknown`, not Forge Core, and both bosses are defeated on every seed.

### Campaign

```text
Campaigns: 4 played, 3 won (75.00%)
| Sector | Attempts | Cleared | Clear rate | Mean length (s) | Mean lives lost |
|---:|---:|---:|---:|---:|---:|
| 1 | 4 | 4 | 100.00% | 175.45 | 0.25 |
| 2 | 4 | 4 | 100.00% | 72.61 | 0.00 |
| 3 | 4 | 4 | 100.00% | 133.24 | 0.25 |
| 4 | 4 | 4 | 100.00% | 174.49 | 0.25 |
| 5 | 4 | 3 | 75.00% | 148.39 | 1.00 |
```

## Probes and retained data values

The previously rejected stage-4 count reductions were not repeated: Kyle explicitly ruled them out for this round. The no-effect Overheat interval probe and the unsuccessful Pistons/388 HP probes were also not repeated. Stage 4's complete sorted spawn schedule is pinned by the read-only `tests/stage/test_stage_data_hygiene.gd`, which is outside this lease, so no stage-4 wave addition was attempted.

| Probe | Isolated level 5 result | Campaign sector 5 result | Decision |
|---|---|---|---|
| Forge Core HP 380 -> 460, radius 30 | 4/4 wins; 4/4 Forge defeats; mean clear 217.42 s; fight 23.54 s; four lives lost; empty 36 / 345 s | 50% clear, 164.19 s, 2.00 mean lives lost | Rejected: campaign clear rate fell below the 70-95% goal. |
| Forge Core HP 380, radius 30 -> 12 px | 4/4 wins; 4/4 Forge defeats; mean clear 214.42 s; fight 20.54 s; four lives lost; empty 36 / 345 s | 75% clear, 149.52 s, 1.00 mean lives lost | Refined: preserves campaign but misses the 25 s boss-fight target. |
| Forge Core HP 380, radius 30 -> 4 px | 4/4 wins; 4/4 Forge defeats; mean clear 217.41 s; fight 23.53 s; four lives lost; empty 36 / 345 s | 75% clear, 150.69 s, 1.00 mean lives lost | Refined with a small HP increase to exceed 25 s. |
| **Forge Core HP 380 -> 420, radius 30 -> 4 px** | **4/4 wins; 4/4 Forge defeats; mean clear 220.96 s; fight 27.08 s; four lives lost; empty 36 / 345 s** | **75% clear, 151.93 s, 1.00 mean lives lost** | **Retained. The unedited eight-seed level 5 autopilot file also passes both tests.** |

Retained old -> new values:

| File | Field | Old | New |
|---|---|---:|---:|
| `data/bosses/forge_core.tres` | `hp` | 380.0 | 420.0 |
| `data/bosses/forge_core.tres` | `core_radius` | 30.0 px | 4.0 px |

No stage, enemy, level, art, music, source, sprite-key, or other boss value changed. No new sprite key was introduced.

## AFTER: real tool output

### Level 4

The final-data rerun reproduces BEFORE exactly:

```text
Balance report: level_4
| Seed | Won | Ticks | Clear (s) | Lives lost | Damage taken | Shield lost | Bosses defeated | Peak enemies |
|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|
| 0 | true | 12308 | 205.13 | 0 | 0 | 0 | 2 | 13 |
| 2 | true | 12324 | 205.4 | 0 | 0 | 0 | 2 | 11 |
| 4 | true | 12588 | 209.8 | 0 | 0 | 0 | 2 | 10 |
| 5 | true | 12500 | 208.33 | 0 | 0 | 0 | 2 | 7 |
SUMMARY runs=4 wins=4 win_rate=100.0% mean_clear_s=207.17 max_clear_s=209.8
Runs: 4 | Total kills: 750 | Mean kills: 187.5 | Total score: 816377 | Mean score: 204094.25
Empty stretches: Count 37 | Total length 339.0 s
Ink Tyrant: mean spawn 190.9 s | mean defeat 204.57 s | defeated/spawned 4/4
Windup Giant: mean spawn 98.15 s | mean defeat 104.98 s | defeated/spawned 4/4
```

### Level 5

```text
Balance report: level_5
| Seed | Won | Ticks | Clear (s) | Lives lost | Damage taken | Shield lost | Bosses defeated | Peak enemies |
|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|
| 0 | true | 12954 | 215.9 | 1 | 1 | 0 | 2 | 7 |
| 2 | true | 13983 | 233.05 | 1 | 1 | 0 | 2 | 9 |
| 4 | true | 12496 | 208.27 | 1 | 1 | 0 | 2 | 11 |
| 5 | true | 13598 | 226.63 | 1 | 1 | 0 | 2 | 6 |
SUMMARY runs=4 wins=4 win_rate=100.0% mean_clear_s=220.96 max_clear_s=233.05
Runs: 4 | Total kills: 855 | Mean kills: 213.75 | Total score: 685620 | Mean score: 171405.0
Lives lost by cause: enemy:chrome_wasp = 2; unknown = 2
Empty stretches: Count 36 | Total length 345.0 s
Forge Core: mean spawn 191.28 s | mean defeat 218.36 s | defeated/spawned 4/4
Hive Guardian: mean spawn 100.15 s | mean defeat 109.49 s | defeated/spawned 4/4
```

Forge Core spawn-to-defeat rises from 19.84 to 27.08 s. Per-seed fights are 22.02, 39.17, 14.39 and 32.75 s; all four bosses are defeated before the 75 s escape limit.

### Campaign

```text
Campaigns: 4 played, 3 won (75.00%)
| Sector | Attempts | Cleared | Clear rate | Mean length (s) | Mean lives lost |
|---:|---:|---:|---:|---:|---:|
| 1 | 4 | 4 | 100.00% | 175.45 | 0.25 |
| 2 | 4 | 4 | 100.00% | 72.61 | 0.00 |
| 3 | 4 | 4 | 100.00% | 133.24 | 0.25 |
| 4 | 4 | 4 | 100.00% | 174.49 | 0.25 |
| 5 | 4 | 3 | 75.00% | 151.93 | 1.00 |
```

### BEFORE -> AFTER summary

| Metric | BEFORE | AFTER |
|---|---:|---:|
| Level 4 clear rate | 100% | 100% |
| Level 4 mean clear / lives left | 207.17 s / 3.00 | 207.17 s / 3.00 |
| Level 4 Ink Tyrant fight | 13.67 s | 13.67 s |
| Level 5 clear rate | 100% | 100% |
| Level 5 mean clear / lives left | 213.72 s / 2.00 | 220.96 s / 2.00 |
| Level 5 Forge Core fight | 19.84 s | 27.08 s |
| Level 5 end-boss defeats | 4/4 | 4/4 |
| Level 5 empty count / seconds | 36 / 345 | 36 / 345 |
| Campaign sector 4 clear / length / lives lost | 100% / 174.49 s / 0.25 | 100% / 174.49 s / 0.25 |
| Campaign sector 5 clear / length / lives lost | 75% / 148.39 s / 1.00 | 75% / 151.93 s / 1.00 |

The retained change meets the final-boss fight target and moves campaign sector 5 into the 150-200 s band without changing campaign clears, sector attrition, isolated clears, boss defeats, lives, or empty metrics. Isolated level 5 remains above 200 s because the isolated report includes the authored typing segments; its duration increase is the intended longer boss fight. Level 4 is byte-identical and unchanged.

## Edited assertions

Only the two expressly approved Forge Core HP-relation lines changed. They remain exact relational pins rather than broadened tolerances. The level 4/5 autopilot files and every other assertion are untouched.

| File | Test | Line | Old text | New text | Reason |
|---|---|---:|---|---|---|
| `tests/boss/test_forge_core.gd` | `test_forge_core_builds_from_def` | 65 | `assert_almost_eq(BOSS.hp, HEART.hp, 8.0, "its pool is close to the Heart of the Vein's")` | `assert_almost_eq(BOSS.hp, HEART.hp + 40.0, 0.001, "its final-boss pool is 40 above the Heart of the Vein's")` | Pins the retained 380 -> 420 HP durability change relative to the Heart's 380 HP. |
| `tests/boss/test_forge_core.gd` | `test_forge_core_builds_from_def` | 66 | `assert_almost_eq(BOSS.hp, DREADNOUGHT.hp, 8.0, "and to the Dreadnought's")` | `assert_almost_eq(BOSS.hp, DREADNOUGHT.hp + 36.0, 0.001, "and 36 above the Dreadnought's")` | Pins the same 420 HP value relative to the Dreadnought's 384 HP. |

## Targeted test results

Every row was run as its own `timeout 600 tools/run_tests.sh -gselect=<file>.gd` invocation. The full GUT suite was not run. Final totals for the 37 selected names below: **38 scripts, 151 tests, 10,590 assertions; 150 passed, one pre-existing pending, zero failed.** The pending test is the existing stage-3 chronological reorder skip, unrelated to this change.

| Test file | Tests | Asserts | Result |
|---|---:|---:|---|
| `test_level4_autopilot.gd` | 2 | 2 | 2/2 passed; unedited, all eight seeds survive and defeat both bosses |
| `test_level5_autopilot.gd` | 2 | 2 | 2/2 passed; unedited, all eight seeds survive and defeat both bosses |
| `test_five_level_sim.gd` | 3 | 3 | 3/3 passed |
| `test_boss_duels.gd` | 10 | 56 | 10/10 passed; Forge Core defeated in 2,129 ticks within its 3,600-tick duel budget |
| `test_level_determinism.gd` | 6 | 6 | 6/6 passed |
| `test_typing_boss_sim.gd` | 3 | 165 | 3/3 passed |
| `test_typing_sim.gd` | 3 | 106 | 3/3 passed |
| `test_run_sim.gd` | 3 | 7 | 3/3 passed |
| `test_input_fuzz.gd` | 6 | 209 | 6/6 passed |
| `test_enemy_durability_table.gd` | 3 | 265 | 3/3 passed |
| `test_forge_core.gd` | 3 | 83 | 3/3 passed |
| `test_forge_core_tuning.gd` | 1 | 2 | 1/1 passed |
| `test_core_sprites_l45.gd` | 2 | 46 | 2/2 passed |
| `test_boss_poses_l45.gd` | 1 | 38 | 1/1 passed |
| `test_ink_tyrant.gd` | 3 | 84 | 3/3 passed |
| `test_ink_tyrant_probe.gd` | 1 | 3 | 1/1 passed |
| `test_windup_giant.gd` | 3 | 61 | 3/3 passed |
| `test_hive_guardian.gd` | 3 | 51 | 3/3 passed |
| `test_boss_data_lint.gd` | 7 across 2 scripts | 1319 | 7/7 passed |
| `test_levels_4_5_data_lint.gd` | 4 | 1298 | 4/4 passed |
| `test_level_4.gd` | 6 | 833 | 6/6 passed |
| `test_level_5.gd` | 4 | 377 | 4/4 passed |
| `test_stage_4_sets_de.gd` | 2 | 110 | 2/2 passed; assertions unedited |
| `test_stage_5_sets_de.gd` | 2 | 126 | 2/2 passed; assertions unedited |
| `test_stage_4_hook.gd` | 2 | 136 | 2/2 passed |
| `test_stage_5_hook.gd` | 2 | 206 | 2/2 passed |
| `test_stage_4_lanes.gd` | 1 | 61 | 1/1 passed |
| `test_stage_data_lint.gd` | 11 | 993 | 11/11 passed |
| `test_stage_schedule_audit.gd` | 2 | 581 | 2/2 passed |
| `test_stage_data_hygiene.gd` | 3 | 43 | 2 passed, 1 pre-existing pending; stage-4 schedule pin unchanged |
| `test_stage5_opening_enemies.gd` | 3 | 491 | 3/3 passed |
| `test_level_def_integrity.gd` | 4 | 92 | 4/4 passed |
| `test_level5_backgrounds_wired.gd` | 4 | 66 | 4/4 passed |
| `test_typing_level4.gd` | 8 | 231 | 8/8 passed |
| `test_typing_level5.gd` | 8 | 428 | 8/8 passed |
| `test_asset_contract.gd` | 4 | 968 | 4/4 passed |
| `test_level_one_art.gd` | 16 | 1042 | 16/16 passed, including `test_every_contract_key_resolves_from_level1` |

One intermediate pin edit failed before correction: using `HEART.hp + 36.0` expected 416 because the Heart has 380 HP, not 384. The exact assertion was corrected to `HEART.hp + 40.0`; the final `test_forge_core.gd` result above is 3/3 with 83 assertions. No test was skipped or deleted, and no other assertion was changed.

## Left and assumptions

- Campaign length is the run-length gate for this ticket. Isolated levels 4 and 5 remain above 200 s (207.17 and 220.96 s), and their reported empty counts are unchanged; the detail tool's typing-carrier blind spot remains a measurement limitation, not evidence for more waves.
- Level 4's Ink Tyrant fight remains 13.67 s. No level-4 change was retained because the useful final-boss probe was sufficient for this small round and stage-4 schedule edits are blocked by a read-only file outside the lease.
- No new `.gd` or `.uid` files were created. Changes are uncommitted and `.godot/` is ignored.
- AC-099 remains the GitHub CI full-suite gate on Ubuntu and Windows; it was not run locally, as required.
