extends GutTest
## TYP-16 contract: Type Pew is a third run mode whose waves and boss phases
## are typing encounters, whose drafts come only from the typing cards, and
## whose presence leaves normal and daily seeds untouched.

const LAYOUT: PowerBarDef = preload("res://data/power_bar/classic.tres")
const LEVEL_1: LevelDef = preload("res://data/levels/level_1.tres")
const MAIN_SCENE := preload("res://src/core/main.tscn")
const TEMP_PROFILE := "user://test_type_pew_profile.cfg"
const MAX_TYPE_RUN_TICKS := 60 * 360

class QuietIntent:
	extends RefCounted

	func read(_world: WorldContext, _can_activate: bool) -> PlayerIntent:
		return PlayerIntent.new()


var _settings: Settings
var _old_difficulty: int
var _old_segments: bool
var _old_speed: float


func before_each() -> void:
	_settings = Settings.instance()
	_old_difficulty = _settings.typing_difficulty
	_old_segments = _settings.typing_segments_enabled
	_old_speed = _settings.typing_speed_scale
	_settings.typing_difficulty = 2
	_settings.typing_segments_enabled = true
	_settings.typing_speed_scale = 1.0
	_wipe_profile()


func after_each() -> void:
	_settings.typing_difficulty = _old_difficulty
	_settings.typing_segments_enabled = _old_segments
	_settings.typing_speed_scale = _old_speed
	_wipe_profile()


func _wipe_profile() -> void:
	if FileAccess.file_exists(TEMP_PROFILE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP_PROFILE))


func _make_world(stage: StageDef, seed := 7, typing := false, intent: Variant = null,
		track: LevelTrackDef = null) -> GameWorld:
	var world := add_child_autofree(GameWorld.new()) as GameWorld
	world.set_physics_process(false)
	var rules := RuleSet.new()
	var source: Variant = intent if intent != null else QuietIntent.new()
	world.setup_run(LAYOUT, rules, 3, source, typing)
	world.begin_sector(stage, rules, SeededRng.new(seed), 0, track)
	return world


func _steps(world: GameWorld, count: int) -> void:
	for i in count:
		world.step(GameWorld.DT)


func _step_until(world: GameWorld, predicate: Callable, max_ticks: int) -> bool:
	for i in max_ticks:
		if bool(predicate.call()):
			return true
		world.step(GameWorld.DT)
	return bool(predicate.call())


func _wait_for_carrier(world: GameWorld, max_ticks := 420) -> bool:
	return _step_until(world, func() -> bool: return not world.typing.carriers.is_empty(), max_ticks)


func _finish_target(world: GameWorld, target_id: int) -> void:
	var engine := world.typing.engine()
	var remaining := engine.remaining(target_id)
	for i in remaining.length():
		engine.feed(remaining.substr(i, 1))


func _offer_ids_for(options: RunOptions) -> Array[StringName]:
	var main := add_child_autofree(MAIN_SCENE.instantiate()) as Node
	var rc := main.get_node("RunController") as RunController
	rc.options = options
	rc.start_run(7)
	rc._on_sector_finished(true)
	var ids: Array[StringName] = []
	for def in rc._offer:
		ids.append(def.id)
	return ids


func _normal_snapshot(seed: int) -> Dictionary:
	var world := _make_world(LEVEL_1.stage, seed, false, Autopilot.new())
	_steps(world, 600)
	return {
		"score": world.score.score,
		"kills": int(world.stats.kills),
		"deaths": int(world.stats.deaths),
		"enemies": world.ctx.enemies.size(),
		"shots": world.bullets.spawned_total,
		"director_time": world.director.time,
		"player_x": world.player.position.x,
		"player_y": world.player.position.y,
		"typing_active": world.typing.is_active(),
	}


func test_run_options_typing_mode_and_label() -> void:
	var opts := RunOptions.new(0, false, true)
	assert_eq(opts.mode(), RunOptions.MODE_TYPING)
	assert_eq(opts.label(), "Type Pew")
	assert_eq(RunOptions.mode_for(0, false, true), "typing")
	assert_eq(RunOptions.mode_label(0, false, "", true), "Type Pew")
	assert_eq(RunOptions.new().mode(), "normal", "the default constructor is unchanged")
	assert_eq(RunOptions.new(3, false).mode(), "pressure_3", "existing pressure construction is unchanged")
	assert_eq(RunOptions.new(0, true).mode(), "daily", "existing daily construction is unchanged")


func test_typing_mode_excludes_daily_and_pressure() -> void:
	var opts := RunOptions.new(5, true, true)
	assert_eq(opts.mode(), "typing", "typing wins when both flags are present")
	assert_eq(opts.effective_pressure(), 0, "typing plays at pressure zero")
	assert_false(opts.daily, "the mutually exclusive daily flag is cleared")
	assert_false(opts.is_daily(), "typing is not a daily run")
	assert_eq(RunOptions.mode_for(5, true, true), "typing")
	var cli := CliArgs.parse(PackedStringArray(["--typepew", "--daily", "--pressure=8"]))
	assert_true(bool(cli.typepew))
	var cli_opts := RunOptions.new(int(cli.pressure), bool(cli.daily), bool(cli.typepew))
	assert_eq(cli_opts.mode(), "typing")
	assert_eq(cli_opts.effective_pressure(), 0)


func test_typing_best_score_is_keyed_by_typing_difficulty() -> void:
	assert_eq(Profile.typing_mode_key(3), "typing_hard")
	assert_eq(Profile.typing_mode_key(2), "typing_medium")
	var p := Profile.load_from(TEMP_PROFILE)
	assert_true(p.record_run(Profile.typing_mode_key(3), 700, true, 0))
	assert_eq(p.highest_pressure_cleared, -1, "a Type Pew win does not climb the pressure ladder")
	assert_true(p.record_run(Profile.typing_mode_key(2), 500, true, 0))
	assert_true(p.record_run("normal", 100, true, 0))
	assert_eq(p.save(), OK)
	var loaded := Profile.load_from(TEMP_PROFILE)
	assert_eq(loaded.best("typing_hard"), 700)
	assert_eq(loaded.best("typing_medium"), 500)
	assert_eq(loaded.best("normal"), 100)
	assert_eq(loaded.highest_pressure_cleared, 0, "only the normal win unlocks pressure")


func test_typing_run_draft_offers_only_typing_cards() -> void:
	var ids := _offer_ids_for(RunOptions.new(0, false, true))
	assert_eq(ids.size(), RunState.DRAFT_SIZE)
	for id in ids:
		assert_true(String(id).begins_with("typing_"), "%s is a typing card" % id)


func test_normal_and_daily_drafts_never_offer_typing_cards() -> void:
	for options in [RunOptions.new(), RunOptions.new(0, true)]:
		var ids := _offer_ids_for(options)
		assert_eq(ids.size(), RunState.DRAFT_SIZE)
		for id in ids:
			assert_false(String(id).begins_with("typing_"), "%s is not a typing card" % id)


func test_wave_enemies_become_word_carriers_in_a_typing_run() -> void:
	var world := _make_world(LEVEL_1.stage, 7, true)
	assert_true(_wait_for_carrier(world), "an authored wave spawn becomes a carrier")
	assert_eq(world.ctx.enemies.size(), 0, "the wave did not spawn a normal piloting enemy")
	assert_false(world.typing.carriers.is_empty())
	var carrier := world.typing.carriers[0] as TypingCarrier
	assert_not_null(carrier.enemy, "the carrier keeps the WaveDef enemy roster entry")
	assert_false(carrier.word.is_empty(), "the carrier has a word")
	assert_eq(world.typing.segment_id(), TypingDirector.TYPE_RUN_SEGMENT_ID)


func test_typing_kill_awards_score_and_counts_as_a_kill() -> void:
	var world := _make_world(LEVEL_1.stage, 7, true)
	assert_true(_wait_for_carrier(world), "a carrier is live")
	if world.typing.carriers.is_empty():
		return
	var carrier := world.typing.carriers[0] as TypingCarrier
	var score_before := world.score.score
	var kills_before := int(world.stats.kills)
	_finish_target(world, carrier.target_id)
	assert_eq(int(world.stats.kills), kills_before + 1, "the typed word counts as a kill")
	assert_gt(world.score.score, score_before, "the kill and word cash-out award score")


func test_boss_phases_are_typing_phases_even_when_segments_setting_is_off() -> void:
	_settings.typing_segments_enabled = false
	var world := _make_world(LEVEL_1.stage, 7, true)
	_steps(world, 150)
	world._spawn_mid_boss(LEVEL_1.stage.mid_boss)
	assert_true(_step_until(world, func() -> bool: return world.typing._boss_runtime_active(), 240),
		"the mid-boss enters a generated typing phase with the setting off")
	assert_true(world.typing._boss_runtime_active())
	var brain := world.mid_boss.get_component(BossBrain) as BossBrain
	assert_not_null(brain)
	assert_true(brain.typing_hold, "the boss is held by typing even though segments are disabled")


func test_typing_run_autopilot_clears_level_1_seed_7() -> void:
	var world := _make_world(LEVEL_1.stage, 7, true, Autopilot.new(), LEVEL_1.track)
	var outcome: Array = [null]
	world.sector_finished.connect(func(won: bool) -> void: outcome[0] = won)
	for i in MAX_TYPE_RUN_TICKS:
		world.step(GameWorld.DT)
		if outcome[0] != null:
			break
	var boss_hp := -1.0
	if world.boss != null and is_instance_valid(world.boss) and world.boss.health() != null:
		boss_hp = world.boss.health().hp
	var diagnostic := "outcome=%s ticks=%d lives=%d score=%d segment=%s boss_hp=%.2f" % [
		str(outcome[0]), world.tick_count, world.lives, world.score.score,
		String(world.typing.segment_id()), boss_hp]
	assert_eq(outcome[0], true, diagnostic)
	assert_gt(int(world.stats.kills), 10, "the typing autopilot kills wave enemies")


func test_non_typing_runs_are_unchanged_by_the_mode() -> void:
	_settings.typing_segments_enabled = false
	var before := _normal_snapshot(7)
	var typing_world := _make_world(LEVEL_1.stage, 7, true, Autopilot.new())
	_steps(typing_world, 300)
	var after := _normal_snapshot(7)
	assert_false(bool(before.typing_active), "the baseline never enters typing")
	assert_false(bool(after.typing_active), "the comparison run never enters typing")
	assert_eq_deep(after, before)
