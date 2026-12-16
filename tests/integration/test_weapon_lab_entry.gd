extends GutTest
## Real-main lab lifecycle, input ownership and persistence boundaries.

var main: Node
var rc: RunController
var previous_level: LevelDef
var previous_provider: Callable


func before_each() -> void:
	previous_level = LevelLibrary.current()
	previous_provider = WeaponLabConfig._archetype_provider
	main = load("res://src/core/main.tscn").instantiate()
	add_child(main)
	rc = main.get_node("RunController") as RunController
	rc.profile.read_only = true
	rc.tutorial_pending = false
	rc.autoplay = false
	rc.world.set_physics_process(false)


func after_each() -> void:
	for action in ["fire", "charge", "weapon_swap", "move_right"]:
		Input.action_release(action)
	rc.return_to_title()
	main.free()
	get_tree().paused = false
	await get_tree().process_frame
	WeaponLabConfig.set_archetype_provider(previous_provider)
	LevelLibrary.activate(previous_level)
	WeaveMods.clear_all()


func _enter() -> void:
	var title := main.get_node("UI/TitleScreen") as TitleScreen
	title.weapon_lab_button.pressed.emit()
	assert_not_null(rc.weapon_lab)
	assert_true(rc.training_session)
	assert_true(rc.weapon_lab.editor_open())
	assert_true(get_tree().paused)
	assert_false(rc.world.running)


func _step(ticks: int) -> void:
	for tick in ticks:
		rc.world.step(GameWorld.DT)


func test_title_entry_both_guns_damage_and_tab_swaps_once() -> void:
	_enter()
	rc.weapon_lab.close_editor()
	Input.action_press("fire")
	var weapons := rc.world.controller.weapons
	assert_eq(weapons.main_weapon(rc.world.controller.receiver.bar).id, &"rail")
	_step(90)
	assert_gt(weapons.hits_landed, 0)
	var before := weapons.hits_landed
	Input.action_press("weapon_swap")
	_step(1)
	Input.action_release("weapon_swap")
	assert_eq(rc.run.rack.active, 1, "Only the lab handles the real swap intent")
	assert_eq(weapons.main_weapon(rc.world.controller.receiver.bar).id, &"arc")
	_step(90)
	assert_gt(weapons.hits_landed, before)


func test_pause_edit_apply_reset_and_reenter_twice() -> void:
	for cycle in 2:
		_enter()
		rc.weapon_lab.close_editor()
		get_tree().paused = true
		EventBus.pause_toggled.emit(true)
		var pause := main.get_node("UI/PauseMenu") as PauseMenu
		pause.edit_weapon_lab_build()
		assert_true(rc.weapon_lab.editor_open())
		assert_false(pause.visible)
		var cfg := rc.weapon_lab.config.builds[0].duplicate_config()
		cfg.primary = &"ripple"
		assert_true(rc.weapon_lab.apply_build(0, cfg).is_empty())
		assert_false(get_tree().paused)
		assert_true(rc.world.running)
		assert_eq(rc.world.controller.weapons.main_weapon(rc.world.controller.receiver.bar).id, &"ripple")
		rc.weapon_lab.reset_arena()
		assert_eq(rc.weapon_lab.config.builds[0].primary, &"ripple")
		rc.return_to_title()
		assert_null(rc.weapon_lab)
		assert_false(rc.training_session)
		assert_eq(rc.state, RunController.State.TITLE)


func test_held_controls_are_gated_until_release_and_unsafe_death_recovers() -> void:
	_enter()
	Input.action_press("weapon_swap")
	Input.action_press("charge")
	Input.action_press("move_right")
	rc.weapon_lab.close_editor()
	var at := rc.world.player.position
	_step(3)
	assert_eq(rc.run.rack.active, 0)
	assert_eq(rc.world.player.position, at)
	assert_false(rc.world.controller.weapons.charge_wiring.model.is_charging())
	Input.action_release("weapon_swap")
	Input.action_release("charge")
	Input.action_release("move_right")
	_step(1)
	Input.action_press("weapon_swap")
	_step(1)
	assert_eq(rc.run.rack.active, 1)
	rc.weapon_lab.set_safe_mode(false)
	rc.world.lives = 0
	rc.world.controller.alive = false
	rc.world.finished = true
	rc.world.running = false
	rc._on_sector_finished(false)
	await get_tree().process_frame
	assert_not_null(rc.weapon_lab)
	assert_true(rc.weapon_lab.editor_open())
	assert_true(rc.world.controller.alive)
	assert_eq(rc.world.lives, 3)


func test_lab_preserves_continue_replay_history_profile_and_bestiary_bytes() -> void:
	await get_tree().process_frame
	var shell := main.get_node("UI/MetaShell") as MetaShell
	var paths: Array[String] = []
	for key in ["_snapshot_file", "_replay_file", "_bestiary_file", "_hint_file", "_board_file"]:
		var path := "user://wi_lab_entry_" + String(key) + ".tmp"
		shell.set(key, path)
		paths.append(path)
	paths.append("user://wi_lab_entry_profile.tmp")
	rc.profile.path = paths[-1]
	rc.profile.read_only = false
	var discoveries := rc.profile.fusions_ignited
	paths.append("user://wi_lab_entry_history.tmp")
	rc.history_path = paths[-1]
	for path in paths:
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string("campaign sentinel")
		file.close()
	_enter()
	rc.weapon_lab.close_editor()
	EventBus.enemy_damaged.emit(&"dart", Vector2.ZERO)
	EventBus.enemy_destroyed.emit(&"dart", Vector2.ZERO, 10)
	EventBus.fusion_ignited.emit(&"hemo_pulse", Vector2.ZERO)
	EventBus.boss_warning.emit("Lab Boss")
	assert_false(shell.save_snapshot())
	EventBus.pause_toggled.emit(true)
	rc.return_to_title()
	for path in paths:
		assert_eq(FileAccess.get_file_as_string(path), "campaign sentinel", path)
		DirAccess.remove_absolute(path)
	assert_eq(rc.profile.fusions_ignited, discoveries)


func test_real_keyboard_and_pad_entry_apply_and_campaign_options_after_exit() -> void:
	rc.select_starting_deck(&"vanguard")
	var selected := rc.selected_deck_id
	var title := main.get_node("UI/TitleScreen") as TitleScreen
	await get_tree().process_frame
	title.weapon_lab_button.grab_focus()
	var key := InputEventKey.new()
	key.keycode = KEY_ENTER
	key.physical_keycode = KEY_ENTER
	await _tap(key)
	assert_not_null(rc.weapon_lab)
	assert_true(rc.weapon_lab.editor_open())
	rc.return_to_title()
	assert_eq(rc.selected_deck_id, selected)
	await get_tree().process_frame
	title.weapon_lab_button.grab_focus()
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_A
	await _tap(pad)
	assert_not_null(rc.weapon_lab)
	assert_true(rc.weapon_lab.editor_open())
	assert_eq(rc.run.rack.active, 0)
	rc.return_to_title()
	assert_eq(rc.selected_deck_id, selected)
	rc.start_run(84)
	assert_false(rc.training_session)
	assert_null(rc.weapon_lab)
	assert_eq(rc.run.run_seed, 84)
	assert_true(rc.weapon_access.active())
	rc.weapon_access.panel.request_keep()
	assert_true(rc.world.running)


func _tap(event: InputEvent) -> void:
	event.set("pressed", true)
	Input.parse_input_event(event)
	await get_tree().process_frame
	event.set("pressed", false)
	Input.parse_input_event(event)
	await get_tree().process_frame
