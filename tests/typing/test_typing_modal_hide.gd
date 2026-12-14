extends GutTest
## FIX-TYPEMODAL contract: typing UI stands down behind shop, boon, results and
## pause modals, and typing input leaves 1-3, R and Enter to the modal.

const LAYOUT: PowerBarDef = preload("res://data/power_bar/classic.tres")
const COMMON_BANK: WordBankDef = preload("res://data/typing/words/common.tres")
const DART: EnemyDef = preload("res://data/enemies/dart.tres")
const MAIN := preload("res://src/core/main.tscn")
const TMP_PATH := "user://test_typing_modal_hide_settings.cfg"
const TMP_HISTORY := "user://test_typing_modal_hide_history.json"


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
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_PATH))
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
	get_tree().paused = false
	if FileAccess.file_exists(TMP_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_PATH))
	if FileAccess.file_exists(TMP_HISTORY):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_HISTORY))


func _segment(duration := 8.0) -> TypingSegmentDef:
	var segment := TypingSegmentDef.new()
	segment.id = &"modal_hide_test"
	segment.trigger = TypingSegmentDef.Trigger.TIME
	segment.at_time = 0.1
	segment.duration = duration
	segment.approach = TypingSegmentDef.Approach.LANES
	segment.word_bank = COMMON_BANK
	segment.roster = [DART] as Array[EnemyDef]
	segment.max_live_words = 1
	segment.glyph_shot_rate = 0.0
	return segment


func _stage() -> StageDef:
	var stage := StageDef.new()
	stage.id = &"typing_modal_hide_test"
	stage.display_name = "Typing Modal Hide Test"
	stage.duration = 30.0
	stage.scroll_speed = 0.0
	stage.typing_segments = [_segment()] as Array[TypingSegmentDef]
	return stage


func _make_world() -> GameWorld:
	var world := add_child_autofree(GameWorld.new()) as GameWorld
	world.set_physics_process(false)
	var rules := RuleSet.new()
	world.setup_run(LAYOUT, rules, 3, QuietIntent.new())
	world.begin_sector(_stage(), rules, SeededRng.new(1234), 0)
	return world


func _step_until(world: GameWorld, predicate: Callable, max_ticks: int) -> bool:
	for i in max_ticks:
		if bool(predicate.call()):
			return true
		world.step(GameWorld.DT)
	return bool(predicate.call())


func _type_letter(world: GameWorld, letter: String) -> bool:
	var event := InputEventKey.new()
	event.keycode = KEY_A
	event.physical_keycode = KEY_A
	event.unicode = letter.unicode_at(0)
	event.pressed = true
	return world.typing.input.handle_event(event)


func test_typing_ui_visible_formula() -> void:
	assert_false(TypingDirector.typing_ui_visible(false, false))
	assert_true(TypingDirector.typing_ui_visible(true, false))
	assert_false(TypingDirector.typing_ui_visible(true, true))
	assert_false(TypingDirector.typing_ui_visible(false, true))


func test_set_modal_open_hides_ticker_and_tags() -> void:
	var world := _make_world()
	assert_true(_step_until(world, func() -> bool: return world.typing.is_active(), 60),
		"the typing segment starts")
	assert_true(world.typing.ui_layer.visible, "the typing layer shows while active")
	assert_true(world.typing.ticker.visible, "the ticker shows while active")
	assert_true(world.typing.tags.visible, "the word tags show while active")

	world.typing.set_modal_open(true)
	assert_false(world.typing.ui_layer.visible, "a modal hides the typing layer")
	assert_false(world.typing.ticker.visible, "a modal hides the ticker")
	assert_false(world.typing.tags.visible, "a modal hides the word tags")

	world.typing.set_modal_open(false)
	assert_true(world.typing.ui_layer.visible, "closing the modal restores the layer")
	assert_true(world.typing.ticker.visible, "closing the modal restores the ticker")
	assert_true(world.typing.tags.visible, "closing the modal restores the tags")


func test_modal_open_ignores_typing_keys() -> void:
	var world := _make_world()
	assert_true(_step_until(world, func() -> bool: return not world.typing.carriers.is_empty(), 420),
		"the first carrier spawns")
	var engine := world.typing.engine()
	var target := int(engine.targets()[0])
	var word := engine.text(target)
	var first := word.substr(0, 1)

	world.typing.set_modal_open(true)
	var accepted := _type_letter(world, first)
	for i in 10:
		world.step(GameWorld.DT)

	assert_false(accepted, "the typing input does not consume the key while modal")
	assert_eq(engine.remaining(target), word, "the locked word does not advance while modal")
	assert_eq(engine.letters_typed, 0, "no letter reaches the engine while modal")

	world.typing.set_modal_open(false)
	world.step(GameWorld.DT)
	assert_true(_type_letter(world, first), "the same key is accepted again once the modal closes")


func test_end_run_sets_modal_open() -> void:
	var main: Node = add_child_autofree(MAIN.instantiate())
	var rc := main.get_node("RunController") as RunController
	rc.autoplay = true
	rc.history_path = TMP_HISTORY
	rc.options = RunOptions.new(0, false, true)
	EventBus.start_requested.emit(7)
	assert_true(rc.run_typing, "the run starts in Type Pew")
	assert_not_null(rc.world.typing, "the typing director exists")
	assert_false(rc.world.typing.modal_open, "no modal while playing")

	rc._end_run(true)
	assert_true(rc.world.typing.modal_open, "the results screen opens the typing modal gate")
	assert_false(rc.world.typing.ui_layer.visible, "the typing layer is hidden on the results screen")
