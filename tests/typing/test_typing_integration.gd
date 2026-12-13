extends GutTest
## TYP-INT contract: the typing segment integrates its UI, lock-on view,
## approach styles, glyph shots, rewards and chip cash-out into GameWorld.

const LAYOUT: PowerBarDef = preload("res://data/power_bar/classic.tres")
const COMMON_BANK: WordBankDef = preload("res://data/typing/words/common.tres")
const DART: EnemyDef = preload("res://data/enemies/dart.tres")
const TMP_PATH := "user://test_typing_integration_settings.cfg"

class QuietIntent:
	extends RefCounted

	func read(_world: WorldContext, _can_activate: bool) -> PlayerIntent:
		return PlayerIntent.new()


var _settings: Settings
var _old_path: String
var _old_difficulty: int
var _old_segments: bool
var _old_speed: float
var _old_text_scale: float
var _old_reduced_motion: bool


func before_each() -> void:
	_settings = Settings.instance()
	_old_path = _settings.path
	_old_difficulty = _settings.typing_difficulty
	_old_segments = _settings.typing_segments_enabled
	_old_speed = _settings.typing_speed_scale
	_old_text_scale = _settings.typing_text_scale
	_old_reduced_motion = _settings.reduced_motion_enabled
	_settings.path = TMP_PATH
	if FileAccess.file_exists(TMP_PATH):
		DirAccess.remove_absolute(TMP_PATH)
	_settings.typing_difficulty = 2
	_settings.typing_segments_enabled = true
	_settings.typing_speed_scale = 1.0
	_settings.typing_text_scale = 1.0
	_settings.reduced_motion_enabled = false


func after_each() -> void:
	_settings.typing_difficulty = _old_difficulty
	_settings.typing_segments_enabled = _old_segments
	_settings.typing_speed_scale = _old_speed
	_settings.typing_text_scale = _old_text_scale
	_settings.reduced_motion_enabled = _old_reduced_motion
	_settings.path = _old_path
	if FileAccess.file_exists(TMP_PATH):
		DirAccess.remove_absolute(TMP_PATH)


func _segment(
		duration := 8.0,
		glyph_rate := 1.0,
		approach: TypingSegmentDef.Approach = TypingSegmentDef.Approach.LANES,
		bank: WordBankDef = null,
		enemy: EnemyDef = null) -> TypingSegmentDef:
	var segment := TypingSegmentDef.new()
	segment.id = &"integration_test"
	segment.trigger = TypingSegmentDef.Trigger.TIME
	segment.at_time = 0.1
	segment.duration = duration
	segment.approach = approach
	segment.word_bank = bank if bank != null else COMMON_BANK
	segment.roster = [enemy if enemy != null else DART] as Array[EnemyDef]
	segment.max_live_words = 1
	segment.glyph_shot_rate = glyph_rate
	return segment


func _stage(with_segment := true, with_wave := false, segment: TypingSegmentDef = null) -> StageDef:
	var stage := StageDef.new()
	stage.id = &"typing_integration_test"
	stage.display_name = "Typing Integration Test"
	stage.duration = 30.0
	stage.scroll_speed = 0.0
	if with_wave:
		var wave := WaveDef.new()
		wave.time = 0.4
		wave.enemy = DART
		wave.count = 1
		wave.interval = 0.1
		wave.mirrorable = false
		stage.waves = [wave] as Array[WaveDef]
	if with_segment:
		stage.typing_segments = [segment if segment != null else _segment()] as Array[TypingSegmentDef]
	return stage


func _make_world(stage: StageDef, seed := 1234) -> GameWorld:
	var world := add_child_autofree(GameWorld.new()) as GameWorld
	world.set_physics_process(false)
	var rules := RuleSet.new()
	world.setup_run(LAYOUT, rules, 3, QuietIntent.new())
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


func _type_text(world: GameWorld, text: String) -> void:
	var engine := world.typing.engine()
	for i in text.length():
		engine.feed(text.substr(i, 1))


func _type_word(world: GameWorld, word: String) -> void:
	_type_text(world, word)


func _type_anything(world: GameWorld, letters: int) -> void:
	var engine := world.typing.engine()
	for i in letters:
		engine.feed("x")


func _type_letter_through_input(world: GameWorld, letter: String) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_A
	event.physical_keycode = KEY_A
	event.unicode = letter.unicode_at(0)
	event.pressed = true
	world.typing.input.handle_event(event)
	world.step(GameWorld.DT)


func _deflectable_shot(world: GameWorld) -> Dictionary:
	var ship := world.player.global_position
	for item in world.typing.glyph_shots.shots():
		var shot: Dictionary = item
		if bool(shot["reflected"]):
			continue
		var pos: Vector2 = shot["pos"]
		if pos.distance_to(ship) <= GlyphShotField.DEFLECT_RADIUS - 10.0:
			return shot
	return {}


func _has_reflected_letter(world: GameWorld, letter: String) -> bool:
	for item in world.typing.glyph_shots.shots():
		var shot: Dictionary = item
		if bool(shot["reflected"]) and String(shot["letter"]) == letter:
			return true
	return false


func _single_word_bank(word: String) -> WordBankDef:
	var bank := WordBankDef.new()
	bank.id = &"integration_single"
	bank.theme = "integration"
	bank.words = PackedStringArray([word])
	return bank


func _zero_point_enemy() -> EnemyDef:
	var enemy := DART.duplicate() as EnemyDef
	enemy.points = 0
	return enemy


func test_ticker_and_tags_exist_only_while_a_segment_runs() -> void:
	var world := _make_world(_stage(true, false, _segment(0.5, 1.0)))
	assert_not_null(world.typing.ui_layer, "the director builds one UI canvas layer")
	assert_not_null(world.typing.ticker, "the ticker exists under the director")
	assert_not_null(world.typing.tags, "the word tags exist under the director")
	assert_eq(world.typing.ui_layer.layer, TypingDirector.UI_LAYER, "typing UI sits on layer 15")
	assert_false(world.typing.ticker.visible, "the ticker is hidden before the segment")
	assert_false(world.typing.tags.visible, "the tags are hidden before the segment")
	assert_true(_step_until(world, func() -> bool: return world.typing.is_active(), 30),
		"the segment starts")
	assert_true(world.typing.ticker.visible, "the ticker shows while the segment is active")
	assert_true(world.typing.tags.visible, "the tags show while the segment is active")
	assert_true(_step_until(world, func() -> bool: return not world.typing.is_active(), 240),
		"the short segment finishes")
	assert_false(world.typing.ticker.visible, "the ticker hides when the segment ends")
	assert_false(world.typing.tags.visible, "the tags hide when the segment ends")


func test_tags_follow_carriers_and_clear_on_death() -> void:
	var world := _make_world(_stage())
	assert_true(_wait_for_carrier(world), "the first carrier arrives")
	var carrier := world.typing.carriers[0] as TypingCarrier
	var target := carrier.target_id
	assert_eq(world.typing.tags.tag_count(), 1, "the carrier has one tag")
	var tag: Dictionary = world.typing.tags._tags[target]
	var tag_pos: Vector2 = tag["pos"]
	assert_true(tag_pos.distance_to(carrier.global_position) < 0.01, "the tag starts on the carrier")
	var before := carrier.global_position
	world.step(GameWorld.DT)
	assert_true(carrier.global_position.distance_to(before) > 0.01, "the carrier moved")
	tag = world.typing.tags._tags[target]
	tag_pos = tag["pos"]
	assert_true(tag_pos.distance_to(carrier.global_position) < 0.01, "the tag follows the carrier")
	var word := carrier.word
	world.typing.engine().feed(word.substr(0, 1))
	world.step(GameWorld.DT)
	assert_true(world.typing.tags.is_locked_tag(target), "the engine lock is mirrored on the tag")
	_type_text(world, word.substr(1))
	assert_eq(world.typing.tags.tag_count(), 0, "destroying the carrier clears its tag")


func test_view_enters_and_exits_with_the_segment() -> void:
	var world := _make_world(_stage(true, false, _segment(0.6, 1.0)))
	assert_false(world.typing.view.is_active(), "the lock-on view starts inactive")
	assert_true(_wait_for_carrier(world), "the segment reaches its running state")
	assert_true(world.typing.view.is_active(), "docking enters the lock-on view")
	assert_gt(world.typing.view.progress(), 0.0, "the view is animating in")
	assert_true(_step_until(world, func() -> bool: return not world.typing.is_active(), 180),
		"the segment finishes")
	world.step(GameWorld.DT)
	assert_false(world.typing.view.is_active() and world.typing.view.progress() >= 1.0,
		"finishing the segment starts the view exit")
	_steps(world, 60)
	assert_almost_eq(world.typing.view.progress(), 0.0, 0.02, "the exit fully restores the view")
	assert_false(world.typing.view.is_active(), "the view is inactive after the exit")


func test_carrier_follows_the_segment_approach_style() -> void:
	var segment := _segment(8.0, 1.0, TypingSegmentDef.Approach.LATTICE)
	var world := _make_world(_stage(true, false, segment))
	assert_true(_wait_for_carrier(world), "the first carrier arrives")
	var carrier := world.typing.carriers[0] as TypingCarrier
	assert_true(carrier.approach_source is ApproachLattice, "the segment enum installs the lattice approach")
	var before := carrier.global_position
	world.step(GameWorld.DT)
	var delta := carrier.global_position - before
	assert_true(absf(delta.x) <= 0.001 or absf(delta.y) <= 0.001,
		"lattice movement is axis-aligned rather than a straight diagonal")


func test_glyph_shots_spawn_and_deflect_on_matching_key() -> void:
	var world := _make_world(_stage(true, false, _segment(8.0, 3.0)))
	assert_true(_wait_for_carrier(world), "the first carrier arrives")
	assert_true(_step_until(world, func() -> bool: return world.typing.glyph_shots.count() > 0, 180),
		"the live carrier fires glyph shots")
	assert_true(_step_until(world, func() -> bool: return not _deflectable_shot(world).is_empty(), 420),
		"a glyph shot enters the deflect ring")
	var shot := _deflectable_shot(world)
	var letter := String(shot["letter"])
	var mistakes_before := world.typing.engine().mistakes_total
	_type_letter_through_input(world, letter)
	assert_true(_has_reflected_letter(world, letter), "the unmatched typed key deflects its glyph shot")
	assert_eq(world.typing.engine().mistakes_total, mistakes_before,
		"a key spent on a deflection is not punished as a mistake")
	var score_before := world.score.score
	_steps(world, 180)
	assert_eq(world.score.score, score_before + TypingDirector.RETURNED_SHOT_POINTS,
		"the reflected shot awards ten points when it returns")


func test_glyph_shot_arrival_costs_a_shield_hit() -> void:
	var world := _make_world(_stage(true, false, _segment(4.0, 0.1)))
	assert_true(_wait_for_carrier(world), "the first carrier arrives")
	world.controller.shield_hp = 1
	world.controller.shield.visible = true
	var ship := world.player.global_position
	var hits: Array[Vector2] = []
	var on_shield := func(at: Vector2) -> void: hits.append(at)
	EventBus.shield_hit.connect(on_shield)
	var id := world.typing.glyph_shots.spawn("z", ship + Vector2.RIGHT * 50.0, ship,
		TypingDirector.GLYPH_SHOT_SPEED, _current_target(world))
	assert_gt(id, 0, "the controlled glyph shot spawns")
	_steps(world, 24)
	assert_eq(world.controller.shield_hp, 0, "the arrived glyph shot spends one shield hit")
	assert_eq(world.lives, 3, "the shield prevents a death")
	assert_eq(hits.size(), 1, "the normal shield-hit fact is emitted")
	EventBus.shield_hit.disconnect(on_shield)


func test_tier_reward_grants_shield() -> void:
	_settings.typing_difficulty = 0
	var world := _make_world(_stage(true, false, _segment(12.0, 20.0)))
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


func test_ability_word_fires_ability() -> void:
	_settings.typing_difficulty = 0
	var world := _make_world(_stage(true, false, _segment(12.0, 20.0)))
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
	var ability_carrier: TypingCarrier = null
	for carrier in world.typing.carriers:
		if carrier.ability == &"mend":
			ability_carrier = carrier
	assert_not_null(ability_carrier, "the tier reward spawns the golden mend word")
	if ability_carrier == null:
		return
	assert_null(ability_carrier.enemy, "an ability carrier has no enemy sprite def")
	assert_eq(world.controller.shield_hp, 1, "the tier shield is in place before mend fires")
	_type_text(world, "mend")
	assert_eq(world.controller.shield_hp, 2, "completing mend grants another shield hit")


func test_mult_boost_raises_cashout() -> void:
	var segment := _segment(12.0, 1.0, TypingSegmentDef.Approach.LANES,
		_single_word_bank("abcd"), _zero_point_enemy())
	var world := _make_world(_stage(true, false, segment))
	assert_true(_wait_for_carrier(world), "the first carrier arrives")
	var before := world.score.score
	_type_word(world, _current_word(world))
	var normal_gain := world.score.score - before
	assert_eq(normal_gain, 56, "a normal four-letter cash-out is scored once through the kill path")
	world.score.chain = 0
	world.typing._record_or_apply_reward({
		"ability": &"",
		"amount": 25,
		"kind": TypingRewardDef.Kind.MULT_BOOST,
	})
	assert_almost_eq(world.typing.mult_bonus, 0.25, 0.0001, "the percent becomes a fractional bonus")
	assert_true(_step_until(world, func() -> bool: return not world.typing.carriers.is_empty(), 180),
		"the second identical word carrier spawns")
	before = world.score.score
	_type_word(world, _current_word(world))
	var boosted_gain := world.score.score - before
	assert_eq(boosted_gain, 70, "the boosted four-letter cash-out is twenty-five percent larger")
	assert_gt(boosted_gain, normal_gain, "MULT_BOOST raises cash-out")


func test_no_segment_run_is_unchanged() -> void:
	var world := _make_world(_stage(false, true))
	_steps(world, 180)
	assert_false(world.typing.is_active(), "a segment-less stage never activates typing")
	assert_null(world.typing.engine(), "no typing engine is created")
	assert_false(world.typing.ticker.visible, "the ticker stays hidden")
	assert_false(world.typing.tags.visible, "the tags stay hidden")
	assert_false(world.typing.view.is_active(), "the lock-on view stays inactive")
	assert_eq(world.typing.glyph_shots.count(), 0, "no glyph shots exist without a segment")
	assert_almost_eq(world.director.time, 3.0, 0.03, "the wave director keeps its normal clock")
	assert_gt(world.ctx.enemies.size(), 0, "waves still spawn normally")
