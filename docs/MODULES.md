# Standalone modules

This catalogue records the standalone `RefCounted`/`Resource` modules under
`src/` that, at the time of DOC-12, had no caller in `src/` outside their own
file. "Standalone" means the module needs no scene tree, autoload, engine clock
or global RNG: time and seeded randomness are passed in, so it is headless-safe
and deterministic.

How the list was built: every `class_name` under `src/` was collected with
`grep -rn class_name`, then each class name and source path was searched for in
`src/` excluding its own file. Modules with no match are listed below; derived
`RefCounted` types are included even when their immediate `extends` is another
`RefCounted` (for example `ChargeBehavior extends EnemyBehavior`). Node,
`Node2D`, `Control` and `CanvasLayer` modules are out of scope, as are modules
that already have a caller in `src/`.

## Status

As of Dec 14, 2026 every module listed here has a caller in `src/` (each
`class_name` was searched for outside its own file, ignoring comment lines), so
the catalogue now doubles as a map of where each one is wired.


| Status | Meaning |
| --- | --- |
| `unwired` | No caller in `src/` outside the module's own file yet. |
| `wired (where)` | A WIRE ticket has since connected it; `where` names the caller. |

The table below is intentionally still useful after wiring: a row's status may
change to `wired (where)`, but the file and `class_name` stay listed. The DOC-12
guard test only checks that every listed file exists and declares its
`class_name`.

## Audio

| File | class_name | Purpose | Main API | Test | Status |
| --- | --- | --- | --- | --- | --- |
| `src/audio/duck_planner.gd` | `DuckPlanner` | Priority-aware voice admission and smoothed music ducking without touching `AudioServer`. | `request`, `target_music_db`, `step`, `active_count`, `prune` | `tests/audio/test_duck_planner.gd` | wired (`audio/audio_director.gd`) |

## Boss

| File | class_name | Purpose | Main API | Test | Status |
| --- | --- | --- | --- | --- | --- |
| `src/boss/attack_scheduler.gd` | `AttackScheduler` | Weighted boss attack picker with HP windows, cooldowns, repeat caps, windup/fire phases and enrage scaling. | `setup`, `set_phase`, `tick` | `tests/boss/test_attack_scheduler.gd` | wired (`boss/boss_attack_clock.gd`, `boss/boss_brain.gd`) |

## Combat and bullets

| File | class_name | Purpose | Main API | Test | Status |
| --- | --- | --- | --- | --- | --- |
| `src/bullets/pattern_generators.gd` | `PatternGenerators` | All-static deterministic generators for spiral, rose, lissajous, gap fan/ring and sine-column patterns. | `spiral`, `rose`, `lissajous`, `fan_with_gap`, `ring_with_gap`, `sine_column` | `tests/bullets/test_pattern_generators.gd` | wired (`bullets/pattern_runner.gd`) |
| `src/combat/combo_meter.gd` | `ComboMeter` | Kill-streak combo meter with idle timeout, tiered point multipliers and save/restore. | `register_kill`, `tick`, `register_hit_taken`, `multiplier_for`, `best_combo`, `to_dict`, `from_dict` | `tests/combat/test_combo_meter.gd` | wired (`combat/combat_feel.gd`) |
| `src/combat/status_effects.gd` | `StatusEffects` | Burn/slow/shock status model with prorated burn ticks, capped slow stacks and deterministic shock chains. | `apply`, `is_active`, `tick`, `chain_targets`, `shock_power`, `clear`, `to_dict`, `from_dict` | `tests/combat/test_status_effects.gd` | wired (`combat/combat_feel.gd`) |

## Core

| File | class_name | Purpose | Main API | Test | Status |
| --- | --- | --- | --- | --- | --- |
| `src/core/accessibility_options.gd` | `AccessibilityOptions` | Colorblind remap, bullet contrast, speed clamp and persisted accessibility toggles separate from `Settings`. | `remap_color`, `contrast_bullet_color`, `save`, `load` | `tests/core/test_accessibility_options.gd` | wired (`combat/combat_feel.gd`, `combat/rumble_driver.gd` +9 more) |
| `src/core/bestiary.gd` | `Bestiary` | Enemy discovery and kill tracking independent of `Profile`, with tolerant save/load. | `seen`, `killed`, `entry`, `entries`, `discovered_count`, `completion`, `newly_seen_since`, `to_dict`, `from_dict`, `save`, `load` | `tests/core/test_bestiary.gd` | wired (`ui/meta_shell.gd`) |
| `src/core/difficulty_director.gd` | `DifficultyDirector` | Dynamic difficulty state from kills, grazes, damage and deaths, exposing spawn, bullet-speed and drop multipliers. | `intensity`, `on_kill`, `on_graze`, `on_damage_taken`, `on_death`, `tick`, `spawn_rate_mult`, `bullet_speed_mult`, `drop_bonus` | `tests/core/test_difficulty_director.gd` | wired (`core/difficulty_bridge.gd`) |
| `src/core/input_recording.gd` | `InputRecording` | Deterministic replay format with RLE frames, CRC-32 validation and a playback cursor. | `record`, `finish`, `from_bytes`, `frame_at`, `frame_count`, `next_frame`, `has_next`, `reset_playback`, `save_to`, `load_from`, `quantise_aim` | `tests/core/test_input_recording.gd` | wired (`core/run_controller.gd`, `ui/meta_shell.gd` +1 more) |
| `src/core/run_snapshot.gd` | `RunSnapshot` | Versioned sector-boundary run capture, validation and restore with canonical JSON. | `capture`, `validate`, `restore`, `to_json`, `from_json`, `save`, `load` | `tests/core/test_run_snapshot.gd` | wired (`ui/meta_shell.gd`) |
| `src/core/run_telemetry.gd` | `RunTelemetry` | In-memory per-sector playtest recorder with capped events, summary and stable CSV export. | `record`, `event_count`, `summary`, `to_csv`, `save_csv`, `to_dict`, `from_dict` | `tests/core/test_run_telemetry.gd` | wired (`ui/meta_shell.gd`) |
| `src/core/seed_code.gd` | `SeedCode` | All-static base32 seed code encode/decode with checksum and modifier symbols. | `encode`, `decode` | `tests/core/test_seed_code.gd` | wired (`ui/meta_shell.gd`) |
| `src/core/string_table.gd` | `StringTable` | Locale table with fallback, placeholder/plural formatting, missing-key tracking and JSON persistence. | `add_locale`, `set_locale`, `active_locale`, `has_locale`, `tr_key`, `missing_keys`, `clear_missing_keys`, `coverage`, `load_json`, `save_json`, `plural_category` | `tests/core/test_string_table.gd` | wired (`core/achievement_defs.gd`, `ui/caption_label.gd` +2 more) |
| `src/core/unlock_tracker.gd` | `UnlockTracker` | One-time unlock condition tracker with progress, queries and dictionary state restore. | `register`, `evaluate`, `unlocked_ids`, `is_unlocked`, `progress`, `to_dict`, `from_dict` | `tests/core/test_unlock_tracker.gd` | wired (`run/run_meta.gd`) |

## Enemies

| File | class_name | Purpose | Main API | Test | Status |
| --- | --- | --- | --- | --- | --- |
| `src/enemies/behaviors/charge_behavior.gd` | `ChargeBehavior` | Idle/telegraph/dash/recover charge machine that captures the player position at telegraph end. | `reset`, `step` | `tests/enemies/test_enemy_behaviors_a.gd` | wired (`enemies/behavior_driver.gd`) |
| `src/enemies/behaviors/curve_dive_behavior.gd` | `CurveDiveBehavior` | Quadratic Bezier dive from spawn to the first-seen player position, done after leaving bounds. | `reset`, `step` | `tests/enemies/test_enemy_behaviors_b.gd` | wired (`enemies/behavior_driver.gd`) |
| `src/enemies/behaviors/flock_behavior.gd` | `FlockBehavior` | All-static boids steering (separation, alignment, cohesion, seek, optional bounds) for swarm agents. | `step_all` | `tests/enemies/test_flock_behavior.gd` | wired (`enemies/behavior_driver.gd`) |
| `src/enemies/behaviors/regroup_behavior.gd` | `RegroupBehavior` | Retreat when hurt below a threshold, then return to the birth position without healing. | `reset`, `state`, `step` | `tests/enemies/test_enemy_behaviors_b.gd` | wired (`enemies/behavior_driver.gd`) |
| `src/enemies/behaviors/sniper_orbit_behavior.gd` | `SniperOrbitBehavior` | Orbit the player at a preferred radius and emit periodic fire intents. | `reset`, `step` | `tests/enemies/test_enemy_behaviors_b.gd` | wired (`enemies/behavior_driver.gd`) |
| `src/enemies/behaviors/strafe_behavior.gd` | `StrafeBehavior` | Lane-bounded vertical strafe with a left-facing fire cone and optional seeded direction randomisation. | `reset`, `step` | `tests/enemies/test_enemy_behaviors_a.gd` | wired (`enemies/behavior_driver.gd`) |

## Pickups

| File | class_name | Purpose | Main API | Test | Status |
| --- | --- | --- | --- | --- | --- |
| `src/pickups/loot_roller.gd` | `LootRoller` | Weighted loot selection with pity, rarity weight scaling and a caller-supplied RNG. | `weight_scale`, `roll`, `roll_many` | `tests/pickups/test_loot_roller.gd` | wired (`run/run_meta.gd`) |
| `src/pickups/rarity_roller.gd` | `RarityRoller` | Luck/depth-weighted rarity tiers with a pity streak, deterministic rolling and state round-trip. | `weights_for`, `roll`, `to_dict`, `from_dict`, `tier_name` | `tests/pickups/test_rarity_roller.gd` | wired (`run/run_meta.gd`) |

## Player

| File | class_name | Purpose | Main API | Test | Status |
| --- | --- | --- | --- | --- | --- |
| `src/player/ability_cooldowns.gd` | `AbilityCooldowns` | Charged cooldown tracker with cooldown reduction, charge refill and dictionary restore. | `define`, `try_use`, `tick`, `remaining`, `charges`, `set_cooldown_reduction`, `reset_all`, `to_dict`, `from_dict` | `tests/player/test_ability_cooldowns.gd` | wired (`combat/combat_feel.gd`) |
| `src/player/input_buffer.gd` | `InputBuffer` | Time-parameterised press buffer with expiry, held state and optional hold-to-toggle. | `press`, `release`, `consume`, `is_held`, `set_toggle_mode`, `clear` | `tests/player/test_input_buffer.gd` | wired (`player/human_intent.gd`) |

## Run

| File | class_name | Purpose | Main API | Test | Status |
| --- | --- | --- | --- | --- | --- |
| `src/run/blood_milestones.gd` | `BloodMilestones` | Gore-stat milestone table that reports each newly crossed threshold once per run. | `update`, `unlocked`, `reset` | `tests/run/test_blood_milestones.gd` | wired (`combat/combat_feel.gd`) |
| `src/run/checkpoint_planner.gd` | `CheckpointPlanner` | Level/room checkpoint decisions plus depth-scaled respawn penalties and history round-trip. | `should_checkpoint`, `respawn_penalty`, `record`, `latest`, `to_dict`, `from_dict` | `tests/run/test_checkpoint_planner.gd` | wired (`run/run_meta.gd`) |
| `src/run/endless_director.gd` | `EndlessDirector` | Endless wave/clearing/intermission/boss phase director with monotonic escalation curves and state round-trip. | `tick`, `phase_name`, `to_dict`, `from_dict`, `budget_for_wave`, `speed_mult_for_wave`, `bullet_mult_for_wave`, `is_boss_wave` | `tests/run/test_endless_director.gd` | wired (`run/run_meta.gd`) |
| `src/run/scrap_economy.gd` | `ScrapEconomy` | Shop wallet, sector-scaled prices, rerolls, refunds, capped interest and state round-trip. | `earn`, `price_for`, `reroll_cost`, `new_shop`, `pay_reroll`, `can_buy`, `buy`, `refund`, `interest`, `owns`, `earned_for`, `to_dict`, `from_dict` | `tests/run/test_scrap_economy.gd` | wired (`run/run_meta.gd`) |
| `src/run/sector_graph.gd` | `SectorGraph` | Seeded branching sector map with lanes, non-crossing edges, route enumeration and JSON round-trip. | `generate`, `nodes`, `edges_from`, `paths`, `to_dict`, `from_dict` | `tests/run/test_sector_graph.gd` | wired (`core/run_controller.gd`, `run/run_meta.gd`) |
| `src/run/continue_rules.gd` | `ContinueRules` | Arcade continue offer: countdown, capped lives, score reset, unranked. | `on_game_over`, `accept`, `seconds_left`, `expired`, `disqualifies_leaderboard` | `tests/run/test_continue_rules.gd` | `wired (RunArcade)` |
| `src/run/extend_rules.gd` | `ExtendRules` | Score-threshold extra lives, capped per run and by max lives. | `on_score`, `next_threshold`, `awarded` | `tests/run/test_extend_rules.gd` | `wired (RunArcade)` |
| `src/run/bonus_stage_rules.gd` | `BonusStageRules` | One timed medal rush between sectors after a clean or medal-rich clear. | `eligible`, `start`, `collect`, `finished`, `payout` | `tests/run/test_bonus_stage_rules.gd` | `wired (RunArcade)` |
| `src/run/side_objectives.gd` | `SideObjectives` | Optional per-sector objectives; rewards are claimed once and shown on the results screen. | `draw`, `on_event`, `on_hit_taken`, `claim_rewards` | `tests/run/test_side_objectives.gd` | `wired (RunArcade)` |

## Score

| File | class_name | Purpose | Main API | Test | Status |
| --- | --- | --- | --- | --- | --- |
| `src/core/local_leaderboard.gd` | `LocalLeaderboard` | Per-mode top-N score table with tie-breaking, name sanitising and JSON persistence. | `submit`, `top`, `personal_best`, `save_json`, `load_json`, `sanitise_name` | `tests/core/test_local_leaderboard.gd` | wired (`ui/meta_overlay.gd`, `ui/meta_shell.gd`) |

## UI and meta

| File | class_name | Purpose | Main API | Test | Status |
| --- | --- | --- | --- | --- | --- |
| `src/ui/hint_scheduler.gd` | `HintScheduler` | First-time contextual hint table with priority, cooldown, once-per-profile seen set and state round-trip. | `notify`, `mark_seen`, `seen_ids`, `reset`, `to_dict`, `from_dict` | `tests/ui/test_hint_scheduler.gd` | wired (`ui/meta_shell.gd`) |
| `src/ui/minimap_model.gd` | `MinimapModel` | Pure minimap projection, prioritised/capped markers and fog reveal with dictionary round-trip. | `configure`, `world_to_map`, `set_markers`, `visible_markers`, `reveal`, `is_revealed`, `revealed_ratio`, `to_dict`, `from_dict`, `map_size` | `tests/ui/test_minimap_model.gd` | wired (`ui/meta_minimap.gd`, `ui/meta_shell.gd`) |
| `src/ui/run_stats_model.gd` | `RunStatsModel` | Static run-stats/history view-model formatting helpers and row builders. | `format_time`, `format_score`, `format_percent`, `build_rows`, `history_rows` | `tests/ui/test_run_stats_model.gd` | wired (`ui/end_screen.gd`, `ui/meta_overlay.gd`) |

## Upgrades

| File | class_name | Purpose | Main API | Test | Status |
| --- | --- | --- | --- | --- | --- |
| `src/upgrades/boon_offer.gd` | `BoonOffer` | Post-boss distinct boon offer with rarity floor, escalating rerolls, pick/skip and state round-trip. | `make_offer`, `current_offer`, `reroll`, `reroll_cost`, `pick`, `skip`, `to_dict`, `from_dict` | `tests/upgrades/test_boon_offer.gd` | wired (`run/run_meta.gd`, `ui/run_meta_panel.gd`) |
| `src/upgrades/effects/effect_engine.gd` | `EffectEngine` | Validated conditional-effect engine with triggers, stack modes, ticking, expiry and rule application. | `add_effect`, `notify`, `tick`, `active`, `apply_to_rules`, `clear_warnings` | `tests/upgrades/test_effect_engine.gd` | wired (`core/run_state.gd`) |
| `src/upgrades/relic_inventory.gd` | `RelicInventory` | Slot-limited passive relic inventory with tag-count synergies and state round-trip. | `add`, `swap`, `remove`, `has`, `size`, `is_full`, `items`, `tag_counts`, `active_synergies`, `to_dict`, `from_dict` | `tests/upgrades/test_relic_inventory.gd` | wired (`run/run_meta.gd`) |

## VFX

| File | class_name | Purpose | Main API | Test | Status |
| --- | --- | --- | --- | --- | --- |
| `src/vfx/juice_curves.gd` | `JuiceCurves` | All-static hit-stop, shake amplitude/offset and trauma decay with reduced-motion scaling. | `hitstop_seconds`, `shake_amplitude`, `shake_offset`, `decay_trauma` | `tests/vfx/test_juice_curves.gd` | wired (`combat/combat_feel.gd`, `vfx/camera/camera_rig.gd`) |

## Weapons

| File | class_name | Purpose | Main API | Test | Status |
| --- | --- | --- | --- | --- | --- |
| `src/weapons/modules/charge_shot_model.gd` | `ChargeShotModel` | Charge-and-release shot model with tier thresholds, overcharge penalty and cancel. | `hold`, `release`, `cancel`, `get_charge`, `is_charging`, `is_charged`, `is_overcharged` | `tests/weapons/test_weapon_modules.gd` | wired (`weapons/weapon_system.gd`) |
| `src/weapons/modules/homing_steer.gd` | `HomingSteer` | All-static nearest-target homing steer with a turn-rate limit and fixed speed. | `steer` | `tests/weapons/test_weapon_modules.gd` | wired (`weapons/missile_swarm.gd`) |

## Built but not wired yet

Generated on Dec 14, 2026 by searching for each `class_name` under `src/` (outside its own
file, ignoring comment lines) in `src/`, `data/`, `tools/` and `project.godot`. These modules are
built and unit-tested, but nothing in the game calls them yet. VFX blocks under
`src/vfx/blocks/` are left out because VfxDefs load them by block name.

| File | class_name | Summary |
| --- | --- | --- |
| `src/boss/phase_tracker.gd` | `PhaseTracker` | Boss phase bookkeeping, standalone from the boss scenes. |
| `src/boss/telegraph_planner.gd` | `TelegraphPlanner` | Standalone warning schedule for boss attacks. |
| `src/boss/weak_point_model.gd` | `WeakPointModel` | Boss weak-point bookkeeping, standalone (no Node tree, no scene). |
| `src/combat/bomb_rules.gd` | `BombRules` | BOMB-1: screen-clear bomb rules as pure logic. |
| `src/combat/bullet_cancel_rules.gd` | `BulletCancelRules` | Pure scoring rules for cancelling enemy bullets, Gradius-style. |
| `src/combat/dps_meter.gd` | `DpsMeter` | Standalone damage statistics for the debug overlay and stats screen. |
| `src/combat/parry_window.gd` | `ParryWindow` | Timed bullet parry rules, standalone and time-driven. |
| `src/core/challenge_library.gd` | `ChallengeLibrary` | Weekly challenge roster. |
| `src/core/hold_action.gd` | `HoldAction` | Hold-to-confirm model for destructive actions (quick retry, quit to title). |
| `src/enemies/formation_slots.gd` | `FormationSlots` | Classic shmup formation / convoy positioning, standalone and deterministic. |
| `src/run/event_library.gd` | `EventLibrary` | Data table and pure helpers for random run events. |
| `src/run/ghost_trail.gd` | `GhostTrail` | GHOST-1: a standalone recording of the player's path for a best-run ghost. |
| `src/run/intensity_curve.gd` | `IntensityCurve` | PACING-1: standalone sector pacing planner. |
| `src/run/loadout_presets.gd` | `LoadoutPresets` | LOADOUT-1: named starting-loadout presets, saved in order and capped at MAX_PRESETS (the oldest preset is dropped first). |
| `src/stage/spawn_safety.gd` | `SpawnSafety` | Picks enemy spawn points that are fair to the player: never on top of them, never in the space they are about to fly through, and spread... |
| `src/stage/wave_composer.gd` | `WaveComposer` | Procedural wave generator for endless and challenge modes. |
| `src/ui/boss_bar_model.gd` | `BossBarModel` | Data model for the segmented boss health bar: no drawing, no node tree. |
| `src/ui/number_format.gd` | `NumberFormat` | Standalone number display formatting for the UI: digit grouping, compact K/M/B suffixes, clocks and percentages. |
| `src/upgrades/draft_balancer.gd` | `DraftBalancer` | Weights upgrade draft offers against the last few drafts and the run's build. |
| `src/weapons/heat_gauge.gd` | `HeatGauge` | Weapon overheat model for an optional heat-based weapon type. |
| `src/weapons/lock_on_model.gd` | `LockOnModel` | R-Type / Rez style lock-on charge, standalone and headless-safe. |
