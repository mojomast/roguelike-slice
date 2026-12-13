extends GutTest
## TST-21: coverage for player/pickups/weapons/stage scripts that no test
## referenced by class name or file name. Current behaviour only.

const MISSING_ROOT := "res://data/levels/tracks/tst21_missing"


func after_each() -> void:
	_release_actions()


func _release_actions() -> void:
	for action in ["move_up", "move_down", "move_left", "move_right", "fire", "power"]:
		if InputMap.has_action(action):
			Input.action_release(action)


func _world() -> WorldContext:
	return WorldContext.new()


func _layer(id: StringName, factor: float) -> SegmentLayerDef:
	var layer := SegmentLayerDef.new()
	layer.name = id
	layer.factor = factor
	return layer


func _segment(id: StringName, width: float, layers: Array[SegmentLayerDef]) -> SegmentDef:
	var segment := SegmentDef.new()
	segment.id = id
	segment.width = width
	segment.layers = layers
	return segment


func _track() -> LevelTrackDef:
	var layers: Array[SegmentLayerDef] = [_layer(&"sky", 0.1), _layer(&"near", 0.75)]
	var segments: Array[SegmentDef] = [
		_segment(&"a", 2048.0, layers),
		_segment(&"b", 1024.0, layers),
	]
	var track := LevelTrackDef.new()
	track.id = &"tst21"
	track.art_root = MISSING_ROOT
	track.overlap = 64.0
	track.default_layers = layers
	track.segments = segments
	return track


func test_coverage_file_loads_and_runs() -> void:
	assert_true(true)


# --- HumanIntent -------------------------------------------------------------

func test_human_intent_defaults_to_auto_fire_and_no_power() -> void:
	InputSetup.ensure_actions()
	_release_actions()
	var intent := HumanIntent.new().read(_world(), false)
	assert_true(intent.fire, "auto-fire is on by default")
	assert_false(intent.power)
	assert_eq(intent.move, Vector2.ZERO)


func test_human_intent_reads_the_fire_action_when_auto_fire_is_off() -> void:
	InputSetup.ensure_actions()
	_release_actions()
	var human := HumanIntent.new()
	human.auto_fire = false
	assert_false(human.read(_world(), false).fire)
	Input.action_press("fire")
	assert_true(human.read(_world(), false).fire)


func test_human_intent_reads_movement_actions() -> void:
	InputSetup.ensure_actions()
	_release_actions()
	var intent := HumanIntent.new().read(_world(), false)
	Input.action_press("move_right")
	intent = HumanIntent.new().read(_world(), false)
	assert_gt(intent.move.x, 0.0)
	assert_almost_eq(intent.move.y, 0.0, 0.01)


func test_human_intent_keeps_and_spends_the_power_buffer() -> void:
	InputSetup.ensure_actions()
	_release_actions()
	var human := HumanIntent.new()
	human._power_buffer = HumanIntent.POWER_BUFFER_TICKS
	var blocked := human.read(_world(), false)
	assert_false(blocked.power, "a press waits while power cannot activate")
	assert_eq(human._power_buffer, HumanIntent.POWER_BUFFER_TICKS - 1)
	var allowed := human.read(_world(), true)
	assert_true(allowed.power, "the buffered press fires once it is allowed")
	assert_eq(human._power_buffer, 0)
	await get_tree().process_frame
	assert_false(human.read(_world(), true).power, "the buffer is spent")


# --- FusionPresenter ---------------------------------------------------------

func test_fusion_presenter_announces_changes_once_per_state() -> void:
	var core := FusionCore.new()
	var payloads := FusionPayloads.new()
	var world := _world()
	var presenter := FusionPresenter.new()
	watch_signals(EventBus)
	presenter.update(core, payloads, world, null, null, null)
	assert_signal_emit_count(EventBus, "fusion_changed", 1)
	presenter.update(core, payloads, world, null, null, null)
	assert_signal_emit_count(EventBus, "fusion_changed", 1, "an unchanged core is not re-announced")
	world.rules = RuleSet.new()
	presenter.update(core, payloads, world, null, null, null)
	assert_signal_emit_count(EventBus, "fusion_changed", 2, "new rules reconfigure the payloads")
	presenter.stop()


func test_fusion_presenter_reports_absorbed_gun_display_names() -> void:
	var core := FusionCore.new()
	core.observe(&"shot", &"", 2)
	var world := _world()
	var presenter := FusionPresenter.new()
	watch_signals(EventBus)
	presenter.update(core, FusionPayloads.new(), world, WeaponLibrary.get_weapon(&"double"), null, null)
	assert_signal_emitted(EventBus, "fusion_changed")
	var params: Array = get_signal_parameters(EventBus, "fusion_changed")
	var names: PackedStringArray = params[1]
	var shot := WeaponLibrary.get_weapon(&"shot")
	assert_eq(names, PackedStringArray([shot.display_name]))
	assert_eq(core.absorbed, [&"shot"] as Array[StringName])
	presenter.stop()


func test_fusion_presenter_announces_a_recipe_ignition() -> void:
	var core := FusionCore.new()
	core.observe(&"shot", &"missile", 2)
	assert_not_null(core.recipe)
	var world := _world()
	var presenter := FusionPresenter.new()
	watch_signals(EventBus)
	presenter.update(core, FusionPayloads.new(), world,
		WeaponLibrary.get_weapon(&"shot"), WeaponLibrary.get_weapon(&"missile"), null)
	assert_signal_emitted_with_parameters(EventBus, "fusion_ignited", [&"boomstick", world.player_pos])
	presenter.stop()


# --- TrackChunk --------------------------------------------------------------

func test_track_chunk_width_follows_the_layer_strip_span() -> void:
	var track := _track()
	var chunk := add_child_autofree(TrackChunk.new()) as TrackChunk
	chunk.setup(track, 0, track.default_layers[1])
	var span := track.strip_span(0, 0.75)
	assert_almost_eq(chunk.width(), span.y - span.x, 0.01)
	assert_eq(chunk.name, "a_near")
	assert_eq(chunk.segment_index, 0)


func test_track_chunk_fades_in_across_the_overlap_except_the_first() -> void:
	var track := _track()
	var first := add_child_autofree(TrackChunk.new()) as TrackChunk
	first.setup(track, 0, track.default_layers[1])
	assert_eq(float(first.get_instance_shader_parameter(&"fade_px")), 0.0)
	var second := add_child_autofree(TrackChunk.new()) as TrackChunk
	second.setup(track, 1, track.default_layers[1])
	assert_almost_eq(float(second.get_instance_shader_parameter(&"fade_px")), track.overlap * 2.0, 0.01)


func test_track_chunk_is_a_placeholder_when_the_art_is_missing() -> void:
	var track := _track()
	var chunk := add_child_autofree(TrackChunk.new()) as TrackChunk
	chunk.setup(track, 0, track.default_layers[0])
	assert_false(chunk.has_art())
	assert_true(chunk.is_placeholder())
	assert_eq(chunk.path, track.art_path(0, &"sky"))


# --- TrackTerrainChunk -------------------------------------------------------

func test_track_terrain_chunk_builds_its_terrain_path() -> void:
	var track := _track()
	var chunk := add_child_autofree(TrackTerrainChunk.new()) as TrackTerrainChunk
	chunk.setup(track, 1, false)
	assert_eq(chunk.terrain_path(), track.art_path(1, &"terrain"))
	assert_true(chunk.terrain_path().ends_with("/b/terrain.png"))
	assert_eq(chunk.name, "b_terrain")
	assert_false(chunk.front)


func test_track_terrain_chunk_reports_missing_layer_art() -> void:
	var track := _track()
	var chunk := add_child_autofree(TrackTerrainChunk.new()) as TrackTerrainChunk
	chunk.setup(track, 0, false)
	assert_true(chunk.is_placeholder())


func test_track_terrain_chunk_front_instance_is_named_and_flagged() -> void:
	var track := _track()
	var chunk := add_child_autofree(TrackTerrainChunk.new()) as TrackTerrainChunk
	chunk.setup(track, 0, true)
	assert_true(chunk.front)
	assert_eq(chunk.name, "a_front")
	assert_eq(chunk.segment.id, &"a")
