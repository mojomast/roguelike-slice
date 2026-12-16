extends GutTest
## REL-CEL-TYPING regression: after a human bonus stage or continue in the real
## campaign, the typing modal gate must reopen when the next sector starts.
## Otherwise Cel Shock's TIME and combat sections hide the ticker/tags and
## ignore typed keys while carriers still damage the docked ship.

const MAIN := preload("res://src/core/main.tscn")
const TMP_SETTINGS := "user://test_cel_typing_visibility_settings.cfg"
const TMP_HISTORY := "user://test_cel_typing_visibility_history.json"
const TMP_PROFILE := "user://test_cel_typing_visibility_profile.cfg"
const VIEW_SIZE := Vector2(1280.0, 720.0)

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
	_settings.path = TMP_SETTINGS
	_settings.typing_difficulty = 2
	_settings.typing_segments_enabled = true
	_settings.typing_speed_scale = 1.0
	_settings.typing_text_scale = 1.0
	_settings.reduced_motion_enabled = false
	_remove_temp_files()


func after_each() -> void:
	_settings.typing_difficulty = _old_difficulty
	_settings.typing_segments_enabled = _old_segments
	_settings.typing_speed_scale = _old_speed
	_settings.typing_text_scale = _old_text_scale
	_settings.reduced_motion_enabled = _old_reduced_motion
	_settings.path = _old_path
	get_tree().paused = false
	_remove_temp_files()


func _remove_temp_files() -> void:
	for path in [TMP_SETTINGS, TMP_HISTORY, TMP_PROFILE]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _human_main(start_level: StringName) -> RunController:
	var main: Node = add_child_autofree(MAIN.instantiate())
	var rc := main.get_node("RunController") as RunController
	rc.autoplay = false
	rc.tutorial_pending = false
	rc.profile = Profile.load_from(TMP_PROFILE)
	rc.profile.read_only = true
	rc.history_path = TMP_HISTORY
	rc._start_level = start_level
	EventBus.start_requested.emit(7)
	rc.weapon_access.panel.request_keep()
	rc.world.set_physics_process(false)
	return rc


func _step_until_typing(rc: RunController, segment_id: StringName, max_ticks: int) -> bool:
	var world := rc.world
	for i in max_ticks:
		if world.typing.segment_id() == segment_id \
				and world.typing._state == TypingDirector.State.RUNNING \
				and not world.typing.carriers.is_empty():
			return true
		if not world.running:
			return false
		world.step(GameWorld.DT)
	return false


func _assert_typing_chrome_and_input(rc: RunController, segment_id: StringName) -> void:
	var world := rc.world
	var typing := world.typing
	assert_eq(typing.segment_id(), segment_id, "the expected Cel Shock section is running")
	assert_false(typing.modal_open, "no hidden modal gate while the sector is running")
	assert_true(typing.ui_layer.visible, "the typing UI layer is visible")
	assert_true(typing.ticker.visible, "the ticker is visible")
	assert_true(typing.tags.visible, "the word tags are visible")
	assert_true(typing.input.active, "typing input is active")
	assert_false(typing.input.modal_open, "typing input is not gated by a stale modal")

	assert_gt(typing.carriers.size(), 0, "a word carrier is on the field")
	var carrier := typing.carriers[0]
	var target := carrier.target_id
	var word := carrier.word
	assert_gt(word.length(), 0, "the carrier has a readable word")
	assert_gt(typing.tags.tag_count(), 0, "the carrier has a word tag")
	var tag: Dictionary = typing.tags._tags.get(target, {})
	assert_false(tag.is_empty(), "the tag is keyed to the carrier")
	assert_eq(String(tag.get("text", "")), word, "the tag displays the carrier word")
	var glyphs: Array = tag.get("glyphs", [])
	assert_eq(glyphs.size(), word.length(), "every letter has a glyph")
	var screen := TypingWordTags.project(carrier.global_position, world.camera_rig())
	assert_true(screen.x >= TypingWordTags.TAG_MARGIN.x
		and screen.x <= VIEW_SIZE.x - TypingWordTags.TAG_MARGIN.x
		and screen.y >= TypingWordTags.TAG_MARGIN.y
		and screen.y <= VIEW_SIZE.y - TypingWordTags.TAG_BOTTOM_MARGIN,
		"the word tag is clamped on screen at %s" % screen)
	assert_ne(typing.ticker.focus_id, 0, "the ticker follows the live target")

	var engine := typing.engine()
	var before_letters := engine.letters_typed
	var words_before := typing._words
	assert_true(_type_through_input(typing, word.substr(0, 1)), "the first letter reaches typing input")
	world.step(GameWorld.DT)
	assert_eq(engine.remaining(target), word.substr(1), "typing the first letter advances the word")
	assert_eq(engine.letters_typed, before_letters + 1, "the engine accepted the typed letter")
	assert_eq(typing.ticker.locked_text(), word, "the ticker displays the locked word")

	var rest := word.substr(1)
	for i in rest.length():
		assert_true(_type_through_input(typing, rest.substr(i, 1)),
			"letter %d of '%s' reaches typing input" % [i + 2, word])
	world.step(GameWorld.DT)
	assert_eq(typing._words, words_before + 1, "typing the whole word through input completes it")
	assert_false(typing.tags._tags.has(target), "completing the word clears its tag")


func _type_through_input(typing: TypingDirector, letter: String) -> bool:
	var event := InputEventKey.new()
	event.keycode = KEY_A
	event.physical_keycode = KEY_A
	event.unicode = letter.unicode_at(0)
	event.pressed = true
	return typing.input.handle_event(event)


func _make_dock_invulnerable(rc: RunController) -> void:
	var health := rc.world.controller.health
	if health != null:
		health.invulnerable_time = 600.0


func test_human_continue_in_cel_shock_keeps_typing_ui_visible() -> void:
	var rc := _human_main(&"level_4")
	assert_eq(rc.level.id, &"level_4", "the human run starts in Cel Shock")
	assert_eq(rc.world.typing.modal_open, false, "a fresh Cel Shock sector starts with no modal gate")

	rc.world.lives = 0
	rc._on_sector_finished(false)
	assert_eq(rc.state, RunController.State.CONTINUE, "a life loss opens the human continue prompt")
	assert_true(rc.world.typing.modal_open, "the continue prompt gates typing UI and input")
	rc._accept_continue()
	assert_eq(rc.state, RunController.State.PLAYING, "accepting the continue resumes the sector")
	assert_false(rc.world.typing.modal_open, "resuming play clears the continue modal")
	_make_dock_invulnerable(rc)

	assert_true(_step_until_typing(rc, &"l4_time", 60 * 50),
		"the Cel Shock TIME section starts after the continue")
	_assert_typing_chrome_and_input(rc, &"l4_time")
	rc.world.typing.end_practice()

	assert_true(_step_until_typing(rc, &"cel_shock_combat", 60 * 35),
		"the Cel Shock combat section starts after the continue")
	_assert_typing_chrome_and_input(rc, &"cel_shock_combat")


func test_human_bonus_cashout_entering_cel_shock_keeps_typing_ui_visible() -> void:
	var rc := _human_main(&"level_3")
	assert_eq(rc.level.id, &"level_3", "the human run starts just before Cel Shock")

	rc.world.tick_count = 1
	rc._on_sector_finished(true)
	assert_eq(rc.state, RunController.State.BONUS, "a clean human sector opens the bonus rush")
	assert_true(rc.world.typing.modal_open, "the bonus rush gates typing UI and input")
	rc._cash_out_bonus()
	rc.weapon_access.panel.request_keep()
	assert_eq(rc.state, RunController.State.DRAFT, "cashing out opens the draft")

	var offer: Array = rc.get("_offer")
	assert_false(offer.is_empty(), "the draft offers cards")
	EventBus.upgrade_chosen.emit((offer[0] as UpgradeDef).id)
	assert_eq(rc.state, RunController.State.ROUTE, "the draft advances to route choice")

	# Reach Cel Shock through a real offered route and EventBus.route_chosen
	# with no shop/boon prompt between the bonus and the sector. The authored
	# route fixture changes only the offered meta node's kind to combat so the
	# modal handoff is not masked by _close_prompt.
	var offered := rc.run.offered_routes()
	assert_false(offered.is_empty(), "the sector map offers a route")
	var chosen: RunState.RouteNode = offered[0]
	var route_edges := rc.meta.graph.edges_from(rc.meta.node_id)
	assert_gt(route_edges.size(), 0, "the current meta node has an offered edge")
	var combat_node_id := String(route_edges[0])
	var graph_data: Dictionary = rc.meta.graph.to_dict()
	var graph_nodes: Array = graph_data.get("nodes", [])
	for node_any: Variant in graph_nodes:
		var node: Dictionary = node_any
		if String(node.get("id", "")) == combat_node_id:
			node["kind"] = String(SectorGraph.COMBAT)
			break
	graph_data["nodes"] = graph_nodes
	rc.meta.graph = SectorGraph.from_dict(graph_data)
	EventBus.route_chosen.emit(chosen.id)
	assert_eq(rc.state, RunController.State.PLAYING, "the combat arrival begins play")
	assert_eq(rc.run.sector, 1, "the run advances one sector")
	assert_eq(rc.level.id, &"level_4", "the next campaign sector is Cel Shock")
	assert_true(rc.world.running, "the Cel Shock world is running")
	assert_false(rc.world.typing.modal_open, "the bonus modal gate is cleared on sector start")
	_make_dock_invulnerable(rc)

	assert_true(_step_until_typing(rc, &"l4_time", 60 * 50),
		"Cel Shock's TIME section starts after the bonus")
	_assert_typing_chrome_and_input(rc, &"l4_time")
	rc.world.typing.end_practice()

	assert_true(_step_until_typing(rc, &"cel_shock_combat", 60 * 35),
		"Cel Shock's combat section starts after the bonus")
	_assert_typing_chrome_and_input(rc, &"cel_shock_combat")
