extends GutTest
## Every region's typing sections put a real word on screen. The lock-on
## camera zooms the world, but the word tags are a screen-space layer, so a
## tag left at the carrier's world position can sit off the canvas.

const LEVELS: Array[LevelDef] = [
	preload("res://data/levels/level_1.tres"),
	preload("res://data/levels/level_2.tres"),
	preload("res://data/levels/level_3.tres"),
	preload("res://data/levels/level_4.tres"),
	preload("res://data/levels/level_5.tres"),
]
const LAYOUT: PowerBarDef = preload("res://data/power_bar/classic.tres")
var _settings: Settings
var _old_difficulty: int
var _old_segments: bool


func before_each() -> void:
	_settings = Settings.instance()
	_old_difficulty = _settings.typing_difficulty
	_old_segments = _settings.typing_segments_enabled
	_settings.typing_segments_enabled = true
	_settings.typing_difficulty = 2


func after_each() -> void:
	_settings.typing_difficulty = _old_difficulty
	_settings.typing_segments_enabled = _old_segments


func test_lock_on_zoom_keeps_a_word_inside_the_canvas() -> void:
	var camera := CameraRig.new()
	add_child_autofree(camera)
	camera.base_zoom = TypingView.PUSH_ZOOM
	var offscreen := TypingWordTags.project(Vector2(-200.0, 360.0), camera)
	assert_gte(offscreen.x, TypingWordTags.TAG_MARGIN.x, "a word outside the iris is pulled onto the canvas")
	assert_lte(offscreen.x, TypingWordTags.VIEW_SIZE.x - TypingWordTags.TAG_MARGIN.x)
	var centre := TypingWordTags.project(Vector2(640.0, 360.0), camera)
	assert_almost_eq(centre.x, 640.0, 1.0, "the ship at screen centre keeps its word")
	assert_almost_eq(centre.y, 360.0, 1.0)


func test_each_region_time_section_shows_a_word() -> void:
	for level in LEVELS:
		var segments := _time_segments(level)
		assert_gt(segments.size(), 0, "%s has a typing section" % level.id)
		for segment in segments:
			_assert_section_shows_words(level, segment)


func test_each_region_section_has_words_to_type() -> void:
	for level in LEVELS:
		assert_gt(level.stage.typing_segments.size(), 0, "%s authors typing sections" % level.id)
		for segment in level.stage.typing_segments:
			assert_not_null(segment, "%s has no null typing section" % level.id)
			var words := 0
			if segment.word_bank != null:
				words = segment.word_bank.words.size()
			var phrase_words := 0
			if segment.phase != null:
				for phrase in segment.phase.phrases:
					phrase_words += phrase.split(" ", false).size()
			assert_gt(words + phrase_words, 0, "%s section %s has words" % [level.id, segment.id])


func _time_segments(level: LevelDef) -> Array[TypingSegmentDef]:
	var out: Array[TypingSegmentDef] = []
	for segment in level.stage.typing_segments:
		if segment != null and segment.trigger == TypingSegmentDef.Trigger.TIME:
			out.append(segment)
	return out


func _assert_section_shows_words(level: LevelDef, source: TypingSegmentDef) -> void:
	var segment := source.duplicate() as TypingSegmentDef
	segment.at_time = 0.2
	var stage := level.stage.duplicate() as StageDef
	stage.typing_segments = [segment] as Array[TypingSegmentDef]
	stage.typing_grace_time = 0.0
	var world := GameWorld.new()
	add_child(world)
	world.set_physics_process(false)
	var run := RunState.new(7)
	world.setup_run(LAYOUT, run.rules(), run.start_lives(), Autopilot.new())
	world.begin_sector(stage, run.rules(), run.sector_rng(), 0, null)
	var running_at := -1
	for tick in 60 * 8:
		world.step(GameWorld.DT)
		if world.typing._state == TypingDirector.State.RUNNING:
			running_at = tick
			break
	assert_gte(running_at, 0, "%s %s started" % [level.id, source.id])
	for _i in 90:
		world.step(GameWorld.DT)
	assert_gt(world.typing.carriers.size(), 0, "%s %s spawned a carrier" % [level.id, source.id])
	for carrier in world.typing.carriers:
		assert_gt(carrier.word.length(), 0, "%s %s carrier has a word" % [level.id, source.id])
		var screen := TypingWordTags.project(carrier.global_position, world.camera_rig())
		assert_true(_on_canvas(screen), "%s %s tag for '%s' is on screen at %s" % [
			level.id, source.id, carrier.word, screen])
	var ticker := world.typing.ticker
	var prompted := ticker.locked_text() != "" or ticker.queue_preview().size() > 0 or ticker.banner_text() != ""
	assert_true(prompted, "%s %s ticker shows a word" % [level.id, source.id])
	world.free()


func _on_canvas(at: Vector2) -> bool:
	return at.x >= TypingWordTags.TAG_MARGIN.x \
		and at.x <= TypingWordTags.VIEW_SIZE.x - TypingWordTags.TAG_MARGIN.x \
		and at.y >= TypingWordTags.TAG_MARGIN.y \
		and at.y <= TypingWordTags.VIEW_SIZE.y - TypingWordTags.TAG_BOTTOM_MARGIN
