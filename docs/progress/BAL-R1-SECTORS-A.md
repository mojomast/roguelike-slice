# BAL-R1-SECTORS-A progress

## Outcome

Retained one data-only change:

| File | Field | Old | New | Evidence |
|---|---|---:|---:|---|
| `data/bosses/clot_colossus.tres` | `Phase_spray.fire_interval` | 1.4 s | 1.0 s | Sector 3 keeps 8/8 clears and 2/2 boss defeats per seed, loses one life total instead of zero, and reduces reported empty time. |

No stage, enemy, source, asset, art, music, level, or test file is changed in the final diff. No new sprite key or new test function was requested, so there is no asset-contract edit or new test file. All probes that reduced boss defeats, failed a read-only contract, had no useful effect, or regressed another measurement were reverted.

The retained change improves the isolated sector-3 difficulty step and dead-air metrics, but it does **not** satisfy every goal. Sector 2 remains too short, sector 3 remains 1.48 s below the requested mean-length floor, all three sectors still report empty stretches, and the pinned 8/8 sector 2/3 autopilot contracts prevent deliberately tuning those same seeds below a 100% clear rate. Details and exact blockers are below.

## Method

The project was imported once with:

```sh
timeout 600 godot --headless --path . --import
```

Every isolated BEFORE and AFTER measurement used seeds **0-7**, the classic power bar, base rules, and one level per invocation:

```sh
timeout 600 godot --headless --path . -s tools/balance_report.gd -- --level=1 --seeds=0-7 --detail
timeout 600 godot --headless --path . -s tools/balance_report.gd -- --level=2 --seeds=0-7 --detail
timeout 600 godot --headless --path . -s tools/balance_report.gd -- --level=3 --seeds=0-7 --detail
```

The campaign comparison used the same eight seeds and the seeded `random` policy:

```sh
timeout 600 godot --headless --path . -s tools/campaign_report.gd -- --seeds=0-7 --sectors=1-3
```

Isolated lives left is `3 - mean lives lost`. Empty-stretch values are the detail tool's `>= 4 s, no boss` count and total seconds. Mean clear time is the tool's winning-run summary and includes the normal clear delay.

## BEFORE: real isolated tool output

### Sector 1 BEFORE

```text
Balance report: level_1
| Seed | Won | Ticks | Clear (s) | Lives lost | Damage taken | Shield lost | Bosses defeated | Peak enemies |
|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|
| 0 | false | 7792 | 129.87 | 3 | 3 | 0 | 1 | 17 |
| 1 | true | 11249 | 187.48 | 0 | 0 | 0 | 2 | 15 |
| 2 | true | 11332 | 188.87 | 0 | 0 | 0 | 2 | 19 |
| 3 | true | 11345 | 189.08 | 0 | 0 | 0 | 2 | 18 |
| 4 | true | 11249 | 187.48 | 0 | 0 | 0 | 2 | 19 |
| 5 | true | 11342 | 189.03 | 0 | 0 | 0 | 2 | 16 |
| 6 | true | 11664 | 194.4 | 2 | 2 | 0 | 2 | 21 |
| 7 | true | 11249 | 187.48 | 0 | 0 | 0 | 2 | 19 |
SUMMARY runs=8 wins=7 win_rate=87.5% mean_clear_s=189.12 max_clear_s=194.4
Runs: 8 | Total kills: 1398 | Mean kills: 174.75 | Total score: 924640 | Mean score: 115580.0
Empty stretches: Count 58 | Total length 472.0 s
Core Warden: mean spawn 173.98 s | mean defeat 186.52 s | defeated/spawned 7/7
Gatekeeper: mean spawn 23.02 s | mean defeat 63.56 s | defeated/spawned 8/8
```

### Sector 2 BEFORE

```text
Balance report: level_2
| Seed | Won | Ticks | Clear (s) | Lives lost | Damage taken | Shield lost | Bosses defeated | Peak enemies |
|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|
| 0 | true | 7995 | 133.25 | 0 | 0 | 0 | 2 | 20 |
| 1 | true | 7447 | 124.12 | 0 | 0 | 0 | 2 | 20 |
| 2 | true | 8167 | 136.12 | 2 | 2 | 0 | 2 | 20 |
| 3 | true | 6962 | 116.03 | 1 | 3 | 2 | 2 | 21 |
| 4 | true | 7265 | 121.08 | 0 | 0 | 0 | 2 | 23 |
| 5 | true | 8689 | 144.82 | 1 | 1 | 0 | 2 | 21 |
| 6 | true | 7740 | 129.0 | 0 | 0 | 0 | 2 | 19 |
| 7 | true | 7703 | 128.38 | 1 | 1 | 0 | 2 | 12 |
SUMMARY runs=8 wins=8 win_rate=100.0% mean_clear_s=129.1 max_clear_s=144.82
Runs: 8 | Total kills: 791 | Mean kills: 98.88 | Total score: 1268555 | Mean score: 158569.38
Empty stretches: Count 9 | Total length 140.0 s
Dreadnought: mean spawn 74.59 s | mean defeat 126.5 s | defeated/spawned 8/8
Gatekeeper: mean spawn 48.65 s | mean defeat 81.42 s | defeated/spawned 8/8
```

The current revision therefore has **no Dreadnought timeout spike**: all eight seeds defeat it. The older 384 -> 320 HP candidate was not a valid fix for the measured problem.

### Sector 3 BEFORE

```text
Balance report: level_3
| Seed | Won | Ticks | Clear (s) | Lives lost | Damage taken | Shield lost | Bosses defeated | Peak enemies |
|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|
| 0 | true | 8873 | 147.88 | 0 | 0 | 0 | 2 | 10 |
| 1 | true | 8531 | 142.18 | 0 | 0 | 0 | 2 | 9 |
| 2 | true | 8798 | 146.63 | 0 | 0 | 0 | 2 | 9 |
| 3 | true | 8860 | 147.67 | 0 | 0 | 0 | 2 | 11 |
| 4 | true | 8852 | 147.53 | 0 | 0 | 0 | 2 | 9 |
| 5 | true | 8788 | 146.47 | 0 | 0 | 0 | 2 | 9 |
| 6 | true | 8933 | 148.88 | 0 | 0 | 0 | 2 | 9 |
| 7 | true | 8536 | 142.27 | 0 | 0 | 0 | 2 | 7 |
SUMMARY runs=8 wins=8 win_rate=100.0% mean_clear_s=146.19 max_clear_s=148.88
Runs: 8 | Total kills: 1266 | Mean kills: 158.25 | Total score: 1472880 | Mean score: 184110.0
Empty stretches: Count 44 | Total length 387.0 s
Heart of the Vein: mean spawn 128.47 s | mean defeat 143.59 s | defeated/spawned 8/8
Clot Colossus: mean spawn 48.65 s | mean defeat 61.46 s | defeated/spawned 8/8
```

### Campaign BEFORE

```text
Campaigns: 8 played, 8 won (100.00%)
| Sector | Attempts | Cleared | Clear rate | Mean length (s) | Mean lives lost |
|---:|---:|---:|---:|---:|---:|
| 1 | 8 | 8 | 100.00% | 174.19 | 0.12 |
| 2 | 8 | 8 | 100.00% | 86.33 | 0.12 |
| 3 | 8 | 8 | 100.00% | 120.22 | 0.38 |
```

## AFTER: real isolated tool output, final retained diff

### Sector 1 AFTER

```text
Balance report: level_1
| Seed | Won | Ticks | Clear (s) | Lives lost | Damage taken | Shield lost | Bosses defeated | Peak enemies |
|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|
| 0 | false | 7792 | 129.87 | 3 | 3 | 0 | 1 | 17 |
| 1 | true | 11249 | 187.48 | 0 | 0 | 0 | 2 | 15 |
| 2 | true | 11332 | 188.87 | 0 | 0 | 0 | 2 | 19 |
| 3 | true | 11345 | 189.08 | 0 | 0 | 0 | 2 | 18 |
| 4 | true | 11249 | 187.48 | 0 | 0 | 0 | 2 | 19 |
| 5 | true | 11342 | 189.03 | 0 | 0 | 0 | 2 | 16 |
| 6 | true | 11664 | 194.4 | 2 | 2 | 0 | 2 | 21 |
| 7 | true | 11249 | 187.48 | 0 | 0 | 0 | 2 | 19 |
SUMMARY runs=8 wins=7 win_rate=87.5% mean_clear_s=189.12 max_clear_s=194.4
Runs: 8 | Total kills: 1398 | Mean kills: 174.75 | Total score: 924640 | Mean score: 115580.0
Empty stretches: Count 58 | Total length 472.0 s
Core Warden: mean spawn 173.98 s | mean defeat 186.52 s | defeated/spawned 7/7
Gatekeeper: mean spawn 23.02 s | mean defeat 63.56 s | defeated/spawned 8/8
```

### Sector 2 AFTER

```text
Balance report: level_2
| Seed | Won | Ticks | Clear (s) | Lives lost | Damage taken | Shield lost | Bosses defeated | Peak enemies |
|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|
| 0 | true | 7995 | 133.25 | 0 | 0 | 0 | 2 | 20 |
| 1 | true | 7447 | 124.12 | 0 | 0 | 0 | 2 | 20 |
| 2 | true | 8167 | 136.12 | 2 | 2 | 0 | 2 | 20 |
| 3 | true | 6962 | 116.03 | 1 | 3 | 2 | 2 | 21 |
| 4 | true | 7265 | 121.08 | 0 | 0 | 0 | 2 | 23 |
| 5 | true | 8689 | 144.82 | 1 | 1 | 0 | 2 | 21 |
| 6 | true | 7740 | 129.0 | 0 | 0 | 0 | 2 | 19 |
| 7 | true | 7703 | 128.38 | 1 | 1 | 0 | 2 | 12 |
SUMMARY runs=8 wins=8 win_rate=100.0% mean_clear_s=129.1 max_clear_s=144.82
Runs: 8 | Total kills: 791 | Mean kills: 98.88 | Total score: 1268555 | Mean score: 158569.38
Empty stretches: Count 9 | Total length 140.0 s
Dreadnought: mean spawn 74.59 s | mean defeat 126.5 s | defeated/spawned 8/8
Gatekeeper: mean spawn 48.65 s | mean defeat 81.42 s | defeated/spawned 8/8
```

### Sector 3 AFTER

```text
Balance report: level_3
| Seed | Won | Ticks | Clear (s) | Lives lost | Damage taken | Shield lost | Bosses defeated | Peak enemies |
|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|
| 0 | true | 8861 | 147.68 | 0 | 0 | 0 | 2 | 10 |
| 1 | true | 8921 | 148.68 | 0 | 0 | 0 | 2 | 9 |
| 2 | true | 9592 | 159.87 | 1 | 1 | 0 | 2 | 10 |
| 3 | true | 8981 | 149.68 | 0 | 0 | 0 | 2 | 11 |
| 4 | true | 8686 | 144.77 | 0 | 0 | 0 | 2 | 9 |
| 5 | true | 8860 | 147.67 | 0 | 0 | 0 | 2 | 9 |
| 6 | true | 8855 | 147.58 | 0 | 0 | 0 | 2 | 9 |
| 7 | true | 8535 | 142.25 | 0 | 0 | 0 | 2 | 10 |
SUMMARY runs=8 wins=8 win_rate=100.0% mean_clear_s=148.52 max_clear_s=159.87
Runs: 8 | Total kills: 1260 | Mean kills: 157.5 | Total score: 1437001 | Mean score: 179625.12
Lives lost by cause: enemy:heart_of_the_vein = 1
Empty stretches: Count 42 | Total length 375.0 s
Heart of the Vein: mean spawn 128.47 s | mean defeat 145.92 s | defeated/spawned 8/8
Clot Colossus: mean spawn 48.65 s | mean defeat 61.41 s | defeated/spawned 8/8
```

### Campaign AFTER

```text
Campaigns: 8 played, 8 won (100.00%)
| Sector | Attempts | Cleared | Clear rate | Mean length (s) | Mean lives lost |
|---:|---:|---:|---:|---:|---:|
| 1 | 8 | 8 | 100.00% | 174.19 | 0.12 |
| 2 | 8 | 8 | 100.00% | 86.33 | 0.12 |
| 3 | 8 | 8 | 100.00% | 120.22 | 0.38 |
```

The final Clot-only campaign output is identical to BEFORE. A later, rejected Heart-HP probe did change it, as recorded below; that probe is not in the final data.

## BEFORE -> AFTER comparison and goal status

| Metric | Sector 1 | Sector 2 | Sector 3 |
|---|---:|---:|---:|
| Clear rate BEFORE -> AFTER | 87.50% -> 87.50% | 100.00% -> 100.00% | 100.00% -> 100.00% |
| Mean clear seconds BEFORE -> AFTER | 189.12 -> 189.12 | 129.10 -> 129.10 | 146.19 -> 148.52 |
| Mean lives left BEFORE -> AFTER | 2.375 -> 2.375 | 2.375 -> 2.375 | 3.000 -> 2.875 |
| Empty count / seconds BEFORE -> AFTER | 58 / 472 -> 58 / 472 | 9 / 140 -> 9 / 140 | 44 / 387 -> 42 / 375 |
| Total kills BEFORE -> AFTER | 1398 -> 1398 | 791 -> 791 | 1266 -> 1260 |
| End-boss defeats BEFORE -> AFTER | 7/7 -> 7/7 | 8/8 -> 8/8 | 8/8 -> 8/8 |
| Mid-boss defeats BEFORE -> AFTER | 8/8 -> 8/8 | 8/8 -> 8/8 | 8/8 -> 8/8 |

- **Escalating difficulty:** sector 3's mean lives-left advantage over sector 2 falls from 0.625 to exactly 0.500, satisfying the requested maximum step. The Heart remains beatable on every seed and now causes one death in the sample.
- **Clear-rate goal:** sector 1 is in the 70-95% band. Sectors 2 and 3 stay at 100% because their read-only tests explicitly require every seed 0-7 to survive and defeat both bosses; intentionally failing one of those seeds is not an allowed tuning route.
- **Run-length goal:** sector 1 passes. Sector 2 remains below 150 s and sector 3 remains just below it. Campaign sector 2/3 lengths also remain below the band.
- **No-dead-air goal:** improved but not met in sector 3; unchanged and unmet in sectors 1 and 2.
- **No other target regression:** clears, lives, boss defeats, and campaign results are preserved. The isolated sector-3 kill/score totals decrease slightly alongside the intended extra death and changed fight timing; kills are not used as a success threshold. No change was retained after a clear, boss-defeat, contract, or campaign regression.

## Rejected probes (all reverted)

| Probe | Old -> new | Observed result and reason for rejection |
|---|---|---|
| Stage 2 and 3 `typing_grace_time` | 0 -> 32 s | Removed the shared 17 s gap but sector 2 fell from 8/8 to 5/8 clears; incompatible with pinned survival. |
| Dreadnought exposing turret HP, each | 70 -> 140 | Mean 129.10 -> 145.36 s, but Dreadnought defeats fell from 8/8 to 6/8 (seeds 2 and 5 escaped). |
| Dreadnought core HP, documented candidate | 384 -> 320 | Current baseline already defeats 8/8, and `test_dreadnought_builds_from_def` fails the 1.2x Core Warden contract. |
| Heart `Phase_bleed.fire_interval` | 0.6 -> 0.5 s | Byte-identical rows and summaries; no useful effect. |
| Heart `Phase_arteries.fire_interval` | 1.4 -> 1.1 s | Mean 146.18 s, no lives lost, no dead-air improvement; no useful effect. |
| Clot `Phase_spray.fire_interval` refinement | 1.0 -> 0.9 s | Mean 148.41 s and 44 / 382 empty metrics, slightly worse than the retained 1.0 s result. |
| Final blood wave time | 97.0 -> 101.5 s | Mean 147.50 s and 48 / 385 empty metrics, worse than 1.0 s Clot alone. |
| Final blood wave count | 3 -> 8 | Improved empty metrics to 42 / 367, but fails the exact stage-3 schedule snapshot; reverted. |
| Heart `death_time` | 1.8 -> 3.5 s | Identical sector rows and summaries; this field does not alter clear ticks here. |
| Gatekeeper core HP | 110 -> 114 | Mean 130.02 s, but seed 5 Dreadnought escaped; boss defeats fell to 7/8. |
| Heart entrance time | 1.4 -> 3.0 s | Mean 149.56 s but removed the intended only life loss and still missed 150 s. |
| Heart core HP | 380 -> 388 | Isolated mean improved to 148.85 s, but campaign sector 3 shortened from 120.22 to 120.03 s, violating the no-regression rule. |

## Exact read-only blockers

These are recorded for the owners; no existing test was edited, skipped, or weakened.

1. **Dreadnought 384 -> 320 HP**
   - File/test: `tests/boss/test_dreadnought.gd::test_dreadnought_builds_from_def`, line 69.
   - Assertion: `assert_almost_eq(BOSS.hp, WARDEN.hp * 1.2, 5.0, "about 1.2x the Core Warden's pool")`.
   - Observed while the probe was active: `[320.00000000000000000000] expected to equal [384.0] +/- [5.0]: about 1.2x the Core Warden's pool`.
   - Old/new: 384 -> 320 HP. Reverted; final file passes 3/3 tests with 33 asserts.

2. **Final blood wave 3 -> 8**
   - File/test: `tests/stage/test_stage_data_hygiene.gd::test_stage_spawn_schedule_unchanged`, line 168.
   - Assertion: `assert_eq(_schedule_signature(stage3), STAGE_3_SCHEDULE, "stage_3 sorted (time, enemy, count) spawn schedule is unchanged")`.
   - Relevant observed mismatch: new `97.00|sickle_cell|8` versus pinned `97.00|sickle_cell|3`; one of 48 indexes differed.
   - Old/new: 3 -> 8 enemies. Reverted; final file has two passing tests plus its pre-existing pending test, with 43 asserts and no failure.

3. **Stage 2 typing-grace probe**
   - File/test: `tests/sim/test_level2_autopilot.gd::test_level2_seeds_0_to_7_survive_the_stage`.
   - Assertion: `assert_true(failures.is_empty(), "\n".join(failures))`.
   - Old/new survival: 8/8 -> 5/8; seeds 2, 3, and 4 ended false in the real balance tool. The invalid configuration was reverted before running the pinned test; final file passes 2/2 tests.

4. **Dreadnought durability probes**
   - File/test: `tests/sim/test_level2_boss_defeats.gd::test_level2_dreadnought_defeated_on_seeds_0_to_7`.
   - Assertion: `assert_true(failures.is_empty(), "\n".join(failures))`.
   - Turret 70 -> 140 each: boss defeats 8/8 -> 6/8. Gatekeeper 110 -> 114 plus unchanged Dreadnought: boss defeats 8/8 -> 7/8. Both were reverted; final file passes its single test.

5. **Adding sector-1 waves to attack dead air**
   - File/test: `tests/levels/test_stage_1_b18_hookup.gd::test_stage_1_existing_waves_unchanged`, line 87.
   - Assertion: `assert_eq(STAGE.waves.size(), EXISTING_WAVES.size() + appended, "only the new splitter/lancer waves (if any) were appended")`.
   - Current wave count is 22 (20 snapshot entries plus splitter/lancer). Any added wave makes it at least 23 and fails this contract. This was identified from the read-only assertion and not applied.
   - The alternate scroll-speed lever is also pinned by `tests/stage/test_track_world.gd::test_scroll_locks_when_the_boss_spawns`, line 36: `assert_almost_eq(world.ctx.scroll_speed, 90.0, 0.01)`.

6. **Clear-rate target versus pinned tests**
   - `tests/sim/test_level2_autopilot.gd` and `test_level2_boss_defeats.gd` require all eight seeds to survive and defeat Dreadnought.
   - `tests/sim/test_level3_autopilot.gd::test_level3_seeds_0_to_7_survive_the_blood_stage` and `test_level3_mid_boss_and_boss_are_defeated` require all eight seeds and both bosses.
   - The 70-95% goal and those same-seed contracts cannot both be satisfied by an intentional failure. The read-only tests take precedence.

## Final focused test results

The full GUT suite was deliberately **not** run locally, per the ticket rule. Every row below was run with its own `timeout 600 tools/run_tests.sh -gselect=<file>` invocation. Repeated reruns during final probe validation also passed; this table reports the final-state result for each unique file. The two probe-time failures and their reverts are documented above.

| Test file | Tests | Asserts | Final result |
|---|---:|---:|---|
| `test_level1_autopilot.gd` | 2 | 2 | 2/2 passed |
| `test_level2_autopilot.gd` | 2 | 2 | 2/2 passed |
| `test_level2_boss_defeats.gd` | 1 | 1 | 1/1 passed |
| `test_level3_autopilot.gd` | 3 | 4 | 3/3 passed |
| `test_boss_duels.gd` | 10 | 56 | 10/10 passed |
| `test_enemy_durability_table.gd` | 3 | 265 | 3/3 passed |
| `test_clot_colossus.gd` | 3 | 46 | 3/3 passed |
| `test_dreadnought.gd` | 3 | 33 | 3/3 passed |
| `test_boss_data_lint.gd` | 7 across 2 matching scripts | 1319 | 7/7 passed |
| `test_level_3.gd` | 8 | 755 | 8/8 passed |
| `test_stage_3_hook9.gd` | 3 | 30 | 3/3 passed |
| `test_stage_3_hook10.gd` | 3 | 38 | 3/3 passed |
| `test_stage_data_lint.gd` | 11 | 993 | 11/11 passed |
| `test_stage_data_hygiene.gd` | 3 | 43 | 2 passed, 1 pre-existing pending; 0 failed |
| `test_stage_schedule_audit.gd` | 2 | 581 | 2/2 passed |
| `test_level_determinism.gd` | 6 | 6 | 6/6 passed |
| `test_five_level_sim.gd` | 3 | 3 | 3/3 passed |
| `test_input_fuzz.gd` | 6 | 209 | 6/6 passed |
| `test_typing_boss_sim.gd` | 3 | 165 | 3/3 passed |
| `test_typing_sim.gd` | 3 | 106 | 3/3 passed |
| `test_run_sim.gd` | 3 | 7 | 3/3 passed |
| `test_level_def_integrity.gd` | 4 | 92 | 4/4 passed |
| `test_typing_level3.gd` | 8 | 373 | 8/8 passed |
| `test_asset_contract.gd` | 4 | 968 | 4/4 passed |
| `test_level_one_art.gd` | 16 | 1042 | 16/16 passed, including `test_every_contract_key_resolves_from_level1` |
| `test_gatekeeper.gd` | 3 | 29 | 3/3 passed |
| `test_heart_of_the_vein.gd` | 3 | 81 | 3/3 passed |
| `test_hive_guardian.gd` | 3 | 51 | 3/3 passed |
| `test_windup_giant.gd` | 3 | 61 | 3/3 passed |
| `test_aneurysm.gd` | 3 | 51 | 3/3 passed |
| `test_level3_boss_poses.gd` | 1 | 96 | 1/1 passed |
| `test_level3_backgrounds_wired.gd` | 4 | 55 | 4/4 passed |
| `test_forge_core.gd` | 3 | 83 | 3/3 passed |
| `test_ink_tyrant.gd` | 3 | 84 | 3/3 passed |

## Left / assumptions

- No additional safe, beneficial data change was found for sectors 1 and 2. Their final resources are intentionally byte-identical to BEFORE rather than retaining a change that fails the ticket's keep/revert rule.
- Fully removing dead air requires a contract-aware follow-up that owns the read-only schedule snapshots or the track data outside this lease. Sector 2's sub-150 s duration also needs a content/pacing change that does not create Dreadnought escapes.
- AC-099 remains the GitHub CI gate on Ubuntu and Windows. It was not run in this sandbox, as required.
- Changes are uncommitted. `.godot/` is not part of the diff, and there are no new `.gd` or `.uid` files.
