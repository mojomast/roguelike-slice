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
| `src/audio/duck_planner.gd` | `DuckPlanner` | Priority-aware voice admission and smoothed music ducking without touching `AudioServer`. | `request`, `target_music_db`, `step`, `active_count`, `prune` | `tests/audio/test_duck_planner.gd` | `unwired` |

## Boss

| File | class_name | Purpose | Main API | Test | Status |
| --- | --- | --- | --- | --- | --- |
| `src/boss/attack_scheduler.gd` | `AttackScheduler` | Weighted boss attack picker with HP windows, cooldowns, repeat caps, windup/fire phases and enrage scaling. | `setup`, `set_phase`, `tick` | `tests/boss/test_attack_scheduler.gd` | `unwired` |

## Combat and bullets

| File | class_name | Purpose | Main API | Test | Status |
| --- | --- | --- | --- | --- | --- |
| `src/bullets/pattern_generators.gd` | `PatternGenerators` | All-static deterministic generators for spiral, rose, lissajous, gap fan/ring and sine-column patterns. | `spiral`, `rose`, `lissajous`, `fan_with_gap`, `ring_with_gap`, `sine_column` | `tests/bullets/test_pattern_generators.gd` | `unwired` |
| `src/combat/combo_meter.gd` | `ComboMeter` | Kill-streak combo meter with idle timeout, tiered point multipliers and save/restore. | `register_kill`, `tick`, `register_hit_taken`, `multiplier_for`, `best_combo`, `to_dict`, `from_dict` | `tests/combat/test_combo_meter.gd` | `unwired` |
| `src/combat/status_effects.gd` | `StatusEffects` | Burn/slow/shock status model with prorated burn ticks, capped slow stacks and deterministic shock chains. | `apply`, `is_active`, `tick`, `chain_targets`, `shock_power`, `clear`, `to_dict`, `from_dict` | `tests/combat/test_status_effects.gd` | `unwired` |

## Core

| File | class_name | Purpose | Main API | Test | Status |
| --- | --- | --- | --- | --- | --- |
| `src/core/accessibility_options.gd` | `AccessibilityOptions` | Colorblind remap, bullet contrast, speed clamp and persisted accessibility toggles separate from `Settings`. | `remap_color`, `contrast_bullet_color`, `save`, `load` | `tests/core/test_accessibility_options.gd` | `unwired` |
| `src/core/bestiary.gd` | `Bestiary` | Enemy discovery and kill tracking independent of `Profile`, with tolerant save/load. | `seen`, `killed`, `entry`, `entries`, `discovered_count`, `completion`, `newly_seen_since`, `to_dict`, `from_dict`, `save`, `load` | `tests/core/test_bestiary.gd` | `unwired` |
| `src/core/difficulty_director.gd` | `DifficultyDirector` | Dynamic difficulty state from kills, grazes, damage and deaths, exposing spawn, bullet-speed and drop multipliers. | `intensity`, `on_kill`, `on_graze`, `on_damage_taken`, `on_death`, `tick`, `spawn_rate_mult`, `bullet_speed_mult`, `drop_bonus` | `tests/core/test_difficulty_director.gd` | `unwired` |
| `src/core/input_recording.gd` | `InputRecording` | Deterministic replay format with RLE frames, CRC-32 validation and a playback cursor. | `record`, `finish`, `from_bytes`, `frame_at`, `frame_count`, `next_frame`, `has_next`, `reset_playback`, `save_to`, `load_from`, `quantise_aim` | `tests/core/test_input_recording.gd` | `unwired` |
| `src/core/run_snapshot.gd` | `RunSnapshot` | Versioned sector-boundary run capture, validation and restore with canonical JSON. | `capture`, `validate`, `restore`, `to_json`, `from_json`, `save`, `load` | `tests/core/test_run_snapshot.gd` | `unwired` |
| `src/core/run_telemetry.gd` | `RunTelemetry` | In-memory per-sector playtest recorder with capped events, summary and stable CSV export. | `record`, `event_count`, `summary`, `to_csv`, `save_csv`, `to_dict`, `from_dict` | `tests/core/test_run_telemetry.gd` | `unwired` |
| `src/core/seed_code.gd` | `SeedCode` | All-static base32 seed code encode/decode with checksum and modifier symbols. | `encode`, `decode` | `tests/core/test_seed_code.gd` | `unwired` |
| `src/core/string_table.gd` | `StringTable` | Locale table with fallback, placeholder/plural formatting, missing-key tracking and JSON persistence. | `add_locale`, `set_locale`, `active_locale`, `has_locale`, `tr_key`, `missing_keys`, `clear_missing_keys`, `coverage`, `load_json`, `save_json`, `plural_category` | `tests/core/test_string_table.gd` | `unwired` |
| `src/core/unlock_tracker.gd` | `UnlockTracker` | One-time unlock condition tracker with progress, queries and dictionary state restore. | `register`, `evaluate`, `unlocked_ids`, `is_unlocked`, `progress`, `to_dict`, `from_dict` | `tests/core/test_unlock_tracker.gd` | `unwired` |

## Enemies

| File | class_name | Purpose | Main API | Test | Status |
| --- | --- | --- | --- | --- | --- |
| `src/enemies/behaviors/charge_behavior.gd` | `ChargeBehavior` | Idle/telegraph/dash/recover charge machine that captures the player position at telegraph end. | `reset`, `step` | `tests/enemies/test_enemy_behaviors_a.gd` | `unwired` |
| `src/enemies/behaviors/curve_dive_behavior.gd` | `CurveDiveBehavior` | Quadratic Bezier dive from spawn to the first-seen player position, done after leaving bounds. | `reset`, `step` | `tests/enemies/test_enemy_behaviors_b.gd` | `unwired` |
| `src/enemies/behaviors/flock_behavior.gd` | `FlockBehavior` | All-static boids steering (separation, alignment, cohesion, seek, optional bounds) for swarm agents. | `step_all` | `tests/enemies/test_flock_behavior.gd` | `unwired` |
| `src/enemies/behaviors/regroup_behavior.gd` | `RegroupBehavior` | Retreat when hurt below a threshold, then return to the birth position without healing. | `reset`, `state`, `step` | `tests/enemies/test_enemy_behaviors_b.gd` | `unwired` |
| `src/enemies/behaviors/sniper_orbit_behavior.gd` | `SniperOrbitBehavior` | Orbit the player at a preferred radius and emit periodic fire intents. | `reset`, `step` | `tests/enemies/test_enemy_behaviors_b.gd` | `unwired` |
| `src/enemies/behaviors/strafe_behavior.gd` | `StrafeBehavior` | Lane-bounded vertical strafe with a left-facing fire cone and optional seeded direction randomisation. | `reset`, `step` | `tests/enemies/test_enemy_behaviors_a.gd` | `unwired` |

## Pickups

| File | class_name | Purpose | Main API | Test | Status |
| --- | --- | --- | --- | --- | --- |
| `src/pickups/loot_roller.gd` | `LootRoller` | Weighted loot selection with pity, rarity weight scaling and a caller-supplied RNG. | `weight_scale`, `roll`, `roll_many` | `tests/pickups/test_loot_roller.gd` | `unwired` |
| `src/pickups/rarity_roller.gd` | `RarityRoller` | Luck/depth-weighted rarity tiers with a pity streak, deterministic rolling and state round-trip. | `weights_for`, `roll`, `to_dict`, `from_dict`, `tier_name` | `tests/pickups/test_rarity_roller.gd` | `unwired` |

## Player

| File | class_name | Purpose | Main API | Test | Status |
| --- | --- | --- | --- | --- | --- |
| `src/player/ability_cooldowns.gd` | `AbilityCooldowns` | Charged cooldown tracker with cooldown reduction, charge refill and dictionary restore. | `define`, `try_use`, `tick`, `remaining`, `charges`, `set_cooldown_reduction`, `reset_all`, `to_dict`, `from_dict` | `tests/player/test_ability_cooldowns.gd` | `unwired` |
| `src/player/input_buffer.gd` | `InputBuffer` | Time-parameterised press buffer with expiry, held state and optional hold-to-toggle. | `press`, `release`, `consume`, `is_held`, `set_toggle_mode`, `clear` | `tests/player/test_input_buffer.gd` | `unwired` |

## Run

| File | class_name | Purpose | Main API | Test | Status |
| --- | --- | --- | --- | --- | --- |
| `src/run/blood_milestones.gd` | `BloodMilestones` | Gore-stat milestone table that reports each newly crossed threshold once per run. | `update`, `unlocked`, `reset` | `tests/run/test_blood_milestones.gd` | `unwired` |
| `src/run/checkpoint_planner.gd` | `CheckpointPlanner` | Level/room checkpoint decisions plus depth-scaled respawn penalties and history round-trip. | `should_checkpoint`, `respawn_penalty`, `record`, `latest`, `to_dict`, `from_dict` | `tests/run/test_checkpoint_planner.gd` | `unwired` |
| `src/run/endless_director.gd` | `EndlessDirector` | Endless wave/clearing/intermission/boss phase director with monotonic escalation curves and state round-trip. | `tick`, `phase_name`, `to_dict`, `from_dict`, `budget_for_wave`, `speed_mult_for_wave`, `bullet_mult_for_wave`, `is_boss_wave` | `tests/run/test_endless_director.gd` | `unwired` |
| `src/run/scrap_economy.gd` | `ScrapEconomy` | Shop wallet, sector-scaled prices, rerolls, refunds, capped interest and state round-trip. | `earn`, `price_for`, `reroll_cost`, `new_shop`, `pay_reroll`, `can_buy`, `buy`, `refund`, `interest`, `owns`, `earned_for`, `to_dict`, `from_dict` | `tests/run/test_scrap_economy.gd` | `unwired` |
| `src/run/sector_graph.gd` | `SectorGraph` | Seeded branching sector map with lanes, non-crossing edges, route enumeration and JSON round-trip. | `generate`, `nodes`, `edges_from`, `paths`, `to_dict`, `from_dict` | `tests/run/test_sector_graph.gd` | `unwired` |

## Score

| File | class_name | Purpose | Main API | Test | Status |
| --- | --- | --- | --- | --- | --- |
| `src/core/local_leaderboard.gd` | `LocalLeaderboard` | Per-mode top-N score table with tie-breaking, name sanitising and JSON persistence. | `submit`, `top`, `personal_best`, `save_json`, `load_json`, `sanitise_name` | `tests/core/test_local_leaderboard.gd` | `unwired` |

## UI and meta

| File | class_name | Purpose | Main API | Test | Status |
| --- | --- | --- | --- | --- | --- |
| `src/ui/hint_scheduler.gd` | `HintScheduler` | First-time contextual hint table with priority, cooldown, once-per-profile seen set and state round-trip. | `notify`, `mark_seen`, `seen_ids`, `reset`, `to_dict`, `from_dict` | `tests/ui/test_hint_scheduler.gd` | `unwired` |
| `src/ui/minimap_model.gd` | `MinimapModel` | Pure minimap projection, prioritised/capped markers and fog reveal with dictionary round-trip. | `configure`, `world_to_map`, `set_markers`, `visible_markers`, `reveal`, `is_revealed`, `revealed_ratio`, `to_dict`, `from_dict`, `map_size` | `tests/ui/test_minimap_model.gd` | `unwired` |
| `src/ui/run_stats_model.gd` | `RunStatsModel` | Static run-stats/history view-model formatting helpers and row builders. | `format_time`, `format_score`, `format_percent`, `build_rows`, `history_rows` | `tests/ui/test_run_stats_model.gd` | `unwired` |

## Upgrades

| File | class_name | Purpose | Main API | Test | Status |
| --- | --- | --- | --- | --- | --- |
| `src/upgrades/boon_offer.gd` | `BoonOffer` | Post-boss distinct boon offer with rarity floor, escalating rerolls, pick/skip and state round-trip. | `make_offer`, `current_offer`, `reroll`, `reroll_cost`, `pick`, `skip`, `to_dict`, `from_dict` | `tests/upgrades/test_boon_offer.gd` | `unwired` |
| `src/upgrades/effects/effect_engine.gd` | `EffectEngine` | Validated conditional-effect engine with triggers, stack modes, ticking, expiry and rule application. | `add_effect`, `notify`, `tick`, `active`, `apply_to_rules`, `clear_warnings` | `tests/upgrades/test_effect_engine.gd` | `unwired` |
| `src/upgrades/relic_inventory.gd` | `RelicInventory` | Slot-limited passive relic inventory with tag-count synergies and state round-trip. | `add`, `swap`, `remove`, `has`, `size`, `is_full`, `items`, `tag_counts`, `active_synergies`, `to_dict`, `from_dict` | `tests/upgrades/test_relic_inventory.gd` | `unwired` |

## VFX

| File | class_name | Purpose | Main API | Test | Status |
| --- | --- | --- | --- | --- | --- |
| `src/vfx/juice_curves.gd` | `JuiceCurves` | All-static hit-stop, shake amplitude/offset and trauma decay with reduced-motion scaling. | `hitstop_seconds`, `shake_amplitude`, `shake_offset`, `decay_trauma` | `tests/vfx/test_juice_curves.gd` | `unwired` |

## Weapons

| File | class_name | Purpose | Main API | Test | Status |
| --- | --- | --- | --- | --- | --- |
| `src/weapons/modules/charge_shot_model.gd` | `ChargeShotModel` | Charge-and-release shot model with tier thresholds, overcharge penalty and cancel. | `hold`, `release`, `cancel`, `get_charge`, `is_charging`, `is_charged`, `is_overcharged` | `tests/weapons/test_weapon_modules.gd` | `unwired` |
| `src/weapons/modules/homing_steer.gd` | `HomingSteer` | All-static nearest-target homing steer with a turn-rate limit and fixed speed. | `steer` | `tests/weapons/test_weapon_modules.gd` | `unwired` |
