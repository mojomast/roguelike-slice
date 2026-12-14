# STG-L5OPEN: Hive Forge opening enemies

## Done

- Replaced 28 copied non-roster wave enemies in `data/stages/stage_5.tres` with existing Hive Forge enemy resources. The wave array still has 64 entries, and every time, count, interval, formation, lane, spacing, mirroring, snake-path and formation-drop field is unchanged.
- Kept `weaver` at 36.0 s and `dart` at 41.0 s as the typing-roster waves inside `l5_time`. These are the only stage 2 enemy ids left in stage 5 waves. All four typing segments retain their roster and resources.
- Removed the 17 enemy `ext_resource` declarations that became unused. `dart` and `weaver` remain declared for the two roster waves; boss, mid-boss, duration and typing segments are unchanged.
- Deleted only the approved copied-wave counting loop and assertion from `tests/levels/test_level_5.gd::test_stage_5_waves_name_known_enemies`. The wave-count, duration, boss, stage-id and known-enemy checks are unchanged; the `stage.waves.size() >= STAGE_2.waves.size()` check remains at its original strength.
- Added `tests/stage/test_stage5_opening_enemies.gd` with the three required tests and its Godot-generated `.uid`.

## Enemy mapping

The replacements use existing biomech resources already referenced by stage 5. HP values below come directly from the enemy resources; the base `dart` uses `EnemyDef`'s default 1 HP. Replacements preserve the copied wave's role and approximate its firing or movement pattern while using the lower-HP Hive Forge set.

| Copied enemy | Replacement | HP (old -> new) | Role and pattern comparison |
|---|---|---:|---|
| `dart` (except 41.0 s roster wave) | `forge_drone` | 1 -> 1 | Fast fodder; straight 260 px/s flight replaces the dart's 290 px/s sine flight, with no added gun. |
| `weaver` (except 36.0 s roster wave) | `chrome_wasp` | 3 -> 1.8 | Fast attacker; aimed spray and dash retain pressure at lower HP. |
| `turret` | `bone_turret` | 8 -> 4 | Parked shooter with an aimed three-shot fan. |
| `spinner` at 25.0 s | `bone_turret` | 24 -> 4 | Parked shooter. This slot uses the turret to avoid two same-lane `marrow_pump` shooters within three seconds (the 22.5 s pulsar replacement). |
| `spinner` at 38.5 s | `marrow_pump` | 24 -> 3.5 | Parked radial shooter; five-way rings replace four-way spinning rings. |
| `carrier` | `gear_grinder` | 30 -> 3 | Tough contact heavy with stop-and-go movement. |
| `hatch` | `bone_turret` | 12 -> 4 | Stationary/floor shooter with an aimed three-shot fan. |
| `walker` | `piston_crawler` | 8 -> 2.5 | Ground heavy with aimed bursts. |
| `mine` | `rivet_mine` | 3 -> 1.5 | Slow drifting death hazard with an eight-way radial burst. |
| `sniper` | `bone_turret` | 6 -> 4 | Parked, telegraphed shooter; three aimed shots replace the single sniper shot. |
| `bomber` | `piston_crawler` | 4 -> 2.5 | Armed heavy with aimed bursts. |
| `shieldbearer` | `gear_grinder` | 4 -> 3 | Stop-and-go heavy at similar HP. |
| `splitter` | `hive_cell` | 3 -> 1.8 | Death-triggered threat; an eight-way ring replaces child darts. |
| `lancer` | `chrome_wasp` | 1.5 -> 1.8 | Matching dash role and similar HP, with a light aimed spray. |
| `stalker` | `nerve_spitter` | 3 -> 2 | Homing-Y attacker with aimed shots. |
| `pulsar` | `marrow_pump` | 5 -> 3.5 | Parked radial shooter; five-way rings replace sixteen-way rings. |
| `swarmling` | `forge_drone` | 1 -> 1 | Fast, unarmed 1 HP swarm fodder. |
| `hornet` | `chrome_wasp` | 2 -> 1.8 | Near-direct dash/spray equivalent with slightly faster firing. |
| `orbiter` | `marrow_pump` | 4 -> 3.5 | Parked radial shooter; five-way rings replace the rotating four-way cross. |
| `sentinel` | `bone_turret` | 8 -> 4 | Parked, telegraphed aimed three-shot fan, retaining the 30-degree spread. |

## Focused test results

All counts below are from final passing runs in this worktree.

| Command selection | Result | Assertions |
|---|---:|---:|
| `test_stage5_opening_enemies.gd` | 3/3 tests passed | 491 |
| `test_level_5.gd` | 4/4 tests passed | 376 |
| `test_stage_data_lint.gd` | 11/11 tests passed | 993 |
| `test_stage_5_hook.gd` | 2/2 tests passed | 206 |
| `test_stage_5_sets_de.gd` | 2/2 tests passed | 126 |
| `test_typing_level5.gd` | 8/8 tests passed | 428 |
| `test_stage_schedule_audit.gd` | 2/2 tests passed | 581 |
| `test_level5_autopilot.gd` | 2/2 tests passed; seeds 0-7 survived and defeated both bosses | 2 |
| **Focused total** | **34/34 tests passed** | **3203** |

The level 5 autopilot run took 142.505 seconds. Godot reported nine `ObjectDB` leak warnings at exit after the autopilot and schedule-audit processes; both GUT runs reported all tests passed.

## Whole-suite result

Ran `timeout 2400 tools/run_tests.sh` once after the focused checks:

| Scripts | Tests | Passing | Pending/risky | Assertions | Time |
|---:|---:|---:|---:|---:|---:|
| 436 | 1834 | 1831 | 3 | 94016 | 2139.119 s |

There were no failing tests. All three pending tests are in `tests/gpu_fx/test_neon_storm.gd` and report `RenderingDevice is not available`: `test_impulse_semantics_match_cpu`, `test_status_reports_backend`, and `test_backend_is_gpu_when_device_available`. GUT reported three warnings. At process exit Godot also reported 92 leaked `ObjectDB` instances and eight resources still in use; these warnings did not produce a test failure.

During focused iteration, removing the protected test's trailing blank line initially dedented its last existing assertion and caused a parse error. Restoring the original indentation fixed it; the final protected-file run passed 4/4, and its final diff contains only the approved deletion.

## Left and assumptions

- No gameplay code, enemy resources, typing resources, bosses, other stages, assets or unapproved tests were changed.
- Typing segments name enemy rosters rather than specific `WaveDef` resources. Following the level 3/4 roster convention, one existing wave for each required legacy roster id is sufficient; the 36.0 s `weaver` and 41.0 s `dart` satisfy the existing typing roster test while all other copied slots become biomech.
- The 25.0 s spinner mapping is intentionally different from the 38.5 s spinner mapping to satisfy the existing parked-shooter lane-clearance lint without changing any wave field.
- No existing test or autopilot seed blocks this change. No work remains for STG-L5OPEN.
