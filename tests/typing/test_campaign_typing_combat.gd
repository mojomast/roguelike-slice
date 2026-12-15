extends GutTest

const LAYOUT: PowerBarDef = preload("res://data/power_bar/classic.tres")
const THEMES := ["neon_reef", "iron_lattice", "crimson_vein", "cel_shock", "hive_forge"]
const TIMES := [72.0, 24.0, 24.0, 58.0, 58.0]
const TMP_PATH := "user://test_campaign_combat.cfg"
const DT := 1.0 / 60.0

var _old_path: String
var _old_enabled: bool


class QuietIntent:
	extends RefCounted

	func read(_world: WorldContext, _can_activate: bool) -> PlayerIntent:
		return PlayerIntent.new()


func before_each() -> void:
	var settings := Settings.instance()
	_old_path = settings.path
	_old_enabled = settings.typing_segments_enabled
	settings.path = TMP_PATH
	settings.typing_segments_enabled = true


func after_each() -> void:
	var settings := Settings.instance()
	settings.typing_segments_enabled = _old_enabled
	settings.path = _old_path
	if FileAccess.file_exists(TMP_PATH):
		DirAccess.remove_absolute(TMP_PATH)


func _campaign(index: int) -> GameWorld:
	var level := load("res://data/levels/level_%d.tres" % (index + 1)) as LevelDef
	var world := add_child_autofree(GameWorld.new()) as GameWorld
	world.set_physics_process(false)
	var rules := RuleSet.new()
	world.setup_run(LAYOUT, rules, 3, QuietIntent.new())
	world.begin_sector(level.stage, rules, SeededRng.new(442), index, level.track, index, true)
	world.typing.tick(DT)
	return world


func _type(engine: TypingEngine, word: String) -> void:
	for letter in word:
		engine.feed(letter)


func test_campaign_offers_a_real_route_after_the_first_legacy_segment() -> void:
	for i in THEMES.size():
		var world := _campaign(i)
		var director := world.typing
		var legacy := director._first_time_segment()
		director._stage_clock = legacy.at_time
		director.tick(DT)
		assert_eq(director.segment_id(), legacy.id)
		assert_false(director._combat_bridge.active())
		director.end_practice()
		director._stage_clock = float(TIMES[i]) - 1.5 * DT
		director.tick(DT)
		assert_false(director.is_active())
		director.tick(DT)
		assert_eq(director.segment_id(), StringName("%s_combat" % THEMES[i]))
		if not director.is_active():
			continue
		var segment := director._segment
		assert_eq(segment.validate(), PackedStringArray())
		assert_eq(segment.word_bank.resource_path, "res://data/typing/combat_words/%s.tres" % THEMES[i])
		assert_gte(segment.at_time, world.stage.typing_grace_time)
		assert_true(director.input.active)
		for frame in 140:
			director.tick(DT)
			if not director.carriers.is_empty():
				break
		assert_eq(director.carriers.size(), 1)
		if not director.carriers.is_empty():
			_type(director.engine(), director.carriers[0].word)
			assert_true(bool(world.get_meta(&"typing_branch", false)), THEMES[i])
		director.end_practice()
		assert_false(director.input.active)


func test_disabled_campaign_consumes_both_due_segments() -> void:
	Settings.instance().typing_segments_enabled = false
	var director := _campaign(1).typing
	director._stage_clock = TIMES[1]
	director.tick(DT)
	Settings.instance().typing_segments_enabled = true
	director.tick(DT)
	assert_false(director.is_active())


func test_word_completions_change_live_glyphs_score_and_pressure() -> void:
	var world := _campaign(0)
	var director := world.typing
	var combat := world.stage.get_meta(&"typing_combat_segment") as TypingSegmentDef
	assert_true(director.begin_practice(combat))
	var engine := director.engine()
	var ship := world.player.global_position
	director.glyph_shots.spawn("z", ship + Vector2.RIGHT * 300.0, ship, 30.0)
	engine.add_target("mirror", 0.0)
	_type(engine, "mirror")
	assert_true(bool(director.glyph_shots.shots()[0].reflected))
	for word in ["charge", "core"]:
		var before := world.score.score
		engine.add_target(word, 0.0)
		_type(engine, word)
		assert_gt(world.score.score, before)
	var delay := director._spawn_timer
	engine.add_target("beat", 0.0)
	_type(engine, "beat")
	assert_gt(director._spawn_timer, delay)
	assert_true(director._spawn_carrier())
	var other := director.carriers[0].target_id
	director._shot_timers[other] = 0.8
	engine.add_target("link", 0.0)
	_type(engine, "link")
	assert_eq(director._shot_timers[other], 0.0)
	engine.add_target("calm", 0.0)
	_type(engine, "calm")
	assert_gt(director._slow_left, 0.0)
	assert_eq(director._combat_bridge.recovery_words_left(), 1)
	director.end_practice()
