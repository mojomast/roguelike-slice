# BAL-R1-SECTORS-B progress

## Outcome

**No data change is retained.** Every tuning probe either had no useful effect, failed to improve the named outlier, or regressed another required measurement. All leased `.tres` files were restored byte-for-byte; the only remaining change is this progress note. This is deliberate: the baseline campaign already has the requested final-sector clear rate and run lengths, while the isolated improvements also made campaign sector 5 too easy.

No existing test was edited, skipped, or weakened. No source, asset, art, level, music, or new test file was changed. No new sprite key was introduced, so no asset-contract or level-1 alias edit was needed. Changes are uncommitted and `.godot/` is not part of the diff.

## Method

The project was imported once with:

```sh
timeout 600 godot --headless --path . --import
```

Every isolated BEFORE and final AFTER measurement used seeds **0, 2, 4, 5**, the classic power bar, base rules, and one level per invocation:

```sh
timeout 600 godot --headless --path . -s tools/balance_report.gd -- --level=4 --seeds=0,2,4,5 --detail
timeout 600 godot --headless --path . -s tools/balance_report.gd -- --level=5 --seeds=0,2,4,5 --detail
```

The campaign comparison used the same seeds and the seeded `random` policy:

```sh
timeout 600 godot --headless --path . -s tools/campaign_report.gd -- --seeds=0,2,4,5 --sectors=1-5
```

Isolated lives left is `3 - lives lost`. Empty stretches are the detail tool's `>= 4 s, no boss` samples. Clear times include the normal clear delay. The four-seed retry limit was followed; the full GUT suite was not run locally.

## BEFORE: real isolated tool output

### Sector 4 BEFORE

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

### Sector 5 BEFORE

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

## Rejected probes and changed values (all reverted)

| File / field | Old -> new | Real measured result and rejection reason |
|---|---|---|
| `stage_4.tres` `Resource_toon_19.count` and `Resource_toon_24.count` | 6 -> 5 and 5 -> 4 | Isolated mean 207.17 -> 206.70 s, seed 4 209.80 -> 207.23 s, empty 37 / 339 -> 36 / 333. However campaign sector 5 went from 75% clears / 1.00 mean life lost to **100% / 0.00**, violating the final-boss target. |
| `stage_4.tres` `Resource_toon_19.count` only | 6 -> 5 | Isolated mean 206.42 s, max 207.37 s, empty 36 / 333; campaign sector 5 still became **100%**, with sector 4 at 162.73 s / 0.00 lives lost and sector 5 at 165.78 s / 0.25. Rejected for the same goal regression. |
| `stage_4.tres` `Resource_toon_24.count` only | 5 -> 4 | Mean 206.87 s, but seed 4 barely moved 209.80 -> 209.77 s and empty stayed 37 / 339. It did not fix the named outlier, so it was rejected without a campaign run. |
| `stage_4.tres` four themed waves at 152, 160, 168, 176 s | No waves -> 14 enemies in 4 waves | Mean 220.86 s, two lives lost, empty 38 / 355, Ink Tyrant spawn 190.90 -> 196.90 s. The extra waves held the field past the composed duration and delayed the boss. |
| `stage_4.tres` one scribble-wisp wave at 152 s | No wave -> 3 enemies in 1 wave | Mean 221.65 s, two lives lost, empty 37 / 351, Ink Tyrant mean spawn 195.41 s. Even the smallest early filler probe regressed every target. |
| `forge_core.tres` `Phase_overheat.fire_interval` | 0.8 -> 1.0 s | Byte-identical isolated rows and summaries: 213.72 s mean, one life lost per seed, empty 36 / 345. No useful effect; this agrees with the earlier Pistons-contact diagnosis in `docs/progress/BAL-5B.md`. |
| `forge_core.tres` `hp` | 380 -> 388 | With the two-count level 4 probe active, isolated mean rose to 214.17 s and campaign sector 5 remained **100%** (0.25 mean lives lost). It did not restore final-boss toughness and worsened duration. |
| `forge_core.tres` `Phase_pistons.fire_interval` | 1.0 -> 0.9 s | With the two-count level 4 probe active, isolated mean rose to 214.16 s with no attrition change; campaign sector 5 remained **100%** (0.00 mean lives lost). Rejected. |

The four-wave addition contained 3 scribble wisps, 3 origami cranes, 4 sticker swarms, and 4 rubber drones. The legacy 30 entries were never changed, no late count was lowered outside those entries, and all additions stayed within the authored density caps. None of those additions survived the keep/revert rule.

## AFTER: real tool output, final restored data

The final `.tres` diff is empty. A fresh final measurement reproduced BEFORE exactly.

### Sector 4 AFTER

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

### Sector 5 AFTER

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

### Campaign AFTER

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

## BEFORE -> AFTER comparison and goal status

| Metric | Sector 4 | Sector 5 |
|---|---:|---:|
| Isolated clear rate | 100% -> 100% | 100% -> 100% |
| Isolated mean clear seconds | 207.17 -> 207.17 | 213.72 -> 213.72 |
| Isolated mean lives left | 3.00 -> 3.00 | 2.00 -> 2.00 |
| Empty count / seconds | 37 / 339 -> 37 / 339 | 36 / 345 -> 36 / 345 |
| End-boss defeats | 4/4 -> 4/4 | 4/4 -> 4/4 |
| Mid-boss defeats | 4/4 -> 4/4 | 4/4 -> 4/4 |
| Campaign clear rate | 100% -> 100% | 75% -> 75% |
| Campaign mean length | 174.79 -> 174.79 s | 170.91 -> 170.91 s |
| Campaign mean lives lost | 0.25 -> 0.25 | 1.00 -> 1.00 |

- **Final boss:** campaign sector 5 is in the requested 60-85% band at 75%, and both isolated bosses are defeated on every seed. The retained baseline preserves this; the stage-4 reductions pushed it to a disallowed 100%.
- **Run length:** both campaign sectors are within 150-200 s. Isolated reports are longer because they include typing segments; no safe isolated improvement survived campaign validation.
- **Escalation:** campaign mean lives lost rises from 0.25 in sector 4 to 1.00 in sector 5, so sector 5 is not easier.
- **Dead air:** the raw detail goal remains unmet. The shared 40-50 s zero-density buckets and parts of the later long gaps coincide with the authored 16 s typing segments. `balance_report --detail` samples normal `ctx.enemies` but not typing carriers, so those samples are not sufficient evidence for adding normal waves. The actual late-stage filler probes still made clear time, attrition, and empty time worse.
- **Clear-rate conflict:** the isolated 100% rates remain because read-only tests require every seed 0-7 to survive and defeat both bosses. Intentionally failing one of those pinned seeds is not an allowed tuning route.

## Exact read-only constraints

1. `tests/levels/test_level_4.gd::test_stage_4_waves_name_known_enemies` pins stage duration with `assert_almost_eq(stage.duration, EXPECTED_DURATION, 0.001, "stage_4 lasts about 180 s")`, where `EXPECTED_DURATION = 180.0`. Shortening the source stage to bring the isolated clear under 200 s is therefore blocked; it was not attempted.
2. `tests/sim/test_level4_autopilot.gd::test_level4_seeds_0_to_7_survive_the_stage` and `test_level5_autopilot.gd::test_level5_seeds_0_to_7_survive_the_stage` use `assert_true(failures.is_empty(), "\n".join(failures))` after requiring all eight seeds to survive. Their companion tests require both bosses to be defeated on all eight seeds. These conflict with deliberately tuning the same sample below 100%.
3. `tests/levels/test_stage_4_sets_de.gd::test_stage_4_density_is_unchanged` limits the integer total to 142-173 enemies; `test_stage_5_sets_de.gd` limits sector 5 to 166-203. The rejected additions fit these caps, so density limits were not the reason for rejection.
4. `tests/boss/test_forge_core.gd::test_forge_core_builds_from_def` requires HP within 8 of the Heart and Dreadnought. The 380 -> 388 probe stayed within that contract; it was rejected solely because it did not help the measurements.

## Final targeted test results

Every row was run separately as `timeout 600 tools/run_tests.sh -gselect=<file>`. **30 scripts, 128 tests, 8,580 assertions: all passed, 0 failed, 0 pending.** No full-suite command was run.

| Test file | Tests | Asserts | Result |
|---|---:|---:|---|
| `test_level4_autopilot.gd` | 2 | 2 | 2/2 passed |
| `test_level5_autopilot.gd` | 2 | 2 | 2/2 passed |
| `test_boss_duels.gd` | 10 | 56 | 10/10 passed |
| `test_level_4.gd` | 6 | 833 | 6/6 passed |
| `test_level_5.gd` | 4 | 377 | 4/4 passed |
| `test_stage_4_sets_de.gd` | 2 | 110 | 2/2 passed |
| `test_stage_5_sets_de.gd` | 2 | 126 | 2/2 passed |
| `test_stage_4_hook.gd` | 2 | 136 | 2/2 passed |
| `test_stage_5_hook.gd` | 2 | 206 | 2/2 passed |
| `test_stage_4_lanes.gd` | 1 | 61 | 1/1 passed |
| `test_levels_4_5_data_lint.gd` | 4 | 1298 | 4/4 passed |
| `test_stage_data_lint.gd` | 11 | 993 | 11/11 passed |
| `test_five_level_sim.gd` | 3 | 3 | 3/3 passed |
| `test_level_determinism.gd` | 6 | 6 | 6/6 passed |
| `test_input_fuzz.gd` | 6 | 209 | 6/6 passed |
| `test_typing_boss_sim.gd` | 3 | 165 | 3/3 passed |
| `test_typing_sim.gd` | 3 | 106 | 3/3 passed |
| `test_enemy_durability_table.gd` | 3 | 265 | 3/3 passed |
| `test_asset_contract.gd` | 4 | 968 | 4/4 passed |
| `test_level_one_art.gd` | 16 | 1042 | 16/16 passed, including `test_every_contract_key_resolves_from_level1` |
| `test_forge_core.gd` | 3 | 83 | 3/3 passed |
| `test_ink_tyrant.gd` | 3 | 84 | 3/3 passed |
| `test_windup_giant.gd` | 3 | 61 | 3/3 passed |
| `test_hive_guardian.gd` | 3 | 51 | 3/3 passed |
| `test_forge_core_tuning.gd` | 1 | 2 | 1/1 passed |
| `test_ink_tyrant_probe.gd` | 1 | 3 | 1/1 passed |
| `test_stage_schedule_audit.gd` | 2 | 581 | 2/2 passed |
| `test_typing_level4.gd` | 8 | 231 | 8/8 passed |
| `test_typing_level5.gd` | 8 | 428 | 8/8 passed |
| `test_level_def_integrity.gd` | 4 | 92 | 4/4 passed |

## Left / assumptions

- A follow-up that wants to improve isolated duration or eliminate reported dead air needs contract-aware ownership of the typing-aware measurement path or a broader rebalance of campaign carryover. Adding normal waves from this lease alone repeatedly caused boss-delay and power-reset regressions.
- No retained old -> new data values exist. The table above is the complete list of attempted values and why each was restored.
- AC-099 remains the GitHub CI full-suite gate on Ubuntu and Windows; it was not run in this sandbox, as required.
