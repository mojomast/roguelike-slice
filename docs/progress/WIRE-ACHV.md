# WIRE-ACHV: achievement wiring

## Done

- Added `AchievementDefs` with 12 data-driven achievements: sector 1, sector 3,
  full campaign, 100 and 500 kills, chain 20, three relics, flawless campaign,
  50 grazes, 30 capsules, 100,000 score and 10 endless waves.
- Added `AchievementTracker`, a RefCounted wrapper around `AchievementRules`.
  It stores known unlocked ids in `user://achievements.cfg`, uses a separate
  under-test default under GUT, accepts an injected path and optional rule table,
  filters unknown saved ids, saves only new unlocks and returns newly unlocked ids.
- The tracker derives `relic_count` from the existing run-stat `relics` text and
  accepts run history's `lives_lost` as the alias for `deaths`. `EndScreen` adds
  the existing `run_ended` boolean as `won` before evaluation.
- `EndScreen` evaluates once per run-end signal. New ids appear as one
  `ACHIEVEMENT: <localized title>` line each inside the existing ScrollContainer.
  The label is removed and not recreated when a run has no new unlocks.
- Achievement titles are registered with the existing `MetaShell` `StringTable`.
  Autoplay and read-only-profile runs do not evaluate, announce or save unlocks.
- Added the four exactly named tests and retained Godot's `.uid` files for every
  new GDScript.
- No gameplay, RNG, scoring, spawn, movement, damage, asset, level, music or art
  data was changed. No sprite keys were added, so the asset contract did not need
  new entries.

## Test results

Every row below was run separately with
`timeout 600 tools/run_tests.sh -gselect=<file>.gd`. Counts are passing tests /
total tests, followed by asserts. The full suite was deliberately not run.

### Named tests

| File | Result |
|---|---|
| `tests/run/test_achievement_tracker.gd` | 3/3, 25 asserts |
| `tests/ui/test_end_screen_achievements.gd` | 1/1, 7 asserts |

The first tracker attempt reported 1/3 because its constructor resolved global
`load()`; qualifying `self.load()` fixed it. The first UI attempt passed 1/1 but
reported two detached-label orphans; immediate cleanup made the final run clean.

### Core tests

| File | Result |
|---|---|
| `test_accessibility_options.gd` | 5/5, 19 asserts |
| `test_achievement_rules.gd` | 4/4, 18 asserts |
| `test_bestiary.gd` | 4/4, 44 asserts |
| `test_challenge_library.gd` | 4/4, 153 asserts |
| `test_cli_args.gd` | 2/2, 10 asserts |
| `test_core_coverage_b.gd` | 23/23, 74 asserts |
| `test_daily_seed.gd` | 4/4, 33 asserts |
| `test_data_ids_lint.gd` | 3/3, 1704 asserts |
| `test_difficulty_director.gd` | 4/4, 22 asserts |
| `test_difficulty_runtime.gd` | 4/4, 15 asserts |
| `test_event_bus.gd` | 1/1, 141 asserts |
| `test_hold_action.gd` | 4/4, 39 asserts |
| `test_input_recording.gd` | 4/4, 1253 asserts |
| `test_input_setup.gd` | 1/1, 11 asserts |
| `test_local_leaderboard.gd` | 4/4, 34 asserts |
| `test_main_scene.gd` | 1/1, 16 asserts |
| `test_no_static_node_refs.gd` | 2/2, 3 asserts |
| `test_overflow_score.gd` | 2/2, 3 asserts |
| `test_palette.gd` | 6/6, 222 asserts |
| `test_pressure.gd` | 11/11, 153 asserts |
| `test_profile.gd` | 8/8, 40 asserts |
| `test_ref_1.gd` | 4/4, 13 asserts |
| `test_ref_2.gd` | 4/4, 13 asserts |
| `test_resource_directory.gd` | 2/2, 8 asserts |
| `test_rumble_planner.gd` | 4/4, 35 asserts |
| `test_run_history.gd` | 5/5, 38 asserts |
| `test_run_snapshot.gd` | 4/4, 21 asserts |
| `test_run_state_effects.gd` | 4/4, 21 asserts |
| `test_run_state.gd` | 4/4, 54 asserts |
| `test_run_telemetry.gd` | 4/4, 23 asserts |
| `test_score_keeper.gd` | 3/3, 4 asserts |
| `test_sector_map.gd` | 3/3, 48 asserts |
| `test_seed_code.gd` | 4/4, 25 asserts |
| `test_seeded_rng.gd` | 4/4, 73 asserts |
| `test_settings.gd` | 7/7, 48 asserts |
| `test_string_table.gd` | 4/4, 35 asserts |
| `test_unlock_tracker.gd` | 4/4, 17 asserts |

### UI tests

| File | Result |
|---|---|
| `test_blood_meter.gd` | 3/3, 10 asserts |
| `test_boss_bar_model.gd` | 4/4, 49 asserts |
| `test_caption_queue.gd` | 4/4, 19 asserts |
| `test_codex_capacity.gd` | 2/2, 2687 asserts |
| `test_credits_model.gd` | 4/4, 30 asserts |
| `test_danger_overlay.gd` | 6/6, 40 asserts |
| `test_draft_reroll.gd` | 5/5, 184 asserts |
| `test_end_screen_fit.gd` | 3/3, 16 asserts |
| `test_end_screen_gore.gd` | 3/3, 6 asserts |
| `test_end_screen_history.gd` | 4/4, 21 asserts |
| `test_end_screen_no_dupes.gd` | 2/2, 17 asserts |
| `test_fever_overlay.gd` | 12/12, 45 asserts |
| `test_hint_scheduler.gd` | 4/4, 29 asserts |
| `test_hud_blood_meter.gd` | 3/3, 12 asserts |
| `test_hud_readability.gd` | 4/4, 14 asserts |
| `test_hud.gd` | 4/4, 7 asserts |
| `test_kill_feed_model.gd` | 4/4, 28 asserts |
| `test_meta_shell.gd` | 4/4, 63 asserts |
| `test_minimap_model.gd` | 4/4, 236 asserts |
| `test_number_format.gd` | 4/4, 39 asserts |
| `test_pause_menu_codex.gd` | 3/3, 13 asserts |
| `test_pause_menu_gore.gd` | 3/3, 11 asserts |
| `test_pause_menu.gd` | 5/5, 22 asserts |
| `test_pause_typing.gd` | 6/6, 37 asserts |
| `test_run_stats_model.gd` | 4/4, 43 asserts |
| `test_score_popups.gd` | 3/3, 17 asserts |
| `test_screens.gd` | 3/3, 7 asserts |
| `test_shop_card_desc.gd` | 4/4, 233 asserts |
| `test_shop_card_layout.gd` | 2/2, 4 asserts |
| `test_shop_hud_overlap.gd` | 3/3, 12 asserts |
| `test_title_sequence.gd` | 7/7, 16 asserts |
| `test_typing_ui.gd` | 9/9, 87 asserts |
| `test_ui_coverage_a.gd` | 9/9, 34 asserts |
| `test_ui_coverage_b.gd` | 5/5, 14 asserts |

One `test_run_options.gd` selection matched both same-named files and passed
22/22 tests with 89 asserts: 12/12 in `tests/core/` and 10/10 in `tests/ui/`.

### Run tests

| File | Result |
|---|---|
| `test_blood_milestones.gd` | 3/3, 15 asserts |
| `test_blood_modifiers.gd` | 3/3, 29 asserts |
| `test_bomb_drops.gd` | 3/3, 18 asserts |
| `test_bonus_stage_rules.gd` | 4/4, 29 asserts |
| `test_checkpoint_planner.gd` | 4/4, 28 asserts |
| `test_continue_rules.gd` | 4/4, 34 asserts |
| `test_endless_director.gd` | 4/4, 1602 asserts |
| `test_event_library.gd` | 4/4, 1516 asserts |
| `test_extend_rules.gd` | 4/4, 38 asserts |
| `test_ghost_trail.gd` | 4/4, 184 asserts |
| `test_gore_run_stats.gd` | 3/3, 12 asserts |
| `test_intensity_curve.gd` | 4/4, 1035 asserts |
| `test_loadout_presets.gd` | 4/4, 38 asserts |
| `test_modifiers_b35.gd` | 3/3, 24 asserts |
| `test_modifiers_b39.gd` | 3/3, 24 asserts |
| `test_modifiers_b41.gd` | 3/3, 30 asserts |
| `test_modifiers_l1.gd` | 3/3, 114 asserts |
| `test_modifiers_l23.gd` | 3/3, 124 asserts |
| `test_modifiers_l45.gd` | 3/3, 89 asserts |
| `test_modifiers_x1.gd` | 3/3, 118 asserts |
| `test_modifiers_x2.gd` | 3/3, 83 asserts |
| `test_run_loop_wiring.gd` | 7/7, 84 asserts |
| `test_scrap_economy.gd` | 5/5, 63 asserts |
| `test_sector_graph.gd` | 5/5, 2943 asserts |
| `test_sector_modifiers.gd` | 3/3, 1160 asserts |
| `test_shop_inventory.gd` | 4/4, 30 asserts |
| `test_side_objectives.gd` | 4/4, 32 asserts |

### Contract and simulation tests

| File | Result |
|---|---|
| `tests/skins/test_asset_contract.gd` | 4/4, 456 asserts |
| `tests/levels/test_level_one_art.gd` | 16/16, 530 asserts |
| `tests/player/test_autopilot_v2.gd` | 3/3, 12 asserts |
| `tests/sim/test_run_sim.gd` | 3/3, 7 asserts |

Some main-scene suites printed non-failing ObjectDB warnings at engine exit;
some UI suites printed non-failing GUT cleanup warnings, and the shop-layout
suite printed two deprecation notices. None produced a failing test.

## Left

- AC-099 remains with GitHub CI: the ubuntu and Windows full-suite gate was not
  run locally, as required by the sandbox test rule.
- Nothing else is outstanding for WIRE-ACHV.

## Assumptions

- A GDScript const table is the established lightweight definition pattern and
  is explicitly allowed by the ticket, so no new data directory was introduced.
- A separate ConfigFile avoids changing the test-pinned Profile format.
- A flawless campaign requires `won`, five cleared sectors and zero deaths;
  merely calling an end-screen fixture with `won = true` is not enough.
- The run's relic display string is the shipped relic record, so counting its
  non-empty comma-separated names is the read-only derivation for that rule.
- Out-of-lease `.import` and `.uid` sidecars generated by Godot's import pass
  were removed; only the four leased new `.uid` files remain in the diff.
