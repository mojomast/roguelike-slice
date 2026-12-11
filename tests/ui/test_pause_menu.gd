extends GutTest
## Pause / settings overlay: opens on the existing pause signal, resumes the
## tree without double-toggling, persists settings, and moves focus with keys.

const SCENE := preload("res://src/ui/pause_menu.tscn")
const TMP_PATH := "user://test_pause_menu_settings.cfg"


func before_each() -> void:
	Settings.instance().path = TMP_PATH


func after_each() -> void:
	get_tree().paused = false
	var bus_names: Array[StringName] = [&"Master", &"SFX", &"Music"]
	for bus_name in bus_names:
		var idx := AudioServer.get_bus_index(bus_name)
		if idx >= 0:
			AudioServer.set_bus_mute(idx, false)
			AudioServer.set_bus_volume_db(idx, 0.0)
	if FileAccess.file_exists(TMP_PATH):
		DirAccess.remove_absolute(TMP_PATH)


func _menu() -> PauseMenu:
	var menu := SCENE.instantiate() as PauseMenu
	add_child_autofree(menu)
	return menu


func test_pause_menu() -> void:
	var menu := _menu()
	assert_not_null(menu.resume_button)
	assert_not_null(menu.settings_button)
	assert_not_null(menu.settings_panel)
	assert_false(menu.visible)


func test_menu_opens_on_pause_toggled() -> void:
	var menu := _menu()
	assert_false(menu.visible)
	EventBus.pause_toggled.emit(true)
	assert_true(menu.visible)
	EventBus.pause_toggled.emit(false)
	assert_false(menu.visible)


func test_resume_unpauses_tree() -> void:
	var menu := _menu()
	EventBus.pause_toggled.emit(true)
	get_tree().paused = true
	watch_signals(EventBus)
	menu.resume()
	assert_false(get_tree().paused)
	assert_false(menu.visible)
	assert_signal_emitted_with_parameters(EventBus, "pause_toggled", [false])


func test_settings_round_trip_to_disk() -> void:
	var saved := Settings.new()
	saved.path = TMP_PATH
	saved.master_volume = 0.4
	saved.sfx_volume = 0.5
	saved.music_volume = 0.6
	saved.screen_shake = 0.3
	saved.reduced_motion_enabled = true
	saved.crt = true
	saved.auto_fire = false
	assert_eq(saved.save(), OK)

	var loaded := Settings.new()
	loaded.path = TMP_PATH
	assert_eq(loaded.load(), OK)
	assert_almost_eq(loaded.master_volume, 0.4, 0.001)
	assert_almost_eq(loaded.sfx_volume, 0.5, 0.001)
	assert_almost_eq(loaded.music_volume, 0.6, 0.001)
	assert_almost_eq(loaded.screen_shake, 0.3, 0.001)
	assert_true(loaded.reduced_motion_enabled)
	assert_true(loaded.crt)
	assert_false(loaded.auto_fire)


func test_menu_navigates_with_keyboard() -> void:
	var menu := _menu()
	EventBus.pause_toggled.emit(true)
	menu.resume_button.grab_focus()
	assert_true(menu.resume_button.has_focus())

	var down := InputEventAction.new()
	down.action = &"ui_down"
	down.pressed = true
	menu._input(down)
	assert_true(menu.restart_button.has_focus())

	var up := InputEventAction.new()
	up.action = &"ui_up"
	up.pressed = true
	menu._input(up)
	assert_true(menu.resume_button.has_focus())
