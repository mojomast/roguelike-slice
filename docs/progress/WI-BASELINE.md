# WI-BASELINE — implementation and measurement handoff

## Contract and ownership

Implement the unchanged post-Ballet production baseline for Operation Weapon Identity. Owned files are only `tools/weapon_identity_baseline{,_metrics}.gd` plus UIDs, new `tests/sim/test_weapon_identity_baseline.gd` plus UID, `docs/integration/weapon_identity/baseline*`, and this note. No production gameplay, existing tests, data, balance, commits or pushes.

Done evidence required: real `main.tscn` + `RunController` normal campaign, unchanged defaults and read-only profile, real autoplay modals/drafts/routes, typing and tunnel+return, separate kill/escape/death/timeout/invalid outcomes, effective vs overkill damage where observable, deterministic paired repeat, named metric tests and appropriate sim tests. Existing campaign report tools are not used because they disable typing and bypass RunController.

## Implementation

- `weapon_identity_baseline.gd` instantiates the real main scene after autoloads initialise. It disables only automatic `GameWorld`/`RunController` processing, then calls their existing fixed-step methods in physics-then-process order. It does not inject intent or choose drafts/routes/shops. Run end stops before the autoplay restart.
- `weapon_identity_baseline_metrics.gd` owns strict outcome policy, nearest-rank performance summaries and a timing-independent fingerprint. `boss_kill`/`campaign_complete` requires `run_ended(won=true)`, five sector clears and a sector-5 boss kill; earlier escapes are allowed and all-boss achievements are separate.
- Observers record actual EventBus facts, Health.damaged HP loss/overkill, rail accepted damage/target-HP loss, bosses and durations, charge/reflection/graze data available in final stats, actual rack changes, Overdrive, typing, tunnel entry/return, resolved difficulty, power/economy choices, entity/projectile/pickup maxima and fixed-step host cost.
- Each invocation uses one seed, a fresh isolated `XDG_DATA_HOME`, `--autoplay`, and a 120,000-driver-step cap. Performance is headless simulation cost with observation excluded, not rendered frame time.

## Cache validation and failures

**Freeze update:** all baseline evidence is **pre–Cel Shock UI fix**. The cache excludes the Continue/bonus typing-modal correction (`b2fe7656` on the release base) and all later runtime/composer changes. It will not be resynced from the live worktree; comparisons use Git blobs at `3fa0b009`.

Before execution, `/home/mojo/.cache/bb-camera` matched the program-base worktree for **1,747 files** across `src/`, `data/` and `project.godot` with zero SHA-256 mismatches. `136fbc7b` is an ancestor of `3fa0b009`. Only leased scripts/tests/reports were copied into that cache. Engine: `/tmp/opencode/g48/Godot_v4.8-stable_linux.x86_64` (`4.8.stable.official.6b1d9928d`). Import generated the three owned UIDs, copied back with their scripts.

Failed attempts retained for reproducibility:

1. Static production types in the `-s SceneTree` driver compiled before autoloads, producing EventBus/VFX dependency errors and an invalid two-minute process. No report was produced. Converted the driver boundary to runtime `Variant` handles, matching existing standalone tools.
2. The first dynamic version had explicit-type inference errors; corrected before any campaign. A subsequent unoptimized observer exceeded a two-minute external cap with no script errors and no report. Economy snapshots were throttled and difficulty extrema sampled every 15 driver steps; a 12,000-step probe then produced a correctly classified **timeout**, not a completion.
3. Godot shutdown retains the known two-ObjectDB/one-resource diagnostics. Logs are scanned independently of exit status. These warnings are not treated as passing gameplay evidence.

## Evidence status

- Initial metric tests: **8/8 passing, 20 assertions** (superseded by the 14-test review correction below); `test_run_sim.gd` **3/3, 7 assertions**; `test_campaign_tunnels.gd` **8/8, 164 assertions**. Logs have no parse, load, collection or ignored-script errors. Full CI and independent parent review remain pending.
- Four bounded full campaigns completed: seeds **7, 11, 23 and repeat 7**, all strict `boss_kill`. Every run has five sector clears, five end-boss and five mid-boss kills, 21 typing segments and five tunnel entries/returns. Seed 23 has two non-terminal deaths; there are no escapes/timeouts/invalid full reports.
- Seed 7 and repeat 7 have identical canonical gameplay fingerprints (`7255b3a88483f192337e3abafbf8addc31b91df3740f222522d9505b9d6010bb`), including all gameplay/damage/choice data. Only host timings and the one-step title driver-index difference are excluded; both have 68,405 measured world samples.
- Final direct Git-blob validation again reports **1,747 files, zero mismatches** against `3fa0b009`. The final summary, raw hashes and reproduction commands are in `baseline_report.md` and `baseline_method.md`; resolved math is `baseline_difficulty.md`.

## Independent-review MUSTFIX corrections

1. Completion now follows production: five sector clears plus a final kill permit earlier escapes. All-end/all-boss achievements are separate. Original outcomes were unaffected because all v1 runs had five kills and no escapes.
2. Rail HP subtraction now reports explicit effective lower/upper and overkill upper bounds with unresolved-removal/spawn completeness. Kill deltas are summed instead of overwritten. V1 accepted damage remains valid; v1 effective/overkill are bounds only and v1 rail kills is latest-tunnel-only. See `baseline_erratum.md`.
3. Boss Health components bind to their actual root boss entity ID, not the latest row. V1 per-boss damage attribution is unreliable; outcomes/durations remain valid. Side aggregate stays an observed subset.

Corrected pure tests: **14/14 passing, 56 assertions**, including all named review cases and sector-5 terminal evidence. Both authorized v2 seed-7 runs completed as `boss_kill`: rail accepted 1214.5267692, effective lower 288.90016656 / upper 1214.5267692, overkill upper 925.626602640001, **145 kills**, 179 incomplete ticks, 120 unresolved removals and 120 untracked same-tick targets. Boss rows use stable root identity and match across the pair. V2 canonical gameplay fingerprints match at `062fb676f65c19a2316269e2bf6b1290d30db243dad1460f7ebcb4e6b6816471`. Original v1 JSON remains byte-for-byte preserved and no production resync/edit occurred. Corrected report and v1 erratum are complete; parent re-review is pending.

## Limits

The stock side autopilot does not exercise side charge/parry/swap/Overdrive; zero counts are not claims of missing mechanics. Its tunnel pilot does exercise charge/reflection. `build_power_last` in raw sector data is the resolved enemy-HP build scale H, not raw offense or DPS. Damage lacks weapon attribution; rail reflection/charge are the authored opportunity latches. Sampled difficulty extrema are not a per-tick export. Headless entity/tick numbers do not establish visual quality, listening approval, human feel, or rendered frame budgets.

## Independent endpoint-predicate amendment review

**Result: APPROVE, no findings.** Review scope was limited to GPT-6 Astra's parent-authored completeness predicate, `test_rail_spawn_and_kill_between_snapshots_remains_incomplete`, and the appended review/erratum documentation. Requiring no endpoint removals/spawns, `kill_delta == 0`, and `is_equal_approx(effective, accepted)` correctly rejects a target spawned and lethally removed wholly between snapshots. It also rejects unaccounted accepted damage without a kill, while preserving the exact surviving-target case. Existing bounds and kill aggregation are unchanged. The documentation correctly labels the frozen v2 count of 179 incomplete ticks as a **detected lower bound**; no new campaign measurement is needed.

Only the amended `tools/weapon_identity_baseline_metrics.gd` and `tests/sim/test_weapon_identity_baseline.gd` were copied into the still-frozen cache. No production resync, campaign run, raw JSON change or source edit was performed during this review.

Command:

```bash
GODOT=/tmp/opencode/g48/Godot_v4.8-stable_linux.x86_64 \
XDG_DATA_HOME=/tmp/opencode/wi-baseline-endpoint-review \
tools/run_tests.sh -gselect=test_weapon_identity_baseline.gd \
  2>&1 | tee /tmp/opencode/wi-baseline-endpoint-review.log
```

Result: **15/15 tests, 62 assertions, zero failures**. Log scan found no parse, load, collection or ignored-script errors. The only `ERROR:` line is the known one-resource shutdown diagnostic. Captured console text follows verbatim with ANSI formatting omitted; raw log is `/tmp/opencode/wi-baseline-endpoint-review.log`.

```text
Using /tmp/opencode/g48/Godot_v4.8-stable_linux.x86_64 (4.8.stable.official.6b1d9928d)
Godot Engine v4.8.stable.official.6b1d9928d - https://godotengine.org

---  GUT  ---
[INFO]:  using [/tmp/opencode/wi-baseline-endpoint-review/godot/app_userdata/Shotty Pew Pew 2] for temporary output.
Godot version:  4.8.0
GUT version:  9.7.1


res://tests/sim/test_weapon_identity_baseline.gd
* test_full_win_requires_final_boss_kill_and_every_sector_clear
* test_earlier_escape_with_final_kill_is_a_campaign_win_not_all_boss_achievement
* test_final_escape_is_a_loss_and_cannot_be_a_false_win
* test_player_death_timeout_and_unfinished_run_are_distinct
* test_earlier_escape_does_not_mask_a_later_player_death
* test_earlier_escape_without_terminal_evidence_is_invalid
* test_rail_kills_accumulate_across_two_tunnels
* test_rail_lethal_despawn_has_bounds_not_fabricated_overkill
* test_rail_noncombat_despawn_does_not_invent_damage_or_overkill
* test_rail_new_spawn_hit_same_tick_marks_observation_incomplete
* test_rail_surviving_target_tick_can_be_exact
* test_rail_spawn_and_kill_between_snapshots_remains_incomplete
* test_boss_damage_uses_bound_entity_identity_not_latest_row
* test_perf_summary_uses_nearest_rank_and_empty_is_explicit
* test_fingerprint_repeatability_excludes_only_host_timing_and_output
15/15 passed.




==============================================
= Run Summary
==============================================

Totals
------
Scripts               1
Tests                15
Passing Tests        15
Asserts              62
Time              0.411s


Ran Scripts matching "test_weapon_identity_baseline.gd"
---- All tests passed! ----
GUT 0.0.0:  https://github.com/bitwes/Gut/releases/tag/v0.0.0 is now available!

Results saved to res://test_results/junit.xml
WARNING: 2 ObjectDB instances were leaked at exit (run with `--verbose` for details).
   at: cleanup (core/object/object.cpp:2609)
ERROR: 1 resources still in use at exit (run with --verbose for details).
   at: clear (core/io/resource.cpp:822)
```
