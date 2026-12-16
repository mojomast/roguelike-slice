extends Node

## Weapon runtime -> AudioDirector: immutable semantic build/weapon cue facts.
## Audio owns voice/layer lifetime; this signal never changes gameplay state.
signal weapon_audio_requested(cue: Dictionary)
## Global signal bus. The only autoload in the project. Holds no state.
##
## Systems emit and listen here instead of reaching into each other through
## node paths. Positions are viewport coordinates (1280x720 logical).
## Direction of travel is part of each signal's contract (see headings).

# --- Run lifecycle (core -> all) -------------------------------------------
signal run_started(run_seed: int)
signal run_ended(won: bool, stats: Dictionary)
signal state_changed(state_name: String)
signal sector_started(sector_index: int, total_sectors: int, stage_name: String)
signal sector_cleared(sector_index: int)

# --- World (core/stage -> all) -----------------------------------------------
signal stage_progress(fraction: float)
signal boss_warning(boss_name: String)
signal boss_spawned(boss_name: String)
signal boss_health_changed(fraction: float)
signal boss_phase_changed(phase_index: int)
## The boss outlasted the time limit and warped away (sector still clears).
signal boss_escaped(boss_name: String)
signal boss_defeated(boss_name: String, position: Vector2)
signal enemy_destroyed(enemy_id: StringName, position: Vector2, points: int)
signal enemy_damaged(enemy_id: StringName, position: Vector2)
signal formation_cleared(position: Vector2)
## A level track's camera centre crossed into a segment (LevelTrackDef).
signal track_segment_entered(segment_index: int, segment_id: StringName, display_name: String)
## A segment's enter_event or a set piece's event fired.
signal track_event(event_id: StringName, segment_index: int)
## The boss locked the track's scroll (true) for the rest of the sector.
signal scroll_locked(locked: bool)

# --- Player (player/core -> all) -------------------------------------------
signal player_fired(weapon_id: StringName, position: Vector2)
## The shield absorbed a hit (deaths use player_died).
signal shield_hit(position: Vector2)
signal player_died(position: Vector2, lives_left: int)
signal player_respawned(position: Vector2)
signal lives_changed(lives: int)
## ExtendRules granted this many extra lives for a score threshold (core -> ui).
signal extend_granted(lives: int)
signal grazed(position: Vector2, total: int)
signal bullets_cancelled(position: Vector2, count: int)
## GameWorld -> feedback layer. Overdrive uses fixed 60 Hz simulation ticks.
signal overdrive_changed(energy: int, active_ticks: int, converted: int)
signal overdrive_finished(at: Vector2, converted: int, archetype: StringName)
## Sampled positions for pooled effects; value is the whole award already paid.
signal ballet_cancelled(points: PackedVector2Array, value: int)
signal death_spotlight(at: Vector2, velocity: Vector2, cause: StringName)
signal elite_defeated(at: Vector2)
## CampaignTunnel -> HUD. Normalized perspective, zero on return or abort.
signal tunnel_camera_changed(blend: float, reduced: bool)

# --- Typing mode (typing -> all) -------------------------------------------
## A stage typing segment opened (typing -> ui/audio/vfx).
signal typing_segment_started(segment_id: StringName)
## A typing segment closed; stats has words, letters, mistakes, best_combo, score.
signal typing_segment_ended(segment_id: StringName, stats: Dictionary)
## The typed letter was accepted on a target (typing -> ui/vfx/audio).
signal typing_letter(target_id: int, index: int, ch: String)
## A typed key missed the expected letter (typing -> ui/vfx/audio).
signal typing_mistake(target_id: int, expected: String, got: String)
## A word carrier was finished and destroyed (typing -> ui/vfx/audio).
signal typing_word_completed(target_id: int, word: String, chips: int, at: Vector2)
## A whole typing phrase was finished (typing -> ui/vfx/audio).
signal typing_phrase_completed(phrase_id: int, text: String)
## The typing combo or its tier changed (typing -> ui/vfx/audio).
signal typing_combo_changed(combo: int, tier: int)
## A typing-mode banner should be shown (typing -> ui).
signal typing_banner(text: String)

# --- Power bar and pickups (weapons/pickups -> all) ------------------------
## slots: Array[PowerSlotDef], levels: id -> int, cursor: -1 = none,
## labels: display text per slot (weapon slots show the wired weapon's name).
signal power_bar_changed(slots: Array, levels: Dictionary, cursor: int, labels: PackedStringArray)
signal power_activated(slot_id: StringName, level: int, position: Vector2)
signal pickup_collected(pickup_id: StringName, position: Vector2)

# --- Fusion Core (weapons -> ui/vfx/audio) ----------------------------------
## The core changed. essences: EssenceDef ids, primary gun first;
## absorbed: display names of the guns melted in, oldest first;
## recipe_id: the active FusionRecipeDef, or &"" for none.
signal fusion_changed(essences: PackedStringArray, absorbed: PackedStringArray, recipe_id: StringName)
## A named fusion recipe just ignited at the ship.
signal fusion_ignited(recipe_id: StringName, position: Vector2)
## First-ever ignition of a recipe on this profile (Profile -> ui/audio).
signal fusion_discovered(recipe_id: StringName)
## An essence orb was collected and infused into the core (weapons -> ui/vfx/audio).
signal essence_infused(essence_id: StringName, position: Vector2)
## The woven layer stack changed (weapons -> ui). summary is the compact bar
## line, layer_ids are distinct layers in stack order, combo_id is a
## WeaveComboDef id or empty. Tutorials read LayerLibrary.describe(id).
signal weave_changed(summary: String, layer_ids: PackedStringArray, combo_id: StringName)
## The player asked to exchange the two weapon builds. RunController performs it.
signal weapon_swap_requested
## Active slot, then the compact line for slot A and slot B, then a 0..1 flash.
signal weapon_rack_changed(active: int, slot_a: String, slot_b: String, flash: float)

# --- Meta progression (core <-> ui) ------------------------------------------
## Title-screen run options for the next start_requested: Pew Pressure level
## and whether it is the Daily Run (ui -> core). Retry keeps the last options.
signal run_options_changed(pressure: int, daily: bool)
## A run ended with a personal best for its mode ("normal", "daily",
## "pressure_<n>") (core -> ui/audio).
signal new_best(score: int, mode: String)
## An elite enemy entered the field (core -> vfx/audio).
signal elite_spawned(position: Vector2)

# --- Scoring (core -> ui) ----------------------------------------------------
signal score_changed(score: int, base_points: int, chain_mult: float, chain: int)
## Kill streak from CombatFeel. This is not the score chain: points stay on ScoreKeeper.
signal combo_changed(combo: int, multiplier: float, best: int)
## Dash and bomb charges for the HUD (CombatFeel -> ui).
signal ability_charges_changed(dash_charges: int, bomb_charges: int)
## Gore milestone name. Emitted only while gore_intensity is above zero.
signal blood_milestone_unlocked(milestone_name: String)
## GrazeTracker reserve, 0..1. A 1 means the meter just filled (ui -> banner).
signal graze_meter_changed(meter: float)
## A capsule past the power bar's last slot banked points (power -> core/vfx).
signal overflow_scored(points: int, position: Vector2)

# --- Between-sector prompts (ui -> ui) ---------------------------------------
## A shop or boon prompt opened (true) or closed (false). The HUD hides the
## combo and dash/bomb readouts that share its top-centre band while true.
signal prompt_open_changed(open: bool)

# --- Draft (core <-> ui) -----------------------------------------------------
signal upgrades_offered(options: Array)
signal upgrades_changed(active: Array)

# --- Sector map (core -> ui) -------------------------------------------------
## Emitted after a draft with the selectable RouteNodes for the next sector.
signal route_offered(options: Array)

# --- Presentation requests (any -> vfx/audio) -------------------------------
## Any system may request an effect by VfxDef id; VfxSpawner owns the pools.
signal vfx_requested(vfx_id: StringName, position: Vector2, rotation: float)
signal sound_requested(hook: String, pitch: float)

# --- Camera, time and post (vfx blocks -> camera rig / post stack / world)
signal shake_requested(trauma: float)
signal zoom_punch_requested(amount: float)
## Freezes the simulation for `ticks` fixed steps (GameWorld honours it).
signal hitstop_requested(ticks: int)
## shape: &"ring" or &"line". data: radius, strength, duration, to.
signal distortion_requested(shape: StringName, position: Vector2, data: Dictionary)
signal post_pulse_requested(chroma: float, flash: float, duration: float)
## Cosmetic push for the ambient GPU/CPU particle field (explosions).
signal field_impulse(position: Vector2, strength: float, radius: float)

# --- Skins and levels (skins/levels -> all) -------------------------------------
signal skin_changed(skin_id: String, display_name: String)
## A LevelDef became active: art set, palette, VFX tint and backgrounds
## changed (LevelLibrary.current()). skin_changed follows so sprites re-skin.
signal level_changed(level_id: StringName, display_name: String)

# --- Weapon Lab (ui <-> core) -------------------------------------------------
## The title asked to start an isolated Weapon Lab session (ui -> core).
signal weapon_lab_requested()
## The pause menu asked to reopen the lab's build editor (ui -> core).
signal weapon_lab_edit_requested()
## Core reports whether a Weapon Lab session currently owns the world (core -> ui).
signal weapon_lab_active_changed(active: bool)

# --- Requests (ui -> core) ----------------------------------------------------
## run_seed < 0 means "pick a random seed".
signal start_requested(run_seed: int)
signal upgrade_chosen(upgrade_id: StringName)
signal route_chosen(route_id: StringName)
signal restart_requested
signal skin_cycle_requested(direction: int)
signal pause_toggled(paused: bool)
## Film mode hides debug text (seed, FPS) for clean OBS captures.
signal film_mode_changed(enabled: bool)
