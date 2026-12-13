extends GutTest
## TYP-7 contract: TIME typing segments pause the stage, neutralise the ship,
## turn typed words into kills and hand control back when they end.

const LAYOUT: PowerBarDef = preload("res://data/power_bar/classic.tres")
const COMMON_BANK: WordBankDef = preload("res://data/typing/words/common.tres")
const DART: EnemyDef = preload("res://data/enemies/dart.tres")
const TMP_PATH := "user://test_typing_director_settings.cfg"
const CENTRE := Vector2(640, 360)


class QuietIntent:
	extends RefCounted

	func read(_world: WorldContext, _can_activate: bool) -> PlayerIntent:
		return PlayerIntent.new()


class ForceIntent:
	extends RefCounted

	func read(_world: WorldContext, _can_activate: bool) -> PlayerIntent:
		return PlayerIntent.make(Vector2.RIGHT, true, true)


var _settings: Settings
var _old_path: String
var _old_difficulty: int
var _old_segments: bool
var _old_speed: float


func before_each() -> void:
	_settings = Settings.instance()
	_old_path = _settings.path
	_old_difficulty = _settings.typing_difficulty
	_old_segments = _settings.typing_segments_enabled
	_old_speed = _settings.typing_speed_scale
	_settings.path = TMP_PATH
	if FileAccess.file_exists(TMP_PATH):
		DirAccess.remove_absolute(TMP_PATH)
	_settings.typing_difficulty = 2
	_settings.typing_segments_enabled = true
	_settings.typing_speed_scale = 1.0


func after_each() -> void:
	_settings.typing_difficulty = _old_difficulty
	_settings.typing_segments_enabled = _old_segments
	_settings.typing_speed_scale = _old_speed
	_settings.path = _old_path
	if FileAccess.file_exists(TMP_PATH):
		DirAccess.remove_absolute(TMP_PATH)


func _segment(duration := 6.0, glyph_rate := 1.0) -> TypingSegmentDef:
	var segment := TypingSegmentDef.new()
	segment.id = &"director_test"
	segment.trigger = TypingSegmentDef.Trigger.TIME
	segment.at_time = 2.0
	segment.duration = duration
	segment.word_bank = COMMON_BANK
	segment.roster = [DART] as Array[EnemyDef]
	segment.max_live_words = 1
	segment.glyph_shot_rate = glyph_rate
	return segment


func _stage(with_segment := true, with_wave := false, glyph_rate := 1.0) -> StageDef:
	var stage := StageDef.new()
	stage.id = &"typing_director_test"
	stage.display_name = "Typing Director Test"
	stage.duration = 30.0
	stage.scroll_speed = 0.0
	if with_wave:
		var wave := WaveDef.new()
		wave.time = 2.4
		wave.enemy = DART
		wave.count = 1
		wave.interval = 0.1
		wave.mirrorable = false
		stage.waves = [wave] as Array[WaveDef]
	if with_segment:
		stage.typing_segments = [_segment(6.0, glyph_rate)] as Array[TypingSegmentDef]
	return stage


func _make_world(stage: StageDef, intent: Variant = null, seed := 1234) -> GameWorld:
	var world := add_child_autofree(GameWorld.new()) as GameWorld
	world.set_physics_process(false)
	var rules := RuleSet.new()
	var source: Variant = intent if intent != null else QuietIntent.new()
	world.setup_run(LAYOUT, rules, 3, source)
	world.begin_sector(stage, rules, SeededRng.new(seed), 0)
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


func _current_target(world: GameWorld) -> int:
	var engine := world.typing.engine()
	if engine == null or engine.targets().is_empty():
		return 0
	return int(engine.targets()[0])


func _current_word(world: GameWorld) -> String:
	var engine := world.typing.engine()
	var id := _current_target(world)
	return engine.text(id) if engine != null and id != 0 else ""


func _type_word(world: GameWorld, word: String) -> void:
	var engine := world.typing.engine()
	for i in word.length():
		engine.feed(word.substr(i, 1))


func _type_anything(world: GameWorld, letters: int) -> void:
	var engine := world.typing.engine()
	for i in letters:
		engine.feed("x")


func _key(code: Key, unicode := 0) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.unicode = unicode
	event.pressed = true
	return event


func _wrong_for(expected: String) -> String:
	return "y" if expected == "x" else "x"


func test_no_segments_means_no_change() -> void:
	var world := _make_world(_stage(false, true))
	_steps(world, 180)
	assert_false(world.typing.is_active(), "a segment-less stage never activates typing")
	assert_null(world.typing.engine(), "no typing engine is created")
	assert_almost_eq(world.director.time, 3.0, 0.03, "the wave director keeps its normal clock")
	assert_gt(world.ctx.enemies.size(), 0, "waves still spawn normally")


func test_time_segment_starts_at_its_time_and_pauses_waves() -> void:
	var started: Array[StringName] = []
	var on_started := func(id: StringName) -> void: started.append(id)
	EventBus.typing_segment_started.connect(on_started)
	var world := _make_world(_stage(true, true))
	_steps(world, 130)
	assert_true(world.typing.is_active(), "the TIME segment starts at at_time")
	assert_eq(started, [&"director_test"] as Array[StringName], "the start signal carries the segment id")
	assert_true(world.typing.input.active, "typing input activates with the segment")
	var frozen := world.director.time
	_steps(world, 60)
	assert_eq(world.director.time, frozen, "the wave director clock is frozen while typing owns ticks")
	assert_eq(world.ctx.enemies.size(), 0, "waves due during the segment do not spawn")
	EventBus.typing_segment_started.disconnect(on_started)


func test_ship_is_neutralised_and_hotkeys_suppressed_while_typing() -> void:
	var world := _make_world(_stage(), ForceIntent.new())
	assert_true(_wait_for_carrier(world), "the first carrier arrives")
	var at := world.player.position
	var spawned := world.bullets.spawned_total
	_steps(world, 60)
	assert_eq(world.player.position, at, "the docked ship does not move")
	assert_eq(world.bullets.spawned_total, spawned, "the neutral intent cannot fire")
	assert_true(world.typing.input.handle_event(_key(KEY_R, 114)), "letter hotkeys are captured")
	assert_true(world.typing.input.handle_event(_key(KEY_P, 112)), "pause's letter key is captured")
	assert_false(world.typing.input.handle_event(_key(KEY_ESCAPE, 27)), "Escape still falls through to pause")
	assert_eq(world.typing.input.drain(), PackedStringArray(["r", "p"]))


func test_typed_word_destroys_carrier_and_scores() -> void:
	var world := _make_world(_stage())
	assert_true(_wait_for_carrier(world), "the first carrier arrives")
	var target := _current_target(world)
	var word := _current_word(world)
	var destroyed: Array = []
	var completed: Array = []
	var on_destroyed := func(id: StringName, at: Vector2, points: int) -> void: destroyed.append([id, at, points])
	var on_completed := func(id: int, text: String, chips: int, at: Vector2) -> void: completed.append([id, text, chips, at])
	EventBus.enemy_destroyed.connect(on_destroyed)
	EventBus.typing_word_completed.connect(on_completed)
	_type_word(world, word)
	assert_eq(world.typing.carriers.size(), 0, "the completed carrier is removed")
	assert_eq(int(world.stats.kills), 1, "the word kill uses the world's kill tally")
	assert_gt(world.score.score, 0, "the word kill scores")
	assert_eq(destroyed.size(), 1, "a normal enemy_destroyed fact is emitted")
	assert_eq(completed.size(), 1, "the typing completion fact is emitted")
	if not completed.is_empty():
		assert_eq(completed[0][0], target, "the completion carries the engine target id")
		assert_eq(completed[0][1], word, "the completion carries the typed word")
	EventBus.enemy_destroyed.disconnect(on_destroyed)
	EventBus.typing_word_completed.disconnect(on_completed)


func test_super_easy_any_key_completes_words() -> void:
	_settings.typing_difficulty = 0
	var world := _make_world(_stage())
	assert_true(_wait_for_carrier(world), "the first carrier arrives")
	var word := _current_word(world)
	_type_anything(world, word.length())
	var stats: Dictionary = world.typing.stats()
	assert_eq(int(stats.words), 1, "any-key typing completes the whole word")
	assert_eq(int(stats.letters), word.length(), "every key counts as a letter")
	assert_eq(int(stats.mistakes), 0, "no wrong-key mistakes exist on super easy")


func test_hard_mistake_resets_combo_and_word() -> void:
	_settings.typing_difficulty = 3
	var world := _make_world(_stage())
	assert_true(_wait_for_carrier(world), "the first carrier arrives")
	_type_word(world, _current_word(world))
	assert_eq(world.typing.engine().combo, 1, "the first word builds combo")
	assert_true(_step_until(world, func() -> bool: return not world.typing.carriers.is_empty(), 120),
		"the next carrier spawns")
	var target := _current_target(world)
	var word := _current_word(world)
	world.typing.engine().feed(word.substr(0, 1))
	assert_eq(world.typing.engine().progress(target), 1, "the correct first letter lands")
	var expected := world.typing.engine().remaining(target).substr(0, 1)
	world.typing.engine().feed(_wrong_for(expected))
	assert_eq(world.typing.engine().combo, 0, "hard resets combo on a mistake")
	assert_eq(world.typing.engine().progress(target), 0, "hard resets the partially typed word")
	assert_eq(world.typing.engine().locked(), 0, "hard releases the target lock")
	assert_eq(int(world.typing.stats().mistakes), 1, "the mistake is counted")


func test_segment_ends_at_duration_and_resumes_waves() -> void:
	var ended: Array = []
	var on_ended := func(id: StringName, stats: Dictionary) -> void: ended.append([id, stats])
	EventBus.typing_segment_ended.connect(on_ended)
	var world := _make_world(_stage(true, true))
	assert_true(_wait_for_carrier(world), "the first carrier arrives")
	assert_true(_step_until(world, func() -> bool: return not world.typing.is_active(), 480),
		"the segment ends when its duration elapses")
	assert_false(world.typing.input.active, "typing input is released")
	assert_true(world.player.position.distance_to(PlayerController.SPAWN_POINT) < 1.0,
		"the ship returns to its pre-segment position")
	assert_eq(ended.size(), 1, "the end signal fires once")
	if not ended.is_empty():
		var stats: Dictionary = ended[0][1]
		for key in ["words", "letters", "mistakes", "best_combo", "score"]:
			assert_true(stats.has(key), "end stats contain %s" % key)
	var resumed := world.director.time
	_steps(world, 30)
	assert_gt(world.director.time, resumed, "the wave director resumes after the segment")
	assert_true(_step_until(world, func() -> bool: return not world.ctx.enemies.is_empty(), 120),
		"the paused wave spawns after the segment")
	EventBus.typing_segment_ended.disconnect(on_ended)


func test_autopilot_source_types_and_clears_words() -> void:
	_settings.typing_speed_scale = 1.5
	var world := _make_world(_stage(), Autopilot.new())
	assert_true(_wait_for_carrier(world), "the first carrier arrives")
	assert_true(_step_until(world, func() -> bool: return int(world.typing.stats().words) > 0, 420),
		"the typing autopilot clears a word before the segment ends")
	assert_gt(int(world.typing.stats().letters), 0, "the autopilot supplied letters")


func test_shield_refills_on_tier_two() -> void:
	_settings.typing_difficulty = 0
	var world := _make_world(_stage(true, false, 20.0))
	assert_true(_wait_for_carrier(world), "the first carrier arrives")
	var completed := 0
	var guard := 0
	while completed < 10 and guard < 600:
		if world.typing.carriers.is_empty():
			world.step(GameWorld.DT)
			guard += 1
			continue
		_type_anything(world, _current_word(world).length())
		completed += 1
		guard += 1
	assert_eq(completed, 10, "ten words are completed")
	assert_eq(world.typing.engine().tier(), 2, "combo ten reaches tier two")
	assert_eq(world.controller.shield_hp, 1, "tier two grants one shield hit")
	assert_true(world.controller.shield.visible, "the granted shield is visible")
	assert_true(world.typing.recorded_abilities.has(&"mend"), "the ability reward is only recorded")


func test_carrier_reaching_ship_hits_it() -> void:
	_settings.typing_difficulty = 3
	_settings.typing_speed_scale = 1.5
	var world := _make_world(_stage())
	assert_true(_wait_for_carrier(world), "the first carrier arrives")
	var target := _current_target(world)
	world.controller.shield_hp = 1
	world.controller.shield.visible = true
	var hits: Array[Vector2] = []
	var on_shield := func(at: Vector2) -> void: hits.append(at)
	EventBus.shield_hit.connect(on_shield)
	assert_true(_step_until(world,
		func() -> bool: return not world.typing.engine().targets().has(target), 420),
		"the carrier reaches the ship and its target is removed")
	assert_eq(world.controller.shield_hp, 0, "the carrier spends one shield hit")
	assert_eq(world.lives, 3, "the shield prevents a death")
	assert_eq(int(world.stats.deaths), 0, "no death is recorded through the shield path")
	assert_eq(hits.size(), 1, "the normal shield-hit fact is emitted")
	EventBus.shield_hit.disconnect(on_shield)


func test_settings_toggle_disables_segments() -> void:
	_settings.typing_segments_enabled = false
	var started: Array[StringName] = []
	var on_started := func(id: StringName) -> void: started.append(id)
	EventBus.typing_segment_started.connect(on_started)
	var world := _make_world(_stage())
	_steps(world, 300)
	assert_false(world.typing.is_active(), "disabled segments never start")
	assert_null(world.typing.engine(), "no engine is created for a skipped segment")
	assert_true(started.is_empty(), "the start signal never fires")
	assert_almost_eq(world.director.time, 5.0, 0.03, "the wave director keeps running")
	EventBus.typing_segment_started.disconnect(on_started)
